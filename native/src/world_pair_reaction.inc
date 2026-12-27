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
            const auto& source_definition =
                MaterialRules::descriptor(reaction->source_product);
            const auto& target_definition =
                MaterialRules::descriptor(reaction->target_product);
            const auto source_state_a = reaction->source_product == Material::Water
                ? config_.water_experiment_policy.maximum()
                : static_cast<std::uint16_t>(source_definition.initial_state_a);
            const auto target_state_a = reaction->target_product == Material::Water
                ? config_.water_experiment_policy.maximum()
                : static_cast<std::uint16_t>(target_definition.initial_state_a);
            // Bulk Water that only wets a solid keeps the mass it already holds. It is
            // then neither a product nor a quantity event, so the ledger still closes.
            const bool only_wets = kWaterReactiveSolid[static_cast<std::uint16_t>(material)] &&
                                   reaction->target_product == Material::Water;
            bool changed = only_wets ? false : write_cell(
                target_x, target_y, reaction->target_product,
                target_state_a, target_definition.initial_state_b,
                effects, false, true, {QuantityKind::PairReaction, reaction->rule_index});
            changed = write_cell(
                          x, y, reaction->source_product,
                          source_state_a,
                          source_definition.initial_state_b, effects, false, true,
                          {QuantityKind::PairReaction, reaction->rule_index}) ||
                      changed;
            if (!only_wets) record_quantity_pair_event(reaction->rule_index, effects);
            return changed;
        }
    }

