// These fixtures use the same one-cell contacts as the authored workshop.
// Enclose a liquid when testing its effect on stationary stock so that
// draining the fixture cannot masquerade as a missing reaction.
void workshop_construction() {
    using M = Material;
    namespace mm = material_mechanical;
    for (int i = 238; i <= 253; ++i) {
        const auto stock = static_cast<M>(i);
        CHECK(mm::structural_supported(stock) == (i < 246 || i > 249));
        CHECK((mm::crumb(stock) == M::Empty) == (i >= 246 && i <= 249));
    }
    CHECK(mm::crumb(M::PitchPine) == M::Ash && mm::crumb(M::FeltBoard) == M::Ash);
    CHECK(mm::crumb(M::TemperedPane) == M::Cullet && mm::crumb(M::TripBolt) == M::AlloyFilings);
    for (const auto liquid : {M::Water, M::Brine, M::Empty}) {
        auto w = world();
        fill(w, 12, 20, 32, 8, M::Wall);
        w.set(16, 24, M::LimeMortar);
        w.set(24, 24, M::SaltPlaster);
        w.set(32, 24, M::KilnBrick);
        w.set(40, 24, M::TemperedPane);
        for (int x = 16; x <= 40; x += 8) w.set(x - 1, 24, liquid);
        run(w, 1);
        CHECK(w.get(32, 24) == (liquid == M::Empty ? M::KilnBrick : M::RawClay));
        run(w, 259);
        CHECK(w.get(16, 24) == M::LimeMortar && (w.stored_state_a(16, 24) == 255U) == (liquid == M::Water));
        CHECK(w.get(24, 24) == (liquid == M::Water ? M::Dust : liquid == M::Brine ? M::RockSaltBlock : M::SaltPlaster));
        // With the pour left in place Water's existing RawClay reaction follows.
        CHECK(w.get(32, 24) == (liquid == M::Water ? M::Paste : liquid == M::Brine ? M::RawClay : M::KilnBrick));
        CHECK(w.get(40, 24) == M::TemperedPane);
        w.set(15, 24, M::Empty);
        run(w, 280);
        CHECK(w.get(16, 24) == (liquid == M::Water ? M::Concrete : M::LimeMortar));
    }
    for (const bool hot : {false, true}) {
        auto w = world();
        fill(w, 8, 16, 32, 8, M::Wall);
        w.set(16, 20, M::TemperedPane);
        w.set(24, 20, M::FireDoor);
        w.set(32, 20, M::KilnBrick);
        if (hot) for (int x = 16; x <= 32; x += 8) w.set(x - 1, 20, M::Fire);
        run(w, 36);
        CHECK(w.get(16, 20) == M::TemperedPane && (w.stored_state_a(16, 20) >= 96U) == hot);
        CHECK(w.get(24, 20) == (hot ? M::Firebrick : M::FireDoor));
        CHECK(w.get(32, 20) == (hot ? M::CeramicTile : M::KilnBrick));
        w.set(15, 20, M::Water);
        run(w, 4);
        CHECK(w.get(16, 20) == (hot ? M::Cullet : M::TemperedPane));
        if (hot) CHECK(w.stored_state_a(16, 20) == 240U);
    }
    auto tile = world();
    fill(tile, 16, 20, 8, 8, M::Wall);
    tile.set(20, 24, M::QuenchTile);
    for (int i = 0; i < 5; ++i) {
        tile.set(19, 24, M::Fire);
        run(tile, 3);
        CHECK(tile.get(19, 24) == (i == 4 ? M::Fire : M::Smoke));
        CHECK(tile.stored_state_a(20, 24) == (i >= 3 ? 0 : 255 - (i + 1) * 64));
    }
    tile.set(19, 24, M::Water);
    run(tile, 140);
    CHECK(tile.stored_state_a(20, 24) == 255U && tile.get(19, 24) == M::Water);
}
void workshop_burns() {
    using M = Material;
    for (const auto stock : {M::Wood, M::FeltBoard, M::PitchPine}) {
        auto w = world();
        fill(w, 10, 26, 24, 10, M::Wall);
        fill(w, 18, 30, 10, 1, stock);
        w.set(17, 30, M::Water);
        run(w, 24);
        CHECK(w.stored_state_a(18, 30) == 24U && (w.stored_state_a(21, 30) == 6U) == (stock == M::FeltBoard));
        CHECK(w.stored_state_a(22, 30) == 0U);
        if (stock == M::FeltBoard) CHECK(project_visual_state(stock, 24, 0) == 128U);
        w.set(17, 30, M::Fire);
        run(w, 32);
        CHECK(w.stored_state_b(18, 30) == 0U);
        w.set(17, 30, M::Wall);
        run(w, 230);
        CHECK(w.stored_state_a(18, 30) == 0U);
        w.set(17, 30, M::Fire);
        run(w, 36);
        CHECK(w.stored_state_b(18, 30) > 0U && w.stored_state_b(19, 30) > 0U);
        if (stock == M::PitchPine) CHECK(w.stored_state_b(18, 30) > 200U);
        w.set(17, 30, M::Brine);
        run(w, 10);
        CHECK(w.stored_state_b(18, 30) == 0U && w.stored_state_a(18, 30) != 0U);
    }
    for (const auto coolant : {M::Water, M::Brine}) {
        auto w = world();
        fill(w, 10, 20, 12, 6, M::Wall);
        w.set(15, 22, M::Fire); w.set(14, 22, coolant); w.set(16, 22, M::PitchPine);
        run(w, 8);
        CHECK(w.get(15, 22) == M::Smoke && w.stored_state_b(16, 22) == 0U);
        CHECK(w.get(14, 22) == (coolant == M::Water ? M::Steam : M::Brine));
    }
}
void workshop_roots() {
    using M = Material;
    for (const auto bed : {M::RedBrick, M::IndustrialBrick, M::Concrete}) {
        auto w = world();
        fill(w, 10, 35, 30, 2, bed);
        w.set(15, 34, M::DockMoss); w.set(14, 34, M::Water); w.set(13, 34, M::Wall);
        w.set(20, 33, M::LanternCap); w.set(21, 33, M::MemoryMesh);
        run(w, 600);
        const bool valid = bed != M::Concrete;
        CHECK(count(w, M::DockMoss) == (valid ? 11 : 1));
        CHECK((w.stored_state_b(20, 33) == 255U) == valid);
        CHECK((w.stored_state_b(21, 33) != 0U) == valid);
        w.set(17, 34, M::Glass);
        run(w, 600);
        CHECK(w.stored_state_b(20, 34) == 0U && w.stored_state_b(20, 33) == 0U && w.get(17, 34) == M::Glass);
    }
    for (const auto liquid : {M::Water, M::Brine}) {
        auto w = world();
        fill(w, 10, 18, 5, 2, M::RedBrick);
        fill(w, 10, 20, 2, 2, M::Wall);
        w.set(11, 19, liquid); w.set(12, 20, M::SaltVine);
        run(w, 640);
        CHECK(count(w, M::SaltVine) == (liquid == M::Brine ? 13 : 1));
        w.set(11, 19, M::Wall);
        run(w, 720);
        CHECK(w.stored_state_b(12, 32) == 0U);
    }
    for (const auto bed : {M::Ash, M::Concrete}) {
        auto w = world();
        fill(w, 10, 35, 10, 3, M::Wall);
        w.set(15, 35, bed); w.set(15, 34, M::AshFern);
        // The powder rises and Water occupies the lower half of the pocket.
        w.set(13, 34, M::Wall); w.set(14, 34, M::Water);
        run(w, 520);
        CHECK(count(w, M::AshFern) == (bed == M::Ash ? 11 : 1));
        if (bed == M::Ash) CHECK(w.get(13, 28) == M::AshFern && w.get(17, 28) == M::AshFern);
    }
}
void workshop_circuits() {
    using M = Material;
    for (int variant = 0; variant < 5; ++variant) {
        auto w = world();
        fill(w, 12, 24, 14, 10, M::Wall);
        w.set(17, 28, M::FloatSwitch); w.set(18, 28, M::SparkFuse);
        w.set(19, 28, M::TripBolt); w.set(19, 29, M::SignalLamp);
        if (variant == 1) w.set(18, 28, M::Glass);
        if (variant == 2) w.set(20, 28, M::InhibitorCell);
        if (variant == 3) w.set(16, 28, M::Water);
        if (variant == 4) w.set(16, 28, M::Brine);
        if (variant == 1 || variant == 2) w.set(16, 28, M::Water);
        run(w, 12);
        CHECK((w.stored_state_b(17, 28) == 255U) == (variant != 0));
        CHECK((w.stored_state_b(19, 28) == 255U) == (variant >= 3));
        run(w, 48);
        CHECK(w.get(19, 28) == (variant >= 3 ? M::AlloyFilings : M::TripBolt));
        if (variant >= 3) CHECK(w.stored_state_a(19, 28) == 253U && w.stored_state_b(18, 28) == 48U);
        w.set(16, 28, M::Wall); w.set(19, 28, M::TripBolt);
        run(w, 40);
        CHECK(w.stored_state_b(17, 28) == 0U);
        w.set(16, 28, M::Water);
        run(w, 60);
        if (variant >= 3) CHECK(w.get(19, 28) == M::TripBolt);
    }
    auto w = world();
    fill(w, 10, 24, 14, 10, M::Wall);
    w.set(17, 28, M::SmokeEye); w.set(18, 28, M::Synaptech); w.set(19, 28, M::MemoryMesh);
    w.set(17, 29, M::Smoke);
    run(w, 40);
    CHECK(w.stored_state_b(19, 28) == 0U);
    w.set(17, 27, M::Smoke);
    run(w, 40);
    CHECK(w.stored_state_b(17, 28) == 48U && w.stored_state_b(19, 28) != 0U);
    w.set(17, 27, M::Wall);
    run(w, 10);
    CHECK(w.stored_state_b(17, 28) == 0U);
}
void workshop_id_width() {
    using M = Material;
    using namespace material_mechanical;
    static_assert(sizeof(Material) == 2 && sizeof(detail::PrecisionStorage) == 8);
    static_assert(valid_material(328) && !valid_material(329) && !valid_material(65535));
    // Boiler Scale and Straw Bale occupy different pages from Empty and Water.
    // Every wide stock must enter a real World without wrapping into old rules.
    auto w = world();
    for (int i = 254; i < 302; ++i) {
        const auto m = static_cast<M>(i);
        w.set(i - 244, 27, m);
        CHECK(w.get(i - 244, 27) == m && w.quantity_ledger().material_cells[i] == 1U);
        CHECK(MaterialRules::is_hard_surface(m) == (i < 278 || i > 285));
        CHECK(!MaterialRules::has_pair_reactions(m));
        CHECK(!MaterialRules::pair_reaction(M::Fire, m, 0).has_value());
        CHECK(project_visual_state(m, 198U, 0U) == 198U);
    }
    CHECK(w.needs_wide_snapshot());
    std::array<std::uint8_t, 48> occupancy{};
    std::array<std::uint8_t, 48 * 4> render{};
    w.copy_material_cells({10, 27, 48, 1}, occupancy, occupancy.size());
    bool refused = false;
    try { w.copy_render_cells({10, 27, 48, 1}, render, render.size()); }
    catch (const std::invalid_argument&) { refused = true; }
    CHECK(refused && render[0] == 0U);
    w.copy_render_cells({10, 27, 48, 1}, render, render.size(), true);
    for (unsigned i = 0; i < 48; ++i) {
        CHECK(occupancy[i] == (i < 2U ? i + 254U : 10U));
        CHECK(render[4*i] + 256U * render[4*i+2] == i + 254U);
    }
    CHECK(w.quantity_ledger().material_cells[static_cast<unsigned>(M::Water)] == 0U);
    CHECK(w.quantity_ledger().material_cells[static_cast<unsigned>(M::Empty)] == 0U);
    for (const auto m : {M::CopperLaminate, M::DropGlass, M::BloomSteel, M::SootBed, M::FloodPatch}) {
        const auto id = static_cast<std::uint16_t>(m);
        CHECK(crumb_origin(m) == id && w.set_cell_state(id - 244, 33, crumb(m), id, crumb_state(m)));
        CHECK(project_visual_state(crumb(m), id, crumb_state(m)) != 0U);
    }
    const auto bytes = w.save_physical_state();
    const auto restored = World::restore_physical_state(WorldConfig{}, bytes);
    CHECK(w.physical_state_hash() == restored->physical_state_hash());
    for (int i = 254; i < 302; ++i) CHECK(restored->get(i - 244, 27) == static_cast<M>(i));
    CHECK(restored->stored_state_a(56, 33) == 300U);
    // Copying a high stock must not materialize the unrelated low byte.
    auto c = world();
    fill(c, 18, 26, 7, 7, M::Wall);
    c.set(21, 29, M::Cloner);
    c.set(20, 29, M::OilFloat);
    c.set(22, 29, M::Empty);
    run(c, 20);
    CHECK(c.get(22, 29) == M::OilFloat);
}
// The same kiln, interrupted shelf and local repairs can be painted with
// stock IDs alone. Walls hold the fluid still so cause and effect are clear.
void repair_assemblies() {
    using M = Material;
    for (const auto fuel : {M::Wood, M::Oil}) {
        for (const auto link : {M::KilnShelf, M::Water, M::RedBrick}) {
            auto w = world();
            fill(w, 7, 12, 30, 7, M::Wall);
            w.set(10, 15, M::Lava);
            fill(w, 11, 15, 11, 1, M::KilnShelf);
            w.set(16, 15, link);
            w.set(22, 15, fuel);
            run(w, 80);
            CHECK(w.stored_state_a(11, 15) == 255U);
            CHECK((w.stored_state_a(21, 15) >= 95U) == (link == M::KilnShelf));
            CHECK((w.stored_state_b(22, 15) != 0U) == (link == M::KilnShelf));
            w.set(10, 15, M::Wall); w.set(22, 15, M::Wall);
            run(w, 240);
            CHECK(w.stored_state_a(11, 15) == 0U && w.stored_state_a(21, 15) == 0U);
        }
    }
    for (const auto quenched : {false, true}) {
        auto w = world();
        fill(w, 6, 12, 14, 7, M::Wall);
        w.set(9, 15, M::Fireclay); w.set(10, 15, M::Lava); w.set(11, 15, M::CharBoard);
        run(w, 36);
        CHECK(w.stored_state_a(9, 15) >= 96U && w.get(11, 15) == M::FireChar);
        if (quenched) w.set(8, 15, M::Water);
        run(w, 40);
        CHECK(w.get(9, 15) == (quenched ? M::ChalkBlock : M::HeatShieldTile));
    }
    for (const auto liquid : {M::Brine, M::Water}) {
        auto w = world();
        fill(w, 8, 10, 16, 8, M::Wall);
        w.set(10, 13, M::DrenchPad); w.set(9, 13, liquid);
        run(w, 36);
        CHECK(w.stored_state_a(10, 13) == (liquid == M::Water ? 255U : 0U));
        w.set(9, 13, M::Wall);
        CHECK(w.set_cell_state(11, 13, M::PitchPine, 0U, 204U));
        run(w, 4);
        CHECK((w.get(11, 13) == M::CharredTimber) == (liquid == M::Water));
        CHECK(w.stored_state_a(10, 13) == (liquid == M::Water ? 191U : 0U));
        fill(w, 10, 14, 7, 1, M::DrainCord);
        run(w, 48);
        CHECK(w.stored_state_a(10, 14) == 0U);
        w.set(16, 15, M::Empty);
        run(w, 80);
        CHECK(w.stored_state_a(10, 14) == 111U);
        CHECK(!w.stored_state_a(10, 13) && !w.stored_state_a(11, 13));
    }
    for (int missing = 0; missing <= 2; ++missing) {
        auto w = world();
        fill(w, 8, 10, 16, 8, M::Wall);
        w.set(11, 13, M::SlipGrout);
        w.set(11, 14, M::Empty);
        w.set(10, 14, M::RedBrick);
        if (missing != 1) w.set(12, 14, M::Concrete);
        if (missing != 2) w.set(11, 12, M::Water);
        run(w, 8);
        CHECK(w.get(11, 14) == (missing ? M::Empty : M::Concrete));
        CHECK((w.get(11, 13) == M::SlipGrout) == (missing != 0));
        CHECK(w.quantity_ledger().water_visible == (missing == 2 ? 0U : 255U));
        w.set(17, 13, M::AshCement);
        if (missing != 1) w.set(17, 12, M::Ash);
        if (missing != 2) w.set(17, 14, M::Concrete);
        w.set(16, 13, M::Water);
        run(w, 80);
        CHECK(w.get(17, 12) != M::LimeMortar);
        w.set(16, 13, M::Wall);
        run(w, 80);
        CHECK((w.get(17, 12) == M::LimeMortar) == (missing == 0));
    }
    for (int missing = 0; missing <= 3; ++missing) {
        auto w = world();
        fill(w, 8, 10, 16, 8, M::Wall);
        if (missing != 1) w.set(10, 13, M::Lava);
        fill(w, 11, 13, 5, 1, M::KilnShelf);
        w.set(16, 13, M::StitchPlate);
        if (missing != 2) w.set(15, 14, M::SteelPlate);
        if (missing != 3) w.set(16, 14, M::AlloyFilings);
        run(w, 96);
        CHECK((w.get(16, 14) == M::SteelPlate) == (missing == 0));
        CHECK(count(w, M::AlloyFilings) == (missing == 1 || missing == 2 ? 1 : 0));
    }
}
void workshop() {
    repair_assemblies();
    workshop_construction(); workshop_burns(); workshop_roots(); workshop_circuits(); workshop_id_width();
}

