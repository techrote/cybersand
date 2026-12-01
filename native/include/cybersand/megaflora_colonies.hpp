#pragma once

#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <cstdint>

namespace cybersand::megaflora {
namespace colony_detail {

inline void add(Plan& p, int dx, int dy, Role child_role, unsigned child_phase,
                unsigned weight = 1U) noexcept {
    if (p.count == p.buds.size() || (dx == 0 && dy == 0)) return;
    for (unsigned n = 0; n < p.count; ++n)
        if (p.buds[n].dx == dx && p.buds[n].dy == dy) return;
    p.buds[p.count++] = Bud{static_cast<std::int8_t>(dx), static_cast<std::int8_t>(dy),
        child_role, static_cast<std::uint8_t>(child_phase & 3U),
        static_cast<std::uint8_t>(weight), Material::Empty};
}

[[nodiscard]] inline bool soil(Material m) noexcept {
    return soil_credit(m) != 0U || m == Material::Sand || m == Material::Wood ||
           m == Material::OakTimber || m == Material::MossyCobblestone;
}

[[nodiscard]] inline bool attachment(Material m) noexcept {
    const auto id = static_cast<unsigned>(m);
    if (id >= 167U && id <= 172U) return true; // Woody megaflora can be a trellis.
    if (id >= kMaterialDefinitions.size()) return false;
    return (id <= 131U || m == Material::CuredResin || m == Material::ScarTissue) &&
        kMaterialDefinitions[id].state == MaterialState::Solid;
}

// Candidate contact is established entirely from the source's 3x3 read plane.
// In particular, diagonal climbs never read target+(0,1) outside that plane.
[[nodiscard]] inline bool touches_surface(const Context& c, int dx, int dy) noexcept {
    for (int sy = -1; sy <= 1; ++sy) for (int sx = -1; sx <= 1; ++sx) {
        if (sx == dx && sy == dy) continue;
        if ((sx > dx ? sx - dx : dx - sx) + (sy > dy ? sy - dy : dy - sy) != 1)
            continue;
        if (attachment(c.at(sx, sy).material) || soil(c.at(sx, sy).material)) return true;
    }
    return false;
}

[[nodiscard]] inline bool exposed(const Context& c, int dx, int dy) noexcept {
    const auto m = c.at(dx, dy).material;
    return m == Material::Empty ||
        (m == c.species && role(c.at(dx,dy).state) != Role::Root);
}

[[nodiscard]] inline int heading(const Context& c, unsigned salt = 0U) noexcept {
    const int outward = -kDx[parent(c.state)];
    return outward != 0 ? outward : ((hash(c.x, 0, salt) & 1U) != 0U ? 1 : -1);
}

[[nodiscard]] inline bool moist(const Context& c) noexcept {
    for (const auto& n : c.cells) if (wet(n.material)) return true;
    return false;
}

// A horizontal rhizome runs inside the topsoil. Replacing one Packed Earth
// cell pays a finite 64-unit soil credit in the shared admission kernel. Aerial
// daughter buds receive the root's finite surplus, while parentward transfer
// can feed the original shoot. Deep holdfasts end after three phases.
inline void rhizome(Plan& p, const Context& c, Role shoot, unsigned spacing,
                    unsigned shoot_weight, bool wet_root = false) noexcept {
    const auto ph = phase(c.state);
    const int outward_x = -kDx[parent(c.state)];
    const int outward_y = -kDy[parent(c.state)];
    const bool topsoil = exposed(c, 0, -1);
    const bool shoot_site = static_cast<unsigned>(c.x) % spacing ==
        hash(c.x / static_cast<int>(spacing), 0, 903U) % spacing;
    if ((!wet_root || moist(c)) && topsoil && shoot_site)
        add(p, 0, -1, shoot, hash(c.x, 0, 904U) & 1U, shoot_weight);
    // A root entering downward from the seed establishes the lateral crown.
    // Once a deep root has advanced, it cannot start an unbounded soil raster.
    if (outward_x != 0 || topsoil || (outward_y > 0 && ph == 0U)) {
        if (outward_x != 0) add(p, outward_x, 0, Role::Root, 0U, 2U);
        else {
            add(p, -1, 0, Role::Root, 0U, 2U);
            add(p, 1, 0, Role::Root, 0U, 2U);
        }
        if (ph == 0U && (hash(c.x, c.y, 905U) & 7U) == 0U)
            add(p, 0, 1, Role::Root, 1U, 1U);
    } else if (outward_y > 0 && ph < 3U) {
        add(p, 0, 1, Role::Root, ph + 1U, 1U);
    }
}

inline Plan grass(const Context& c) noexcept {
    Plan p;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 910U);
    if (r == Role::Anchor) {
        add(p, 0, 1, Role::Root, 0U, 2U);
        add(p, 0, -1, Role::Stem, hash(c.x, 0, 911U) & 1U, 10U);
        add(p, h, -1, Role::Stem, 2U, 3U);
    } else if (r == Role::Root) {
        rhizome(p, c, Role::Stem, 5U, 8U);
    } else if (r == Role::Stem || r == Role::Branch || r == Role::Twig) {
        // Three short stages make complete blades. Sparse staggered leaves
        // remove the identical picket-fence silhouette of straight stalks.
        const bool advance = (hash(c.x, c.y, 912U) & 1U) != 0U;
        Role next = r;
        unsigned next_phase = ph + static_cast<unsigned>(advance);
        if (next_phase > 3U) {
            next = r == Role::Stem ? Role::Branch :
                   r == Role::Branch ? Role::Twig : Role::Foliage;
            next_phase = 0U;
        }
        const int bend = r == Role::Twig || (ph == 3U && advance) ? h : 0;
        add(p, bend, -1, next, next_phase, 12U);
        if ((hash(c.x, c.y, 913U) & 3U) == 0U)
            add(p, -h, -1, Role::Foliage, 0U, 0U);
    }
    return p;
}

inline Plan reed(const Context& c) noexcept {
    Plan p;
    p.aquatic = true;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 920U);
    if (r == Role::Anchor) {
        if (!moist(c)) return p;
        add(p, 0, 1, Role::Root, 0U, 2U);
        add(p, 0, -1, Role::Stem, 0U, 18U);
    } else if (r == Role::Root) {
        rhizome(p, c, Role::Stem, 7U, 14U, true);
    } else if (r == Role::Stem || r == Role::Branch) {
        // Four phases advance only every eight rows: substantial, straight
        // culms with widely spaced pennants and a short amber seed head.
        const bool advance = (static_cast<unsigned>(c.y) & 7U) == 0U;
        const auto next_phase = ph + static_cast<unsigned>(advance);
        const auto next_role = next_phase > 3U
            ? (r == Role::Stem ? Role::Branch : Role::Twig) : r;
        add(p, 0, -1, next_role, next_phase & 3U, 20U);
        if ((static_cast<unsigned>(c.y) + hash(c.x, 0, 921U)) % 11U == 0U)
            add(p, h, -1, Role::Foliage, 0U, 2U);
    } else if (r == Role::Twig) {
        if (ph < 3U) add(p, 0, -1, Role::Twig, ph + 1U, 6U);
        add(p, -1, 0, Role::Foliage, 3U, 0U);
        add(p, 1, 0, Role::Foliage, 3U, 0U);
    } else if (r == Role::Foliage && ph < 2U) {
        add(p, h, -1, Role::Foliage, ph + 1U, 1U);
    }
    return p;
}

