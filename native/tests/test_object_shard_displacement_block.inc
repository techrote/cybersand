// Displacement block: an owner whose attempted pose has no legal place for the
// loose material in front of it stays at its previous accepted pose. Armed only
// by the route that restores the solver afterwards; disarmed, the explicit
// refusals tested above are unchanged.
namespace displacement_block_test {
struct Tank {
    World owner;std::unique_ptr<Coordinator> c;std::vector<Handle> bodies;bool ready{};
    std::uint16_t amount{};
};
inline WorldConfig serial() {WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;return wc;}
// A 128 x 96 region full of Water except the listed dry columns, with one 3 x 3
// Wood owner at every origin.
inline void fill(Tank& t,std::span<const std::pair<int,int>> origins,int dry_from=128,Config config=small_config()) {
    const RectI64 domain{0,0,128,96};
    t.owner.reserve_region({-32,-32,192,160});t.owner.reserve_temperature_region({-32,-32,192,160});
    t.owner.set_simulation_region(domain);t.owner.configure_transient_obstacles(domain,true);(void)t.owner.tick();
    t.c=std::make_unique<Coordinator>(t.owner,config);auto& c=*t.c;
    t.amount=static_cast<std::uint16_t>(t.owner.config().water_experiment_policy.maximum());bool authored=true;
    for (int y=0;y<96;++y) for (int x=0;x<dry_from;++x)
        authored=c.edit(x,y,{Material::Water,t.amount,0,200}).outcome==Outcome::Accepted && authored;
    // A wall from edge to edge keeps the left half without a free surface.
    if (dry_from<128) for (int y=0;y<96;++y) authored=c.edit(50,y,{Material::Wall,0,0,200}).outcome==Outcome::Accepted && authored;
    for (const auto& [ox,oy]:origins) for (int y=oy;y<oy+3;++y) for (int x=ox;x<ox+3;++x)
        authored=c.edit(x,y,{Material::Wood,47,0,231}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    for (std::size_t n=0;n<origins.size();++n) {
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        t.bodies.push_back(prepared.shard);
    }
    t.ready=true;
}
inline std::vector<PoseSample> push(Coordinator& c,double dx,double dy,double vx,double vy) {
    auto moved=next_poses(c);
    for (auto& p:moved) {p.x+=dx;p.y+=dy;p.vx=vx;p.vy=vy;p.sleeping=false;}
    return moved;
}
inline std::vector<PoseSample> restored(Coordinator& c,const std::vector<PoseSample>& moved) {
    auto back=moved;std::uint64_t serial=0;for (const auto& p:back) serial=std::max(serial,p.pose_serial);
    for (auto& p:back) {
        for (const auto& r:c.protected_motion_responses()) if (r.compact_slot==UINT32_MAX && r.before.shard==p.shard) p=r.after;
        p.pose_serial=serial+1;
    }
    return back;
}
inline PoseSample at(const std::vector<PoseSample>& poses,Handle h) {for (const auto& p:poses) if (p.shard==h) return p;return {};}
}

// The owners close on the same oil-filled gap while displacing the surrounding
// water. A failed search must not consume a destination or install either pose.
void two_sweeps_retry_the_same_mixed_placement() {
    using namespace displacement_block_test;
    using Image=std::vector<std::pair<Payload,std::uint32_t>>;
    Image reference;
    for (const auto trial:{0,1,2}) {
        const bool reverse=trial==1,limited=trial==2;
        Tank t{World(serial())};
        const std::array<std::pair<int,int>,2> two{{{30,30},{34,30}}};
        auto config=small_config();
        if (limited) config.relocation_probe_budget=1;
        fill(t,two,128,config);if (!t.ready) return;auto& c=*t.c;
        if (limited) c.set_keep_sides(true);
        CHECK(c.edit(33,31,{Material::Oil,0,0,213}).outcome==Outcome::Accepted);
        const auto image=[&] {
            Image cells;
            for (int y=0;y<96;++y) for (int x=0;x<128;++x)
                cells.emplace_back(c.inspect_world(x,y),t.owner.transient_obstacle_at(x,y));
            return cells;
        };
        const auto squeeze=[&] {
            auto moved=push(c,.25,.25,8,120);
            for (auto& p:moved) if (p.x>32) {p.x-=.5;p.vx=-8;}
            if (reverse) std::reverse(moved.begin(),moved.end());
            return moved;
        };
        const auto before=image();
        auto corrected=next_poses(c);
        const auto jam=squeeze();
        if (limited) {
            // Even the 37-way same-side lookup must obey the owner's budget.
            const auto probes=c.metrics().relocation_probes;
            const auto refusals=c.metrics().relocation_probe_limit_hits;
            CHECK(c.accept_motion(jam).outcome==Outcome::Capacity && c.paused());
            CHECK(c.metrics().relocation_probes-probes<=config.relocation_probe_budget);
            CHECK(c.metrics().relocation_probe_limit_hits==refusals+1);
            CHECK(image()==before && c.metrics().relocated_cells==0);
            continue;
        }
        CHECK(c.accept_motion(jam).outcome==Outcome::DestinationUnavailable && c.paused());
        CHECK(image()==before && c.metrics().relocated_cells==0);
        for (auto& p:corrected) p.pose_serial=jam[0].pose_serial+1;
        std::array<std::uint64_t,2> group{jam[0].shard.id,jam[1].shard.id};
        std::sort(group.begin(),group.end());
        const auto resumed=c.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePoseGroup,group);
        CHECK(resumed.outcome==Outcome::Accepted && !c.paused());
        if (resumed.outcome!=Outcome::Accepted) return;
        for (int y=35;y<38;++y) for (int x=29;x<39;++x)
            CHECK(c.edit(x,y,empty()).outcome==Outcome::Accepted);
        const auto counts=t.owner.quantity_ledger().material_cells;
        CHECK(c.accept_motion(squeeze()).outcome==Outcome::Accepted);
        CHECK(c.metrics().relocated_water_cells>0 && c.metrics().relocated_cells>c.metrics().relocated_water_cells);
        CHECK(c.inspect_world(33,31).material==Material::Empty && t.owner.transient_obstacle_at(33,31)!=0);
        CHECK(t.owner.quantity_ledger().material_cells==counts);
        if (!reverse) reference=image();
        else CHECK(reference==image());
        check_population_balance(c);
    }
}

