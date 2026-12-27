// Composable material behaviour primitives (cybersand/behaviours.hpp).
// Every write that creates or consumes material re-checks the live cell with
// get(): the kernel read cursor can lag a cell another agent changed this tick,
// and a blind write there would destroy it (seen as a carry-grain leak).
// Included by world.cpp after KernelReadCursor; opt-in via
// World::set_behaviour_profiles. Bounded work per cell: at most the
// 4-neighbourhood, a 3x3 heading count and `probes` distant reads.

namespace {

[[nodiscard]] bool behaviour_set_contains(const MaterialSet& set, Material m) noexcept {
    const auto id = static_cast<unsigned>(m);
    if (id < kMaterialCapacity && ((set.bits[id >> 6U] >> (id & 63U)) & 1U) != 0U) return true;
    if (set.classes == 0U || m == Material::Empty) return false;
    const auto state = MaterialRules::descriptor(m).state;
    return ((set.classes & kClassHot) != 0U && is_hot(m)) ||
           ((set.classes & kClassLiquid) != 0U && state == MaterialState::Liquid) ||
           ((set.classes & kClassPowder) != 0U && state == MaterialState::Powder) ||
           ((set.classes & kClassSolid) != 0U && state == MaterialState::Solid) ||
           ((set.classes & kClassGas) != 0U && state == MaterialState::Gas) ||
           ((set.classes & kClassAgent) != 0U && state == MaterialState::Agent) ||
           ((set.classes & kClassCombustible) != 0U && is_combustible(m));
}

constexpr std::array<std::array<std::int64_t, 2>, 4> kBehaviourStep{{{1, 0}, {0, 1}, {-1, 0}, {0, -1}}};

}  // namespace

