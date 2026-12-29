// MATERIAL-RENAISSANCE-001: bounded material-level life.
// Included inside World::update_rule_kernel's switch. All reads and writes stay
// in the source's Moore neighbourhood; there are no plant/critter objects.
// a is an irreversible budget (growth or life), b is compact local morphology.
// Independently implemented behavioral inspiration: Xenocean, pinned in docs.
case RuleKernel::LivingPlant: {
    const auto budget = static_cast<std::uint8_t>(state_a(x, y));
    const auto morphology = state_b(x, y);
    // Mature cells may sleep; a newly visible local hazard wakes their block.
    // b is morphology, never the legacy Combustible burn countdown.
    bool hot = false, poisoned = false;
    for (const auto offset : kMooreNeighbours) {
        const auto candidate = cursor.visible(x + offset.x, y + offset.y);
        hot = hot || is_hot(candidate);
        poisoned = poisoned || candidate == Material::Acid || candidate == Material::ToxicSludge;
    }
    if (hot || poisoned) {
        if (!contact_chemistry_due) {
            keep_cell_active(x, y, effects);
            return false;
        }
        return write_kernel_cell(x, y, hot ? Material::Fire : Material::NanoWaste,
                                 hot ? 24U : 0U, 0U, effects);
    }
    if (budget == 0U) return false;
    // Vine, kelp, creeper and climber wait: a blocked or dry tip sleeps with its
    // energy until a neighbour changes. Coral sets hard when it cannot grow, and
    // unfed mycelium starves slowly.
    const bool patient = material != Material::LumenCoral &&
                         material != Material::Mycelium;
    const bool held = find_neighbour([](Material candidate, auto, auto) {
        return candidate == Material::InhibitorCell;
    }).has_value();
    if (patient && held) return false;
    if (!patient && !contact_chemistry_due) {
        keep_cell_active(x, y, effects);
        return false;
    }
    if (held) {
        // Inhibition consumes the attempted growth budget rather than creating
        // an immortal busy cell; removing inhibition cannot mint new energy.
        return write_kernel_cell(x, y, material, static_cast<std::uint8_t>(budget - 1U), morphology, effects);
    }

    const auto phase = static_cast<std::uint8_t>(morphology & 31U);
    const int heading = (morphology & 128U) != 0U ? -1 : 1;
    const auto next_phase = static_cast<std::uint8_t>((phase + 1U) & 31U);
    const auto stamp = [&](int facing, std::uint8_t stage, bool accent = false) {
        return static_cast<std::uint8_t>((facing < 0 ? 128U : 0U) |
                                        (accent ? 64U : 0U) | stage);
    };
    // Mycelium buds spend a transferred eight-unit budget on a short stalk,
    // two cap pixels and one daughter spore. Bit 6 marks this local fruiting
    // phase only while energy remains; exhausted accents are ordinary sleepers.
    if (material == Material::Mycelium && (morphology & 64U) != 0U) {
        const int dx = phase < 2U ? 0 : phase == 2U ? -heading : phase == 3U ? heading : 0;
        const int dy = phase < 2U || phase >= 4U ? -1 : 0;
        const auto tx = x + dx, ty = y + dy;
        const bool spore = phase >= 4U;
        const bool cap = phase == 2U || phase == 3U;
        if (cursor.visible(tx, ty) == Material::Empty) {
            const auto remaining = static_cast<std::uint8_t>(budget - 1U);
            if (write_kernel_cell(tx, ty, spore ? Material::LivingSpore : material,
                    cap ? std::uint8_t{0} : remaining,
                    spore ? std::uint8_t{5} : stamp(heading, next_phase, true), effects)) {
                (void)write_kernel_cell(x, y, material, cap ? remaining : std::uint8_t{0},
                                       stamp(heading, next_phase, true), effects);
                return true;
            }
        }
        // A blocked fruit progresses through its finite shape budget; no
        // lookup or successful placement can grow across the obstruction.
        return write_kernel_cell(x, y, material, static_cast<std::uint8_t>(budget - 1U),
                                 stamp(heading, next_phase, true), effects);
    }
    const auto is_support = [](Material candidate) {
        const auto state = MaterialRules::descriptor(candidate).state;
        return state == MaterialState::Solid || state == MaterialState::Powder;
    };
    // Only these three bounded candidates are attempted; no global path search.
    // The creeper alone has a fourth: one step down the edge it is standing on.
    std::array<std::pair<int, int>, 3> candidates{{{0, -1}, {heading, -1}, {-heading, -1}}};
    const bool creeping = material == Material::ShoreCreeper && !(phase % 8U == 6U && budget > 2U);
    bool resource_ready = true;
    bool lateral_accent = false;
    bool fruit_body = false;
    bool branch = false;
    switch (material) {
        case Material::BranchVine:
            candidates = {{{phase % 3U == 0U ? 0 : heading, -1},
                           {0, -1}, {-heading, -1}}};
            branch = phase % 6U == 0U && budget >= 12U;
            break;
        case Material::TideKelp: {
            resource_ready = find_neighbour([](Material candidate, auto, auto) {
                return candidate == Material::Water || candidate == Material::Brine ||
                       candidate == Material::TideKelp;
            }).has_value();
            const int bend = ((phase / 4U) & 1U) != 0U ? -heading : heading;
            lateral_accent = phase % 6U == 4U && budget > 2U;
            candidates = lateral_accent
                ? std::array<std::pair<int,int>,3>{{{bend,0},{-bend,0},{0,-1}}}
                : std::array<std::pair<int,int>,3>{{{phase % 3U == 0U ? bend : 0,-1},
                                                   {bend,-1},{-bend,-1}}};
            break;
        }
        case Material::ShoreCreeper:
            lateral_accent = phase % 8U == 6U && budget > 2U;
            candidates = lateral_accent
                ? std::array<std::pair<int,int>,3>{{{0,-1},{heading,-1},{-heading,-1}}}
                : std::array<std::pair<int,int>,3>{{{heading,0},{heading,-1},{-heading,0}}};
            break;
        case Material::BloomClimber:
            // A wall/trellis side or basal substrate is a local attachment cue.
            resource_ready = is_support(cursor.visible(x - 1, y)) ||
                             is_support(cursor.visible(x + 1, y)) ||
                             is_support(cursor.visible(x, y + 1));
            lateral_accent = phase % 7U == 5U && budget > 2U;
            candidates = lateral_accent
                ? std::array<std::pair<int,int>,3>{{{heading,0},{-heading,0},{0,-1}}}
                : std::array<std::pair<int,int>,3>{{{0,-1},{heading,-1},{-heading,-1}}};
            break;
        case Material::LumenCoral:
            candidates = {{{phase % 4U < 2U ? heading : -heading,-1},
                           {0,-1},{heading,0}}};
            branch = phase % 8U == 0U && budget >= 16U;
            break;
        case Material::Mycelium:
            resource_ready = find_neighbour([&](Material candidate, auto, auto) {
                return is_timber(candidate) || candidate == Material::Sand ||
                       candidate == Material::PackedEarth || candidate == Material::RichLoam || candidate == Material::NanoWaste ||
                       candidate == Material::Ash || candidate == Material::Mycelium;
            }).has_value();
            fruit_body = phase % 7U == 5U && budget >= 10U;
            candidates = fruit_body
                ? std::array<std::pair<int,int>,3>{{{0,-1},{heading,-1},{-heading,-1}}}
                : std::array<std::pair<int,int>,3>{{{heading,0},{heading,1},{-heading,0}}};
            branch = !fruit_body && phase % 5U == 0U && budget >= 10U;
            break;
        default:
            return false;
    }

    if (resource_ready) for (std::size_t option = 0; option < (creeping ? 4U : 3U); ++option) {
        // Down comes after ahead and up, but before turning back.
        const bool down = creeping && option == 2U;
        const auto [dx, dy] = down ? std::pair{heading, 1} : candidates[std::min<std::size_t>(option, 2U)];
        const auto target_x = x + dx, target_y = y + dy;
        if (cursor.visible(target_x, target_y) != Material::Empty) continue;
        if (down) {
            if (cursor.visible(target_x, y) != Material::Empty || !is_support(cursor.visible(x, y + 1))) continue;
        } else if (creeping) {
            if (!is_support(cursor.visible(target_x, y + 1))) continue;
            // A liquid obstacle is not a stair. Reverse along the substrate
            // instead of leaving the shoreline for an unsupported upper tip.
            if (dy < 0 && !is_support(cursor.visible(target_x, y))) continue;
        }
        const int child_heading = material == Material::ShoreCreeper && !lateral_accent && dx != 0
            ? dx : heading;
        const auto remaining = static_cast<std::uint8_t>(budget - 1U);
        const auto child_budget = fruit_body ? std::uint8_t{8}
            : lateral_accent ? std::uint8_t{0}
            : branch ? static_cast<std::uint8_t>((remaining * 2U) / 3U) : remaining;
        const auto parent_budget = static_cast<std::uint8_t>(remaining - child_budget);
        // Child admission precedes debit. All target writes use mask-visible
        // Empty authority; no liquid is overwritten or converted by growth.
        if (patient && !contact_chemistry_due) {
            keep_cell_active(x, y, effects);
            return false;
        }
        if (!write_kernel_cell(target_x, target_y,
                material, child_budget,
                fruit_body ? stamp(heading, 0U, true)
                           : stamp(child_heading, next_phase, lateral_accent || child_budget == 0U),
                effects)) continue;
        (void)write_kernel_cell(x, y, material, parent_budget,
                               stamp(branch ? -heading : heading, next_phase), effects);
        return true;
    }
    if (patient) return false;
    if (material == Material::Mycelium && !resource_ready &&
        (deterministic_random(x, y, 814U) & 7U) != 0U) {
        keep_cell_active(x, y, effects);
        return false;
    }
    // Blocked/dry growth also terminates. This monotone budget prevents hidden
    // work after a specimen has exhausted its local opportunities.
    return write_kernel_cell(x, y, material, static_cast<std::uint8_t>(budget - 1U),
                             stamp(heading, phase, budget == 1U), effects);
}

