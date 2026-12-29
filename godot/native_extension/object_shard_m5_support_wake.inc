// Included inside m5_bridge. Capture contact connectivity before any collider
// disappears. The selected backend deliberately does not wake neighbours when
// removing a collider, so support withdrawal needs an explicit owner receipt.
// Conservative bounds of the actual installed rectangles, not a material or
// registry approximation. An unsupported or invalid shape yields no proof
// of separation and therefore cannot exclude a possible support connection.
cybersand::m5_support_wake::Bounds support_bounds(PhysicsServer2D* server,RID rid) {
    cybersand::m5_support_wake::Bounds result;
    const Transform2D pose=server->body_get_state(rid,PhysicsServer2D::BODY_STATE_TRANSFORM);
    const auto count=server->body_get_shape_count(rid);
    for(int i=0;i<count;++i) {
        const RID shape=server->body_get_shape(rid,i);
        if(!shape.is_valid()||server->shape_get_type(shape)!=PhysicsServer2D::SHAPE_RECTANGLE)return {};
        const Vector2 half=server->shape_get_data(shape);
        if(!half.is_finite()||half.x<=0||half.y<=0)return {};
        const Transform2D transform=pose*server->body_get_shape_transform(rid,i);
        for(int x:{-1,1})for(int y:{-1,1}) {
            const Vector2 point=transform.xform(Vector2(x*half.x,y*half.y));
            if(!result.include(point.x,point.y))return {};
        }
    }
    return result;
}

// Selected Rapier owner's startup settings; owner-created rectangles use
// zero contact skin. Unknown settings keep the original full-cohort fallback.
double support_prediction_gap() {
    const auto* settings=ProjectSettings::get_singleton();
    auto read=[&](const char* name) {
        if(!settings||!settings->has_setting(StringName(name)))
            return std::numeric_limits<double>::quiet_NaN();
        const Variant value=settings->get_setting_with_override(StringName(name));
        if(value.get_type()!=Variant::FLOAT&&value.get_type()!=Variant::INT)
            return std::numeric_limits<double>::quiet_NaN();
        return static_cast<double>(value);
    };
    return cybersand::m5_support_wake::conservative_gap(
        read("physics/rapier/solver/length_unit_2d"),
        read("physics/rapier/solver/normalized_prediction_distance"),
        read("physics/rapier/solver/predictive_contact_allowance_threshold"),
        read("physics/rapier/solver/normalized_allowed_linear_error"));
}

