#pragma once
#include "cybersand/layer_wear.hpp"
#include <algorithm>
#include <bit>
#include <cstdint>
#include <cstdlib>
#include <span>
#include <vector>

namespace cybersand {

// Presentation only. One address in the original load-bearing drawing per
// four-cell square. This is independent of painted material, distance to the
// camera and the presence of scenery behind a room. No references into World
// or a frame survive either call.
class LayerOwnership {
public:
    using Tile = LayerWear::Tile;
    using Rect = LayerWear::Rect;
    static constexpr int pitch = 4;
    static constexpr std::uint16_t lost = 65535;
    struct Piece {
        Rect source;                           // unrotated lattice, before motion
        std::span<const std::int32_t> roles;   // 1 = structural
        std::span<const std::uint8_t> rgba;    // fallback for an older presentation
    };
    struct Result {
        std::vector<Rect> bounds, cuts, chips;
        bool changed{};
    };

    void clear() { *this = LayerOwnership{}; }
    [[nodiscard]] bool ready() const { return wide_ != 0; }
    [[nodiscard]] std::size_t byte_count() const { return owner_.size() * 4; }

    [[nodiscard]] bool begin(int w, int h, std::span<const Tile> hard,
                             std::span<const Rect> keep, std::span<const Rect> rooms) {
        clear();
        if (w <= 0 || h <= 0 || w % 64 || h % 64 ||
            static_cast<std::int64_t>(w)*h > 16777216 ||
            hard.size() != static_cast<std::size_t>(w/64)*static_cast<std::size_t>(h/64)) return false;
        for (const auto& room : rooms) if (!inside(room,w,h)) return false;
        wide_ = w/pitch;
        high_ = h/pitch;
        const auto size = static_cast<std::size_t>(wide_)*high_;
        stock_.resize(size);
        anchor_.resize(size, -1);
        owner_.resize(size);
        score_.resize(size);
        moving_.resize(size);
        scars_.resize(size);
        sent_.resize(size);
        std::vector<int> frontier;
        frontier.reserve(size);
        for (int y=0; y<high_; ++y) for (int x=0; x<wide_; ++x) {
            const auto b = index(x,y);
            const auto& tile = hard[static_cast<std::size_t>(y/16)*(wide_/16)+x/16];
            unsigned mask = 0;
            for (int k=0; k<4; ++k)
                mask |= static_cast<unsigned>((tile[(y%16)*4+k] >> ((x%16)*4)) & 15U) << (4*k);
            stock_[b] = static_cast<std::uint16_t>(mask);
            if (std::popcount(mask) >= 4) {
                anchor_[b] = b;
                frontier.push_back(b);
            }
        }
        // Fill unsurveyed trim and connections from the nearest original
        // stock. Never cross an open shaft to reach a particular body.
        std::size_t from = 0;
        for (int d=0; d<24 && from<frontier.size(); ++d) {
            const std::size_t end=frontier.size();
            while (from<end) {
                const int b = frontier[from++];
                const auto grow = [&](int n) {
                    if (anchor_[n] >= 0) return;
                    anchor_[n] = anchor_[b];
                    frontier.push_back(n);
                };
                if (b>=wide_) grow(b-wide_);
                if (b+wide_<static_cast<int>(size)) grow(b+wide_);
                if (b%wide_ != 0) grow(b-1);
                if ((b+1)%wide_ != 0) grow(b+1);
            }
        }
        for (const auto& room : rooms) attach(room);
        for (const auto& r : keep) {
            if (!inside(r,w,h)) { clear(); return false; }
            for (int y=r.y/4; y<(r.y+r.height+3)/4; ++y)
                std::fill_n(anchor_.begin()+index(r.x/4,y), (r.x+r.width+3)/4-r.x/4, kept);
        }
        return true;
    }

    // A hit on the fixed building cannot knock the same piece off twice.
    // The travelling part takes its damage from its actual split lattice.
    void hit(int x, int y, double radius) {
        if (!ready() || !(radius>0.0) || x<0 || y<0 || x>=wide_*4 || y>=high_*4) return;
        const int reach=static_cast<int>(std::min(radius,static_cast<double>(std::max(wide_,high_)*8)))+4;
        for (int by=std::max(0,(y-reach)/4); by<=std::min(high_-1,(y+reach)/4); ++by)
            for (int bx=std::max(0,(x-reach)/4); bx<=std::min(wide_-1,(x+reach)/4); ++bx) {
                const auto b=index(bx,by);
                if (owner_[b] || anchor_[b]==kept || scars_[b]) continue;
                const double dx=bx*4+2-x, dy=by*4+2-y;
                const double r=std::popcount(stock_[b])>=14 ? 0.42*radius : radius;
                if (dx*dx+dy*dy<=r*r) scars_[b]=1;
            }
    }

