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
    case Phase::Placement:return "DestinationReserved";case Phase::Credited:return "WorldCommitted";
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
    if(!transform.is_equal_approx(Transform2D(pose.rotation,Vector2(pose.x,pose.y)))||
        !near(velocity.x,pose.vx)||!near(velocity.y,pose.vy)||!near(angular,pose.angular_velocity)||
        !near(mass,expected.mass)||!near(inertia,expected.inertia)||
        !near(com.x,expected.com_x)||!near(com.y,expected.com_y)||!shapes(p,rid,shard.geometry().shapes,geometry))return d;
    d["verified"]=true;d["resource_id"]=number(rid.get_id());d["instance_id"]=number(node->get_instance_id());
    d["space_id"]=number(installed_space.get_id());d["admitted_space_id"]=number(space.get_id());
    d["pose"]=values({transform.get_origin().x,transform.get_origin().y,transform.get_rotation(),velocity.x,velocity.y,angular});
    d["mass"]=mass;d["inertia"]=inertia;d["com"]=values({com.x,com.y});d["shapes"]=geometry;
    d["frozen"]=frozen;d["geometry_revision"]=number(shard.geometry().revision);return d;
}
} // namespace m5_bridge


Dictionary CyberNativeCellWorld::object_shard_m5_status() const {
    using namespace m5_bridge;
    Dictionary d;d["schema"]="cybersand.m5.actual-owner.v1";d["experimental"]=true;
    d["enabled"]=bool(object_shard_m5_);d["ordinary_full_body_limit"]=16;
    if(!Thread::is_main_thread()||!mechanical_owner()||!shard_owner()||!world_) {
        d["ok"]=false;d["reason"]="exclusive_main_owner_required";return d;
    }
    d["ok"]=true;d["tick"]=static_cast<std::int64_t>(world_->completed_tick_index());
    d["world_identity"]=number(world_->material_audition_world_id());
    d["native_instance_id"]=number(get_instance_id());
    if(!object_shard_m5_){d["phase"]="Idle";return d;}
    const auto& s=*object_shard_m5_;const auto& c=*shard_lab_->coordinator_;
    d["phase"]=phase(s.phase);d["pending"]=s.pending();d["dynamic"]=s.dynamic;
    d["transaction"]=number(s.reservation.transaction);
    d["destination_generation"]=number(s.reservation.generation);
    d["source_resource_id"]=number(s.source_resource);d["source_object_id"]=number(s.source_object);
    d["world_incarnation"]=number(s.reservation.world_incarnation);
    d["owner_generation"]=number(s.owner_generation);d["capture"]=capture(s.candidate);
    d["source_before"]=s.source_before.duplicate(true);
    if(const auto* source=c.registry().find(s.reservation.source))d["source_after"]=inventory(*source);
    d["physical_before"]=s.physical_before.duplicate(true);d["physical_frozen"]=s.physical_frozen.duplicate(true);
    d["physical_after"]=s.physical_after.duplicate(true);
    d["native_credit"]=s.native_credit.duplicate(true);d["installed_terrain"]=s.installed_terrain.duplicate(true);
    const auto& hold=c.registry().fragment_hold();Array held;
    for(const auto& a:hold.inventory())held.push_back(atom(a));
    d["held_inventory"]=held;d["held_atoms"]=held.size();d["committed_atoms"]=hold.committed_atoms;
    d["world_credited_atoms"]=hold.world_credited_atoms;
    d["motion_admitted"]=s.motion_admitted;d["motion_capacity"]=int(ObjectShardM5State::debris_capacity);
    d["transfer_atom_limit"]=256;
    if(s.debris){
        Dictionary stats;const auto& t=s.debris->stats();
#define M5_COUNT(name) stats[#name]=number(t.name)
        M5_COUNT(admitted);M5_COUNT(deposited);M5_COUNT(revoked);M5_COUNT(contacts);
        M5_COUNT(queries);M5_COUNT(relocations);M5_COUNT(intervals);M5_COUNT(updates);
        M5_COUNT(peer_contacts);M5_COUNT(motion_ns);M5_COUNT(native_ns);M5_COUNT(publication_ns);
#undef M5_COUNT
#define M5_SIGNED(name) stats[#name]=t.name
        M5_SIGNED(launch_x);M5_SIGNED(launch_y);M5_SIGNED(gravity_y);M5_SIGNED(clamp_y);
        M5_SIGNED(contact_x);M5_SIGNED(contact_y);M5_SIGNED(revoked_x);M5_SIGNED(revoked_y);
#undef M5_SIGNED
        stats["active"]=number(s.debris->active());d["debris"]=stats;
        d["debris_stats"]=stats;d["motion_active"]=number(s.debris->active());
        d["motion_storage_lower_bound"]=number(s.debris->storage_lower_bound());
        d["motion_held"]=s.debris->held();
        try{
            const auto observation=s.debris->completed();Array motion;
            for(const auto& p:observation.motion){
                Dictionary item;const auto cell=m5_debris::world_v2::floor_cell(p.q);
                item["position"]=values({double(cell.x),double(cell.y)});
                item["material"]=p.cell.material;item["velocity_q"]=values({double(p.v.x),double(p.v.y)});
                item["serial"]=number(p.id);motion.push_back(item);
            }
            d["motion"]=motion;d["motion_frontier"]=number(observation.completed_tick);
            d["motion_lane_generation"]=number(observation.lane_generation);
        }catch(const std::exception&){d["motion_observation_available"]=false;}
    }
    return d;
}

