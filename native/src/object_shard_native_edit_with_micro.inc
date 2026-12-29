// Bounded authored native sources/sinks in the existing World. This is neither
// a transfer destination nor another material owner. Actual selected terrain
// acknowledgement remains a separate, observable commitment boundary.
NativeEditFrontier Coordinator::native_edit_frontier() const noexcept {
    if (!world_) return {};
    const auto watch=world_->stored_mutation_frontier();
    return {session_,world_->material_audition_world_id(),world_incarnation_,
        world_->completed_tick_index(),watch.watch_generation,watch.incarnation,watch.revision};
}

bool Coordinator::native_edit_pending() const noexcept {
    return native_edit_.progress.stage==NativeEditStage::Committed ||
        native_edit_.progress.stage==NativeEditStage::Quarantined;
}

std::span<const NativeEditTarget> Coordinator::native_edit_targets() const noexcept {
    return {native_edit_.targets.data(),native_edit_.progress.reservation.target_count};
}

std::span<const TerrainReceipt> Coordinator::native_edit_terrain() const noexcept {
    return {native_edit_.terrain.data(),native_edit_.terrain_count};
}

bool Coordinator::native_edit_owners_current() const noexcept {
    std::size_t full_count=0;
    for (const auto& current:bodies_) if (current.has_body) ++full_count;
    if (full_count!=native_edit_.full_count) return false;
    for (std::uint32_t at=0;at<native_edit_.full_count;++at) {
        const auto& held=native_edit_.full[at];
        const auto* physical=body(held.pose.shard);const auto* shard=registry_.find(held.pose.shard);
        if (!physical || !shard || !physical->has_body || physical->geometry_pending ||
            physical->pose!=held.pose || physical->body_generation!=held.pose.body_generation ||
            shard->phase()!=Phase::Active || shard->geometry_dirty() ||
            shard->applied_physics_revision()!=held.pose.geometry_revision ||
            shard->payload_digest()!=held.payload_digest || shard->material_revision()!=held.material_revision ||
            shard->topology_revision()!=held.topology_revision ||
            shard->geometry().mask_digest!=held.mask_digest || shard->geometry().shape_digest!=held.shape_digest)
            return false;
    }
    const auto atom_equal=[](const FragmentAtom& a,const FragmentAtom& b) {
        return a.source_index==b.source_index && a.local_index==b.local_index && a.payload==b.payload &&
            a.role==b.role && a.schedule.birth_tick==b.schedule.birth_tick &&
            a.schedule.next_due_tick==b.schedule.next_due_tick && a.schedule.incarnation==b.schedule.incarnation;
    };
    for (std::uint32_t slot=0;slot<kMicrofragmentSlots;++slot) {
        const auto& held=native_edit_.compact[slot];const auto& micro=registry_.microfragments_[slot];
        if (micro.active!=held.active) return false;
        if (!held.active) continue;
        if (micro.quarantined || micro.retirement_pending || micro.world_credited_atoms ||
            micro.observation!=held.observation || micro.capture.component_digest!=held.observation.component_digest ||
            micro.completed_native_tick!=native_edit_.progress.reservation.frontier.completed_tick ||
            micro.segments_since_tick || micro.capture.atoms.size()!=held.count ||
            !std::equal(micro.capture.atoms.begin(),micro.capture.atoms.end(),held.atoms.begin(),atom_equal))
            return false;
    }
    return true;
}

