#pragma once
// STRESS16 prototype (test-only, not used by the Godot adapter). Exact reuse of
// an accepted ObjectShard protected-motion-claim publication.
//
// object_shard_m5_publish_motion_claims() copies every live lane claim, orders
// it row-major, converts it and submits it to Coordinator::set_protected_motion_claims.
// That submission is a pure function of:
//   * the lane's live claims (positions, payloads, velocities, residuals) and its
//     ability to copy them (not held, no open/preparing interval, every claim
//     current: in bounds, unmasked, payload and witness unchanged);
//   * World stored payloads and per-cell journal witnesses at those cells;
//   * the coordinator gates checked before any claim (attached, not paused, no
//     pending reciprocal response, World healthy and not ticking, capacity);
//   * the coordinator's stored claim census (same-serial shortcut, geometry diff)
//     and terrain source revision (rebuild_terrain early return).
// Reuse is allowed only when every one of those inputs is proven unchanged:
//   * same Coordinator and Lane objects, lane session/generation and the complete
//     non-timing lane Stats (every lane mutator that can change a live claim
//     changes a counter, or writes the journal);
//   * an available ObjectShard journal frontier (watch generation, incarnation,
//     revision) equal to the last accepted one. Every stored payload, state and
//     temperature write, including equal-payload ABA, journal reset and
//     coordinator relocation commits, advances it; watch generation fences
//     detach/reattach;
//   * equal hard-surface revision, completed tick and material audition World id;
//   * the coordinator gates above, re-read now;
//   * no transient obstacle on any cached claim cell. Masks have no public
//     revision, so this is checked per claim; it is what a fresh copy's
//     current() predicate would reject.
// Anything else (a rejection, any failed copy, an unknown state) invalidates.
// The caller invalidates explicitly whenever it cannot prove the previous
// submission was accepted.
#include <world_lane.hpp>
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <cstring>
#include <vector>

namespace stress16 {
namespace os=cybersand::object_shard;
using LaneStats=m5_debris::world_v2::Stats;

inline LaneStats counters_only(LaneStats s) noexcept {
    s.motion_ns=s.native_ns=s.publication_ns=0;
    return s;
}
inline bool same_counters(const LaneStats& a,const LaneStats& b) noexcept {
    const auto x=counters_only(a),y=counters_only(b);
    return std::memcmp(&x,&y,sizeof x)==0;
}

class ClaimPublicationReuse {
public:
    explicit ClaimPublicationReuse(std::size_t capacity){cached_.reserve(capacity);}
    void invalidate() noexcept {valid_=false;}
    [[nodiscard]] bool valid() const noexcept {return valid_;}
    // Decision only: never mutates World, Lane or Coordinator.
    [[nodiscard]] bool reusable(const cybersand::World& world,const os::Coordinator& coordinator,
            const m5_debris::world_v2::Lane& lane) const noexcept {
        if(!valid_||&coordinator!=coordinator_||&lane!=lane_)return false;
        if(lane.session_identity()!=lane_session_||lane.generation_identity()!=lane_generation_||
           lane.held()||lane.interval_pending()||lane.active()!=cached_.size()||!same_counters(lane.stats(),lane_stats_))return false;
        const auto frontier=world.stored_mutation_frontier();
        if(!frontier.available()||frontier!=frontier_)return false;
        if(world.has_failed()||world.is_tick_in_progress()||world.hard_surface_revision()!=hard_surface_||
           world.completed_tick_index()!=tick_||world.material_audition_world_id()!=world_id_)return false;
        if(coordinator.paused()||coordinator.protected_motion_response_pending())return false;
        for(const auto& claim:cached_)if(world.transient_obstacle_at(claim.x,claim.y)!=0)return false;
        return true;
    }
    // Record an accepted submission of exactly `claims`, made against the
    // current state. Call immediately after Accepted, before any other call.
    void remember(const cybersand::World& world,const os::Coordinator& coordinator,
            const m5_debris::world_v2::Lane& lane,std::span<const os::ProtectedMotionClaim> claims) {
        const auto frontier=world.stored_mutation_frontier();
        if(!frontier.available()||claims.size()>cached_.capacity()){valid_=false;return;}
        cached_.assign(claims.begin(),claims.end());
        coordinator_=&coordinator;lane_=&lane;lane_session_=lane.session_identity();lane_generation_=lane.generation_identity();
        lane_stats_=lane.stats();frontier_=frontier;hard_surface_=world.hard_surface_revision();
        tick_=world.completed_tick_index();world_id_=world.material_audition_world_id();valid_=true;
    }
    [[nodiscard]] std::span<const os::ProtectedMotionClaim> cached() const noexcept {return cached_;}
private:
    std::vector<os::ProtectedMotionClaim> cached_;
    const os::Coordinator* coordinator_{};
    const m5_debris::world_v2::Lane* lane_{};
    std::uint64_t lane_session_{},lane_generation_{},hard_surface_{},tick_{},world_id_{};
    LaneStats lane_stats_{};
    cybersand::World::StoredMutationWitness frontier_{};
    bool valid_{};
};
} // namespace stress16
