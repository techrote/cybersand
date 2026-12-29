// Shared stage-one pair chemistry. Included unchanged in the general rule
// dispatcher and its ordinary entry point; ordering and quantity tags are common.
    if (contact_chemistry_due && MaterialRules::has_pair_reactions(material)) {
        const auto start = deterministic_random(x, y, 200U);
        const auto probability_roll = deterministic_random(x, y, 201U);
        for (std::size_t step = 0; step < kMooreNeighbours.size(); ++step) {
            const auto [target_x, target_y] = neighbour(start + step);
            const auto target = cursor.visible(target_x, target_y);
            if (!may_pair_react(material, target)) continue;
            // These solids run only to offer Water; every other partner still acts
            // from its own side, once.
            if (kWaterReactiveSolid[static_cast<std::uint16_t>(material)] && target != Material::Water) continue;
            // ENDAMPEN quench belongs before the existing quantity-accounted pair write.
            if ((is_hot(material) && absorption_quenched(target, target_x, target_y)) ||
                (is_hot(target) && absorption_quenched(material, x, y))) continue;
            const auto reaction =
                material_audition_pair_reaction(material, target, probability_roll);
            if (!reaction.has_value()) continue;
            // Steam that meets something cold gives back the Water it carries. Dry Steam has none.
            const auto condenses = [&](Material was, std::int64_t at_x, std::int64_t at_y, Material product) {
                return was == Material::Steam && product == Material::Water ? carried_water(at_x, at_y)
                                                                           : config_.water_experiment_policy.maximum();
            };
            const auto source_water = condenses(material, x, y, reaction->source_product);
            const auto target_water = condenses(target, target_x, target_y, reaction->target_product);
            if (source_water == 0U || target_water == 0U) continue;
            // Steam made where no water stood is charged by its partner, if that one gave up water.
            const auto steam_state = [&](Material was, Material partner, Material partner_product, std::uint8_t ordinary) {
                return material_lifecycle::holds_water(was) ? ordinary : material_lifecycle::holds_water(partner) &&
                    !material_lifecycle::holds_water(partner_product) ? std::uint8_t{255} : material_lifecycle::kDrySteam;
            };
            const auto& source_definition =
                MaterialRules::descriptor(reaction->source_product);
            const auto& target_definition =
                MaterialRules::descriptor(reaction->target_product);
            const auto source_state_b = reaction->source_product == Material::Steam
                ? steam_state(material, target, reaction->target_product, source_definition.initial_state_b)
                : source_definition.initial_state_b;
            const auto target_state_b = reaction->target_product == Material::Steam
                ? steam_state(target, material, reaction->source_product, target_definition.initial_state_b)
                : target_definition.initial_state_b;
            const auto source_state_a = reaction->source_product == Material::Water
                ? source_water
                : static_cast<std::uint16_t>(source_definition.initial_state_a);
            const auto target_state_a = reaction->target_product == Material::Water
                ? target_water
                : static_cast<std::uint16_t>(target_definition.initial_state_a);
            // Bulk Water that only wets a solid keeps the mass it already holds. It is
            // then neither a product nor a quantity event, so the ledger still closes.
            const bool only_wets = kWaterReactiveSolid[static_cast<std::uint16_t>(material)] &&
                                   reaction->target_product == Material::Water;
            bool changed = only_wets ? false : write_cell(
                target_x, target_y, reaction->target_product,
                target_state_a, target_state_b,
                effects, false, true, {QuantityKind::PairReaction, reaction->rule_index});
            changed = write_cell(
                          x, y, reaction->source_product,
                          source_state_a,
                          source_state_b, effects, false, true,
                          {QuantityKind::PairReaction, reaction->rule_index}) ||
                      changed;
            if (!only_wets) record_quantity_pair_event(reaction->rule_index, effects);
            return changed;
        }
    }

