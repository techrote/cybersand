// Included inside m5_bridge. Capture contact connectivity before any collider
// disappears. The selected backend deliberately does not wake neighbours when
// removing a collider, so support withdrawal needs an explicit owner receipt.
const char* capture_support_wake(const os::Coordinator& c,const ObjectShardM5State& state,
        const Dictionary& request,os::Handle source,ObjectShardM5State::ContinuingGeometry& pending) {
    std::vector<os::PoseSample> full;std::vector<os::MicrofragmentObservation> compact;
    Array resources,full_physical,compact_physical;
    if(const auto* failure=native_edit_cohort(c,state,request,full,compact,resources,
            full_physical,compact_physical,false))return failure;
    constexpr std::size_t capacity=16+os::kMicrofragmentSlots;
    std::array<RID,capacity> rids{};std::array<std::uint64_t,16> objects{};
    std::array<bool,capacity> sleeping{},incomplete{},connected{};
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
    connected[source_index]=true;
    for(std::size_t pass=0;pass<count;++pass)
        for(std::size_t i=0;i<count;++i)if(connected[i])
            for(std::size_t j=0;j<count;++j)if(edges[i][j])connected[j]=true;
    // Sleeping bodies may expose no retained manifolds. A missing/saturated
    // list cannot justify leaving a possibly unsupported owner asleep. Waking
    // the bounded cohort changes no velocity, transform, material or clock.
    for(std::size_t i=0;i<count;++i)
        if((connected[i]&&incomplete[i])||(sleeping[i]&&incomplete[i]))pending.conservative_wake_cohort=true;
    if(pending.conservative_wake_cohort)std::fill_n(connected.begin(),count,true);
    for(std::size_t i=0;i<full.size();++i)if(connected[i]&&i!=source_index)
        pending.full_wakes[pending.full_wake_count++]={full[i],objects[i],rids[i].get_id()};
    for(std::size_t i=0;i<compact.size();++i)if(connected[full.size()+i])
        pending.compact_wakes[pending.compact_wake_count++]=compact[i];
    return nullptr;
}

struct SupportWakePlan {
    static constexpr std::size_t capacity=16+os::kMicrofragmentSlots;
    std::array<RID,capacity> rids{};
    std::array<Transform2D,capacity> transforms{};
    std::array<Vector2,capacity> velocities{};
    std::array<double,capacity> angular{};
    std::array<os::PoseSample,16> full{};
    std::size_t count{};
};

// Authenticate every neighbour while the source still has its ordinary
// geometry-pending barrier. A stale peer must leave the source ACK retryable;
// acknowledging the source first would strand the continuing transaction.
const char* prepare_support_wake(const os::Coordinator& c,const ObjectShardM5State& state,
        const ObjectShardM5State::ContinuingGeometry& pending,SupportWakePlan& plan) {
    plan={};
    auto* server=PhysicsServer2D::get_singleton();if(!server)return "cut_support_backend_missing";
    const auto proof=c.m4_owner_readback();
    for(std::size_t i=0;i<pending.full_wake_count;++i) {
        const auto& wake=pending.full_wakes[i];auto* node=Object::cast_to<RigidBody2D>(ObjectDB::get_instance(wake.object));
        const auto* shard=c.registry().find(wake.before.shard);const os::BodyView* current=nullptr;
        for(std::size_t at=0;at<proof.copied_count;++at)if(proof.bodies[at].shard==wake.before.shard)current=&proof.bodies[at];
        if(!node||node->get_rid().get_id()!=wake.resource||!shard||!current||!current->has_body||
           current->geometry_pending||current->pose!=wake.before||
           !bool(body(node,*shard,wake.before,false,state.space).get("verified",false)))return "cut_support_full_frontier_changed";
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
    for(std::size_t i=0;i<plan.count;++i)
        server->body_set_state(plan.rids[i],PhysicsServer2D::BODY_STATE_SLEEPING,false);
    for(std::size_t i=0;i<plan.count;++i)
        if(Transform2D(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_TRANSFORM))!=plan.transforms[i]||
           Vector2(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_LINEAR_VELOCITY))!=plan.velocities[i]||
           double(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_ANGULAR_VELOCITY))!=plan.angular[i]||
           bool(server->body_get_state(plan.rids[i],PhysicsServer2D::BODY_STATE_SLEEPING)))return "cut_support_actual_wake_changed_motion";
    const auto acknowledged=c.acknowledge_support_withdrawal(pending.acknowledgement,
        std::span(plan.full.data(),pending.full_wake_count),std::span(pending.compact_wakes.data(),pending.compact_wake_count));
    return acknowledged.outcome==os::Outcome::Accepted?nullptr:"cut_support_native_wake_acknowledgement";
}