    // Validate the entire frame first. Slots are transient and belong to the
    // supplied rows alone. A reused body handle does not inherit old paint.
    [[nodiscard]] bool publish(std::span<const Piece> pieces, std::span<std::uint8_t> pixels, Result& out) {
        if (!ready() || pieces.size()>=lost || pixels.size()!=byte_count()) return false;
        for (const auto& row : pieces) {
            const auto& s=row.source;
            if (s.width<=0 || s.height<=0) return false;
            const auto n=static_cast<std::uint64_t>(s.width)*static_cast<std::uint64_t>(s.height);
            if (n>16777216U || (row.roles.empty() ? row.rgba.size()!=n*4 : row.roles.size()!=n)) return false;
        }
        out.cuts.clear(); out.chips.clear(); out.changed=false;
        out.bounds.assign(pieces.size(), {wide_,high_,0,0});
        std::fill(score_.begin(),score_.end(),0);
        std::fill(moving_.begin(),moving_.end(),0);
        for (std::size_t i=0; i<pieces.size(); ++i) claim(pieces[i],static_cast<std::uint16_t>(i+1));
        for (int y=0; y<high_; ++y) {
            int run=-1;
            for (int x=0; x<wide_; ++x) {
                const int b=index(x,y), orig=anchor_[b];
                const std::uint16_t before=owner_[b];
                std::uint16_t slot=orig<0 ? 0 : fixing_owner(orig);
                if (scars_[b] || before==lost || (before!=0 && slot==0)) slot=lost;
                const bool leaves = !before && slot;
                if (leaves && run<0) run=x;
                if (run>=0 && !leaves) {
                    out.cuts.push_back({run*4,y*4,(x-run)*4,4});
                    run=-1;
                }
                if (slot==lost && before==0 && scars_[b]==1) {
                    const int tile=index(x&~1,y&~1);
                    if (!sent_[tile]) { sent_[tile]=1; out.chips.push_back({(x&~1)*4,(y&~1)*4,8,8}); }
                }
                if (slot!=before) out.changed=true;
                owner_[b]=slot;
                pixels[4*b]=static_cast<std::uint8_t>(slot&255);
                pixels[4*b+1]=0;
                pixels[4*b+2]=static_cast<std::uint8_t>(slot>>8);
                pixels[4*b+3]=255;
                if (slot && slot!=lost) {
                    auto& box=out.bounds[slot-1];
                    box.x=std::min(box.x,x); box.y=std::min(box.y,y);
                    box.width=std::max(box.width,x+1); box.height=y+1;
                }
            }
            if (run>=0) out.cuts.push_back({run*4,y*4,(wide_-run)*4,4});
        }
        for (auto& box : out.bounds) {
            if (box.width==0) { box={}; continue; }
            box={(box.x*4),(box.y*4),(box.width-box.x)*4,(box.height-box.y)*4};
        }
        return true;
    }

private:
    static constexpr int kept = -2;
    int wide_{}, high_{};
    std::vector<int> anchor_;
    std::vector<std::uint16_t> stock_, moving_, owner_;
    std::vector<std::uint8_t> score_, scars_, sent_;

    [[nodiscard]] int index(int x, int y) const { return y*wide_+x; }
    [[nodiscard]] static bool inside(const Rect& r, int w, int h) {
        return r.width>0 && r.height>0 && r.x>=0 && r.y>=0 &&
            r.x<=w-r.width && r.y<=h-r.height;
    }

    // Look just outside the room before looking inside it. A loose shutter
    // hanging in the middle of a bay does not own the wall behind it.
    int deck(int x0, int x1, int edge, int direction) const {
        const int span=x1-x0;
        int best=-1, value=0;
        for (int delta=-3; delta<=4; ++delta) {
            const int y=edge+direction*delta;
            if (y<0 || y>=high_) continue;
            int coverage=0;
            for (int x=x0; x<x1; ++x)
                coverage += std::popcount(stock_[index(x,y)])>=6 ? 1 : 0;
            if (coverage*2<span) continue;
            const int score=coverage*24-span*(std::abs(delta)+(delta<0 ? 3 : 0));
            if (score>value) { best=y; value=score; }
        }
        return best;
    }

