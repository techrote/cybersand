#pragma once

#include "cybersand/material.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <limits>
#include <span>
#include <string>
#include <utility>
#include <vector>

namespace cybersand::aircraft {

// Native aircraft-local material owner. Environment cells remain owned by
// World. Removed material stays in a bounded outbox until actual transfer is
// acknowledged. No mutable buffers or per-cell physics bodies cross owners.
inline constexpr std::size_t kMaximumCells = 4096;
inline constexpr int kMaximumSide = 64;
inline constexpr std::size_t kMaximumRegions = 16;
inline constexpr std::size_t kMaximumRectangles = 128;
inline constexpr std::size_t kMaximumPending = 8192;
inline constexpr std::size_t kMaximumFragments = 8;
inline constexpr std::uint64_t kMaximumSerial = 9'007'199'254'740'991ULL;
inline constexpr std::uint16_t kNoSupportCell = std::numeric_limits<std::uint16_t>::max();
// Selectively adopted from AIRFRAME-DESTRUCTION-LAB-001 (#833): material
// adjacency, load-bearing connectivity and authored control/support bindings
// are different relationships. These values annotate THIS material owner;
// there is no independently evolving airframe cell store or force solver.
enum class SupportRole : std::uint8_t { Empty, Skin, Spar, Rib, Linkage, Core, Engine, Payload, Gear };
struct SupportTopology {
    std::vector<std::uint8_t> roles;
    std::vector<std::uint16_t> bindings, anchors;
};
[[nodiscard]] inline bool load_bearing(SupportRole role) noexcept {
    return role == SupportRole::Spar || role == SupportRole::Rib || role == SupportRole::Core ||
        role == SupportRole::Engine || role == SupportRole::Payload || role == SupportRole::Gear;
}
struct Point { double x = 0, y = 0; };
struct Rect { int x = 0, y = 0, width = 0, height = 0; };
enum class RegionKind : std::uint8_t { Structure, Aerodynamic, Propulsion, Compartment };
struct Region {
    std::string id;
    RegionKind kind = RegionKind::Structure;
    Rect bounds;
    // Retained across fragment ownership; never regain a whole wing.
    std::uint32_t authored_cells = 0;
    std::uint16_t root = kNoSupportCell, linkage = kNoSupportCell;
};
struct RegionState {
    Region definition;
    std::uint32_t initial_cells = 0, occupied_cells = 0;
    double area_fraction = 0;
    Point center;
    bool breached = false;
    std::uint32_t supported_cells = 0, attached_cells = 0;
    double supported_fraction = 0, attached_fraction = 0, control_authority = 0;
    Point drag_center;
    bool root_connected = false, linkage_connected = false;
};
struct Parcel { std::uint64_t serial = 0; std::uint16_t index = 0; Material material = Material::Empty; };
struct Component { std::vector<std::uint16_t> cells; double mass = 0; Point center; };
struct ContactProbe { std::uint16_t cell = 0; Point local_point; };
struct Geometry {
    std::uint32_t occupied_cells = 0;
    double mass = 0, inertia = 0, density_sum = 0;
    Point center_of_mass;
    std::vector<Rect> rectangles;
    std::vector<Component> components;
    std::vector<RegionState> regions;
    std::vector<std::uint8_t> exterior_surface;
    std::vector<ContactProbe> contact_probes;
    std::size_t primary_component = 0;
    bool support_topology = false;
    std::vector<std::uint8_t> supported, attached;
};
struct Result {
    bool accepted = false;
    std::string reason;
    std::uint32_t changed_cells = 0;
    double removed_mass = 0;
    std::uint64_t revision = 0;
    std::uint16_t reaction_rule = 0;
};
struct State {
    std::uint32_t version = 1;
    int width = 0, height = 0;
    double mass_scale = 0;
    std::vector<std::uint8_t> cells, original_cells;
    std::vector<Region> regions;
    std::vector<Parcel> pending;
    std::uint64_t revision = 0, next_serial = 1;
    std::uint64_t released_cells = 0, detached_cells = 0, converted_void_cells = 0;
    double released_mass = 0, detached_mass = 0, converted_mass_delta = 0;
    SupportTopology support;
};
struct FragmentStamp { std::uint64_t generation = 0, revision = 0, signature = 0; };

class Structure final {
public:
    [[nodiscard]] bool configured() const noexcept { return configured_; }
    [[nodiscard]] const State& state() const noexcept { return state_; }
    [[nodiscard]] const Geometry& geometry() const noexcept { return geometry_; }
    [[nodiscard]] std::uint64_t revision() const noexcept { return state_.revision; }
    [[nodiscard]] std::uint64_t geometry_rebuilds() const noexcept { return geometry_rebuilds_; }
    [[nodiscard]] double last_update_microseconds() const noexcept { return last_update_us_; }
    [[nodiscard]] double initial_mass() const noexcept { return original_mass_; }
    // Content identity detects stale transactions; it is not a security
    // primitive. Canonical integer-byte order avoids host endianness.
    [[nodiscard]] std::uint64_t signature() const noexcept {
        std::uint64_t hash = 14695981039346656037ULL;
        const auto add = [&](std::uint64_t value) {
            for (unsigned byte = 0; byte < 8; ++byte) { hash ^= (value >> (byte*8)) & 255U; hash *= 1099511628211ULL; }
        };
        add(configured_); add(state_.version); add(state_.width); add(state_.height);
        add(std::bit_cast<std::uint64_t>(state_.mass_scale)); add(state_.revision); add(state_.next_serial);
        add(state_.released_cells); add(state_.detached_cells); add(state_.converted_void_cells);
        add(std::bit_cast<std::uint64_t>(state_.released_mass)); add(std::bit_cast<std::uint64_t>(state_.detached_mass));
        add(std::bit_cast<std::uint64_t>(state_.converted_mass_delta));
        for (const auto* bytes : {&state_.cells, &state_.original_cells, &state_.support.roles}) {
            add(bytes->size()); for (const auto value : *bytes) add(value);
        }
        for (const auto* values : {&state_.support.bindings, &state_.support.anchors}) {
            add(values->size()); for (const auto value : *values) add(value);
        }
        add(state_.regions.size());
        for (const auto& region : state_.regions) {
            add(region.id.size()); for (const unsigned char value : region.id) add(value);
            add(static_cast<std::uint8_t>(region.kind)); add(region.bounds.x); add(region.bounds.y);
            add(region.bounds.width); add(region.bounds.height); add(region.authored_cells); add(region.root); add(region.linkage);
        }
        add(state_.pending.size());
        for (const auto& parcel : state_.pending) { add(parcel.serial); add(parcel.index); add(static_cast<std::uint8_t>(parcel.material)); }
        return hash;
    }
    [[nodiscard]] FragmentStamp fragment_stamp(std::uint64_t generation) const noexcept {
        return configured_ && generation > 0 && generation <= kMaximumSerial ?
            FragmentStamp{generation, state_.revision, signature()} : FragmentStamp{};
    }
    [[nodiscard]] std::uint32_t initial_cells() const noexcept { return original_count_; }
    [[nodiscard]] double pending_mass() const noexcept {
        double total = 0;
        for (const auto& parcel : state_.pending) total += cell_mass(parcel.material);
        return total;
    }
    [[nodiscard]] double mass_balance_error() const noexcept {
        return original_mass_ + state_.converted_mass_delta - geometry_.mass -
            pending_mass() - state_.released_mass - state_.detached_mass;
    }
    [[nodiscard]] std::int64_t cell_balance_error() const noexcept {
        return static_cast<std::int64_t>(original_count_) -
            static_cast<std::int64_t>(geometry_.occupied_cells + state_.pending.size() +
                state_.released_cells + state_.detached_cells + state_.converted_void_cells);
    }
    [[nodiscard]] Point local_point(std::uint16_t index) const noexcept {
        return {double(index % state_.width) + .5 - double(state_.width) * .5,
            double(index / state_.width) + .5 - double(state_.height) * .5};
    }
    [[nodiscard]] Material material_at(int x, int y) const noexcept {
        if (!configured_ || x < 0 || y < 0 || x >= state_.width || y >= state_.height)
            return Material::Empty;
        return static_cast<Material>(state_.cells[std::size_t(y) * state_.width + x]);
    }
    [[nodiscard]] double cell_mass(Material material) const noexcept {
        return double(material_definition(material).density) * state_.mass_scale;
    }

