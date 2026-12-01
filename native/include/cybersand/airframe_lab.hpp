#pragma once

#include "cybersand/material.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <span>
#include <string>
#include <utility>
#include <vector>

namespace cybersand::airframe_lab {

// Research apparatus. This native owner contains aircraft-local matter only;
// World cells and Rapier bodies keep their existing, separate authorities.
inline constexpr std::size_t kMaximumCells = 4096;
inline constexpr int kMaximumSide = 64;
inline constexpr std::size_t kMaximumRegions = 16;
inline constexpr std::size_t kMaximumRectangles = 128;
inline constexpr std::size_t kMaximumFragments = 8;
inline constexpr std::size_t kMaximumAnchors = 16;
inline constexpr std::uint16_t kNoCell = std::numeric_limits<std::uint16_t>::max();
inline constexpr std::uint64_t kMaximumSerial = 9'007'199'254'740'991ULL;

struct Point { double x = 0, y = 0; };
struct Rect { int x = 0, y = 0, width = 0, height = 0; };
enum class Role : std::uint8_t { Empty, Skin, Spar, Rib, Linkage, Core, Engine, Payload, Gear };
enum class RegionKind : std::uint8_t { Structure, Wing, Tail, Control, Engine, Payload, Gear };
enum class Custody : std::uint8_t { Empty, Airframe, Fragment, Debris, Returned };

struct CellSpec {
    std::uint8_t material = 0;
    Role role = Role::Empty;
    std::uint16_t strength = 0;
    std::uint16_t region_mask = 0;
    // Authored attachment to a load-bearing cell. Skin cannot carry a severed
    // spar's load merely because neighboring skin pixels are still present.
    std::uint16_t support = kNoCell;
};
struct CellState {
    std::uint16_t strength = 0;
    Custody custody = Custody::Empty;
    // For Debris/Returned, retained provenance of the source fragment. Its
    // pose/point velocity belongs to the physics host until deposition ends.
    std::uint64_t fragment_id = 0;
    std::uint64_t parcel_serial = 0;
};
struct Region {
    std::string id;
    RegionKind kind = RegionKind::Structure;
    // -1 = left, +1 = right, 0 = centre. Planar proxy convention only.
    int side = 0;
    Rect bounds;
    std::uint16_t root = kNoCell;
    std::uint16_t linkage = kNoCell;
};
struct MassProperties {
    std::uint32_t cells = 0;
    double mass = 0;
    Point center_of_mass;
    double inertia = 0;
};
struct CellView {
    std::uint16_t index = 0;
    Point center;
    std::uint8_t material = 0;
    Role role = Role::Empty;
    std::uint16_t region_mask = 0;
    std::uint16_t initial_strength = 0, strength = 0;
    Custody custody = Custody::Empty;
    std::uint64_t fragment_id = 0;
    double mass = 0;
    bool present = false;
    bool attached = false;
    bool supported = false;
    std::uint16_t component = kNoCell;
};
struct RegionState {
    Region definition;
    std::uint32_t initial_cells = 0, current_cells = 0;
    std::uint32_t attached_cells = 0, supported_cells = 0;
    std::uint32_t initial_structural_cells = 0, structural_cells = 0;
    double strength_fraction = 0;
    bool root_connected = false, linkage_connected = false;
    Point center;
};
struct Component {
    // Stable deterministic component identifier: lowest contained cell index.
    std::uint16_t id = kNoCell;
    std::vector<std::uint16_t> cells;
    MassProperties properties;
    bool contains_anchor = false;
    bool primary = false;
};
struct Fragment {
    std::uint64_t id = 0;
    std::vector<std::uint16_t> cells;
    MassProperties properties;
    std::vector<Rect> rectangles;
};
struct Parcel {
    std::uint64_t serial = 0;
    std::uint16_t index = 0;
    std::uint8_t material = 0;
    std::uint64_t source_fragment_id = 0;
    Point center;
    double mass = 0;
};
struct Ledger {
    std::uint32_t initial_cells = 0, airframe_cells = 0, fragment_cells = 0;
    std::uint32_t debris_cells = 0, returned_cells = 0;
    double initial_mass = 0, airframe_mass = 0, fragment_mass = 0;
    double debris_mass = 0, returned_mass = 0;
    std::int64_t cell_error = 0;
    double mass_error = 0;
};
struct WorkCounters {
    std::uint64_t rebuilds = 0;
    std::uint32_t scanned_cells = 0, connectivity_visits = 0;
    std::uint32_t dirty_cells = 0;
    double rebuild_microseconds = 0;
};
struct Snapshot {
    std::uint32_t version = 1;
    int width = 0, height = 0;
    std::uint64_t revision = 0, signature = 0;
    // Fixed row-major roster, including original empty positions. Its cell
    // centres are relative to the original grid centre, never the moving COM.
    std::vector<CellView> cells;
    std::vector<RegionState> regions;
    std::vector<Component> components;
    std::vector<Fragment> fragments;
    std::vector<Parcel> pending_debris;
    std::vector<Rect> rectangles;
    std::uint16_t primary_component = kNoCell;
    MassProperties properties; // all matter still owned by the coherent parent
    Ledger ledger;
    WorkCounters work;
};
struct State {
    std::uint32_t version = 1;
    int width = 0, height = 0;
    double mass_scale = 0.00001;
    std::vector<CellSpec> authored;
    std::vector<CellState> cells;
    std::vector<Region> regions;
    std::vector<std::uint16_t> anchors;
    std::uint64_t revision = 1, next_fragment_id = 1, next_parcel_serial = 1;
};
struct Result {
    bool accepted = false;
    std::string reason;
    std::uint32_t changed_cells = 0;
    std::uint64_t revision = 0;
    std::vector<std::uint64_t> created_fragments;
};
struct Damage {
    std::uint16_t index = kNoCell;
    std::uint16_t amount = 0;
};
struct ComponentTransfer {
    std::uint16_t component_id = kNoCell;
    Custody destination = Custody::Debris; // Fragment or Debris only
};
struct LoadResult {
    Result mutation;
    std::uint16_t critical_cell = kNoCell;
    double load = 0, capacity = 0, utilization = 0;
    std::uint32_t path_cells = 0;
};

[[nodiscard]] inline bool load_bearing(Role role) noexcept {
    return role == Role::Spar || role == Role::Rib || role == Role::Core ||
        role == Role::Engine || role == Role::Payload || role == Role::Gear;
}

class Model final {
public:
    [[nodiscard]] bool configured() const noexcept { return configured_; }
    [[nodiscard]] const State& state() const noexcept { return state_; }
    [[nodiscard]] const Snapshot& snapshot() const noexcept { return snapshot_; }
    [[nodiscard]] Point local_point(std::uint16_t index) const noexcept;
    [[nodiscard]] double cell_mass(std::uint16_t index) const noexcept;
    Result configure(int width, int height, std::span<const CellSpec> cells,
        std::vector<Region> regions, std::vector<std::uint16_t> anchors,
        double mass_scale = 0.00001);
    Result restore(State candidate);
    Result damage(std::span<const Damage> edits, std::uint64_t expected_revision = 0);
    Result remove_rect(Rect rect, std::uint64_t expected_revision = 0);
    Result remove_disc(Point grid_point, double radius, std::uint64_t expected_revision = 0);
    // Exactly one existing component per transfer, with stale revision refusal.
    // Body/collider reservation precedes this native custody commit. Primary
    // transfer needs the explicit catastrophic flag; no body is created here.
    Result transfer_components(std::uint64_t expected_revision,
        std::span<const ComponentTransfer> transfers, bool include_primary = false);
    Result demote_fragment(std::uint64_t expected_revision, std::uint64_t fragment_id);
    Result acknowledge_debris(std::uint64_t expected_revision,
        std::span<const std::uint64_t> serials);
    // One bounded root-to-anchor structural path. Force units are lab inputs,
    // not FEA or a replacement material constitutive law.
    LoadResult apply_load(std::size_t region_index, double load, bool cause_damage = true);

private:
    State state_;
    Snapshot snapshot_;
    bool configured_ = false;
    [[nodiscard]] Result refuse(std::string reason) const;
    [[nodiscard]] Result accepted(std::uint32_t changed = 0) const;
    [[nodiscard]] static std::string validate(const State& state);
    [[nodiscard]] static Snapshot rebuild(const State& state, const WorkCounters& previous,
        std::uint32_t dirty_cells);
    Result commit(State candidate, std::uint32_t dirty_cells,
        std::vector<std::uint64_t> fragment_ids = {});
};

// Deterministic authoring fixtures: x spans the wings, negative y is the nose.
// The evaluator's negative-y lift is a planar comparative force witness.
enum class Fixture : std::uint8_t { Monoplane, Glider, TwinEngine, Heavy };
[[nodiscard]] State make_fixture(Fixture fixture);
[[nodiscard]] const char* fixture_name(Fixture fixture) noexcept;

namespace detail {

[[nodiscard]] inline bool finite(Point value) noexcept {
    return std::isfinite(value.x) && std::isfinite(value.y);
}
[[nodiscard]] inline Point point(const State& state, std::size_t index) noexcept {
    return {double(index % std::size_t(state.width)) + .5 - double(state.width) * .5,
        double(index / std::size_t(state.width)) + .5 - double(state.height) * .5};
}
[[nodiscard]] inline double mass(const State& state, std::size_t index) noexcept {
    return double(material_definition(static_cast<Material>(state.authored[index].material)).density) * state.mass_scale;
}
template<class Visitor> inline void neighbors(const State& state, std::uint16_t index, Visitor visitor) {
    const int x = index % state.width, y = index / state.width;
    if (x > 0) visitor(static_cast<std::uint16_t>(index - 1));
    if (x + 1 < state.width) visitor(static_cast<std::uint16_t>(index + 1));
    if (y > 0) visitor(static_cast<std::uint16_t>(index - state.width));
    if (y + 1 < state.height) visitor(static_cast<std::uint16_t>(index + state.width));
}
[[nodiscard]] inline MassProperties properties(const State& state, std::span<const std::uint16_t> indices) {
    MassProperties result;
    double origin_moment = 0;
    for (const auto index : indices) {
        const double weight = mass(state, index);
        const Point center = point(state, index);
        ++result.cells;
        result.mass += weight;
        result.center_of_mass.x += center.x * weight;
        result.center_of_mass.y += center.y * weight;
        // Unit-square cells contribute their own polar moment as well as
        // their parallel-axis offset. This is not a point-mass substitution.
        origin_moment += weight * (center.x * center.x + center.y * center.y + 1. / 6.);
    }
    if (result.mass > 0) {
        result.center_of_mass.x /= result.mass;
        result.center_of_mass.y /= result.mass;
        result.inertia = std::max(0., origin_moment - result.mass *
            (result.center_of_mass.x * result.center_of_mass.x + result.center_of_mass.y * result.center_of_mass.y));
    }
    return result;
}
[[nodiscard]] inline std::vector<Rect> rectangles(const State& state, Custody custody, std::uint64_t fragment = 0) {
    std::vector<Rect> result;
    std::vector<std::size_t> previous, current;
    previous.reserve(kMaximumSide); current.reserve(kMaximumSide);
    const auto occupied = [&](int x, int y) {
        const auto& value = state.cells[std::size_t(y) * state.width + x];
        return value.custody == custody && (custody != Custody::Fragment || value.fragment_id == fragment);
    };
    for (int y = 0; y < state.height; ++y) {
        current.clear();
        for (int x = 0; x < state.width;) {
            if (!occupied(x, y)) { ++x; continue; }
            const int start = x;
            while (x < state.width && occupied(x, y)) ++x;
            bool merged = false;
            for (const auto index : previous) {
                auto& rect = result[index];
                if (rect.x == start && rect.width == x - start) {
                    ++rect.height; current.push_back(index); merged = true; break;
                }
            }
            if (!merged) {
                current.push_back(result.size());
                result.push_back({start, y, x - start, 1});
            }
        }
        previous = current;
    }
    return result;
}
[[nodiscard]] inline std::uint64_t signature(const State& state) noexcept {
    std::uint64_t hash = 14695981039346656037ULL;
    const auto scalar = [&](std::uint64_t value) {
        for (unsigned shift = 0; shift < 64; shift += 8) {
            hash ^= (value >> shift) & 255U; hash *= 1099511628211ULL;
        }
    };
    scalar(state.version); scalar(static_cast<std::uint64_t>(state.width));
    scalar(static_cast<std::uint64_t>(state.height)); scalar(std::bit_cast<std::uint64_t>(state.mass_scale));
    scalar(state.revision); scalar(state.next_fragment_id); scalar(state.next_parcel_serial);
    scalar(state.authored.size());
    for (std::size_t i = 0; i < state.authored.size(); ++i) {
        const auto& authored = state.authored[i]; const auto& current = state.cells[i];
        scalar(authored.material); scalar(static_cast<std::uint64_t>(authored.role));
        scalar(authored.strength); scalar(authored.region_mask); scalar(authored.support);
        scalar(current.strength); scalar(static_cast<std::uint64_t>(current.custody));
        scalar(current.fragment_id); scalar(current.parcel_serial);
    }
    scalar(state.regions.size());
    for (const auto& region : state.regions) {
        scalar(region.id.size());
        for (const unsigned char ch : region.id) scalar(ch);
        scalar(static_cast<std::uint64_t>(region.kind)); scalar(static_cast<std::uint64_t>(region.side + 1));
        scalar(static_cast<std::uint64_t>(region.bounds.x)); scalar(static_cast<std::uint64_t>(region.bounds.y));
        scalar(static_cast<std::uint64_t>(region.bounds.width)); scalar(static_cast<std::uint64_t>(region.bounds.height));
        scalar(region.root); scalar(region.linkage);
    }
    scalar(state.anchors.size());
    for (const auto anchor : state.anchors) scalar(anchor);
    return hash;
}

} // namespace detail

inline Point Model::local_point(std::uint16_t index) const noexcept {
    return configured_ && index < state_.cells.size() ? detail::point(state_, index) : Point{};
}
inline double Model::cell_mass(std::uint16_t index) const noexcept {
    return configured_ && index < state_.cells.size() ? detail::mass(state_, index) : 0;
}
inline Result Model::refuse(std::string reason) const {
    return {false, std::move(reason), 0, configured_ ? state_.revision : 0, {}};
}
inline Result Model::accepted(std::uint32_t changed) const {
    return {true, {}, changed, state_.revision, {}};
}

inline std::string Model::validate(const State& state) {
    if (state.version != 1 || state.width < 1 || state.height < 1 ||
        state.width > kMaximumSide || state.height > kMaximumSide ||
        state.authored.size() != std::size_t(state.width) * state.height ||
        state.cells.size() != state.authored.size() || state.cells.size() > kMaximumCells)
        return "invalid_dimensions_or_version";
    if (!std::isfinite(state.mass_scale) || state.mass_scale < 1e-9 || state.mass_scale > .01)
        return "invalid_mass_scale";
    if (state.regions.size() > kMaximumRegions || state.anchors.size() > kMaximumAnchors)
        return "configuration_capacity";
    if (!state.revision || state.revision > kMaximumSerial || !state.next_fragment_id ||
        state.next_fragment_id > kMaximumSerial || !state.next_parcel_serial || state.next_parcel_serial > kMaximumSerial)
        return "invalid_serial";
    std::vector<std::uint64_t> parcels, fragments;
    const std::uint32_t allowed_mask = state.regions.size() == 16 ? 65535U : (1U << state.regions.size()) - 1U;
    std::uint32_t material_count = 0;
    for (std::size_t i = 0; i < state.authored.size(); ++i) {
        const auto& original = state.authored[i]; const auto& current = state.cells[i];
        if (!valid_material(original.material) ||
            static_cast<unsigned>(original.role) > static_cast<unsigned>(Role::Gear) ||
            static_cast<unsigned>(current.custody) > static_cast<unsigned>(Custody::Returned) ||
            (original.region_mask & ~allowed_mask)) return "invalid_cell_definition";
        if (!original.material) {
            if (original.role != Role::Empty || original.strength || original.region_mask || original.support != kNoCell ||
                current.custody != Custody::Empty || current.strength || current.fragment_id || current.parcel_serial)
                return "nonempty_state_at_empty_authored_cell";
            continue;
        }
        ++material_count;
        if (material_definition(static_cast<Material>(original.material)).state != MaterialState::Solid ||
            original.role == Role::Empty || !original.strength || current.custody == Custody::Empty ||
            current.strength > original.strength) return "invalid_structural_material_or_strength";
        if (original.support != kNoCell && (original.support >= state.authored.size() ||
            !state.authored[original.support].material ||
            (!load_bearing(state.authored[original.support].role) && state.authored[original.support].role != Role::Linkage)))
            return "invalid_support_binding";
        if (!load_bearing(original.role) && original.support == i) return "cyclic_support_binding";
        if (current.fragment_id >= state.next_fragment_id) return "invalid_fragment_identity";
        if (current.custody == Custody::Airframe || current.custody == Custody::Fragment) {
            if (!current.strength || current.parcel_serial ||
                (current.custody == Custody::Airframe && current.fragment_id) ||
                (current.custody == Custody::Fragment && !current.fragment_id)) return "invalid_coherent_custody";
            if (current.custody == Custody::Fragment) fragments.push_back(current.fragment_id);
        } else {
            if (current.strength || !current.parcel_serial || current.parcel_serial >= state.next_parcel_serial)
                return "invalid_debris_custody";
            parcels.push_back(current.parcel_serial);
        }
    }
    if (material_count && state.anchors.empty()) return "missing_authored_anchor";
    std::sort(parcels.begin(), parcels.end());
    if (std::adjacent_find(parcels.begin(), parcels.end()) != parcels.end()) return "duplicate_parcel_serial";
    std::sort(fragments.begin(), fragments.end());
    fragments.erase(std::unique(fragments.begin(), fragments.end()), fragments.end());
    if (fragments.size() > kMaximumFragments) return "fragment_capacity";
    std::vector<std::uint16_t> anchors = state.anchors;
    std::sort(anchors.begin(), anchors.end());
    if (std::adjacent_find(anchors.begin(), anchors.end()) != anchors.end()) return "duplicate_anchor";
    for (const auto index : anchors)
        if (index >= state.authored.size() || !state.authored[index].material ||
            !load_bearing(state.authored[index].role)) return "invalid_anchor";
    for (std::size_t i = 0; i < state.regions.size(); ++i) {
        const auto& region = state.regions[i]; const auto& bounds = region.bounds;
        if (region.id.empty() || region.id.size() > 64 || region.side < -1 || region.side > 1 ||
            static_cast<unsigned>(region.kind) > static_cast<unsigned>(RegionKind::Gear) ||
            bounds.x < 0 || bounds.y < 0 || bounds.width <= 0 || bounds.height <= 0 ||
            bounds.width > state.width || bounds.height > state.height ||
            bounds.x > state.width - bounds.width || bounds.y > state.height - bounds.height)
            return "invalid_region";
        for (std::size_t j = 0; j < i; ++j) if (state.regions[j].id == region.id) return "duplicate_region";
        for (const auto index : {region.root, region.linkage})
            if (index != kNoCell && (index >= state.authored.size() || !state.authored[index].material))
                return "invalid_region_attachment";
        if (region.kind == RegionKind::Control && region.linkage == kNoCell) return "control_without_linkage";
    }
    // Authoritative bindings may form short linkage chains, but never a cycle.
    // Memoization bounds total visits to a small multiple of the cell roster.
    std::vector<std::uint8_t> visited(state.authored.size(), 0);
    std::vector<std::uint16_t> path; path.reserve(state.authored.size());
    for (std::size_t seed = 0; seed < state.authored.size(); ++seed) {
        if (!state.authored[seed].material || visited[seed]) continue;
        path.clear(); auto cursor = static_cast<std::uint16_t>(seed);
        while (cursor != kNoCell && !load_bearing(state.authored[cursor].role)) {
            if (visited[cursor] == 1) return "cyclic_support_binding";
            if (visited[cursor] == 2) break;
            visited[cursor] = 1; path.push_back(cursor); cursor = state.authored[cursor].support;
        }
        for (const auto index : path) visited[index] = 2;
        if (cursor != kNoCell) visited[cursor] = 2;
    }
    return {};
}

inline Snapshot Model::rebuild(const State& state, const WorkCounters& previous, std::uint32_t dirty_cells) {
    const auto started = std::chrono::steady_clock::now();
    Snapshot result;
    result.width = state.width; result.height = state.height; result.revision = state.revision;
    result.signature = detail::signature(state);
    result.work.rebuilds = previous.rebuilds + 1;
    result.work.dirty_cells = dirty_cells;
    result.work.scanned_cells = static_cast<std::uint32_t>(state.cells.size());
    result.cells.resize(state.cells.size());
    std::vector<std::uint16_t> parent_cells; parent_cells.reserve(state.cells.size());
    std::vector<std::uint64_t> fragment_ids;
    for (std::size_t i = 0; i < state.cells.size(); ++i) {
        const auto& original = state.authored[i]; const auto& current = state.cells[i];
        auto& observed = result.cells[i];
        observed.index = static_cast<std::uint16_t>(i); observed.center = detail::point(state, i);
        observed.material = original.material; observed.role = original.role;
        observed.region_mask = original.region_mask; observed.initial_strength = original.strength;
        observed.strength = current.strength; observed.custody = current.custody;
        observed.fragment_id = current.fragment_id;
        observed.mass = original.material ? detail::mass(state, i) : 0;
        observed.present = current.custody == Custody::Airframe || current.custody == Custody::Fragment;
        if (!original.material) continue;
        ++result.ledger.initial_cells; result.ledger.initial_mass += observed.mass;
        switch (current.custody) {
        case Custody::Airframe:
            ++result.ledger.airframe_cells; result.ledger.airframe_mass += observed.mass;
            parent_cells.push_back(observed.index); break;
        case Custody::Fragment:
            ++result.ledger.fragment_cells; result.ledger.fragment_mass += observed.mass;
            fragment_ids.push_back(current.fragment_id); break;
        case Custody::Debris:
            ++result.ledger.debris_cells; result.ledger.debris_mass += observed.mass;
            result.pending_debris.push_back({current.parcel_serial, observed.index, observed.material,
                current.fragment_id, observed.center, observed.mass}); break;
        case Custody::Returned:
            ++result.ledger.returned_cells; result.ledger.returned_mass += observed.mass; break;
        case Custody::Empty: break; // validated impossible for authored matter
        }
    }
    result.properties = detail::properties(state, parent_cells);
    result.rectangles = detail::rectangles(state, Custody::Airframe);
    std::sort(fragment_ids.begin(), fragment_ids.end());
    fragment_ids.erase(std::unique(fragment_ids.begin(), fragment_ids.end()), fragment_ids.end());
    for (const auto id : fragment_ids) {
        Fragment fragment; fragment.id = id;
        for (std::size_t i = 0; i < state.cells.size(); ++i)
            if (state.cells[i].custody == Custody::Fragment && state.cells[i].fragment_id == id)
                fragment.cells.push_back(static_cast<std::uint16_t>(i));
        fragment.properties = detail::properties(state, fragment.cells);
        fragment.rectangles = detail::rectangles(state, Custody::Fragment, id);
        result.fragments.push_back(std::move(fragment));
    }
    std::sort(result.pending_debris.begin(), result.pending_debris.end(),
        [](const Parcel& a, const Parcel& b) { return a.serial < b.serial; });
    std::vector<std::uint8_t> seen(state.cells.size(), 0);
    std::vector<std::uint16_t> queue; queue.reserve(state.cells.size());
    for (const auto seed : parent_cells) {
        if (seen[seed]) continue;
        Component component; component.id = seed;
        seen[seed] = 1; queue.clear(); queue.push_back(seed);
        for (std::size_t head = 0; head < queue.size(); ++head) {
            const auto index = queue[head]; ++result.work.connectivity_visits;
            component.cells.push_back(index); result.cells[index].component = component.id;
            if (std::find(state.anchors.begin(), state.anchors.end(), index) != state.anchors.end())
                component.contains_anchor = true;
            detail::neighbors(state, index, [&](std::uint16_t next) {
                if (!seen[next] && state.cells[next].custody == Custody::Airframe) {
                    seen[next] = 1; queue.push_back(next);
                }
            });
        }
        component.properties = detail::properties(state, component.cells);
        result.components.push_back(std::move(component));
    }
    // The anchor component wins. If all anchors were cut away, keep the largest
    // coherent remainder, with a stable lowest-index tie. The loss is still
    // visible because no structural path can then reach an authored anchor.
    std::size_t chosen = 0;
    for (std::size_t i = 1; i < result.components.size(); ++i) {
        const auto& candidate = result.components[i]; const auto& selected = result.components[chosen];
        if ((candidate.contains_anchor && !selected.contains_anchor) ||
            (candidate.contains_anchor == selected.contains_anchor && candidate.cells.size() > selected.cells.size())) chosen = i;
    }
    if (!result.components.empty()) {
        auto& selected = result.components[chosen]; selected.primary = true;
        result.primary_component = selected.id;
        for (const auto index : selected.cells) result.cells[index].attached = true;
    }
    // Load-bearing connectivity excludes skin and control linkages. It cannot
    // cross a decorative skin bridge left after the main spar is severed.
    seen.assign(state.cells.size(), 0); queue.clear();
    for (const auto anchor : state.anchors)
        if (result.cells[anchor].attached && load_bearing(state.authored[anchor].role)) {
            seen[anchor] = 1; queue.push_back(anchor);
        }
    for (std::size_t head = 0; head < queue.size(); ++head) {
        const auto index = queue[head]; ++result.work.connectivity_visits;
        result.cells[index].supported = true;
        detail::neighbors(state, index, [&](std::uint16_t next) {
            if (!seen[next] && result.cells[next].attached && load_bearing(state.authored[next].role)) {
                seen[next] = 1; queue.push_back(next);
            }
        });
    }
    std::vector<std::uint8_t> support_known(state.cells.size(), 0);
    for (std::size_t i = 0; i < state.cells.size(); ++i)
        if (!result.cells[i].attached || load_bearing(state.authored[i].role)) support_known[i] = 1;
    for (std::size_t seed = 0; seed < state.cells.size(); ++seed) {
        if (support_known[seed]) continue;
        queue.clear(); auto cursor = static_cast<std::uint16_t>(seed);
        while (cursor != kNoCell && !support_known[cursor]) {
            queue.push_back(cursor); cursor = state.authored[cursor].support;
        }
        const bool supported = cursor != kNoCell && result.cells[cursor].supported;
        for (const auto index : queue) {
            result.cells[index].supported = supported; support_known[index] = 1;
            ++result.work.connectivity_visits;
        }
    }
    for (std::size_t region_index = 0; region_index < state.regions.size(); ++region_index) {
        RegionState observed; observed.definition = state.regions[region_index];
        double original_strength = 0, current_strength = 0;
        const auto mask = static_cast<std::uint16_t>(1U << region_index);
        for (const auto& cell : result.cells) {
            if (!(cell.region_mask & mask) || !cell.initial_strength) continue;
            ++observed.initial_cells; original_strength += cell.initial_strength;
            if (load_bearing(cell.role)) ++observed.initial_structural_cells;
            if (cell.custody != Custody::Airframe) continue;
            ++observed.current_cells; current_strength += cell.strength;
            if (cell.attached) ++observed.attached_cells;
            if (cell.supported) ++observed.supported_cells;
            if (load_bearing(cell.role)) ++observed.structural_cells;
            observed.center.x += cell.center.x; observed.center.y += cell.center.y;
        }
        if (observed.current_cells) {
            observed.center.x /= observed.current_cells; observed.center.y /= observed.current_cells;
        }
        if (original_strength > 0) observed.strength_fraction = current_strength / original_strength;
        observed.root_connected = observed.definition.root != kNoCell && result.cells[observed.definition.root].supported;
        observed.linkage_connected = observed.definition.linkage == kNoCell ?
            observed.definition.kind != RegionKind::Control : result.cells[observed.definition.linkage].supported;
        result.regions.push_back(std::move(observed));
    }
    const auto& ledger = result.ledger;
    result.ledger.cell_error = std::int64_t(ledger.initial_cells) - ledger.airframe_cells - ledger.fragment_cells - ledger.debris_cells - ledger.returned_cells;
    result.ledger.mass_error = ledger.initial_mass - ledger.airframe_mass - ledger.fragment_mass - ledger.debris_mass - ledger.returned_mass;
    result.work.rebuild_microseconds = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - started).count();
    return result;
}