void displacement_block_stops_a_sealed_owner_and_nothing_else() {
    using namespace displacement_block_test;
    Tank t{World(serial())};const std::array<std::pair<int,int>,1> one{{{30,30}}};fill(t,one);if (!t.ready) return;auto& c=*t.c;
    const auto cells=t.owner.quantity_ledger().material_cells;const auto revision=c.world_material_revision();
    const auto origin=next_poses(c);const auto moved=push(c,.25,.25,8,120);
    // Disarmed: the reference refusal, then its explicit continuation.
    CHECK(c.accept_motion(moved).outcome==Outcome::DestinationUnavailable && c.paused());
    auto corrected=origin;for (auto& p:corrected) p.pose_serial=moved[0].pose_serial+1;
    CHECK(c.constrain_motion(corrected).outcome==Outcome::Accepted && !c.paused());
    c.set_displacement_block(true);
    auto again=push(c,.25,.25,8,120);
    CHECK(c.accept_motion(again).outcome==Outcome::Accepted);
    CHECK(!c.paused() && c.protected_motion_response_pending() && c.protected_motion_relocations().empty());
    CHECK(c.contact_arrests().size()==1 && c.contact_arrests()[0].confined && !c.contact_arrests()[0].persistent);
    CHECK(c.protected_motion_responses().size()==1);
    const auto response=c.protected_motion_responses()[0];
    CHECK(response.pose_rewind && response.submitted==again[0]);
    CHECK(response.after.x==origin[0].x && response.after.y==origin[0].y && response.after.rotation==origin[0].rotation);
    CHECK(response.after.vx==4 && response.after.vy==60 && !response.after.sleeping);
    CHECK(response.arrest_energy_after<=response.arrest_energy_before);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Fenced); // No tick before the solver is back.
    auto wrong=restored(c,again);wrong[0].x=again[0].x;
    CHECK(c.acknowledge_protected_motion_response(wrong).outcome==Outcome::Stale);
    CHECK(c.acknowledge_protected_motion_response(restored(c,again)).outcome==Outcome::Accepted);
    // Blocked at consecutive calls: exact rest at one pose, tick after tick.
    for (int step=0;step<480;++step) {
        const auto press=push(c,0,.01,0,.65);
        CHECK(c.accept_motion(press).outcome==Outcome::Accepted);
        if (c.contact_arrests().size()!=1) {CHECK(false);return;}
        const auto& rest=c.protected_motion_responses()[0].after;
        CHECK(c.contact_arrests()[0].persistent && rest.vx==0 && rest.vy==0 && rest.x==origin[0].x && rest.y==origin[0].y);
        CHECK(c.acknowledge_protected_motion_response(restored(c,press)).outcome==Outcome::Accepted);
    }
    CHECK(c.world_material_revision()==revision && t.owner.quantity_ledger().material_cells==cells);
    CHECK(c.metrics().relocated_cells==0 && c.metrics().displacement_blocks==481 && c.metrics().displacement_block_fallbacks==0);
    // Only the first two needed a search; a World tick and room below free it.
    CHECK(c.metrics().displacement_block_latched==479);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);(void)t.owner.tick();
    CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    for (int x=30;x<33;++x) CHECK(c.edit(x,40,empty()).outcome==Outcome::Accepted);
    const auto open=push(c,0,.01,0,.65);
    CHECK(c.accept_motion(open).outcome==Outcome::Accepted && c.contact_arrests().empty() && !c.protected_motion_response_pending());
    CHECK(c.m4_owner_readback().bodies[0].pose.y==open[0].y);
    check_population_balance(c);
}

