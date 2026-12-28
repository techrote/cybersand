// Existing Coordinator only: no physical stepping or new material owner.
bool Coordinator::microfragment_split_owners_current() const noexcept {
    const auto& barrier=micro_split_;const auto& plan=barrier.plan;
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        quarantined_ || world_->completed_tick_index()!=plan.completed_native_tick ||
        !world_->object_shard_mutations_ ||
        world_->object_shard_mutations_->incarnation()!=barrier.watch_incarnation ||
        world_->object_shard_mutations_->revision()!=barrier.watch_revision) return false;
    std::size_t full=0;
    for (const auto& physical:bodies_) if (physical.has_body) {
        ++full;bool found=false;
        for (std::uint32_t i=0;i<barrier.full_count;++i) if (barrier.full[i].shard==physical.shard) {
            const auto* shard=registry_.find(physical.shard);
            found=physical.pose==barrier.full[i] && !physical.geometry_pending && shard &&
                !shard->geometry_dirty() && shard->payload_digest()==barrier.full_payload[i];
        }
        if (!found) return false;
    }
    if (full!=barrier.full_count || registry_.microfragment_count()!=barrier.compact_count) return false;
    for (std::uint32_t i=0;i<barrier.compact_count;++i) {
        bool found=false;
        for (const auto& micro:registry_.microfragments_) if (micro.active &&
            micro.observation==barrier.compact[i] && !micro.quarantined && !micro.retirement_pending &&
            !micro.world_credited_atoms && micro.completed_native_tick==plan.completed_native_tick &&
            !micro.segments_since_tick && micro.capture.component_digest==barrier.compact[i].component_digest)
            found=true;
        if (!found) return false;
    }
    return true;
}