Outcome Coordinator::commit_native_edit_with_micro(const NativeEditFrontier& frontier,
        std::span<const NativeEditTarget> targets,std::span<const PoseSample> full_poses,
        std::span<const MicrofragmentObservation> compact_observations,
        NativeEditReservation& reservation,NativeEditProgress& progress,bool withdraw_support) {
    reservation={};progress={};
    if (!attached_ || !world_ || !microfragment_active()) return Outcome::Unsupported;
    if (quarantined_ || world_->has_failed()) return Outcome::Quarantined;
    if (paused() || owner_tick_admitted_ || world_->is_tick_in_progress()) return Outcome::Fenced;
    if (targets.empty()) return Outcome::Invalid;
    if (targets.size()>kNativeEditTargets || full_poses.size()>OwnerReadback::kBodySlots) return Outcome::Capacity;
    if (!world_->object_shard_mutations_ || !frontier.watch_generation || !frontier.watch_incarnation ||
        !frontier.revision || native_edit_frontier()!=frontier ||
        !world_->transient_composition_current(accepted_composition_)) return Outcome::Stale;
    const auto domain=microfragment_domain();if (domain!=Outcome::Accepted) return domain;
    if (next_transaction_==UINT64_MAX) return Outcome::GenerationExhausted;
    NativeEditBarrier prepared;
    prepared.withdraw_support=withdraw_support;
    prepared.progress.reservation={frontier,next_transaction_,static_cast<std::uint32_t>(targets.size())};
    prepared.composition=accepted_composition_;
    // Readbacks describe this already completed frontier. No new physical
    // segment or native interval is accepted as a side effect of authoring.
    std::size_t full_count=0;
    for (const auto& physical:bodies_) if (physical.has_body) ++full_count;
    if (full_poses.size()!=full_count || compact_observations.size()!=registry_.microfragment_count())
        return Outcome::Stale;
    for (const auto& pose:full_poses) {
        const auto* physical=body(pose.shard);const auto* shard=registry_.find(pose.shard);
        if (!physical || !shard || !physical->has_body || physical->geometry_pending ||
            pose!=physical->pose || pose.body_generation!=physical->body_generation ||
            shard->phase()!=Phase::Active || shard->geometry_dirty() ||
            pose.geometry_revision!=shard->applied_physics_revision()) return Outcome::Stale;
        for (std::uint32_t prior=0;prior<prepared.full_count;++prior)
            if (prepared.full[prior].pose.shard==pose.shard) return Outcome::Stale;
        prepared.full[prepared.full_count++]={pose,shard->payload_digest(),shard->material_revision(),
            shard->topology_revision(),shard->geometry().mask_digest,shard->geometry().shape_digest};
    }
    for (const auto& observation:compact_observations) {
        std::uint32_t slot=0;
        while (slot<kMicrofragmentSlots && (!registry_.microfragments_[slot].active ||
            registry_.microfragments_[slot].observation!=observation)) ++slot;
        if (slot==kMicrofragmentSlots || prepared.compact[slot].active) return Outcome::Stale;
        const auto& micro=registry_.microfragments_[slot];
        if (micro.quarantined || micro.retirement_pending || micro.world_credited_atoms ||
            micro.completed_native_tick!=frontier.completed_tick || micro.segments_since_tick ||
            micro.last_completed_physics_step!=observation.physics_step ||
            micro.capture.component_digest!=observation.component_digest ||
            !microfragment_detail::eligible(micro.capture) || !microfragment_detail::finite(observation))
            return Outcome::Stale;
        auto& held=prepared.compact[slot];held.active=true;held.observation=observation;
        held.count=static_cast<std::uint32_t>(micro.capture.atoms.size());
        std::copy(micro.capture.atoms.begin(),micro.capture.atoms.end(),held.atoms.begin());
    }
    std::copy(targets.begin(),targets.end(),prepared.targets.begin());
    std::sort(prepared.targets.begin(),prepared.targets.begin()+targets.size(),[](const auto& a,const auto& b) {
        return std::pair{a.y,a.x}<std::pair{b.y,b.x};
    });
    const auto inert=[](Payload payload) {
        return (payload.material==Material::Empty || payload.material==Material::Wall || payload.material==Material::RedBrick) &&
            payload.state_a==0 && payload.state_b==0 && payload.temperature==200;
    };
    std::array<std::uint64_t,kQuantityMaterialSlots> created{},destroyed{};
    std::uint64_t hard=0;const auto& quantities=world_->quantity_ledger();
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
        if (MaterialRules::is_hard_surface(static_cast<Material>(m))) hard+=quantities.material_cells[m];
    if (hard>32768) return Outcome::Capacity;
    const auto bounds=config_.world_bounds;const auto columns=(bounds.width+63U)/64U;
    for (std::uint32_t at=0;at<targets.size();++at) {
        const auto& target=prepared.targets[at];
        if (at && target.x==prepared.targets[at-1].x && target.y==prepared.targets[at-1].y) return Outcome::Invalid;
        if (!inert(target.expected) || !inert(target.replacement) || target.expected==target.replacement)
            return Outcome::Unsupported;
        if (!resident(target.x,target.y)) return Outcome::NotResident;
        if (!target.witness || world_witness(target.x,target.y)!=target.witness ||
            inspect_world(target.x,target.y)!=target.expected) return Outcome::Stale;
        if (pending_conflict({target.x,target.y,1,1})) return Outcome::PendingEvent;
        // Only a witnessed inert Wall-to-Empty sink may touch a load.
        // Match full-body support withdrawal: contact fringe may overlap a
        // wall but neither its centre nor any protected claim may be erased.
        if (withdraw_support && (target.expected.material!=Material::Wall ||
            target.replacement.material!=Material::Empty)) return Outcome::Unsupported;
        // A two-cell clear gap protects current supports and contacts. Read
        // both composed and raw full-body masks so composition priority cannot
        // hide a foreign coherent corner. Targets near the domain edge refuse.
        if (target.x<bounds.x+2 || target.y<bounds.y+2 ||
            target.x>=bounds.x+bounds.width-2 || target.y>=bounds.y+bounds.height-2)
            return Outcome::NotResident;
        for (int dy=-2;dy<=2;++dy) for (int dx=-2;dx<=2;++dx) {
            const auto x=target.x+dx,y=target.y+dy;
            if (!resident(x,y)) return Outcome::NotResident;
            const auto wi=static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x);
            if (withdraw_support) {
                if (dx || dy) continue;
                const auto claim=std::lower_bound(protected_motion_claims_.begin(),protected_motion_claims_.end(),
                    std::pair{y,x},[](const auto& item,const auto& key){return std::pair{item.y,item.x}<key;});
                // The merged mask includes compact raster fringes. Keep all
                // external occupancy, then test compact atom centres below.
                const auto external=std::lower_bound(immutable_occupancy_.begin(),immutable_occupancy_.end(),
                    std::pair{y,x},[](const auto& item,const auto& key){return std::pair{item.y,item.x}<key;});
                if (owned_material_at(x,y) ||
                    (external!=immutable_occupancy_.end() && external->x==x && external->y==y) ||
                    (claim!=protected_motion_claims_.end() && claim->x==x && claim->y==y))
                    return Outcome::DestinationUnavailable;
                for (const auto& fragment:registry_.microfragments_) if (fragment.active) {
                    const auto& pose=fragment.observation;
                    const auto& box=fragment.capture.bounds;
                    const double rx=static_cast<double>(x)+.5-pose.x,ry=static_cast<double>(y)+.5-pose.y;
                    const double cs=std::cos(pose.rotation),sn=std::sin(pose.rotation);
                    const double lx=cs*rx+sn*ry,ly=cs*ry-sn*rx;
                    if (lx<0 || ly<0 || lx>=box.width || ly>=box.height) continue;
                    const auto index=static_cast<std::uint32_t>(ly)*box.width+static_cast<std::uint32_t>(lx);
                    for (const auto& atom:fragment.capture.atoms)
                        if (atom.local_index==index) return Outcome::DestinationUnavailable;
                }
                continue;
            }
            if (wi>=proposed_mask_.size() || proposed_mask_[wi] || world_->transient_obstacle_at(x,y) ||
                owned_material_at(x,y)) return Outcome::DestinationUnavailable;
        }
        const auto before=static_cast<std::uint16_t>(target.expected.material);
        const auto after=static_cast<std::uint16_t>(target.replacement.material);
        if (before) {++destroyed[before];--hard;}
        if (after) {++created[after];++hard;}
        if (hard>32768) return Outcome::Capacity;
        const auto tile=static_cast<std::uint32_t>((target.y-bounds.y)/64)*columns+
            static_cast<std::uint32_t>((target.x-bounds.x)/64);
        if (tile>=terrain_.size() || terrain_[tile].identity.revision==UINT64_MAX) return Outcome::GenerationExhausted;
    }
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
        if (accounting_.authored_created[m]>UINT64_MAX-created[m] ||
            accounting_.authored_destroyed[m]>UINT64_MAX-destroyed[m]) return Outcome::GenerationExhausted;
    if (!world_->object_shard_mutations_->can_observe(2ULL*targets.size(),targets.size()))
        return Outcome::GenerationExhausted;
    // Fixed-capacity preparation is complete before the first actual write.
    // All further owner work is fenced until exact terrain acknowledgement.
    native_edit_=std::move(prepared);native_edit_.progress.stage=NativeEditStage::Committed;
    reservation=native_edit_.progress.reservation;++next_transaction_;
    const auto report=[&](Outcome outcome) {
        native_edit_.progress.completed_revision=world_material_revision();progress=native_edit_.progress;return outcome;
    };
    const auto quarantine_edit=[&]() {
        native_edit_.progress.stage=NativeEditStage::Quarantined;quarantined_=true;
        return report(Outcome::Quarantined);
    };
    for (std::uint32_t at=0;at<targets.size();++at) {
        const auto& target=native_edit_.targets[at];bool wrote=false,threw=false;
        // This is an explicit authored source/sink. Mark the native quantity
        // ledger ExternalEdit as well as the Coordinator authored counters.
        try {wrote=world_->write_cell(target.x,target.y,target.replacement.material,0,0,nullptr,true);}
        catch (...) {threw=true;}
        const auto actual=inspect_world(target.x,target.y);
        // Count actual observed sources and sinks even after an exceptional
        // write. Unknown interruption stays quarantined, never rolled back.
        if (actual!=target.expected) ++native_edit_.progress.changed_cells;
        if (actual.material!=target.expected.material) {
            if (target.expected.material!=Material::Empty) {
                ++accounting_.authored_destroyed[static_cast<std::uint16_t>(target.expected.material)];
                ++native_edit_.progress.destroyed_cells;
            }
            if (actual.material!=Material::Empty) {
                ++accounting_.authored_created[static_cast<std::uint16_t>(actual.material)];
                ++native_edit_.progress.created_cells;
            }
            fire_opportunities_[static_cast<std::size_t>(target.y-bounds.y)*bounds.width+
                static_cast<std::size_t>(target.x-bounds.x)]=0;
        }
        native_edit_.completed_witnesses[at]=world_witness(target.x,target.y);
        if (threw || !wrote || actual!=target.replacement) return quarantine_edit();
    }
    try {
        rebuild_terrain();
        for (const auto& target:native_edit_targets()) {
            const auto tile=static_cast<std::uint32_t>((target.y-bounds.y)/64)*columns+
                static_cast<std::uint32_t>((target.x-bounds.x)/64);
            const auto receipt=terrain_[tile].identity;
            const auto begin=native_edit_.terrain.begin(),end=begin+native_edit_.terrain_count;
            if (std::find(begin,end,receipt)==end) native_edit_.terrain[native_edit_.terrain_count++]=receipt;
        }
        std::sort(native_edit_.terrain.begin(),native_edit_.terrain.begin()+native_edit_.terrain_count,
            [](const auto& a,const auto& b){return a.id<b.id;});
    } catch (...) {return quarantine_edit();}
    return report(Outcome::Accepted);
}