case RuleKernel::LivingSpore: {
    auto budget = static_cast<std::uint8_t>(state_a(x, y));
    auto metadata = state_b(x, y);
    if (budget == 0U) {
        return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
    }
    if (contact_chemistry_due && find_neighbour([](Material candidate, auto, auto) {
            return is_hot(candidate) || candidate == Material::Acid;
        })) {
        return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
    }
    const auto support = cursor.visible(x, y + 1);
    const bool fertile = support == Material::Sand || support == Material::PackedEarth ||
                         support == Material::RichLoam ||
                         support == Material::Ash || support == Material::NanoFeed ||
                         support == Material::Mycelium || is_timber(support);
    if (fertile && contact_chemistry_due) {
        auto genotype = static_cast<std::uint8_t>(metadata & 7U);
        if (genotype > 5U) genotype = 0U;
        if (genotype == 0U) {
            if (support == Material::Ash || support == Material::Mycelium || is_timber(support))
                genotype = 5U;
            else if (find_neighbour([](Material candidate, auto, auto) {
                        return candidate == Material::Water || candidate == Material::Brine;
                    })) genotype = 1U;
            else if (support == Material::NanoFeed) genotype = 4U;
            else genotype = deterministic_random(x, y, 812U) % 2U == 0U ? 0U : 2U;
        }
        if (support == Material::NanoFeed)
            (void)write_kernel_cell(x, y + 1, Material::NanoWaste, 0, 0, effects);
        const auto plant = static_cast<Material>(static_cast<std::uint8_t>(Material::BranchVine) + genotype);
        const auto facing = static_cast<std::uint8_t>(
            (deterministic_random(x, y, 813U) & 1U) != 0U ? 128U : 0U);
        return write_kernel_cell(x, y, plant, static_cast<std::uint8_t>(budget - 1U), facing, effects);
    }
    // This age divider travels with the spore. A moving cell cannot evade
    // lifetime expiry by repeatedly landing on a different coordinate phase.
    auto age = static_cast<std::uint8_t>((metadata >> 3U) + 1U);
    if (age >= 8U) {
        age = 0U;
        --budget;
    }
    metadata = static_cast<std::uint8_t>((age << 3U) | (metadata & 7U));
    bool changed = write_kernel_cell(x, y, material, budget, metadata, effects);
    if (fertile) return changed; // preserve a supported germination opportunity.
    if (try_move(material, x, y, x, y + 1, false, effects)) return true;
    if (try_move(material, x, y, x + direction, y + 1, false, effects)) return true;
    return try_move(material, x, y, x - direction, y + 1, false, effects) || changed;
}

