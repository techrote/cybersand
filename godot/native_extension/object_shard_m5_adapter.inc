// Included inside namespace godot. Main and the SAME exclusive native owner
// only. Native pool workers never call these physical observation operations.
namespace m5_bridge {
namespace os = cybersand::object_shard;
using Phase = ObjectShardM5State::Phase;
String number(std::uint64_t n) { return String::utf8(std::to_string(n).c_str()); }
Array values(std::initializer_list<double> xs) { Array a;for(auto x:xs)a.push_back(x);return a; }
bool near(double a,double b) { return std::isfinite(a)&&std::isfinite(b)&&std::abs(a-b)<=1e-5*std::max({1.,std::abs(a),std::abs(b)}); }
const char* phase(Phase p) {
    switch(p) {
    case Phase::Idle:return "Idle";case Phase::Prepared:return "Prepared";
    case Phase::Debited:return "CommittedHeld";case Phase::Geometry:return "SourceGeometryInstalled";
    case Phase::Placement:return "DestinationReserved";case Phase::PartialCredit:return "WorldPartiallyCommitted";
    case Phase::Credited:return "WorldCommitted";case Phase::Quarantined:return "Quarantined";
    case Phase::Complete:return "Complete";case Phase::Cancelled:return "Cancelled";
    } return "Invalid";
}
Dictionary atom(const os::FragmentAtom& a) {
    Dictionary d;d["source_index"]=a.source_index;d["local_index"]=a.local_index;
    d["material"]=static_cast<int>(a.payload.material);d["state_a"]=a.payload.state_a;
    d["state_b"]=a.payload.state_b;d["temperature"]=a.payload.temperature;
    d["role"]=static_cast<int>(a.role);d["incarnation"]=a.schedule.incarnation;
    d["birth_tick"]=number(a.schedule.birth_tick);d["next_due_tick"]=number(a.schedule.next_due_tick);
    return d;
}
Dictionary capture(const os::FragmentCandidate& c) {
    const auto& x=c.capture;Dictionary d;
    d["contract_version"]=1;d["digest_scheme"]="registry-fragment-atom-fnv64-v1";
    d["source_id"]=number(x.source.id);d["source_generation"]=number(x.source.generation);
    d["source_session"]=number(x.source.session);d["world_incarnation"]=number(x.world_incarnation);
    d["captured_tick"]=number(x.captured_tick);d["component_root"]=x.component_root;
    d["component_digest"]=number(x.component_digest);d["parent_payload_digest"]=number(x.payload_digest);
    d["geometry_revision"]=number(x.geometry_revision);d["material_revision"]=number(x.material_revision);
    d["topology_revision"]=number(x.topology_revision);d["mask_digest"]=number(x.mask_digest);d["shape_digest"]=number(x.shape_digest);
    d["source_bounds"]=values({double(x.source_bounds.x),double(x.source_bounds.y),double(x.source_bounds.width),double(x.source_bounds.height)});
    d["bounds"]=values({double(x.bounds.x),double(x.bounds.y),double(x.bounds.width),double(x.bounds.height)});
    d["mass"]=values({x.mass.mass,x.mass.com_x,x.mass.com_y,x.mass.inertia});
    const auto& p=c.parent_pose;
    d["parent_pose"]=values({p.x,p.y,p.rotation,p.vx,p.vy,p.angular_velocity});
    const auto& proposed=c.proposed_pose;
    d["proposed_pose"]=values({proposed.x,proposed.y,proposed.rotation,proposed.vx,proposed.vy,proposed.angular_velocity});
    d["parent_mass"]=values({c.parent_mass.mass,c.parent_mass.com_x,c.parent_mass.com_y,c.parent_mass.inertia});
    Array a;for(const auto& x:c.capture.atoms)a.push_back(atom(x));d["atoms"]=a;
    d["owns_material"]=false;return d;
}
Dictionary inventory(const os::Shard& s) {
    Dictionary d;d["id"]=number(s.handle().id);d["generation"]=number(s.handle().generation);
    d["session"]=number(s.handle().session);d["owns_inventory"]=s.owns_inventory();
    d["payload_digest"]=number(s.payload_digest());d["geometry_revision"]=number(s.geometry().revision);
    d["material_revision"]=number(s.material_revision());d["topology_revision"]=number(s.topology_revision());
    Array atoms;for(std::size_t i=0;i<s.area();++i)if(s.occupied(i))
        atoms.push_back(atom({static_cast<std::uint32_t>(i),static_cast<std::uint32_t>(i),s.payload(i),s.role(i),s.schedule(i)}));
    d["atoms"]=atoms;return d;
}
bool shapes(PhysicsServer2D* server,RID rid,std::span<const os::Rect> expected,
        Array& actual,std::int64_t ox=0,std::int64_t oy=0) {
    if(server->body_get_shape_count(rid)!=static_cast<int>(expected.size()))return false;
    for(std::size_t i=0;i<expected.size();++i) {
        const auto shape=server->body_get_shape(rid,static_cast<int>(i));
        if(!shape.is_valid()||server->shape_get_type(shape)!=PhysicsServer2D::SHAPE_RECTANGLE)return false;
        const Vector2 half=server->shape_get_data(shape);
        const auto transform=server->body_get_shape_transform(rid,static_cast<int>(i));const auto& r=expected[i];
        const Transform2D wanted(0,Vector2(ox+r.x+r.width*.5,oy+r.y+r.height*.5));
        if(!half.is_equal_approx(Vector2(r.width*.5,r.height*.5))||!transform.is_equal_approx(wanted))return false;
        Dictionary row;row["shape_rid"]=number(shape.get_id());
        row["rectangle"]=values({transform.get_origin().x-half.x,transform.get_origin().y-half.y,half.x*2,half.y*2});
        actual.push_back(row);
    }return true;
}
bool scene_shape_policy(Node* node) {
    // Selected owner installs one direct CollisionShape2D child per exact
    // rectangle. Disabled and one-way scene shapes are outside this domain.
    std::int64_t count=0;
    for(int i=0;i<node->get_child_count();++i){
        auto* child=node->get_child(i);
        if(!child->is_class("CollisionShape2D"))continue;
        if(bool(child->get("disabled"))||bool(child->get("one_way_collision")))return false;
        ++count;
    }
    auto* body=Object::cast_to<CollisionObject2D>(node);
    return body&&count==PhysicsServer2D::get_singleton()->body_get_shape_count(body->get_rid());
}
Dictionary body(RigidBody2D* node,const os::Shard& shard,const os::PoseSample& pose,
        bool frozen,RID space) {
    Dictionary d;d["verified"]=false;
    if(!node||!node->is_inside_tree()||!scene_shape_policy(node))return d;
    auto* p=PhysicsServer2D::get_singleton();if(!p)return d;
    const auto rid=node->get_rid();if(!rid.is_valid()||p->body_get_object_instance_id(rid)!=node->get_instance_id())return d;
    const auto installed_space=p->body_get_space(rid);
    if(frozen) {
        if(p->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_STATIC||installed_space.is_valid()||
            p->body_get_collision_layer(rid)!=0||p->body_get_collision_mask(rid)!=0)return d;
    }else if(p->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_RIGID||installed_space!=space||
        p->body_get_collision_layer(rid)!=1||p->body_get_collision_mask(rid)!=1)return d;
    const Transform2D transform=p->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
    const Vector2 velocity=p->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
    const double angular=p->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
    const double mass=p->body_get_param(rid,PhysicsServer2D::BODY_PARAM_MASS);
    const double inertia=p->body_get_param(rid,PhysicsServer2D::BODY_PARAM_INERTIA);
    const Vector2 com=p->body_get_param(rid,PhysicsServer2D::BODY_PARAM_CENTER_OF_MASS);
    const auto& expected=shard.geometry().mass;Array geometry;
    // Rapier clears live velocity when the actual owner freezes and detaches
    // a resource. The last completed moving state was authenticated before
    // that operation and remains in native custody for parent/child activation.
    const double expected_vx=frozen?0.:pose.vx,expected_vy=frozen?0.:pose.vy;
    const double expected_angular=frozen?0.:pose.angular_velocity;
    if(!transform.is_equal_approx(Transform2D(pose.rotation,Vector2(pose.x,pose.y)))||
        !near(velocity.x,expected_vx)||!near(velocity.y,expected_vy)||!near(angular,expected_angular)||
        !near(mass,expected.mass)||!near(inertia,expected.inertia)||
        !near(com.x,expected.com_x)||!near(com.y,expected.com_y)||!shapes(p,rid,shard.geometry().shapes,geometry))return d;
    d["verified"]=true;d["resource_id"]=number(rid.get_id());d["instance_id"]=number(node->get_instance_id());
    d["space_id"]=number(installed_space.get_id());d["admitted_space_id"]=number(space.get_id());
    d["pose"]=values({transform.get_origin().x,transform.get_origin().y,transform.get_rotation(),velocity.x,velocity.y,angular});
    d["completed_source_pose"]=values({pose.x,pose.y,pose.rotation,pose.vx,pose.vy,pose.angular_velocity});
    d["motion_basis"]=frozen?"actual frozen zero velocity; authenticated completed source motion retained":"actual completed moving resource";
    d["mass"]=mass;d["inertia"]=inertia;d["com"]=values({com.x,com.y});d["shapes"]=geometry;
    d["frozen"]=frozen;d["geometry_revision"]=number(shard.geometry().revision);return d;
}
#include "object_shard_m5_micro_readback.inc"
#include "object_shard_m5_native_edit_readback.inc"
#include "object_shard_m5_support_wake.inc"
#include "object_shard_m5_micro_split_readback.inc"
} // namespace m5_bridge


