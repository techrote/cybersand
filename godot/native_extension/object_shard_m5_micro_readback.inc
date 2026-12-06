// Included inside m5_bridge. These observations come from the live selected
// PhysicsServer, not from the caller's claimed resource id or predicted pose.
Dictionary micro_observation(const os::MicrofragmentObservation& p) {
    Dictionary d;
    d["resource_id"]=number(p.resource.resource_id);d["space_id"]=number(p.resource.space_id);
    d["owner_generation"]=number(p.resource.owner_generation);
    d["destination_generation"]=number(p.resource.destination_generation);
    d["transaction"]=number(p.transaction);d["reservation_generation"]=number(p.reservation_generation);
    d["component_digest"]=number(p.component_digest);d["geometry_revision"]=number(p.geometry_revision);
    d["completed_tick"]=number(p.completed_tick);d["physics_step"]=number(p.physics_step);
    d["pose_serial"]=number(p.pose_serial);d["sleeping"]=p.sleeping;
    d["pose"]=values({p.x,p.y,p.rotation,p.vx,p.vy,p.angular_velocity});return d;
}

const char* micro_retirement_phase(ObjectShardM5State::MicroRetirement::Phase p) {
    using P=ObjectShardM5State::MicroRetirement::Phase;
    switch(p) {
    case P::Empty:return "Empty";case P::Prepared:return "Prepared";case P::Frozen:return "Frozen";
    case P::PartialCredit:return "WorldPartiallyCommitted";case P::Credited:return "WorldCommitted";
    case P::Terrain:return "TerrainInstalled";case P::Complete:return "Complete";case P::Quarantined:return "Quarantined";
    }
    return "Invalid";
}

Dictionary micro_retirement_status(const ObjectShardM5State::MicroRetirement& r,bool full=true) {
    Dictionary d;d["phase"]=micro_retirement_phase(r.phase);d["pending"]=r.pending();
    d["transaction"]=number(r.reservation.transaction);d["slot"]=int(r.reservation.slot);
    d["destination_generation"]=number(r.reservation.source.resource.destination_generation);
    d["original_transaction"]=number(r.reservation.source.transaction);
    d["completed_tick"]=number(r.reservation.completed_tick);
    d["watch_generation"]=number(r.reservation.watch_generation);
    d["watch_incarnation"]=number(r.reservation.watch_incarnation);
    d["watch_revision"]=number(r.reservation.watch_revision);
    d["world_credited_atoms"]=int(r.credited);d["total_atoms"]=int(r.capture.atoms.size());
    d["source_observation"]=micro_observation(r.reservation.source);
    d["component_digest"]=number(r.reservation.component_digest);
    d["projected_origin"]=values({double(r.reservation.projected_x),double(r.reservation.projected_y)});
    d["maximum_projection_residual"]=r.reservation.maximum_projection_residual;
    d["projection_residual_limit"]=os::kMicrofragmentRetirementMaxResidual;
    d["bounds"]=values({double(r.capture.bounds.x),double(r.capture.bounds.y),
        double(r.capture.bounds.width),double(r.capture.bounds.height)});
    if(full) {
    Array atoms;for(const auto& a:r.capture.atoms)atoms.push_back(atom(a));d["captured_atoms"]=atoms;
    d["physical_before"]=r.physical_before.duplicate(true);d["physical_frozen"]=r.physical_frozen.duplicate(true);
    d["progress"]=r.progress.duplicate(true);d["native_credit"]=r.native_credit.duplicate(true);
    d["native_support_prepared"]=r.native_support_prepared.duplicate(true);
    d["native_support"]=r.native_support.duplicate(true);
    d["installed_terrain"]=r.installed_terrain.duplicate(true);d["receipt"]=r.receipt.duplicate(true);
    }
    d["scope"]="ambient RedBrick resting native deposition; bounded explicit projection residual";
    return d;
}