bool World::set_behaviour_profiles(const BehaviourProfile* profiles, std::size_t count) noexcept {
    if (tick_failed_ || tick_in_progress_ || count > kMaxBehaviourProfiles ||
        (count != 0U && (profiles == nullptr || object_shard_mutations_ != nullptr))) return false;
    std::array<std::uint8_t, kMaterialCapacity> slots{};
    slots.fill(kNoBehaviour);
    const auto valid_set = [](const MaterialSet& set) {
        if ((set.classes & 128U) != 0U) return false;
        for (unsigned id = 0; id < kMaterialCapacity; ++id)
            if (((set.bits[id >> 6U] >> (id & 63U)) & 1U) != 0U && !valid_material(static_cast<std::uint16_t>(id))) return false;
        return true;
    };
    constexpr std::uint16_t agents = kBehaveWander | kBehaveSeek | kBehaveAlign | kBehaveCarry;
    constexpr std::uint16_t life = kBehaveMetabolise | kBehaveReplicate;
    for (std::size_t i = 0; i < count; ++i) {
        const auto& p = profiles[i];
        const auto id = static_cast<std::uint16_t>(p.material);
        if (p.material == Material::Empty || p.material == Material::Water || !valid_material(static_cast<std::uint16_t>(id)) ||
            slots[id] != kNoBehaviour || p.primitives == 0U || (p.primitives & ~1023U) != 0U ||
            (sand_wetting_enabled_ && absorbs_anything(p.material))) return false;
        if ((p.primitives & kBehaveSignal) != 0U && (p.primitives & kBehaveLattice) != 0U) return false;
        if ((p.primitives & kBehaveLattice) != 0U && (p.primitives & agents) != 0U) return false;
        if ((p.primitives & kBehaveCarry) != 0U && (p.primitives & life) != 0U) return false;
        if ((p.primitives & kBehaveClump) != 0U && p.primitives != kBehaveClump) return false;
        if ((p.primitives & kBehaveGrow) != 0U && p.primitives != kBehaveGrow) return false;
        if (!valid_set(p.signal_trigger) || !valid_set(p.signal_target) || !valid_set(p.signal_enable) ||
            !valid_set(p.attract) || !valid_set(p.repel) || !valid_set(p.deposit_at) ||
            !valid_set(p.food) || !valid_set(p.replicate_into) || !valid_set(p.grow_into) || !valid_set(p.hug_set)) return false;
        for (const auto m : {p.signal_product, p.carry, p.food_waste, p.remains, p.grow_end})
            if (!valid_material(static_cast<std::uint16_t>(m)) || m == Material::Water) return false;
        if (p.refractory > 253U || p.span == 255U || p.pickup_max_neighbours > 4U ||
            p.move_chance_log2 > 7U || p.turn_chance_log2 > 7U || p.pickup_chance_log2 > 7U ||
            p.starve_chance_log2 > 7U || p.clump_slide_log2 > 7U || p.grow_chance_log2 > 7U ||
            p.branch_chance_log2 > 7U || p.crumble_chance_log2 > 14U || p.clump_reach > 2U ||
            p.gather_radius > 32U || p.sense_radius > 32U || p.probes > 8U || p.crowd_max > 8U ||
            ((p.primitives & kBehaveSeek) != 0U && (p.sense_radius == 0U || p.probes == 0U)) ||
            ((p.primitives & kBehaveReplicate) != 0U && p.replicate_energy < 2U) ||
            ((p.primitives & kBehaveGrow) != 0U && p.initial_growth == 0U)) return false;
        // Long-range probes remain a bounded serial prototype. Reading another
        // simultaneously written core would make threaded execution order-dependent.
        if (config_.worker_threads > 1U &&
            (((p.primitives & kBehaveSeek) != 0U && p.sense_radius > config_.maximum_rule_radius) ||
             ((p.primitives & kBehaveClump) != 0U && p.gather_radius > config_.maximum_rule_radius))) return false;
        if (behaviour_set_contains(p.food, Material::Water) ||
            behaviour_set_contains(p.replicate_into, Material::Water) ||
            behaviour_set_contains(p.signal_target, Material::Water) ||
            behaviour_set_contains(p.grow_into, Material::Water)) return false;
        slots[id] = static_cast<std::uint8_t>(i);
    }
    // Cargo stores one ordinary grain, not another profile's private state.
    for (std::size_t i = 0; i < count; ++i)
        if ((profiles[i].primitives & kBehaveCarry) != 0U &&
            slots[static_cast<std::uint16_t>(profiles[i].carry)] != kNoBehaviour) return false;
    // A conversion cannot erase a configured carrier's compact cargo bit.
    for (std::size_t i = 0; i < count; ++i) if ((profiles[i].primitives & kBehaveCarry) != 0U)
        for (std::size_t j = 0; j < count; ++j) {
            const auto& p = profiles[j]; const auto m = profiles[i].material;
            if (behaviour_set_contains(p.food, m) || behaviour_set_contains(p.replicate_into, m) ||
                behaviour_set_contains(p.signal_target, m) || behaviour_set_contains(p.grow_into, m)) return false;
        }
    std::array<bool, kMaterialCapacity> changed{};
    bool any_changed = false;
    for (std::size_t id = 0; id < slots.size(); ++id) {
        const auto old = behaviour_slots_[id], next = slots[id];
        changed[id] = old == kNoBehaviour ? next != kNoBehaviour :
            next == kNoBehaviour || (*behaviour_profiles_)[old] != profiles[next];
        any_changed = any_changed || changed[id];
    }
    if (!any_changed) return true;
    // Reinterpreting/removing an occupied material would reset or lose state.
    // Explicitly refuse; configure before painting, or clear the World first.
    for (const auto& [coord, chunk] : chunks_) {
        (void)coord;
        for (const auto& cell : chunk->cells)
            if (changed[static_cast<std::uint16_t>(cell.material_value())]) return false;
    }
    std::shared_ptr<const std::vector<BehaviourProfile>> candidate;
    try {
        if (count != 0U) candidate = std::make_shared<const std::vector<BehaviourProfile>>(profiles, profiles + count);
    } catch (...) { return false; }
    behaviour_profiles_ = std::move(candidate);
    config_.behaviour_profiles = behaviour_profiles_;
    behaviour_profile_count_ = count;
    behaviour_slots_ = slots;
    invalidate_material_configuration();
    return true;
}

