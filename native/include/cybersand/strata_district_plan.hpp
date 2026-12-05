#pragma once

#include <algorithm>
#include <cstdint>
#include <stdexcept>
#include <vector>

namespace cybersand::generation::strata_district {

// Prepared finite macro programme. Roles, not material IDs: the existing
// GEN-007 FeatureSampler owns material admission and all native raster work.
enum class Family : std::uint8_t { industrial, arcology, transit, underworks, terraces, suspension };
enum class Role : std::uint8_t { empty, shell, deck, accent, glass, spine };
struct Settings {
    int width, height, bay, floor, wall, density;
    Family family;
    std::uint64_t seed;
    bool variation;
};

class Plan final {
    struct Lot { std::uint8_t programme, detail, inset; bool occupied; };
    Settings s_;
    int columns_{}, levels_{};
    std::vector<Lot> lots_;

    static std::uint64_t mix(std::uint64_t v) noexcept {
        v ^= v >> 30; v *= UINT64_C(0xbf58476d1ce4e5b9);
        v ^= v >> 27; v *= UINT64_C(0x94d049bb133111eb);
        return v ^ (v >> 31);
    }
    static int abs_i(int x) noexcept { return x < 0 ? -x : x; }
    static bool rib(int u, int v, int w, int h, int thickness, bool reverse) noexcept {
        return abs_i((reverse ? w-1-u : u)*(h-1)-v*(w-1)) <= thickness*std::max(w,h);
    }
    const Lot& lot(int col, int level) const noexcept {
        return lots_[static_cast<std::size_t>(level*columns_+col)];
    }
public:
    static constexpr int max_nodes = 16384;
    explicit Plan(Settings s) : s_(s) {
        if (static_cast<unsigned>(s.family)>5 || s.width<128 || s.width>8192 ||
            s.height<128 || s.height>2048 || std::int64_t(s.width)*s.height>8388608 ||
            s.bay<32 || s.bay>192 || s.floor<32 || s.floor>192 || s.wall<2 || s.wall>5 ||
            s.density<1 || s.density>3 || s.width%s.bay || s.height%s.floor)
            throw std::invalid_argument("strata district: finite whole-bay geometry required");
        columns_=s.width/s.bay; levels_=s.height/s.floor;
        if (columns_<2 || levels_<2 || columns_*levels_>max_nodes)
            throw std::invalid_argument("strata district: macro programme capacity exceeded");
        lots_.reserve(static_cast<std::size_t>(columns_*levels_));
        for (int y=0;y<levels_;++y) for(int x=0;x<columns_;++x) {
            const auto seed=s.variation?s.seed:UINT64_C(0);
            const auto code=mix(seed ^ mix(static_cast<std::uint64_t>(x)+1) ^
                mix((static_cast<std::uint64_t>(y)+1)*UINT64_C(0x9e3779b97f4a7c15)));
            lots_.push_back({static_cast<std::uint8_t>(code%6),static_cast<std::uint8_t>((code>>9)%7),
                static_cast<std::uint8_t>((code>>16)%3), (code>>23)%4<static_cast<unsigned>(s.density+1)});
        }
    }
    const Settings& settings() const noexcept { return s_; }
    std::size_t nodes() const noexcept { return lots_.size(); }

