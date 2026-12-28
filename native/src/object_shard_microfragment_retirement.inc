// Included by object_shard_coordinator.cpp. The existing Registry retains the
// uncredited suffix; no second material owner, new World or physical clock.
MicrofragmentSupportObservation Coordinator::inspect_microfragment_support(std::uint32_t slot,
        std::int64_t x,std::int64_t y) const noexcept {
    MicrofragmentSupportObservation out;out.x=x;out.y=y;
    if (!attached_ || !world_ || slot>=kMicrofragmentSlots) return out;
    out.valid=true;out.retiring_occupancy_id=microfragment_body_id(slot);
    out.composition_current=world_->transient_composition_current(accepted_composition_);
    out.resident=resident(x,y);
    if (!out.resident) return out;
    out.payload=inspect_world(x,y);out.hard=MaterialRules::is_hard_surface(out.payload.material);
    out.occupancy_id=world_->transient_obstacle_at(x,y);
    const auto found=std::lower_bound(immutable_occupancy_.begin(),immutable_occupancy_.end(),std::pair{y,x},
        [](const auto& cell,const auto& key){return std::pair{cell.y,cell.x}<key;});
    out.immutable=found!=immutable_occupancy_.end() && found->x==x && found->y==y;
    const auto bounds=config_.world_bounds;
    const auto wi=static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x);
    if (wi>=proposed_mask_.size()) {out.valid=false;return out;}
    // This raw full-body raster precedes compact/immutable composition priority.
    // A full-body corner hidden by the retiring slot's mask must still refuse.
    out.full=proposed_mask_[wi]!=0 || owned_material_at(x,y);
    for (std::uint32_t other=0;other<kMicrofragmentSlots;++other) if (other!=slot)
        for (const auto& cell:micro_slot_occupancy_[other])
            if (cell.x==x && cell.y==y) out.other_compact=true;
    out.pending=pending_conflict({x,y,1,1});
    return out;
}