inline Plan shrub(const Context& c) noexcept {
    Plan p;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 930U);
    if (r == Role::Anchor) {
        add(p, 0, 1, Role::Root, 0U, 2U);
        add(p, -1, -1, Role::Stem, 0U, 7U);
        add(p, 0, -1, Role::Stem, 1U, 10U);
        add(p, 1, -1, Role::Stem, 0U, 7U);
    } else if (r == Role::Root) {
        rhizome(p, c, Role::Stem, 13U, 7U);
    } else if (r == Role::Stem) {
        const bool advance = (static_cast<unsigned>(c.y) & 3U) == 0U;
        const auto next_phase = ph + static_cast<unsigned>(advance);
        add(p, next_phase > 3U ? h : 0, -1,
            next_phase > 3U ? Role::Branch : Role::Stem, next_phase & 3U, 9U);
        if (ph == 2U && advance) add(p, h, -1, Role::Branch, 0U, 5U);
    } else if (r == Role::Branch) {
        const int dy = ph < 2U ? -1 : 0;
        add(p, h, dy, ph == 3U ? Role::Twig : Role::Branch, (ph + 1U) & 3U, 8U);
        if (ph == 1U) add(p, -h, -1, Role::Twig, 0U, 4U);
        add(p, 0, -1, Role::Foliage, 0U, 3U);
    } else if (r == Role::Twig) {
        if (ph < 2U) add(p, h, -1, Role::Twig, ph + 1U, 5U);
        add(p, 0, -1, Role::Foliage, 0U, 3U);
        add(p, -h, 0, Role::Foliage, 1U, 2U);
        if (ph == 2U) add(p, h, 0, Role::Foliage, 0U, 3U);
    } else if (r == Role::Foliage && ph < 2U) {
        add(p, h, 0, Role::Foliage, ph + 1U, 2U);
        add(p, 0, -1, Role::Foliage, ph + 1U, 2U);
        if (ph == 0U) add(p, -h, -1, Role::Foliage, 2U, 1U);
    }
    return p;
}

