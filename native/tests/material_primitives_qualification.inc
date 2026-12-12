// Source-built convergence witnesses; compiled by the original full test registry.
namespace material_primitives_tests {
using namespace cybersand;

WorldConfig config(unsigned workers = 1) {
    WorldConfig c;
    c.chunk_size = 32;
    c.activity_block_size = c.scheduling_core_size = 16;
    c.worker_threads = workers;
    c.parallel_job_threshold = 1;
    c.active_core_capacity = 1024;
    c.active_chunk_capacity = c.maximum_chunk_count = 256;
    return c;
}

void box(World& world, int width = 128, int height = 96) {
    world.reserve_region({0, 0, width, height});
    world.set_simulation_region(RectI64{0, 0, width, height});
    for (int x = 0; x < width; ++x) {
        world.set(x, 0, Material::Wall); world.set(x, height - 1, Material::Wall);
    }
    for (int y = 1; y < height - 1; ++y) {
        world.set(0, y, Material::Wall); world.set(width - 1, y, Material::Wall);
    }
}

std::size_t count(const World& w, Material material, int width = 128, int height = 96) {
    std::size_t n = 0;
    for (int y = 0; y < height; ++y) for (int x = 0; x < width; ++x)
        n += w.stored_material(x, y) == material;
    return n;
}

std::size_t cargo(const World& w, Material carrier, int width = 128, int height = 96) {
    std::size_t n = 0;
    for (int y = 0; y < height; ++y) for (int x = 0; x < width; ++x)
        n += w.stored_material(x, y) == carrier && behaviour_carrying(w.stored_state_a(x, y));
    return n;
}

void mixed_scene(World& w) {
    box(w, 192, 128);
    for (int x = 8; x < 54; ++x) w.set(x, 52, Material::Wall);
    for (int y = 39; y < 52; ++y) { w.set(8, y, Material::Wall); w.set(53, y, Material::Wall); }
    for (int x = 9; x < 53; ++x) for (int y = 49; y < 52; ++y) w.set(x, y, Material::Sand);
    for (int x = 12; x < 50; ++x) w.set(x, 48, Material::Water);
    for (int y = 30; y < 65; ++y) w.set(70, y, Material::Wall);
    for (int x = 70; x < 80; ++x) w.set(x, 29, Material::Rust);
    w.set(98, 28, Material::Metal);
    for (int x = 99; x < 110; ++x) w.set(x, 28, Material::Paste);
    w.set(110, 28, Material::Wood);
    for (int x = 10; x < 160; x += 12) { w.set(x, 126, Material::Mite); w.set(x + 3, 126, Material::Sand); }
    for (int x = 136; x < 151; x += 3) {
        w.set(x, 70, Material::Seed); w.set(x + 1, 70, Material::Wood);
        w.set(x, 50, Material::CopperPipe); w.set(x, 52, Material::Lava);
    }
    w.set(170, 110, Material::Cobblestone);
    for (int x = 80; x < 100; ++x) w.set(x, 90 + x % 4, Material::Stone);
}
} // namespace material_primitives_tests

void test_material_primitives_default_off() {
    using namespace material_primitives_tests;
    auto a = std::make_unique<World>(config()); auto b = std::make_unique<World>(config());
    require(b->set_sand_wetting_enabled(false) && b->set_absorption_mechanisms(0) &&
        b->set_behaviour_profiles(nullptr, 0), "explicit defaults refused");
    mixed_scene(*a); mixed_scene(*b);
    require(!b->has_material_primitives() && b->physical_state_hash_version() == a->physical_state_hash_version(),
        "default-off changed physical identity domain");
    for (unsigned tick = 0; tick < 48; ++tick) {
        (void)a->tick(); (void)b->tick();
        require(a->state_hash() == b->state_hash() && a->physical_state_hash() == b->physical_state_hash(),
            "explicit off changed original trajectory");
    }
    require(a->save_physical_state() == b->save_physical_state(), "default-off changed save bytes");
    require(a->render_visual_state(Material::Sand, 255, 0) == 0, "disabled wet state leaked into appearance");
}

