// Small detached completed observations for opt-in scene policy. This does not
// copy material/claim populations, compose occupancy, or grant retirement.
if(operation=="compact_frontier") {
    if((object_shard_m5_&&object_shard_m5_->pending())||proof.paused||proof.quarantined||
        proof.promotion_pending||proof.truncated||!proof.world_available)
        return refuse("compact_frontier_completed_owner_required");
    Array rows;const auto slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];Dictionary row;
        row["slot"]=int(slot);row["active"]=micro.active;
        if(micro.active) {
            const auto& observation=micro.observation;
            if(!object_shard_m5_||micro.quarantined||micro.retirement_pending||micro.world_credited_atoms||
                micro.completed_native_tick!=proof.tick||micro.segments_since_tick||
                micro.last_completed_physics_step!=mechanical_.physics_step||
                observation.physics_step!=micro.last_completed_physics_step||
                observation.completed_tick>proof.tick||proof.tick-observation.completed_tick>1||
                observation.resource.owner_generation!=generation)
                return refuse("compact_frontier_mixed_or_pending_cohort");
            const auto& resource=object_shard_m5_->micro_resources[slot];
            if(!resource.resource.is_valid()||resource.resource.get_id()!=observation.resource.resource_id||
                resource.destination_generation!=observation.resource.destination_generation||
                resource.transaction!=observation.transaction)
                return refuse("compact_frontier_resource_identity");
            row["completed_native_tick"]=number(micro.completed_native_tick);
            row["observation"]=micro_observation(observation);
            row["eligible_payload"]=os::microfragment_detail::eligible(micro.capture);
            row["atom_count"]=int(micro.inventory().size());
        }
        rows.push_back(row);
    }
    Dictionary result;result["schema"]="cybersand.m5.compact-frontier.v1";
    result["ok"]=true;result["accepted"]=true;result["owns_material"]=false;
    result["world_identity"]=number(world_->material_audition_world_id());
    result["world_incarnation"]=number(proof.world_incarnation);
    result["owner_generation"]=number(generation);result["completed_tick"]=number(proof.tick);
    result["physics_step"]=number(mechanical_.physics_step);result["slots"]=rows;
    result["admission_granted"]=false;
    result["scope"]="existing Registry completed cohort; mechanical observation precedes native completion by at most one tick; actual retirement must revalidate";
    return result;
}
