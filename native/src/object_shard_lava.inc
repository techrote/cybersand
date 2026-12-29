// Only the real World Lava kernel may offer these pre-movement opportunities.
// The owner adapter changes an eligible Wood payload, never Lava inventory,
// ordinary collision authority, heat transport or a physical body directly.
void Coordinator::begin_lava_tick() {
    auto& journal=*world_->object_shard_mutations_;
    journal.end_lava_tick();
    lava_owners_.fill({});
    if(world_->quantity_ledger().material_cells[static_cast<std::uint16_t>(Material::Lava)]==0)return;
    bool any=false;
    for(std::size_t slot=0;slot<bodies_.size();++slot) {
        const auto& b=bodies_[slot];const auto* shard=registry_.find(b.shard);
        if(!shard || !b.has_body || b.geometry_pending || !shard->chemistry_allowed() ||
            shard->geometry_dirty() || shard->geometry().revision!=shard->applied_physics_revision())continue;
        lava_owners_[slot]={b.shard,b.body_generation,shard->geometry().revision,
            shard->material_revision(),b.pose.pose_serial,true};
        any=true;
    }
    if(any)journal.begin_lava_tick(world_->completed_tick_index()+1,attached_ ? kFirstMutableBodyId : 1U);
}

void Coordinator::advance_lava() {
    auto& journal=*world_->object_shard_mutations_;
    const auto tick=world_->completed_tick_index();
    if(!journal.lava_tick_current(tick)) {journal.end_lava_tick();return;}
    struct Expire {MutationJournal& journal;~Expire(){journal.end_lava_tick();}} expire{journal};
    ScopedTime timing{metrics_.chemistry_ns};
    namespace chemistry=material_lifecycle;
    // Validate the entire original roster before the first payload mutation.
    // Later events in this same native tick can then ignite distinct cells of
    // one owner without treating our own earlier mutation as stale input.
    for(std::size_t slot=0;slot<bodies_.size();++slot) {
        auto& fence=lava_owners_[slot];const auto& b=bodies_[slot];
        const auto* shard=registry_.find(b.shard);
        fence.eligible=fence.eligible && shard && b.has_body && !b.geometry_pending &&
            shard->chemistry_allowed() && !shard->geometry_dirty() &&
            b.shard==fence.shard && b.body_generation==fence.body_generation &&
            b.pose.pose_serial==fence.pose_serial && shard->material_revision()==fence.material_revision &&
            shard->geometry().revision==fence.geometry_revision &&
            shard->applied_physics_revision()==fence.geometry_revision;
    }
    const auto wb=config_.world_bounds;
    // Source observations can only lie within one Moore cell of an installed
    // body's current bounds. Scan those clipped contact regions, not every
    // resident World cell. Overlapping regions are safe: take_lava is one-shot.
    for(std::size_t owner=0;owner<bodies_.size();++owner) {
        if(!lava_owners_[owner].eligible)continue;
        const auto& physical=bodies_[owner];const auto* domain=registry_.find(physical.shard);
        const auto bounds=domain->bounds();
        auto region=contact::transformed_bounds(contact::frame(contact_pose(physical.pose)),bounds.width,bounds.height);
        region.min_x-=1;region.min_y-=1;region.max_x+=1;region.max_y+=1;
        auto candidates=contact::grid_candidates(region);
        if(!candidates.valid)throw std::logic_error("installed Lava contact domain invalid");
        candidates.min_x=std::max(candidates.min_x,wb.x);
        candidates.min_y=std::max(candidates.min_y,wb.y);
        candidates.max_x=std::min(candidates.max_x,wb.x+wb.width-1);
        candidates.max_y=std::min(candidates.max_y,wb.y+wb.height-1);
        for(auto y=candidates.min_y;y<=candidates.max_y;++y) for(auto x=journal.next_lava(candidates.min_x,candidates.max_x+1,y);
                x<=candidates.max_x;x=journal.next_lava(x+1,candidates.max_x+1,y)) {
            const auto event=journal.take_lava(x,y,tick);if(!event)continue;
            const auto offset=chemistry::kNeighbours[event-1U];
            const auto tx=x+offset.x,ty=y+offset.y;
            if(!resident(tx,ty))continue;
            const auto mask=world_->transient_obstacle_at(tx,ty);
            if(!journal.lava_mask_candidate(mask,tick) || immutable_occupied(tx,ty) ||
                world_->stored_material(tx,ty)!=Material::Empty)continue;
            Shard* target=nullptr;std::size_t cell=0;bool ambiguous=false;
            for(std::size_t slot=0;slot<bodies_.size();++slot) {
                const auto& b=bodies_[slot];auto* shard=registry_.find(b.shard);
                if(!shard || !b.has_body)continue;
                const auto local=contact::to_local(contact::frame(contact_pose(b.pose)),
                    {static_cast<double>(tx)+.5,static_cast<double>(ty)+.5});
                const auto sb=shard->bounds();
                if(local.x<0 || local.y<0 || local.x>=sb.width || local.y>=sb.height)continue;
                const auto at=static_cast<std::size_t>(std::floor(local.y))*sb.width+
                    static_cast<std::size_t>(std::floor(local.x));
                if(!shard->occupied(at))continue;
                const auto expected=(attached_ ? kFirstMutableBodyId : 1U)+slot;
                if(target || !lava_owners_[slot].eligible || !shard->structural(at) || mask!=expected) {
                    ambiguous=true;break;
                }
                target=shard;cell=at;
            }
            if(!target || ambiguous)continue;
            const auto before=target->payload(cell);
            // Wood, and the Charred Timber it leaves, are the only combustible structures.
            // Products, Cargo, inert structures and true Wall keep their laws.
            if(!material_mechanical::shard_fuel(before.material))continue;
            // Lava lights dry or doused Wood outright and never restarts a burn.
            auto after=before;if(!after.state_b)after.state_b=material_lifecycle::fuel_profile(before.material).burn;
            if(after==before)continue;
            if(target->validate_cell_write(cell,after,Role::Structural,tick)!=Outcome::Accepted) {
                ++metrics_.refusals;continue;
            }
            if(target->set_cell(cell,after,Role::Structural,tick)!=Outcome::Accepted)
                throw std::logic_error("reserved Lava ignition refused");
            // World ignition marks the target updated in this tick. set_cell's
            // next-tick deadline gives the same single opportunity here; it does
            // not immediately spend a second Wood combustion step.
            ++accounting_.accepted_exposures;++accounting_.consumed_exposures;
            ++accounting_.external_ignitions;
        }
    }
}
