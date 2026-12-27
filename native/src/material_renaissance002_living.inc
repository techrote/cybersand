// MATERIAL-RENAISSANCE-002 experimental living / programmable matter.
// Included in the native World kernel switch. Every read/write stays in the
// source Moore neighbourhood. No auxiliary owner, cell storage or allocation.
case RuleKernel::LivingLaboratory: {
    const auto wait = [&]() {
        keep_cell_active(x, y, effects);
        return false;
    };
    const bool inhibited = find_neighbour([](Material other, auto, auto) {
        return other == Material::InhibitorCell;
    }).has_value();
    const bool hot = find_neighbour([](Material other, auto, auto) {
        // Spark is a deliberate signal input, not a destructive contact here.
        return other == Material::Fire || other == Material::Lava ||
               other == Material::MoltenGlass;
    }).has_value();
    const bool acid = find_neighbour([](Material other, auto, auto) {
        return other == Material::Acid || other == Material::ToxicSludge;
    }).has_value();
    if (hot || acid) {
        if (!contact_chemistry_due) return wait();
        return write_kernel_cell(x, y, hot ? Material::Ash : Material::NanoWaste,
                                 0, 0, effects);
    }

    if (material == Material::MemoryMesh) {
        const auto pulse = state_a(x, y);
        const auto memory = state_b(x, y);
        if (inhibited) {
            if (pulse == 0U && memory == 0U) return false;
            if (!lifecycle_due) return wait();
            return write_kernel_cell(x, y, material, 0, 0, effects);
        }
        if (pulse != 0U) {
            if (!lifecycle_due) return wait();
            // Receivers observe this phase through their own ordinary signal
            // predicate. Never directly excite Synaptech: its own inhibition,
            // refractory and lifecycle contract must remain the authority.
            return write_kernel_cell(x, y, material,
                static_cast<std::uint16_t>(pulse - 1U), 128U, effects);
        }
        // Permanent compact memory makes every cell a one-shot conductor until
        // an owner-applied local Inhibitor erases it. A loop cannot self-rearm.
        if ((memory & 128U) != 0U) return false;
        const bool incoming = find_neighbour([&](Material other, auto nx, auto ny) {
            return other == Material::Spark ||
                (other == Material::MemoryMesh && state_a(nx, ny) >= 2U) ||
                (other == Material::Synaptech && state_a(nx, ny) != 0U) ||
                (other == Material::PulseCell && state_b(nx, ny) >= 23U) ||
                expansion::appended_signal(other, state_a(nx, ny), state_b(nx, ny)) ||
                ((other == Material::Metal || other == Material::ConductiveGranules) &&
                    state_b(nx, ny) != 0U);
        }).has_value();
        if (!incoming) return false;
        if (!lifecycle_due) return wait();
        return write_kernel_cell(x, y, material, 4U, 128U, effects);
    }

    if (material == Material::EdgeWeaver) {
        if (inhibited) return false;
        auto budget = state_a(x, y);
        const auto bearing = static_cast<unsigned>(state_b(x, y) & 7U);
        if (budget == 0U) {
            const auto feed = find_neighbour([](Material other, auto, auto) {
                return other == Material::NanoFeed;
            });
            if (!feed) return false;
            if (!contact_chemistry_due) return wait();
            const bool changed = write_kernel_cell(feed->first, feed->second,
                                                   Material::NanoWaste, 0, 0, effects);
            return write_kernel_cell(x, y, material, 64U,
                                      static_cast<std::uint8_t>(bearing), effects) || changed;
        }
        // Existing unrecorded mesh beside a tip is an optional local gate.
        // The tip waits without spending resource until that mesh sees a pulse.
        const bool waiting_gate = find_neighbour([&](Material other, auto nx, auto ny) {
            return other == Material::MemoryMesh && (state_b(nx, ny) & 128U) == 0U;
        }).has_value();
        if (waiting_gate) return false;

        constexpr std::array<RelativeCell, 8> compass{{
            {1, 0}, {1, 1}, {0, 1}, {-1, 1},
            {-1, 0}, {-1, -1}, {0, -1}, {1, -1}}};
        constexpr std::array<unsigned, 8> turns{{0, 1, 7, 2, 6, 3, 5, 4}};
        const auto substrate = [](Material other) {
            // Never follow our own deposited Scar Tissue, living growth or
            // conduits; that would make an open-air replication substrate.
            return (static_cast<unsigned>(other) <= 131U ||
                    other == Material::CuredResin) &&
                   MaterialRules::is_hard_surface(other);
        };
        for (const auto turn : turns) {
            const auto next = (bearing + turn) & 7U;
            const auto delta = compass[next];
            const auto nx = x + delta.x, ny = y + delta.y;
            if (cursor.visible(nx, ny) != Material::Empty) continue;
            bool supported = false;
            // A candidate must touch an old hard surface on one cardinal face.
            // Only source-neighbour evidence is used: no second-ring reads.
            for (const auto anchor : kMooreNeighbours) {
                if (std::abs(static_cast<int>(anchor.x) - delta.x) +
                    std::abs(static_cast<int>(anchor.y) - delta.y) == 1 &&
                    substrate(cursor.visible(x + anchor.x, y + anchor.y))) {
                    supported = true;
                    break;
                }
            }
            if (!supported) continue;
            if (!contact_chemistry_due) return wait();
            // count(Scar Tissue + tip) + sum(tip budget) is conserved here.
            if (!write_kernel_cell(nx, ny, material,
                    static_cast<std::uint16_t>(budget - 1U),
                    static_cast<std::uint8_t>(next), effects)) return false;
            (void)write_kernel_cell(x, y, Material::ScarTissue, 0, 0, effects);
            return true;
        }
        return false; // No legal boundary extension: sleep until a real edit.
    }

    if (material == Material::NutrientVein) {
        if (inhibited) return false;
        const auto resource = state_a(x, y);
        const auto route = state_b(x, y);
        constexpr std::array<RelativeCell, 4> pipe{{{1, 0}, {0, 1}, {-1, 0}, {0, -1}}};
        if (resource == 0U) {
            const auto feed = find_neighbour([](Material other, auto, auto) {
                return other == Material::NanoFeed;
            });
            if (!feed) return false;
            if (!contact_chemistry_due) return wait();
            // Pick the first connected direction away from the input pellet.
            // b bit 7 marks an incoming packet; low two bits are its bearing.
            const auto dx = x - feed->first, dy = y - feed->second;
            unsigned heading = dx != 0 ? (dx > 0 ? 0U : 2U) : (dy > 0 ? 1U : 3U);
            constexpr std::array<unsigned, 4> turns{{0, 1, 3, 2}};
            for (auto turn : turns) {
                const auto candidate = (heading + turn) & 3U;
                if (cursor.visible(x + pipe[candidate].x, y + pipe[candidate].y) == material) {
                    heading = candidate;
                    break;
                }
            }
            const bool changed = write_kernel_cell(feed->first, feed->second,
                                                   Material::NanoWaste, 0, 0, effects);
            return write_kernel_cell(x, y, material, 96U,
                static_cast<std::uint8_t>(128U | heading), effects) || changed;
        }
        if (resource == 1U) {
            if (!contact_chemistry_due) return wait();
            // Dissipate the final unusable unit so an empty conduit can accept
            // another packet; closed-loop remnants cannot become permanent plugs.
            return write_kernel_cell(x, y, material, 0U, route, effects);
        }
        // Resource may restart an exhausted existing growth cell. The transfer
        // is paid exactly and cannot restore more potential than the vein loses.
        const auto recipient = find_neighbour([&](Material other, auto nx, auto ny) {
            return (other == Material::Branchite || other == Material::EdgeWeaver ||
                    (other >= Material::BranchVine && other <= Material::Mycelium)) &&
                   state_a(nx, ny) == 0U;
        });
        if (recipient) {
            if (!contact_chemistry_due) return wait();
            const auto donation = static_cast<std::uint16_t>(std::min<unsigned>(32U, resource - 1U));
            const auto recipient_material = cursor.visible(recipient->first, recipient->second);
            if (!write_kernel_cell(recipient->first, recipient->second, recipient_material,
                    donation, state_b(recipient->first, recipient->second), effects)) return false;
            return write_kernel_cell(x, y, material,
                static_cast<std::uint16_t>(resource - donation - 1U), route, effects);
        }

        const auto heading = static_cast<unsigned>(route & 3U);
        constexpr std::array<unsigned, 3> turns{{0, 1, 3}};
        for (const auto turn : turns) {
            const auto next = (heading + turn) & 3U;
            const auto nx = x + pipe[next].x, ny = y + pipe[next].y;
            if (cursor.visible(nx, ny) != material || state_a(nx, ny) != 0U) continue;
            if (!contact_chemistry_due) return wait();
            // A packet spends one unit per hop. Reverse travel is excluded;
            // loops can circulate only until that finite resource is exhausted.
            const auto toll = deterministic_random(x, y, 855U) %
                4U == 0U ? 1U : 0U;
            if (!write_kernel_cell(nx, ny, material,
                    static_cast<std::uint16_t>(resource - toll),
                    static_cast<std::uint8_t>(128U | next), effects)) return false;
            (void)write_kernel_cell(x, y, material, 0U, route, effects);
            return true;
        }
        return false; // Occupied/dead-end packet sleeps; neighbor writes wake it.
    }
    return false;
}