case RuleKernel::LivingCritter: {
    auto life = static_cast<std::uint8_t>(state_a(x, y));
    auto behavior = state_b(x, y);
    if (life == 0U) return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);
    // Both movement and aging use this due lane. Waiting cells do not move,
    // hence every living critter loses life within at most eight selected ticks.
    if (!slow_lifecycle_due) {
        keep_cell_active(x, y, effects);
        return false;
    }
    --life;
    if (life == 0U || find_neighbour([](Material candidate, auto, auto) {
            return is_hot(candidate) || candidate == Material::Acid ||
                   candidate == Material::ToxicSludge;
        })) return write_kernel_cell(x, y, Material::NanoWaste, 0, 0, effects);

    const int heading = (behavior & 1U) != 0U ? -1 : 1;
    const auto edible_plant = [](Material candidate) {
        return candidate == Material::Plant || candidate == Material::Fungus ||
               (candidate >= Material::BranchVine && candidate <= Material::Mycelium);
    };
    const auto start = deterministic_random(x, y, 820U);
    if (material == Material::Bloomboing) {
        auto cooldown = static_cast<std::uint8_t>((behavior >> 2U) & 15U);
        const bool carrying = (behavior & 2U) != 0U;
        if (cooldown != 0U) --cooldown;
        behavior = static_cast<std::uint8_t>((behavior & 3U) | (cooldown << 2U));
        if (carrying && cooldown == 0U && life > 8U) {
            bool given = false;
            for (std::size_t step = 0; step < kMooreNeighbours.size() && !given; ++step) {
                // Pollination first: a flower that has run out of energy blooms on.
                const auto [tx, ty] = neighbour(start + step);
                if (cursor.visible(tx, ty) != Material::BloomClimber || state_a(tx, ty) != 0U) continue;
                if (!write_kernel_cell(tx, ty, Material::BloomClimber, 40U, state_b(tx, ty), effects)) continue;
                life = static_cast<std::uint8_t>(life - 8U);
                behavior = static_cast<std::uint8_t>((behavior & 1U) | (8U << 2U));
                given = true;
            }
            for (std::size_t step = 0; step < kMooreNeighbours.size() && !given; ++step) {
                const auto [tx, ty] = neighbour(start + step);
                if (cursor.visible(tx, ty) != Material::Empty) continue;
                if (write_kernel_cell(tx, ty, Material::LivingSpore, 8U, 3U, effects)) {
                    // Pollen energy was removed from a live flower at collection;
                    // delivery also spends nonrenewable pollinator lifespan.
                    life = static_cast<std::uint8_t>(life - 8U);
                    behavior = static_cast<std::uint8_t>((behavior & 1U) | (8U << 2U));
                    break;
                }
            }
        } else if (!carrying && cooldown == 0U) {
            for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
                const auto [tx, ty] = neighbour(start + step);
                if (cursor.visible(tx, ty) != Material::BloomClimber || state_a(tx, ty) < 8U)
                    continue;
                const auto energy = state_a(tx, ty);
                if (write_kernel_cell(tx, ty, Material::BloomClimber,
                                      static_cast<std::uint8_t>(energy - 8U), state_b(tx, ty), effects)) {
                    // Carry for one step. A four-step flight regularly escapes the
                    // entire flower head and spends pollen on bare brick.
                    behavior = static_cast<std::uint8_t>((behavior & 1U) | 2U | (1U << 2U));
                    break;
                }
            }
        }
    } else {
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [tx, ty] = neighbour(start + step);
            const auto target = cursor.visible(tx, ty);
            const bool graze = material == Material::Nibblebyte && edible_plant(target);
            const bool prey = material == Material::Coilviper &&
                              (target == Material::Nibblebyte || target == Material::Mite);
            const bool recycle = material == Material::Lanternsnail && life > 8U &&
                                 (target == Material::NanoWaste || target == Material::Ash ||
                                  target == Material::Dust);
            if (!graze && !prey && !recycle) continue;
            if (recycle) life = static_cast<std::uint8_t>(life - 8U);
            // Consumption is a bounded two-cell transformation. Life never
            // replenishes, no cell reproduces and no Water is a food target.
            if (!write_kernel_cell(tx, ty, material, life, behavior, effects)) continue;
            const auto residue = recycle ? Material::NanoFeed : Material::NanoWaste;
            const auto& residue_definition = MaterialRules::descriptor(residue);
            (void)write_kernel_cell(x, y, residue, residue_definition.initial_state_a,
                                    residue_definition.initial_state_b, effects);
            return true;
        }
    }

    bool changed = write_kernel_cell(x, y, material, life, behavior, effects);
    if (material == Material::Bloomboing) {
        const auto dy = (deterministic_random(x, y, 821U) & 3U) == 0U ? 1 : -1;
        if (try_move(material, x, y, x + heading, y + dy, false, effects)) return true;
        if (try_move(material, x, y, x + heading, y, false, effects)) return true;
        if (try_move(material, x, y, x, y + dy, false, effects)) return true;
    } else {
        if (try_move(material, x, y, x, y + 1, false, effects)) return true;
        if (try_move(material, x, y, x + heading, y, false, effects)) return true;
        if (try_move(material, x, y, x + heading, y - 1, false, effects)) return true;
    }
    behavior = static_cast<std::uint8_t>(behavior ^ 1U);
    return write_kernel_cell(x, y, material, life, behavior, effects) || changed;
}