Outcome Coordinator::prepare_microfragment_split(std::uint32_t slot,
        const MicrofragmentObservation& expected,std::uint32_t local_index,
        std::uint32_t incarnation,Payload payload,std::span<const PoseSample> full,
        std::span<const MicrofragmentObservation> compact) {
    if (!attached_ || !world_) return Outcome::Unsupported;
    if (paused() || owner_tick_admitted_ || world_->is_tick_in_progress()) return Outcome::Fenced;
    if (slot>=kMicrofragmentSlots || full.size()>OwnerReadback::kBodySlots ||
        compact.size()>kMicrofragmentSlots) return Outcome::Invalid;
    const auto& source=registry_.microfragments_[slot];
    if (!source.active || source.quarantined || source.retirement_pending || source.world_credited_atoms ||
        source.observation!=expected || source.completed_native_tick!=world_->completed_tick_index() ||
        source.segments_since_tick || expected.completed_tick>world_->completed_tick_index() ||
        world_->completed_tick_index()-expected.completed_tick>1 ||
        source.capture.atoms.size()<3 || !microfragment_detail::eligible(source.capture)) return Outcome::Stale;
    if (next_transaction_>UINT64_MAX-3 || registry_.fragment_hold_generation_>UINT64_MAX-2)
        return Outcome::GenerationExhausted;
    const auto domain=microfragment_domain();if (domain!=Outcome::Accepted) return domain;
    std::array<std::uint32_t,2> free_slots{};std::size_t free_count=0;
    for (std::uint32_t i=0;i<config_.limits.compact_slots && free_count<2;++i)
        if (!registry_.microfragments_[i].active && !registry_.microfragments_[i].retirement_pending)
            free_slots[free_count++]=i;
    if (free_count!=2) return Outcome::Capacity;
    const auto& capture=source.capture;
    std::size_t removed=capture.atoms.size();
    for (std::size_t i=0;i<capture.atoms.size();++i) if (capture.atoms[i].local_index==local_index) removed=i;
    if (removed==capture.atoms.size() || capture.atoms[removed].schedule.incarnation!=incarnation ||
        capture.atoms[removed].payload!=payload) return Outcome::Stale;
    // Children retain this exact local frame and occupied atom coordinates.
    // Their geometry is a strict subset, including at a terrain contact; no
    // empty halo is needed to remove an authenticated occupied unit square.
    const auto cs=std::cos(expected.rotation),sn=std::sin(expected.rotation);
    double minx=expected.x,maxx=expected.x,miny=expected.y,maxy=expected.y;
    for (const auto& point:std::array<std::pair<double,double>,4>{{{0,0},{double(capture.bounds.width),0},
            {0,double(capture.bounds.height)},{double(capture.bounds.width),double(capture.bounds.height)}}}) {
        const auto x=expected.x+cs*point.first-sn*point.second;
        const auto y=expected.y+sn*point.first+cs*point.second;
        minx=std::min(minx,x);maxx=std::max(maxx,x);miny=std::min(miny,y);maxy=std::max(maxy,y);
    }
    const auto bounds=config_.world_bounds;
    if (!microfragment_detail::finite(expected) || minx<bounds.x+2 || miny<bounds.y+2 ||
        maxx>bounds.x+bounds.width-2 || maxy>bounds.y+bounds.height-2) return Outcome::NotResident;
    std::array<std::uint8_t,kMicrofragmentAtoms> label{};
    label[removed]=255;std::uint8_t components=0;
    std::array<std::size_t,kMicrofragmentAtoms> queue{};
    for (std::size_t seed=0;seed<capture.atoms.size();++seed) if (!label[seed]) {
        if (++components>2) return Outcome::Unsupported;
        std::size_t begin=0,end=1;queue[0]=seed;label[seed]=components;
        while (begin<end) {
            const auto at=queue[begin++];const auto index=capture.atoms[at].local_index;
            const auto x=index%capture.bounds.width,y=index/capture.bounds.width;
            for (std::size_t i=0;i<capture.atoms.size();++i) if (!label[i]) {
                const auto other=capture.atoms[i].local_index;
                const auto dx=std::abs(std::int64_t(x)-other%capture.bounds.width);
                const auto dy=std::abs(std::int64_t(y)-other/capture.bounds.width);
                if (dx+dy==1) {label[i]=components;queue[end++]=i;}
            }
        }
    }
    if (components!=2) return Outcome::Unsupported;
    MicrofragmentSplitBarrier candidate;
    auto& plan=candidate.plan;plan.stage=MicrofragmentSplitStage::Prepared;
    plan.transaction=next_transaction_;plan.source_slot=slot;plan.source=expected;plan.removed=capture.atoms[removed];
    plan.completed_native_tick=world_->completed_tick_index();
    candidate.composition=accepted_composition_;
    candidate.watch_incarnation=world_->object_shard_mutations_->incarnation();
    candidate.watch_revision=world_->object_shard_mutations_->revision();
    candidate.full_count=static_cast<std::uint32_t>(full.size());candidate.compact_count=static_cast<std::uint32_t>(compact.size());
    for (std::size_t i=0;i<full.size();++i) {
        candidate.full[i]=full[i];const auto* shard=registry_.find(full[i].shard);
        if (!shard) return Outcome::Stale;
        candidate.full_payload[i]=shard->payload_digest();
        for (std::size_t j=0;j<i;++j) if (full[j].shard==full[i].shard) return Outcome::Invalid;
    }
    for (std::size_t i=0;i<compact.size();++i) {
        candidate.compact[i]=compact[i];
        for (std::size_t j=0;j<i;++j) if (compact[j].resource==compact[i].resource) return Outcome::Invalid;
    }
    try {
        for (std::size_t child=0;child<2;++child) {
            auto& destination=plan.children[child];auto& captured=destination.capture;
            captured=capture;captured.atoms.clear();captured.atoms.reserve(capture.atoms.size()-1);
            captured.captured_tick=world_->completed_tick_index();captured.mass={};
            for (std::size_t i=0;i<capture.atoms.size();++i) if (label[i]==child+1) {
                const auto atom=capture.atoms[i];captured.atoms.push_back(atom);
                captured.mass.mass+=1.;captured.mass.com_x+=atom.local_index%captured.bounds.width+.5;
                captured.mass.com_y+=atom.local_index/captured.bounds.width+.5;
            }
            captured.component_root=captured.atoms.front().source_index+1;
            captured.component_digest=1469598103934665603ULL;hash_word(captured.component_digest,captured.component_root);
            captured.mass.com_x/=captured.mass.mass;captured.mass.com_y/=captured.mass.mass;
            for (const auto& atom:captured.atoms) {
                auto& hash=captured.component_digest;hash_word(hash,atom.source_index);hash_word(hash,atom.local_index);
                hash_word(hash,static_cast<std::uint16_t>(atom.payload.material));hash_word(hash,atom.payload.state_a);
                hash_word(hash,atom.payload.state_b);hash_word(hash,static_cast<std::uint16_t>(atom.payload.temperature));
                hash_word(hash,static_cast<std::uint8_t>(atom.role));hash_word(hash,atom.schedule.incarnation);
                hash_word(hash,atom.schedule.birth_tick);hash_word(hash,atom.schedule.next_due_tick);
                const auto dx=atom.local_index%captured.bounds.width+.5-captured.mass.com_x;
                const auto dy=atom.local_index/captured.bounds.width+.5-captured.mass.com_y;
                captured.mass.inertia+=dx*dx+dy*dy+1./6.;
            }
            std::array<Rect,kMicrofragmentShapes> shapes{};std::uint32_t count{};
            const auto covered=microfragment_detail::row_run_cover(captured,shapes,count);
            if (covered!=Outcome::Accepted) return covered;
            auto& token=destination.reservation;token.destination=FragmentDestination::Microfragment;
            token.source=captured.source;token.transaction=next_transaction_+1+child;
            token.generation=registry_.fragment_hold_generation_+1+child;token.world_incarnation=world_incarnation_;
            token.captured_tick=captured.captured_tick;token.payload_digest=captured.payload_digest;
            token.component_digest=captured.component_digest;token.geometry_revision=captured.geometry_revision;
            token.occupancy_revision=accepted_composition_.revision;token.occupancy_world_token=accepted_composition_.world_token;
            token.reserved_atoms=static_cast<std::uint32_t>(captured.atoms.size());token.micro_slot=free_slots[child];
            auto& pose=destination.proposed;pose=expected;pose.resource.resource_id=0;
            pose.resource.destination_generation=token.generation;pose.transaction=token.transaction;
            pose.reservation_generation=token.generation;pose.component_digest=captured.component_digest;
            pose.geometry_revision=kMicrofragmentGeometryRevision;pose.pose_serial=1;pose.sleeping=false;
            pose.completed_tick=plan.completed_native_tick;
            const auto dx=captured.mass.com_x-capture.mass.com_x;
            const auto dy=captured.mass.com_y-capture.mass.com_y;
            pose.vx-=expected.angular_velocity*(sn*dx+cs*dy);
            pose.vy+=expected.angular_velocity*(cs*dx-sn*dy);
            micro_slot_occupancy_[free_slots[child]].reserve(kMicrofragmentAtoms*9U);
        }
    } catch (const std::bad_alloc&) { return Outcome::Capacity; }
    micro_split_=std::move(candidate);
    if (!microfragment_split_owners_current() || !world_->transient_composition_current(accepted_composition_)) {
        micro_split_={};return Outcome::Stale;
    }
    next_transaction_+=3;registry_.fragment_hold_generation_+=2;
    return Outcome::Accepted;
}

