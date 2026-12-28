// Fixed building stock, sorting apertures, living and signal materials.
// All identities are native material IDs. a is a local clock, growth depth
// or charge. Each access stays within the immediate Moore neighbourhood.
using M = Material;
const auto kind = material;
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
if (kind >= M::ReedKnot && near(M::InhibitorCell)) return kind >= M::OilFloat && self(0);
switch (kind) {
case M::HydraulicLime: return wet() && convert(M::Concrete);
case M::SandCast: return wet() ? convert(M::Sand) : hot() && convert(M::Glass);
case M::BoilerScale: return near(M::Acid) ? convert(M::ChalkBlock) : near(M::Steam) && convert(M::LimestoneBlock);
case M::CeramicFibre:
    if (const auto fire = touching(M::Fire)) {
        if (!fresh(fire->first, fire->second, M::Smoke)) return false;
        return convert(M::HeatShieldTile);
    }
    return false;
case M::BitumenRoll: return cold() ? convert(M::Asphalt) : hot() && convert(M::Oil);
case M::StrawBale: return wet() ? convert(M::SwellBoard) : hot() && put(x,y,M::QuickMatch,0,6);
case M::FrostBlock: return near(M::Ice) ? convert(M::PackedSnow) : hot() && convert(M::Slush);
case M::CastWax: return cold() ? convert(M::WaxBlock) : hot() && convert(M::FlammableVapour);
case M::FoamConcrete: return salt() ? convert(M::SandstoneBlock) : hot() && convert(M::Aerogel);
case M::TemperingClay: return wet() ? convert(M::Paste) : near(M::Copper) && hot() && convert(M::TerracottaTile);
case M::Oilcloth: return near(M::Oil) ? convert(M::TarBlock) : hot() && convert(M::Smoke);
case M::SeaCement: return salt() ? convert(M::Cobblestone) : wet() && convert(M::Cement);
case M::SlagGlass: return near(M::Lava) ? convert(M::MoltenGlass) : hot() && convert(M::Obsidian);
case M::CopperLaminate:
case M::ShockGrout: {
    const bool copper = kind == M::CopperLaminate;
    if (copper && salt()) return convert(M::VerdigrisCopper);
    if (!copper && a >= 128U && near(M::Ice)) return put(x,y,M::Cullet,static_cast<unsigned>(material));
    const bool warm = hot();
    if (!warm && a == 0U) return false;
    if (!thermal_change_due) return wait();
    if (!warm) return self(a > 8U ? a - 8U : 0U);
    if (copper && a >= 192U) return convert(M::Copper);
    return self(std::min(255U, a + 32U));
}
case M::BloomSteel: return wet() ? convert(M::BareIron) : near(M::Coal) && hot() && convert(M::SteelPlate);

// Sorting apertures never synthesize material on an empty or blocked port.
case M::SmokeBaffle: return rising(M::Smoke, true, M::Smoke);
case M::SteamTrap: {
    if (below != M::Steam) return false;
    const auto water = carried_water(x,y+1);
    return put(x, y+1, water != 0U ? M::Water : M::Empty, water);
}
case M::SaltScreen: return rising(M::Salt, false, M::Salt);
case M::CulletChute: return rising(M::Cullet, false, M::Cullet);
case M::FilingsGrate: return rising(M::AlloyFilings, false, M::AlloyFilings);
case M::OilWick: return rising(M::Oil, true, M::Oil);
case M::EmberScreen: return rising(M::Fire, true, M::Smoke);
case M::SootBed:
    if (below != M::Smoke || !put(x,y+1,M::Empty)) return false;
    return a >= 192U ? convert(M::Coal) : self(a+64U);

// The registers also bound propagation. Low four bits are distance
// from the planted root, high bits distinguish a living tip from dry stock.
case M::ReedKnot:
case M::SaltFan:
case M::BrickIvy:
case M::AshMat: {
    const bool down = kind == M::SaltFan, across = kind == M::AshMat;
    const auto depth = a & 15U;
    const int dx = across ? 1 : 0, dy = across ? 0 : down ? 1 : -1;
    const auto base = cursor.visible(x-dx, y-dy);
    const auto bed = down ? M::RockSaltBlock : M::RichLoam;
    const bool anchored = depth == 0U ? (across || kind == M::BrickIvy || base == bed) :
        (base == material && (state_a(x-dx,y-dy)&15U)+1U == depth &&
         state_a(x-dx,y-dy) >= 128U);
    const bool side = kind == M::BrickIvy ? left == M::RedBrick : !across || below == M::FireChar;
    if (!anchored || !side || !(down ? salt() : wet())) return self(depth);
    if (!slow_lifecycle_due) return wait();
    if (a < 128U) return self(128U + depth);
    if (depth >= (across ? 12U : down ? 5U : 8U) || cursor.visible(x+dx,y+dy) != M::Empty) return false;
    if (across && cursor.visible(x+1,y+1) != M::FireChar) return false;
    if (kind == M::BrickIvy && cursor.visible(x-1,y-1) != M::RedBrick) return false;
    return put(x+dx,y+dy,material,depth+1U,b);
}
case M::CinderCup:
case M::RustRoot:
case M::SaltBladder: {
    const bool cup = kind == M::CinderCup, root = kind == M::RustRoot;
    if (below != (cup ? M::Ash : root ? M::Rust : M::SpentLoam) || !(cup ? wet() : salt())) return false;
    if (!fresh(x,y+1,cup || root ? M::SpentLoam : M::RichLoam)) return false;
    return convert(cup ? M::EmberBloom : root ? M::RustLichen : M::RockSaltBlock);
}
case M::SilkPod:
    if (a || left != M::OakTimber || cursor.visible(x+1,y) != M::Empty || !wet()) return false;
    if (!fresh(x+1,y,M::Silk)) return false;
    return self(128U);

// Signal range 240..255. Gates read named input ports. They cannot
// self-latch from their right-hand outputs. Legacy receivers share signals().
case M::OilFloat: return self(near(M::Oil) ? 255U : 0U);
case M::BrineProbe: return self(salt() ? 255U : 0U);
case M::FrostStat: return self(cold() ? 255U : 0U);
case M::SteamBell: return self(below == M::Steam ? 255U : 0U);
case M::GlassCounter: return self(above == M::Cullet ? 255U : 0U);
case M::OrePickup: return self(above == M::AlloyFilings ? 255U : 0U);
case M::RootTap: return self(left == M::DockMoss && state_b(x-1,y) >= 128U ? 255U : 0U);
case M::FlueStat: return self(near(M::Smoke) && hot() ? 255U : 0U);
case M::DropGlass: return signalled() && put(x,y,M::Cullet,static_cast<unsigned>(material));
case M::FloodPatch: return wet() && signalled() && convert(M::GlazedLining);
case M::DiodePlate:
case M::ForkRelay:
case M::CoincidenceGate:
case M::OddGate:
case M::SealRelay:
case M::TickRelay: {
    const bool input = signal_at(left, x-1, y), top = signal_at(above, x, y-1);
    if (kind == M::TickRelay) {
        if (!input) return self(0U);
        if (!lifecycle_due) return wait();
        return self(a == 0U ? 255U : a >= 240U ? (a == 252U ? 24U : a-1U) : a-1U);
    }
    const bool output = kind == M::DiodePlate ? input : kind == M::ForkRelay ? input && !top :
        kind == M::CoincidenceGate ? input && top : kind == M::OddGate ? input != top :
        (input || a >= 240U) && !top;
    return self(output ? 255U : 0U);
}
default: return false; // The outer dispatcher selects only these 48 stocks.
}
