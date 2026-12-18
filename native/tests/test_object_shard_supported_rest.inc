// OBJECTSHARD-SUPPORTED-REST-001: rest certificates (native side).
// Owner A rests against a live RedBrick chain ending in Wall (immovable):
// every call it submits the same +2 cell intrusion at gravity scale and is
// persistently arrested at one exact pose.
namespace supported_rest_test {
using namespace support_reaction_test;
using Rest=ProtectedMotionResponse::Rest;
struct Call {Outcome outcome{Outcome::Invalid};Rest rest{Rest::None};bool responded{},sleeping_after{};PoseSample after{};};
inline Call call(Coordinator& c,double dx,double vx,bool sleeping,bool unchanged=false) {
    Call out;auto moved=next_poses(c);
    if(!unchanged){moved[0].x+=dx;moved[0].vx=vx;moved[0].vy=0;moved[0].angular_velocity=0;}
    moved[0].sleeping=sleeping;
    out.outcome=c.accept_motion(moved).outcome;
    if(out.outcome!=Outcome::Accepted)return out;
    if(c.protected_motion_response_pending()) {
        out.responded=true;
        for(const auto& r:c.protected_motion_responses())if(r.compact_slot==UINT32_MAX&&r.before.shard==moved[0].shard){out.rest=r.rest;out.after=r.after;}
        out.sleeping_after=out.after.sleeping;
        CHECK(c.acknowledge_protected_motion_response(shared_wedge_test::ack(c,moved)).outcome==Outcome::Accepted);
    }
    return out;
}
}