// Physics event collection keeps the full cellular kernel enabled. Use that
// as a control when an edit wakes a cold wall, including across a chunk seam.
void envelope_reactivation() {
    using M = Material;
    WorldConfig cfg;
    cfg.chunk_size = 64;
    cfg.physics_diagnostics.enabled = true;
    World counted(cfg), game(cfg);
    game.count_physics(false);
    for (World* w : {&counted, &game}) {
        w->configure_transient_obstacles({0, 0, 128, 64});
        fill(*w, 4, 8, 70, 8, M::Wall);
        int x = 8;
        for (const auto m : {M::BlastLaminate, M::RetainedGlass, M::MeshConcrete, M::AblativeTile,
                             M::CladdingPanel, M::LaggedPipe, M::JacketCable}) {
            w->set(x, 12, m);
            x += 8;
        }
        w->set(63, 12, M::MeshConcrete);
        run(*w, 6);
        CHECK(w->tick().active_blocks_after == 0);
        w->set(7, 11, M::Lava);
        w->set(16, 11, M::Brine);
        CHECK(w->set_cell_state(24, 12, M::MeshConcrete, 192, 0));
        w->set(24, 11, M::Water);
        CHECK(w->set_cell_state(31, 11, M::Hearthstone, 240, 0));
        CHECK(w->set_cell_state(41, 11, M::Wood, 0, 12));
        w->set(48, 11, M::Lava);
        CHECK(w->set_transient_obstacle(48, 11, 1));
        w->set(64, 11, M::Lava);
    }
    for (int tick = 0; tick < 12; ++tick) {
        if (tick == 4) {
            counted.clear_transient_obstacles();
            game.clear_transient_obstacles();
        }
        const auto a = counted.tick(), b = game.tick();
        CHECK(a.visited_cells == b.visited_cells && a.active_blocks_after == b.active_blocks_after);
        CHECK(counted.state_hash() == game.state_hash());
    }
    CHECK(game.stored_state_a(8, 12) > 0 && game.stored_state_a(63, 12) > 0);
    CHECK(game.get(24, 12) != M::MeshConcrete);
}