inline Result Model::configure(int width, int height, std::span<const CellSpec> cells,
    std::vector<Region> regions, std::vector<std::uint16_t> anchors, double mass_scale) {
    if (width < 1 || height < 1 || width > kMaximumSide || height > kMaximumSide ||
        cells.size() > kMaximumCells || cells.size() != std::size_t(width) * height ||
        regions.size() > kMaximumRegions || anchors.size() > kMaximumAnchors) return refuse("configuration_capacity");
    State candidate;
    candidate.width = width; candidate.height = height; candidate.mass_scale = mass_scale;
    candidate.authored.assign(cells.begin(), cells.end()); candidate.cells.resize(cells.size());
    candidate.regions = std::move(regions); candidate.anchors = std::move(anchors);
    for (std::size_t i = 0; i < cells.size(); ++i)
        if (cells[i].material) candidate.cells[i] = {cells[i].strength, Custody::Airframe, 0, 0};
    return restore(std::move(candidate));
}

inline Result Model::restore(State candidate) {
    const auto invalid = validate(candidate);
    if (!invalid.empty()) return refuse(invalid);
    Snapshot staged = rebuild(candidate, snapshot_.work, static_cast<std::uint32_t>(candidate.cells.size()));
    std::size_t rectangles = staged.rectangles.size();
    for (const auto& fragment : staged.fragments) rectangles += fragment.rectangles.size();
    if (rectangles > kMaximumRectangles) return refuse("collider_rectangle_budget");
    if (staged.ledger.cell_error || std::abs(staged.ledger.mass_error) > 1e-9 * std::max(1., staged.ledger.initial_mass))
        return refuse("material_accounting_mismatch");
    state_ = std::move(candidate); snapshot_ = std::move(staged); configured_ = true;
    return accepted();
}

