// Shared rule prelude and stage-one chemistry; no biological or physical law
// is copied into a separate implementation. Both dispatchers use these bytes.
    if (pressure_ != nullptr && source_material != Material::Water &&
        MaterialRules::descriptor(source_material).state == MaterialState::Liquid) {
        auto& work = effects != nullptr && effects->pressure_work != nullptr
            ? *effects->pressure_work : pressure_->optimization;
        ++work.other_liquid_calls;
    }

    const auto material = source_material;
    const auto direction = deterministic_direction(x, y);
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
    // True when a cell is damp enough that its row's quench refuses ignition.
    const auto absorption_quenched = [this](Material target, std::int64_t tx, std::int64_t ty) {
        if (!sand_wetting_enabled_ || !absorbs_anything(target)) return false;
        const auto a = state_a(tx, ty);
        const auto* p = absorption_profile_for_slot(target, absorption_slot(a));
        return absorption_mechanism_on(p, absorption_mechanisms_, kAbsorbQuench) &&
               absorption_wetness(a) >= p->quench_threshold;
    };
    const auto ignite = [this, effects, &cursor, &absorption_quenched](std::int64_t target_x, std::int64_t target_y,
                                        std::uint8_t duration) {
        const auto target = cursor.visible(target_x, target_y);
        if (absorption_quenched(target, target_x, target_y)) return false;
        if (target == Material::Dust || target == Material::Seed) {
            return write_cell(target_x, target_y, Material::Fire, duration, 0, effects);
        }
        if (target == Material::Gunpowder) {
            return write_cell(target_x, target_y, Material::Fire, duration, 0, effects);
        }
        if (!is_combustible(target)) return false;
        // A cell burns once, for as long as its own material lasts.
        if (state_b(target_x, target_y) != 0U) return false;
        return write_cell(target_x, target_y, target, state_a(target_x, target_y),
                          material_lifecycle::fuel_profile(target).burn, effects);
    };
    // Fire passed on by a flame, a spark or a burning neighbour. Doused fuel has to
    // dry first: every offer it refuses costs it one unit of damp, so nothing ticks
    // while it waits.
    const auto offer_fire = [this, effects, &ignite, &cursor](std::int64_t target_x, std::int64_t target_y,
                                                              std::uint8_t loose_duration, bool strong = false) {
        const auto target = cursor.visible(target_x, target_y);
        if (!is_combustible(target)) return ignite(target_x, target_y, loose_duration);
        const auto damp = state_a(target_x, target_y);
        const auto offer = material_lifecycle::offer_fire(target, damp, state_b(target_x, target_y),
            deterministic_random(target_x, target_y, 13U), strong);
        if (offer.dries)
            (void)write_cell(target_x, target_y, target, static_cast<std::uint16_t>(damp - 1U), 0, effects);
        return offer.lights && ignite(target_x, target_y, loose_duration);
    };
    const auto fall_as_powder = [this, material, x, y, direction, effects, &cursor]() {
        // Absorption (opt-in, cybersand/absorption.hpp): damp powder slides
        // sideways less, and soaked powder falls on a random half of updates
        // (per grain and tick; column or global parity pulsed slugs in step).
        const AbsorptionProfile* damp = nullptr;
        std::uint8_t wetness = 0U;
        if (sand_wetting_enabled_ && absorbs_anything(material)) {
            wetness = absorption_wetness(state_a(x, y));
            if (wetness != 0U)
                damp = absorption_profile_for_slot(material, absorption_slot(state_a(x, y)));
        }
        const bool slurry = damp != nullptr && wetness >= damp->soaked_threshold &&
            absorption_mechanism_on(damp, absorption_mechanisms_, kAbsorbSlurry);
        bool cohesive = false;
        if (absorption_mechanism_on(damp, absorption_mechanisms_, kAbsorbCohesion) &&
            wetness >= damp->cohesion_min && wetness <= damp->cohesion_max) {
            // Cohesion: damp grains bound to a damp same-powder neighbour at
            // the side neither slide nor fall into a gap below (overhangs,
            // arches). Leaving the band (drying out or soaking through)
            // releases them; that is the crumble.
            const auto bound = [&](std::int64_t nx) {
                if (cursor.visible(nx, y) != material) return false;
                const auto w = absorption_wetness(state_a(nx, y));
                return w >= damp->cohesion_min && w <= damp->cohesion_max;
            };
            const auto rests = [&](std::int64_t nx) {
                return cursor.visible(nx, y + 1) != Material::Empty;
            };
            // Ground-traced support (owner feedback: floating diagonal planks;
            // the Lattice rule of draft PR #963). Support distance lives in
            // state_a bits 10-15: 0 on non-cohesive ground, the value below
            // when resting on a cohesive grain, else 1 + the best cohesive
            // side or top neighbour. A cluster without ground counts up past
            // the span and falls, diagonal beams included; grains standing on
            // the ground through other grains keep holding.
            constexpr unsigned kSupportShift = 10U;
            constexpr std::uint16_t kSupportMask = 0xFC00U;
            constexpr unsigned kSpan = 2U;
            const auto cohesive_at = [&](std::int64_t nx, std::int64_t ny) {
                if (cursor.visible(nx, ny) != material) return false;
                const auto w = absorption_wetness(state_a(nx, ny));
                return w >= damp->cohesion_min && w <= damp->cohesion_max;
            };
            const auto support_of = [&](std::int64_t nx, std::int64_t ny) {
                return static_cast<unsigned>((state_a(nx, ny) & kSupportMask) >> kSupportShift);
            };
            unsigned support = 63U;
            if (cohesive_at(x, y + 1)) support = support_of(x, y + 1);
            else if (rests(x)) support = 0U;
            for (const auto& [nx, ny] : std::array<std::pair<std::int64_t, std::int64_t>, 3>{{
                     {x - 1, y}, {x + 1, y}, {x, y - 1}}})
                if (cohesive_at(nx, ny)) support = std::min(support, support_of(nx, ny) + 1U);
            support = std::min(support, 63U);
            const auto current = state_a(x, y);
            if (support != ((current & kSupportMask) >> kSupportShift)) {
                (void)write_cell(x, y, material,
                                 static_cast<std::uint16_t>((current & ~kSupportMask) | (support << kSupportShift)),
                                 state_b(x, y), effects);
                keep_cell_active(x, y, effects);
            }
            if (rests(x)) {
                cohesive = bound(x - 1) || bound(x + 1);
            } else if (support <= kSpan) {
                return false;  // held: within two cells of ground-traced support
            }
        }
        const auto powder_motion_pending = [&]() {
            for (const auto dx : {std::int64_t{0}, std::int64_t{-1}, std::int64_t{1}}) {
                const auto target = cursor.visible(x + dx, y + 1);
                if (obstacle_at(x + dx, y + 1) == 0U &&
                    (target == Material::Empty || material_audition_can_density_exchange(material, target, 1))) return true;
            }
            return false;
        };
        if (damp != nullptr && !slurry && wetness >= damp->soaked_threshold &&
            (deterministic_random(x, y, 212U) & 1U) != 0U) {
            if (powder_motion_pending()) keep_cell_active(x, y, effects);
            return false;
        }
        if (try_move(material, x, y, x, y + 1, true, effects)) return true;
        if (slurry) {
            // Slurry: soaked powder slumps like mud, spreading sideways.
            if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
            if (try_move(material, x, y, x - direction, y + 1, true, effects)) return true;
            if ((deterministic_random(x, y, 216U) & 1U) == 0U &&
                try_move(material, x, y, x + direction, y, true, effects)) return true;
            return false;
        }
        if (cohesive) return false;
        if (damp != nullptr &&
            (deterministic_random(x, y, 211U) & ((1U << damp->slide_chance_log2) - 1U)) != 0U) {
            if (powder_motion_pending()) keep_cell_active(x, y, effects);
            return false;
        }
        if (try_move(material, x, y, x + direction, y + 1, true, effects)) return true;
        return try_move(material, x, y, x - direction, y + 1, true, effects);
    };
    // Powder/liquid absorption ("ENDAMPEN", cybersand/absorption.hpp). Runs
    // for powders with table rows while absorption is enabled.
    const auto update_absorption = [&]() {
        if (!sand_wetting_enabled_ || !absorbs_anything(material)) return;
        // Wetness writes keep the cohesion support distance (state_a bits
        // 10-15) while the grain stays damp; dry grains carry none.
        const auto with_support = [&](std::uint16_t next) {
            return next == 0U ? next : static_cast<std::uint16_t>(next | (state_a(x, y) & 0xFC00U));
        };
        // Absorption (owner-approved round-3 wet Sand, generalised):
        // touching a profile's liquid sets wetness 255 for that slot.
        // Otherwise wetness is the dampest same-powder neighbour's
        // wetness minus that profile's direction cost, so dampness
        // reaches a bounded distance and a cluster with no liquid
        // decays to dry. Wetting rises 1 update in 2^wet_chance_log2;
        // drying falls by dry_step 1 update in 2^dry_chance_log2. A
        // cell off its target keeps its block awake so settled piles
        // keep drying. Writes only on change.
        const std::array<std::pair<std::int64_t, std::int64_t>, 4> around{{
            {x, y + 1}, {x, y - 1}, {x + 1, y}, {x - 1, y}}};
        const AbsorptionProfile* contact = nullptr;
        for (const auto& [nx, ny] : around) {
            contact = absorption_profile(material, cursor.visible(nx, ny));
            if (contact != nullptr) break;
        }
        const auto current = state_a(x, y);
        const auto wetness = absorption_wetness(current);
        const auto* own = wetness != 0U
            ? absorption_profile_for_slot(material, absorption_slot(current)) : nullptr;
        if (contact == nullptr &&
            absorption_mechanism_on(own != nullptr ? own : absorption_profile_for_slot(material, 0U),
                                    absorption_mechanisms_, kAbsorbHeatDrying) &&
            find_neighbour([](Material candidate, auto, auto) { return is_hot(candidate); })) {
            // Heat drying: a hot neighbour drives moisture out (8 per update)
            // and stops wicking into this cell. Liquid contact still wins.
            if (wetness != 0U && own != nullptr)
                (void)write_cell(x, y, material,
                                 with_support(absorption_state(own->slot, wetness > 8U ? static_cast<std::uint8_t>(wetness - 8U) : 0U)),
                                 state_b(x, y), effects);
            return;
        }
        const AbsorptionProfile* profile = contact;
        std::uint8_t target = 255U;
        if (contact == nullptr) {
            // Wick from the dampest same-powder neighbour; its slot wins.
            target = 0U;
            const auto from = [&](std::int64_t nx, std::int64_t ny, bool down, bool up) {
                if (cursor.visible(nx, ny) != material) return;
                const auto other = state_a(nx, ny);
                const auto w = absorption_wetness(other);
                if (w == 0U) return;
                const auto* p = absorption_profile_for_slot(material, absorption_slot(other));
                if (p == nullptr) return;
                const auto cost = down ? p->cost_down : (up ? p->cost_up : p->cost_side);
                if (w > cost && static_cast<std::uint8_t>(w - cost) > target) {
                    target = static_cast<std::uint8_t>(w - cost);
                    profile = p;
                }
            };
            from(x, y - 1, true, false);
            from(x - 1, y, false, false);
            from(x + 1, y, false, false);
            from(x, y + 1, false, true);
        }
        if (target > wetness && profile != nullptr) {
            if (contact != nullptr ||
                (deterministic_random(x, y, 214U) & ((1U << profile->wet_chance_log2) - 1U)) == 0U)
                (void)write_cell(x, y, material, with_support(absorption_state(profile->slot, target)),
                                 state_b(x, y), effects);
            else
                keep_cell_active(x, y, effects);
        } else if (target < wetness && own != nullptr) {
            if ((deterministic_random(x, y, 213U) & ((1U << own->dry_chance_log2) - 1U)) == 0U) {
                const auto next = wetness > target + own->dry_step
                    ? static_cast<std::uint8_t>(wetness - own->dry_step) : target;
                (void)write_cell(x, y, material,
                                 with_support(absorption_state(next == target && profile != nullptr ? profile->slot : own->slot, next)),
                                 state_b(x, y), effects);
            } else {
                keep_cell_active(x, y, effects);
            }
        }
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
                config_.transport_policy.horizontal_for(static_cast<std::uint16_t>(material)) == 1) return false;
            return try_lateral(material,x,y,-direction,false,effects);
        };

#include "world_pair_reaction.inc"

    const auto write_kernel_cell = [&](std::int64_t wx, std::int64_t wy, Material product,
        std::uint16_t a, std::uint8_t b, JobEffects* job) {
        return write_cell(wx, wy, product, a, b, job, false, false,
            {QuantityKind::KernelConversion, quantity_kernel_rule(kernel)});
    };