inline Plan vine(const Context& c) noexcept {
    Plan p;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 940U);
    if (r == Role::Root) {
        rhizome(p, c, Role::Stem, 11U, 6U);
        return p;
    }
    if (r == Role::Foliage) {
        if (ph == 0U) {
            add(p, h, 0, Role::Foliage, 1U, 0U);
            add(p, 0, -1, Role::Foliage, 1U, 0U);
        }
        return p;
    }
    if (r == Role::Twig) {
        // Hanging tails spend their finite allocation and stop after four
        // four-row phases; they are still parent-dependent living material.
        const bool advance = (static_cast<unsigned>(c.y) & 3U) == 0U;
        if (ph < 3U) add(p, ph == 2U && advance ? h : 0, 1, Role::Twig,
                        ph + static_cast<unsigned>(advance), 8U);
        if ((static_cast<unsigned>(c.y) & 3U) == 1U)
            add(p, h, 0, Role::Foliage, 0U, 2U);
        return p;
    }
    const std::array<std::array<int, 2>, 4> candidates{{
        {{0, -1}}, {{h, -1}}, {{h, 0}}, {{-h, -1}}
    }};
    for (const auto& d : candidates) {
        // Preserve the existing port when it is our dependent child. Merely
        // removing an unrelated support cannot reroute nutrients into a sibling.
        const auto& n = c.at(d[0], d[1]);
        const bool our_child = n.material == c.species &&
            parent(n.state) == direction(-d[0], -d[1]);
        if (our_child) {
            // An exposed bridge can later touch another wall. Keep its actual
            // child role/phase; changing this port to Stem would strand the
            // existing Branch or incorrectly donate into a returning Root.
            add(p, d[0], d[1], role(n.state), phase(n.state), 12U);
            break;
        }
        if (touches_surface(c, d[0], d[1])) {
            add(p, d[0], d[1], Role::Stem, (ph + 1U) & 3U, 12U);
            break;
        }
    }
    if (r == Role::Anchor) add(p, 0, 1, Role::Root, 0U, 2U);
    if (p.count == (r == Role::Anchor ? 1U : 0U)) {
        // An unattached tip bridges a short gap, then forms a hanging tail.
        // Its own vegetation is never treated as fresh external attachment.
        if (r != Role::Branch || ph < 3U)
            add(p, h, 0, Role::Branch, r == Role::Branch ? ph + 1U : 0U, 10U);
        else add(p, 0, 1, Role::Twig, 0U, 10U);
    }
    if (ph == 1U || ph == 3U) add(p, -h, 0, Role::Foliage, 0U, 2U);
    return p;
}