    Result configure(int width, int height, std::span<const std::uint8_t> cells,
                     std::vector<Region> regions, double mass_scale) {
        if (width < 1 || height < 1 || width > kMaximumSide || height > kMaximumSide ||
            cells.size() != std::size_t(width) * height || cells.size() > kMaximumCells ||
            regions.size() > kMaximumRegions) return refuse("configuration_capacity");
        State candidate;
        candidate.width = width; candidate.height = height; candidate.mass_scale = mass_scale;
        candidate.cells.assign(cells.begin(), cells.end());
        candidate.original_cells = candidate.cells;
        candidate.regions = std::move(regions); candidate.revision = 1;
        return restore(std::move(candidate));
    }

    // Explicit authoring transaction. Support metadata adds no material, mass
    // or collider and is reconstructed along with the existing state.
    Result configure_support(SupportTopology topology, std::span<const Region> regions) {
        if (!configured_ || regions.size() != state_.regions.size()) return refuse("invalid_support_regions");
        if (state_.revision >= kMaximumSerial) return refuse("serial_exhausted");
        auto candidate = state_;
        candidate.version = 2; candidate.support = std::move(topology); ++candidate.revision;
        for (std::size_t i = 0; i < regions.size(); ++i) {
            if (regions[i].id != candidate.regions[i].id) return refuse("invalid_support_region_identity");
            candidate.regions[i].root = regions[i].root;
            candidate.regions[i].linkage = regions[i].linkage;
        }
        return restore(std::move(candidate));
    }