Outcome Coordinator::acknowledge_native_edit_terrain(const NativeEditReservation& reservation,
        std::span<const TerrainReceipt> installed) {
    if (quarantined_ || native_edit_.progress.stage==NativeEditStage::Quarantined) return Outcome::Quarantined;
    if (native_edit_.progress.stage!=NativeEditStage::Committed || !reservation.transaction ||
        reservation!=native_edit_.progress.reservation || installed.size()!=native_edit_.terrain_count ||
        !std::equal(installed.begin(),installed.end(),native_edit_.terrain.begin())) return Outcome::Stale;
    auto expected=reservation.frontier;expected.revision=native_edit_.progress.completed_revision;
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        native_edit_frontier()!=expected || !world_->transient_composition_current(native_edit_.composition) ||
        !native_edit_owners_current() || microfragment_domain()!=Outcome::Accepted) return Outcome::Stale;
    for (std::uint32_t at=0;at<reservation.target_count;++at) {
        const auto& target=native_edit_.targets[at];
        if (inspect_world(target.x,target.y)!=target.replacement ||
            world_witness(target.x,target.y)!=native_edit_.completed_witnesses[at]) return Outcome::Stale;
    }
    for (const auto& receipt:installed)
        if (receipt.id>=terrain_.size() || terrain_[receipt.id].identity!=receipt) return Outcome::Stale;
    // The selected owner has verified the installed terrain and reported a
    // velocity-preserving wake. Mirror only sleep bits at this same boundary.
    if (native_edit_.withdraw_support) {
        for (auto& physical:bodies_) if (physical.has_body) physical.pose.sleeping=false;
        for (auto& fragment:registry_.microfragments_) if (fragment.active) fragment.observation.sleeping=false;
    }
    native_edit_.progress.stage=NativeEditStage::TerrainInstalled;
    return Outcome::Accepted;
}