std::size_t World::behaviour_profile_count() const noexcept { return behaviour_profile_count_; }

std::uint16_t World::behaviour_initial_a(Material material) const noexcept {
    const auto slot = behaviour_slots_[static_cast<std::uint16_t>(material)];
    if (slot == kNoBehaviour) return MaterialRules::descriptor(material).initial_state_a;
    const auto& p = (*behaviour_profiles_)[slot];
    return (p.primitives & (kBehaveMetabolise | kBehaveReplicate)) != 0U ? p.initial_energy : 0U;
}
std::uint8_t World::behaviour_initial_b(Material material) const noexcept {
    const auto slot = behaviour_slots_[static_cast<std::uint16_t>(material)];
    if (slot == kNoBehaviour) return MaterialRules::descriptor(material).initial_state_b;
    return ((*behaviour_profiles_)[slot].primitives & kBehaveGrow) != 0U ? (*behaviour_profiles_)[slot].initial_growth : 0U;
}

bool World::update_behaviours(const BehaviourProfile& p, Material material, std::int64_t x,
                              std::int64_t y, JobEffects* effects, const KernelReadCursor& cursor) {
    auto a = state_a(x, y);
    auto b = state_b(x, y);
    bool changed = false;
    const auto chance = [&](std::uint32_t stream, std::uint8_t log2) {
        return log2 == 0U || (deterministic_random(x, y, stream) & ((1U << (log2 & 7U)) - 1U)) == 0U;
    };
    // First 4-neighbour (random start) whose material is in `set`.
    const auto find_touching = [&](const MaterialSet& set, std::int64_t& ox, std::int64_t& oy) {
        if (set.empty()) return false;
        const auto start = deterministic_random(x, y, 230U);
        for (unsigned i = 0; i < 4U; ++i) {
            const auto& s = kBehaviourStep[(start + i) & 3U];
            const auto m = cursor.visible(x + s[0], y + s[1]);
            // Roles never target the material itself (no cannibal predators;
            // same-material signal relay is handled separately).
            if (m != material && behaviour_set_contains(set, m)) {
                ox = x + s[0];
                oy = y + s[1];
                return true;
            }
        }
        return false;
    };
    const auto make = [&](std::int64_t tx, std::int64_t ty, Material product) {
        return write_cell(tx, ty, product, behaviour_initial_a(product), behaviour_initial_b(product), effects);
    };
    const auto commit = [&]() {
        if (a != state_a(x, y) || b != state_b(x, y))
            changed = write_cell(x, y, material, a, b, effects) || changed;
    };
    std::int64_t tx = 0, ty = 0;

    // --- Grow: plant-like tip growth ---------------------------------------
    if ((p.primitives & kBehaveGrow) != 0U) {
        if (b == 0U) return changed;  // inert stem: sleeps
        const auto& weights = (p.late_below != 0U && b <= p.late_below) ? p.late_weights : p.grow_weights;
        unsigned total = 0;
        for (const auto w : weights) total += w;
        if (total == 0U) return changed;
        const auto can_grow = [&](unsigned dir, std::int64_t& gx, std::int64_t& gy) {
            gx = x + kBehaviourStep[dir][0];
            gy = y + kBehaviourStep[dir][1];
            const auto live = get(gx, gy);
            if (live == Material::Empty ? !p.grow_into_empty : !behaviour_set_contains(p.grow_into, live))
                return false;
            unsigned crowd = 0;
            bool hugs = false;
            for (std::int64_t oy = -1; oy <= 1; ++oy)
                for (std::int64_t ox = -1; ox <= 1; ++ox) {
                    if (ox == 0 && oy == 0) continue;
                    const auto m = cursor.visible(gx + ox, gy + oy);
                    // The tip's own stem (cells touching the tip) is not crowding.
                    const auto nx = gx + ox, ny = gy + oy;
                    const bool own_stem = nx >= x - 1 && nx <= x + 1 && ny >= y - 1 && ny <= y + 1;
                    if (m == material && !own_stem) ++crowd;
                    else if (m != Material::Empty && !behaviour_set_contains(p.grow_into, m) &&
                             (ox == 0 || oy == 0) &&
                             (p.hug_set.empty() || behaviour_set_contains(p.hug_set, m))) hugs = true;
                }
            return crowd <= p.crowd_max && (!p.grow_hug || hugs);
        };
        const auto pick = [&](std::uint32_t stream) {
            auto r = deterministic_random(x, y, stream) % total;
            for (unsigned dir = 0; dir < 4U; ++dir) {
                if (r < weights[dir]) return dir;
                r -= weights[dir];
            }
            return 3U;
        };
        std::int64_t gx = 0, gy = 0;
        // Dormant when no weighted direction is open (no medium yet, or boxed
        // in): stop scheduling and sleep. Any change next to it (Brine or Sand
        // arriving, a brush stroke) wakes the block and growth resumes. Owner
        // feedback: tips used to retire after 16 misses, so seeds painted
        // before their medium arrived never grew.
        bool open = false;
        for (unsigned d = 0; d < 4U && !open; ++d) open = weights[d] != 0U && can_grow(d, gx, gy);
        if (!open) return changed;
        keep_cell_active(x, y, effects);
        if (!chance(260U, p.grow_chance_log2)) return changed;
        const auto dir = pick(261U);
        if (!can_grow(dir, gx, gy)) return changed;  // try again next update
        const auto child_length = static_cast<std::uint8_t>(b - 1U);
        // A branch's last cell may be a different material (fruit, buds).
        const auto grow_child = [&](std::int64_t cx, std::int64_t cy) {
            if (child_length == 0U && p.grow_end != Material::Empty) return make(cx, cy, p.grow_end);
            return write_cell(cx, cy, material, 0U, child_length, effects);
        };
        if (!grow_child(gx, gy)) return changed; // refused child leaves its live tip intact
        changed = true;
        if (p.branch_chance_log2 != 0U && child_length != 0U && chance(262U, p.branch_chance_log2)) {
            const auto other = pick(263U);
            std::int64_t bx = 0, by = 0;
            if (other != dir && can_grow(other, bx, by)) changed = grow_child(bx, by) || changed;
        }
        a = 0U;
        b = 0U;  // the parent becomes stem
        commit();
        return changed;
    }

    // --- Clump: self-clumping powder --------------------------------------
    if ((p.primitives & kBehaveClump) != 0U) {
        // Chance up to 1 in 2^14 from two independent bytes.
        const auto rare = [&](std::uint32_t stream, std::uint8_t log2) {
            if (log2 == 0U) return false;
            const auto lo = static_cast<std::uint8_t>(std::min<unsigned>(log2, 7U));
            return chance(stream, lo) && (log2 <= 7U || chance(stream + 1U, static_cast<std::uint8_t>(log2 - 7U)));
        };
        const auto same = [&](std::int64_t cx, std::int64_t cy) { return cursor.visible(cx, cy) == material; };
        const auto filled = [&](std::int64_t cx, std::int64_t cy) { return cursor.visible(cx, cy) != Material::Empty; };
        const auto d = deterministic_direction(x, y);
        if (p.clump_freeze) {
            // Diffusion-limited aggregation: frozen grains never move; a loose
            // grain freezes on ground or on touching any frozen grain (8-way),
            // and otherwise falls with a random sideways jitter.
            if ((b & 1U) != 0U) return changed;
            bool freeze = filled(x, y + 1) && !same(x, y + 1);
            for (std::int64_t oy = -1; oy <= 1 && !freeze; ++oy)
                for (std::int64_t ox = -1; ox <= 1 && !freeze; ++ox)
                    freeze = (ox != 0 || oy != 0) && same(x + ox, y + oy) && (state_b(x + ox, y + oy) & 1U) != 0U;
            if (freeze) {
                b = static_cast<std::uint8_t>(b | 1U);
                commit();
                return changed;
            }
            keep_cell_active(x, y, effects);
            const auto r = deterministic_random(x, y, 252U) & 3U;
            const std::int64_t jx = r == 2U ? 1 : (r == 3U ? -1 : 0);
            if (try_move(material, x, y, x + jx, y + (r == 2U || r == 3U ? 0 : 1), false, effects)) return true;
            return try_move(material, x, y, x, y + 1, false, effects) || changed;
        }
        if (!filled(x, y + 1)) {
            bool held = false;
            for (const std::int64_t side : {std::int64_t{-1}, std::int64_t{1}}) {
                const auto beside = cursor.visible(x + side, y);
                if (p.clump_any && beside != Material::Empty && beside != material) held = true;
                if (beside != material) continue;
                // Rests on anything, including a same grain: staircases of
                // grains support each other, which is what lets diagonal
                // beams stand (crumbling slowly) where Lattice would drop them.
                if (filled(x + side, y + 1)) held = true;
                else if (p.clump_reach >= 2U && same(x + 2 * side, y) && filled(x + 2 * side, y + 1)) held = true;
            }
            if (p.clump_any && filled(x, y - 1) && !same(x, y - 1)) held = true;  // ceiling
            if (held && (p.clump_reach != 0U || p.clump_any)) {
                if (p.crumble_chance_log2 == 0U) return changed;
                keep_cell_active(x, y, effects);
                if (!rare(250U, p.crumble_chance_log2)) return changed;
            }
        } else if (p.clump_reach != 0U && p.gather_radius == 0U && (same(x - 1, y) || same(x + 1, y) ||
                                          (p.clump_any && (filled(x - 1, y) || filled(x + 1, y))))) {
            // Bound grains on a surface do not slide (they crumble instead),
            // or beams would slip apart diagonally.
            if (p.crumble_chance_log2 == 0U) return changed;
            keep_cell_active(x, y, effects);
            if (!rare(250U, p.crumble_chance_log2)) return changed;
        } else if (p.gather_radius != 0U) {
            // Gather (owner feedback: painted grit sat still): any resting
            // grain short of three same 4-neighbours (edge or loner) probes
            // twice in the surrounding square and creeps one cell toward a
            // sensed same grain across an open gap.
            unsigned mates = 0;
            for (const auto& s : kBehaviourStep) mates += same(x + s[0], y + s[1]) ? 1U : 0U;
            if (mates < 3U) {
                keep_cell_active(x, y, effects);
                const auto radius = static_cast<std::int64_t>(p.gather_radius);
                for (unsigned probe = 0; probe < 2U && chance(253U, 1U); ++probe) {
                    const auto ox = static_cast<std::int64_t>(deterministic_random(x, y, 254U + 2U * probe) % (2 * radius + 1)) - radius;
                    const auto oy = static_cast<std::int64_t>(deterministic_random(x, y, 255U + 2U * probe) % (2 * radius + 1)) - radius;
                    if ((ox > -2 && ox < 2) || !same(x + ox, y + oy)) continue;
                    // Only close a real gap: the next cell that way must be
                    // empty (a grain's own lump behind it does not count).
                    const std::int64_t step = ox > 0 ? 1 : -1;
                    if (!filled(x + step, y) && filled(x + step, y + 1) &&
                        try_move(material, x, y, x + step, y, false, effects)) return true;
                }
            }
        }
        if (try_move(material, x, y, x, y + 1, true, effects)) return true;
        if (p.clump_slide_log2 != 0U && !chance(255U, p.clump_slide_log2)) {
            if (cursor.visible(x - 1, y + 1) == Material::Empty || cursor.visible(x + 1, y + 1) == Material::Empty)
                keep_cell_active(x, y, effects);
            return changed;
        }
        if (try_move(material, x, y, x + d, y + 1, true, effects)) return true;
        return try_move(material, x, y, x - d, y + 1, true, effects) || changed;
    }

    // --- Life cycle: Metabolise, Replicate -------------------------------
    // Living cells stay scheduled (they eat and starve even when settled);
    // cost scales with the number of living cells.
    if ((p.primitives & (kBehaveMetabolise | kBehaveReplicate)) != 0U) keep_cell_active(x, y, effects);
    auto energy = behaviour_energy(a);
    if ((p.primitives & kBehaveMetabolise) != 0U) {
        if (find_touching(p.food, tx, ty) && behaviour_set_contains(p.food, get(tx, ty)) && chance(231U, 1U)) {
            if (make(tx, ty, p.food_waste)) {
                changed = true;
                energy = static_cast<std::uint8_t>(std::min<unsigned>(255U, energy + p.food_energy));
            }
        } else if (chance(232U, p.starve_chance_log2)) {
            if (energy <= 1U) return make(x, y, p.remains) || changed;  // starved
            --energy;
        }
    }
    if ((p.primitives & kBehaveReplicate) != 0U && energy >= p.replicate_energy) {
        const auto start = deterministic_random(x, y, 233U);
        for (unsigned i = 0; i < 4U; ++i) {
            const auto& s = kBehaviourStep[(start + i) & 3U];
            const auto live = get(x + s[0], y + s[1]);  // live re-check
            if (live == Material::Empty ? !p.replicate_into_empty
                                        : !behaviour_set_contains(p.replicate_into, live)) continue;
            const auto half = static_cast<std::uint8_t>(energy / 2U);
            // Child gets half the energy and the opposite heading (spreads out).
            if (write_cell(x + s[0], y + s[1], material,
                           behaviour_state(half, static_cast<std::uint8_t>((behaviour_heading(a) + 2U) & 3U), false),
                           0U, effects)) {
                changed = true;
                energy = static_cast<std::uint8_t>(energy - half);
                break;
            }
        }
    }
    a = static_cast<std::uint16_t>((a & 0xFF00U) | energy);

    // --- Signal: excitable medium ----------------------------------------
    // Excited cells hold one of two values by tick parity and stay excited for
    // two ticks, so a resting cell reads "excited last tick" whatever the scan
    // order: pulses advance exactly one cell per tick in every direction.
    if ((p.primitives & kBehaveSignal) != 0U) {
        const std::uint8_t now = (tick_index_ & 1U) != 0U ? 2U : 1U;
        const std::uint8_t prev = now == 1U ? 2U : 1U;
        // A touching member of `set` is "on": a Signal material only while it
        // was excited last tick (same parity rule, so coupling is one cell per
        // tick too); any other material by presence.
        const auto touching_on = [&](const MaterialSet& set) {
            if (set.empty()) return false;
            for (const auto& s : kBehaviourStep) {
                const auto m = cursor.visible(x + s[0], y + s[1]);
                if (m == material || !behaviour_set_contains(set, m)) continue;
                const auto slot = behaviour_slots_[static_cast<std::size_t>(m)];
                const bool signalling = slot != kNoBehaviour &&
                    ((*behaviour_profiles_)[slot].primitives & kBehaveSignal) != 0U;
                if (!signalling || state_b(x + s[0], y + s[1]) == prev) return true;
            }
            return false;
        };
        if (b == kSignalRest) {
            bool fire = touching_on(p.signal_trigger) ||
                        (p.autofire_period != 0U && tick_index_ % p.autofire_period == 0U);
            for (unsigned i = 0; !fire && i < 4U; ++i) {
                const auto& s = kBehaviourStep[i];
                fire = cursor.visible(x + s[0], y + s[1]) == material && state_b(x + s[0], y + s[1]) == prev;
            }
            if (fire && !p.signal_enable.empty() && !touching_on(p.signal_enable)) fire = false;
            if (fire) b = now;
        } else if (signal_excited(b)) {
            if (b == now) b = 3U;  // excited two ticks: recover
            if (p.signal_product != Material::Empty && find_touching(p.signal_target, tx, ty) &&
                behaviour_set_contains(p.signal_target, get(tx, ty)))
                changed = make(tx, ty, p.signal_product) || changed;
        } else {
            b = b >= static_cast<std::uint8_t>(2U + std::max<std::uint8_t>(p.refractory, 1U))
                    ? kSignalRest : static_cast<std::uint8_t>(b + 1U);
        }
        if (b != kSignalRest || p.autofire_period != 0U) keep_cell_active(x, y, effects);
    }

    // --- Lattice: supported structure --------------------------------------
    // Support distance: 0 on non-lattice ground, the cell below's value when
    // standing on lattice, else 1 + the best side/top lattice neighbour. A
    // cluster without ground counts up past `span` and falls (no floating).
    if ((p.primitives & kBehaveLattice) != 0U) {
        const auto below = cursor.visible(x, y + 1);
        unsigned support = 255U;
        if (below != Material::Empty && below != material) support = 0U;
        else if (below == material) support = state_b(x, y + 1);
        for (unsigned i = 0; i < 4U; ++i) {
            const auto& s = kBehaviourStep[i];
            if (s[1] == 1) continue;  // below handled above
            if (cursor.visible(x + s[0], y + s[1]) == material)
                support = std::min<unsigned>(support, state_b(x + s[0], y + s[1]) + 1U);
        }
        b = static_cast<std::uint8_t>(std::min<unsigned>(support, 255U));
        const bool support_changed = b != state_b(x, y);
        commit();
        if (support_changed || b > p.span) keep_cell_active(x, y, effects);
        if (b > p.span) {
            if (try_move(material, x, y, x, y + 1, true, effects)) return true;
            const auto d = deterministic_direction(x, y);
            if (try_move(material, x, y, x + d, y + 1, true, effects)) return true;
        }
        return changed;
    }

    // --- Agents: Wander, Seek, Align, Carry -----------------------------------
    const std::uint16_t agent_bits = kBehaveWander | kBehaveSeek | kBehaveAlign | kBehaveCarry;
    if ((p.primitives & agent_bits) == 0U) {
        commit();
        return changed;
    }
    keep_cell_active(x, y, effects);  // agents stay scheduled; cost scales with agents
    auto heading = behaviour_heading(a);
    bool carrying = behaviour_carrying(a);
    const bool stuck = (a & (1U << 11U)) != 0U;
    // Crawlers need a non-empty 4-neighbour; otherwise they fall.
    const auto surface_at = [&](std::int64_t cx, std::int64_t cy) {
        for (const auto& s : kBehaviourStep) {
            const auto m = cursor.visible(cx + s[0], cy + s[1]);
            if (m != Material::Empty && !(cx + s[0] == x && cy + s[1] == y)) return true;
        }
        return false;
    };
    if (!p.flies && !surface_at(x, y)) {
        a = behaviour_state(energy, heading, carrying);
        commit();
        return try_move(material, x, y, x, y + 1, true, effects) || changed;
    }
    bool acted = false;  // a pickup or drop uses this update's move
    if ((p.primitives & kBehaveCarry) != 0U && p.carry != Material::Empty) {
        if (!carrying) {
            MaterialSet carry_set{};
            carry_set.add(p.carry);
            const auto crowd = [&](std::int64_t gx, std::int64_t gy) {
                unsigned n = 0;
                for (const auto& s : kBehaviourStep)
                    if (cursor.visible(gx + s[0], gy + s[1]) == p.carry) ++n;
                return n;
            };
            if (find_touching(carry_set, tx, ty) && get(tx, ty) == p.carry &&
                state_a(tx, ty) == MaterialRules::descriptor(p.carry).initial_state_a &&
                state_b(tx, ty) == MaterialRules::descriptor(p.carry).initial_state_b &&
                temperature(tx, ty) == config_.ambient_temperature &&
                crowd(tx, ty) <= p.pickup_max_neighbours && chance(234U, p.pickup_chance_log2)) {
                if (write_cell(tx, ty, Material::Empty, 0U, 0U, effects)) {
                    changed = true;
                    carrying = true;
                    acted = true;
                }
            }
        } else if (find_touching(p.deposit_at, tx, ty)) {
            // Drop into an empty 4-neighbour that rests on something.
            for (const auto& s : kBehaviourStep) {
                if (s[1] == -1) continue;  // never onto its own back
                const auto dx = x + s[0], dy = y + s[1];
                // ... and that touches a deposit_at member (builds onto it).
                bool beside = false;
                for (const auto& t : kBehaviourStep)
                    if (behaviour_set_contains(p.deposit_at, cursor.visible(dx + t[0], dy + t[1]))) beside = true;
                if (beside && cursor.visible(dx, dy) == Material::Empty && get(dx, dy) == Material::Empty &&
                    cursor.visible(dx, dy + 1) != Material::Empty) {
                    if (make(dx, dy, p.carry)) {
                        changed = true;
                        carrying = false;
                        acted = true;
                        break;
                    }
                }
            }
        }
    }
    if ((p.primitives & kBehaveAlign) != 0U && chance(235U, 1U)) {
        std::array<unsigned, 4> votes{};
        for (std::int64_t oy = -1; oy <= 1; ++oy)
            for (std::int64_t ox = -1; ox <= 1; ++ox)
                if ((ox != 0 || oy != 0) && cursor.visible(x + ox, y + oy) == material)
                    ++votes[behaviour_heading(state_a(x + ox, y + oy))];
        unsigned best = heading;
        for (unsigned h = 0; h < 4U; ++h)
            if (votes[h] > votes[best]) best = h;
        heading = static_cast<std::uint8_t>(best);
    }
    bool sensed = false;
    if ((p.primitives & kBehaveSeek) != 0U) {
        // Probe random offsets in the (2R+1)^2 square; steer along the
        // dominant axis toward an attractor or away from a repeller. A hit
        // suppresses this update's random turn.
        const auto radius = static_cast<std::int64_t>(std::max<std::uint8_t>(p.sense_radius, 1U));
        for (unsigned probe = 0; probe < p.probes && !sensed; ++probe) {
            const auto ox = static_cast<std::int64_t>(deterministic_random(x, y, 236U + 2U * probe) % (2 * radius + 1)) - radius;
            const auto oy = static_cast<std::int64_t>(deterministic_random(x, y, 237U + 2U * probe) % (2 * radius + 1)) - radius;
            if (ox == 0 && oy == 0) continue;
            const auto seen = cursor.visible(x + ox, y + oy);
            if (seen == material) continue;
            const bool away = behaviour_set_contains(p.repel, seen);
            if (!away && !behaviour_set_contains(p.attract, seen)) continue;
            const auto toward = static_cast<std::uint8_t>(
                (ox < 0 ? -ox : ox) >= (oy < 0 ? -oy : oy) ? (ox > 0 ? 0U : 2U) : (oy > 0 ? 1U : 3U));
            heading = away ? static_cast<std::uint8_t>((toward + 2U) & 3U) : toward;
            sensed = true;
        }
    }
    if (!sensed && (p.primitives & kBehaveWander) != 0U && chance(240U, p.turn_chance_log2))
        heading = static_cast<std::uint8_t>((heading + ((deterministic_random(x, y, 241U) & 1U) != 0U ? 1U : 3U)) & 3U);

    bool now_stuck = false;
    std::int64_t mx = x, my = y;
    if (!acted && chance(242U, p.move_chance_log2)) {
        const auto& s = kBehaviourStep[heading];
        const auto nx = x + s[0], ny = y + s[1];
        if (cursor.visible(nx, ny) == Material::Empty && (p.flies || surface_at(nx, ny))) {
            mx = nx;
            my = ny;
        } else if (!p.flies && s[1] == 0 && cursor.visible(x, y - 1) == Material::Empty &&
                   cursor.visible(nx, ny - 1) == Material::Empty) {
            mx = nx;  // step up over a one-cell ledge
            my = ny - 1;
        } else {
            // Blocked: turn consistently (wall-following) rather than
            // flip-flopping, which reads as flicker.
            heading = static_cast<std::uint8_t>((heading + (stuck ? 3U : 1U)) & 3U);
            now_stuck = true;
        }
    }
    a = behaviour_state(energy, heading, carrying, now_stuck);
    commit();
    if (mx != x || my != y) changed = try_move(material, x, y, mx, my, false, effects) || changed;
    return changed;
}