void displacement_block_leaves_free_owners_moving_and_carries_followers() {
    using namespace displacement_block_test;
    // The second owner has dry room beside it, the first has none in reach.
    Tank t{World(serial())};const std::array<std::pair<int,int>,2> two{{{10,30},{100,30}}};fill(t,two,104);if (!t.ready) return;auto& c=*t.c;
    c.set_displacement_block(true);const auto origin=next_poses(c);
    const auto cells=t.owner.quantity_ledger().material_cells;
    const auto moved=push(c,0,.25,0,60);
    CHECK(c.accept_motion(moved).outcome==Outcome::Accepted);
    CHECK(c.contact_arrests().size()==1);if (c.contact_arrests().size()!=1) return;
    const auto stopped=c.contact_arrests()[0].shard;
    for (const auto& b:c.snapshot().bodies) if (b.has_body) {
        const auto want=b.shard==stopped ? at(origin,b.shard) : at(moved,b.shard);
        CHECK(b.pose.x==want.x && b.pose.y==want.y);
    }
    CHECK(at(origin,stopped).x<50 && c.metrics().relocated_water_cells>0);
    CHECK(c.acknowledge_protected_motion_response(restored(c,moved)).outcome==Outcome::Accepted);
    CHECK(t.owner.quantity_ledger().material_cells==cells);check_population_balance(c);
    // One owner lands where the blocked one still is: it goes back as well.
    Tank s{World(serial())};const std::array<std::pair<int,int>,2> stack{{{30,30},{30,26}}};fill(s,stack);if (!s.ready) return;auto& d=*s.c;
    d.set_displacement_block(true);const auto before=next_poses(d);auto drop=push(d,0,.25,0,60);
    for (auto& p:drop) if (p.y<28) p.y+=.75+.5; // The upper owner crosses the one-cell gap.
    CHECK(d.accept_motion(drop).outcome==Outcome::Accepted);
    CHECK(d.contact_arrests().size()==2 && !d.paused());
    for (const auto& r:d.protected_motion_responses()) CHECK(r.after.y==at(before,r.after.shard).y);
    CHECK(d.acknowledge_protected_motion_response(restored(d,drop)).outcome==Outcome::Accepted);
}