void test_material_primitives_configuration() {
    using namespace material_primitives_tests;
    World world(config());
    BehaviourProfile p; p.material = Material::Sand; p.primitives = kBehaveSignal;
    require(world.set_sand_wetting_enabled(true), "wet opt-in refused");
    const auto initial = world.state_hash();
    require(!world.set_behaviour_profiles(&p, 1) && world.state_hash() == initial,
        "wet/signal same-material collision changed authority");
    require(!world.set_absorption_mechanisms(16) && world.state_hash() == initial, "invalid mask mutated authority");
    require(world.set_sand_wetting_enabled(false) && world.set_behaviour_profiles(&p, 1), "empty profile install refused");
    require(!world.set_sand_wetting_enabled(true), "reverse signal/wet collision accepted");
    world.set(10, 10, Material::Sand);
    const auto retained = world.state_hash();
    auto changed = p; ++changed.refractory;
    require(!world.set_behaviour_profiles(&changed, 1) && !world.set_behaviour_profiles(nullptr, 0) &&
        world.state_hash() == retained, "occupied profile changed or removed state");
    require(world.set_behaviour_profiles(&p, 1) && world.state_hash() == retained, "idempotent install changed state");
    p.autofire_period = 999;
    require(world.config().behaviour_profiles->front().autofire_period == 0, "profile did not own immutable copy");
    world.clear(); require(world.behaviour_profile_count() == 1, "clear dropped profile configuration");
    require(world.set_behaviour_profiles(nullptr, 0), "empty-world profile removal refused");
    p.material = Material::Paste; p.primitives = kBehaveSignal | kBehaveLattice;
    const auto refused = [&](const BehaviourProfile& row) {
        const auto before = world.state_hash();
        require(!world.set_behaviour_profiles(&row, 1) && world.state_hash() == before,
            "unsupported profile did not refuse atomically");
    };
    refused(p);
    p.primitives = kBehaveCarry | kBehaveMetabolise; refused(p);
    p.primitives = kBehaveLattice | kBehaveWander; refused(p);
    p.primitives = kBehaveClump | kBehaveSignal; refused(p);
    p.primitives = kBehaveGrow | kBehaveReplicate; refused(p);
    p.primitives = kBehaveSignal; p.material = Material::Water; refused(p);
    p.material = static_cast<Material>(10); refused(p);
    p.material = Material::Paste; p.signal_target.add(Material::Water); refused(p);
    p.signal_target = {}; p.signal_product = Material::Water; refused(p);
    p.signal_product = Material::Empty; p.food.add_classes(kClassLiquid); refused(p);
    p.food = {}; p.primitives = static_cast<std::uint16_t>(1U << 15U); refused(p);
    p.primitives = kBehaveSeek; p.sense_radius = 33; refused(p);
    p.sense_radius = 12;
    World parallel(config(2));
    const auto before = parallel.state_hash();
    require(!parallel.set_behaviour_profiles(&p, 1) && parallel.state_hash() == before,
        "wide probe bypassed threaded read boundary");
    require(world.set_behaviour_profiles(&p, 1), "bounded serial wide probe refused");
    World historical(config());
    p.material = Material::Sand; p.primitives = kBehaveWander;
    require(historical.set_sand_wetting_enabled(true) && historical.set_sand_wetting_enabled(false) &&
        historical.set_behaviour_profiles(&p, 1) &&
        historical.set_cell_state(3, 3, Material::Sand, behaviour_state(64, 3, false), 0),
        "retired absorption owner misread new profile heading as a liquid slot");
    world.quarantine_external_coupling();
    const auto failed = world.state_hash();
    require(!world.set_sand_wetting_enabled(true) && !world.set_absorption_mechanisms(1) &&
        !world.set_behaviour_profiles(nullptr, 0) && world.state_hash() == failed,
        "quarantined owner accepted experimental mutation");
    world.clear(); require(!world.has_failed() && world.behaviour_profile_count() == 1,
        "clear did not recover retained configuration");
}

