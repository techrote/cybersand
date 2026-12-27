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
std::shared_ptr<const Catalogue> with_own(const std::string& json) { return extend_catalogue(shipped_catalogue(), json); }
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

// More sky for what is built taller. The land under it does not move, and a window high up is part of the same drawing.
void sky_is_only_sky() {
    constexpr int w = 1500, sky = 512, tw = 210, th = 300;
    Settings tall = with(77);
    tall.sky = sky;
    const Plan low(with(77)), high(tall);
    require(low.ground(-300, w) == high.ground(-300, w), "extra sky moves no ground");
    const auto whole = high.raster({-300, -sky, w, kDepth + sky});
    for (int i = 0; i < 6; ++i) {
        const int x = 40 + i * 211, y = i * 160;                       // in rows of the whole: from the top of the sky down past row 0
        const auto part = high.raster({-300 + x, y - sky, tw, th});
        for (std::size_t p = 0; p < kPlanes; ++p) for (int q = 0; q < th; ++q)
            require(std::equal(part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q, tw)), part[p].begin() + static_cast<std::ptrdiff_t>(at(0, q + 1, tw)),
                whole[p].begin() + static_cast<std::ptrdiff_t>(at(x, y + q, w))), "a window in the sky differs from the whole at row " + std::to_string(y + q - sky));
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
    rejects(bad([](Settings& s) { s.pins = {{1, 7, 9, -1}}; }), "a form the family lacks");
    rejects(bad([](Settings& s) { s.kinds["nowhere"] = 1; }), "a weight for no kind");
    rejects(bad([](Settings& s) { s.pins = {{1, 0, -1, -1}, {1, 2, -1, -1}}; }), "a district pinned twice");
    const Plan plan(with(1));
    rejects([&] { (void)plan.raster({0, 0, 0, 10}); }, "empty window");
    rejects([&] { (void)plan.raster({0, 0, 9000, kDepth}); }, "window too wide");
    rejects([&] { (void)plan.raster({0, -1, 64, kDepth}); }, "above the sky it asked for");
    rejects([&] { (void)plan.raster({0, 1, 64, kDepth}); }, "below the plan");
    rejects([&] { (void)plan.raster({kReach, 0, 64, 64}); }, "out of reach");
}

gen::Recipe recipe(std::uint64_t seed) {
    gen::Recipe r;
    r.schema = gen::kPlacesSchemaVersion; r.seed = seed; r.candidate = gen::Candidate::Places;
    r.places = gen::PlacesWindow{}; r.places->x = 512; r.places->width = 1024;
    return r;
}
std::string why(const std::string& json) { try { (void)with_own(json); } catch (const std::invalid_argument& e) { return e.what(); } return ""; }
// A mistake is refused where it was made and by name, and nothing of the document is taken.
void documents_are_checked() {
    for (const auto& [json, names] : std::vector<std::pair<std::string, std::string>>{
        {"{", "ends too early"}, {"{\"kinds\":{}} x", "follows"}, {"{\"kind\":{}}", "`kind`"}, {"{\"kinds\":{\"a\":{}}}", "variant"},
        {"{\"kinds\":{\"a\":{\"landform\":\"moon\"}}}", "`moon`; there are: plain quay"},
        {"{\"kinds\":{\"a\":{\"landform\":\"plain\",\"variants\":{\"b\":{\"rules\":[{\"module\":\"crane\",\"on\":\"ground\"}]}}}}}", "unknown module `crane`"},
        {"{\"kinds\":{\"a\":{\"landform\":\"plain\",\"variants\":{\"b\":{\"rules\":[{\"module\":\"ship\",\"on\":\"ground\"}]}}}}}", "cannot stand on `ground`; it takes: water dock"},
        {"{\"kinds\":{\"a\":{\"landform\":\"plain\",\"variants\":{\"b\":{\"rules\":[{\"module\":\"hold\",\"on\":\"ground\",\"set\":{\"tall\":1}}]}}}}}", "kinds.a.variants.b.rules.hold.set: unknown setting `tall`; there are: height"},
        {"{\"kinds\":{\"a\":{\"landform\":\"plain\",\"variants\":{\"b\":{\"rules\":[{\"module\":\"hold\",\"on\":\"ground\",\"set\":{\"height\":9000}}]}}}}}", "must be 50 to 300"},
        {"{\"kinds\":{\"harbour\":{\"variants\":{\"slip\":{\"tune\":{\"nothing\":{}}}}}}}", "no rule `nothing`"},
        {"{\"modules\":{\"hold\":{\"parts\":[]}}}", "built-in"}, {"{\"modules\":{\"me\":{\"parts\":[{\"module\":\"me\",\"on\":\"ground\"}]}}}", "unknown module `me`"},
        {"{\"styles\":{\"s\":{\"wall\":\"cheese\"}}}", "`cheese`"}, {"{\"modules\":{\"s\":{\"stamp\":{\"format\":\"png\"}}}}", "cybersand-native-module"}}) {
        const auto said = why(json);
        require(said.find(names) != std::string::npos, "expected `" + names + "`, got `" + said + "`");
    }
}
const char* kCoast = R"({"styles":{"tar":{"base":"concrete","wall":"oak-tarred","frame":"paint-banded"}},"services":{"brine":{"body":"verdigris","thick":4}},
 "modules":{"stilts":{"on":["water"],"width":[260,420],"parts":[{"id":"legs","module":"jacket","on":"water","take":"fill"},{"id":"floors","module":"cage","on":"pier","of":"legs","style":"tar"},{"id":"homes","module":"lodging","on":"deck","take":"fill"}]}},
 "kinds":{"coast":{"title":"Coast","landform":"quay","variants":{"main":{"shape":"open","rules":[{"id":"street","module":"stilts","on":"water"},{"id":"pans","module":"tank","on":"ground","take":"pack","needs":["brine"]},{"id":"source","module":"vessel","on":"ground","gives":["brine"]}]}}}}})";
