// Ground cut to one level or a few, and nothing else decided: the landform for whatever has no name yet.
struct Terraces { int a, b, n; std::vector<int> edge, y; };
Terraces terraces_of(const Site& t) {
    Rng r(hash(t.seed, 0, 0, 250));
    Terraces q{};
    const int L = t.len();
    const double share = given(t, "share", r.range(0.7, 0.8)), step = given(t, "step", r.range(40, 70));
    q.n = std::max(1, R(given(t, "levels", 1)));
    q.a = R(L * (1 - share) / 2); q.b = L - q.a;
    const int middle = (t.y0 + t.y1) / 2;
    for (int i = 0; i < q.n; ++i) { q.edge.push_back(q.a + (q.b - q.a) * i / q.n); q.y.push_back(std::clamp(middle + R((i - (q.n - 1) / 2.0) * step), 250, 740)); }
    q.edge.push_back(q.b);
    return q;
}
void plan_plain(const Settings&, Site& t) {
    const Terraces q = terraces_of(t);
    const Lay lay{t, !t.right};
    std::vector<Ctrl> nat{{0, static_cast<double>(t.top()), 1}};
    for (int i = 0; i < q.n; ++i) nat.push_back({(q.edge[static_cast<std::size_t>(i)] + q.edge[static_cast<std::size_t>(i) + 1]) / 2.0, q.y[static_cast<std::size_t>(i)] - 4.0, 0.5});
    nat.push_back({static_cast<double>(t.len()), static_cast<double>(t.toe()), 1});
    lay.natural(nat);
    for (int i = 0; i < q.n; ++i) lay.cut(q.edge[static_cast<std::size_t>(i)], q.edge[static_cast<std::size_t>(i) + 1], q.y[static_cast<std::size_t>(i)]);
    t.anchors = {{"crest", lay.x((q.a + q.b) / 2), q.y[static_cast<std::size_t>(q.n / 2)]}};
}
void land_plain(const Kit& k, std::vector<Socket>* out) {
    const Terraces q = terraces_of(k.site);
    const int crest = k.s.era == Era::Masonry ? 14 : 10;
    for (int i = 0; i < q.n; ++i) {
        const auto j = static_cast<std::size_t>(i);
        if (i + 1 < q.n) retaining(k, q.edge[j + 1], q.y[j], q.y[j + 1], hash(k.seed, i, 0, 251));
        offer(out, "ground", Up, q.edge[j] + 3, q.y[j], q.edge[j + 1] - (i + 1 < q.n ? crest : 3), q.y[j], {"level", i == 0 ? "top" : i + 1 == q.n ? "toe" : "middle"}, 0, i > 0 ? q.y[j] - q.y[j - 1] : 0);
    }
    offer(out, "slope", Up, 8, q.y.front(), q.a - 12, q.y.front(), {"edge"}); offer(out, "slope", Up, q.b + 12, q.y.back(), k.site.len() - 8, q.y.back(), {"edge"});
}

// ---- a district, whatever kind it is
void land_of(const Kit& k, std::vector<Socket>* out) {
    const auto& id = k.land.c.kinds[static_cast<std::size_t>(k.site.kind)].landform;
    using Lander = void (*)(const Kit&, std::vector<Socket>*);
    static const std::map<std::string, Lander> all{{"plain", land_plain}, {"quay", land_quay}, {"cliff", land_cliff}, {"benches", land_benches}, {"basins", land_basins}, {"dug", land_dug}, {"valley", land_valley}, {"pithead", land_pithead}, {"wild", land_wild}, {"caldera", land_caldera}, {"shelter", land_shelter}, {"campus", land_campus}};
    all.at(id)(k, out);
}
void end_of(const Kit& k) {                             // marks left by water, once everything stands in it
    const auto& id = k.land.c.kinds[static_cast<std::size_t>(k.site.kind)].landform;
    if (id == "quay") end_quay(k); else if (id == "cliff") end_cliff(k); else if (id == "basins") end_basins(k); else if (id == "valley") end_valley(k);
    else if (id == "caldera") end_caldera(k); else if (id == "shelter") end_shelter(k); else if (id == "campus") end_campus(k);
}
Kit dressed(const Kit& from) {                          // a kind may have a style of its own
    Kit k(from);
    const auto& name = k.land.c.kinds[static_cast<std::size_t>(k.site.kind)].style;
    if (!name.empty()) k.s = style_named(k.land.c, name, k.site.family, k.seed);
    return k;
}
struct Planned { std::vector<Placed> parts; Net net; };
// What stands in a district follows from the seed alone, never from which part of it is being looked at.
Planned plan_district(const Kit& from) {
    Planned out;
    Kit k = dressed(from);
    k.net = &out.net; k.survey = true;
    Assembly a{k, k.land.c, {}, {}, {}, {}, 0};
    land_of(k, &a.sockets);
    assemble(a, k.land.c.kinds[static_cast<std::size_t>(k.site.kind)].variants[static_cast<std::size_t>(k.site.form)].rules, k.seed, {});
    out.parts = std::move(a.parts);
    return out;
}
void district(const Land& land, const Site& t, Canvas& c) {
    if (!c.sees(t.x0 - 80, -kSky, t.len() + 160, kDepth + kSky)) return;
    Canvas none({c.x0, 0, 0, 0});
    const Planned plan = plan_district(Kit(land, t, none, !t.right));
    const Kit k = dressed(Kit(land, t, c, !t.right));
    land_of(k, nullptr);
    for (const auto& p : plan.parts) { Kit own(k); own.s = p.style; p.draw(own); }
    serve(k, plan.net);
    weather(k, plan.net, hash(t.seed, 1, 0, 129));
    end_of(k);
}