    // Never trust saved mass/colliders/connectivity. Recompute from validated
    // material IDs and require a balanced ownership ledger before replacement.
    Result restore(State candidate) {
        const auto started = std::chrono::steady_clock::now();
        const auto invalid = validate_state(candidate);
        if (!invalid.empty()) return refuse(invalid);
        Structure staged;
        staged.state_ = std::move(candidate); staged.configured_ = true;
        for (const auto value : staged.state_.original_cells) if (value) {
            ++staged.original_count_;
            staged.original_mass_ += staged.cell_mass(static_cast<Material>(value));
        }
        for (auto& region : staged.state_.regions) {
            std::uint32_t actual = 0;
            for (int y = region.bounds.y; y < region.bounds.y + region.bounds.height; ++y)
                for (int x = region.bounds.x; x < region.bounds.x + region.bounds.width; ++x)
                    actual += staged.state_.original_cells[std::size_t(y) * staged.state_.width + x] != 0;
            if (!region.authored_cells) region.authored_cells = actual;
            if (region.authored_cells < actual) return refuse("invalid_authored_region_area");
        }
        staged.geometry_ = staged.build_geometry(staged.state_.cells);
        if (staged.geometry_.rectangles.size() > kMaximumRectangles) return refuse("collider_rectangle_budget");
        if (staged.cell_balance_error() != 0 ||
            std::abs(staged.mass_balance_error()) > 1e-8 * std::max(1., staged.original_mass_))
            return refuse("material_ownership_ledger_mismatch");
        staged.geometry_rebuilds_ = geometry_rebuilds_ + 1;
        staged.last_update_us_ = elapsed(started);
        *this = std::move(staged);
        return accepted();
    }

    Result remove_rect(Rect bounds) {
        if (!configured_ || !valid_rect(bounds, false)) return refuse("invalid_removal_rect");
        return remove_matching([&](int x, int y) {
            return x >= bounds.x && y >= bounds.y && x < std::int64_t(bounds.x) + bounds.width &&
                y < std::int64_t(bounds.y) + bounds.height;
        });
    }
    Result remove_disc(Point point, double radius) {
        if (!configured_ || !finite(point) || !std::isfinite(radius) || radius < 0 || radius > 128)
            return refuse("invalid_removal_disc");
        return remove_matching([&](int x, int y) {
            const double dx = double(x) + .5 - point.x, dy = double(y) + .5 - point.y;
            return dx * dx + dy * dy <= radius * radius;
        });
    }

    // An impact adapter supplies a bounded local removal budget derived from
    // an observed contact. This is explicit game damage, not a fracture law.
    // Nearest-cell selection is deterministic, followed by one ordinary
    // ownership/geometry transaction that retains every removed native cell.
    Result damage_disc(Point point, double radius, std::size_t maximum_cells,
                       std::uint64_t expected_revision, std::uint64_t expected_signature) {
        if (!configured_ || !finite(point) || !std::isfinite(radius) || radius < 0 || radius > 16 ||
            maximum_cells < 1 || maximum_cells > 64) return refuse("invalid_bounded_damage");
        if (expected_revision != state_.revision || expected_signature != signature()) return refuse("stale_damage_source");
        std::vector<std::pair<double,std::uint16_t>> candidates;
        for (std::size_t i = 0; i < state_.cells.size(); ++i) if (state_.cells[i]) {
            const double dx = double(i % state_.width) + .5 - point.x;
            const double dy = double(i / state_.width) + .5 - point.y;
            const double distance = dx*dx + dy*dy;
            if (distance <= radius*radius) candidates.emplace_back(distance,static_cast<std::uint16_t>(i));
        }
        std::sort(candidates.begin(),candidates.end());
        if (candidates.size() > maximum_cells) candidates.resize(maximum_cells);
        std::vector<std::uint8_t> selected(state_.cells.size(),0);
        for (const auto& candidate : candidates) selected[candidate.second]=1;
        return remove_matching([&](int x, int y) { return selected[std::size_t(y)*state_.width+x] != 0; });
    }

    // Only existing native pair reactions that preserve the source are
    // admitted. A consuming source needs an atomic two-owner World transfer.
    // No substitute combustion/temperature law is implemented here.
    // Preview validates actual native rule applicability without changing cells,
    // revision or ledgers. Geometry/collider capacity is checked on commit.
    [[nodiscard]] Result preview_contact(int x, int y, Material source, std::uint8_t roll) const {
        if (!configured_ || x < 0 || y < 0 || x >= state_.width || y >= state_.height ||
            !valid_material(static_cast<std::uint16_t>(source))) return refuse("invalid_contact");
        const auto old = material_at(x, y);
        if (old == Material::Empty) return refuse("contact_target_empty");
        if (!exposed(x, y)) return refuse("contact_target_not_exposed");
        const auto reaction = MaterialRules::pair_reaction(source, old, roll);
        if (!reaction) return refuse("no_admitted_pair_reaction");
        if (reaction->source_product != source) return refuse("source_product_requires_atomic_world_transfer");
        auto result = accepted(reaction->target_product == old ? 0U : 1U,
            reaction->target_product == old ? 0. : cell_mass(old));
        result.reaction_rule = reaction->rule_index;
        return result;
    }