Dictionary CyberNativeCellWorld::object_shard_m5_status() const {
    return object_shard_m5_readback(true,true);
}

Dictionary CyberNativeCellWorld::object_shard_m5_presentation_status(bool include_motion) const {
    return object_shard_m5_readback(false,include_motion);
}

Dictionary CyberNativeCellWorld::object_shard_m5_readback(bool full,bool include_motion) const {
    using namespace m5_bridge;
    Dictionary d;d["schema"]="cybersand.m5.actual-owner.v1";d["experimental"]=true;
    d["enabled"]=bool(object_shard_m5_);d["ordinary_full_body_limit"]=16;
    if(!full) {
        d["observation_scope"]="bounded presentation; completed ownership, no live resource verification";
        d["motion_requested"]=include_motion;
    }
    if(!Thread::is_main_thread()||!mechanical_owner()||!shard_owner()||!world_) {
        d["ok"]=false;d["reason"]="exclusive_main_owner_required";return d;
    }
    d["ok"]=true;d["tick"]=static_cast<std::int64_t>(world_->completed_tick_index());
    d["world_identity"]=number(world_->material_audition_world_id());
    d["native_instance_id"]=number(get_instance_id());
    if(!object_shard_m5_){d["phase"]="Idle";return d;}
    const auto& s=*object_shard_m5_;const auto& c=*shard_lab_->coordinator_;
    d["continuing_geometry_pending"]=s.continuing_geometry.pending;
    d["continuing_geometry_source_id"]=number(s.continuing_geometry.acknowledgement.shard.id);
    d["continuing_geometry_revision"]=number(s.continuing_geometry.acknowledgement.geometry_revision);
    d["continuing_support_wake_full_count"]=s.continuing_geometry.full_wake_count;
    d["continuing_support_wake_compact_count"]=s.continuing_geometry.compact_wake_count;
    d["continuing_support_wake_conservative"]=s.continuing_geometry.conservative_wake_cohort;
    d["phase"]=phase(s.phase);d["pending"]=s.pending();d["dynamic"]=s.dynamic;
    d["destination"]=s.micro_destination?"microfragment":"native_lattice";
    Array compact_rows;Dictionary first_compact;std::size_t active_compacts=0,compact_atoms=0;
    const auto compact_slots=c.registry().microfragments();
    for(std::size_t slot=0;slot<compact_slots.size();++slot) {
        const auto& micro=compact_slots[slot];const auto& resource=s.micro_resources[slot];
        Dictionary compact;Array atoms;
        for(const auto& a:micro.inventory())atoms.push_back(atom(a));
        compact["slot"]=int(slot);compact["active"]=micro.active;compact["quarantined"]=micro.quarantined;
        compact["inventory"]=atoms;compact["capacity_slots"]=int(compact_slots.size());
        compact["bounds"]=values({double(micro.capture.bounds.x),double(micro.capture.bounds.y),
            double(micro.capture.bounds.width),double(micro.capture.bounds.height)});
        compact["capacity_atoms"]=int(os::kMicrofragmentAtoms);compact["capacity_shapes"]=int(os::kMicrofragmentShapes);
        compact["observation"]=micro_observation(micro.observation);
        compact["completed_native_tick"]=number(micro.completed_native_tick);
        compact["retirement_pending"]=micro.retirement_pending;
        compact["world_credited_atoms"]=int(micro.world_credited_atoms);
        if(full) {
            compact["installation"]=resource.installation.duplicate(true);
            compact["resource_retirement"]=resource.retirement.duplicate(true);
        }
        if(full&&micro.active&&resource.resource.is_valid()) {
            os::MicrofragmentInstallation actual;Dictionary physical;
            micro_body(resource.resource,micro.capture,s.space,true,actual,physical);compact["physical"]=physical;
        }
        if(micro.active){++active_compacts;compact_atoms+=atoms.size();}
        if(first_compact.is_empty()||(micro.active&&!bool(first_compact.get("active",false))))first_compact=compact;
        compact_rows.push_back(compact);
    }
    // Historical single-fragment consumers retain their exact first-live view.
    // New consumers use every row; no second material inventory is constructed.
    d["microfragment"]=first_compact;d["microfragments"]=compact_rows;
    d["microfragment_count"]=int(active_compacts);d["microfragment_atoms"]=int(compact_atoms);
    d["microfragment_capacity_slots"]=int(compact_slots.size());
    d["microfragment_capacity_atoms"]=int(compact_slots.size()*os::kMicrofragmentAtoms);
    d["microfragment_capacity_shapes"]=int(compact_slots.size()*os::kMicrofragmentShapes);
    d["retirement"]=micro_retirement_status(s.micro_retirement,full);
    d["compact_split"]=micro_split_status(c,s,full);
    d["native_edit"]=native_edit_status(c,s,full);
    d["transaction"]=number(s.reservation.transaction);
    d["destination_generation"]=number(s.reservation.generation);
    d["micro_slot"]=int(s.reservation.micro_slot);
    d["source_resource_id"]=number(s.source_resource);d["source_object_id"]=number(s.source_object);
    d["world_incarnation"]=number(s.reservation.world_incarnation);
    d["owner_generation"]=number(s.owner_generation);
    if(full) {
    d["capture"]=capture(s.candidate);
    d["source_before"]=s.source_before.duplicate(true);
    if(const auto* source=c.registry().find(s.reservation.source))d["source_after"]=inventory(*source);
    d["physical_before"]=s.physical_before.duplicate(true);d["physical_frozen"]=s.physical_frozen.duplicate(true);
    d["physical_after"]=s.physical_after.duplicate(true);
    d["last_credit_progress"]=s.last_credit_progress.duplicate(true);
    d["physical_credit_source"]=s.physical_credit_source.duplicate(true);
    d["native_credit"]=s.native_credit.duplicate(true);d["installed_terrain"]=s.installed_terrain.duplicate(true);
    }
    const auto& hold=c.registry().fragment_hold();Array held;
    for(const auto& a:hold.inventory())held.push_back(atom(a));
    d["held_inventory"]=held;d["held_atoms"]=held.size();d["committed_atoms"]=hold.committed_atoms;
    d["world_credited_atoms"]=hold.world_credited_atoms;
    d["motion_admitted"]=s.motion_admitted;d["motion_capacity"]=int(ObjectShardM5State::debris_capacity);
    d["transfer_atom_limit"]=256;
    d["native_contact"]=object_shard_m5_native_contact_status(full);
    if(s.debris){
        Dictionary stats;const auto& t=s.debris->stats();
#define M5_COUNT(name) stats[#name]=number(t.name)
        stats["debris_sleep"]=s.debris->debris_sleep();
        M5_COUNT(asleep_now);M5_COUNT(sleeps);M5_COUNT(wakes);M5_COUNT(orthogonal_owner_ties);
        stats["sleep_drop_x"]=static_cast<std::int64_t>(t.sleep_drop_x);
        stats["sleep_drop_y15"]=static_cast<std::int64_t>(t.sleep_drop_y15);
        M5_COUNT(settle_predicted);M5_COUNT(settle_chain_reused);M5_COUNT(settle_edge_reused);M5_COUNT(settle_adjacent_visits);
        M5_COUNT(admitted);M5_COUNT(deposited);M5_COUNT(revoked);M5_COUNT(contacts);M5_COUNT(contact_events);
        M5_COUNT(queries);M5_COUNT(relocations);M5_COUNT(intervals);M5_COUNT(updates);
        M5_COUNT(peer_contacts);M5_COUNT(motion_ns);M5_COUNT(native_ns);M5_COUNT(publication_ns);
        M5_COUNT(witnessed_refreshes);M5_COUNT(preserved_claims);M5_COUNT(managed_edit_boundaries);
        M5_COUNT(unsupported_contacts);M5_COUNT(qualified_support_contacts);M5_COUNT(withdrawn_support_contacts);
        M5_COUNT(prepared_support_contacts);
        M5_COUNT(owner_contacts);M5_COUNT(owner_contact_holds);M5_COUNT(owner_mask_misses);M5_COUNT(owner_commit_holds);
        M5_COUNT(peer_projection_passes);M5_COUNT(peer_extra_passes);M5_COUNT(owner_tie_arrests);M5_COUNT(owner_absorbed_contacts);M5_COUNT(peer_pair_queries);M5_COUNT(peer_projection_cells);
        M5_COUNT(peer_sweep_impulses);M5_COUNT(peer_position_corrections);M5_COUNT(peer_maximum_position_correction_q);
        M5_COUNT(peer_path_misses);M5_COUNT(peer_dependency_visits);M5_COUNT(peer_contact_holds);M5_COUNT(peer_sweep_holds);
#undef M5_COUNT
#define M5_SIGNED(name) stats[#name]=t.name
        M5_SIGNED(launch_x);M5_SIGNED(launch_y);M5_SIGNED(gravity_y);M5_SIGNED(clamp_y);
        M5_SIGNED(contact_x);M5_SIGNED(contact_y);M5_SIGNED(revoked_x);M5_SIGNED(revoked_y);
#undef M5_SIGNED
        const bool ballistic=s.debris->gravity_law()==m5_debris::world_v2::GravityLaw::original_60_ballistic;
        stats["gravity_law"]=ballistic ? "original_60_ballistic" :
            s.debris->gravity_law()==m5_debris::world_v2::GravityLaw::original_60_residual
            ? "original_60_residual" : "historical_q9";
        stats["gravity_numerator"]=int(s.debris->gravity_numerator());
        stats["gravity_denominator"]=int(s.debris->gravity_denominator());
        stats["gravity_residual"]=int(s.debris->gravity_residual());
        stats["contact_law"]=s.debris->contact_law();
        stats["active"]=number(s.debris->active());d["debris"]=stats;
        d["debris_stats"]=stats;d["motion_active"]=number(s.debris->active());
        d["motion_storage_lower_bound"]=number(s.debris->storage_lower_bound());
        d["motion_held"]=s.debris->held();
        d["motion_preparation_pending"]=s.debris->preparation_pending();
        d["motion_owner_commit_pending"]=s.debris->owner_commit_pending();
        if(include_motion) try{
            const auto observation=s.debris->completed(ballistic);Array motion;
            for(const auto& p:observation.motion){
                Dictionary item;const auto cell=m5_debris::world_v2::floor_cell(p.q);
                item["position"]=values({double(cell.x),double(cell.y)});
                item["material"]=p.cell.material;item["velocity_q"]=values({double(p.v.x),double(p.v.y)});
                if(ballistic){
                    item["subcell_position_q"]=values({double(p.q.x),double(p.q.y)});
                    item["velocity_residual"]=int(p.residual.velocity);
                    item["position_residual"]=int(p.residual.position);
                }
                item["serial"]=number(p.id);motion.push_back(item);
            }
            d["motion"]=motion;d["motion_frontier"]=number(observation.completed_tick);
            d["motion_lane_generation"]=number(observation.lane_generation);
        }catch(const std::exception&){d["motion_observation_available"]=false;}
    }
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_m5_action(const String& operation,
        const Dictionary& identity,Object* source_body,const Array& terrain_nodes,bool full_evidence) try {
    using namespace m5_bridge;
    auto refuse=[&](const char* reason){
        // Opt-in bounded orchestration may only abbreviate successful,
        // uninterrupted progress. Refusals expose the current full custody.
        auto d=full_evidence?Dictionary{}:object_shard_m5_status();
        d["ok"]=false;d["accepted"]=false;d["reason"]=reason;return d;
    };
    auto outcome=[&](os::Outcome value){
        auto d=refuse(os::outcome_name(value));d["outcome"]=os::outcome_name(value);return d;
    };
    if(!Thread::is_main_thread()||!mechanical_owner()||!mechanical_.bound||!shard_owner()||
        !world_||world_->has_failed()||world_->is_tick_in_progress()||shard_quarantined_)
        return refuse("exclusive_completed_main_owner_required");
    const bool split_disposal_ack=operation=="micro_split_disposal_complete"&&object_shard_m5_&&
        object_shard_m5_->micro_split.disposal_requested&&
        (object_shard_m5_->micro_split.phase==ObjectShardM5State::MicroSplit::Phase::ResourcesDisposed||
         object_shard_m5_->micro_split.phase==ObjectShardM5State::MicroSplit::Phase::Disposed);
    if(mechanical_.internal_operation||mechanical_.committing_tick||
        mechanical_.phase==MechanicalPhase::Ready||mechanical_.phase==MechanicalPhase::Prepared||mechanical_.phase==MechanicalPhase::AwaitingNativeTick||
        mechanical_.phase==MechanicalPhase::Partial||(mechanical_.phase==MechanicalPhase::Held&&!split_disposal_ack))
        return refuse("mechanical_interval_pending");
    // This flag changes successful return serialization only. Every actual
    // owner/phase/resource/material check below is identical in both modes.
    // Refusals and exceptional custody retain their complete existing evidence.
    auto successful_status=[&]() {
        const bool partial=object_shard_m5_&&object_shard_m5_->phase==Phase::PartialCredit;
        return full_evidence||partial?object_shard_m5_status():object_shard_m5_presentation_status(false);
    };
    auto& c=*shard_lab_->coordinator_;const auto proof=c.m4_owner_readback();
    std::uint64_t native{},generation{},world_id{};
    // Godot RefCounted ObjectIDs use the high uint64 bit. Variant carries the
    // exact signed int64 bit pattern; numeric-counter bounds do not apply.
    if(!identity.has("native_instance_id")||identity["native_instance_id"].get_type()!=Variant::INT)
        return refuse("native_object_identity_type");
    native=static_cast<std::uint64_t>(static_cast<std::int64_t>(identity["native_instance_id"]));
    if(!mechanical_interval_detail::integer(identity,"owner_generation",generation,true)||
        !mechanical_interval_detail::integer(identity,"world_incarnation",world_id,true)||
        native!=get_instance_id()||generation!=mechanical_.generation||world_id!=proof.world_incarnation)
        return refuse("stale_owner_identity");
    #include "object_shard_m5_full_payload_readback.inc"
    if(object_shard_m5_&&object_shard_m5_->micro_split.pending()&&!operation.begins_with("micro_split_"))
        return refuse("micro_split_exclusive_pending_custody");
    if(operation=="bind_native_contacts") {
        if(!object_shard_m5_bind_native_contacts(identity))
            return refuse("native_contact_resource_binding");
        Dictionary result;result["ok"]=true;result["accepted"]=true;
        result["reason"]="native_contact_resources_bound";return result;
    }
    #include "object_shard_m5_compact_frontier.inc"
    if(operation=="edit_barrier"||operation=="revoke_motion"){
        if(object_shard_m5_&&object_shard_m5_->pending())return refuse("committed_or_prepared_custody_pending");
        if(object_shard_m5_&&object_shard_m5_->debris) {
            const bool allowed=operation=="revoke_motion" ? object_shard_m5_->debris->before_external_edit() :
                object_shard_m5_->debris->before_managed_edit();
            if(!allowed)return refuse("motion_claim_boundary");
        }
        auto d=successful_status();d["ok"]=true;d["accepted"]=true;return d;
    }
    #include "object_shard_m5_native_edit.inc"
    #include "object_shard_m5_native_wake.inc"
#include "object_shard_m5_continuing_edit.inc"
    #include "object_shard_m5_micro_retirement.inc"
    #include "object_shard_m5_micro_split.inc"
    auto* node=Object::cast_to<RigidBody2D>(source_body);
    const bool ballistic_original_debris=operation=="original_debris_prepare_ballistic";
    const bool corrected_original_debris=operation=="original_debris_prepare_corrected"||ballistic_original_debris;
    if(operation=="original_debris_prepare"||corrected_original_debris){
        if(!diagnostic_fixture_||proof.tick!=0||mechanical_.physics_step!=0||object_shard_m5_||
            proof.active_count||proof.copied_count||proof.promotion_pending||proof.paused||
            !c.config().original_initial) return refuse("original_debris_fresh_fixture_required");
        const auto& f=*c.config().original_initial;
        // R5 debris is grid-centred, translational q256 motion. Never silently
        // discard original rotation or spin. Historical q9 remains an explicit
        // control; the corrected scientific operation selects exact 60 cells/s2
        // through the bounded 64/15 q256 residual integrator.
        if(f.angle!=0.0||f.omega!=0.0)return refuse("original_debris_rotation_unrepresentable");
        m5_debris::Velocity v{};
        if(!m5_debris::inherited_velocity(0,0,0,0,f.vx,f.vy,0,v))
            return refuse("original_debris_velocity_domain");
        std::vector<m5_debris::world_v2::Adoption> requests;requests.reserve(f.indices.size());
        const auto w=c.config().world_bounds.width;
        for(auto at:f.indices){
            const int x=static_cast<int>(at%w),y=static_cast<int>(at/w);
            const auto actual=c.inspect_world(x,y);
            if(actual!=os::Payload{f.material,0,0,200}||world_->transient_obstacle_at(x,y))
                return refuse("original_debris_actual_payload_or_occupancy");
            const auto witness=world_->stored_mutation_witness(x,y);
            if(!witness.available())return refuse("original_debris_witness_unavailable");
            requests.push_back({{x,y},{actual.state_a,actual.temperature,
                static_cast<std::uint16_t>(actual.material),actual.state_b},v,witness});
        }
        auto staged=std::make_unique<ObjectShardM5State>();
        staged->debris=std::make_unique<m5_debris::world_v2::Lane>(*world_,proof.session,
            extent_.x,extent_.y,ObjectShardM5State::debris_capacity,m5_debris::world_v2::Contact::finite,
            m5_debris::world_v2::PeerSupport::provisional,m5_debris::world_v2::RestSupport::completed_hard_below,
            ballistic_original_debris ? m5_debris::world_v2::GravityLaw::original_60_ballistic :
            corrected_original_debris ? m5_debris::world_v2::GravityLaw::original_60_residual
                                      : m5_debris::world_v2::GravityLaw::historical_q9);
        const auto admitted=staged->debris->adopt_material_batch(world_->material_audition_world_id(),0,requests);
        if(admitted!=m5_debris::Admission::accepted)return refuse("original_debris_adoption_refused");
        // No Registry transfer occurred: the World already owns every atom.
        // The motion lease does not own inventory or fabricate a schedule.
        staged->phase=Phase::Complete;staged->dynamic=true;
        staged->reservation.world_incarnation=proof.world_incarnation;
        staged->owner_generation=generation;staged->native_generation=liquid_policy_session_generation_;
        staged->motion_admitted=static_cast<std::uint32_t>(requests.size());
        object_shard_m5_release_sleep_load();
        object_shard_m5_=std::move(staged);
        if(!object_shard_m5_publish_motion_claims())
            return refuse("original_debris_claim_census_pending");
        auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;
        d["initial_velocity_q"]=values({double(v.x),double(v.y)});
        d["gravity_law"]=ballistic_original_debris ? "original_60_ballistic" : corrected_original_debris ? "original_60_residual" : "historical_q9";
        d["gravity_q_numerator"]=corrected_original_debris ? 64 : m5_debris::gravity;
        d["gravity_q_denominator"]=corrected_original_debris ? 15 : 1;
        d["gravity_q_per_interval"]=corrected_original_debris ? 64.0/15.0 : double(m5_debris::gravity);
        d["gravity_cells_s2"]=corrected_original_debris ? 60.0 : double(m5_debris::gravity)*60.0*60.0/m5_debris::Q;
        d["q_scale"]=m5_debris::Q;d["owns_material"]=false;
        d["scope"]=ballistic_original_debris
            ? "original authored World; exact per-particle rational ballistic displacement in free flight; snapped native material custody; no rigid angular equivalence"
            : corrected_original_debris
            ? "original authored World, corrected translational q256 law; exact 60 cells/s2 mean acceleration, bounded residual; no rigid angular equivalence"
            : "original authored World, historical R5 q256 control law; no rigid schedule or angular equivalence";
        return d;
    }
    if(operation=="original_compact_prepare"){
        if(!diagnostic_fixture_||proof.tick!=0||mechanical_.physics_step!=0||object_shard_m5_)
            return refuse("original_compact_fresh_fixture_required");
        std::uint64_t id{},source_generation{};
        if(!mechanical_interval_detail::integer(identity,"id",id,true)||
            !mechanical_interval_detail::integer(identity,"generation",source_generation,true))
            return refuse("original_compact_identity");
        const os::Handle handle{proof.session,id,source_generation};
        const auto* source=c.registry().find(handle);
        if(!source||!node||!node->is_inside_tree()||node->get_world_2d().is_null())
            return refuse("original_compact_actual_source");
        const RID space=node->get_world_2d()->get_space();
        const os::BodyView* current=nullptr;
        for(std::size_t i=0;i<proof.copied_count;++i)if(proof.bodies[i].shard==handle)current=&proof.bodies[i];
        if(!current)return refuse("original_compact_source_pose");
        auto physical=body(node,*source,current->pose,false,space);
        if(!bool(physical.get("verified",false)))return refuse("original_compact_source_readback");
        if(!compose_shard_with_workbench_occupancy())return refuse("original_compact_composition");
        auto staged=std::make_unique<ObjectShardM5State>();
        const auto prepared=c.prepare_original_compact(handle,staged->candidate,staged->reservation);
        if(prepared!=os::Outcome::Accepted)return outcome(prepared);
        staged->phase=Phase::Prepared;staged->micro_destination=true;
        staged->source_object=node->get_instance_id();staged->source_resource=node->get_rid().get_id();
        staged->native_generation=liquid_policy_session_generation_;staged->owner_generation=generation;
        staged->space=space;staged->source_before=inventory(*source);staged->physical_before=physical;
        object_shard_m5_release_sleep_load();
        object_shard_m5_=std::move(staged);
        auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;
        d["material_domain"]="inert_redbrick_structural_only";
        d["schedule_policy"]="captured_lineage_frozen_no_semantic_processor";
        d["semantic_material_processor"]=false;
        d["schedule_equivalence"]="not_required_while_compact";
        return d;
    }
    if(operation=="original_compact_commit"){
        if(!diagnostic_fixture_||proof.tick!=0||mechanical_.physics_step!=0||!object_shard_m5_)
            return refuse("original_compact_frontier");
        auto& s=*object_shard_m5_;std::uint64_t tx{};
        if(s.phase!=Phase::Prepared||!s.micro_destination||!s.micro_resource.is_valid()||
            !mechanical_interval_detail::integer(identity,"transaction",tx,true)||tx!=s.reservation.transaction||
            s.owner_generation!=generation||s.native_generation!=liquid_policy_session_generation_||
            !node||node->get_instance_id()!=s.source_object||node->get_rid().get_id()!=s.source_resource)
            return refuse("original_compact_transaction");
        const auto* source=c.registry().find(s.reservation.source);
        if(!source)return refuse("original_compact_source_missing");
        const auto frozen=body(node,*source,s.candidate.parent_pose,true,s.space);
        if(!bool(frozen.get("verified",false)))return refuse("original_compact_source_detached_readback");
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(s.micro_resource,s.candidate.capture,s.space,true,installed,physical))
            return refuse("original_compact_actual_installation");
        installed.reservation=s.reservation;auto& p=installed.observation;
        p.resource={s.micro_resource.get_id(),s.space.get_id(),generation,s.reservation.generation};
        p.transaction=tx;p.reservation_generation=s.reservation.generation;
        p.component_digest=s.candidate.capture.component_digest;p.geometry_revision=os::kMicrofragmentGeometryRevision;
        p.completed_tick=0;p.physics_step=0;p.pose_serial=++s.micro_pose_serial;
        const os::FragmentPhysicalReceipt receipt{s.reservation,os::FragmentPhysicalKind::SourceFrozen,
            s.source_resource,0,source->payload_digest(),source->geometry().mask_digest,source->geometry().shape_digest,
            s.candidate.parent_pose};
        const auto admitted=c.admit_original_compact(installed,receipt);
        if(admitted!=os::Outcome::Accepted){s.phase=Phase::Quarantined;return outcome(admitted);}
        auto& resource=s.micro_resources[s.reservation.micro_slot];
        resource.resource=s.micro_resource;resource.transaction=tx;
        resource.destination_generation=s.reservation.generation;resource.installation=physical;
        object_shard_m5_seed_compact_frontier(s.reservation.micro_slot);
        s.micro_resource=RID();s.micro_installation=physical;s.physical_frozen=frozen;s.phase=Phase::Complete;++revision_;
        auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;
        d["material_domain"]="inert_redbrick_structural_only";
        d["schedule_policy"]="captured_lineage_frozen_no_semantic_processor";
        d["semantic_material_processor"]=false;
        d["schedule_equivalence"]="not_required_while_compact";
        return d;
    }
    if(operation=="inspect"||operation=="prepare"||operation=="prepare_micro"){
        if(object_shard_m5_&&object_shard_m5_->pending())return refuse("transfer_pending");
        if(operation!="inspect"&&object_shard_m5_&&object_shard_m5_->debris&&
            !object_shard_m5_->debris->before_managed_edit())return refuse("native_motion_witness_boundary");
        std::uint64_t id{},source_generation{};
        if(!mechanical_interval_detail::integer(identity,"id",id,true)||
            !mechanical_interval_detail::integer(identity,"generation",source_generation,true))
            return refuse("source_identity_required");
        const os::Handle handle{proof.session,id,source_generation};os::FragmentCandidate candidate;
        const auto inspected=c.inspect_fragment(handle,candidate);
        if(inspected!=os::Outcome::Accepted)return outcome(inspected);
        const auto* source=c.registry().find(handle);
        if(!source||!node||!node->is_inside_tree()||node->get_world_2d().is_null())
            return refuse("actual_source_body_required");
        const RID space=node->get_world_2d()->get_space();
        auto physical=body(node,*source,candidate.parent_pose,false,space);
        if(!bool(physical.get("verified",false)))return refuse("actual_source_installation_readback");
        if(operation=="inspect"){Dictionary d;d["ok"]=true;d["capture"]=capture(candidate);d["physical"]=physical;return d;}
        if(candidate.capture.atoms.size()>256)return refuse("experimental_transfer_atom_capacity");
        if(identity.has("dynamic")&&identity["dynamic"].get_type()!=Variant::BOOL)return refuse("dynamic_boolean_required");
        const bool micro=operation=="prepare_micro";
        const bool dynamic=!micro&&bool(identity.get("dynamic",false));
        // The actual-engine destination domain is narrower than the retained
        // native reference-holder API. A stationary request must not bypass the
        // ambient/zero-state policy simply because it requests no motion claim.
        for(const auto& a:candidate.capture.atoms)
            if(a.role!=os::Role::Structural||
                (a.payload.material!=cybersand::Material::RedBrick&&
                 !(dynamic&&(a.payload.material==cybersand::Material::Wood||
                             a.payload.material==cybersand::Material::SteelPlate)))||
                a.payload.state_a||a.payload.state_b||a.payload.temperature!=200)
                return refuse("m5_ambient_structural_redbrick_required");
        std::vector<m5_debris::Velocity> launch;
        if(dynamic)launch.reserve(candidate.capture.atoms.size());
        if(dynamic)for(const auto& a:candidate.capture.atoms){
            const m5_debris::Cell cell{a.payload.state_a,a.payload.temperature,
                static_cast<std::uint16_t>(a.payload.material),a.payload.state_b};
            if(!m5_debris::admissible(cell))return refuse("native_motion_payload_unsupported");
            const auto& pose=candidate.parent_pose;const auto& mass=candidate.parent_mass;
            const double cosine=std::cos(pose.rotation),sine=std::sin(pose.rotation);
            const double lx=double(a.source_index%candidate.capture.source_bounds.width)+.5;
            const double ly=double(a.source_index/candidate.capture.source_bounds.width)+.5;
            m5_debris::Velocity velocity;
            if(!m5_debris::inherited_velocity(pose.x+cosine*lx-sine*ly,pose.y+sine*lx+cosine*ly,
                pose.x+cosine*mass.com_x-sine*mass.com_y,pose.y+sine*mass.com_x+cosine*mass.com_y,
                pose.vx,pose.vy,pose.angular_velocity,velocity))return refuse("native_inherited_velocity_outside_q256_domain");
            launch.push_back(velocity);
        }
        if(!object_shard_m5_)object_shard_m5_=std::make_unique<ObjectShardM5State>();
        auto& s=*object_shard_m5_;
        if(dynamic&&!s.debris)s.debris=std::make_unique<m5_debris::world_v2::Lane>(
            *world_,proof.session,extent_.x,extent_.y,ObjectShardM5State::debris_capacity,
            m5_debris::world_v2::Contact::finite,
            m5_debris::world_v2::PeerSupport::provisional,
            m5_debris::world_v2::RestSupport::completed_hard_below,
            m5_debris::world_v2::GravityLaw::original_60_ballistic);
        if(dynamic&&(s.debris->held()||s.debris->active()+candidate.capture.atoms.size()>ObjectShardM5State::debris_capacity))
            return refuse("native_motion_capacity_or_hold");
        // A completed native tick advances the composition frontier even when
        // no body pose changed. Recompose the actual owned cohort at this
        // completed frontier before native reservation; this advances no time.
        if(!compose_shard_with_workbench_occupancy())return refuse("completed_composition_refresh");
        os::FragmentReservation reservation;
        const auto reserved=micro?c.prepare_microfragment_hold(handle,reservation):
            dynamic?c.prepare_native_debris_hold(handle,reservation):c.prepare_fragment_hold(handle,reservation);
        if(reserved!=os::Outcome::Accepted)return outcome(reserved);
        s.candidate=std::move(candidate);s.reservation=reservation;s.placement={};
        s.phase=Phase::Prepared;s.source_object=node->get_instance_id();s.source_resource=node->get_rid().get_id();
        s.native_generation=liquid_policy_session_generation_;s.owner_generation=generation;s.space=space;
        s.dynamic=dynamic;s.micro_destination=micro;s.motion_admitted=0;s.source_before=inventory(*source);s.physical_before=physical;
        s.launch_velocities=std::move(launch);
        s.physical_frozen={};s.physical_after={};s.last_credit_progress={};s.physical_credit_source={};
        s.native_credit.clear();s.installed_terrain.clear();
        auto d=successful_status();d["ok"]=true;d["accepted"]=true;return d;
    }

    if(!object_shard_m5_)return refuse("no_transfer");
    auto& s=*object_shard_m5_;std::uint64_t transaction{};
    if(!mechanical_interval_detail::integer(identity,"transaction",transaction,true)||
        transaction!=s.reservation.transaction||s.native_generation!=liquid_policy_session_generation_||
        s.owner_generation!=generation||!node||node->get_instance_id()!=s.source_object||
        node->get_rid().get_id()!=s.source_resource)return refuse("stale_transaction_resource");
    const auto* parent=c.registry().find(s.reservation.source);
    if(!parent)return refuse("source_generation_missing");
    #include "object_shard_m5_obstruction_probe.inc"
    if(operation=="cancel"){
        if(s.phase!=Phase::Prepared)return refuse("precommit_cancellation_only");
        const auto result=c.cancel_fragment_hold(s.reservation);
        if(result!=os::Outcome::Cancelled)return outcome(result);
        if(s.micro_destination)s.micro_resource=RID();
        s.phase=Phase::Cancelled;
    }else if(operation=="micro_reserved"){
        if(s.phase!=Phase::Prepared||!s.micro_destination||s.micro_resource.is_valid()||
            s.reservation.micro_slot>=c.registry().microfragments().size()||
            s.micro_resources[s.reservation.micro_slot].resource.is_valid()||
            c.registry().microfragments()[s.reservation.micro_slot].active)
            return refuse("micro_reservation_order");
        if(!identity.has("destination_resource")||identity["destination_resource"].get_type()!=Variant::RID)
            return refuse("actual_destination_resource_required");
        const RID rid=identity["destination_resource"];
        for(const auto& resource:s.micro_resources)
            if(resource.resource==rid)return refuse("micro_resource_already_owned");
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(rid,s.candidate.capture,s.space,false,installed,physical))return refuse("micro_reservation_readback");
        const auto& p=s.candidate.proposed_pose;const auto& observed=installed.observation;
        if(!near(observed.x,p.x)||!near(observed.y,p.y)||
            !near(std::remainder(observed.rotation-p.rotation,6.283185307179586),0.))
            return refuse("micro_prepared_pose");
        s.micro_resource=rid;s.micro_installation=physical;
    }else if(operation=="micro_install"){
        if(s.phase!=Phase::Geometry||!s.micro_destination||!s.micro_resource.is_valid()||
            s.reservation.micro_slot>=c.registry().microfragments().size()||
            s.micro_resources[s.reservation.micro_slot].resource.is_valid())
            return refuse("micro_installation_order");
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!micro_body(s.micro_resource,s.candidate.capture,s.space,true,installed,physical))
            return refuse("micro_actual_installation_readback");
        installed.reservation=s.reservation;auto& p=installed.observation;
        p.resource={s.micro_resource.get_id(),s.space.get_id(),s.owner_generation,s.reservation.generation};
        p.transaction=s.reservation.transaction;p.reservation_generation=s.reservation.generation;
        p.component_digest=s.candidate.capture.component_digest;p.geometry_revision=os::kMicrofragmentGeometryRevision;
        p.completed_tick=world_->completed_tick_index();p.physics_step=mechanical_.physics_step;
        p.pose_serial=++s.micro_pose_serial;
        const auto result=c.admit_microfragment(installed);
        if(result!=os::Outcome::Accepted)return outcome(result);
        auto& resource=s.micro_resources[s.reservation.micro_slot];
        resource.resource=s.micro_resource;resource.transaction=s.reservation.transaction;
        resource.destination_generation=s.reservation.generation;
        resource.installation=physical;resource.retirement={};
        object_shard_m5_seed_compact_frontier(s.reservation.micro_slot);
        s.micro_resource=RID();s.micro_installation=physical;s.phase=Phase::Complete;++revision_;
    }else if(operation=="frozen"||operation=="geometry"){
        const bool frozen=operation=="frozen";
        if(s.phase!=(frozen?Phase::Prepared:Phase::Debited))return refuse("duplicate_or_out_of_order_physical_acknowledgement");
        if(frozen&&s.micro_destination&&!s.micro_resource.is_valid())return refuse("micro_physical_reservation_required");
        os::PoseSample pose=s.candidate.parent_pose;
        if(!frozen){
            const auto current=c.m4_owner_readback();bool found=false;
            for(std::size_t i=0;i<current.copied_count;++i)if(current.bodies[i].shard==s.reservation.source){
                pose=current.bodies[i].pose;found=true;break;
            }
            if(!found)return refuse("source_pose_missing");
            pose.geometry_revision=parent->geometry().revision;
        }
        auto observed=body(node,*parent,pose,true,s.space);
        if(!bool(observed.get("verified",false)))return refuse("actual_frozen_geometry_readback");
        os::FragmentPhysicalReceipt receipt{s.reservation,
            frozen?os::FragmentPhysicalKind::SourceFrozen:os::FragmentPhysicalKind::SourceGeometryInstalled,
            static_cast<std::uint64_t>(node->get_rid().get_id()),world_->completed_tick_index(),
            parent->payload_digest(),parent->geometry().mask_digest,parent->geometry().shape_digest,pose};
        const auto result=c.acknowledge_fragment_hold(receipt);
        if(result!=os::Outcome::Accepted)return outcome(result);
        if(frozen){s.physical_frozen=observed;s.phase=Phase::Debited;}
        else{s.physical_after=observed;s.phase=Phase::Geometry;}
    }else if(operation=="reserve_placement"){
        if(s.phase!=Phase::Geometry||s.micro_destination)return refuse("placement_reservation_order");
        const auto result=c.prepare_fragment_placement(s.reservation,s.placement);
        if(result!=os::Outcome::Accepted)return outcome(result);
        s.phase=Phase::Placement;
    }else if(operation=="commit_placement"){
        if(s.phase!=Phase::Placement&&s.phase!=Phase::PartialCredit)return refuse("placement_commit_order");
        std::uint64_t expected_credited{},max_additional{};
        if(!mechanical_interval_detail::integer(identity,"expected_credited",expected_credited)||
            !mechanical_interval_detail::integer(identity,"max_additional",max_additional,true)||
            expected_credited>256||max_additional>256)return refuse("native_credit_cursor_and_budget_required");
        // A partial credit can remain pending across Main calls. Re-observe the
        // actual frozen source before each bounded continuation; the original
        // installation receipt is not a perpetual physical authorization.
        os::PoseSample current_pose{};bool found=false;
        const auto current=c.m4_owner_readback();
        for(std::size_t i=0;i<current.copied_count;++i)if(current.bodies[i].shard==s.reservation.source){
            current_pose=current.bodies[i].pose;found=true;break;
        }
        if(!found)return refuse("source_pose_missing");
        current_pose.geometry_revision=parent->geometry().revision;
        const auto observed=body(node,*parent,current_pose,true,s.space);
        if(!bool(observed.get("verified",false)))return refuse("actual_frozen_credit_source_readback");
        os::FragmentPlacementProgress progress;
        const auto result=c.advance_fragment_placement(s.placement,
            static_cast<std::uint32_t>(expected_credited),static_cast<std::uint32_t>(max_additional),progress);
        // A bounded return may expose this credited prefix before terrain ack.
        // Refresh existing motion against the authoritative mutation witnesses;
        // never hide an earlier nonempty cohort behind an unavailable snapshot.
        // Previously used empty lanes also require the new completed frontier.
        const bool motion_reconciled=!s.debris||s.debris->reconcile_owner_mutations();
        Dictionary step;step["contract_version"]=1;step["motion_reconciled"]=motion_reconciled;
        step["placement_transaction"]=number(progress.placement_transaction);
        step["completed_tick"]=number(progress.completed_tick);step["watch_revision"]=number(progress.watch_revision);
        step["credited_before"]=progress.credited_before;step["credited_after"]=progress.credited_after;
        step["total_atoms"]=progress.total_atoms;step["world_committed"]=progress.world_committed;
        step["requested_expected_credited"]=number(expected_credited);step["requested_max_additional"]=number(max_additional);
        step["outcome"]=os::outcome_name(result);s.last_credit_progress=step;s.physical_credit_source=observed;
        const auto& capture=s.candidate.capture;const auto& pose=s.candidate.parent_pose;
        // Capture only actual credited positions, including a known committed
        // prefix on failure. The canonical capture itself owns no extra matter.
        const auto credited=c.registry().fragment_hold().world_credited_atoms;
        for(std::size_t i=static_cast<std::size_t>(s.native_credit.size());i<credited&&i<capture.atoms.size();++i){
            const auto& a=capture.atoms[i];
            const auto x=static_cast<std::int64_t>(pose.x)+a.source_index%capture.source_bounds.width;
            const auto y=static_cast<std::int64_t>(pose.y)+a.source_index/capture.source_bounds.width;
            const auto cell=c.inspect_world(x,y);Dictionary item=atom(a);
            item["position"]=values({double(x),double(y)});
            item["x"]=x;item["y"]=y;
            item["material"]=static_cast<int>(cell.material);item["state_a"]=cell.state_a;
            item["state_b"]=cell.state_b;item["temperature"]=cell.temperature;
            item["native_occupancy"]=world_->transient_obstacle_at(x,y)!=0;s.native_credit.push_back(item);
        }
        if(progress.credited_after>progress.credited_before)++revision_;
        if(result==os::Outcome::Quarantined||!motion_reconciled)s.phase=Phase::Quarantined;
        else if(result==os::Outcome::Accepted)s.phase=progress.world_committed?Phase::Credited:Phase::PartialCredit;
        if(!motion_reconciled){auto d=object_shard_m5_status();d["ok"]=false;d["accepted"]=false;
            d["reason"]="native_credit_motion_reconciliation_quarantined";return d;}
        if(result!=os::Outcome::Accepted){auto d=object_shard_m5_status();d["ok"]=false;d["accepted"]=false;
            d["reason"]=os::outcome_name(result);d["outcome"]=os::outcome_name(result);return d;}
    }else if(operation=="terrain"){
        if(s.phase!=Phase::Credited)return refuse("terrain_acknowledgement_order");
        if(terrain_nodes.size()>256)return refuse("terrain_observation_capacity");
        auto* p=PhysicsServer2D::get_singleton();if(!p)return refuse("physics_server_missing");
        std::vector<os::TerrainReceipt> installed;const auto required=c.fragment_placement_terrain();
        installed.reserve(required.size());Array physical;
        const auto& snapshot=c.snapshot(false);
        for(const auto& wanted:required){
            const os::TerrainChunk* chunk=nullptr;
            for(const auto& possible:snapshot.terrain_chunks)if(possible.identity==wanted){chunk=&possible;break;}
            if(!chunk)return refuse("native_terrain_identity_changed");
            StaticBody2D* terrain=nullptr;std::size_t matches=0;
            for(std::int64_t i=0;i<terrain_nodes.size();++i){
                if(terrain_nodes[i].get_type()!=Variant::DICTIONARY)return refuse("terrain_node_schema");
                const Dictionary entry=terrain_nodes[i];std::uint64_t id{};
                if(!mechanical_interval_detail::integer(entry,"id",id)||!entry.has("node")||
                    entry["node"].get_type()!=Variant::OBJECT)return refuse("terrain_node_identity");
                if(id==wanted.id){++matches;terrain=Object::cast_to<StaticBody2D>(static_cast<Object*>(entry["node"]));}
            }
            if(matches!=1||!terrain||!terrain->is_inside_tree()||!scene_shape_policy(terrain))return refuse("actual_terrain_node_required");
            const RID rid=terrain->get_rid();Array geometry;
            const Transform2D transform=p->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
            if(!rid.is_valid()||p->body_get_object_instance_id(rid)!=terrain->get_instance_id()||
                p->body_get_space(rid)!=s.space||p->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_STATIC||
                p->body_get_collision_layer(rid)!=1||p->body_get_collision_mask(rid)!=1||
                !transform.is_equal_approx(Transform2D{})||!shapes(p,rid,chunk->rectangles,geometry,chunk->x,chunk->y))
                return refuse("actual_terrain_installation_readback");
            Dictionary row;row["id"]=wanted.id;row["revision"]=number(wanted.revision);row["digest"]=number(wanted.digest);
            row["resource_id"]=number(rid.get_id());row["instance_id"]=number(terrain->get_instance_id());row["space_id"]=number(s.space.get_id());
            row["shapes"]=geometry;row["verified"]=true;physical.push_back(row);installed.push_back(wanted);
        }
        const auto result=c.acknowledge_fragment_placement(s.placement,installed);
        if(result!=os::Outcome::Accepted)return outcome(result);
        s.installed_terrain=physical;s.phase=Phase::Complete;
        bool motion_complete=true;
        if(s.dynamic){
            const auto& capture=s.candidate.capture;const auto& pose=s.candidate.parent_pose;
            for(std::size_t i=0;i<capture.atoms.size();++i){
                const auto& a=capture.atoms[i];
                const auto x=static_cast<int>(pose.x)+static_cast<int>(a.source_index%capture.source_bounds.width);
                const auto y=static_cast<int>(pose.y)+static_cast<int>(a.source_index/capture.source_bounds.width);
                // Validated before debit against the same actual frozen pose.
                // Unit conversion: cell units/s -> q256 per native interval.
                const auto velocity=s.launch_velocities.at(i);
                const m5_debris::Cell payload{a.payload.state_a,a.payload.temperature,
                    static_cast<std::uint16_t>(a.payload.material),a.payload.state_b};
                const auto admitted=s.debris->adopt_material(world_->material_audition_world_id(),
                    world_->completed_tick_index(),{x,y},payload,velocity);
                Dictionary item=s.native_credit[static_cast<std::int64_t>(i)];
                item["initial_velocity_q"]=values({double(velocity.x),double(velocity.y)});
                item["motion_admission"]=static_cast<int>(admitted);
                if(admitted==m5_debris::Admission::accepted)++s.motion_admitted;
                else motion_complete=false;
            }
        }
        if(s.dynamic&&!object_shard_m5_publish_motion_claims())
            return refuse("material_credited_motion_census_pending");
        if(!motion_complete){auto d=object_shard_m5_status();d["ok"]=false;d["accepted"]=false;
            d["reason"]="material_credited_motion_admission_incomplete";return d;}
    }else return refuse("unknown_operation");
    auto d=successful_status();d["ok"]=true;d["accepted"]=true;return d;
}catch(const std::exception& error){
    if(object_shard_m5_&&object_shard_m5_->native_edit.pending)
        object_shard_m5_->native_edit.quarantined=true;
    if(object_shard_m5_&&object_shard_m5_->micro_retirement.pending())
        object_shard_m5_->micro_retirement.phase=ObjectShardM5State::MicroRetirement::Phase::Quarantined;
    record_native_failure("M5 owner bridge",error.what());
    Dictionary d;d["ok"]=false;d["accepted"]=false;d["reason"]="m5_exception_committed_state_retained";return d;
}catch(...){
    if(object_shard_m5_&&object_shard_m5_->native_edit.pending)
        object_shard_m5_->native_edit.quarantined=true;
    if(object_shard_m5_&&object_shard_m5_->micro_retirement.pending())
        object_shard_m5_->micro_retirement.phase=ObjectShardM5State::MicroRetirement::Phase::Quarantined;
    record_native_failure("M5 owner bridge","unknown exception");
    Dictionary d;d["ok"]=false;d["accepted"]=false;d["reason"]="m5_exception_committed_state_retained";return d;
}

