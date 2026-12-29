// The open part of GEN Places: what may be built, of what, and by which rules, as data. One document describes the places that
// ship and the ones an author adds; a recipe carries only the difference. Nothing below knows any particular kind of place.
//
//   module   something that can be built. It says which sockets it stands on, what can be set, and which sockets it offers.
//   socket   where something else may be fixed: a role, tags, a facing and an extent, as native module attachments have.
//   rule     "put this module on such sockets, this often, this wide, set like so". Rules run in order, each on what stands.
//   kind     a landform and variants, each a list of rules. Harbour is one; so is anything a recipe defines.
namespace {
// Build text by appending. GCC 13 can implement a prefix on a temporary
// string as insert(), importing GLIBCXX_3.4.31 above our Linux 3.4.30 floor.
void append_text(std::string& out, std::initializer_list<std::string_view> parts) {
    for (const auto part : parts) out.append(part);
}
std::string places_text(std::initializer_list<std::string_view> parts) {
    std::string out;
    append_text(out, parts);
    return out;
}
struct Json {
    enum Type : std::uint8_t { Null, Bool, Number, Text, List, Object } type = Null;
    double number = 0;
    std::string text;
    std::vector<Json> list;
    std::vector<std::pair<std::string, Json>> object;
    [[nodiscard]] const Json* find(std::string_view key) const noexcept { for (const auto& [k, v] : object) if (k == key) return &v; return nullptr; }
};
[[noreturn]] void refuse(const std::string& where, const std::string& why) { throw std::invalid_argument("places catalogue: " + where + ": " + why); }
struct Reader {
    std::string_view s;
    std::size_t at = 0;
    int values = 0;
    void space() { while (at < s.size() && (s[at] == ' ' || s[at] == '\n' || s[at] == '\t' || s[at] == '\r')) ++at; }
    [[noreturn]] void bad(const char* why) const { refuse(places_text({"character ", std::to_string(at)}), why); }
    char next() { space(); if (at >= s.size()) bad("the document ends too early"); return s[at]; }
    std::string text() {
        std::string out;
        for (++at; ; ++at) {
            if (at >= s.size()) bad("a text is not closed");
            if (s[at] == '"') { ++at; return out; }
            if (s[at] == '\\') {
                if (++at >= s.size()) bad("a text is not closed");
                if (s[at] == 'u') { if (at + 4 >= s.size()) bad("a text is not closed"); out += '?'; at += 4; } else out += s[at] == 'n' ? '\n' : s[at] == 't' ? '\t' : s[at] == 'r' || s[at] == 'b' || s[at] == 'f' ? ' ' : s[at];
            } else out += s[at];
        }
    }
    double number() {                                              // plain arithmetic, so every platform and locale reads the same value
        const bool minus = s[at] == '-';
        if (minus) ++at;
        double v = 0, scale = 1;
        int digits = 0, exponent = 0;
        while (at < s.size() && s[at] >= '0' && s[at] <= '9') { v = v * 10 + (s[at++] - '0'); ++digits; }
        if (at < s.size() && s[at] == '.') for (++at; at < s.size() && s[at] >= '0' && s[at] <= '9'; ++at) { if (++digits > 17) continue; v = v * 10 + (s[at] - '0'); scale *= 10; }
        if (digits == 0) bad("expected a value");
        if (at < s.size() && (s[at] == 'e' || s[at] == 'E')) {
            const bool down = ++at < s.size() && s[at] == '-';
            if (at < s.size() && (s[at] == '-' || s[at] == '+')) ++at;
            while (at < s.size() && s[at] >= '0' && s[at] <= '9' && exponent < 100) exponent = exponent * 10 + (s[at++] - '0');
            for (int i = 0; i < exponent; ++i) if (down) scale *= 10; else v *= 10;
        }
        return (minus ? -v : v) / scale;
    }
    Json value(int depth = 0) {
        if (depth > 24) bad("nested too deeply");
        if (++values > 40000) bad("too many values");
        Json out;
        const char c = next();
        if (c == '"') { out.type = Json::Text; out.text = text(); }
        else if (c == '{') {
            out.type = Json::Object; ++at;
            while (next() != '}') {
                if (s[at] != '"') bad("expected a name");
                auto key = text();
                if (next() != ':') bad("expected a colon");
                ++at;
                if (out.find(key) != nullptr) bad("a name is used twice");
                out.object.emplace_back(std::move(key), value(depth + 1));
                if (next() == ',') ++at; else if (s[at] != '}') bad("expected a comma");
            }
            ++at;
        } else if (c == '[') {
            out.type = Json::List; ++at;
            while (next() != ']') { out.list.push_back(value(depth + 1)); if (next() == ',') ++at; else if (s[at] != ']') bad("expected a comma"); }
            ++at;
        } else if (s.substr(at, 4) == "true") { out.type = Json::Bool; out.number = 1; at += 4; }
        else if (s.substr(at, 5) == "false") { out.type = Json::Bool; at += 5; }
        else if (s.substr(at, 4) == "null") at += 4;
        else { out.type = Json::Number; out.number = number(); }
        return out;
    }
};
std::string quoted(std::string_view v) { std::string out = "\""; for (const char c : v) { if (c == '"' || c == '\\') out += '\\'; out += c == '\n' ? ' ' : c; } return out + "\""; }
std::string plain(double v) {
    const auto whole = static_cast<std::int64_t>(v);
    if (static_cast<double>(whole) == v) return std::to_string(whole);
    const auto n = static_cast<std::int64_t>(std::floor(std::abs(v) * 1000 + 0.5));
    auto tail = std::to_string(1000 + n % 1000).substr(1);
    while (tail.back() == '0') tail.pop_back();
    return places_text({v < 0 ? "-" : "", std::to_string(n / 1000), ".", tail});
}
std::uint64_t name_hash(std::string_view v) noexcept { std::uint64_t h = 14695981039346656037ULL; for (const char c : v) h = (h ^ static_cast<unsigned char>(c)) * 1099511628211ULL; return h; }
bool identifier(std::string_view v) noexcept { return !v.empty() && v.size() <= 48 && std::all_of(v.begin(), v.end(), [](char c) { return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_'; }); }
} // namespace

// A number, a range somebody may roll in, or one of several names.
struct Setting {
    bool text = false;
    double lo = 0, hi = 0;
    std::vector<std::string> names;
};
using Values = std::map<std::string, Setting>;
struct ParameterSpec { std::string name; Setting standard; double lo = 0, hi = 0; std::string what; };       // for names: the standard lists what there is
struct ModuleSpec {
    std::string id, what;
    std::uint32_t version = 1;
    std::vector<std::string> on, offers;
    double narrow = 20, wide = 900;                      // what it can be, in cells
    Setting width;                                      // what it likes to be
    std::vector<ParameterSpec> parameters;
    bool joins = false;                                 // runs from one socket to another
};
struct RuleSpec {
    std::string id, module, before, on, to, take = "one", align = "any", order = "any", style = "same";
    std::vector<std::string> needs, gives;               // services, for the runs that are laid at the end
    std::vector<std::string> of, without, to_of;         // part names or tags a socket must, or must not, carry
    Setting count{false, 1, 1, {}}, width, share, gap{false, 4, 18, {}}, inset;
    double chance = 1, dense = 1;
    std::map<std::string, std::pair<double, double>> when;
    Values set;
};
struct StampSpec {
    int w = 0, h = 0;
    std::vector<std::uint16_t> cells;                    // material IDs, row by row. Empty lets what is behind it stand
    bool mirror = false;
    struct Joint { std::string role; std::vector<std::string> tags; int facing, u0, y0, u1, y1; };       // facing: 0 up, 1 down, 2 left, 3 right
    std::vector<Joint> joints;
};
struct StyleSpec { int base = 2; std::vector<std::pair<std::string, Paint>> paint; };
struct ServiceSpec { Paint body = 0; int thick = 1; bool slung = false; };
struct VariantSpec { std::string id, title, shape; std::map<std::string, std::pair<double, double>> when; Values ground; std::vector<RuleSpec> rules; double weight = 1; };
struct KindSpec { std::string id, title, what, landform, style; double weight = 0; std::vector<VariantSpec> variants; };
struct LandformSpec { std::string id, what; std::vector<std::string> shapes, offers; std::vector<ParameterSpec> parameters; double high = 360, low = 520, firm = 1; };

class Catalogue {
public:
    std::vector<ModuleSpec> modules;
    std::vector<LandformSpec> landforms;
    std::vector<KindSpec> kinds;
    std::map<std::string, std::vector<RuleSpec>> assemblies;       // modules made of rules
    std::map<std::string, StampSpec> stamps;                       // modules made of cells
    std::map<std::string, StyleSpec> styles;
    std::vector<std::pair<std::string, ServiceSpec>> services;     // the first four are power, steam, water and air
    std::uint64_t fingerprint = 0;
    [[nodiscard]] const ModuleSpec* module(std::string_view id) const noexcept { for (const auto& m : modules) if (m.id == id) return &m; return nullptr; }
    [[nodiscard]] const LandformSpec* landform(std::string_view id) const noexcept { for (const auto& m : landforms) if (m.id == id) return &m; return nullptr; }
    [[nodiscard]] int kind(std::string_view id) const noexcept { for (std::size_t i = 0; i < kinds.size(); ++i) if (kinds[i].id == id) return static_cast<int>(i); return -1; }
};
constexpr std::size_t kMaxRules = 64, kMaxCatalogueText = 1U << 20U;

namespace {
void only_fields(const Json& v, std::initializer_list<const char*> names, const std::string& where) {
    if (v.type != Json::Object) refuse(where, "expected an object");
    for (const auto& [k, _] : v.object) if (std::find_if(names.begin(), names.end(), [&](const char* n) { return k == n; }) == names.end()) refuse(where, "unknown entry `" + k + "`");
}
double number_in(const Json& v, double lo, double hi, const std::string& where) {
    if (v.type != Json::Number && v.type != Json::Bool) refuse(where, "expected a number");
    if (!(v.number >= lo && v.number <= hi)) refuse(where, places_text({"must be ", plain(lo), " to ", plain(hi)}));
    return v.number;
}
std::string word(const Json& v, const std::string& where) { if (v.type != Json::Text || v.text.empty() || v.text.size() > 200) refuse(where, "expected a name"); return v.text; }
std::string id_word(const Json& v, const std::string& where) { auto out = word(v, where); if (!identifier(out)) refuse(where, "names use a-z, 0-9, - and _"); return out; }
std::vector<std::string> words(const Json& v, const std::string& where) {
    std::vector<std::string> out;
    if (v.type == Json::Text) out.push_back(word(v, where));
    else if (v.type == Json::List && v.list.size() <= 32) for (const auto& e : v.list) out.push_back(word(e, where)); else refuse(where, "expected a name or a list of names");
    return out;
}
Setting range_of(const Json& v, double lo, double hi, const std::string& where) {
    if (v.type == Json::List) {
        if (v.list.size() != 2) refuse(where, "a range has two numbers");
        Setting s{false, number_in(v.list[0], lo, hi, where), number_in(v.list[1], lo, hi, where), {}};
        if (s.hi < s.lo) refuse(where, "a range runs from the smaller to the larger number");
        return s;
    }
    const double n = number_in(v, lo, hi, where);
    return {false, n, n, {}};
}
Setting setting_of(const Json& v, const ParameterSpec& p, const std::string& where) {
    if (!p.standard.text) return range_of(v, p.lo, p.hi, where);
    Setting s{true, 0, 0, words(v, where)};
    if (s.names.empty()) refuse(where, "needs at least one name");
    if (p.hi > 0) for (const auto& n : s.names) if (std::find(p.standard.names.begin(), p.standard.names.end(), n) == p.standard.names.end() && n != "auto") {        // hi 0: any name goes
        std::string all; for (const auto& o : p.standard.names) all += " " + o;
        refuse(where, "unknown `" + n + "`; there are:" + all);
    }
    return s;
}
Values values_of(const Json& v, const std::vector<ParameterSpec>& known, const std::string& where) {
    if (v.type != Json::Object) refuse(where, "expected an object");
    Values out;
    for (const auto& [k, e] : v.object) {
        const auto p = std::find_if(known.begin(), known.end(), [&](const auto& q) { return q.name == k; });
        if (p == known.end()) { std::string all; for (const auto& q : known) all += " " + q.name; refuse(where, "unknown setting `" + k + "`; there are:" + all); }
        out[k] = setting_of(e, *p, where + "." + k);
    }
    return out;
}
using When = std::map<std::string, std::pair<double, double>>;
constexpr std::array<const char*, 3> kEraWords{"masonry", "civic", "concrete"};
When when_from(const Json& v, std::initializer_list<const char*> known, const std::string& where) {
    if (v.type != Json::Object) refuse(where, "expected an object");
    When out;
    for (const auto& [k, q] : v.object) {
        if (k == "era") {
            unsigned mask = 0;
            for (const auto& n : words(q, where + ".era")) { const auto at = std::find_if(kEraWords.begin(), kEraWords.end(), [&](const char* e) { return n == e; }); if (at == kEraWords.end()) refuse(where + ".era", "unknown period `" + n + "`"); mask |= 1U << static_cast<unsigned>(at - kEraWords.begin()); }
            out[k] = {mask, 0};
            continue;
        }
        if (std::find_if(known.begin(), known.end(), [&](const char* n) { return k == n; }) == known.end()) { std::string all = " era"; for (const auto* n : known) all += std::string(" ") + n; refuse(where, "unknown condition `" + k + "`; there are:" + all); }
        const auto s = range_of(q, -1e6, 1e6, where + "." + k);
        out[k] = {s.lo, s.hi};
    }
    return out;
}
void rule_from(RuleSpec& r, const Json& v, const Catalogue& c, const std::string& where) {       // over whatever r already says
    only_fields(v, {"id", "module", "before", "on", "of", "without", "to", "to_of", "take", "align", "order", "style", "count", "width", "share", "gap", "inset", "chance", "dense", "when", "set", "needs", "gives"}, where);
    const auto choice = [&](const char* key, std::string& to, std::initializer_list<const char*> of) {
        const auto* e = v.find(key);
        if (e == nullptr) return;
        to = word(*e, where + "." + key);
        if (std::find_if(of.begin(), of.end(), [&](const char* n) { return to == n; }) == of.end()) { std::string all; for (const auto* n : of) all += std::string(" ") + n; refuse(where + "." + key, "unknown `" + to + "`; there are:" + all); }
    };
    if (const auto* e = v.find("module")) r.module = id_word(*e, where + ".module");
    if (const auto* e = v.find("before")) r.before = id_word(*e, where + ".before");
    if (const auto* e = v.find("on")) r.on = id_word(*e, where + ".on");
    if (const auto* e = v.find("to")) r.to = id_word(*e, where + ".to");
    if (const auto* e = v.find("of")) r.of = words(*e, where + ".of");
    if (const auto* e = v.find("without")) r.without = words(*e, where + ".without");
    if (const auto* e = v.find("to_of")) r.to_of = words(*e, where + ".to_of");
    for (const auto& [key, list] : {std::pair{"needs", &r.needs}, std::pair{"gives", &r.gives}}) if (const auto* e = v.find(key)) {
        *list = words(*e, where + "." + key);
        for (const auto& n : *list) if (std::none_of(c.services.begin(), c.services.end(), [&](const auto& q) { return q.first == n; })) refuse(where + "." + key, "unknown service `" + n + "`");
    }
    choice("take", r.take, {"one", "each", "fill", "pack", "all"});
    choice("align", r.align, {"any", "start", "end", "middle"});
    choice("order", r.order, {"any", "first", "last", "widest", "highest", "lowest"});
    if (const auto* e = v.find("style")) { r.style = id_word(*e, where + ".style"); if (r.style != "same" && r.style != "later" && r.style != "mixed" && !c.styles.contains(r.style)) refuse(where + ".style", "unknown style `" + r.style + "`"); }
    if (const auto* e = v.find("count")) r.count = range_of(*e, 0, 64, where + ".count");
    if (const auto* e = v.find("width")) r.width = range_of(*e, 1, 4096, where + ".width");
    if (const auto* e = v.find("share")) r.share = range_of(*e, 0, 1, where + ".share");
    if (const auto* e = v.find("gap")) r.gap = range_of(*e, 0, 1000, where + ".gap");
    if (const auto* e = v.find("inset")) r.inset = range_of(*e, -200, 1000, where + ".inset");
    if (const auto* e = v.find("chance")) r.chance = number_in(*e, 0, 1, where + ".chance");
    if (const auto* e = v.find("dense")) r.dense = number_in(*e, 0, 1, where + ".dense");
    if (const auto* e = v.find("when")) r.when = when_from(*e, {"rock", "depth", "skyline", "cladding", "mixing", "wear", "water", "relief", "length", "extent"}, where + ".when");
    const auto* m = c.module(r.module);
    if (m == nullptr) refuse(where, r.module.empty() ? "names no module" : "unknown module `" + r.module + "`");
    if (r.on.empty()) refuse(where, "says nothing about what it stands `on`");
    if (std::find(m->on.begin(), m->on.end(), r.on) == m->on.end() && std::find(m->on.begin(), m->on.end(), "any") == m->on.end()) { std::string all; for (const auto& o : m->on) all += " " + o; refuse(where + ".on", "`" + r.module + "` cannot stand on `" + r.on + "`; it takes:" + all); }
    if (m->joins && r.to.empty()) refuse(where, "`" + r.module + "` runs between two sockets and needs a `to`");
    if (const auto* e = v.find("set")) for (auto& [k, s] : values_of(*e, m->parameters, where + ".set")) r.set[k] = std::move(s);
}
std::vector<RuleSpec> rules_from(const Json& v, const Catalogue& c, const std::string& where) {
    if (v.type != Json::List || v.list.size() > kMaxRules) refuse(where, "expected a list of at most 64 rules");
    std::vector<RuleSpec> out;
    for (std::size_t i = 0; i < v.list.size(); ++i) {
        RuleSpec r;
        const auto here = places_text({where, "[", std::to_string(i), "]"});
        const auto* id = v.list[i].find("id");
        r.id = id != nullptr ? id_word(*id, here + ".id") : v.list[i].find("module") != nullptr ? word(*v.list[i].find("module"), here) : "";
        rule_from(r, v.list[i], c, places_text({where, ".", r.id.empty() ? std::to_string(i) : r.id}));
        for (const auto& o : out) if (o.id == r.id) refuse(where, "two rules are called `" + r.id + "`");
        out.push_back(std::move(r));
    }
    return out;
}
const std::vector<std::pair<const char*, Paint>>& paint_names();                 // defined beside the inks
Paint paint_of(const Json& v, const std::string& where) {
    // A material by its number or its catalogue name, alone or as [material, finish].
    const auto material = [&](const Json& m) -> Paint {
        if (m.type == Json::Number) {
            const auto id = static_cast<std::uint16_t>(number_in(m, 1, 65535, where));
            if (static_cast<double>(id) != m.number || !valid_material(id)) refuse(where, places_text({"there is no material ", plain(m.number)}));
            return id;
        }
        const auto name = word(m, where);
        for (std::size_t id = 1; id < kMaterialDefinitions.size(); ++id) if (kMaterialDefinitions[id].valid && kMaterialDefinitions[id].name == name) return static_cast<Paint>(id);
        refuse(where, "unknown material `" + name + "`; use a catalogue name, a listed one, or a material ID");
    };
    if (v.type == Json::List) {
        if (v.list.size() != 2) refuse(where, "expected [material, finish]");
        const auto id = material(v.list[0]);
        const auto finish = static_cast<std::uint8_t>(number_in(v.list[1], 0, 255, where));
        if (finish != 0 && !material_finish::fits(static_cast<Material>(id), finish)) refuse(where, places_text({"finish ", std::to_string(finish), " does not belong to ", kMaterialDefinitions[id].name}));
        return id | static_cast<Paint>(finish) << 16U;
    }
    if (v.type == Json::Text) for (const auto& [n, p] : paint_names()) if (v.text == n) return p;
    return material(v);
}
std::vector<std::uint8_t> base64(const std::string& v, const std::string& where) {
    std::vector<std::uint8_t> out;
    std::uint32_t bits = 0;
    int n = 0;
    for (const char c : v) {
        const int d = c >= 'A' && c <= 'Z' ? c - 'A' : c >= 'a' && c <= 'z' ? c - 'a' + 26 : c >= '0' && c <= '9' ? c - '0' + 52 : c == '+' ? 62 : c == '/' ? 63 : c == '=' ? -1 : -2;
        if (d == -2) refuse(where, "not Base64");
        if (d < 0) break;
        bits = bits << 6U | static_cast<std::uint32_t>(d); n += 6;
        if (n >= 8) { n -= 8; out.push_back(static_cast<std::uint8_t>(bits >> static_cast<unsigned>(n) & 255U)); }
    }
    return out;
}
// A harvested or hand-made native module (cybersand-native-module-v1 or v2), read as something to build with. Its own library
// stays the authority on the document; here only its cells and its attachments matter.
StampSpec stamp_from(const Json& v, ModuleSpec& m, const std::string& where) {
    StampSpec s;
    if (v.type != Json::Object) refuse(where, "expected a native module document");
    const auto* format = v.find("format");
    if (format == nullptr || format->text.rfind("cybersand-native-module-v", 0) != 0) refuse(where, "expected a cybersand-native-module document");
    const auto pair = [&](const Json* e, const char* key) { if (e == nullptr || e->type != Json::List || e->list.size() != 2) refuse(where + "." + key, "expected two whole numbers"); return std::pair{static_cast<int>(number_in(e->list[0], 0, 512, where + "." + key)), static_cast<int>(number_in(e->list[1], 0, 512, where + "." + key))}; };
    std::tie(s.w, s.h) = pair(v.find("extent"), "extent");
    const Json* cells = v.find("geometry");
    if (cells != nullptr && cells->type == Json::Object) for (const char* key : {"cells_base64"}) if (cells->find(key) != nullptr && cells->find(key)->type == Json::Text) { cells = cells->find(key); break; }
    if (cells == nullptr || cells->type != Json::Text) refuse(where + ".geometry", "expected Base64 cells");
    const auto bytes = base64(cells->text, where + ".geometry");
    if (s.w < 1 || s.h < 1 || bytes.size() != static_cast<std::size_t>(s.w) * static_cast<std::size_t>(s.h) * 2) refuse(where + ".geometry", "does not hold extent x 2 bytes");
    for (std::size_t i = 0; i < bytes.size(); i += 2) s.cells.push_back(static_cast<std::uint16_t>(bytes[i] | bytes[i + 1] << 8));
    for (const auto id : s.cells) if (id != 0 && !valid_material(id)) refuse(where + ".geometry", places_text({"holds material ", std::to_string(id), ", which this build does not know"}));
    if (const auto* e = v.find("allowed_transforms")) for (const auto& t : words(*e, where + ".allowed_transforms")) s.mirror = s.mirror || t == "mirror_x";
    if (const auto* e = v.find("attachments")) for (const auto& a : e->list) {
        StampSpec::Joint j;
        const auto [x, y] = pair(a.find("point"), "attachments.point");
        const auto end = a.find("end") != nullptr ? pair(a.find("end"), "attachments.end") : std::pair{x, y};
        j.u0 = std::min(x, end.first); j.u1 = std::max(x, end.first) + 1; j.y0 = std::min(y, end.second); j.y1 = std::max(y, end.second) + 1;
        const auto* f = a.find("facing");
        int dx = 0, dy = 0;
        if (f != nullptr && f->type == Json::List && f->list.size() == 2) { dx = static_cast<int>(f->list[0].number); dy = static_cast<int>(f->list[1].number); }
        else if (f != nullptr && f->type == Json::Text) { dx = f->text == "left" || f->text == "west" ? -1 : f->text == "right" || f->text == "east" ? 1 : 0; dy = f->text == "up" || f->text == "north" ? -1 : f->text == "down" || f->text == "south" ? 1 : 0; }
        if (std::abs(dx) + std::abs(dy) != 1) refuse(where + ".attachments", "facing must be one of the four directions");
        j.facing = dy < 0 ? 0 : dy > 0 ? 1 : dx < 0 ? 2 : 3;
        if (const auto* t = a.find("compatibility")) j.tags = words(*t, where + ".attachments.compatibility");
        if (const auto* t = a.find("role")) j.tags.push_back(word(*t, where + ".attachments.role"));
        j.role.append(j.facing == 0 ? "deck" : j.facing == 1 ? "under" : "face");
        for (const auto& t : j.tags) for (const char* known : {"deck", "under", "face", "pier", "opening", "ground"}) if (t == known) j.role = t;
        s.joints.push_back(std::move(j));
    }
    m.narrow = m.wide = m.width.lo = m.width.hi = s.w;
    return s;
}
VariantSpec* variant_named(Catalogue& c, const std::string& path) {
    const auto slash = path.find('/');
    const int k = c.kind(path.substr(0, slash));
    if (k < 0) return nullptr;
    auto& list = c.kinds[static_cast<std::size_t>(k)].variants;
    if (slash == std::string::npos) return &list.front();
    for (auto& v : list) if (v.id == path.substr(slash + 1)) return &v;
    return nullptr;
}
void variant_from(VariantSpec& t, const Json& v, Catalogue& c, const LandformSpec*& land, std::string& land_id, const std::string& where) {
    only_fields(v, {"title", "extends", "shape", "ground", "rules", "drop", "tune", "weight", "when", "replace"}, where);
    if (const auto* e = v.find("replace"); e != nullptr && e->number != 0) { VariantSpec fresh; fresh.id = t.id; fresh.title = t.id; t = std::move(fresh); }       // forget what it was
    if (const auto* e = v.find("extends")) {                                       // start from any variant there is, of any kind
        const auto from = word(*e, where + ".extends");
        const auto* base = variant_named(c, from);
        if (base == nullptr) refuse(where + ".extends", "there is no `" + from + "`");
        const auto id = t.id, title = t.title;
        t = *base; t.id = id; t.title = title;
        if (land == nullptr) { land_id = c.kinds[static_cast<std::size_t>(c.kind(from.substr(0, from.find('/'))))].landform; land = c.landform(land_id); }
    }
    if (land == nullptr) refuse(where, "needs a `landform`, or something to extend");
    if (const auto* e = v.find("title")) t.title = word(*e, where + ".title");
    if (const auto* e = v.find("weight")) t.weight = number_in(*e, 0, 100, where + ".weight");
    if (const auto* e = v.find("when")) t.when = when_from(*e, {"bedrock", "rock", "depth", "skyline", "cladding", "mixing", "wear", "water", "relief", "length", "fall"}, where + ".when");
    if (const auto* e = v.find("shape")) { t.shape = word(*e, where + ".shape"); if (std::find(land->shapes.begin(), land->shapes.end(), t.shape) == land->shapes.end()) { std::string all; for (const auto& s : land->shapes) all += " " + s; refuse(where + ".shape", "`" + land->id + "` has no shape `" + t.shape + "`; there are:" + all); } }
    if (const auto* e = v.find("ground")) for (auto& [k, s] : values_of(*e, land->parameters, where + ".ground")) t.ground[k] = std::move(s);
    if (const auto* e = v.find("drop")) for (const auto& id : words(*e, where + ".drop")) { const auto n = std::erase_if(t.rules, [&](const auto& r) { return r.id == id; }); if (n == 0) refuse(where + ".drop", "there is no rule `" + id + "`"); }
    if (const auto* e = v.find("tune")) {
        if (e->type != Json::Object) refuse(where + ".tune", "expected an object");
        for (const auto& [id, change] : e->object) { const auto r = std::find_if(t.rules.begin(), t.rules.end(), [&](const auto& q) { return q.id == id; }); if (r == t.rules.end()) refuse(where + ".tune", "there is no rule `" + id + "`"); rule_from(*r, change, c, where + ".tune." + id); }
    }
    if (const auto* e = v.find("rules")) for (auto& r : rules_from(*e, c, where + ".rules")) { for (const auto& o : t.rules) if (o.id == r.id) refuse(where + ".rules", "there is already a rule `" + r.id + "`; use `tune` or `drop`");
        auto at = t.rules.end();
        if (!r.before.empty()) { at = std::find_if(t.rules.begin(), t.rules.end(), [&](const auto& o) { return o.id == r.before; }); if (at == t.rules.end()) refuse(where + ".rules." + r.id + ".before", "there is no rule `" + r.before + "`"); r.before.clear(); }
        t.rules.insert(at, std::move(r));
    }
    if (t.rules.size() > kMaxRules) refuse(where + ".rules", "at most 64 rules");
    if (t.shape.empty() && !land->shapes.empty()) t.shape = land->shapes.front();
}
} // namespace

std::shared_ptr<const Catalogue> extend_catalogue(const std::shared_ptr<const Catalogue>& base, std::string_view text) {
    if (text.size() > kMaxCatalogueText) refuse("document", "larger than 1 MiB");
    Reader reader{text};
    const Json v = reader.value();
    reader.space();
    if (reader.at != text.size()) refuse("document", "something follows its end");
    auto out = std::make_shared<Catalogue>(base != nullptr ? *base : Catalogue{});
    auto& c = *out;
    only_fields(v, {"styles", "services", "modules", "kinds"}, "document");
    if (const auto* list = v.find("styles")) for (const auto& [id, e] : list->object) {
        const auto where = "styles." + id;
        if (!identifier(id)) refuse(where, "names use a-z, 0-9, - and _");
        StyleSpec s = c.styles.contains(id) ? c.styles[id] : StyleSpec{};
        if (e.type != Json::Object) refuse(where, "expected an object");
        for (const auto& [k, p] : e.object) {
            constexpr std::array<const char*, 19> roles{"wall", "plinth", "trim", "cap", "back", "dado", "dim", "slab", "lip", "frame", "brace", "roof", "ridge", "metal", "accent", "lamp", "hold", "hold_cap", "panel"};
            if (k == "base") { const auto b = word(p, where + ".base"); if (!c.styles.contains(b)) refuse(where + ".base", "unknown style `" + b + "`"); const auto own = std::move(s.paint); s = c.styles[b]; s.paint.insert(s.paint.end(), own.begin(), own.end()); continue; }
            if (std::find_if(roles.begin(), roles.end(), [&](const char* r) { return k == r; }) == roles.end()) refuse(where, "unknown part of a building `" + k + "`");
            s.paint.emplace_back(k, paint_of(p, where + "." + k));
        }
        c.styles[id] = std::move(s);
    }
    if (const auto* list = v.find("services")) for (const auto& [id, e] : list->object) {
        const auto where = "services." + id;
        if (!identifier(id)) refuse(where, "names use a-z, 0-9, - and _");
        only_fields(e, {"body", "thick", "slung"}, where);
        auto at = std::find_if(c.services.begin(), c.services.end(), [&](const auto& q) { return q.first == id; });
        if (at == c.services.end()) { if (c.services.size() >= 12) refuse("services", "at most twelve"); c.services.emplace_back(id, ServiceSpec{}); at = c.services.end() - 1; }
        if (const auto* q = e.find("body")) at->second.body = paint_of(*q, where + ".body");
        if (const auto* q = e.find("thick")) at->second.thick = static_cast<int>(number_in(*q, 1, 8, where + ".thick"));
        if (const auto* q = e.find("slung")) at->second.slung = q->number != 0;
        if (at->second.body == 0) refuse(where, "needs a `body`");
    }
    if (const auto* list = v.find("modules")) for (const auto& [id, e] : list->object) {                 // an author's own: rules, or cells
        const auto where = "modules." + id;
        if (!identifier(id)) refuse(where, "names use a-z, 0-9, - and _");
        only_fields(e, {"what", "on", "width", "parts", "stamp"}, where);
        if (c.module(id) != nullptr && !c.assemblies.contains(id) && !c.stamps.contains(id)) refuse(where, "is the name of a built-in module");
        if ((e.find("parts") != nullptr) == (e.find("stamp") != nullptr)) refuse(where, "is made of either `parts` or a `stamp`");
        if (c.modules.size() >= 160) refuse("modules", "at most 160");
        ModuleSpec m;
        m.id = id; m.on = {"ground", "deck"}; m.width = {false, 80, 200, {}}; m.offers = {"deck", "face", "under"};
        if (const auto* q = e.find("what")) m.what = word(*q, where + ".what");
        if (const auto* q = e.find("on")) m.on = words(*q, where + ".on");
        if (const auto* q = e.find("width")) { m.width = range_of(*q, 1, 2048, where + ".width"); m.narrow = m.width.lo; m.wide = m.width.hi; }
        if (const auto* q = e.find("stamp")) { c.stamps[id] = stamp_from(*q, m, where + ".stamp"); c.assemblies.erase(id); }
        std::erase_if(c.modules, [&](const auto& o) { return o.id == id; });
        if (const auto* q = e.find("parts")) { auto rules = rules_from(*q, c, where + ".parts"); c.assemblies[id] = std::move(rules); c.stamps.erase(id); }       // read before it is listed, so it cannot hold itself
        c.modules.push_back(std::move(m));
    }
    if (const auto* list = v.find("kinds")) for (const auto& [id, e] : list->object) {
        const auto where = "kinds." + id;
        if (!identifier(id)) refuse(where, "names use a-z, 0-9, - and _");
        only_fields(e, {"title", "what", "landform", "style", "weight", "variants"}, where);
        int at = c.kind(id);
        if (at < 0) { if (c.kinds.size() >= 64) refuse("kinds", "at most 64"); c.kinds.emplace_back(); at = static_cast<int>(c.kinds.size()) - 1; }
        KindSpec& k = c.kinds[static_cast<std::size_t>(at)];                              // in its place from the start, so its variants can extend each other
        k.id = id;
        if (const auto* q = e.find("title")) k.title = word(*q, where + ".title"); else if (k.title.empty()) k.title = id;
        if (const auto* q = e.find("what")) k.what = word(*q, where + ".what");
        if (const auto* q = e.find("weight")) k.weight = number_in(*q, 0, 100, where + ".weight");
        if (const auto* q = e.find("style")) { k.style = id_word(*q, where + ".style"); if (!c.styles.contains(k.style)) refuse(where + ".style", "unknown style `" + k.style + "`"); }
        if (const auto* q = e.find("landform")) { k.landform = word(*q, where + ".landform"); if (c.landform(k.landform) == nullptr) { std::string all; for (const auto& l : c.landforms) all += " " + l.id; refuse(where + ".landform", "unknown landform `" + k.landform + "`; there are:" + all); } }
        const auto* land = k.landform.empty() ? nullptr : c.landform(k.landform);
        const auto* variants = e.find("variants");
        if (variants != nullptr) for (const auto& [name, q] : variants->object) {
            if (!identifier(name)) refuse(where + ".variants", "names use a-z, 0-9, - and _");
            auto was = std::find_if(k.variants.begin(), k.variants.end(), [&](const auto& o) { return o.id == name; });
            if (was == k.variants.end()) { if (k.variants.size() >= 16) refuse(where + ".variants", "at most sixteen"); VariantSpec fresh; fresh.id = name; fresh.title = name; k.variants.push_back(fresh); was = k.variants.end() - 1; }
            variant_from(*was, q, c, land, k.landform, where + ".variants." + name);
        }
        if (k.variants.empty()) refuse(where, "needs at least one variant");
    }
    c.fingerprint = (c.fingerprint ^ name_hash(text)) * 1099511628211ULL + 1;
    return out;
}

// ---- what this build can make and shape. Adding a module means one entry here and one builder in generation_places_modules.inc.
namespace {
void add_module(Catalogue& c, const char* id, const char* what, std::vector<std::string> on, std::vector<std::string> offers, double narrow, double wide, Setting width, std::vector<ParameterSpec> p, bool joins = false) {
    c.modules.push_back({id, what, 1, std::move(on), std::move(offers), narrow, wide, std::move(width), std::move(p), joins});
}
void add_landform(Catalogue& c, const char* id, const char* what, std::vector<std::string> shapes, std::vector<std::string> offers, double high, double low, double firm, std::vector<ParameterSpec> p) {
    c.landforms.push_back({id, what, std::move(shapes), std::move(offers), std::move(p), high, low, firm});
}
void add_caldera(Catalogue&);                          // what the volcano works, the shelter and the campus bring with them
void add_shelter(Catalogue&);
void add_campus(Catalogue&);
Setting span(double a, double b) { return {false, a, b, {}}; }
ParameterSpec number(const char* name, double a, double b, double lo, double hi, const char* what) { return {name, span(a, b), lo, hi, what}; }
ParameterSpec choice(const char* name, std::vector<std::string> names, const char* what) { return {name, {true, 0, 0, std::move(names)}, 0, 1, what}; }       // the first is the standard
ParameterSpec any_name(const char* name, const char* standard, const char* what) { return {name, {true, 0, 0, {standard}}, 0, 0, what}; }
const std::vector<std::string>& room_uses() {
    static const std::vector<std::string> n{"auto", "pumps", "engine", "boilers", "turbine", "switch", "vats", "store", "work", "pipes", "office", "forge", "press", "archive", "canteen", "loom"};
    return n;
}
Catalogue bare_catalogue() {
    Catalogue c;
    const auto add = [&](const char* id, const char* what, std::vector<std::string> on, std::vector<std::string> offers, double narrow, double wide, Setting width, std::vector<ParameterSpec> p, bool joins = false) { add_module(c, id, what, std::move(on), std::move(offers), narrow, wide, std::move(width), std::move(p), joins); };
    const auto use = [] { return choice("use", room_uses(), "What its rooms are for. auto: whatever suits their size"); };
    add("hold", "An old mass of piers and openings, some closed since. Piers carry, fillings do not", {"ground", "deck"}, {"deck", "pier", "face", "opening"}, 70, 900, span(180, 420), {number("height", 122, 176, 50, 300, "Floor to parapet"), number("bay", 74, 112, 44, 240, "Pier to pier, before it is made uneven"), number("open", -1, -1, -1, 1, "Share of openings left open to view. -1: from the cladding setting"), number("cellar", 0, 0, 0, 80, "Depth of a floor below, on piers of its own"), number("through", -1, -1, -1, 40, "Number of the opening a great pipe comes in by"), use()});
    add("cage", "A steel frame of uneven bays, each as high as what hangs in it", {"pier", "ground", "deck"}, {"deck", "face", "under"}, 50, 900, span(120, 320), {number("storeys", 3, 5, 1, 12, "At its highest, before the skyline setting"), number("storey", 40, 66, 34, 120, "Height of one"), number("bay", 58, 104, 44, 240, "Column to column where nothing below decides it"), number("clad", -1, -1, -1, 1, "Share under sheet. -1: from the cladding setting"), number("plant", 0.55, 0.55, 0, 1, "How readily storeys are joined for boilers, vessels and bunkers"), number("jetty", 0, 0, -240, 240, "How far its top runs out past an end: positive towards the low side"), choice("outline", {"peak", "level", "steps"}, "Where it stands highest"), use()});
    add("pod", "One small room, held by brackets, hangers or legs that really bear it", {"deck", "ground", "face", "under", "slope", "roof", "opening"}, {"roof"}, 30, 140, span(40, 78), {number("height", 29, 40, 22, 80, "Floor to roof"), number("out", 40, 84, 24, 160, "How far it stands out from a face"), number("drop", 6, 14, 0, 120, "Length of its hangers"), number("lift", 8, 26, 0, 120, "How high it stands off a slope"), use()});
    add("gantry", "Two legs and a girder over everything between them, with a load on its wire", {"span", "ground", "deck"}, {"deck", "under"}, 150, 1000, span(280, 420), {number("clear", 168, 226, 60, 380, "Under the girder"), number("deep", 32, 42, 18, 90, "Depth of the girder"), number("stance", 62, 62, 8, 120, "Spread of its legs. Under 30 it stands on what is there and brings no footings"), number("load", 1, 1, 0, 1, "Chance that something hangs from it")});
    add("tower-crane", "A braced tower with one long arm and its ballast", {"ground", "deck"}, {"deck", "face"}, 60, 90, span(64, 64), {number("height", 228, 290, 90, 380, "To the slewing ring"), number("reach", 190, 260, -400, 400, "Of the arm: positive towards the low side")});
    add("tank", "A drum on the ground or on legs, full of water", {"ground", "deck", "water"}, {"face", "roof", "under"}, 40, 200, span(56, 90), {number("height", 120, 200, 40, 360, "Of the whole"), number("legs", 0, 0, 0, 240, "Of that, open legs")});
    add("jacket", "Raked legs in deep water and a deck across them", {"water"}, {"deck", "pier", "under"}, 180, 800, span(300, 400), {number("height", 64, 84, 40, 200, "Deck above the water"), number("bay", 92, 92, 60, 200, "Leg to leg")});
    add("ship", "A hull cut lengthwise: frames, decks, engine, holds", {"water", "dock"}, {"deck"}, 160, 420, span(240, 310), {number("depth", 70, 78, 40, 120, "Keel to deck"), number("draught", 40, 42, 10, 100, "Of that, under water"), choice("type", {"auto", "tramp", "liner", "tanker", "sail"}, "auto: anything with an engine")});
    add("chimney", "A stack on a footing of its own", {"ground", "deck", "slope"}, {}, 16, 50, span(22, 26), {number("height", 130, 190, 40, 360, "To its lip")});
    add("hopper", "A bin on legs, loaded from above and emptied below", {"ground", "deck"}, {"roof"}, 50, 220, span(64, 110), {number("height", 92, 150, 70, 240, "To its rim")});
    add("silos", "Round bins side by side under one headhouse", {"ground"}, {"deck", "face"}, 90, 400, span(120, 220), {number("height", 120, 180, 60, 300, "To their caps"), number("bin", 46, 64, 36, 120, "Width of one")});
    add("headframe", "What a shaft is wound from", {"ground", "deck"}, {}, 40, 90, span(54, 60), {number("height", 160, 210, 80, 330, "To the sheaves")});
    add("boxes", "Freight boxes stacked, now and then one with a door cut in", {"ground", "deck"}, {"roof"}, 44, 80, span(50, 66), {number("high", 0, 4, 0, 10, "Boxes")});
    add("plant", "What collects on a roof: fans, a tank, a mast, crates", {"deck", "roof", "ground"}, {}, 30, 60, span(32, 40), {choice("kind", {"auto", "fans", "tank", "mast", "crates"}, "Which")});
    add("vessel", "A process column or a hung boiler in the open", {"ground", "deck"}, {}, 40, 160, span(50, 84), {number("height", 90, 170, 60, 300, "Of the whole"), choice("kind", {"column", "boiler"}, "Which")});
    add("house", "An ordinary building of the district's period: walls, floors, rooms, roof", {"ground", "deck"}, {"deck", "face"}, 60, 700, span(110, 260), {number("storeys", 2, 4, 1, 12, "Before the skyline setting"), number("storey", 40, 48, 36, 80, "Height of one"), number("bay", 34, 56, 24, 120, "Window to window"), number("cellars", 0, 1, 0, 3, "Floors below"), choice("mass", {"slab", "steps", "podium", "court", "stilts", "bridge", "row", "nave"}, "How it stands"), choice("roof", {"auto", "flat", "gable", "saw", "shed", "barrel", "lantern", "dome", "shells", "glass", "mansard", "bare"}, "auto: as its period would"), number("clad", -1, -1, -1, 1, "Share that keeps its outer wall. -1: from the cladding setting"), use()});
    add("quay-crane", "A travelling crane on four legs", {"ground", "deck"}, {}, 50, 80, span(62, 62), {number("reach", 90, 160, -260, 260, "Of its jib: positive towards the low side")});
    add("canopy", "A sheet roof on posts", {"deck", "roof", "ground"}, {}, 30, 300, span(60, 160), {number("rise", 14, 24, 8, 60, "Of its posts")});
    add("heap", "Tipped waste at the slope it takes by itself", {"ground"}, {}, 50, 400, span(90, 180), {number("height", 26, 60, 8, 160, "Of its crest")});
    add("wagons", "A track and what stands on it", {"ground"}, {}, 60, 900, span(120, 420), {});
    add("pylon", "A braced mast for wires", {"ground", "deck", "slope"}, {"top"}, 30, 60, span(40, 40), {number("height", 110, 150, 60, 300, "Of the whole")});
    add("lamp", "A light on a post", {"ground", "deck"}, {}, 10, 20, span(12, 12), {number("height", 34, 50, 20, 90, "Of the post")});
    add("scrub", "What still grows: a tree, a dead one, bushes", {"ground", "slope"}, {}, 16, 60, span(24, 30), {number("height", 26, 60, 10, 110, "Of the tallest"), number("dead", 0.4, 0.4, 0, 1, "Share that is")});
    add("margin", "What lies between open land and a works: field walls, a hut, scrap, a main on stools", {"slope"}, {}, 60, 1200, span(120, 600), {number("height", 60, 96, 20, 120, "Of its tallest tree")});
    add("infill", "Fills an opening without helping to hold it", {"opening"}, {}, 10, 400, span(400, 400), {choice("kind", {"auto", "brick", "sheet", "glass", "shutter"}, "With what")});
    add("skipway", "An inclined road for skips, on trestles, over whatever is between", {"any"}, {}, 1, 2000, span(1, 2000), {number("clear", 34, 34, 0, 260, "Above where it starts"), number("clear_to", 58, 58, 0, 260, "Above where it ends")}, true);
    add("gangway", "A light truss to walk over", {"any"}, {"deck", "under"}, 1, 600, span(1, 600), {}, true);
    add("line", "Wires slung from one thing to another", {"any"}, {}, 1, 2000, span(1, 2000), {number("clear", 20, 40, 0, 200, "Above both ends"), number("wires", 3, 3, 1, 6, "How many")}, true);
    add("gen", "Any module of GEN's own registry, as a part of a place", {"any"}, {"deck", "face", "under"}, 16, 900, span(96, 200), {number("height", 96, 160, 16, 400, "Of its box"), any_name("name", "lattice_tower", "Its registered name"), number("version", 1, 1, 1, 99, "Its registered version"), number("p1", -1e6, -1e6, -1e6, 1e6, "Value for the setting named by n1. Left out unless n1 is given"), any_name("n1", "-", "A setting of that module"), number("p2", -1e6, -1e6, -1e6, 1e6, "Value for n2"), any_name("n2", "-", "Another setting"), number("p3", -1e6, -1e6, -1e6, 1e6, "Value for n3"), any_name("n3", "-", "Another setting")});
    const auto land = [&](const char* id, const char* what, std::vector<std::string> shapes, std::vector<std::string> offers, double high, double low, double firm, std::vector<ParameterSpec> p) { add_landform(c, id, what, std::move(shapes), std::move(offers), high, low, firm, std::move(p)); };
    land("plain", "Open ground cut to one or more levels", {"level"}, {"ground", "slope"}, 420, 470, 1, {number("levels", 1, 1, 1, 6, "Terraces"), number("step", 40, 70, 10, 160, "Between two of them"), number("share", 0.7, 0.8, 0.2, 0.95, "Of the district that is levelled")});
    land("quay", "Deep water against a wall", {"open", "dock"}, {"ground", "water", "dock", "span"}, 430, 540, 1.6, {number("edge", 0.42, 0.54, 0.25, 0.75, "Where the land ends, as a share of the district"), number("quay", 26, 40, 10, 90, "Quay above the water"), number("deep", 88, 130, 50, 220, "Water at the wall"), number("dock", 250, 330, 200, 460, "Width of the dock")});
    land("cliff", "A lake held above a drop, and a river below it", {"face", "mountain", "ledge", "stair"}, {"ground", "slope", "water"}, 236, 604, 3, {number("brow", 0.30, 0.42, 0.2, 0.55, "Where the drop begins, as a share of the district"), number("run", 110, 190, 60, 320, "Of the face, from brow to foot"), number("pipes", 2, 4, 1, 5, "Down the face"), number("lake", 170, 260, 90, 420, "Width of the lake")});
    land("benches", "A slope cut into benches, each backed by the wall that holds up the next", {"walls", "rooms"}, {"ground", "slope"}, 290, 616, 3, {number("step", 46, 92, 36, 170, "From bench to bench"), number("great", 1.0, 2.6, 0.5, 5, "How much wider the widest one is"), number("mine", 1, 1, 0, 1, "Chance of workings underneath")});
    land("basins", "Water caught high and led down a bank from basin to basin", {"dam", "aqueduct", "tower"}, {"ground", "deck", "water"}, 352, 536, 1.6, {});
    land("dug", "A street, and a district dug below it", {"box", "court", "well", "chambers"}, {"ground", "deck"}, 404, 440, 1, {});
    land("valley", "A bridge over a valley", {"arches", "rib", "cantilever", "stayed"}, {"ground", "under"}, 330, 356, 2.2, {});
    land("pithead", "A levelled bank over a mine", {"pit", "drift", "engine-house"}, {"ground", "slope"}, 392, 450, 1, {});
    land("wild", "Ground nobody levelled", {"gorge", "quarry", "crag"}, {"slope"}, 360, 520, 0.7, {});
    add_caldera(c); add_shelter(c); add_campus(c);
    for (int i = 0; i < 3; ++i) c.styles[std::array<const char*, 3>{"masonry", "civic", "concrete"}[static_cast<std::size_t>(i)]] = {i, {}};
    return c;
}
std::string json_list(const std::vector<std::string>& v) {
    std::string out = "[";
    for (const auto& value : v) append_text(out, {out.size() > 1 ? "," : "", quoted(value)});
    return out + "]";
}
std::string json_setting(const Setting& s) {
    if (s.text) return s.names.size() == 1 ? quoted(s.names[0]) : json_list(s.names);
    return s.lo == s.hi ? plain(s.lo) : places_text({"[", plain(s.lo), ",", plain(s.hi), "]"});
}
std::string json_parameters(const std::vector<ParameterSpec>& list) {
    std::string out = "{";
    for (const auto& p : list) {
        append_text(out, {out.size() > 1 ? "," : "", quoted(p.name), ":{\"what\":", quoted(p.what), ",\"standard\":"});
        if (p.standard.text) {
            out += quoted(p.standard.names.front());
            if (p.hi > 0) append_text(out, {",\"names\":", json_list(p.standard.names)});
        } else append_text(out, {json_setting(p.standard), ",\"least\":", plain(p.lo), ",\"most\":", plain(p.hi)});
        out += "}";
    }
    return out + "}";
}
std::string json_when(const When& w) {
    std::string out = "{";
    for (const auto& [k, v] : w) {
        append_text(out, {out.size() > 1 ? "," : "", quoted(k), ":"});
        if (k != "era") { append_text(out, {"[", plain(v.first), ",", plain(v.second), "]"}); continue; }
        std::vector<std::string> n;
        for (unsigned i = 0; i < 3; ++i) if ((static_cast<unsigned>(v.first) >> i & 1U) != 0U) n.emplace_back(kEraWords[i]);
        out += json_list(n);
    }
    return out + "}";
}
void json_values(std::string& out, const Values& values) {
    out += "{";
    bool more = false;
    for (const auto& [k, v] : values) {
        append_text(out, {more ? "," : "", quoted(k), ":", json_setting(v)});
        more = true;
    }
    out += "}";
}
std::string json_rule(const RuleSpec& r) {
    auto out = places_text({"{\"id\":", quoted(r.id), ",\"module\":", quoted(r.module), ",\"on\":", quoted(r.on)});
    const RuleSpec d;
    if (!r.of.empty()) append_text(out, {",\"of\":", json_list(r.of)});
    if (!r.without.empty()) append_text(out, {",\"without\":", json_list(r.without)});
    if (!r.to.empty()) append_text(out, {",\"to\":", quoted(r.to)});
    if (!r.to_of.empty()) append_text(out, {",\"to_of\":", json_list(r.to_of)});
    for (const auto& [k, v, o] : {std::tuple{"take", &r.take, &d.take}, std::tuple{"align", &r.align, &d.align}, std::tuple{"order", &r.order, &d.order}, std::tuple{"style", &r.style, &d.style}})
        if (*v != *o) append_text(out, {",\"", k, "\":", quoted(*v)});
    for (const auto& [k, v, o] : {std::tuple{"count", &r.count, &d.count}, std::tuple{"width", &r.width, &d.width}, std::tuple{"share", &r.share, &d.share}, std::tuple{"gap", &r.gap, &d.gap}, std::tuple{"inset", &r.inset, &d.inset}})
        if (v->lo != o->lo || v->hi != o->hi) append_text(out, {",\"", k, "\":", json_setting(*v)});
    if (r.chance < 1) append_text(out, {",\"chance\":", plain(r.chance)});
    if (r.dense < 1) append_text(out, {",\"dense\":", plain(r.dense)});
    if (!r.needs.empty()) append_text(out, {",\"needs\":", json_list(r.needs)});
    if (!r.gives.empty()) append_text(out, {",\"gives\":", json_list(r.gives)});
    if (!r.when.empty()) append_text(out, {",\"when\":", json_when(r.when)});
    if (!r.set.empty()) { out += ",\"set\":"; json_values(out, r.set); }
    return out + "}";
}
std::string json_rules(const std::vector<RuleSpec>& list) {
    std::string out = "[";
    for (const auto& r : list) append_text(out, {out.size() > 1 ? "," : "", json_rule(r)});
    return out + "]";
}
} // namespace

// Everything a form, an agent or an author needs to write a recipe: modules with their settings and sockets, landforms, styles,
// and every kind of place in the very notation a recipe uses, so any of them can be copied out, changed and put back.
std::string describe_catalogue(const Catalogue& c) {
    auto out = places_text({"{\"version\":", std::to_string(kPlacesVersion), ",\"modules\":{"});
    bool more = false;
    const auto comma = [&] { if (more) out += ","; more = true; };
    for (const auto& m : c.modules) {
        comma();
        const auto source = c.assemblies.contains(m.id) ? "\"rules\"" : c.stamps.contains(m.id) ? "\"cells\"" : "\"built-in\"";
        append_text(out, {quoted(m.id), ":{\"what\":", quoted(m.what), ",\"version\":", std::to_string(m.version),
            ",\"on\":", json_list(m.on), ",\"offers\":", json_list(m.offers), ",\"width\":", json_setting(m.width),
            ",\"narrow\":", plain(m.narrow), ",\"wide\":", plain(m.wide), m.joins ? ",\"joins\":true" : "",
            ",\"source\":", source, ",\"set\":", json_parameters(m.parameters)});
        if (c.assemblies.contains(m.id)) append_text(out, {",\"parts\":", json_rules(c.assemblies.at(m.id))});
        out += "}";
    }
    out += "},\"landforms\":{"; more = false;
    for (const auto& l : c.landforms) {
        comma();
        append_text(out, {quoted(l.id), ":{\"what\":", quoted(l.what), ",\"shapes\":", json_list(l.shapes),
            ",\"offers\":", json_list(l.offers), ",\"ground\":", json_parameters(l.parameters), "}"});
    }
    out += "},\"styles\":["; more = false;
    for (const auto& [id, _] : c.styles) { comma(); out += quoted(id); }
    out += "],\"services\":["; more = false;
    for (const auto& [id, _] : c.services) { comma(); out += quoted(id); }
    out += "],\"materials\":["; more = false;
    for (const auto& [n, _] : paint_names()) { comma(); out += quoted(n); }
    out += "],\"kinds\":{"; more = false;
    for (const auto& k : c.kinds) {
        comma();
        append_text(out, {quoted(k.id), ":{\"title\":", quoted(k.title)});
        if (!k.what.empty()) append_text(out, {",\"what\":", quoted(k.what)});
        append_text(out, {",\"landform\":", quoted(k.landform)});
        if (!k.style.empty()) append_text(out, {",\"style\":", quoted(k.style)});
        append_text(out, {",\"weight\":", plain(k.weight), ",\"variants\":{"});
        bool next = false;
        for (const auto& v : k.variants) {
            append_text(out, {next ? "," : "", quoted(v.id), ":{\"replace\":true,\"title\":", quoted(v.title)});
            if (!v.shape.empty()) append_text(out, {",\"shape\":", quoted(v.shape)});
            if (v.weight != 1) append_text(out, {",\"weight\":", plain(v.weight)});
            if (!v.when.empty()) append_text(out, {",\"when\":", json_when(v.when)});
            if (!v.ground.empty()) { out += ",\"ground\":"; json_values(out, v.ground); }
            append_text(out, {",\"rules\":", json_rules(v.rules), "}"});
            next = true;
        }
        out += "}}";
    }
    return out + "}}";
}
