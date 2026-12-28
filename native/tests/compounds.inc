// Each of the 48 additions has its own stable material ID. A fresh placement
// needs neither a finish nor hidden state to choose the reaction.
namespace compounds {
using M = Material;
constexpr int X = 31, Y = 31;
constexpr unsigned Kinds = 48;
constexpr M stock(unsigned kind) { return static_cast<M>(254U + kind); }
static_assert(stock(0) == M::HydraulicLime && stock(Kinds - 1) == M::FloodPatch);

void verify(unsigned kind, bool ok, const char* expected, int line) {
    if (!ok) std::printf("material %u: ", 254U + kind);
    check(ok, expected, line);
}
#define STOCK_OK(expression) verify(kind, (expression), #expression, __LINE__)

World pocket(unsigned kind) {
    auto w = world();
    fill(w, X - 5, Y - 5, 11, 11, M::Wall);
    const auto id = stock(kind);
    STOCK_OK(material_finish::valid_value(static_cast<unsigned>(id)));
    STOCK_OK(w.set_cell_state(X, Y, id, 0, 0));
    STOCK_OK(w.stored_material(X, Y) == id && w.stored_state_b(X, Y) == 0U);
    STOCK_OK(w.stored_finish(X, Y) == 0U);
    return w;
}

void storage() {
    for (unsigned kind = 0; kind < Kinds; ++kind) {
        auto w = pocket(kind);
        run(w, 32);
        STOCK_OK(w.get(X,Y) == stock(kind) && w.stored_state_a(X,Y) == 0U && w.stored_state_b(X,Y) == 0U);
        STOCK_OK(!expansion::signals(stock(kind), 0U, 0U));
        STOCK_OK(w.quantity_ledger().material_cells[static_cast<unsigned>(stock(kind))] == 1U);
        w.set(X,Y,M::ReinforcedConcrete);
        STOCK_OK(w.stored_state_b(X,Y) == 0U && w.stored_finish(X,Y) == 0U);
        STOCK_OK(w.quantity_ledger().material_cells[static_cast<unsigned>(stock(kind))] == 0U);
    }
}

// Existing stored heat is a stable control. It cannot blow away or boil the
// only water cell before the stock has a chance to sample its neighbours.
void heat(World& w) {
    CHECK(w.set_cell_state(X+1,Y,M::Hearthstone,240,0));
}

void construction() {
    struct Exposure { unsigned kind; M input, product; };
    for (const auto& [kind, input, product] : {
            Exposure{0,M::Water,M::Concrete}, {1,M::Water,M::Sand}, {1,M::Hearthstone,M::Glass},
            {2,M::Steam,M::LimestoneBlock}, {3,M::Fire,M::HeatShieldTile},
            {4,M::Ice,M::Asphalt}, {4,M::Hearthstone,M::Oil}, {5,M::Water,M::SwellBoard},
            {5,M::Hearthstone,M::QuickMatch}, {6,M::Ice,M::PackedSnow}, {6,M::Hearthstone,M::Slush},
            {7,M::Ice,M::WaxBlock}, {7,M::Hearthstone,M::FlammableVapour},
            {8,M::Brine,M::SandstoneBlock}, {8,M::Hearthstone,M::Aerogel}, {9,M::Water,M::Paste},
            {10,M::Oil,M::TarBlock}, {10,M::Hearthstone,M::Smoke}, {11,M::Brine,M::Cobblestone},
            {11,M::Water,M::Cement}, {12,M::Hearthstone,M::Obsidian}, {13,M::Brine,M::VerdigrisCopper},
            {13,M::Hearthstone,M::Copper}, {14,M::Water,M::BareIron}}) {
        auto w = pocket(kind);
        if (input == M::Hearthstone) heat(w);
        else w.set(X+1,Y,input);
        for (int i = 0; i < 96 && w.get(X,Y)==stock(kind); ++i) w.tick();
        STOCK_OK(w.get(X,Y) == product);
        if (kind == 3) STOCK_OK(w.get(X+1,Y) == M::Smoke);
    }
    for (const unsigned kind : {9U,14U}) {
        for (const bool supplied : {false,true}) {
            auto w = pocket(kind);
            if (supplied) w.set(X-1,Y,kind == 9 ? M::Copper : M::Coal);
            heat(w);
            run(w, 3);
            STOCK_OK(w.get(X,Y) == (supplied ? (kind == 9 ? M::TerracottaTile : M::SteelPlate) : stock(kind)));
        }
    }
    for (const bool warm : {false,true}) {
        constexpr unsigned kind = 15;
        auto w = pocket(kind);
        if (warm) {
            heat(w);
            run(w, 96);
            STOCK_OK(w.stored_state_a(X,Y) >= 128U && w.stored_state_b(X,Y) == 0U);
        }
        w.set(X+1,Y,M::Ice);
        run(w, 3);
        STOCK_OK(w.get(X,Y) == (warm ? M::Cullet : stock(kind)));
        if (warm) STOCK_OK(w.stored_state_a(X,Y)==static_cast<unsigned>(M::ShockGrout));
    }
}

void separators() {
    struct Feed { unsigned kind; M input, product; int direction; };
    for (const auto& [kind, input, product, dy] : {
            Feed{16,M::Smoke,M::Smoke,1}, {18,M::Salt,M::Salt,-1}, {19,M::Cullet,M::Cullet,-1},
            {20,M::AlloyFilings,M::AlloyFilings,-1}, {21,M::Oil,M::Oil,1}, {22,M::Fire,M::Smoke,1}}) {
        for (const bool open : {false,true}) {
            auto w = pocket(kind);
            if (open) w.set(X,Y-dy,M::Empty);
            const bool debris = kind == 19 || kind == 20;
            const auto parent = static_cast<std::uint16_t>(kind == 19 ? M::Glass : M::FloodPatch);
            if (debris) STOCK_OK(w.set_cell_state(X,Y+dy,input,parent,0));
            else w.set(X,Y+dy,input);
            run(w, 8);
            STOCK_OK(w.get(X,Y-dy) == (open ? product : M::Wall));
            STOCK_OK(w.get(X,Y+dy) == (open ? M::Empty : input));
            if (debris) STOCK_OK(w.stored_state_a(X,open ? Y-dy : Y+dy) == parent);
        }
    }
    auto trap = pocket(17);
    trap.set(X,Y+1,M::Steam);
    run(trap, 4);
    CHECK(trap.get(X,Y+1) == M::Water && count(trap,M::Water)==1);
    auto bed = pocket(23);
    for (int n = 1; n <= 4; ++n) {
        bed.set(X,Y+1,M::Smoke);
        bed.tick();
        CHECK(bed.get(X,Y+1)==M::Empty);
        if (n < 4) CHECK(bed.get(X,Y)==stock(23) && bed.stored_state_a(X,Y)==n*64);
    }
    CHECK(bed.get(X,Y)==M::Coal);
    run(bed, 3);
    CHECK(bed.get(X,Y)==M::Empty && bed.get(X,Y+1)==M::Coal && count(bed,M::Coal)==1);
}

void roots() {
    for (const unsigned kind : {24U,25U,26U,31U}) {
        const bool down = kind == 25, across = kind == 31;
        const int dx = across ? 1 : 0, dy = across ? 0 : down ? 1 : -1;
        for (const bool anchored : {false,true}) {
            auto w = pocket(kind);
            w.set(X+dx,Y+dy,M::Empty);
            if (kind == 26) {
                if (anchored) w.set(X-1,Y,M::RedBrick);
                w.set(X-1,Y-1,M::RedBrick);
            } else if (across) {
                if (anchored) w.set(X,Y+1,M::FireChar);
                w.set(X+1,Y+1,M::FireChar);
            } else if (anchored) w.set(X,Y-dy,down ? M::RockSaltBlock : M::RichLoam);
            // With a descending tip use a higher pocket that cannot drain into it.
            if (down) w.set(X+1,Y-1,M::Brine);
            else if (across) w.set(X-1,Y,M::Water);
            else w.set(X+1,Y,M::Water);
            run(w,240);
            STOCK_OK(w.get(X+dx,Y+dy) == (anchored ? stock(kind) : M::Empty));
            if (anchored) {
                STOCK_OK((w.stored_state_a(X+dx,Y+dy)&15U) == 1U && w.stored_state_b(X+dx,Y+dy) == 0U);
                w.set(X,Y,M::Wall);
                run(w,64);
                STOCK_OK(w.stored_state_a(X+dx,Y+dy) == 1U);
            }
        }
    }
    struct Crop { unsigned kind; M bed, feed, product, residue; };
    for (const auto& [kind, bed, feed, product, residue] : {
            Crop{27,M::Ash,M::Water,M::EmberBloom,M::SpentLoam},
            {28,M::Rust,M::Brine,M::RustLichen,M::SpentLoam},
            {30,M::SpentLoam,M::Brine,M::RockSaltBlock,M::RichLoam}}) {
        auto w = pocket(kind);
        w.set(X,Y+1,bed);
        run(w,12);
        STOCK_OK(w.get(X,Y)==stock(kind) && w.get(X,Y+1)==bed);
        w.set(X+1,Y-1,feed);
        run(w,2);
        STOCK_OK(w.get(X,Y)==product && w.get(X,Y+1)==residue);
    }
    auto pod = pocket(29);
    pod.set(X-1,Y,M::OakTimber);
    pod.set(X+1,Y,M::Empty);
    run(pod,32);
    CHECK(pod.get(X+1,Y)==M::Empty);
    pod.set(X-1,Y-1,M::Water);
    run(pod,12);
    CHECK(pod.get(X+1,Y)==M::Silk && pod.stored_state_a(X,Y)==128U);
    pod.set(X+1,Y,M::Empty);
    run(pod,60);
    CHECK(pod.get(X+1,Y)==M::Empty);
}

void sensors() {
    struct Trigger { unsigned kind; M input; int dy; };
    for (const auto& [kind, input, dy] : {
            Trigger{32,M::Oil,-1}, {33,M::Brine,-1}, {34,M::Ice,-1}, {35,M::Steam,1},
            {36,M::Cullet,-1}, {37,M::AlloyFilings,-1}, {39,M::Smoke,1}}) {
        auto w = pocket(kind);
        w.set(X,Y+dy,input);
        if (kind == 39) {
            run(w,4);
            STOCK_OK(w.stored_state_a(X,Y)==0);
            heat(w);
        }
        run(w,6);
        STOCK_OK(w.stored_state_a(X,Y)==255 && w.stored_state_b(X,Y)==0);
        STOCK_OK(expansion::signals(w.get(X,Y),w.stored_state_a(X,Y),w.stored_state_b(X,Y)));
        w.set(X,Y+dy,M::Wall);
        run(w,6);
        STOCK_OK(w.stored_state_a(X,Y)==0);
    }
    auto moss = pocket(38);
    moss.set(X-1,Y,M::DockMoss);
    moss.set(X-1,Y+1,M::RedBrick);
    run(moss,96);
    CHECK(moss.stored_state_a(X,Y)==0);
    moss.set(X-2,Y,M::Water);
    run(moss,160);
    CHECK(moss.stored_state_b(X-1,Y)>=128 && moss.stored_state_a(X,Y)==255);
    moss.set(X-1,Y+1,M::Concrete);
    run(moss,256);
    CHECK(moss.stored_state_a(X,Y)==0 && moss.stored_state_b(X-1,Y)==0);
}

void gates() {
    for (unsigned kind = 40; kind <= 45; ++kind) {
        for (unsigned inputs = 0; inputs < 4; ++inputs) {
            auto w = pocket(kind);
            const bool left = (inputs & 1U) != 0U, top = (inputs & 2U) != 0U;
            if (left) STOCK_OK(w.set_cell_state(X-1,Y,M::MemoryMesh,200,128));
            if (top) STOCK_OK(w.set_cell_state(X,Y-1,M::MemoryMesh,200,128));
            const bool expected = kind == 42 ? left && top : kind == 43 ? left != top :
                kind == 41 || kind == 44 ? left && !top : left;
            bool live = false, low_after_high = false, repeated = false;
            for (int t = 0; t < (kind == 45 ? 160 : 8); ++t) {
                w.tick();
                if (w.stored_state_a(X,Y)>=240U) { live = true; repeated |= low_after_high; }
                else if (live) low_after_high = true;
            }
            STOCK_OK(live == expected);
            if (kind==45) STOCK_OK(repeated == left);
            if (kind==44 && inputs==1) {
                w.set(X-1,Y,M::Wall);
                run(w,4);
                STOCK_OK(w.stored_state_a(X,Y)==255);
                STOCK_OK(w.set_cell_state(X,Y-1,M::MemoryMesh,200,128));
                run(w,4);
                STOCK_OK(w.stored_state_a(X,Y)==0);
            }
        }
    }
    for (const bool fed : {false,true}) {
        auto glass = pocket(46);
        if (fed) glass.set(X-1,Y,M::Spark);
        run(glass,6);
        CHECK(glass.get(X,Y) == (fed ? M::Cullet : stock(46)));
        if (fed) CHECK(glass.stored_state_a(X,Y)==static_cast<unsigned>(M::DropGlass));
        for (const bool wet : {false,true}) {
            auto patch = pocket(47);
            if (wet) patch.set(X,Y+1,M::Water);
            if (fed) patch.set(X-1,Y,M::Spark);
            run(patch,6);
            CHECK(patch.get(X,Y)==(fed && wet ? M::GlazedLining : stock(47)));
        }
    }
}
#undef STOCK_OK
} // namespace compounds

void test_compounds() {
    compounds::storage();
    compounds::construction();
    compounds::separators();
    compounds::roots();
    compounds::sensors();
    compounds::gates();
}