Outcome Coordinator::prepare_microfragment_retirement(std::uint32_t slot,
        std::uint64_t destination_generation,MicrofragmentRetirementReservation& result) {
    result={};
    if (!attached_ || !world_) return Outcome::Unsupported;
    if (slot>=kMicrofragmentSlots) return Outcome::Invalid;
    if (paused() || owner_tick_admitted_ || world_->is_tick_in_progress()) return Outcome::Busy;
    if (world_->has_failed() || world_->object_shard_mutations_->exhausted()) return Outcome::Quarantined;
    auto& micro=registry_.microfragments_[slot];const auto& observation=micro.observation;
    if (!micro.active || micro.quarantined || micro.world_credited_atoms || micro.retirement_pending ||
        observation.resource.destination_generation!=destination_generation ||
        micro.completed_native_tick!=world_->completed_tick_index() || micro.segments_since_tick ||
        micro.last_completed_physics_step!=observation.physics_step) return Outcome::Stale;
    if (!microfragment_detail::eligible(micro.capture) || !microfragment_detail::finite(observation) ||
        !observation.sleeping || observation.vx!=0. || observation.vy!=0. || observation.angular_velocity!=0.)
        return Outcome::Unsupported;
    if (!world_->transient_composition_current(accepted_composition_)) return Outcome::Stale;
    if (next_transaction_==UINT64_MAX) return Outcome::GenerationExhausted;
    const auto bounds=config_.world_bounds;
    if (observation.x<bounds.x-65536. || observation.x>bounds.x+bounds.width+65536. ||
        observation.y<bounds.y-65536. || observation.y>bounds.y+bounds.height+65536.) return Outcome::NotResident;
    // Narrow declared projection: ambient RedBrick, near-zero angle and at
    // most 0.05 cell displacement at ANY occupied unit-square corner.
    const auto angle=std::remainder(observation.rotation,6.283185307179586);
    if (std::abs(angle)>0.005) return Outcome::Unsupported;
    const auto px=static_cast<std::int64_t>(std::llround(observation.x));
    const auto py=static_cast<std::int64_t>(std::llround(observation.y));
    const auto cs=std::cos(angle),sn=std::sin(angle);
    double maximum_residual=0.;
    for (const auto& atom:micro.capture.atoms) {
        const auto lx=static_cast<double>(atom.local_index%micro.capture.bounds.width);
        const auto ly=static_cast<double>(atom.local_index/micro.capture.bounds.width);
        for (const auto dx:{0.,1.}) for (const auto dy:{0.,1.})
            maximum_residual=std::max(maximum_residual,contact::magnitude(
                observation.x+cs*(lx+dx)-sn*(ly+dy)-(px+lx+dx),
                observation.y+sn*(lx+dx)+cs*(ly+dy)-(py+ly+dy)));
    }
    if (maximum_residual>kMicrofragmentRetirementMaxResidual) return Outcome::Unsupported;
    const auto& ledger=world_->quantity_ledger();std::uint64_t hard=0;
    for (std::size_t m=1;m<kQuantityMaterialSlots;++m)
        if (MaterialRules::is_hard_surface(static_cast<Material>(m))) hard+=ledger.material_cells[m];
    if (hard>32768 || micro.capture.atoms.size()>32768-hard) return Outcome::Capacity;
    MicrofragmentRetirementBarrier prepared;
    prepared.reservation={slot,next_transaction_,world_->completed_tick_index(),
        world_->object_shard_mutations_->incarnation(),world_material_revision(),
        world_->stored_mutation_frontier().watch_generation,micro.capture.component_digest,
        observation,px,py,maximum_residual};
    prepared.composition=accepted_composition_;prepared.credited_watch_revision=world_material_revision();
    try {
        prepared.targets.reserve(micro.capture.atoms.size());prepared.terrain.reserve(terrain_.size());
        for (const auto& atom:micro.capture.atoms) {
            const auto x=px+atom.local_index%micro.capture.bounds.width;
            const auto y=py+atom.local_index/micro.capture.bounds.width;
            if (!resident(x,y)) return Outcome::NotResident;
            if (pending_conflict({x,y,1,1})) return Outcome::PendingEvent;
            const auto occupancy=inspect_microfragment_support(slot,x,y);
            if (!occupancy.valid || !occupancy.composition_current ||
                occupancy.payload.material!=Material::Empty || occupancy.immutable || occupancy.full || occupancy.other_compact ||
                (occupancy.occupancy_id && occupancy.occupancy_id!=occupancy.retiring_occupancy_id))
                return Outcome::DestinationUnavailable;
            prepared.targets.push_back({x,y,world_witness(x,y)});
        }
        // All exposed lower edges must already rest on native hard matter.
        // Full/compact supports may move; they cannot authorize fixed terrain.
        for (const auto& target:prepared.targets) {
            const bool internal=std::any_of(prepared.targets.begin(),prepared.targets.end(),[&](const auto& other) {
                return other.x==target.x && other.y==target.y+1;
            });
            if (internal) continue;
            const auto support=inspect_microfragment_support(slot,target.x,target.y+1);
            // A bounded resting corner may conservatively rasterize into its
            // native hard support. Only this retiring slot's derived mask is
            // exempt; every independent foreign owner remains a refusal.
            if (!support.valid || !support.composition_current || !support.resident || !support.hard ||
                support.immutable || support.full || support.other_compact || support.pending ||
                (support.occupancy_id && support.occupancy_id!=support.retiring_occupancy_id))
                return Outcome::Unsupported;
        }
    } catch (const std::bad_alloc&) {return Outcome::Capacity;}
    prepared.stage=MicrofragmentRetirementStage::Reserved;
    result=prepared.reservation;micro_retirement_=std::move(prepared);
    micro.retirement_pending=true;++next_transaction_;
    return Outcome::Accepted;
}

Outcome Coordinator::cancel_microfragment_retirement(const MicrofragmentRetirementReservation& reservation) noexcept {
    if (micro_retirement_.reservation!=reservation || reservation.slot>=kMicrofragmentSlots) return Outcome::Stale;
    auto& micro=registry_.microfragments_[reservation.slot];
    if (micro_retirement_.stage!=MicrofragmentRetirementStage::Reserved || micro.world_credited_atoms)
        return Outcome::Fenced;
    micro.retirement_pending=false;micro_retirement_={};return Outcome::Cancelled;
}

std::span<const TerrainReceipt> Coordinator::microfragment_retirement_terrain() const noexcept {
    return micro_retirement_.terrain;
}

