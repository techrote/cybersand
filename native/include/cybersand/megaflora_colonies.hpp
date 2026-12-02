#pragma once

#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <cstdint>

namespace cybersand::megaflora {
namespace colony_detail {

inline void add(Plan& p, int dx, int dy, Role child_role, unsigned child_phase,
                unsigned weight = 1U, unsigned development = 0U) noexcept {
    if (p.count == p.buds.size() || (dx == 0 && dy == 0)) return;
    for (unsigned n = 0; n < p.count; ++n)
        if (p.buds[n].dx == dx && p.buds[n].dy == dy) return;
    p.buds[p.count++] = Bud{static_cast<std::int8_t>(dx), static_cast<std::int8_t>(dy),
        child_role, static_cast<std::uint8_t>(child_phase & 3U),
        static_cast<std::uint8_t>(weight), Material::Empty,
        static_cast<std::uint8_t>(std::min(development,255U))};
    if(child_role==Role::Foliage) {
        auto& leaf=p.buds[p.count-1U];
        const bool completed=(child_phase&3U)==3U && development==0U;
        leaf.max_packet=completed?0U:4U;
        if(completed) leaf.weight=0U;
    }
}

// A developmental leaf with no remaining extension is already complete at
// birth. Paying its biomass is sufficient; refilling it would park resources
// that could otherwise reach a growing stem or a neighbouring leaf fan.
inline void add_axis(Plan& p,int dx,int dy,Role child_role,unsigned child_phase,
                     unsigned weight=1U,unsigned development=0U) noexcept {
    const auto before=p.count;
    add(p,dx,dy,child_role,child_phase,
        child_role==Role::Foliage && development==0U?0U:weight,development);
    // Short leaf fronts use small packets: a blocked lamina should not hold
    // sixteen credits while a nearby rachis still has a paid growth outlet.
    if(p.count>before && child_role==Role::Foliage)
        p.buds[before].max_packet=development==0U?0U:4U;
}

[[nodiscard]] inline bool soil(Material m) noexcept {
    return soil_credit(m) != 0U || m == Material::Sand || m == Material::Wood ||
           m == Material::OakTimber || m == Material::MossyCobblestone;
}

[[nodiscard]] inline bool attachment(Material m) noexcept {
    const auto id = static_cast<unsigned>(m);
    if (is_woody(m)) return true; // Woody megaflora can be a trellis.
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

// A growing hanging root can occupy Water below an existing surface runner.
// Retain that runner's exact parent-owned port; only new runners require wet
// support. Otherwise one successful root permanently interrupts nutrient flow.
[[nodiscard]] inline bool owned_runner(const Context& c,int dx) noexcept {
    const auto& n=c.at(dx,0);
    return n.material==c.species && role(n.state)==Role::Branch &&
        parent(n.state)==direction(-dx,0) && phase(n.state)==0U && n.development==0U;
}

// A horizontal rhizome runs inside the topsoil. Replacing one Packed Earth
// cell pays a finite 64-unit soil credit in the shared admission kernel. Aerial
// daughter buds receive the root's finite surplus, while parentward transfer
// can feed the original shoot. Deep holdfasts end after three phases.
inline void rhizome(Plan& p, const Context& c, Role shoot, unsigned spacing,
                    unsigned shoot_weight, bool wet_root = false,
                    unsigned shoot_development = 0U) noexcept {
    const auto ph = phase(c.state);
    const int outward_x = -kDx[parent(c.state)];
    const int outward_y = -kDy[parent(c.state)];
    const bool topsoil = exposed(c, 0, -1);
    const bool shoot_site = static_cast<unsigned>(c.x) % spacing ==
        hash(c.x / static_cast<int>(spacing), 0, 903U) % spacing;
    if ((!wet_root || moist(c)) && topsoil && shoot_site)
        add(p,0,-1,shoot,hash(c.x,0,904U)&1U,shoot_weight,shoot_development);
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

// Deterministic internodes and staged lateral blades create unequal tussocks
// from finite rhizome resources. No plant entity or independent growth timer.
inline Plan grass(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state);
    const unsigned stage=phase(c.state);
    const int h=heading(c,910U);
    if(r==Role::Anchor) {
        add(p,0,1,Role::Root,0U,2U);
        add(p,0,-1,Role::Stem,hash(c.x,0,911U)&1U,14U);
        add(p,h,-1,Role::Branch,0U,6U);
        add(p,-h,-1,Role::Branch,2U,4U);
    } else if(r==Role::Root) {
        rhizome(p,c,Role::Stem,3U,14U);
    } else if(r==Role::Stem || r==Role::Branch || r==Role::Twig) {
        const unsigned cadence=2U+(hash(c.x/8,0,912U)&3U);
        const bool advance=(static_cast<unsigned>(c.y)+hash(c.x/8,0,913U))%cadence==0U;
        Role next=r;
        unsigned next_phase=stage+static_cast<unsigned>(advance);
        if(next_phase>3U) {
            next=r==Role::Stem?Role::Branch:r==Role::Branch?Role::Twig:Role::Foliage;
            next_phase=0U;
        }
        const int bend=r==Role::Stem?0:((r==Role::Twig || (static_cast<unsigned>(c.y)&3U)==0U)?h:0);
        add(p,bend,-1,next,next_phase,18U);
        if(r!=Role::Twig && stage==2U && advance) add(p,-h,-1,Role::Twig,0U,5U);
        if((hash(c.x,c.y,914U)&3U)==0U) add(p,h,0,Role::Foliage,2U,1U);
    } else if(r==Role::Foliage && stage<3U) {
        add(p,h,-1,Role::Foliage,stage+1U,2U);
        if(stage<2U) add(p,0,-1,Role::Foliage,stage+1U,1U);
    }
    return p;
}

inline Plan reed(const Context& c) noexcept {
    Plan p; p.aquatic=true;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const int h=heading(c,920U);
    if(r==Role::Anchor) {
        if(!moist(c)) return p;
        add(p,0,1,Role::Root,0U,2U);
        add(p,0,-1,Role::Stem,0U,24U);
    } else if(r==Role::Root) {
        rhizome(p,c,Role::Stem,5U,18U,true);
    } else if(r==Role::Stem || r==Role::Branch) {
        const unsigned internode=9U+hash(c.x,0,921U)%9U;
        const bool advance=(static_cast<unsigned>(c.y)+hash(c.x,0,922U))%internode==0U;
        const auto next_phase=ph+static_cast<unsigned>(advance);
        add(p,0,-1,next_phase>3U?(r==Role::Stem?Role::Branch:Role::Twig):r,next_phase&3U,28U);
        // Terminal sheath tissue gives each culm actual cellular width. It has
        // no child ports and can never become an independently rooted cane.
        add(p,-1,0,Role::Dormant,0U,0U);
        add(p,1,0,Role::Dormant,0U,0U);
        if(advance) add(p,h,-1,Role::Foliage,0U,7U);
    } else if(r==Role::Twig) {
        const bool advance=(static_cast<unsigned>(c.y)&1U)==0U;
        if(ph<3U) add(p,0,-1,Role::Twig,ph+static_cast<unsigned>(advance),8U);
        add(p,-1,0,Role::Foliage,3U,0U);
        add(p,1,0,Role::Foliage,3U,0U);
        if(ph==3U) add(p,h,-1,Role::Foliage,3U,0U);
    } else if(r==Role::Foliage && ph<3U) {
        const bool advance=(static_cast<unsigned>(c.x)&1U)==0U;
        add(p,h,ph<2U?-1:0,Role::Foliage,ph+static_cast<unsigned>(advance),6U);
        if(ph<2U) add(p,0,-1,Role::Dormant,1U,0U);
    }
    return p;
}

inline Plan shrub(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const int h=heading(c,930U);
    if(r==Role::Anchor) {
        add(p,0,1,Role::Root,0U,3U);
        add(p,-1,-1,Role::Stem,1U,10U);
        add(p,0,-1,Role::Stem,0U,16U);
        add(p,1,-1,Role::Stem,2U,10U);
    } else if(r==Role::Root) {
        rhizome(p,c,Role::Stem,9U,14U);
    } else if(r==Role::Stem) {
        const unsigned cadence=5U+hash(c.x/4,0,931U)%4U;
        const bool advance=(static_cast<unsigned>(c.y)+hash(c.x/4,0,932U))%cadence==0U;
        const auto next_phase=ph+static_cast<unsigned>(advance);
        add(p,next_phase>3U?h:0,-1,next_phase>3U?Role::Branch:Role::Stem,next_phase&3U,16U);
        if(advance && ph!=0U) add(p,h,-1,Role::Branch,0U,7U);
        if(ph<=1U) add(p,-h,0,Role::Dormant,0U,0U);
    } else if(r==Role::Branch) {
        const bool advance=(static_cast<unsigned>(c.x)+hash(c.y/4,0,933U))%3U==0U;
        const auto next_phase=ph+static_cast<unsigned>(advance);
        add(p,h,ph<2U?-1:0,next_phase>3U?Role::Twig:Role::Branch,next_phase&3U,12U);
        if(advance && ph<3U) add(p,0,-1,Role::Twig,0U,6U);
        if(ph>=1U) add(p,0,1,Role::Foliage,0U,6U);
    } else if(r==Role::Twig) {
        const bool advance=(hash(c.x,c.y,934U)&1U)==0U;
        if(ph<3U) add(p,h,-1,Role::Twig,ph+static_cast<unsigned>(advance),8U);
        add(p,0,-1,Role::Foliage,0U,8U);
        add(p,-h,0,Role::Foliage,1U,5U);
        if(ph>=2U) add(p,h,0,Role::Foliage,0U,6U);
    } else if(r==Role::Foliage && ph<3U) {
        // Overlapping finite lobes fill the gaps between actual twigs.
        add(p,h,0,Role::Foliage,ph+1U,4U);
        add(p,0,-1,Role::Foliage,ph+1U,4U);
        if((hash(c.x,c.y,935U)&3U)!=0U) add(p,-h,ph==0U?-1:0,Role::Foliage,ph+1U,3U);
        if(ph==0U) add(p,0,1,Role::Foliage,2U,2U);
    }
    return p;
}

inline Plan vine(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const unsigned left=c.development;
    const int h=heading(c,940U);
    const int canopy_side=attachment(c.at(1,0).material)?-1:
        attachment(c.at(-1,0).material)?1:-h;
    if(r==Role::Root) {
        rhizome(p,c,Role::Stem,11U,10U);
        return p;
    }
    if(r==Role::Foliage) {
        if(left==0U) return p;
        // A persistent outward sign prevents a leaflet turning into its own
        // rachis when a vertical child receives a different spatial hash.
        const int outward=(ph&1U)!=0U?1:-1;
        const int dy=(ph&2U)!=0U?1:-1;
        add_axis(p,outward,left>3U?dy:0,Role::Foliage,ph,8U,left-1U);
        if(left>3U) add_axis(p,0,dy,Role::Foliage,ph,5U,left-3U);
        if(left>5U && (left%3U)==0U)
            add_axis(p,outward,0,Role::Foliage,ph^2U,5U,left-4U);
        return p;
    }
    if(r==Role::Twig) {
        if(left!=0U) {
            const int bend=left%13U==0U?h:0;
            add_axis(p,bend,1,Role::Twig,ph,20U,left-1U);
        }
        if(left%6U==0U) {
            add_axis(p,-1,0,Role::Foliage,2U,7U,6U+hash(c.x,c.y,942U)%6U);
            add_axis(p,1,0,Role::Foliage,3U,7U,6U+hash(c.x,c.y,943U)%6U);
        }
        return p;
    }
    const std::array<std::array<int,2>,4> candidates{{
        {{0,-1}},{{h,-1}},{{h,0}},{{-h,-1}}
    }};
    for(const auto& d:candidates) {
        // Preserve every exact born port, including its remaining length.
        // A newly available support cannot retype an established bridge.
        const auto& n=c.at(d[0],d[1]);
        const bool our_child=n.material==c.species &&
            parent(n.state)==direction(-d[0],-d[1]);
        if(our_child) {
            add_axis(p,d[0],d[1],role(n.state),phase(n.state),20U,n.development);
            break;
        }
        if(touches_surface(c,d[0],d[1])) {
            add(p,d[0],d[1],Role::Stem,(ph+1U)&3U,20U);
            break;
        }
    }
    if(r==Role::Anchor) add(p,0,1,Role::Root,0U,2U);
    if(p.count==(r==Role::Anchor?1U:0U)) {
        // Unsupported bridges and their hanging tails have explicit finite
        // lengths. Neither can become an unbounded air-climbing stem.
        if(r!=Role::Branch)
            add_axis(p,h,0,Role::Branch,0U,18U,6U+hash(c.x,c.y,944U)%7U);
        else if(left!=0U)
            add_axis(p,h,0,Role::Branch,(ph+1U)&3U,18U,left-1U);
        else add_axis(p,0,1,Role::Twig,0U,18U,32U+hash(c.x,c.y,945U)%33U);
    }
    if(r==Role::Stem && (hash(c.x,c.y,946U)&15U)==0U && touches_surface(c,-h,0))
        add(p,-h,0,Role::Stem,(ph+1U)&3U,10U);
    if(r==Role::Stem && (static_cast<unsigned>(c.y)+hash(c.x,0,947U))%23U==0U)
        add_axis(p,canopy_side,1,Role::Twig,0U,12U,40U+hash(c.x,c.y,948U)%33U);
    if(ph==1U || ph==3U)
        add_axis(p,canopy_side,0,Role::Foliage,canopy_side>0?1U:0U,10U,
            7U+hash(c.x,c.y,949U)%7U);
    return p;
}

inline Plan moss(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    if(r==Role::Foliage) {
        if(ph<3U) {
            const int h=heading(c,947U);
            add(p,0,-1,Role::Foliage,ph+1U,3U);
            if((hash(c.x,c.y,948U)&3U)!=0U) add(p,h,0,Role::Foliage,ph+1U,2U);
            if(ph==0U) add(p,-h,-1,Role::Foliage,2U,2U);
        }
        return p;
    }
    if(r==Role::Root) {
        rhizome(p,c,Role::Foliage,1U,5U);
        return p;
    }
    if(r!=Role::Anchor && r!=Role::Branch && r!=Role::Stem) return p;
    // Acquire substrate before extending an unfunded aerial runner. Formerly
    // air Root bootstrap spent the packet first and stranded the foliage above
    // a resource-rich soil layer. A surface Branch is now a real paid feeder.
    if(soil_credit(c.at(0,1).material)!=0U ||
       (c.at(0,1).material==c.species && role(c.at(0,1).state)==Role::Root))
        add(p,0,1,Role::Root,0U,1U);
    add(p,0,-1,Role::Foliage,0U,6U);
    const int ox=-kDx[parent(c.state)],oy=-kDy[parent(c.state)];
    const std::array<std::array<int,2>,4> candidates = oy!=0 && ox==0 && r!=Role::Anchor
        ? std::array<std::array<int,2>,4>{{{{0,oy}},{{1,0}},{{-1,0}},{{0,-oy}}}}
        : std::array<std::array<int,2>,4>{{{{ox==0?1:ox,0}},{{ox==0?-1:-ox,0}},{{0,-1}},{{0,1}}}};
    for(const auto& d:candidates) {
        if(r!=Role::Anchor && d[0]==kDx[parent(c.state)] && d[1]==kDy[parent(c.state)]) continue;
        if(touches_surface(c,d[0],d[1])) add(p,d[0],d[1],Role::Branch,0U,7U);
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
        const unsigned spacing=9U+hash(c.x/8,0,951U)%8U;
        if((static_cast<unsigned>(c.y)+hash(c.x/8,0,952U))%spacing==0U) {
            add(p,-1,0,Role::Branch,0U,8U);
            add(p,1,-1,Role::Branch,hash(c.x,c.y,953U)&1U,9U);
        }
    } else if (r == Role::Branch) {
        const unsigned cadence=3U+hash(c.y/8,0,954U)%4U;
        const bool advance=(static_cast<unsigned>(c.x)+hash(c.y/8,0,955U))%cadence==0U;
        if(ph<3U) add(p,h,ph<2U?-1:0,Role::Branch,ph+static_cast<unsigned>(advance),12U);
        else add(p,h,-1,Role::Twig,0U,8U);
        add(p,0,1,Role::Foliage,0U,5U);
        if(ph>=1U) add(p,0,-1,Role::Foliage,1U,4U);
    } else if(r==Role::Twig && ph<3U) {
        add(p,h,-1,Role::Twig,ph+1U,7U);
        add(p,0,1,Role::Foliage,1U,4U);
    } else if(r==Role::Foliage && ph<3U) {
        const int dy=kDy[parent(c.state)]<0?1:-1;
        add(p,h,dy,Role::Foliage,ph+1U,4U);
        add(p,0,dy,Role::Foliage,ph+1U,3U);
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
        if(wet(c.at(-1,1).material)||owned_runner(c,-1)) add(p,-1,0,Role::Branch,0U,10U);
        if(wet(c.at(1,1).material)||owned_runner(c,1)) add(p,1,0,Role::Branch,0U,10U);
        add(p, 0, -1, Role::Foliage, 0U, 3U);
        if ((static_cast<unsigned>(c.x) & 3U) == 0U)
            add(p, 0, 1, Role::Root, 1U, 1U);
    } else if (r == Role::Root) {
        if (ph < 3U && moist(c)) add(p, 0, 1, Role::Root, ph + 1U, 1U);
    } else if(r==Role::Foliage && ph<3U) {
        add(p,h,ph==0U?-1:0,Role::Foliage,ph+1U,4U);
        add(p,-h,ph==0U?-1:0,Role::Foliage,ph+1U,4U);
        if(ph<2U) add(p,0,-1,Role::Foliage,ph+1U,3U);
    }
    return p;
}

// Pinnate rachises and lateral pinnae are paid, explicitly finite axes. Remaining
// developmental length uses state_a's existing high byte; it never provides fuel.
inline Plan bracken(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const unsigned left=c.development; const int h=heading(c,1001U);
    if(r==Role::Anchor) {
        add_axis(p,0,1,Role::Root,0U,3U);
        add_axis(p,0,-1,Role::Stem,0U,20U,56U+hash(c.x,0,1002U)%49U);
        add_axis(p,-1,-1,Role::Stem,1U,9U,30U+hash(c.x,0,1003U)%25U);
        add_axis(p,1,-1,Role::Stem,1U,9U,30U+hash(c.x,0,1004U)%25U);
    } else if(r==Role::Root) {
        rhizome(p,c,Role::Stem,23U,20U,false,48U+hash(c.x,0,1005U)%49U);
    } else if(r==Role::Stem && left!=0U) {
        const int bend=ph==1U && (left%3U)==0U?h:0;
        add_axis(p,bend,-1,Role::Stem,ph,22U,left-1U);
        if((left&3U)==0U) {
            const unsigned span=4U+std::min(24U,left/3U);
            add_axis(p,-1,0,Role::Branch,0U,10U,span);
            add_axis(p,1,-1,Role::Branch,1U,10U,span+hash(c.x,c.y,1006U)%4U);
        }
        if(left==1U) add_axis(p,h,-1,Role::Foliage,h>0?1U:0U,3U,3U);
    } else if(r==Role::Branch && left!=0U) {
        add_axis(p,h,left>6U?-1:0,Role::Branch,ph,12U,left-1U);
        add_axis(p,0,-1,Role::Foliage,h>0?1U:0U,4U,2U+hash(c.x,c.y,1007U)%3U);
        if((left&1U)==0U) add_axis(p,0,1,Role::Foliage,h>0?3U:2U,4U,2U+hash(c.x,c.y,1008U)%3U);
    } else if(r==Role::Foliage && left!=0U) {
        const int dy=(ph&2U)!=0U?1:-1;
        const int outward=(ph&1U)!=0U?1:-1;
        add_axis(p,outward,dy,Role::Foliage,ph,4U,left-1U);
        if(left>2U) add_axis(p,0,dy,Role::Dormant,1U,0U);
    }
    return p;
}

inline Plan bamboo(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const unsigned left=c.development; const int h=heading(c,1011U);
    if(r==Role::Anchor) {
        add_axis(p,0,1,Role::Root,0U,3U);
        add_axis(p,0,-1,Role::Stem,0U,28U,144U+hash(c.x,0,1012U)%97U);
    } else if(r==Role::Root) {
        rhizome(p,c,Role::Stem,29U,28U,false,128U+hash(c.x,0,1013U)%113U);
    } else if(r==Role::Stem) {
        if(left!=0U) add_axis(p,0,-1,Role::Stem,ph,28U,left-1U);
        else add_axis(p,h,-1,Role::Foliage,h>0?1U:0U,6U,9U);
        add_axis(p,-1,0,Role::Dormant,left%18U==0U?2U:0U,0U);
        add_axis(p,1,0,Role::Dormant,left%18U==0U?2U:0U,0U);
        if(left%18U==0U && left>0U)
            add_axis(p,((left/18U)&1U)==0U?1:-1,-1,Role::Branch,0U,12U,12U+hash(c.x,c.y,1014U)%15U);
    } else if(r==Role::Branch) {
        if(left!=0U) {
            add_axis(p,h,left>8U?-1:0,Role::Branch,0U,16U,left-1U);
            if(left%5U==0U) {
                add_axis(p,0,-1,Role::Foliage,h>0?1U:0U,7U,7U+hash(c.x,c.y,1015U)%9U);
                add_axis(p,0,1,Role::Foliage,h>0?3U:2U,6U,6U+hash(c.x,c.y,1016U)%8U);
            }
        } else {
            add_axis(p,h,-1,Role::Foliage,h>0?1U:0U,8U,12U+hash(c.x,c.y,1017U)%8U);
            add_axis(p,h,1,Role::Foliage,h>0?3U:2U,8U,9U+hash(c.x,c.y,1018U)%8U);
            add_axis(p,h,0,Role::Foliage,h>0?1U:0U,6U,8U);
        }
    } else if(r==Role::Foliage && left!=0U) {
        const int outward=(ph&1U)!=0U?1:-1;
        const int dy=(ph&2U)!=0U?1:-1;
        add_axis(p,outward,dy,Role::Foliage,ph,8U,left-1U);
        if(left>3U) {
            add_axis(p,outward,0,Role::Dormant,1U,0U);
            add_axis(p,0,dy,Role::Dormant,1U,0U);
        }
    }
    return p;
}

inline Plan lily(const Context& c) noexcept {
    Plan p; p.aquatic=true;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const unsigned left=c.development; const int h=heading(c,1021U);
    if(r==Role::Anchor || r==Role::Branch) {
        if(r==Role::Anchor && !moist(c)) return p;
        if(wet(c.at(-1,1).material)||owned_runner(c,-1)) add_axis(p,-1,0,Role::Branch,0U,14U);
        if(wet(c.at(1,1).material)||owned_runner(c,1)) add_axis(p,1,0,Role::Branch,0U,14U);
        if(r==Role::Anchor || (static_cast<unsigned>(c.x)%11U)==0U)
            add_axis(p,0,-1,Role::Foliage,0U,10U,5U+hash(c.x,0,1022U)%5U);
        if((static_cast<unsigned>(c.x)%17U)==0U)
            add_axis(p,h,-1,Role::Twig,0U,6U,3U);
        else if((static_cast<unsigned>(c.x)&7U)==0U)
            add_axis(p,0,1,Role::Root,1U,2U,7U);
    } else if(r==Role::Root && left!=0U && moist(c)) {
        add_axis(p,0,1,Role::Root,1U,2U,left-1U);
    } else if(r==Role::Foliage && left!=0U) {
        // Lateral budget exceeds vertical budget: broad shallow rounded pads.
        add_axis(p,h,0,Role::Foliage,ph,8U,left-1U);
        if(ph==0U) add_axis(p,-h,0,Role::Foliage,1U,8U,left-1U);
        if(left>2U) add_axis(p,0,-1,Role::Foliage,1U,5U,left-3U);
    } else if(r==Role::Twig) {
        if(left!=0U) add_axis(p,0,-1,Role::Twig,0U,6U,left-1U);
        else {
            add_axis(p,-1,0,Role::Dormant,3U,0U);
            add_axis(p,1,0,Role::Dormant,3U,0U);
            add_axis(p,0,-1,Role::Dormant,3U,0U);
        }
    }
    return p;
}

inline Plan epiphyte(const Context& c) noexcept {
    Plan p;
    const auto r=role(c.state); const auto ph=phase(c.state);
    const unsigned left=c.development; const int h=heading(c,1031U);
    if(r==Role::Anchor) {
        // Only real humus can fund a holdfast. Wood, stone and living hosts
        // supply attachment but are never converted into nutrient credit.
        for(unsigned d=0;d<8U;++d) if(soil_credit(c.at(kDx[d],kDy[d]).material)!=0U) {
            add_axis(p,kDx[d],kDy[d],Role::Root,0U,1U,16U);
            break;
        }
        add_axis(p,0,1,Role::Stem,0U,24U,96U+hash(c.x,c.y,1032U)%96U);
        add_axis(p,-1,1,Role::Branch,0U,8U,9U+hash(c.x,0,1033U)%12U);
        add_axis(p,1,1,Role::Branch,0U,8U,9U+hash(c.x,0,1034U)%12U);
    } else if(r==Role::Root && left!=0U) {
        for(unsigned d=0;d<8U;++d) {
            if(d==parent(c.state)) continue;
            if(soil_credit(c.at(kDx[d],kDy[d]).material)!=0U)
                add_axis(p,kDx[d],kDy[d],Role::Root,0U,1U,left-1U);
        }
    } else if(r==Role::Stem || r==Role::Twig) {
        if(left!=0U) {
            // Two paid cells per developmental unit create a long main drape;
            // the phase bit is a bounded segment substep, never resource.
            const bool main_axis=r==Role::Stem;
            const unsigned debit=main_axis?(ph&1U):1U;
            add_axis(p,0,1,r,main_axis?((ph+1U)&1U):ph,20U,left-debit);
        }
        if(static_cast<unsigned>(c.y)%7U==hash(c.x,c.y/7,1038U)%7U) {
            add_axis(p,-1,0,Role::Foliage,(left&1U)!=0U?2U:0U,7U,5U+hash(c.x,c.y,1035U)%6U);
            add_axis(p,1,0,Role::Foliage,(left&1U)!=0U?1U:3U,7U,5U+hash(c.x,c.y,1036U)%6U);
        }
        if(r==Role::Stem && (ph&1U)==0U && left%29U==0U && left>10U)
            add_axis(p,h,1,Role::Branch,0U,6U,7U);
    } else if(r==Role::Branch) {
        if(left!=0U) add_axis(p,h,(left&1U)==0U?1:0,Role::Branch,0U,12U,left-1U);
        else add_axis(p,0,1,Role::Twig,0U,12U,24U+hash(c.x,c.y,1037U)%33U);
        if(left%4U==0U) add_axis(p,0,-1,Role::Foliage,h>0?1U:0U,5U,5U);
    } else if(r==Role::Foliage && left!=0U) {
        const int outward=(ph&1U)!=0U?1:-1;
        const int dy=(ph&2U)!=0U?1:-1;
        add_axis(p,outward,left%3U==0U?dy:0,Role::Foliage,ph,7U,left-1U);
        if(left>2U) add_axis(p,0,dy,Role::Foliage,ph,5U,left-2U);
        if(left>5U && (left&1U)==0U)
            add_axis(p,outward,-dy,Role::Foliage,ph^2U,5U,left-4U);
    }
    for(unsigned i=0;i<p.count;++i) {
        auto& b=p.buds[i];
        if(b.role==Role::Stem || b.role==Role::Branch || b.role==Role::Twig)
            b.max_packet=8U;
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
        case Material::FernBracken: return colony_detail::bracken(c);
        case Material::BambooReed: return colony_detail::bamboo(c);
        case Material::WaterLily: return colony_detail::lily(c);
        case Material::HangingEpiphyte: return colony_detail::epiphyte(c);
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
        case Material::FernBracken:
            rgb=r==Role::Stem || r==Role::Branch ? std::array<int,3>{104,132,54}
                                                : std::array<int,3>{45,151,82}; break;
        case Material::BambooReed:
            rgb=r==Role::Foliage || (r==Role::Dormant&&phase(state)==1U)
                ? std::array<int,3>{76,151,53}:std::array<int,3>{144,167,66};
            if(r==Role::Dormant&&phase(state)==2U) rgb={79,108,41};
            break;
        case Material::WaterLily:
            rgb=r==Role::Twig || (r==Role::Dormant&&phase(state)==3U)
                ? std::array<int,3>{222,151,192}:std::array<int,3>{57,146,76}; break;
        case Material::HangingEpiphyte:
            rgb=r==Role::Stem || r==Role::Branch || r==Role::Twig
                ? std::array<int,3>{103,108,62}:std::array<int,3>{68,168,126}; break;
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
