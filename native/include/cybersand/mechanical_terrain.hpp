#pragma once

#include "cybersand/material_rules.hpp"
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <cstdint>

namespace cybersand {

// PIXELTANKS-GENESIS-001: serialized external-owner material mechanics.
// No second solver or per-cell body is introduced. Push relocates complete
// native tuples. Cargo freezes only Powder tuples (no liquid sidecars), with
// explicit material/state/thermal custody until release. Ordinary simulation
// remains the sole authority for material that stays in the World.
class MechanicalTerrain final {
public:
    static constexpr std::size_t kBuckets = 8;
    static constexpr std::size_t kBucketCapacity = 512;
    static constexpr std::int32_t kMaximumRadius = 12;
    static constexpr std::uint32_t kMaximumCells = 64;
    static constexpr std::int32_t kMaximumReach = 12;

    enum class Kind : std::uint8_t { Push, Collect, Release };
    struct Command {
        Kind kind = Kind::Push;
        std::int32_t x = 0, y = 0, radius = 1;
        std::int32_t dx = 1, dy = 0, reach = 6;
        std::uint32_t maximum_cells = 16, bucket = 0;
    };
    struct Parcel {
        Material material = Material::Empty;
        std::uint16_t state_a = 0;
        std::uint8_t state_b = 0;
        std::int16_t temperature = 200;
    };
    struct Cargo {
        std::array<Parcel, kBucketCapacity> cells{};
        std::size_t count = 0;
        [[nodiscard]] std::uint64_t density_sum() const noexcept {
            std::uint64_t value = 0;
            for (std::size_t i = 0; i < count; ++i)
                value += MaterialRules::descriptor(cells[i].material).density;
            return value;
        }
    };
    struct Result {
        bool accepted = false;
        std::uint32_t scanned = 0, moved = 0, collected = 0, released = 0;
        std::uint32_t blocked = 0, unsupported = 0;
        std::size_t remaining = 0;
        std::uint64_t carried_density = 0;
        const char* reason = "invalid_command";
    };

    [[nodiscard]] static bool cargo_material(Material material) noexcept {
        return MaterialRules::descriptor(material).state == MaterialState::Powder &&
            MaterialRules::descriptor(material).movable &&
            !MaterialRules::is_hard_surface(material);
    }
    [[nodiscard]] const Cargo& cargo(std::size_t id) const noexcept { return cargo_[id]; }
    [[nodiscard]] bool empty() const noexcept {
        for (const auto& bucket : cargo_) if (bucket.count != 0) return false;
        return true;
    }
    // Reconstruction-only API. The adapter enforces fresh-owner admission and
    // validates the complete finite record before swapping this owner in.
    [[nodiscard]] bool restore_parcel(std::size_t bucket, Parcel value) noexcept {
        if (bucket >= kBuckets || !cargo_material(value.material) ||
            value.state_a > 255 || cargo_[bucket].count >= kBucketCapacity) return false;
        cargo_[bucket].cells[cargo_[bucket].count++] = value;
        return true;
    }