bool micro_body(RID rid,const os::FragmentCapture& capture,RID space,bool installed,
        os::MicrofragmentInstallation& result,Dictionary& evidence,bool reserved_in_space=false) {
    evidence.clear();evidence["verified"]=false;
    auto* server=PhysicsServer2D::get_singleton();
    if(!server||!rid.is_valid()||!space.is_valid())return false;
    if(server->body_get_object_instance_id(rid)!=0)return false; // compact raw resource
    if(installed) {
        if(server->body_get_space(rid)!=space||server->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_RIGID||
            server->body_get_collision_layer(rid)!=1||server->body_get_collision_mask(rid)!=1)return false;
    }else {
        // A newly reserved body is installed collision-disabled in the admitted
        // space, matching the full-body reservation lifecycle. A frozen source
        // for retirement/recutting must instead be detached. These are distinct
        // ownership frontiers; accepting either indiscriminately would weaken
        // the irreversible-source freeze witness.
        const auto actual_space=server->body_get_space(rid);
        if((reserved_in_space ? actual_space!=space : actual_space.is_valid())||
            server->body_get_mode(rid)!=PhysicsServer2D::BODY_MODE_STATIC||
            server->body_get_collision_layer(rid)!=0||server->body_get_collision_mask(rid)!=0)return false;
    }
    const int count=server->body_get_shape_count(rid);
    if(count<1||count>static_cast<int>(os::kMicrofragmentShapes))return false;
    result.shape_count=static_cast<std::uint32_t>(count);
    Array shapes;
    for(int i=0;i<count;++i) {
        const RID shape=server->body_get_shape(rid,i);
        if(!shape.is_valid()||server->shape_get_type(shape)!=PhysicsServer2D::SHAPE_RECTANGLE)return false;
        const Vector2 half=server->shape_get_data(shape);
        const Transform2D local=server->body_get_shape_transform(rid,i);
        if(!local.is_equal_approx(Transform2D(0,local.get_origin())))return false;
        const double x=local.get_origin().x-half.x,y=local.get_origin().y-half.y;
        const double width=half.x*2,height=half.y*2;
        for(const auto value:{x,y,width,height})
            if(!std::isfinite(value)||value<0||value>65535||!near(value,std::round(value)))return false;
        result.shapes[static_cast<std::size_t>(i)]={static_cast<std::uint16_t>(std::round(x)),
            static_cast<std::uint16_t>(std::round(y)),static_cast<std::uint16_t>(std::round(width)),
            static_cast<std::uint16_t>(std::round(height))};
        Dictionary row;row["resource_id"]=number(shape.get_id());row["rectangle"]=values({x,y,width,height});
        shapes.push_back(row);
    }
    const double mass=server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_MASS);
    const double inertia=server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_INERTIA);
    const Vector2 com=server->body_get_param(rid,PhysicsServer2D::BODY_PARAM_CENTER_OF_MASS);
    result.mass={mass,com.x,com.y,inertia};
    if(!os::microfragment_detail::exact_geometry(capture,result))return false;
    const Transform2D transform=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
    const Vector2 velocity=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
    const double omega=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
    if(!transform.is_equal_approx(Transform2D(transform.get_rotation(),transform.get_origin())))return false;
    auto& p=result.observation;p.x=transform.get_origin().x;p.y=transform.get_origin().y;
    p.rotation=transform.get_rotation();p.vx=velocity.x;p.vy=velocity.y;p.angular_velocity=omega;
    p.sleeping=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_SLEEPING);
    if(!os::microfragment_detail::finite(p))return false;
    Array contacts;
    if(installed) {
        auto* direct=server->body_get_direct_state(rid);
        if(!direct||!near(direct->get_inverse_mass(),1./mass)||
            !near(direct->get_inverse_inertia(),1./inertia)||
            !direct->get_center_of_mass_local().is_equal_approx(com))return false;
        evidence["effective_inverse_mass"]=direct->get_inverse_mass();
        evidence["effective_inverse_inertia"]=direct->get_inverse_inertia();
        for(int i=0;i<direct->get_contact_count();++i)
            contacts.push_back(number(direct->get_contact_collider(i).get_id()));
    }
    evidence["verified"]=true;evidence["installed"]=installed;
    evidence["reserved_in_space"]=!installed&&reserved_in_space;
    evidence["resource_id"]=number(rid.get_id());evidence["space_id"]=number(server->body_get_space(rid).get_id());
    evidence["admitted_space_id"]=number(space.get_id());evidence["shapes"]=shapes;
    evidence["mass"]=mass;evidence["inertia"]=inertia;evidence["com"]=values({com.x,com.y});
    evidence["pose"]=values({p.x,p.y,p.rotation,p.vx,p.vy,p.angular_velocity});
    evidence["sleeping"]=p.sleeping;
    evidence["contact_resource_ids"]=contacts;
    evidence["shape_policy"]="owner-created enabled exact rectangles; external raw-RID mutation unsupported";
    return true;
}