bool CyberNativeCellWorld::object_shard_m5_publish_motion_claims() {
    if (!shard_owner()) return false;
    auto& coordinator=*shard_lab_->coordinator_;
    if (!object_shard_m5_ || !object_shard_m5_->debris)
        return coordinator.set_protected_motion_claims({}).outcome==cybersand::object_shard::Outcome::Accepted;
    auto& state=*object_shard_m5_;
    const auto count=state.debris->copy_motion_claims(state.debris_claim_scratch);
    if (count==std::numeric_limits<std::size_t>::max()) return false;
    for (std::size_t i=0;i<count;++i) {
        const auto& source=state.debris_claim_scratch[i];
        state.protected_claim_scratch[i]={
            source.position.x,source.position.y,
            {static_cast<cybersand::Material>(source.cell.material),source.cell.a,source.cell.b,source.cell.temperature},
            source.serial,source.velocity.x,source.velocity.y,source.residual.velocity,source.witness,true};
    }
    auto claims=std::span(state.protected_claim_scratch.data(),count);
    std::sort(claims.begin(),claims.end(),[](const auto& a,const auto& b) {
        return std::pair{a.y,a.x}<std::pair{b.y,b.x};
    });
    return coordinator.set_protected_motion_claims(claims).outcome==cybersand::object_shard::Outcome::Accepted;
}

