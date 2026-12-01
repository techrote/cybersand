#pragma once

#include "cybersand/megaflora.hpp"

namespace cybersand::megaflora {

// Local morphogenesis only. Resource accounting, support, masks, hazards and
// wakeup belong to the shared World kernel. A plan never contains a lookup or
// write outside the source Moore neighbourhood and never mints growth energy.
// Coordinate cadence deliberately makes the alien forms architectural; phase
// and the exact parent link travel with every growing tip.
[[nodiscard]] inline Plan fungal_plan(const Context& c) noexcept {
    Plan p;
    p.aquatic = c.species == Material::FanCoral;
    const auto r = role(c.state);
    const auto f = phase(c.state);
    const auto add = [&](int dx, int dy, Role child, unsigned child_phase,
                         unsigned weight, Material species = Material::Empty) {
        if (p.count >= p.buds.size()) return;
        p.buds[p.count++] = {static_cast<std::int8_t>(dx),
                            static_cast<std::int8_t>(dy), child,
                            static_cast<std::uint8_t>(child_phase & 3U),
                            static_cast<std::uint8_t>(weight), species};
    };
    const auto mod = [](int value, int period) {
        const int remainder = value % period;
        return remainder < 0 ? remainder + period : remainder;
    };
    const int px = kDx[parent(c.state)];
    const int heading = px == 0 ? ((hash(c.x, c.y, 180U) & 1U) ? 1 : -1) : -px;
    if (r == Role::Dead || r == Role::Dormant || r == Role::Foliage) return p;

    switch (c.species) {
    case Material::MycoNetwork: {
        if (r == Role::Anchor) {
            // Enter the finite fertile stratum before spreading sideways.
            add(-1, 1, Role::Root, 0, 4);
            add(1, 1, Role::Root, 0, 4);
            add(0, 1, Role::Root, 1, 2);
            add(0, -1, Role::Stem, 0, 6, Material::TowerFungus);
            return p;
        }
        if (r != Role::Root) return p;
        if (f == 1U) {
            // Short feeder fingers terminate at an eight-cell stratum. They
            // return actual harvested substrate credit through their parent.
            if (mod(c.y, 8) != 0) add(0, 1, Role::Root, 1, 4);
            return p;
        }
        const auto substrate = [](Material m) {
            return soil_credit(m) != 0U || m == Material::Wood ||
                   m == Material::OakTimber || m == Material::MycoNetwork ||
                   m == Material::Mycelium;
        };
        // Feeders and fruits are admitted before the next empty runner.
        // Otherwise its one-time root bootstrap could spend the final credit
        // before this junction has opened a paid soil inlet.
        if (mod(c.x, 12) == 0) add(0, 1, Role::Root, 1, 2);
        const auto& above = c.at(0, -1);
        const bool fruit_port = above.material == Material::Empty ||
            (above.material == Material::TowerFungus && parent(above.state) == 4U);
        if (mod(c.x, 24) == 0 && fruit_port)
            add(0, -1, Role::Stem, (hash(c.x, c.y, 181U) >> 3U) & 1U,
                6, Material::TowerFungus);
        // The runner follows a fertile boundary, rather than tracing a
        // free-floating horizontal line through a cavern.
        if (substrate(c.at(heading, 0).material) ||
            substrate(c.at(heading, 1).material)) {
            add(heading, 0, Role::Root, 0, 4);
        } else if (substrate(c.at(heading, -1).material)) {
            add(heading, -1, Role::Root, 0, 4);
        }
        return p;
    }
    case Material::TowerFungus:
        if (r == Role::Anchor) {
            add(0, 1, Role::Root, 1, 2, Material::MycoNetwork);
            add(0, -1, Role::Stem, f, 20);
        } else if (r == Role::Stem) {
            // A complete stalk is several pixels thick. The two inert side
            // cells cost biomass but cannot drain or replicate the live tip.
            if (mod(c.y, 64) == static_cast<int>(f) * 16) {
                add(-1, 0, Role::Branch, 0, 8);
                add(1, 0, Role::Branch, 0, 8);
                add(0, -1, Role::Foliage, 0, 0);
            } else {
                add(0, -1, Role::Stem, f, 20);
                add(-1, 0, Role::Foliage, 1, 0);
                add(1, 0, Role::Foliage, 1, 0);
            }
        } else if (r == Role::Branch) {
            // Broad cap wings droop outward; local finite gills give the cap
            // real thickness and negative space, not a decorative entity.
            add(heading, f == 3U ? 1 : 0, Role::Branch, f + 1U, 12);
            if (f == 0U) add(0, 1, Role::Twig, 0, 3);
            if (f == 2U) add(0, -1, Role::Foliage, 2, 0);
        } else if (r == Role::Twig) {
            add(0, 1, f == 3U ? Role::Foliage : Role::Twig, f + 1U,
                f == 3U ? 0U : 1U);
        }
        return p;
    case Material::FanCoral:
        if (r == Role::Anchor) {
            add(0, 1, Role::Root, 0, 2);
            add(0, -1, Role::Stem, f, 20);
        } else if (r == Role::Root) {
            if (mod(c.y, 8) != 0) add(0, 1, Role::Root, f, 2);
        } else if (r == Role::Stem) {
            add(0, -1, Role::Stem, f, 20);
            if (mod(c.y, 12) == static_cast<int>(f) * 3) {
                add(-1, -1, Role::Branch, 0, 7);
                add(1, -1, Role::Branch, 0, 7);
            } else if (mod(c.y, 4) == 0) {
                add(-1, 0, Role::Foliage, 0, 0);
                add(1, 0, Role::Foliage, 0, 0);
            }
        } else if (r == Role::Branch) {
            // Antlers keep a lateral bearing in their phase across vertical
            // steps; direction is not inferred from a zero-x parent alone.
            const int side = f >= 2U ? -1 : 1;
            const int actual_side = px != 0 ? heading : side;
            const bool diagonal = (f & 1U) == 0U;
            const unsigned next = (actual_side < 0 ? 2U : 0U) | ((f + 1U) & 1U);
            add(diagonal ? actual_side : 0, -1, Role::Branch, next, 15);
            if (mod(c.y, 16) == 0)
                add(actual_side, 0, Role::Twig, actual_side < 0 ? 2U : 0U, 2);
        } else if (r == Role::Twig) {
            const int side = f >= 2U ? -1 : 1;
            if ((f & 1U) == 0U) add(side, -1, Role::Twig, f | 1U, 1);
            else add(0, -1, Role::Foliage, f, 0);
        }
        return p;
    case Material::PrismFlora:
        if (r == Role::Anchor) {
            add(0, 1, Role::Root, 0, 2);
            add(0, -1, Role::Stem, 0, 20);
        } else if (r == Role::Root) {
            if (mod(c.y, 8) != 0) add(0, 1, Role::Root, 0, 2);
        } else if (r == Role::Stem) {
            add(0, -1, Role::Stem, 0, 20);
            if (mod(c.y, 24) == 0) {
                add(-1, -1, Role::Branch, 0, 7);
                add(1, -1, Role::Branch, 0, 7);
            } else if (mod(c.y, 6) == 0) {
                add(heading, 0, Role::Foliage, 2, 0);
            }
        } else if (r == Role::Branch) {
            // Two rising facets turn once at the next twelve-cell plane.
            // They stop when they meet an existing spine; no graph cycle is
            // created because the World admits only exact parented children.
            const bool turn = f == 0U && mod(c.y, 24) == 12;
            const int side = turn ? -heading : heading;
            add(side, -1, Role::Branch, turn ? 1U : f, 14);
            if (mod(c.y, 4) == 0) add(0, 1, Role::Foliage, 2, 0);
        }
        return p;
    case Material::WeaveFlora:
        if (r == Role::Anchor) {
            add(0, 1, Role::Root, 0, 2);
            add(-1, -1, Role::Stem, 0, 8);
            add(1, -1, Role::Stem, 2, 8);
        } else if (r == Role::Root) {
            if (mod(c.y, 8) != 0) add(0, 1, Role::Root, 0, 2);
        } else if (r == Role::Stem || r == Role::Branch) {
            const bool turn = mod(c.y, 8) == 0;
            const int side = turn ? -heading : heading;
            add(side, -1, r, (f + (turn ? 1U : 0U)) & 3U, 16);
            if (r == Role::Stem && mod(c.y, 16) == 0)
                add(-side, -1, Role::Branch, f, 7);
            // Real cells at junctions remain after maturity; a contact never
            // rewires someone else's parent, so woven bridges cannot keep an
            // independently severed branch falsely alive.
            if (mod(c.y, 8) == 4) add(0, -1, Role::Foliage, 3, 0);
        }
        return p;
    case Material::LanternBloom:
        if (r == Role::Anchor) {
            add(0, 1, Role::Root, 0, 2);
            add(0, -1, Role::Stem, 0, 20);
        } else if (r == Role::Root) {
            if (mod(c.y, 8) != 0) add(0, 1, Role::Root, 0, 2);
        } else if (r == Role::Stem) {
            add(0, -1, Role::Stem, 0, 18);
            if (mod(c.y, 20) == 0) {
                add(-1, 0, Role::Branch, 0, 6);
                add(1, 0, Role::Branch, 0, 6);
            }
        } else if (r == Role::Branch) {
            // Four-cell shoulders turn into a pendant. Phase is carried, so
            // a refed mature shoulder resumes the same local construction.
            if (f < 3U) add(heading, 0, Role::Branch, f + 1U, 10);
            else add(0, 1, Role::Twig, 0, 12);
        } else if (r == Role::Twig) {
            if (f == 0U) {
                add(-1, 1, Role::Twig, 1, 4);
                add(1, 1, Role::Twig, 1, 4);
            } else if (f == 1U) {
                add(heading, 1, Role::Twig, 2, 4);
                add(0, 1, Role::Foliage, 3, 0);
            } else if (f == 2U) {
                add(-heading, 1, Role::Twig, 3, 4);
            } else {
                // The two halves form a closed lantern visually. Only one
                // owns a meeting pixel; an occupied neighbour is never stolen.
                add(heading, 1, Role::Foliage, 3, 0);
            }
        }
        return p;
    default:
        return p;
    }
}

[[nodiscard]] inline std::array<std::uint8_t, 4> fungal_color(
    Material species, std::uint8_t energy, std::uint8_t state, int x, int y) noexcept {
    const auto r = role(state);
    if (r == Role::Dead) return {91, 70, 76, 255};
    const int grain = static_cast<int>(hash(x, y, 185U) & 15U) - 7;
    std::array<int, 3> rgb{134, 97, 162};
    switch (species) {
    case Material::MycoNetwork:
        rgb = r == Role::Root ? std::array<int,3>{129, 104, 160}
                              : std::array<int,3>{172, 140, 194};
        break;
    case Material::TowerFungus:
        rgb = r == Role::Stem || (r == Role::Foliage && phase(state) == 1U)
            ? std::array<int,3>{215, 198, 157}
            : r == Role::Twig ? std::array<int,3>{143, 87, 132}
                              : std::array<int,3>{209, 98, 166};
        break;
    case Material::FanCoral:
        rgb = r == Role::Root ? std::array<int,3>{126, 81, 94}
            : r == Role::Twig || r == Role::Foliage
                ? std::array<int,3>{255, 176, 138} : std::array<int,3>{225, 106, 109};
        break;
    case Material::PrismFlora:
        rgb = r == Role::Foliage ? std::array<int,3>{210, 250, 255}
                                : std::array<int,3>{93, 196, 220};
        break;
    case Material::WeaveFlora:
        rgb = r == Role::Foliage ? std::array<int,3>{197, 244, 147}
            : ((x ^ y) & 4) ? std::array<int,3>{82, 187, 158}
                             : std::array<int,3>{107, 153, 219};
        break;
    case Material::LanternBloom:
        rgb = r == Role::Twig || r == Role::Foliage
            ? std::array<int,3>{239, 201, 117} : std::array<int,3>{96, 127, 143};
        break;
    default:
        return material_definition(species).rgba;
    }
    const int pulse = energy > 0U ? 7 : 0;
    std::array<std::uint8_t,4> out{0,0,0,255};
    for (unsigned i=0;i<3;++i) {
        const int value = rgb[i] + grain + pulse;
        out[i] = static_cast<std::uint8_t>(value < 0 ? 0 : value > 255 ? 255 : value);
    }
    return out;
}

} // namespace cybersand::megaflora