void test_material_primitives_prepared() {
    using namespace material_primitives_tests;
    World source(config()); const auto rows = behaviour_evaluation_profiles();
    require(source.set_sand_wetting_enabled(true) && source.set_absorption_mechanisms(kAbsorbAllMechanisms) &&
        source.set_behaviour_profiles(rows.data(), rows.size()), "combined configuration refused");
    normalization::FinalSetupInput input; input.setup.domain = {0, 0, 64, 64}; input.setup.seed = 7;
    input.cells = {
        {10, 10, Material::Sand, static_cast<std::uint16_t>(absorption_state(1, 191) | (9U << 10U)), 0, 207},
        {20, 10, Material::Mite, behaviour_state(0, 3, true), 0, 200},
        {30, 10, Material::Seed, 123, 0, 200},
        {40, 10, Material::Rust, 0, 3, 200},
        {50, 10, Material::Paste, 0, 2, 200},
    };
    const auto retained = source.state_hash();
    auto result = std::make_unique<PreparedWorldBuilder::Result>(PreparedWorldBuilder::prepare(
        source.config(), input, normalization::NormalizationOptIn::None));
    require(std::holds_alternative<PreparedWorld>(*result), "prepared combined compact state refused");
    auto next = std::get<PreparedWorld>(*result).take_world();
    for (const auto& cell : input.cells)
        require(next->stored_material(cell.x, cell.y) == cell.material &&
            next->stored_state_a(cell.x, cell.y) == cell.state_a && next->stored_state_b(cell.x, cell.y) == cell.state_b &&
            next->stored_temperature(cell.x, cell.y) == cell.temperature, "prepared world lost state ownership");
    require(next->sand_wetting_enabled() && next->behaviour_profile_count() == rows.size() &&
        next->absorption_mechanisms() == kAbsorbAllMechanisms && source.state_hash() == retained,
        "prepared candidate changed config or retained owner");
    require(next->render_visual_state(Material::Mite, behaviour_state(0, 3, true), 0) == 0 &&
        next->render_visual_state(Material::Sand, input.cells[0].state_a, 0) == absorption_visual(input.cells[0].state_a),
        "render projection reinterpreted compact state");
    bool refused = false; try { (void)next->save_physical_state(); } catch (const std::logic_error&) { refused = true; }
    require(refused && next->physical_state_format_version() == 0, "unsupported CYPS silently dropped profiles");
    World ordinary(config()); const auto bytes = ordinary.save_physical_state();
    refused = false; try { (void)World::restore_physical_state(next->config(), bytes); }
    catch (const std::invalid_argument&) { refused = true; }
    require(refused && source.state_hash() == retained, "CYPS restore reinterpreted profiles");
    require(next->set_sand_wetting_enabled(false), "wet off refused");
    auto disabled = PreparedWorldBuilder::prepare(next->config(), input, normalization::NormalizationOptIn::None);
    require(std::holds_alternative<PreparedWorld>(disabled) &&
        std::get<PreparedWorld>(disabled).world().stored_state_a(10, 10) == input.cells[0].state_a,
        "disabled wet state was dropped during prepared continuation");
    auto invalid = input; invalid.cells[0].state_a = static_cast<std::uint16_t>(absorption_state(3, 191) | (9U << 10U));
    auto rejected = PreparedWorldBuilder::prepare(source.config(), invalid, normalization::NormalizationOptIn::None);
    require(std::holds_alternative<ConstructionRefusal>(rejected) && source.state_hash() == retained,
        "unsupported absorption slot admitted or mutated live owner");
}