void m5_supported_rest_certificates() {
    using namespace supported_rest_test;
    for(const std::uint8_t mode:{std::uint8_t{0},std::uint8_t{1}}) {
        Setup s;build(s,false,29);if(!s.ready)return;auto& c=*s.c;
        CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
        c.set_supported_rest_mode(mode);
        // First arrest (not persistent), then resting arrests.
        auto first=call(c,2,60,false);CHECK(first.outcome==Outcome::Accepted&&first.rest==Rest::None);
        int armed_at=-1;
        for(int i=0;i<Coordinator::kRestCalls+2&&armed_at<0;++i) {
            const auto r=call(c,2,0.3,false);
            CHECK(r.outcome==Outcome::Accepted&&r.responded&&!r.sleeping_after);
            if(r.rest==Rest::Arm)armed_at=i;
        }
        if(mode==0){CHECK(armed_at<0&&c.supported_rest_status().issued==0);continue;}
        // Armed after exactly kRestCalls consecutive resting arrests.
        CHECK(armed_at==static_cast<int>(Coordinator::kRestCalls)-1);
        CHECK(c.supported_rest_status().issued==1);
        // Weightless step: unchanged pose, zero velocity -> velocity-only seal.
        const auto seal=call(c,0,0,false,true);
        CHECK(seal.outcome==Outcome::Accepted&&seal.rest==Rest::Seal&&seal.sleeping_after&&
            seal.after.vx==0&&seal.after.vy==0&&seal.after.angular_velocity==0);
        // Held: sleeping and unchanged -> no response, no arrest.
        for(int i=0;i<4;++i) {
            const auto held=call(c,0,0,true,true);
            CHECK(held.outcome==Outcome::Accepted&&!held.responded&&c.contact_arrests().empty());
        }
        CHECK(c.supported_rest_status().active==1&&c.supported_rest_status().held_owner_calls>=4);
        // Rubble pressure: an exactly unchanged contact is absorbed; a press
        // into the wall within the friction cone is absorbed; a lift or a
        // sliding or turning push is refused (wakes as usual).
        const auto shard=next_poses(c)[0].shard;
        CHECK(c.absorb_rest_contact(UINT32_MAX,shard,0,0,0));
        CHECK(c.absorb_rest_contact(UINT32_MAX,shard,1.0,0.1,0));
        CHECK(!c.absorb_rest_contact(UINT32_MAX,shard,-1.0,0,0));
        CHECK(!c.absorb_rest_contact(UINT32_MAX,shard,0.2,1.0,0));
        CHECK(!c.absorb_rest_contact(UINT32_MAX,shard,0.2,0,5.0));
        CHECK(c.supported_rest_status().absorbed_zero==1&&c.supported_rest_status().absorbed_contacts==1&&
            c.supported_rest_status().absorb_refused==3);
        // A refused motion call keeps the certificate (no partial wake).
        auto bad=next_poses(c);bad[0].pose_serial=0;
        CHECK(c.accept_motion(bad).outcome!=Outcome::Accepted);
        CHECK(c.supported_rest_status().active==1);
        // An edit in the owner's band wakes it (velocity-only, sleeping false)
        // on the next accepted call; the owner then rests and re-arms anew.
        CHECK(c.edit(34,31,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
        const auto woken=call(c,0,0,true,true);
        CHECK(woken.outcome==Outcome::Accepted&&woken.responded&&woken.rest==Rest::Wake&&!woken.sleeping_after);
        CHECK(c.supported_rest_status().native_wakes==1&&c.supported_rest_status().wake_band==1);
        // Backend wake (owner reports awake): dropped quickly -> chatter backoff.
        int rearmed=-1;
        for(int i=0;i<2*Coordinator::kRestCalls+4&&rearmed<0;++i){const auto r=call(c,2,0.3,false);if(r.rest==Rest::Arm)rearmed=i;}
        CHECK(rearmed>=0);
        CHECK(call(c,0,0,false,true).rest==Rest::Seal);
        CHECK(call(c,0,0,false,true).outcome==Outcome::Accepted); // reported awake: backend wake
        CHECK(c.supported_rest_status().backend_wakes==1&&c.supported_rest_status().chatter==1);
        int backoff_armed=-1;
        for(int i=0;i<3*Coordinator::kRestCalls&&backoff_armed<0;++i){const auto r=call(c,2,0.3,false);if(r.rest==Rest::Arm)backoff_armed=i;}
        // The first arrest after a wake is not persistent (it keeps an
        // incoming impulse); the doubled requirement then counts in full.
        CHECK(backoff_armed==static_cast<int>(2*Coordinator::kRestCalls));
        // Turning rest off releases an armed owner (gravity restored, awake).
        c.set_supported_rest_mode(0);
        const auto released=call(c,0,0,false,true);
        CHECK(released.rest==Rest::Release&&!released.sleeping_after);
        CHECK(c.supported_rest_status().active==0);
        std::printf("M5_SUPPORTED_REST {\"armed_after\":%d,\"held\":%llu,\"absorbed_zero\":%llu,\"absorbed\":%llu,\"refused\":%llu,\"native_wakes\":%llu,\"backend_wakes\":%llu,\"backoff_armed_after\":%d}\n",
            armed_at+1,(unsigned long long)c.supported_rest_status().held_owner_calls,(unsigned long long)c.supported_rest_status().absorbed_zero,
            (unsigned long long)c.supported_rest_status().absorbed_contacts,(unsigned long long)c.supported_rest_status().absorb_refused,
            (unsigned long long)c.supported_rest_status().native_wakes,(unsigned long long)c.supported_rest_status().backend_wakes,backoff_armed+1);
    }
}

// Recycled identity: after a seal, the same handle reporting a new body
// generation (a replaced or recut owner) never inherits the certificate; it
// is dropped without a wake. (Refusal AFTER validation is a recorded HOLD:
// two fixture attempts produced accepted arrests rather than a cohort refusal.)
void m5_supported_rest_identity() {
    using namespace supported_rest_test;
    Setup s;build(s,false,29);if(!s.ready)return;auto& c=*s.c;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    c.set_supported_rest_mode(1);
    CHECK(call(c,2,60,false).outcome==Outcome::Accepted);
    bool armed=false;
    for(int i=0;i<Coordinator::kRestCalls+2&&!armed;++i)armed=call(c,2,0.3,false).rest==Rest::Arm;
    CHECK(armed);
    CHECK(call(c,0,0,false,true).rest==Rest::Seal);
    CHECK(call(c,0,0,true,true).outcome==Outcome::Accepted&&c.supported_rest_status().active==1);
    const auto shard=next_poses(c)[0].shard;
    {auto* b=CoordinatorTestAccess::body(c,shard);b->body_generation+=1;b->pose.body_generation=b->body_generation;}
    const auto wakes=c.supported_rest_status().native_wakes;
    auto recycled=next_poses(c);recycled[0].sleeping=true;
    (void)c.accept_motion(recycled);
    CHECK(c.supported_rest_status().dropped_identity==1&&c.supported_rest_status().active==0&&
        c.supported_rest_status().native_wakes==wakes);
    std::printf("M5_SUPPORTED_REST_IDENTITY {\"dropped_identity\":%llu}\n",(unsigned long long)c.supported_rest_status().dropped_identity);
}

// Post-validation rollback. Sealed owner A (resting on its chain into Wall)
// plus an isolated owner B at the world's right edge. An edit inside A's band
// makes validation decide to wake A; in the same call B steps one cell beyond
// its last resident pose, so planning refuses the whole cohort (NotResident)
// after validation. The refused call must publish nothing, keep A's
// certificate, pose, custody and the accepted tick, and the same-serial retry
// (B back in place) must publish exactly the wake that a control which never
// made the refused call publishes.
namespace supported_rest_test {
struct Rollback {
    Outcome refused{Outcome::Invalid},retried{Outcome::Invalid};
    Rest retry_rest{Rest::None};bool sealed_after_refusal{},sealed_after_retry{};
    std::uint64_t tick_before{},tick_after_refusal{},census_before{},census_after_refusal{};
    PoseSample a_before{},a_after_refusal{};RestStatus status{};std::uint64_t validations_in_refusal{};
};
inline Rollback rollback_run(bool refuse) {
    Rollback out;Setup s;build(s,false,29);if(!s.ready)return out;auto& c=*s.c;
    // B: isolated 3x3 Wood owner (x 124..126); +1 is its last resident pose, +2 crosses x=128.
    make_supported(c,124,60);erase_support(c,124,60);
    const auto second=discover(c);CHECK(second.outcome==Outcome::Accepted);
    if(second.outcome!=Outcome::Accepted||!activate(c,second.shard))return out;
    CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
    c.set_supported_rest_mode(1);
    const auto step=[&](double dx,double vx,bool sleeping,bool unchanged,double bdx,std::uint64_t serial_override=0) {
        auto moved=next_poses(c);
        auto& a=moved[0].shard==second.shard?moved[1]:moved[0];
        auto& b=moved[0].shard==second.shard?moved[0]:moved[1];
        if(!unchanged){a.x+=dx;a.vx=vx;a.vy=0;a.angular_velocity=0;}
        a.sleeping=sleeping;b.vx=0;b.vy=0;b.angular_velocity=0;b.sleeping=true;b.x+=bdx;
        if(serial_override)for(auto& p:moved)p.pose_serial=serial_override;
        Call r;r.outcome=c.accept_motion(moved).outcome;
        if(r.outcome==Outcome::Accepted&&c.protected_motion_response_pending()) {
            r.responded=true;
            for(const auto& x:c.protected_motion_responses())if(x.compact_slot==UINT32_MAX&&x.before.shard==a.shard){r.rest=x.rest;r.after=x.after;}
            CHECK(c.acknowledge_protected_motion_response(shared_wedge_test::ack(c,moved)).outcome==Outcome::Accepted);
        }
        return r;
    };
    CHECK(step(2,60,false,false,0).outcome==Outcome::Accepted);
    bool armed=false;
    for(int i=0;i<Coordinator::kRestCalls+2&&!armed;++i)armed=step(2,0.3,false,false,0).rest==Rest::Arm;
    CHECK(armed);
    CHECK(step(0,0,false,true,0).rest==Rest::Seal);
    CHECK(step(0,0,true,true,0).outcome==Outcome::Accepted);
    CHECK(c.edit(31,33,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted); // inside A's band
    const auto a_shard=next_poses(c)[0].shard==second.shard?next_poses(c)[1].shard:next_poses(c)[0].shard;
    out.a_before=CoordinatorTestAccess::body(c,a_shard)->pose;
    out.tick_before=CoordinatorTestAccess::world(c).completed_tick_index();
    const auto census=[&]{std::uint64_t h=1469598103934665603ull;for(const auto v:CoordinatorTestAccess::world(c).quantity_ledger().material_cells)h=(h^v)*1099511628211ull;return h;};
    out.census_before=census();
    std::uint64_t serial=0;for(const auto& p:next_poses(c))serial=std::max(serial,p.pose_serial);
    if(refuse) {
        const auto validations=c.supported_rest_status().validations;
        out.refused=step(0,0,true,true,2.0).outcome;
        out.validations_in_refusal=c.supported_rest_status().validations-validations;
        out.a_after_refusal=CoordinatorTestAccess::body(c,a_shard)->pose;
        out.tick_after_refusal=CoordinatorTestAccess::world(c).completed_tick_index();
        out.census_after_refusal=census();
        for(const auto& cert:c.rest_certificates())out.sealed_after_refusal=out.sealed_after_refusal||(cert.active&&cert.sealed);
    }
    const auto retry=step(0,0,true,true,0,serial);
    out.retried=retry.outcome;out.retry_rest=retry.rest;
    for(const auto& cert:c.rest_certificates())out.sealed_after_retry=out.sealed_after_retry||(cert.active&&cert.sealed);
    out.status=c.supported_rest_status();
    return out;
}
}

void m5_supported_rest_post_validation_rollback() {
    using namespace supported_rest_test;
    const auto refused=rollback_run(true),control=rollback_run(false);
    std::printf("M5_SUPPORTED_REST_ROLLBACK {\"refused\":\"%s\",\"validations_in_refused_call\":%llu,\"retry\":\"%s\",\"retry_rest\":%d,\"control_retry_rest\":%d,"
        "\"sealed_after_refusal\":%d,\"tick\":[%llu,%llu],\"census\":[%llu,%llu],\"native_wakes\":[%llu,%llu],\"wake_band\":[%llu,%llu],\"backend_wakes\":[%llu,%llu],\"chatter\":[%llu,%llu]}\n",
        outcome_name(refused.refused),(unsigned long long)refused.validations_in_refusal,outcome_name(refused.retried),
        static_cast<int>(refused.retry_rest),static_cast<int>(control.retry_rest),refused.sealed_after_refusal,
        (unsigned long long)refused.tick_before,(unsigned long long)refused.tick_after_refusal,
        (unsigned long long)refused.census_before,(unsigned long long)refused.census_after_refusal,
        (unsigned long long)refused.status.native_wakes,(unsigned long long)control.status.native_wakes,
        (unsigned long long)refused.status.wake_band,(unsigned long long)control.status.wake_band,
        (unsigned long long)refused.status.backend_wakes,(unsigned long long)control.status.backend_wakes,
        (unsigned long long)refused.status.chatter,(unsigned long long)control.status.chatter);
    CHECK(refused.refused==Outcome::NotResident);
    CHECK(refused.validations_in_refusal>0);           // validation ran before the refusal
    CHECK(refused.sealed_after_refusal);                // certificate kept
    CHECK(refused.a_after_refusal==refused.a_before);  // pose, velocity, sleep, serial unchanged
    CHECK(refused.tick_after_refusal==refused.tick_before&&refused.census_after_refusal==refused.census_before);
    CHECK(refused.retried==Outcome::Accepted&&control.retried==Outcome::Accepted);
    CHECK(refused.retry_rest==Rest::Wake&&control.retry_rest==Rest::Wake);
    CHECK(!refused.sealed_after_retry&&!control.sealed_after_retry);
    CHECK(refused.status.native_wakes==control.status.native_wakes&&refused.status.backend_wakes==control.status.backend_wakes&&
        refused.status.chatter==control.status.chatter&&refused.status.issued==control.status.issued&&
        refused.status.sealed==control.status.sealed&&refused.status.max_backoff==control.status.max_backoff);
}

// Deliver mode: an owner resting through its chain on a movable full body is
// never certified (its weight must keep reaching that support); without
// Deliver the same owner is certified (plain Jam carries no stacked load
// through arrests either way).
void m5_supported_rest_movable_support_with_delivery() {
    using namespace supported_rest_test;
    for(const std::uint8_t mode:{std::uint8_t{0},std::uint8_t{2}}) {
        Setup s;build(s,true,29);if(!s.ready)return;auto& c=*s.c;
        CHECK(c.set_contact_arrest(true,0).outcome==Outcome::Accepted);
        c.set_supported_rest_mode(1);c.set_support_reaction_mode(mode);
        bool armed=false;
        for(int i=0;i<3*Coordinator::kRestCalls&&!armed;++i) {
            auto moved=next_poses(c);moved[0].x+=2;moved[0].vx=i?0.3:60;moved[0].vy=0;moved[0].angular_velocity=0;moved[0].sleeping=false;
            moved[1].vx=0;moved[1].vy=0;moved[1].angular_velocity=0;moved[1].sleeping=false;
            if(c.accept_motion(moved).outcome!=Outcome::Accepted)break;
            if(c.protected_motion_response_pending()) {
                for(const auto& r:c.protected_motion_responses())armed=armed||r.rest==Rest::Arm;
                CHECK(c.acknowledge_protected_motion_response(shared_wedge_test::ack(c,moved)).outcome==Outcome::Accepted);
            }
        }
        if(mode==0)CHECK(armed&&c.supported_rest_status().refused_load==0);
        else CHECK(!armed&&c.supported_rest_status().refused_load>0&&c.supported_rest_status().issued==0);
        std::printf("M5_SUPPORTED_REST_MOVABLE {\"delivery\":%d,\"armed\":%d,\"refused_load\":%llu}\n",mode,armed,
            (unsigned long long)c.supported_rest_status().refused_load);
    }
}
