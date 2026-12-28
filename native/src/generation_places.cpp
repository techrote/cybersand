#include "cybersand/generation_places.hpp"
#include "cybersand/material_finish.hpp"

#include <algorithm>
#include <bit>
#include <cmath>
#include <initializer_list>
#include <stdexcept>
#include <tuple>
#include <utility>

namespace cybersand::generation::places {
#include "generation_places_catalogue.inc"
namespace {
#include "generation_places_canvas.inc"

constexpr int kStride = 1360;      // average length of a district before scale
constexpr int kStorey = 46;

struct Ctrl { double x, y, rough; };                   // natural ground passes through these
struct Grade { int x0, x1; double a, b; };             // ground is cut or filled to this line
struct Site {
    int64_t k = 0;
    uint64_t seed = 0;
    Family family = Family::Wild;
    Era era = Era::Masonry;
    int x0 = 0, x1 = 0, y0 = 0, y1 = 0;
    int kind = 0, form = 0;                            // which kind of place, and which variant of it
    std::string shape;                                 // of its landform
    const Values* ground = nullptr;                    // what the variant says about that landform
    bool right = true;                                 // the ground falls to the right
    std::vector<Ctrl> nat;
    std::vector<Grade> grade;
    std::vector<Anchor> anchors;
    [[nodiscard]] int len() const noexcept { return x1 - x0; }
    [[nodiscard]] int top() const noexcept { return std::min(y0, y1); }
    [[nodiscard]] int toe() const noexcept { return std::max(y0, y1); }
};

// A number the variant sets for its landform, or what the landform would have chosen itself.
double given(const Site& t, const char* name, double otherwise) {
    if (t.ground == nullptr) return otherwise;
    const auto at = t.ground->find(name);
    return at == t.ground->end() ? otherwise : mixd(at->second.lo, at->second.hi, unit(hash(t.seed, static_cast<int64_t>(name_hash(name) >> 1U), 0, 305)));
}
struct Geo;
Geo geo_of(const Settings&) noexcept;
struct Land;                                           // sites of one window and everything asked of the ground
void plan_waterworks(const Settings&, Site&);
void plan_hillside(const Settings&, Site&);
void plan_buried(const Settings&, Site&);
void plan_wild(const Settings&, Site&);
void plan_power(const Settings&, Site&);
void plan_crossing(const Settings&, Site&);
void plan_harbour(const Settings&, Site&);
void plan_colliery(const Settings&, Site&);
void plan_plain(const Settings&, Site&);
void plan_caldera(const Settings&, Site&);
void plan_shelter(const Settings&, Site&);
void plan_campus(const Settings&, Site&);
// Shapes a site's ground in the site's own direction of fall.
struct Lay {
    Site& t; bool flip;
    [[nodiscard]] int x(int u) const noexcept { return flip ? t.x1 - u : t.x0 + u; }
    void natural(std::vector<Ctrl> q) const {
        for (auto& c : q) c.x = x(R(c.x));
        if (flip) std::reverse(q.begin(), q.end());
        t.nat = std::move(q);
    }
    void slope(int a, int b, double ya, double yb) const { if (flip) t.grade.push_back({x(b), x(a), yb, ya}); else t.grade.push_back({x(a), x(b), ya, yb}); }
    void cut(int a, int b, int y) const { slope(a, b, y, y); }
};

int bound(const Settings& s, int64_t k) {              // where district k begins
    const double step = kStride * s.scale;
    return R(static_cast<double>(k) * step + (unit(hash(s.seed, k, 0, 1)) - 0.5) * step * 0.46);
}
int weighted(std::span<const double> w, uint64_t h, int skip_a = -1, int skip_b = -1) {
    const std::size_t N = w.size();
    double sum = 0;
    int only = -1, count = 0;
    for (std::size_t i = 0; i < N; ++i) if (w[i] > 0) { only = static_cast<int>(i); ++count; if (static_cast<int>(i) != skip_a && static_cast<int>(i) != skip_b) sum += w[i]; }
    if (count == 1) return only;
    if (sum <= 0) { skip_b = -1; for (std::size_t i = 0; i < N; ++i) if (static_cast<int>(i) != skip_a) sum += w[i]; }
    double at = unit(h) * sum;
    for (std::size_t i = 0; i < N; ++i) {
        if (static_cast<int>(i) == skip_a || static_cast<int>(i) == skip_b || w[i] <= 0) continue;
        only = static_cast<int>(i);
        if ((at -= w[i]) < 0) break;
    }
    return only;
}
const Settings::Pin* pin_at(const Settings& s, int64_t k) noexcept {
    for (const auto& p : s.pins) if (p.index == k) return &p;
    return nullptr;
}
// Even districts choose freely; odd ones avoid both neighbours. No district has to know the whole strip.
int choose(const Settings& s, std::span<const double> w, int64_t k, uint64_t lane, int Settings::Pin::* pinned) {
    const uint64_t seed = s.seed;
    const auto held = [&](int64_t e) { const auto* p = pin_at(s, e); return p != nullptr ? p->*pinned : -1; };
    if (const int own = held(k); own >= 0) return own;
    const auto pick = [&](int64_t e) { const int own = held(e); return own >= 0 ? own : weighted(w, hash(seed, e, 0, lane)); };
    return (k & 1) == 0 ? pick(k) : weighted(w, hash(seed, k, 0, lane), pick(k - 1), pick(k + 1));
}
const Catalogue& catalogue_of(const Settings& s) noexcept { return *s.catalogue; }
std::vector<double> kind_weights(const Settings& s) {
    const auto& c = catalogue_of(s);
    std::vector<double> w(s.families.begin(), s.families.end());
    for (std::size_t i = kFamilies; i < c.kinds.size(); ++i) { const auto at = s.kinds.find(c.kinds[i].id); w.push_back(at != s.kinds.end() ? at->second : 0); }
    return w;
}
int kind_at(const Settings& s, int64_t k) { return choose(s, kind_weights(s), k, 2, &Settings::Pin::family); }
const LandformSpec& landform_at(const Settings& s, int64_t k) { return *catalogue_of(s).landform(catalogue_of(s).kinds[static_cast<std::size_t>(kind_at(s, k))].landform); }
Family family_of(const std::string& landform) noexcept {          // the hand a landform is built in; `plain` has none of its own
    constexpr std::array<const char*, kFamilies> n{"basins", "benches", "dug", "wild", "cliff", "valley", "quay", "pithead"};
    for (std::size_t i = 0; i < n.size(); ++i) if (landform == n[i]) return static_cast<Family>(i);
    return Family::Colliery;
}
Family family_at(const Settings& s, int64_t k) { const auto& l = landform_at(s, k); return l.id == "plain" || l.id == "caldera" || l.id == "shelter" || l.id == "campus" ? Family::Crossing : family_of(l.id); }      // for tunnels: nothing under plain ground asks for one
bool falls_right(const Settings& s, int64_t k) {
    // Hillsides beside hillsides alternate, so slopes meet as ridges and valleys instead of one endless stair.
    return ((k & 1) != 0) == ((hash(s.seed, 0, 0, 4) & 1U) != 0);
}
int height_at(const Settings& s, int64_t k) {          // ground height where district k-1 meets district k
    const LandformSpec &a = landform_at(s, k - 1), &b = landform_at(s, k);           // what each wants at its high and its low end, and how firmly
    const double left = falls_right(s, k - 1) ? a.low : a.high, right = falls_right(s, k) ? b.high : b.low;
    const double y = (left * a.firm + right * b.firm) / (a.firm + b.firm), j = unit(hash(s.seed, k, 0, 5)) - 0.5;
    return R(484 + (y - 446) * mixd(1, s.relief, 0.8) + j * 70 * s.relief);        // low enough to leave towers a sky
}

int variant_for(const Settings& s, const Site& t);               // needs the rock, which is described below
Site make_site(const Settings& s, int64_t k) {
    Site t;
    t.k = k;
    t.seed = hash(s.seed, k, 0, 9);
    t.kind = kind_at(s, k);
    const auto& kind = catalogue_of(s).kinds[static_cast<std::size_t>(t.kind)];
    t.family = family_of(kind.landform);
    t.era = static_cast<Era>(choose(s, s.eras, k, 3, &Settings::Pin::era));
    t.x0 = bound(s, k); t.x1 = bound(s, k + 1);
    t.y0 = height_at(s, k); t.y1 = height_at(s, k + 1);
    t.right = t.y0 <= t.y1;
    t.nat = {{static_cast<double>(t.x0), static_cast<double>(t.y0), 1.0}, {static_cast<double>(t.x1), static_cast<double>(t.y1), 1.0}};
    const auto* pin = pin_at(s, k);
    t.form = pin != nullptr && pin->form >= 0 ? pin->form : variant_for(s, t);
    const auto& variant = kind.variants[static_cast<std::size_t>(t.form)];
    t.shape = variant.shape; t.ground = &variant.ground;
    if (kind.landform == "basins") plan_waterworks(s, t);
    else if (kind.landform == "benches") plan_hillside(s, t);
    else if (kind.landform == "dug") plan_buried(s, t);
    else if (kind.landform == "wild") plan_wild(s, t);
    else if (kind.landform == "cliff") plan_power(s, t);
    else if (kind.landform == "valley") plan_crossing(s, t);
    else if (kind.landform == "quay") plan_harbour(s, t);
    else if (kind.landform == "pithead") plan_colliery(s, t);
    else if (kind.landform == "caldera") plan_caldera(s, t);
    else if (kind.landform == "shelter") plan_shelter(s, t);
    else if (kind.landform == "campus") plan_campus(s, t);
    else plan_plain(s, t);
    // In a short district a plan may ask for two heights at one place, or in the wrong order. The first asked for stands.
    std::vector<Ctrl> kept{t.nat.front()};
    for (std::size_t i = 1; i + 1 < t.nat.size(); ++i) if (t.nat[i].x >= kept.back().x + 12 && t.nat[i].x <= t.nat.back().x - 12) kept.push_back(t.nat[i]);
    kept.push_back(t.nat.back());
    t.nat = std::move(kept);
    return t;
}

struct Land {
    const Settings& s;
    const Catalogue& c;
    std::vector<Site> sites;
    Land(const Settings& settings, int x0, int x1) : s(settings), c(*settings.catalogue) {
        auto k = static_cast<int64_t>(std::floor(static_cast<double>(x0) / (kStride * s.scale))) - 2;
        while (bound(s, k + 1) <= x0) ++k;
        for (--k; bound(s, k) < x1 + 1; ++k) sites.push_back(make_site(s, k));
        sites.push_back(make_site(s, k));
    }
    [[nodiscard]] const Site& site(int x) const noexcept {
        for (const auto& t : sites) if (x < t.x1) return t;
        return sites.back();
    }
    [[nodiscard]] double lift(double x) const noexcept {     // unevenness of open ground
        return noise1(s.seed, x, 310, 20) * 17 + noise1(s.seed, x, 96, 21) * 7 + noise1(s.seed, x, 23, 22) * 2.2;
    }
    [[nodiscard]] int natural(int x) const noexcept {
        const auto& t = site(x);
        const auto& q = t.nat;
        std::size_t i = 0;
        while (i + 2 < q.size() && x >= q[i + 1].x) ++i;
        const auto slope = [&](std::size_t j) {
            if (j == 0) return (unit(hash(s.seed, t.k, 0, 6)) - 0.5) * 0.35;
            if (j + 1 == q.size()) return (unit(hash(s.seed, t.k + 1, 0, 6)) - 0.5) * 0.35;
            const double a = (q[j].y - q[j - 1].y) / (q[j].x - q[j - 1].x), b = (q[j + 1].y - q[j].y) / (q[j + 1].x - q[j].x);
            return a * b <= 0 ? 0.0 : 2 * a * b / (a + b);
        };
        const double w = q[i + 1].x - q[i].x, u = clamp01((x - q[i].x) / w), u2 = u * u, u3 = u2 * u;
        const double y = (2 * u3 - 3 * u2 + 1) * q[i].y + (u3 - 2 * u2 + u) * w * slope(i) + (3 * u2 - 2 * u3) * q[i + 1].y + (u3 - u2) * w * slope(i + 1);
        return R(y + lift(x) * mixd(q[i].rough, q[i + 1].rough, u));
    }
    [[nodiscard]] int finished(int x) const noexcept {
        const auto& t = site(x);
        for (auto g = t.grade.rbegin(); g != t.grade.rend(); ++g)
            if (x >= g->x0 && x < g->x1) return R(mixd(g->a, g->b, (x - g->x0) / static_cast<double>(g->x1 - g->x0)));
        return natural(x);
    }
    // Soil lies thick in hollows and thin on steep ground.
    [[nodiscard]] int soil(int x) const noexcept {
        const int steep = std::abs(natural(x + 24) - natural(x - 24));
        return std::max(9, R(30 + noise1(s.seed, x, 170, 23) * 14 - steep * 0.35));
    }
    [[nodiscard]] int rock(int x) const noexcept { return natural(x) + soil(x) + 6; }     // where a footing can bear
    [[nodiscard]] Geo geo() const noexcept;
    [[nodiscard]] P geology(int x, int y, int ground, int cover) const noexcept;
};
#include "generation_places_ground.inc"
Geo geo_of(const Settings& s) noexcept { return {s.seed, (s.rock - 0.5) * 380}; }
Geo Land::geo() const noexcept { return geo_of(s); }
// Which way of building suits the ground and the period here. If nothing does, anything may.
int variant_for(const Settings& s, const Site& t) {
    const auto& list = catalogue_of(s).kinds[static_cast<std::size_t>(t.kind)].variants;
    const int mx = (t.x0 + t.x1) / 2;
    const double bedrock = basement(geo_of(s), mx) - (t.y0 + t.y1) / 2.0;
    std::vector<double> w, all;
    double sum = 0;
    for (const auto& v : list) {
        bool ok = true;
        for (const auto& [n, q] : v.when) {
            if (n == "era") { ok = ok && (static_cast<unsigned>(q.first) >> static_cast<unsigned>(t.era) & 1U) != 0U; continue; }
            const double is = n == "bedrock" ? bedrock : n == "rock" ? s.rock : n == "depth" ? s.depth : n == "skyline" ? s.skyline : n == "cladding" ? s.cladding : n == "mixing" ? s.mixing : n == "wear" ? s.wear : n == "water" ? s.water : n == "relief" ? s.relief : n == "length" ? t.len() : std::abs(t.y1 - t.y0);
            ok = ok && is >= q.first && is <= q.second;
        }
        w.push_back(ok ? v.weight : 0); all.push_back(1); sum += w.back();
    }
    return weighted(sum > 0 ? w : all, hash(t.seed, 0, 0, 306));
}
#include "generation_places_parts.inc"
#include "generation_places_under.inc"
#include "generation_places_yard.inc"
#include "generation_places_host.inc"
#include "generation_places_modules.inc"
#include "generation_places_waterworks.inc"
#include "generation_places_hillside.inc"
#include "generation_places_buried.inc"
#include "generation_places_wild.inc"
#include "generation_places_power.inc"
#include "generation_places_crossing.inc"
#include "generation_places_harbour.inc"
#include "generation_places_colliery.inc"
#include "generation_places_caldera.inc"
#include "generation_places_shelter.inc"
#include "generation_places_campus.inc"
#include "generation_places_plain.inc"
#include "generation_places_far.inc"
#include "generation_places_fittings.inc"
#include "generation_places_research.inc"
#include "generation_places_refuge.inc"
#include "generation_places_works.inc"
#include "generation_places_editions.inc"
} // namespace
#include "generation_places_shipped.inc"

struct Plan::Impl { Settings settings; const editions::Drawing* site = nullptr; uint64_t fingerprint = 0; };

Plan::Plan(const Settings& given_) : impl_(std::make_unique<Impl>()) {
    Settings s = given_;
    if (s.catalogue == nullptr) s.catalogue = shipped_catalogue();
    const Catalogue& c = *s.catalogue;
    const auto need = [](bool ok, const char* why) { if (!ok) throw std::invalid_argument(why); };
    const auto in = [](double v, double a, double b) { return std::isfinite(v) && v >= a && v <= b; };
    need(in(s.relief, 0.5, 1.5), "places relief must be 0.5 to 1.5");
    need(in(s.scale, 0.75, 1.5), "places scale must be 0.75 to 1.5");
    need(in(s.wear, 0, 1), "places wear must be 0 to 1");
    need(in(s.cladding, 0, 1), "places cladding must be 0 to 1");
    need(in(s.water, 0, 1), "places water must be 0 to 1");
    need(in(s.skyline, 0.5, 1.75), "places skyline must be 0.5 to 1.75");
    need(in(s.depth, 0, 1), "places depth must be 0 to 1");
    need(in(s.mixing, 0, 1), "places mixing must be 0 to 1");
    need(in(s.rock, 0, 1), "places rock must be 0 to 1");
    need(s.sky >= 0 && s.sky <= kSky, "places sky must be 0 to 1024 rows");
    need(s.pins.size() <= kMaxPins, "places holds at most 64 pinned districts");
    for (std::size_t i = 0; i < s.pins.size(); ++i) {
        const auto& p = s.pins[i];
        need(p.index > -kReach && p.index < kReach, "a pinned district is out of reach");
        need(p.family >= -1 && p.family < static_cast<int>(c.kinds.size()) && p.era >= -1 && p.era < static_cast<int>(kEras), "a pinned district names an unknown family or era");
        need(p.form == -1 || (p.family >= 0 && p.form >= 0 && p.form < static_cast<int>(c.kinds[static_cast<std::size_t>(p.family)].variants.size())), "a pinned form belongs to a pinned family that has it");
        for (std::size_t j = 0; j < i; ++j) need(s.pins[j].index != p.index, "a district is pinned twice");
    }
    double f = 0, e = 0;
    for (const auto v : s.families) { need(in(v, 0, 100), "a places family weight must be 0 to 100"); f += v; }
    for (const auto& [n, v] : s.kinds) { need(c.kind(n) >= static_cast<int>(kFamilies), "places gives a weight to a kind of place there is not"); need(in(v, 0, 100), "a places kind weight must be 0 to 100"); f += v; }
    if (!s.fills) for (const auto& k : c.kinds) for (const auto& v : k.variants) for (const auto& r : v.rules) need(r.module != "gen", "a `gen` part needs a host that knows GEN's modules");
    for (const auto v : s.eras) { need(in(v, 0, 100), "a places era weight must be 0 to 100"); e += v; }
    need(f > 0, "places needs at least one family");
    need(e > 0, "places needs at least one era");
    impl_->site = editions::drawing(s);
    impl_->settings = s;
    uint64_t h = mix(kPlacesVersion);
    const auto add = [&](double v) { h = mix(h ^ std::bit_cast<uint64_t>(v == 0 ? 0.0 : v)); };
    h = mix(h ^ s.seed ^ c.fingerprint);
    for (const auto& [n, v] : s.kinds) { h = mix(h ^ name_hash(n)); add(v); }
    for (const auto v : s.families) add(v);
    for (const auto v : s.eras) add(v);
    add(s.relief); add(s.scale); add(s.wear); add(s.cladding); add(s.water); add(s.skyline); add(s.depth); add(s.mixing); add(s.rock);
    if (s.sky != 0) add(s.sky);
    if (impl_->site) h = mix(h ^ name_hash(s.edition));
    auto pins = s.pins;
    std::sort(pins.begin(), pins.end(), [](const auto& a, const auto& b) { return a.index < b.index; });
    for (const auto& p : pins) { h = mix(h ^ static_cast<uint64_t>(p.index)); h = mix(h ^ static_cast<uint64_t>((p.family + 1) * 10000 + (p.form + 1) * 100 + p.era + 1)); }
    impl_->fingerprint = h;
}
Plan::~Plan() = default;
Plan::Plan(Plan&&) noexcept = default;
Plan& Plan::operator=(Plan&&) noexcept = default;
const Settings& Plan::settings() const noexcept { return impl_->settings; }
std::uint64_t Plan::fingerprint() const noexcept { return impl_->fingerprint; }

std::vector<District> Plan::districts(int x0, int x1) const {
    if (x0 >= x1 || x0 < -kReach || x1 > kReach) throw std::invalid_argument("places window is empty or out of reach");
    std::vector<District> out;
    if (impl_->site) return out;  // A finite drawing has rooms instead of pinnable districts.
    for (const auto& t : Land(impl_->settings, x0, x1).sites) {
        if (t.x1 <= x0 || t.x0 >= x1) continue;
        const auto& kind = impl_->settings.catalogue->kinds[static_cast<std::size_t>(t.kind)];
        out.push_back({t.k, static_cast<Family>(t.kind), t.era, t.x0, t.x1, t.y0, t.y1, t.right, static_cast<std::uint32_t>(t.seed), t.form, kind.id, kind.variants[static_cast<std::size_t>(t.form)].id, t.anchors});
    }
    return out;
}
std::vector<Part> Plan::parts(int x0, int x1) const {
    if (x0 >= x1 || x0 < -kReach || x1 > kReach) throw std::invalid_argument("places window is empty or out of reach");
    std::vector<Part> out;
    if (const auto* site = impl_->site) {
        Canvas survey({0, 0, 0, 0});
        survey.survey = &out;
        site->build(survey, impl_->settings.seed, site->xl);
        std::erase_if(out, [&](const Part& p) { return p.x >= x1 || p.x + p.width <= x0; });
        for (auto& p : out) p.y -= impl_->settings.sky;
        return out;
    }
    const Land land(impl_->settings, x0, x1);
    for (const auto& t : land.sites) {
        if (t.x1 <= x0 || t.x0 >= x1) continue;
        Canvas none({t.x0, 0, 0, 0});
        Kit k(land, t, none, !t.right);
        for (auto& p : plan_district(k).parts) {
            auto q = p.note;
            q.x = k.p.flip ? k.p.ox - q.x - q.width : k.p.ox + q.x;
            for (auto* list : {&q.bearing, &q.cover}) for (auto& a : *list) a.x = k.x(a.x);
            out.push_back(std::move(q));
        }
    }
    return out;
}
std::vector<std::string> standing_modules(const Catalogue& c) {
    std::vector<std::string> out;
    for (const auto& m : c.modules) if (!m.joins && m.id != "gen" && std::find(m.on.begin(), m.on.end(), "ground") != m.on.end()) out.push_back(m.id);
    return out;
}
std::vector<Paint> draw_part(const std::shared_ptr<const Catalogue>& base, const std::string& module, int width, int height, const std::map<std::string, double>& set, Era era, std::uint64_t seed) {
    auto c = std::make_shared<Catalogue>(*base);
    const auto* m = c->module(module);
    if (m == nullptr || width < 8 || width > 1024 || height < 8 || height > 640) throw std::invalid_argument("places: there is no such part, or its box is not 8 to 1024 by 8 to 640 cells");
    RuleSpec r;
    r.id.append("it"); r.module = module; r.on.append("ground"); r.width = {false, static_cast<double>(width), static_cast<double>(width), {}};
    for (const auto& [n, v] : set) {
        const auto p = std::find_if(m->parameters.begin(), m->parameters.end(), [&](const auto& q) { return q.name == n; });
        if (p == m->parameters.end()) throw std::invalid_argument("places: `" + module + "` has no setting `" + n + "`");
        if (p->standard.text) { if (!(v >= 0 && v < static_cast<double>(p->standard.names.size()))) throw std::invalid_argument(places_text({"places: `", n, "` counts from 0 to ", std::to_string(p->standard.names.size() - 1)})); r.set[n] = {true, 0, 0, {p->standard.names[static_cast<std::size_t>(v)]}}; }
        else { if (!(v >= p->lo && v <= p->hi)) throw std::invalid_argument(places_text({"places: `", n, "` must be ", plain(p->lo), " to ", plain(p->hi)})); r.set[n] = {false, v, v, {}}; }
    }
    VariantSpec one;
    one.id.append("one"); one.shape.append("level"); one.ground["share"] = {false, 0.95, 0.95, {}}; one.rules.push_back(std::move(r));
    KindSpec kind;
    kind.id.append("one-part"); kind.landform.append("plain"); kind.variants.push_back(std::move(one));
    c->kinds.push_back(std::move(kind));
    Settings s;
    s.seed = seed; s.families.fill(0); s.eras.fill(0); s.eras[static_cast<std::size_t>(era)] = 1; s.kinds["one-part"] = 1; s.scale = 1.5; s.relief = 0.5; s.catalogue = std::move(c);
    const Plan plan(s);
    const auto d = plan.districts(0, 1).front();
    int x = kReach;                                      // a part made of parts begins where the first of them does
    for (const auto& p : plan.parts(d.x0 + 1, d.x1 - 1)) if (p.on == "ground") x = std::min(x, p.x);
    if (x < kReach) return std::move(plan.raster({x, std::max(0, plan.finished_ground(x + width / 2) - height), width, height})[0]);
    throw std::invalid_argument(places_text({"places: `", module, "` does not fit a box of ", std::to_string(width), " by ", std::to_string(height)}));
}
int kind_index(const Catalogue& c, std::string_view kind) noexcept { return c.kind(kind); }
int variant_index(const Catalogue& c, int kind, std::string_view variant) noexcept {
    if (kind < 0 || kind >= static_cast<int>(c.kinds.size())) return -1;
    const auto& list = c.kinds[static_cast<std::size_t>(kind)].variants;
    for (std::size_t i = 0; i < list.size(); ++i) if (list[i].id == variant) return static_cast<int>(i);
    return -1;
}
std::size_t kind_count(const Catalogue& c) noexcept { return c.kinds.size(); }
int Plan::natural_ground(int x) const { return impl_->site ? editions::grade(*impl_->site, x) : Land(impl_->settings, x, x + 1).natural(x); }
int Plan::finished_ground(int x) const { return impl_->site ? editions::grade(*impl_->site, x) : Land(impl_->settings, x, x + 1).finished(x); }

std::vector<std::int32_t> Plan::ground(int x, int width) const {
    if (width < 1 || width > 8192 || x < -kReach || x + width > kReach) throw std::invalid_argument("places window is empty or out of reach");
    if (const auto* site = impl_->site) {
        std::vector<std::int32_t> grade;
        grade.reserve(static_cast<std::size_t>(width));
        for (int i = 0; i < width; ++i) grade.push_back(editions::grade(*site, x + i));
        return grade;
    }
    const Land land(impl_->settings, x, x + width);
    std::vector<std::int32_t> out;
    out.reserve(static_cast<std::size_t>(width));
    for (int u = 0; u < width; ++u) out.push_back(land.finished(x + u));
    return out;
}

std::array<std::vector<Paint>, kPlanes> Plan::raster(const RectI64& r) const {
    if (r.width < 1 || r.height < 1 || r.width > 8192 || r.width * r.height > kMaxCells || r.x < -kReach || r.x + r.width > kReach ||
        r.y < -impl_->settings.sky || r.y + r.height > kDepth) throw std::invalid_argument("places window is empty, too large or out of reach");
    if (const auto* site = impl_->site) {
        Canvas c({r.x, r.y + impl_->settings.sky, r.width, r.height});
        site->build(c, impl_->settings.seed, site->xl);
        for (const int p : {PLAY, REAR, MID, FAR}) {
            if (c.x0 < 0) c.box(p, c.x0, c.y0, -c.x0, c.h, 0);
            if (c.x0 + c.w > site->width) c.box(p, site->width, c.y0, c.x0 + c.w - site->width, c.h, 0);
        }
        return std::move(c.a);
    }
    // Turf looks at the cell above the ground and grows a few cells up from it, so a window cut across it needs to see both.
    constexpr std::int64_t rim = 8;
    const std::int64_t above = std::min(rim, r.y + impl_->settings.sky), below = std::min(rim, kDepth - r.y - r.height);
    Canvas c({r.x, r.y - above, r.width, r.height + above + below});
    const Land land(impl_->settings, c.x0 - 64, c.x0 + c.w + 64);
    draw_far(land, c);
    draw_ground(land, c);
    draw_caves(land, c);
    for (const auto& t : land.sites) district(land, t, c);
    dress_ground(land, c);
    for (auto& plane : c.a) {
        plane.erase(plane.begin(), plane.begin() + static_cast<std::ptrdiff_t>(above * r.width));
        plane.resize(static_cast<std::size_t>(r.width * r.height));
    }
    return std::move(c.a);
}

std::vector<Rectangle> rectangles(std::span<const Paint> cells, int w, int h) {
    if (w < 1 || h < 1 || cells.size() != static_cast<std::size_t>(w) * static_cast<std::size_t>(h)) throw std::invalid_argument("rectangles need a complete plane");
    const auto at = [&](int x, int y) { return static_cast<std::size_t>(y) * static_cast<std::size_t>(w) + static_cast<std::size_t>(x); };
    // The commonest tone of each fully painted tile goes down first and detail over it, as a person would draw it.
    // Which tile suits depends on the picture, so a few are tried and the shortest list wins.
    std::vector<Rectangle> best;
    for (const int tile : {16, 32, 64}) {
        std::vector<Rectangle> out;
        std::vector<Paint> now(cells.size(), 0);
        for (int ty = 0; ty < h; ty += tile) {
            const int th = std::min(tile, h - ty);
            Rectangle run{0, 0, 0, 0, 0};
            for (int tx = 0; tx < w; tx += tile) {
                const int tw = std::min(tile, w - tx);
                Paint top = 0;
                bool full = true;
                struct Tone { Paint v; int n; };
                std::vector<Tone> used;
                for (int y = ty; y < ty + th; ++y) for (int x = tx; x < tx + tw; ++x) {
                    const auto v = cells[at(x, y)];
                    full = full && v != 0;
                    std::size_t i = 0;
                    while (i < used.size() && used[i].v != v) ++i;
                    if (i == used.size()) used.push_back({v, 0});
                    ++used[i].n;
                }
                int most = 0;
                if (full) for (const auto& tone : used) if (tone.n > most) { most = tone.n; top = tone.v; }
                if (run.width > 0 && top == run.paint && full) run.width += tw;
                else { if (run.width > 0) out.push_back(run); run = full ? Rectangle{tx, ty, tw, th, top} : Rectangle{0, 0, 0, 0, 0}; }
                if (full) for (int y = ty; y < ty + th; ++y) std::fill_n(now.begin() + static_cast<std::ptrdiff_t>(at(tx, y)), tw, top);
            }
            if (run.width > 0) out.push_back(run);
        }
        for (int y = 0; y < h; ++y) for (int x = 0; x < w; ++x) {
            const auto v = cells[at(x, y)];
            if (now[at(x, y)] == v) continue;
            // Grow across then down, and the other way. A piece may lie over cells that are already right only while
            // that wins something: a plane also has a limit on how often its cells may be written.
            struct Grown { int w, h, gain; };
            const auto grow = [&](bool across, bool over) {
                const auto same = [&](int p, int q) { return cells[at(p, q)] == v && (over || now[at(p, q)] != v); };
                int gw = 1, gh = 1;
                if (across) { while (x + gw < w && same(x + gw, y)) ++gw; for (bool ok = true; ok && y + gh < h; gh += ok) for (int q = 0; q < gw && ok; ++q) ok = same(x + q, y + gh); }
                else { while (y + gh < h && same(x, y + gh)) ++gh; for (bool ok = true; ok && x + gw < w; gw += ok) for (int q = 0; q < gh && ok; ++q) ok = same(x + gw, y + q); }
                int n = 0;
                for (int q = 0; q < gh; ++q) for (int p = 0; p < gw; ++p) n += now[at(x + p, y + q)] != v;
                return Grown{gw, gh, n};
            };
            Grown pick{0, 0, 0};
            for (const bool over : {true, false}) for (const bool across : {true, false}) {
                const auto g = grow(across, over);
                if (g.gain * 3 >= g.w * g.h && g.gain > pick.gain) pick = g;
            }
            const int rw = pick.w, rh = pick.h;
            for (int q = 0; q < rh; ++q) std::fill_n(now.begin() + static_cast<std::ptrdiff_t>(at(x, y + q)), rw, v);
            out.push_back({x, y, rw, rh, v});
        }
        if (best.empty() || out.size() < best.size()) best = std::move(out);
    }
    return best;
}
const char* family_name(Family f) noexcept {
    constexpr std::array<const char*, kFamilies> n{"waterworks", "hillside", "buried", "wild", "power", "crossing", "harbour", "colliery"};
    return n[static_cast<std::size_t>(f)];
}
int form_count(Family f) noexcept { const auto& k = shipped_catalogue()->kinds; return static_cast<std::size_t>(f) < k.size() ? static_cast<int>(k[static_cast<std::size_t>(f)].variants.size()) : 0; }
const char* form_name(Family f, int form) noexcept { return form >= 0 && form < form_count(f) ? shipped_catalogue()->kinds[static_cast<std::size_t>(f)].variants[static_cast<std::size_t>(form)].id.c_str() : ""; }
const char* era_name(Era e) noexcept {
    constexpr std::array<const char*, kEras> n{"masonry", "civic", "concrete"};
    return n[static_cast<std::size_t>(e)];
}
} // namespace cybersand::generation::places
