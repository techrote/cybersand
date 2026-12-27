// A deep civil-defence shell in rock that water has opened: the landform, its modules, and the rules that ship.
void plan_shelter(const Settings&, Site& t) {
    const Lay lay{t, !t.right};
    lay.natural({{0, static_cast<double>(t.top()), 1}, {static_cast<double>(t.len()), static_cast<double>(t.toe()), 1}});
}
void land_shelter(const Kit& k, std::vector<Socket>* out) {
    offer(out, "slope", Up, 8, k.site.y0, k.site.len() - 8, k.site.y1, {"open"});
}
void end_shelter(const Kit&) {}
const Planners& shelter_planners() { static const Planners all{}; return all; }
void add_shelter(Catalogue& c) {
    add_landform(c, "shelter", "A deep civil-defence shell in rock that water has opened", {"main"}, {"slope"}, 420, 440, 1.5, {});
}
constexpr std::string_view kShelterShipped = R"json({"kinds":{}})json";
