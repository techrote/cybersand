// PF renaissance B2 "pressure bulk transport" (experimental, opt-in, NOT
// PressureFlow-exact). Included by world.cpp after world_pressure.inc.
//
// PressureFlow's prepared head field (hydrostatic runs, lid interpolation and
// gas gauges, unchanged) drives a bulk, conservative Water transport that
// replaces the per-cell PressureFlow kernel:
//   column pass  one task per chunk column: gravity settles each world column
//                bottom-up (a cell falls at most one row per tick), then marks
//                which Water cells have Water directly above them;
//   row pass     one task per chunk row: every Water cell updates its PF
//                velocity from the same head-gradient stencil and constants,
//                proposes one lateral transfer (momentum flux, or the resting
//                surface-skin levelling), targets accept from the left first,
//                then all transfers apply. Mass moves only between two cells
//                of the same row, so it is conserved exactly.
// Each task writes only cells of the chunks it owns in that pass (a chunk
// column, then a chunk row), and every decision reads either the immutable
// head snapshot or data owned by the same task, so results are identical for
// every worker count. The owner then reduces per-chunk change bits into render
// dirt, activity, head-cache invalidation and Empty-cell counts.

struct World::PressureBulkState {
    struct Slot {
        Chunk* chunk = nullptr;
        ChunkCoord coord{};
        std::uint16_t processable = 0;   // activity blocks this tick may solve
        std::uint8_t water_rows = 0;     // block rows holding Water after the column pass
        std::int32_t non_empty_delta = 0;
        std::int64_t overfill_delta = 0;  // visible -> overfill conversions (ledger)
        std::uint64_t moved = 0;
        bool any_changed = false, any_live = false;
    };
    struct Task { std::size_t first = 0, count = 0; std::int32_t first_row = 0, last_row = 0; };
    // Row-band tasks share chunks, so their counters are task-local and the
    // owner adds them up after the join.
    struct Acc {
        std::int32_t non_empty_delta = 0;
        std::int64_t overfill_delta = 0;
        std::uint64_t moved = 0;
        bool any_changed = false, any_live = false;
    };
    struct RowScratch {
        std::vector<Acc> acc;                 // per chunk position along the row
        std::vector<std::size_t> slot_at;     // chunk position -> slot index
        std::vector<std::int64_t> sample;     // PF gradient sample per cell
        std::vector<std::uint8_t> sample_ok, gap;
        std::vector<std::int32_t> mass, over, flow, out;
        std::vector<std::int8_t> dir;
        std::vector<std::uint8_t> kind;   // 0 solid, 1 Empty, 2 Water
        std::vector<Chunk*> chunk;
        std::vector<std::size_t> index;
    };
    std::vector<Slot> slots;                       // sorted by (x, y)
    std::vector<std::size_t> by_row;               // slot indices sorted by (y, x)
    std::vector<Task> column_tasks, row_tasks;
    std::vector<std::uint64_t> changed, live, covered; // per slot x words
    std::vector<RowScratch> scratch;               // per row task
    std::size_t words = 0;
    std::uint64_t ticks = 0, moved_units = 0;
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
    state.row_tasks.reserve(config_.maximum_chunk_count);
    state.changed.reserve(config_.maximum_chunk_count * state.words);
    state.live.reserve(config_.maximum_chunk_count * state.words);
    state.covered.reserve(config_.maximum_chunk_count * state.words);
}