    // Constant work per cell after preparation. Integer-only construction
    // means no chunk traversal, floating rounding, mutable RNG, or World state.
    Role sample(int x,int y) const noexcept {
        using R=Role;
        if(x<0||y<0||x>=s_.width||y>=s_.height) return R::empty;
        const int b=s_.bay,h=s_.floor,w=s_.wall;
        const int c=x/b,r=y/h,u=x%b,v=y%h,band=r%4;
        const Lot& n=lot(c,r);
        const bool foot=v>=h-w, edge=u<w||u>=b-w;
        const bool core=c%3==0 && (u<b/6||u>=b-w);
        const bool middle=abs_i(u-b/2)<=w;
        const bool top=v<w;
        const bool occupied=n.occupied||r==levels_-1;
        const bool reverse=n.programme%2!=0;
        const bool aperture=v>=h/2 && v<h-w && u>=b/3 && u<2*b/3;
        switch(s_.family) {
        case Family::industrial:
            // Shared service floors and unbroken columns. Alternate truss halls,
            // pressure-vessel recesses and maintenance voids attach to these.
            if(foot||top) return R::deck;
            if(edge||core) return R::shell;
            if(!occupied) return R::empty;
            if(n.programme<2 && rib(u,v,b,h,w,reverse)) return R::accent;
            if(n.programme==2 && (middle || (v>=h/3&&v<h/3+w))) return R::spine;
            if(n.programme>=3 && u>b/5&&u<4*b/5 && v>=h/4&&v<3*h/4) {
                if(u<b/5+w+1||u>=4*b/5-w||v<h/4+w||v>=3*h/4-w) return R::shell;
                if(n.detail%2==0) return R::glass;
            }
            if(v==h/2 && n.detail>3) return R::accent;
            return R::empty;
        case Family::arcology:
            // Four-level transfer hierarchy; core slots are independent of
            // private occupied pods and span their full transfer group.
            if((band==3&&foot)||core) return R::spine;
            if(u<w) return R::shell;
            if(!occupied || (band==1&&c%4==2)) return R::empty;
            if(foot || (band!=2&&top)) return R::deck;
            if((u>=b-w || (middle&&n.programme<3))&&!aperture) return R::shell;
            if(v>=h/3&&v<h/3+w && u>=w&&u<b-w) return R::accent;
            if(n.detail>1&&u>=b/4&&u<3*b/4&&v>=h/4&&v<h/4+w) return R::glass;
            return R::empty;
        case Family::transit:
            // Wide continuous rail datum with pier and truss bays below;
            // station halls occupy sparse alternate spans above it.
            if((band==1&&top)||(band==3&&foot)) return R::deck;
            if(c%3==0 && u<2*w) return R::shell;
            if(band==1 && v<h/5 && u>=w&&u<b-w) return R::accent;
            if(band==2 && occupied && rib(u,v,b,h,w,reverse)) return R::shell;
            if(band==0 && occupied && (n.programme<2||c%4==0)) {
                if(foot||edge||rib(u,v,b,h,w,false)||rib(u,v,b,h,w,true)) return R::spine;
            }
            return R::empty;
        case Family::underworks: {
            // A full native ceiling/floor and repeated service tunnel arches.
            // Jamb apertures preserve a common horizontal clearance datum.
            if(top||foot) return R::shell;
            if(edge && (v<h/2||v>=h-2*w)) return R::spine;
            const int d=abs_i(2*u-(b-1));
            const int arch=h/5+(h/3)*d*d/(b*b);
            if(abs_i(v-arch)<=w || (n.detail>2&&v==h/4)) return R::accent;
            if(occupied && n.programme<2 && v>=h/2 && v<h/2+w && u<b/4) return R::deck;
            return R::empty;
        }
        case Family::terraces: {
            // Coherent macro silhouette climbs toward the centre; bottom
            // datum remains continuous, the upper silhouette may not float.
            const int shoulder=std::min(c,columns_-1-c);
            const int rise=std::min(levels_-1,shoulder+1+n.inset/2);
            if(r<levels_-1-rise) return R::empty;
            if(foot||top) return R::deck;
            if(edge||middle) return R::shell;
            if(occupied&&n.programme<3&&v>=h/3&&v<h/3+w) return R::glass;
            if(v==h-w-1&&n.detail>2) return R::accent;
            return R::empty;
        }
        case Family::suspension:
            // Paired carrier chords, regular rooted hangers and occupied pods.
            // Band three has open space rather than a decorative solid floor.
            if(band==0) {
                if(top||foot) return R::deck;
                if(edge||rib(u,v,b,h,w,reverse)) return R::shell;
                return R::empty;
            }
            if(c%4==0&&u<2*w) return R::spine;
            if(band==3) return R::empty;
            // Use the carrier group's shared pod choice in both bands; no
            // independently seeded hanging panel can lose its upper hanger.
            if(!lot(c,r-band).occupied && c%4!=0) return R::empty;
            if((u<b/5&&u>=b/5-w) || (u>=4*b/5&&u<4*b/5+w)) return R::spine;
            if(band==2 && u>=b/5 && u<4*b/5) {
                if(top||foot) return R::deck;
                if(u<b/5+w||u>=4*b/5-w) return R::shell;
                if(n.detail>2&&v>=h/3&&v<h/3+w) return R::glass;
            }
            return R::empty;
        }
        return R::empty;
    }
};

} // namespace cybersand::generation::strata_district