inline Result Model::commit(State candidate, std::uint32_t dirty_cells, std::vector<std::uint64_t> fragment_ids) {
    if (state_.revision >= kMaximumSerial) return refuse("revision_exhausted");
    candidate.revision = state_.revision + 1;
    const auto invalid = validate(candidate);
    if (!invalid.empty()) return refuse(invalid);
    Snapshot staged = rebuild(candidate, snapshot_.work, dirty_cells);
    std::size_t rectangles = staged.rectangles.size();
    for (const auto& fragment : staged.fragments) rectangles += fragment.rectangles.size();
    if (rectangles > kMaximumRectangles) return refuse("collider_rectangle_budget");
    if (staged.ledger.cell_error || std::abs(staged.ledger.mass_error) > 1e-9 * std::max(1., staged.ledger.initial_mass))
        return refuse("material_accounting_mismatch");
    state_ = std::move(candidate); snapshot_ = std::move(staged);
    Result result = accepted(dirty_cells); result.created_fragments = std::move(fragment_ids); return result;
}

inline Result Model::damage(std::span<const Damage> edits, std::uint64_t expected_revision) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision && expected_revision != state_.revision) return refuse("stale_revision");
    if (edits.size() > kMaximumCells) return refuse("damage_capacity");
    std::vector<std::uint16_t> indices; indices.reserve(edits.size());
    for (const auto& edit : edits) {
        if (edit.index >= state_.cells.size() || !state_.authored[edit.index].material) return refuse("invalid_damage_cell");
        indices.push_back(edit.index);
    }
    std::sort(indices.begin(), indices.end());
    if (std::adjacent_find(indices.begin(), indices.end()) != indices.end()) return refuse("duplicate_damage_cell");
    State candidate = state_; std::uint32_t changed = 0;
    // Stable cell order makes parcel identities independent of caller ordering.
    std::vector<Damage> ordered(edits.begin(), edits.end());
    std::sort(ordered.begin(), ordered.end(), [](const Damage& a, const Damage& b) { return a.index < b.index; });
    for (const auto& edit : ordered) {
        auto& current = candidate.cells[edit.index];
        if (!edit.amount || (current.custody != Custody::Airframe && current.custody != Custody::Fragment)) continue;
        ++changed;
        if (edit.amount < current.strength) { current.strength -= edit.amount; continue; }
        if (candidate.next_parcel_serial >= kMaximumSerial) return refuse("parcel_serial_exhausted");
        current.strength = 0; current.custody = Custody::Debris;
        current.parcel_serial = candidate.next_parcel_serial++;
    }
    return changed ? commit(std::move(candidate), changed) : accepted();
}