void World::advance_pressure_bulk(TickStats& stats) {
    using P = PressureFlowParameters;
    auto& state = *pressure_bulk_;
    ++state.ticks;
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
                if (other != nullptr && other->pressure != nullptr)
                    state.slots.push_back({other, {coord.x + dx, coord.y + dy}});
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
    for (std::size_t i = 0; i < slot_count;) {
        auto j = i;
        while (j < slot_count && state.slots[j].coord.x == state.slots[i].coord.x) ++j;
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
    if (state.scratch.size() < state.row_tasks.size()) state.scratch.resize(state.row_tasks.size());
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
                                   std::int64_t after_over) {
        auto& cell = target_chunk.cells[at];
        auto& side = target_chunk.pressure->cells[at];
        acc.overfill_delta += after_over - before_over;
        if (after == 0 && after_over == 0) {
            cell = Chunk::Cell::for_material(Material::Empty);
            side = {};
            side.gas = kVacuumLabel;
            --acc.non_empty_delta;
        } else {
            if (before == 0 && before_over == 0) {
                cell = Chunk::Cell::for_material(Material::Water);
                cell.set_state_b(0);
                side = {};
                ++acc.non_empty_delta;
            }
            cell.set_state_a(static_cast<std::uint16_t>(after));
            side.overfill = static_cast<std::uint16_t>(after_over);
        }
        cell.set_epoch(update_epoch_);
        acc.any_changed = true;
        bit_set(state.changed, slot_index, at);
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
        // Gravity, bottom-up over the slots of this chunk column.
        for (auto k = task.count; k-- > 0;) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            if (slot.processable == 0U) continue;
            const auto origin_x = slot.coord.x * size, origin_y = slot.coord.y * size;
            for (std::int32_t ly = size; ly-- > 0;) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    auto& cell = slot.chunk->cells[at];
                        if (cell.material_value() != Material::Water || !processable(slot, lx, ly)) continue;
                        const auto x = origin_x + lx, y = origin_y + ly;
                        if (masked(x, y)) continue;
                        // The receiver: same slot or the slot below (same task).
                        PressureBulkState::Slot* below = &slot;
                        std::size_t below_index = slot_index, below_at = 0;
                        if (ly + 1 < size) {
                            below_at = at + stride;
                        } else {
                            if (k + 1 >= task.count || state.slots[slot_index + 1].coord.y != slot.coord.y + 1) continue;
                            below = &state.slots[slot_index + 1];
                            below_index = slot_index + 1;
                            below_at = static_cast<std::size_t>(lx);
                        }
                        if (const auto body = obstacle_at(x, y + 1); body != 0U) {
                            record_transient_contact(body, Material::Water, 0, 1, x, y);
                            continue;
                        }
                        auto& target = below->chunk->cells[below_at];
                        const auto material = target.material_value();
                        if (material != Material::Empty && material != Material::Water) continue;
                        const auto source_mass = static_cast<std::int64_t>(cell.state_a_value());
                        const auto source_over = static_cast<std::int64_t>(slot.chunk->pressure->cells[at].overfill);
                        const auto target_mass = material == Material::Water ? static_cast<std::int64_t>(target.state_a_value()) : 0;
                        const auto target_over = material == Material::Water
                            ? static_cast<std::int64_t>(below->chunk->pressure->cells[below_at].overfill) : 0;
                        // Only visible Water falls; a cell holding overfill is saturated.
                        const auto amount = source_over != 0 ? 0 : std::min(source_mass, maximum - target_mass);
                        if (amount <= 0) continue;
                        const auto flow = slot.chunk->pressure->cells[at].flow;
                        set_mass(*below, below_index, below_at, target_mass, target_mass + amount, target_over, target_over);
                        // A falling cell keeps its lateral momentum.
                        if (target_mass == 0) below->chunk->pressure->cells[below_at].flow = flow;
                        set_mass(slot, slot_index, at, source_mass, source_mass - amount, 0, 0);
                    slot.moved += static_cast<std::uint64_t>(amount);
                }
            }
        }
        // Overfill relay, bottom-up: overfill rises into unsaturated Water
        // or Empty above and passes through saturated cells, so a pressure
        // inflow at depth reaches the free surface within one tick (the
        // PressureFlow incompressible relay). It stays under a lid or body.
        for (auto k = task.count; k-- > 0;) {
            const auto slot_index = task.first + k;
            auto& slot = state.slots[slot_index];
            if (slot.processable == 0U) continue;
            const auto origin_x = slot.coord.x * size, origin_y = slot.coord.y * size;
            for (std::int32_t ly = size; ly-- > 0;) {
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    auto& side = slot.chunk->pressure->cells[at];
                        if (side.overfill == 0U || slot.chunk->cells[at].material_value() != Material::Water) continue;
                        const auto x = origin_x + lx, y = origin_y + ly;
                        if (masked(x, y - 1)) continue;
                        PressureBulkState::Slot* upper = &slot;
                        std::size_t upper_index = slot_index, upper_at = 0;
                        if (ly > 0) upper_at = at - stride;
                        else {
                            if (k == 0 || state.slots[slot_index - 1].coord.y + 1 != slot.coord.y) continue;
                            upper = &state.slots[slot_index - 1];
                            upper_index = slot_index - 1;
                            upper_at = static_cast<std::size_t>(size - 1) * stride + static_cast<std::size_t>(lx);
                        }
                        auto& above = upper->chunk->cells[upper_at];
                        const auto material = above.material_value();
                        if (material != Material::Empty && material != Material::Water) continue;
                        const auto above_visible = material == Material::Water ? static_cast<std::int64_t>(above.state_a_value()) : 0;
                        const auto above_over = material == Material::Water
                            ? static_cast<std::int64_t>(upper->chunk->pressure->cells[upper_at].overfill) : 0;
                        const auto own_visible = static_cast<std::int64_t>(slot.chunk->cells[at].state_a_value());
                        const auto own_over = static_cast<std::int64_t>(side.overfill);
                        const auto into_visible = std::min(own_over, maximum - above_visible);
                        const auto into_over = above_visible + into_visible >= maximum
                            ? std::min(own_over - into_visible, maximum - above_over) : 0;
                        const auto amount = into_visible + into_over;
                        if (amount <= 0) continue;
                        set_mass(*upper, upper_index, upper_at, above_visible, above_visible + into_visible,
                                 above_over, above_over + into_over);
                        set_mass(slot, slot_index, at, own_visible, own_visible, own_over, own_over - amount);
                    slot.moved += static_cast<std::uint64_t>(amount);
                }
            }
        }
        // Covered bits (Water directly above Water) and the block rows that
        // still hold Water, for the row pass.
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
    };

    // ---- Pass 2: rows. ----
    const auto row_task = [&](std::size_t task_index) {
        const auto& task = state.row_tasks[task_index];
        auto& scratch = state.scratch[task_index];
        // Lay out the task's chunks along x; gaps between slots stay solid.
        const auto first_slot = state.by_row[task.first];
        const auto last_slot = state.by_row[task.first + task.count - 1];
        const auto first_x = state.slots[first_slot].coord.x * size;
        const auto width = static_cast<std::size_t>((state.slots[last_slot].coord.x - state.slots[first_slot].coord.x + 1) * size);
        for (auto* v : {&scratch.mass, &scratch.over, &scratch.flow, &scratch.out}) v->assign(width, 0);
        scratch.dir.assign(width, 0);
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
        const auto stiffness = maximum * P::kOverfillStiffnessRows;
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
            std::uint32_t gauge_label = std::numeric_limits<std::uint32_t>::max();
            std::int64_t gauge_value = 0;
            const auto block_row = static_cast<unsigned>(ly / block);
            const auto works = [&](std::size_t c) {
                if (c >= slot_at.size() || slot_at[c] == std::numeric_limits<std::size_t>::max()) return false;
                const auto& slot = state.slots[slot_at[c]];
                return (slot.processable & row_mask) != 0U && ((slot.water_rows >> block_row) & 1U) != 0U;
            };
            for (std::size_t c = 0; c < slot_at.size(); ++c) {
                const auto s = slot_at[c];
                const auto base = c * static_cast<std::size_t>(size);
                // Only a processable segment and its two neighbours are read:
                // Water moves at most one cell and samples two cells sideways.
                const bool needed = works(c) || (c > 0 && works(c - 1)) || works(c + 1);
                if (s == std::numeric_limits<std::size_t>::max() || !needed) {
                    std::fill_n(scratch.kind.begin() + static_cast<std::ptrdiff_t>(base), size, std::uint8_t{0});
                    std::fill_n(scratch.dir.begin() + static_cast<std::ptrdiff_t>(base), size, std::int8_t{0});
                    std::fill_n(scratch.gap.begin() + static_cast<std::ptrdiff_t>(base), size, std::uint8_t{1});
                    continue;
                }
                std::fill_n(scratch.gap.begin() + static_cast<std::ptrdiff_t>(base), size, std::uint8_t{0});
                auto& slot = state.slots[s];
                for (std::int32_t lx = 0; lx < size; ++lx) {
                    const auto i = base + static_cast<std::size_t>(lx);
                    const auto at = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    const auto& cell = slot.chunk->cells[at];
                    const auto material = cell.material_value();
                    const bool masked = has_masks && obstacle_at(first_x + static_cast<std::int64_t>(i), y) != 0U;
                    scratch.kind[i] = masked ? 0 : material == Material::Empty ? 1 : material == Material::Water ? 2 : 0;
                    scratch.mass[i] = scratch.kind[i] == 2 ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
                    scratch.over[i] = scratch.kind[i] == 2 ? static_cast<std::int32_t>(slot.chunk->pressure->cells[at].overfill) : 0;
                    scratch.flow[i] = scratch.kind[i] == 2 ? slot.chunk->pressure->cells[at].flow : 0;
                    scratch.out[i] = 0; scratch.dir[i] = 0;
                    scratch.chunk[i] = slot.chunk; scratch.index[i] = at;
                    // The pressure_lateral_gradient sample of this cell.
                    scratch.sample_ok[i] = 0;
                    if (!masked && material == Material::Water) {
                        const auto h = slot.chunk->pressure->head[at];
                        const auto over = static_cast<std::int64_t>(scratch.over[i]);
                        scratch.sample[i] = (h == PressureChunk::kNoHead ? scratch.mass[i] + over
                                                                         : static_cast<std::int64_t>(h)) + stiffness * over;
                        scratch.sample_ok[i] = 1;
                    } else if (!masked && material == Material::Empty) {
                        const auto label = slot.chunk->pressure->cells[at].gas;
                        if (label != gauge_label) { gauge_label = label; gauge_value = pressure_->gauge_of_label(label); }
                        scratch.sample[i] = gauge_value;
                        scratch.sample_ok[i] = 1;
                    }
                }
            }
            // Proposals: PF velocity update from the prepared head field.
            for (std::size_t i = 0; i < width; ++i) {
                if (scratch.kind[i] != 2) continue;
                const auto s = slot_at[i / static_cast<std::size_t>(size)];
                auto& slot = state.slots[s];
                const auto lx = static_cast<std::int32_t>(i % static_cast<std::size_t>(size));
                if (!processable(slot, lx, ly)) continue;
                const auto x = first_x + static_cast<std::int64_t>(i);
                const auto at = scratch.index[i];
                const bool covered = bit_test(state.covered, s, at) != 0U;
                std::int64_t flow = scratch.flow[i];
                // Array stencil equal to pressure_lateral_gradient; the generic
                // path near a gap or the row edge (non-resident reads as 0).
                std::int64_t gradient = 0;
                if (i < 2 || i + 2 >= width || scratch.gap[i - 2] != 0U || scratch.gap[i - 1] != 0U ||
                    scratch.gap[i + 1] != 0U || scratch.gap[i + 2] != 0U) {
                    gradient = pressure_lateral_gradient(x, y);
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
                const auto band = std::max<std::int64_t>(1, ((flow == 0 ? P::kStartDeadBand255 : P::kMovingDeadBand255) *
                                                             maximum + 127) / 255);
                if (gradient > band || gradient < -band) {
                    const auto scale = maximum * P::kAccelDenominator;
                    const auto numerator = gradient * P::kAccelNumerator;
                    auto delta = numerator / scale;
                    const auto remainder = numerator - delta * scale;
                    const auto roll = static_cast<std::int64_t>(deterministic_random(x, y, 230U));
                    if ((remainder < 0 ? -remainder : remainder) * 256 > roll * scale) delta += remainder < 0 ? -1 : 1;
                    flow += delta;
                }
                if (flow != 0) {
                    const auto magnitude = flow < 0 ? -flow : flow;
                    const auto loss_numerator = magnitude * (256 - P::kRetain);
                    auto loss = loss_numerator / 256;
                    if (loss_numerator % 256 > static_cast<std::int64_t>(deterministic_random(x, y, 231U))) ++loss;
                    loss = std::min(magnitude, loss + P::kFriction);
                    flow += flow < 0 ? loss : -loss;
                    flow = std::clamp<std::int64_t>(flow, -P::kFlowScale, P::kFlowScale);
                }
                const auto mass = static_cast<std::int64_t>(scratch.mass[i]) + scratch.over[i];
                std::int64_t want = 0;
                std::int8_t step = 0;
                if (flow != 0) {
                    step = flow > 0 ? 1 : -1;
                    const auto target = static_cast<std::int64_t>(i) + step;
                    const bool inside = target >= 0 && target < static_cast<std::int64_t>(width);
                    const auto tx = x + step;
                    if (const auto body = obstacle_at(tx, y); body != 0U) {
                        record_transient_contact(body, Material::Water, step, 0, x, y);
                        flow = 0; step = 0;
                    } else if (!inside || scratch.kind[static_cast<std::size_t>(target)] == 0) {
                        flow = 0; step = 0;  // contact loss against a solid or unowned cell
                    } else {
                        const auto magnitude = flow < 0 ? -flow : flow;
                        const auto numerator = magnitude * mass;
                        want = numerator / P::kFlowScale;
                        if ((numerator % P::kFlowScale) * 256 >
                            static_cast<std::int64_t>(deterministic_random(x, y, 232U)) * P::kFlowScale) ++want;
                    }
                } else if (!covered) {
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
                if (want > 0 && step != 0) {
                    scratch.out[i] = static_cast<std::int32_t>(std::min(want, mass));
                    scratch.dir[i] = step;
                }
                if (flow != 0) { bit_set(state.live, s, at); scratch.acc[i / static_cast<std::size_t>(size)].any_live = true; }
            }
            // Acceptance: each receiver takes from its left proposer first.
            for (std::size_t t = 0; t < width; ++t) {
                if (scratch.kind[t] == 0) continue;
                // Visible room, then overfill room (PressureFlow overfill limit).
                auto room = (maximum - static_cast<std::int64_t>(scratch.mass[t])) +
                            (scratch.kind[t] == 2 ? maximum - static_cast<std::int64_t>(scratch.over[t]) : 0);
                for (const int from : {-1, 1}) {
                    const auto source = static_cast<std::int64_t>(t) + from;
                    if (source < 0 || source >= static_cast<std::int64_t>(width)) continue;
                    const auto s = static_cast<std::size_t>(source);
                    if (scratch.dir[s] != -from || scratch.out[s] <= 0) continue;
                    const auto accepted = std::max<std::int64_t>(0, std::min<std::int64_t>(scratch.out[s], room));
                    scratch.out[s] = static_cast<std::int32_t>(accepted);
                    room -= accepted;
                }
            }
            // Apply: new masses and mass-weighted momentum, then write back.
            for (std::size_t i = 0; i < width; ++i) {
                if (scratch.kind[i] == 0) continue;
                if (scratch.kind[i] == 1 && !(i > 0 && scratch.dir[i - 1] == 1 && scratch.out[i - 1] > 0) &&
                    !(i + 1 < width && scratch.dir[i + 1] == -1 && scratch.out[i + 1] > 0)) continue;
                const auto sent = static_cast<std::int64_t>(scratch.dir[i] != 0 ? scratch.out[i] : 0);
                const auto total_before = static_cast<std::int64_t>(scratch.mass[i]) + scratch.over[i];
                std::int64_t mass = total_before - sent;
                std::int64_t momentum = mass * scratch.flow[i];
                std::int64_t received = 0;
                for (const int from : {-1, 1}) {
                    const auto source = static_cast<std::int64_t>(i) + from;
                    if (source < 0 || source >= static_cast<std::int64_t>(width)) continue;
                    const auto s = static_cast<std::size_t>(source);
                    if (scratch.dir[s] != -from || scratch.out[s] <= 0) continue;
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
                }
                if (after > 0) chunk->pressure->cells[at].flow =
                    static_cast<std::int16_t>(std::clamp<std::int64_t>(momentum / after, -P::kFlowScale, P::kFlowScale));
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
    run(state.column_tasks.size(), column_task);
    run(state.row_tasks.size(), row_task);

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
