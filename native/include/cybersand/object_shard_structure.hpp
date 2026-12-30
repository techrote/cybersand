#pragma once

#include "cybersand/object_shard.hpp"
#include <algorithm>
#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace cybersand::object_shard {

// Detached authored values. Coordinates and material witnesses, never a
// solver handle, label or live body ID, identify a structural connection.
struct StructuralValues {
    float strength{1}, bending{1}, transfer{1}, impact_threshold{9}, impact_transfer{1};
    float mass{1}, com_x{}, com_y{}, inertia{1};
    bool fixed{}, impact_authored{};
};
struct StructuralRule {
    std::optional<float> strength, bending, transfer, impact_threshold, impact_transfer;
    std::optional<float> mass, com_x, com_y, inertia;
    std::optional<bool> fixed;
    void apply(StructuralValues& v) const noexcept {
        if (strength) v.strength = *strength;
        if (bending) v.bending = *bending;
        if (transfer) v.transfer = *transfer;
        if (impact_threshold) { v.impact_threshold = *impact_threshold; v.impact_authored = true; }
        if (impact_transfer) { v.impact_transfer = *impact_transfer; v.impact_authored = true; }
        if (fixed) v.fixed = *fixed;
        if (mass) v.mass = *mass;
        if (com_x) v.com_x = *com_x;
        if (com_y) v.com_y = *com_y;
        if (inertia) v.inertia = *inertia;
    }
};
struct StructuralRegion {
    Bounds box{};
    StructuralRule rule{};
    [[nodiscard]] bool contains(std::int64_t x, std::int64_t y) const noexcept {
        return x >= box.x && x < box.x + box.width && y >= box.y && y < box.y + box.height;
    }
};
struct StructuralJoin {
    std::string id;
    std::int64_t ax{}, ay{}, bx{}, by{};
    Material ma{}, mb{};
    StructuralRule rule{};
    StructuralValues values{};
    bool active{}, missing{}, retired{};
    float load{}, limit{}, stress{};
};
enum class StructuralCause { None, Support, Overload, Impact };
struct StructuralEvent {
    StructuralCause cause{};
    std::int64_t x{}, y{};
    std::uint64_t tick{};
    std::size_t join{SIZE_MAX};
    float speed{}, load{};
};
struct StructuralPlan {
    static constexpr std::size_t kMaxRegions = 512, kMaxJoins = 256;
    bool authored{};
    StructuralRule defaults;
    std::vector<std::pair<Material, StructuralRule>> materials;
    std::vector<StructuralRegion> regions, fronts;
    std::vector<StructuralJoin> joins;
    Bounds bounds{};
    // High bit = root. Low bits name an isolated region. Bake at Apply
    // so discovery needs no string or region lookup on a visit.
    static constexpr std::uint16_t kRoot = 0x8000, kIsland = 0x7fff;
    std::vector<std::uint16_t> marks;
    bool isolated{};
    [[nodiscard]] bool empty() const noexcept { return !authored; }
    [[nodiscard]] bool inside(std::int64_t x, std::int64_t y) const noexcept {
        return x >= bounds.x && x < bounds.x + bounds.width && y >= bounds.y && y < bounds.y + bounds.height;
    }
    [[nodiscard]] std::uint32_t index(std::int64_t x, std::int64_t y) const noexcept {
        return static_cast<std::uint32_t>((y - bounds.y) * bounds.width + x - bounds.x);
    }
    [[nodiscard]] StructuralValues resolve(std::int64_t x, std::int64_t y, Material material) const noexcept {
        StructuralValues v;
        defaults.apply(v);
        for (const auto& [m, rule] : materials) if (m == material) rule.apply(v);
        for (const auto& r : regions) if (r.contains(x,y)) r.rule.apply(v);
        return v;
    }
    [[nodiscard]] StructuralValues body(std::int64_t x, std::int64_t y, Material material) const noexcept {
        auto v = resolve(x,y,material);
        for (const auto& j : joins) if (j.bx == x && j.by == y && j.mb == material && !j.missing) j.rule.apply(v);
        return v;
    }
    [[nodiscard]] StructuralValues foreground(std::int64_t x, std::int64_t y, Material material) const noexcept {
        auto v = resolve(x,y,material);
        for (const auto& f : fronts) if (x == f.box.x && y == f.box.y) f.rule.apply(v);
        return v;
    }
    [[nodiscard]] bool root(std::uint32_t at) const noexcept {
        return !marks.empty() && (marks[at] & kRoot) != 0;
    }
    [[nodiscard]] bool connected(std::uint32_t a, std::uint32_t b) const noexcept {
        return !isolated || ((marks[a] ^ marks[b]) & kIsland) == 0;
    }
    [[nodiscard]] bool tied(std::int64_t x, std::int64_t y) const noexcept {
        return std::any_of(joins.begin(), joins.end(), [&](const auto& j) {
            return j.active && j.bx == x && j.by == y;
        });
    }
    // A fixed marking roots only existing structural cells. Missing
    // endpoints do not reactivate on regrowth. Repairs need a new ID.
    template<class Read> void compile(Bounds b, Read read) {
        bounds = b;
        if (empty()) return;
        marks.assign(b.area(),0);
        for (std::size_t i = 0; i < regions.size(); ++i) {
            const auto& [box, rule] = regions[i];
            const bool isolate = rule.transfer && *rule.transfer == 0.F;
            isolated |= isolate;
            for (auto y = box.y; y < box.y + box.height; ++y)
                for (auto x = box.x; x < box.x + box.width; ++x) {
                    auto& bits = marks[index(x,y)];
                    if (rule.transfer) bits = static_cast<std::uint16_t>((bits & kRoot) | (isolate ? i + 1U : 0U));
                    if (rule.fixed) bits = static_cast<std::uint16_t>((bits & kIsland) | (*rule.fixed ? kRoot : 0U));
                }
        }
        for (auto& j : joins) {
            j.values = resolve(j.bx,j.by,j.mb);
            j.rule.apply(j.values);
            j.missing = !inside(j.ax,j.ay) || !inside(j.bx,j.by) ||
                !resolve(j.ax,j.ay,j.ma).fixed || !structural_material_supported(j.ma) || !structural_material_supported(j.mb) ||
                read(j.ax,j.ay) != j.ma || read(j.bx,j.by) != j.mb;
            j.retired |= j.missing;
            j.active = !j.retired && j.values.transfer > 0.F;
            if (j.active) marks[index(j.bx,j.by)] |= kRoot;
        }
    }
};
} // namespace cybersand::object_shard