// Read-only proof of the required native terrain geometry in the admitted
// selected-backend space. The caller retains all material/transaction authority
// and must acknowledge only after a null result. No RID is created or freed.
const char* required_terrain_readback(PhysicsServer2D* server,RID space,
        const Array& terrain_nodes,std::span<const os::TerrainChunk> chunks,
        std::span<const os::TerrainReceipt> required,
        std::vector<os::TerrainReceipt>& installed,Array& physical) {
    installed.clear();physical.clear();
    if(!server||!space.is_valid())return "required_terrain_physics_space";
    if(terrain_nodes.size()>256||chunks.size()>256||required.size()>256)
        return "required_terrain_capacity";
    // Validate the complete supplied node-value envelope, including duplicate
    // identities outside the required subset. Values never confer authority.
    std::vector<std::pair<std::uint64_t,StaticBody2D*>> nodes;
    nodes.reserve(static_cast<std::size_t>(terrain_nodes.size()));
    for(std::int64_t i=0;i<terrain_nodes.size();++i) {
        if(terrain_nodes[i].get_type()!=Variant::DICTIONARY)
            return "required_terrain_node_schema";
        const Dictionary entry=terrain_nodes[i];std::uint64_t id{};
        if(!mechanical_interval_detail::integer(entry,"id",id)||!entry.has("node")||
           entry["node"].get_type()!=Variant::OBJECT)
            return "required_terrain_node_identity";
        for(const auto& prior:nodes)if(prior.first==id)
            return "required_terrain_duplicate_node";
        auto* node=Object::cast_to<StaticBody2D>(static_cast<Object*>(entry["node"]));
        if(!node||!node->is_inside_tree())return "required_terrain_actual_node";
        nodes.emplace_back(id,node);
    }
    std::vector<os::TerrainReceipt> accepted;accepted.reserve(required.size());
    std::vector<std::uint64_t> resources;resources.reserve(required.size());
    Array observed;
    for(const auto& wanted:required) {
        for(const auto& prior:accepted)if(prior.id==wanted.id)
            return "required_terrain_duplicate_receipt";
        const os::TerrainChunk* chunk=nullptr;
        for(const auto& candidate:chunks)if(candidate.identity==wanted) {
            if(chunk)return "required_terrain_duplicate_chunk";
            chunk=&candidate;
        }
        if(!chunk)return "required_terrain_native_identity_changed";
        StaticBody2D* node=nullptr;
        for(const auto& candidate:nodes)if(candidate.first==wanted.id)node=candidate.second;
        if(!node||!scene_shape_policy(node))return "required_terrain_actual_shape_policy";
        const RID rid=node->get_rid();
        if(!rid.is_valid())return "required_terrain_resource_missing";
        for(const auto prior:resources)if(prior==rid.get_id())
            return "required_terrain_duplicate_resource";
        const Transform2D transform=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
        const auto mode=server->body_get_mode(rid);
        const auto layer=server->body_get_collision_layer(rid),mask=server->body_get_collision_mask(rid);
        Array geometry;
        if(server->body_get_object_instance_id(rid)!=node->get_instance_id()||
           server->body_get_space(rid)!=space||mode!=PhysicsServer2D::BODY_MODE_STATIC||
           layer!=1||mask!=1||!transform.is_equal_approx(Transform2D{})||
           !shapes(server,rid,chunk->rectangles,geometry,chunk->x,chunk->y))
            return "required_terrain_actual_geometry";
        for(std::int64_t i=0;i<geometry.size();++i) {
            Dictionary shape=geometry[i];
            const auto local=server->body_get_shape_transform(rid,static_cast<int>(i));
            shape["basis"]=values({local[0].x,local[0].y,local[1].x,local[1].y});
            shape["type"]=static_cast<int>(server->shape_get_type(server->body_get_shape(rid,static_cast<int>(i))));
            geometry[i]=shape;
        }
        Dictionary row;row["id"]=wanted.id;row["revision"]=number(wanted.revision);
        row["digest"]=number(wanted.digest);row["resource_id"]=number(rid.get_id());
        row["instance_id"]=number(node->get_instance_id());row["space_id"]=number(space.get_id());
        row["body_mode"]=static_cast<int>(mode);row["collision_layer"]=static_cast<std::int64_t>(layer);
        row["collision_mask"]=static_cast<std::int64_t>(mask);
        row["transform"]=values({transform[0].x,transform[0].y,transform[1].x,transform[1].y,
            transform.get_origin().x,transform.get_origin().y});
        row["shapes"]=geometry;row["verified"]=true;
        observed.push_back(row);accepted.push_back(wanted);resources.push_back(rid.get_id());
    }
    // Failure above leaves the caller's output empty. Successful output is a
    // detached actual observation; it is not a native acknowledgement.
    installed=std::move(accepted);physical=observed;return nullptr;
}