Outcome Coordinator::cancel_microfragment_split(std::uint64_t transaction) noexcept {
    if (micro_split_.plan.transaction!=transaction || micro_split_.plan.stage!=MicrofragmentSplitStage::Prepared)
        return Outcome::Stale;
    micro_split_={};return Outcome::Cancelled;
}

Outcome Coordinator::freeze_microfragment_split(std::uint64_t transaction) noexcept {
    if (micro_split_.plan.transaction!=transaction || micro_split_.plan.stage!=MicrofragmentSplitStage::Prepared)
        return Outcome::Stale;
    if (!microfragment_split_owners_current() || !world_->transient_composition_current(micro_split_.composition))
        return Outcome::Stale;
    micro_split_.plan.stage=MicrofragmentSplitStage::Frozen;return Outcome::Accepted;
}

Outcome Coordinator::commit_microfragment_split(std::uint64_t transaction,
        std::span<const MicrofragmentInstallation> installed) {
    auto& plan=micro_split_.plan;
    if (plan.transaction!=transaction || plan.stage!=MicrofragmentSplitStage::Frozen || installed.size()!=2)
        return Outcome::Stale;
    if (!microfragment_split_owners_current() || !world_->transient_composition_current(micro_split_.composition))
        return Outcome::Stale;
    const auto domain=microfragment_domain();if (domain!=Outcome::Accepted) return domain;
    for (std::size_t i=0;i<2;++i) {
        const auto& child=plan.children[i];const auto& got=installed[i];const auto& pose=got.observation;
        const auto& wanted=child.proposed;
        if (got.reservation!=child.reservation || !microfragment_detail::canonical_geometry(child.capture,got) ||
            !pose.resource.resource_id || pose.resource.resource_id==plan.source.resource.resource_id ||
            pose.resource.space_id!=wanted.resource.space_id || pose.resource.owner_generation!=wanted.resource.owner_generation ||
            pose.resource.destination_generation!=wanted.resource.destination_generation ||
            pose.transaction!=wanted.transaction || pose.reservation_generation!=wanted.reservation_generation ||
            pose.component_digest!=wanted.component_digest || pose.geometry_revision!=wanted.geometry_revision ||
            pose.completed_tick!=wanted.completed_tick || pose.physics_step!=wanted.physics_step ||
            !pose.pose_serial || pose.sleeping || !microfragment_detail::finite(pose) ||
            pose.x!=wanted.x || pose.y!=wanted.y || pose.rotation!=wanted.rotation ||
            !microfragment_detail::close(pose.vx,wanted.vx) || !microfragment_detail::close(pose.vy,wanted.vy) ||
            !microfragment_detail::close(pose.angular_velocity,wanted.angular_velocity)) return Outcome::Stale;
        if (i && installed[0].observation.resource.resource_id==pose.resource.resource_id) return Outcome::Invalid;
        for (const auto& prior:registry_.microfragments_) if (prior.active &&
            prior.observation.resource.resource_id==pose.resource.resource_id) return Outcome::Invalid;
    }
    for (std::size_t i=0;i<2;++i) {
        const auto& child=plan.children[i];
        const auto projected=build_microfragment_mask(child.capture,installed[i].observation,child.reservation.micro_slot);
        if (projected!=Outcome::Accepted) {
            for (const auto& value:plan.children) micro_slot_occupancy_[value.reservation.micro_slot].clear();
            return projected;
        }
    }
    // Check the completed occupancy witness before withdrawing the old mask.
    // Even a subcell transform change that expands its raster is refused; no
    // new cell, World payload, foreign mask or protected claim is displaced.
    const auto& prior=micro_slot_occupancy_[plan.source_slot];
    for (const auto& child:plan.children) for (const auto& cell:micro_slot_occupancy_[child.reservation.micro_slot]) {
        const auto found=std::lower_bound(prior.begin(),prior.end(),std::pair{cell.y,cell.x},
            [](const auto& value,const auto& key){return std::pair{value.y,value.x}<key;});
        if (found==prior.end() || found->x!=cell.x || found->y!=cell.y) {
            for (const auto& value:plan.children) micro_slot_occupancy_[value.reservation.micro_slot].clear();
            return Outcome::DestinationUnavailable;
        }
    }
    micro_slot_occupancy_[plan.source_slot].clear();
    const auto composed=rebuild_mask(false);
    if (composed!=Outcome::Accepted) {
        if (composed==Outcome::Quarantined) {plan.stage=MicrofragmentSplitStage::Quarantined;quarantined_=true;}
        else {
            for (const auto& child:plan.children) micro_slot_occupancy_[child.reservation.micro_slot].clear();
            (void)build_microfragment_mask(registry_.microfragments_[plan.source_slot].capture,plan.source,plan.source_slot);
            (void)merge_microfragment_occupancy();
        }
        return composed;
    }
    // No allocation or failure follows accepted occupancy. Exact material moves
    // into the two Registry slots; the explicitly erased atom is one sink.
    for (std::size_t i=0;i<2;++i) {
        auto& child=plan.children[i];auto& destination=registry_.microfragments_[child.reservation.micro_slot];
        destination={};destination.capture=std::move(child.capture);destination.installed=installed[i];
        destination.observation=installed[i].observation;destination.completed_native_tick=plan.completed_native_tick;
        destination.last_completed_physics_step=plan.source.physics_step;destination.active=true;
    }
    auto& original=registry_.microfragments_[plan.source_slot];original={};original.retirement_pending=true;
    ++accounting_.authored_destroyed[static_cast<std::uint16_t>(plan.removed.payload.material)];
    plan.stage=MicrofragmentSplitStage::Credited;return Outcome::Accepted;
}