inline Result Model::remove_rect(Rect rect, std::uint64_t expected_revision) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision && expected_revision != state_.revision) return refuse("stale_revision");
    if (rect.width <= 0 || rect.height <= 0 || rect.width > 256 || rect.height > 256 ||
        rect.x < -256 || rect.x > 256 || rect.y < -256 || rect.y > 256) return refuse("invalid_damage_rect");
    const int left = std::max(0, rect.x), top = std::max(0, rect.y);
    const int right = std::min(state_.width, rect.x + rect.width), bottom = std::min(state_.height, rect.y + rect.height);
    std::vector<Damage> edits;
    for (int y = top; y < bottom; ++y) for (int x = left; x < right; ++x) {
        const auto index = static_cast<std::uint16_t>(y * state_.width + x);
        if (state_.cells[index].custody == Custody::Airframe) edits.push_back({index, state_.cells[index].strength});
    }
    return damage(edits, expected_revision);
}

inline Result Model::remove_disc(Point grid_point, double radius, std::uint64_t expected_revision) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision && expected_revision != state_.revision) return refuse("stale_revision");
    if (!detail::finite(grid_point) || std::abs(grid_point.x) > 256 || std::abs(grid_point.y) > 256 ||
        !std::isfinite(radius) || radius < 0 || radius > 128) return refuse("invalid_damage_disc");
    const int left = std::max(0, int(std::floor(grid_point.x - radius)));
    const int top = std::max(0, int(std::floor(grid_point.y - radius)));
    const int right = std::min(state_.width, int(std::ceil(grid_point.x + radius)));
    const int bottom = std::min(state_.height, int(std::ceil(grid_point.y + radius)));
    std::vector<Damage> edits;
    for (int y = top; y < bottom; ++y) for (int x = left; x < right; ++x) {
        const auto index = static_cast<std::uint16_t>(y * state_.width + x);
        const double dx = double(x) + .5 - grid_point.x, dy = double(y) + .5 - grid_point.y;
        if (state_.cells[index].custody == Custody::Airframe && dx * dx + dy * dy <= radius * radius)
            edits.push_back({index, state_.cells[index].strength});
    }
    return damage(edits, expected_revision);
}

