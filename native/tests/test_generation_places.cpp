#include "cybersand/generation_places.hpp"
#include "cybersand/material_finish.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/world_generation.hpp"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
namespace gen = cybersand::generation;
using namespace gen::places;
using cybersand::Material;

std::uint64_t assertions = 0;
void require(bool value, const std::string& message) {
    ++assertions;
    if (!value) throw std::runtime_error(message);
}
template<class Action> void rejects(Action&& action, const std::string& message) {
    bool rejected = false;
    try { action(); } catch (const std::exception&) { rejected = true; }
    require(rejected, message);
}
Settings with(std::uint64_t seed) { Settings s; s.seed = seed; return s; }
Settings only(std::uint64_t seed, Family f) { auto s = with(seed); s.families.fill(0); s.families[static_cast<std::size_t>(f)] = 1; return s; }
std::size_t at(int x, int y, int w) { return static_cast<std::size_t>(y) * static_cast<std::size_t>(w) + static_cast<std::size_t>(x); }

// Any window, in any order, of any size: the same cells. This is what makes a building or a bed cross a chunk edge unseen.
void windows_agree() {
    constexpr int w = 3000, x0 = -700;
    for (const std::uint64_t seed : {11ULL, 77ULL}) {
        const auto whole = Plan(with(seed)).raster({x0, 0, w, kDepth});
        std::uint64_t pick = seed;
        for (int i = 0; i < 26; ++i) {
            pick = pick * 6364136223846793005ULL + 1442695040888963407ULL;
            const int tw = i % 3 == 0 ? 128 : 1 + static_cast<int>(pick >> 33 & 255U), th = i % 3 == 0 ? 128 : 40 + static_cast<int>(pick >> 41 & 511U);
            const int x = static_cast<int>((pick >> 12) % static_cast<std::uint64_t>(w - tw)), y = static_cast<int>((pick >> 22) % static_cast<std::uint64_t>(kDepth - th));
            const auto part = Plan(with(seed)).raster({x0 + x, y, tw, th});
            for (std::size_t p = 0; p < kPlanes; ++p) for (int q = 0; q < th; ++q)
                require(std::equal(part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q, tw)), part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q + 1, tw)),
                    whole[p].begin() + static_cast<std::ptrdiff_t>(at(x, y + q, w))), "a window differs from the whole at " + std::to_string(x0 + x) + "," + std::to_string(y + q) + " plane " + std::to_string(p));
        }
    }
}

// The same strip put together from narrow slices, so every column is once the first and once the last of a window.
// Anything skipped because it seemed to lie outside, or that reads a neighbour's cell, shows here.
void slices_join() {
    constexpr int w = 2214, slice = 41;
    std::vector<Settings> kinds{with(204)};
    for (std::size_t f = 0; f < kFamilies; ++f) kinds.push_back(only(5 + f, static_cast<Family>(f)));
    for (const auto& s : kinds) {
        const Plan plan(s);
        const auto whole = plan.raster({-200, 0, w, kDepth});
        for (int x = 0; x < w; x += slice) {
            const auto part = plan.raster({-200 + x, 0, slice, kDepth});
            for (std::size_t p = 0; p < kPlanes; ++p) for (int q = 0; q < kDepth; ++q)
                require(std::equal(part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q, slice)), part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q + 1, slice)),
                    whole[p].begin() + static_cast<std::ptrdiff_t>(at(x, q, w))), "seed " + std::to_string(s.seed) + ": the slice at " + std::to_string(x - 200) + " differs in row " + std::to_string(q) + " of plane " + std::to_string(p));
        }
    }
}

