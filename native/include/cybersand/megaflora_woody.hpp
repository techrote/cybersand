#pragma once

#include "cybersand/megaflora.hpp"
#include <algorithm>

namespace cybersand::megaflora {

// Pure radius-one morphology. World owns admission, payment, parent links,
// support loss and resource transfer. No plan owns an organism or allocates.
namespace woody_detail {

[[nodiscard]] inline unsigned band(int coordinate, unsigned period) noexcept {
    const auto remainder = coordinate % static_cast<int>(period);
    return static_cast<unsigned>(remainder < 0 ? remainder + static_cast<int>(period)
                                               : remainder);
}

inline void append(Plan& plan, int dx, int dy, Role kind, unsigned stage,
                   unsigned weight = 1U) noexcept {
    if (plan.count >= plan.buds.size() || (dx == 0 && dy == 0) ||
        dx < -1 || dx > 1 || dy < -1 || dy > 1) return;
    for (unsigned i = 0; i < plan.count; ++i)
        if (plan.buds[i].dx == dx && plan.buds[i].dy == dy) return;
    auto& bud = plan.buds[plan.count++];
    bud.dx = static_cast<std::int8_t>(dx);
    bud.dy = static_cast<std::int8_t>(dy);
    bud.role = kind;
    bud.phase = static_cast<std::uint8_t>(stage & 3U);
    bud.weight = static_cast<std::uint8_t>(kind == Role::Foliage && stage >= 3U ? 0U : weight);
}

[[nodiscard]] inline int outward(const Context& c) noexcept {
    const int incoming = -kDx[parent(c.state)];
    return incoming != 0 ? incoming : ((hash(c.x, c.y, 921U) & 1U) != 0U ? -1 : 1);
}

// Three bounded stages produce a substantial local leaf cluster. Mature
// terminal leaves never open a fresh generation merely because they are fed.
inline void canopy(Plan& result, const Context& c, bool narrow, bool sparse) noexcept {
    const unsigned stage = phase(c.state);
    if (stage >= 3U) return;
    const int side = outward(c);
    if (sparse && stage >= 1U && (hash(c.x, c.y, 922U) & 3U) != 0U) return;
    const unsigned next = stage + 1U;
    append(result, 0, -1, Role::Foliage, next, 2U);
    if (!narrow) {
        // Cardinal fans overlap into five-to-seven pixel leaf masses. Every
        // generation is paid and terminal daughters receive zero packets.
        append(result, side, 0, Role::Foliage, next);
        append(result, -side, 0, Role::Foliage, next);
        if (!sparse) append(result, 0, 1, Role::Foliage, next);
    } else if (stage == 0U) {
        append(result, side, -1, Role::Foliage, next);
        append(result, -side, -1, Role::Foliage, next);
    }
}

inline void roots(Plan& result, const Context& c, bool buttress) noexcept {
    const unsigned stage = phase(c.state);
    if (stage >= 3U) return;
    int side = outward(c);
    const bool left_wet = wet(c.at(-1, 0).material) || wet(c.at(-1, 1).material);
    const bool right_wet = wet(c.at(1, 0).material) || wet(c.at(1, 1).material);
    if (left_wet != right_wet) side = left_wet ? -1 : 1;
    // Water is only a cue. Soil entry is separately admitted and paid by World.
    // Stage boundaries bound penetration and prevent one root eating a whole
    // deep terrain column just because every soil cell carries nutrients.
    const bool spreading = buttress || band(c.y, 4U) == 0U;
    const unsigned next = stage + static_cast<unsigned>(band(c.y, buttress ? 16U : 24U) == 0U);
    append(result, spreading ? side : 0, 1, Role::Root, next, 0U);
    if (band(c.y, buttress ? 9U : 17U) == 0U && next < 3U)
        append(result, -side, 1, Role::Root, next + 1U, 0U);
    if (spreading && c.at(spreading ? side : 0, 1).material != Material::Empty &&
        soil_credit(c.at(spreading ? side : 0, 1).material) == 0U)
        append(result, 0, 1, Role::Root, next, 0U);
}

} // namespace woody_detail

[[nodiscard]] inline Plan woody_plan(const Context& c) noexcept {
    using namespace woody_detail;
    Plan result{};
    const auto id = static_cast<unsigned>(c.species);
    if (id < static_cast<unsigned>(Material::BroadOak) ||
        id > static_cast<unsigned>(Material::LatticeTree)) return result;

    const bool oak = c.species == Material::BroadOak;
    const bool spire = c.species == Material::SpireTree;
    const bool conifer = c.species == Material::BlueConifer;
    const bool dry = c.species == Material::DrywoodTree;
    const bool mangrove = c.species == Material::MangroveTree;
    const bool lattice = c.species == Material::LatticeTree;
    const auto kind = role(c.state);
    const unsigned stage = phase(c.state);
    const int side = outward(c);

    if (kind == Role::Dead || kind == Role::Dormant) return result;
    if (kind == Role::Anchor) {
        append(result, 0, -1, Role::Stem, 0U, 16U);
        append(result, 0, 1, Role::Root, 0U, 0U);
        if (mangrove) {
            append(result, -1, -1, Role::Stem, 1U, 5U);
            append(result, 1, -1, Role::Stem, 1U, 5U);
        } else {
            append(result, -1, 1, Role::Root, 1U, 0U);
            append(result, 1, 1, Role::Root, 1U, 0U);
        }
        return result;
    }
    if (kind == Role::Root) {
        roots(result, c, mangrove);
        return result;
    }
    if (kind == Role::Foliage) {
        canopy(result, c, conifer || spire || lattice, dry);
        return result;
    }
    if (kind == Role::Twig) {
        if (stage >= 3U) {
            if (!dry || (hash(c.x, c.y, 923U) & 3U) == 0U)
                append(result, 0, -1, Role::Foliage, dry ? 2U : 0U, 3U);
            return result;
        }
        const int dx = spire && stage != 1U ? 0 : side;
        append(result, dx, -1, Role::Twig, stage + 1U, 4U);
        if (!dry || stage == 1U)
            append(result, -side, -1, Role::Foliage, conifer ? 2U : (oak || mangrove) ? 0U : 1U, 2U);
        if (oak || mangrove)
            append(result, side, 0, Role::Foliage, 0U, 2U);
        return result;
    }

    if (kind == Role::Stem) {
        // A fixed number of coordinate-banded stages gives different clear
        // bole lengths without storing a tree origin or scanning its height.
        const unsigned period = spire ? 128U : conifer ? 40U : lattice ? 48U
                                  : oak ? 24U : mangrove ? 16U : 12U;
        const bool boundary = band(c.y, period) == 0U;
        const unsigned next = stage + static_cast<unsigned>(boundary);
        if (next >= 4U) {
            append(result, 0, -1, Role::Twig, 0U, 5U);
            if (!conifer) {
                append(result, -1, -1, Role::Branch, 0U, 4U);
                append(result, 1, -1, Role::Branch, 0U, 4U);
            }
            return result;
        }
        int lean = 0;
        if (dry) {
            const auto turn = band(c.y / 6, 4U);
            lean = turn == 1U ? 1 : turn == 3U ? -1 : 0;
        } else if (mangrove && stage == 1U) {
            lean = side;
        }
        append(result, lean, -1, Role::Stem, next, conifer ? 40U : 16U);

        const unsigned branch_period = spire ? 43U : conifer ? 8U : lattice ? 16U
                                         : oak ? 7U : mangrove ? 13U : 11U;
        if (band(c.y, branch_period) == 0U && (!oak || stage >= 2U)) {
            const bool needle_crown = conifer && stage >= 3U;
            const auto branch_kind = needle_crown ? Role::Twig : Role::Branch;
            const unsigned branch_stage = needle_crown ? 0U : conifer ? stage : oak && stage >= 3U ? 1U : 0U;
            if (!spire || ((static_cast<unsigned>(c.y) / branch_period) & 1U) == 0U)
                append(result, -1, -1, branch_kind, branch_stage, conifer ? 3U : 4U);
            if (!spire || ((static_cast<unsigned>(c.y) / branch_period) & 1U) != 0U)
                append(result, 1, -1, branch_kind, branch_stage, conifer ? 3U : 4U);
        } else if (!dry && !lattice && !(conifer && stage >= 3U)) {
            // Weight-zero terminal wood thickens the bole without trapping
            // supply. It still costs one unit and has an exact support parent.
            append(result, -1, 0, Role::Branch, 3U, 0U);
            append(result, 1, 0, Role::Branch, 3U, 0U);
        }
        if (mangrove && stage <= 1U && band(c.y, 9U) == 0U)
            append(result, side, 1, Role::Root, 1U, 0U);
        return result;
    }

    if (kind != Role::Branch || stage == 3U) return result;
    int dx = side, dy = -1;
    if (spire) {
        const auto& origin = c.at(kDx[parent(c.state)],kDy[parent(c.state)]);
        // Alternating diagonal/vertical steps need one adjacent predecessor's
        // compact bearing after a vertical step; hashing a new side there
        // repeatedly bends boughs back into the trunk.
        int bearing=-kDx[parent(c.state)];
        if (bearing==0 && origin.material==c.species && role(origin.state)==Role::Branch)
            bearing=-kDx[parent(origin.state)];
        if (bearing==0) bearing=side;
        dx = band(c.y, 2U) == 0U ? bearing : 0;
        if (origin.material == c.species && role(origin.state) == Role::Stem) dx = bearing;
    } else if (conifer) {
        dy = band(c.x, 4U) == 0U ? 1 : 0;
    } else if (oak) {
        dy = stage == 1U ? 0 : band(c.x, 2U) == 0U ? (stage == 0U ? -1 : 1) : 0;
    } else if (mangrove) {
        dy = band(c.x, 3U) == 0U ? -1 : 0;
    } else if (dry) {
        dx = band(c.y, 4U) == 0U ? 0 : side;
    } else if (lattice) {
        // Reverse once at a phase boundary, then inherit that bearing. The
        // alternating diagonals make open diamonds and stop at occupied joins.
        const auto& previous = c.at(kDx[parent(c.state)], kDy[parent(c.state)]);
        if (previous.material == c.species && role(previous.state) == Role::Branch && phase(previous.state) != stage)
            dx = -side;
    }
    const unsigned segment = spire ? (stage == 0U ? 40U : 20U) : conifer ? (stage == 0U ? 16U : 8U)
                              : dry ? 13U : lattice ? 8U : oak ? (stage == 0U ? 32U : stage == 1U ? 24U : 16U) : stage == 0U ? 18U : 9U;
    const bool turn = band((spire || lattice || dry) ? c.y : c.x, segment) == 0U;
    const unsigned next = stage + static_cast<unsigned>(turn);
    if (next >= 3U) {
        append(result, dx, dy, Role::Twig, 0U, 5U);
        if (!dry) append(result, 0, -1, Role::Foliage, lattice ? 2U : 1U, 2U);
    } else {
        append(result, dx, dy, Role::Branch, next, 9U);
        const unsigned twig_period = conifer ? 2U : lattice ? 7U : dry ? 9U : oak ? 3U : 4U;
        if ((band(c.x, twig_period) + band(c.y, twig_period)) % twig_period == 0U)
            append(result, 0, -1, Role::Twig, conifer ? 2U : 0U, 2U);
        if ((oak || mangrove) && stage == 1U && band(c.x, 7U) == 0U)
            append(result, side, -1, Role::Twig, 0U, 3U);
    }
    return result;
}

[[nodiscard]] inline std::array<std::uint8_t,4> woody_color(
    Material material, std::uint8_t energy, std::uint8_t state, int x, int y) noexcept {
    std::array<int,3> wood{105,69,44}, leaf{78,158,62};
    switch (material) {
        case Material::SpireTree: wood={97,74,58}; leaf={145,180,82}; break;
        case Material::BlueConifer: wood={88,79,65}; leaf={48,125,113}; break;
        case Material::DrywoodTree: wood={139,111,73}; leaf={184,156,62}; break;
        case Material::MangroveTree: wood={110,77,44}; leaf={50,161,96}; break;
        case Material::LatticeTree: wood={70,100,145}; leaf={119,217,193}; break;
        default: break;
    }
    const auto tissue=role(state);
    auto rgb=tissue==Role::Foliage?leaf:wood;
    const int texture=static_cast<int>(hash(x,y,924U)%13U)-6;
    for (auto& channel:rgb) {
        if (tissue==Role::Root) channel=channel*3/4;
        if (tissue==Role::Twig) channel+=8;
        if (tissue==Role::Dead || tissue==Role::Dormant) channel=channel*2/3;
        if (tissue==Role::Foliage && energy>0U) channel+=8;
        channel=std::clamp(channel+texture,0,255);
    }
    return {static_cast<std::uint8_t>(rgb[0]),static_cast<std::uint8_t>(rgb[1]),
            static_cast<std::uint8_t>(rgb[2]),255U};
}

} // namespace cybersand::megaflora
