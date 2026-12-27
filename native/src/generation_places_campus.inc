// City ground prepared for one very tall building: the landform, its modules, and the rules that ship.
void plan_campus(const Settings&, Site& t) {
    const Lay lay{t, !t.right};
    lay.natural({{0, static_cast<double>(t.top()), 1}, {static_cast<double>(t.len()), static_cast<double>(t.toe()), 1}});
}
void land_campus(const Kit& k, std::vector<Socket>* out) {
    offer(out, "slope", Up, 8, k.site.y0, k.site.len() - 8, k.site.y1, {"open"});
}
void end_campus(const Kit&) {}
const Planners& campus_planners() { static const Planners all{}; return all; }
void add_campus(Catalogue& c) {
    add_landform(c, "campus", "City ground prepared for one very tall building", {"main"}, {"slope"}, 420, 440, 1.5, {});
}
constexpr std::string_view kCampusShipped = R"json({"kinds":{}})json";