    Result react_contact(int x, int y, Material source, std::uint8_t roll) {
        const auto preview = preview_contact(x, y, source, roll);
        if (!preview.accepted || !preview.changed_cells) return preview;
        const auto index = static_cast<std::uint16_t>(y * state_.width + x);
        const auto old = material_at(x, y);
        const auto reaction = MaterialRules::pair_reaction(source, old, roll);
        const auto product = reaction->target_product;
        if (state_.revision >= kMaximumSerial || state_.next_serial >= kMaximumSerial) return refuse("serial_exhausted");
        const bool remains = product != Material::Empty && material_definition(product).state == MaterialState::Solid;
        const bool parcel = product != Material::Empty && !remains;
        if (parcel && state_.pending.size() >= kMaximumPending) return refuse("pending_material_budget");
        const auto started = std::chrono::steady_clock::now();
        auto cells = state_.cells;
        cells[index] = remains ? static_cast<std::uint8_t>(product) : 0;
        auto geometry = build_geometry(cells);
        if (geometry.rectangles.size() > kMaximumRectangles) return refuse("collider_rectangle_budget");
        state_.cells = std::move(cells); geometry_ = std::move(geometry);
        state_.converted_mass_delta += cell_mass(product) - cell_mass(old);
        if (parcel) state_.pending.push_back({state_.next_serial++, index, product});
        if (product == Material::Empty) ++state_.converted_void_cells;
        ++state_.revision; ++geometry_rebuilds_; last_update_us_ = elapsed(started);
        auto result = accepted(1, cell_mass(old)); result.reaction_rule = reaction->rule_index;
        return result;
    }

    Result acknowledge(std::span<const std::uint64_t> serials) {
        if (!configured_ || serials.size() > kMaximumPending) return refuse("invalid_acknowledgement");
        std::vector<std::uint64_t> sorted(serials.begin(), serials.end());
        std::sort(sorted.begin(), sorted.end());
        if (std::adjacent_find(sorted.begin(), sorted.end()) != sorted.end()) return refuse("duplicate_acknowledgement");
        std::size_t found = 0;
        for (const auto& parcel : state_.pending)
            if (std::binary_search(sorted.begin(), sorted.end(), parcel.serial)) ++found;
        if (found != sorted.size()) return refuse("unknown_or_stale_parcel");
        if (found == 0) return accepted();
        if (state_.revision >= kMaximumSerial) return refuse("serial_exhausted");
        double mass = 0;
        std::erase_if(state_.pending, [&](const Parcel& parcel) {
            if (!std::binary_search(sorted.begin(), sorted.end(), parcel.serial)) return false;
            mass += cell_mass(parcel.material); return true;
        });
        state_.released_cells += found; state_.released_mass += mass; ++state_.revision;
        return accepted(static_cast<std::uint32_t>(found), mass);
    }

