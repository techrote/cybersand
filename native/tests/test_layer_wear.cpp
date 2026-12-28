#include "cybersand/layer_ownership.hpp"
// Back walls that go down with what they were drawn around, and nothing else that does.
#include "cybersand/layer_wear.hpp"
#include <cstdio>
#include <functional>

using namespace cybersand;
namespace {
int checks = 0, failures = 0;
#define CHECK(x) do { ++checks; if (!(x)) { ++failures; std::printf("FAIL %d: %s\n", __LINE__, #x); } } while (false)
constexpr std::uint32_t W = 512, H = 256;
struct Scene {
    std::vector<LayerWear::Tile> tiles = std::vector<LayerWear::Tile>(W / 64U * H / 64U);
    std::vector<std::uint8_t> layer = std::vector<std::uint8_t>(W * H * 2U);
    void solid(std::uint32_t x, std::uint32_t y, std::uint32_t w, std::uint32_t h, bool on = true) {
        for (auto j = y; j < y + h; ++j) for (auto i = x; i < x + w; ++i) {
            auto& row = tiles[j / 64U * (W / 64U) + i / 64U][j % 64U]; const auto bit = std::uint64_t{1} << (i % 64U);
            row = on ? row | bit : row & ~bit;
        }
    }
    void wall(std::uint32_t x, std::uint32_t y, std::uint32_t w, std::uint32_t h, std::uint8_t m = 43) {
        for (auto j = y; j < y + h; ++j) for (auto i = x; i < x + w; ++i) { layer[(j * W + i) * 2U] = m; layer[(j * W + i) * 2U + 1U] = 7; }
    }
};
// Two houses with a back wall each, and a hill far behind that belongs to nobody.
Scene town() {
    Scene s;
    for (const std::uint32_t x : {40U, 200U}) { s.solid(x, 60, 8, 180); s.solid(x + 88U, 60, 8, 180); s.solid(x, 60, 96, 8); s.solid(x, 144, 96, 8); s.wall(x + 8U, 68, 80, 172); }
    s.solid(0, 240, 320, 16);
    s.wall(400, 40, 100, 100, 41);
    return s;
}
struct Seen { std::vector<std::uint8_t> layer; std::size_t pieces = 0, steps = 0; };
void apply(Seen& seen, const LayerWear::Change& c) {
    CHECK(c.pieces.size() == c.flights.size());
    std::size_t from = 0;
    for (const auto& p : c.patches) for (std::int32_t y = 0; y < p.height; ++y) for (std::int32_t x = 0; x < p.width * 2; ++x)
        seen.layer[(static_cast<std::size_t>(p.y + y) * W + static_cast<std::size_t>(p.x)) * 2U + static_cast<std::size_t>(x)] = c.cells[from++];
    CHECK(from == c.cells.size());
    seen.pieces += c.pieces.size(); ++seen.steps;
}
std::size_t left(const Seen& s, std::uint32_t x, std::uint32_t y, std::uint32_t w, std::uint32_t h) {
    std::size_t n = 0; for (auto j = y; j < y + h; ++j) for (auto i = x; i < x + w; ++i) n += s.layer[(j * W + i) * 2U] != 0U; return n;
}
}

