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