inline Plan moss(const Context& c) noexcept {
    Plan p;
    const auto r = role(c.state);
    if (r == Role::Foliage || r == Role::Twig || r == Role::Dead || r == Role::Dormant)
        return p;
    if (r == Role::Anchor) {
        add(p, 0, 1, Role::Root, 0U, 2U);
        add(p, 0, -1, Role::Foliage, 0U, 2U);
    } else if (r == Role::Root && !exposed(c, 0, -1)) {
        rhizome(p, c, Role::Foliage, 1U, 3U);
        return p;
    } else if (r == Role::Root && soil(c.at(0, 1).material)) {
        add(p, 0, -1, Role::Foliage, 0U, 3U);
    }
    const int outward = -kDx[parent(c.state)];
    const std::array<std::array<int, 2>, 4> candidates{{
        {{outward == 0 ? 1 : outward, 0}}, {{outward == 0 ? -1 : -outward, 0}},
        {{0, -1}}, {{0, 1}}
    }};
    for (const auto& d : candidates) {
        if (r != Role::Anchor && d[0] == kDx[parent(c.state)] && d[1] == kDy[parent(c.state)])
            continue;
        if (touches_surface(c, d[0], d[1]))
            add(p, d[0], d[1], Role::Root, 0U, 3U);
    }
    return p;
}

inline Plan kelp(const Context& c) noexcept {
    Plan p;
    p.aquatic = true;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 950U);
    if (r == Role::Anchor) {
        add(p, 0, 1, Role::Root, 0U, 1U);
        add(p, 0, -1, Role::Stem, 0U, 20U);
    } else if (r == Role::Root) {
        rhizome(p, c, Role::Stem, 17U, 16U, true);
    } else if (r == Role::Stem) {
        // An exact child retains its born phase after nearby Water moves.
        // For new growth, phase counts consecutive dry continuation steps.
        // A wet contact resets the allowance; it never wraps in dry air.
        bool leader = false;
        for (unsigned direction_index = 0; direction_index < 8U; ++direction_index) {
            const int dx = kDx[direction_index], dy = kDy[direction_index];
            const auto& child = c.at(dx,dy);
            if (child.material == c.species && role(child.state) == Role::Stem &&
                parent(child.state) == direction(-dx,-dy)) {
                add(p,dx,dy,Role::Stem,phase(child.state),18U);
                leader = true;
                break;
            }
        }
        if (!leader && (moist(c) || ph < 2U)) {
            const int bend = (static_cast<unsigned>(c.y) & 15U) == 0U ? h : 0;
            const std::array<int,3> candidates = bend == 0
                ? std::array<int,3>{0,h,-h} : std::array<int,3>{h,0,-h};
            for (const int dx : candidates) {
                const auto target = c.at(dx,-1).material;
                if (target != Material::Empty && target != Material::Water) continue;
                add(p,dx,-1,Role::Stem,moist(c) ? 0U : ph+1U,18U);
                break;
            }
        }
        if ((static_cast<unsigned>(c.y) + hash(c.x, 0, 951U)) % 9U == 0U) {
            add(p, -1, 0, Role::Branch, 0U, 5U);
            add(p, 1, 0, Role::Branch, 0U, 5U);
        }
    } else if (r == Role::Branch) {
        const bool advance = (static_cast<unsigned>(c.x) & 1U) == 0U;
        if (ph < 3U) add(p, h, (ph & 1U) == 0U ? -1 : 0,
                         Role::Branch, ph + static_cast<unsigned>(advance), 7U);
        else add(p, h, -1, Role::Twig, 0U, 5U);
        add(p, 0, 1, Role::Foliage, 1U, 0U);
        if (ph == 1U || ph == 2U) add(p, -h, 1, Role::Foliage, 1U, 0U);
    } else if (r == Role::Twig && ph < 2U) {
        add(p, h, -1, Role::Twig, ph + 1U, 4U);
        add(p, 0, 1, Role::Foliage, 2U, 0U);
    }
    if (r != Role::Root && !moist(c)) {
        // Fronds require a wet front. Stipes may bridge at most two dry
        // continuation steps to navigate a porous bank, then stop. A wet
        // seed cannot become a hundreds-of-pixels airborne tree. Exact
        // existing child ports still carry finite resource after Water moves.
        Plan existing;
        existing.aquatic = true;
        for (unsigned i = 0; i < p.count; ++i) {
            const auto& bud = p.buds[i];
            const auto& child = c.at(bud.dx,bud.dy);
            const bool owned = child.material == c.species && role(child.state) == bud.role &&
                phase(child.state) == bud.phase &&
                parent(child.state) == direction(-bud.dx,-bud.dy);
            const bool short_bridge = r == Role::Stem && bud.role == Role::Stem &&
                ph < 2U && bud.phase == ph+1U;
            if (owned || short_bridge)
                add(existing,bud.dx,bud.dy,bud.role,bud.phase,bud.weight);
        }
        return existing;
    }
    return p;
}

