// Included in Expansion's Compound case. b is physical stock identity, never
// a finish. a is a local clock, growth depth or charge. Reads and writes stay
// within one Moore neighbourhood, including across a one-cell filter.
enum class Stock : std::uint8_t {
    HydraulicLime = 0,
    SandCast = 1,
    BoilerScale = 2,
    CeramicFibre = 3,
    BitumenRoll = 4,
    StrawBale = 5,
    FrostBlock = 6,
    CastWax = 7,
    FoamConcrete = 8,
    TemperingClay = 9,
    Oilcloth = 10,
    SeaCement = 11,
    SlagGlass = 12,
    CopperLaminate = 13,
    BloomSteel = 14,
    ShockGrout = 15,
    SmokeBaffle = 16,
    SteamTrap = 17,
    SaltScreen = 18,
    CulletChute = 19,
    FilingsGrate = 20,
    OilWick = 21,
    EmberScreen = 22,
    SootBed = 23,
    ReedKnot = 24,
    SaltFan = 25,
    BrickIvy = 26,
    CinderCup = 27,
    RustRoot = 28,
    SilkPod = 29,
    SaltBladder = 30,
    AshMat = 31,
    OilFloat = 32,
    BrineProbe = 33,
    FrostStat = 34,
    SteamBell = 35,
    GlassCounter = 36,
    OrePickup = 37,
    RootTap = 38,
    FlueStat = 39,
    DiodePlate = 40,
    ForkRelay = 41,
    CoincidenceGate = 42,
    OddGate = 43,
    SealRelay = 44,
    TickRelay = 45,
    DropGlass = 46,
    FloodPatch = 47,
};
using M = Material;
const auto kind = static_cast<Stock>(b);
const auto above = cursor.visible(x, y-1);
const auto below = cursor.visible(x, y+1);
const auto left = cursor.visible(x-1, y);
const auto self = [&](unsigned next) {
    return a != next && put(x, y, material, next, b);
};
const auto convert = [&](M m) { return fresh(x, y, m); };
const auto near = [&](M m) { return touching(m).has_value(); };
const auto hot = [&]() { return workshop_heat(); };
const auto rising = [&](M inlet, bool up, M outlet) {
    const auto iy = up ? y+1 : y-1;
    const auto oy = up ? y-1 : y+1;
    if ((up ? below : above) != inlet || (up ? above : below) != M::Empty) return false;
    if (!lifecycle_due) return wait();
    const auto life = state_a(x, iy);
    const auto tag = state_b(x, iy);
    if (!put(x, iy, M::Empty)) return false;
    if (inlet == outlet ? put(x, oy, outlet, life, tag) : fresh(x, oy, outlet)) return true;
    // Restore a refused transfer with its original provenance.
    return put(x, iy, inlet, life, tag);
};
const auto wet = [&]() { return near(M::Water); };
const auto salt = [&]() { return near(M::Brine); };
const auto cold = [&]() { return near(M::Ice) || near(M::PackedSnow); };
if (b >= 24U && near(M::InhibitorCell)) return b >= 32U && self(0);
switch (kind) {
case Stock::HydraulicLime: return wet() && convert(M::Concrete);
case Stock::SandCast: return wet() ? convert(M::Sand) : hot() && convert(M::Glass);
case Stock::BoilerScale: return near(M::Acid) ? convert(M::ChalkBlock) : near(M::Steam) && convert(M::LimestoneBlock);
case Stock::CeramicFibre:
    if (const auto fire = touching(M::Fire)) {
        if (!fresh(fire->first, fire->second, M::Smoke)) return false;
        return convert(M::HeatShieldTile);
    }
    return false;
case Stock::BitumenRoll: return cold() ? convert(M::Asphalt) : hot() && convert(M::Oil);
case Stock::StrawBale: return wet() ? convert(M::SwellBoard) : hot() && put(x,y,M::QuickMatch,0,6);
case Stock::FrostBlock: return near(M::Ice) ? convert(M::PackedSnow) : hot() && convert(M::Slush);
case Stock::CastWax: return cold() ? convert(M::WaxBlock) : hot() && convert(M::FlammableVapour);
case Stock::FoamConcrete: return salt() ? convert(M::SandstoneBlock) : hot() && convert(M::Aerogel);
case Stock::TemperingClay: return wet() ? convert(M::Paste) : near(M::Copper) && hot() && convert(M::TerracottaTile);
case Stock::Oilcloth: return near(M::Oil) ? convert(M::TarBlock) : hot() && convert(M::Smoke);
case Stock::SeaCement: return salt() ? convert(M::Cobblestone) : wet() && convert(M::Cement);
case Stock::SlagGlass: return near(M::Lava) ? convert(M::MoltenGlass) : hot() && convert(M::Obsidian);
case Stock::CopperLaminate:
case Stock::ShockGrout: {
    const bool copper = kind == Stock::CopperLaminate;
    if (copper && salt()) return convert(M::VerdigrisCopper);
    if (!copper && a >= 128U && near(M::Ice)) return put(x,y,M::Cullet,static_cast<unsigned>(material));
    const bool warm = hot();
    if (!warm && a == 0U) return false;
    if (!thermal_change_due) return wait();
    if (!warm) return self(a > 8U ? a - 8U : 0U);
    if (copper && a >= 192U) return convert(M::Copper);
    return self(std::min(255U, a + 32U));
}
case Stock::BloomSteel: return wet() ? convert(M::BareIron) : near(M::Coal) && hot() && convert(M::SteelPlate);

// Sorting apertures never synthesize material on an empty or blocked port.
case Stock::SmokeBaffle: return rising(M::Smoke, true, M::Smoke);
case Stock::SteamTrap: return below == M::Steam && fresh(x,y+1,M::Water);
case Stock::SaltScreen: return rising(M::Salt, false, M::Salt);
case Stock::CulletChute: return rising(M::Cullet, false, M::Cullet);
case Stock::FilingsGrate: return rising(M::AlloyFilings, false, M::AlloyFilings);
case Stock::OilWick: return rising(M::Oil, true, M::Oil);
case Stock::EmberScreen: return rising(M::Fire, true, M::Smoke);
case Stock::SootBed:
    if (below != M::Smoke || !put(x,y+1,M::Empty)) return false;
    return a >= 192U ? convert(M::Coal) : self(a+64U);

// The two registers also bound propagation. Low four bits are distance
// from the planted root, high bits distinguish a living tip from dry stock.
case Stock::ReedKnot:
case Stock::SaltFan:
case Stock::BrickIvy:
case Stock::AshMat: {
    const bool down = kind == Stock::SaltFan, across = kind == Stock::AshMat;
    const auto depth = a & 15U;
    const int dx = across ? 1 : 0, dy = across ? 0 : down ? 1 : -1;
    const auto base = cursor.visible(x-dx, y-dy);
    const auto bed = down ? M::RockSaltBlock : M::RichLoam;
    const bool anchored = depth == 0U ? (across || kind == Stock::BrickIvy || base == bed) :
        (base == material && state_b(x-dx,y-dy) == b && (state_a(x-dx,y-dy)&15U)+1U == depth &&
         state_a(x-dx,y-dy) >= 128U);
    const bool side = kind == Stock::BrickIvy ? left == M::RedBrick : !across || below == M::FireChar;
    if (!anchored || !side || !(down ? salt() : wet())) return self(depth);
    if (!slow_lifecycle_due) return wait();
    if (a < 128U) return self(128U + depth);
    if (depth >= (across ? 12U : down ? 5U : 8U) || cursor.visible(x+dx,y+dy) != M::Empty) return false;
    if (across && cursor.visible(x+1,y+1) != M::FireChar) return false;
    if (kind == Stock::BrickIvy && cursor.visible(x-1,y-1) != M::RedBrick) return false;
    return put(x+dx,y+dy,material,depth+1U,b);
}
case Stock::CinderCup:
case Stock::RustRoot:
case Stock::SaltBladder: {
    const bool cup = kind == Stock::CinderCup, root = kind == Stock::RustRoot;
    if (below != (cup ? M::Ash : root ? M::Rust : M::SpentLoam) || !(cup ? wet() : salt())) return false;
    if (!fresh(x,y+1,cup || root ? M::SpentLoam : M::RichLoam)) return false;
    return convert(cup ? M::EmberBloom : root ? M::RustLichen : M::RockSaltBlock);
}
case Stock::SilkPod:
    if (a || left != M::OakTimber || cursor.visible(x+1,y) != M::Empty || !wet()) return false;
    if (!fresh(x+1,y,M::Silk)) return false;
    return self(128U);

// Signal range 240..255. Gates read named input ports. They cannot
// self-latch from their right-hand outputs. Legacy receivers share signals().
case Stock::OilFloat: return self(near(M::Oil) ? 255U : 0U);
case Stock::BrineProbe: return self(salt() ? 255U : 0U);
case Stock::FrostStat: return self(cold() ? 255U : 0U);
case Stock::SteamBell: return self(below == M::Steam ? 255U : 0U);
case Stock::GlassCounter: return self(above == M::Cullet ? 255U : 0U);
case Stock::OrePickup: return self(above == M::AlloyFilings ? 255U : 0U);
case Stock::RootTap: return self(left == M::DockMoss && state_b(x-1,y) >= 128U ? 255U : 0U);
case Stock::FlueStat: return self(near(M::Smoke) && hot() ? 255U : 0U);
case Stock::DropGlass: return signalled() && put(x,y,M::Cullet,static_cast<unsigned>(material));
case Stock::FloodPatch: return wet() && signalled() && convert(M::GlazedLining);
case Stock::DiodePlate:
case Stock::ForkRelay:
case Stock::CoincidenceGate:
case Stock::OddGate:
case Stock::SealRelay:
case Stock::TickRelay: {
    const bool input = signal_at(left, x-1, y), top = signal_at(above, x, y-1);
    if (kind == Stock::TickRelay) {
        if (!input) return self(0U);
        if (!lifecycle_due) return wait();
        return self(a == 0U ? 255U : a >= 240U ? (a == 252U ? 24U : a-1U) : a-1U);
    }
    const bool output = kind == Stock::DiodePlate ? input : kind == Stock::ForkRelay ? input && !top :
        kind == Stock::CoincidenceGate ? input && top : kind == Stock::OddGate ? input != top :
        (input || a >= 240U) && !top;
    return self(output ? 255U : 0U);
}
}
return false;
