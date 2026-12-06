// Shared rule prelude and stage-one chemistry; no biological or physical law
// is copied into a separate implementation. Both dispatchers use these bytes.
    if (pressure_ != nullptr && source_material != Material::Water &&
        MaterialRules::descriptor(source_material).state == MaterialState::Liquid) {
        auto& work = effects != nullptr && effects->pressure_work != nullptr
            ? *effects->pressure_work : pressure_->optimization;
        ++work.other_liquid_calls;
    }

    const auto material = source_material;
    const auto direction = kernel == RuleKernel::Megaflora ? 1 : deterministic_direction(x, y);
    const auto neighbour = [this, x, y](std::size_t index) {
        const auto offset = kMooreNeighbours[index % kMooreNeighbours.size()];
        return std::pair{x + offset.x, y + offset.y};
    };
    const auto find_neighbour = [this, x, y, &cursor](auto predicate)
        -> std::optional<std::pair<std::int64_t, std::int64_t>> {
        for (const auto offset : kMooreNeighbours) {
            const auto target_x = x + offset.x;
            const auto target_y = y + offset.y;
            if (predicate(cursor.visible(target_x, target_y), target_x, target_y)) {
                return std::pair{target_x, target_y};
            }
        }
        return std::nullopt;
    };
    // Transport remains full-rate, while secondary work occupies spatially
    // staggered temporal lanes. Pending compact pairs and Ice contacts retain
    // a wake deadline; a short-lived contact may intentionally be missed.
    // Stable phases avoid whole material fields pulsing in lockstep.
    const auto temporal_lane_due = [this, x, y](std::uint64_t period,
                                                 std::uint32_t stream) {
        return tick_index_ % period == temporal_lane_phase(x, y, period, stream);
    };
    const bool contact_chemistry_due = temporal_lane_due(4U, 190U);
    const bool lifecycle_due = temporal_lane_due(2U, 191U);
    const bool thermal_change_due = temporal_lane_due(4U, 192U);
    const bool slow_lifecycle_due = temporal_lane_due(8U, 193U);
    const auto slow_interaction_due = [&temporal_lane_due](std::uint32_t stream) {
        return temporal_lane_due(120U, stream);
    };
    const auto ignite = [this, effects, &cursor](std::int64_t target_x, std::int64_t target_y,
                                        std::uint8_t duration) {
        const auto target = cursor.visible(target_x, target_y);
        if (target == Material::Dust || target == Material::Seed) {
            return write_cell(target_x, target_y, Material::Fire, duration, 0, effects);
        }
        if (target == Material::Gunpowder) {
            return write_cell(target_x, target_y, Material::Fire, duration, 0, effects);
        }
        if (!is_combustible(target)) return false;
        const auto burn = std::max(state_b(target_x, target_y), duration);
        return write_cell(target_x, target_y, target, state_a(target_x, target_y), burn,
                          effects);
    };
    const auto fall_as_powder = [this, material, x, y, direction, effects]() {
        if (try_move(material, x, y, x, y + 1, true, effects)) return true;
        if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
        return try_move(material, x, y, x - direction, y + 1, true, effects);
    };
    const auto flow_as_yielding_liquid =
        [this, material, x, y, direction, effects](std::uint32_t random_stream) {
            if (try_move(material, x, y, x, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y + 1, true, effects)) return true;
            const auto viscosity = material_audition_effective_viscosity(material);
            const auto mobility = static_cast<std::uint16_t>(256U - viscosity);
            if (deterministic_random(x, y, random_stream) >= mobility) return false;
            if (!lateral_due(material,x,y,effects)) return false;
            if (try_lateral(material,x,y,direction,false,effects)) return true;
            if (config_.transport_policy.configured &&
                config_.transport_policy.horizontal_for(static_cast<std::uint8_t>(material)) == 1) return false;
            return try_lateral(material,x,y,-direction,false,effects);
        };

#include "world_pair_reaction.inc"

    const auto write_kernel_cell = [&](std::int64_t wx, std::int64_t wy, Material product,
        std::uint16_t a, std::uint8_t b, JobEffects* job) {
        return write_cell(wx, wy, product, a, b, job, false, false,
            {QuantityKind::KernelConversion, quantity_kernel_rule(kernel)});
    };

