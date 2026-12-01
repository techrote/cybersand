Dictionary CyberAirframeLab::prepare_breakup(bool catastrophic) {
    auto plan=af::prepare_breakup(model_.snapshot(),generation_,{},catastrophic);
    Dictionary d;d["accepted"]=plan.accepted;d["reason"]=String(plan.reason.c_str());
    if(!plan.accepted){pending_.reset();return d;}
    pending_=plan;d["generation"]=int64_t(plan.generation);d["revision"]=int64_t(plan.revision);
    d["signature"]=String::num_uint64(plan.signature,16);d["required_bodies"]=int64_t(plan.required_bodies);
    d["required_rectangles"]=int64_t(plan.required_rectangles);d["required_colliders"]=int64_t(plan.required_rectangles);
    d["required_debris"]=int64_t(plan.required_debris);d["deferred_components"]=int64_t(plan.deferred_components);
    d["deferred_cells"]=int64_t(plan.deferred_cells);d["transfer_count"]=int64_t(plan.transfers.size());
    d["parent_after"]=properties(plan.parent_after);
    std::vector<uint16_t> retained;std::vector<bool> moved(model_.snapshot().cells.size(),false);
    for(const auto& transfer:plan.transfers) for(const auto& component:model_.snapshot().components)
        if(component.id==transfer.component_id) for(auto index:component.cells) moved[index]=true;
    for(const auto& c:model_.snapshot().cells) if(c.custody==af::Custody::Airframe&&!moved[c.index]) retained.push_back(c.index);
    d["parent_rectangles"]=rectangles(af::breakup_detail::rectangles_for(model_.snapshot(),retained));
    Array candidates;
    for(const auto& fragment:plan.fragments){
        Dictionary row=properties(fragment.properties);row["properties"]=properties(fragment.properties);
        row["component_id"]=int(fragment.component_id);row["rectangles"]=rectangles(fragment.rectangles);candidates.push_back(row);
    }
    d["fragments"]=candidates;return d;
}
Dictionary CyberAirframeLab::commit_breakup(int64_t generation,int64_t bodies,int64_t colliders,int64_t debris,bool ready) {
    if(!pending_||generation<1||bodies<0||bodies>8||colliders<0||colliders>128||debris<0||debris>4096)
        return refused("reservation_bounds_or_missing_plan");
    af::BreakupReservation reservation{uint64_t(generation),pending_->revision,pending_->signature,
        size_t(bodies),size_t(colliders),size_t(debris),ready};
    auto result=af::commit_breakup(model_,*pending_,generation_,reservation);
    if(result.accepted) pending_.reset();
    return receipt(result);
}
Dictionary CyberAirframeLab::impact(Vector2 point,double impulse,double radius,int64_t fragment,bool water) {
    if(fragment<0||uint64_t(fragment)>af::kMaximumSerial) return refused("invalid_fragment_identity");
    af::ImpactEvent event{generation_,model_.snapshot().revision,model_.snapshot().signature,
        {point.x,point.y},impulse,radius,water?af::ImpactMedium::Water:af::ImpactMedium::Ground,uint64_t(fragment)};
    auto plan=af::prepare_impact(model_.snapshot(),event);
    if(!plan.accepted) return refused(plan.reason.c_str());
    af::Result result;bool retired=false;
    if(fragment){
        const af::FragmentDamageIdentity identity{generation_,event.revision,event.signature,uint64_t(fragment)};
        const auto outcome=af::apply_fragment_damage(model_,identity,generation_,plan.edits,
            af::kMaximumCells-model_.snapshot().pending_debris.size());
        result=outcome.mutation;retired=outcome.retire_body;
    }else result=af::commit_impact(model_,plan,generation_);
    pending_.reset();Dictionary d=receipt(result);d["retire_body"]=retired;
    d["strength_budget_used"]=plan.applied_strength_units;return d;
}
Dictionary CyberAirframeLab::assess_demotion(int64_t id,double speed,double spin,int64_t quiet,bool supported) const {
    if(id<1||quiet<0||quiet>1000000000) return refused("invalid_demotion_observation");
    for(const auto& f:model_.snapshot().fragments) if(f.id==uint64_t(id)){
        const auto result=af::assess_demotion(f,{speed,spin,uint32_t(quiet),supported},
            af::kMaximumCells-model_.snapshot().pending_debris.size());
        Dictionary d;d["accepted"]=result.accepted;d["reason"]=String(result.reason.c_str());
        d["required_debris"]=int64_t(result.required_debris);return d;
    }
    return refused("unknown_fragment");
}

Dictionary CyberAirframeLab::repair_fragments() {
    af::Model candidate=model_;std::vector<uint64_t> ids;Array retired;
    for(const auto& f:candidate.snapshot().fragments) ids.push_back(f.id);
    uint32_t changed=0;
    for(const auto id:ids){
        const auto& state=candidate.snapshot();
        const af::FragmentDamageIdentity identity{generation_,state.revision,state.signature,id};
        const auto result=af::apply_fragment_damage(candidate,identity,generation_,{},
            af::kMaximumCells-state.pending_debris.size());
        if(!result.mutation.accepted) return receipt(result.mutation);
        changed+=result.mutation.changed_cells;if(result.retire_body)retired.push_back(int64_t(id));
    }
    model_=std::move(candidate);pending_.reset();
    Dictionary d=receipt({true,{},changed,model_.snapshot().revision,{}});
    d["retired_fragments"]=retired;return d;
}