inline Result Model::transfer_components(std::uint64_t expected_revision,
    std::span<const ComponentTransfer> transfers, bool include_primary) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision != state_.revision) return refuse("stale_revision");
    if (transfers.size() > kMaximumCells) return refuse("component_transfer_capacity");
    std::vector<ComponentTransfer> ordered(transfers.begin(), transfers.end());
    std::sort(ordered.begin(), ordered.end(), [](const auto& a, const auto& b) { return a.component_id < b.component_id; });
    for (std::size_t i = 1; i < ordered.size(); ++i)
        if (ordered[i].component_id == ordered[i - 1].component_id) return refuse("duplicate_component_transfer");
    State candidate = state_; std::uint32_t changed = 0;
    std::size_t fragment_count = snapshot_.fragments.size(); std::vector<std::uint64_t> created;
    for (const auto& transfer : ordered) {
        if (transfer.destination != Custody::Fragment && transfer.destination != Custody::Debris) return refuse("invalid_transfer_destination");
        const auto found = std::find_if(snapshot_.components.begin(), snapshot_.components.end(),
            [&](const Component& component) { return component.id == transfer.component_id; });
        if (found == snapshot_.components.end()) return refuse("unknown_component");
        if (found->primary && !include_primary) return refuse("primary_component_requires_explicit_breakup");
        std::uint64_t fragment_id = 0;
        if (transfer.destination == Custody::Fragment) {
            if (++fragment_count > kMaximumFragments) return refuse("fragment_capacity");
            if (candidate.next_fragment_id >= kMaximumSerial) return refuse("fragment_serial_exhausted");
            fragment_id = candidate.next_fragment_id++; created.push_back(fragment_id);
        }
        for (const auto index : found->cells) {
            auto& current = candidate.cells[index]; current.custody = transfer.destination;
            current.fragment_id = fragment_id; ++changed;
            if (transfer.destination == Custody::Debris) {
                if (candidate.next_parcel_serial >= kMaximumSerial) return refuse("parcel_serial_exhausted");
                current.strength = 0; current.parcel_serial = candidate.next_parcel_serial++;
            }
        }
    }
    return changed ? commit(std::move(candidate), changed, std::move(created)) : accepted();
}