// Cells the World accepts and leaves alone: known materials, fitting looks, nothing loose, and water that stands in something.
void cells_are_sound() {
    constexpr int w = 4096;
    std::vector<Settings> kinds;
    for (const std::uint64_t seed : {3ULL, 11ULL, 77ULL, 204ULL, 2027ULL, 42ULL}) kinds.push_back(with(seed));
    for (std::size_t f = 0; f < kFamilies; ++f) { auto s = only(31 + f, static_cast<Family>(f)); s.rock = f % 2 ? 0.9 : 0.1; s.depth = 1; s.skyline = 1.75; s.wear = 1; s.mixing = 1; kinds.push_back(s); }
    for (const auto& settings : kinds) {
        const auto seed = settings.seed;
        const auto planes = Plan(settings).raster({0, 0, w, kDepth});
        for (std::size_t p = 0; p < kPlanes; ++p) {
            std::set<Paint> values(planes[p].begin(), planes[p].end());
            for (const auto v : values) {
                require(cybersand::valid_material(id_of(v)) && (look_of(v) == 0 || cybersand::material_finish::fits(static_cast<Material>(id_of(v)), look_of(v))) && v >> 24U == 0, "paint value " + std::to_string(v) + " is not a material with a fitting look");
                if (p != 0 || v == 0) continue;
                const auto state = cybersand::material_definition(static_cast<Material>(id_of(v))).state;
                require(state == cybersand::MaterialState::Solid || static_cast<Material>(id_of(v)) == Material::Water, "loose material " + std::to_string(v) + " in Play");
            }
            const auto list = rectangles(planes[p], w, kDepth);
            std::vector<Paint> again(planes[p].size(), 0);
            std::uint64_t writes = 0;
            for (const auto& r : list) {
                writes += static_cast<std::uint64_t>(r.width) * static_cast<std::uint64_t>(r.height);
                for (int y = r.y; y < r.y + r.height; ++y) std::fill_n(again.begin() + static_cast<std::ptrdiff_t>(at(r.x, y, w)), r.width, static_cast<Paint>(r.paint));
            }
            require(again == planes[p], "painting the rectangles does not give the plane back");
            if (p > 0) require(list.size() <= 32768 && writes <= 16U * 1024U * 1024U, "a layer needs " + std::to_string(list.size()) + " rectangles and " + std::to_string(writes) + " writes");
        }
        int loose = 0, fx = 0, fy = 0;
        const auto water = static_cast<Paint>(Material::Water);
        for (int y = 0; y + 1 < kDepth; ++y) for (int x = 1; x + 1 < w; ++x) {
            if (planes[0][at(x, y, w)] != water) continue;
            if (planes[0][at(x, y + 1, w)] == 0 || planes[0][at(x - 1, y, w)] == 0 || planes[0][at(x + 1, y, w)] == 0) { if (loose++ == 0) { fx = x; fy = y; } }
        }
        require(loose == 0, "seed " + std::to_string(seed) + ": " + std::to_string(loose) + " water cells would run, first at " + std::to_string(fx) + "," + std::to_string(fy));
    }
}

// The shortest and longest districts, the flattest and steepest land: ground stays within the plan and falls by steps a person
// could see, whatever is asked for together. Every way of building is drawn, not only planned.
void extremes_hold() {
    for (std::size_t f = 0; f < kFamilies; ++f) for (int form = 0; form < form_count(static_cast<Family>(f)); ++form) for (int corner = 0; corner < 4; ++corner) {
        auto s = only(7000 + 37 * f + static_cast<std::uint64_t>(corner), static_cast<Family>(f));
        s.scale = corner & 1 ? 0.75 : 1.5; s.relief = corner & 2 ? 1.5 : 0.5; s.rock = corner & 1 ? 1 : 0; s.skyline = 1.75; s.depth = 1;
        for (int k = 0; k < 3; ++k) s.pins.push_back({k, static_cast<int>(f), form, k});
        const Plan plan(s);
        for (int x = 0; x < 3000; x += 3) { const int y = plan.natural_ground(x); require(y > 60 && y < 900, "ground at " + std::to_string(y) + " in " + family_name(static_cast<Family>(f)) + " " + form_name(static_cast<Family>(f), form)); }
        const auto planes = plan.raster({0, 0, 2048, kDepth});
        require(planes[0].size() == 2048U * static_cast<std::size_t>(kDepth), "an extreme plan is drawn whole");
    }
}

void districts_belong_together() {
    for (const std::uint64_t seed : {1ULL, 2ULL, 3ULL, 4ULL, 5ULL}) {
        const Plan plan(with(seed));
        const auto list = plan.districts(-30000, 30000);
        for (std::size_t i = 0; i + 1 < list.size(); ++i) {
            const auto &a = list[i], &b = list[i + 1];
            require(a.x1 == b.x0 && a.y1 == b.y0 && a.index + 1 == b.index, "districts must share an edge and its ground height");
            require(a.family != b.family && a.era != b.era, "neighbours repeat a family or an era");
            require(std::abs(plan.natural_ground(a.x1 - 1) - plan.natural_ground(a.x1)) <= 4, "the ground jumps at a district edge");
        }
    }
    for (std::size_t f = 0; f < kFamilies; ++f) {
        const auto list = Plan(only(9, static_cast<Family>(f))).districts(-4000, 4000);
        require(std::all_of(list.begin(), list.end(), [&](const auto& d) { return d.family == static_cast<Family>(f) && d.form >= 0 && d.form < form_count(d.family) && *form_name(d.family, d.form) != 0; }), "a single chosen family must fill the strip");
    }
    // Seeds change what is built, not only where.
    std::set<std::string> plans;
    for (std::uint64_t seed = 1; seed <= 24; ++seed) { std::string s; for (const auto& d : Plan(with(seed)).districts(0, 4096)) s += std::string(family_name(d.family)) + era_name(d.era) + (d.falls_right ? ">" : "<"); plans.insert(s); }
    require(plans.size() >= 22, "seeds repeat whole compositions");
}

