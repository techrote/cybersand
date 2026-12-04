#pragma once
// Experimental Main-only observer. Material stays in the existing Registry/World.
#include "../../tools/objectshard_m5/native_debris/world_lane.hpp"
#include <godot_cpp/classes/physics_server2d.hpp>
#include <godot_cpp/classes/rigid_body2d.hpp>
#include <godot_cpp/classes/static_body2d.hpp>
#include <godot_cpp/classes/thread.hpp>
#include <godot_cpp/classes/world2d.hpp>

namespace godot {
struct ObjectShardM5State {
    enum class Phase { Idle, Prepared, Debited, Geometry, Placement, Credited, Complete, Cancelled };
    static constexpr std::size_t debris_capacity = 4096;
    Phase phase{Phase::Idle};
    cybersand::object_shard::FragmentCandidate candidate;
    cybersand::object_shard::FragmentReservation reservation{};
    cybersand::object_shard::FragmentPlacementReservation placement{};
    std::uint64_t source_object{}, source_resource{}, native_generation{}, owner_generation{};
    RID space;
    bool dynamic{};
    std::uint32_t motion_admitted{};
    Dictionary source_before, physical_before, physical_frozen, physical_after;
    Array native_credit, installed_terrain;
    std::unique_ptr<m5_debris::world_v2::Lane> debris;
    [[nodiscard]] bool pending() const noexcept {
        return phase!=Phase::Idle && phase!=Phase::Complete && phase!=Phase::Cancelled;
    }
};
} // namespace godot