inline Result Model::demote_fragment(std::uint64_t expected_revision, std::uint64_t fragment_id) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision != state_.revision) return refuse("stale_revision");
    const auto found = std::find_if(snapshot_.fragments.begin(), snapshot_.fragments.end(),
        [&](const Fragment& fragment) { return fragment.id == fragment_id; });
    if (found == snapshot_.fragments.end()) return refuse("unknown_fragment");
    State candidate = state_;
    for (const auto index : found->cells) {
        if (candidate.next_parcel_serial >= kMaximumSerial) return refuse("parcel_serial_exhausted");
        auto& current = candidate.cells[index]; current.custody = Custody::Debris; current.strength = 0;
        current.parcel_serial = candidate.next_parcel_serial++;
    }
    return commit(std::move(candidate), static_cast<std::uint32_t>(found->cells.size()));
}

inline Result Model::acknowledge_debris(std::uint64_t expected_revision, std::span<const std::uint64_t> serials) {
    if (!configured_) return refuse("unconfigured_airframe");
    if (expected_revision != state_.revision) return refuse("stale_revision");
    if (serials.size() > kMaximumCells) return refuse("acknowledgement_capacity");
    std::vector<std::uint64_t> ordered(serials.begin(), serials.end()); std::sort(ordered.begin(), ordered.end());
    if (std::adjacent_find(ordered.begin(), ordered.end()) != ordered.end()) return refuse("duplicate_acknowledgement");
    std::vector<std::uint16_t> indices; indices.reserve(ordered.size());
    for (const auto& parcel : snapshot_.pending_debris)
        if (std::binary_search(ordered.begin(), ordered.end(), parcel.serial)) indices.push_back(parcel.index);
    if (indices.size() != ordered.size()) return refuse("unknown_or_stale_parcel");
    if (indices.empty()) return accepted();
    if (state_.revision >= kMaximumSerial) return refuse("revision_exhausted");
    // Acknowledgement changes custody of already absent material. All checks
    // and allocations finish first; colliders/support/mass remain cached.
    for (const auto index : indices) {
        state_.cells[index].custody = Custody::Returned;
        snapshot_.cells[index].custody = Custody::Returned;
        --snapshot_.ledger.debris_cells; ++snapshot_.ledger.returned_cells;
        snapshot_.ledger.debris_mass -= snapshot_.cells[index].mass;
        snapshot_.ledger.returned_mass += snapshot_.cells[index].mass;
    }
    std::erase_if(snapshot_.pending_debris, [&](const Parcel& parcel) {
        return std::binary_search(ordered.begin(), ordered.end(), parcel.serial);
    });
    snapshot_.ledger.mass_error = snapshot_.ledger.initial_mass - snapshot_.ledger.airframe_mass -
        snapshot_.ledger.fragment_mass - snapshot_.ledger.debris_mass - snapshot_.ledger.returned_mass;
    ++state_.revision; snapshot_.revision = state_.revision; snapshot_.signature = detail::signature(state_);
    return accepted(static_cast<std::uint32_t>(indices.size()));
}