// No depth belongs to a corridor. At any level below the works most of the rock is still there, whatever the seed.
void ground_stays_ground() {
    constexpr int w = 8192;
    for (std::uint64_t seed = 1; seed <= 16; ++seed) {
        const auto play = Plan(with(seed)).raster({0, 0, w, kDepth})[0];
        for (int y = 700; y < kDepth; y += 3) {
            const auto row = play.begin() + static_cast<std::ptrdiff_t>(at(0, y, w));
            const auto open = std::count_if(row, row + w, [](Paint v) { return v == 0 || id_of(v) == static_cast<std::uint16_t>(Material::Water); });
            require(open * 100 < w * 46, "seed " + std::to_string(seed) + ": row " + std::to_string(y) + " is " + std::to_string(open * 100 / w) + "% open, a corridor through the whole country");
        }
    }
}
// What an author settles is what stands there, and nobody further off than next door notices.
void pins_hold() {
    const auto free = Plan(with(9)).districts(-9000, 9000);
    for (std::size_t f = 0; f < kFamilies; ++f) for (int form = 0; form < form_count(static_cast<Family>(f)); ++form) {
        auto s = with(9);
        s.pins.push_back({2, static_cast<int>(f), form, form % static_cast<int>(kEras)});
        const auto list = Plan(s).districts(-9000, 9000);
        require(list.size() == free.size(), "a pin moves no boundary");
        for (std::size_t i = 0; i < list.size(); ++i) {
            const auto& d = list[i];
            require(d.x0 == free[i].x0 && d.x1 == free[i].x1, "a pin moves no boundary");
            if (d.index == 2) require(d.family == static_cast<Family>(f) && d.form == form && d.era == static_cast<Era>(form % static_cast<int>(kEras)), "a pinned district is what was asked for");
            else if (d.index < 0 || d.index > 4) require(d.family == free[i].family && d.era == free[i].era && d.y0 == free[i].y0 && d.y1 == free[i].y1 && d.form == free[i].form, "a pin reaches further than next door");
        }
        require(Plan(s).fingerprint() != Plan(with(9)).fingerprint(), "a pin is part of the identity");
    }
}

void refusals() {
    const auto bad = [](auto change) { return [=] { auto s = with(1); change(s); (void)Plan(s); }; };
    rejects(bad([](Settings& s) { s.families.fill(0); }), "no family");
    rejects(bad([](Settings& s) { s.eras.fill(0); }), "no era");
    rejects(bad([](Settings& s) { s.families[0] = -1; }), "negative weight");
    rejects(bad([](Settings& s) { s.relief = 9; }), "relief out of range");
    rejects(bad([](Settings& s) { s.wear = std::nan(""); }), "not a number");
    rejects(bad([](Settings& s) { s.rock = 2; }), "rock out of range");
    rejects(bad([](Settings& s) { s.pins = {{1, 99, -1, -1}}; }), "an unknown family");
    rejects(bad([](Settings& s) { s.pins = {{1, -1, 0, -1}}; }), "a form without a family");
    rejects(bad([](Settings& s) { s.pins = {{1, 7, 3, -1}}; }), "a form the family lacks");
    rejects(bad([](Settings& s) { s.pins = {{1, 0, -1, -1}, {1, 2, -1, -1}}; }), "a district pinned twice");
    const Plan plan(with(1));
    rejects([&] { (void)plan.raster({0, 0, 0, 10}); }, "empty window");
    rejects([&] { (void)plan.raster({0, 0, 9000, kDepth}); }, "window too wide");
    rejects([&] { (void)plan.raster({0, 1, 64, kDepth}); }, "below the plan");
    rejects([&] { (void)plan.raster({kReach, 0, 64, 64}); }, "out of reach");
}

