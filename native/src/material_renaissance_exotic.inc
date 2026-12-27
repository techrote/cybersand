// MATERIAL-RENAISSANCE-001. Included inside World::update_rule_kernel's switch.
// This is one bounded native family, not a second simulation owner. Every read
// and write is in the source Moore neighbourhood; all products exclude Water.
// Two existing state fields carry all budgets, cure, charge and refractory time.
case RuleKernel::RenaissanceExotic: {
    const auto hot_neighbour = [&]() {
        return find_neighbour([](Material candidate, auto, auto) {
            return is_hot(candidate);
        });
    };
    const auto inhibited = [&]() {
        return find_neighbour([](Material candidate, auto, auto) {
            return candidate == Material::InhibitorCell;
        }).has_value();
    };
    const auto feed_neighbour = [&]() {
        return find_neighbour([](Material candidate, auto, auto) {
            return candidate == Material::NanoFeed;
        });
    };
    const auto wait_for_contact = [&]() {
        keep_cell_active(x, y, effects);
        return false;
    };
    const auto charged_neighbour = [&]() {
        return find_neighbour([&](Material candidate, auto nx, auto ny) {
            return candidate == Material::Spark ||
                (candidate == Material::Metal && state_b(nx, ny) != 0U) ||
                (candidate == Material::ConductiveGranules && state_b(nx, ny) != 0U) ||
                (candidate == Material::PulseCell && state_b(nx, ny) >= 23U) ||
                (candidate == Material::Synaptech && state_a(nx, ny) != 0U) ||
                (candidate == Material::MemoryMesh && state_a(nx, ny) != 0U) ||
                expansion::appended_signal(candidate, state_a(nx, ny), state_b(nx, ny));
        });
    };
    const auto anchor = [](Material candidate) {
        return MaterialRules::is_hard_surface(candidate);
    };

    if (material == Material::FuelGas || material == Material::FlammableVapour) {
        const bool hot = hot_neighbour().has_value();
        if (hot && contact_chemistry_due)
            return write_kernel_cell(x, y, Material::Fire,
                material == Material::FuelGas ? 48U : 72U, 0, effects);
        bool changed = false;
        if (material == Material::FlammableVapour) {
            const auto life = state_a(x, y);
            if (life == 0U) return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
            const auto age = static_cast<std::uint8_t>((state_b(x, y) + 1U) % 8U);
            if (age == 0U) {
                if (life <= 1U)
                    return write_kernel_cell(x, y, Material::Empty, 0, 0, effects);
                changed = write_kernel_cell(x, y, material, static_cast<std::uint16_t>(life - 1U), age, effects);
            } else {
                changed = write_kernel_cell(x, y, material, life, age, effects);
            }
        } else if (hot) {
            keep_cell_active(x, y, effects);
        }
        // FuelGas rises and remains available in sealed vessels. Vapour pools
        // downward and gradually evaporates; neither borrows Smoke's identity.
        const std::int64_t dy = material == Material::FuelGas ? -1 : 1;
        if (try_move(material, x, y, x, y + dy, true, effects)) return true;
        if (try_move(material, x, y, x + direction, y + dy, true, effects)) return true;
        if (try_move(material, x, y, x - direction, y + dy, true, effects)) return true;
        return try_move(material, x, y, x + direction, y, false, effects) || changed;
    }

    if (material == Material::Resin) {
        if (state_a(x, y) == 0U)
            return write_kernel_cell(x, y, Material::CuredResin, 0, 0, effects);
        if (hot_neighbour() && contact_chemistry_due) {
            return write_kernel_cell(x, y, Material::Fire, 40, 0, effects);
        }
        bool changed = false;
        const auto age = static_cast<std::uint8_t>((state_b(x, y) + 1U) % 4U);
        if (age == 0U) {
            const auto cure = state_a(x, y);
            const bool touches_cured = find_neighbour([](Material candidate, auto, auto) {
                return candidate == Material::CuredResin;
            }).has_value();
            const std::uint16_t rate = touches_cured ? 4U : 1U;
            if (cure <= rate)
                return write_kernel_cell(x, y, Material::CuredResin, 0, 0, effects);
            changed = write_kernel_cell(x, y, material, cure - rate, age, effects);
        } else {
            changed = write_kernel_cell(x, y, material, state_a(x, y), age, effects);
        }
        return flow_as_yielding_liquid(310U) || changed;
    }

    if (material == Material::Aerogel) {
        if (hot_neighbour()) {
            if (!contact_chemistry_due) return wait_for_contact();
            return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
        }
        if (state_a(x, y) != 0U) {
            // A filled pore hands its oil to a dry one further from the spill: down
            // first, then sideways. state_b counts waits and sideways hops and travels
            // with the oil, so every unit settles; then the pore sets as Resin.
            constexpr std::array<RelativeCell, 5> inward{{{0, 1}, {-1, 1}, {1, 1}, {-1, 0}, {1, 0}}};
            if (!contact_chemistry_due) return wait_for_contact();
            const auto first = deterministic_random(x, y, 853U) & 1U;
            bool passing = false;
            const auto spent = static_cast<std::uint8_t>(state_b(x, y) + 1U);
            for (std::size_t step = 0; step < inward.size(); ++step) {
                const auto offset = inward[step == 0U ? 0U : ((step - 1U) ^ first) + 1U];
                if (cursor.visible(x + offset.x, y + offset.y) != material) continue;
                passing = true;             // a full pore ahead may still move on
                if (state_a(x + offset.x, y + offset.y) != 0U) continue;
                if (offset.y == 0 && spent >= 24U) continue;
                if (!write_kernel_cell(x + offset.x, y + offset.y, material, 1U,
                                       offset.y == 0 ? spent : state_b(x, y), effects)) return false;
                return write_kernel_cell(x, y, material, 0, 0, effects);
            }
            if (passing && spent < 24U) return write_kernel_cell(x, y, material, 1U, spent, effects);
            return write_kernel_cell(x, y, Material::Resin, 32, 0, effects);
        }
        const auto oil = find_neighbour([](Material candidate, auto, auto) {
            return candidate == Material::Oil || candidate == Material::FlammableVapour;
        });
        if (!oil) return false;
        if (!contact_chemistry_due) return wait_for_contact();
        // A single pore cell sorbs one oil/vapour cell, then becomes Resin.
        // It never stores or deletes hidden Water quantity.
        bool changed = write_kernel_cell(oil->first, oil->second, Material::Empty, 0, 0, effects);
        return write_kernel_cell(x, y, material, 1U, 0, effects) || changed;
    }

    if (material == Material::ConductiveGranules) {
        auto charge = state_b(x, y);
        bool changed = false;
        if (charge == 0U) {
            std::uint8_t incoming = 0;
            for (const auto offset : kMooreNeighbours) {
                const auto nx = x + offset.x;
                const auto ny = y + offset.y;
                const auto candidate = cursor.visible(nx, ny);
                if (candidate == Material::Spark ||
                    (candidate == Material::Synaptech && state_a(nx, ny) != 0U)) {
                    incoming = 24U;
                } else if (candidate == Material::Metal || candidate == Material::ConductiveGranules) {
                    incoming = std::max(incoming, static_cast<std::uint8_t>(state_b(nx, ny) / 2U));
                }
            }
            if (incoming != 0U) {
                if (lifecycle_due) {
                    charge = incoming;
                    changed = write_kernel_cell(x, y, material, 0, charge, effects);
                } else {
                    keep_cell_active(x, y, effects);
                }
            }
        } else {
            const auto age = static_cast<std::uint16_t>((state_a(x, y) + 1U) % 2U);
            if (age == 0U) charge = static_cast<std::uint8_t>(charge - 1U);
            changed = write_kernel_cell(x, y, material, age, charge, effects);
        }
        // Charge travels with the powder. This material does not write Metal,
        // emit sparks, or reuse Metal's Water-boiling branch.
        return fall_as_powder() || changed;
    }

    if (material == Material::NanoSeed || material == Material::Branchite) {
        if (hot_neighbour()) {
            if (!contact_chemistry_due) return wait_for_contact();
            return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
        }
        if (inhibited()) return false;
        const auto energy = state_a(x, y);
        if (material == Material::NanoSeed || energy == 0U) {
            const auto feed = feed_neighbour();
            if (!feed) return false;
            if (!contact_chemistry_due) return wait_for_contact();
            bool changed = write_kernel_cell(feed->first, feed->second,
                                             Material::NanoWaste, 0, 0, effects);
            return write_kernel_cell(x, y, Material::Branchite,
                material == Material::NanoSeed ? 48U : 32U, 0, effects) || changed;
        }
        // Five upward/lateral headings create branching silhouettes. A branch
        // never creates energy: parent + child = old energy - one growth unit.
        constexpr std::array<RelativeCell, 5> tips{{
            {0, -1}, {-1, -1}, {1, -1}, {-1, 0}, {1, 0}}};
        const auto heading = static_cast<std::size_t>(state_b(x, y) % tips.size());
        std::optional<std::pair<std::int64_t, std::int64_t>> target;
        std::size_t selected = heading;
        for (std::size_t attempt = 0; attempt < tips.size(); ++attempt) {
            const auto index = (heading + attempt) % tips.size();
            const auto nx = x + tips[index].x;
            const auto ny = y + tips[index].y;
            if (cursor.visible(nx, ny) == Material::Empty) {
                target = std::pair{nx, ny};
                selected = index;
                break;
            }
        }
        if (!target) return false; // Blocked tips sleep until a real neighbour changes.
        if (!contact_chemistry_due) return wait_for_contact();
        const bool fork = energy >= 10U && energy % 7U == 0U;
        const auto parent_energy = static_cast<std::uint16_t>(fork ? (energy - 1U) / 2U : 0U);
        const auto child_energy = static_cast<std::uint16_t>(energy - 1U - parent_energy);
        const auto child_heading = static_cast<std::uint8_t>(selected);
        const auto other_heading = static_cast<std::uint8_t>(
            selected == 1U ? 2U : selected == 2U ? 1U : selected == 3U ? 4U : 3U);
        bool changed = write_kernel_cell(target->first, target->second,
            Material::Branchite, child_energy, child_heading, effects);
        return write_kernel_cell(x, y, material, parent_energy, other_heading, effects) || changed;
    }

    if (material == Material::MorphGel || material == Material::RepairGel) {
        bool changed = false;
        // Advance a travelling lifetime before any pending-contact return.
        // Waiting to react cannot grant a nearly spent moving gel extra life.
        if (material == Material::MorphGel) {
            const auto life = state_a(x, y);
            if (life == 0U) return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
            const auto age = static_cast<std::uint8_t>((state_b(x, y) + 1U) % 8U);
            if (age == 0U && life <= 1U)
                return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
            changed = write_kernel_cell(x, y, material,
                static_cast<std::uint16_t>(life - (age == 0U ? 1U : 0U)), age, effects);
        }
        if (hot_neighbour()) {
            if (!contact_chemistry_due) {
                keep_cell_active(x, y, effects);
                return changed;
            }
            return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
        }
        if (material == Material::RepairGel) {
            constexpr unsigned reach = 5U;
            // state_a holds two distances to the nearest hard edge through gel (left and
            // right nibble; 0 = none within reach), one byte so native state still saves.
            // state_b is one swallowed feed and the hops it may still make: an unused
            // meal is spent, never carried for ever.
            if (inhibited()) return flow_as_yielding_liquid(311U) || changed;
            const auto span = [&](std::int64_t nx, std::int64_t ny, unsigned shift) -> unsigned {
                const auto candidate = cursor.visible(nx, ny);
                if (anchor(candidate)) return 1U;
                if (candidate != material) return 0U;
                const auto far = (state_a(nx, ny) >> shift) & 15U;
                return far != 0U && far < reach ? far + 1U : 0U;
            };
            const auto left = span(x - 1, y, 0U), right = span(x + 1, y, 4U);
            const auto spans = static_cast<std::uint16_t>(left | right << 4U);
            const bool across = left != 0U && right != 0U && left + right <= reach + 1U;
            const bool pinched = (left == 1U && right == 1U) ||
                (anchor(cursor.visible(x, y - 1)) && anchor(cursor.visible(x, y + 1)));
            auto meal = state_b(x, y);
            if (meal == 0U) {
                const auto feed = feed_neighbour();
                if (feed && contact_chemistry_due) {
                    // The scar is made of the feed: leaving waste here would wall the
                    // gel off from the rest of its supply.
                    changed = write_kernel_cell(feed->first, feed->second,
                                                Material::Empty, 0, 0, effects) || changed;
                    if (pinched) return write_kernel_cell(x, y, Material::ScarTissue, 0, 0, effects) || changed;
                    meal = 240U;
                } else if (feed) keep_cell_active(x, y, effects);
            } else if (contact_chemistry_due) {
                // A row that has started to close is finished first, so feed makes one
                // seal instead of speckling the whole crack.
                const bool bud = cursor.visible(x - 1, y) == Material::ScarTissue ||
                                 cursor.visible(x + 1, y) == Material::ScarTissue;
                if (pinched || (across && (bud || ((left == 1U || right == 1U) &&
                                                   deterministic_random(x, y, 856U) < 1U))))
                    return write_kernel_cell(x, y, Material::ScarTissue, 0, 0, effects) || changed;
                --meal;
                const auto start = deterministic_random(x, y, 854U);
                for (std::size_t step = 0; meal != 0U && step < kMooreNeighbours.size(); ++step) {
                    const auto [nx, ny] = neighbour(start + step);
                    if (cursor.visible(nx, ny) != material || state_b(nx, ny) != 0U) continue;
                    changed = write_kernel_cell(nx, ny, material, state_a(nx, ny), meal, effects) || changed;
                    meal = 0U;
                    break;
                }
            } else keep_cell_active(x, y, effects);
            if (spans != state_a(x, y) || meal != state_b(x, y))
                changed = write_kernel_cell(x, y, material, spans, meal, effects) || changed;
            return flow_as_yielding_liquid(311U) || changed;
        }
        if (!inhibited()) {
            const auto feed = feed_neighbour();
            if (feed) {
                std::uint32_t anchors = 0;
                for (const auto offset : kMooreNeighbours)
                    anchors += static_cast<std::uint32_t>(anchor(cursor.visible(x + offset.x, y + offset.y)));
                const bool bridge =
                    (anchor(cursor.visible(x - 1, y)) && anchor(cursor.visible(x + 1, y))) ||
                    (anchor(cursor.visible(x, y - 1)) && anchor(cursor.visible(x, y + 1)));
                if ((material == Material::MorphGel && anchors >= 2U) ||
                    (material == Material::RepairGel && bridge)) {
                    if (!contact_chemistry_due) {
                        keep_cell_active(x, y, effects);
                        return changed;
                    }
                    changed = write_kernel_cell(feed->first, feed->second,
                                                Material::NanoWaste, 0, 0, effects) || changed;
                    return write_kernel_cell(x, y,
                        material == Material::MorphGel ? Material::Branchite : Material::ScarTissue,
                        material == Material::MorphGel ? 12U : 0U, 0, effects) || changed;
                }
            }
        }
        return flow_as_yielding_liquid(311U) || changed;
    }

    if (material == Material::Synaptech) {
        const auto excitation = state_a(x, y);
        const auto refractory = state_b(x, y);
        if (inhibited()) {
            return excitation != 0U
                ? write_kernel_cell(x, y, material, 0, 12, effects) : false;
        }
        if (excitation != 0U || refractory != 0U) {
            if (!lifecycle_due) return wait_for_contact();
            if (excitation != 0U)
                return write_kernel_cell(x, y, material, static_cast<std::uint16_t>(excitation - 1U),
                    excitation == 1U ? 12U : 0U, effects);
            return write_kernel_cell(x, y, material, 0,
                static_cast<std::uint8_t>(refractory - 1U), effects);
        }
        if (!charged_neighbour()) return false;
        if (!lifecycle_due) return wait_for_contact();
        return write_kernel_cell(x, y, material, 4, 0, effects);
    }

    if (material == Material::PulseCell) {
        const auto fuel = state_a(x, y);
        const auto cooldown = state_b(x, y);
        if (inhibited())
            return cooldown != 0U ? write_kernel_cell(x, y, material, fuel, 0, effects) : false;
        if (cooldown != 0U) {
            if (!lifecycle_due) return wait_for_contact();
            return write_kernel_cell(x, y, material, fuel,
                static_cast<std::uint8_t>(cooldown - 1U), effects);
        }
        if (fuel == 0U) {
            const auto feed = feed_neighbour();
            if (!feed) return false;
            if (!contact_chemistry_due) return wait_for_contact();
            bool changed = write_kernel_cell(feed->first, feed->second,
                                             Material::NanoWaste, 0, 0, effects);
            return write_kernel_cell(x, y, material, 24, 0, effects) || changed;
        }
        if (!lifecycle_due) return wait_for_contact();
        // Receivers observe the short 24/23 phase, then apply their own local
        // inhibition/refractory checks. No second-ring read or neighbour write.
        // Every pulse consumes finite fuel, even into an unconnected terminal.
        return write_kernel_cell(x, y, material, static_cast<std::uint16_t>(fuel - 1U), 24, effects);
    }

    if (material == Material::GreyGoo) {
        auto energy = state_a(x, y);
        if (energy == 0U) return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
        const bool stop = inhibited();
        const auto age = static_cast<std::uint8_t>((state_b(x, y) + 1U) %
            static_cast<unsigned>(stop ? 2 : 6));
        if (age == 0U) {
            const std::uint16_t cost = stop ? 4U : 1U;
            if (energy <= cost)
                return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
            energy = static_cast<std::uint16_t>(energy - cost);
        }
        bool changed = write_kernel_cell(x, y, material, energy, age, effects);
        if (find_neighbour([](Material candidate, auto, auto) {
                return candidate == Material::Acid;
            }))
            return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
        if (hot_neighbour()) {
            if (!contact_chemistry_due) return changed;
            return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
        }
        if (!stop && energy >= 2U) {
            const auto target = find_neighbour([](Material candidate, auto, auto) {
                return candidate == Material::Plant || candidate == Material::Fungus ||
                    candidate == Material::Seed || is_timber(candidate) ||
                    candidate == Material::Resin || candidate == Material::CuredResin ||
                    candidate == Material::NanoFeed;
            });
            // Goo holds on to what it is eating instead of running off it.
            if (target && !contact_chemistry_due) return changed;
            if (target) {
                // Every bite costs one unit and shares the rest: reach is finite.
                const auto pool = static_cast<std::uint16_t>(energy - 1U);
                // A thick door leaves the parent boxed in by its own spent cells.
                // Send the larger share ahead rather than stranding half behind.
                const auto child = static_cast<std::uint16_t>((pool * 7U + 7U) / 8U);
                if (!write_kernel_cell(target->first, target->second, material, child, 0, effects))
                    return changed;
                (void)write_kernel_cell(x, y, material, static_cast<std::uint16_t>(pool - child), 0, effects);
                return true;
            }
        }
        return flow_as_yielding_liquid(312U) || changed;
    }
    return false;
}
