// PF renaissance B2 "pressure bulk transport" (experimental, opt-in, NOT
// PressureFlow-exact). Included by world.cpp after world_pressure.inc.
//
// PressureFlow's prepared head field (hydrostatic runs, lid interpolation and
// gas gauges, unchanged) drives a bulk, conservative Water transport that
// replaces the per-cell PressureFlow kernel. Each tick:
//   covered pass  (per chunk column, read-only) which Water cells have Water
//                 directly above them, which block rows hold Water, and which
//                 Water is in a falling run (keeps its velocity, never
//                 compresses or compacts, so a pour stays one stream);
//   row pass      (per chunk row band) every Water cell updates its PF velocity
//                 from the same head-gradient stencil and constants (plus an
//                 overfill stiffness head), proposes one lateral transfer, and
//                 transfers are accepted as an incompressible chain: a cell
//                 takes its visible room plus what it passes on, resting cells
//                 may compress into overfill, moving cells only a little. A
//                 refused push slows its source and hands that momentum to the
//                 cell ahead. Covered cells never empty sideways;
//   column pass   (per chunk column, even then odd chunk columns) gravity: a
//                 falling run moves down as a unit at its lowest cell's speed,
//                 which gains gravity each tick (landing turns it sideways);
//                 otherwise Water falls one row, uncovered cells also
//                 diagonally (covered ones into a shallow notch or out over an
//                 open drop at atmospheric pressure); touching runs of Water compact
//                 their quantity downward; each run carries its overfill to its
//                 top in one sweep and vents at most one cell per tick into the
//                 lowest nearby open surface cell (not into a gas pocket whose
//                 gauge exceeds the push), the rest staying as overfill.
// Every task writes only cells of the chunks it owns in that pass (a diagonal
// fall may write the edge column of the neighbouring chunk column, which is
// idle during that parity), and every decision reads the immutable head
// snapshot, task-owned data or idle neighbours, so results are identical for
// every worker count. The owner then reduces per-chunk change bits into render
// dirt, activity, head-cache invalidation and Empty-cell counts.

struct World::PressureBulkState {
    // Task-local counters (row bands share chunks; cross-chunk diagonal falls
    // write a neighbour's edge column), added up by the owner after the joins.
    struct Acc {
        std::int32_t non_empty_delta = 0;
        std::int64_t overfill_delta = 0;
        std::uint64_t moved = 0;
        bool any_changed = false, any_live = false;
    };
    struct Slot {
        Chunk* chunk = nullptr;
        ChunkCoord coord{};
        std::uint16_t processable = 0;   // activity blocks this tick may solve
        std::uint8_t water_rows = 0;     // block rows holding Water after the column pass
        std::int32_t non_empty_delta = 0;
        std::int64_t overfill_delta = 0;  // visible -> overfill conversions (ledger)
        std::uint64_t moved = 0;
        bool any_changed = false, any_live = false;
        Acc edge[2];  // diagonal falls into this chunk from the left / right chunk column
    };
    struct Task { std::size_t first = 0, count = 0; std::int32_t first_row = 0, last_row = 0; };
    // Ballistic pour: sideways-moving falling-stream Water leaves as Ballistic Water.
    // flow: launch velocity in flow units; face: an open face's horizontal
    // Torricelli/Bernoulli jet (no initial fall speed).
    // quantity: a face cell's Water already taken out of the grid during the row
    // pass (inertia face launch); the parcel is created after the pass.
    struct Lip { std::int64_t x = 0, y = 0; std::int32_t flow = 0; std::int8_t step = 0; bool face = false;
                 std::uint32_t quantity = 0; };
    static constexpr std::size_t kLipMaxPerTask = 32;  // WorldConfig bound
    static constexpr std::int32_t kLipMinFlow = 64;    // 1/16 cell per tick sideways
    struct RowScratch {
        std::vector<Lip> lips;                // lip-release candidates, in row order
        std::size_t face_lips = 0;            // of which open-face launches (own budget)
        std::vector<Acc> acc;                 // per chunk position along the row
        std::vector<std::size_t> slot_at;     // chunk position -> slot index
        std::vector<std::int64_t> sample;     // PF gradient sample per cell
        std::vector<std::uint8_t> sample_ok, gap;
        std::vector<std::int32_t> mass, over, flow, out, proposed;
        std::vector<std::int64_t> room, handed;
        std::vector<std::int8_t> dir;
        std::vector<std::uint8_t> kind;   // 0 solid, 1 Empty, 2 Water
        std::vector<std::uint8_t> air;    // Water in a falling run (never compresses)
        std::vector<std::uint8_t> drop;   // the falling run's lowest cell (no levelling)
        std::vector<std::uint8_t> fall;   // fall speed before the pass
        std::vector<std::uint8_t> face;   // open-face cells found in sweep 0 (edge zones)
        std::vector<std::uint8_t> fast;   // supported Water leaving sweep 0 faster than k cells per tick
        std::vector<std::uint8_t> push;   // distance (capped) to the nearest real open face, sweep 0
        bool push_any = false;            // this row has a real open face (else push is unset)
        std::vector<std::int64_t> head_sum;     // prefix sums of the row's samples (smoothed gradient)
        std::vector<std::int32_t> edge_dist;    // distance to the nearest open face inside an edge zone
        std::vector<std::int32_t> head_from, head_to;  // the sampled run (between solids) holding each cell
        std::vector<Chunk*> chunk;
        std::vector<std::size_t> index;
    };
    std::vector<Slot> slots;                       // sorted by (x, y)
    std::vector<std::size_t> by_row;               // slot indices sorted by (y, x)
    std::vector<Task> column_tasks, row_tasks;
    std::vector<std::size_t> column_parity[2];     // column task indices by chunk-x parity
    std::vector<std::uint64_t> changed, live, covered, airborne, dropping, chasm; // per slot x words
    std::vector<RowScratch> scratch;               // per row task
    struct RunEnd { std::size_t slot = 0; std::int32_t ly = -1; };  // ly < 0: no open run
    std::vector<std::vector<RunEnd>> runs;         // per column task: compaction write cell per x
    std::vector<std::vector<std::int64_t>> pending; // per column task: overfill carried up each x
    std::vector<std::vector<std::uint8_t>> falling;  // per column task: falling-run sweep state per x
    // Gravity: a falling run moves as a unit, its lowest cell leading. Per x,
    // the run's shift this tick and the row whose cell would continue it.
    struct Carry { std::int64_t next_y = 0; std::int32_t shift = 0; std::uint8_t speed = 0; };
    std::vector<std::vector<Carry>> carry;           // per column task
    std::vector<std::vector<std::int8_t>> blob;      // per column task: face column peeling out (+-1), inertia only
    // Sideways velocity cap in cells per tick (flow up to kFlowCells *
    // kFlowScale); also the PressureFlow restore bound for B2 Worlds.
    static constexpr std::int32_t kFlowCells = PressureFlowParameters::kBulkFlowCells;
    static constexpr std::int32_t kFallUnit = 16;    // fall speed units per cell per tick
    static constexpr std::int32_t kFallGravity = 1;  // per tick (~0.06 cells / tick^2, as Ballistic Water)
    static constexpr std::int32_t kFallMax = 96;     // 6 cells per tick (Ballistic Water's cap)
    std::size_t words = 0;
    std::uint64_t ticks = 0, moved_units = 0, lip_launches = 0;
    // The falling-run bits describe this tick only while its pass runs (they
    // are never saved); outside it only the saved fall speeds count.
    bool bits_current = false;
};

void World::reserve_pressure_bulk() {
    pressure_bulk_ = std::make_unique<PressureBulkState>();
    auto& state = *pressure_bulk_;
    const auto cells = static_cast<std::size_t>(config_.chunk_size) * static_cast<std::size_t>(config_.chunk_size);
    state.words = (cells + 63U) / 64U;
    // Each active chunk contributes itself and up to eight neighbours before
    // de-duplication: reserve that bound so no candidate is ever dropped (a
    // dropped one would depend on hash-map iteration order).
    state.slots.reserve(config_.maximum_chunk_count * 9U);
    state.by_row.reserve(config_.maximum_chunk_count);
    state.column_tasks.reserve(config_.maximum_chunk_count);
    for (auto& list : state.column_parity) list.reserve(config_.maximum_chunk_count);
    state.row_tasks.reserve(config_.maximum_chunk_count);
    state.changed.reserve(config_.maximum_chunk_count * state.words);
    state.live.reserve(config_.maximum_chunk_count * state.words);
    state.covered.reserve(config_.maximum_chunk_count * state.words);
    state.airborne.reserve(config_.maximum_chunk_count * state.words);
    state.dropping.reserve(config_.maximum_chunk_count * state.words);
    state.chasm.reserve(config_.maximum_chunk_count * state.words);
}

bool World::pressure_bulk_falling(std::int64_t x, std::int64_t y) const noexcept {
    if (pressure_bulk_ == nullptr) return false;
    const auto& state = *pressure_bulk_;
    const auto at = address(x, y);
    // Moved by gravity in the last column pass (saved), or in a falling run
    // (as this tick's covered pass found it while the bulk pass runs, else
    // read from the current cells).
    if (const auto* chunk = find_chunk(at.chunk);
        chunk != nullptr && chunk->pressure != nullptr && chunk->pressure->fall[at.index] != 0U)
        return true;
    if (!state.bits_current) {
        // Outside the bulk pass (Ballistic Water advances before it): a falling
        // run read from the current cells, Water down to open, resident Empty
        // within kFallingWalk cells. Last tick's covered bits are not saved, so
        // reading them here made a restored World diverge.
        constexpr std::int64_t kFallingWalk = 96;
        const bool masks = !transient_obstacles_->occupied_indices.empty();
        for (std::int64_t k = 1; k <= kFallingWalk; ++k) {
            if (masks && obstacle_at(x, y + k) != 0U) return false;
            const auto below = address(x, y + k);
            const auto* chunk = find_chunk(below.chunk);
            if (chunk == nullptr) return false;
            const auto m = chunk->cells[below.index].material_value();
            if (m == Material::Empty) return true;
            if (m != Material::Water) return false;
        }
        return false;
    }
    const auto it = std::lower_bound(state.slots.begin(), state.slots.end(), at.chunk, [](const auto& slot, const ChunkCoord& c) {
        return slot.coord.x != c.x ? slot.coord.x < c.x : slot.coord.y < c.y;
    });
    if (it == state.slots.end() || !(it->coord == at.chunk)) return false;
    const auto slot = static_cast<std::size_t>(it - state.slots.begin());
    if ((slot + 1U) * state.words > state.airborne.size()) return false;
    return ((state.airborne[slot * state.words + at.index / 64U] >> (at.index % 64U)) & 1U) != 0U;
}

std::uint8_t World::pressure_bulk_fall_speed(std::int64_t x,std::int64_t y) const noexcept {
    if (pressure_bulk_==nullptr) return 0;
    const auto at=address(x,y);
    const auto* chunk=find_chunk(at.chunk);
    return chunk && chunk->cells[at.index].material_value()==Material::Water
        ? chunk->pressure->fall[at.index] : 0;
}