inline LoadResult Model::apply_load(std::size_t region_index, double load, bool cause_damage) {
    LoadResult result;
    if (!configured_) { result.mutation = refuse("unconfigured_airframe"); return result; }
    if (region_index >= state_.regions.size() || !std::isfinite(load) || load < 0 || load > 1e9) {
        result.mutation = refuse("invalid_structural_load"); return result;
    }
    result.load = load;
    const auto& region = state_.regions[region_index];
    if (region.root == kNoCell || !snapshot_.cells[region.root].supported || !load_bearing(state_.authored[region.root].role)) {
        result.mutation = refuse("load_path_disconnected"); return result;
    }
    std::vector<std::uint16_t> parents(state_.cells.size(), kNoCell), queue;
    queue.reserve(state_.cells.size());
    for (const auto anchor : state_.anchors) if (snapshot_.cells[anchor].supported) {
        parents[anchor] = anchor; queue.push_back(anchor);
    }
    for (std::size_t head = 0; head < queue.size(); ++head) {
        const auto index = queue[head];
        detail::neighbors(state_, index, [&](std::uint16_t next) {
            if (parents[next] == kNoCell && snapshot_.cells[next].supported && load_bearing(state_.authored[next].role)) {
                parents[next] = index; queue.push_back(next);
            }
        });
    }
    const Point root_point = local_point(region.root), center = snapshot_.regions[region_index].center;
    const double lever = 1. + .15 * std::hypot(center.x - root_point.x, center.y - root_point.y);
    auto cursor = region.root; result.capacity = std::numeric_limits<double>::max();
    while (cursor != kNoCell) {
        ++result.path_cells;
        const double capacity = double(state_.cells[cursor].strength) / lever;
        if (capacity < result.capacity) { result.capacity = capacity; result.critical_cell = cursor; }
        if (parents[cursor] == cursor) break;
        cursor = parents[cursor];
    }
    if (cursor == kNoCell || result.critical_cell == kNoCell || result.capacity <= 0) {
        result.mutation = refuse("load_path_disconnected"); result.capacity = 0; return result;
    }
    result.utilization = load / result.capacity; result.mutation = accepted();
    if (cause_damage && result.utilization > 1.) {
        const auto strength = state_.cells[result.critical_cell].strength;
        const auto amount = static_cast<std::uint16_t>(std::clamp(std::ceil((result.utilization - 1.) * strength), 1., double(strength)));
        const Damage edit{result.critical_cell, amount}; result.mutation = damage(std::span<const Damage>(&edit, 1), state_.revision);
    }
    return result;
}

inline const char* fixture_name(Fixture fixture) noexcept {
    switch (fixture) {
    case Fixture::Monoplane: return "monoplane";
    case Fixture::Glider: return "glider";
    case Fixture::TwinEngine: return "twin_engine";
    case Fixture::Heavy: return "heavy";
    }
    return "invalid";
}