Dictionary CyberNativeCellWorld::object_shard_m5_accept_motion(const Array& poses) {
    using namespace m5_bridge;
    if(!Thread::is_main_thread()||!mechanical_owner()||!mechanical_.internal_operation||
        mechanical_.phase!=MechanicalPhase::Prepared||!object_shard_m5_||!shard_owner())
        return mechanical_result(false,"micro_completed_owner_required");
    auto& s=*object_shard_m5_;auto& c=*shard_lab_->coordinator_;
    std::array<os::MicrofragmentObservation,os::kMicrofragmentSlots> observations{};
    std::size_t count=0;Array physical_rows;
    const auto slots=c.registry().microfragments();
    // Read every actual resource before submitting any pose. One bad readback
    // refuses the complete cohort after the real solver step; it cannot publish
    // a mixture of old and new compact frontiers or invent a solver rollback.
    for(std::size_t slot=0;slot<slots.size();++slot) {
        const auto& micro=slots[slot];if(!micro.active)continue;
        const auto& resource=s.micro_resources[slot];
        if(micro.quarantined||!resource.resource.is_valid()||
            resource.resource.get_id()!=micro.observation.resource.resource_id||
            resource.transaction!=micro.observation.transaction||
            resource.destination_generation!=micro.observation.resource.destination_generation)
            return mechanical_result(false,"micro_custody_or_resource_missing");
        os::MicrofragmentInstallation actual;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,s.space,true,actual,physical))
            return mechanical_result(false,"micro_completed_resource_readback");
        auto& p=observations[count++];p=actual.observation;
        // The selected backend exposes atan2's principal angle. Preserve the
        // continuous branch of the last completed native observation, as the
        // full-body owner already does. Otherwise crossing -pi/+pi invents a
        // nearly complete revolution and falsely rejects a modest real step.
        // This conversion belongs only at actual-resource readback: native
        // motion admission still sees the unwrapped interval and retains its
        // existing angular, COM travel and work bounds without modulo folding.
        const double wrapped_rotation=p.rotation;
        constexpr double turn=6.28318530717958647692;
        p.rotation=micro.observation.rotation+std::remainder(
            wrapped_rotation-std::remainder(micro.observation.rotation,turn),turn);
        physical["wrapped_rotation"]=wrapped_rotation;
        physical["continuous_rotation"]=p.rotation;
        p.resource=micro.observation.resource;p.transaction=micro.observation.transaction;
        p.reservation_generation=micro.observation.reservation_generation;
        p.component_digest=micro.capture.component_digest;p.geometry_revision=os::kMicrofragmentGeometryRevision;
        p.completed_tick=world_->completed_tick_index();p.physics_step=mechanical_.physics_step;
        p.pose_serial=++s.micro_pose_serial;physical["slot"]=int(slot);physical_rows.push_back(physical);
        s.micro_resources[slot].completed_transform=PhysicsServer2D::get_singleton()->body_get_state(resource.resource,PhysicsServer2D::BODY_STATE_TRANSFORM);
        s.micro_resources[slot].completed_pose_serial=p.pose_serial;
    }
    if(count==0)return mechanical_result(false,"micro_custody_or_resource_missing");
    const auto before=c.world_material_revision();
    auto result=shard_lab_->advance_native(poses,false,String(),Array(),std::span(observations.data(),count));
    if(c.world_material_revision()!=before)++revision_;
    result["microfragment_physical"]=physical_rows[0];
    result["microfragment_physical_cohort"]=physical_rows;
    result["microfragment_observation"]=micro_observation(c.registry().microfragment().observation);
    Array completed;
    for(const auto& micro:c.registry().microfragments())if(micro.active)completed.push_back(micro_observation(micro.observation));
    result["microfragment_observation_cohort"]=completed;
    return result;
}