Outcome Coordinator::advance_microfragment_retirement(const MicrofragmentRetirementReservation& reservation,
        std::uint32_t expected_credited,std::uint32_t max_additional,MicrofragmentRetirementProgress& progress) {
    progress={};auto& retirement=micro_retirement_;using Stage=MicrofragmentRetirementStage;
    if (retirement.reservation!=reservation || !reservation.transaction || reservation.slot>=kMicrofragmentSlots)
        return Outcome::Stale;
    auto& micro=registry_.microfragments_[reservation.slot];
    const auto total=static_cast<std::uint32_t>(retirement.targets.size());
    const auto prefix=[&]() {return retirement.stage==Stage::Retired ? total : micro.world_credited_atoms;};
    progress.transaction=reservation.transaction;progress.completed_tick=reservation.completed_tick;
    progress.credited_before=prefix();progress.total_atoms=total;
    const auto report=[&](Outcome outcome) {
        progress.credited_after=prefix();progress.stage=retirement.stage;
        progress.watch_revision=world_ ? world_material_revision() : retirement.credited_watch_revision;
        return outcome;
    };
    if (retirement.stage==Stage::Quarantined || quarantined_) return report(Outcome::Quarantined);
    if (expected_credited!=prefix()) return report(Outcome::Stale);
    if (!max_additional) return report(Outcome::Invalid);
    if (retirement.stage==Stage::WorldCommitted || retirement.stage==Stage::TerrainInstalled || retirement.stage==Stage::Retired) {
        if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
            world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
            world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
            world_material_revision()!=retirement.credited_watch_revision ||
            (retirement.stage==Stage::Retired ? micro.active :
                (!micro.active || !micro.retirement_pending || micro.observation!=reservation.source)))
            return report(Outcome::Stale);
        return report(Outcome::Accepted);
    }
    if ((retirement.stage!=Stage::Reserved && retirement.stage!=Stage::PartiallyCommitted) ||
        !micro.active || !micro.retirement_pending || micro.observation!=reservation.source ||
        micro.capture.component_digest!=reservation.component_digest || total!=micro.capture.atoms.size() ||
        prefix()>total || !world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=retirement.credited_watch_revision ||
        !world_->transient_composition_current(retirement.composition)) return report(Outcome::Stale);
    const auto immutable_conflict=[&](std::int64_t x,std::int64_t y) {
        const auto found=std::lower_bound(immutable_occupancy_.begin(),immutable_occupancy_.end(),std::pair{y,x},
            [](const auto& cell,const auto& key){return std::pair{cell.y,cell.x}<key;});
        return found!=immutable_occupancy_.end() && found->x==x && found->y==y;
    };
    for (std::size_t i=0;i<retirement.targets.size();++i) {
        const auto& target=retirement.targets[i];
        if (world_witness(target.x,target.y)!=target.witness) return report(Outcome::Stale);
        const auto actual=inspect_world(target.x,target.y);
        if (i<prefix()) {if (actual!=micro.capture.atoms[i].payload) return report(Outcome::Stale);}
        else if (actual.material!=Material::Empty) return report(Outcome::DestinationUnavailable);
        const auto obstacle=world_->transient_obstacle_at(target.x,target.y);
        if (immutable_conflict(target.x,target.y) || owned_material_at(target.x,target.y) ||
            (obstacle && obstacle!=microfragment_body_id(reservation.slot))) return report(Outcome::DestinationUnavailable);
    }
    const auto remaining=total-prefix();
    if (!world_->object_shard_mutations_->can_observe(2ULL*remaining,remaining)) return report(Outcome::GenerationExhausted);
    const auto quarantine_retirement=[&]() {
        retirement.stage=Stage::Quarantined;micro.quarantined=true;quarantined_=true;
        retirement.credited_watch_revision=world_material_revision();return report(Outcome::Quarantined);
    };
    if (retirement.stage==Stage::Reserved) {
        // Only the frozen resource's derived zero-material mask is removed.
        // All material, slot and physical custody remain held until receipts.
        try {
            micro_slot_occupancy_[reservation.slot].clear();
            if (rebuild_mask(false)!=Outcome::Accepted) return quarantine_retirement();
            retirement.composition=accepted_composition_;
        } catch (...) {return quarantine_retirement();}
    }
    const auto stop=prefix()+std::min(max_additional,remaining);
    for (auto at=prefix();at<stop;++at) {
        auto& target=retirement.targets[at];const auto payload=micro.capture.atoms[at].payload;
        bool returned=false;
        try {returned=world_->write_cell(target.x,target.y,payload.material,payload.state_a,payload.state_b,nullptr,false);}
        catch (...) {
            const auto actual=inspect_world(target.x,target.y);
            if (actual.material==payload.material && actual.state_a==payload.state_a && actual.state_b==payload.state_b) {
                ++micro.world_credited_atoms;++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
            }
            return quarantine_retirement();
        }
        if (!returned) {
            const auto actual=inspect_world(target.x,target.y);
            if (actual.material==payload.material && actual.state_a==payload.state_a && actual.state_b==payload.state_b) {
                ++micro.world_credited_atoms;++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
            }
            return quarantine_retirement();
        }
        // No allocation or fallible operation lies between known material
        // credit and source debit. The Registry retains only the exact suffix.
        ++micro.world_credited_atoms;++accounting_.emitted[static_cast<std::uint16_t>(payload.material)];
        retirement.stage=Stage::PartiallyCommitted;
        try {world_->set_temperature(target.x,target.y,payload.temperature);}
        catch (...) {return quarantine_retirement();}
        if (inspect_world(target.x,target.y)!=payload) return quarantine_retirement();
        target.witness=world_witness(target.x,target.y);retirement.credited_watch_revision=world_material_revision();
    }
    if (prefix()<total) return report(Outcome::Accepted);
    try {
        rebuild_terrain();
        const auto bounds=config_.world_bounds;const auto columns=(bounds.width+63U)/64U;
        for (const auto& target:retirement.targets) {
            const auto tile=static_cast<std::uint32_t>((target.y-bounds.y)/64)*columns+
                static_cast<std::uint32_t>((target.x-bounds.x)/64);
            const auto receipt=terrain_[tile].identity;
            if (std::find(retirement.terrain.begin(),retirement.terrain.end(),receipt)==retirement.terrain.end())
                retirement.terrain.push_back(receipt);
        }
        std::sort(retirement.terrain.begin(),retirement.terrain.end(),[](const auto& a,const auto& b){return a.id<b.id;});
    } catch (...) {return quarantine_retirement();}
    retirement.credited_watch_revision=world_material_revision();retirement.stage=Stage::WorldCommitted;
    return report(Outcome::Accepted);
}

