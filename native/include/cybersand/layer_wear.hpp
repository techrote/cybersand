#pragma once
#include "cybersand/material.hpp"
#include <algorithm>
#include <array>
#include <bit>
#include <cstdint>
#include <span>
#include <utility>
#include <vector>

// How a drawn layer behind the play World wears when the play World breaks.
//
// A back wall has no cells in the World and no weight. It holds on to the structure that was
// drawn in front of and around it. In blocks of 8 by 8 cells, every piece of wall knows how
// far it is, through wall, from the nearest structure as drawn. Once the nearest that still
// stands is clearly farther than that, the piece comes off. What was never near any structure
// is scenery and stays; so does whatever its author marked to be kept, and a wall with nothing
// drawn behind it, which would leave a hole into nowhere. A blow takes wall
// off directly. Edges come out ragged, and only so many blocks come off at a step, so a wall
// goes down with its building instead of blinking out.
//
// What covers a wall does not carry it. Behind a facade, or in solid ground, a wall holds on to the
// frame around that cover: so a hole blown in a facade opens onto the room, and the room goes only
// when what stood around it does. A blow that has to go through the cover first takes less wall.
//
// Values only: it reads one bit a cell for what stands, and gives back the cells of the layer
// that changed and the pieces that came off. It never touches the World or the document.
namespace cybersand {

class LayerWear {
public:
    static constexpr std::uint32_t kBlock = 8;
    static constexpr std::uint8_t kReach = 48;   // Blocks from any structure; beyond it is scenery.
    static constexpr std::uint8_t kFar = 255;
    using Tile = std::array<std::uint64_t, 64>;  // Hard cells of 64 by 64, a row a word.
    struct Rect { std::int32_t x{}, y{}, width{}, height{}; };
    struct Flight {
        std::uint16_t material{}; // Most of the nonempty painted area, for its broken edge.
        std::uint32_t drop{};    // Visual clearance to a standing ledge below, in cells.
    };
    struct Change {
        std::int32_t stride = 2;
        std::vector<Rect> patches;       // One row of blocks each.
        std::vector<std::uint8_t> cells; // RG8 or RGBA8 matching the original publication.
        std::vector<Rect> pieces;        // What came off, in cells.
        std::vector<Flight> flights;     // One visual cue per piece, sampled only on release.
        bool more{};                     // Some of what has let go is still to come off.
    };