inline Plan floating(const Context& c) noexcept {
    Plan p;
    p.aquatic = true;
    const auto r = role(c.state);
    const auto ph = phase(c.state);
    const int h = heading(c, 960U);
    if (r == Role::Anchor || r == Role::Branch) {
        // Surface daughter runners must have a real local liquid support.
        // With no water below, a mat cannot invent an airborne bridge.
        if (wet(c.at(-1, 1).material)) add(p, -1, 0, Role::Branch, 0U, 7U);
        if (wet(c.at(1, 1).material)) add(p, 1, 0, Role::Branch, 0U, 7U);
        add(p, 0, -1, Role::Foliage, 0U, 3U);
        if ((static_cast<unsigned>(c.x) & 3U) == 0U)
            add(p, 0, 1, Role::Root, 1U, 1U);
    } else if (r == Role::Root) {
        if (ph < 3U && moist(c)) add(p, 0, 1, Role::Root, ph + 1U, 1U);
    } else if (r == Role::Foliage && ph < 2U) {
        add(p, h, ph == 0U ? -1 : 0, Role::Foliage, ph + 1U, 2U);
        if (ph == 0U) add(p, -h, -1, Role::Foliage, 2U, 1U);
    }
    return p;
}

} // namespace colony_detail

[[nodiscard]] inline Plan colony_plan(const Context& c) noexcept {
    if (role(c.state) == Role::Dead || role(c.state) == Role::Dormant) return {};
    switch (c.species) {
        case Material::MeadowGrass: return colony_detail::grass(c);
        case Material::MarshReed: return colony_detail::reed(c);
        case Material::BrambleShrub: return colony_detail::shrub(c);
        case Material::ClimbingVine: return colony_detail::vine(c);
        case Material::CarpetMoss: return colony_detail::moss(c);
        case Material::GiantKelp: return colony_detail::kelp(c);
        case Material::FloatingFern: return colony_detail::floating(c);
        default: return {};
    }
}

// A diagnostic projection of actual native state, also used by the evaluator.
// It adds no display-only foliage and never substitutes a painted mature shape.
[[nodiscard]] inline std::array<std::uint8_t, 4> colony_color(
    Material species, std::uint8_t energy, std::uint8_t state, int x, int y) noexcept {
    const auto r = role(state);
    if (r == Role::Dead) return {101U, 76U, 45U, 255U};
    if (r == Role::Root) return species == Material::CarpetMoss
        ? std::array<std::uint8_t,4>{75U,102U,42U,255U}
        : std::array<std::uint8_t,4>{91U,66U,36U,255U};
    std::array<int, 3> rgb{100, 160, 50};
    switch (species) {
        case Material::MeadowGrass: rgb = {108, 170, 42}; break;
        case Material::MarshReed:
            rgb = r == Role::Twig || (r == Role::Foliage && phase(state) == 3U)
                ? std::array<int,3>{172, 116, 49} : std::array<int,3>{122, 158, 62}; break;
        case Material::BrambleShrub:
            rgb = r == Role::Foliage ? std::array<int,3>{69, 137, 58}
                                    : std::array<int,3>{116, 80, 47};
            if (r == Role::Foliage && (hash(x,y,970U)&31U)==0U) rgb = {176, 69, 115};
            break;
        case Material::ClimbingVine: rgb = {71, 143, 75}; break;
        case Material::CarpetMoss: rgb = {118, 157, 65}; break;
        case Material::GiantKelp: rgb = {47, 132, 101}; break;
        case Material::FloatingFern: rgb = {108, 177, 101}; break;
        default: break;
    }
    const int shade = static_cast<int>(hash(x,y,971U)&15U)-7;
    const int tip = energy > 0U && r != Role::Anchor ? 12 : 0;
    const int leaf = r == Role::Foliage ? 12 : 0;
    return {static_cast<std::uint8_t>(std::clamp(rgb[0]+shade+tip,0,255)),
            static_cast<std::uint8_t>(std::clamp(rgb[1]+shade+tip+leaf,0,255)),
            static_cast<std::uint8_t>(std::clamp(rgb[2]+shade,0,255)),255U};
}

} // namespace cybersand::megaflora
