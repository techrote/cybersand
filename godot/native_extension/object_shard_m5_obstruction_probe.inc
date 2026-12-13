// Separately versioned experiment only: model one post-debit external blocker
// on one authenticated held atom's exact destination. Production authoring
// remains fenced while a transfer owns pending custody.
if(operation=="diagnostic_obstruction_observe_v3"||operation=="diagnostic_obstruction_edit_v3") {
    if(!diagnostic_fixture_ || s.phase!=Phase::Geometry || s.micro_destination ||
        c.registry().fragment_hold().stage!=os::FragmentHoldStage::Complete ||
        c.registry().fragment_hold().world_credited_atoms ||
        (s.debris&&s.debris->active())) return refuse("diagnostic_obstruction_held_fixture_required");
    std::uint64_t source_index{};
    if(!mechanical_interval_detail::integer(identity,"source_index",source_index) || source_index>UINT32_MAX)
        return refuse("diagnostic_obstruction_source_index");
    const auto& capture=s.candidate.capture;
    const auto found=std::find_if(capture.atoms.begin(),capture.atoms.end(),
        [&](const auto& atom){return atom.source_index==source_index;});
    const auto& pose=s.candidate.parent_pose;
    if(found==capture.atoms.end() || pose.rotation!=0 || pose.x!=std::floor(pose.x) || pose.y!=std::floor(pose.y))
        return refuse("diagnostic_obstruction_exact_destination_required");
    os::PoseSample current_pose{};bool current_found=false;
    const auto current=c.m4_owner_readback();
    for(std::size_t i=0;i<current.copied_count;++i) if(current.bodies[i].shard==s.reservation.source) {
        current_pose=current.bodies[i].pose;current_found=true;break;
    }
    if(!current_found || !bool(body(node,*parent,current_pose,true,s.space).get("verified",false)))
        return refuse("diagnostic_obstruction_frozen_source_required");
    const auto x=static_cast<std::int64_t>(pose.x)+source_index%capture.source_bounds.width;
    const auto y=static_cast<std::int64_t>(pose.y)+source_index/capture.source_bounds.width;
    if(world_->transient_obstacle_at(x,y)!=0) return refuse("diagnostic_obstruction_unoccupied_target_required");
    const auto initial=c.inspect_world(x,y);
    const auto witness=world_->stored_mutation_witness(x,y);
    if(!witness.available()) return refuse("diagnostic_obstruction_witness_unavailable");
    const auto held_count=c.registry().fragment_hold().inventory().size();
    const auto payload_digest=parent->payload_digest();
    const auto tick=world_->completed_tick_index();const auto physics_step=mechanical_.physics_step;
    const bool editing=operation=="diagnostic_obstruction_edit_v3";
    if(editing) {
        std::uint64_t expected{},material{},watch{},incarnation{},mutation{};
        if(!mechanical_interval_detail::integer(identity,"expected_material",expected) ||
            !mechanical_interval_detail::integer(identity,"material",material) ||
            !mechanical_interval_detail::integer(identity,"watch_generation",watch,true) ||
            !mechanical_interval_detail::integer(identity,"witness_incarnation",incarnation,true) ||
            !mechanical_interval_detail::integer(identity,"witness_revision",mutation,true) ||
            !((expected==0&&material==43)||(expected==43&&material==0)))
            return refuse("diagnostic_obstruction_bounded_edit_required");
        if(initial!=os::Payload{static_cast<cybersand::Material>(expected),0,0,200} ||
            witness!=cybersand::World::StoredMutationWitness{watch,incarnation,mutation})
            return refuse("diagnostic_obstruction_stale_target");
        const auto result=c.diagnostic_obstruction_edit_v3(s.reservation,static_cast<std::uint32_t>(source_index),
            witness,initial,{static_cast<cybersand::Material>(material),0,0,200});
        if(result.outcome!=os::Outcome::Accepted) return outcome(result.outcome);
        ++revision_;
        if(c.registry().fragment_hold().inventory().size()!=held_count || parent->payload_digest()!=payload_digest ||
            world_->completed_tick_index()!=tick || mechanical_.physics_step!=physics_step)
            return refuse("diagnostic_obstruction_custody_changed");
    }
    const auto after=c.inspect_world(x,y);const auto after_witness=world_->stored_mutation_witness(x,y);
    auto result=object_shard_m5_status();result["ok"]=true;result["accepted"]=true;
    result["schema"]="cybersand.objectshard.obstructed-deposition.v3";
    result["diagnostic_injection"]=editing;result["source_index"]=static_cast<std::int64_t>(source_index);
    result["position"]=values({static_cast<double>(x),static_cast<double>(y)});
    result["material_before"]=static_cast<int>(initial.material);result["material_after"]=static_cast<int>(after.material);
    result["watch_generation"]=static_cast<std::int64_t>(after_witness.watch_generation);
    result["witness_incarnation"]=static_cast<std::int64_t>(after_witness.incarnation);
    result["witness_revision"]=static_cast<std::int64_t>(after_witness.revision);
    result["native_tick"]=static_cast<std::int64_t>(tick);result["physics_step"]=static_cast<std::int64_t>(physics_step);
    result["exact_original_credit"]=false;result["production_authoring_fence_unchanged"]=true;
    return result;
}