void World::advance_pressure_bulk(TickStats& stats) {
    using P = PressureFlowParameters;
    auto& state = *pressure_bulk_;
    ++state.ticks;
    // Ballistic Water advances before this pass and must not read last tick's
    // unsaved falling-run bits (a restored World has none): see bits_current.
    struct BitsScope {
        bool& flag;
        ~BitsScope() { flag = false; }
    } bits_scope{state.bits_current};
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto block = config_.activity_block_size;
    const auto blocks_per_axis = (size + block - 1) / block;
    const auto maximum = static_cast<std::int64_t>(config_.water_experiment_policy.maximum());
    const auto words = state.words;

    // ---- Owner: the solve set is every active chunk plus its resident
    // 8-neighbourhood (receivers only), so every write lands in an owned slot.
    state.slots.clear();
    for (const auto& [coord, chunk] : chunks_) {
        if (!chunk->active || chunk->pressure == nullptr) continue;
        for (std::int64_t dy = -1; dy <= 1; ++dy)
            for (std::int64_t dx = -1; dx <= 1; ++dx) {
                auto* other = find_chunk({coord.x + dx, coord.y + dy});
                if (other == nullptr || other->pressure == nullptr) continue;
                auto& slot = state.slots.emplace_back();
                slot.chunk = other;
                slot.coord = {coord.x + dx, coord.y + dy};
            }
    }
    if (state.slots.empty()) return;
    std::sort(state.slots.begin(), state.slots.end(), [](const auto& a, const auto& b) {
        return a.coord.x != b.coord.x ? a.coord.x < b.coord.x : a.coord.y < b.coord.y;
    });
    state.slots.erase(std::unique(state.slots.begin(), state.slots.end(),
                                  [](const auto& a, const auto& b) { return a.coord == b.coord; }), state.slots.end());
    const auto slot_count = state.slots.size();
    state.changed.assign(slot_count * words, 0U);
    state.live.assign(slot_count * words, 0U);
    state.covered.assign(slot_count * words, 0U);
    state.airborne.assign(slot_count * words, 0U);
    state.dropping.assign(slot_count * words, 0U);
    state.chasm.assign(slot_count * words, 0U);
    // Processable blocks: active and inside the selected cores.
    for (auto& slot : state.slots) {
        if (!slot.chunk->active) continue;
        for (std::int32_t b = 0; b < blocks_per_axis * blocks_per_axis && b < 16; ++b) {
            if (!slot.chunk->activity_blocks[static_cast<std::size_t>(b)].active) continue;
            const auto bounds = block_core_range(slot.coord, static_cast<std::size_t>(b));
            const auto clipped = clip_core_range(bounds, selected_core_region_);
            if (clipped.min_x <= clipped.max_x && clipped.min_y <= clipped.max_y)
                slot.processable = static_cast<std::uint16_t>(slot.processable | (1U << b));
        }
    }
    state.column_tasks.clear();
    for (auto& list : state.column_parity) list.clear();
    for (std::size_t i = 0; i < slot_count;) {
        auto j = i;
        while (j < slot_count && state.slots[j].coord.x == state.slots[i].coord.x) ++j;
        state.column_parity[static_cast<std::size_t>(state.slots[i].coord.x & 1)].push_back(state.column_tasks.size());
        state.column_tasks.push_back({i, j - i});
        i = j;
    }
    state.by_row.resize(slot_count);
    for (std::size_t i = 0; i < slot_count; ++i) state.by_row[i] = i;
    std::sort(state.by_row.begin(), state.by_row.end(), [&](std::size_t a, std::size_t b) {
        const auto& ca = state.slots[a].coord; const auto& cb = state.slots[b].coord;
        return ca.y != cb.y ? ca.y < cb.y : ca.x < cb.x;
    });
    state.row_tasks.clear();
    constexpr std::int32_t kBand = 16;
    for (std::size_t i = 0; i < slot_count;) {
        auto j = i;
        while (j < slot_count && state.slots[state.by_row[j]].coord.y == state.slots[state.by_row[i]].coord.y) ++j;
        for (std::int32_t row = 0; row < size; row += kBand)
            state.row_tasks.push_back({i, j - i, row, std::min(size, row + kBand)});
        i = j;
    }
    if (state.scratch.size() < state.row_tasks.size()) {
        state.scratch.resize(state.row_tasks.size());
        // Stream lips (<= pour) plus inertia face lips (<= 4x pour): no tick-time growth.
        for (auto& rs : state.scratch) rs.lips.reserve(5 * PressureBulkState::kLipMaxPerTask);
    }
    const auto lip_per_task = static_cast<std::size_t>(config_.pressure_bulk_ballistic_pour);
    const bool lip_release = lip_per_task != 0U && config_.ballistic_water.enabled;
    // Owner option: sideways inertia (up to kFlowCells per tick), smoothed body
    // pressure gradient, Bernoulli face launches and fewer edge moves.
    const bool inertia = config_.pressure_bulk_inertia;
    // Inertia face launches empty their cells during the row pass, so each band
    // may take only its share of the free parcel slots (no Water can be left
    // without a parcel), at most 4x pour. Set just before the row pass.
    std::size_t face_allowance = 0;
    if (state.runs.size() < state.column_tasks.size()) state.runs.resize(state.column_tasks.size());
    if (state.pending.size() < state.column_tasks.size()) state.pending.resize(state.column_tasks.size());
    if (state.falling.size() < state.column_tasks.size()) state.falling.resize(state.column_tasks.size());
    if (state.carry.size() < state.column_tasks.size()) state.carry.resize(state.column_tasks.size());
    if (state.blob.size() < state.column_tasks.size()) state.blob.resize(state.column_tasks.size());
    const auto slot_of = [&](ChunkCoord coord) -> std::size_t {
        const auto it = std::lower_bound(state.slots.begin(), state.slots.end(), coord, [](const auto& s, const ChunkCoord& c) {
            return s.coord.x != c.x ? s.coord.x < c.x : s.coord.y < c.y;
        });
        return it != state.slots.end() && it->coord == coord ? static_cast<std::size_t>(it - state.slots.begin())
                                                             : std::numeric_limits<std::size_t>::max();
    };
    const auto bit_set = [&](std::vector<std::uint64_t>& bits, std::size_t slot, std::size_t index) {
        bits[slot * words + index / 64U] |= std::uint64_t{1} << (index % 64U);
    };
    const auto bit_set_shared = [&](std::vector<std::uint64_t>& bits, std::size_t slot, std::size_t index) {
        std::atomic_ref<std::uint64_t>(bits[slot * words + index / 64U])
            .fetch_or(std::uint64_t{1} << (index % 64U), std::memory_order_relaxed);
    };
    const auto bit_test = [&](const std::vector<std::uint64_t>& bits, std::size_t slot, std::size_t index) {
        return (bits[slot * words + index / 64U] >> (index % 64U)) & 1U;
    };
    const auto processable = [&](const PressureBulkState::Slot& slot, std::int32_t lx, std::int32_t ly) {
        const auto b = (ly / block) * blocks_per_axis + lx / block;
        return b < 16 && ((slot.processable >> b) & 1U) != 0U;
    };
    // Write helpers keep the PressureFlow sidecar consistent with Water
    // appearing (fresh) and leaving (vacuum), as the PF kernel does.
    // (visible, overfill) of a cell; Empty is (0, 0).
    const auto set_mass_into = [&](Chunk& target_chunk, auto& acc, std::size_t slot_index, std::size_t at,
                                   std::int64_t before, std::int64_t after, std::int64_t before_over,
                                   std::int64_t after_over, bool shared_bits = false) {
        auto& cell = target_chunk.cells[at];
        auto& side = target_chunk.pressure->cells[at];
        acc.overfill_delta += after_over - before_over;
        if (after == 0 && after_over == 0) {
            cell = Chunk::Cell::for_material(Material::Empty);
            side = {};
            side.gas = kVacuumLabel;
            target_chunk.pressure->fall[at] = 0;
            --acc.non_empty_delta;
        } else {
            if (before == 0 && before_over == 0) {
                cell = Chunk::Cell::for_material(Material::Water);
                cell.set_state_b(0);
                side = {};
                target_chunk.pressure->fall[at] = 0;
                ++acc.non_empty_delta;
            }
            cell.set_state_a(static_cast<std::uint16_t>(after));
            side.overfill = static_cast<std::uint16_t>(after_over);
        }
        cell.set_epoch(update_epoch_);
        acc.any_changed = true;
        if (shared_bits) bit_set_shared(state.changed, slot_index, at);
        else bit_set(state.changed, slot_index, at);
    };
    const auto set_mass = [&](PressureBulkState::Slot& slot, std::size_t slot_index, std::size_t at,
                              std::int64_t before, std::int64_t after, std::int64_t before_over = 0,
                              std::int64_t after_over = 0) {
        set_mass_into(*slot.chunk, slot, slot_index, at, before, after, before_over, after_over);
    };

    // ---- Pass 1: columns. ----
    struct Context { World* world; void* fn; };
    // Row-major sweeps: every operation touches only its own world column, so
    // visiting a chunk row by row (bottom-up) gives the same result as column
    // by column while reading memory contiguously.
    const auto column_task = [&](std::size_t task_index) {
        const auto& task = state.column_tasks[task_index];
        const bool has_masks = !transient_obstacles_->occupied_indices.empty();
        const auto masked = [&](std::int64_t x, std::int64_t y) { return has_masks && obstacle_at(x, y) != 0U; };
        constexpr std::int64_t kNotchDepth = 8;
        // The cell at (slot si, row ly) of this task's chunk column, following
        // contiguous slots up or down; null outside the task.
        struct Ref { PressureBulkState::Slot* slot = nullptr; std::size_t index = 0; std::size_t at = 0; };
        const auto locate = [&](std::size_t si, std::int32_t ly, std::int32_t lx) {
            Ref ref;
            while (ly < 0) {
                if (si == task.first || state.slots[si - 1].coord.y + 1 != state.slots[si].coord.y) return ref;
                --si; ly += size;
            }
            while (ly >= size) {
                if (si + 1 >= task.first + task.count || state.slots[si + 1].coord.y != state.slots[si].coord.y + 1) return ref;
                ++si; ly -= size;
            }
            ref.slot = &state.slots[si];
            ref.index = si;
            ref.at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
            return ref;
        };
        // Accelerated falls: a falling run (Water over open, resident Empty)
        // moves as a unit by its lowest cell's speed, which gains gravity each
        // tick up to Ballistic Water's cap, so pours and falling bodies speed
        // up instead of sliding down one row per tick. Bottom-up, the lowest
        // cell checks its path; the cells above it in the run follow by the
        // same shift into cells the run vacated (or the checked path).
        auto& carry = state.carry[task_index];
        carry.assign(static_cast<std::size_t>(size), {});
        auto& blob = state.blob[task_index];
        blob.assign(static_cast<std::size_t>(size), 0);
        const auto move_cell = [&](const Ref& from, const Ref& to, std::uint8_t speed) {
            const auto mass = static_cast<std::int64_t>(from.slot->chunk->cells[from.at].state_a_value());
            auto& from_side = from.slot->chunk->pressure->cells[from.at];
            const auto over = static_cast<std::int64_t>(from_side.overfill);
            const auto flow = from_side.flow;
            set_mass(*to.slot, to.index, to.at, 0, mass, 0, over);
            to.slot->chunk->pressure->cells[to.at].flow = flow;
            to.slot->chunk->pressure->fall[to.at] = speed;
            set_mass(*from.slot, from.index, from.at, mass, 0, over, 0);
            from.slot->moved += static_cast<std::uint64_t>(mass + over);
        };
        // Gravity, bottom-up over the slots of this chunk column, as the
        // PressureFlow kernel: straight down, then diagonally (deterministic
        // side first). A diagonal fall out of the chunk column writes the
        // neighbour column's edge cell; columns of one parity run together, so
        // that neighbour is never being solved at the same time.
        for (auto k = task.count; k-- > 0;) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            if (slot.processable == 0U) continue;
            const auto origin_x = slot.coord.x * size, origin_y = slot.coord.y * size;
            // Moves Water from (lx, ly) into (lx + dx, ly + 1); false when
            // nothing moved.
            const auto fall = [&](std::int32_t lx, std::int32_t ly, std::int32_t dx) {
                const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                auto& cell = slot.chunk->cells[at];
                const auto x = origin_x + lx, y = origin_y + ly;
                auto tlx = lx + dx, tly = ly + 1;
                auto cx = slot.coord.x, cy = slot.coord.y;
                const bool cross = tlx < 0 || tlx >= size;
                if (tlx < 0) { tlx += size; --cx; } else if (tlx >= size) { tlx -= size; ++cx; }
                if (tly >= size) { tly -= size; ++cy; }
                PressureBulkState::Slot* below = &slot;
                std::size_t below_index = slot_index;
                if (cross) {
                    below_index = slot_of({cx, cy});
                    if (below_index == std::numeric_limits<std::size_t>::max()) return false;
                    below = &state.slots[below_index];
                } else if (cy != slot.coord.y) {
                    if (k + 1 >= task.count || state.slots[slot_index + 1].coord.y != cy) return false;
                    below = &state.slots[slot_index + 1];
                    below_index = slot_index + 1;
                }
                const auto below_at = static_cast<std::size_t>(tly) * stride + static_cast<std::size_t>(tlx);
                if (const auto body = obstacle_at(x + dx, y + 1); body != 0U) {
                    if (dx == 0) record_transient_contact(body, Material::Water, 0, 1, x, y);
                    return false;
                }
                auto& target = below->chunk->cells[below_at];
                const auto material = target.material_value();
                // Diagonally only into Empty: that fills holes and spreads piles,
                // while deficits inside a body still rise straight up (diagonal
                // top-ups would spread every deficit into a waking cone).
                if (material != Material::Empty && (dx != 0 || material != Material::Water)) return false;
                const auto source_mass = static_cast<std::int64_t>(cell.state_a_value());
                const auto source_over = static_cast<std::int64_t>(slot.chunk->pressure->cells[at].overfill);
                const auto target_mass = material == Material::Water ? static_cast<std::int64_t>(target.state_a_value()) : 0;
                const auto target_over = material == Material::Water
                    ? static_cast<std::int64_t>(below->chunk->pressure->cells[below_at].overfill) : 0;
                // The whole quantity falls into visible room below, overfill first
                // (PressureFlow take/give), so a partial cell is always refilled.
                const auto amount = std::min(source_mass + source_over, maximum - target_mass);
                if (amount <= 0) return false;
                const auto flow = slot.chunk->pressure->cells[at].flow;
                if (cross)
                    set_mass_into(*below->chunk, below->edge[dx > 0 ? 0 : 1], below_index, below_at, target_mass,
                                  target_mass + amount, target_over, target_over, true);
                else
                    set_mass(*below, below_index, below_at, target_mass, target_mass + amount, target_over, target_over);
                // A falling cell keeps its lateral momentum.
                if (target_mass == 0) below->chunk->pressure->cells[below_at].flow = flow;
                const auto from_over = std::min(amount, source_over);
                set_mass(slot, slot_index, at, source_mass, source_mass - (amount - from_over), source_over, source_over - from_over);
                slot.moved += static_cast<std::uint64_t>(amount);
                return true;
            };
            for (std::int32_t ly = size; ly-- > 0;) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    auto& peel = blob[static_cast<std::size_t>(lx)];
                    if (slot.chunk->cells[at].material_value() != Material::Water || !processable(slot, lx, ly)) { peel = 0; continue; }
                    const auto x = origin_x + lx, y = origin_y + ly;
                    if (masked(x, y)) { peel = 0; continue; }
                    // Blob release (inertia): once a face cell has spilled over an
                    // open drop this sweep, the face column above it peels off with
                    // it, outward and down, as one falling body, instead of only
                    // one cell per column per tick starting to fall.
                    const auto open_air = [&](std::int64_t ax, std::int64_t ay) {
                        if (material_at(ax, ay) != Material::Empty || masked(ax, ay)) return false;
                        const auto* open_chunk = find_chunk(address(ax, ay).chunk);
                        return open_chunk != nullptr &&
                               pressure_->gauge_of_label(open_chunk->pressure->cells[address(ax, ay).index].gas) <= 0;
                    };
                    if (peel != 0) {
                        if (open_air(x + peel, y) && open_air(x + peel, y + 1) && fall(lx, ly, peel)) continue;
                        peel = 0;
                    }
                    {
                        using B = PressureBulkState;
                        auto& carried = carry[static_cast<std::size_t>(lx)];
                        const Ref self{&slot, slot_index, at};
                        if (carried.shift > 0 && carried.next_y == y) {
                            // The target was vacated by the run or checked on its path,
                            // unless a diagonal fall has filled it since.
                            const auto to = locate(slot_index, ly + carried.shift, lx);
                            if (to.slot != nullptr && to.slot->chunk->cells[to.at].material_value() == Material::Empty) {
                                move_cell(self, to, carried.speed);
                                carried.next_y = y - 1;
                                continue;
                            }
                        }
                        carried.shift = 0;
                        const auto open = [&](std::int32_t d) {
                            const auto r = locate(slot_index, ly + d, lx);
                            return r.slot != nullptr && r.slot->chunk->cells[r.at].material_value() == Material::Empty &&
                                   !masked(x, y + d);
                        };
                        auto& speed_here = slot.chunk->pressure->fall[at];
                        if (open(1) && slot.chunk->pressure->cells[at].overfill == 0) {
                            const auto speed = std::max<std::int32_t>(B::kFallUnit, speed_here);
                            auto rows = speed / B::kFallUnit;
                            // One rounding draw per tick for every run, so runs falling
                            // side by side at one speed stay level with each other.
                            if ((speed % B::kFallUnit) * 16 > static_cast<std::int32_t>(deterministic_random(0, 0, 233U))) ++rows;
                            std::int32_t moved = 1;
                            while (moved < rows && open(moved + 1)) ++moved;
                            const auto next = static_cast<std::uint8_t>(std::min(B::kFallMax, speed + B::kFallGravity));
                            move_cell(self, locate(slot_index, ly + moved, lx), next);
                            carried = {y - 1, moved, next};
                            continue;
                        }
                        if (speed_here > 2 * B::kFallUnit) {
                            // Landing: the impact speed turns sideways (a splash), so
                            // a pour spreads where it lands instead of piling up.
                            auto& side_cell = slot.chunk->pressure->cells[at];
                            const auto splash = std::min<std::int64_t>((inertia ? B::kFlowCells : 1) * P::kFlowScale,
                                (static_cast<std::int64_t>(speed_here) - B::kFallUnit) * P::kFlowScale / (4 * B::kFallUnit));
                            const auto dir = side_cell.flow != 0 ? (side_cell.flow > 0 ? 1 : -1) : deterministic_direction(x, y);
                            if (splash > (side_cell.flow < 0 ? -side_cell.flow : side_cell.flow))
                                side_cell.flow = static_cast<std::int16_t>(dir * splash);
                        }
                        speed_here = 0;
                    }
                    (void)fall(lx, ly, 0);
                    if (slot.chunk->cells[at].material_value() != Material::Water) continue;
                    // Only an uncovered cell (surface, spray, an edge it pours over)
                    // falls diagonally: under Water that would open a hole the
                    // whole column above has to refill.
                    const Chunk* upper_chunk = slot.chunk;
                    std::size_t upper_at = at - stride;
                    if (ly == 0) {
                        upper_chunk = k > 0 && state.slots[slot_index - 1].coord.y + 1 == slot.coord.y
                            ? state.slots[slot_index - 1].chunk : find_chunk({slot.coord.x, slot.coord.y - 1});
                        upper_at = static_cast<std::size_t>(size - 1) * stride + static_cast<std::size_t>(lx);
                    }
                    const bool covered = upper_chunk != nullptr &&
                        upper_chunk->cells[upper_at].material_value() == Material::Water && !masked(x, y - 1);
                    const auto side = deterministic_direction(x, y);
                    if (covered) {
                        // Both a notch and a brink need Empty diagonally below; inside
                        // the chunk, test that directly before any map lookup.
                        if (lx > 0 && lx + 1 < size && ly + 1 < size) {
                            const auto below_row = at + stride;
                            if (slot.chunk->cells[below_row - 1].material_value() != Material::Empty &&
                                slot.chunk->cells[below_row + 1].material_value() != Material::Empty) continue;
                        }
                        // Brink: beside an open drop (Empty beside and below it, at
                        // atmospheric pressure) a covered cell spills out
                        // diagonally; the column above then follows it down in
                        // this sweep, so a face over a lip draws down instead of
                        // standing as a wall. One spill per column per tick.
                        bool spilled = false;
                        for (const auto d : {side, -side}) {
                            if (material_at(x + d, y) != Material::Empty || material_at(x + d, y + 1) != Material::Empty ||
                                masked(x + d, y) || masked(x + d, y + 1)) continue;
                            const auto* open_chunk = find_chunk(address(x + d, y + 1).chunk);
                            if (open_chunk == nullptr) continue;
                            const auto label = open_chunk->pressure->cells[address(x + d, y + 1).index].gas;
                            if (pressure_->gauge_of_label(label) > 0) continue;
                            if (fall(lx, ly, d)) {
                                spilled = true;
                                if (inertia) peel = static_cast<std::int8_t>(d);
                                break;
                            }
                        }
                        if (spilled) continue;
                        // A covered cell only drops sideways into a notch (an Empty cell
                        // walled on both sides and supported below), which the column
                        // above then refills; open faces collapse from their top.
                        for (const auto d : {side, -side}) {
                            if (material_at(x + d, y + 1) != Material::Empty || material_at(x + d, y + 2) == Material::Empty ||
                                material_at(x + 2 * d, y + 1) == Material::Empty) continue;
                            // Near the surface only: the refill shifts the Water above.
                            bool shallow = false;
                            for (std::int64_t k = 2; k <= kNotchDepth && !shallow; ++k)
                                shallow = material_at(x, y - k) != Material::Water;
                            if (shallow && fall(lx, ly, d)) break;
                        }
                        continue;
                    }
                    (void)fall(lx, ly, side);
                    if (slot.chunk->cells[at].material_value() != Material::Water) continue;
                    (void)fall(lx, ly, -side);
                }
            }
        }
        // Compaction, bottom-up: a vertically touching run of Water settles
        // its quantity into its lowest cells, so a fragmented body (partial
        // cells left by fast lateral flux) does not slide down as stripes.
        // Quantity only moves down inside its own run (overfill first, as
        // PressureFlow's take), the emptied cells end up at the run's top,
        // and a write cell only ever gains visible quantity. A body mask or a
        // sleeping block ends the run.
        {
            constexpr std::int32_t kFallingRun = -2;  // RunEnd::ly inside a falling run
            auto& runs = state.runs[task_index];
            runs.assign(static_cast<std::size_t>(size), {});
            for (auto k = task.count; k-- > 0;) {
                const auto slot_index = task.first + k;
                auto& slot = state.slots[slot_index];
                if (slot.processable == 0U ||
                    (k + 1 < task.count && state.slots[slot_index + 1].coord.y != slot.coord.y + 1)) {
                    for (auto& run : runs) run.ly = -1;
                    if (slot.processable == 0U) continue;
                }
                const auto origin_x = slot.coord.x * size, origin_y = slot.coord.y * size;
                // The cell directly above a run cell: same slot, or the next
                // slot up (a run reaching it proves it is contiguous).
                const auto above = [&](const PressureBulkState::RunEnd& at) -> PressureBulkState::RunEnd {
                    return at.ly > 0 ? PressureBulkState::RunEnd{at.slot, at.ly - 1}
                                     : PressureBulkState::RunEnd{at.slot - 1, size - 1};
                };
                for (std::int32_t ly = size; ly-- > 0;) {
                    for (std::int32_t lx = 0; lx < size; ++lx) {
                        const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                        auto& cell = slot.chunk->cells[at];
                        auto& run = runs[static_cast<std::size_t>(lx)];
                        if (cell.material_value() != Material::Water || !processable(slot, lx, ly) ||
                            masked(origin_x + lx, origin_y + ly)) {
                            run.ly = -1;
                            continue;
                        }
                        if (run.ly == kFallingRun) continue;
                        if (run.ly < 0) {
                            // A run resting on Empty is falling: it keeps its shape.
                            // (The world's edge or a body below is support.)
                            const auto bx = origin_x + lx, by = origin_y + ly + 1;
                            if (find_chunk(address(bx, by).chunk) != nullptr && material_at(bx, by) == Material::Empty &&
                                !masked(bx, by))
                                run.ly = kFallingRun;
                            else run = {slot_index, ly};
                            continue;
                        }
                        auto& side = slot.chunk->pressure->cells[at];
                        auto visible = static_cast<std::int64_t>(cell.state_a_value());
                        auto over = static_cast<std::int64_t>(side.overfill);
                        const auto flow = side.flow;
                        auto& write_slot = state.slots[run.slot];
                        const auto write_at = static_cast<std::size_t>(run.ly) * stride + static_cast<std::size_t>(lx);
                        const auto write_mass = static_cast<std::int64_t>(write_slot.chunk->cells[write_at].state_a_value());
                        if (write_mass < maximum) {  // an open write cell holds no overfill
                            const auto fill = std::min(visible + over, maximum - write_mass);
                            const auto from_over = std::min(fill, over);
                            set_mass(write_slot, run.slot, write_at, write_mass, write_mass + fill);
                            set_mass(slot, slot_index, at, visible, visible - (fill - from_over), over, over - from_over);
                            slot.moved += static_cast<std::uint64_t>(fill);
                            visible -= fill - from_over;
                            over -= from_over;
                            if (visible + over == 0) continue;  // emptied: the write cell stays open
                        }
                        // The write cell is full: the remainder settles just above it.
                        const auto next = above(run);
                        if (next.slot == slot_index && next.ly == ly) { run = next; continue; }
                        auto& next_slot = state.slots[next.slot];
                        const auto next_at = static_cast<std::size_t>(next.ly) * stride + static_cast<std::size_t>(lx);
                        const auto quantity = visible + over;
                        set_mass(next_slot, next.slot, next_at, 0, std::min(quantity, maximum), 0,
                                 quantity - std::min(quantity, maximum));
                        next_slot.chunk->pressure->cells[next_at].flow = flow;
                        set_mass(slot, slot_index, at, visible, 0, over, 0);
                        slot.moved += static_cast<std::uint64_t>(quantity);
                        run = next;
                    }
                }
            }
        }
        // Overfill relay, bottom-up, per touching run of Water: each run
        // carries all of its overfill upward in one sweep (incompressible
        // transmission), filling unsaturated cells on the way. At the run's
        // free top the rest rises as up to kVentCells new cells; whatever is
        // left (under a lid, a body, or beyond the vent) settles back into the
        // run's saturated cells from the top down.
        auto& pending = state.pending[task_index];
        pending.assign(static_cast<std::size_t>(size), 0);
        const auto run_cell = [&](const Ref& r, std::int32_t lx, std::int32_t ly_world) {
            return r.slot != nullptr && r.slot->processable != 0U &&
                   r.slot->chunk->cells[r.at].material_value() == Material::Water &&
                   processable(*r.slot, lx, static_cast<std::int32_t>(r.at / stride)) &&
                   !masked(r.slot->coord.x * size + lx, ly_world);
        };
        for (auto k = task.count; k-- > 0;) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            if (slot.processable == 0U) continue;
            const auto origin_y = slot.coord.y * size;
            for (std::int32_t ly = size; ly-- > 0;) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    const Ref self{&slot, slot_index, at};
                    if (!run_cell(self, lx, origin_y + ly)) continue;
                    auto& carried = pending[static_cast<std::size_t>(lx)];
                    auto& side = slot.chunk->pressure->cells[at];
                    const auto visible = static_cast<std::int64_t>(slot.chunk->cells[at].state_a_value());
                    const auto over = static_cast<std::int64_t>(side.overfill);
                    if (carried == 0 && over == 0) continue;
                    auto quantity = carried + over;
                    const auto absorbed = std::min(quantity, maximum - visible);
                    quantity -= absorbed;
                    if (absorbed != 0 || over != 0)
                        set_mass(slot, slot_index, at, visible, visible + absorbed, over, 0);
                    const auto above = locate(slot_index, ly - 1, lx);
                    if (run_cell(above, lx, origin_y + ly - 1)) { carried = quantity; continue; }
                    carried = 0;
                    if (quantity == 0) continue;
                    // Run top: vent half a cell or more into the lowest open surface
                    // cell of this column or its neighbours (within this chunk
                    // column), so vented Water fills hollows instead of stacking a
                    // spike; never into a gas pocket beyond what its gauge allows.
                    if (quantity >= maximum / 2) {
                        Ref best;
                        std::int32_t best_row = std::numeric_limits<std::int32_t>::min();
                        for (const auto dx : {0, -1, 1, -2, 2}) {
                            const auto cx = lx + dx;
                            if (cx < 0 || cx >= size) continue;
                            // The lowest Empty cell in rows ly-1 .. ly+3 of column cx with
                            // support below and an open path from the run's top row.
                            for (std::int32_t row = ly + 3; row >= ly - 1; --row) {
                                if (row <= best_row) break;
                                const auto cell_ref = locate(slot_index, row, cx);
                                const auto below = locate(slot_index, row + 1, cx);
                                if (cell_ref.slot == nullptr || below.slot == nullptr) continue;
                                if (cell_ref.slot->chunk->cells[cell_ref.at].material_value() != Material::Empty) continue;
                                if (below.slot->chunk->cells[below.at].material_value() == Material::Empty) continue;
                                const auto wx = cell_ref.slot->coord.x * size + cx, wy = origin_y + row;
                                // Never above both neighbouring surfaces (no growing spike).
                                if (material_at(wx - 1, wy) == Material::Empty && material_at(wx + 1, wy) == Material::Empty &&
                                    material_at(wx - 1, wy + 1) == Material::Empty && material_at(wx + 1, wy + 1) == Material::Empty)
                                    continue;
                                if (masked(wx, wy)) continue;
                                if (pressure_->gauge_of_label(cell_ref.slot->chunk->pressure->cells[cell_ref.at].gas) >
                                    quantity) continue;
                                best = cell_ref; best_row = row;
                                break;
                            }
                        }
                        if (best.slot != nullptr) {
                            const auto put = std::min(quantity, maximum);
                            set_mass(*best.slot, best.index, best.at, 0, put);
                            quantity -= put;
                            slot.moved += static_cast<std::uint64_t>(put);
                        }
                    }
                    // The rest settles back into the run's saturated cells.
                    for (std::int32_t d = 0; quantity > 0; ++d) {
                        const auto down = locate(slot_index, ly + d, lx);
                        if (!run_cell(down, lx, origin_y + ly + d)) break;
                        auto& cell = down.slot->chunk->cells[down.at];
                        auto& cell_side = down.slot->chunk->pressure->cells[down.at];
                        const auto v_now = static_cast<std::int64_t>(cell.state_a_value());
                        const auto o_now = static_cast<std::int64_t>(cell_side.overfill);
                        if (v_now < maximum) continue;
                        const auto put = std::min(quantity, maximum - o_now);
                        if (put <= 0) continue;
                        set_mass(*down.slot, down.index, down.at, v_now, v_now, o_now, o_now + put);
                        quantity -= put;
                    }
                }
            }
        }
    };
    // Pre-pass (column tasks, read-only cells): covered bits (Water directly
    // above Water) and the block rows that hold Water, for the row pass.
    const auto covered_task = [&](std::size_t task_index) {
        const auto& task = state.column_tasks[task_index];
        const bool has_masks = !transient_obstacles_->occupied_indices.empty();
        const auto masked = [&](std::int64_t x, std::int64_t y) { return has_masks && obstacle_at(x, y) != 0U; };
        for (std::size_t k = 0; k < task.count; ++k) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            slot.water_rows = 0;
            if (slot.processable == 0U) continue;
            const Chunk* upper = k > 0 && state.slots[slot_index - 1].coord.y + 1 == slot.coord.y
                ? state.slots[slot_index - 1].chunk : find_chunk({slot.coord.x, slot.coord.y - 1});
            for (std::int32_t ly = 0; ly < size; ++ly) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                        if (slot.chunk->cells[at].material_value() != Material::Water) continue;
                    slot.water_rows = static_cast<std::uint8_t>(slot.water_rows | (1U << (ly / block)));
                        const auto x = slot.coord.x * size + lx, y = slot.coord.y * size + ly;
                        bool above_water = false;
                        if (!masked(x, y - 1)) {
                            if (ly > 0) above_water = slot.chunk->cells[at - stride].material_value() == Material::Water;
                            else if (upper != nullptr)
                                above_water = upper->cells[static_cast<std::size_t>(size - 1) * stride + static_cast<std::size_t>(lx)]
                                                  .material_value() == Material::Water;
                        }
                    if (above_water) bit_set(state.covered, slot_index, at);
                }
            }
        }
        // Airborne: Water in a falling run, i.e. a touching run of Water whose
        // lowest cell has open, resident Empty below. Such Water neither
        // compresses, compacts nor changes its sideways velocity. Dropping: the
        // run's lowest cell, which also never levels sideways.
        // Bottom-up per x: 0 support, 1 open Empty, 2 falling Water.
        auto& below = state.falling[task_index];
        below.assign(static_cast<std::size_t>(size), 0);
        for (auto k = task.count; k-- > 0;) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            if (k + 1 == task.count || state.slots[slot_index + 1].coord.y != slot.coord.y + 1) {
                // The row under this chunk: open only if resident Empty.
                const auto* lower = find_chunk({slot.coord.x, slot.coord.y + 1});
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto bx = slot.coord.x * size + lx, by = (slot.coord.y + 1) * size;
                    below[static_cast<std::size_t>(lx)] =
                        lower != nullptr && lower->cells[static_cast<std::size_t>(lx)].material_value() == Material::Empty &&
                        !masked(bx, by) ? 1 : 0;
                }
            }
            for (std::int32_t ly = size; ly-- > 0;) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    auto& state_below = below[static_cast<std::size_t>(lx)];
                    const auto material = slot.chunk->cells[at].material_value();
                    const bool body = masked(slot.coord.x * size + lx, slot.coord.y * size + ly);
                    if (material == Material::Water && !body) {
                        if (state_below == 1) bit_set(state.dropping, slot_index, at);
                        state_below = state_below != 0 ? 2 : 0;
                        if (state_below == 2) bit_set(state.airborne, slot_index, at);
                    } else {
                        // Chasm: open Empty over open Empty (a drop beside a lip).
                        if (material == Material::Empty && !body && state_below == 1) bit_set(state.chasm, slot_index, at);
                        state_below = material == Material::Empty && !body ? 1 : 0;
                    }
                }
            }
        }
    };

    // ---- Pass 2: rows. ----
    const auto row_task = [&](std::size_t task_index) {
        const auto& task = state.row_tasks[task_index];
        auto& scratch = state.scratch[task_index];
        scratch.lips.clear();
        scratch.face_lips = 0;
        // Open faces: Water with at least kFaceHead rows of head beside open
        // Empty (or a falling sheet) leaves at its Torricelli speed.
        constexpr std::int64_t kFaceHead = 4;
        // Real open faces: open air (or a falling sheet) this many cells out.
        constexpr std::int64_t kFaceOpenCells = 8;
        // Full sideways push within this many cells of a real open face (inertia),
        // tapering to half: kPushTaper[distance] in sixteenths.
        constexpr std::int64_t kPushReach = 160;
        static constexpr auto kPushTaper = [] {
            std::array<std::int64_t, 256> t{};
            for (std::size_t d = 0; d < t.size(); ++d)
                t[d] = 8 + 8 * std::max<std::int64_t>(0, kPushReach - static_cast<std::int64_t>(d)) / kPushReach;
            return t;
        }();
        // Edge zones: Water within kEdgeZone cells of an open face gets
        // kEdgeSweeps extra sideways moves per tick (up to 1 + kEdgeSweeps cells
        // per tick there), so the last stretch before a lip runs faster than the
        // body behind it and the surface draws down over the lip.
        // With inertia the zone's extra moves taper linearly from full at the
        // face to none at the zone's end, so approach speed ramps up smoothly
        // instead of stepping at the zone boundary (a second wall).
        const std::size_t kEdgeZone = inertia ? 48 : 16;
        // With inertia the faster body needs fewer extra edge moves.
        const int kEdgeSweeps = inertia ? 4 : 6;
        // Inertia: supported Water keeps up to kFastCells cells per tick of
        // sideways velocity; each cell per tick above one is one more transport
        // sweep over the runs of Water that fast (sweep 0 moves at most one).
        // (pressure_bulk_inertia; otherwise one cell per tick).
        const std::int64_t kFastCells = inertia ? PressureBulkState::kFlowCells : 1;
        const std::int64_t kFast = kFastCells * P::kFlowScale;
        // Head (and air gauge) units count kHeadScale times in the sideways
        // push, so the body spreads with half Ballistic Water's gravity (the
        // PF constants give about 1/8); overfill stiffness keeps its weight.
        // (inertia: 16, a strong push; the body is smoothed and cells may carry
        // up to kBulkFlowCells per tick, so it stays stable.)
        const std::int64_t kHeadScale = inertia ? 16 : 4;
        // Sideways pressure gradient over kGradRadius cells each side (1: the
        // PressureFlow stencil). Column heads under a ragged surface jump from
        // cell to cell; connected Water's pressure is smooth, so a wider window
        // lets the body's real slope drive it instead of cell-scale noise. The
        // window stops at solids and unresident cells (never across a wall).
        // pressure_bulk_inertia only; otherwise the stencil.
        const std::int64_t kGradRadius = inertia ? 8 : 1;
        // Lay out the task's chunks along x; gaps between slots stay solid.
        const auto first_slot = state.by_row[task.first];
        const auto last_slot = state.by_row[task.first + task.count - 1];
        const auto first_x = state.slots[first_slot].coord.x * size;
        const auto width = static_cast<std::size_t>((state.slots[last_slot].coord.x - state.slots[first_slot].coord.x + 1) * size);
        for (auto* v : {&scratch.mass, &scratch.over, &scratch.flow, &scratch.out, &scratch.proposed}) v->assign(width, 0);
        scratch.dir.assign(width, 0);
        scratch.air.assign(width, 0);
        scratch.drop.assign(width, 0);
        scratch.fall.assign(width, 0);
        scratch.kind.assign(width, 0);
        scratch.chunk.assign(width, nullptr);
        scratch.index.assign(width, 0);
        auto& slot_at = scratch.slot_at;
        slot_at.assign(width / static_cast<std::size_t>(size), std::numeric_limits<std::size_t>::max());
        scratch.acc.assign(slot_at.size(), {});
        scratch.sample.assign(width, 0);
        scratch.sample_ok.assign(width, 0);
        scratch.gap.assign(width, 0);
        for (std::size_t k = 0; k < task.count; ++k) {
            const auto s = state.by_row[task.first + k];
            slot_at[static_cast<std::size_t>(state.slots[s].coord.x * size - first_x) / static_cast<std::size_t>(size)] = s;
        }
        const auto row_y0 = state.slots[first_slot].coord.y * size;
        // B2 only (PressureFlow uses kOverfillStiffnessRows = 0): each overfill
        // unit adds this many head units, so compressed Water pushes sideways.
        constexpr std::int64_t stiffness = 4;
        const bool has_masks = !transient_obstacles_->occupied_indices.empty();
        for (std::int32_t ly = task.first_row; ly < task.last_row; ++ly) {
            const auto y = row_y0 + ly;
            // Skip a row no processable block crosses (sparse-Water canvases).
            const auto row_mask = static_cast<std::uint16_t>(((1U << blocks_per_axis) - 1U) << ((ly / block) * blocks_per_axis));
            bool any_work = false;
            for (const auto s : slot_at)
                if (s != std::numeric_limits<std::size_t>::max() && (state.slots[s].processable & row_mask) != 0U &&
                    ((state.slots[s].water_rows >> (ly / block)) & 1U) != 0U) any_work = true;
            if (!any_work) continue;
            // Sweep 0 covers the row. Then, per level k = 1 .. kFastCells - 1,
            // one transport sweep over each run of supported Water that left
            // sweep 0 faster than k cells per tick (moving only its excess over
            // k); then each edge zone (cells within kEdgeZone of the open faces
            // sweep 0 found; faces closer than two zone widths share one) gets
            // kEdgeSweeps transport-only sweeps.
            auto& face = scratch.face;
            face.assign(width, 0);
            auto& fast = scratch.fast;
            fast.assign(width, 0);
            bool any_face = false, any_fast = false;
            std::size_t next_zone = 0, zone_lo = 0, zone_hi = 0, next_run = 0;
            int zone_sweeps = kEdgeSweeps;
            std::int64_t level = 0;  // > 0: fast-level sweep; 0 in sweep 0 and zone sweeps
            for (int sweep = 0;; ++sweep) {
                const bool extra = sweep > 0;
                std::size_t lo = 0, hi = width;
                if (extra) {
                    bool picked = false;
                    if (level == 0 && sweep == 1) level = any_fast ? 1 : kFastCells;
                    while (!picked && level > 0 && level < kFastCells) {
                        while (next_run < width && fast[next_run] < level) ++next_run;
                        if (next_run >= width) { ++level; next_run = 0; continue; }
                        auto last = next_run;
                        while (last + 1 < width && (fast[last + 1] >= level || (last + 2 < width && fast[last + 2] >= level)))
                            last += fast[last + 1] >= level ? 1 : 2;
                        lo = next_run > 0 ? next_run - 1 : 0;
                        hi = std::min(width, last + 2);
                        next_run = hi;
                        picked = true;
                    }
                    if (!picked) {
                        level = 0;
                        if (!any_face || kEdgeSweeps == 0) break;
                        if (zone_sweeps >= kEdgeSweeps) {
                            while (next_zone < width && face[next_zone] == 0U) ++next_zone;
                            if (next_zone >= width) break;
                            auto last = next_zone;
                            for (auto j = next_zone; j < width && j <= last + 2 * kEdgeZone; ++j)
                                if (face[j] != 0U) last = j;
                            zone_lo = next_zone > kEdgeZone ? next_zone - kEdgeZone : 0;
                            zone_hi = std::min(width, last + kEdgeZone + 1);
                            next_zone = zone_hi;
                            zone_sweeps = 0;
                            if (inertia) {
                                auto& dist = scratch.edge_dist;
                                if (dist.size() < width) dist.resize(width);
                                constexpr std::int32_t kFar = 1 << 20;
                                std::int64_t near = -kFar;
                                for (auto q = zone_lo; q < zone_hi; ++q) {
                                    if (face[q] != 0U) near = static_cast<std::int64_t>(q);
                                    dist[q] = static_cast<std::int32_t>(std::min<std::int64_t>(kFar, static_cast<std::int64_t>(q) - near));
                                }
                                near = kFar + static_cast<std::int64_t>(width);
                                for (auto q = zone_hi; q-- > zone_lo;) {
                                    if (face[q] != 0U) near = static_cast<std::int64_t>(q);
                                    dist[q] = std::min<std::int32_t>(dist[q], static_cast<std::int32_t>(
                                        std::min<std::int64_t>(kFar, near - static_cast<std::int64_t>(q))));
                                }
                            }
                        }
                        ++zone_sweeps;
                        lo = zone_lo; hi = zone_hi;
                    }
                }
                const auto c_lo = lo / static_cast<std::size_t>(size);
                const auto c_hi = (hi - 1) / static_cast<std::size_t>(size) + 1;
                std::uint32_t gauge_label = std::numeric_limits<std::uint32_t>::max();
                std::int64_t gauge_value = 0;
                const auto block_row = static_cast<unsigned>(ly / block);
                const auto works = [&](std::size_t c) {
                    if (c >= slot_at.size() || slot_at[c] == std::numeric_limits<std::size_t>::max()) return false;
                    const auto& slot = state.slots[slot_at[c]];
                    return (slot.processable & row_mask) != 0U && ((slot.water_rows >> block_row) & 1U) != 0U;
                };
                for (std::size_t c = c_lo; c < c_hi; ++c) {
                    const auto s = slot_at[c];
                    const auto base = c * static_cast<std::size_t>(size);
                    // An extra sweep reads only its zone's cells.
                    const auto lx_begin = static_cast<std::int32_t>(std::max(lo, base) - base);
                    const auto lx_end = static_cast<std::int32_t>(std::min(hi, base + static_cast<std::size_t>(size)) - base);
                    // Only a processable segment and its two neighbours are read:
                    // Water moves at most one cell and samples two cells sideways.
                    const bool needed = works(c) || (c > 0 && works(c - 1)) || works(c + 1);
                    if (s == std::numeric_limits<std::size_t>::max() || !needed) {
                        const auto from = static_cast<std::ptrdiff_t>(base) + lx_begin;
                        std::fill_n(scratch.kind.begin() + from, lx_end - lx_begin, std::uint8_t{0});
                        std::fill_n(scratch.dir.begin() + from, lx_end - lx_begin, std::int8_t{0});
                        if (!extra) std::fill_n(scratch.gap.begin() + from, size, std::uint8_t{1});
                        continue;
                    }
                    if (!extra) std::fill_n(scratch.gap.begin() + static_cast<std::ptrdiff_t>(base), size, std::uint8_t{0});
                    auto& slot = state.slots[s];
                    for (std::int32_t lx = lx_begin; lx < lx_end; ++lx) {
                        const auto i = base + static_cast<std::size_t>(lx);
                        const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                        const auto& cell = slot.chunk->cells[at];
                        const auto material = cell.material_value();
                        const bool masked = has_masks && obstacle_at(first_x + static_cast<std::int64_t>(i), y) != 0U;
                        scratch.kind[i] = masked ? 0 : material == Material::Empty ? 1 : material == Material::Water ? 2 : 0;
                        scratch.air[i] = scratch.kind[i] == 2 && bit_test(state.airborne, s, at) != 0U ? 1 : 0;
                        scratch.drop[i] = scratch.kind[i] == 2 && bit_test(state.dropping, s, at) != 0U ? 1 : 0;
                        scratch.mass[i] = scratch.kind[i] == 2 ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
                        scratch.over[i] = scratch.kind[i] == 2 ? static_cast<std::int32_t>(slot.chunk->pressure->cells[at].overfill) : 0;
                        scratch.flow[i] = scratch.kind[i] == 2 ? slot.chunk->pressure->cells[at].flow : 0;
                        scratch.fall[i] = scratch.kind[i] == 2 ? slot.chunk->pressure->fall[at] : 0;
                        scratch.out[i] = 0; scratch.dir[i] = 0;
                        scratch.chunk[i] = slot.chunk; scratch.index[i] = at;
                        // The pressure_lateral_gradient sample of this cell.
                        // Experiment: the extra transport sweeps never apply a pressure
                        // acceleration, create a face launch or build head prefix sums.
                        // Leave the original path as the default until paired native
                        // qualification establishes trajectory and performance parity.
#if defined(CYBERSAND_EXPERIMENT_BULK_PRUNE_TRANSPORT_SAMPLES)
                        if (!extra) {
#endif
                        scratch.sample_ok[i] = 0;
                        if (!masked && material == Material::Water) {
                            const auto h = slot.chunk->pressure->head[at];
                            const auto over = static_cast<std::int64_t>(scratch.over[i]);
                            scratch.sample[i] = (h == PressureChunk::kNoHead ? scratch.mass[i] + over
                                                                             : static_cast<std::int64_t>(h)) * kHeadScale + stiffness * over;
                            scratch.sample_ok[i] = 1;
                        } else if (!masked && material == Material::Empty) {
                            const auto label = slot.chunk->pressure->cells[at].gas;
                            if (label != gauge_label) { gauge_label = label; gauge_value = pressure_->gauge_of_label(label); }
                            scratch.sample[i] = gauge_value * kHeadScale;
                            scratch.sample_ok[i] = 1;
                        }
#if defined(CYBERSAND_EXPERIMENT_BULK_PRUNE_TRANSPORT_SAMPLES)
                        }
#endif
                    }
                }
                if (!extra && kGradRadius > 1) {
                auto& sum = scratch.head_sum;
                auto& from = scratch.head_from;
                auto& to = scratch.head_to;
                sum.assign(width + 1, 0);
                from.assign(width, 0);
                to.assign(width, 0);
                // Water only: air (and its gauge) stays with the short stencil.
                const auto ok = [&](std::size_t q) {
                    return scratch.kind[q] == 2 && scratch.sample_ok[q] != 0U && scratch.gap[q] == 0U;
                };
                for (std::size_t q = 0; q < width; ++q) {
                    sum[q + 1] = sum[q] + (ok(q) ? scratch.sample[q] : 0);
                    from[q] = static_cast<std::int32_t>(q > 0 && ok(q) && ok(q - 1) ? from[q - 1] : static_cast<std::int32_t>(q));
                }
                for (std::size_t q = width; q-- > 0;)
                    to[q] = static_cast<std::int32_t>(q + 1 < width && ok(q) && ok(q + 1) ? to[q + 1] : static_cast<std::int32_t>(q + 1));
            }
                // Real open faces (inertia): supported Water beside open air that
                // stays open kFaceOpenCells cells out (Empty at atmospheric pressure
                // or a falling run), with true air within the first four, so a thin
                // sheet over a lip counts but a slit in a churning body, or a
                // drain's falling column beside a pool, does not.
                const auto air_cell = [&](std::size_t n) { return scratch.kind[n] == 1 && scratch.sample[n] <= 0; };
                const auto real_face = [&](std::size_t i, std::int64_t way) {
                    bool air = false;
                    for (std::int64_t k = 1; k <= kFaceOpenCells; ++k) {
                        const auto n = static_cast<std::int64_t>(i) + k * way;
                        if (n < 0 || n >= static_cast<std::int64_t>(width)) return false;
                        const auto u = static_cast<std::size_t>(n);
                        if (!air_cell(u) && !(scratch.kind[u] == 2 && scratch.air[u] != 0U)) return false;
                        if (k <= 4 && air_cell(u)) air = true;
                    }
                    return air;
                };
                if (!extra && inertia) {
                    // Each cell's distance (capped at 255) to the nearest real open
                    // face with kFaceHead rows of head, for the sideways push below.
                    // Only processable faces count (as for launches), so the result
                    // never depends on which neighbouring chunks were read.
                    auto& near = scratch.push;
                    if (near.size() < width) near.resize(width);
                    const auto threshold = kFaceHead * kHeadScale * maximum;
                    const auto open_cell = [&](std::size_t n) {
                        return air_cell(n) || (scratch.kind[n] == 2 && scratch.air[n] != 0U);
                    };
                    bool any = false;
                    std::int32_t since = 255;
                    const auto seg = static_cast<std::size_t>(size);
                    // Segments the row pass did not read hold no Water here (kind 0):
                    // skip them, only counting their width.
                    const auto read = [&](std::size_t c) { return works(c) || (c > 0 && works(c - 1)) || works(c + 1); };
                    for (std::size_t i = 0; i < width; ++i) {
                        if (i % seg == 0 && !read(i / seg)) {
                            since = std::min<std::int32_t>(255, since + static_cast<std::int32_t>(seg));
                            i += seg - 1;
                            continue;
                        }
                        bool f = false;
                        if (scratch.kind[i] == 2 && scratch.air[i] == 0U && scratch.sample[i] >= threshold &&
                            ((i > 0 && open_cell(i - 1) && real_face(i, -1)) ||
                             (i + 1 < width && open_cell(i + 1) && real_face(i, 1)))) {
                            const auto s = slot_at[i / static_cast<std::size_t>(size)];
                            f = s != std::numeric_limits<std::size_t>::max() &&
                                processable(state.slots[s], static_cast<std::int32_t>(i % static_cast<std::size_t>(size)), ly);
                        }
                        any = any || f;
                        since = f ? 0 : std::min<std::int32_t>(255, since + 1);
                        near[i] = static_cast<std::uint8_t>(since);
                    }
                    scratch.push_any = any;
                    if (any) {
                        since = 255;
                        for (std::size_t i = width; i-- > 0;) {
                            if (i % seg == seg - 1 && !read(i / seg)) {
                                since = std::min<std::int32_t>(255, since + static_cast<std::int32_t>(seg));
                                i -= seg - 1;
                                continue;
                            }
                            since = near[i] == 0U ? 0 : std::min<std::int32_t>(255, since + 1);
                            near[i] = static_cast<std::uint8_t>(std::min<std::int32_t>(near[i], since));
                        }
                    }
                }
                if (!extra && inertia && lip_release) {
                    // Face launches (inertia, with Bulk ballistic pour), before any
                    // proposal: an open face cell with at least kFaceHead rows of
                    // head and the up to kBulkOverpack - 1 cells behind it in its row
                    // leave the grid now as one Ballistic parcel thrown at the face's
                    // Bernoulli speed sqrt(2 g d + u^2); the cells become Empty for
                    // this sweep, so the body behind flows into them instead of
                    // braking against a full face, and the column above collapses
                    // into the gap. The parcel is created after the pass.
                    const auto open_side = [&](std::size_t n) {
                        return (scratch.kind[n] == 1 && scratch.sample[n] <= 0) || (scratch.kind[n] == 2 && scratch.air[n] != 0U);
                    };
                    const auto take = [&](std::size_t j) {
                        const auto sj = slot_at[j / static_cast<std::size_t>(size)];
                        const auto quantity = static_cast<std::uint32_t>(scratch.mass[j]);
                        set_mass_into(*scratch.chunk[j], scratch.acc[j / static_cast<std::size_t>(size)], sj, scratch.index[j],
                                      scratch.mass[j], 0, 0, 0);
                        scratch.kind[j] = 1; scratch.mass[j] = 0; scratch.flow[j] = 0; scratch.fall[j] = 0;
                        scratch.sample[j] = 0;  // atmospheric Empty
                        return quantity;
                    };
                    for (std::size_t i = 0; i < width && scratch.face_lips < face_allowance; ++i) {
                        if (scratch.kind[i] != 2 || scratch.air[i] != 0U || scratch.over[i] != 0 || scratch.mass[i] == 0 ||
                            scratch.sample[i] < kFaceHead * kHeadScale * maximum) continue;
                        const auto s = slot_at[i / static_cast<std::size_t>(size)];
                        if (!processable(state.slots[s], static_cast<std::int32_t>(i % static_cast<std::size_t>(size)), ly)) continue;
                        const auto x = first_x + static_cast<std::int64_t>(i);
                        const bool left = i > 0 && open_side(i - 1);
                        const bool right = i + 1 < width && open_side(i + 1);
                        if (!left && !right) continue;
                        const std::int64_t flow = scratch.flow[i];
                        const auto way = left && right ? (flow != 0 ? (flow < 0 ? -1 : 1) : deterministic_direction(x, y))
                                                       : (left ? -1 : 1);
                        if (!real_face(i, way)) continue;
                        // A launch only over a real drop: the open side stays open for
                        // kDropRows rows below (not a heap or slosh front inside a
                        // basin, whose throws would land back in the same pool).
                        // Deterministic and independent of chunk activity: only rows
                        // of this band below the face (not yet moved this tick; other
                        // bands are moving their rows now) are read: Empty, or Water
                        // already falling (fall speed); the band's end counts as open.
                        bool drop = true;
                        constexpr std::int32_t kDropRows = 8;
                        for (std::int32_t k = 1; k <= kDropRows && drop && ly + k < task.last_row; ++k) {
                            const auto ax = x + way, ay = y + k;
                            if (obstacle_at(ax, ay) != 0U) { drop = false; break; }
                            const auto a = address(ax, ay);
                            const auto* chunk = find_chunk(a.chunk);
                            if (chunk == nullptr) continue;  // non-resident: open air (a restore may omit empty chunks)
                            const auto m = chunk->cells[a.index].material_value();
                            drop = m == Material::Empty ||
                                   (m == Material::Water && chunk->pressure != nullptr && !chunk->pressure->fall.empty() &&
                                    chunk->pressure->fall[a.index] != 0U);
                        }
                        if (!drop) continue;
                        const auto square = scratch.sample[i] * (36 * P::kFlowScale * P::kFlowScale / 256) /
                                            (kHeadScale * maximum);
                        const auto arriving = (flow < 0) == (way < 0) ? flow : std::int64_t{0};
                        const auto total = square + arriving * arriving;
                        std::int64_t low = 0, high = 6 * P::kFlowScale;
                        while (low < high) {
                            const auto mid = (low + high + 1) / 2;
                            if (mid * mid <= total) low = mid; else high = mid - 1;
                        }
                        auto quantity = take(i);
                        for (std::uint32_t k = 1; k < P::kBulkOverpack; ++k) {
                            const auto j = static_cast<std::int64_t>(i) - way * static_cast<std::int64_t>(k);
                            if (j < 0 || j >= static_cast<std::int64_t>(width)) break;
                            const auto ju = static_cast<std::size_t>(j);
                            if (scratch.kind[ju] != 2 || scratch.air[ju] != 0U || scratch.over[ju] != 0 || scratch.mass[ju] == 0 ||
                                !processable(state.slots[slot_at[ju / static_cast<std::size_t>(size)]],
                                             static_cast<std::int32_t>(ju % static_cast<std::size_t>(size)), ly)) break;
                            quantity += take(ju);
                        }
                        scratch.lips.push_back({x, y, static_cast<std::int32_t>(way * low), static_cast<std::int8_t>(way), true, quantity});
                        ++scratch.face_lips;
                        face[i] = 1;  // still seeds the edge zone
                        any_face = true;
                    }
                }
            // Proposals: PF velocity update from the prepared head field.
                if (extra) {
                    // Outside the zone nothing moves in this sweep.
                    if (lo > 0) { scratch.dir[lo - 1] = 0; scratch.out[lo - 1] = 0; }
                    if (hi < width) { scratch.dir[hi] = 0; scratch.out[hi] = 0; }
                }
                for (std::size_t i = lo; i < hi; ++i) {
                    if (scratch.kind[i] != 2) continue;
                    const auto s = slot_at[i / static_cast<std::size_t>(size)];
                    auto& slot = state.slots[s];
                    const auto lx = static_cast<std::int32_t>(i % static_cast<std::size_t>(size));
                    if (!processable(slot, lx, ly)) continue;
                    const auto x = first_x + static_cast<std::int64_t>(i);
                    const auto at = scratch.index[i];
                    // An extra sweep also checks the cell above as it is now, so it
                    // never empties a cell under Water (no voids, hence no gas
                    // pockets). The band's first row keeps the start-of-tick bit:
                    // the row above belongs to another band.
                    const bool covered = bit_test(state.covered, s, at) != 0U ||
                        (extra && ly > task.first_row && material_at(x, y - 1) == Material::Water &&
                         !(has_masks && obstacle_at(x, y - 1) != 0U));
                    // Extra sweeps move only supported Water: shoving falling
                    // Water (sheets, splashes) sideways would trap air pockets.
                    if (extra && (scratch.air[i] != 0U ||
                                  (ly + 1 < task.last_row && material_at(x, y + 1) == Material::Empty))) continue;
                    if (level > 0 && fast[i] < level) continue;  // only Water this fast moves again
                    std::int64_t flow = scratch.flow[i];
                    // Falling runs retain their launch velocity. An extra sweep
                    // uses transport, not another pressure-acceleration sample.
                    const bool falling = scratch.drop[i] != 0U;
                    const bool in_air = scratch.air[i] != 0U;
#if defined(CYBERSAND_EXPERIMENT_BULK_PRUNE_TRANSPORT_SAMPLES)
                    if (!extra && !in_air) {
#endif
                    // Array stencil equal to pressure_lateral_gradient; the generic
                    // path near a gap or the row edge (non-resident reads as 0).
                    std::int64_t gradient = 0;
                    // Smoothed only inside Water: within two cells of air, a face,
                    // a solid or an unresident cell the PressureFlow stencil keeps
                    // faces and gas-pocket gauges sharp.
                    const auto interior = [&] {
                        if (i < 2 || i + 2 >= width) return false;
                        for (std::size_t q = i - 2; q <= i + 2; ++q)
                            if (scratch.kind[q] != 2 || scratch.sample_ok[q] == 0U || scratch.gap[q] != 0U) return false;
                        return true;
                    };
                    if (kGradRadius > 1 && interior()) {
                        // Means over up to kGradRadius sampled cells each side;
                        // gradient = 3 (left - right) / separation, the PF scale.
                        const auto own = scratch.sample[i];
                        const auto l0 = std::max<std::int64_t>(scratch.head_from[i], static_cast<std::int64_t>(i) - kGradRadius);
                        const auto r1 = std::min<std::int64_t>(scratch.head_to[i], static_cast<std::int64_t>(i) + 1 + kGradRadius);
                        const auto nl = static_cast<std::int64_t>(i) - l0, nr = r1 - static_cast<std::int64_t>(i) - 1;
                        const auto& sum = scratch.head_sum;
                        const auto left = nl > 0 ? (sum[i] - sum[static_cast<std::size_t>(l0)]) / nl : own;
                        const auto right = nr > 0 ? (sum[static_cast<std::size_t>(r1)] - sum[i + 1]) / nr : own;
                        const auto separation = std::max<std::int64_t>(1, ((nl + 1) + (nr + 1)) / 2);
                        gradient = 3 * (left - right) / separation;
                    } else if (i < 2 || i + 2 >= width || scratch.gap[i - 2] != 0U || scratch.gap[i - 1] != 0U ||
                        scratch.gap[i + 1] != 0U || scratch.gap[i + 2] != 0U) {
                        gradient = pressure_lateral_gradient(x, y) * kHeadScale;
                    } else {
                        const auto own = scratch.sample[i];
                        const bool l1 = scratch.sample_ok[i - 1] != 0U, r1 = scratch.sample_ok[i + 1] != 0U;
                        const bool l2 = l1 && scratch.sample_ok[i - 2] != 0U, r2 = r1 && scratch.sample_ok[i + 2] != 0U;
                        const auto a = l1 ? scratch.sample[i - 1] : own;
                        const auto b = l2 ? scratch.sample[i - 2] : a;
                        const auto c = r1 ? scratch.sample[i + 1] : own;
                        const auto d = r2 ? scratch.sample[i + 2] : c;
                        gradient = (b + a - c - d) / 2;
                    }
                    if (inertia && !extra) {
                        // The full push (kHeadScale 16) only near a real open face,
                        // tapering to half kPushReach cells away: the body runs at the
                        // lip, while far from it the strong push pulled the surface
                        // apart into slits that killed the waves.
                        gradient = scratch.push_any ? gradient * kPushTaper[scratch.push[i]] / 16 : gradient / 2;
                    }
                    const auto band = std::max<std::int64_t>(1, ((flow == 0 ? P::kStartDeadBand255 : P::kMovingDeadBand255) *
                                                                 maximum + 127) / 255);
                    // Water in a falling run keeps the sideways velocity it left with
                    // (heads and friction mean nothing in mid-air), so a pour stays a
                    // coherent stream; its lowest cell does not level sideways.
                    if (!extra && !in_air && (gradient > band || gradient < -band)) {
                        const auto scale = maximum * P::kAccelDenominator;
                        const auto numerator = gradient * P::kAccelNumerator;
                        auto delta = numerator / scale;
                        const auto remainder = numerator - delta * scale;
                        const auto roll = static_cast<std::int64_t>(deterministic_random(x, y, 230U));
                        if ((remainder < 0 ? -remainder : remainder) * 256 > roll * scale) delta += remainder < 0 ? -1 : 1;
                        flow += delta;
                    }
#if defined(CYBERSAND_EXPERIMENT_BULK_PRUNE_TRANSPORT_SAMPLES)
                    }
#endif
                    if (!extra && !in_air && scratch.sample[i] >= kFaceHead * kHeadScale * maximum) {
                        // Open face: deep Water beside open Empty at atmospheric
                        // pressure, or beside a sheet already falling over a lip
                        // (which carries no pressure either), leaves at its
                        // Torricelli speed (up to kFastCells per tick), so the face
                        // drains faster than the body behind refills it and the
                        // surface draws down toward the edge instead of standing as
                        // a wall.
                        const auto open_side = [&](std::size_t n) {
                            return (scratch.kind[n] == 1 && scratch.sample[n] <= 0) || (scratch.kind[n] == 2 && scratch.air[n] != 0U);
                        };
                        const bool left = i > 0 && open_side(i - 1);
                        const bool right = i + 1 < width && open_side(i + 1);
                        if (left || right) {
                            const auto way = left && right ? (flow != 0 ? (flow < 0 ? -1 : 1) : deterministic_direction(x, y))
                                                           : (left ? -1 : 1);
                            // v^2 = 2 g d with Ballistic Water's gravity (18/256 cell
                            // per tick^2), d in rows of head, v in flow units.
                            const auto square = scratch.sample[i] * (36 * P::kFlowScale * P::kFlowScale / 256) /
                                                (kHeadScale * maximum);
                            std::int64_t speed = kFast;
                            if (square < speed * speed) {
                                std::int64_t low = 0, high = kFast;  // integer square root
                                while (low < high) {
                                    const auto mid = (low + high + 1) / 2;
                                    if (mid * mid <= square) low = mid; else high = mid - 1;
                                }
                                speed = low;
                            }
                            if (speed > (flow < 0 ? -flow : flow) || (flow < 0) != (way < 0)) flow = way * speed;
                            // An edge zone only for a real edge: open four cells out
                            // (slits and holes in a churning body are not lips).
                            bool edge = true;
                            for (std::int64_t k = 2; k <= 4 && edge; ++k) {
                                const auto beyond = static_cast<std::int64_t>(i) + k * way;
                                edge = beyond >= 0 && beyond < static_cast<std::int64_t>(width) &&
                                       open_side(static_cast<std::size_t>(beyond));
                            }
                            if (edge) {
                                face[i] = 1;
                                any_face = true;

                            }
                        }
                    }
                    if (flow != 0 && !in_air) {
                        const auto magnitude = flow < 0 ? -flow : flow;
                        const auto loss_numerator = magnitude * (256 - P::kRetain);
                        auto loss = loss_numerator / 256;
                        if (loss_numerator % 256 > static_cast<std::int64_t>(deterministic_random(x, y, 231U))) ++loss;
                        loss = std::min(magnitude, loss + P::kFriction);
                        flow += flow < 0 ? loss : -loss;
                        flow = std::clamp<std::int64_t>(flow, -kFast, kFast);
                    }
                    const auto mass = static_cast<std::int64_t>(scratch.mass[i]) + scratch.over[i];
                    std::int64_t want = 0;
                    std::int8_t step = 0;
                    if (flow != 0) {
                        step = flow > 0 ? 1 : -1;
                        const auto target = static_cast<std::int64_t>(i) + step;
                        const bool inside = target >= 0 && target < static_cast<std::int64_t>(width);
                        // An extra sweep moves nothing across its zone's ends (those
                        // cells are not written back in this sweep).
                        const bool outside_zone = extra && (target < static_cast<std::int64_t>(lo) ||
                                                            target >= static_cast<std::int64_t>(hi));
                        const auto tx = x + step;
                        if (outside_zone) {
                            step = 0;
                        } else if (const auto body = obstacle_at(tx, y); body != 0U) {
                            record_transient_contact(body, Material::Water, step, 0, x, y);
                            flow = 0; step = 0;
                        } else if (!inside || scratch.kind[static_cast<std::size_t>(target)] == 0) {
                            flow = 0; step = 0;  // contact loss against a solid or unowned cell
                        } else if (!extra && lip_release && in_air && scratch.over[i] == 0 &&
                                   (flow < 0 ? -flow : flow) >= PressureBulkState::kLipMinFlow &&
                                   scratch.lips.size() - scratch.face_lips < lip_per_task) {
                            // Falling Water moving sideways: this whole cell leaves as
                            // Ballistic Water after the pass, so a pour over a lip turns
                            // into accelerating arcs (a band picks at most lip_per_task per
                            // tick; the rest fall as grid Water).
                            scratch.lips.push_back({x, y, static_cast<std::int32_t>(flow), step});
                            step = 0;
                        } else {
                            // One cell per sweep at most; a fast-level sweep moves the
                            // excess over its level.
                            auto magnitude = std::clamp<std::int64_t>((flow < 0 ? -flow : flow) - level * P::kFlowScale,
                                                                      0, P::kFlowScale);
                            if (extra && level == 0 && inertia) {
                                const auto reach = static_cast<std::int64_t>(kEdgeZone);
                                magnitude = magnitude * std::max<std::int64_t>(0, reach - scratch.edge_dist[i]) / reach;
                            }
                            const auto numerator = magnitude * mass;
                            want = numerator / P::kFlowScale;
                            if ((numerator % P::kFlowScale) * 256 >
                                static_cast<std::int64_t>(deterministic_random(x, y, 232U)) * P::kFlowScale) ++want;
                        }
                    } else if (!extra && !covered && !falling && !in_air) {
                        // Resting surface skin: the FreeMass 3/4 levelling rule.
                        const auto side = static_cast<std::int8_t>(deterministic_direction(x, y));
                        for (const auto s2 : {side, static_cast<std::int8_t>(-side)}) {
                            const auto target = static_cast<std::int64_t>(i) + s2;
                            if (target < 0 || target >= static_cast<std::int64_t>(width)) continue;
                            const auto kind = scratch.kind[static_cast<std::size_t>(target)];
                            if (kind == 0) continue;
                            const auto other = static_cast<std::int64_t>(scratch.mass[static_cast<std::size_t>(target)]);
                            if (scratch.over[i] != 0 || mass <= other + config_.water_experiment_policy.tolerance()) continue;
                            want = static_cast<std::int64_t>(MaterialRules::apply_lateral_viscosity(
                                Material::Water, static_cast<std::uint16_t>((mass - other) * 3 / 4)));
                            step = s2;
                            break;
                        }
                    }
                    if (covered) want = std::min(want, mass - 1);  // never open an interior void
                    scratch.flow[i] = static_cast<std::int32_t>(flow);
                    scratch.proposed[i] = 0;
                    if (want > 0 && step != 0) {
                        scratch.out[i] = static_cast<std::int32_t>(std::min(want, mass));
                        scratch.proposed[i] = scratch.out[i];
                        scratch.dir[i] = step;
                    }
                    if (flow != 0) { bit_set(state.live, s, at); scratch.acc[i / static_cast<std::size_t>(size)].any_live = true; }
                }
                // Acceptance as an incompressible chain: a receiver takes what fits
                // in its visible room plus what it passes on itself, so a moving
                // body is not compressed into overfill. Only a resting cell (no
                // velocity, e.g. stopped by a wall) may take overfill, which the
                // relay then lifts to the surface; a moving cell whose own push is
                // refused passes the refusal upstream instead, and loses that part
                // of its velocity (contact loss against full Water).
                // Rightward transfers resolve right-to-left, so each receiver
                // already knows its own accepted rightward outflow; leftward
                // transfers then resolve left-to-right.
                const auto overfill_room = [&](std::size_t t) {
                    // Falling Water never compresses (nothing below to push against).
                    return scratch.kind[t] == 2 && scratch.air[t] == 0U ? maximum - static_cast<std::int64_t>(scratch.over[t])
                                                                         : std::int64_t{0};
                };
                auto& room = scratch.room;
                if (extra) std::fill(room.begin() + static_cast<std::ptrdiff_t>(lo), room.begin() + static_cast<std::ptrdiff_t>(hi), 0); else room.assign(width, 0);
                for (std::size_t t = hi; t-- > lo;) {
                    if (scratch.kind[t] == 0) continue;
                    auto r = maximum - static_cast<std::int64_t>(scratch.mass[t]);
                    if (scratch.dir[t] == 1) r += scratch.out[t];
                    r += scratch.dir[t] == 0 ? overfill_room(t) : std::min<std::int64_t>(overfill_room(t), maximum / 16);
                    if (t > 0 && scratch.dir[t - 1] == 1 && scratch.out[t - 1] > 0) {
                        const auto accepted = std::max<std::int64_t>(0, std::min<std::int64_t>(scratch.out[t - 1], r));
                        scratch.out[t - 1] = static_cast<std::int32_t>(accepted);
                        r -= accepted;
                    }
                    room[t] = r;
                }
                for (std::size_t t = lo; t < hi; ++t) {
                    if (scratch.kind[t] == 0) continue;
                    auto r = room[t];
                    if (scratch.dir[t] == -1) r += scratch.out[t];
                    if (t + 1 < width && scratch.dir[t + 1] == -1 && scratch.out[t + 1] > 0) {
                        const auto accepted = std::max<std::int64_t>(0, std::min<std::int64_t>(scratch.out[t + 1], r));
                        scratch.out[t + 1] = static_cast<std::int32_t>(accepted);
                    }
                }
                // A refused push: the source keeps the refused quantity and slows
                // in proportion, handing that momentum to the cell it pushed
                // against (incompressible contact), so a slow cell ahead of a
                // faster one is shoved along instead of throttling the chain.
                auto& handed = scratch.handed;
                if (extra) std::fill(handed.begin() + static_cast<std::ptrdiff_t>(lo), handed.begin() + static_cast<std::ptrdiff_t>(hi), 0); else handed.assign(width, 0);
                for (std::size_t i = lo; i < hi; ++i) {
                    // Extra sweeps only transport: a refused extra move keeps its
                    // velocity (sweep 0 already applied contact loss this tick).
                    if ((extra && inertia) || scratch.kind[i] != 2 || scratch.dir[i] == 0 || scratch.proposed[i] <= scratch.out[i]) continue;
                    const auto flow = static_cast<std::int64_t>(scratch.flow[i]);
                    const auto slowed = flow * scratch.out[i] / scratch.proposed[i];
                    const auto kept = static_cast<std::int64_t>(scratch.mass[i]) + scratch.over[i] - scratch.out[i];
                    handed[i] = (flow - slowed) * kept;
                    scratch.flow[i] = static_cast<std::int32_t>(slowed);
                }
                // Apply: new masses and mass-weighted momentum, then write back.
                for (std::size_t i = lo; i < hi; ++i) {
                    if (scratch.kind[i] == 0) continue;
                    if (scratch.kind[i] == 1 && !(i > 0 && scratch.dir[i - 1] == 1 && scratch.out[i - 1] > 0) &&
                        !(i + 1 < width && scratch.dir[i + 1] == -1 && scratch.out[i + 1] > 0)) continue;
                    const auto sent = static_cast<std::int64_t>(scratch.dir[i] != 0 ? scratch.out[i] : 0);
                    const auto total_before = static_cast<std::int64_t>(scratch.mass[i]) + scratch.over[i];
                    std::int64_t mass = total_before - sent;
                    std::int64_t momentum = mass * scratch.flow[i];
                    if (i > 0 && scratch.dir[i - 1] == 1) momentum += handed[i - 1];
                    if (i + 1 < width && scratch.dir[i + 1] == -1) momentum += handed[i + 1];
                    std::int64_t received = 0;
                    std::uint8_t fall_in = 0;  // a fresh cell keeps the fall speed it arrives with
                    for (const int from : {-1, 1}) {
                        const auto source = static_cast<std::int64_t>(i) + from;
                        if (source < 0 || source >= static_cast<std::int64_t>(width)) continue;
                        const auto s = static_cast<std::size_t>(source);
                        if (scratch.dir[s] != -from || scratch.out[s] <= 0) continue;
                        fall_in = std::max(fall_in, scratch.fall[s]);
                        received += scratch.out[s];
                        momentum += static_cast<std::int64_t>(scratch.out[s]) * scratch.flow[s];
                    }
                    const auto after = mass + received;  // total quantity after transfers
                    const auto s = slot_at[i / static_cast<std::size_t>(size)];
                    auto* chunk = scratch.chunk[i];
                    const auto at = scratch.index[i];
                    if (after != total_before) {
                        const auto visible = std::min(after, maximum);
                        auto& acc = scratch.acc[i / static_cast<std::size_t>(size)];
                        set_mass_into(*chunk, acc, s, at, scratch.mass[i], visible, scratch.over[i], after - visible);
                        acc.moved += static_cast<std::uint64_t>(received);
                        if (total_before == 0 && after > 0) chunk->pressure->fall[at] = fall_in;
                    }
                    if (after > 0) {
                        const auto velocity = std::clamp<std::int64_t>(momentum / after, -kFast, kFast);
                        chunk->pressure->cells[at].flow = static_cast<std::int16_t>(velocity);
                        // Supported Water (not falling at the pass start) moving
                        // faster than one cell per tick gets fast-level sweeps.
                        if (!extra && scratch.kind[i] == 2 && scratch.air[i] == 0U) {
                            const auto speed = velocity < 0 ? -velocity : velocity;
                            if (speed > P::kFlowScale) {
                                fast[i] = static_cast<std::uint8_t>(std::min<std::int64_t>(kFastCells - 1, (speed - 1) / P::kFlowScale));
                                any_fast = true;
                            }
                        }
                    }
                }
            }
        }
    };

    const auto run = [&](std::size_t count, auto& body) {
        struct Batch { decltype(body)& run; };
        Batch batch{body};
        if (parallel_ != nullptr && parallel_->pool != nullptr && count >= config_.parallel_job_threshold) {
            parallel_->pool->dispatch(count, &batch, [](void* ptr, std::size_t i) noexcept {
                static_cast<Batch*>(ptr)->run(i);
            });
        } else {
            for (std::size_t i = 0; i < count; ++i) body(i);
        }
    };
    // Order as in the PressureFlow kernel's bottom-up sweep: lateral motion
    // first, then gravity refills what it vacated and overfill relays to the
    // free surface, all within the tick, so the next head preparation sees a
    // compact body without stale overfill.
    run(state.column_tasks.size(), covered_task);
    state.bits_current = true;
    if (inertia && lip_release) {
        const auto live = ballistic_parcels_.size();
        const auto free_slots = live < config_.ballistic_water.capacity ? config_.ballistic_water.capacity - live : 0U;
        face_allowance = std::min<std::size_t>(4 * lip_per_task, free_slots / std::max<std::size_t>(1, state.row_tasks.size()));
    }
    run(state.row_tasks.size(), row_task);
    // Owner: ballistic pour in band order (each band picked at most
    // lip_per_task cells). A launch carries the cell's sideways velocity and its
    // one-cell-per-tick fall; gravity accelerates it from there.
    if (lip_release) {
        // Faces first (their Water is already out of the grid and has reserved
        // slots), then falling-stream cells.
        for (int faces_pass = 1; faces_pass >= 0; --faces_pass)
        for (std::size_t t = 0; t < state.row_tasks.size(); ++t) {
            for (const auto& lip : state.scratch[t].lips) {
                if (lip.face != (faces_pass == 1)) continue;
                if (lip.face && lip.quantity != 0U) {
                    std::int64_t spawn_x = 0, spawn_y = 0;
                    (void)BallisticWaterConfig::spawn_cell_center_q(lip.x, 0, spawn_x);
                    (void)BallisticWaterConfig::spawn_cell_center_q(lip.y, 0, spawn_y);
                    BallisticParcel parcel;
                    parcel.x = spawn_x;
                    parcel.y = spawn_y;
                    parcel.vx = static_cast<std::int32_t>(std::clamp<std::int64_t>(
                        static_cast<std::int64_t>(lip.flow) * BallisticWaterConfig::kQ / P::kFlowScale,
                        -config_.ballistic_water.max_speed_q, config_.ballistic_water.max_speed_q));
                    parcel.vy = 0;
                    parcel.quantity = lip.quantity;
                    parcel.coyote_left = P::kBulkCoyoteFace;
                    ballistic_parcels_.push_back(parcel);
                    mark_ballistic_render_dirty(lip.x, lip.y);
                    // Grid Water became in-flight Water (B2 itself only moves
                    // Water between cells).
                    quantity_.water_visible = quantity_apply(quantity_.water_visible, -static_cast<std::int64_t>(lip.quantity));
                    quantity_.water_ballistic += lip.quantity;
                    auto& l = ballistic_ledger_;
                    ++l.launched_parcels;
                    l.launched_quantity += lip.quantity;
                    l.launch_px += static_cast<std::int64_t>(lip.quantity) * parcel.vx;
                    l.maximum_live = std::max<std::uint64_t>(l.maximum_live, ballistic_parcels_.size());
                    ++state.lip_launches;
                    continue;
                }
                if (material_at(lip.x, lip.y) != Material::Water) continue;
                std::int64_t spawn_x = 0, spawn_y = 0;
                if (!BallisticWaterConfig::spawn_cell_center_q(lip.x, 0, spawn_x) ||
                    !BallisticWaterConfig::spawn_cell_center_q(lip.y, 0, spawn_y)) continue;
                const auto vx = static_cast<std::int32_t>(std::clamp<std::int64_t>(
                    static_cast<std::int64_t>(lip.flow) * BallisticWaterConfig::kQ / P::kFlowScale,
                    -config_.ballistic_water.max_speed_q, config_.ballistic_water.max_speed_q));
                bulk_face_spawn_ = lip.face;  // the face cell itself launches in place
                const auto result = launch_ballistic_water_internal(lip.x, lip.y, spawn_x, spawn_y, vx,
                                                                    lip.face ? 0 : static_cast<std::int32_t>(BallisticWaterConfig::kQ), 0,
                                                                    std::numeric_limits<std::uint32_t>::max(), true);
                bulk_face_spawn_ = false;
                if (result.outcome == BallisticLaunchOutcome::Launched) {
                    ++state.lip_launches;
                    // Coyote time (inertia): a thrown face blob or peeled sheet flies
                    // gravity-free for a few ticks, clearing the edge before it falls.
                    if (inertia)
                        ballistic_parcels_.back().coyote_left = lip.face ? P::kBulkCoyoteFace : P::kBulkCoyoteSheet;
                }
            }
        }
    }
    for (const auto& list : state.column_parity) {
        const auto by_parity = [&](std::size_t i) { column_task(list[i]); };
        run(list.size(), by_parity);
    }

    // ---- Owner reduction: ledger, counts, render dirt, activity, head inputs.
    for (std::size_t t = 0; t < state.row_tasks.size(); ++t) {
        const auto& scratch = state.scratch[t];
        for (std::size_t c = 0; c < scratch.slot_at.size(); ++c) {
            const auto s = scratch.slot_at[c];
            if (s == std::numeric_limits<std::size_t>::max()) continue;
            auto& slot = state.slots[s];
            const auto& acc = scratch.acc[c];
            slot.non_empty_delta += acc.non_empty_delta;
            slot.overfill_delta += acc.overfill_delta;
            slot.moved += acc.moved;
            slot.any_changed = slot.any_changed || acc.any_changed;
            slot.any_live = slot.any_live || acc.any_live;
        }
    }
    for (auto& slot : state.slots)
        for (const auto& acc : slot.edge) {
            slot.non_empty_delta += acc.non_empty_delta;
            slot.overfill_delta += acc.overfill_delta;
            slot.any_changed = slot.any_changed || acc.any_changed;
        }
    std::int64_t population = 0, overfill_shift = 0;
    for (const auto& slot : state.slots) { population += slot.non_empty_delta; overfill_shift += slot.overfill_delta; }
    apply_pressure_bulk_quantity(population, overfill_shift);
    for (std::size_t s = 0; s < slot_count; ++s) {
        auto& slot = state.slots[s];
        auto& chunk = *slot.chunk;
        chunk.non_empty_cell_count = static_cast<std::size_t>(
            static_cast<std::int64_t>(chunk.non_empty_cell_count) + slot.non_empty_delta);
        state.moved_units += slot.moved;
        if (!slot.any_changed && !slot.any_live) continue;
        std::int32_t min_x = size, min_y = size, max_x = -1, max_y = -1;
        std::array<bool, 64> wake{};
        for (std::size_t w = 0; w < words; ++w) {
            const auto changed = state.changed[s * words + w];
            auto bits = changed | state.live[s * words + w];
            while (bits != 0U) {
                const auto index = w * 64U + static_cast<std::size_t>(std::countr_zero(bits));
                bits &= bits - 1U;
                const auto lx = static_cast<std::int32_t>(index % stride), ly = static_cast<std::int32_t>(index / stride);
                const auto b = static_cast<std::size_t>((ly / block) * blocks_per_axis + lx / block);
                if (b < wake.size()) wake[b] = true;
                if (((changed >> (index % 64U)) & 1U) != 0U) {
                    min_x = std::min(min_x, lx); max_x = std::max(max_x, lx);
                    min_y = std::min(min_y, ly); max_y = std::max(max_y, ly);
                }
            }
        }
        for (std::size_t b = 0; b < wake.size() && b < chunk.activity_blocks.size(); ++b) {
            if (!wake[b]) continue;
            auto& activity = chunk.activity_blocks[b];
            activity.active = true; activity.changed_this_tick = true; activity.quiet_ticks = 0;
            chunk.active = true;
        }
        if (max_x < min_x) continue;
        ++stats.moved_cells;
        chunk.changed_this_tick = true;
        if (!chunk.dirty) {
            chunk.dirty = true;
            chunk.dirty_min_x = min_x; chunk.dirty_max_x = max_x; chunk.dirty_min_y = min_y; chunk.dirty_max_y = max_y;
        } else {
            chunk.dirty_min_x = std::min(chunk.dirty_min_x, min_x); chunk.dirty_max_x = std::max(chunk.dirty_max_x, max_x);
            chunk.dirty_min_y = std::min(chunk.dirty_min_y, min_y); chunk.dirty_max_y = std::max(chunk.dirty_max_y, max_y);
        }
        // Neighbouring Water and other materials react to what arrived or left.
        const auto origin_x = slot.coord.x * size, origin_y = slot.coord.y * size;
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        // B2 mutates authoritative cells inside its worker passes. As with
        // Wave, invalidate radius-one botanical certificates for the complete
        // changed box after joining all workers, before cellular jobs begin.
        // Edge activity wakes alone do not cover interior changed cells.
        invalidate_botanical_noops(origin_x + min_x, origin_y + min_y,
                                  origin_x + max_x, origin_y + max_y);
#endif
        if (min_x == 0 || min_y == 0 || max_x == size - 1 || max_y == size - 1) {
            // Walk the touched perimeter one activity block at a time (as
            // wave_flow does) so neighbouring chunks along an edge wake too.
            for (auto x = min_x;; x = std::min(x + block, max_x)) {
                wake_cell_neighborhood(origin_x + x, origin_y + min_y, false);
                wake_cell_neighborhood(origin_x + x, origin_y + max_y, false);
                if (x == max_x) break;
            }
            for (auto y = min_y;; y = std::min(y + block, max_y)) {
                wake_cell_neighborhood(origin_x + min_x, origin_y + y, false);
                wake_cell_neighborhood(origin_x + max_x, origin_y + y, false);
                if (y == max_y) break;
            }
        }
        // PressureFlow heads, wake bits, certificates and gas follow the write.
        invalidate_pressure_input(slot.coord, std::max(0, min_x - 2), std::max(0, min_y - 2),
                                  std::min(size - 1, max_x + 2), std::min(size - 1, max_y + 2), true);
        (void)slot_of;
    }
}