void test_material_primitives_mixed_workers() {
    using namespace material_primitives_tests;
    const auto rows = behaviour_evaluation_profiles();
    std::vector<std::unique_ptr<World>> owners;
    for (const unsigned workers : {1U, 2U, 4U}) {
        auto w = std::make_unique<World>(config(workers));
        require(w->set_sand_wetting_enabled(true) && w->set_absorption_mechanisms(kAbsorbAllMechanisms) &&
            w->set_behaviour_profiles(rows.data(), rows.size()), "supported mixed worker configuration refused");
        mixed_scene(*w); owners.push_back(std::move(w));
    }
    std::array<unsigned, 3> observed{};
    for (unsigned tick = 0; tick < 128; ++tick) {
        for (unsigned i = 0; i < owners.size(); ++i) {
            const auto stats = owners[i]->tick(); observed[i] = std::max(observed[i], stats.worker_threads_observed);
        }
        for (unsigned i = 1; i < owners.size(); ++i)
            require(owners[i]->state_hash() == owners[0]->state_hash() &&
                owners[i]->physical_state_hash() == owners[0]->physical_state_hash(),
                "mixed wet/profile worker trajectory diverged");
    }
    require(observed[1] > 1 && observed[2] > 1, "mixed worker comparison executed only one worker");
    for (unsigned i = 0; i < owners.size(); ++i)
        std::cout << "MATERIAL_PRIMITIVES workers=" << owners[i]->config().worker_threads << " observed=" << observed[i]
            << " state=" << owners[i]->state_hash() << " physical=" << owners[i]->physical_state_hash() << '\n';
}

void test_material_primitives_life_combinations() {
    using namespace material_primitives_tests;
    World w(config()); box(w);
    BehaviourProfile p; p.material = Material::Paste; p.primitives = kBehaveSignal | kBehaveMetabolise | kBehaveReplicate;
    p.initial_energy = 80; p.replicate_energy = 120; p.food_energy = 80; p.starve_chance_log2 = 0;
    p.food.add(Material::Wood); p.signal_trigger.add(Material::Metal); p.signal_target.add(Material::Glass);
    p.signal_product = Material::Stone; p.remains = Material::Empty;
    require(w.set_behaviour_profiles(&p, 1), "Signal+life compatible register ownership refused");
    w.set(31, 30, Material::Metal); w.set(32, 30, Material::Paste);
    w.set(32, 31, Material::Wood); w.set(33, 30, Material::Glass);
    std::size_t peak = 1; bool converted = false;
    for (unsigned tick = 0; tick < 200; ++tick) {
        (void)w.tick(); peak = std::max(peak, count(w, Material::Paste)); converted |= count(w, Material::Stone) > 0;
    }
    require(peak > 1 && converted && count(w, Material::Paste) == 0,
        "Signal+life did not convert, replicate on food and expire on its finite budget");
    w.clear(); p = {}; p.material = Material::Rust; p.primitives = kBehaveLattice | kBehaveMetabolise | kBehaveReplicate;
    p.initial_energy = 200; p.replicate_energy = 250; p.starve_chance_log2 = 7; p.remains = Material::Empty;
    require(w.set_behaviour_profiles(&p, 1), "Lattice+life compatible lanes refused"); box(w);
    w.set(30, 60, Material::Wall); w.set(30, 59, Material::Rust);
    for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_material(30, 59) == Material::Rust && w.stored_state_a(30, 59) > 0 &&
        w.stored_state_b(30, 59) == 0, "Lattice support overwrote life energy");
    w.set(30, 60, Material::Empty);
    for (unsigned tick = 0; tick < 64; ++tick) (void)w.tick();
    require(w.stored_material(30, 59) != Material::Rust && count(w, Material::Rust) == 1,
        "Lattice+life did not fall without losing life state");
}

