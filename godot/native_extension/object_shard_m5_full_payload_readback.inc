// Explicit diagnostic observation of existing full-owned material schedules.
// This operation prepares no destination and confers no mutation permission.
if(operation=="inspect_full_payload") {
    if((object_shard_m5_&&object_shard_m5_->pending())||proof.paused||proof.quarantined||
        proof.promotion_pending||proof.truncated||!proof.world_available)
        return refuse("full_payload_completed_frontier_required");
    std::uint64_t id{},source_generation{};
    if(!mechanical_interval_detail::integer(identity,"id",id,true)||
        !mechanical_interval_detail::integer(identity,"generation",source_generation,true))
        return refuse("full_payload_source_identity_required");
    const os::Handle handle{proof.session,id,source_generation};
    const auto* source=c.registry().find(handle);
    if(!source||!source->owns_inventory()||source->phase()!=os::Phase::Active||source->area()>16384||
        source->geometry_dirty()||source->applied_physics_revision()!=source->geometry().revision)
        return refuse("full_payload_active_source_required");
    const os::BodyView* completed=nullptr;
    for(std::size_t at=0;at<proof.copied_count;++at)if(proof.bodies[at].shard==handle) {
        if(completed)return refuse("full_payload_duplicate_body_observation");
        completed=&proof.bodies[at];
    }
    auto* actual=Object::cast_to<RigidBody2D>(source_body);
    if(!completed||!completed->has_body||completed->geometry_pending||
        completed->pose.geometry_revision!=source->applied_physics_revision()||
        completed->pose.body_generation!=completed->body_generation||!actual||
        !actual->is_inside_tree()||actual->get_world_2d().is_null())
        return refuse("full_payload_actual_completed_body_required");
    const RID space=actual->get_world_2d()->get_space();
    if(object_shard_m5_&&object_shard_m5_->space.is_valid()&&space!=object_shard_m5_->space)
        return refuse("full_payload_actual_owner_space_required");
    const auto physical=body(actual,*source,completed->pose,false,space);
    if(!bool(physical.get("verified",false)))return refuse("full_payload_actual_geometry_readback");
    const auto bounds=source->bounds();Dictionary result;
    result["schema"]="cybersand.m5.full-payload-observation.v1";
    result["ok"]=true;result["accepted"]=true;result["owns_material"]=false;
    result["source"]=inventory(*source);result["physical"]=physical;
    result["bounds"]=values({double(bounds.x),double(bounds.y),double(bounds.width),double(bounds.height)});
    result["completed_tick"]=number(proof.tick);result["physics_step"]=number(mechanical_.physics_step);
    result["world_identity"]=number(world_->material_audition_world_id());
    result["world_incarnation"]=number(proof.world_incarnation);result["owner_generation"]=number(generation);
    result["pose_serial"]=number(completed->pose.pose_serial);
    result["scope"]="detached actual full-owned atom schedules and completed physical observation; no transfer authority";
    return result;
}