Dictionary CyberNativeCellWorld::object_shard_m5_action(const String& operation,
        const Dictionary& identity,Object* source_body,const Array& terrain_nodes) try {
    using namespace m5_bridge;
    auto refuse=[&](const char* reason){
        Dictionary d;d["ok"]=false;d["accepted"]=false;d["reason"]=reason;return d;
    };
    auto outcome=[&](os::Outcome value){
        auto d=refuse(os::outcome_name(value));d["outcome"]=os::outcome_name(value);return d;
    };
    if(!Thread::is_main_thread()||!mechanical_owner()||!mechanical_.bound||!shard_owner()||
        !world_||world_->has_failed()||world_->is_tick_in_progress()||shard_quarantined_)
        return refuse("exclusive_completed_main_owner_required");
    if(mechanical_.internal_operation||mechanical_.committing_tick||
        mechanical_.phase==MechanicalPhase::Ready||mechanical_.phase==MechanicalPhase::Prepared||mechanical_.phase==MechanicalPhase::AwaitingNativeTick||
        mechanical_.phase==MechanicalPhase::Partial||mechanical_.phase==MechanicalPhase::Held)
        return refuse("mechanical_interval_pending");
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
    if(operation=="edit_barrier"){
        if(object_shard_m5_&&object_shard_m5_->pending())return refuse("committed_or_prepared_custody_pending");
        if(object_shard_m5_&&object_shard_m5_->debris&&!object_shard_m5_->debris->before_external_edit())
            return refuse("motion_claim_boundary");
        auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;return d;
    }
    auto* node=Object::cast_to<RigidBody2D>(source_body);
    if(operation=="inspect"||operation=="prepare"){
        if(object_shard_m5_&&object_shard_m5_->pending())return refuse("transfer_pending");
        if(operation=="prepare"&&object_shard_m5_&&object_shard_m5_->debris&&
            object_shard_m5_->debris->active()!=0)return refuse("active_motion_requires_explicit_edit_barrier");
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
        const bool dynamic=identity.get("dynamic",false);
        if(dynamic)for(const auto& a:candidate.capture.atoms){
            const m5_debris::Cell cell{a.payload.state_a,a.payload.temperature,
                static_cast<std::uint8_t>(a.payload.material),a.payload.state_b};
            if(!m5_debris::admissible(cell))return refuse("native_motion_payload_unsupported");
        }
        if(!object_shard_m5_)object_shard_m5_=std::make_unique<ObjectShardM5State>();
        auto& s=*object_shard_m5_;
        if(dynamic&&!s.debris)s.debris=std::make_unique<m5_debris::world_v2::Lane>(
            *world_,proof.session,extent_.x,extent_.y,ObjectShardM5State::debris_capacity,
            m5_debris::world_v2::Contact::finite);
        if(dynamic&&(s.debris->held()||s.debris->active()+candidate.capture.atoms.size()>ObjectShardM5State::debris_capacity))
            return refuse("native_motion_capacity_or_hold");
        os::FragmentReservation reservation;
        const auto reserved=c.prepare_fragment_hold(handle,reservation);
        if(reserved!=os::Outcome::Accepted)return outcome(reserved);
        s.candidate=std::move(candidate);s.reservation=reservation;s.placement={};
        s.phase=Phase::Prepared;s.source_object=node->get_instance_id();s.source_resource=node->get_rid().get_id();
        s.native_generation=liquid_policy_session_generation_;s.owner_generation=generation;s.space=space;
        s.dynamic=dynamic;s.motion_admitted=0;s.source_before=inventory(*source);s.physical_before=physical;
        s.physical_frozen={};s.physical_after={};s.native_credit.clear();s.installed_terrain.clear();
        auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;return d;
    }

    if(!object_shard_m5_)return refuse("no_transfer");
    auto& s=*object_shard_m5_;std::uint64_t transaction{};
    if(!mechanical_interval_detail::integer(identity,"transaction",transaction,true)||
        transaction!=s.reservation.transaction||s.native_generation!=liquid_policy_session_generation_||
        s.owner_generation!=generation||!node||node->get_instance_id()!=s.source_object||
        node->get_rid().get_id()!=s.source_resource)return refuse("stale_transaction_resource");
    const auto* parent=c.registry().find(s.reservation.source);
    if(!parent)return refuse("source_generation_missing");
    if(operation=="cancel"){
        if(s.phase!=Phase::Prepared)return refuse("precommit_cancellation_only");
        const auto result=c.cancel_fragment_hold(s.reservation);
        if(result!=os::Outcome::Cancelled)return outcome(result);
        s.phase=Phase::Cancelled;
    }else if(operation=="frozen"||operation=="geometry"){
        const bool frozen=operation=="frozen";
        if(s.phase!=(frozen?Phase::Prepared:Phase::Debited))return refuse("duplicate_or_out_of_order_physical_acknowledgement");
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
        if(s.phase!=Phase::Geometry)return refuse("placement_reservation_order");
        const auto result=c.prepare_fragment_placement(s.reservation,s.placement);
        if(result!=os::Outcome::Accepted)return outcome(result);
        s.phase=Phase::Placement;
    }else if(operation=="commit_placement"){
        if(s.phase!=Phase::Placement)return refuse("placement_commit_order");
        const auto result=c.commit_fragment_placement(s.placement);
        if(result!=os::Outcome::Accepted)return outcome(result);
        s.phase=Phase::Credited;++revision_;
        const auto& capture=s.candidate.capture;const auto& pose=s.candidate.parent_pose;
        for(const auto& a:capture.atoms){
            const auto x=static_cast<std::int64_t>(pose.x)+a.source_index%capture.source_bounds.width;
            const auto y=static_cast<std::int64_t>(pose.y)+a.source_index/capture.source_bounds.width;
            const auto cell=c.inspect_world(x,y);Dictionary item=atom(a);
            item["position"]=values({double(x),double(y)});
            item["x"]=x;item["y"]=y;
            item["material"]=static_cast<int>(cell.material);item["state_a"]=cell.state_a;
            item["state_b"]=cell.state_b;item["temperature"]=cell.temperature;
            item["native_occupancy"]=world_->transient_obstacle_at(x,y)!=0;s.native_credit.push_back(item);
        }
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
            const auto& mass=s.candidate.parent_mass;
            for(std::size_t i=0;i<capture.atoms.size();++i){
                const auto& a=capture.atoms[i];
                const auto x=static_cast<int>(pose.x)+static_cast<int>(a.source_index%capture.source_bounds.width);
                const auto y=static_cast<int>(pose.y)+static_cast<int>(a.source_index/capture.source_bounds.width);
                const double rx=double(a.source_index%capture.source_bounds.width)+.5-mass.com_x;
                const double ry=double(a.source_index/capture.source_bounds.width)+.5-mass.com_y;
                // This route is stationary and grid-aligned by native admission.
                // Unit conversion is pixels/second -> q256/native 1/60 interval.
                const m5_debris::Velocity velocity{
                    static_cast<int>(std::llround((pose.vx-pose.angular_velocity*ry)*256./60.)),
                    static_cast<int>(std::llround((pose.vy+pose.angular_velocity*rx)*256./60.))};
                const m5_debris::Cell payload{a.payload.state_a,a.payload.temperature,
                    static_cast<std::uint8_t>(a.payload.material),a.payload.state_b};
                const auto admitted=s.debris->adopt_material(world_->material_audition_world_id(),
                    world_->completed_tick_index(),{x,y},payload,velocity);
                Dictionary item=s.native_credit[static_cast<std::int64_t>(i)];
                item["motion_admission"]=static_cast<int>(admitted);
                if(admitted==m5_debris::Admission::accepted)++s.motion_admitted;
                else motion_complete=false;
            }
        }
        if(!motion_complete){auto d=object_shard_m5_status();d["ok"]=false;d["accepted"]=false;
            d["reason"]="material_credited_motion_admission_incomplete";return d;}
    }else return refuse("unknown_operation");
    auto d=object_shard_m5_status();d["ok"]=true;d["accepted"]=true;return d;
}catch(const std::exception& error){
    record_native_failure("M5 owner bridge",error.what());
    Dictionary d;d["ok"]=false;d["accepted"]=false;d["reason"]="m5_exception_committed_state_retained";return d;
}catch(...){
    record_native_failure("M5 owner bridge","unknown exception");
    Dictionary d;d["ok"]=false;d["accepted"]=false;d["reason"]="m5_exception_committed_state_retained";return d;
}
