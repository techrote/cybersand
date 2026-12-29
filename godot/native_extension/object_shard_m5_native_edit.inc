// Main-owned, bounded native authoring through the existing Coordinator.
// No World writes occur in this bridge; it validates actual resources and
// acknowledges only terrain observed after the native commitment.
if(operation=="native_edit_inspect"||operation=="native_edit_commit"||operation=="native_edit_terrain") {
    if(!object_shard_m5_||!c.microfragment_active())return refuse("native_edit_active_compact_required");
    auto& state=*object_shard_m5_;auto& edit=state.native_edit;
    const bool withdraw=identity.get("withdraw_support",false).get_type()==Variant::BOOL &&
        static_cast<bool>(identity.get("withdraw_support",false));
    const bool acknowledging=operation=="native_edit_terrain";
    if((!acknowledging&&state.pending())||
        (acknowledging&&(!edit.pending||edit.quarantined||!c.native_edit_pending())))
        return refuse("native_edit_transaction_boundary");
    auto* server=PhysicsServer2D::get_singleton();if(!server)return refuse("native_edit_backend_unavailable");
    auto tuple=[&](const Dictionary& d,os::Payload& out,bool complete) {
        for(const auto* key:{"material","state_a","state_b","temperature"})
            if((complete||String(key)=="material")&&!d.has(key))return false;
        for(const auto* key:{"material","state_a","state_b","temperature"})
            if(d.has(key)&&d[key].get_type()!=Variant::INT)return false;
        const auto material=static_cast<std::int64_t>(d["material"]);
        if(material!=static_cast<int>(cybersand::Material::Empty)&&
            material!=static_cast<int>(cybersand::Material::Wall)&&
            material!=static_cast<int>(cybersand::Material::RedBrick))return false;
        if(static_cast<std::int64_t>(d.get("state_a",0))!=0||
            static_cast<std::int64_t>(d.get("state_b",0))!=0||
            static_cast<std::int64_t>(d.get("temperature",200))!=200)return false;
        out={static_cast<cybersand::Material>(material),0,0,200};return true;
    };
    const auto region=c.config().world_bounds;
    auto resident=[&](std::int64_t x,std::int64_t y) {
        return x>=region.x+2&&y>=region.y+2&&x<region.x+region.width-2&&y<region.y+region.height-2;
    };
    std::vector<os::NativeEditTarget> targets;targets.reserve(os::kNativeEditTargets);
    Dictionary captured;os::NativeEditFrontier expected_frontier{};
    if(operation=="native_edit_inspect") {
        if(!identity.has("changes")||identity["changes"].get_type()!=Variant::ARRAY)
            return refuse("native_edit_changes_required");
        const Array changes=identity["changes"];
        if(changes.is_empty()||changes.size()>os::kNativeEditTargets)return refuse("native_edit_target_capacity");
        for(std::int64_t index=0;index<changes.size();++index) {
            if(changes[index].get_type()!=Variant::DICTIONARY)return refuse("native_edit_change_schema");
            const Dictionary change=changes[index];
            if(!change.has("position")||change["position"].get_type()!=Variant::VECTOR2I)
                return refuse("native_edit_position_type");
            const Vector2i point=change["position"];os::NativeEditTarget target;
            target.x=point.x;target.y=point.y;
            if(!resident(target.x,target.y))return refuse("native_edit_position_outside_margin");
            if(!tuple(change,target.replacement,false))return refuse("native_edit_ambient_dry_payload_required");
            for(const auto& previous:targets)if(previous.x==target.x&&previous.y==target.y)
                return refuse("native_edit_duplicate_target");
            target.expected=c.inspect_world(target.x,target.y);
            os::Payload checked;
            if(!tuple(native_edit_payload_value(target.expected),checked,true))return refuse("native_edit_ambient_dry_source_required");
            target.witness=c.world_witness(target.x,target.y);targets.push_back(target);
        }
    } else if(operation=="native_edit_commit") {
        if(!identity.has("capture")||identity["capture"].get_type()!=Variant::DICTIONARY)
            return refuse("native_edit_capture_required");
        captured=identity["capture"];
        if (captured.get("withdraw_support",false)!=Variant(withdraw))
            return refuse("native_edit_support_mode_changed");
        if(!captured.has("frontier")||captured["frontier"].get_type()!=Variant::DICTIONARY||
            !captured.has("targets")||captured["targets"].get_type()!=Variant::ARRAY||
            !captured.has("resources")||captured["resources"].get_type()!=Variant::ARRAY)
            return refuse("native_edit_capture_schema");
        expected_frontier=c.native_edit_frontier();
        if(!mechanical_interval_detail::same_dictionary(captured["frontier"],native_edit_frontier_value(expected_frontier)))
            return refuse("native_edit_stale_frontier");
        const Array supplied=captured["targets"];
        if(supplied.is_empty()||supplied.size()>os::kNativeEditTargets)return refuse("native_edit_target_capacity");
        for(std::int64_t index=0;index<supplied.size();++index) {
            if(supplied[index].get_type()!=Variant::DICTIONARY)return refuse("native_edit_target_schema");
            const Dictionary row=supplied[index];
            if(!row.has("position")||row["position"].get_type()!=Variant::ARRAY||
                !row.has("expected")||row["expected"].get_type()!=Variant::DICTIONARY||
                !row.has("replacement")||row["replacement"].get_type()!=Variant::DICTIONARY||
                !row.has("witness")||row["witness"].get_type()!=Variant::STRING)
                return refuse("native_edit_target_schema");
            const Array point=row["position"];
            if(point.size()!=2||point[0].get_type()!=Variant::INT||point[1].get_type()!=Variant::INT)
                return refuse("native_edit_position_type");
            os::NativeEditTarget target;target.x=static_cast<std::int64_t>(point[0]);target.y=static_cast<std::int64_t>(point[1]);
            if(!resident(target.x,target.y))return refuse("native_edit_position_outside_margin");
            if(!tuple(row["expected"],target.expected,true)||!tuple(row["replacement"],target.replacement,true))
                return refuse("native_edit_ambient_dry_payload_required");
            for(const auto& previous:targets)if(previous.x==target.x&&previous.y==target.y)
                return refuse("native_edit_duplicate_target");
            target.witness=c.world_witness(target.x,target.y);
            if(String(row["witness"])!=number(target.witness)||c.inspect_world(target.x,target.y)!=target.expected)
                return refuse("native_edit_stale_target");
            if(target.expected==target.replacement)return refuse("native_edit_noop_target");
            targets.push_back(target);
        }
    } else {
        if(!identity.has("reservation")||identity["reservation"].get_type()!=Variant::DICTIONARY||
            !mechanical_interval_detail::same_dictionary(identity["reservation"],native_edit_reservation_value(edit.reservation)))
            return refuse("native_edit_stale_reservation");
    }

    std::vector<os::PoseSample> full;std::vector<os::MicrofragmentObservation> compact;
    Array resources,full_physical,compact_physical;
    if(const auto* failure=native_edit_cohort(c,state,identity,full,compact,resources,full_physical,compact_physical))
        return refuse(failure);
    if(acknowledging) {
        if(resources!=edit.resources)return refuse("native_edit_full_resources_changed");
        std::vector<os::TerrainReceipt> installed;Array physical;
        const auto required=c.native_edit_terrain();const auto& snapshot=c.snapshot(false);
        if(const auto* failure=required_terrain_readback(server,state.space,terrain_nodes,snapshot.terrain_chunks,required,installed,physical))
            return refuse(failure);
        if(bool(edit.capture.get("withdraw_support",false))) {
            SupportWakePlan plan{};
            if(full.size()>os::OwnerReadback::kBodySlots || compact.size()>os::kMicrofragmentSlots ||
               full.size()+compact.size()>plan.rids.size())return refuse("support_wake_capacity");
            for(std::size_t i=0;i<full.size();++i) {
                const Dictionary row=resources[static_cast<std::int64_t>(i)];
                const auto id=static_cast<std::uint64_t>(String(row["instance_id"]).to_int());
                auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(id));
                if(!node)return refuse("support_wake_missing_full");
                plan.rids[plan.count++]=node->get_rid();
            }
            for(const auto& observation:compact) {
                std::size_t index=0;
                while(index<state.micro_resources.size() &&
                      state.micro_resources[index].resource.get_id()!=observation.resource.resource_id)++index;
                if(index==state.micro_resources.size())return refuse("support_wake_missing_compact");
                plan.rids[plan.count++]=state.micro_resources[index].resource;
            }
            for(std::size_t i=0;i<plan.count;++i) {
                plan.transforms[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_TRANSFORM);
                plan.velocities[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
                plan.angular[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
            }
            if(const auto* failure=wake_verified_resources(server,plan))return refuse(failure);
        }
        const auto accepted=c.acknowledge_native_edit_terrain(edit.reservation,installed);
        if(accepted!=os::Outcome::Accepted)return outcome(accepted);
        edit.pending=false;edit.installed_terrain=physical;
        edit.physical_after=full_physical;edit.compact_after=compact_physical;
        auto result=object_shard_m5_status();result["ok"]=true;result["accepted"]=true;return result;
    }
    if(operation=="native_edit_commit"&&Array(captured["resources"])!=resources)
        return refuse("native_edit_stale_full_resources");
    if(!compose_shard_with_workbench_occupancy())return refuse("native_edit_completed_composition_required");
    if(state.debris&&!state.debris->before_managed_edit())return refuse("native_edit_motion_witness_boundary");
    for(const auto& target:targets) {
        if(state.debris&&state.debris->has_motion_claim({static_cast<int>(target.x),static_cast<int>(target.y)}))return refuse("native_edit_active_motion_claim");
        if(withdraw) {
            if(target.replacement.material!=cybersand::Material::Empty ||
                c.inspect_world(target.x,target.y).material!=cybersand::Material::Wall)return refuse("support_requires_unoccupied_world_wall");
            continue;
        }
        for(std::int64_t y=target.y-2;y<=target.y+2;++y)
            for(std::int64_t x=target.x-2;x<=target.x+2;++x)
                if(world_->transient_obstacle_at(x,y))return refuse("native_edit_protected_gap");
    }
    if(operation=="native_edit_inspect") {
        Array values;
        for(auto& target:targets) {
            target.expected=c.inspect_world(target.x,target.y);target.witness=c.world_witness(target.x,target.y);
            if(target.expected!=target.replacement)values.push_back(native_edit_target_value(target));
        }
        captured["withdraw_support"]=withdraw;
        captured["frontier"]=native_edit_frontier_value(c.native_edit_frontier());captured["targets"]=values;
        captured["resources"]=resources;captured["owns_material"]=false;
        Dictionary result;result["ok"]=true;result["accepted"]=true;result["noop"]=values.is_empty();
        result["capture"]=captured;result["physical"]=full_physical;result["compact_physical"]=compact_physical;
        result["scope"]="completed occupancy preparation and exact native value capture; zero material commitment";return result;
    }
    if(c.native_edit_frontier()!=expected_frontier)return refuse("native_edit_frontier_changed_during_preparation");
    // Allocate detached witnesses before the irreversible source/sink writes.
    edit={};edit.capture=captured.duplicate(true);edit.resources=resources;
    edit.physical_before=full_physical;edit.compact_before=compact_physical;
    for(const auto& target:targets) {
        Dictionary row=native_edit_target_value(target);row["actual"]=native_edit_payload_value(c.inspect_world(target.x,target.y));
        row["actual_witness"]=number(c.world_witness(target.x,target.y));
        edit.native_before.push_back(row);
    }
    edit.pending=true;
    os::NativeEditProgress progress;
    const auto committed=c.commit_native_edit_with_micro(expected_frontier,targets,full,compact,edit.reservation,progress,withdraw);
    edit.pending=c.native_edit_pending();
    if(progress.changed_cells)++revision_;
    const bool reconciled=!state.debris||state.debris->reconcile_owner_mutations();
    if(!reconciled){edit.pending=true;edit.quarantined=true;state.phase=Phase::Quarantined;}
    for(const auto& target:targets) {
        Dictionary row=native_edit_target_value(target);row["actual"]=native_edit_payload_value(c.inspect_world(target.x,target.y));
        row["actual_witness"]=number(c.world_witness(target.x,target.y));
        edit.native_after.push_back(row);
    }
    auto result=object_shard_m5_status();result["accepted"]=committed==os::Outcome::Accepted&&reconciled;
    result["ok"]=result["accepted"];result["outcome"]=os::outcome_name(committed);
    result["motion_witnesses_reconciled"]=reconciled;
    if(!bool(result["ok"]))result["reason"]=reconciled?os::outcome_name(committed):"native_edit_committed_motion_quarantined";
    return result;
}