    [[nodiscard]] Result apply(World& world, RectI64 bounds, const Command& command) {
        Result out;
        if (world.has_failed()) { out.reason = "world_failed"; return out; }
        if (world.is_tick_in_progress()) { out.reason = "tick_in_progress"; return out; }
        if (bounds.x != 0 || bounds.y != 0 || bounds.width < 1 || bounds.width > 8192 ||
            bounds.height < 1 || bounds.height > 2048 ||
            command.radius < 0 || command.radius > kMaximumRadius ||
            command.reach < 1 || command.reach > kMaximumReach ||
            command.maximum_cells < 1 || command.maximum_cells > kMaximumCells ||
            command.bucket >= kBuckets || !inside(bounds, command.x, command.y) ||
            command.dx < -1 || command.dx > 1 || command.dy < -1 || command.dy > 1 ||
            (command.kind == Kind::Push && command.dx == 0 && command.dy == 0) ||
            static_cast<unsigned>(command.kind) > static_cast<unsigned>(Kind::Release))
            return out;

        auto& bucket = cargo_[command.bucket];
        // Preallocate the bounded touched thermal/chunk region before any
        // authority moves. Ordinary mechanical steps subsequently reuse it.
        const auto margin = command.radius + command.reach + 1;
        const auto left = std::max<std::int64_t>(0, command.x - margin);
        const auto top = std::max<std::int64_t>(0, command.y - margin);
        const auto right = std::min<std::int64_t>(bounds.width, command.x + margin + 1);
        const auto bottom = std::min<std::int64_t>(bounds.height, command.y + margin + 1);
        world.reserve_temperature_region({left, top, right - left, bottom - top});

        out.accepted = true;
        out.reason = "applied";
        const auto radius = command.radius;
        // Visit leading cells first. Any push destination lies ahead of the
        // remaining scan, so the same parcel cannot be pushed twice per call.
        const auto x_step = command.dx >= 0 ? -1 : 1;
        const auto y_step = command.dy >= 0 ? -1 : 1;
        const auto first_x = command.x + (x_step < 0 ? radius : -radius);
        const auto first_y = command.y + (y_step < 0 ? radius : -radius);
        for (std::int32_t yi = 0; yi <= radius * 2; ++yi) {
            const auto y = first_y + yi * y_step;
            for (std::int32_t xi = 0; xi <= radius * 2; ++xi) {
                const auto x = first_x + xi * x_step;
                const auto ox = x - command.x, oy = y - command.y;
                if (ox * ox + oy * oy > radius * radius || !inside(bounds,x,y)) continue;
                if (out.moved + out.collected + out.released >= command.maximum_cells) break;
                ++out.scanned;
                if (command.kind == Kind::Release) {
                    if (bucket.count == 0) break;
                    if (world.stored_material(x,y) != Material::Empty ||
                        world.transient_obstacle_at(x,y) != 0) { ++out.blocked; continue; }
                    const auto parcel = bucket.cells[bucket.count - 1];
                    // All storage and tuple validation have completed. The
                    // serialized owner retires cargo only after native write.
                    if (!world.set_cell_state(x,y,parcel.material,parcel.state_a,parcel.state_b)) {
                        ++out.blocked; continue;
                    }
                    world.set_temperature(x,y,parcel.temperature);
                    bucket.cells[--bucket.count] = {};
                    ++out.released;
                    continue;
                }
                const auto material = world.stored_material(x,y);
                if (material == Material::Empty) continue;
                if (!cargo_material(material)) { ++out.unsupported; continue; }
                if (world.transient_obstacle_at(x,y) != 0) { ++out.blocked; continue; }
                if (command.kind == Kind::Collect) {
                    if (bucket.count == kBucketCapacity) { ++out.blocked; continue; }
                    const Parcel parcel{material,world.stored_state_a(x,y),
                        world.stored_state_b(x,y),world.stored_temperature(x,y)};
                    if (!world.set_cell_state(x,y,Material::Empty,0,0)) {
                        ++out.blocked; continue;
                    }
                    world.set_temperature(x,y,world.config().ambient_temperature);
                    bucket.cells[bucket.count++] = parcel;
                    ++out.collected;
                    continue;
                }
                bool moved = false;
                // Search a straight, bounded path. Occupied movable grains may
                // be traversed as a documented bulk displacement approximation.
                // Hard cells, non-powders, body masks and diagonal corner cuts
                // block the complete path; no parcel crosses a wall.
                for (std::int32_t distance = 1; distance <= command.reach; ++distance) {
                    const auto tx = x + command.dx * distance;
                    const auto ty = y + command.dy * distance;
                    if (!inside(bounds,tx,ty) || blocked_path(world,tx,ty)) break;
                    if (command.dx != 0 && command.dy != 0 &&
                        (blocked_path(world,tx-command.dx,ty) ||
                         blocked_path(world,tx,ty-command.dy))) break;
                    if (world.stored_material(tx,ty) != Material::Empty) continue;
                    moved = world.relocate_stored_cell(x,y,tx,ty);
                    if (moved) ++out.moved;
                    break;
                }
                if (!moved) ++out.blocked;
            }
        }
        out.remaining = bucket.count;
        out.carried_density = bucket.density_sum();
        return out;
    }

private:
    std::array<Cargo,kBuckets> cargo_{};
    [[nodiscard]] static bool inside(RectI64 b, std::int64_t x, std::int64_t y) noexcept {
        return x >= 0 && y >= 0 && x < b.width && y < b.height;
    }
    [[nodiscard]] static bool blocked_path(const World& world,
        std::int32_t x, std::int32_t y) noexcept {
        const auto material = world.stored_material(x,y);
        return world.transient_obstacle_at(x,y) != 0 ||
            (material != Material::Empty && !cargo_material(material));
    }
};

} // namespace cybersand