void envelope_stock() {
    envelope_reactivation();
    using M = Material;
    for (const auto liquid : {M::Water,M::Brine}) for (const bool lined : {false,true}) {
        auto w = world(); fill(w,6,6,10,10,M::Wall);
        w.set(10,9,M::BrineSeal);
        w.set(10,10,liquid);
        w.set(10,11,lined ? M::BrineSeal : M::Concrete);
        run(w,6);
        CHECK(w.get(10,10)==(liquid==M::Brine && lined ? M::RockSaltBlock : liquid));
        CHECK(w.quantity_ledger().water_visible==(liquid==M::Water ? 255U : 0U));
    }
    auto w = world(); fill(w,2,6,60,48,M::Wall);
    for (int x : {8,16,24,32,40}) w.set(x,11,M::Lava);
    w.set(8,12,M::BlastLaminate); CHECK(w.set_finish(8,12,90));
    w.set(16,12,M::AblativeTile); CHECK(w.set_finish(16,12,95));
    w.set(24,12,M::JacketCable); CHECK(w.set_finish(24,12,99));
    w.set(32,12,M::MeshConcrete);
    w.set(40,12,M::AblativeTile);
    run(w,48);
    CHECK(w.get(8,12)==M::RetainedGlass && w.stored_finish(8,12)==0);
    CHECK(w.get(16,12)==M::AblativeTile && w.stored_finish(16,12)==95 && w.stored_state_a(16,12)>0U);
    CHECK(w.get(24,12)==M::CableCore && w.stored_finish(24,12)==0);
    w.set(40,11,M::Wall); // stop firing the second lining
    const auto wear = w.stored_state_a(40,12);
    run(w,112);
    CHECK(w.get(40,12)==M::AblativeTile && wear && w.stored_state_a(40,12)==wear);
    // Lava displaces the new grain into the pocket above it.
    CHECK(w.get(16,12)==M::Lava && w.get(16,11)==M::Stone);
    CHECK(w.stored_state_a(16,11)==312U && w.stored_state_b(16,11)==2U);
    CHECK(w.get(32,12)==M::BareMesh);
    w.set(32,11,M::Brine);
    run(w,168);
    CHECK(w.get(32,12)==M::Rust && w.stored_state_a(32,12)==316U);
    // A battery operates a lamp only on a continuous, stripped line.
    fill(w,8,26,10,1,M::CableCore);
    w.set(14,26,M::JacketCable); w.set(18,26,M::SignalLamp);
    CHECK(w.set_cell_state(7,26,M::Metal,0,240));
    run(w,24);
    CHECK(w.stored_state_a(13,26)>0 && !w.stored_state_a(18,26));
    w.set(14,26,M::CableCore);
    run(w,24);
    CHECK(w.stored_state_a(18,26)>0);
    w.set(14,25,M::Water); run(w,4);
    CHECK(w.get(14,26)==M::AlloyFilings && w.stored_state_a(14,26)==317U);
    CHECK(w.quantity_ledger().water_visible==255U);
    run(w,240);
    CHECK(!w.stored_state_a(17,26) && !w.stored_state_a(18,26));
    CHECK(project_visual_state(M::AlloyFilings,317,0)==static_cast<unsigned>(M::Copper));
    CHECK(project_visual_state(M::Rust,316,0)==static_cast<unsigned>(M::RustedSteel));
    CHECK(project_visual_state(M::Stone,312,2)==static_cast<unsigned>(M::TerracottaTile));
}