void test_material_primitives_carry_payload() {
    using namespace material_primitives_tests;
    World w(config()); box(w);
    BehaviourProfile p; p.material = Material::Mite; p.primitives = kBehaveWander | kBehaveCarry;
    p.carry = Material::Sand; p.deposit_at.add(Material::Sand); p.pickup_chance_log2 = 0;
    require(w.set_sand_wetting_enabled(true) && w.set_behaviour_profiles(&p, 1), "wet/carry coexistence refused");
    for (int x = 12; x < 110; x += 8) { w.set(x, 94, Material::Mite); w.set(x + 1, 94, Material::Sand); }
    const auto grains = count(w, Material::Sand); std::size_t peak = 0;
    for (unsigned tick = 0; tick < 200; ++tick) {
        (void)w.tick(); peak = std::max(peak, cargo(w, Material::Mite));
        require(count(w, Material::Sand) + cargo(w, Material::Mite) == grains, "mixed carry created or lost Sand");
    }
    require(peak > 0, "carry conservation witness never picked up a grain");
    w.clear(); box(w);
    require(w.set_cell_state(31, 94, Material::Sand, absorption_state(1, 255), 0), "wet payload setup failed");
    w.set(30, 94, Material::Mite);
    (void)w.tick();
    require(count(w, Material::Sand) == 1 && cargo(w, Material::Mite) == 0,
        "compact cargo discarded absorbed payload");
    w.clear(); box(w); w.set(31, 94, Material::Sand); w.set_temperature(31, 94, 350); w.set(30, 94, Material::Mite);
    (void)w.tick();
    require(count(w, Material::Sand) == 1 && cargo(w, Material::Mite) == 0, "compact cargo discarded thermal payload");
}

void test_material_primitives_growth_clump() {
    using namespace material_primitives_tests;
    World w(config()); box(w);
    BehaviourProfile grow; grow.material = Material::Cobblestone; grow.primitives = kBehaveGrow;
    grow.initial_growth = 5; grow.grow_chance_log2 = 0; grow.grow_weights = {0, 0, 0, 1};
    require(w.set_behaviour_profiles(&grow, 1), "Grow fixture refused");
    w.set(20, 50, grow.material); w.set(20, 49, Material::Wall);
    for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_state_b(20, 50) == 5 && count(w, grow.material) == 1, "blocked Grow lost its tip budget");
    w.set(20, 49, Material::Empty);
    for (unsigned tick = 0; tick < 16; ++tick) (void)w.tick();
    require(count(w, grow.material) == 6 && w.stored_state_b(20, 45) == 0,
        "dormant Grow did not wake or exceeded its length budget");
    w.clear(); BehaviourProfile clump; clump.material = Material::Stone; clump.primitives = kBehaveClump;
    clump.clump_freeze = true;
    require(w.set_behaviour_profiles(&clump, 1), "Clump freeze fixture refused"); box(w);
    w.set(40, 94, clump.material); for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_state_b(40, 94) == 1, "grounded Clump failed to freeze");
    const auto state = w.stored_state_a(40, 94);
    w.set(40, 95, Material::Empty); for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_material(40, 94) == clump.material && w.stored_state_a(40, 94) == state,
        "frozen Clump lost its declared frozen-state semantics");
}

void test_material_primitives_wet_wakeup() {
    using namespace material_primitives_tests;
    auto c = config(); c.sleep_after_quiet_ticks = 1;
    World w(c); box(w, 64, 64); require(w.set_sand_wetting_enabled(true), "wet fixture refused");
    require(w.set_cell_state(30, 3, Material::Sand, 255, 0), "falling wet setup failed");
    for (unsigned tick = 0; tick < 200; ++tick) (void)w.tick();
    require(w.stored_material(30, 62) == Material::Sand, "alternate-tick wet fall slept before landing");
    const auto wet_state = w.stored_state_a(30, 62);
    require(wet_state != 0 && w.set_sand_wetting_enabled(false), "wet toggle setup failed");
    for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_state_a(30, 62) == wet_state && w.render_visual_state(Material::Sand, wet_state, 0) == 0,
        "disabling wetting reset state or left wet appearance");
    bool refused = false; try { (void)w.save_physical_state(); } catch (const std::logic_error&) { refused = true; }
    require(refused, "disabled wet history silently became an ordinary save");
    require(w.set_sand_wetting_enabled(true), "wet reenable refused");
    for (unsigned tick = 0; tick < 5000; ++tick) (void)w.tick();
    require(w.stored_state_a(30, 62) == 0, "reenabled wet history did not resume drying");
    w.set(30, 61, Material::Water);
    for (unsigned tick = 0; tick < 8; ++tick) (void)w.tick();
    require(w.stored_state_a(30, 62) != 0, "resting dry grain did not wake on Water contact");
}
