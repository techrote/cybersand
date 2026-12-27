#pragma once

#include "cybersand/world.hpp"

#include <array>
#include <cstdint>
#include <memory>
#include <span>
#include <string>
#include <vector>

// GEN Places: a site planner. Ground, water, earthworks and buildings come from one immutable plan,
// so a wall knows what it holds back and a basin knows where its water comes from.
//
// The plan covers an unbounded strip of world x. Everything at a coordinate depends on the seed, the
// settings and that coordinate alone: any window, chunk size or request order gives the same cells.
// Nothing here reads a World, calls Godot or keeps mutable state.
namespace cybersand::generation::places {

inline constexpr std::uint32_t kPlacesVersion = 1;
inline constexpr int kDepth = 1024;                 // cells from the top of the sky to the bottom of the rock
inline constexpr int kReach = 1 << 20;              // windows lie within plus or minus this x
inline constexpr std::int64_t kMaxCells = 8192LL * 1024LL;

// A paint value: material ID in the low byte, authored look in the high byte.
using Paint = std::uint16_t;

enum class Plane : std::uint8_t { Play, Rear, Middle, Far };
inline constexpr std::size_t kPlanes = 4;

enum class Family : std::uint8_t { Waterworks, Hillside, Buried, Wild };
inline constexpr std::size_t kFamilies = 4;
enum class Era : std::uint8_t { Masonry, Civic, Concrete };
inline constexpr std::size_t kEras = 3;

struct Settings {
    std::uint64_t seed = 1;
    // Relative weights. Zero leaves a family or era out. Neighbours differ when two or more are allowed.
    std::array<double, kFamilies> families{1.0, 1.0, 1.0, 0.45};
    std::array<double, kEras> eras{1.0, 1.0, 1.0};
    double relief = 1.0;       // 0.5 .. 1.5, height between high and low ground
    double scale = 1.0;        // 0.75 .. 1.5, length of a district
    double wear = 0.5;         // 0 .. 1, stains, moss, patched and missing work
    double cladding = 0.5;     // 0 .. 1, share of a building shown as facade instead of cut open
    double water = 1.0;        // 0 leaves every basin and river dry
};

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
    std::vector<Anchor> anchors;
};
struct Rectangle { std::int32_t x, y, width, height, paint; };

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
    // Undisturbed ground, and the ground after cut and fill.
    [[nodiscard]] int natural_ground(int x) const;
    [[nodiscard]] int finished_ground(int x) const;
    [[nodiscard]] std::vector<std::int32_t> ground(int x, int width) const;   // finished, one row per column
    // Complete row-major cells of one window for all four planes, in Plane order.
    [[nodiscard]] std::array<std::vector<Paint>, kPlanes> raster(const RectI64& window) const;

private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
};

// Rectangles that draw a plane when painted in this order. Later ones may lie over earlier ones; Empty is never written.
[[nodiscard]] std::vector<Rectangle> rectangles(std::span<const Paint> cells, int width, int height);

[[nodiscard]] const char* family_name(Family) noexcept;
[[nodiscard]] const char* era_name(Era) noexcept;

} // namespace cybersand::generation::places
