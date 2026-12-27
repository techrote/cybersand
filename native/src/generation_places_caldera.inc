// A crater and what was built into its walls and over its vent: the landform, its modules, and the rules that ship.
void plan_caldera(const Settings&, Site& t) {
    const Lay lay{t, !t.right};
    lay.natural({{0, static_cast<double>(t.top()), 1}, {static_cast<double>(t.len()), static_cast<double>(t.toe()), 1}});
}
void land_caldera(const Kit& k, std::vector<Socket>* out) {
    offer(out, "slope", Up, 8, k.site.y0, k.site.len() - 8, k.site.y1, {"open"});
}
void end_caldera(const Kit&) {}
const Planners& caldera_planners() { static const Planners all{}; return all; }
void add_caldera(Catalogue& c) {
    add_landform(c, "caldera", "A crater and what was built into its walls and over its vent", {"main"}, {"slope"}, 420, 440, 1.5, {});
}
constexpr std::string_view kCalderaShipped = R"json({"kinds":{}})json";