// Work beyond two plan budgets stops the search: everyone who moved goes back.
void displacement_block_bounds_its_search_and_repeats_exactly() {
    using namespace displacement_block_test;
    std::array<std::vector<PoseSample>,2> outcome;
    for (auto& result:outcome) {
        auto config=small_config();config.relocation_probe_budget=1;
        Tank t{World(serial())};const std::array<std::pair<int,int>,3> three{{{20,30},{50,30},{80,30}}};
        fill(t,three,128,config);if (!t.ready) return;auto& c=*t.c;c.set_displacement_block(true);
        const auto origin=next_poses(c);const auto moved=push(c,0,1.5,0,360);
        CHECK(c.accept_motion(moved).outcome==Outcome::Accepted && c.contact_arrests().size()==3);
        CHECK(c.metrics().displacement_block_fallbacks==1 && c.metrics().relocation_probes<=3 && c.metrics().relocated_cells==0);
        for (const auto& b:c.snapshot().bodies) if (b.has_body) {CHECK(b.pose.y==at(origin,b.shard).y);result.push_back(b.pose);}
        CHECK(c.acknowledge_protected_motion_response(restored(c,moved)).outcome==Outcome::Accepted);check_population_balance(c);
    }
    CHECK(outcome[0].size()==3 && outcome[0].size()==outcome[1].size());
    for (std::size_t i=0;i<outcome[0].size() && i<outcome[1].size();++i)
        CHECK(outcome[0][i].x==outcome[1][i].x && outcome[0][i].y==outcome[1][i].y && outcome[0][i].vy==outcome[1][i].vy);
}

void displacement_block_covers_the_region_edge_the_envelope_and_the_probe_budget() {
    using namespace displacement_block_test;
    for (int mode=0;mode<3;++mode) {
        auto config=small_config();if (mode==2) config.relocation_probe_budget=1;
        Tank t{World(serial())};const std::array<std::pair<int,int>,1> one{{{mode==0 ? 110 : 60,30}}};
        fill(t,one,mode==2 ? 128 : 0,config);if (!t.ready) return;auto& c=*t.c;const auto origin=next_poses(c);
        auto moved=origin;moved[0].sleeping=false;
        if (mode==0) for (int n=0;n<8;++n) { // Walk to the edge, then try to leave.
            c.set_displacement_block(true);moved=next_poses(c);moved[0].x+=2;moved[0].vx=100;
            CHECK(c.accept_motion(moved).outcome==Outcome::Accepted);
            if (!c.contact_arrests().empty()) break;
        } else {
            moved[0].y+=mode==1 ? 9 : 1.5;moved[0].vy=2000;
            CHECK(c.accept_motion(moved).outcome!=Outcome::Accepted);
            if (mode==2) {auto back=origin;back[0].pose_serial=moved[0].pose_serial+1;CHECK(c.constrain_motion(back).outcome==Outcome::Accepted);}
            c.set_displacement_block(true);moved[0].pose_serial+=2;
            CHECK(c.accept_motion(moved).outcome==Outcome::Accepted);
        }
        CHECK(c.contact_arrests().size()==1 && !c.paused());
        for (const auto& b:c.snapshot().bodies) if (b.has_body) CHECK(b.pose.x+4<=128 && b.pose.y==origin[0].y);
        CHECK(c.acknowledge_protected_motion_response(restored(c,moved)).outcome==Outcome::Accepted);
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);(void)t.owner.tick();
        CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);check_population_balance(c);
    }
}
