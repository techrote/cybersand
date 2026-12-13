// Diagnostic-only Water Dynamics river cause witness. Reuses the selected
// benchmark's exact recipe parser and profile-to-WorldConfig construction.
// No production kernel, default, fixture geometry or accounting is changed.
#define main retained_water_dynamics_benchmark_main
#include "../../native/bench/pf_renaissance_bench.cpp"
#undef main
#include "cybersand/interaction_rules.hpp"

namespace {
std::uint64_t total_water(const QuantityLedgerSnapshot& q) {
    return q.water_visible + q.water_overfill + q.water_ballistic;
}

std::size_t plant_rule() {
    for (std::size_t i = 0; i < kSpecializedInteractionRules.size(); ++i)
        if (kSpecializedInteractionRules[i].kernel == RuleKernel::Plant) return i;
    throw std::runtime_error("Plant kernel has no named quantity cause");
}

std::array<std::uint64_t,kQuantityMaterialSlots> census(const World& world, const Scene& scene) {
    std::array<std::uint64_t,kQuantityMaterialSlots> counts{};
    for (int y=0; y<scene.height; ++y) for (int x=0; x<scene.width; ++x) {
        const auto slot = static_cast<std::size_t>(world.stored_material(x,y));
        if (slot != 0U) ++counts.at(slot);
    }
    return counts;
}

void validate_causes(const QuantityLedgerSnapshot& first, const QuantityLedgerSnapshot& now,
                     std::size_t rule, bool inert, int tick) {
    std::uint64_t produced=0, consumed=0;
    for (std::size_t i=0; i<now.kinds.size(); ++i) {
        require(now.kinds[i].produced >= first.kinds[i].produced &&
                now.kinds[i].consumed >= first.kinds[i].consumed,"non-monotone quantity cause counter");
        produced += now.kinds[i].produced-first.kinds[i].produced;
        consumed += now.kinds[i].consumed-first.kinds[i].consumed;
    }
    const auto plant_consumed=now.kernel_rules[rule].consumed-first.kernel_rules[rule].consumed;
    require(produced == 0,"unexpected Water production in river at tick "+std::to_string(tick));
    require(consumed == plant_consumed,"river sink not explained by Plant kernel at tick "+std::to_string(tick));
    require(total_water(first) >= consumed && total_water(now) == total_water(first)-consumed,
            "river Water decrease not exactly matched by named cause at tick "+std::to_string(tick));
    for (std::size_t i=0; i<now.pair_rules.size(); ++i)
        require(now.pair_rules[i] == first.pair_rules[i],"unexpected pair-reaction cause");
    for (std::size_t i=0; i<now.kernel_rules.size(); ++i) if (i != rule)
        require(now.kernel_rules[i] == first.kernel_rules[i],"unexpected non-Plant kernel Water cause");
    if (inert) require(consumed == 0 && now.material_cells[11] == first.material_cells[11],
                       "zero-energy Plant control lost Water or grew");
}

void report(const World& world, const Scene& scene, const QuantityLedgerSnapshot& first,
            const std::string& profile, bool inert, int tick, std::size_t rule) {
    const auto q=world.quantity_ledger();
    const auto actual=census(world,scene);
    require(actual == q.material_cells,"independent stored material census differs from quantity ledger");
    require(world.water_quantity({0,0,scene.width,scene.height}) == q.water_visible+q.water_overfill,
            "independent spatial Water quantity differs from ledger");
    const auto plant_consumed=q.kernel_rules[rule].consumed-first.kernel_rules[rule].consumed;
    std::cout << "RIVER_CAUSE {\"profile\":\"" << profile << "\",\"control\":\""
              << (inert ? "zero_energy_plant" : "authored_plant") << "\",\"tick\":" << tick
              << ",\"workers_requested\":" << world.config().worker_threads
              << ",\"initial_water\":" << total_water(first) << ",\"water\":" << total_water(q)
              << ",\"visible\":" << q.water_visible << ",\"overfill\":" << q.water_overfill
              << ",\"ballistic\":" << q.water_ballistic << ",\"plant_consumed\":" << plant_consumed
              << ",\"initial_plant_cells\":" << first.material_cells[11]
              << ",\"plant_cells\":" << q.material_cells[11]
              << ",\"physical_hash\":\"" << hex(world.physical_state_hash()) << "\",\"material_cells\":{";
    bool comma=false;
    for (std::size_t i=1; i<actual.size(); ++i) if (actual[i] != 0U) {
        if (comma) std::cout << ',';
        std::cout << '\"' << i << "\":" << actual[i]; comma=true;
    }
    std::cout << "},\"kernel_rule\":\"int.kernel.plant.growth.v1\",\"unexplained_water_loss\":0}\n";
}
}

int main(int argc, char** argv) {
    try {
        require(argc >= 4,"usage: water_causes CANVAS PROFILE authored_plant|zero_energy_plant [key=value ...]");
        const auto scene=load_canvas(argv[1]);
        const std::string profile=argv[2], control=argv[3];
        require(!profile.empty() && profile.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789_")==std::string::npos,
                "invalid profile label");
        require(control=="authored_plant" || control=="zero_energy_plant","invalid Plant control");
        const bool inert=control=="zero_energy_plant";
        Args args;
        for (int i=4; i<argc; ++i) {
            const std::string value=argv[i]; const auto equals=value.find('=');
            require(equals!=std::string::npos,"expected key=value argument");
            require(args.kv.emplace(value.substr(0,equals),value.substr(equals+1)).second,"duplicate argument");
        }
        const int ticks=static_cast<int>(args.num("ticks",120));
        require(ticks>=120 && ticks<=1200,"causal witness requires 120..1200 actual ticks");
        const auto cfg=make_config(args,scene.width,scene.height);
        World world(cfg);
        const RectI64 extent{0,0,scene.width,scene.height};
        world.reserve_region(extent);
        for (const auto& r:scene.rects)
            for (int y=r[1]; y<r[1]+r[3]; ++y) for (int x=r[0]; x<r[0]+r[2]; ++x) {
                const auto material=static_cast<Material>(r[4]);
                if (inert && material==Material::Plant)
                    require(world.set_cell_state(x,y,material,0,0),"install zero-growth Plant control");
                else world.set(x,y,material);
            }
        world.configure_transient_obstacles(extent,true);
        world.set_simulation_region(extent);
        const auto first=world.quantity_ledger();
        require(first.material_cells[11]==3600 && total_water(first)==62875350,
                "not the unchanged selected river recipe");
        const auto rule=plant_rule();
        report(world,scene,first,profile,inert,0,rule);
        for (int tick=1; tick<=ticks; ++tick) {
            (void)world.tick();
            const auto q=world.quantity_ledger();
            validate_causes(first,q,rule,inert,tick);
            if (tick%30==0 || tick==ticks) report(world,scene,first,profile,inert,tick,rule);
        }
        if (!inert) require(world.quantity_ledger().kernel_rules[rule].consumed>first.kernel_rules[rule].consumed,
                            "active Plant control did not exercise Water consumption");
        std::cout << "RIVER_CAUSE_RESULT {\"completed\":true,\"ticks\":" << ticks << "}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "RIVER_CAUSE_FAILURE " << error.what() << '\n';
        return 1;
    }
}