    // Reserve physical capacity first; retain returned owners until admission.
    // Tiny/capped components remain source-owned with their exact collision.
    std::vector<Structure> extract_fragments_reserved(FragmentStamp stamp, std::uint64_t current_generation,
        std::size_t maximum, std::size_t minimum_cells = 4) {
        if (!configured_ || !current_generation || current_generation > kMaximumSerial ||
            stamp.generation != current_generation || stamp.revision != state_.revision || stamp.signature != signature()) return {};
        return extract_fragments(maximum,minimum_cells);
    }
    std::vector<Structure> extract_fragments(std::size_t maximum, std::size_t minimum_cells = 4) {
        std::vector<Structure> fragments;
        if (!configured_ || maximum > kMaximumFragments || minimum_cells == 0 ||
            minimum_cells > kMaximumCells || maximum == 0 || state_.revision >= kMaximumSerial) return fragments;
        std::vector<std::size_t> candidates;
        for (std::size_t i = 0; i < geometry_.components.size(); ++i)
            if (i != geometry_.primary_component && geometry_.components[i].cells.size() >= minimum_cells) candidates.push_back(i);
        std::stable_sort(candidates.begin(), candidates.end(), [&](auto a, auto b) {
            return geometry_.components[a].cells.size() > geometry_.components[b].cells.size();
        });
        if (candidates.size() > maximum) candidates.resize(maximum);
        if (candidates.empty()) return fragments;
        const auto started = std::chrono::steady_clock::now();
        auto remaining = state_.cells;
        double detached_mass = 0; std::uint64_t detached_cells = 0;
        for (const auto component_index : candidates) {
            const auto& component = geometry_.components[component_index];
            std::vector<std::uint8_t> cells(remaining.size(), 0);
            for (const auto index : component.cells) { cells[index] = remaining[index]; remaining[index] = 0; }
            Structure fragment;
            auto fragment_regions = state_.regions;
            for (auto& region : fragment_regions) { region.root = kNoSupportCell; region.linkage = kNoSupportCell; }
            if (!fragment.configure(state_.width, state_.height, cells, fragment_regions, state_.mass_scale).accepted) return {};
            if (state_.version == 2) {
                // The child inherits authored support only for the matter it
                // actually receives. Parent anchors and severed bindings do not
                // regenerate, so disconnected machinery cannot regain power.
                SupportTopology support;
                support.roles.assign(cells.size(), 0);
                support.bindings.assign(cells.size(), kNoSupportCell);
                for (std::size_t i = 0; i < cells.size(); ++i) if (cells[i]) {
                    support.roles[i] = state_.support.roles[i];
                    const auto target = state_.support.bindings[i];
                    if (target != kNoSupportCell && cells[target]) support.bindings[i] = target;
                }
                for (const auto anchor : state_.support.anchors) if (cells[anchor]) support.anchors.push_back(anchor);
                for (std::size_t i = 0; i < fragment_regions.size(); ++i) {
                    const auto& source = state_.regions[i];
                    if (source.root != kNoSupportCell && cells[source.root]) fragment_regions[i].root = source.root;
                    if (source.linkage != kNoSupportCell && cells[source.linkage]) fragment_regions[i].linkage = source.linkage;
                }
                if (!fragment.configure_support(std::move(support), fragment_regions).accepted) return {};
            }
            detached_mass += fragment.geometry_.mass; detached_cells += fragment.geometry_.occupied_cells;
            fragments.push_back(std::move(fragment));
        }
        auto geometry = build_geometry(remaining);
        if (geometry.rectangles.size() > kMaximumRectangles) return {};
        state_.cells = std::move(remaining); state_.detached_cells += detached_cells; state_.detached_mass += detached_mass;
        geometry_ = std::move(geometry); ++state_.revision; ++geometry_rebuilds_; last_update_us_ = elapsed(started);
        return fragments;
    }

private:
    State state_;
    Geometry geometry_;
    bool configured_ = false;
    std::uint32_t original_count_ = 0;
    double original_mass_ = 0, last_update_us_ = 0;
    std::uint64_t geometry_rebuilds_ = 0;
    static double elapsed(std::chrono::steady_clock::time_point start) {
        return std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - start).count();
    }
    [[nodiscard]] static bool finite(Point value) noexcept { return std::isfinite(value.x) && std::isfinite(value.y); }
    [[nodiscard]] static bool valid_rect(Rect rect, bool contained, int width = 64, int height = 64) {
        if (rect.width <= 0 || rect.height <= 0 || rect.width > 256 || rect.height > 256 ||
            rect.x < -256 || rect.x > 256 || rect.y < -256 || rect.y > 256) return false;
        return !contained || (rect.x >= 0 && rect.y >= 0 && rect.x + rect.width <= width && rect.y + rect.height <= height);
    }
    [[nodiscard]] static bool structure_material(std::uint8_t value) {
        return valid_material(value) && (value == 0 || material_definition(static_cast<Material>(value)).state == MaterialState::Solid);
    }
    [[nodiscard]] static std::string validate_state(const State& state) {
        if ((state.version != 1 && state.version != 2) || state.width < 1 || state.height < 1 || state.width > kMaximumSide || state.height > kMaximumSide ||
            state.cells.size() != std::size_t(state.width) * state.height || state.original_cells.size() != state.cells.size() ||
            state.cells.size() > kMaximumCells) return "invalid_dimensions_or_version";
        if (!std::isfinite(state.mass_scale) || state.mass_scale < 1e-9 || state.mass_scale > .01) return "invalid_mass_scale";
        if (state.regions.size() > kMaximumRegions || state.pending.size() > kMaximumPending) return "state_capacity_exceeded";
        if (!state.revision || state.revision > kMaximumSerial || !state.next_serial || state.next_serial > kMaximumSerial) return "invalid_serial";
        if (state.released_cells > kMaximumCells || state.detached_cells > kMaximumCells || state.converted_void_cells > kMaximumCells ||
            !std::isfinite(state.released_mass) || !std::isfinite(state.detached_mass) || !std::isfinite(state.converted_mass_delta) ||
            state.released_mass < 0 || state.detached_mass < 0) return "invalid_ownership_ledger";
        for (const auto cell : state.cells) if (!structure_material(cell)) return "invalid_structure_material";
        for (std::size_t i = 0; i < state.cells.size(); ++i)
            if (state.cells[i] && !state.original_cells[i]) return "material_outside_authored_structure";
        for (const auto cell : state.original_cells) if (!structure_material(cell)) return "invalid_original_material";
        if (state.version == 1) {
            if (!state.support.roles.empty() || !state.support.bindings.empty() || !state.support.anchors.empty())
                return "legacy_support_metadata";
        } else {
            if (state.support.roles.size() != state.cells.size() || state.support.bindings.size() != state.cells.size() ||
                state.support.anchors.size() > kMaximumRegions) return "support_capacity";
            std::vector<std::uint8_t> seen(state.cells.size(), 0);
            for (std::size_t i = 0; i < state.cells.size(); ++i) {
                const auto role = static_cast<SupportRole>(state.support.roles[i]);
                const auto target = state.support.bindings[i];
                if (state.support.roles[i] > static_cast<std::uint8_t>(SupportRole::Gear) ||
                    (state.original_cells[i] != 0) != (role != SupportRole::Empty)) return "invalid_support_role";
                if (target != kNoSupportCell && (target >= state.cells.size() || !state.original_cells[target] ||
                    !state.original_cells[i] || target == i || load_bearing(role))) return "invalid_support_binding";
            }
            for (const auto anchor : state.support.anchors) {
                if (anchor >= state.cells.size() || !state.original_cells[anchor] || seen[anchor] ||
                    !load_bearing(static_cast<SupportRole>(state.support.roles[anchor]))) return "invalid_support_anchor";
                seen[anchor] = 1;
            }
            // Only bindings on non-load-bearing cells are followed. A
            // physically present skin bridge is not a replacement spar.
            seen.assign(state.cells.size(), 0);
            std::vector<std::uint16_t> path;
            for (std::size_t seed = 0; seed < state.cells.size(); ++seed) {
                if (!state.original_cells[seed] || seen[seed]) continue;
                path.clear(); auto cursor = static_cast<std::uint16_t>(seed);
                while (cursor != kNoSupportCell && !load_bearing(static_cast<SupportRole>(state.support.roles[cursor]))) {
                    if (seen[cursor] == 1) return "cyclic_support_binding";
                    if (seen[cursor] == 2) break;
                    seen[cursor] = 1; path.push_back(cursor); cursor = state.support.bindings[cursor];
                }
                for (const auto index : path) seen[index] = 2;
                if (cursor != kNoSupportCell) seen[cursor] = 2;
            }
        }
        for (std::size_t i = 0; i < state.regions.size(); ++i) {
            const auto& region = state.regions[i];
            if (region.id.empty() || region.id.size() > 64 || region.authored_cells > kMaximumCells || static_cast<int>(region.kind) > static_cast<int>(RegionKind::Compartment) ||
                !valid_rect(region.bounds, true, state.width, state.height)) return "invalid_region";
            for (std::size_t j = 0; j < i; ++j) if (state.regions[j].id == region.id) return "duplicate_region";
            for (const auto endpoint : {region.root, region.linkage})
                if (endpoint != kNoSupportCell && (state.version != 2 || endpoint >= state.cells.size() ||
                    !state.original_cells[endpoint])) return "invalid_region_support";
        }
        std::vector<std::uint64_t> serials; serials.reserve(state.pending.size());
        std::vector<std::uint16_t> pending_indices; pending_indices.reserve(state.pending.size());
        for (const auto& parcel : state.pending) {
            if (!parcel.serial || parcel.serial >= state.next_serial || parcel.index >= state.cells.size() ||
                parcel.material == Material::Empty || !valid_material(static_cast<std::uint16_t>(parcel.material))) return "invalid_pending_parcel";
            if (state.cells[parcel.index] || !state.original_cells[parcel.index]) return "overlapping_pending_material";
            serials.push_back(parcel.serial); pending_indices.push_back(parcel.index);
        }
        std::sort(serials.begin(), serials.end());
        std::sort(pending_indices.begin(), pending_indices.end());
        if (std::adjacent_find(serials.begin(), serials.end()) != serials.end() ||
            std::adjacent_find(pending_indices.begin(), pending_indices.end()) != pending_indices.end()) return "duplicate_pending_parcel";
        return {};
    }
    [[nodiscard]] Result refuse(std::string reason) const { return {false, std::move(reason), 0, 0, state_.revision, 0}; }
    [[nodiscard]] Result accepted(std::uint32_t changed = 0, double mass = 0) const { return {true, {}, changed, mass, state_.revision, 0}; }
    [[nodiscard]] bool exposed(int x, int y) const {
        const auto index = std::size_t(y) * state_.width + x;
        return index < geometry_.exterior_surface.size() && geometry_.exterior_surface[index] != 0;
    }
    template<class Predicate> Result remove_matching(Predicate predicate) {
        if (state_.revision >= kMaximumSerial || state_.next_serial + state_.cells.size() > kMaximumSerial) return refuse("serial_exhausted");
        const auto started = std::chrono::steady_clock::now();
        auto cells = state_.cells; std::vector<Parcel> removed; double mass = 0;
        for (int y = 0; y < state_.height; ++y) for (int x = 0; x < state_.width; ++x) {
            const auto index = static_cast<std::uint16_t>(y * state_.width + x);
            if (!cells[index] || !predicate(x, y)) continue;
            const auto material = static_cast<Material>(cells[index]);
            removed.push_back({state_.next_serial + removed.size(), index, material}); mass += cell_mass(material); cells[index] = 0;
        }
        if (removed.empty()) return accepted();
        if (state_.pending.size() + removed.size() > kMaximumPending) return refuse("pending_material_budget");
        auto geometry = build_geometry(cells);
        if (geometry.rectangles.size() > kMaximumRectangles) return refuse("collider_rectangle_budget");
        state_.next_serial += removed.size(); state_.pending.insert(state_.pending.end(), removed.begin(), removed.end());
        state_.cells = std::move(cells); geometry_ = std::move(geometry); ++state_.revision; ++geometry_rebuilds_; last_update_us_ = elapsed(started);
        return accepted(static_cast<std::uint32_t>(removed.size()), mass);
    }