    void attach(const Rect& r) {
        // A tall riser bridges floors. It stays addressed to the nearby
        // frame along its length, never all to one end of the tower.
        if (r.height>2*r.width || r.height>224) return;
        const int left=(r.x+1)/4, right=(r.x+r.width+1)/4;
        const int top=(r.y+1)/4, foot=(r.y+r.height+1)/4;
        if (left>=right || top>=foot) return;
        const int floor=deck(left,right,foot,1);
        const int ceiling=deck(left,right,top-1,-1);
        if (ceiling<0 && floor<0) return;
        for (int x=left; x<right; ++x) {
            // An opening or partition at one column must not detach every
            // fitting in a neighbouring wing. Use the nearest sill fixing
            // within this very bay; split the addresses across the width.
            const auto fixing=[&](int row) {
                if (row<0) return -1;
                for (int d=0; d<=4; ++d) {
                    for (int xx : {x-d,x+d}) {
                        if (xx>=left && xx<right && std::popcount(stock_[index(xx,row)])>=4)
                            return index(xx,row);
                    }
                }
                return -1;
            };
            int low=fixing(floor), high=fixing(ceiling);
            if (low<0 && high<0) continue;
            if (low<0) low=high;
            if (high<0) high=low;
            // Cable trays at the head of a bay follow its lintel. The
            // interior, fixtures and wainscot follow the deck. A short
            // horizontal manifold is one continuous run across sections.
            const int seam = r.height<56 ? top : top+std::min(5,(foot-top)/4);
            for (int y=top; y<foot; ++y)
                anchor_[index(x,y)]=y<seam ? high : low;
        }
    }

    // A four-cell fixing can straddle a torn joint. Both lips move but
    // neither fragment owns half of the original area if the middle has
    // turned to chips. Resolve that one address from the two neighbouring
    // majorities only when one of them also owns stock *inside* the joint.
    // Never chain across gaps, a surviving wing or a protected lining.
    [[nodiscard]] std::uint16_t fixing_owner(int b) const {
        const auto candidate=moving_[b];
        if (!candidate || score_[b]*2 >= std::popcount(stock_[b])) return candidate;
        const auto split=[&](int step) {
            const int l=b-step, r=b+step;
            return moving_[l] && moving_[r] && moving_[l]!=moving_[r] &&
                (candidate==moving_[l] || candidate==moving_[r]) &&
                score_[l]*2>=std::popcount(stock_[l]) && score_[r]*2>=std::popcount(stock_[r]);
        };
        const int x=b%wide_;
        if (x>0 && x+1<wide_ && split(1)) return candidate;
        if (b>=wide_ && b+wide_<wide_*high_ && split(wide_)) return candidate;
        return 0;
    }

    void claim(const Piece& piece, std::uint16_t slot) {
        const auto& r=piece.source;
        // Source bounds can extend past the edge of the drawing for stock
        // added after release. Clip before any signed coordinate arithmetic.
        if (r.x>=wide_*4 || r.y>=high_*4 || r.x<=-r.width || r.y<=-r.height) return;
        const int right=std::min(wide_*4,r.x+r.width);
        const int bottom=std::min(high_*4,r.y+r.height);
        for (int by=std::max(0,r.y)/4; by*4<bottom; ++by) {
            const int start=std::max(by*4,r.y), end=std::min(by*4+4,bottom);
            for (int bx=std::max(0,r.x)/4; bx*4<right; ++bx) {
                const int b=index(bx,by);
                const auto fixed=stock_[b];
                if (!fixed || score_[b]>=std::popcount(fixed)) continue;
                const int first=std::max(bx*4,r.x), last=std::min(bx*4+4,right);
                std::uint8_t count=0;
                for (int y=start; y<end; ++y) {
                    auto i=static_cast<std::size_t>((y-r.y)*r.width+first-r.x);
                    for (int x=first; x<last; ++x, ++i) {
                        if (!(fixed & (1U<<((y%4)*4+x%4)))) continue;
                        const bool attached=piece.roles.empty() ?
                            (piece.rgba[i*4] || piece.rgba[i*4+2]) : piece.roles[i]==1;
                        if (attached) ++count;
                    }
                }
                if (count>score_[b]) {
                    score_[b]=count; moving_[b]=slot;
                }
            }
        }
    }
};

}  // namespace cybersand
