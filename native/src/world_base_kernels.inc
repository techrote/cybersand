// Original kernel family, shared verbatim between the ordinary computation
// boundary and general dispatcher (including explicit recursive redispatch).
        case RuleKernel::None:
            return false;

        case RuleKernel::Sand:
            update_absorption();
            return fall_as_powder();

        case RuleKernel::Water:
#include "world_water_rule.inc"

        case RuleKernel::YieldingLiquid: {
            // A pair of facing gaskets arrests a one-cell brine leak. Only
            // the trapped grain mineralises. Fresh Water and wide gaps flow.
            if (material == Material::Brine &&
                ((cursor.visible(x-1,y) == Material::BrineSeal && cursor.visible(x+1,y) == Material::BrineSeal) ||
                 (cursor.visible(x,y-1) == Material::BrineSeal && cursor.visible(x,y+1) == Material::BrineSeal)))
                return write_kernel_cell(x, y, Material::RockSaltBlock, 0, 0, effects);
            // Viscosity affects only lateral yield. Gravity and density exchange
            // remain responsive, while paste/slush deliberately retain stable
            // heap-capable behaviour unavailable to free-leveling Water.
            if (inertial_family(material)) return update_inertial(material,x,y,effects);
            return flow_as_yielding_liquid(91U);
        }

        case RuleKernel::Steam: {
            const auto lifetime = state_a(x, y);
            bool changed = false;
            if (lifecycle_due) {
                material_lifecycle::SteamAround around;
                for (const auto offset : kMooreNeighbours) {
                    const auto near = cursor.visible(x + offset.x, y + offset.y);
                    if (near == Material::Empty) ++around.open;
                    else if (is_hot(near)) around.hot = true;
                    else if (MaterialRules::is_hard_surface(near) || near == Material::Water)
                        around.cold += near == Material::Ice || near == Material::PackedSnow ||
                            near == Material::ChillStone || near == Material::CondenserFin ? 2U : 1U;
                }
                const auto step = material_lifecycle::steam_step(around);
                if (step != 0U && lifetime <= step) {
                    // It comes down as the Water it was boiled from, or not at all.
                    const auto water = carried_water(x, y);
                    const bool returns = water != 0U && deterministic_random(x, y, 220U) < material_lifecycle::steam_return(around);
                    return write_kernel_cell(x, y, returns ? Material::Water : Material::Empty,
                                             returns ? water : std::uint16_t{0}, 0, effects);
                }
                changed = write_kernel_cell(x, y, Material::Steam,
                    static_cast<std::uint16_t>(lifetime - std::min<unsigned>(step, lifetime)), state_b(x, y), effects);
            }
            keep_cell_active(x, y, effects);
            if (try_move(material, x, y, x, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y - 1, true, effects)) return true;
            return try_move(material, x, y, x + direction, y, false, effects) || changed;
        }

        case RuleKernel::Foam: {
            const auto lifetime = state_a(x, y);
            if (lifetime <= 1U) {
                return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
            }
            bool changed = write_kernel_cell(x, y, Material::Foam,
                                      static_cast<std::uint8_t>(lifetime - 1U), 0,
                                      effects);
            if (try_move(material, x, y, x, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y - 1, true, effects)) return true;
            return try_move(material, x, y, x + direction, y, false, effects) || changed;
        }

        case RuleKernel::Gas: {
            bool changed = false;
            if (slow_lifecycle_due) {
                const auto lifetime = state_a(x, y);
                std::uint8_t open_neighbours = 0;
                for (const auto offset : kMooreNeighbours) {
                    open_neighbours += static_cast<std::uint8_t>(
                        cursor.visible(x + offset.x, y + offset.y) == Material::Empty);
                }
                const auto step = material_lifecycle::smoke_lifetime(
                    material, lifetime, open_neighbours, true, material_lifecycle::smoke_parts(tick_index_, x, y));
                if (step.material == Material::Empty) {
                    return write_kernel_cell(x, y, step.material, step.state_a,
                                             step.state_b, effects);
                }
                changed = write_kernel_cell(x, y, step.material, step.state_a,
                                             step.state_b, effects);
            }
            if (try_move(material, x, y, x, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y - 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y, false, effects)) return true;
            keep_cell_active(x, y, effects);
            return changed;
        }

        case RuleKernel::Fire: {
            // While wet the flame cannot jump across a pour. Keep Fire in place for
            // the existing, quantity-accounted Water -> Steam pair lane. Brine has
            // no such pair, so only the flame changes and the brine stays put.
            if (const auto wet = find_neighbour([](Material m, auto, auto) {
                    return m == Material::Water || m == Material::Brine;
                })) {
                if (cursor.visible(wet->first, wet->second) == Material::Brine)
                    return write_kernel_cell(x, y, Material::Smoke, material_definition(Material::Smoke).initial_state_a, 0, effects);
                // A skipped or blocked pair is still wet. Never spend that
                // missed opportunity lighting the far side of the water.
                keep_cell_active(x, y, effects);
                return false;
            }
            bool changed = false;
            // A fresh brush stroke gets one immediate contact. Subsequent
            // attempts retain the shared shard cadence and fuel acceptance.
            const bool first_contact = state_a(x, y) == material_definition(Material::Fire).initial_state_a;
            if ((first_contact || temporal_lane_due(material_lifecycle::kFireContactPeriod, 10U)) && (object_shard_mutations_ == nullptr ||
                !object_shard_mutations_->external_fire_claimed(x, y, tick_index_))) {
                const auto sample_index = deterministic_random(x, y, 10U);
                auto [sample_x, sample_y] = neighbour(sample_index);
                // A flame at the end of a beam normally samples air in seven directions.
                // Give one unlit, dry neighbour the opportunity instead. Keep the old
                // direct sample for flash powders and drying. Never light two cells.
                const bool flash = slow_interaction_due(10U);
                const bool drying_due = temporal_lane_due(40U, 10U);
                const auto is_doused = [&](auto nx, auto ny) {
                    return material_definition(cursor.visible(nx, ny)).kernel == RuleKernel::Combustible &&
                           material_lifecycle::damp_of(state_a(nx, ny)) != 0U;
                };
                if ((first_contact || !flash) && !(drying_due && is_combustible(cursor.visible(sample_x, sample_y)))) {
                    for (unsigned i = 0; i < kMooreNeighbours.size(); ++i) {
                        const auto [nx, ny] = neighbour(sample_index + i);
                        if (!is_combustible(cursor.visible(nx, ny)) || state_b(nx, ny) != 0U ||
                            is_doused(nx, ny)) continue;
                        sample_x = nx; sample_y = ny;
                        break;
                    }
                }
                if (flash || (is_combustible(cursor.visible(sample_x, sample_y)) &&
                        (drying_due || !is_doused(sample_x, sample_y))))
                    changed = offer_fire(sample_x, sample_y, 240) || changed;
                // An open flame dries doused timber faster than a neighbour that merely
                // burns, so a second fire can win it back; a pour still holds the first.
                for (int extra = 0; drying_due && extra < 3 && material_definition(cursor.visible(sample_x, sample_y)).kernel ==
                         RuleKernel::Combustible && state_b(sample_x, sample_y) == 0U &&
                         material_lifecycle::damp_of(state_a(sample_x, sample_y)) != 0U; ++extra)
                    changed = offer_fire(sample_x, sample_y, 240) || changed;
            }

            const auto step = material_lifecycle::fire_lifetime(state_a(x, y));
            if (step.material == Material::Smoke) {
                return write_kernel_cell(x, y, step.material, step.state_a,
                                         step.state_b, effects) || changed;
            }
            changed = write_kernel_cell(x, y, step.material, step.state_a,
                                         step.state_b, effects) || changed;

            // A flame lingers on what it can still act on instead of drifting off
            // before its next contact opportunity.
            if (deterministic_random(x, y, 16U) % kFlameHold != 0U &&
                find_neighbour([this](Material candidate, auto nx, auto ny) {
                    return kFeedsFlame[static_cast<std::uint16_t>(candidate)] &&
                           (!is_combustible(candidate) || state_b(nx, ny) == 0U);
                })) return changed;
            const auto drift = kMooreNeighbours[static_cast<std::size_t>(
                deterministic_random(x, y, 11U) % kMooreNeighbours.size())];
            if (drift.y <= 0) {
                // A flame climbs through its own smoke and changes places with it, so a
                // front stays ragged and joined up instead of piling under a lid of soot.
                const auto ahead = cursor.visible(x + drift.x, y + drift.y);
                if (ahead == Material::Empty || (drift.y < 0 && ahead == Material::Smoke)) {
                    move_cell(x, y, x + drift.x, y + drift.y, ahead == Material::Smoke, effects);
                    return true;
                }
            }
            return changed;
        }

        case RuleKernel::Combustible: {
            const auto burn = state_b(x, y);
            if (burn == 0U) {
                // Previously a pour onto *unlit* stock offered no protection once
                // the liquid ran off. Preserve opaque payloads. Felt additionally
                // draws damp from neighbouring felt, always losing some en route.
                const auto wetness = state_a(x, y);
                if (wetness > material_lifecycle::kDouse) return false;
                unsigned supply = 0U;
                for (const auto offset : kMooreNeighbours) {
                    const auto nx = x + offset.x, ny = y + offset.y;
                    const auto near = cursor.visible(nx, ny);
                    if (near == Material::Water || near == Material::Brine) {
                        supply = material_lifecycle::kDouse;
                        break;
                    }
                    if (material == Material::FeltBoard && near == material && state_b(nx, ny) == 0U) {
                        const auto damp = material_lifecycle::damp_of(state_a(nx, ny));
                        if (damp > material_lifecycle::kDouseFade)
                            supply = std::max<unsigned>(supply, damp - material_lifecycle::kDouseFade);
                    }
                }
                if (supply == wetness) return false;
                // An air-exposed board sheds its last damp sooner. Sealed
                // cavities and absorbent felt keep the slower recovery.
                const bool airing = wetness <= 12U && material != Material::FeltBoard &&
                    cursor.visible(x, y-1) == Material::Empty;
                if (supply < wetness && !(airing ? thermal_change_due : slow_lifecycle_due)) {
                    keep_cell_active(x, y, effects);
                    return false;
                }
                return write_kernel_cell(x, y, material,
                    static_cast<std::uint16_t>(supply > wetness ? supply : wetness - 1U), 0, effects);
            }
            // Brief splashes count even between combustion steps.
            // Water stops the burn here, and the damp it leaves reaches a few cells
            // further into burning fuel.
            std::uint16_t damp = 0;
            for (const auto offset : kMooreNeighbours) {
                const auto nx = x + offset.x, ny = y + offset.y;
                const auto candidate = cursor.visible(nx, ny);
                if (candidate == Material::Water || candidate == Material::Brine) {
                    damp = material_lifecycle::kDouse;
                    break;
                }
                if (material_definition(candidate).kernel == RuleKernel::Combustible &&
                    state_b(nx, ny) == 0U) {
                    const auto near = material_lifecycle::damp_of(state_a(nx, ny));
                    if (near > material_lifecycle::kDouseFade)
                        damp = std::max(damp, static_cast<std::uint16_t>(near - material_lifecycle::kDouseFade));
                }
            }
            if (damp != 0U)
                return write_kernel_cell(x, y, material_lifecycle::chars(material, burn)
                    ? Material::CharredTimber : material,
                    material_lifecycle::with_damp(state_a(x, y), damp), 0, effects);
            if (!lifecycle_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            const auto fuel = material_lifecycle::fuel_profile(material);
            const auto step = material_lifecycle::combustible(material, state_a(x, y), burn, true, false);
            if (step.material == Material::Empty && deterministic_random(x, y, 15U) < fuel.ash)
                return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
            bool changed = write_kernel_cell(x, y, step.material, step.state_a,
                                             step.state_b, effects);
            if (step.sample_fire_emission) {
                auto [target_x, target_y] = neighbour(deterministic_random(x, y, 12U));
                // A beam should shed flame above its face instead of losing
                // every emission sampled into its own solid interior.
                if (cursor.visible(target_x, target_y) != Material::Empty &&
                    cursor.visible(x, y-1) == Material::Empty &&
                    (deterministic_random(x, y, 18U) & 3U) == 0U) {
                    target_x = x;
                    target_y = y-1;
                }
                if (cursor.visible(target_x, target_y) == Material::Empty) {
                    changed = write_kernel_cell(target_x, target_y, Material::Fire,
                        fuel.flame, 0, effects) || changed;
                }
            }
            if (step.state_b != 0U && step.state_b % material_lifecycle::kFuelSpreadSteps == 0U) {
                auto pick = static_cast<std::size_t>(deterministic_random(x, y, 14U));
                // A line one cell wide has at most two neighbours that burn. Seven offers in
                // eight would go to air and the fire would die on it, so it looks for them.
                std::size_t fuels = 0, onward = pick, dry = pick;
                bool fresh_face = false;
                for (std::size_t n = kMooreNeighbours.size(); n-- > 0U;) {
                    const auto [nx, ny] = neighbour(pick + n);
                    if (!is_combustible(cursor.visible(nx, ny))) continue;
                    ++fuels;
                    if (state_b(nx, ny) != 0U) continue;
                    onward = pick + n;
                    const auto next = cursor.visible(nx, ny);
                    if (material_definition(next).kernel == RuleKernel::Combustible &&
                        material_lifecycle::damp_of(state_a(nx, ny))) continue;
                    if (!fresh_face || ny < y) dry = onward;
                    fresh_face = true;
                }
                // Prefer dry rising fronts without drying every wet cell at
                // once. One offer maximum, still subject to the fuel profile.
                const auto redirect = deterministic_random(x, y, 17U);
                if (fresh_face && (redirect & 3U) < (fuels <= 2U ? 3U : 2U)) pick = dry;
                else if (!fresh_face && (redirect & 3U) == 3U) pick = onward;
                const auto [target_x, target_y] = neighbour(pick);
                changed = offer_fire(target_x, target_y, 240) || changed;
            }
            return changed;
        }

        case RuleKernel::Gunpowder:
            update_absorption();
            if (lifecycle_due && !absorption_quenched(material, x, y) && find_neighbour([](Material candidate, auto, auto) {
                    return is_hot(candidate);
                })) {
                return write_kernel_cell(x, y, Material::Fire, 64, 0, effects);
            }
            return fall_as_powder();

        case RuleKernel::Coal: {
            auto burn = state_b(x, y);
            if (burn == 0U) {
                if (lifecycle_due && find_neighbour([](Material candidate, auto, auto) {
                        return is_hot(candidate);
                    })) {
                    return write_kernel_cell(x, y, Material::Coal, state_a(x, y), 160,
                                      effects);
                }
                return fall_as_powder();
            }
            if (!lifecycle_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            if (find_neighbour([](Material candidate, auto, auto) {
                    return candidate == Material::Water || candidate == Material::Brine;
                })) {
                return write_kernel_cell(x, y, Material::Coal, state_a(x, y), 0, effects);
            }
            if (burn <= 1U) return write_kernel_cell(x, y, Material::Dust, 0, 0, effects);
            bool changed = write_kernel_cell(x, y, Material::Coal, state_a(x, y),
                                      static_cast<std::uint8_t>(burn - 1U), effects);
            if (burn % material_lifecycle::kCoalSpreadSteps == material_lifecycle::kCoalSpreadSteps / 2U) {
                // Embers creep through a heap, slower than flame runs along timber.
                const auto [target_x, target_y] = neighbour(deterministic_random(x, y, 14U));
                if (cursor.visible(target_x, target_y) == Material::Coal)
                    changed = offer_fire(target_x, target_y, 240) || changed;
            }
            if ((burn & 7U) == 0U) {
                const auto [target_x, target_y] = neighbour(deterministic_random(x, y, 121U));
                if (cursor.visible(target_x, target_y) == Material::Empty) {
                    const auto emission = (burn & 15U) == 0U ? Material::Fire : Material::Smoke;
                    const auto& definition = MaterialRules::descriptor(emission);
                    changed = write_kernel_cell(target_x, target_y, emission,
                                         definition.initial_state_a,
                                         definition.initial_state_b, effects) ||
                              changed;
                }
            }
            return changed;
        }

        case RuleKernel::Metal: {
            const auto charge = state_b(x, y);
            if (charge == 0U) return false;
            if (!lifecycle_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            bool changed = false;
            const auto start = deterministic_random(x, y, 122U);
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto [target_x, target_y] = neighbour(start + step);
                if (cursor.visible(target_x, target_y) == Material::Metal &&
                    state_b(target_x, target_y) == 0U) {
                    // Two units a cell: about 30 cells of wire still do useful work.
                    changed = write_kernel_cell(target_x, target_y, Material::Metal, 0,
                                         static_cast<std::uint8_t>(charge > 2U ? charge - 2U : 0U), effects) ||
                              changed;
                    break;
                }
            }
            if ((charge & 3U) == 0U) {
                const auto first = deterministic_random(x, y, 123U);
                const auto [target_x, target_y] = neighbour(first);
                if (cursor.visible(target_x, target_y) == Material::Water) {
                    changed = write_kernel_cell(target_x, target_y, Material::Steam, 90, 0,
                                         effects) ||
                              changed;
                }
                // Boiling depends on how much Water the wire touches. A volatile load
                // always goes off: distance is the only thing an author has to judge.
                for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                    const auto [load_x, load_y] = neighbour(first + step);
                    const auto load = cursor.visible(load_x, load_y);
                    if (load == Material::Oil) {
                        if (!ignite(load_x, load_y, 64)) continue;
                    } else if (load == Material::Gunpowder || load == Material::Dust ||
                               load == Material::FuelGas || load == Material::FlammableVapour) {
                        (void)write_kernel_cell(load_x, load_y, Material::Fire, 64, 0, effects);
                    } else continue;
                    changed = true;
                    break;
                }
            }
            changed = write_kernel_cell(x, y, Material::Metal, 0,
                                 static_cast<std::uint8_t>(charge - 1U), effects) ||
                      changed;
            return changed;
        }

        case RuleKernel::Cement: {
            auto cure = state_a(x, y);
            bool changed = false;
            if (lifecycle_due) {
                bool touches_air = false;
                bool touches_water = false;
                bool touches_concrete = false;
                for (const auto offset : kMooreNeighbours) {
                    const auto candidate = cursor.visible(x + offset.x, y + offset.y);
                    touches_air = touches_air || candidate == Material::Empty;
                    touches_water = touches_water || candidate == Material::Water ||
                                    candidate == Material::Brine;
                    touches_concrete = touches_concrete || candidate == Material::Concrete;
                }
                if (touches_air || touches_water || touches_concrete) {
                    const auto cure_rate = static_cast<std::uint8_t>(
                        touches_water ? 4U : (touches_concrete ? 2U : 1U));
                    if (cure <= cure_rate) {
                        return write_kernel_cell(x, y, Material::Concrete, 0, 0, effects);
                    }
                    cure = static_cast<std::uint8_t>(cure - cure_rate);
                    changed = write_kernel_cell(x, y, Material::Cement, cure, 0, effects);
                }
            }
            return flow_as_yielding_liquid(124U) || changed;
        }

        case RuleKernel::Spark: {
            if (const auto metal = find_neighbour([](Material candidate, auto, auto) {
                    return candidate == Material::Metal;
                })) {
                bool changed = write_kernel_cell(metal->first, metal->second, Material::Metal, 0,
                                          kSparkCharge, effects);
                changed = write_kernel_cell(x, y, Material::Empty, 0, 0, effects) || changed;
                return changed;
            }
            const auto [sample_x, sample_y] = neighbour(deterministic_random(x, y, 125U));
            if (offer_fire(sample_x, sample_y, 48, true)) {
                (void)write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
                return true;
            }
            const auto lifetime = state_a(x, y);
            if (lifetime <= 1U) return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
            bool changed = write_kernel_cell(x, y, Material::Spark,
                                      static_cast<std::uint8_t>(lifetime - 1U), 0,
                                      effects);
            const auto drift = kMooreNeighbours[static_cast<std::size_t>(
                deterministic_random(x, y, 126U) % kMooreNeighbours.size())];
            if (drift.y <= 0 && cursor.visible(x + drift.x, y + drift.y) == Material::Empty) {
                move_cell(x, y, x + drift.x, y + drift.y, false, effects);
                return true;
            }
            return changed;
        }

        case RuleKernel::MoltenGlass: {
            auto cooling = state_a(x, y);
            bool changed = false;
            if (thermal_change_due) {
                // state_b is how many cells of melt the nearest Fire or Lava still
                // heats through; it drains away when that source goes. Unheated melt
                // sets from its surfaces inwards, each layer a little after the last.
                std::uint8_t heat = 0;
                bool surface = false;
                std::uint16_t coolest = cooling;
                for (const auto offset : kMooreNeighbours) {
                    const auto nx = x + offset.x, ny = y + offset.y;
                    const auto candidate = cursor.visible(nx, ny);
                    if (candidate == Material::Fire || candidate == Material::Lava) heat = kMeltHeatReach;
                    else if (candidate == Material::MoltenGlass) {
                        const auto passed = state_b(nx, ny);
                        if (passed > 1U) heat = std::max(heat, static_cast<std::uint8_t>(passed - 1U));
                        coolest = std::min(coolest, state_a(nx, ny));
                    } else surface = true;
                }
                const auto before = cooling;
                if (heat != 0U) cooling = 180;
                else if (cooling != 0U && (surface || cooling > coolest + kMeltLayerLag)) --cooling;
                if (cooling == 0U) return write_kernel_cell(x, y, Material::Glass, 0, 0, effects);
                if (cooling != before || heat != state_b(x, y))
                    changed = write_kernel_cell(x, y, Material::MoltenGlass, cooling, heat, effects);
            }
            return flow_as_yielding_liquid(127U) || changed;
        }

        case RuleKernel::Lava: {
            bool changed = false;
            if (contact_chemistry_due) {
                const auto sample_index = deterministic_random(x, y, 20U);
                const auto [sample_x, sample_y] = neighbour(sample_index);
                const auto sampled = cursor.visible(sample_x, sample_y);
                if (sampled == Material::Ice) {
                    changed = write_kernel_cell(sample_x, sample_y, Material::Water,
                                         config_.water_experiment_policy.maximum(), 0, effects);
                } else {
                    changed = ignite(sample_x, sample_y, 64);
                    // The collision sentinel remains Wall to every ordinary
                    // transport rule. Offer only this actual selected Lava
                    // ignition to the installed mutable material owner.
                    if(!changed && sampled==Material::Wall && object_shard_mutations_ &&
                        object_shard_mutations_->lava_mask_candidate(
                            transient_obstacle_at(sample_x,sample_y),tick_index_))
                        object_shard_mutations_->stage_lava(x,y,tick_index_,
                            static_cast<std::uint8_t>(sample_index%kMooreNeighbours.size()));
                }
            }
            if (try_move(material, x, y, x, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y + 1, true, effects)) return true;
            if (lateral_due(material,x,y,effects) && try_lateral(material,x,y,direction,true,effects)) return true;
            const auto rate = material_lifecycle::cooling_rate(cursor.visible(x, y + 1));
            if (rate != 0U && cursor.visible(x, y - 1) == Material::Empty) {
                if (!thermal_change_due) {
                    keep_cell_active(x, y, effects);
                    return changed;
                }
                const auto cooled = state_a(x, y) + rate;
                // It skins over where it lies, still glowing underneath.
                if (cooled >= 160U)
                    return write_kernel_cell(x, y, Material::LavaCrust, 0, 160, effects);
                return write_kernel_cell(x, y, material, static_cast<std::uint16_t>(cooled), 0, effects);
            }
            // A spill covered by fresh melt heats back up. Never debit a neighbour.
            if (state_a(x, y) != 0U && cursor.visible(x, y - 1) == Material::Lava)
                return write_kernel_cell(x, y, material, 0, 0, effects);
            return changed;
        }

        case RuleKernel::Ice: {
            if (!thermal_change_due) return false;
            if (find_neighbour([](Material candidate, auto, auto) {
                    return is_hot(candidate);
                })) {
                return write_kernel_cell(x, y, Material::Water,
                                  config_.water_experiment_policy.maximum(), 0, effects);
            }
            if (!temporal_lane_due(16U, 192U)) return false;
            const auto [target_x, target_y] = neighbour(deterministic_random(x, y, 30U));
            if (cursor.visible(target_x, target_y) != Material::Water) return false;
            return write_kernel_cell(target_x, target_y, Material::Ice, 0, 0, effects);
        }

        case RuleKernel::Acid: {
            if (try_move(material, x, y, x, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
            if (lateral_due(material,x,y,effects) && try_lateral(material,x,y,direction,true,effects)) return true;

            if (!lifecycle_due) return false;
            const auto strength = state_a(x, y);
            const auto direction_index=static_cast<std::uint8_t>(deterministic_random(x,y,40U)%kMooreNeighbours.size());
            const auto [target_x, target_y] = neighbour(direction_index);
            const auto target = cursor.visible(target_x, target_y);
            if (!material_lifecycle::acid_susceptible(target)) {
                // Never expose shard material to ordinary World collision/transport.
                // Only this consuming kernel can offer an owner-boundary transaction.
                if (target==Material::Wall && object_shard_mutations_ &&
                    object_shard_mutations_->acid_mask_candidate(transient_obstacle_at(target_x,target_y),tick_index_))
                    object_shard_mutations_->stage_acid(x,y,tick_index_,direction_index);
                return false;
            }
            const auto bite = material_lifecycle::acid_bite(target, state_a(target_x, target_y), state_b(target_x, target_y),
                strength, deterministic_random(x, y, 41U), deterministic_random(x, y, 42U));
            if (!bite.accepted) return false;
            bool changed = write_kernel_cell(target_x, target_y, bite.target, bite.target_a, bite.target_b, effects);
            changed = write_kernel_cell(x, y, bite.acid, bite.acid_a, 0, effects) || changed;
            return changed;
        }

        case RuleKernel::Stone:
            if (state_b(x, y) == material_mechanical::kStoneRubble) return fall_as_powder();
            if (state_b(x, y) == 0U && cursor.visible(x - 1, y - 1) == Material::Stone &&
                cursor.visible(x + 1, y - 1) == Material::Stone) {
                return false;
            }
            return try_move(material, x, y, x, y + 1, true, effects);

        case RuleKernel::Dust:
            update_absorption();
            if (contact_chemistry_due && !absorption_quenched(material, x, y) &&
                find_neighbour([](Material candidate, auto, auto) {
                    return is_hot(candidate);
                })) {
                return write_kernel_cell(x, y, Material::Fire, 40, 0, effects);
            }
            // Same moves as before (fall_as_powder adds only absorption effects).
            return fall_as_powder();

        case RuleKernel::Oil: {
            auto burn = state_b(x, y);
            bool changed = false;
            if (burn == 0U && contact_chemistry_due &&
                find_neighbour([this](Material candidate, auto target_x,
                                      auto target_y) {
                    return is_hot(candidate) ||
                           (candidate == Material::Oil && state_b(target_x, target_y) != 0U);
                })) {
                burn = 64;
                changed = write_kernel_cell(x, y, Material::Oil, state_a(x, y), burn, effects);
            }
            if (burn != 0U && lifecycle_due) {
                if (find_neighbour([](Material candidate, auto, auto) {
                        return candidate == Material::Water || candidate == Material::Brine;
                    })) {
                    burn = 0;
                    changed = write_kernel_cell(x, y, Material::Oil, state_a(x, y), 0, effects) ||
                              changed;
                } else if (burn <= 1U) {
                    return write_kernel_cell(x, y, Material::Empty, 0, 0, effects) || changed;
                } else {
                    burn = static_cast<std::uint8_t>(burn - 1U);
                    changed = write_kernel_cell(x, y, Material::Oil, state_a(x, y), burn, effects) ||
                              changed;
                    if ((burn & 3U) == 0U) {
                        const auto [target_x, target_y] =
                            neighbour(deterministic_random(x, y, 50U));
                        if (cursor.visible(target_x, target_y) == Material::Empty) {
                            changed = write_kernel_cell(target_x, target_y, Material::Fire, 32, 0,
                                                 effects) ||
                                      changed;
                        }
                    }
                }
            }
            // Wave moves Water in bulk, so the Oil cell schedules this local
            // density exchange. Use the ordinary downward Water swap to carry
            // both complete tuples and stamp the lifted Oil for this tick.
            if (wave_ != nullptr && cursor.visible(x, y - 1) == Material::Water) {
                // The scheduled Oil is selected. Its immediate upper neighbour
                // can only be outside the region across the top edge.
                const auto upper = address(x, y - 1);
                const bool water_already_moved =
                    find_chunk(upper.chunk)->cells[upper.index].epoch_value() == update_epoch_;
                const bool water_paused = selected_core_region_ &&
                    (has_simulation_regions() ? !simulation_includes_cell(x, y - 1) :
                        scheduler_geometry_.core_for_cell(x, y - 1).y < selected_core_region_->min_y);
                if (water_already_moved || water_paused) {
                    keep_cell_active(x, y, effects);
                } else if (try_move(Material::Water, x, y - 1, x, y, true, effects)) {
                    return true;
                }
            }
            if (try_move(material, x, y, x, y + 1, false, effects)) return true;
            if (try_move(material, x, y, x + direction, y + 1, false, effects)) return true;
            if (try_move(material, x, y, x - direction, y + 1, false, effects)) return true;
            // Once afloat, an Oil cell needs a lower opening to spread.
            // Random level moves on Water keep stirring a resting slick.
            if (wave_) {
                const auto support = cursor.visible(x, y + 1);
                if (support == Material::Water ||
                    (support == Material::Oil && config_.maximum_rule_radius >= 2 &&
                     cursor.visible(x, y + 2) == Material::Water)) {
                    return changed;
                }
            }
            if (lateral_due(material,x,y,effects) && try_lateral(material,x,y,direction,false,effects)) return true;
            return changed;
        }

        case RuleKernel::Cloner: {
            if (!contact_chemistry_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            const auto origin = state_a(x, y);
            auto captured = static_cast<std::uint16_t>((origin & 0xff00U) | state_b(x, y));
            if (!valid_material(captured) || captured == static_cast<std::uint8_t>(Material::Empty) ||
                captured == static_cast<std::uint8_t>(Material::Wall) ||
                captured == static_cast<std::uint8_t>(Material::Cloner)) {
                const auto start = deterministic_random(x, y, 60U);
                for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                    const auto [target_x, target_y] = neighbour(start + step);
                    const auto candidate = cursor.visible(target_x, target_y);
                    if (candidate == Material::Empty || candidate == Material::Wall ||
                        candidate == Material::Cloner) {
                        continue;
                    }
                    captured = static_cast<std::uint16_t>(candidate);
                    return write_kernel_cell(x, y, Material::Cloner,
                        static_cast<std::uint16_t>((origin & 255U) | (captured & 0xff00U)),
                        static_cast<std::uint8_t>(captured), effects);
                }
                return false;
            }

            const auto start = deterministic_random(x, y, 61U);
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto [target_x, target_y] = neighbour(start + step);
                if (cursor.visible(target_x, target_y) != Material::Empty) continue;
                const auto cloned = static_cast<Material>(captured);
                const auto& definition = MaterialRules::descriptor(cloned);
                const auto initial_state_a = cloned == Material::Water
                    ? config_.water_experiment_policy.maximum()
                    : static_cast<std::uint16_t>(definition.initial_state_a);
                return write_kernel_cell(target_x, target_y, cloned, initial_state_a,
                                  definition.initial_state_b, effects);
            }
            return false;
        }

        case RuleKernel::Plant:
        case RuleKernel::Fungus: {
            if (state_b(x, y) != 0U) {
                return update_rule_kernel(RuleKernel::Combustible, material, x, y, effects, cursor);
            }
            if (contact_chemistry_due && find_neighbour([](Material candidate, auto, auto) {
                    return is_hot(candidate);
                })) {
                return write_kernel_cell(x, y, material, state_a(x, y), 48, effects);
            }

            const auto energy = state_a(x, y);
            if (energy == 0U) return false;
            if (!contact_chemistry_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            const auto start = deterministic_random(
                x, y, kernel == RuleKernel::Plant ? 70U : 71U);
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto [target_x, target_y] = neighbour(start + step);
                const auto target = cursor.visible(target_x, target_y);
                const bool eligible =
                    kernel == RuleKernel::Plant
                        ? (target == Material::Empty || target == Material::Water ||
                           target == Material::Fungus)
                        : (target == Material::Empty || is_timber(target));
                if (!eligible) continue;

                const auto child_energy = static_cast<std::uint8_t>((energy - 1U) / 2U);
                const auto parent_energy = static_cast<std::uint8_t>(energy - 1U - child_energy);
                bool changed = write_kernel_cell(target_x, target_y, material, child_energy, 0,
                                          effects);
                changed = write_kernel_cell(x, y, material, parent_energy, 0, effects) || changed;
                return changed;
            }
            return false;
        }

        case RuleKernel::Mite: {
            std::size_t nearby_mites = 0;
            for (const auto offset : kMooreNeighbours) {
                const auto candidate = cursor.visible(x + offset.x, y + offset.y);
                if (candidate == Material::Mite) ++nearby_mites;
                if (candidate == Material::Fire || candidate == Material::Lava ||
                    candidate == Material::Water || candidate == Material::Oil) {
                    return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
                }
            }
            if (nearby_mites >= 5U) {
                return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
            }

            if (try_move(material, x, y, x, y + 1, false, effects)) return true;
            const auto heading = state_a(x, y) == 255U ? -1 : 1;
            const auto target_x = x + heading;
            const auto target = cursor.visible(target_x, y);
            if (target == Material::Empty) {
                move_cell(x, y, target_x, y, false, effects);
                return true;
            }
            const bool edible_target = target == Material::Plant || is_timber(target) ||
                                         target == Material::Seed ||
                                         target == Material::Dust;
            if (edible_target && !contact_chemistry_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            if (edible_target) {
                bool changed = write_kernel_cell(target_x, y, Material::Mite, state_a(x, y),
                                          state_b(x, y), effects);
                changed = write_kernel_cell(x, y, Material::Empty, 0, 0, effects) || changed;
                return changed;
            }
            if (cursor.visible(x, y + 1) == Material::Ice &&
                try_move(material, x, y, target_x, y, false, effects)) {
                return true;
            }
            if ((deterministic_random(x, y, 80U) & 3U) == 0U &&
                try_move(material, x, y, target_x, y - 1, false, effects)) {
                return true;
            }
            const auto reversed = state_a(x, y) == 255U ? std::uint8_t{1} : std::uint8_t{255};
            return write_kernel_cell(x, y, Material::Mite, reversed, state_b(x, y), effects);
        }

        case RuleKernel::Rocket: {
            const auto storage = state_a(x, y);
            auto flight = static_cast<std::uint8_t>(storage);
            auto payload = static_cast<std::uint16_t>((storage & 0xff00U) | state_b(x, y));
            const auto send = [&](auto tx, auto ty) {
                return write_kernel_cell(tx, ty, Material::Rocket,
                    static_cast<std::uint16_t>((payload & 0xff00U) | flight),
                    static_cast<std::uint8_t>(payload), effects);
            };
            if (!valid_material(payload) || payload == static_cast<std::uint8_t>(Material::Empty) ||
                payload == static_cast<std::uint8_t>(Material::Wall) ||
                payload == static_cast<std::uint8_t>(Material::Cloner) ||
                payload == static_cast<std::uint8_t>(Material::Rocket)) {
                payload = static_cast<std::uint8_t>(Material::Sand);
            }

            if (flight > kMooreNeighbours.size()) flight = 0U;
            if (flight == 0U) {
                if (find_neighbour([](Material candidate, auto, auto) {
                        return is_hot(candidate);
                    }) ||
                    temperature(x, y) > static_cast<std::int32_t>(config_.ambient_temperature) +
                                            400) {
                    flight = static_cast<std::uint8_t>(
                        deterministic_random(x, y, 90U) % kMooreNeighbours.size() + 1U);
                    return send(x, y);
                }

                const auto start = deterministic_random(x, y, 91U);
                for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                    const auto [target_x, target_y] = neighbour(start + step);
                    const auto candidate = cursor.visible(target_x, target_y);
                    if (candidate == Material::Empty || candidate == Material::Wall ||
                        candidate == Material::Cloner || candidate == Material::Rocket) {
                        continue;
                    }
                    payload = static_cast<std::uint16_t>(candidate);
                    break;
                }
                (void)send(x, y);
                if (try_move(material, x, y, x, y + 1, true, effects)) return true;
                if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
                return try_move(material, x, y, x - direction, y + 1, true, effects);
            }

            const auto offset = kMooreNeighbours[static_cast<std::size_t>(flight - 1U)];
            const auto target_x = x + static_cast<std::int64_t>(offset.x) * 2;
            const auto target_y = y + static_cast<std::int64_t>(offset.y) * 2;
            const auto target = cursor.visible(target_x, target_y);
            if (target == Material::Empty || target == Material::Fire ||
                target == Material::Smoke) {
                const auto payload_material = static_cast<Material>(payload);
                const auto& payload_definition = MaterialRules::descriptor(payload_material);
                const auto payload_state_a = payload_material == Material::Water
                    ? config_.water_experiment_policy.maximum()
                    : static_cast<std::uint16_t>(payload_definition.initial_state_a);
                bool changed = send(target_x, target_y);
                changed = write_kernel_cell(x, y, payload_material,
                                     payload_state_a,
                                     payload_definition.initial_state_b, effects) ||
                          changed;
                return changed;
            }
            return write_kernel_cell(x, y, Material::Fire, 24, 0, effects);
        }

        case RuleKernel::Seed: {
            if (contact_chemistry_due && find_neighbour([](Material candidate, auto, auto) {
                    return is_hot(candidate);
                })) {
                return write_kernel_cell(x, y, Material::Fire, 24, 0, effects);
            }

            auto stage = state_a(x, y);
            auto germinated = state_b(x, y);
            if (germinated == 0U) {
                const auto support = cursor.visible(x, y + 1);
                if (support == Material::Sand || support == Material::Plant ||
                    support == Material::Fungus) {
                    if (!contact_chemistry_due) {
                        keep_cell_active(x, y, effects);
                        return false;
                    }
                    return write_kernel_cell(x, y, Material::Seed, 8, 1, effects);
                }
                if (try_move(material, x, y, x, y + 1, true, effects)) return true;
                if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
                return try_move(material, x, y, x - direction, y + 1, true, effects);
            }

            if (!contact_chemistry_due) {
                keep_cell_active(x, y, effects);
                return false;
            }
            if (stage == 0U) return write_kernel_cell(x, y, Material::Plant, 16, 0, effects);
            bool changed = false;
            if ((stage & 1U) == 0U && cursor.visible(x, y - 1) == Material::Empty) {
                changed = write_kernel_cell(x, y - 1, Material::Plant,
                                     static_cast<std::uint8_t>(stage / 2U), 0, effects);
            }
            --stage;
            changed = write_kernel_cell(x, y, Material::Seed, stage, germinated, effects) || changed;
            return changed;
        }