// Independent selected-resource readback for a completed segment's velocity-
// only compact response. The caller's values are compared to the exact native
// target; the captured transform proves that no pose was changed in the ACK.
bool CyberNativeCellWorld::object_shard_m5_contact_readback(const Array& rows,
        std::span<cybersand::object_shard::MicrofragmentObservation> output,std::size_t& count) {
    using namespace m5_bridge;count=0;
    if(!object_shard_m5_ || !shard_owner())return rows.is_empty();
    auto& state=*object_shard_m5_;auto& coordinator=*shard_lab_->coordinator_;
    if(rows.size()!=static_cast<int64_t>(coordinator.registry().microfragment_count()) ||
        rows.size()>static_cast<int64_t>(output.size()))return false;
    auto* server=PhysicsServer2D::get_singleton();if(!server)return false;
    std::array<bool,os::kMicrofragmentSlots> seen{};
    const auto slots=coordinator.registry().microfragments();
    for(int64_t index=0;index<rows.size();++index) {
        if(rows[index].get_type()!=Variant::DICTIONARY)return false;
        const Dictionary supplied=rows[index];std::size_t slot=0;
        while(slot<slots.size() && (!slots[slot].active ||
            supplied.get("resource_id",Variant())!=Variant(number(slots[slot].observation.resource.resource_id))))++slot;
        if(slot==slots.size() || seen[slot])return false;seen[slot]=true;
        const auto& micro=slots[slot];auto& resource=state.micro_resources[slot];
        if(micro.quarantined || resource.completed_pose_serial!=micro.observation.pose_serial ||
            resource.resource.get_id()!=micro.observation.resource.resource_id ||
            resource.transaction!=micro.observation.transaction ||
            resource.destination_generation!=micro.observation.resource.destination_generation)return false;
        auto expected=micro.observation;bool rewind=false;
        for(const auto& response:coordinator.protected_motion_responses())
            if(response.compact_slot==slot){expected=response.compact_after;rewind=response.pose_rewind;}
        if(supplied!=micro_observation(expected))return false;
        // An opt-in arrest restores exactly the previous completed transform.
        if(rewind && resource.previous_pose_serial==0)return false;
        const Transform2D target=rewind ? resource.previous_transform : resource.completed_transform;
        const Transform2D held=server->body_get_state(resource.resource,PhysicsServer2D::BODY_STATE_TRANSFORM);
        // A restored transform keeps its exact origin; the backend re-derives
        // its binary32 basis from the stored angle (<= 1e-5 per component).
        constexpr real_t basis_tolerance=static_cast<real_t>(1.0e-5);
        const bool pose_matches=rewind ?
            (held.columns[2]==target.columns[2] &&
             std::abs(held.columns[0].x-target.columns[0].x)<=basis_tolerance &&
             std::abs(held.columns[0].y-target.columns[0].y)<=basis_tolerance &&
             std::abs(held.columns[1].x-target.columns[1].x)<=basis_tolerance &&
             std::abs(held.columns[1].y-target.columns[1].y)<=basis_tolerance) : held==target;
        os::MicrofragmentInstallation actual;Dictionary physical;
        if(!micro_body(resource.resource,micro.capture,state.space,true,actual,physical) || !pose_matches ||
            actual.observation.x!=expected.x || actual.observation.y!=expected.y ||
            actual.observation.vx!=expected.vx || actual.observation.vy!=expected.vy ||
            actual.observation.angular_velocity!=expected.angular_velocity ||
            actual.observation.sleeping!=expected.sleeping)return false;
        // The restored transform is now this resource's completed frontier: a
        // later arrest must return to it, never to the discarded solver pose.
        if(rewind)resource.completed_transform=held;
        output[count++]=expected;
    }
    return true;
}

