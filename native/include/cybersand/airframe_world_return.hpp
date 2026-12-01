#pragma once

#include "cybersand/airframe_lab.hpp"
#include "cybersand/world.hpp"
#include <type_traits>

namespace cybersand::airframe_lab {

inline constexpr std::size_t kMaximumReturnBatch = 64;
inline constexpr std::int64_t kMaximumReturnSide = 128;
inline constexpr std::int64_t kMaximumReturnCoordinate = 1'048'576;

struct MaterialReturnTarget {
    std::uint64_t serial = 0;
    std::int64_t x = 0, y = 0;
};
struct WorldReturnReceipt {
    bool accepted = false, complete = false;
    std::string reason;
    std::uint64_t world_id = 0, source_before = 0, source_after = 0;
    std::uint32_t requested = 0, placed = 0, blocked = 0;
    std::uint32_t capacity_refused = 0, write_refused = 0, pending = 0;
    std::vector<std::uint64_t> placed_serials;
};

// Exclusive owner boundary only: neither World nor Model may tick/mutate during
// this call. The host obtains integer targets from each parcel's retained source
// pose (including a departed fragment), using its normal deposition policy.
// This helper never searches the world, replaces occupied matter, changes a
// material, invents ballistic velocity or acknowledges merely planned writes.
// Each successful target is a separate exact material transfer. A blocked or
// failed target stays in the outbox and is explicit in the receipt.
inline WorldReturnReceipt return_material_to_world(Model& model, World& world,
    std::uint64_t expected_revision, std::uint64_t expected_signature,
    std::uint64_t expected_world_id, RectI64 permitted_bounds,
    std::span<const MaterialReturnTarget> targets) {
    static_assert(std::is_nothrow_move_assignable_v<Model>, "material custody commit must not allocate");
    WorldReturnReceipt receipt;
    receipt.world_id = world.material_audition_world_id();
    receipt.source_before = receipt.source_after = model.snapshot().revision;
    receipt.pending = static_cast<std::uint32_t>(model.snapshot().pending_debris.size());
    const auto refuse = [&](const char* reason) { receipt.reason = reason; return receipt; };
    if (!model.configured() || model.snapshot().revision != expected_revision || model.snapshot().signature != expected_signature)
        return refuse("stale_airframe_return_source");
    if (!expected_world_id || expected_world_id != receipt.world_id) return refuse("stale_return_world");
    if (world.has_failed() || world.is_tick_in_progress()) return refuse("world_not_at_healthy_owner_boundary");
    if (targets.size() > kMaximumReturnBatch) return refuse("return_batch_capacity");
    if (permitted_bounds.width < 1 || permitted_bounds.height < 1 ||
        permitted_bounds.width > kMaximumReturnSide || permitted_bounds.height > kMaximumReturnSide ||
        permitted_bounds.x < -kMaximumReturnCoordinate || permitted_bounds.x > kMaximumReturnCoordinate - permitted_bounds.width ||
        permitted_bounds.y < -kMaximumReturnCoordinate || permitted_bounds.y > kMaximumReturnCoordinate - permitted_bounds.height)
        return refuse("return_region_capacity");
    receipt.requested = static_cast<std::uint32_t>(targets.size());
    receipt.placed_serials.reserve(targets.size());
    std::vector<Parcel> parcels; parcels.reserve(targets.size());
    for (std::size_t i = 0; i < targets.size(); ++i) {
        const auto& target = targets[i];
        if (target.x < permitted_bounds.x || target.y < permitted_bounds.y ||
            target.x >= permitted_bounds.x + permitted_bounds.width || target.y >= permitted_bounds.y + permitted_bounds.height)
            return refuse("return_target_outside_permitted_region");
        for (std::size_t j = 0; j < i; ++j)
            if (targets[j].serial == target.serial) return refuse("duplicate_return_serial");
        const auto found = std::find_if(model.snapshot().pending_debris.begin(), model.snapshot().pending_debris.end(),
            [&](const Parcel& parcel) { return parcel.serial == target.serial; });
        if (found == model.snapshot().pending_debris.end()) return refuse("unknown_or_already_returned_parcel");
        parcels.push_back(*found);
    }
    receipt.accepted = true;
    for (std::size_t i = 0; i < targets.size(); ++i) {
        const auto& target = targets[i]; const auto& parcel = parcels[i];
        if (world.get(target.x, target.y) != Material::Empty || world.stored_material(target.x, target.y) != Material::Empty) {
            ++receipt.blocked; continue;
        }
        // World capacity can fail without taking material from the aircraft.
        // Reserving the single target keeps this bounded, even for sparse Worlds.
        try { world.reserve_region({target.x, target.y, 1, 1}); }
        catch (const std::exception&) { ++receipt.capacity_refused; continue; }
        Model acknowledged = model;
        const auto staged = acknowledged.acknowledge_debris(model.snapshot().revision,
            std::span<const std::uint64_t>(&target.serial, 1));
        if (!staged.accepted) { ++receipt.write_refused; receipt.reason = staged.reason; continue; }
        const auto material = static_cast<Material>(parcel.material);
        const auto& definition = material_definition(material);
        bool written = false, threw = false;
        try {
            written = world.set_cell_state(target.x, target.y, material, definition.initial_state_a, definition.initial_state_b);
        } catch (const std::exception&) {
            threw = true;
            // If an exceptional native write did reach authority, custody must
            // follow that observed fact. Never retry the same material twice.
            written = world.stored_material(target.x, target.y) == material;
        }
        if (!written || world.stored_material(target.x, target.y) != material) {
            ++receipt.write_refused; continue;
        }
        model = std::move(acknowledged); // prepared native acknowledgement, noexcept
        ++receipt.placed; receipt.placed_serials.push_back(parcel.serial);
        if (threw) {
            receipt.reason = "world_write_completed_with_exception";
            // Keep the completed prefix accounted and let the host inspect its
            // World before another mutation. No unexecuted target is consumed.
            break;
        }
    }
    receipt.source_after = model.snapshot().revision;
    receipt.pending = static_cast<std::uint32_t>(model.snapshot().pending_debris.size());
    receipt.complete = receipt.placed == receipt.requested;
    if (receipt.reason.empty() && !receipt.complete) receipt.reason = "unplaced_material_retained";
    return receipt;
}

} // namespace cybersand::airframe_lab