const char* capture_support_wake(const os::Coordinator& c,const ObjectShardM5State& state,
        const Dictionary& request,os::Handle source,ObjectShardM5State::ContinuingGeometry& pending) {
    std::vector<os::PoseSample> full;std::vector<os::MicrofragmentObservation> compact;
    Array resources,full_physical,compact_physical;
    if(const auto* failure=native_edit_cohort(c,state,request,full,compact,resources,
            full_physical,compact_physical,false))return failure;
    constexpr std::size_t capacity=os::OwnerReadback::kBodySlots+os::kMicrofragmentSlots;
    std::array<RID,capacity> rids{};std::array<std::uint64_t,os::OwnerReadback::kBodySlots> objects{};
    std::array<bool,capacity> sleeping{},incomplete{};
    std::array<std::array<bool,capacity>,capacity> edges{};
    auto* server=PhysicsServer2D::get_singleton();if(!server)return "cut_support_backend_missing";
    const std::size_t count=full.size()+compact.size();std::size_t source_index=capacity;
    for(std::size_t i=0;i<full.size();++i) {
        const Dictionary identity=resources[static_cast<std::int64_t>(i)];
        objects[i]=static_cast<std::uint64_t>(String(identity["instance_id"]).to_int());
        auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(objects[i]));
        if(!node)return "cut_support_full_object_missing";
        rids[i]=node->get_rid();sleeping[i]=full[i].sleeping;
        if(bool(server->body_get_state(rids[i],PhysicsServer2D::BODY_STATE_SLEEPING))!=sleeping[i])
            return "cut_support_full_sleep_frontier";
        if(full[i].shard==source)source_index=i;
    }
    for(std::size_t i=0;i<compact.size();++i) {
        const auto& before=compact[i];std::size_t slot=0;
        while(slot<state.micro_resources.size()&&state.micro_resources[slot].resource.get_id()!=before.resource.resource_id)++slot;
        if(slot==state.micro_resources.size())return "cut_support_compact_resource_missing";
        rids[full.size()+i]=state.micro_resources[slot].resource;sleeping[full.size()+i]=before.sleeping;
    }
    if(source_index==capacity)return "cut_support_source_not_in_cohort";
    for(std::size_t i=0;i<count;++i) {
        for(std::size_t j=0;j<i;++j)if(rids[i]==rids[j])return "cut_support_duplicate_resource";
        const auto* direct=server->body_get_direct_state(rids[i]);
        if(!direct)return "cut_support_actual_contact_readback";
        const auto contacts=direct->get_contact_count(),limit=server->body_get_max_contacts_reported(rids[i]);
        incomplete[i]=limit<=0||contacts>=limit||(sleeping[i]&&contacts==0);
        for(std::int32_t at=0;at<contacts;++at) {
            const RID peer=direct->get_contact_collider(at);
            for(std::size_t j=0;j<count;++j)if(peer==rids[j])edges[i][j]=edges[j][i]=true;
        }
    }
    std::array<cybersand::m5_support_wake::Bounds,capacity> bounds{};
    for(std::size_t i=0;i<count;++i)bounds[i]=support_bounds(server,rids[i]);
    const auto selected=cybersand::m5_support_wake::select(count,source_index,edges,sleeping,incomplete,
        bounds,support_prediction_gap());
    pending.conservative_wake_cohort=selected.conservative;
    for(std::size_t i=0;i<full.size();++i)if(i!=source_index) {
        const ObjectShardM5State::ContinuingGeometry::FullSupportWake witness{full[i],objects[i],rids[i].get_id()};
        if(selected.connected[i])pending.full_wakes[pending.full_wake_count++]=witness;
        else if(selected.conservative)pending.full_nonwake_witnesses[pending.full_nonwake_count++]=witness;
    }
    for(std::size_t i=0;i<compact.size();++i)if(selected.connected[full.size()+i])
        pending.compact_wakes[pending.compact_wake_count++]=compact[i];
    return nullptr;
}

struct SupportWakePlan {
    static constexpr std::size_t capacity=os::OwnerReadback::kBodySlots+os::kMicrofragmentSlots;
    std::array<RID,capacity> rids{};
    std::array<Transform2D,capacity> transforms{};
    std::array<Vector2,capacity> velocities{};
    std::array<double,capacity> angular{};
    std::array<os::PoseSample,os::OwnerReadback::kBodySlots> full{};
    std::size_t count{};
};

// Authenticate every neighbour while the source still has its ordinary
// geometry-pending barrier. A stale peer must leave the source ACK retryable;
// acknowledging the source first would strand the continuing transaction.
const char* wake_verified_resources(PhysicsServer2D* server,const SupportWakePlan& plan) {
    for(std::size_t i=0;i<plan.count;++i)
        server->body_set_state(plan.rids[i],PhysicsServer2D::BODY_STATE_SLEEPING,false);
    for(std::size_t i=0;i<plan.count;++i)
        if(Transform2D(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_TRANSFORM))!=plan.transforms[i]||
           Vector2(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY))!=plan.velocities[i]||
           double(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY))!=plan.angular[i]||
           bool(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_SLEEPING)))return "cut_support_actual_wake_changed_motion";
    return nullptr;
}