    // Both planes cover the same canvas, whose sides are multiples of 64. `layer` has two
    // bytes a cell, the first the material; `drawn` is what stood when it was drawn. `behind`
    // are the layers farther off, as `layer`; without any, nothing is asked of them.
    [[nodiscard]] bool begin(std::uint32_t width, std::uint32_t height, std::span<const Tile> drawn,
                             std::span<const std::uint8_t> layer, std::span<const Rect> keep,
                             std::span<const std::span<const std::uint8_t>> behind = {}) {
        clear();
        if (width == 0 || height == 0 || width % 64U != 0 || height % 64U != 0 ||
            drawn.size() != static_cast<std::size_t>(width / 64U) * (height / 64U) ||
            layer.empty()) return false;
        const auto pixels = static_cast<std::size_t>(width) * height;
        const auto valid = [pixels](const auto& plane) {
            return plane.size() == pixels * 2U || plane.size() == pixels * 4U;
        };
        if (!valid(layer)) return false;
        for (const auto& far : behind) if (!valid(far)) return false;
        stride_ = layer.size() / pixels;
        const auto filled = [pixels](const auto& plane, std::size_t cell) {
            if (plane.size() == pixels * 2U) return plane[cell*2U] != 0;
            return plane[cell*4U] != 0 || plane[cell*4U+2U] != 0;
        };
        width_ = width; height_ = height; wide_ = width / kBlock; high_ = height / kBlock;
        layer_.assign(layer.begin(), layer.end());
        drawn_.assign(drawn.begin(), drawn.end()); stands_ = drawn_;
        const auto n = static_cast<std::size_t>(wide_) * high_;
        wall_.assign(n, 0U); bearing_.assign(n, 0U); holds_.assign(n, 0U); gone_.assign(n, 0U); first_.assign(n, kFar);
        for (std::uint32_t by = 0; by < high_; ++by) for (std::uint32_t bx = 0; bx < wide_; ++bx) {
            const auto b = at(bx, by);
            std::uint32_t cells = 0, backed = 0, facing = 0;
            for (std::uint32_t y = 0; y < kBlock; ++y) for (std::uint32_t x = 0; x < kBlock; ++x) {
                const auto from = ((static_cast<std::size_t>(by) * kBlock + y) * width_ + bx * kBlock + x);
                cells += filled(layer, from);
                backed += std::any_of(behind.begin(), behind.end(), [&](const auto& far) { return filled(far, from); });
                facing += behind.size() >= 2U && filled(behind.front(), from);
            }
            // A few painted pixels can be the end of a lamp or a railing. If
            // their parent lets go they must not remain as luminous pinholes.
            // Six cells still distinguish load-bearing Play from a thin mark.
            wall_[b] = cells != 0U;
            // A sign in the middle of a rear wall need not touch a Play
            // beam directly. Trace its fixings through that wall, never
            // through the far vista. Empty facing blocks emit no pieces.
            if (cells == 0U && facing >= 6U) wall_[b] = kFacing;
            if (!behind.empty() && backed < 48U) wall_[b] |= kKept;
            bearing_[b] = static_cast<std::uint8_t>(count(drawn_, bx, by));
            holds_[b] = bearing_[b] >= 6U;
        }
        for (const auto& r : keep)
            for (auto y = std::max(0, r.y) / 8; y < static_cast<std::int32_t>(high_) && y * 8 < r.y + r.height; ++y)
                for (auto x = std::max(0, r.x) / 8; x < static_cast<std::int32_t>(wide_) && x * 8 < r.x + r.width; ++x)
                    wall_[at(static_cast<std::uint32_t>(x), static_cast<std::uint32_t>(y))] |= kKept;
        covered_.assign(n, 0U);
        for (std::uint32_t by = 0; by < high_; ++by) for (std::uint32_t bx = 0; bx < wide_; ++bx) {
            bool full = true;
            for (std::uint32_t y = by - std::min(by, 1U); full && y <= std::min(high_ - 1U, by + 1U); ++y)
                for (std::uint32_t x = bx - std::min(bx, 1U); full && x <= std::min(wide_ - 1U, bx + 1U); ++x) full = bearing_[at(x, y)] >= 60U;
            covered_[at(bx, by)] = full;
        }
        const auto holds = holds_;
        for (std::size_t b = 0; b < n; ++b) if (covered_[b] != 0U) holds_[b] = 0U;
        spread(first_);
        holds_ = holds;
        return true;
    }
    void clear() { *this = LayerWear{}; }
    [[nodiscard]] bool ready() const noexcept { return width_ != 0; }

    // Takes off the wall within `radius` cells at the next step.
    void hit(std::int64_t x, std::int64_t y, float radius) { if (ready() && radius > 0.F && hits_.size() < 256U) hits_.push_back({x, y, radius}); }