int main() {
    const auto drawn = town();
    { // Untouched, nothing happens, however often it is asked.
        LayerWear wear; CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, {}));
        for (int i = 0; i < 5; ++i) CHECK(wear.step(drawn.tiles, 100U).patches.empty());
        CHECK(wear.gone() == 0U);
    }
    { // One house goes, and its wall with it. The other house and the hill keep theirs.
        LayerWear wear; CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, {})); Seen seen{drawn.layer};
        auto now = drawn; now.solid(40, 60, 96, 180, false);
        std::size_t rounds = 0; bool more = true;
        while (more && rounds < 200U) { const auto& c = wear.step(now.tiles, 24U); std::size_t area = 0; for (const auto& p : c.pieces) area += static_cast<std::size_t>(p.width * p.height); CHECK(area <= 24U * 64U); more = c.more; apply(seen, c); ++rounds; }
        CHECK(rounds > 3U);                                      // A bit at a time.
        CHECK(left(seen, 48, 68, 80, 108) == 0U);
        CHECK(left(seen, 48, 68, 80, 172) < 80U * 172U / 3U);    // A stump along the ground may stay.
        CHECK(left(seen, 208, 68, 80, 172) == 80U * 172U);
        CHECK(left(seen, 400, 40, 100, 100) == 100U * 100U);
        CHECK(seen.pieces > 10U);
        CHECK(wear.step(now.tiles, 24U).patches.empty());        // And then it is over.
    }
    { // A floor lost takes the wall along it, not the whole house's.
        LayerWear wear; CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, {})); Seen seen{drawn.layer};
        auto now = drawn; now.solid(48, 144, 80, 8, false);
        for (int i = 0; i < 20; ++i) apply(seen, wear.step(now.tiles, 64U));
        const auto kept = left(seen, 48, 68, 80, 172);
        CHECK(kept < 80U * 172U && kept > 80U * 172U / 2U);
    }
    { // What its author keeps stays, and so do its neighbours that hold on to it no longer than they must.
        LayerWear wear; const std::array<LayerWear::Rect, 1> keep{{{48, 68, 80, 40}}};
        CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, keep)); Seen seen{drawn.layer};
        auto now = drawn; now.solid(40, 60, 96, 180, false);
        for (int i = 0; i < 60; ++i) apply(seen, wear.step(now.tiles, 64U));
        CHECK(left(seen, 48, 72, 80, 32) == 80U * 32U);
        CHECK(left(seen, 48, 120, 80, 56) == 0U);
    }
    { // A blow takes off what it reaches, with a ragged edge, and not the hill.
        LayerWear wear; CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, {})); Seen seen{drawn.layer};
        wear.hit(248, 110, 20.F); wear.hit(450, 90, 20.F);
        apply(seen, wear.step(drawn.tiles, 64U));
        const auto lost = 80U * 172U - left(seen, 208, 68, 80, 172);
        CHECK(lost > 500U && lost < 1600U);
        CHECK(left(seen, 400, 40, 100, 100) == 100U * 100U);
        std::size_t rough = 0; // Edge cells that are not on a block line.
        for (std::uint32_t y = 70; y < 160; ++y) for (std::uint32_t x = 209; x < 287; ++x) rough += (seen.layer[(y * W + x) * 2U] != 0U) != (seen.layer[(y * W + x + 1U) * 2U] != 0U) && (x + 1U) % 8U != 0U;
        CHECK(rough > 12U);
    }
    { // Nothing drawn behind: the wall stays, except where there is something to see.
        LayerWear wear; auto far = std::vector<std::uint8_t>(W * H * 2U);
        for (std::uint32_t y = 0; y < 100; ++y) for (std::uint32_t x = 0; x < W; ++x) far[(y * W + x) * 2U] = 9;
        const std::array<std::span<const std::uint8_t>, 1> behind{far};
        CHECK(wear.begin(W, H, drawn.tiles, drawn.layer, {}, behind)); Seen seen{drawn.layer};
        auto now = drawn; now.solid(40, 60, 96, 180, false);
        for (int i = 0; i < 60; ++i) apply(seen, wear.step(now.tiles, 64U));
        CHECK(left(seen, 48, 72, 80, 14) == 0U);
        CHECK(left(seen, 48, 104, 80, 136) == 80U * 136U);
        const std::array<std::span<const std::uint8_t>, 1> wrong{std::span<const std::uint8_t>(far).first(10)};
        CHECK(!wear.begin(W, H, drawn.tiles, drawn.layer, {}, wrong));
    }
    { // A facade hides a room; it does not hold it up. A hole in it opens onto the room, and the room goes with the house.
        auto fronted = drawn; fronted.solid(200, 60, 96, 180);
        LayerWear wear; CHECK(wear.begin(W, H, fronted.tiles, fronted.layer, {})); Seen seen{fronted.layer};
        auto now = fronted; now.solid(224, 110, 48, 48, false);
        wear.hit(248, 134, 24.F);
        for (int i = 0; i < 40; ++i) apply(seen, wear.step(now.tiles, 64U));
        CHECK(left(seen, 224, 110, 48, 48) > 48U * 48U * 6U / 10U);
        CHECK(left(seen, 224, 110, 48, 48) < 48U * 48U);         // The blow still marks it.
        now.solid(200, 60, 96, 180, false);
        for (int i = 0; i < 200; ++i) apply(seen, wear.step(now.tiles, 64U));
        CHECK(left(seen, 208, 68, 80, 80) == 0U);
    }
    { // A glass panel falls as a whole, with an estimate for the landing on
      // the shelf. Removing the shelf changes that cue, never the play cells.
        auto house = drawn;
        house.wall(56, 80, 16, 16, 71);
        for (bool shelf : {true, false}) {
            LayerWear wear; CHECK(wear.begin(W, H, house.tiles, house.layer, {}));
            auto now = house;
            if (!shelf) now.solid(48, 144, 80, 8, false);
            const auto play = now.tiles;
            wear.hit(64, 88, 7.F);
            const auto& c = wear.step(now.tiles, 4U);
            CHECK(c.pieces.size() == 1U && c.flights.size() == 1U);
            if (!c.pieces.empty() && !c.flights.empty()) {
                CHECK(c.pieces[0].width == 16 && c.pieces[0].height == 16);
                CHECK(c.flights[0].material == 71U && c.flights[0].drop == (shelf ? 48U : 144U));
            }
            CHECK(now.tiles == play);
        }
    }
    { // The last few pixels of a pendant lamp are decoration too.
        auto hall = drawn;
        hall.wall(48, 68, 80, 172, 0);
        hall.wall(49, 80, 2, 1, 79);
        LayerWear wear; CHECK(wear.begin(W, H, hall.tiles, hall.layer, {}));
        auto now = hall; now.solid(40, 60, 96, 180, false);
        Seen seen{hall.layer};
        apply(seen, wear.step(now.tiles, 24U));
        CHECK(left(seen, 49, 80, 2, 1) == 0U);
    }
    { // A sign attaches through the masonry plane. The vista alone
      // does not turn a remote drawing into a breakable wall.
        auto sign = drawn;
        sign.wall(48, 68, 80, 172, 0);
        sign.wall(80, 96, 16, 8, 77);
        sign.wall(344, 96, 16, 8, 77);
        const auto sky = std::vector<std::uint8_t>(W * H * 2U, 40);
        const std::array<std::span<const std::uint8_t>, 2> behind{drawn.layer, sky};
        LayerWear wear; CHECK(wear.begin(W, H, sign.tiles, sign.layer, {}, behind));
        auto now = sign; now.solid(0, 0, W, H, false);
        Seen seen{sign.layer};
        apply(seen, wear.step(now.tiles, 1000U));
        CHECK(left(seen, 80, 96, 16, 8) == 0U);
        CHECK(left(seen, 344, 96, 16, 8) == 128U);
    }
    { // Refused rather than misread.
        LayerWear wear; CHECK(!wear.begin(W, H, drawn.tiles, std::span(drawn.layer).first(100), {})); CHECK(!wear.ready());
        CHECK(!wear.begin(500, H, drawn.tiles, drawn.layer, {})); CHECK(wear.step(drawn.tiles, 8U).patches.empty());
    }
    { // A single overhead cable crosses two bays. The centre shutter sits in
      // front of its wall, independent of the deck that the fittings hang on.
        using Owners=LayerOwnership;
        Scene bay;
        bay.solid(32,64,384,8);
        bay.solid(32,144,384,8);
        bay.solid(96,80,64,48);
        const std::array<Owners::Rect,2> rooms{{{32,72,192,72},{224,72,192,72}}};
        const std::array<Owners::Rect,1> keep{{{60,100,12,12}}};
        Owners map;
        CHECK(map.begin(W,H,bay.tiles,keep,rooms));
        Owners::Result result;
        std::vector<std::uint8_t> bytes(map.byte_count());
        const auto owner=[&](int x, int y) {
            const auto b=static_cast<std::size_t>(y/4*(W/4)+x/4)*4;
            return bytes[b]+256*bytes[b+2];
        };
        std::vector<std::int32_t> panel(64*48,1), slab(192*88);
        std::fill_n(slab.begin(),192*8,1);
        std::fill_n(slab.end()-192*8,192*8,1);
        const Owners::Piece hanging{{96,80,64,48},panel,{}};
        const Owners::Piece left{{32,64,192,88},slab,{}};
        CHECK(map.publish({&hanging,1},bytes,result));
        CHECK(owner(120,104)==0 && owner(308,104)==0);
        const std::array<Owners::Piece,2> pair{hanging,left};
        CHECK(map.publish(pair,bytes,result));
        CHECK(owner(120,104)==2 && owner(120,76)==2);
        CHECK(owner(220,92)==2 && owner(224,92)==0);
        CHECK(owner(308,76)==0 && owner(64,104)==0);
        CHECK(!result.cuts.empty() && result.bounds[1].width>0);
        CHECK(map.publish(pair,bytes,result));
        CHECK(result.cuts.empty() && !result.changed);
        // Splitting a released deck also splits the long cable, even if
        // the child takes a slot that used to belong to the glass.
        std::vector<std::int32_t> half(96*88);
        std::fill_n(half.begin(),96*8,1);
        std::fill_n(half.end()-96*8,96*8,1);
        const std::array<Owners::Piece,2> halves{{{{128,64,96,88},half,{}},{{32,64,96,88},half,{}}}};
        CHECK(map.publish(halves,bytes,result));
        CHECK(owner(68,76)==2 && owner(200,76)==1 && owner(200,124)==1);
        CHECK(owner(244,76)==0 && result.cuts.empty());
        map.hit(308,108,12);
        CHECK(map.publish(halves,bytes,result));
        CHECK(!result.chips.empty() && owner(308,108)==Owners::lost);
        CHECK(map.publish(halves,bytes,result));
        CHECK(result.chips.empty() && result.cuts.empty());
        const Owners::Piece malformed{{0,0,64,64},panel,{}};
        CHECK(!map.publish({&malformed,1},bytes,result));
        CHECK(map.publish({},bytes,result));
        CHECK(owner(68,76)==Owners::lost && owner(308,76)==0);
        CHECK(map.begin(W,H,bay.tiles,keep,rooms));
        CHECK(map.publish({},bytes,result));
        CHECK(!result.changed && owner(68,76)==0 && owner(308,108)==0);
        // A slab breaks halfway through a four-cell fixing. Only a single
        // column on each lip survived the tear. The centre has no floor
        // of its own. Leave a genuinely stationary neighbour alone.
        std::vector<std::int32_t> lip(5*8,1);
        const Owners::Piece west{{96,144,5,8},lip,{}};
        const Owners::Piece east{{103,144,5,8},lip,{}};
        CHECK(map.publish({&west,1},bytes,result));
        CHECK(owner(96,120)==1 && owner(100,120)==0 && owner(104,120)==0);
        const std::array<Owners::Piece,2> torn{west,east};
        CHECK(map.publish(torn,bytes,result));
        CHECK(owner(96,120)==1 && owner(100,120)==1 && owner(104,120)==2);
        CHECK(owner(108,120)==0);
        CHECK(map.begin(W,H,bay.tiles,keep,rooms));
        std::fill(lip.begin(),lip.end(),0);
        for (int y=0; y<8; ++y) for (int x=0; x<4; ++x)
            lip[static_cast<std::size_t>(y*5+x)]=1;
        const Owners::Piece other{{104,144,5,8},lip,{}};
        const std::array<Owners::Piece,2> gap{west,other};
        CHECK(map.publish(gap,bytes,result));
        CHECK(owner(96,120)==1 && owner(100,120)==0 && owner(104,120)==2);
        CHECK(map.begin(W,H,bay.tiles,keep,rooms));
        // An index above the low byte is still one selection. Material
        // 256 occupies a cell even when the red channel is zero.
        std::vector<std::uint8_t> wide(192*88*4);
        for (std::size_t at=2; at<wide.size(); at+=4) wide[at]=1;
        std::vector<Owners::Piece> rows(256, hanging);
        rows.push_back({{32,64,192,88},{},wide});
        CHECK(map.publish(rows,bytes,result));
        CHECK(owner(120,104)==257);
        map.clear();
        CHECK(!map.ready() && !map.publish({},bytes,result));
    }
    std::printf("layer wear: %d checks, %d failures\n", checks, failures);
    return failures != 0;
}
