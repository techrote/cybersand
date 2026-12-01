// MATERIAL-RENAISSANCE-002 Artistic Material Laboratory.
// Included in World::update_rule_kernel's switch. The experiments use the
// ordinary native cell owner, radius-one reads/writes and existing state bytes.
// No operation here creates, removes or replaces Water.
case RuleKernel::ArtisticMatter: {
    const auto heat_contact = [&]() {
        return find_neighbour([](Material candidate, auto, auto) {
            return is_hot(candidate);
        }).has_value();
    };
    const auto await_contact = [&]() {
        keep_cell_active(x, y, effects);
        return false;
    };

    if (material == Material::CrystalSolution) {
        // A seeded, finite precipitation front. One solution cell becomes one
        // QuartzCrystal cell; existing Quartz is not given an active kernel.
        // Newly deposited Quartz carries a facet heading in otherwise unused
        // state_b, consumed only by adjacent solution. Painted Quartz (b=0)
        // nucleates in any direction. This is a local stylisation, not a
        // chemical concentration or molecular mass model.
        constexpr std::array<RelativeCell, 4> facets{{
            {0, -1}, {1, 0}, {0, 1}, {-1, 0}}};
        unsigned crystal_neighbours = 0U;
        for (const auto offset : kMooreNeighbours)
            crystal_neighbours += static_cast<unsigned>(
                cursor.visible(x + offset.x, y + offset.y) == Material::QuartzCrystal);
        std::uint8_t selected_heading = 0U;
        std::uint16_t threshold = 0U;
        for (std::size_t i = 0; i < facets.size(); ++i) {
            const auto nx = x - facets[i].x;
            const auto ny = y - facets[i].y;
            if (cursor.visible(nx, ny) != Material::QuartzCrystal) continue;
            const auto heading = static_cast<std::uint8_t>(i + 1U);
            const auto parent_heading = state_b(nx, ny);
            const bool forward = parent_heading == 0U || parent_heading == heading;
            // A narrow advancing tip grows more readily than a crowded face.
            // Side branches are possible but substantially rarer.
            const auto chance = static_cast<std::uint16_t>(
                crystal_neighbours <= 2U ? (forward ? 112U : 10U) : 2U);
            if (chance > threshold) {
                threshold = chance;
                selected_heading = heading;
            }
        }
        const bool seeded = selected_heading != 0U && !heat_contact();
        if (seeded) {
            if (contact_chemistry_due && deterministic_random(x, y, 850U) < threshold)
                return write_kernel_cell(x, y, Material::QuartzCrystal,
                                         0, selected_heading, effects);
            // A real pending seeded contact must survive sparse dormancy.
            keep_cell_active(x, y, effects);
        }
        return flow_as_yielding_liquid(851U);
    }

    if (material == Material::WickFibre) {
        // Each pore holds at most one visible Oil cell-equivalent. Absorption
        // removes exactly one Oil cell; local transfer moves the held unit,
        // never copies it. Upward/diagonally upward transport is intentionally
        // directional and cannot circulate indefinitely in a level ring.
        const bool filled = state_a(x, y) != 0U;
        if (heat_contact()) {
            if (!contact_chemistry_due) return await_contact();
            return write_kernel_cell(x, y,
                filled ? Material::Fire : Material::Ash, filled ? 36U : 0U, 0, effects);
        }
        if (filled) {
            const std::array<RelativeCell, 3> upward{{
                {0, -1}, {static_cast<std::int8_t>(direction), -1},
                {static_cast<std::int8_t>(-direction), -1}}};
            for (const auto offset : upward) {
                const auto nx = x + offset.x;
                const auto ny = y + offset.y;
                if (cursor.visible(nx, ny) != material || state_a(nx, ny) != 0U) continue;
                if (!contact_chemistry_due) return await_contact();
                if (!write_kernel_cell(nx, ny, material, 1U, 0U, effects)) return false;
                return write_kernel_cell(x, y, material, 0U, 0U, effects);
            }
            return false; // Full terminal pores rest until a neighbour changes.
        }
        const auto oil = find_neighbour([](Material candidate, auto, auto) {
            return candidate == Material::Oil;
        });
        if (!oil) return false; // Dry fibres do not poll a distant reservoir.
        if (!contact_chemistry_due) return await_contact();
        if (!write_kernel_cell(oil->first, oil->second, Material::Empty, 0, 0, effects)) return false;
        return write_kernel_cell(x, y, material, 1, 0, effects);
    }

    if (material == Material::ReactiveFoam) {
        // Precharged foaming resin: a is finite expansion credit, b is the
        // travelling cure age. Creating a daughter spends one credit, and both
        // cells share the remainder and the same age. The total of expansion
        // credit + foam/aerogel population cannot increase without painting.
        const auto credit = state_a(x, y);
        const auto age = state_b(x, y);
        if (heat_contact()) {
            if (!contact_chemistry_due) return await_contact();
            return write_kernel_cell(x, y, Material::Ash, 0, 0, effects);
        }
        const bool water_contact = find_neighbour([](Material candidate, auto, auto) {
            return candidate == Material::Water;
        }).has_value();
        const auto next_age = static_cast<std::uint16_t>(age) + (water_contact ? 4U : 1U);
        if (credit == 0U || next_age >= 96U)
            return write_kernel_cell(x, y, Material::Aerogel, 0, 0, effects);
        if (contact_chemistry_due) {
            const auto start = deterministic_random(x, y, 852U);
            for (std::size_t attempt = 0; attempt < kMooreNeighbours.size(); ++attempt) {
                const auto [nx, ny] = neighbour(start + attempt);
                if (cursor.visible(nx, ny) != Material::Empty) continue;
                const auto parent_credit = static_cast<std::uint16_t>((credit - 1U) / 2U);
                const auto child_credit = static_cast<std::uint16_t>(credit - 1U - parent_credit);
                if (!write_kernel_cell(nx, ny, material, child_credit,
                                       static_cast<std::uint8_t>(next_age), effects)) continue;
                return write_kernel_cell(x, y, material, parent_credit,
                                         static_cast<std::uint8_t>(next_age), effects);
            }
        }
        // A blocked pocket still cures; movement or failed growth cannot reset
        // the clock. Cured Aerogel then uses its existing sorption/fire rules.
        return write_kernel_cell(x, y, material, credit,
                                 static_cast<std::uint8_t>(next_age), effects);
    }
    return false;
}