    // `now` is what stands at this moment. At most `most` blocks come off.
    [[nodiscard]] const Change& step(std::span<const Tile> now, std::uint32_t most) {
        change_.patches.clear(); change_.cells.clear(); change_.pieces.clear(); change_.flights.clear();
        if (!ready() || now.size() != stands_.size()) { change_.more = false; return change_; }
        bool moved = change_.more || !hits_.empty();
        change_.more = false;
        for (std::size_t t = 0; t < now.size(); ++t) if (now[t] != stands_[t]) {
            stands_[t] = now[t];
            const auto tx = static_cast<std::uint32_t>(t % (width_ / 64U)) * 8U, ty = static_cast<std::uint32_t>(t / (width_ / 64U)) * 8U;
            for (std::uint32_t y = ty; y < ty + 8U; ++y) for (std::uint32_t x = tx; x < tx + 8U; ++x) {
                const auto b = at(x, y);
                if (bearing_[b] < 6U) continue;
                // Only what is left of the drawing bears: rubble that came to lie there does not.
                const auto still = count_both(x, y) * 2U >= bearing_[b];
                if (still != (holds_[b] != 0U)) { holds_[b] = still; moved = true; }
            }
        }
        if (!moved) return change_;
        fresh_.clear();
        const auto take = [&](std::size_t b) { gone_[b] = kFresh; fresh_.push_back(static_cast<std::uint32_t>(b)); };
        for (const auto& h : hits_) {
            const auto reach = static_cast<std::int64_t>(h.radius) + 8;
            for (auto y = std::max<std::int64_t>(0, (h.y - reach) / 8); y <= std::min<std::int64_t>(high_ - 1, (h.y + reach) / 8); ++y)
                for (auto x = std::max<std::int64_t>(0, (h.x - reach) / 8); x <= std::min<std::int64_t>(wide_ - 1, (h.x + reach) / 8); ++x) {
                    const auto b = at(static_cast<std::uint32_t>(x), static_cast<std::uint32_t>(y));
                    const auto dx = static_cast<float>(x * 8 + 4 - h.x), dy = static_cast<float>(y * 8 + 4 - h.y);
                    const auto reach_here = covered_[b] != 0U ? h.radius * 0.4F : h.radius;
                    if (dx * dx + dy * dy <= reach_here * reach_here && may_go(b)) take(b);
                }
        }
        hits_.clear();
        now_.assign(first_.size(), kFar);
        spread(now_);
        // The unsupported part peels up from the foot of each bay. Offset neighbouring
        // bays and roughen each front without punching random holes through whole floors.
        ring_.clear();
        for (std::size_t b = 0; b < first_.size(); ++b) if (may_go(b) && now_[b] > limit(b)) ring_.push_back(static_cast<std::uint32_t>(b));
        const auto room = most > fresh_.size() ? most - fresh_.size() : 0U;
        if (ring_.size() > room) {
            const auto turn_of = [&](std::uint32_t b) {
                const auto x = b % wide_, y = b / wide_;
                const auto front = high_ - y + mix(x / 9U, 113U) % 12U + mix(x / 3U, y / 3U) % 4U;
                return std::pair{front, b};
            };
            std::nth_element(ring_.begin(), ring_.begin() + static_cast<std::ptrdiff_t>(room), ring_.end(), [&](auto a, auto b) { return turn_of(a) < turn_of(b); });
            ring_.resize(room); change_.more = true;
        }
        for (const auto b : ring_) take(b);
        report();
        return change_;
    }
    [[nodiscard]] std::size_t gone() const noexcept { return static_cast<std::size_t>(std::count_if(gone_.begin(), gone_.end(), [](auto g) { return g != 0U; })); }

private:
    static constexpr std::uint8_t kKept = 2, kFresh = 2, kFacing = 4;
    struct Hit { std::int64_t x{}, y{}; float radius{}; };