// What ships is written in the notation an author writes: printed and read back it gives the same land.
void catalogue_is_open() {
    const auto shipped = shipped_catalogue();
    const auto text = describe_catalogue(*shipped);
    const auto at = text.rfind(",\"kinds\":{");
    require(at != std::string::npos, "the description lists the kinds");
    const auto again = extend_catalogue(shipped, "{" + text.substr(at + 1));
    require(describe_catalogue(*again) == text, "a description read back describes the same");
    auto a = with(5), b = with(5); b.catalogue = again;
    require(Plan(a).raster({0, 0, 2048, kDepth}) == Plan(b).raster({0, 0, 2048, kDepth}), "a description read back builds the same");
    // a kind only a recipe knows, made of modules only the recipe knows
    auto s = with(3); s.families.fill(0); s.catalogue = with_own(kCoast); s.kinds["coast"] = 1;
    const Plan coast(s);
    for (const auto& d : coast.districts(0, 4096)) require(d.kind == "coast" && d.variant == "main", "a kind of the author's own fills the land");
    const auto parts = coast.parts(0, 4096);
    const auto has = [&](const char* id) { return std::any_of(parts.begin(), parts.end(), [&](const auto& p) { return p.id == id; }); };
    require(has("legs") && has("floors") && has("pans") && has("source"), "a module made of rules is built out of its parts");
    require(coast.fingerprint() != Plan(with(3)).fingerprint(), "a document is part of the identity");
    // one more rule at the end leaves every other part where it was
    auto more = only(8, Family::Harbour); const auto before = Plan(more).parts(0, 4096);
    std::string doc = "{\"kinds\":{\"harbour\":{\"variants\":{";
    for (const char* v : {"dry-dock", "pier", "slip", "old-port"}) doc += std::string(v[0] == 'd' ? "" : ",") + "\"" + v + "\":{\"rules\":[{\"id\":\"extra\",\"module\":\"lamp\",\"on\":\"ground\"}]}";
    more.catalogue = with_own(doc + "}}}}");
    std::vector<Part> after;
    for (const auto& p : Plan(more).parts(0, 4096)) if (p.id != "extra") after.push_back(p);
    require(before.size() == after.size() && std::equal(before.begin(), before.end(), after.begin(), [](const auto& x, const auto& y) { return x.id == y.id && x.x == y.x && x.y == y.y && x.width == y.width; }), "a new rule moves what others placed");
}
// Every module on every kind of ground it says it takes, in every period. Nothing here was composed by anybody.
void modules_mix() {
    const auto shipped = shipped_catalogue();
    int stood = 0;
    for (const auto& id : standing_modules(*shipped)) for (const char* land : {"plain", "quay", "cliff", "benches", "dug", "valley"}) for (int era = 0; era < 3; ++era) {
        auto s = with(40 + static_cast<std::uint64_t>(era)); s.families.fill(0); s.eras.fill(0); s.eras[static_cast<std::size_t>(era)] = 1;
        s.catalogue = with_own(std::string("{\"kinds\":{\"x\":{\"landform\":\"") + land + "\",\"variants\":{\"x\":{\"rules\":[{\"id\":\"it\",\"module\":\"" + id + "\",\"on\":\"ground\",\"take\":\"pack\"},{\"id\":\"rooms\",\"module\":\"lodging\",\"on\":\"deck\",\"take\":\"fill\"},{\"id\":\"sides\",\"module\":\"pod\",\"on\":\"face\",\"take\":\"pack\"},{\"id\":\"below\",\"module\":\"pod\",\"on\":\"under\",\"take\":\"pack\"},{\"id\":\"ways\",\"module\":\"gangway\",\"on\":\"deck\",\"to\":\"deck\",\"count\":3}]}}}}}");
        s.kinds["x"] = 1;
        const Plan plan(s);
        for (const auto& p : plan.parts(0, 1400)) stood += p.id == "it";
        const auto whole = plan.raster({200, 0, 700, kDepth}), slice = plan.raster({431, 0, 53, kDepth});
        for (int y = 0; y < kDepth; y += 3) require(std::equal(slice[0].begin() + static_cast<std::ptrdiff_t>(at(0, y, 53)), slice[0].begin() + static_cast<std::ptrdiff_t>(at(0, y + 1, 53)), whole[0].begin() + static_cast<std::ptrdiff_t>(at(231, y, 700))), id + " on " + land + " depends on the window");
    }
    require(stood > 300, "modules hardly stand anywhere: " + std::to_string(stood));
}
// What is painted as carrying does carry, and what only covers can go: read off the drawn cells by following solid contact down.
// The places that bring a landform of their own: every way of building them, in every period, on several seeds.
void worlds_hold() {
    struct World { const char* kind; int sky; };
    constexpr int w = 2560, slice = 67;
    for (const World& q : {World{"caldera", 256}, World{"bunker", 0}, World{"tower", 1024}}) {
        const int kind = kind_index(*shipped_catalogue(), q.kind);
        require(kind >= 0, std::string("there is no ") + q.kind);
        int variants = 0;
        while (true) {                                                                          // pinning one too many is refused, so this counts them
            Settings s = with(1); s.pins = {{0, kind, variants, -1}};
            try { const Plan probe(s); } catch (const std::exception&) { break; }
            ++variants;
        }
        require(variants >= 3, std::string(q.kind) + " has fewer than three ways of being built");
        for (int v = 0; v < variants; ++v) for (int era = 0; era < 3; ++era) {
            Settings s = with(static_cast<std::uint64_t>(40 + v * 7 + era * 31));
            s.sky = q.sky; s.scale = v % 2 ? 1.5 : 1.0; s.wear = era * 0.5; s.rock = era * 0.5;
            s.pins = {{0, kind, v, era}};
            const Plan plan(s);
            const auto here = plan.districts(-kReach / 4, kReach / 4);
            const auto it = std::find_if(here.begin(), here.end(), [](const District& e) { return e.index == 0; });
            const int x0 = it->x0 - 120, high = kDepth + q.sky;
            const std::string where = std::string(q.kind) + "/" + it->variant + " " + era_name(it->era);
            const auto whole = plan.raster({x0, -q.sky, w, high});
            for (std::size_t p = 0; p < kPlanes; ++p) {
                for (const auto c : std::set<Paint>(whole[p].begin(), whole[p].end()))
                    require(cybersand::material_finish::valid_value(c), where + ": paint " + std::to_string(c) + " is no material with a finish of its own");
                if (p == 1) { const auto n = rectangles(whole[p], w, high).size(); require(n <= 24000, where + ": the rear layer needs " + std::to_string(n) + " rectangles"); }
            }
            std::map<std::uint16_t, int> run;
            std::string first;
            for (int y = 0; y + 1 < high; ++y) for (int x = 1; x + 1 < w; ++x) {
                const auto id = id_of(whole[0][at(x, y, w)]);
                if (id == 0) continue;
                const auto state = cybersand::material_definition(static_cast<Material>(id)).state;
                if (state == cybersand::MaterialState::Solid) continue;
                require(state == cybersand::MaterialState::Liquid, where + ": loose " + std::to_string(id) + " in Play");
                if (whole[0][at(x, y + 1, w)] == 0 || whole[0][at(x - 1, y, w)] == 0 || whole[0][at(x + 1, y, w)] == 0) { if (first.empty()) first = std::to_string(id) + " at " + std::to_string(x) + "," + std::to_string(y); ++run[id]; }
            }
            require(run.empty(), where + ": liquid would run, first " + first);
            for (int x = (v * 5 + era) % 9 * slice; x + slice <= w; x += slice * 9) {
                const auto part = plan.raster({x0 + x, -q.sky, slice, high});
                for (std::size_t p = 0; p < kPlanes; ++p) for (int y = 0; y < high; ++y)
                    require(std::equal(part[p].begin() + static_cast<std::ptrdiff_t>(at(0, y, slice)), part[p].begin() + static_cast<std::ptrdiff_t>(at(0, y + 1, slice)), whole[p].begin() + static_cast<std::ptrdiff_t>(at(x, y, w))),
                        where + ": a slice differs at " + std::to_string(x) + "," + std::to_string(y) + " plane " + std::to_string(p));
            }
            // Whatever is solid stands on something, except scraps too small to matter.
            std::vector<char> up(whole[0].size(), 0);
            std::vector<int> stack;
            const auto hard = [&](std::size_t i) { const auto id = id_of(whole[0][i]); return id != 0 && cybersand::material_definition(static_cast<Material>(id)).state == cybersand::MaterialState::Solid; };
            const auto push = [&](int x, int y) { const auto i = at(x, y, w); if (!up[i] && hard(i)) { up[i] = 1; stack.push_back(y * w + x); } };
            for (int x = 0; x < w; ++x) push(x, high - 1);
            for (int y = 0; y < high; ++y) { push(0, y); push(w - 1, y); }
            while (!stack.empty()) { const int c = stack.back(); stack.pop_back(); const int x = c % w, y = c / w; if (x > 0) push(x - 1, y); if (x + 1 < w) push(x + 1, y); if (y > 0) push(x, y - 1); if (y + 1 < high) push(x, y + 1); }
            std::int64_t loose = 0, solid = 0;
            first.clear();
            for (int y = 0; y < high; ++y) for (int x = 0; x < w; ++x) if (const auto i = at(x, y, w); hard(i)) { ++solid; if (!up[i]) { ++loose; if (first.empty()) first = std::to_string(x) + "," + std::to_string(y); } }
            require(loose * 1000 < solid, where + ": " + std::to_string(loose) + " cells hang on nothing, first at " + first);
        }
    }
}
void loads_reach_the_ground() {
    int cut = 0, opened = 0;
    for (const std::uint64_t seed : {1ULL, 4ULL, 8ULL, 12ULL}) for (const Family f : {Family::Power, Family::Harbour, Family::Hillside}) {
        const Plan plan(only(seed, f));
        constexpr int w = 2600;
        const auto play = plan.raster({0, 0, w, kDepth})[0];
        const auto standing = [&](const std::vector<Paint>& cells) {
            std::vector<char> up(cells.size(), 0);
            std::vector<int> stack;
            for (int x = 0; x < w; ++x) { up[at(x, kDepth - 1, w)] = 1; stack.push_back((kDepth - 1) * w + x); }
            while (!stack.empty()) { const int c = stack.back(); stack.pop_back(); const int x = c % w, y = c / w; for (const auto& [dx, dy] : {std::pair{0, -1}, std::pair{-1, 0}, std::pair{1, 0}, std::pair{0, 1}}) { const int a = x + dx, b = y + dy; if (a < 0 || b < 0 || a >= w || b >= kDepth) continue; const auto i = at(a, b, w); if (!up[i] && cells[i] != 0 && id_of(cells[i]) != static_cast<std::uint16_t>(Material::Water)) { up[i] = 1; stack.push_back(b * w + a); } } }
            return up;
        };
        const auto whole = standing(play);
        std::vector<Part> afloat;
        for (auto& p : plan.parts(0, w)) if (p.module == "ship" && p.on == "water") afloat.push_back(p);
        std::int64_t loose = 0, solid = 0;
        for (int y = 0; y < kDepth; ++y) for (int x = 360; x < w - 360; ++x) if (const auto i = at(x, y, w); play[i] != 0 && id_of(play[i]) != static_cast<std::uint16_t>(Material::Water)) {
            ++solid;
            loose += !whole[i] && std::none_of(afloat.begin(), afloat.end(), [&](const Part& p) { return x > p.x - 12 && x < p.x + p.width + 12 && y > p.y - 130 && y < p.y + p.height + 60; });
        }
        require(loose * 2000 < solid, std::string(family_name(f)) + " seed " + std::to_string(seed) + ": " + std::to_string(loose) + " cells hang on nothing");
        // Weight takes the shortest way down, so whatever closes an opening must stop short of the head over it.
        for (const auto& p : plan.parts(200, 2400)) if (p.module == "hold") for (const auto& c : p.cover) {
            if (c.x < 10 || c.x >= w - 10 || play[at(c.x, c.y, w)] == 0) continue;
            int y = c.y, gap = 0;
            while (y > p.y && play[at(c.x, y, w)] != 0) --y;
            while (y > p.y && play[at(c.x, y, w)] == 0) { --y; ++gap; }
            require(gap >= 2, std::string(family_name(f)) + " seed " + std::to_string(seed) + ": a filling at " + std::to_string(c.x) + "," + std::to_string(c.y) + " carries what is over it");
        }
        for (const auto& p : plan.parts(200, 2400)) {
            if (p.module != "cage" || p.x < 260 || p.x + p.width > 2340 || p.bearing.empty() || p.cover.empty() || p.height < 80) continue;
            const auto held = [&](const std::vector<char>& up) { std::int64_t n = 0; for (int y = p.y; y < p.y + p.height - 60; ++y) for (int x = p.x; x < p.x + p.width; ++x) n += up[at(x, y, w)]; return n; };
            const auto was = held(whole);
            if (was < 400) continue;
            auto open = play;
            for (int y = p.cover[0].y - 12; y < p.cover[0].y + 12; ++y) for (int x = p.cover[0].x - 14; x < p.cover[0].x + 14; ++x) open[at(x, y, w)] = 0;
            require(held(standing(open)) * 100 > was * 97, "opening " + p.id + " takes its upper floors away");
            ++opened;
            auto gone = play;
            for (const auto& b : p.bearing) for (int y = b.y - 10; y < b.y + 25; ++y) for (int x = b.x - 14; x < b.x + 14; ++x) gone[at(x, y, w)] = 0;          // down to the floor, or cladding still leans on the stump
            cut += held(standing(gone)) * 100 < was * 60;
        }
    }
    require(opened >= 8 && cut * 2 >= opened, "cutting every column drops " + std::to_string(cut) + " of " + std::to_string(opened) + " frames");
}
// Both ways: a module of GEN's registry as a part of a place, and a part of a place as an ordinary module of a recipe.
void registries_meet();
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
void registries_meet() {
    auto r = recipe(77);
    r.places->x = 0;
    r.places->settings.families.fill(0); r.places->settings.kinds["x"] = 1;
    r.places->settings.catalogue = with_own(R"({"kinds":{"x":{"landform":"plain","variants":{"x":{"rules":[{"id":"mast","module":"gen","on":"ground","take":"pack","width":120,"set":{"name":["lattice_tower","trestle"],"height":150}},{"id":"rooms","module":"pod","on":"deck","of":"mast","take":"pack"}]}}}}})");
    const auto made = gen::Generator::compile(r);
    int masts = 0;
    for (const auto& p : made->places_plan()->parts(0, 1024)) masts += p.id == "mast";
    require(masts > 0, "a registered GEN module is a part of a place");
    auto unknown = r; unknown.places->settings.catalogue = with_own(R"({"kinds":{"x":{"landform":"plain","variants":{"x":{"rules":[{"id":"mast","module":"gen","on":"ground","set":{"name":"no_such_thing"}}]}}}}})");
    rejects([&] { (void)gen::Generator::compile(unknown); }, "a GEN module there is not");
    gen::Recipe plain; plain.seed = 5; plain.candidate = gen::Candidate::DistrictGrammar;
    const auto registry = gen::ModuleRegistry::builtins();
    int drawn = 0;
    for (const char* id : {"place_hold", "place_cage", "place_tower_crane", "place_tank", "place_house", "place_works_stack"}) {
        auto one = plain;
        one.modules.push_back({"part", id, 1, {0, 0, 300, 320}, {{"period", 1}}, {}, 0});
        const auto g = gen::Generator::compile(one, registry), without = gen::Generator::compile(plain);
        std::int64_t changed = 0;
        for (int y = 0; y < 320; y += 4) for (int x = 0; x < 300; x += 4) changed += g->sample(x, y) != without->sample(x, y);
        require(changed > 60, std::string(id) + " is hardly there in an ordinary recipe");
        require(g->sample(900, 100) == without->sample(900, 100), "a part stays in its bounds");
        ++drawn;
    }
    auto wrong = plain; wrong.modules.push_back({"part", "place_hold", 1, {0, 0, 300, 320}, {{"tall", 1}}, {}, 0});
    rejects([&] { (void)gen::Generator::compile(wrong, registry); }, "a setting the part does not have");
    require(drawn == 6, "parts of places are ordinary modules");
}
// Each finite site is surveyed without allocating the map. Windows cut
// through a room must draw the same treatment, furniture and fasteners.
void editions_join() {
    struct Case { const char* key; int width, sky, x, y; };
    for (auto d : {Case{"tower-l",2496,1024,508,281},Case{"tower-xl",4096,1024,1588,405},
                   Case{"bunker-l",3008,256,1456,666},Case{"bunker-xl",4288,704,2186,748},
                   Case{"caldera-l",3072,384,1296,861},Case{"caldera-xl",4224,768,1696,1141}}) {
        Settings settings = with(47);
        settings.edition = d.key;
        settings.sky = d.sky;
        const Plan plan(settings);
        const auto rooms = plan.parts(0, d.width);
        require(!rooms.empty() && plan.districts(0,d.width).empty(), "survey instead of fictional district pins");
        for (const auto& r : rooms)
            require(!r.id.empty() && r.x >= 0 && r.x+r.width <= d.width && r.y >= -d.sky &&
                    r.y+r.height <= kDepth && r.width>0 && r.height>0, std::string(d.key)+" invalid room "+r.id);
        const auto full = plan.raster({0,-d.sky,d.width,kDepth+d.sky});
        const auto part = plan.raster({d.x-80,d.y-d.sky-56,160,112});
        for (std::size_t z=0;z<kPlanes;++z)
            for(int y=0;y<112;++y)
                require(std::equal(part[z].begin()+y*160,part[z].begin()+(y+1)*160,
                                   full[z].begin()+(d.y-56+y)*d.width+d.x-80),std::string(d.key)+" clipped across a joint");
        settings.sky -= 64;
        rejects([&] { (void)Plan(settings); }, "a shorter sky would silently lose the crown");
    }
    Settings bad;
    bad.edition="unknown-site";
    rejects([&] { (void)Plan(bad); }, "unknown site must not silently replan");
}
// One number for every platform. A change here is a change to every saved recipe: raise kPlacesVersion with it.
std::uint64_t digest(std::uint64_t seed) {
    std::uint64_t h = 14695981039346656037ULL;
    for (const auto& plane : Plan(with(seed)).raster({-1024, 0, 4096, kDepth})) for (const auto v : plane) h = (h ^ v) * 1099511628211ULL;
    return h;
}
constexpr std::uint64_t kGolden = UINT64_C(1157970741077287683);
} // namespace