const char* prepare_support_wake(const os::Coordinator& c,const ObjectShardM5State& state,
        const ObjectShardM5State::ContinuingGeometry& pending,SupportWakePlan& plan) {
    plan={};
    auto* server=PhysicsServer2D::get_singleton();if(!server)return "cut_support_backend_missing";
    const auto proof=c.m4_owner_readback();
    auto verify_full=[&](const ObjectShardM5State::ContinuingGeometry::FullSupportWake& wake)->RigidBody2D* {
        auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(wake.object));
        const auto* shard=c.registry().find(wake.before.shard);const os::BodyView* current=nullptr;
        for(std::size_t at=0;at<proof.copied_count;++at)if(proof.bodies[at].shard==wake.before.shard)current=&proof.bodies[at];
        if(!node||node->get_rid().get_id()!=wake.resource||!shard||!current||!current->has_body||
           current->geometry_pending||current->pose!=wake.before||
           !bool(body(node,*shard,wake.before,false,state.space).get("verified",false)))return nullptr;
        return node;
    };
    // A narrower wake set must not weaken the pre-ACK stale-peer fence.
    for(std::size_t i=0;i<pending.full_nonwake_count;++i) {
        const auto& witness=pending.full_nonwake_witnesses[i];
        auto* node=verify_full(witness);
        if(!node||bool(server->body_get_state(node->get_rid(),PhysicsServer2D::BODY_STATE_SLEEPING))!=witness.before.sleeping)
            return "cut_support_full_frontier_changed";
    }
    for(std::size_t i=0;i<pending.full_wake_count;++i) {
        const auto& wake=pending.full_wakes[i];auto* node=verify_full(wake);
        if(!node)return "cut_support_full_frontier_changed";
        plan.rids[plan.count++]=node->get_rid();plan.full[i]=wake.before;
    }
    for(std::size_t i=0;i<pending.compact_wake_count;++i) {
        const auto& before=pending.compact_wakes[i];const os::MicrofragmentCustody* current=nullptr;RID rid;
        for(std::size_t slot=0;slot<c.registry().microfragments().size();++slot) {
            const auto& candidate=c.registry().microfragments()[slot];
            if(candidate.active&&candidate.observation==before){current=&candidate;rid=state.micro_resources[slot].resource;break;}
        }
        os::MicrofragmentInstallation installed;Dictionary physical;
        if(!current||rid.get_id()!=before.resource.resource_id||!micro_body(rid,current->capture,state.space,true,installed,physical))
            return "cut_support_compact_frontier_changed";
        const auto& actual=installed.observation;
        if(!near(actual.x,before.x)||!near(actual.y,before.y)||
           !near(std::remainder(actual.rotation-before.rotation,6.283185307179586),0.)||
           !near(actual.vx,before.vx)||!near(actual.vy,before.vy)||!near(actual.angular_velocity,before.angular_velocity)||
           (actual.sleeping&&!before.sleeping))return "cut_support_compact_state_changed";
        plan.rids[plan.count++]=rid;
    }
    for(std::size_t i=0;i<plan.count;++i) {
        plan.transforms[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_TRANSFORM);
        plan.velocities[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY);
        plan.angular[i]=server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY);
    }
    return nullptr;
}

// The source ACK and this velocity-preserving wake execute on the same
// exclusive main-thread boundary, with no solver or World time in between.
const char* apply_support_wake(os::Coordinator& c,
        const ObjectShardM5State::ContinuingGeometry& pending,const SupportWakePlan& plan) {
    auto* server=PhysicsServer2D::get_singleton();if(!server)return "cut_support_backend_missing";
    if(const auto* failure=wake_verified_resources(server,plan))return failure;
    const auto acknowledged=c.acknowledge_support_withdrawal(pending.acknowledgement,
        std::span(plan.full.data(),pending.full_wake_count),std::span(pending.compact_wakes.data(),pending.compact_wake_count));
    return acknowledged.outcome==os::Outcome::Accepted?nullptr:"cut_support_native_wake_acknowledgement";
}