    [[nodiscard]] std::size_t at(std::uint32_t bx, std::uint32_t by) const noexcept { return static_cast<std::size_t>(by) * wide_ + bx; }
    [[nodiscard]] static std::uint32_t mix(std::uint32_t a, std::uint32_t b) noexcept {
        auto h = a * 0x9e3779b1U ^ b * 0x85ebca77U; h ^= h >> 15; h *= 0x2c1b3c6dU; return h ^ (h >> 13);
    }
    [[nodiscard]] std::uint32_t bits(const std::vector<Tile>& tiles, std::uint32_t bx, std::uint32_t y) const noexcept {
        return static_cast<std::uint32_t>(tiles[static_cast<std::size_t>(y / 64U) * (width_ / 64U) + bx / 8U][y % 64U] >> (bx % 8U * 8U)) & 255U;
    }
    [[nodiscard]] std::uint32_t count(const std::vector<Tile>& tiles, std::uint32_t bx, std::uint32_t by) const noexcept {
        std::uint32_t n = 0;
        for (std::uint32_t y = by * 8U; y < by * 8U + 8U; ++y) n += static_cast<std::uint32_t>(std::popcount(bits(tiles, bx, y)));
        return n;
    }
    [[nodiscard]] std::uint32_t count_both(std::uint32_t bx, std::uint32_t by) const noexcept {
        std::uint32_t n = 0;
        for (std::uint32_t y = by * 8U; y < by * 8U + 8U; ++y) n += static_cast<std::uint32_t>(std::popcount(bits(drawn_, bx, y) & bits(stands_, bx, y)));
        return n;
    }
    [[nodiscard]] bool may_go(std::size_t b) const noexcept { return wall_[b] == 1U && gone_[b] == 0U && first_[b] != kFar; }
    // A block or two farther than drawn, a little more for the middle of a hall, and never the
    // same for two neighbours. So a wall left with only the ground under it keeps a low stump.
    [[nodiscard]] std::uint32_t limit(std::size_t b) const noexcept {
        const auto x = static_cast<std::uint32_t>(b % wide_), y = static_cast<std::uint32_t>(b / wide_);
        return first_[b] + first_[b] / 8U + 1U + (mix(x / 2U, y / 2U) & 1U) * (mix(x, y + 7919U) & 1U);
    }
    // Steps through wall from whatever holds. What holds without a wall behind it counts too:
    // a wall begins at the edge of its frame.
    void spread(std::vector<std::uint8_t>& out) {
        ring_.clear();
        for (std::size_t b = 0; b < holds_.size(); ++b) if (holds_[b] != 0U) { out[b] = 0U; ring_.push_back(static_cast<std::uint32_t>(b)); }
        for (std::size_t k = 0; k < ring_.size(); ++k) {
            const auto b = ring_[k]; const auto next = static_cast<std::uint8_t>(out[b] + 1U);
            if (next > kReach) continue;
            const auto x = b % wide_, y = b / wide_;
            const auto visit = [&](std::uint32_t q) {
                if (out[q] != kFar || (wall_[q] & (1U | kFacing)) == 0U || gone_[q] != 0U) return;
                out[q] = next; ring_.push_back(q);
            };
            if (x > 0U) visit(b - 1U);
            if (x + 1U < wide_) visit(b + 1U);
            if (y > 0U) visit(b - wide_);
            if (y + 1U < high_) visit(b + wide_);
        }
    }
    // A gap keeps a few cells of what stands beside it, more here and less there.
    [[nodiscard]] bool fringe(std::uint32_t bx, std::uint32_t by, std::uint32_t x, std::uint32_t y) const noexcept {
        const auto wall = [&](std::uint32_t qx, std::uint32_t qy) { const auto q = at(qx, qy); return (wall_[q] & 1U) != 0U && gone_[q] == 0U; };
        const auto jag = [](std::uint32_t along, std::uint32_t line) { return (mix(along / 2U, line) & 3U) + (mix(along / 5U, line + 31U) & 3U); };
        const auto cx = bx * 8U + x, cy = by * 8U + y;
        return (bx > 0U && wall(bx - 1U, by) && x < jag(cy, bx * 4U)) || (bx + 1U < wide_ && wall(bx + 1U, by) && 7U - x < jag(cy, bx * 4U + 1U)) ||
            (by > 0U && wall(bx, by - 1U) && y < jag(cx, by * 4U + 2U)) || (by + 1U < high_ && wall(bx, by + 1U) && 7U - y < jag(cx, by * 4U + 3U));
    }
    [[nodiscard]] Flight flight(std::uint32_t x, std::uint32_t y, std::uint32_t w, std::uint32_t h) const noexcept {
        std::array<std::uint16_t, kMaterialDefinitions.size()> area{};
        std::uint16_t material = 0;
        for (auto j = y * kBlock; j < (y + h) * kBlock; ++j) for (auto i = x * kBlock; i < (x + w) * kBlock; ++i) {
            const auto cell = (static_cast<std::size_t>(j) * width_ + i) * stride_;
            const auto m = static_cast<std::uint16_t>(layer_[cell] | (stride_ == 4U ? layer_[cell+2U] << 8U : 0));
            if (m != 0U && m < area.size() && ++area[m] > area[material]) material = m;
        }
        // This only times the visual impact. Look down the middle of the original
        // patch for a shelf wide enough to catch it, ignoring narrow uprights.
        const auto mid = x + w / 2U, base = (y + h) * kBlock;
        for (auto row = y + h; row < high_; ++row) {
            if (!holds_[at(mid, row)]) continue;
            for (auto j = row * kBlock; j < (row + 1U) * kBlock; ++j) {
                const auto solid = [&](std::uint32_t column) {
                    return std::popcount(bits(drawn_, column, j) & bits(stands_, column, j)) >= 6;
                };
                if (solid(mid) && ((mid > 0U && solid(mid - 1U)) || (mid + 1U < wide_ && solid(mid + 1U))))
                    return {material, j - base};
            }
        }
        return {material, height_ - base};
    }
    void report() {
        // The new gaps, and the old ones beside them, whose edges have moved on.
        redraw_.clear();
        const auto again = [&](std::size_t b) { redraw_.push_back(static_cast<std::uint32_t>(b)); };
        for (const auto b : fresh_) {
            again(b);
            const auto x = b % wide_, y = b / wide_;
            if (x > 0U && gone_[b - 1U] != 0U) again(b - 1U);
            if (x + 1U < wide_ && gone_[b + 1U] != 0U) again(b + 1U);
            if (y > 0U && gone_[b - wide_] != 0U) again(b - wide_);
            if (y + 1U < high_ && gone_[b + wide_] != 0U) again(b + wide_);
        }
        std::sort(redraw_.begin(), redraw_.end()); redraw_.erase(std::unique(redraw_.begin(), redraw_.end()), redraw_.end());
        for (std::size_t i = 0; i < redraw_.size();) {
            const auto first = redraw_[i]; std::uint32_t n = 1;
            while (i + n < redraw_.size() && redraw_[i + n] == first + n && (first + n) % wide_ != 0U) ++n;
            i += n;
            const auto bx = first % wide_, by = first / wide_;
            change_.stride = static_cast<std::int32_t>(stride_);
            change_.patches.push_back({static_cast<std::int32_t>(bx * 8U), static_cast<std::int32_t>(by * 8U), static_cast<std::int32_t>(n * 8U), 8});
            for (std::uint32_t y = 0; y < 8U; ++y) for (std::uint32_t x = 0; x < n * 8U; ++x) {
                const auto from = ((static_cast<std::size_t>(by) * 8U + y) * width_ + bx * 8U + x) * stride_;
                const bool stays = fringe(bx + x / 8U, by, x % 8U, y);
                for (std::size_t c = 0; c < stride_; ++c)
                    change_.cells.push_back(stays ? layer_[from+c] : std::uint8_t{0});
            }
        }
        // Keep adjacent paint, rails and windows together in panels of up to
        // six by four blocks. A short row naturally produces smaller chips.
        std::sort(fresh_.begin(), fresh_.end());
        for (const auto b : fresh_) {
            if (gone_[b] != kFresh) continue;
            const auto x = b % wide_, y = b / wide_; const auto h = mix(x, y);
            std::uint32_t w = 1, t = 1;
            const auto free = [&](std::uint32_t qx, std::uint32_t qy) { return qx < wide_ && qy < high_ && gone_[at(qx, qy)] == kFresh; };
            while (w < 3U + (h & 3U) && free(x + w, y)) ++w;
            for (bool all = true; all && t < 2U + ((h >> 4) % 3U);) {
                for (std::uint32_t k = 0; k < w; ++k) all = all && free(x + k, y + t);
                if (all) ++t;
            }
            for (std::uint32_t j = 0; j < t; ++j) for (std::uint32_t k = 0; k < w; ++k) gone_[at(x + k, y + j)] = 1U;
            change_.pieces.push_back({static_cast<std::int32_t>(x * 8U), static_cast<std::int32_t>(y * 8U), static_cast<std::int32_t>(w * 8U), static_cast<std::int32_t>(t * 8U)});
            change_.flights.push_back(flight(x, y, w, t));
        }
    }

    std::uint32_t width_{}, height_{}, wide_{}, high_{};
    std::size_t stride_ = 2;
    std::vector<std::uint8_t> layer_, wall_, bearing_, holds_, gone_, first_, now_, covered_;
    std::vector<Tile> drawn_, stands_;
    std::vector<std::uint32_t> ring_, fresh_, redraw_;
    std::vector<Hit> hits_;
    Change change_;
};

} // namespace cybersand