int main(int argc, char** argv) {
    try {
        if (argc > 1 && std::string(argv[1]) == "--digest") { std::cout << digest(2027) << '\n'; return 0; }
        // Every part stands alone, so they may be run side by side: test_generation_places windows
        const std::string part = argc > 1 ? argv[1] : "";
        const auto run = [&](const char* name, auto test) { if (part.empty() || part == name) test(); };
        run("windows", windows_agree);
        run("sky", sky_is_only_sky);
        run("slices", slices_join);
        run("sound", cells_are_sound);
        run("plan", districts_belong_together);
        run("extremes", extremes_hold);
        run("ground", ground_stays_ground);
        run("documents", documents_are_checked);
        run("open", catalogue_is_open);
        run("mix", modules_mix);
        run("loads", loads_reach_the_ground);
        run("worlds", worlds_hold);
        run("editions", editions_join);
        run("registries", registries_meet);
        run("pins", pins_hold);
        run("refusals", refusals);
        run("compose", composes_with_gen);
        run("golden", [] { const auto d = digest(2027); require(d == kGolden, "cells changed: digest " + std::to_string(d)); });
        std::cout << "GEN places: " << assertions << " assertions passed\n";
        return 0;
    } catch (const std::exception& error) { std::cerr << "GEN places failed: " << error.what() << '\n'; return 1; }
}