// M5-TOWER-CONTINUATION-006. Seeds (or clears) one compact slot's exact rewind
// frontier from its actual resource and native observation. Called on every
// installation (original, microfragment, split child), on slot release, and
// before each prepared segment while contact arrest is enabled, so reuse,
// recut and installation can never leave a previous occupant's frontier.
void CyberNativeCellWorld::object_shard_m5_seed_compact_frontier(std::size_t slot, bool previous_only) {
    if(!object_shard_m5_ || slot>=object_shard_m5_->micro_resources.size()) return;
    auto& resource=object_shard_m5_->micro_resources[slot];
    std::uint64_t serial=0;Transform2D transform;
    auto* server=PhysicsServer2D::get_singleton();
    if(resource.resource.is_valid() && server && shard_owner()) {
        const auto slots=shard_lab_->coordinator_->registry().microfragments();
        if(slot<slots.size() && slots[slot].active &&
            slots[slot].observation.resource.resource_id==resource.resource.get_id()) {
            serial=slots[slot].observation.pose_serial;
            transform=server->body_get_state(resource.resource,PhysicsServer2D::BODY_STATE_TRANSFORM);
        }
    }
    resource.previous_transform=transform;resource.previous_pose_serial=serial;
    if(!previous_only) {resource.completed_transform=transform;resource.completed_pose_serial=serial;}
}