    [[nodiscard]] Geometry build_geometry(const std::vector<std::uint8_t>& cells) const;
    template<class Visitor> void visit_neighbors(std::uint16_t index, Visitor visitor) const {
        const int x = index % state_.width, y = index / state_.width;
        if (x > 0) visitor(static_cast<std::uint16_t>(index - 1));
        if (x + 1 < state_.width) visitor(static_cast<std::uint16_t>(index + 1));
        if (y > 0) visitor(static_cast<std::uint16_t>(index - state_.width));
        if (y + 1 < state_.height) visitor(static_cast<std::uint16_t>(index + state_.width));
    }
};

inline Geometry Structure::build_geometry(const std::vector<std::uint8_t>& cells) const {
    Geometry result;
    Point weighted;
    double moment_origin = 0;
    for (std::size_t i = 0; i < cells.size(); ++i) if (cells[i]) {
        const auto mass = cell_mass(static_cast<Material>(cells[i]));
        const auto point = local_point(static_cast<std::uint16_t>(i));
        ++result.occupied_cells;
        result.density_sum += material_definition(static_cast<Material>(cells[i])).density;
        result.mass += mass;
        weighted.x += point.x * mass; weighted.y += point.y * mass;
        // Unit square mass contributes its own polar inertia, not a point.
        moment_origin += mass * (point.x * point.x + point.y * point.y + 1. / 6.);
    }
    if (result.mass > 0) {
        result.center_of_mass = {weighted.x / result.mass, weighted.y / result.mass};
        result.inertia = std::max(0., moment_origin - result.mass *
            (result.center_of_mass.x * result.center_of_mass.x + result.center_of_mass.y * result.center_of_mass.y));
    }
    // Exact row-run cover. Identical runs in adjacent rows merge; no empty
    // pixels are filled to satisfy an approximation or performance budget.
    std::vector<std::size_t> previous, current;
    for (int y = 0; y < state_.height; ++y) {
        current.clear();
        for (int x = 0; x < state_.width;) {
            if (!cells[std::size_t(y) * state_.width + x]) { ++x; continue; }
            const int start = x;
            while (x < state_.width && cells[std::size_t(y) * state_.width + x]) ++x;
            bool merged = false;
            for (const auto prior : previous) {
                auto& rect = result.rectangles[prior];
                if (rect.x == start && rect.width == x - start) {
                    ++rect.height; current.push_back(prior); merged = true; break;
                }
            }
            if (!merged) {
                current.push_back(result.rectangles.size());
                result.rectangles.push_back({start, y, x - start, 1});
            }
        }
        previous = current;
    }
    std::vector<std::uint8_t> seen(cells.size(), 0);
    std::vector<std::uint16_t> queue; queue.reserve(cells.size());
    for (std::size_t seed = 0; seed < cells.size(); ++seed) {
        if (!cells[seed] || seen[seed]) continue;
        Component component;
        queue.clear(); queue.push_back(static_cast<std::uint16_t>(seed)); seen[seed] = 1;
        for (std::size_t head = 0; head < queue.size(); ++head) {
            const auto index = queue[head]; component.cells.push_back(index);
            const auto point = local_point(index);
            const auto mass = cell_mass(static_cast<Material>(cells[index]));
            component.mass += mass; component.center.x += point.x * mass; component.center.y += point.y * mass;
            visit_neighbors(index, [&](std::uint16_t next) {
                if (cells[next] && !seen[next]) { seen[next] = 1; queue.push_back(next); }
            });
        }
        component.center.x /= component.mass; component.center.y /= component.mass;
        result.components.push_back(std::move(component));
    }
    // The central material component remains the principal body. If its
    // anchor is removed, retain the largest component with a stable tie break.
    const auto anchor = static_cast<std::uint16_t>((state_.height / 2) * state_.width + state_.width / 2);
    std::size_t largest = 0; bool anchored = false;
    for (std::size_t i = 0; i < result.components.size(); ++i) {
        const auto& component = result.components[i];
        if (!anchored && component.cells.size() > largest) { largest = component.cells.size(); result.primary_component = i; }
        const bool contains_anchor = state_.version == 2 ?
            std::any_of(state_.support.anchors.begin(), state_.support.anchors.end(), [&](auto index) {
                return std::find(component.cells.begin(), component.cells.end(), index) != component.cells.end();
            }) : std::find(component.cells.begin(), component.cells.end(), anchor) != component.cells.end();
        if (contains_anchor && !anchored) {
            anchored = true; result.primary_component = i;
        }
    }
    // #833's bounded support projection, applied directly to this owner's
    // current material. Only anchor-connected load-bearing cells transmit
    // support; skin and linkage follow their explicit authored dependencies.
    result.support_topology = state_.version == 2;
    result.supported.assign(cells.size(), 0);
    result.attached.assign(cells.size(), 0);
    if (result.support_topology) {
        auto& attached = result.attached;
        if (!result.components.empty())
            for (const auto index : result.components[result.primary_component].cells) attached[index] = 1;
        queue.clear();
        for (const auto index : state_.support.anchors) if (attached[index]) {
            result.supported[index] = 1; queue.push_back(index);
        }
        for (std::size_t head = 0; head < queue.size(); ++head) visit_neighbors(queue[head], [&](auto next) {
            if (attached[next] && !result.supported[next] && load_bearing(static_cast<SupportRole>(state_.support.roles[next]))) {
                result.supported[next] = 1; queue.push_back(next);
            }
        });
        std::vector<std::uint8_t> known(cells.size(), 0);
        for (std::size_t i = 0; i < cells.size(); ++i)
            if (!attached[i] || load_bearing(static_cast<SupportRole>(state_.support.roles[i]))) known[i] = 1;
        for (std::size_t seed = 0; seed < cells.size(); ++seed) {
            if (known[seed]) continue;
            queue.clear(); auto cursor = static_cast<std::uint16_t>(seed);
            while (cursor != kNoSupportCell && !known[cursor]) {
                queue.push_back(cursor); cursor = state_.support.bindings[cursor];
            }
            const bool supported = cursor != kNoSupportCell && result.supported[cursor];
            for (const auto index : queue) { result.supported[index] = supported; known[index] = 1; }
        }
    } else {
        // Version-one snapshots retain their established occupancy contract.
        // They are never silently re-authored during reconstruction.
        for (std::size_t i = 0; i < cells.size(); ++i) result.supported[i] = result.attached[i] = cells[i] != 0;
    }
    // Exterior empty-space reachability is cached with geometry revisions.
    // A compartment reports breach when its interior reaches that exterior.
    seen.assign(cells.size(), 0); queue.clear();
    for (std::size_t i = 0; i < cells.size(); ++i) {
        const int x = int(i % state_.width), y = int(i / state_.width);
        if (!cells[i] && (x == 0 || y == 0 || x == state_.width - 1 || y == state_.height - 1)) {
            seen[i] = 1; queue.push_back(static_cast<std::uint16_t>(i));
        }
    }
    for (std::size_t head = 0; head < queue.size(); ++head) visit_neighbors(queue[head], [&](std::uint16_t next) {
        if (!cells[next] && !seen[next]) { seen[next] = 1; queue.push_back(next); }
    });
    result.exterior_surface.assign(cells.size(), 0);
    for (std::size_t index = 0; index < cells.size(); ++index) if (cells[index]) {
        const int x = int(index % state_.width), y = int(index / state_.width);
        const auto center = local_point(static_cast<std::uint16_t>(index));
        for (const auto direction : {std::array<int,2>{-1,0},{1,0},{0,-1},{0,1}}) {
            const int nx = x + direction[0], ny = y + direction[1];
            const bool outside = nx < 0 || ny < 0 || nx >= state_.width || ny >= state_.height;
            if (!outside && !seen[std::size_t(ny) * state_.width + nx]) continue;
            result.exterior_surface[index] = 1;
            // The adjacent exterior cell centre is sampled by the World owner;
            // the worker still rejects a point covered by any actual rigid mask.
            result.contact_probes.push_back({static_cast<std::uint16_t>(index),
                {center.x + direction[0], center.y + direction[1]}});
        }
    }
    for (const auto& region : state_.regions) {
        RegionState observed; observed.definition = region;
        observed.initial_cells = region.authored_cells;
        Point centroid, supported_centroid, attached_centroid;
        for (int y = region.bounds.y; y < region.bounds.y + region.bounds.height; ++y)
            for (int x = region.bounds.x; x < region.bounds.x + region.bounds.width; ++x) {
                const auto index = static_cast<std::uint16_t>(y * state_.width + x);
                if (cells[index]) {
                    ++observed.occupied_cells;
                    const auto point = local_point(index); centroid.x += point.x; centroid.y += point.y;
                    if (result.attached[index]) {
                        ++observed.attached_cells;
                        attached_centroid.x += point.x; attached_centroid.y += point.y;
                    }
                    if (result.supported[index]) {
                        ++observed.supported_cells;
                        supported_centroid.x += point.x; supported_centroid.y += point.y;
                    }
                }
                if (seen[index]) observed.breached = true;
            }
        observed.area_fraction = observed.initial_cells ?
            std::clamp(double(observed.occupied_cells) / observed.initial_cells, 0., 1.) : 0.;
        observed.supported_fraction = observed.initial_cells ?
            std::clamp(double(observed.supported_cells) / observed.initial_cells, 0., 1.) : 0.;
        observed.attached_fraction = observed.initial_cells ?
            std::clamp(double(observed.attached_cells) / observed.initial_cells, 0., 1.) : 0.;
        observed.root_connected = !result.support_topology ||
            (region.root != kNoSupportCell && result.supported[region.root]);
        observed.linkage_connected = !result.support_topology || region.linkage == kNoSupportCell || result.supported[region.linkage];
        observed.control_authority = observed.root_connected && observed.linkage_connected ? observed.supported_fraction : 0.;
        observed.center = observed.occupied_cells ?
            Point{centroid.x / observed.occupied_cells, centroid.y / observed.occupied_cells} :
            Point{region.bounds.x + region.bounds.width * .5 - state_.width * .5,
                region.bounds.y + region.bounds.height * .5 - state_.height * .5};
        if (observed.supported_cells && result.support_topology)
            observed.center = {supported_centroid.x / observed.supported_cells, supported_centroid.y / observed.supported_cells};
        observed.drag_center = observed.attached_cells ? Point{attached_centroid.x / observed.attached_cells,
            attached_centroid.y / observed.attached_cells} : observed.center;
        result.regions.push_back(std::move(observed));
    }
    return result;
}

} // namespace cybersand::aircraft