inline State make_fixture(Fixture fixture) {
    State state;
    if (static_cast<unsigned>(fixture) > static_cast<unsigned>(Fixture::Heavy)) return state;
    const bool heavy = fixture == Fixture::Heavy, glider = fixture == Fixture::Glider;
    const bool twin = fixture == Fixture::TwinEngine || heavy;
    state.width = glider || heavy ? 64 : (twin ? 56 : 48);
    state.height = heavy ? 56 : (twin ? 48 : 40);
    state.mass_scale = .00001;
    state.authored.resize(std::size_t(state.width) * state.height);
    const int middle = state.width / 2, half = heavy ? 3 : 2;
    const int fuselage_left = middle - half, fuselage_right = middle + half - 1;
    const int wing_y = state.height / 2 - 4, margin = glider ? 2 : (heavy ? 3 : 4);
    const int wing_left_end = fuselage_left - 1, wing_right_start = fuselage_right + 1;
    const int tail_y = state.height - 10, tail_half = glider || heavy ? 10 : (twin ? 9 : 8);
    const auto index = [&](int x, int y) { return static_cast<std::uint16_t>(y * state.width + x); };
    const auto strength = [&](Role role) -> std::uint16_t {
        switch (role) {
        case Role::Skin: return heavy ? 50 : (glider ? 16 : 30);
        case Role::Spar: return heavy ? 650 : (glider ? 260 : (twin ? 400 : 320));
        case Role::Rib: return heavy ? 240 : (glider ? 90 : (twin ? 160 : 120));
        case Role::Linkage: return heavy ? 10 : (glider ? 6 : 8);
        case Role::Core: return heavy ? 1400 : 800;
        case Role::Engine: return heavy ? 350 : 260;
        case Role::Payload: return 250;
        case Role::Gear: return heavy ? 280 : 180;
        case Role::Empty: return 0;
        }
        return 0;
    };
    const auto material = [&](Role role) {
        if (role == Role::Skin) return glider ? Material::Wood : (heavy ? Material::SteelPlate : Material::AluminiumPanel);
        if (role == Role::Payload) return Material::LeadSheet;
        if (role == Role::Linkage) return Material::CableBundle;
        if (role == Role::Gear) return Material::WroughtIron;
        if (glider && (role == Role::Spar || role == Role::Rib)) return Material::CarbonFibre;
        return Material::Metal;
    };
    const auto put = [&](int x, int y, Role role) {
        state.authored[index(x, y)] = {static_cast<std::uint8_t>(material(role)), role, strength(role), 0, kNoCell};
    };
    const auto fill = [&](Rect rect, Role role) {
        for (int y = rect.y; y < rect.y + rect.height; ++y)
            for (int x = rect.x; x < rect.x + rect.width; ++x) put(x, y, role);
    };
    const Rect fuselage{fuselage_left, 4, half * 2, state.height - 8};
    const Rect left_wing{margin, wing_y - 3, wing_left_end - margin + 1, 7};
    const Rect right_wing{wing_right_start, wing_y - 3, state.width - margin - wing_right_start, 7};
    const Rect tail{middle - tail_half, tail_y - 1, tail_half * 2, 4};
    fill(fuselage, Role::Skin); fill(left_wing, Role::Skin); fill(right_wing, Role::Skin); fill(tail, Role::Skin);
    fill({middle - 1, 5, 2, state.height - 10}, Role::Core);
    for (int x = margin; x < state.width - margin; ++x)
        for (int y = wing_y; y <= wing_y + 1; ++y)
            if (x != middle - 1 && x != middle) put(x, y, Role::Spar);
    for (int offset = 0; offset < left_wing.width; offset += 4) {
        const int left = margin + offset, right = state.width - 1 - left;
        for (int y = wing_y - 3; y <= wing_y + 3; ++y)
            if (y != wing_y && y != wing_y + 1) { put(left, y, Role::Rib); put(right, y, Role::Rib); }
    }
    for (int x = middle - tail_half; x < middle + tail_half; ++x)
        if (x != middle - 1 && x != middle) put(x, tail_y, Role::Spar);
    for (int x : {middle - tail_half, middle + tail_half - 1})
        for (int y = tail_y - 1; y <= tail_y + 2; ++y) if (y != tail_y) put(x, y, Role::Rib);
    const int left_link_x = margin + left_wing.width / 2;
    const int right_link_x = state.width - 1 - left_link_x;
    put(left_link_x, wing_y + 2, Role::Linkage); put(right_link_x, wing_y + 2, Role::Linkage);
    put(middle - 2, tail_y + 1, Role::Linkage); put(middle + 1, tail_y + 1, Role::Linkage);
    put(middle - 1, state.height - 7, Role::Linkage); put(middle, state.height - 7, Role::Linkage);
    fill({middle - 1, state.height - 6, 2, 2}, Role::Skin);
    const Rect left_gear{fuselage_left - 2, wing_y + 5, 2, 2};
    const Rect right_gear{fuselage_right + 1, wing_y + 5, 2, 2};
    fill(left_gear, Role::Gear); fill(right_gear, Role::Gear);
    for (int x = left_gear.x; x < right_gear.x + right_gear.width; ++x)
        if (x < fuselage_left || x > fuselage_right) put(x, wing_y + 5, Role::Gear);
    // Small native attachment roots connect the fixture's gear and racks.
    for (int x = fuselage_left; x <= fuselage_right; ++x)
        if (x != middle - 1 && x != middle) put(x, wing_y + 5, Role::Rib);
    const Rect left_payload{fuselage_left - 5, wing_y + 7, 3, 4};
    const Rect right_payload{fuselage_right + 3, wing_y + 7, 3, 4};
    fill(left_payload, Role::Payload); fill(right_payload, Role::Payload);
    for (int x = left_payload.x + left_payload.width; x < right_payload.x; ++x)
        if (x != middle - 1 && x != middle) put(x, wing_y + 8, Role::Rib);
    Rect left_engine, right_engine;
    if (twin) {
        left_engine = {margin + left_wing.width / 2 - 2, wing_y - 6, 4, 4};
        right_engine = {state.width - left_engine.x - left_engine.width, left_engine.y, 4, 4};
        fill(left_engine, Role::Engine); fill(right_engine, Role::Engine);
        for (int y = wing_y - 2; y <= wing_y + 1; ++y) {
            put(left_engine.x + 1, y, Role::Rib); put(right_engine.x + 2, y, Role::Rib);
        }
    } else if (!glider) {
        left_engine = {middle - 1, 4, 2, 3}; fill(left_engine, Role::Engine);
    } else {
        fill({middle - 1, 4, 2, 3}, Role::Core);
    }
    const auto region = [&](std::string id, RegionKind kind, int side, Rect bounds, std::uint16_t root, std::uint16_t linkage = kNoCell) {
        state.regions.push_back({std::move(id), kind, side, bounds, root, linkage});
    };
    region("fuselage", RegionKind::Structure, 0, fuselage, index(middle - 1, wing_y));
    region("left_wing", RegionKind::Wing, -1, left_wing, index(wing_left_end, wing_y));
    region("right_wing", RegionKind::Wing, 1, right_wing, index(wing_right_start, wing_y));
    region("tail", RegionKind::Tail, 0, tail, index(middle - 2, tail_y));
    region("left_aileron", RegionKind::Control, -1, {left_wing.x, wing_y + 3, left_wing.width - 2, 1},
        index(wing_left_end, wing_y), index(left_link_x, wing_y + 2));
    region("right_aileron", RegionKind::Control, 1, {right_wing.x + 2, wing_y + 3, right_wing.width - 2, 1},
        index(wing_right_start, wing_y), index(right_link_x, wing_y + 2));
    region("elevator", RegionKind::Control, 0, {tail.x, tail_y + 2, tail.width, 1},
        index(middle - 2, tail_y), index(middle - 2, tail_y + 1));
    region("rudder", RegionKind::Control, 0, {middle - 1, state.height - 6, 2, 2},
        index(middle - 1, state.height - 8), index(middle, state.height - 7));
    if (!glider) region("left_engine", RegionKind::Engine, twin ? -1 : 0, left_engine,
        twin ? index(left_engine.x + 1, wing_y - 2) : index(middle - 1, 7));
    if (twin) region("right_engine", RegionKind::Engine, 1, right_engine, index(right_engine.x + 2, wing_y - 2));
    region("left_payload", RegionKind::Payload, -1, left_payload, index(left_payload.x + left_payload.width, wing_y + 8));
    region("right_payload", RegionKind::Payload, 1, right_payload, index(right_payload.x - 1, wing_y + 8));
    region("left_gear", RegionKind::Gear, -1, left_gear, index(fuselage_left - 1, wing_y + 5));
    region("right_gear", RegionKind::Gear, 1, right_gear, index(fuselage_right + 1, wing_y + 5));
    state.anchors = {index(middle - 1, wing_y), index(middle, wing_y), index(middle - 1, wing_y + 1), index(middle, wing_y + 1)};
    // Authored bindings are deterministic nearest-skeleton associations. They
    // are fixed after creation and survive damage; reassigning them after a
    // sever would falsely let damaged skin find a new load path across the cut.
    std::vector<std::uint16_t> skeleton;
    for (std::size_t i = 0; i < state.authored.size(); ++i)
        if (state.authored[i].material && load_bearing(state.authored[i].role)) skeleton.push_back(static_cast<std::uint16_t>(i));
    for (std::size_t i = 0; i < state.authored.size(); ++i) {
        auto& cell = state.authored[i]; if (!cell.material) continue;
        if (load_bearing(cell.role)) cell.support = static_cast<std::uint16_t>(i);
        else {
            int distance = std::numeric_limits<int>::max();
            for (const auto candidate : skeleton) {
                const int candidate_distance = std::abs(int(i % state.width) - candidate % state.width) +
                    std::abs(int(i / state.width) - candidate / state.width);
                if (candidate_distance < distance) { distance = candidate_distance; cell.support = candidate; }
            }
        }
        const int x = int(i % state.width), y = int(i / state.width);
        for (std::size_t j = 0; j < state.regions.size(); ++j) {
            const auto& bounds = state.regions[j].bounds;
            if (x >= bounds.x && x < bounds.x + bounds.width && y >= bounds.y && y < bounds.y + bounds.height)
                cell.region_mask |= static_cast<std::uint16_t>(1U << j);
        }
    }
    state.cells.resize(state.authored.size());
    for (std::size_t i = 0; i < state.authored.size(); ++i)
        if (state.authored[i].material) state.cells[i] = {state.authored[i].strength, Custody::Airframe, 0, 0};
    return state;
}

} // namespace cybersand::airframe_lab
