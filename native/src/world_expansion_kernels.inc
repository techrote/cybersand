// MATERIAL-EXPANSION-23. Included inside World::update_rule_kernel's switch.
// One bounded native family: every read and write stays in the source Moore
// neighbourhood, all budgets live in the two existing state fields, and nothing here
// allocates. A cell with nothing to do returns without keeping itself awake; a real
// neighbour write wakes it. These are game mechanics, not models of real substances.
case RuleKernel::Expansion: {
    const auto wait = [&]() { keep_cell_active(x, y, effects); return false; };
    const auto put = [&](std::int64_t wx, std::int64_t wy, Material product, unsigned a = 0U, unsigned b = 0U) {
        return write_kernel_cell(wx, wy, product, static_cast<std::uint16_t>(a), static_cast<std::uint8_t>(b), effects);
    };
    const auto fresh = [&](std::int64_t wx, std::int64_t wy, Material product) {
        const auto& d = MaterialRules::descriptor(product);
        return put(wx, wy, product, product == Material::Water
            ? config_.water_experiment_policy.maximum() : d.initial_state_a, d.initial_state_b);
    };
    const auto touching = [&](Material wanted) {
        return find_neighbour([wanted](Material m, auto, auto) { return m == wanted; });
    };
    const auto wet_neighbour = [&]() {
        return find_neighbour([](Material m, auto, auto) { return m == Material::Water || m == Material::Brine; });
    };
    // Open heat, or a Hearthstone holding enough of it.
    const auto heat_neighbour = [&]() {
        return find_neighbour([&](Material m, auto nx, auto ny) {
            return is_hot(m) || (m == Material::Hearthstone && state_a(nx, ny) >= expansion::kHearthActs);
        });
    };
    const auto workshop_heat = [&]() {
        return heat_neighbour().has_value() || find_neighbour([&](Material m, auto nx, auto ny) {
            return is_combustible(m) && state_b(nx, ny) != 0U;
        }).has_value();
    };
    const auto signal_at = [&](Material m, std::int64_t nx, std::int64_t ny) {
        return expansion::signals(m, state_a(nx, ny), state_b(nx, ny));
    };
    const auto signalled = [&]() {
        return find_neighbour([&](Material m, auto nx, auto ny) { return signal_at(m, nx, ny); }).has_value();
    };
    const bool held = expansion::obeys_inhibitor(material) && touching(Material::InhibitorCell).has_value();
    const auto a = state_a(x, y);
    const auto b = state_b(x, y);

    switch (material) {
    // The skin a quench leaves on Lava. A is cold coming in from the wet side, B is heat
    // coming out from the melt; each reaches a few cells and no further. Cold that still
    // reaches the melt sets the next layer, so a splash leaves a skin and a steady pour a
    // crust. Heat that still reaches the Water boils it, more slowly the thicker it gets.
    // With the cold gone the inside goes back to melt. The outer face stays until fresh
    // Lava lies on both sides of it, a tool breaks it, or nothing holds it any longer.
    case Material::LavaCrust: {
        unsigned cold = 0U, heat = 0U, melt = 0U, open = 0U, held_by = 0U;
        bool wet = false;
        std::optional<std::pair<std::int64_t, std::int64_t>> water, lava;
        const auto first = deterministic_random(x, y, 230U);
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [nx, ny] = neighbour(first + step);
            const auto m = cursor.visible(nx, ny);
            if (m == Material::Empty) ++open;
            else if (m == Material::Lava) { heat = 255U; ++melt; lava = {nx, ny}; }
            else if (m == material) {
                const unsigned far_cold = state_a(nx, ny), far_heat = state_b(nx, ny);
                cold = std::max(cold, far_cold > 40U ? far_cold - 40U : 0U);
                heat = std::max(heat, far_heat > 24U ? far_heat - 24U : 0U);
                ++held_by;
            } else if (material_lifecycle::holds_water(m)) { wet = true; if (m == Material::Water) water = {nx, ny}; }
            else if (m == Material::MoltenGlass || m == Material::Fire) heat = std::max(heat, 200U);
            else if (MaterialRules::is_hard_surface(m)) ++held_by;
        }
        // The wet face is cold at once. Through the crust the cold creeps, so only Water that
        // keeps coming gets deep.
        const unsigned chill = wet ? 255U : cold >= a ? a + std::min<unsigned>(cold - a, 6U) : a - std::min<unsigned>(a - cold, 24U);
        const unsigned glow = heat >= b ? b + std::min<unsigned>(heat - b, 48U)
                                        : b - std::min<unsigned>(b - heat, chill != 0U ? 10U : 3U);
        const bool sets = lava && chill >= 40U, boils = water && glow >= 96U,
            melts = chill == 0U && glow >= 240U && melt >= (open == 0U ? 3U : 5U),
            drops = held_by == 0U && melt == 0U && cursor.visible(x, y + 1) == Material::Empty;
        if (chill == a && glow == b && !sets && !boils && !melts && !drops) return false;
        if (!thermal_change_due) return wait();
        if (drops) return put(x, y, Material::Stone, static_cast<unsigned>(material), material_mechanical::kStoneRubble);
        if (melts && deterministic_random(x, y, 232U) < 24U) return fresh(x, y, Material::Lava);
        bool changed = put(x, y, material, chill, glow);
        if (sets && deterministic_random(x, y, 231U) < chill / 7U)
            changed = put(lava->first, lava->second, material, 16U, 255U) || changed;
        if (boils && deterministic_random(x, y, 233U) < (glow - 64U) / 6U)
            changed = fresh(water->first, water->second, Material::Steam) || changed;
        keep_cell_active(x, y, effects);
        return changed;
    }
    // Ladle lining soaks up heat and gives it back slowly. It outlasts any melt; what breaks
    // it is Water on the hot face. A is the heat it holds.
    case Material::LadleLining: {
        unsigned heat = 0U;
        std::optional<std::pair<std::int64_t, std::int64_t>> water;
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [nx, ny] = neighbour(step);
            const auto m = cursor.visible(nx, ny);
            if (is_hot(m)) heat = 255U;
            else if (m == material && state_a(nx, ny) > 28U) heat = std::max(heat, state_a(nx, ny) - 28U);
            else if (m == Material::Water) water = {nx, ny};
        }
        const unsigned next = heat >= a ? a + std::min<unsigned>(heat - a, 10U) : a - std::min<unsigned>(a - heat, 2U);
        if (next == a && !(water && a >= 96U)) return false;
        if (!thermal_change_due) return wait();
        if (water && a >= 176U) return put(x, y, Material::Dust, 0U);
        const bool boiled = water && a >= 96U && fresh(water->first, water->second, Material::Steam);
        return put(x, y, material, boiled ? (next > 40U ? next - 40U : 0U) : next) || boiled;
    }
    // A cold fin takes all the Water back out of the Steam that touches it. A is dew.
    case Material::CondenserFin: {
        const auto steam = touching(Material::Steam);
        if (!steam && a == 0U) return false;
        if (steam && !workshop_heat()) {
            if (!contact_chemistry_due) return wait();
            const auto water = carried_water(steam->first, steam->second);
            const bool changed = put(steam->first, steam->second, water != 0U ? Material::Water : Material::Empty, water);
            return put(x, y, material, std::min(255U, a + 64U)) || changed;
        }
        if (!slow_lifecycle_due) return wait();
        return put(x, y, material, a > 6U ? a - 6U : 0U);
    }
    // Slats that turn while they are powered. The signal runs along the row, a little less a
    // cell. A is how far they are open; the light pass reads the same number.
    case Material::PoweredLouvre: {
        unsigned drive = signalled() ? 255U : 0U;
        for (const auto offset : kMooreNeighbours)
            if (cursor.visible(x + offset.x, y + offset.y) == material && state_a(x + offset.x, y + offset.y) > a + 2U)
                drive = std::max(drive, state_a(x + offset.x, y + offset.y) - 2U);
        const unsigned next = drive > a ? a + std::min<unsigned>(drive - a, 24U) : drive != 0U ? a : a - std::min<unsigned>(a, 8U);
        if (next == a) return false;
        if (!lifecycle_due) return wait();
        return put(x, y, material, next);
    }
    // Clear when cold. Heat turns it dark, and the dark spreads a few cells into the pane.
    case Material::ShadeGlass: {
        unsigned heat = workshop_heat() ? 255U : 0U;
        for (const auto offset : kMooreNeighbours) {
            const auto nx = x + offset.x, ny = y + offset.y;
            const auto m = cursor.visible(nx, ny);
            if ((m == Material::LadleLining && state_a(nx, ny) >= 96U) || (m == Material::LavaCrust && state_b(nx, ny) >= 96U)) heat = 255U;
            else if (m == material && state_a(nx, ny) > 12U) heat = std::max(heat, state_a(nx, ny) - 12U);
        }
        const unsigned next = heat >= a ? a + std::min<unsigned>(heat - a, 20U) : a - std::min<unsigned>(a - heat, 4U);
        if (next == a) return false;
        if (!thermal_change_due) return wait();
        return put(x, y, material, next);
    }
    // Watches its own face. Fire, melt or Acid on it, or a blast, trips it for good; tripped it
    // glows and signals. What it sees is worked out by whoever wires it.
    case Material::SentryPlate:
        if (!find_neighbour([](Material m, auto, auto) {
                return is_hot(m) || m == Material::Acid || m == Material::SentryTripped; })) return false;
        if (!contact_chemistry_due) return wait();
        return fresh(x, y, Material::SentryTripped);
    case Material::CladdingCore: {
        const bool hot = !wet_neighbour() && workshop_heat();
        if (!hot) return false;
        if (!thermal_change_due) return wait();
        if (a < 200U) return put(x, y, material, a + 40U);
        return put(x, y, Material::Fire, 56U);
    }
    // Enamel keeps Acid out and Fire off. Cold Water on a hot face crazes it to bare plate.
    case Material::EnamelSteel: {
        const bool wet = wet_neighbour().has_value(), hot = !wet && workshop_heat();
        if (!hot && a == 0U) return false;
        if (wet && a >= 128U) return fresh(x, y, Material::SteelPlate);
        if (!thermal_change_due) return wait();
        return put(x, y, material, hot ? std::min(254U, a + 12U) : a > 6U ? a - 6U : 0U);
    }
    // Building envelopes. A is local wear or charge. Fixed blasts strip
    // skins in the same World transaction as the other selected materials.
    case Material::BlastLaminate:
    case Material::RetainedGlass:
    case Material::MeshConcrete:
    case Material::AblativeTile:
    case Material::CladdingPanel:
    case Material::LaggedPipe:
    case Material::JacketCable: {
        const bool shield = material == Material::AblativeTile;
        const bool masonry = material == Material::MeshConcrete;
        const bool jacket = material == Material::JacketCable || material == Material::CladdingPanel || material == Material::LaggedPipe;
        const bool wet = wet_neighbour().has_value();
        // Thermal shock can spall hot cover or break the glass film.
        // Cold water never damages an intact window or an ordinary slab.
        const bool shock = wet && a >= 128U && !shield && !jacket;
        if (!shock) {
            const bool hot = !wet && workshop_heat();
            if (!hot && !a) return false;
            if (!thermal_change_due) return wait();
            if (!hot) {
                if (shield || jacket) return false; // the lost surface cannot regrow
                return put(x, y, material, a > 12U ? a - 12U : 0U);
            }
            const unsigned next = a + (shield ? 8U : masonry ? 12U : jacket ? 32U : 24U);
            if (next < 255U) return put(x, y, material, next);
        }
        const auto retained = material_mechanical::retained_after_blast(material,x,y);
        if (retained != Material::Empty) return fresh(x,y,retained);
        const auto powder = material_mechanical::crumb(material);
        return put(x,y,powder,material_mechanical::crumb_origin(material),material_mechanical::crumb_state(material));
    }
    case Material::BareMesh: {
        if (!touching(Material::Brine)) return false;
        if (!thermal_change_due) return wait();
        if (a < 248U) return put(x,y,material,a+8U);
        return put(x,y,Material::Rust,static_cast<unsigned>(material));
    }
    case Material::BrineSeal: {
        const bool salty = touching(Material::Brine).has_value();
        if (salty) return a != 255U && put(x,y,material,255U);
        if (a == 0U) return false;
        if (!thermal_change_due) return wait();
        return put(x,y,material,a > 12U ? a-12U : 0U);
    }
    case Material::CableCore: {
        // Only real power excites a core. Neighbouring cores relay it at a
        // loss, so a severed loop discharges even when every end is joined.
        unsigned charge = 0U;
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [nx, ny] = neighbour(step);
            const auto m = cursor.visible(nx, ny);
            if (m == Material::Spark || (m == Material::Metal && state_b(nx,ny))) {
                charge = 255U;
                break;
            }
            if (m == material && state_a(nx,ny) > 8U)
                charge = std::max(charge, state_a(nx,ny)-8U);
        }
        if ((a || charge) && wet_neighbour())
            return put(x,y,Material::AlloyFilings,static_cast<unsigned>(material));
        return charge != a && put(x,y,material,charge);
    }
    // ---- ordinary: fuses, fire stops, heat, phase, permeability
    // Porous stock needs a sustained firing. Quenching before the face
    // seals leaves chalk rather than a refractory lining.
    case Material::Fireclay:
    case Material::CharBoard: {
        const bool clay = material == Material::Fireclay;
        if (wet_neighbour()) {
            if (clay && a >= 96U) return fresh(x, y, Material::ChalkBlock);
            return a != 0U && put(x, y, material);
        }
        const bool hot = workshop_heat() || find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::KilnShelf && state_a(nx, ny) >= 96U;
        }).has_value();
        if (!hot && !a) return false;
        if (!thermal_change_due) return wait();
        if (!hot) return put(x, y, material, a > 8U ? a-8U : 0U);
        const unsigned next = a + (clay ? 16U : 32U);
        if (next < 255U) return put(x, y, material, next);
        return fresh(x, y, clay ? Material::HeatShieldTile : Material::FireChar);
    }
    case Material::KilnShelf: {
        // The hot axis is horizontal. A wet interruption has priority over
        // conduction. Each joint costs 16, limiting ignition to ten joints.
        if (wet_neighbour()) return a != 0U && put(x, y, material);
        unsigned target = workshop_heat() ? 255U : 0U;
        for (const auto hx : {x-1, x+1}) {
            if (cursor.visible(hx, y) != material) continue;
            const auto heat = state_a(hx, y);
            if (heat > 16U) target = std::max(target, heat-16U);
        }
        if (a == 0U && target == 0U) return false;
        if (!thermal_change_due) return wait();
        const auto next = target > a ? std::min(target, a+48U) : std::max(target, a > 8U ? a-8U : 0U);
        bool changed = next != a && put(x, y, material, next);
        if (next >= 95U) {
            if (const auto fuel = find_neighbour([&](Material m, auto nx, auto ny) {
                    return is_combustible(m) && !state_b(nx, ny);
                })) {
                changed = offer_fire(fuel->first, fuel->second, 64U, true) || changed;
                if (!changed) return wait();
            }
        }
        return changed;
    }
    case Material::DrenchPad: {
        // A charged pad can spend four doses on smouldering timber, oil or
        // open flame after the pump is removed. It never creates Water mass.
        if (a) {
            const auto source = find_neighbour([&](Material m, auto nx, auto ny) {
                return m == Material::Fire || (is_combustible(m) && state_b(nx, ny));
            });
            if (source) {
                const auto [nx, ny] = *source;
                const auto m = cursor.visible(nx, ny);
                const auto product = material_lifecycle::chars(m, state_b(nx, ny)) ? Material::CharredTimber : m;
                const bool smothered = m == Material::Fire ? fresh(nx, ny, Material::Smoke)
                    : put(nx, ny, product, material_definition(m).kernel == RuleKernel::Combustible
                        ? material_lifecycle::with_damp(state_a(nx, ny), material_lifecycle::kDouse)
                        : state_a(nx, ny));
                if (!smothered) return wait();
                (void)put(x, y, material, a > 64U ? a-64U : 0U);
                return true;
            }
        }
        if (a == 255U || !touching(Material::Water)) return false;
        if (!thermal_change_due) return wait();
        return put(x, y, material, std::min(255U, a+32U));
    }
    case Material::DrainCord: {
        // A vented wick dries a row of boards or drains a pad. Closing its
        // outlet lets the signal decay, even in a loop of neighbouring cords.
        unsigned vent = cursor.visible(x, y+1) == Material::Empty ? 255U : 0U;
        for (const auto nx : {x-1, x+1}) {
            if (cursor.visible(nx, y) != material) continue;
            const auto other = state_a(nx, y);
            if (other > 24U) vent = std::max(vent, other-24U);
        }
        const auto load = vent ? find_neighbour([&](Material m, auto nx, auto ny) {
            return (m == Material::DrenchPad && state_a(nx, ny) != 0U) ||
                (material_definition(m).kernel == RuleKernel::Combustible &&
                 state_b(nx, ny) == 0U && material_lifecycle::damp_of(state_a(nx, ny)) != 0U);
        }) : std::nullopt;
        if (vent == a && !load) return false;
        if (!thermal_change_due) return wait();
        bool changed = vent != a && put(x, y, material, vent);
        if (load && !wet_neighbour()) {
            const auto [nx, ny] = *load;
            const auto m = cursor.visible(nx, ny);
            const auto amount = m == Material::DrenchPad ? 32U : 4U;
            const auto stored = state_a(nx, ny);
            changed = put(nx, ny, m, stored > amount ? stored-amount : 0U) || changed;
        }
        return changed;
    }
    case Material::SlipGrout:
    case Material::AshCement: {
        const auto masonry = [](Material m) {
            return m == Material::RedBrick || m == Material::IndustrialBrick ||
                   m == Material::Firebrick || m == Material::Concrete ||
                   m == Material::ReinforcedConcrete || m == Material::KilnBrick ||
                   m == Material::HeatShieldTile || m == Material::Fireclay;
        };
        if (material == Material::SlipGrout) {
            if (!touching(Material::Water) || cursor.visible(x, y+1) != Material::Empty ||
                !masonry(cursor.visible(x-1, y+1)) || !masonry(cursor.visible(x+1, y+1))) return false;
            // Move one unit, never fill a flooded or occupied gap.
            if (!fresh(x, y+1, Material::Concrete)) return false;
            (void)put(x, y, Material::Empty);
            return true;
        }
        const bool bed = masonry(cursor.visible(x-1, y)) || masonry(cursor.visible(x+1, y)) ||
                         masonry(cursor.visible(x, y+1));
        if (!bed || cursor.visible(x, y-1) != Material::Ash) return a != 0U && put(x, y, material);
        if (touching(Material::Water)) return a != 255U && put(x, y, material, 255U);
        if (!a) return false;
        if (!thermal_change_due) return wait();
        if (a > 16U) return put(x, y, material, a-16U);
        if (!fresh(x, y-1, Material::LimeMortar)) return false;
        (void)put(x, y, material);
        return true;
    }
    case Material::StitchPlate: {
        // Re-use existing metal crumbs, one grain per repaired support.
        const auto steel = [](Material m) {
            return m == Material::SteelPlate || m == Material::PaintedSteel ||
                   m == Material::BareIron || m == Material::SteelPipe || m == Material::BloomSteel;
        };
        const bool seam = cursor.visible(x, y+1) == Material::AlloyFilings &&
            (steel(cursor.visible(x-1, y+1)) || steel(cursor.visible(x+1, y+1)));
        const bool heat = seam && !wet_neighbour() && find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::KilnShelf && state_a(nx, ny) >= 95U;
        }).has_value();
        if (!heat) return a != 0U && put(x, y, material);
        if (!thermal_change_due) return wait();
        if (a < 224U) return put(x, y, material, a+32U);
        if (!fresh(x, y+1, Material::SteelPlate)) return false;
        (void)put(x, y, material);
        return true;
    }
    case Material::HydraulicLime:
    case Material::SandCast:
    case Material::BoilerScale:
    case Material::CeramicFibre:
    case Material::BitumenRoll:
    case Material::StrawBale:
    case Material::FrostBlock:
    case Material::CastWax:
    case Material::FoamConcrete:
    case Material::TemperingClay:
    case Material::Oilcloth:
    case Material::SeaCement:
    case Material::SlagGlass:
    case Material::CopperLaminate:
    case Material::BloomSteel:
    case Material::ShockGrout:
    case Material::SmokeBaffle:
    case Material::SteamTrap:
    case Material::SaltScreen:
    case Material::CulletChute:
    case Material::FilingsGrate:
    case Material::OilWick:
    case Material::EmberScreen:
    case Material::SootBed:
    case Material::ReedKnot:
    case Material::SaltFan:
    case Material::BrickIvy:
    case Material::CinderCup:
    case Material::RustRoot:
    case Material::SilkPod:
    case Material::SaltBladder:
    case Material::AshMat:
    case Material::OilFloat:
    case Material::BrineProbe:
    case Material::FrostStat:
    case Material::SteamBell:
    case Material::GlassCounter:
    case Material::OrePickup:
    case Material::RootTap:
    case Material::FlueStat:
    case Material::DiodePlate:
    case Material::ForkRelay:
    case Material::CoincidenceGate:
    case Material::OddGate:
    case Material::SealRelay:
    case Material::TickRelay:
    case Material::DropGlass:
    case Material::FloodPatch: {
#include "world_compound_kernels.inc"
    }
    case Material::LimeMortar: {
        // A wet joint sets only when the puddle has gone. A second pour
        // interrupts curing. A heated joint dries faster.
        if (touching(Material::Water)) return a == 255U ? false : put(x, y, material, 255U);
        if (a == 0U) return false;
        if (!thermal_change_due) return wait();
        const unsigned dry = workshop_heat() ? 24U : 4U;
        return a > dry ? put(x, y, material, a - dry) : fresh(x, y, Material::Concrete);
    }
    case Material::KilnBrick:
    case Material::TemperedPane:
    case Material::FireDoor: {
        // Unlike fired brick the unfired stock can be worked back to clay.
        // A hot pane is stable until cold liquid touches its face.
        const bool pane = material == Material::TemperedPane;
        if (wet_neighbour()) {
            if (material == Material::KilnBrick) return fresh(x, y, Material::RawClay);
            if (pane && a >= 96U) return put(x, y, Material::Cullet, static_cast<unsigned>(material));
            return a != 0U ? put(x, y, material) : false;
        }
        if (!workshop_heat()) {
            if (a == 0U) return false;
            if (!thermal_change_due) return wait();
            return put(x, y, material, a > 4U ? a - 4U : 0U);
        }
        if (pane && a == 255U) return false;
        if (!lifecycle_due) return wait();
        const unsigned hot = a + (material == Material::KilnBrick ? 16U : 32U);
        if (pane || hot < 255U) return put(x, y, material, std::min(255U, hot));
        return fresh(x, y, material == Material::KilnBrick ? Material::CeramicTile : Material::Firebrick);
    }
    case Material::QuenchTile: {
        // Four local captures. One Water contact can top up the tile slowly
        // between fires, but never cancels a simultaneous debit.
        if (a != 0U) {
            if (const auto flame = touching(Material::Fire)) {
                if (!fresh(flame->first, flame->second, Material::Smoke)) return wait();
                (void)put(x, y, material, a > 64U ? a - 64U : 0U);
                return true;
            }
        }
        if (a == 255U || !touching(Material::Water)) return false;
        if (!slow_lifecycle_due) return wait();
        return put(x, y, material, std::min(255U, a + 16U));
    }
    case Material::SaltPlaster: {
        // A brine crust wins over fresh wash. Intermittent spray must keep
        // coming back before a half-washed surface dries again.
        if (touching(Material::Brine)) return fresh(x, y, Material::RockSaltBlock);
        const bool wash = touching(Material::Water).has_value();
        if (!wash && a == 0U) return false;
        if (!thermal_change_due) return wait();
        if (wash) return a >= 224U ? fresh(x, y, Material::Dust) : put(x, y, material, a + 32U);
        return put(x, y, material, a > 8U ? a - 8U : 0U);
    }
    case Material::SlowMatch: {
        // A clock you can draw: 15 burn steps (30 ticks) to the next cell, in any
        // direction, with no loose flame until the cord meets something that burns.
        if (b == 0U) {
            const auto lit = find_neighbour([&](Material m, auto nx, auto ny) {
                return is_hot(m) || (m == Material::SlowMatch && state_b(nx, ny) != 0U && state_b(nx, ny) <= 15U);
            });
            if (!lit || wet_neighbour()) return false;
            if (!lifecycle_due) return wait();
            return put(x, y, material, 0U, 30U);
        }
        if (!lifecycle_due) return wait();
        if (wet_neighbour()) return put(x, y, material);
        if (b > 1U) return put(x, y, material, 0U, b - 1U);
        const auto load = find_neighbour([&](Material m, auto, auto) {
            return m != Material::SlowMatch && (kFeedsFlame[static_cast<std::uint16_t>(m)] || expansion::flashes(m));
        });
        return load ? put(x, y, Material::Fire, 64U) : put(x, y, Material::Empty);
    }
    case Material::QuickMatch: {
        if (b == 0U) {
            const auto lit = find_neighbour([&](Material m, auto nx, auto ny) {
                return is_hot(m) || (m == Material::QuickMatch && state_b(nx, ny) != 0U);
            });
            if (!lit || wet_neighbour()) return false;
            return put(x, y, material, 0U, 6U);
        }
        if (b > 1U) return put(x, y, material, 0U, b - 1U);
        return put(x, y, Material::Fire, 40U);
    }
    case Material::SwellBoard: {
        const auto flame = find_neighbour([](Material m, auto, auto) {
            // Touched anywhere, a board swells as one piece.
            return m == Material::Fire || m == Material::Lava || m == Material::MoltenGlass || m == Material::FireChar;
        });
        if (!flame) return false;
        if (!lifecycle_due) return wait();
        return put(x, y, Material::FireChar, 7U);
    }
    case Material::FireChar: {
        if (a == 0U) {
            // Spent char softens in Water, so a stopped opening can be washed clear.
            if (!wet_neighbour()) return false;
            if (!contact_chemistry_due || deterministic_random(x, y, 901U) >= 12U) return wait();
            // Most of it goes; a full crust of Ash would seal what is behind.
            return put(x, y, deterministic_random(x, y, 913U) < 48U ? Material::Ash : Material::Empty);
        }
        if (!lifecycle_due) return wait();
        const auto start = deterministic_random(x, y, 900U);
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [nx, ny] = neighbour(start + step);
            const auto m = cursor.visible(nx, ny);
            if (m != Material::Empty && m != Material::Fire && m != Material::Smoke) continue;
            // parent + child = a - 1: one board cell makes at most seven more.
            const auto child = static_cast<unsigned>(a - 1U) / 2U;
            if (!put(nx, ny, material, child)) continue;
            (void)put(x, y, material, a - 1U - child);
            return true;
        }
        return false;
    }
    case Material::PeatBlock: {
        if (b == 0U) {
            if (!heat_neighbour() || wet_neighbour()) return false;
            if (!contact_chemistry_due || deterministic_random(x, y, 902U) >= 64U) return wait();
            return put(x, y, material, 0U, 255U);
        }
        if (!slow_lifecycle_due) return wait();
        if (wet_neighbour()) return put(x, y, material);
        if (b == 1U) return put(x, y, Material::Ash);
        bool changed = put(x, y, material, 0U, b - 1U);
        const auto [nx, ny] = neighbour(deterministic_random(x, y, 903U));
        const auto m = cursor.visible(nx, ny);
        if (m == Material::PeatBlock) {
            if ((b & 1U) == 0U && state_b(nx, ny) == 0U) changed = put(nx, ny, m, 0U, 255U) || changed;
        } else if (m == Material::Empty) {
            if ((b & 7U) == 0U) changed = put(nx, ny, Material::Fire, 32U) || changed;
        } else if ((b & 3U) == 0U) changed = offer_fire(nx, ny, 48U) || changed;
        return changed;
    }
    case Material::SmotherSand: {
        const auto burning = find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::Fire || (is_combustible(m) && state_b(nx, ny) != 0U) ||
                   ((m == Material::PeatBlock || m == Material::SlowMatch) && state_b(nx, ny) != 0U);
        });
        if (burning) {
            if (!lifecycle_due) keep_cell_active(x, y, effects);
            else {
                const auto [nx, ny] = *burning;
                const auto m = cursor.visible(nx, ny);
                if (m == Material::Fire) (void)fresh(nx, ny, Material::Smoke);
                else (void)put(nx, ny, m, material_definition(m).kernel == RuleKernel::Combustible
                    ? material_lifecycle::with_damp(state_a(nx, ny), material_lifecycle::kDouse) : state_a(nx, ny));
                // Eight uses a grain; a spent grain is plain Sand.
                return a <= 1U ? put(x, y, Material::Sand) : put(x, y, material, a - 1U);
            }
        }
        return fall_as_powder();
    }
    case Material::Hearthstone: {
        const auto source = find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::Fire || m == Material::Lava || m == Material::MoltenGlass ||
                ((is_combustible(m) || m == Material::PeatBlock) && state_b(nx, ny) != 0U);
        });
        if (a == 0U && !source) return false;
        if (!lifecycle_due) return wait();
        unsigned heat = a;
        bool changed = false;
        if (source && heat < 240U) heat = std::min(240U, heat + 8U);
        const auto start = deterministic_random(x, y, 904U);
        // Heat spreads through the block faster than it does work at one face.
        for (std::size_t step = 1; step <= 3U; ++step) {
            const auto [hx, hy] = neighbour(start + step * 3U);
            if (cursor.visible(hx, hy) != material) continue;
            const auto other = state_a(hx, hy);
            if (heat <= other + 2U) continue;
            const auto give = (heat - other + 1U) / 3U;
            if (put(hx, hy, material, other + give)) { heat -= give; changed = true; }
        }
        const auto [nx, ny] = neighbour(start);
        const auto m = cursor.visible(nx, ny);
        if (m != material && heat >= expansion::kHearthActs) {
            unsigned cost = 0U;
            if (m == Material::Water) cost = fresh(nx, ny, Material::Steam) ? 6U : 0U;
            else if (m == Material::Ice || m == Material::PackedSnow) cost = fresh(nx, ny, Material::Water) ? 6U : 0U;
            else if (m == Material::FuelGas || m == Material::FlammableVapour) cost = put(nx, ny, Material::Fire, 48U) ? 6U : 0U;
            else cost = offer_fire(nx, ny, 64U, true) ? 6U : 0U;
            heat -= cost;
            changed = changed || cost != 0U;
        }
        // Heat is lost only from an open face: a buried store keeps it.
        if (!source && heat != 0U && deterministic_random(x, y, 905U) < 40U && touching(Material::Empty)) --heat;
        if (heat != a) changed = put(x, y, material, heat) || changed;
        else keep_cell_active(x, y, effects);
        return changed;
    }
    case Material::ChillStone: {
        const auto target = find_neighbour([&](Material m, auto nx, auto ny) {
            if (a == 0U) return false;
            return m == Material::Fire || m == Material::Steam ||
                (is_combustible(m) && state_b(nx, ny) != 0U) ||
                (m == Material::MoltenGlass && a >= 4U) || (m == Material::Lava && a >= 8U) ||
                (m == Material::Hearthstone && state_a(nx, ny) != 0U);
        });
        const auto cold = a < 160U ? find_neighbour([](Material m, auto, auto) {
            return m == Material::Ice || m == Material::PackedSnow || m == Material::Slush; }) : std::nullopt;
        if (!target && !cold) return false;
        if (!contact_chemistry_due) return wait();
        unsigned store = a;
        bool changed = false;
        if (target) {
            const auto [nx, ny] = *target;
            const auto m = cursor.visible(nx, ny);
            if (m == Material::Fire) { changed = fresh(nx, ny, Material::Smoke); store -= 1U; }
            else if (m == Material::Steam) {
                const auto water = carried_water(nx, ny);
                changed = put(nx, ny, water != 0U ? Material::Water : Material::Empty, water); store -= 1U; }
            else if (m == Material::MoltenGlass) { changed = fresh(nx, ny, Material::Glass); store -= 4U; }
            else if (m == Material::Lava) { changed = fresh(nx, ny, Material::LavaCrust); store -= 8U; }
            else if (m == Material::Hearthstone) {
                const auto take = std::min<unsigned>({store * 2U, state_a(nx, ny), 16U});
                changed = put(nx, ny, m, state_a(nx, ny) - take); store -= (take + 1U) / 2U;
            } else { changed = put(nx, ny, m, material_definition(m).kernel == RuleKernel::Combustible
                    ? material_lifecycle::with_damp(state_a(nx, ny), material_lifecycle::kDouse) : state_a(nx, ny)); store -= 2U; }
        } else {
            // One cold cell refills 32 units and is left as Water.
            changed = fresh(cold->first, cold->second, Material::Water);
            store = std::min(160U, store + 32U);
        }
        return put(x, y, material, store) || changed;
    }
    case Material::FusiblePlate: {
        const auto heat = find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::Fire || m == Material::Lava || m == Material::MoltenGlass ||
                (m == Material::Hearthstone && state_a(nx, ny) >= expansion::kHearthActs) ||
                (m == Material::FusibleBeads && state_a(nx, ny) >= 84U);
        });
        if (!heat) return false;
        if (!contact_chemistry_due || deterministic_random(x, y, 906U) >= 96U) return wait();
        return put(x, y, Material::FusibleBeads, 90U);
    }
    case Material::FusibleBeads: {
        bool changed = false;
        if (thermal_change_due || temporal_lane_due(32U, 914U)) {
            const auto heat = find_neighbour([&](Material m, auto nx, auto ny) {
                return m == Material::Fire || m == Material::Lava || m == Material::MoltenGlass ||
                    (m == Material::Hearthstone && state_a(nx, ny) >= expansion::kHearthActs);
            });
            // Cooling is written seldom: a grain rewritten every few ticks would not bear a walker.
            const auto temper = heat ? 90U : temporal_lane_due(32U, 914U) ? (a > 8U ? a - 8U : 0U) : static_cast<unsigned>(a);
            // Beads set only where they have come to rest.
            if (temper == 0U && cursor.visible(x, y + 1) != Material::Empty)
                return put(x, y, Material::FusiblePlate);
            if (temper != a) changed = put(x, y, material, temper);
        }
        if (!changed) keep_cell_active(x, y, effects);
        return fall_as_powder() || changed;
    }
    case Material::PowderSieve: {
        // Grain falls through one cell at a time; liquid and gas stay on their side.
        // Only grains carrying no state of their own are taken, so nothing is lost.
        if (b != 0U) {
            if (!lifecycle_due) return wait();
            const auto grain = static_cast<Material>(b);
            const auto below = cursor.visible(x, y + 1);
            if (below == Material::Empty) {
                if (!fresh(x, y + 1, grain)) return false;
            } else if (below == material && state_b(x, y + 1) == 0U) {
                if (!put(x, y + 1, material, 0U, b)) return false;
            } else return false;
            (void)put(x, y, material);
            return true;
        }
        const auto above = cursor.visible(x, y - 1);
        const auto& d = MaterialRules::descriptor(above);
        if (d.state != MaterialState::Powder || !d.movable || state_a(x, y - 1) != d.initial_state_a ||
            state_b(x, y - 1) != d.initial_state_b) return false;
        if (!lifecycle_due) return wait();
        if (!put(x, y - 1, Material::Empty)) return false;
        return put(x, y, material, 0U, static_cast<unsigned>(above));
    }
    case Material::GasVent: {
        // Gas climbs through with its remaining life; flame, grain and liquid do not.
        if (b != 0U) {
            if (!lifecycle_due) return wait();
            const auto above = cursor.visible(x, y - 1);
            if (above == Material::Empty) {
                if (!put(x, y - 1, static_cast<Material>(b), a)) return false;
            } else if (above == material && state_b(x, y - 1) == 0U) {
                if (!put(x, y - 1, material, a, b)) return false;
            } else return false;
            (void)put(x, y, material);
            return true;
        }
        const auto below = cursor.visible(x, y + 1);
        if (below != Material::Smoke && below != Material::Steam && below != Material::FuelGas &&
            below != Material::Foam && below != Material::FlammableVapour) return false;
        if (!lifecycle_due) return wait();
        const auto life = state_a(x, y + 1);
        if (!put(x, y + 1, Material::Empty)) return false;
        return put(x, y, material, life, static_cast<unsigned>(below));
    }
    case Material::SodaAsh: {
        if (const auto acid = touching(Material::Acid)) {
            // No waiting lane: Acid would eat the grain first. Three cells to a grain.
            (void)fresh(acid->first, acid->second, Material::Brine);
            return b >= 2U ? fresh(x, y, Material::Foam) : put(x, y, material, 0U, b + 1U);
        }
        return fall_as_powder();
    }
    case Material::ShatterPanel: {
        if (a != 0U) {
            if (!lifecycle_due) return wait();
            return a == 1U ? put(x, y, Material::Cullet) : put(x, y, material, a - 1U);
        }
        const auto struck = find_neighbour([&](Material m, auto nx, auto ny) {
            return is_hot(m) || (m == material && state_a(nx, ny) != 0U) ||
                (m == Material::Metal && state_b(nx, ny) != 0U);
        });
        if (!struck) return false;
        return put(x, y, material, 4U);
    }
    case Material::Cullet: {
        if (find_neighbour([&](Material m, auto nx, auto ny) {
                return m == Material::Lava || m == Material::MoltenGlass ||
                    (m == Material::Hearthstone && state_a(nx, ny) >= 200U); })) {
            if (!contact_chemistry_due) keep_cell_active(x, y, effects);
            else return fresh(x, y, Material::MoltenGlass);
        }
        return fall_as_powder();
    }
    case Material::SwellClay: {
        // It sinks through Water first and swells where it comes to rest, so it can be poured
        // into a flooded tank. Damp clay wets the clay behind it.
        const auto below = cursor.visible(x, y + 1);
        const bool resting = below != Material::Empty && MaterialRules::descriptor(below).state != MaterialState::Liquid;
        if (resting && find_neighbour([&](Material m, auto nx, auto ny) {
                return m == Material::Water || m == Material::Brine || (m == Material::SwollenClay && state_b(nx, ny) >= 60U); })) {
            if (!lifecycle_due) keep_cell_active(x, y, effects);
            else return put(x, y, Material::SwollenClay, 12U, 255U);
        }
        return fall_as_powder();
    }
    case Material::SwollenClay: {
        // b is damp. Water refills it, clay passes it on, and dry clay crumbles again.
        if (!slow_lifecycle_due) return wet_neighbour() && a == 0U && b == 255U ? false : wait();
        if (a != 0U) {
            const auto start = deterministic_random(x, y, 907U);
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto [nx, ny] = neighbour(start + step);
                if (cursor.visible(nx, ny) != Material::Empty) continue;
                // One grain makes two cells. With no room yet it keeps trying for a while.
                (void)put(nx, ny, material, 0U, b);
                return put(x, y, material, 0U, b);
            }
            return put(x, y, material, a - 1U, b);
        }
        unsigned damp = 0U;
        for (const auto o : kMooreNeighbours) {
            const auto m = cursor.visible(x + o.x, y + o.y);
            if (m == Material::Water || m == Material::Brine) damp = 255U;
            else if (m == material && state_b(x + o.x, y + o.y) > 6U)
                damp = std::max<unsigned>(damp, state_b(x + o.x, y + o.y) - 6U);
        }
        if (find_neighbour([](Material m, auto, auto) { return m == Material::Fire || m == Material::Lava; }))
            damp = 0U;
        const auto next = damp >= b ? damp : b - 1U;
        if (next == 0U) return put(x, y, Material::SwellClay);
        return next == b ? (b == 255U ? false : wait()) : put(x, y, material, 0U, next);
    }

    // ---- biological
    case Material::DockMoss:
    case Material::SaltVine:
    case Material::AshFern: {
        // a == 0 marks a painted root. A shoot records its exact parent:
        // 1..10 right, 17..26 left for moss; 1..12 down for vines;
        // 1..6 up, then 7,8 right or 23,24 left for fern fronds.
        // A cut cannot turn a tip into a new root or extend its budget.
        const auto brick = [](Material m) { return m == Material::RedBrick || m == Material::IndustrialBrick; };
        const auto parent = [&](int dx, int dy, unsigned index) {
            return cursor.visible(x + dx, y + dy) == material && state_a(x + dx, y + dy) == index &&
                   state_b(x + dx, y + dy) >= 128U;
        };
        const auto below = cursor.visible(x, y + 1);
        const bool moss = material == Material::DockMoss;
        const bool vine = material == Material::SaltVine;
        const bool left = a >= 16U;
        const unsigned depth = a % 16U;
        const int dx = left ? -1 : 1;
        bool supplied = false;
        if (a == 0U) {
            if (vine) supplied = brick(cursor.visible(x, y - 1)) && touching(Material::Brine);
            else if (moss) supplied = brick(below) && touching(Material::Water);
            else {
                // Ash floats. The pocket still feeds the plant after the two
                // ingredients exchange places under the root.
                supplied = ((below == Material::Ash || below == Material::FireChar) && touching(Material::Water)) ||
                           (below == Material::Water && touching(Material::Ash));
            }
        } else if (moss) {
            supplied = brick(below) && parent(-dx, 0, depth == 1U ? 0U : a - 1U);
        } else if (vine) {
            supplied = parent(0, -1, a - 1U);
        } else {
            supplied = depth <= 6U ? parent(0, 1, a - 1U) : parent(-dx, 0, depth == 7U ? 6U : a - 1U);
        }
        if (held || !supplied) {
            if (b == 0U) return false;
            if (!slow_lifecycle_due) return wait();
            return put(x, y, material, a, b > 32U ? b - 32U : 0U);
        }
        if (b < 255U) {
            if (!slow_lifecycle_due) return wait();
            return put(x, y, material, a, std::min<unsigned>(255U, b + 64U));
        }
        const auto shoot = [&](int sx, int sy, unsigned child) {
            if (cursor.visible(x + sx, y + sy) != Material::Empty ||
                (moss && !brick(cursor.visible(x + sx, y + 1)))) return false;
            if (!slow_lifecycle_due) return wait();
            return put(x + sx, y + sy, material, child);
        };
        if (vine) return a < 12U && shoot(0, 1, a + 1U);
        if (!moss && a < 6U) return shoot(0, -1, a + 1U);
        if (depth >= (moss ? 10U : 8U)) return false;
        if (a == (moss ? 0U : 6U)) return shoot(1, 0, a + 1U) || shoot(-1, 0, a + 17U);
        return shoot(dx, 0, a + 1U);
    }
    case Material::TrellisBud: {
        // Height is measured from the planted root, never from the current tip.
        // A severed segment can neither grow a second root nor water itself.
        if (heat_neighbour()) return put(x, y, Material::Ash);
        const auto below = cursor.visible(x, y + 1);
        const bool supplied = a == 0U ?
            ((below == Material::RichLoam || below == Material::SpentLoam) &&
                touching(Material::Water).has_value()) :
            (below == material && state_a(x, y + 1) + 1U == a && state_b(x, y + 1) >= 128U);
        if (held || !supplied) {
            if (b == 0U) return false;
            if (!slow_lifecycle_due) return wait();
            return put(x, y, material, a, b > 16U ? b - 16U : 0U);
        }
        if (b < 255U) {
            if (!slow_lifecycle_due) return wait();
            return put(x, y, material, a, std::min<unsigned>(255U, b + 64U));
        }
        if (a >= 12U || cursor.visible(x, y - 1) != Material::Empty) return false;
        if (!slow_lifecycle_due) return wait();
        return put(x, y - 1, material, a + 1U);
    }
    case Material::RichLoam: {
        const auto hungry = find_neighbour([&](Material m, auto nx, auto ny) {
            return ((m >= Material::BranchVine && m <= Material::Mycelium) || m == Material::Plant ||
                    m == Material::ThirstMoss) && state_a(nx, ny) == 0U && (m != Material::Plant || state_b(nx, ny) == 0U);
        });
        if (!hungry) return false;
        if (!contact_chemistry_due) return wait();
        const auto [nx, ny] = *hungry;
        const auto gift = std::min<unsigned>(24U, a);
        if (!put(nx, ny, cursor.visible(nx, ny), gift, state_b(nx, ny))) return false;
        return a <= 24U ? put(x, y, Material::SpentLoam) : put(x, y, material, a - gift);
    }
    case Material::SpentLoam: {
        const auto scrap = find_neighbour([](Material m, auto, auto) {
            return m == Material::NanoWaste || m == Material::Ash; });
        if (!scrap) return false;
        if (!contact_chemistry_due) return wait();
        (void)put(scrap->first, scrap->second, Material::Empty);
        return put(x, y, Material::RichLoam, 72U);
    }
    case Material::ThirstMoss: {
        // b is moisture: 200 at Water, 8 less for each cell of moss it has crossed.
        const auto flame = find_neighbour([](Material m, auto, auto) { return is_hot(m); });
        if (flame && lifecycle_due) {
            if (b < 24U) return put(x, y, Material::Fire, 72U);
            return put(x, y, material, a, b - 24U);
        }
        unsigned moisture = 0U;
        for (const auto o : kMooreNeighbours) {
            const auto m = cursor.visible(x + o.x, y + o.y);
            if (m == Material::Water || m == Material::Brine) moisture = 200U;
            else if (m == material && state_b(x + o.x, y + o.y) > 8U)
                moisture = std::max<unsigned>(moisture, state_b(x + o.x, y + o.y) - 8U);
        }
        if (b == 0U && moisture == 0U && !flame) return false;
        if (!contact_chemistry_due) return wait();
        if (moisture > b) return put(x, y, material, a, moisture);
        if (moisture < b) return put(x, y, material, a, b - 1U);
        if (a != 0U && b >= 40U) {
            const auto start = deterministic_random(x, y, 910U);
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto o = kMooreNeighbours[(start + step) % kMooreNeighbours.size()];
                if (cursor.visible(x + o.x, y + o.y) != Material::Empty) continue;
                bool surface = false;
                for (const auto s : kMooreNeighbours) {
                    const auto m = cursor.visible(x + s.x, y + s.y);
                    surface = surface || (std::abs(s.x - o.x) + std::abs(s.y - o.y) == 1 && m != material &&
                        (MaterialRules::is_hard_surface(m) || MaterialRules::supports_granular_load(m)));
                }
                if (!surface) continue;
                if (!put(x + o.x, y + o.y, material, a - 1U)) return false;
                (void)put(x, y, material, 0U, b);
                return true;
            }
        }
        return false;
    }
    case Material::EmberBloom: {
        // b 0 is a dormant bud, 1 a living stem, 2 an open flower.
        if (b == 0U) {
            // Woken at the first touch: a flame drifts past faster than the contact lane comes round.
            return heat_neighbour() ? put(x, y, material, 20U, 1U) : false;
        }
        if (b == 2U) return false;
        if (a == 0U) {
            const auto ash = touching(Material::Ash);
            if (!ash) return false;
            if (!contact_chemistry_due) return wait();
            (void)put(ash->first, ash->second, Material::Empty);
            return put(x, y, material, 10U, 1U);
        }
        if (!contact_chemistry_due) return wait();
        const auto roll = deterministic_random(x, y, 911U);
        const std::array<RelativeCell, 3> up{{{0, -1}, {static_cast<std::int8_t>(roll & 1U ? 1 : -1), -1},
                                              {static_cast<std::int8_t>(roll & 1U ? -1 : 1), -1}}};
        for (std::size_t i = roll % 3U == 0U ? 1U : 0U, n = 0; n < up.size(); ++n, i = (i + 1U) % up.size()) {
            const auto tx = x + up[i].x, ty = y + up[i].y;
            const auto m = cursor.visible(tx, ty);
            // It grows straight through Ash and is stronger for it.
            if (m != Material::Empty && m != Material::Fire && m != Material::Smoke && m != Material::Ash) continue;
            const auto rest = static_cast<unsigned>(a - 1U) + (m == Material::Ash ? 3U : 0U);
            const auto keep = roll % 5U == 0U ? rest / 2U : 0U;
            const auto child = rest - keep;
            if (!put(tx, ty, material, child, child == 0U ? 2U : 1U)) continue;
            (void)put(x, y, material, keep, 1U);
            return true;
        }
        return false;       // boxed in: wait with its energy
    }
    case Material::RustLichen: {
        if (find_neighbour([](Material m, auto, auto) { return m == Material::Fire || m == Material::Lava || m == Material::Acid; })) {
            if (!contact_chemistry_due) return wait();
            return put(x, y, Material::Ash);
        }
        const auto rust = find_neighbour([](Material m, auto, auto) { return m == Material::Rust || m == Material::RustedSteel; });
        if (!rust) return false;
        if (!slow_lifecycle_due) return wait();
        const auto [nx, ny] = *rust;
        // Rusted plate is cleaned to Bare Iron; loose Rust becomes grains that carry a charge.
        const bool plate = cursor.visible(nx, ny) == Material::RustedSteel;
        const auto left = static_cast<unsigned>(a - 1U);
        if (!plate) {
            // Through loose Rust it eats its way, leaving grains behind.
            if (!put(nx, ny, left == 0U ? Material::NanoWaste : material, left)) return false;
            return fresh(x, y, Material::ConductiveGranules);
        }
        (void)fresh(nx, ny, Material::BareIron);
        if (left == 0U) return put(x, y, Material::NanoWaste);
        if (left >= 4U) for (const auto o : kMooreNeighbours) {
            // Creep along the plate: into open space that touches the cell just cleaned.
            const auto tx = x + o.x, ty = y + o.y;
            if (cursor.visible(tx, ty) != Material::Empty || std::abs(tx - nx) > 1 || std::abs(ty - ny) > 1) continue;
            // The growing edge takes most of what is left, so a patch travels.
            const auto edge = left - 1U;
            if (put(tx, ty, material, edge)) return put(x, y, material, left - edge) || true;
        }
        return put(x, y, material, left);
    }
    case Material::Silkling: {
        if (find_neighbour([](Material m, auto, auto) { return is_hot(m) || m == Material::Acid; }))
            return put(x, y, Material::Fire, 16U);
        if (!contact_chemistry_due) return wait();
        int heading = b == 1U ? 1 : b == 2U ? -1 : 0;
        if (heading == 0) {
            // It sets out from a wall or ledge, away from what it is standing against.
            const bool left = cursor.visible(x - 1, y) != Material::Empty, right = cursor.visible(x + 1, y) != Material::Empty;
            if (left == right) {
                if (left) return false;
                return try_move(material, x, y, x, y + 1, false, effects) || wait();
            }
            heading = left ? 1 : -1;
        }
        const auto tag = heading > 0 ? 1U : 2U;
        if (a == 0U || cursor.visible(x + heading, y) != Material::Empty) return put(x, y, Material::Silk);
        if (!put(x + heading, y, material, a - 1U, tag)) return false;
        (void)put(x, y, Material::Silk);
        return true;
    }
    case Material::Silk: {
        if (!find_neighbour([](Material m, auto, auto) { return is_hot(m) || m == Material::Acid; })) return false;
        if (!lifecycle_due) return wait();
        return put(x, y, Material::Fire, 24U);
    }
    case Material::DesaltReed: {
        if (find_neighbour([](Material m, auto, auto) { return is_hot(m); })) {
            if (!contact_chemistry_due) return wait();
            return put(x, y, Material::Fire, 40U);
        }
        const auto brine = touching(Material::Brine);
        if (!brine) return false;
        if (!contact_chemistry_due) return wait();
        // Each cell cleans 20 cells of Brine, then stands as a stone stem that Water leaves alone.
        if (!fresh(brine->first, brine->second, Material::Water)) return false;
        const auto load = static_cast<unsigned>(a + 1U);
        if (load >= 20U) return put(x, y, Material::LimestoneBlock);
        if (load % 6U == 0U && b < 14U && cursor.visible(x, y - 1) == Material::Empty)
            (void)put(x, y - 1, material, 0U, b + 1U);
        return put(x, y, material, load, b);
    }

    // ---- smart: carriers, logic, senses and actuators. state_a 1..4 is a live pulse.
    case Material::LanternCap:
    case Material::SmokeEye:
    case Material::SparkFuse: {
        const bool fuse = material == Material::SparkFuse;
        const bool cap = material == Material::LanternCap;
        if (held) {
            if (fuse && b != 0U) return a != 0U ? put(x, y, material, 0U, 48U) : false;
            return a != 0U || b != 0U ? put(x, y, material) : false;
        }
        if (a != 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, a - 1U, a > 1U || cap ? 255U : 48U);
        }
        if (fuse && b != 0U) return false;
        bool active = false;
        if (cap) {
            const auto root = cursor.visible(x, y + 1);
            active = (root == Material::DockMoss || root == Material::TrellisBud) && state_b(x, y + 1) >= 128U;
        } else {
            for (int side = -1; side <= 1 && !active; ++side)
                active = fuse ? signal_at(cursor.visible(x - 1, y + side), x - 1, y + side)
                              : cursor.visible(x + side, y - 1) == Material::Smoke;
        }
        if (!active) return b != 0U ? put(x, y, material) : false;
        return b == 0U ? put(x, y, material, expansion::kPulse, 255U) : false;
    }
    case Material::FloatSwitch: {
        const bool live = !held && wet_neighbour().has_value();
        if (live) return a != expansion::kPulse || b != 255U ? put(x, y, material, expansion::kPulse, 255U) : false;
        return a != 0U || b != 0U ? put(x, y, material) : false;
    }
    case Material::TripBolt: {
        // There is a short visible release window. A local inhibitor can cancel
        // it. Conversion releases exactly this cell as tagged, falling filings.
        if (held) return a != 0U ? put(x, y, material) : false;
        if (a == 0U) return signalled() ? put(x, y, material, 12U, 255U) : false;
        if (!lifecycle_due) return wait();
        return a > 1U ? put(x, y, material, a - 1U, 255U)
                      : put(x, y, Material::AlloyFilings, static_cast<unsigned>(material));
    }
    case Material::LatchRelay: {
        // A pulse from the left arms a dry trip. Only later water can fire it.
        // A submerged relay stays spent, immune to feedback from the output.
        if (held) return a != 0U || b != 0U ? put(x, y, material) : false;
        if (a != 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, a - 1U, 2U);
        }
        if (wet_neighbour()) return b == 1U ? put(x, y, material, expansion::kPulse, 2U) : false;
        if (b == 2U) return put(x, y, material);
        if (b != 0U) return false;
        for (int dy = -1; dy <= 1; ++dy)
            if (signal_at(cursor.visible(x - 1, y + dy), x - 1, y + dy))
                return put(x, y, material, 0U, 1U);
        return false;
    }
    case Material::DelayCell: {
        // a counts down through the wait into the pulse (4..1). b is the rest that follows: longer
        // than the next cell's wait and pulse, or that cell would send the pulse straight back.
        if (held) return a != 0U || b != 0U ? put(x, y, material) : false;
        if (a != 0U || b != 0U) {
            if (!lifecycle_due) return wait();
            return a > 1U ? put(x, y, material, a - 1U) : a == 1U ? put(x, y, material, 0U, 40U)
                                                                  : put(x, y, material, 0U, b - 1U);
        }
        if (!signalled()) return false;
        if (!lifecycle_due) return wait();
        return put(x, y, material, expansion::kPulse + expansion::kDelaySteps);
    }
    case Material::PairCell: {
        if (held) return a != 0U || b != 0U ? put(x, y, material) : false;
        if (a != 0U) {
            if (!lifecycle_due) return wait();
            // 1..4 fires; the longer count that follows ignores its own echo.
            return a == 1U ? put(x, y, material, 60U) : a == 5U ? put(x, y, material) : put(x, y, material, a - 1U);
        }
        unsigned left = b & 15U, right = b >> 4U;
        bool in_left = false, in_right = false;
        for (int dy = -1; dy <= 1; ++dy) {
            in_left = in_left || signal_at(cursor.visible(x - 1, y + dy), x - 1, y + dy);
            in_right = in_right || signal_at(cursor.visible(x + 1, y + dy), x + 1, y + dy);
        }
        // A block of these acts as one gate: each side's note is shared inside it.
        for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx) {
            if ((dx == 0 && dy == 0) || cursor.visible(x + dx, y + dy) != material || state_a(x + dx, y + dy) != 0U) continue;
            const auto note = state_b(x + dx, y + dy);
            if ((note & 15U) > left + 1U) left = (note & 15U) - 1U;
            if (static_cast<unsigned>(note >> 4U) > right + 1U) right = (note >> 4U) - 1U;
        }
        if (in_left) left = 15U;
        if (in_right) right = 15U;
        // One cell that has seen both sides fires the whole block.
        const bool joined = find_neighbour([&](Material m, auto nx, auto ny) {
            return m == material && signal_at(m, nx, ny); }).has_value();
        if (left == 0U && right == 0U && !joined) return false;
        if (joined || (left != 0U && right != 0U)) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, expansion::kPulse);
        }
        if (slow_lifecycle_due) {
            if (left != 0U && !in_left) --left;
            if (right != 0U && !in_right) --right;
        }
        const auto next = left | right << 4U;
        return next != b ? put(x, y, material, 0U, next) : wait();
    }
    case Material::MoistCell:
    case Material::ThermoCell:
    case Material::LoadCell: {
        if (held) return a != 0U ? put(x, y, material, 0U, b) : false;
        bool seen = false;
        for (const auto o : kMooreNeighbours) {
            const auto nx = x + o.x, ny = y + o.y;
            const auto m = cursor.visible(nx, ny);
            if (material == Material::MoistCell) seen = seen || MaterialRules::descriptor(m).state == MaterialState::Liquid;
            else if (material == Material::ThermoCell)
                seen = seen || is_hot(m) || (is_combustible(m) && state_b(nx, ny) != 0U) ||
                    (m == Material::Hearthstone && state_a(nx, ny) >= expansion::kHearthActs);
            else seen = seen || (o.y < 0 && MaterialRules::descriptor(m).state == MaterialState::Powder);
        }
        // A Load Cell also feels a body: a boat, tank, flyer or runner up to kPlateReach cells above
        // or below it, so it serves as a floor plate or as a sensor hung over a lane. Only the body masks are read that far, and they do not change during a tick. Masks do
        // not wake a sleeping cell, so where bodies exist at all the cell keeps watch.
        const bool watching = material == Material::LoadCell && transient_obstacles_->region.width != 0;
        // Glass set under it is a lens: from a ceiling it then watches the whole height of a room.
        for (int k = 1; watching && !seen && k <= expansion::kPlateReach; ++k)
            seen = obstacle_at(x, y - k) != 0U || obstacle_at(x, y + k) != 0U;
        if (watching && !seen && cursor.visible(x, y + 1) == Material::Glass)
            for (int k = expansion::kPlateReach + 1; !seen && k <= expansion::kEyeReach; ++k) seen = obstacle_at(x, y + k) != 0U;
        const auto rest = [&]() { return watching ? wait() : false; };
        if (a != 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, a - 1U, b);
        }
        if (seen && b == 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, expansion::kPulse, 24U);
        }
        // One pulse for each arrival: it rearms after the contact has been gone for a while.
        if (seen) return b == 24U ? rest() : put(x, y, material, 0U, 24U);
        if (b == 0U) return rest();
        if (!slow_lifecycle_due) return wait();
        return put(x, y, material, 0U, b - 1U);
    }
    case Material::GlowPlug: {
        if (b != 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, a, b - 1U);
        }
        if (a == 0U) {
            const auto feed = find_neighbour([&](Material m, auto nx, auto ny) {
                return (m == Material::Oil || m == Material::Coal) && state_b(nx, ny) == 0U; });
            if (!feed) return false;
            if (!contact_chemistry_due) return wait();
            (void)put(feed->first, feed->second, Material::Empty);
            return put(x, y, material, 12U);
        }
        if (held || !signalled()) return false;
        if (!lifecycle_due) return wait();
        // One charge: a flame in every open neighbour and a light for what it touches.
        for (std::size_t i = 0; i < kMooreNeighbours.size(); ++i) {
            const auto [nx, ny] = neighbour(i);
            const auto m = cursor.visible(nx, ny);
            if (m == Material::Empty) (void)put(nx, ny, Material::Fire, 90U);
            else if (m == Material::FuelGas || m == Material::FlammableVapour) (void)put(nx, ny, Material::Fire, 48U);
            else if (m == Material::ShatterPanel) { if (state_a(nx, ny) == 0U) (void)put(nx, ny, m, 4U); }  // the jolt cracks glass
            else (void)offer_fire(nx, ny, 64U, true);
        }
        return put(x, y, material, a - 1U, 30U);
    }
    case Material::ShutterCell: {
        bool changed = false;
        if (a != 0U) {
            if (lifecycle_due) changed = put(x, y, material, a - 1U, b);
            else keep_cell_active(x, y, effects);
        } else if (!held && find_neighbour([&](Material m, auto nx, auto ny) {
                // A row of cells moves together: the signal passes along the head.
                return signal_at(m, nx, ny) || (m == material && state_a(nx, ny) >= 27U && state_b(nx, ny) != b); })) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, 30U, b ^ 1U);
        }
        if (b == 1U && cursor.visible(x, y + 1) == Material::Empty) {
            if (!lifecycle_due) return wait();
            return put(x, y + 1, Material::ShutterSlat, 0U, 48U) || changed;
        }
        return changed;
    }
    case Material::ShutterSlat: {
        // What really hangs above, not the body that may be pressed over it.
        const auto above = stored_material(x, y - 1);
        const bool hung = above == material || (above == Material::ShutterCell && stored_state_b(x, y - 1) == 1U);
        if (!hung) {
            if (!lifecycle_due) return wait();
            return put(x, y, Material::Empty);
        }
        if (b <= 1U || cursor.visible(x, y + 1) != Material::Empty) return false;
        if (!lifecycle_due) return wait();
        return put(x, y + 1, material, 0U, b - 1U);
    }
    case Material::AugerHead: {
        if (b == 0U) {
            if (held || !(signalled() || find_neighbour([&](Material m, auto nx, auto ny) {
                    return m == material && state_b(nx, ny) != 0U; }))) return false;
            if (!lifecycle_due) return wait();
            return put(x, y, material, a, 1U);
        }
        if (!slow_lifecycle_due) return wait();
        const auto below = cursor.visible(x, y + 1);
        if (a == 0U || (below != Material::Empty && !expansion::diggable(below)))
            return put(x, y, Material::Metal);          // the spent bit is a wire end
        const bool cuts = below != Material::Empty;
        if (!put(x, y + 1, material, cuts ? a - 1U : a, 1U)) return false;
        (void)put(x, y, cuts && a % 4U == 0U ? Material::NanoWaste : Material::Empty);
        return true;
    }
    case Material::SignalLamp: {
        // Lit by a pulse, or steadily by a Memory Mesh that is holding one. A cell beside a
        // brighter one keeps its level, so a steady lamp settles and sleeps.
        const auto latched = [&](Material m, auto nx, auto ny) {
            return m == Material::MemoryMesh && (state_b(nx, ny) & 128U) != 0U;
        };
        if (!held && a < 100U && find_neighbour([&](Material m, auto nx, auto ny) {
                return (a < 90U && signal_at(m, nx, ny)) || latched(m, nx, ny) ||
                    (m == material && state_a(nx, ny) > a + 8U); })) {
            if (!lifecycle_due) return wait();
            unsigned level = 0U;
            for (const auto o : kMooreNeighbours) {
                const auto m = cursor.visible(x + o.x, y + o.y);
                if (signal_at(m, x + o.x, y + o.y) || latched(m, x + o.x, y + o.y)) level = 100U;
                else if (m == material && state_a(x + o.x, y + o.y) > level) level = state_a(x + o.x, y + o.y) - 1U;
            }
            return put(x, y, material, level);
        }
        if (a == 0U) return false;
        if (!held && find_neighbour([&](Material m, auto nx, auto ny) {
                return latched(m, nx, ny) || (m == material && state_a(nx, ny) > a); })) return false;
        if (!lifecycle_due) return wait();
        return put(x, y, material, held ? 0U : a - 1U);
    }
    case Material::ChargeBank: {
        if (b != 0U) {
            if (!lifecycle_due) return wait();
            return put(x, y, material, a, b - 1U);
        }
        const auto command = !held && a >= 48U && find_neighbour([&](Material m, auto nx, auto ny) {
            // A block acts as one bank: a cell that has just been told passes it on.
            return (m != Material::Spark && m != Material::Metal && signal_at(m, nx, ny)) ||
                (m == material && state_b(nx, ny) >= 56U); });
        if (command) {
            if (!lifecycle_due) return wait();
            bool sent = false;
            for (std::size_t i = 0; i < kMooreNeighbours.size(); ++i) {
                const auto [nx, ny] = neighbour(i);
                if (cursor.visible(nx, ny) == Material::Metal && state_b(nx, ny) == 0U)
                    sent = put(nx, ny, Material::Metal, 0U, kSparkCharge) || sent;
            }
            return put(x, y, material, sent ? a - 48U : a, 60U) || sent;
        }
        if (a > 192U - 24U) return false;
        const auto source = find_neighbour([&](Material m, auto nx, auto ny) {
            return m == Material::Spark || (m == Material::Metal && state_b(nx, ny) >= 8U); });
        if (!source) return false;
        if (!lifecycle_due) return wait();
        const auto [nx, ny] = *source;
        // Taking charge always costs more than it stores: a bank cannot feed itself.
        const bool spark = cursor.visible(nx, ny) == Material::Spark;
        const auto gain = spark ? 24U : static_cast<unsigned>(state_b(nx, ny)) / 4U;
        (void)(spark ? put(nx, ny, Material::Empty) : put(nx, ny, Material::Metal));
        return put(x, y, material, a + gain);
    }
    default:
        return false;
    }
}