gen::Recipe recipe(std::uint64_t seed) {
    gen::Recipe r;
    r.schema = gen::kPlacesSchemaVersion; r.seed = seed; r.candidate = gen::Candidate::Places;
    r.places = gen::PlacesWindow{}; r.places->x = 512; r.places->width = 1024;
    return r;
}
// The plan is GEN's ground: everything GEN could already do still lands on top of it.
void composes_with_gen() {
    const auto plain = gen::Generator::compile(recipe(77));
    const auto cells = Plan(with(77)).raster({512, 0, 1024, kDepth})[0];
    require(plain->places_plan() != nullptr && plain->places_untouched(), "an undecorated plan is untouched");
    for (const auto c : {cybersand::ChunkCoord{4, 2}, cybersand::ChunkCoord{11, 5}}) {
        const auto chunk = plain->generate(c);
        require(chunk.state == gen::ResultState::Ready && plain->accepts(chunk), "a planned chunk is accepted");
        for (int y = 0; y < 128; ++y) for (int x = 0; x < 128; ++x)
            require(static_cast<std::uint16_t>(chunk.cells[at(x, y, 128)]) == (cells[at(static_cast<int>(c.x) * 128 + x - 512, static_cast<int>(c.y) * 128 + y, 1024)] & 0xffffU), "a chunk differs from the plan");
    }
    require(plain->sample(0, 500) == Material::Empty && plain->sample(600, -5) == Material::Empty && plain->sample(600, 5000) == Material::BasaltColumns, "outside the window");
    auto r = recipe(77);
    gen::HardOverride hard; hard.id = "slab"; hard.bounds = {600, 500, 40, 40}; hard.material = Material::GoldLeaf; r.overrides.push_back(hard);
    gen::GuidePath path; path.id = "cut"; path.points = {{800, 700}, {1200, 700}}; path.width = 12; r.paths.push_back(path);
    gen::Modifier band; band.id = "vein"; band.context = gen::ContextPredicate::Solid; band.bounds = cybersand::RectI64{512, 900, 1024, 8}; band.material = Material::Copper; r.modifiers.push_back(band);
    const auto composed = gen::Generator::compile(r);
    require(!composed->places_untouched() && composed->fingerprint() != plain->fingerprint(), "composition is part of the identity");
    require(composed->sample(610, 510) == Material::GoldLeaf && composed->sample(1000, 700) == Material::Empty, "overrides and paths apply over a plan");
    for (int x = 512; x < 1536; ++x) { const auto was = plain->sample(x, 903); require(composed->sample(x, 903) == (cybersand::material_definition(was).state == cybersand::MaterialState::Solid ? Material::Copper : was), "a modifier reads the plan as its context"); }
    require(composed->sample(700, 300) == plain->sample(700, 300), "what was not touched is unchanged");
    auto moved = recipe(77); moved.places->x = 640;
    const auto next = gen::Generator::compile(moved);
    for (int y = 0; y < kDepth; y += 7) require(next->sample(900, y) == plain->sample(900, y), "overlapping windows agree");
    auto old = recipe(77); old.schema = gen::kArchitecturalSchemaVersion;
    rejects([&] { (void)gen::Generator::compile(old); }, "schema 4 with a site plan");
    auto bare = recipe(77); bare.places.reset();
    rejects([&] { (void)gen::Generator::compile(bare); }, "the places candidate without a plan");
}
// One number for every platform. A change here is a change to every saved recipe: raise kPlacesVersion with it.
std::uint64_t digest(std::uint64_t seed) {
    std::uint64_t h = 14695981039346656037ULL;
    for (const auto& plane : Plan(with(seed)).raster({-1024, 0, 4096, kDepth})) for (const auto v : plane) h = (h ^ v) * 1099511628211ULL;
    return h;
}
constexpr std::uint64_t kGolden = UINT64_C(17943857424392371712);
} // namespace

int main(int argc, char** argv) {
    try {
        if (argc > 1 && std::string(argv[1]) == "--digest") { std::cout << digest(2027) << '\n'; return 0; }
        // Every part stands alone, so they may be run side by side: test_generation_places windows
        const std::string part = argc > 1 ? argv[1] : "";
        const auto run = [&](const char* name, auto test) { if (part.empty() || part == name) test(); };
        run("windows", windows_agree);
        run("slices", slices_join);
        run("sound", cells_are_sound);
        run("plan", districts_belong_together);
        run("extremes", extremes_hold);
        run("ground", ground_stays_ground);
        run("pins", pins_hold);
        run("refusals", refusals);
        run("compose", composes_with_gen);
        run("golden", [] { const auto d = digest(2027); require(d == kGolden, "cells changed: digest " + std::to_string(d)); });
        std::cout << "GEN places: " << assertions << " assertions passed\n";
        return 0;
    } catch (const std::exception& error) { std::cerr << "GEN places failed: " << error.what() << '\n'; return 1; }
}