Outcome Coordinator::acknowledge_microfragment_retirement_terrain(const MicrofragmentRetirementReservation& reservation,
        std::span<const TerrainReceipt> installed) {
    auto& retirement=micro_retirement_;using Stage=MicrofragmentRetirementStage;
    if (retirement.reservation!=reservation || !reservation.transaction || reservation.slot>=kMicrofragmentSlots ||
        installed.size()!=retirement.terrain.size() ||
        !std::equal(installed.begin(),installed.end(),retirement.terrain.begin())) return Outcome::Stale;
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=retirement.credited_watch_revision) return Outcome::Stale;
    if (retirement.stage==Stage::TerrainInstalled) return Outcome::Accepted;
    const auto& micro=registry_.microfragments_[reservation.slot];
    if (retirement.stage!=Stage::WorldCommitted || !micro.active || !micro.retirement_pending ||
        !micro.inventory().empty() || micro.observation!=reservation.source || !world_ ||
        world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=retirement.credited_watch_revision) return Outcome::Stale;
    retirement.stage=Stage::TerrainInstalled;return Outcome::Accepted;
}

Outcome Coordinator::acknowledge_microfragment_retirement(const MicrofragmentRetirementReservation& reservation,
        const MicrofragmentResource& retired_resource) {
    auto& retirement=micro_retirement_;using Stage=MicrofragmentRetirementStage;
    if (retirement.reservation!=reservation || !reservation.transaction || reservation.slot>=kMicrofragmentSlots ||
        retired_resource!=reservation.source.resource) return Outcome::Stale;
    auto& micro=registry_.microfragments_[reservation.slot];
    if (!world_ || world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=retirement.credited_watch_revision) return Outcome::Stale;
    if (retirement.stage==Stage::Retired) return micro.active ? Outcome::Stale : Outcome::Accepted;
    if (retirement.stage!=Stage::TerrainInstalled || !micro.active || !micro.retirement_pending ||
        micro.observation.resource!=retired_resource || !micro.inventory().empty() || !world_ ||
        world_->has_failed() || world_->is_tick_in_progress() || owner_tick_admitted_ ||
        world_->completed_tick_index()!=reservation.completed_tick ||
        world_->stored_mutation_frontier().watch_generation!=reservation.watch_generation ||
        world_->object_shard_mutations_->incarnation()!=reservation.watch_incarnation ||
        world_material_revision()!=retirement.credited_watch_revision) return Outcome::Stale;
    // The selected native owner has already freed THIS observed resource.
    // Only this final receipt makes the authoritative slot reusable.
    micro={};retirement.stage=Stage::Retired;return Outcome::Accepted;
}
