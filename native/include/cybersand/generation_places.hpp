#pragma once

#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <functional>
#include <map>
#include <memory>
#include <span>
#include <string>
#include <string_view>
#include <vector>

// GEN Places: a site planner. Ground, water, earthworks and buildings come from one immutable plan,
// so a wall knows what it holds back and a basin knows where its water comes from.
//
// The plan covers an unbounded strip of world x. Everything at a coordinate depends on the seed, the
// settings and that coordinate alone: any window, chunk size or request order gives the same cells.
// Nothing here reads a World, calls Godot or keeps mutable state.
namespace cybersand::generation::places {

inline constexpr std::uint32_t kPlacesVersion = 3;
inline constexpr int kDepth = 1024;                 // cells from the ordinary top of the sky to the bottom of the rock
inline constexpr int kSky = 1024;                   // rows there may be above that, for what is built taller. They count down from 0: -1, -2 ...
inline constexpr int kReach = 1 << 20;              // windows lie within plus or minus this x
inline constexpr std::int64_t kMaxCells = 8192LL * 1024LL;

// A planned cell: material ID in the low sixteen bits, authored look above them. Whoever hands cells on writes them in the
// form its own World takes (id_of, look_of), so no ID is ever narrowed here to make room for a look.
using Paint = std::uint32_t;
[[nodiscard]] constexpr std::uint16_t id_of(Paint v) noexcept { return static_cast<std::uint16_t>(v & 0xffffU); }
[[nodiscard]] constexpr std::uint8_t look_of(Paint v) noexcept { return static_cast<std::uint8_t>(v >> 16U); }

enum class Plane : std::uint8_t { Play, Rear, Middle, Far };
inline constexpr std::size_t kPlanes = 4;

enum class Family : std::uint8_t { Waterworks, Hillside, Buried, Wild, Power, Crossing, Harbour, Colliery };
inline constexpr std::size_t kFamilies = 8;
enum class Era : std::uint8_t { Masonry, Civic, Concrete };
inline constexpr std::size_t kEras = 3;

// What can be built and by which rules, as data. The places that ship are one document; an author's document adds to it: new
// kinds of place, changed ones, modules made of other modules or of harvested cells, styles and services. The format and every
// name in it are described by describe_catalogue(). Errors are std::invalid_argument and name the entry that is wrong.
class Catalogue;
[[nodiscard]] std::shared_ptr<const Catalogue> shipped_catalogue();
[[nodiscard]] std::shared_ptr<const Catalogue> extend_catalogue(const std::shared_ptr<const Catalogue>& base, std::string_view json);
[[nodiscard]] std::string describe_catalogue(const Catalogue&);
[[nodiscard]] int kind_index(const Catalogue&, std::string_view kind) noexcept;                       // -1: there is none
[[nodiscard]] int variant_index(const Catalogue&, int kind, std::string_view variant) noexcept;
[[nodiscard]] std::size_t kind_count(const Catalogue&) noexcept;

// Somebody else's geometry as a part of a place, asked cell by cell in a box of its own. 0 leaves what stands there. The host
// that knows other generators supplies it; without one a `gen` part is refused when the plan is made.
using CellFill = std::function<std::uint16_t(int x, int y, std::uint16_t previous)>;
struct FillRequest {
    std::string module;
    std::uint32_t version = 1;
    int width = 0, height = 0;
    std::map<std::string, double> parameters;
    std::uint64_t seed = 0;
    std::uint16_t wall = 0, frame = 0, metal = 0;                      // what the part's own style would build with
};
using FillSource = std::function<CellFill(const FillRequest&)>;

struct Settings {
    std::uint64_t seed = 1;
    // Relative weights. Zero leaves a family or era out. Neighbours differ when two or more are allowed.
    std::array<double, kFamilies> families{1.0, 1.0, 1.0, 0.4, 1.0, 0.8, 0.8, 0.8};
    std::array<double, kEras> eras{1.0, 1.0, 1.0};
    double relief = 1.0;       // 0.5 .. 1.5, height between high and low ground
    double scale = 1.0;        // 0.75 .. 1.5, length of a district
    double wear = 0.5;         // 0 .. 1, stains, moss, patched and missing work
    double cladding = 0.5;     // 0 .. 1, share of a building shown as facade instead of cut open
    double water = 1.0;        // 0 leaves every basin and river dry
    double skyline = 1.0;      // 0.5 .. 1.75, how many storeys a building gets
    double depth = 0.5;        // 0 .. 1, how much is dug below the works, and how often districts are joined
    double mixing = 0.5;       // 0 .. 1, how much of a place was added or replaced by another era
    double rock = 0.5;         // 0 deep soft ground .. 1 hard rock near the surface. Decides how things can be founded and dug
    // Districts somebody has decided on. Anything left at -1 is still the seed's to choose.
    struct Pin { std::int64_t index = 0; int family = -1, form = -1, era = -1; };
    std::vector<Pin> pins;                                        // family and form count through the catalogue's kinds and variants
    std::shared_ptr<const Catalogue> catalogue;                   // null: what ships
    std::map<std::string, double> kinds;                          // weights of kinds beyond the first eight, by name
    FillSource fills;
    std::string edition;       // optional finite surveyed site instead of a repeating landscape
    int sky = 0;               // 0 .. kSky, rows of open sky above row 0 that a building may use. The land does not move
};
inline constexpr std::size_t kMaxPins = 64;

struct Anchor {                // something a neighbouring district or a hand-made addition can tie into
    std::string kind;          // "main", "gallery", "crest", "toe", "water", "shaft"
    int x = 0, y = 0;
};
struct District {
    std::int64_t index = 0;
    Family family = Family::Wild;
    Era era = Era::Masonry;
    int x0 = 0, x1 = 0, y0 = 0, y1 = 0;   // its ends, and the ground height there
    bool falls_right = true;
    std::uint32_t layout = 0;
    int form = 0;                          // which variant of its kind
    std::string kind, variant;             // their names in the catalogue
    std::vector<Anchor> anchors;
};
// One placed module: what it is, where it stands and what bears it. `bearing` and `cover` are places to cut: taking the first
// takes the load path away, taking the second only opens the building.
struct Part { std::string id, module, on; int x = 0, y = 0, width = 0, height = 0; std::vector<Anchor> bearing, cover; };
struct Rectangle { std::int32_t x, y, width, height; Paint paint; };

class Plan final {
public:
    // Throws std::invalid_argument for settings outside their stated ranges.
    explicit Plan(const Settings& settings);
    ~Plan();
    Plan(Plan&&) noexcept;
    Plan& operator=(Plan&&) noexcept;
    [[nodiscard]] const Settings& settings() const noexcept;
    [[nodiscard]] std::uint64_t fingerprint() const noexcept;
    [[nodiscard]] std::vector<District> districts(int x0, int x1) const;
    [[nodiscard]] std::vector<Part> parts(int x0, int x1) const;                                    // what the rules put in the districts touching this stretch
    // Undisturbed ground, and the ground after cut and fill.
    [[nodiscard]] int natural_ground(int x) const;
    [[nodiscard]] int finished_ground(int x) const;
    [[nodiscard]] std::vector<std::int32_t> ground(int x, int width) const;   // finished, one row per column
    // Complete row-major cells of one window for all four planes, in Plane order. Rows run from -settings.sky to kDepth.
    [[nodiscard]] std::array<std::vector<Paint>, kPlanes> raster(const RectI64& window) const;

private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
};

// Rectangles that draw a plane when painted in this order. Later ones may lie over earlier ones; Empty is never written.
[[nodiscard]] std::vector<Rectangle> rectangles(std::span<const Paint> cells, int width, int height);

// The shipped kinds only; District carries the names of any.
[[nodiscard]] const char* family_name(Family) noexcept;

// One module by itself, as it would stand on level ground: its cells, cropped to the box asked for, the ground line being the
// bottom edge. This is how a part of a place can be used where no place was planned. Numbers set numeric settings and choose
// named ones by position. Throws when the module does not fit.
[[nodiscard]] std::vector<Paint> draw_part(const std::shared_ptr<const Catalogue>&, const std::string& module, int width, int height,
    const std::map<std::string, double>& set, Era era, std::uint64_t seed);
[[nodiscard]] std::vector<std::string> standing_modules(const Catalogue&);      // the ones that can stand on ground by themselves
[[nodiscard]] const char* era_name(Era) noexcept;
[[nodiscard]] int form_count(Family) noexcept;
[[nodiscard]] const char* form_name(Family, int form) noexcept;

} // namespace cybersand::generation::places