Outcome Coordinator::acknowledge_microfragment_split(std::uint64_t transaction,
        const MicrofragmentResource& retired_source,bool surviving_peers_awake) noexcept {
    auto& plan=micro_split_.plan;
    if (plan.transaction!=transaction || plan.stage!=MicrofragmentSplitStage::Credited ||
        retired_source!=plan.source.resource || !world_ || world_->is_tick_in_progress() ||
        world_->completed_tick_index()!=plan.completed_native_tick) return Outcome::Stale;
    for (const auto& child:plan.children) {
        const auto& micro=registry_.microfragments_[child.reservation.micro_slot];
        if (!micro.active || micro.quarantined || micro.installed.reservation!=child.reservation ||
            micro.completed_native_tick!=plan.completed_native_tick || micro.segments_since_tick) return Outcome::Stale;
    }
    std::array<BodyView*,OwnerReadback::kBodySlots> full{};
    std::array<MicrofragmentCustody*,kMicrofragmentSlots> compact{};
    std::uint32_t compact_count=0;
    if (surviving_peers_awake) {
        if (std::count_if(bodies_.begin(),bodies_.end(),[](const auto& value){return value.has_body;})!=micro_split_.full_count ||
            registry_.microfragment_count()!=micro_split_.compact_count+1) return Outcome::Stale;
        for (std::uint32_t i=0;i<micro_split_.full_count;++i) {
            const auto& before=micro_split_.full[i];auto* current=body(before.shard);
            const auto* shard=registry_.find(before.shard);
            if (!current || !current->has_body || current->geometry_pending || current->pose!=before ||
                !shard || shard->geometry_dirty() || shard->payload_digest()!=micro_split_.full_payload[i])
                return Outcome::Stale;
            full[i]=current;
        }
        for (std::uint32_t i=0;i<micro_split_.compact_count;++i) {
            const auto& before=micro_split_.compact[i];
            if (before.resource==plan.source.resource) continue;
            MicrofragmentCustody* found=nullptr;
            for (auto& current:registry_.microfragments_) if (current.active && current.observation==before)found=&current;
            if (!found || found->quarantined || found->retirement_pending || found->world_credited_atoms ||
                found->completed_native_tick!=plan.completed_native_tick || found->segments_since_tick) return Outcome::Stale;
            compact[compact_count++]=found;
        }
        // Actual selected-server wake is authenticated by the Main bridge.
        // Only this retained transaction can mirror the zero-time sleep change;
        // every unchanged peer witness is checked before the first mutation.
        for (std::uint32_t i=0;i<micro_split_.full_count;++i)full[i]->pose.sleeping=false;
        for (std::uint32_t i=0;i<compact_count;++i)compact[i]->observation.sleeping=false;
    }
    registry_.microfragments_[plan.source_slot].retirement_pending=false;
    plan.stage=MicrofragmentSplitStage::Complete;return Outcome::Accepted;
}
