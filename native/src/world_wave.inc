// WAVE-MT-001 wave_flow_v1: bulk strip-parallel Water law (included by world.cpp).
//
// One round is three barriers over disjoint column strips:
//   column  settle each column (gravity, refill, overfill) and derive the
//           weight-above head of every cell; writes only its own columns;
//   flux    update the retained flux on each cell's right face from the head
//           difference; writes only its own faces, reads settled neighbours;
//   apply   move the whole-unit part of every flux; both sides of a face
//           evaluate the same pure function, so mass is conserved exactly.
// No pass depends on task order, so the result is identical for every worker
// count. A chunk stops being solved once it is at exact rest (no cell changed
// and every retained flux is zero) and is solved again when woken.

// Per-strip result of one tick for half of a chunk; reduced by the owner.
struct World::WaveHalf {
    std::int32_t min_x = 0, min_y = 0, max_x = -1, max_y = -1;
    std::int32_t peak = 0;
    std::int64_t flow = 0; // most units a round through a column of faces, over any sixteen columns; rest_ripple only
    std::int32_t non_empty_delta = 0;
    std::uint64_t moved = 0;
    struct Work {
        std::uint64_t column_rows = 0, deep_rows = 0, deep_columns = 0;
        std::uint64_t internal_faces = 0, boundary_faces = 0, boundary_transfers = 0;
        std::uint64_t body_columns = 0, body_presses = 0;
        std::uint64_t pool_columns = 0, pool_rows = 0;
    } work;
    std::uint64_t changed = 0;
    std::uint32_t invalid = 0;
    std::uint32_t transitions = 0; // cells that became or stopped being Water
    // Spill diagnostics; written only by the strip that owns this half.
    std::uint64_t spill_units = 0, relief_units = 0, spill_faces = 0;
    std::uint64_t falling_units = 0, falling_cells = 0;
    bool pending_flux = false;
    // Candidate rows for floating Oil to spread or follow a rising/falling Water surface.
    std::int32_t oil_first = std::numeric_limits<std::int32_t>::max(), oil_last = -1;
    // Separate neighbouring writers without over-aligning WaveChunk. C++17
    // aligned allocation imports CXXABI_1.3.11, above the Linux runtime floor.
    // A full cache line between counter sets works with ordinary allocation.
    std::array<std::uint8_t, 64> separation{};
    void touch(std::int32_t x, std::int32_t y) noexcept {
        if (max_x < min_x) { min_x = max_x = x; min_y = max_y = y; return; }
        min_x = std::min(min_x, x); max_x = std::max(max_x, x);
        min_y = std::min(min_y, y); max_y = std::max(max_y, y);
    }
};

struct World::WaveChunk {
    static constexpr std::uint8_t kGainMask = 3, kGainNormal = 1, kGainConfined = 2;
    static constexpr std::uint8_t kFull = 4, kSolid = 8, kWet = 16;
    // Gain bits are unused on solid faces. Keep a floating Oil lid distinct
    // from a rigid ceiling when a column continues from a sleeping chunk.
    static constexpr std::uint8_t kOilLid = kSolid | kGainNormal;
    // Bits 5-7: ceil(log2) of the responding rows of the cell's stack (0..5).
    static constexpr std::uint8_t kDepthShift = 5;
    static constexpr std::uint8_t kSaturated = 7; // depth code of a stack at the carrier ceiling
    // Spill only: depth code of a wet cell that nothing supports (it is falling).
    // Such a cell carries no hydrostatic head and never reports kFull.
    static constexpr std::uint8_t kFalling = 6;
    explicit WaveChunk(std::size_t count, std::size_t columns, bool smooth, bool hybrid = false)
        : flux(count, 0), rim(smooth ? 4U * columns : 0U, 0), weight(count, 0), meta(count, 0),
          vx(hybrid ? count : 0U, 0), vy(hybrid ? count : 0U, 0), fv(hybrid ? count : 0U, 0),
          scale(hybrid ? count : 0U, kScaleOne), rscale(hybrid ? count : 0U, kScaleOne),
          dry(columns, 0), inert_columns(columns, 0), rest_solid(2U * columns, 0), dry_known(2U * columns, 0), deep_base(columns, 0) {}
    static constexpr std::uint32_t kScaleOne = 65536;
    std::vector<std::int32_t> flux;   // authoritative: retained flux through the right face
    // Derived. Smoothing compares a face with its neighbours as they were before this
    // flux pass. A strip copies its own row first, and leaves the faces of its first and
    // last column here for the strips beside it: by half, then first or last, then row.
    std::vector<std::int32_t> rim;
    std::vector<std::int32_t> weight; // derived: head above the cell floor, in mass units
    std::vector<std::uint8_t> meta;   // derived: gain code, full, solid, wet
    // #1015 hybrid only (empty otherwise). vx/vy/scale are authoritative state;
    // fv is written by the flux pass and read by the following apply pass.
    std::vector<std::int16_t> vx;     // falling Water horizontal velocity, 1/256 cell per round
    std::vector<std::uint8_t> vy;     // falling Water fall speed, 1/16 cell per round
    std::vector<std::int16_t> fv;     // velocity carried by this round's right-face transfer, 1/256 cell per round
    std::vector<std::uint32_t> scale; // reconcile factor (q16) for this cell's outgoing faces
    std::vector<std::uint32_t> rscale; // reconcile factor (q16) for faces filling this open cell
    Chunk* left = nullptr;            // solved neighbours this tick, else null
    Chunk* right = nullptr;
    Chunk* above = nullptr;           // resident neighbour, solved or not
    Chunk* below = nullptr;
    bool right_paused = false;
    std::uint32_t quiet = 0;
    bool woken = true;
    // Derived, never hashed or serialized. A chunk with no Water in it or around it
    // has nothing to solve (Oil is only ever a lid on Water). `liquid` says whether it
    // held any when last looked at; the box says where cells were written since, which
    // is where new Water can be. `dry_settled`: one solve has retired the flux its last
    // Water left behind. `border`: something changed where a neighbour's Water can feel it.
    bool liquid = true, dry_settled = false, border = true, stirs = false;
    // The tick a body last moved here: until a while after it, waves keep all their life.
    std::uint64_t stirred = 0;
    // The last tick a face here moved more than rest_ripple; kept, hashed and saved only
    // while that option is on. `hushed` is this tick's verdict over the neighbourhood.
    std::uint64_t lively = 0;
    bool hushed = false;
    bool beyond_far = false; // derived each tick before strong flow promotes the cadence
    // Distance detail; hashed and saved only while it is on. `tier` says which
    // rounds the stretch this chunk belongs to takes. The law is the same in all of them.
    // `reason`: something other than Water wrote here since the last tick. `held`: near
    // until this tick.
    std::uint8_t tier = 0;
    bool reason = false;
    std::uint64_t held = 0;
    std::int64_t flow = 0; // of the last tick solved, in units of a near round
    static constexpr std::int32_t kFeels = 2;
    std::int32_t new_min_x = 0, new_min_y = 0, new_max_x = 1 << 20, new_max_y = 1 << 20;
    void written(std::int32_t x0, std::int32_t y0, std::int32_t x1, std::int32_t y1) noexcept {
        new_min_x = std::min(new_min_x, x0); new_min_y = std::min(new_min_y, y0);
        new_max_x = std::max(new_max_x, x1); new_max_y = std::max(new_max_y, y1);
        const auto side = static_cast<std::int32_t>(dry.size());
        if (side <= 128) for (std::size_t half = 0; half < 2U; ++half) {
            const auto first = half == 0U ? 0 : side / 2;
            if (x0 >= first + side / 2 || x1 < first) continue;
            for (auto y = std::max(y0, 0); y <= std::min(y1, side - 1); ++y) put(plain_rows, half, y, false);
        }
        border = border || x0 < kFeels || y0 < kFeels || x1 >= side - kFeels || y1 >= side - kFeels;
    }
    bool active = false;
    bool solve = false;
    // Derived certificate only, never hashed or serialized: consecutive ticks in
    // which this chunk was solved, changed nothing and carried no flux, under the
    // same solved neighbourhood and selected bounds. See rest_wave_columns.
    std::uint8_t still = 0;
    bool wanted = false; // this tick's solved neighbourhood, before dry air is left out of it
    std::uint8_t neighbourhood = 0;
    std::array<std::int64_t, 16> still_bounds{};
#if defined(CYBERSAND_WAVE_VERIFY_REST)
    bool rest_claim = false; // solved anyway; the owner checks nothing changed
#endif
    // Derived tick-local selected-core intersection, exclusive maxima.
    std::int32_t min_x = 0, min_y = 0, max_x = 0, max_y = 0;
    // A 128-cell chunk has at most two 64-cell source cores along a row,
    // so every selected row is a single interval, even for an L or diagonal.
    bool split_rows = false;
    std::int32_t row_min[2]{}, row_max[2]{};
    bool paused_east[2]{};
    [[nodiscard]] std::int32_t left_x(std::int32_t y) const noexcept {
        return split_rows ? row_min[y / 64] : min_x;
    }
    [[nodiscard]] std::int32_t right_x(std::int32_t y) const noexcept {
        return split_rows ? row_max[y / 64] : max_x;
    }
    [[nodiscard]] bool included(std::int32_t x, std::int32_t y) const noexcept {
        return y >= min_y && y < max_y && x >= left_x(y) && x < right_x(y);
    }
    [[nodiscard]] bool right_face_paused(std::int32_t x, std::int32_t columns) const noexcept {
        return x + 1 >= max_x && (max_x < columns || right_paused);
    }
    [[nodiscard]] bool paused_at(std::int32_t x, std::int32_t y, std::int32_t columns) const noexcept {
        return split_rows ? (x + 1 >= right_x(y) && (right_x(y) < columns || paused_east[y / 64]))
                          : right_face_paused(x, columns);
    }
    // A half that is entirely Empty with zeroed interior flux and derived
    // state. A face at the selected-region boundary can retain paused flux.
    // Its interior needs no work until something writes into it.
    std::array<bool, 2> clean{};
    // Derived cache only: actual cells are all Empty and weight/meta are zero.
    // Unlike clean, this makes no promise about retained or paused flux. The
    // allocated body-mask region may prevent clean/dry retirement even when
    // this half contains no occupied body cells. Never hash/serialize this
    // redundant certificate or use it to skip flux, apply or column physics.
    std::array<bool, 2> empty_derived{};
    // Per column: 0 unknown, 1 holds no Water (derived state is current),
    // 2 additionally holds nothing but Empty. A strip skips columns that are
    // dry in every chunk of its group. Each half owns its own columns.
    std::vector<std::uint8_t> dry;
    // Derived certificate only, never hashed or serialized: per column
    // 0 unknown, 1 neither Water nor Oil with current zero head and solid/empty
    // metadata, 2 additionally all Empty. A full included column without body
    // cells can certify it; owner wakes and positive Water writes invalidate it.
    // Unlike dry, this may remain valid inside the configured mask allocation.
    std::vector<std::uint8_t> inert_columns;
    // The same by rows, for each half: a row found without Water, Oil or body has its zero
    // heads and its solid marks, and `rest_solid` says which columns are solid there. It
    // holds until a wake, or until Water is written into it. Chunks of 128 rows at most.
    std::array<std::array<std::uint64_t, 2>, 2> rest_rows{};
    std::vector<std::uint64_t> rest_solid;
    // Derived only, by row for each half: columns whose zero head and solid mark are
    // already written for a cell without liquid. Cleared with `rest_rows` by any wake,
    // and wherever liquid is walked; saves writing the same zeros every round.
    std::vector<std::uint64_t> dry_known;
    // The inside of a pool. A row of a half holding nothing but solids and exact full
    // Water below every responding band has one head per column, base + maximum * row,
    // and no flux between its cells. All of this is derived, none of it hashed or
    // saved; anything that reads a stored head whole goes through head_at.
    using Rows = std::array<std::array<std::uint64_t, 2>, 2>; // a bit for each row of each half
    Rows calm_rows{};  // such a row, its cells untouched since; `rest_solid` has its solids
    Rows lazy_rows{};  // its inner heads are left in deep_base, only the edge columns are stored
    Rows still_rows{}; // every face but the last one of the half carries zero flux
    Rows edge_rows{};  // and so does the last
    Rows rim_zero{};   // and what `rim` holds of that row is zero
    // Rows of a half in which no cell is of a material with a rule to run: the generic
    // scheduler has nothing to look at there. Wave itself writes only Water and Empty;
    // whatever else is written goes through `written`.
    Rows plain_rows{};
    std::vector<std::int32_t> deep_base;
    std::int32_t deep_rise = 0;
    [[nodiscard]] static bool has(const Rows& rows, std::size_t half, std::int32_t row) noexcept {
        return row < 128 && ((rows[half][static_cast<std::size_t>(row >> 6)] >> (row & 63)) & 1U) != 0U;
    }
    static void put(Rows& rows, std::size_t half, std::int32_t row, bool on) noexcept {
        auto& word = rows[half][static_cast<std::size_t>(row >> 6)];
        const auto bit = std::uint64_t{1} << (row & 63);
        word = on ? word | bit : word & ~bit;
    }
    [[nodiscard]] std::int32_t head_at(std::size_t index) const noexcept {
        const auto size = dry.size();
        const auto column = index % size;
        const auto row = static_cast<std::int32_t>(index / size);
        const auto half = column < size / 2U ? 0U : 1U;
        const auto inner = column != 0U && column != size - 1U && column != size / 2U && column != size / 2U - 1U;
        return inner && has(lazy_rows, half, row) && (meta[index] & kWet) != 0U ? deep_base[column] + deep_rise * row : weight[index];
    }
    // Store the heads of these columns of a lazy row, before the row stops being one.
    void store_heads(std::size_t half, std::int32_t row, std::uint64_t which) noexcept {
        const auto size = dry.size();
        const auto first = half * (size / 2U), at = static_cast<std::size_t>(row) * size + first;
        for (std::size_t k = 1; k + 1U < size / 2U; ++k)
            if (((which >> k) & 1U) != 0U && (meta[at + k] & kWet) != 0U) weight[at + k] = deep_base[first + k] + deep_rise * row;
    }
    void end_lazy(std::size_t half) noexcept {
        for (std::size_t word = 0; word < 2U; ++word)
            for (auto rows = lazy_rows[half][word]; rows != 0U; rows &= rows - 1U)
                store_heads(half, static_cast<std::int32_t>(word) * 64 + std::countr_zero(rows), ~std::uint64_t{0});
        lazy_rows[half] = {};
        calm_rows[half] = {};
    }
    // Tick-local proof from the flux barrier: every outgoing face is zero.
    // Apply may skip a row only when its incoming boundary transfer is zero too.
    std::array<bool, 2> zero_flux{};
    std::array<bool, 2> dry_reset{true, true};
    // Derived invalidation bounds only, never hashed or serialized. Each
    // column task owns one word. All bits mean the original full reset.
    // Larger chunks and every unknown owner/mask/region wake keep that path.
    std::array<std::uint64_t, 2> dry_pending_columns{
        std::numeric_limits<std::uint64_t>::max(), std::numeric_limits<std::uint64_t>::max()};
    // No wake since the half was last passed over, so what it says of this row holds.
    [[nodiscard]] bool row_rests(std::size_t half, std::int32_t row) const noexcept {
        return has(rest_rows, half, row) && !dry_reset[half];
    }
    std::array<WaveHalf, 2> half{};

    // Consecutive complete column passes only. Each member of the vertical
    // group must still attest to the same solve and position in that group.
    // Derived and disposable, like the row certificates.
    struct Settled {
        std::uint64_t pass = 0, fixed = 0, masked = 0, occupied = 0;
        std::uint32_t rank = 0, count = 0;
    };
    std::array<Settled, 2> settled{};

    void reset(std::size_t index) noexcept {
        const auto size = dry.size();
        const auto half = index % size < size / 2U ? 0U : 1U;
        if (const auto row = static_cast<std::int32_t>(index / size); has(lazy_rows, half, row)) {
            store_heads(half, row, ~std::uint64_t{0});
            put(lazy_rows, half, row, false);
        }
        flux[index] = 0;
        weight[index] = 0;
        meta[index] = 0;
        if (!vx.empty()) {
            vx[index] = 0;
            vy[index] = 0;
            scale[index] = kScaleOne;
            rscale[index] = kScaleOne;
        }
    }

    // The owner says which cells were written, if any; an unknown wake may be anything.
    void wake(std::int32_t minimum_x = -1, std::int32_t maximum_x = -1) noexcept {
        const bool exact = dry.size() <= 128U && minimum_x >= 0 &&
                           maximum_x >= minimum_x && static_cast<std::size_t>(maximum_x) < dry.size();
        if (exact) {
            const auto columns = static_cast<std::int32_t>(dry.size());
            for (std::size_t h = 0; h < dry_pending_columns.size(); ++h) {
                // A pending unknown wake cannot be narrowed by a later edit.
                if (!dry_reset[h]) dry_pending_columns[h] = 0;
                const auto first = h == 0U ? 0 : columns / 2;
                const auto last = h == 0U ? columns / 2 : columns;
                const auto begin = std::max(first, minimum_x);
                const auto end = std::min(last, maximum_x + 1);
                if (begin < end) {
                    // A full 64-column half must not evaluate a shift by64.
                    // begin < end makes the lower endpoint at most63.
                    const auto upper = end - first == 64 ? std::numeric_limits<std::uint64_t>::max()
                        : (std::uint64_t{1} << (end - first)) - 1U;
                    const auto lower = (std::uint64_t{1} << (begin - first)) - 1U;
                    dry_pending_columns[h] |= upper & ~lower;
                }
            }
        } else {
            dry_pending_columns.fill(std::numeric_limits<std::uint64_t>::max());
        }
        woken = true;
        reason = true;
        calm_rows = {};
        still_rows = {};
        edge_rows = {};
        clean = {};
        empty_derived = {};
        dry_reset = {true, true};
    }

    // The same for writes inside one box of cells. Until the next pass the other rows are
    // still known to be pool, which spares the levelling scan their cells. The pass itself
    // starts afresh: keeping more than that across a wake differed from the original on
    // stress-canvas at tick 9. `columns` narrows dry_pending_columns as well.
    void wake_cells(std::int32_t x0, std::int32_t y0, std::int32_t x1, std::int32_t y1, bool columns) noexcept {
        const auto calm = calm_rows;
        if (columns) wake(x0, x1); else wake();
        const auto side = static_cast<std::int32_t>(dry.size());
        if (side > 128 || x0 < 0 || y0 < 0 || x1 >= side || y1 >= side) return;
        calm_rows = calm;
        for (std::size_t half = 0; half < 2U; ++half) {
            const auto first = half == 0U ? 0 : side / 2;
            if (x0 >= first + side / 2 || x1 < first) continue;
            for (auto y = y0; y <= y1; ++y) put(calm_rows, half, y, false);
        }
    }
};

// What tells one round from the next inside the passes.
struct World::WaveStep {
    std::uint32_t round = 0;       // phases the transfer rounding; hashed
    std::array<std::uint64_t, 3> column_pass{}; // by tier, consecutive column passes, for derived certificates
    bool final_round = false;      // the tick's last: Oil rides and faces throw
    std::array<bool, 3> runs{true, false, false}; // which tiers this round belongs to
};

struct World::WaveState {
    struct Entry {
        ChunkCoord coord;
        Chunk* chunk = nullptr;
    };
    struct Task {
        std::uint32_t first = 0, count = 0;
        std::uint8_t half = 0;
    };
    // An exposed face nominated for a ballistic launch by its strip.
    struct Launch {
        std::int64_t x = 0, y = 0;   // donor cell
        std::int32_t head = 0;       // donor head in mass units
        std::int32_t quantity = 0;   // share to hand over
        std::int32_t side = 0;       // +1 right, -1 left
        std::int32_t crest_speed_q = -1; // horizontal carried speed, or -1 for ordinary spray
    };
    // Liquid of one column that settles by itself: runs a fall could join. A run
    // on a solid parts from whatever lies under that solid.
    struct Cluster {
        std::int32_t from = 0, to = 0; // first and last row with liquid
        // The rest describes its lowest unbroken run:
        std::int32_t run = 0;          // first row
        std::int32_t odd = 0;          // lowest row that is not one exact full cell, Full before
        std::int32_t excess = 0;       // mass beyond one full cell a row
        std::int32_t lacking = 0;      // mass missing from the cells below its top
        std::uint8_t marks = 0;
    };
    static constexpr std::uint8_t kForeign = 1; // the cluster holds Oil or an empty Water cell
    static constexpr std::uint8_t kLoose = 2;   // a cell below the top did not carry support
    static constexpr std::uint8_t kOpen = 4;    // nothing solid under it
    static constexpr std::uint8_t kOver = 8;    // holds an overfilled cell
    static constexpr std::uint8_t kTopFull = 16; // the top cell was Full before
    // From this row down a column's head is base + maximum * row, under these marks.
    struct Segment {
        std::int32_t row = 0, base = 0;
        std::uint8_t marks = 0; // zero ends the run
    };
    static constexpr std::size_t kSweepColumns = 64, kClusters = 12, kSegments = 4 * kClusters;
    static constexpr std::size_t kCrumbs = 256; // named by one strip in one tick; the rest wait
    struct Scratch {
        std::vector<std::int32_t> mass, weight;
        std::vector<std::uint8_t> flags;
        std::vector<Cluster> clusters;       // kClusters for each column of the strip
        std::vector<Segment> segments;       // kSegments for each column
        std::vector<std::uint64_t> events;   // by row, columns whose next segment begins there
        std::vector<std::uint64_t> uneven;   // by row, Water that is not exactly one full cell
        std::vector<std::uint64_t> solids;   // by row, neither Empty nor liquid
        std::vector<std::int32_t> prior;     // one row of faces before a flux pass; wide strips only
        std::vector<std::uint8_t> lazy;      // by row, whether this pass left its heads in deep_base
        std::vector<std::uint64_t> inside; // by row, which columns of the half were walked there
        std::vector<std::int32_t> hvx, hvy; // #1015 hybrid: per-row velocity carried through the settle
        std::vector<Launch> launch;      // fixed capacity; filled only in the last round
        std::vector<std::array<std::int64_t, 2>> crumbs; // fixed capacity; loose remnants of far Water
        std::uint64_t launch_overflow = 0;
        std::array<std::uint64_t, 4> pass_ns{}; // column, flux, reconcile, apply
        std::uint32_t reused = 0;

        // The strip visits faces in vertical order. A full list must not
        // permanently exclude the bottom of a tall wall. For full-face mode
        // keep a deterministic reservoir sample; no worker allocates here.
        void nominate(const Launch& face, bool full_face, std::uint32_t round) noexcept {
            constexpr auto limit = WaveSpillConfig::kLaunchCandidatesPerTask;
            if (launch.size() < limit) {
                launch.push_back(face);
                return;
            }
            ++launch_overflow;
            if (full_face) {
                const auto seen = limit + launch_overflow;
                const auto slot = mix64((static_cast<std::uint64_t>(round) << 32U) ^ seen) % seen;
                if (slot < limit) launch[static_cast<std::size_t>(slot)] = face;
            }
        }
    };
    std::vector<Entry> sorted;
    struct Stretch { std::size_t first, last; std::uint8_t tier, before; };
    std::vector<Stretch> stretches; // distance detail: this tick's vertical runs of live chunks
    std::vector<Entry> live;        // and those chunks, in the order of `sorted`
    std::array<bool, 3> awake{true, false, false}; // tiers that take a round this tick
    std::vector<WaveChunk*> skipped;
    std::vector<ChunkCoord> grow;
    std::vector<Task> tasks;
    std::vector<Scratch> scratch;
    std::vector<std::int64_t> body_columns; // chunk columns holding occupied body cells
    std::array<std::uint64_t, 3> column_pass{}; // by tier
    std::uint64_t crumb_units = 0;              // given up so far; hashed and saved with distance detail
    detail::wave_rows::Kernels kernels = detail::wave_rows::select(true);
    bool time_tasks = false;
    bool full_solve = false; // solve what rests as well, for comparison
    std::int32_t maximum = 0, film = 0;
    // Hysteresis for the visible Oil/Water interface, in Water mass units.
    [[nodiscard]] std::int32_t oil_lift_threshold() const noexcept { return maximum + maximum / 2; }
    [[nodiscard]] std::int32_t oil_drop_threshold() const noexcept { return maximum / 4; }
    std::uint32_t round = 0;
    bool mask_present = false;
    // Exact occupied bounds, rebuilt by the exclusive owner before dispatch.
    // The configured mask region is storage capacity, often the whole canvas;
    // probing every cell of that allocation for one small body is redundant.
    // Keep the original region for dry/clean classification so this elides
    // only lookups known to return zero, without changing derived state.
    RectI64 occupied_mask_bounds{};
    // Hybrid release. `launch` is tick-local; `launch_backoff`
    // is carried state: the tick after a refused or deferred launch spills natively.
    bool launch = false, launch_backoff = false;
    // One dispatch runs every pass of the tick. A strip starts its next pass once it
    // and the strips on either side have finished the last one, so nobody waits for
    // the whole World. Strips in one half of a chunk column share a slot.
    std::vector<std::uint32_t> slots;                    // by task
    std::vector<std::array<std::uint32_t, 2>> beside;    // by slot, the slots west and east, or kNone
    std::unique_ptr<std::atomic<std::uint32_t>[]> pending; // by pass and slot, strips still to finish
    std::size_t pending_size = 0;
    std::unique_ptr<std::atomic<std::uint8_t>[]> claimed;  // by job
    std::size_t claimed_size = 0;
    std::atomic<std::size_t> first_open{0};
    static constexpr std::uint32_t kNone = ~std::uint32_t{0};
    WaveFlowDiagnostics diagnostics{};
};

namespace {

// Every option newer than the CYPS6 configuration layout has a tag of its own. Only
// those that differ from their default are hashed and saved, so a World that uses none
// keeps the bytes and the identity it always had.
struct WaveOption { std::uint16_t tag; std::int32_t WaveFlowConfig::* field; std::int32_t standard; };
constexpr std::array kWaveOptions{
    WaveOption{1, &WaveFlowConfig::rest_ripple, 0},
    WaveOption{2, &WaveFlowConfig::rest_ripple_ticks, 120},
    WaveOption{3, &WaveFlowConfig::lod, 0},
    WaveOption{4, &WaveFlowConfig::lod_near, 768},
    WaveOption{5, &WaveFlowConfig::lod_far, 2048},
    WaveOption{6, &WaveFlowConfig::lod_band, 256},
    WaveOption{7, &WaveFlowConfig::lod_hold, 120},
    WaveOption{8, &WaveFlowConfig::lod_lively, 512},
    WaveOption{9, &WaveFlowConfig::lod_far_period, 2},
    WaveOption{10, &WaveFlowConfig::lod_crumb, 0},
    WaveOption{11, &WaveFlowConfig::lod_crumb_limit, 1000},
};
[[nodiscard]] std::vector<std::pair<std::uint16_t, std::int32_t>> wave_options_in_use(const WaveFlowConfig& config) {
    std::vector<std::pair<std::uint16_t, std::int32_t>> used;
    for (const auto& option : kWaveOptions)
        if (config.*option.field != option.standard) used.emplace_back(option.tag, config.*option.field);
    return used;
}

[[nodiscard]] bool wave_chunk_coordinate_fits(ChunkCoord coord, std::int32_t size) noexcept {
    // Keep a whole chunk of arithmetic headroom for neighbour/core halos.
    // Explicitly refuse the extreme int64 fringe instead of wrapping it into
    // a distant resident chunk when the moving front requests a neighbour.
    const auto minimum = std::numeric_limits<std::int64_t>::min() / size + 1;
    const auto maximum = (std::numeric_limits<std::int64_t>::max() - (size - 1)) / size - 1;
    return coord.x >= minimum && coord.x <= maximum && coord.y >= minimum && coord.y <= maximum;
}

// Clip one positive-length mask axis to a strip's bounded local indices. The
// signed ordering makes each unsigned subtraction the exact nonnegative
// distance, even when the origins are more than INT64_MAX apart. Never form a
// global endpoint: an accepted mask may extend beyond the signed coordinate
// range, while only its representable occupied cells can be accessed.
[[nodiscard]] std::array<std::int32_t, 2> wave_clip_mask_axis(
    std::int64_t origin, std::int32_t count, std::int64_t start, std::int64_t extent) noexcept {
    const auto span = static_cast<std::uint64_t>(count);
    const auto length = static_cast<std::uint64_t>(extent);
    if (start >= origin) {
        const auto distance = static_cast<std::uint64_t>(start) - static_cast<std::uint64_t>(origin);
        const auto first = std::min(distance, span);
        const auto last = first + std::min(length, span - first);
        return {static_cast<std::int32_t>(first), static_cast<std::int32_t>(last)};
    }
    const auto distance = static_cast<std::uint64_t>(origin) - static_cast<std::uint64_t>(start);
    const auto last = distance >= length ? std::uint64_t{0} : std::min(length - distance, span);
    return {0, static_cast<std::int32_t>(last)};
}

// Whole mass units moved through a face in one round. The sub-unit part of the
// flux is resolved by a stateless additive threshold sequence over rows and
// rounds, with a per-column offset. For a constant flux, the average transfer
// over all 4096 round phases equals that flux. A single column's aggregate can
// still differ from its rounded total in a given round. Spreading the thresholds
// reduces the observed sampling noise without moving identical rows in lockstep;
// independent random rounding had kept disturbed pools sloshing indefinitely.
[[nodiscard]] inline std::uint32_t wave_transfer_key(std::int64_t x) noexcept {
    std::uint32_t k = static_cast<std::uint32_t>(x) * 73856093U;
    k ^= k >> 15;
    k *= 0x2C1B3C6DU;
    k ^= k >> 12;
    return k;
}
[[nodiscard]] inline std::int32_t wave_transfer(std::int32_t flux, std::int64_t x, std::int64_t y,
                                                std::uint32_t round) noexcept {
    if (flux == 0) return 0;
    const auto k = wave_transfer_key(x) + static_cast<std::uint32_t>(y) * 3093U + round * 2333U;
    return (flux + static_cast<std::int32_t>(k & 4095U)) >> WaveFlowParameters::kFluxShift;
}

// Wave Worlds already refuse physical serialization. Bind the new law and its
// live flight countdowns in both Wave hashes, without changing historical streams.
template <class Sink>
void hash_wave_discharge(Sink& hash, const WaveSpillConfig& spill,
                         std::span<const BallisticParcel> parcels) {
    if (spill.deep_draw != 0) {
        for (const char c : std::string_view{"wave-deep-draw"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, spill.deep_draw);
    }
    if (spill.full_face != 0) {
        for (const char c : std::string_view{"wave-full-face-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, spill.full_face);
    }
    if (spill.sheet_rate != 0) {
        for (const char c : std::string_view{"wave-sheet-rate"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, spill.sheet_rate);
    }
    if (spill.coyote_ticks != 0) {
        for (const char c : std::string_view{"wave-crest-flight"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, spill.coyote_ticks);
        hash_integer(hash, static_cast<std::uint64_t>(parcels.size()));
        for (const auto& parcel : parcels) hash_integer(hash, parcel.coyote_left);
    }
}

}  // namespace

void World::validate_wave_flow_config() const {
    if (!config_.wave_flow.enabled) return;
    using P = WaveFlowParameters;
    const auto& tune = config_.wave_flow;
    if (tune.substeps < 1 || tune.substeps > P::kMaximumSubsteps)
        throw std::invalid_argument("wave_flow substeps must be between 1 and 8");
    if (tune.active_rows < 1 || tune.active_rows > P::kMaximumActiveRows)
        throw std::invalid_argument("wave_flow active_rows must be between 1 and 32");
    if (tune.gain < 0 || tune.gain > P::kMaximumGain || tune.gain_confined < 0 || tune.gain_confined > P::kMaximumGain)
        throw std::invalid_argument("wave_flow gains outside 0..512");
    if (tune.floor_gain < 0 || tune.floor_gain > P::kMaximumFloorGain)
        throw std::invalid_argument("wave_flow floor_gain outside 0..4096");
    if (tune.deep_gain < 0 || tune.deep_gain > P::kMaximumGain)
        throw std::invalid_argument("wave_flow deep_gain outside 0..512");
    if (tune.flux_smoothing < 0 || tune.flux_smoothing > 64)
        throw std::invalid_argument("wave_flow flux_smoothing outside 0..64");
    if (tune.stiffness < tune.active_rows || tune.stiffness > P::kMaximumStiffness)
        throw std::invalid_argument("wave_flow stiffness must be at least active_rows and at most 4096");
    if (tune.damp_shift < 0 || tune.damp_shift > P::kMaximumDampingShift ||
        tune.calm_damp_shift < 0 || tune.calm_damp_shift > P::kMaximumDampingShift)
        throw std::invalid_argument("wave_flow damping shifts outside 0..16");
    if (tune.coast < 0 || tune.coast > P::kMaximumCoast || tune.level_shift < 0 || tune.level_shift > P::kMaximumLevelShift)
        throw std::invalid_argument("wave_flow coast/level tuning outside native bounds");
    if (tune.sleep_after < 1 || tune.sleep_after > P::kMaximumSleepAfter || tune.wake_peak < 0 || tune.wake_peak > P::kMaximumWakePeak)
        throw std::invalid_argument("wave_flow sleep/wake tuning outside native bounds");
    if (tune.rest_head < 0 || tune.rest_head > P::kMaximumRestHead || tune.stick < 0 || tune.stick > P::kMaximumStick ||
        tune.calm < 0 || tune.calm > P::kMaximumCalm)
        throw std::invalid_argument("wave_flow rest/calm tuning outside native bounds");
    if (tune.maximum_mass < config_.water_experiment_policy.maximum() || tune.maximum_mass > P::kMaximumTunedMass)
        throw std::invalid_argument("wave_flow maximum_mass outside the Water carrier range");
    if (tune.empty_pour_shift < 1 || tune.empty_pour_shift > P::kMaximumPourShift ||
        tune.flow_share_shift < 1 || tune.flow_share_shift > P::kMaximumPourShift ||
        tune.adhesion_shift < 0 || tune.adhesion_shift > P::kMaximumAdhesionShift)
        throw std::invalid_argument("wave_flow pour/share/adhesion shifts outside native bounds");
    if (tune.body_push < 0 || tune.body_push > 1024 || tune.body_push_by_mass < 0 || tune.body_push_by_mass > 1)
        throw std::invalid_argument("wave_flow body push outside 0..1024 or by-mass outside 0..1");
    if (tune.spill.enabled) {
        using S = WaveSpillConfig;
        if (tune.spill.fall < 1 || tune.spill.fall > S::kMaximumFall ||
            tune.spill.share_shift < 1 || tune.spill.share_shift > S::kMaximumShareShift ||
            tune.spill.draw < 0 || tune.spill.draw > S::kMaximumDraw ||
            tune.spill.deep_draw < 0 || tune.spill.deep_draw > S::kMaximumDraw ||
            tune.spill.draw_head < 0 || tune.spill.draw_head > S::kMaximumDrawHead ||
            tune.spill.stream < 0 || tune.spill.stream > S::kMaximumStream ||
            tune.spill.launch_min < 1 || tune.spill.launch_min > 255 ||
            tune.spill.launch_budget < 0 || tune.spill.launch_budget > S::kMaximumLaunchBudget ||
            tune.spill.launch_speed < 0 || tune.spill.launch_speed > S::kMaximumLaunchSpeed ||
            tune.spill.stream_share < 0 || tune.spill.stream_share > 255 ||
            tune.spill.catch_falling < 0 || tune.spill.catch_falling > 1 ||
            tune.spill.stream_draw < 0 || tune.spill.stream_draw > 255 ||
            tune.spill.sheet_rate < 0 || tune.spill.sheet_rate > 127 ||
            tune.spill.coyote_ticks < 0 || tune.spill.coyote_ticks > 8 ||
            tune.spill.full_face < 0 || tune.spill.full_face > 1)
            throw std::invalid_argument("wave_flow spill tuning outside native bounds");
    }
    if (tune.hybrid.enabled != 0) {
        const auto& h = tune.hybrid;
        if (h.enabled != 1 || !tune.spill.enabled)
            throw std::invalid_argument("wave_flow hybrid requires enabled=1 and spill");
        if (h.coast < 1 || h.coast > 65535 || h.face_shift < 0 || h.face_shift > 8 || h.gravity < 1 || h.gravity > 64 ||
            h.launch < 0 || h.launch > 255 || h.vmax < 16 || h.vmax > 255 || h.carry < 0 || h.carry > 512 ||
            h.drag < 0 || h.drag > 256 || h.receive_shift < 0 || h.receive_shift > 2 ||
            h.compress < 1 || h.compress > 65535 || h.compress_deep < 1 || h.compress_deep > 65535 ||
            h.deep_flow < 0 || h.deep_flow > 64 || h.carry_depth < 0 || h.carry_depth > 64 || h.share_shift < 0 || h.share_shift > 2 ||
            h.slot < 0 || h.slot > 32)
            throw std::invalid_argument("wave_flow hybrid tuning outside native bounds");
    }
    if (tune.rest_ripple < 0 || tune.rest_ripple > 1024 || tune.rest_ripple_ticks < 1 || tune.rest_ripple_ticks > 3600)
        throw std::invalid_argument("wave_flow rest_ripple outside 0..1024 or its ticks outside 1..3600");
    if (tune.lod < 0 || tune.lod > 1 || tune.lod_near < 0 || tune.lod_near > 65536 || tune.lod_far < tune.lod_near || tune.lod_far > 65536 ||
        tune.lod_band < 0 || tune.lod_band > 8192 || tune.lod_hold < 0 || tune.lod_hold > 3600 || tune.lod_lively < 0 || tune.lod_lively > 65535 ||
        tune.lod_far_period < 1 || tune.lod_far_period > 8 || tune.lod_crumb < 0 || tune.lod_crumb > 64 ||
        tune.lod_crumb_limit < 0 || tune.lod_crumb_limit > 100000)
        throw std::invalid_argument("wave_flow distance detail outside native bounds, or its far distance below its near one");
    if (tune.lod != 0 && (tune.hybrid.enabled != 0 || config_.bulk_pressure_pockets))
        throw std::invalid_argument("wave_flow distance detail does not support Hybrid transport or bulk pressure pockets");
    if (config_.backend != SimulationBackend::PhasedInPlace)
        throw std::invalid_argument("wave_flow requires the phased in-place backend");
    if (config_.water_experiment_policy.mass_bits() != 8U)
        throw std::invalid_argument("wave_flow requires 8-bit fractional Water mass");
    const auto water = config_.liquid_solver_policy.assignment(static_cast<std::uint16_t>(Material::Water));
    // Bulk pressure (B1) keeps the same fractional cell carrier under the
    // PressureFlow family so its gas topology owns air pockets; the per-cell
    // PressureFlow kernel never runs beside wave_flow.
    const bool bulk_carrier = config_.bulk_pressure_pockets && water &&
                              water->family == LiquidSolverFamily::PressureFlowV1;
    if (!water || (water->family != LiquidSolverFamily::FreeMassV1 && !bulk_carrier))
        throw std::invalid_argument("wave_flow requires Water assigned to freemass_v1 (the fractional carrier)");
    if (config_.chunk_size < 2 || config_.chunk_size % 2 != 0)
        throw std::invalid_argument("wave_flow requires an even chunk size");
    if (config_.settled_discovery_enabled)
        throw std::invalid_argument("wave_flow does not support settled discovery");
    // Generic ballistic_water_v1 (splashes, sprays, injected and body-launched
    // parcels) is admitted with or without spill: every parcel path respects
    // Wave overfill, paused cores and one-cell walls. Spill's hybrid release owns
    // exposed faces, so the WCX-FR per-cell face scan is refused only beside it.
    if (config_.ballistic_water.enabled && config_.ballistic_water.face_release && tune.spill.enabled)
        throw std::invalid_argument("wave_flow does not support ballistic face_release with spill; spill owns the release");
    if (config_.transport_policy.configured)
        throw std::invalid_argument("wave_flow does not support custom cellular transport policies");
}

bool World::wave_flow_enabled() const noexcept { return wave_ != nullptr; }

std::int32_t World::wave_flow_flux(std::int64_t x, std::int64_t y) const noexcept {
    if (wave_ == nullptr) return 0;
    const auto at = address(x, y);
    const auto* chunk = find_chunk(at.chunk);
    return chunk == nullptr ? 0 : chunk->wave->flux[at.index];
}

WaveFlowImpulseResult World::impart_wave_flow(RectI64 faces, std::int32_t delta_flux) {
    using O = WaveFlowImpulseOutcome;
    using L = WaveFlowImpulseLimits;
    WaveFlowImpulseResult result;
    if (tick_failed_) { result.outcome = O::WorldFailed; return result; }
    if (tick_in_progress_) { result.outcome = O::TickInProgress; return result; }
    if (wave_ == nullptr) { result.outcome = O::Disabled; return result; }
    // Include the right neighbour in the representability check. Refuse the
    // complete request before mutation; never clip a malformed actuator.
    if (faces.width <= 0 || faces.height <= 0 || faces.width > L::kMaximumFaces ||
        faces.height > L::kMaximumFaces / faces.width ||
        faces.x > std::numeric_limits<std::int64_t>::max() - faces.width ||
        faces.y > std::numeric_limits<std::int64_t>::max() - (faces.height - 1) ||
        delta_flux < -L::kMaximumDelta || delta_flux > L::kMaximumDelta)
        return result;
    const auto first = address(faces.x, faces.y).chunk;
    const auto last = address(faces.x + faces.width, faces.y + faces.height - 1).chunk;
    if (!wave_chunk_coordinate_fits(first, config_.chunk_size) ||
        !wave_chunk_coordinate_fits(last, config_.chunk_size)) return result;
    result.outcome = O::Applied;
    result.requested_faces = static_cast<std::uint32_t>(faces.width * faces.height);
    // A stopped actuator must be a true no-op, including sleep/hash witnesses.
    if (delta_flux == 0) return result;
    for (std::int64_t row = 0; row < faces.height; ++row) {
        const auto y = faces.y + row;
        for (std::int64_t column = 0; column < faces.width; ++column) {
            const auto x = faces.x + column;
            if (!simulation_includes_cell(x, y) || !simulation_includes_cell(x + 1, y)) { ++result.paused_faces; continue; }
            const auto left = address(x, y), right = address(x + 1, y);
            auto* a = find_chunk(left.chunk);
            auto* b = find_chunk(right.chunk);
            if (a == nullptr || b == nullptr) { ++result.nonresident_faces; continue; }
            if (transient_obstacle_at(x, y) != 0U || transient_obstacle_at(x + 1, y) != 0U) {
                ++result.blocked_faces; continue;
            }
            const auto material_a = a->cells[left.index].material_value();
            const auto material_b = b->cells[right.index].material_value();
            if (material_a != Material::Water || material_b != Material::Water) {
                if ((material_a != Material::Water && material_a != Material::Empty) ||
                    (material_b != Material::Water && material_b != Material::Empty)) ++result.blocked_faces;
                else ++result.dry_faces;
                continue;
            }
            auto& flux = a->wave->flux[left.index];
            // External forcing is bounded without reducing an already larger
            // native flux as an accidental consequence of saturation.
            const auto low = std::min(flux, -L::kMaximumExternalFlux);
            const auto high = std::max(flux, L::kMaximumExternalFlux);
            const auto next = static_cast<std::int32_t>(std::clamp<std::int64_t>(
                static_cast<std::int64_t>(flux) + delta_flux, low, high));
            const auto change = static_cast<std::int64_t>(next) - flux;
            if (change != delta_flux) ++result.saturated_faces;
            if (change == 0) continue;
            flux = next;
            result.applied_flux += change;
            ++result.changed_faces;
            wake_wave_chunk(*a);
            wake_wave_chunk(*b);
            a->wave->dry_settled = b->wave->dry_settled = false;
        }
    }
    return result;
}

WaveFlowDiagnostics World::wave_flow_diagnostics() const noexcept {
    if (wave_ == nullptr) return {};
    auto result = wave_->diagnostics;
    result.crumb_units = wave_->crumb_units;
    result.crumb_limit = wave_crumb_limit();
    for (const auto& [coord, chunk] : chunks_) {
        (void)coord;
        if (chunk->wave == nullptr) continue;
        result.storage_bytes += chunk->wave->flux.capacity() * sizeof(std::int32_t) +
                                (chunk->wave->weight.capacity() + chunk->wave->rim.capacity()) * sizeof(std::int32_t) +
                                chunk->wave->meta.capacity() + chunk->wave->dry.capacity() +
                                chunk->wave->inert_columns.capacity() +
                                (chunk->wave->rest_solid.capacity() + chunk->wave->dry_known.capacity()) * sizeof(std::uint64_t) +
                                chunk->wave->deep_base.capacity() * sizeof(std::int32_t) + sizeof(WaveChunk);
    }
    for (const auto& scratch : wave_->scratch)
        result.storage_bytes += (scratch.mass.capacity() + scratch.weight.capacity()) * sizeof(std::int32_t) +
                                scratch.flags.capacity() + scratch.launch.capacity() * sizeof(WaveState::Launch) +
                                scratch.crumbs.capacity() * sizeof(std::array<std::int64_t, 2>) +
                                scratch.clusters.capacity() * sizeof(WaveState::Cluster) +
                                scratch.segments.capacity() * sizeof(WaveState::Segment) +
                                (scratch.inside.capacity() + scratch.events.capacity() + scratch.uneven.capacity() +
                                 scratch.solids.capacity()) * sizeof(std::uint64_t) + scratch.lazy.capacity() + scratch.prior.capacity() * sizeof(std::int32_t);
    result.storage_bytes += wave_->sorted.capacity() * sizeof(WaveState::Entry) +
                            wave_->grow.capacity() * sizeof(ChunkCoord) +
                            wave_->tasks.capacity() * sizeof(WaveState::Task) +
                            wave_->slots.capacity() * sizeof(std::uint32_t) + wave_->beside.capacity() * sizeof(std::array<std::uint32_t, 2>) +
                            wave_->pending_size * sizeof(std::atomic<std::uint32_t>) + wave_->claimed_size +
                            wave_->scratch.capacity() * sizeof(WaveState::Scratch) + sizeof(WaveState);
    result.storage_bytes += (transient_obstacles_->wave_column_first_row.capacity() +
                             transient_obstacles_->wave_column_last_row.capacity()) * sizeof(std::uint64_t);
    return result;
}

// The legacy state_hash() contribution of a Wave World: everything that can
// change a later tick beyond the cells themselves. Two Worlds with equal cells
// and different retained momentum are different states. Mirrors the fields the
// versioned physical identity binds; absent for every other World.
void World::hash_wave_state(std::uint64_t& hash) const {
    if (wave_ == nullptr) return;
    for (const char c : std::string_view{"wave_flow_v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
    hash_integer(hash, WaveFlowParameters::kVersion);
    hash_integer(hash, config_.wave_flow.substeps);
    const auto& tune = config_.wave_flow;
    const bool tuned = tune.active_rows != WaveFlowParameters::kActiveRows ||
        tune.gain != WaveFlowParameters::kGain || tune.gain_confined != WaveFlowParameters::kGainConfined ||
        tune.stiffness != WaveFlowParameters::kStiffness || tune.damp_shift != WaveFlowParameters::kDampShift ||
        tune.coast != WaveFlowParameters::kCoast || tune.level_shift != WaveFlowParameters::kLevelShift ||
        tune.sleep_after != WaveFlowParameters::kSleepAfter || tune.wake_peak != WaveFlowParameters::kWakePeak ||
        tune.rest_head != WaveFlowParameters::kRestHead || tune.stick != WaveFlowParameters::kStick ||
        tune.calm != WaveFlowParameters::kCalm || tune.calm_damp_shift != WaveFlowParameters::kCalmDampShift ||
        tune.maximum_mass != WaveFlowParameters::kMaximumMass || tune.empty_pour_shift != WaveFlowParameters::kEmptyPourShift ||
        tune.flow_share_shift != WaveFlowParameters::kFlowShareShift || tune.adhesion_shift != WaveFlowParameters::kAdhesionShift;
    if (tuned) {
        for (const char c : std::string_view{"wave-authoring-tuning-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, tune.active_rows); hash_integer(hash, tune.gain); hash_integer(hash, tune.gain_confined);
        hash_integer(hash, tune.stiffness); hash_integer(hash, tune.damp_shift); hash_integer(hash, tune.coast);
        hash_integer(hash, tune.level_shift); hash_integer(hash, tune.sleep_after); hash_integer(hash, tune.wake_peak);
        hash_integer(hash, tune.rest_head); hash_integer(hash, tune.stick); hash_integer(hash, tune.calm);
        hash_integer(hash, tune.calm_damp_shift); hash_integer(hash, tune.maximum_mass);
        hash_integer(hash, tune.empty_pour_shift); hash_integer(hash, tune.flow_share_shift); hash_integer(hash, tune.adhesion_shift);
    }
    if (tune.flux_smoothing != 0) {
        for (const char c : std::string_view{"wave-flux-smoothing"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, tune.flux_smoothing);
    }
    if (tune.floor_gain != 0) {
        for (const char c : std::string_view{"wave-floor-gain"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, tune.floor_gain);
    }
    hash_wave_options(hash);
    if (tune.deep_gain != 0) {
        for (const char c : std::string_view{"wave-deep-gain"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, tune.deep_gain);
    }
    if (tune.spill.enabled) {
        // Absent while disabled, so every existing Wave World keeps its hash.
        for (const char c : std::string_view{"wave-spill-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, tune.spill.fall); hash_integer(hash, tune.spill.share_shift);
        hash_integer(hash, tune.spill.draw); hash_integer(hash, tune.spill.draw_head);
        hash_integer(hash, tune.spill.stream);
        hash_integer(hash, tune.spill.launch_min); hash_integer(hash, tune.spill.launch_budget);
        hash_integer(hash, tune.spill.launch_speed);
        hash_integer(hash, tune.spill.stream_share); hash_integer(hash, tune.spill.catch_falling);
        hash_integer(hash, static_cast<std::uint8_t>(wave_->launch_backoff));
        // Bound only when used, so every earlier spill World keeps its hash.
        if (tune.spill.stream_draw != 0) {
            for (const char c : std::string_view{"stream-draw"}) hash_byte(hash, static_cast<std::uint8_t>(c));
            hash_integer(hash, tune.spill.stream_draw);
        }
        hash_wave_discharge(hash, tune.spill, ballistic_parcels_);
    }
    const bool hybrid = tune.hybrid.enabled != 0;
    if (hybrid) {
        for (const char c : std::string_view{"wave-hybrid-1015-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
#define CYBERSAND_HASH_HYBRID(F) hash_integer(hash, tune.hybrid.F);
        WAVE_HYBRID_FIELDS(CYBERSAND_HASH_HYBRID)
#undef CYBERSAND_HASH_HYBRID
        // DISCHARGE-005: appended only when used, so slot 0 keeps the #1015 hash.
        if (tune.hybrid.slot != 0) {
            for (const char c : std::string_view{"wave-hybrid-slot-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
            hash_integer(hash, tune.hybrid.slot);
        }
    }
    hash_integer(hash, wave_->round);
    std::vector<ChunkCoord> coordinates;
    coordinates.reserve(chunks_.size());
    for (const auto& [coord, chunk] : chunks_) {
        (void)chunk;
        coordinates.push_back(coord);
    }
    std::sort(coordinates.begin(), coordinates.end());
    for (const auto coord : coordinates) {
        const auto* chunk = find_chunk(coord);
        if (chunk == nullptr || chunk->wave == nullptr) continue;
        const auto& wave = *chunk->wave;
        hash_integer(hash, coord.x);
        hash_integer(hash, coord.y);
        hash_integer(hash, wave.quiet);
        hash_integer(hash, static_cast<std::uint8_t>(wave.woken));
        for (const auto value : wave.clean) hash_integer(hash, static_cast<std::uint8_t>(value));
        for (const auto value : wave.dry_reset) hash_integer(hash, static_cast<std::uint8_t>(value));
        for (const auto value : wave.dry) hash_integer(hash, value);
        for (std::size_t i = 0; i < wave.flux.size(); ++i) {
            hash_integer(hash, wave.flux[i]);
            hash_integer(hash, wave.head_at(i));
            hash_integer(hash, wave.meta[i]);
            if (hybrid) {
                hash_integer(hash, wave.vx[i]);
                hash_integer(hash, wave.vy[i]);
                hash_integer(hash, wave.scale[i]);
                hash_integer(hash, wave.rscale[i]);
            }
        }
    }
}

// Options newer than the CYPS6 layout, in both Wave hashes only while one is in use.
template <class Sink>
void World::hash_wave_options(Sink& hash) const {
    const auto options = wave_options_in_use(config_.wave_flow);
    if (config_.wave_flow.lod == 0 && wave_->crumb_units != 0U) {
        for (const char c : std::string_view{"wave-loss-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
        hash_integer(hash, wave_->crumb_units);
    }
    if (options.empty()) return;
    for (const char c : std::string_view{"wave-options-v1"}) hash_byte(hash, static_cast<std::uint8_t>(c));
    for (const auto& [tag, value] : options) { hash_integer(hash, tag); hash_integer(hash, value); }
    const bool rests = config_.wave_flow.rest_ripple != 0, tiers = config_.wave_flow.lod != 0;
    if (!rests && !tiers) return;
    if (tiers) {
        hash_integer(hash, wave_->crumb_units);
        hash_integer(hash, static_cast<std::uint64_t>(wave_interests_.size()));
        for (const auto& r : wave_interests_) { hash_integer(hash, r.x); hash_integer(hash, r.y); hash_integer(hash, r.width); hash_integer(hash, r.height); }
    }
    std::vector<ChunkCoord> order;
    order.reserve(chunks_.size());
    for (const auto& entry : chunks_) order.push_back(entry.first);
    std::sort(order.begin(), order.end());
    for (const auto coord : order) {
        hash_integer(hash, coord.x); hash_integer(hash, coord.y);
        const auto& wave = *find_chunk(coord)->wave;
        if (rests) hash_integer(hash, wave.lively);
        if (!tiers) continue;
        hash_integer(hash, static_cast<std::uint8_t>(wave.tier | (wave.reason ? 4U : 0U)));
        hash_integer(hash, wave.held);
        hash_integer(hash, wave.flow);
    }
}

bool World::retune_wave(const WaveFlowConfig& next, std::string* refusal) {
    const auto refuse = [&](const char* why) {
        // Direct construction avoids GCC 13's newer string replacement ABI.
        if (refusal != nullptr) *refusal = std::string(why);
        return false;
    };
    if (tick_failed_) return refuse("the World has failed and takes no further changes");
    if (tick_in_progress_) return refuse("a tick is in progress");
    if (wave_ == nullptr || !next.enabled) return refuse("turning Wave Flow on or off needs a rebuilt World");
    if ((next.hybrid.enabled != 0) != (config_.wave_flow.hybrid.enabled != 0))
        return refuse("turning Hybrid transport on or off needs a rebuilt World");
    const auto previous = config_.wave_flow;
    if (next == previous) return true;
    config_.wave_flow = next;
    try { validate_wave_flow_config(); }
    catch (const std::exception& error) {
        config_.wave_flow = previous;
        return refuse(error.what());
    }
    const auto size = static_cast<std::size_t>(config_.chunk_size);
    for (auto& entry : chunks_) {
        auto& wave = *entry.second->wave;
        if (next.flux_smoothing != 0 && wave.rim.empty()) wave.rim.assign(4U * size, 0);
        wave.rim_zero = {};
        // A saved dry chunk has no proof that the new law has retired its
        // faces. Invalidate that proof here too so both continuations solve it.
        wave.dry_settled = false;
        wave.still = 0;
        if (previous.rest_ripple == 0) wave.lively = tick_index_;
        if (previous.lod == 0 || next.lod == 0) {
            wave.tier = 0;
            wave.held = 0;
            wave.flow = 0;
        }
        wake_wave_chunk(*entry.second);
    }
    for (auto& parcel : ballistic_parcels_)
        parcel.coyote_left = std::min(parcel.coyote_left, static_cast<std::uint8_t>(next.spill.enabled ? next.spill.coyote_ticks : 0));
    return true;
}

// A cell Water itself left or reached by way of a parcel: everything must look again, but
// it is no outside change, or its own spray would keep far Water near for ever.
void World::mark_water_moved(Chunk& chunk, std::int32_t local_x, std::int32_t local_y) {
    const bool reason = chunk.wave != nullptr && chunk.wave->reason;
    mark_cell_dirty(chunk, local_x, local_y);
    if (chunk.wave != nullptr) chunk.wave->reason = reason;
}

void World::reset_wave_cell(std::int64_t x, std::int64_t y) noexcept {
    if (wave_ == nullptr) return;
    const auto at = address(x, y);
    if (auto* chunk = find_chunk(at.chunk); chunk != nullptr) {
        chunk->wave->reset(at.index);
        wake_wave_cell(*chunk, at.local_x, at.local_y);
    }
    if (x == std::numeric_limits<std::int64_t>::min()) return;
    const auto left = address(x - 1, y);
    if (auto* chunk = find_chunk(left.chunk); chunk != nullptr) {
        chunk->wave->flux[left.index] = 0;
        wake_wave_cell(*chunk, left.local_x, left.local_y);
    }
}

void World::wake_wave_cell(Chunk& chunk, std::int32_t local_x, std::int32_t local_y) noexcept {
    chunk.wave->wake_cells(local_x, local_y, local_x, local_y, false);
    chunk.wave->written(local_x, local_y, local_x, local_y);
    chunk.wave->border = true;
}

void World::wake_wave_chunk(Chunk& chunk) noexcept {
    if (chunk.wave == nullptr) return;
    chunk.wave->wake();
    chunk.wave->written(0, 0, config_.chunk_size - 1, config_.chunk_size - 1);
}

// A body that covers or leaves a chunk wakes it without writing a cell in it.
bool World::set_wave_settling(std::uint32_t after_ticks) {
    if (tick_in_progress_ || wave_ == nullptr) return false;
    wave_settle_after_ = after_ticks;
    // Another law for what is nearly level: what was still under the old one is asked again.
    for (auto& [at, chunk] : chunks_) if (chunk->wave != nullptr) { chunk->wave->stirred = tick_index_; chunk->wave->still = 0; }
    return true;
}

void World::set_wave_task_timings(bool enabled) noexcept {
    if (wave_ != nullptr) wave_->time_tasks = enabled;
}

bool World::set_wave_full_solve(bool on) {
    if (tick_in_progress_ || wave_ == nullptr) return false;
    wave_->full_solve = on;
    return true;
}

void World::wake_wave_chunk_for_body(Chunk& chunk) noexcept {
    if (chunk.wave == nullptr) return;
    chunk.wave->wake();
    chunk.wave->border = true;
    chunk.wave->stirred = tick_index_;
}

void World::wave_column_task(std::size_t task_index, const WaveStep& step) noexcept {
    if (!step.runs[wave_->sorted[wave_->tasks[task_index].first].chunk->wave->tier]) return;
    // The extra certificate addresses allocated mask coverage suppressing the
    // original dry/clean shortcuts. It adds no skip when no configured mask
    // column crosses this strip. Choose once per task; compile all redundant
    // per-column certificate bookkeeping out of the ordinary unmasked path.
    bool mask_covered = false;
    if (wave_->mask_present) {
        const auto& task = wave_->tasks[task_index];
        const auto size = config_.chunk_size;
        const auto& origin = wave_->sorted[task.first].coord;
        const auto& mask = transient_obstacles_->region;
        const auto ys = wave_clip_mask_axis(origin.y * size, static_cast<std::int32_t>(task.count) * size,
                                            mask.y, mask.height);
        const auto xs = wave_clip_mask_axis(origin.x * size, size, mask.x, mask.width);
        const auto first_x = task.half == 0U ? 0 : size / 2;
        const auto last_x = task.half == 0U ? size / 2 : size;
        mask_covered = ys[0] < ys[1] && xs[0] < last_x && xs[1] > first_x;
    }
    if (mask_covered) {
        wave_column_task_impl<true>(task_index, step);
    } else {
        // Retire older mask-era certificates once per owned half, including
        // partial selections and long groups. The original column path need
        // not maintain them, and a returning mask must recertify actual data.
        const auto& task = wave_->tasks[task_index];
        for (std::uint32_t c = 0; c < task.count; ++c) {
            auto& certificate = wave_->sorted[task.first + c].chunk->wave->empty_derived[task.half];
            if (certificate) certificate = false;
        }
        wave_column_task_impl<false>(task_index, step);
    }
}

template <bool WithEmptyDerived>
void World::wave_column_task_impl(std::size_t task_index, const WaveStep& step) noexcept {
    using P = WaveFlowParameters;
    auto& state = *wave_;
    const auto& task = state.tasks[task_index];
    const auto tier = state.sorted[task.first].chunk->wave->tier;
    const auto& tune = config_.wave_flow;
    auto& scratch = state.scratch[task_index];
    const auto size = config_.chunk_size;
    const auto rows = static_cast<std::int32_t>(task.count) * size;
    const auto maximum = state.maximum;
    const auto first_x = task.half == 0U ? 0 : size / 2;
    const auto last_x = task.half == 0U ? size / 2 : size;
    const auto* entries = state.sorted.data() + task.first;
    const auto origin_x = entries[0].coord.x * size;
    const auto origin_y = entries[0].coord.y * size;
    auto* mass = scratch.mass.data();
    auto* weight = scratch.weight.data();
    auto* flags = scratch.flags.data();
    auto* const above = entries[0].chunk->wave->above;
    auto* const work = state.time_tasks ? &entries[0].chunk->wave->half[task.half].work : nullptr;
    const auto press_body = [&](std::uint16_t body, int dx, int dy, std::int64_t x, std::int64_t y, std::int32_t cell) {
        if (work) ++work->body_presses;
        wave_press_body(body, dx, dy, x, y, cell);
    };
    const bool spill = tune.spill.enabled;
    const auto fall = spill ? tune.spill.fall : 1;
    const auto& hyb = tune.hybrid;
    const bool hybrid = hyb.enabled != 0;
    // Spill and the hybrid both let loose Water fall several cells per round.
    const bool multi = fall != 1 || hybrid;
    auto* const hvx = hybrid ? scratch.hvx.data() : nullptr;
    auto* const hvy = hybrid ? scratch.hvy.data() : nullptr;
    std::uint64_t falling_units = 0, falling_cells = 0;
    // Body masks: only the rows of this strip inside the mask region are probed.
    const auto& mask = transient_obstacles_->region;
    std::int32_t mask_first = 0, mask_last = 0;
    std::int32_t mask_first_x = 0, mask_last_x = 0;
    std::int32_t occupied_first = 0, occupied_last = 0;
    std::int32_t occupied_first_x = 0, occupied_last_x = 0;
    if (state.mask_present) {
        const auto clipped_y = wave_clip_mask_axis(origin_y, rows, mask.y, mask.height);
        mask_first = clipped_y[0];
        mask_last = clipped_y[1];
        const auto clipped_x = wave_clip_mask_axis(origin_x, size, mask.x, mask.width);
        mask_first_x = clipped_x[0];
        mask_last_x = clipped_x[1];
        const auto& occupied = state.occupied_mask_bounds;
        const auto occupied_y = wave_clip_mask_axis(origin_y, rows, occupied.y, occupied.height);
        occupied_first = occupied_y[0];
        occupied_last = occupied_y[1];
        const auto occupied_x = wave_clip_mask_axis(origin_x, size, occupied.x, occupied.width);
        occupied_first_x = occupied_x[0];
        occupied_last_x = occupied_x[1];
    }
    constexpr std::uint32_t kMaximumGroup = 64;
    bool skip[kMaximumGroup] = {}, empty[kMaximumGroup] = {};
    [[maybe_unused]] bool reuse_empty[kMaximumGroup] = {};
#if defined(CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED)
    // Retained safety apparatus, deliberately absent from ordinary timing.
    // Check the actual storage, not another derived mark; remain effective
    // even if a diagnostic build also defines NDEBUG. Flux is not certified.
    [[maybe_unused]] const auto verify_empty_derived = [&](const Chunk& chunk) {
        for (std::int32_t ly = 0; ly < size; ++ly)
            for (auto lx = first_x; lx < last_x; ++lx) {
                const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) +
                                static_cast<std::size_t>(lx);
                if (chunk.cells[at].material_value() != Material::Empty ||
                    chunk.wave->weight[at] != 0 || chunk.wave->meta[at] != 0U)
                    std::terminate();
            }
    };
#endif
    for (std::uint32_t c = 0; c < task.count && (WithEmptyDerived || c < kMaximumGroup); ++c) {
        const auto base = static_cast<std::int32_t>(c) * size;
        auto& wave = *entries[c].chunk->wave;
        const bool full = !wave.split_rows && wave.min_y == 0 && wave.max_y == size &&
                          wave.min_x <= first_x && wave.max_x >= last_x;
        if constexpr (WithEmptyDerived) {
            // A partial pass cannot certify untouched cells, even if old dry
            // marks skip all selected columns. Tall groups retain fallback.
            if (!full || c >= kMaximumGroup) wave.empty_derived[task.half] = false;
            if (c >= kMaximumGroup) continue;
        }
        skip[c] = wave.clean[task.half] && full &&
                  !(base < mask_last && base + size > mask_first);
        if constexpr (WithEmptyDerived) {
            const bool occupied = base < occupied_last && base + size > occupied_first &&
                                  first_x < occupied_last_x && last_x > occupied_first_x;
            reuse_empty[c] = wave.empty_derived[task.half] && full && !occupied;
#if defined(CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED)
            if (reuse_empty[c]) verify_empty_derived(*entries[c].chunk);
#endif
        }
        empty[c] = true;
    }

    std::uint64_t reusable = ~std::uint64_t{0};
    scratch.reused = 0;
    for (std::uint32_t c = 0; c < task.count; ++c) {
        auto& wave = *entries[c].chunk->wave;
        const auto& cache = wave.settled[task.half];
        if (cache.pass + 1 != step.column_pass[tier] || cache.count != task.count || cache.rank != c)
            reusable = 0;
        reusable &= cache.fixed;
        if (!wave.dry_reset[task.half]) continue;
        reusable = 0; // owner writes, re-entry or another external wake
        wave.rest_rows[task.half] = {};
        wave.calm_rows[task.half] = {};
        std::fill_n(wave.dry_known.data() + (task.half == 0U ? 0 : size), size, std::uint64_t{0});
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
        // Only a preceding full zero-flux proof makes the original newly-dry
        // outgoing-face retirement redundant. Partial selections, body masks,
        // larger chunks and unknown writes retain the literal full reset.
        const bool retain = size <= 128 && !state.mask_present && wave.zero_flux[task.half] &&
                            !wave.split_rows && wave.min_y == 0 && wave.max_y == size &&
                            wave.min_x <= first_x && wave.max_x >= last_x;
        if (retain) {
            const auto changed = wave.dry_pending_columns[task.half];
            for (auto lx = first_x; lx < last_x; ++lx) {
                if ((changed & (std::uint64_t{1} << (lx - first_x))) == 0U) continue;
                wave.dry[static_cast<std::size_t>(lx)] = 0;
                wave.inert_columns[static_cast<std::size_t>(lx)] = 0;
            }
        } else
#endif
        {
            std::fill_n(wave.dry.data() + first_x, last_x - first_x, std::uint8_t{0});
            std::fill_n(wave.inert_columns.data() + first_x, last_x - first_x, std::uint8_t{0});
        }
        wave.dry_pending_columns[task.half] = std::numeric_limits<std::uint64_t>::max();
        wave.dry_reset[task.half] = false;
    }

    // Only the rows around a column's Water and Oil need the column law. Every
    // other row merely refreshes its derived state: zero head, and a solid mark on
    // whatever is not Empty. Cells lie row by row, so instead of walking all rows
    // of each column, one pass over the rows sorts them with 64-bit masks and finds
    // each column's clusters of liquid. A cluster is then one of three things:
    //   a pool   one unbroken run of supported Water on a floor. Settling only packs
    //            it downward, so its surface row and remainder say everything, and
    //            its heads are written row by row across the strip;
    //   a pack   the same run with loose Water above it. The loose rows, and the
    //            surface they land on, are walked cell by cell under the literal law;
    //   a tail   the exact full rows under the responding band of any other cluster,
    //            the rest of which is walked.
    // No column reads another's cells, so the order between columns is free. Rows
    // outside a partly covered chunk are walls, as below: unread and unwritten.
    constexpr std::int32_t kSweep = static_cast<std::int32_t>(WaveState::kSweepColumns);
    constexpr std::int32_t kWindows = static_cast<std::int32_t>(WaveState::kClusters);
    using State = WaveState;
    const auto columns = last_x - first_x;
    const auto every = columns >= 64 ? ~std::uint64_t{0} : (std::uint64_t{1} << columns) - 1U;
    // Loose Water falls at most this many cells a round (row_fall below).
    const std::int32_t reach = hybrid ? 16 : std::max(1, fall);
    const std::int32_t apart = reach + 6; // Rows without liquid that part two clusters, margins and all.
    struct Window { std::int32_t from, to; };
    std::uint64_t visited = 0, under_mask = 0, altered = 0;
    std::int32_t body_from[kSweep] = {}, body_to[kSweep] = {};
    std::int32_t cluster_count[kSweep] = {};
    auto* const inside = scratch.inside.data();
    auto* const events = scratch.events.data();
    auto* const uneven = scratch.uneven.data();
    auto* const solids = scratch.solids.data();
    auto* const lazy = scratch.lazy.data();
    std::uint64_t wet_in[kMaximumGroup], oil_in[kMaximumGroup], any_in[kMaximumGroup];
    std::int32_t pool_first = rows, pool_end = 0; // rows the row writer has to visit
    bool scanned = false;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
    constexpr bool sweepable = false; // The verifier keeps every column literal.
#else
    bool sweepable = columns <= kSweep && task.count <= kMaximumGroup;
    for (std::uint32_t c = 0; c < task.count && sweepable; ++c) {
        const auto& w = *entries[c].chunk->wave;
        sweepable = !w.split_rows && w.min_x <= first_x && w.max_x >= last_x;
    }
#endif
    // Reuse a fixed point of the vertical law only. All faces and
    // transfers are still live, even between two settled columns.
    bool certify = sweepable && size <= 128 && !state.full_solve && !config_.bulk_pressure_pockets;
    for (std::uint32_t c = 0; c < task.count && certify; ++c) {
        const auto& w = *entries[c].chunk->wave;
        certify = w.min_y == 0 && w.max_y == size;
    }
    if (!certify) reusable = 0;
    // The literal law stores every head. Hybrid deep flow moves the inside of a pool,
    // so there it is never still.
    const bool lazy_law = certify && !(hybrid && hyb.deep_flow != 0);
    if (!lazy_law) for (std::uint32_t c = 0; c < task.count; ++c) entries[c].chunk->wave->end_lazy(task.half);
    const bool pooling = certify && tune.maximum_mass > maximum;
    const auto prior_mask = entries[0].chunk->wave->settled[task.half].masked;
    std::uint64_t fixed = 0, masked = 0, skipped = 0;
    const auto each = [](std::uint64_t bits, const auto& visit) {
        for (; bits != 0U; bits &= bits - 1U) visit(std::countr_zero(bits));
    };
    const auto scan_liquid = [&] {
        scanned = true;
        std::fill_n(inside, rows, std::uint64_t{0});
        std::fill_n(events, rows + 1, std::uint64_t{0});
        std::fill_n(uneven, rows, std::uint64_t{0});
        std::fill_n(solids, rows, std::uint64_t{0});
        std::fill_n(lazy, rows, std::uint8_t{0});
        std::fill_n(wet_in, task.count, std::uint64_t{0});
        std::fill_n(oil_in, task.count, std::uint64_t{0});
        std::fill_n(any_in, task.count, std::uint64_t{0});
        std::uint64_t liquid_above = 0, oil_above = 0, loose = 0, over = 0, hollow = 0;
        std::int32_t excess[kSweep] = {}, lacking[kSweep] = {}, odd[kSweep] = {}; // of each column's current run
        const auto latest = [&](std::int32_t k) -> State::Cluster& {
            return scratch.clusters[static_cast<std::size_t>(k * kWindows + cluster_count[k] - 1)];
        };
        const auto finish = [&](std::uint64_t ended, std::uint64_t solid, std::int32_t r) {
            each(ended, [&](std::int32_t k) {
                auto& cluster = latest(k);
                const auto has = [&](std::uint64_t mask, std::uint8_t mark) { return ((mask >> k) & 1U) != 0U ? mark : std::uint8_t{0}; };
                cluster.to = r - 1;
                cluster.odd = has(oil_above, 1) != 0U ? r - 1 : odd[k]; // Oil never stands in an exact tail
                cluster.excess = excess[k];
                cluster.lacking = lacking[k];
                cluster.marks = static_cast<std::uint8_t>((cluster.marks & (State::kForeign | State::kTopFull)) | has(hollow, State::kForeign) |
                    has(~solid, State::kOpen) | has(loose, State::kLoose) | has(over, State::kOver));
            });
        };
        const auto take_row = [&](std::int32_t r, const detail::wave_rows::Masks& row, std::uint64_t solid) {
            const auto liquid = row.water | row.oil;
            if ((liquid | liquid_above) == 0U) return;
            finish(liquid_above & ~liquid, solid, r);
            if (oil_above != 0U) each(oil_above & ~row.oil, [&](std::int32_t k) { odd[k] = r - 1; });
            const auto begins = liquid & ~liquid_above;
            const auto goes_on = liquid & ~begins;
            loose &= goes_on;
            over &= goes_on;
            hollow &= goes_on;
            each(begins, [&](std::int32_t k) {
                auto& count = cluster_count[k];
                // Only Water with nothing solid under it can fall into the next run.
                if (count == 0 || ((r - latest(k).to > apart || (latest(k).marks & State::kOpen) == 0U) && count != kWindows)) {
                    ++count;
                    latest(k) = {r, r, r, r - 1, 0, 0, 0};
                }
                auto& cluster = latest(k);
                cluster.run = r;
                cluster.marks = static_cast<std::uint8_t>((cluster.marks & ~State::kTopFull) | (((row.full >> k) & 1U) != 0U ? State::kTopFull : 0U));
                excess[k] = lacking[k] = 0;
                odd[k] = r - 1;
            });
            if (row.oil != 0U) each(row.oil & (~oil_above | begins), [&](std::int32_t k) { latest(k).marks |= State::kForeign; });
            loose |= row.water & ~row.full & goes_on;
            uneven[r] = row.water & ~row.exact;
            if (const auto irregular = row.water & ~(row.exact & row.full); irregular != 0U) {
                const auto* cells = entries[r / size].chunk->cells.data() + static_cast<std::size_t>(r % size) * static_cast<std::size_t>(size) + first_x;
                const auto extremes = state.kernels.tally(cells, irregular, goes_on, r, maximum, excess, lacking, odd, columns);
                over |= extremes.over;
                hollow |= extremes.hollow;
            }
            liquid_above = liquid;
            oil_above = row.oil;
        };
        for (std::uint32_t c = 0; c < task.count; ++c) {
            const auto base = static_cast<std::int32_t>(c) * size;
            if (skip[c] || (WithEmptyDerived && reuse_empty[c])) { take_row(base, {}, 0); continue; } // Proved Empty.
            const auto& w = *entries[c].chunk->wave;
            if (w.min_y > 0) take_row(base, {}, every);
            const auto at = static_cast<std::size_t>(w.min_y) * static_cast<std::size_t>(size) + static_cast<std::size_t>(first_x);
            const auto* row = entries[c].chunk->cells.data() + at;
            const auto* meta = w.meta.data() + at;
            const auto* const rests = w.rest_rows[task.half].data();
            const auto* const marks = w.rest_solid.data() + (task.half == 0U ? 0 : size);
            for (std::int32_t ly = w.min_y; ly < w.max_y; ++ly, row += size, meta += size) {
                const auto r = base + ly;
                if (size <= 128 && ((rests[ly >> 6] >> (ly & 63)) & 1U) != 0U) { // Nothing was written here.
                    solids[r] = marks[ly];
                    take_row(r, {}, marks[ly]);
                    continue;
                }
                if (WaveChunk::has(w.calm_rows, task.half, ly)) { // The inside of a pool, untouched.
                    const auto water = every & ~marks[ly];
                    solids[r] = marks[ly];
                    take_row(r, {water, 0, 0, water, water}, marks[ly]);
                    continue;
                }
                const auto masks = state.kernels.classify(row, meta, columns, static_cast<std::uint32_t>(Material::Water),
                    static_cast<std::uint32_t>(Material::Oil), static_cast<std::uint32_t>(maximum), WaveChunk::kFull);
                solids[r] = every & ~(masks.water | masks.oil | masks.empty);
                take_row(r, masks, solids[r]);
            }
            if (w.max_y < size) take_row(base + w.max_y, {}, every);
        }
        finish(liquid_above, every, rows); // The bottom of what is solved carries, as a floor does.
    };
    // A pool, packed: `full` rows stand on row `to`, with `rest` units in row `mark` above them.
    struct Pool { std::int32_t from, to, mark, full, rest; std::uint8_t marks; };
    // The same under a walked window that ends in row `mark`. The heads pass says how
    // the stack that reaches the packed rows began: its first row, depth and head.
    struct Pack { std::int32_t run = 0, to = 0, full = 0, rest = 0, start = 0, head = 0; std::uint8_t marks = 0, gain = 0, depth = 0; };

    for (auto lx = first_x; lx < last_x; ++lx) {
        // Rectangular coverage has a uniform horizontal span down the
        // entire chunk column. With islands a lower row may be wider.
        if (!has_simulation_regions() &&
            (lx < entries[0].chunk->wave->min_x || lx >= entries[0].chunk->wave->max_x)) continue;
        const bool masked_column = mask_last > mask_first && lx >= mask_first_x && lx < mask_last_x;
        // Strip rows [body_first, body_last) that can hold a body cell in this column.
        // Without per-column data, fall back to the whole occupied rectangle.
        std::int32_t body_first = 0, body_last = 0;
        if (masked_column && occupied_last > occupied_first && lx >= occupied_first_x && lx < occupied_last_x) {
            const auto& wave_column_first_row = transient_obstacles_->wave_column_first_row;
            const auto& wave_column_last_row = transient_obstacles_->wave_column_last_row;
            // lx is inside the mask's clipped x-range, so this is the exact non-negative offset.
            const auto mx = static_cast<std::uint64_t>(origin_x + lx) - static_cast<std::uint64_t>(mask.x);
            if (mx < wave_column_first_row.size() && mx < wave_column_last_row.size()) {
                if (wave_column_first_row[mx] < wave_column_last_row[mx]) {
                    // An occupied cell's global row is representable; the extent is non-negative.
                    const auto rows_clip = wave_clip_mask_axis(origin_y, rows,
                        static_cast<std::int64_t>(static_cast<std::uint64_t>(mask.y) + wave_column_first_row[mx]),
                        static_cast<std::int64_t>(wave_column_last_row[mx] - wave_column_first_row[mx]));
                    body_first = rows_clip[0];
                    body_last = rows_clip[1];
                }
            } else {
                body_first = occupied_first;
                body_last = occupied_last;
            }
        }
        const bool body_column = body_last > body_first;
        if (work && body_column) ++work->body_columns;
        const auto bit = std::uint64_t{1} << ((lx - first_x) & 63);
        if (masked_column) masked |= bit;
        if ((reusable & bit) && !body_column && (bit & (prior_mask ^ masked)) == 0) {
            fixed |= bit;
            skipped |= bit;
            ++scratch.reused;
            continue;
        }
        const auto falling_before = falling_cells;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        bool inert_claim = false;
#endif
        if (masked_column && !body_column) {
            bool inert = true;
            for (std::uint32_t c = 0; c < task.count && inert; ++c) {
                const auto& w = *entries[c].chunk->wave;
                inert = !w.split_rows && w.min_y == 0 && w.max_y == size && w.min_x <= first_x && w.max_x >= last_x &&
                        w.inert_columns[static_cast<std::size_t>(lx)] != 0U;
            }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            inert_claim = inert;
#else
            if (inert) {
                // Exactly the authoritative writes of the full masked path for a
                // column holding no Water/Oil with current derived state: the
                // masked dry mark 0, and any non-Empty material retires the
                // clean/empty certificates. Weight/meta/cells are unchanged.
                for (std::uint32_t c = 0; c < task.count; ++c) {
                    auto& w = *entries[c].chunk->wave;
                    w.dry[static_cast<std::size_t>(lx)] = 0;
                    if (c < kMaximumGroup && w.inert_columns[static_cast<std::size_t>(lx)] == 1U) {
                        empty[c] = false;
                        w.clean[task.half] = false;
                        skip[c] = false;
                        if constexpr (WithEmptyDerived) {
                            if (w.empty_derived[task.half]) w.empty_derived[task.half] = false;
                            reuse_empty[c] = false;
                        }
                    }
                }
                continue;
            }
#endif
        }
        if (!masked_column) {
            // A column that is dry in every chunk of the group cannot change:
            // liquid enters it only through the apply pass or an owner edit,
            // and both clear the mark.
            bool dry = true;
            for (std::uint32_t c = 0; c < task.count && dry; ++c)
                dry = !entries[c].chunk->wave->split_rows && entries[c].chunk->wave->min_y == 0 && entries[c].chunk->wave->max_y == size &&
                      entries[c].chunk->wave->dry[static_cast<std::size_t>(lx)] != 0U;
            if (dry) {
                for (std::uint32_t c = 0; c < task.count && c < kMaximumGroup; ++c)
                    if (entries[c].chunk->wave->dry[static_cast<std::size_t>(lx)] != 2U) empty[c] = false;
                continue;
            }
        }
        // The rows of these windows are walked, all of them unless better is known.
        Window span[kWindows] = {{0, rows}};
        Window tail[kWindows] = {}; // the exact full rows left out under each window
        Pool pool[kWindows];
        Pack pack[kWindows];
        std::int32_t held[kWindows] = {}; // the last liquid row each window answers for
        std::int32_t spans = 1, pools = 0;
        std::uint32_t pooled = 0; // which of the column's clusters are pools
        bool windowed = false;
        const auto k = lx - first_x;
        if (sweepable) {
            if (!scanned) scan_liquid();
            visited |= bit;
            if (masked_column) under_mask |= bit;
            body_from[k] = body_first;
            body_to[k] = body_last;
            if (cluster_count[k] == 0) continue;
            windowed = true;
            spans = 0;
            const auto keep = tune.active_rows + 1;
            for (std::int32_t n = 0; n < cluster_count[k]; ++n) {
                const auto& cluster = scratch.clusters[static_cast<std::size_t>(k * kWindows + n)];
                // A body may stand clear above or below, but not lie against the pool.
                const auto clear_of = [&](std::int32_t from, std::int32_t to) { return !body_column || body_last <= from || body_first > to; };
                // A run resting on a floor, every cell under its top Full before: support
                // passes down all of it, so the settle fills each gap from above whatever
                // the distance. What is left is the same Water packed from the floor up.
                // Where a cell was not Full, what is above it falls at most `fall` rows:
                // enough while the gaps below add up to no more than that many cells.
                // With a fall of one, a gap can stay open where a whole cell drained away.
                held[spans] = cluster.to;
                const bool alone = cluster.from == cluster.run;
                const bool loose = (cluster.marks & State::kLoose) != 0U;
                if (pooling && (cluster.marks & (State::kForeign | State::kOpen)) == 0U &&
                    (!loose || (!hybrid && cluster.lacking <= maximum * reach)) &&
                    (multi || ((cluster.marks & State::kOver) == 0U && cluster.excess > -maximum))) {
                    const auto total = static_cast<std::int64_t>(cluster.to - cluster.run + 1) * maximum + cluster.excess;
                    const auto full = static_cast<std::int32_t>(total / maximum), rest = static_cast<std::int32_t>(total % maximum);
                    const auto mark = cluster.to - full, top = rest != 0 ? mark : mark + 1;
                    bool fits = top >= 1 && top >= cluster.run - (alone ? 4 : 1) && clear_of(std::min(top, cluster.run) - 2, cluster.to + 1) &&
                                // A full top cell under a lid presses; that is the literal law's.
                                (rest != 0 || ((solids[top - 1] >> k) & 1U) == 0U);
                    for (auto r = top; r < cluster.run && fits; ++r) fits = ((solids[r] >> k) & 1U) == 0U;
                    if (hybrid && fits)
                        fits = entries[cluster.run / size].chunk->wave->vy[static_cast<std::size_t>(cluster.run % size) *
                                   static_cast<std::size_t>(size) + static_cast<std::size_t>(lx)] == 0U;
                    if (fits && alone) {
                        pool[pools++] = {cluster.from, cluster.to, mark, full, rest, cluster.marks};
                        pooled |= 1U << n;
                        continue;
                    }
                    if (fits && full != 0) {
                        span[spans] = {cluster.from, mark + 1};
                        pack[spans].run = cluster.run;
                        pack[spans].to = cluster.to;
                        pack[spans].full = full;
                        pack[spans].rest = rest;
                        pack[spans].marks = cluster.marks;
                        ++spans;
                        continue;
                    }
                }
                // A solid under the last row holds it. Without one, go far enough down that
                // nothing lands on the last row, which then stands for the open run beneath.
                const bool open = (cluster.marks & State::kOpen) != 0U;
                span[spans] = {cluster.from, open ? std::min(rows, cluster.to + reach + 2) : cluster.to + 1};
                // Full rows that rest on a floor take no mass from above and transmit
                // support. Keep the entire responding band and one additional full row
                // in the literal law. No assumptions about the motion, overfill, or
                // flux at the surface.
                // Under a body the band starts again, so count from below the body.
                auto exact = std::max(cluster.odd, cluster.run - 1) + 1;
                if (!clear_of(exact, cluster.to + reach + 2)) exact = body_last;
                const auto deep = exact + keep;
                if (certify && !open && cluster.to + 1 - deep >= 4) {
                    tail[spans] = {deep, cluster.to + 1};
                    span[spans].to = deep;
                }
                ++spans;
            }
        }
        // Both negative codes block Water transport. Oil can float, so it
        // does not supply the rigid-ceiling pressure response below it.
        constexpr std::int32_t oil_lid = -2;
        // Leading chunks with no Water/Oil, current derived state and no
        // body cells need no per-row work unless overfill rises into them. Keep
        // the two boundary rows loaded for heads and Oil look-behind.
        std::uint32_t inert_top = 0;
        while (!sweepable && inert_top + 1 < task.count && inert_top < kMaximumGroup) {
            const auto& w = *entries[inert_top].chunk->wave;
            if (!(!w.split_rows && w.min_y == 0 && w.max_y == size && w.min_x <= first_x && w.max_x >= last_x &&
                  w.inert_columns[static_cast<std::size_t>(lx)] != 0U)) break;
            if (body_column && body_first < static_cast<std::int32_t>(inert_top + 1) * size) break;
            ++inert_top;
        }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        const std::int32_t claim = static_cast<std::int32_t>(inert_top) * size;
#else
        if (!windowed) span[0].from = static_cast<std::int32_t>(inert_top) * size;
        constexpr std::int32_t claim = 0;
#endif
        // A fresh gather fact, never a retained certificate: without Water or
        // Oil, the column law has no movable mass or oil-lid state to resolve.
        // Body masking below can only replace a gathered value with Solid.
        bool contains_water_or_oil = false;
        const auto read_chunk = [&](std::uint32_t c, std::int32_t ly0, std::int32_t ly1) {
            const auto& chunk = *entries[c].chunk;
            if (c < kMaximumGroup && (skip[c] || (WithEmptyDerived && reuse_empty[c]))) {
                // Both certificates prove Empty cells and zero derived flags.
                // All column physics still runs, so inflow from above may
                // invalidate the certificate before scatter.
                const auto base = static_cast<std::size_t>(c) * static_cast<std::size_t>(size);
                std::fill_n(mass + base + ly0, ly1 - ly0, 0);
                std::fill_n(flags + base + ly0, ly1 - ly0, std::uint8_t{0});
                if (hybrid) {
                    std::fill_n(hvx + base + ly0, ly1 - ly0, 0);
                    std::fill_n(hvy + base + ly0, ly1 - ly0, 0);
                }
                return;
            }
            const auto* cells = chunk.cells.data() + lx;
            const auto* meta = chunk.wave->meta.data() + lx;
            const auto base = static_cast<std::int32_t>(c) * size;
            if (hybrid) {
                const auto* svx = chunk.wave->vx.data() + lx;
                const auto* svy = chunk.wave->vy.data() + lx;
                for (std::int32_t ly = ly0; ly < ly1; ++ly) {
                    const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size);
                    hvx[base + ly] = svx[at];
                    hvy[base + ly] = svy[at];
                }
            }
            for (std::int32_t ly = ly0; ly < ly1; ++ly) {
                const auto& cell = cells[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size)];
                const auto material = cell.material_value();
                if (!chunk.wave->included(lx, ly)) {
                    mass[base + ly] = -1;
                    flags[base + ly] = 0;
                    continue;
                }
                mass[base + ly] = material == Material::Water ? static_cast<std::int32_t>(cell.state_a_value())
                                  : material == Material::Empty ? 0 : material == Material::Oil ? oil_lid : -1;
                contains_water_or_oil = contains_water_or_oil ||
                    material == Material::Water || material == Material::Oil;
                flags[base + ly] = meta[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size)] & WaveChunk::kFull;
            }
        };
        for (std::int32_t w = 0; w < spans; ++w) for (std::uint32_t c = 0; c < task.count; ++c) {
            const auto trim = span[w].from, stop = span[w].to;
            const auto first_row = static_cast<std::int32_t>(c) * size;
            // The two rows above the trim are always loaded (Oil look-behind, heads
            // state), and the one row below a window (what its last cell rests on).
            if (first_row + size <= trim - 2) continue;
            if (first_row > stop) break;
            read_chunk(c, std::max(0, trim - 2 - first_row), std::min(size, stop + 1 - first_row));
        }
        for (std::int32_t w = 0; w < spans; ++w) {
            if (tail[w].to != 0) mass[tail[w].from] = -1; // support below the literal band
            if (pack[w].full == 0) continue;
            // The run below has settled already: its surface, and full rows under it.
            const auto mark = span[w].to - 1;
            for (auto r = pack[w].run; r < mark; ++r) mass[r] = 0;
            if (mark >= pack[w].run - 1) mass[mark] = pack[w].rest;
            if (hybrid) for (auto r = pack[w].run; r <= mark; ++r) hvx[r] = hvy[r] = 0;
            mass[mark + 1] = -1;
        }
        if (body_column) for (std::int32_t w = 0; w < spans; ++w) {
            const auto trim = span[w].from, stop = span[w].to;
            const auto last_body = std::min(body_last, stop + 1);
            for (auto r = windowed ? std::max(body_first, trim - 2) : body_first; r < last_body; ++r) {
                const auto body = obstacle_at(origin_x + lx, origin_y + r);
                if (body == 0U) continue;
                // Water resting on a body presses it down (the existing contract).
                // No liquid lies above a window, and the row over its margin is unread.
                if (r > 0 && (!windowed || r > trim) && mass[r - 1] > 0)
                    press_body(body, 0, 1, origin_x + lx, origin_y + r - 1, mass[r - 1]);
                mass[r] = -1;
            }
        }

#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        bool claim_holds = false;
        // Preserve this existing verifier's independent literal column law.
        constexpr bool verify_literal_column = true;
#else
        constexpr bool verify_literal_column = false;
#endif
        if (spans == 0) {
            // Nothing but pools: they are packed below.
        } else if (contains_water_or_oil || verify_literal_column) {
            // Settle, bottom-up. `dst` is the lowest cell that may still receive.
            // Cells that were full after the previous settle transmit support:
            // deficits left by lateral outflow are refilled from above without a
            // distance limit, so a hydrostatic stack never splits. Loose liquid
            // above anything else falls one cell per round. Excess is carried up
            // to the surface, or stays as overfill under a solid ceiling.
            std::int32_t dst = -1, segment_bottom = rows - 1;
            bool left_window = false;
            std::int64_t carry = 0;
            bool chain = false;
            // Usually overfill fits in the top cell. At extreme legal volumes it
            // is spread down the same sealed segment, never wrapped or discarded.
            // The segment originally held this quantity in uint16 cells, so it
            // necessarily has room when every lateral receiver is bounded too.
            const auto retain_overfill = [&](std::int32_t first, std::int32_t last) {
                for (auto row = first; row <= last && carry != 0; ++row) {
                    const auto added = std::min(carry, std::int64_t{65535} - mass[row]);
                    mass[row] += static_cast<std::int32_t>(added);
                    carry -= added;
                }
                if (carry != 0) {
                    if (windowed) left_window = true;
                    else ++entries[0].chunk->wave->half[task.half].invalid;
                    carry = 0;
                }
            };
            // Hybrid: each loose cell falls its own carried speed (at least one
            // cell), with a stateless position/round dither for the fraction.
            const auto row_fall = [&](std::int32_t r) noexcept {
                if (!hybrid) return fall;
                auto k = static_cast<std::uint32_t>(origin_x + lx) * 2654435761U;
                k ^= static_cast<std::uint32_t>(origin_y + r) * 40503U + step.round * 2246822519U;
                k ^= k >> 13;
                k *= 0x5bd1e995U;
                const auto d = (hvy[r] + static_cast<std::int32_t>((k >> 9) & 15U)) >> 4;
                return std::max(1, d);
            };
            // Momentum is mass-weighted where falling Water merges.
            const auto merge = [&](std::int32_t into, std::int32_t from, std::int32_t moved) noexcept {
                const auto held = static_cast<std::int64_t>(mass[into]);
                if (held <= 0) { hvx[into] = hvx[from]; hvy[into] = hvy[from]; return; }
                const auto total = held + moved;
                hvx[into] = static_cast<std::int32_t>((hvx[into] * held + static_cast<std::int64_t>(hvx[from]) * moved) / total);
                hvy[into] = static_cast<std::int32_t>((hvy[into] * held + static_cast<std::int64_t>(hvy[from]) * moved) / total);
            };
            const auto settle_row = [&](std::int32_t r) {
                if (mass[r] < 0) {
                    retain_overfill(r + 1, segment_bottom);
                    segment_bottom = r - 1;
                    dst = -1;
                    chain = false;
                    return;
                }
                auto amount = static_cast<std::int64_t>(mass[r]) + carry;
                carry = 0;
                // Spill lets loose liquid fall `fall` cells per round: `dst` then
                // stays the lowest free cell of the open run instead of the nearest.
                if (amount == 0) { if (!multi || dst <= r) dst = r; chain = false; return; }
                if (dst > r && !chain) dst = std::min(dst, r + row_fall(r));
                while (dst > r && amount > 0) {
                    const auto room = maximum - mass[dst];
                    if (room <= 0) { --dst; continue; }
                    const auto moved = static_cast<std::int32_t>(std::min(amount, static_cast<std::int64_t>(room)));
                    if (hybrid) merge(dst, r, moved);
                    mass[dst] += moved;
                    amount -= moved;
                }
                // What follows lands on top of what just landed, not beside its source.
                while (multi && dst > r && mass[dst] >= maximum) --dst;
                // Hybrid: falling Water keeps its own excess and falls with it;
                // carrying it up the run would raise a geyser above a drain.
                const bool falling_excess = hybrid && hvy[r] > 0 && dst > r;
                mass[r] = static_cast<std::int32_t>(std::min(amount, static_cast<std::int64_t>(falling_excess ? 65535 : maximum)));
                carry = amount - mass[r];
                chain = flags[r] != 0U;
                if (dst <= r || mass[dst] >= maximum) dst = mass[r] < maximum ? r : -1;
            };
            for (auto w = spans; w-- > 0 && !left_window;) {
                dst = -1;
                segment_bottom = span[w].to - 1;
                carry = 0;
                chain = false;
                const auto boundary = span[w].from > 0 ? span[w].from : claim;
                for (auto r = span[w].to - 1; r >= boundary; --r) settle_row(r);
                // A surface that rises takes the dry rows it needs above its window, a few as a
                // rule, and stops well short of what could fall from the next one. A window
                // that ends on a solid lets nothing fall, and that solid stops the rise.
                const auto limit = w == 0 ? 0 : mass[span[w - 1].to] < 0 ? span[w - 1].to - 1 : span[w - 1].to + 4;
                while (windowed && carry != 0 && !left_window && span[w].from > limit) {
                    const auto r = --span[w].from;
                    // Never read back over a window that is already prepared above a solid.
                    if (r >= 2 && (w == 0 || r - 2 > held[w - 1])) {
                        const auto c = static_cast<std::uint32_t>((r - 2) / size);
                        read_chunk(c, (r - 2) % size, (r - 2) % size + 1);
                        if (r - 2 >= body_first && r - 2 < body_last && obstacle_at(origin_x + lx, origin_y + r - 2) != 0U) mass[r - 2] = -1;
                    }
                    settle_row(r);
                    if (mass[r] < 0) ++span[w].from; // stopped by a solid, which stays outside
                }
                left_window = left_window || (windowed && carry != 0);
                // Overfill kept under a lid presses on the whole stack below it.
                if (pack[w].full != 0) for (auto r = span[w].from; r < span[w].to; ++r) left_window = left_window || mass[r] > maximum;
            }
            if (left_window) {
                std::fill_n(tail, kWindows, Window{});
                std::fill_n(pack, kWindows, Pack{});
                pools = 0;
                pooled = 0;
                // Overfill leaves its window: take the whole column instead. Its
                // bodies have been pressed already.
                windowed = false;
                spans = 1;
                span[0] = {0, rows};
                for (std::uint32_t c = 0; c < task.count; ++c) read_chunk(c, 0, size);
                for (auto r = body_first; r < body_last; ++r)
                    if (obstacle_at(origin_x + lx, origin_y + r) != 0U) mass[r] = -1;
                dst = -1;
                segment_bottom = rows - 1;
                carry = 0;
                chain = false;
                for (auto r = rows - 1; r >= 0; --r) settle_row(r);
            }
            // With no carried overfill an inert row neither gives nor receives.
    #if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            claim_holds = claim > 0 && carry == 0;
    #endif
            if (!windowed) {
                const auto boundary = span[0].from > 0 ? span[0].from : claim;
                if (span[0].from > 0 && carry != 0) {
                    // Fallback: overfill rises into the prefix. Load and settle it exactly.
                    for (std::uint32_t c = 0; c < inert_top; ++c) read_chunk(c, 0, c + 1 == inert_top ? size - 2 : size);
                    span[0].from = 0;
                }
                if (span[0].from == 0 && !sweepable) for (auto r = boundary - 1; r >= 0; --r) settle_row(r);
                retain_overfill(0, segment_bottom);
            }

            for (std::int32_t w = 0; w < spans; ++w) {
            const auto trim = span[w].from, stop = span[w].to;
            // Heads, top-down. The head of a wet cell is the weight of the liquid
            // resting on its floor: its own mass, plus what the cell above carries
            // if this cell is full. A unit moved sideways at a row then changes
            // potential energy by exactly the head difference for any stack of
            // full, thin or falling cells, so retained flux cannot gain energy.
            // Accumulate in a wider temporary even though stored heads are bounded:
            // long legal uint16 stacks must never overflow before saturation.
            if (spill) {
                // Unsupported Water, bottom-up: a cell rests on a solid, on the
                // bottom of what is solved, or on a full resting cell. Anything
                // else is falling. `weight` holds the mark until heads replace it.
                bool support = stop == rows || mass[stop] < 0;
                for (auto r = stop - 1; r >= trim; --r) {
                    weight[r] = 0;
                    if (mass[r] <= 0) {
                        support = mass[r] < 0;
                        if (hybrid) hvx[r] = hvy[r] = 0;
                        continue;
                    }
                    if (!support) {
                        weight[r] = 1;
                        falling_units += static_cast<std::uint64_t>(mass[r]);
                        ++falling_cells;
                        if (hybrid) {
                            // Accelerate under gravity; air drag on the sideways motion.
                            hvy[r] = std::min(hyb.vmax, hvy[r] == 0 ? std::max(hyb.launch, hyb.gravity) : hvy[r] + hyb.gravity);
                            hvx[r] -= hvx[r] * hyb.drag / 256;
                        }
                    } else if (hybrid) {
                        // Supported Water moves through its faces; it keeps no cell velocity.
                        hvx[r] = hvy[r] = 0;
                    }
                    support = support && mass[r] >= maximum;
                }
            }
            std::int64_t carried = 0;
            std::int32_t index = 0;
            bool confined = false;
            const bool bulk_pockets = config_.bulk_pressure_pockets && pressure_ != nullptr;
            bool oil_above_group = false;
            if (above != nullptr && above->wave->included(lx, size - 1)) {
                const auto bottom = static_cast<std::size_t>(size - 1) * static_cast<std::size_t>(size) +
                                    static_cast<std::size_t>(lx);
                const auto meta = above->wave->meta[bottom];
                if ((meta & WaveChunk::kFull) != 0U) {
                    carried = above->wave->weight[bottom]; // the last row is always stored
                    index = tune.active_rows;
                } else if ((meta & WaveChunk::kSolid) != 0U) {
                    oil_above_group = meta == WaveChunk::kOilLid;
                    if (!oil_above_group) index = -1;
                }
            } else {
                index = -1; // nothing resident above: treated as a ceiling
            }
            bool ceiling = index < 0;
            if (ceiling) index = 0;
            if (trim > 0) {
                // Exactly what the heads pass leaves after an inert (Empty or Solid) row.
                weight[trim - 1] = 0;
                flags[trim - 1] = mass[trim - 1] < 0 ? WaveChunk::kSolid : std::uint8_t{0};
                ceiling = mass[trim - 1] < 0;
                carried = 0;
                index = 0;
            }
            for (std::int32_t r = trim; r < stop; ++r) {
                const auto value = mass[r];
                if (value < 0) {
                    // Propagate a rigid cap through Oil trapped immediately under
                    // it. A body mask or paused cell is always a rigid cap.
                    if (value == oil_lid && (step.final_round || tier != 0U) && r + 1 < rows && mass[r + 1] > 0 &&
                        ((r >= 2 && mass[r - 1] == oil_lid && mass[r - 2] == oil_lid) ||
                         mass[r + 1] > state.oil_lift_threshold() ||
                         (mass[r + 1] < state.oil_drop_threshold() && r + 2 < rows && mass[r + 2] >= maximum))) {
                        auto& half = entries[r / size].chunk->wave->half[task.half];
                        half.oil_first = std::min(half.oil_first, r % size);
                        half.oil_last = std::max(half.oil_last, r % size);
                    }
                    ceiling = value != oil_lid || ceiling;
                    weight[r] = 0;
                    flags[r] = ceiling ? WaveChunk::kSolid : WaveChunk::kOilLid;
                    carried = 0;
                    index = 0;
                    continue;
                }
                if (value == 0) { weight[r] = 0; flags[r] = 0; carried = 0; index = 0; ceiling = false; continue; }
                if (spill && weight[r] != 0) {
                    // Falling Water presses on nothing and starts no stack.
                    weight[r] = value;
                    flags[r] = static_cast<std::uint8_t>(WaveChunk::kWet | WaveChunk::kGainNormal |
                                                         (WaveChunk::kFalling << WaveChunk::kDepthShift));
                    carried = 0; index = 0; confined = false; ceiling = false;
                    continue;
                }
                // Bulk pressure (B1): the gauge of an air pocket directly above a
                // stack top presses on (or, as suction, lifts) the whole stack.
                std::int64_t pocket = 0;
                if (bulk_pockets && index == 0) {
                    const Chunk* holder = nullptr;
                    std::size_t cell_at = 0;
                    if (r > 0) {
                        if (mass[r - 1] == 0) {
                            holder = entries[(r - 1) / size].chunk;
                            cell_at = static_cast<std::size_t>((r - 1) % size) * static_cast<std::size_t>(size) +
                                      static_cast<std::size_t>(lx);
                        }
                    } else if (above != nullptr) {
                        holder = above;
                        cell_at = static_cast<std::size_t>(size - 1) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx);
                    }
                    if (holder != nullptr && holder->pressure != nullptr &&
                        holder->cells[cell_at].material_value() == Material::Empty)
                        pocket = pressure_->gauge_of_label(holder->pressure->cells[cell_at].gas);
                }
                if (index == 0) {
                    const bool under_oil = r == 0 ? oil_above_group : flags[r - 1] == WaveChunk::kOilLid;
                    confined = !under_oil && (value > maximum || (value == maximum && ceiling));
                    if (value > maximum && !under_oil) {
                        // Sealed overfill is stiff: scale by the rows that can respond.
                        std::int32_t responding = 1;
                        while (responding < tune.active_rows && r + responding < rows && mass[r + responding] > 0) ++responding;
                        carried = static_cast<std::int64_t>(value - maximum) *
                                  (tune.stiffness / responding - 1);
                    }
                }
                carried = std::min<std::int64_t>(P::kMaximumHead,
                    static_cast<std::int64_t>(value) + (value >= maximum ? carried : 0));
                if (pocket != 0) carried = std::clamp<std::int64_t>(carried + pocket, 0, P::kMaximumHead);
                weight[r] = static_cast<std::int32_t>(carried);
                flags[r] = static_cast<std::uint8_t>(
                    WaveChunk::kWet | (value >= maximum ? WaveChunk::kFull : 0U) |
                    (index >= tune.active_rows ? 0U : confined ? WaveChunk::kGainConfined : WaveChunk::kGainNormal));
                // A thin cell starts a new stack below it.
                if (value < maximum) { index = 0; confined = false; ceiling = false; continue; }
                index = std::min(index + 1, tune.active_rows);
                ceiling = false;
            }

            // Depth class of every stack: how many rows respond together. A shallow
            // layer may level a larger share of its head difference per round than
            // a deep one without overshooting.
            auto& under = pack[w];
            if (under.full != 0) { // A thin or dry surface starts a new stack in the first packed row.
                under.start = stop;
                under.head = (flags[stop - 1] & WaveChunk::kWet) != 0U ? weight[stop - 1] : 0;
                under.gain = WaveChunk::kGainNormal;
                under.depth = static_cast<std::uint8_t>(std::bit_width(static_cast<std::uint32_t>(std::min(under.full, tune.active_rows) - 1)));
            }
            for (std::int32_t r = trim; r < stop;) {
                if ((flags[r] & WaveChunk::kWet) == 0U || (flags[r] >> WaveChunk::kDepthShift) == WaveChunk::kFalling) { ++r; continue; }
                auto end = r;
                while (end + 1 < stop && (flags[end] & WaveChunk::kFull) != 0U && (flags[end + 1] & WaveChunk::kWet) != 0U) ++end;
                const bool joined = under.full != 0 && end == stop - 1 && (flags[end] & WaveChunk::kFull) != 0U;
                const auto length = std::min(end - r + 1 + (joined ? under.full : 0), tune.active_rows);
                std::uint8_t depth = 0;
                while ((1 << depth) < length) ++depth;
                if (joined) { under.start = r; under.depth = depth; under.gain = confined ? WaveChunk::kGainConfined : WaveChunk::kGainNormal; }
                // Overfill collects in the top cell of a sealed stack while inflow
                // arrives at any row, so a stack at the carrier ceiling is marked
                // whole and refuses further inflow.
                const bool saturated = mass[r] >= tune.maximum_mass;
                if (saturated) depth = WaveChunk::kSaturated;
                for (auto k = r; k <= end && (saturated || k < r + tune.active_rows); ++k)
                    flags[k] = static_cast<std::uint8_t>(flags[k] | (depth << WaveChunk::kDepthShift));
                r = end + 1;
            }
            }

        } else for (std::int32_t w = 0; w < spans; ++w) {
            const auto trim = span[w].from, stop = span[w].to;
            // The original settle leaves every 0/Solid mass unchanged; spill
            // finds no falling Water, heads write only 0/Solid, and depth sees
            // no Wet flags. Preserve the prefix boundary write as well. The
            // original scatter below still owns all dry/clean/flux retirement,
            // partial-selection exclusions, counters and cell publication.
            if (trim > 0) {
                weight[trim - 1] = 0;
                flags[trim - 1] = mass[trim - 1] < 0 ? WaveChunk::kSolid : std::uint8_t{0};
            }
            for (auto r = trim; r < stop; ++r) {
                weight[r] = 0;
                flags[r] = mass[r] < 0 ? WaveChunk::kSolid : std::uint8_t{0};
            }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            claim_holds = claim > 0;
#endif
        }

        if (sweepable) for (std::int32_t w = 0; w < spans; ++w)
            for (auto r = span[w].from; r < span[w].to; ++r) inside[r] |= bit;
        // Neither a body contact, an oil lift, a falling parcel nor a
        // head inherited across the top is a local fixed point. The only
        // retained input beside mass and velocity is the Full bit.
        bool stable = certify && !body_column && (above == nullptr || spans == 0 || span[0].from > 0) &&
                      falling_before == falling_cells;
        if (work) for (std::int32_t w = 0; w < spans; ++w)
            work->column_rows += static_cast<std::uint64_t>(span[w].to - span[w].from + tail[w].to - tail[w].from + pack[w].full);
        // Pools and tails leave here as runs of head = base + maximum * row.
        if (sweepable && !(spans == 1 && !windowed)) {
            auto* segment = scratch.segments.data() + static_cast<std::size_t>(k) * State::kSegments;
            const auto begin_run = [&](std::int32_t row, std::int32_t base, std::uint32_t marks) {
                *segment++ = {row, base, static_cast<std::uint8_t>(marks)};
                events[row] |= bit;
            };
            const auto cover = [&](std::int32_t from, std::int32_t to) {
                for (auto c = from / size; c <= to / size; ++c) { wet_in[c] |= bit; any_in[c] |= bit; }
                pool_first = std::min(pool_first, from);
                pool_end = std::max(pool_end, to + 1);
            };
            // Rows [from, to] of a packed run: write each, whatever it held.
            const auto put = [&](std::int32_t from, std::int32_t to, std::int32_t top, std::int32_t mark, std::int32_t rest) {
                for (auto r = from; r <= to; ++r) {
                    auto& chunk = *entries[r / size].chunk;
                    auto& wave = *chunk.wave;
                    const auto ly = r % size;
                    const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx);
                    if (hybrid && (wave.vx[at] != 0 || wave.vy[at] != 0)) {
                        wave.vx[at] = 0;
                        wave.vy[at] = 0;
                        stable = false;
                    }
                    const auto& cell = chunk.cells[at];
                    const auto before = cell.material_value() == Material::Water ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
                    const auto after = r < top ? 0 : r == mark ? rest : maximum;
                    if (before == after) continue;
                    stable = false;
                    auto& half = wave.half[task.half];
                    wave_write_mass(chunk, at, before, after, half);
                    if (after == 0 && !wave.paused_at(lx, ly, size)) wave.flux[at] = 0;
                    half.touch(lx, ly);
                    half.peak = std::max(half.peak, std::abs(after - before));
                }
            };
            std::int32_t w = 0, p = 0;
            for (std::int32_t n = 0; n < cluster_count[k]; ++n) {
                if ((pooled & (1U << n)) == 0U && pack[w].full != 0) {
                    const auto& packed = pack[w];
                    const auto first = span[w++].to;
                    // The surface may have risen into the gap. In Hybrid the run's top cell can
                    // also have arrived sideways, with a speed that resting Water loses.
                    const auto last = hybrid ? packed.run : packed.run - 1;
                    if (first <= last) put(first, last, first, first - 1, 0);
                    if ((packed.marks & State::kLoose) != 0U || (first <= packed.run && (packed.marks & State::kTopFull) == 0U)) stable = false;
                    const auto base = packed.head - maximum * (first - 1);
                    const auto band_end = packed.start + tune.active_rows;
                    if (band_end > first)
                        begin_run(first, base, WaveChunk::kWet | WaveChunk::kFull | packed.gain |
                                                   (static_cast<std::uint32_t>(packed.depth) << WaveChunk::kDepthShift));
                    if (band_end <= packed.to) begin_run(std::max(band_end, first), base, WaveChunk::kWet | WaveChunk::kFull);
                    begin_run(packed.to + 1, 0, 0U);
                    cover(first, packed.to);
                    if (work) {
                        ++work->pool_columns;
                        work->pool_rows += static_cast<std::uint64_t>(packed.full);
                    }
                    continue;
                }
                if ((pooled & (1U << n)) == 0U) {
                    const auto deep = tail[w++];
                    if (deep.to == 0) continue;
                    // The retained full rows already exhausted the gain/depth
                    // band. Continue the exact head recurrence for every lower
                    // row: a lateral release can read even the deepest head.
                    // A saturated carrier marks the entire stack. Unrepresentable
                    // overfill already fell back to the whole column above.
                    const auto saturated = (flags[deep.from - 1] >> WaveChunk::kDepthShift) == WaveChunk::kSaturated;
                    begin_run(deep.from, weight[deep.from - 1] - maximum * (deep.from - 1),
                              WaveChunk::kFull | WaveChunk::kWet | (saturated ? WaveChunk::kSaturated << WaveChunk::kDepthShift : 0U));
                    begin_run(deep.to, 0, 0U);
                    cover(deep.from, deep.to - 1);
                    if (work) {
                        ++work->deep_columns;
                        work->deep_rows += static_cast<std::uint64_t>(deep.to - deep.from);
                    }
                    continue;
                }
                const auto& packed = pool[p++];
                if (tier == 2U && packed.full == 0 && packed.rest <= tune.lod_crumb && scratch.crumbs.size() < scratch.crumbs.capacity())
                    scratch.crumbs.push_back({origin_x + lx, origin_y + packed.mark});
                const auto top = packed.rest != 0 ? packed.mark : packed.mark + 1;
                // Rows about the surface can change either way; below it only an
                // uneven cell can, and the row writer fills those.
                put(std::min(top, packed.from), std::min(std::max(top, packed.from), packed.to), top, packed.mark, packed.rest);
                if (((packed.marks & State::kTopFull) != 0U) != (packed.rest == 0) || (packed.marks & State::kLoose) != 0U) stable = false;
                const auto base = packed.rest - maximum * packed.mark;
                if (packed.rest != 0) begin_run(packed.mark, base, WaveChunk::kWet | WaveChunk::kGainNormal);
                if (packed.full != 0) {
                    const auto active = tune.active_rows;
                    const auto depth = static_cast<std::uint32_t>(std::bit_width(static_cast<std::uint32_t>(std::min(packed.full, active) - 1)));
                    begin_run(packed.mark + 1, base, WaveChunk::kWet | WaveChunk::kFull | WaveChunk::kGainNormal | (depth << WaveChunk::kDepthShift));
                    if (packed.full > active) begin_run(packed.mark + 1 + active, base, WaveChunk::kWet | WaveChunk::kFull);
                }
                begin_run(packed.to + 1, 0, 0U);
                cover(top, packed.to);
                if (work) {
                    ++work->pool_columns;
                    work->pool_rows += static_cast<std::uint64_t>(packed.to - top + 1);
                    work->column_rows += static_cast<std::uint64_t>(packed.to - top + 1);
                }
            }
        }
        // Scatter: write changed cells, derived weight and meta.
        for (std::int32_t w = 0; w < spans; ++w) for (std::uint32_t c = 0; c < task.count; ++c) {
            const auto trim = span[w].from, stop = span[w].to;
            auto& chunk = *entries[c].chunk;
            auto& wave = *chunk.wave;
            auto& half = wave.half[task.half];
            const auto base = static_cast<std::int32_t>(c) * size;
            bool any = false, wet = false, oil = false;
            const auto row_from = sweepable ? std::max(trim - base, 0) : 0;
            const auto row_to = sweepable ? std::min(stop - base, size) : size;
            if (sweepable) {
                if (row_from >= row_to) continue;
                for (auto ly = row_from; ly < row_to; ++ly) {
                    any = any || mass[base + ly] != 0;
                    wet = wet || mass[base + ly] > 0;
                    oil = oil || mass[base + ly] == oil_lid;
                }
                if (any) any_in[c] |= bit;
                if (wet) wet_in[c] |= bit;
                if (oil) oil_in[c] |= bit;
                if (oil) stable = false;
                if ((skip[c] || (WithEmptyDerived && reuse_empty[c])) && !any) continue;
            } else if (base < trim) {
                any = wave.inert_columns[static_cast<std::size_t>(lx)] == 1U;
            } else for (std::int32_t ly = 0; ly < size; ++ly) {
                any = any || mass[base + ly] != 0;
                wet = wet || mass[base + ly] > 0;
                oil = oil || mass[base + ly] == oil_lid;
            }
            if (!sweepable) { // Certificates; the sweep below settles its own.
            const bool body_chunk = body_column && body_first < base + size && body_last > base;
            const auto mark = masked_column || wet || lx < wave.min_x || lx >= wave.max_x || wave.split_rows || wave.min_y != 0 || wave.max_y != size
                ? std::uint8_t{0} : any ? std::uint8_t{1} : std::uint8_t{2};
            if (mark != 0U && wave.dry[static_cast<std::size_t>(lx)] == 0U &&
                !wave.right_face_paused(lx, size)) {
                // Faces of a newly dry column are skipped from now on, so the
                // flux a just-emptied cell still carries must not survive.
                for (std::int32_t ly = 0; ly < size; ++ly)
                    wave.flux[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx)] = 0;
            }
            wave.dry[static_cast<std::size_t>(lx)] = mark;
            wave.inert_columns[static_cast<std::size_t>(lx)] =
                !wet && !oil && !body_chunk && !wave.split_rows && wave.min_y == 0 && wave.max_y == size &&
                wave.min_x <= first_x && wave.max_x >= last_x ? (any ? std::uint8_t{1} : std::uint8_t{2}) : std::uint8_t{0};
            if (c < kMaximumGroup) {
                // A clean half stays untouched unless liquid settled into it.
                if ((skip[c] || (WithEmptyDerived && reuse_empty[c])) && !any) continue;
                if (any) {
                    empty[c] = false;
                    wave.clean[task.half] = false;
                    skip[c] = false;
                    if constexpr (WithEmptyDerived) {
                        if (wave.empty_derived[task.half]) wave.empty_derived[task.half] = false;
                        reuse_empty[c] = false;
                    }
                }
            }
            if (base < trim) continue;
            }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            const bool prefix_claim = claim_holds && base < claim;
#endif
            for (auto ly = row_from; ly < row_to; ++ly) {
                const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(lx);
                const auto r = base + ly;
                if (!wave.included(lx, ly)) continue;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if ((inert_claim || prefix_claim) && (wave.weight[at] != weight[r] || wave.meta[at] != flags[r])) std::terminate();
#endif
                // Far Water may shed what no longer belongs to anything: a falling drop, or
                // the last film on a floor. The owner decides after the passes.
                if (tier == 2U && mass[r] > 0 && mass[r] <= tune.lod_crumb && scratch.crumbs.size() < scratch.crumbs.capacity() &&
                    (flags[r] >> WaveChunk::kDepthShift == WaveChunk::kFalling ||
                     ((r == 0 || mass[r - 1] <= 0) && (r + 1 == rows || mass[r + 1] < 0))))
                    scratch.crumbs.push_back({origin_x + lx, origin_y + r});
                if (((wave.meta[at] ^ flags[r]) & WaveChunk::kFull) != 0 ||
                    (hybrid && (wave.vx[at] != 0 || wave.vy[at] != 0))) stable = false;
                wave.weight[at] = weight[r];
                wave.meta[at] = flags[r];
                if (hybrid) {
                    const bool live = mass[r] > 0;
                    wave.vx[at] = live ? static_cast<std::int16_t>(std::clamp(hvx[r], -1024, 1024)) : std::int16_t{0};
                    wave.vy[at] = live ? static_cast<std::uint8_t>(std::clamp(hvy[r], 0, 255)) : std::uint8_t{0};
                }
                if (mass[r] < 0) continue;
                auto& cell = chunk.cells[at];
                const auto before = cell.material_value() == Material::Water
                                        ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if ((inert_claim || prefix_claim) && before != mass[r]) std::terminate();
#endif
                if (before == mass[r]) continue;
                stable = false;
                wave_write_mass(chunk, at, before, mass[r], half);
                // The other side of a paused face retains this exact flux
                // even when the selected source column drains vertically.
                if (mass[r] == 0 && !wave.paused_at(lx, ly, size)) wave.flux[at] = 0;
                half.touch(lx, ly);
                half.peak = std::max(half.peak, std::abs(mass[r] - before));
            }
        }
        if (stable) fixed |= bit;
    }
    if (pool_first < pool_end) {
        std::int32_t base[kSweep] = {};
        std::uint8_t marks[kSweep] = {}, next[kSweep] = {};
        std::uint64_t live = 0, whole = 0, deep = 0;
        // Of the chunk at hand: columns whose base is in deep_base, and those it no longer fits.
        std::uint64_t claimed = 0, moved = 0;
        std::int32_t chunk_row = -1;
        const auto body_first = occupied_first_x < last_x && occupied_last_x > first_x ? occupied_first : rows;
        const auto body_last = occupied_first_x < last_x && occupied_last_x > first_x ? occupied_last : rows;
        for (auto r = pool_first; r < pool_end; ++r) {
            if (events[r] != 0U) each(events[r], [&](std::int32_t k) {
                const auto& segment = scratch.segments[static_cast<std::size_t>(k) * State::kSegments + next[k]++];
                const auto own = std::uint64_t{1} << k;
                if (segment.marks == 0U || segment.base != base[k]) moved |= own;
                base[k] = segment.base;
                marks[k] = segment.marks;
                live = segment.marks != 0U ? live | own : live & ~own;
                whole = (segment.marks & WaveChunk::kFull) != 0U ? whole | own : whole & ~own;
                deep = segment.marks == (WaveChunk::kFull | WaveChunk::kWet) &&
                       segment.base <= P::kMaximumHead - maximum * rows ? deep | own : deep & ~own;
            });
            if (live == 0U) continue;
            auto& chunk = *entries[r / size].chunk;
            auto& wave = *chunk.wave;
            const auto ly = r % size;
            if (r / size != chunk_row) { chunk_row = r / size; claimed = moved = 0; }
            const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(first_x);
            if (const auto fill = uneven[r] & whole; fill != 0U) {
                auto& half = wave.half[task.half];
                each(fill, [&](std::int32_t k) {
                    const auto cell = at + static_cast<std::size_t>(k);
                    const auto before = chunk.cells[cell].material_value() == Material::Water
                                            ? static_cast<std::int32_t>(chunk.cells[cell].state_a_value()) : 0;
                    if (before == maximum) return; // a surface row, already packed
                    altered |= std::uint64_t{1} << k;
                    wave_write_mass(chunk, cell, before, maximum, half);
                    half.touch(first_x + k, ly);
                    half.peak = std::max(half.peak, std::abs(maximum - before));
                });
            }
            inside[r] |= live;
            // Leave the row to deep_base when it is pool from edge to edge. The last row
            // of a chunk stays stored: a group below may start from it.
            const bool was = WaveChunk::has(wave.lazy_rows, task.half, ly);
            const auto others = every & ~(live | solids[r]);
            bool now = lazy_law && ly != size - 1 && (live & ~deep) == 0U && (others == 0U || (was && (others & ~skipped) == 0U)) &&
                       (r < body_first || r >= body_last);
            if (now) {
                if (const auto fresh = live & ~claimed; fresh != 0U) {
                    each(fresh, [&](std::int32_t k) { wave.deep_base[static_cast<std::size_t>(first_x + k)] = base[k] + maximum * (r - ly); });
                    claimed |= fresh;
                    moved &= ~fresh;
                }
                now = (live & moved) == 0U;
            }
            if (now) {
                // The marks are there already if the row was like this with the same solids.
                auto& solid = wave.rest_solid[static_cast<std::size_t>((task.half == 0U ? 0 : size) + ly)];
                if (!was || solid != solids[r]) state.kernels.pool_heads(wave.weight.data() + at, wave.meta.data() + at, base, maximum * r, P::kMaximumHead, marks, live, columns);
                else for (const auto k : {0, columns - 1})
                    if (((live >> k) & 1U) != 0U) wave.weight[at + static_cast<std::size_t>(k)] = base[k] + maximum * r;
                lazy[r] = 1;
                WaveChunk::put(wave.lazy_rows, task.half, ly, true);
                WaveChunk::put(wave.calm_rows, task.half, ly, true);
                solid = solids[r];
                continue;
            }
            state.kernels.pool_heads(wave.weight.data() + at, wave.meta.data() + at, base, maximum * r, P::kMaximumHead, marks, live, columns);
        }
        fixed &= ~altered;
    }
    if (visited != 0U) {
        std::int32_t rows_from = rows, rows_to = 0;
        each(visited, [&](std::int32_t k) {
            if (body_to[k] <= body_from[k]) return;
            rows_from = std::min(rows_from, body_from[k]);
            rows_to = std::max(rows_to, body_to[k]);
        });
        const auto& bodies = *transient_obstacles_;
        // Distances, not end coordinates: a mask may reach the last cell there is.
        const auto beyond = [](std::int64_t at, std::int64_t from) { return static_cast<std::uint64_t>(at) - static_cast<std::uint64_t>(from); };
        const bool direct = mask.width >= columns && mask.height > 0 && origin_x + first_x >= mask.x &&
            beyond(origin_x + first_x, mask.x) <= static_cast<std::uint64_t>(mask.width - columns) &&
            bodies.body_ids.size() == static_cast<std::size_t>(mask.width) * static_cast<std::size_t>(mask.height);
        for (std::uint32_t c = 0; c < task.count; ++c) {
            auto& chunk = *entries[c].chunk;
            auto& wave = *chunk.wave;
            const auto base = static_cast<std::int32_t>(c) * size;
            const bool whole = wave.min_y == 0 && wave.max_y == size;
            // Both certificates exclude a body cell anywhere in this half, and leave
            // Empty cells with zero derived state outside the windows.
            const bool proven = skip[c] || (WithEmptyDerived && reuse_empty[c]);
            auto any = whole ? any_in[c] : every;
            const bool certifies = whole && size <= 128;
            auto* const rests = wave.rest_rows[task.half].data();
            auto* const marks = wave.rest_solid.data() + (task.half == 0U ? 0 : size);
            auto* const known = wave.dry_known.data() + (task.half == 0U ? 0 : size);
            for (std::int32_t ly = wave.min_y; ly < wave.max_y && !proven; ++ly) {
                const auto r = base + ly;
                const auto row_bit = std::uint64_t{1} << (ly & 63);
                if (size <= 128 && lazy[r] == 0U) {
                    // No longer one deep row: this pass stored the heads of the columns it
                    // visited, and the others still have theirs in deep_base.
                    if (WaveChunk::has(wave.lazy_rows, task.half, ly)) {
                        wave.store_heads(task.half, ly, ~visited);
                        WaveChunk::put(wave.lazy_rows, task.half, ly, false);
                    }
                    WaveChunk::put(wave.calm_rows, task.half, ly, false);
                }
                const auto held = known[ly] & ~inside[r];
                const auto outside = visited & ~inside[r];
                // Every visited column scattered this row. Nothing outside
                // its liquid windows remains to refresh or classify.
                if (outside == 0U) {
                    known[ly] = held;
                    if (size <= 128) rests[ly >> 6] &= ~row_bit;
                    continue;
                }
                auto solid = solids[r];
                const bool body_row = r >= rows_from && r < rows_to;
                if (body_row) {
                    const auto y = origin_y + r;
                    if (direct && y >= mask.y && beyond(y, mask.y) < static_cast<std::uint64_t>(mask.height)) {
                        const auto* ids = bodies.body_ids.data() + static_cast<std::size_t>(y - mask.y) * static_cast<std::size_t>(mask.width) +
                                          static_cast<std::size_t>(origin_x + first_x - mask.x);
                        for (std::int32_t k = 0; k < columns; ++k) solid |= static_cast<std::uint64_t>(ids[k] != 0U) << k;
                    } else {
                        for (std::int32_t k = 0; k < columns; ++k)
                            if (obstacle_at(origin_x + first_x + k, y) != 0U) solid |= std::uint64_t{1} << k;
                    }
                }
                any |= solid & outside;
                const auto stale = certifies && !body_row ? outside & ~held : outside;
                if (stale != 0U) {
                    const auto at = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(first_x);
                    state.kernels.dry_cells(wave.weight.data() + at, wave.meta.data() + at, stale, solid, WaveChunk::kSolid, columns);
                    if (hybrid) each(stale, [&](std::int32_t k) {
                        wave.vx[at + static_cast<std::size_t>(k)] = 0;
                        wave.vy[at + static_cast<std::size_t>(k)] = 0;
                    });
                }
                known[ly] = certifies && !body_row ? held | outside : held & ~outside;
                if (!certifies) { if (size <= 128) rests[ly >> 6] &= ~row_bit; continue; }
                if (inside[r] != 0U || body_row) { rests[ly >> 6] &= ~row_bit; continue; }
                if ((rests[ly >> 6] & row_bit) != 0U) continue;
                if (skipped == 0U) { // Skipped wet cells cannot certify a dry row.
                    marks[ly] = solid;
                    rests[ly >> 6] |= row_bit;
                }
            }
            each(visited, [&](std::int32_t k) {
                const auto lx = static_cast<std::size_t>(first_x + k);
                const auto own = std::uint64_t{1} << k;
                const bool wet = (wet_in[c] & own) != 0U, oil = (oil_in[c] & own) != 0U;
                const bool body_chunk = body_to[k] > body_from[k] && body_from[k] < base + size && body_to[k] > base;
                const auto kind = (any & own) != 0U ? std::uint8_t{1} : std::uint8_t{2};
                const auto mark = (under_mask & own) != 0U || wet || !whole ? std::uint8_t{0} : kind;
                if (mark != 0U && wave.dry[lx] == 0U && !wave.right_face_paused(first_x + k, size)) {
                    // Faces of a newly dry column are skipped from now on, so the
                    // flux a just-emptied cell still carries must not survive.
                    for (std::int32_t ly = 0; ly < size; ++ly)
                        wave.flux[static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + lx] = 0;
                }
                wave.dry[lx] = mark;
                wave.inert_columns[lx] = wet || oil || body_chunk || !whole ? std::uint8_t{0} : kind;
            });
            auto& occupied = wave.settled[task.half].occupied;
            occupied = (occupied & ~visited) | (any & visited);
            if ((any & visited) != 0U) {
                empty[c] = false;
                wave.clean[task.half] = false;
                skip[c] = false;
                if constexpr (WithEmptyDerived) {
                    if (wave.empty_derived[task.half]) wave.empty_derived[task.half] = false;
                    reuse_empty[c] = false;
                }
            }
        }
    }
    if (certify) {
        for (std::uint32_t c = 0; c < task.count; ++c) {
            auto& cache = entries[c].chunk->wave->settled[task.half];
            if (cache.occupied & skipped) empty[c] = false;
            cache = {step.column_pass[tier], fixed, masked, cache.occupied, c, task.count};
        }
    }
    if (spill) {
        auto& half = entries[0].chunk->wave->half[task.half];
        half.falling_units = falling_units;
        half.falling_cells = falling_cells;
    }
    // A half found entirely Empty becomes clean: zero its retained flux once.
    for (std::uint32_t c = 0; c < task.count && c < kMaximumGroup; ++c) {
        auto& wave = *entries[c].chunk->wave;
        if (wave.split_rows || wave.min_y != 0 || wave.max_y != size || wave.min_x > first_x || wave.max_x < last_x) continue;
        if constexpr (WithEmptyDerived) {
            // Zero post-column mass unconditionally clears scratch weight/meta
            // in the head pass. Every visited column scattered those zeros or
            // already had a valid certificate; old dry==2 retains its zeros.
            wave.empty_derived[task.half] = empty[c];
#if defined(CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED)
            if (wave.empty_derived[task.half]) verify_empty_derived(*entries[c].chunk);
#endif
        }
        if (!empty[c] || wave.clean[task.half]) continue;
        const auto base = static_cast<std::int32_t>(c) * size;
        if (base < mask_last && base + size > mask_first) continue;
        const auto clear_end = wave.right_face_paused(last_x - 1, size) ? last_x - 1 : last_x;
        for (std::int32_t ly = 0; ly < size; ++ly)
            std::fill_n(wave.flux.data() + static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) +
                            static_cast<std::size_t>(first_x), clear_end - first_x, 0);
        wave.clean[task.half] = true;
    }
    // Flux workers overwrite their own faces in parallel. Leave this strip's outer
    // faces for its neighbours, after the local dry/empty resets above.
    if (tune.flux_smoothing != 0) {
        for (std::uint32_t c = 0; c < task.count; ++c) {
            auto& wave = *entries[c].chunk->wave;
            for (auto ly = wave.min_y; ly < wave.max_y; ++ly) {
                const auto i = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size) + static_cast<std::size_t>(first_x);
                if (size <= 128) {
                    const bool zero = WaveChunk::has(wave.still_rows, task.half, ly) && WaveChunk::has(wave.edge_rows, task.half, ly);
                    if (zero && WaveChunk::has(wave.rim_zero, task.half, ly)) continue;
                    WaveChunk::put(wave.rim_zero, task.half, ly, zero);
                }
                auto* const rim = wave.rim.data() + static_cast<std::size_t>(task.half) * 2U * static_cast<std::size_t>(size) + static_cast<std::size_t>(ly);
                rim[0] = wave.flux[i];
                rim[size] = wave.flux[i + static_cast<std::size_t>(columns - 1)];
            }
        }
    }
}

// Offer Wave Water's push on a transient body. With the defaults this is
// exactly record_transient_contact. Otherwise the same accumulators receive a
// scaled impulse; the contact count is unchanged. Pool workers call this; the
// accumulators are relaxed atomics, so the order of additions does not matter.
void World::wave_press_body(std::uint16_t body, int dx, int dy, std::int64_t x, std::int64_t y,
                            std::int32_t cell_mass) noexcept {
    const auto& tune = config_.wave_flow;
    if ((tune.body_push == 256 && tune.body_push_by_mass == 0) || MaterialRules::supports_granular_load(Material::Water)) {
        record_transient_contact(body, Material::Water, dx, dy, x, y);
        return;
    }
    if (body == 0U || body > kMaximumTransientBodies) return;
    const auto density = std::clamp<std::int64_t>(
        static_cast<std::int64_t>(MaterialRules::descriptor(Material::Water).density), 50, 1'600);
    const auto maximum = static_cast<std::int64_t>(config_.water_experiment_policy.maximum());
    const auto share = tune.body_push_by_mass != 0 ? std::clamp<std::int64_t>(cell_mass, 0, maximum) : maximum;
    const auto push = density * tune.body_push * share / (256 * maximum);
    transient_obstacles_->contacts[body].fetch_add(1U, std::memory_order_relaxed);
    transient_obstacles_->impulse_x[body].fetch_add(dx * push, std::memory_order_relaxed);
    transient_obstacles_->impulse_y[body].fetch_add(dy * push, std::memory_order_relaxed);
    transient_obstacles_->water_impulse_x[body].fetch_add(dx * push, std::memory_order_relaxed);
    transient_obstacles_->water_impulse_y[body].fetch_add(dy * push, std::memory_order_relaxed);
}

void World::wave_write_mass(Chunk& chunk, std::size_t at, std::int32_t before, std::int32_t after,
                            WaveHalf& half) noexcept {
    auto& cell = chunk.cells[at];
    ++half.changed;
    // The limiters make this unreachable. If a defect ever produces a mass the
    // carrier cannot hold, the tick fails the World instead of wrapping it.
    if (after < 0 || after > 65535) {
        ++half.invalid;
        after = std::clamp(after, 0, 65535);
    }
    if (after == 0) {
        cell = Chunk::Cell::for_material(Material::Empty);
        cell.set_epoch(update_epoch_);
        if (config_.chunk_size <= 128) {
            const auto size = static_cast<std::size_t>(config_.chunk_size);
            WaveChunk::put(chunk.wave->calm_rows, at % size < size / 2U ? 0U : 1U, static_cast<std::int32_t>(at / size), false);
        }
        // Bulk pressure (B1): a cell Water left is vacuum, as in PressureFlow.
        if (config_.bulk_pressure_pockets && chunk.pressure != nullptr) {
            chunk.pressure->cells[at] = {};
            chunk.pressure->cells[at].gas = kVacuumLabel;
        }
        // The retained flux of this face is left alone here: the apply pass of
        // the neighbouring strip may still be reading it.
        --half.non_empty_delta;
        ++half.transitions;
        return;
    }
    const auto column = at % static_cast<std::size_t>(config_.chunk_size);
    const auto half_index = column < static_cast<std::size_t>(config_.chunk_size / 2) ? 0U : 1U;
    if (config_.chunk_size <= 128)
        WaveChunk::put(chunk.wave->calm_rows, half_index, static_cast<std::int32_t>(at / static_cast<std::size_t>(config_.chunk_size)), false);
    chunk.wave->clean[half_index] = false;
    // Wet halves normally already have no certificate. Avoid another shared
    // header store for every positive cell update, but invalidate a retained
    // certificate even while this tick is using the no-mask specialization.
    if (chunk.wave->empty_derived[half_index]) chunk.wave->empty_derived[half_index] = false;
    chunk.wave->dry[column] = 0;
    chunk.wave->inert_columns[column] = 0;
    if (before == 0) {
        if (config_.chunk_size <= 128) {
            const auto row = at / static_cast<std::size_t>(config_.chunk_size);
            chunk.wave->rest_rows[half_index][row >> 6U] &= ~(std::uint64_t{1} << (row & 63U));
            const auto size = static_cast<std::size_t>(config_.chunk_size);
            chunk.wave->dry_known[half_index * size + row] &= ~(std::uint64_t{1} << ((column - half_index * (size / 2U)) & 63U));
        }
        cell = Chunk::Cell::for_material(Material::Water);
        cell.set_state_b(0);
        cell.set_epoch(update_epoch_);
        if (config_.bulk_pressure_pockets && chunk.pressure != nullptr) chunk.pressure->cells[at] = {};
        ++half.non_empty_delta;
        ++half.transitions;
    }
    cell.set_state_a(static_cast<std::uint16_t>(after));
}

void World::wave_flux_task(std::size_t task_index, const WaveStep& step) noexcept {
    using P = WaveFlowParameters;
    auto& state = *wave_;
    const auto& task = state.tasks[task_index];
    const auto tier = state.sorted[task.first].chunk->wave->tier;
    if (!step.runs[tier]) return;
    const auto& own = config_.wave_flow;
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto first_x = task.half == 0U ? 0 : size / 2;
    const auto last_x = task.half == 0U ? size / 2 : size;
    const auto film = state.film;
    const auto& spill = own.spill;
    const bool full_face_hybrid = spill.enabled && spill.full_face != 0 &&
        config_.ballistic_water.enabled && config_.wave_flow.spill.launch_budget > 0;
    const auto maximum = state.maximum;
    const auto& hyb = own.hybrid;
    const bool hybrid = hyb.enabled != 0;
    detail::wave_rows::FaceRow line{};
    // Strips of chunks over 128 cells are too wide for one; the owner sized them a row.
    auto* const prior = last_x - first_x > 64 ? state.scratch[task_index].prior.data() : line.prior;
    for (std::uint32_t c = 0; c < task.count; ++c) {
        auto& chunk = *state.sorted[task.first + c].chunk;
        auto& wave = *chunk.wave;
        // A stretch under a cheaper law stands still in the rounds it does not take. The
        // faces to it keep their motion and carry nothing, as at the edge of a pause.
        const bool east_waits = wave.right != nullptr && !step.runs[wave.right->wave->tier];
        const Chunk* const left = wave.left != nullptr && step.runs[wave.left->wave->tier] ? wave.left : nullptr;
        const Chunk* const right = east_waits ? nullptr : wave.right;
        const bool right_paused = wave.right_paused || east_waits;
        // The last face of near Water beside distant Water throws nothing, as on the other side.
        const bool seam = last_x == size && tier == 0U && right != nullptr && right->wave->tier != 0U;
        // Lively Water loses next to nothing and would slosh for ever. Where nothing has
        // moved through it for a while, waves lose a little more, and so end.
        const bool rested = (wave_settle_after_ != 0U && tick_index_ > wave.stirred + wave_settle_after_) || wave.hushed;
        struct FaceRule {
            const WaveFlowConfig& tune;
            std::int32_t damp_shift, calm_damp_shift, calm, stick;
            // Heads this close count as level: a thirtieth of a cell, which nobody can see.
            std::int32_t rest_head;
            bool launch;
        };
        const auto resolve = [&](const WaveFlowConfig& law, bool launch) -> FaceRule {
            if (!rested) return {law, law.damp_shift, law.calm_damp_shift, law.calm, law.stick, law.rest_head, launch};
            return {law, std::min(law.damp_shift, kSettleDampShift), std::min(law.calm_damp_shift, P::kCalmDampShift),
                    std::max(law.calm, P::kCalm), std::max(law.stick, kSettleStick), std::max(law.rest_head, kSettleHead), launch};
        };
        const auto own_rule = resolve(own, state.launch && tier == 0U), seam_rule = resolve(own, false);
        const bool tuning_smooths = own.flux_smoothing != 0;
        // Interior faces of a clean half are Empty|Empty with zero flux.
        const auto start_x = wave.clean[task.half] ? last_x - 1 : first_x;
        // Faces whose two columns are both dry (and not reset since) are skipped.
        bool dry_face[1024] = {};
        if (!state.mask_present && size <= 1024 && !wave.dry_reset[0] && !wave.dry_reset[1]) {
            for (auto lx = start_x; lx < last_x; ++lx) {
                const auto mine = wave.dry[static_cast<std::size_t>(lx)] != 0U;
                const auto theirs = lx + 1 < size ? wave.dry[static_cast<std::size_t>(lx) + 1U] != 0U
                    : right != nullptr && !right->wave->dry_reset[0] && right->wave->dry[0] != 0U;
                dry_face[lx] = mine && theirs;
            }
        }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
        // Separate claims let verification execute the original face law.
        bool inert_face[1024] = {};
#endif
        if (state.mask_present && size <= 1024 && !wave.dry_reset[0] && !wave.dry_reset[1]) {
            for (auto lx = start_x; lx < last_x; ++lx) {
                const auto mine = wave.inert_columns[static_cast<std::size_t>(lx)] != 0U;
                const auto theirs = lx + 1 < size ? wave.inert_columns[static_cast<std::size_t>(lx) + 1U] != 0U
                    : right != nullptr && !right->wave->dry_reset[0] && right->wave->inert_columns[0] != 0U;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                inert_face[lx] = mine && theirs;
#else
                dry_face[lx] = mine && theirs;
#endif
            }
        }
        bool all_dry = size <= 1024 && !wave.split_rows && wave.min_x == 0 && wave.min_y == 0 && wave.max_x == size && wave.max_y == size;
        if (all_dry && last_x == size)
            all_dry = !right_paused && right != nullptr && !right->wave->split_rows && right->wave->min_x == 0 && right->wave->max_x > 0 &&
                      right->wave->min_y == 0 && right->wave->max_y == size;
        for (auto lx = start_x; lx < last_x && all_dry; ++lx) {
            all_dry = dry_face[lx];
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
            all_dry = all_dry || inert_face[lx];
#endif
        }
        wave.zero_flux[task.half] = all_dry;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
        if (all_dry) {
            for (std::int32_t ly = 0; ly < size; ++ly)
                std::fill_n(wave.flux.data() + static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(start_x),
                            last_x - start_x, 0);
            continue;
        }
#endif
        const auto origin_x = state.sorted[task.first + c].coord.x * size;
        const auto origin_y = state.sorted[task.first + c].coord.y * size;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
        // Whole rows of faces go through the row kernels first: those that carry nothing,
        // then the common kinds of live face, eight at once under the same integer law.
        // Whatever they leave is solved literally below.
        const auto& tune = own;
        const bool whole = !wave.split_rows && wave.min_x == 0 && wave.max_x == size;
        const auto columns = last_x - first_x;
        const bool by_row = state.kernels.vector && !state.full_solve && whole && !hybrid && columns <= 64 && columns % 16 == 0 &&
            tune.gain <= 128 && tune.deep_gain <= 128;
        // Clip once per row-kernel chunk. The mask and this chunk may be
        // farther apart than INT64_MAX, even though both origins are legal.
        const auto pressed_rows = state.mask_present && by_row
            ? wave_clip_mask_axis(origin_y, size, state.occupied_mask_bounds.y, state.occupied_mask_bounds.height)
            : std::array<std::int32_t, 2>{};
        detail::wave_rows::FaceLaw law;
        if (by_row) {
            law.smoothing = tune.flux_smoothing; law.calm = own_rule.calm; law.calm_shift = own_rule.calm_damp_shift; law.damp_shift = own_rule.damp_shift;
            law.gain = tune.deep_gain != 0 ? tune.deep_gain : tune.gain;
            law.deep_stacks = law.gain != tune.gain;
            law.rest_head = own_rule.rest_head; law.stick = own_rule.stick; law.level_shift = tune.level_shift; law.share_shift = tune.flow_share_shift;
            law.coast = tune.coast; law.draw = spill.draw; law.deep_draw = spill.deep_draw; law.draw_head = spill.draw_head;
            law.drawing = spill.enabled;
            law.lid_gain = tune.gain_confined; law.lid_damp_shift = rested ? std::min(own_rule.damp_shift, kSettleLidShift) : own_rule.damp_shift;
            law.lid_rest_head = rested ? std::max(own_rule.rest_head, 2 * tune.stiffness) : own_rule.rest_head;
            law.loose_gain = tune.gain; law.stream = spill.stream; law.pour_shift = tune.empty_pour_shift; law.maximum = maximum;
        }
        std::uint32_t key[64];
        if (by_row) for (std::int32_t k = 0; k < columns; ++k) key[k] = wave_transfer_key(state.sorted[task.first + c].coord.x * size + first_x + k);
        // Rows the column pass proved quiet, without liquid or inside a pool, carry no
        // flux between their own cells. Only the face to the next half is live.
        const bool rowwise = whole && size <= 128 && wave.min_y == 0 && wave.max_y == size && !state.full_solve;
        if (!rowwise) wave.still_rows[task.half] = wave.edge_rows[task.half] = {};
        // The half east of the last face, if it answered for the same rows in this round.
        const auto* const east = last_x < size ? &wave : right == nullptr ? nullptr : right->wave.get();
        const bool east_absent = last_x == size && right == nullptr && !right_paused;
        const bool east_rowwise = east != nullptr && !right_paused && !east->split_rows && east->min_x == 0 && east->max_x == size &&
            east->min_y == 0 && east->max_y == size;
        const auto east_half = last_x < size ? 1U : 0U;
#endif
        for (std::int32_t ly = 0; ly < size; ++ly) {
            if (ly < wave.min_y || ly >= wave.max_y) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            std::uint64_t solved = 0;
            bool quiet = false;
            if (rowwise) {
                quiet = WaveChunk::has(wave.rest_rows, task.half, ly) || WaveChunk::has(wave.lazy_rows, task.half, ly);
                if (quiet && !WaveChunk::has(wave.still_rows, task.half, ly))
                    std::fill_n(wave.flux.data() + row + static_cast<std::size_t>(first_x), last_x - first_x - 1, 0);
                WaveChunk::put(wave.still_rows, task.half, ly, quiet);
                // Two rows of the same kind of quiet have nothing to exchange either.
                const bool closed = quiet && (east_absent || (east_rowwise &&
                    (WaveChunk::has(wave.lazy_rows, task.half, ly) ? WaveChunk::has(east->lazy_rows, east_half, ly)
                                                                  : WaveChunk::has(east->rest_rows, east_half, ly))));
                if (closed) {
                    if (!WaveChunk::has(wave.edge_rows, task.half, ly)) wave.flux[row + static_cast<std::size_t>(last_x) - 1U] = 0;
                    WaveChunk::put(wave.edge_rows, task.half, ly, true);
                    if (state.time_tasks) {
                        auto& work = wave.half[task.half].work;
                        work.internal_faces += static_cast<std::uint64_t>(last_x < size ? last_x - first_x : last_x - first_x - 1);
                        if (right != nullptr && last_x == size) ++work.boundary_faces;
                    }
                    continue;
                }
                WaveChunk::put(wave.edge_rows, task.half, ly, false);
            }
#endif
            // Faces as they were before this pass overwrites them, for smoothing.
            const auto rim_of = [&](const WaveChunk& owner, std::size_t half, bool last) noexcept {
                return owner.rim[(half * 2U + (last ? 1U : 0U)) * stride + static_cast<std::size_t>(ly)];
            };
            if (tuning_smooths) {
                const auto n = static_cast<std::size_t>(last_x - first_x);
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
                // The one live face of a quiet row has nothing to smooth with on its own side.
                if (!quiet)
#endif
                std::copy_n(wave.flux.data() + row + static_cast<std::size_t>(first_x), n, prior + 1);
                prior[0] = first_x != 0 ? rim_of(wave, 0U, true) : left != nullptr ? rim_of(*left->wave, 1U, true) : 0;
                prior[n + 1U] = last_x < size ? rim_of(wave, 1U, false) : right != nullptr ? rim_of(*right->wave, 0U, false) : 0;
            }
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            if (!quiet && by_row && start_x == first_x) {
                const auto n = static_cast<std::size_t>(columns);
                const auto at = row + static_cast<std::size_t>(first_x);
                // The strip's own cells, one cell west and two east. What is missing or
                // paused reads as nothing, which is how smoothing treats it; the last
                // face itself is only taken when the cell beyond it is solved.
                std::memcpy(line.meta + 1, wave.meta.data() + at, n);
                const Chunk* const west_chunk = first_x != 0 ? &chunk : left;
                const auto west_x = first_x != 0 ? first_x - 1 : size - 1;
                const bool has_west = west_chunk != nullptr && west_chunk->wave->included(west_x, ly);
                line.meta[0] = has_west ? west_chunk->wave->meta[row + static_cast<std::size_t>(west_x)] : std::uint8_t{0};
                const Chunk* const east_chunk = last_x < size ? &chunk : right;
                const auto east_x = last_x < size ? last_x : 0;
                const bool has_east = east_chunk != nullptr && !(last_x == size && right_paused) && east_chunk->wave->included(east_x, ly);
                const auto beyond = row + static_cast<std::size_t>(east_x);
                line.meta[n + 1U] = has_east ? east_chunk->wave->meta[beyond] : std::uint8_t{0};
                line.meta[n + 2U] = has_east && east_chunk->wave->included(east_x + 1, ly) ? east_chunk->wave->meta[beyond + 1U] : std::uint8_t{0};
                const auto every = columns == 64 ? ~std::uint64_t{0} : (std::uint64_t{1} << columns) - 1U;
                const auto todo = has_east && !seam ? every : every >> 1U;
                const bool pressed = ly >= pressed_rows[0] && ly < pressed_rows[1];
                solved = state.kernels.zero_faces(wave.flux.data() + at, line.meta, todo, pressed, columns);
                if (solved != todo) {
                    // Only the groups of eight that hold a live face, and what they touch.
                    const auto live = todo & ~solved;
                    for (std::int32_t k = 0; k < columns; k += 8) {
                        if (((live >> k) & 255U) == 0U) continue;
                        const auto* cells = chunk.cells.data() + at + static_cast<std::size_t>(k);
                        std::copy_n(wave.weight.data() + at + static_cast<std::size_t>(k), 8, line.heads + 1 + k);
                        for (std::int32_t n8 = 0; n8 < 8; ++n8) line.mass[1 + k + n8] = static_cast<std::int32_t>(cells[n8].state_a_value());
                        if (k + 8 < columns) {
                            line.heads[k + 9] = wave.weight[at + static_cast<std::size_t>(k) + 8U];
                            line.mass[k + 9] = static_cast<std::int32_t>(cells[8].state_a_value());
                        } else if (has_east) {
                            line.heads[n + 1U] = east_chunk->wave->weight[beyond];
                            line.mass[n + 1U] = static_cast<std::int32_t>(east_chunk->cells[beyond].state_a_value());
                        }
                    }
                    const bool has_below = ly + 1 < wave.max_y && (east_chunk == nullptr || east_chunk->wave->included(east_x, ly + 1));
                    if (has_below) {
                        std::memcpy(line.below + 1, wave.meta.data() + at + stride, n);
                        line.below[n + 1U] = has_east ? east_chunk->wave->meta[beyond + stride] : std::uint8_t{0};
                    }
                    const auto taken = state.kernels.faces(wave.flux.data() + at, line, todo & ~solved, key,
                        static_cast<std::uint32_t>(origin_y + ly) * 3093U + step.round * 2333U, has_below, law, columns);
                    solved |= taken.done;
                    auto& half = wave.half[task.half];
                    half.pending_flux = half.pending_flux || taken.moving;
                    half.relief_units += taken.relief;
                }
            }
#endif
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            const auto row_begin = quiet ? last_x - 1 : std::max(start_x, wave.left_x(ly));
#else
            const auto row_begin = std::max(start_x, wave.left_x(ly));
#endif
            const auto row_end = std::min(last_x, wave.right_x(ly));
            if (state.time_tasks && row_begin < row_end) {
                auto& work = wave.half[task.half].work;
                work.internal_faces += static_cast<std::uint64_t>(std::min(row_end, wave.right_x(ly) - 1) - row_begin);
                if (row_end == size && right != nullptr && right->wave->included(0, ly)) ++work.boundary_faces;
            }
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            // Eight internal faces can retire together when all nine cells
            // are dry, or all are wet below the responding band. Include the
            // ninth cell in the proof. Paused and cross-chunk edges stay scalar.
            const auto limit = std::min(row_end, wave.right_x(ly) - 1);
#endif
            for (auto lx = row_begin; lx < row_end; ++lx) {
                const auto i = row + static_cast<std::size_t>(lx);
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
                // A 256-wide chunk has 128 faces per half and bypasses the
                // row kernels. Never shift a row mask for its scalar tail.
                if (columns <= 64 && ((solved >> (lx - first_x)) & 1U) != 0U) {
                    const auto left = ~(solved >> (lx - first_x));
                    lx += (left != 0U ? std::countr_zero(left) : last_x - lx) - 1; // the loop steps past the last one
                    continue;
                }
                if ((lx & 7) == 0 && lx + 8 <= limit) {
                    std::uint64_t a, b;
                    std::memcpy(&a, wave.meta.data() + i, sizeof(a));
                    std::memcpy(&b, wave.meta.data() + i + 1, sizeof(b));
                    constexpr auto wet = std::uint64_t{0x0101010101010101} * WaveChunk::kWet;
                    constexpr auto gain = std::uint64_t{0x0101010101010101} * WaveChunk::kGainMask;
                    if (((a | b) & wet) == 0 || (!hybrid && (a & b & wet) == wet && ((a | b) & gain) == 0)) {
                        std::fill_n(wave.flux.data() + i, 8, 0);
                        lx += 7;
                        continue;
                    }
                }
#endif
                // Exclusion freezes the face too. Its retained flux must not
                // leak mass across the boundary or vanish while paused.
                if (lx + 1 < size) {
                    if (!wave.included(lx + 1, ly)) continue;
                } else if ((wave.split_rows ? wave.paused_east[ly / 64] || east_waits : right_paused) || (right != nullptr && !right->wave->included(0, ly))) continue;
                // No Water on either side. The face may still hold flux written
                // while one side was wet, so it is cleared rather than assumed zero.
                if (dry_face[lx]) { wave.flux[i] = 0; continue; }
                const auto& rule = seam && lx + 1 == size ? seam_rule : own_rule;
                const Chunk* other = &chunk;
                auto j = i + 1U;
                if (lx + 1 == size) {
                    // A face is solved only when both of its chunks are.
                    if (right == nullptr) { wave.flux[i] = 0; continue; }
                    other = right;
                    j = row;
                }
                const auto meta_a = wave.meta[i], meta_b = other->wave->meta[j];
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (inert_face[lx] && ((meta_a | meta_b) & WaveChunk::kWet) != 0U) std::terminate();
#endif
                if (((meta_a | meta_b) & WaveChunk::kSolid) != 0U || ((meta_a | meta_b) & WaveChunk::kWet) == 0U) {
                    wave.flux[i] = 0;
                    // Water leaning on a body pushes it sideways (the existing contract).
                    if (state.mask_present && ((meta_a | meta_b) & WaveChunk::kWet) != 0U) {
                        const bool wet_left = (meta_a & WaveChunk::kWet) != 0U;
                        const auto body = obstacle_at(origin_x + lx + (wet_left ? 1 : 0), origin_y + ly);
                        if (body != 0U && state.time_tasks) ++wave.half[task.half].work.body_presses;
                        if (body != 0U)
                            wave_press_body(body, wet_left ? 1 : -1, 0, origin_x + lx + (wet_left ? 0 : 1), origin_y + ly,
                                wet_left ? static_cast<std::int32_t>(chunk.cells[i].state_a_value())
                                         : static_cast<std::int32_t>(other->cells[j].state_a_value()));
                    }
                    continue;
                }
                const auto a = (meta_a & WaveChunk::kWet) != 0U ? static_cast<std::int32_t>(chunk.cells[i].state_a_value()) : 0;
                const auto b = (meta_b & WaveChunk::kWet) != 0U ? static_cast<std::int32_t>(other->cells[j].state_a_value()) : 0;
                auto gain_a = meta_a & WaveChunk::kGainMask, gain_b = meta_b & WaveChunk::kGainMask;
                // Liquid beside an empty cell always pours.
                if (a == 0) gain_a = gain_b == WaveChunk::kGainConfined ? gain_b : WaveChunk::kGainNormal;
                if (b == 0) gain_b = gain_a == WaveChunk::kGainConfined ? gain_a : WaveChunk::kGainNormal;
                const auto code = (gain_a == WaveChunk::kGainConfined || gain_b == WaveChunk::kGainConfined)
                                      ? WaveChunk::kGainConfined : std::max(gain_a, gain_b);
                // A face outside every active band keeps no momentum: coasting
                // flux with no restoring force would pump energy into the surface.
                // Hybrid deep flow: wet faces below the responding band relax toward
                // hydrostatic balance, so a tall free-standing body can slump.
                const bool deep_face = code == 0U && hybrid && hyb.deep_flow != 0 && a != 0 && b != 0;
                if (code == 0U && !deep_face) { wave.flux[i] = 0; continue; }
                auto head = wave.weight[i] - other->wave->weight[j];
                if (full_face_hybrid && a != 0 && b != 0) {
                    // A passing curtain exerts no hydrostatic counter-head.
                    // Otherwise one full falling cell can hide the entire crest.
                    const bool left_falling = (meta_a >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    const bool right_falling = (meta_b >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    if (left_falling != right_falling) head = left_falling ? -other->wave->weight[j] : wave.weight[i];
                }
                if (hybrid) {
                    // Falling Water carries its own horizontal velocity across the
                    // face: donor-cell transport of mass and momentum, bounded by
                    // the donor and by the receiver's room. Rest and head play no part.
                    const bool fa = (meta_a >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    const bool fb = (meta_b >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    const std::int32_t vxa = fa ? wave.vx[i] : 0, vxb = fb ? other->wave->vx[j] : 0;
                    if (vxa > 0 || vxb < 0) {
                        // Throughflow: a falling receiver also passes on what it
                        // carries away from this face this round.
                        const auto room_of = [&](std::uint8_t meta, std::int32_t m, std::int32_t away, bool receiver_right) noexcept {
                            const bool resting = (meta & WaveChunk::kWet) != 0U &&
                                                 (meta >> WaveChunk::kDepthShift) != WaveChunk::kFalling;
                            (void)receiver_right;
                            const auto shift = hyb.receive_shift;
                            // Resting Water takes only its free room: falling Water
                            // that punches into a full pool would be carried up as a spike.
                            if (resting) return std::max(0, maximum - m) >> shift;
                            const auto credit = away > 0 ? static_cast<std::int32_t>(static_cast<std::int64_t>(m) * away / 256) : 0;
                            return (std::max(0, maximum - m) + std::min(m, credit)) >> shift;
                        };
                        std::int64_t moving = 0;
                        if (vxa > 0)
                            moving += std::min<std::int64_t>(static_cast<std::int64_t>(a) * vxa * 16,
                                static_cast<std::int64_t>(std::min(a, room_of(meta_b, b, vxb, true))) << P::kFluxShift);
                        if (vxb < 0)
                            moving -= std::min<std::int64_t>(static_cast<std::int64_t>(b) * -vxb * 16,
                                static_cast<std::int64_t>(std::min(b, room_of(meta_a, a, -vxa, false))) << P::kFluxShift);
                        wave.flux[i] = static_cast<std::int32_t>(moving);
                        wave.fv[i] = static_cast<std::int16_t>(moving > 0 ? vxa : moving < 0 ? vxb : 0);
                        wave.half[task.half].pending_flux = wave.half[task.half].pending_flux || moving != 0;
                        continue;
                    }
                }
                // Whether the cell rests on something solid (or on the edge of
                // what is solved, which is treated as a floor).
                const auto supported = [&](const Chunk* owner, std::size_t at) noexcept {
                    if (ly + 1 < size)
                        // Spill: a paused cell keeps stale meta but is solid to the column pass.
                        return (owner->wave->meta[at + stride] & WaveChunk::kSolid) != 0U ||
                               (rule.tune.spill.enabled && !owner->wave->included(static_cast<std::int32_t>(at - row), ly + 1));
                    const auto* under = owner->wave->below;
                    const auto column = static_cast<std::int32_t>(at - row);
                    return under == nullptr || !under->wave->included(column, 0) ||
                           (under->wave->meta[static_cast<std::size_t>(column)] & WaveChunk::kSolid) != 0U;
                };
                // The leading film may retain momentum only along an actual,
                // level floor. A solved-region edge, a body, Water underneath,
                // or a step up/down cannot supply this extra acceleration.
                const auto floor_depth = [&](const Chunk* owner, std::size_t at) noexcept {
                    const auto x = static_cast<std::int32_t>(at - row);
                    auto y = ly;
                    for (int depth = 1; depth <= 3; ++depth) {
                        if (++y == size) {
                            owner = owner->wave->below;
                            y = 0;
                        }
                        if (!owner || !owner->wave->solve || !owner->wave->included(x, y)) return 0;
                        const auto below = static_cast<std::size_t>(y) * stride + static_cast<std::size_t>(x);
                        const auto& cell = owner->cells[below];
                        if (material_definition(cell.material_value()).state == MaterialState::Solid) return depth;
                        if ((owner->wave->meta[below] & WaveChunk::kFull) == 0U) return 0;
                    }
                    return 0;
                };
                bool floor_front = false;
                if (rule.tune.floor_gain != 0 && code == WaveChunk::kGainNormal &&
                    std::min(wave.weight[i], other->wave->weight[j]) < maximum && std::max(a, b) > film) {
                    // The lowest three Water rows can travel as a sheet. Both
                    // faces need full supporting Water down to the same floor.
                    const auto depth = floor_depth(&chunk, i);
                    floor_front = depth != 0 && floor_depth(other, j) == depth;
                }
                if (!floor_front && a != 0 && b != 0 && ((meta_a | meta_b) & WaveChunk::kFull) == 0U) {
                    // A film: two partly filled cells that both rest on a solid
                    // floor. Less than a cell of Water carries no wave worth
                    // keeping, and momentum would let it creep for thousands
                    // of ticks. It levels directly instead: about a quarter of
                    // the difference while the donor is above the adhesion
                    // threshold and the cells differ by more than one unit.
                    // Each face budgets from the pre-apply donor mass. Two faces
                    // can leave it below the threshold, which stops later outflow
                    // rather than guaranteeing a minimum residue. Nothing is remembered.
                    if (supported(&chunk, i) && supported(other, j)) {
                        const auto difference = a - b;
                        const auto spare = std::max(0, std::max(a, b) - film);
                        const auto units = std::abs(difference) <= rule.tune.rest_head
                            ? 0 : std::min((std::abs(difference) + 2) >> 2, spare);
                        const auto direct = (difference > 0 ? units : -units) * (1 << P::kFluxShift);
                        wave.flux[i] = direct;
                        wave.half[task.half].pending_flux = wave.half[task.half].pending_flux || direct != 0;
                        continue;
                    }
                }
                const auto& tuning = rule.tune;
                const bool pool_face = a != 0 && b != 0 && code == WaveChunk::kGainNormal &&
                    (meta_a >> WaveChunk::kDepthShift) < WaveChunk::kFalling &&
                    (meta_b >> WaveChunk::kDepthShift) < WaveChunk::kFalling;
                auto previous = wave.flux[i];
                if (hybrid && previous != 0) {
                    // Keep only the momentum the reconcile pass let through last round.
                    const auto factor = previous > 0 ? std::min(wave.scale[i], other->wave->rscale[j])
                                                     : std::min(other->wave->scale[j], wave.rscale[i]);
                    previous = static_cast<std::int32_t>((static_cast<std::int64_t>(previous) * factor) >> 16);
                }
                if (tuning.flux_smoothing != 0 && pool_face) {
                    // A missing, solid, dry, or paused outside cell ends the
                    // stencil (zero gradient). Only connected Water contributes.
                    const auto neighbour = [&](const Chunk* owner, std::int32_t x, bool westward) noexcept {
                        if (x < 0) { owner = left; x = size - 1; }
                        else if (x == size) { owner = owner == &chunk ? right : owner->wave->right; x = 0; }
                        if (owner == nullptr || !owner->wave->included(x, ly)) return previous;
                        const auto k = row + static_cast<std::size_t>(x);
                        const auto m = owner->wave->meta[k];
                        if ((m & WaveChunk::kWet) == 0 || (m & WaveChunk::kGainMask) != WaveChunk::kGainNormal ||
                            (m >> WaveChunk::kDepthShift) >= WaveChunk::kFalling) return previous;
                        return prior[lx - first_x + (westward ? 0 : 2)];
                    };
                    const auto left_flux = neighbour(&chunk, lx - 1, true);
                    const auto right_flux = neighbour(other, static_cast<std::int32_t>(j - row) + 1, false);
                    const auto curvature = static_cast<std::int64_t>(left_flux) + right_flux - 2LL * previous;
                    previous += static_cast<std::int32_t>(curvature * tuning.flux_smoothing / 256);
                }
                // Flux below kCalm is damped hard. A real wave only passes
                // through that range near its turning points, where its energy
                // is in the heads, so it loses almost nothing; the residue that
                // rounding whole units leaves behind stays in that range and is
                // absorbed instead of ringing at the solver's low damping.
                const auto speed = std::abs(previous);
                const auto damping = previous == 0 ? 0
                    : (previous > 0 ? 1 : -1) * std::max(1, speed >> (speed < rule.calm ? rule.calm_damp_shift : rested && code == WaveChunk::kGainConfined ? std::min(rule.damp_shift, kSettleLidShift) : rule.damp_shift));
                auto gain = code == WaveChunk::kGainConfined ? tuning.gain_confined : tuning.gain;
                // Depth class two starts at three responding rows in each
                // stack. A dry or thin advancing front always uses ordinary gain.
                if (tuning.deep_gain != 0 && code == WaveChunk::kGainNormal) {
                    // A partial top cell is its own one-row stack in Wave.
                    // It belongs to the pool wave if a deep stack lies directly
                    // beneath it. This also covers an Empty cell just above
                    // the pool, without slowing a wave spreading onto dry land.
                    const auto deep_stack = [](std::uint8_t meta) noexcept {
                        const auto depth = meta >> WaveChunk::kDepthShift;
                        return (meta & WaveChunk::kGainMask) == WaveChunk::kGainNormal &&
                               depth >= 2 && depth < WaveChunk::kFalling;
                    };
                    const auto deep_column = [&](const Chunk* owner, std::size_t at, std::uint8_t meta) noexcept {
                        if (deep_stack(meta)) return true;
                        if ((meta >> WaveChunk::kDepthShift) >= WaveChunk::kFalling) return false;
                        const auto column = static_cast<std::int32_t>(at - row);
                        if (ly + 1 < size)
                            return owner->wave->included(column, ly + 1) && deep_stack(owner->wave->meta[at + stride]);
                        const auto* below = owner->wave->below;
                        return below != nullptr && below->wave->solve && below->wave->included(column, 0) &&
                               deep_stack(below->wave->meta[static_cast<std::size_t>(column)]);
                    };
                    if (deep_column(&chunk, i, meta_a) && deep_column(other, j, meta_b)) gain = tuning.deep_gain;
                }
                if (deep_face) gain = hyb.deep_flow;
                auto flux = static_cast<std::int64_t>(previous) - damping + static_cast<std::int64_t>(head) * gain;
                if (floor_front) {
                    // Accelerate at most one cell of head. Deeper head keeps
                    // ordinary gain. The usual two-face donor and room bounds
                    // below cap the resulting total flux, including inertia.
                    const auto toe_head = std::clamp(head, -maximum, maximum);
                    flux += static_cast<std::int64_t>(toe_head) * (tuning.floor_gain - gain);
                }
                // Rest rule: one unit cannot level a one-unit step (it only
                // flips it), so a small flux across such a step is discarded.
                // Larger flux retains its wave inertia until damping calms it.
                // Under a lid a head is overfill many times over, and rings at the least of it.
                // Once rested, that pressure counts as even within a couple of its own steps.
                const auto even = rested && code == WaveChunk::kGainConfined ? std::max(rule.rest_head, 2 * rule.tune.stiffness) : rule.rest_head;
                if (a != 0 && b != 0 && std::abs(head) <= even && std::abs(flux) < rule.stick) flux = 0;
                // A resting exposed stack can discharge under its own head even
                // when the ordinary restoring gain is zero. Dry and blocked
                // receivers still go through the open-face test below.
                const bool sheet_start = flux == 0 && rule.tune.spill.enabled && rule.tune.spill.sheet_rate != 0 &&
                    static_cast<std::int64_t>(std::abs(head)) * rule.tune.spill.sheet_rate >= maximum &&
                    ((head > 0 ? meta_a : meta_b) >> WaveChunk::kDepthShift) != WaveChunk::kFalling;
                const bool rightward = flux > 0 || (sheet_start && head > 0);
                auto available = rightward ? a : b;
                const auto destination_mass = rightward ? b : a;
                // Spill: the receiver is open when it is falling Water, or an
                // Empty cell with nothing under it that could hold Water up.
                bool open = false;
                int spill_kind = 0;
                if (rule.tune.spill.enabled && (flux != 0 || sheet_start)) {
                    if (destination_mass != 0) {
                        open = ((rightward ? meta_b : meta_a) >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    } else {
                        const auto* owner = rightward ? other : &chunk;
                        const auto at = rightward ? j : i;
                        std::uint8_t under = WaveChunk::kSolid;
                        if (ly + 1 < size) {
                            // Paused cells keep stale meta; the column pass treats them as solid.
                            if (owner->wave->included(static_cast<std::int32_t>(at - row), ly + 1))
                                under = owner->wave->meta[at + stride];
                        }
                        else if (const auto* below = owner->wave->below;
                                 below != nullptr && below->wave->solve && below->wave->included(static_cast<std::int32_t>(at - row), 0))
                            under = below->wave->meta[at - row];
                        open = (under & WaveChunk::kSolid) == 0U &&
                               ((under & WaveChunk::kWet) == 0U || (under >> WaveChunk::kDepthShift) == WaveChunk::kFalling);
                    }
                }
                if (open) {
                    const bool donor_falling = ((rightward ? meta_a : meta_b) >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                    if (donor_falling) {
                        // A falling stream stays together; only its dense part
                        // (above `stream`) spreads, so a saturated curtain widens.
                        available = std::max(0, available - rule.tune.spill.stream) >> 1;
                    } else {
                        // An exposed face of resting Water discharges a share of
                        // its cell per round, whatever the depth of its stack.
                        if (rightward ? supported(&chunk, i) : supported(other, j)) available -= film;
                        available = std::max(0, available) >> (hybrid ? hyb.face_shift : rule.tune.spill.share_shift);
                    }
                    // A parcel flies out of the cell without occupying grid room.
                    // A full falling curtain may still pass spray from the wall behind it.
                    const auto face_share = std::min(available, maximum >> 1);
                    // Falling Water is never overfilled: two faces share the room.
                    if (hybrid) {
                        // Throughflow credit for a falling receiver moving away from the brink.
                        std::int32_t away = 0;
                        if (destination_mass != 0 && ((rightward ? meta_b : meta_a) >> WaveChunk::kDepthShift) == WaveChunk::kFalling)
                            away = rightward ? other->wave->vx[j] : -wave.vx[i];
                        const auto credit = away > 0 ? static_cast<std::int32_t>(static_cast<std::int64_t>(destination_mass) * away / 256) : 0;
                        const auto shift = hyb.receive_shift;
                        available = std::min(available, (std::max(0, maximum - destination_mass) + std::min(destination_mass, credit)) >> shift);
                    } else {
                        available = std::min(available, std::max(0, maximum - destination_mass) >> 1);
                    }
                    const auto donor_head = rightward ? wave.weight[i] : other->wave->weight[j];
                    const auto donor_mass = rightward ? a : b;
                    if (rule.tune.spill.sheet_rate != 0 && !donor_falling && ((head > 0) == rightward)) {
                        // Each wet row owns one slice of the vertical sheet. Supply
                        // it immediately from head while retaining faster outward
                        // momentum. The ordinary donor and room caps still apply.
                        const auto sheet = std::min<std::int64_t>(available,
                            static_cast<std::int64_t>(std::abs(head)) * rule.tune.spill.sheet_rate / maximum);
                        const auto rate = sheet * (std::int64_t{1} << P::kFluxShift);
                        flux = rightward ? std::max(flux, rate) : std::min(flux, -rate);
                    }
                    const bool full_face = rule.tune.spill.full_face != 0;
                    const bool throwing_row = full_face || rule.tune.spill.sheet_rate == 0 || donor_head <= 2 * maximum;
                    const auto release = full_face ? face_share : available;
                    if (rule.launch && throwing_row && !donor_falling && (destination_mass == 0 || full_face) &&
                        release >= rule.tune.spill.launch_min) {
                        // Reserve the thrown share before the grid transfer.
                        // A successful launch debits its own donor after apply.
                        auto& list = state.scratch[task_index];
                        // stream_share keeps part of the face pouring as the
                        // vertical stream; the rest is thrown. stream_draw pours
                        // an extra share from the face cell itself, so the throw
                        // keeps its size and the pool feed refills the face.
                        // In full-face mode the sheet fraction keeps a coherent grid
                        // stream alongside spray. Either stream control can add to it.
                        const auto fraction = full_face ? std::max(rule.tune.spill.sheet_rate, rule.tune.spill.stream_share) : rule.tune.spill.stream_share;
                        const auto keep = (release * fraction) >> 8;
                        const auto thrown = release - keep;
                        const auto drawn = (release * rule.tune.spill.stream_draw) >> 8;
                        if (thrown < rule.tune.spill.launch_min) {
                            // Too little left to throw: the whole share pours.
                        } else if (full_face || list.launch.size() < WaveSpillConfig::kLaunchCandidatesPerTask) {
                            if (step.final_round) {
                                // Carry the outward Wave velocity (mass flux / donor
                                // mass, converted from rounds to ticks) into crest flight.
                                std::int32_t crest_speed_q = -1;
                                if (rule.tune.spill.coyote_ticks != 0 && donor_head <= maximum) {
                                    const auto outward = std::min<std::int64_t>(std::abs(flux),
                                        static_cast<std::int64_t>(release) << P::kFluxShift);
                                    crest_speed_q = static_cast<std::int32_t>(outward * config_.wave_flow.substeps *
                                        BallisticWaterConfig::kQ / (static_cast<std::int64_t>(donor_mass) << P::kFluxShift));
                                }
                                list.nominate({origin_x + lx + (rightward ? 0 : 1), origin_y + ly,
                                               full_face ? donor_head : std::abs(head), thrown, rightward ? 1 : -1,
                                               crest_speed_q}, full_face, step.round);
                            }
                            // The receiver is Empty: two faces share its room.
                            // The launch takes what the cell still holds after
                            // the apply pass, so ownership stays exact.
                            // Never more than this face's own share: the two-face
                            // donor budget (share_shift >= 1) must still hold.
                            const auto grid_budget = (full_face || rule.tune.spill.sheet_rate != 0 || rule.tune.spill.coyote_ticks != 0)
                                ? (donor_mass >> 1) - thrown : available;
                            available = std::min({keep + drawn, grid_budget, available, maximum >> 1});
                        } else if (step.final_round) {
                            ++list.launch_overflow;
                        }
                    }
                    spill_kind = available == 0 ? 0 : donor_falling ? 2 : 1;
                } else if (destination_mass == 0) {
                    // A supported donor uses the adhesion threshold wherever
                    // it pours, as the per-cell Water law does. This is a
                    // start-of-round threshold, not a minimum final mass.
                    // Keyed on the destination's floor instead, a ledge drained
                    // to its last units for a very long time.
                    if (rightward ? supported(&chunk, i) : supported(other, j)) available -= film;
                    // Pouring into an empty cell is one-directional; a quarter of
                    // the cell per round cannot invert a pair of columns.
                    available >>= rule.tune.empty_pour_shift;
                } else {
                    // Inertia is bounded: a face may coast at most kCoast units
                    // against or beyond its head difference. Larger transfers are
                    // limited to a share of that difference, so bulk flow relaxes
                    // without overshoot while small flow keeps its momentum.
                    const auto depth_of = [&](std::uint8_t meta) noexcept {
                        const auto stack = meta >> WaveChunk::kDepthShift;
                        return rule.tune.spill.enabled && stack == WaveChunk::kFalling ? 0 : stack;
                    };
                    const auto depth = std::max(depth_of(meta_a), depth_of(meta_b));
                    const auto downhill = (head > 0) == rightward ? std::abs(head) >> (rule.tune.level_shift + depth) : 0;
                    // Spill: bulk flow may exceed the wave coast limit unless it
                    // runs against more than `draw_head` of head, so a pool can
                    // feed its draining edge while a reversing surge still relaxes.
                    auto coast = rule.tune.coast;
                    if (rule.tune.spill.enabled && ((head > 0) == rightward || std::abs(head) <= rule.tune.spill.draw_head)) {
                        auto draw = rule.tune.spill.draw;
                        if (rule.tune.spill.deep_draw != 0) {
                            // Opposing draw faces can drain most of a tall column together.
                            // Depth codes 3..5 denote 5..32 responding rows in one wet stack.
                            const auto deep = [](std::uint8_t meta) noexcept {
                                const auto d = meta >> WaveChunk::kDepthShift;
                                return d >= 3 && d < WaveChunk::kFalling;
                            };
                            if (deep(meta_a) || deep(meta_b)) draw = std::min(draw, rule.tune.spill.deep_draw);
                        }
                        coast = std::max(coast, draw);
                    }
                    // Hybrid: one-sided allocation; the reconcile pass keeps the donor whole.
                    available = hybrid ? std::min(available >> hyb.share_shift, std::max(hyb.coast, downhill))
                                       : std::min(available >> rule.tune.flow_share_shift, std::max(coast, downhill));
                    if (((rightward ? meta_b : meta_a) >> WaveChunk::kDepthShift) == WaveChunk::kSaturated) available = 0;
                }
                // Two neighbours can send into a receiver concurrently. Each
                // gets at most half of its remaining uint16 capacity; both
                // strips evaluate this same pre-apply bound.
                available = std::min(available, (65535 - destination_mass) / 2);
                const auto cap = available <= 0 ? std::int64_t{0} : static_cast<std::int64_t>(available) << P::kFluxShift;
                flux = rightward ? std::min(flux, cap) : std::max(flux, -cap);
                wave.flux[i] = static_cast<std::int32_t>(flux);
                wave.half[task.half].pending_flux = wave.half[task.half].pending_flux || flux != 0;
                if (hybrid) {
                    // Water poured into open air keeps the brink's face velocity.
                    std::int64_t carried = 0;
                    if (open && flux != 0) {
                        const auto donor_mass = std::max(1, rightward ? a : b);
                        const bool donor_falling = ((rightward ? meta_a : meta_b) >> WaveChunk::kDepthShift) == WaveChunk::kFalling;
                        carried = donor_falling ? (rightward ? wave.vx[i] : other->wave->vx[j])
                            : flux * hyb.carry / (static_cast<std::int64_t>(4096) * donor_mass);
                        if (!donor_falling && hyb.carry_depth != 0) {
                            // Shallow brink, slow pour: cap by sqrt of the donor's head.
                            const auto head_units = static_cast<std::int64_t>(std::max(1, rightward ? wave.weight[i] : other->wave->weight[j]));
                            std::int64_t root = 0;
                            for (std::int64_t bit = std::int64_t{1} << 14; bit != 0; bit >>= 1)
                                if ((root + bit) * (root + bit) <= head_units) root += bit;
                            // The first cell of depth throws nothing: a film just tips over.
                            const auto cap = std::max<std::int64_t>(0, root - 16) * hyb.carry_depth;
                            carried = std::clamp<std::int64_t>(carried, -cap, cap);
                        }
                        if (!donor_falling && hyb.slot != 0 && carried != 0 &&
                            wave_hybrid_slot_confined(rightward ? *other : chunk,
                                                      rightward ? static_cast<std::int32_t>(j - row) : lx, ly, rightward))
                            carried = 0; // DISCHARGE-005: a drain, not a brink over open air
                    }
                    wave.fv[i] = static_cast<std::int16_t>(std::clamp<std::int64_t>(carried, -1024, 1024));
                }
                if (spill_kind != 0) {
                    // The apply pass moves exactly this many units through the face.
                    const auto units = static_cast<std::uint64_t>(std::abs(
                        wave_transfer(static_cast<std::int32_t>(flux), origin_x + lx, origin_y + ly, step.round)));
                    auto& counters = wave.half[task.half];
                    if (spill_kind == 2) counters.relief_units += units;
                    else { counters.spill_units += units; counters.spill_faces += units != 0U ? 1U : 0U; }
                }
            }
        }
    }
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
    // The original face law ran above, including its early-return paths.
    // Independently check every face in each claimed half, including the clean
    // interior. This diagnostic sweep is absent from production builds.
    for (std::uint32_t c = 0; c < task.count; ++c) {
        const auto& wave = *state.sorted[task.first + c].chunk->wave;
        if (!wave.zero_flux[task.half]) continue;
        for (std::int32_t ly = 0; ly < size; ++ly)
            for (auto lx = first_x; lx < last_x; ++lx)
                if (wave.flux[static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx)] != 0)
                    std::terminate();
    }
#endif
}

void World::wave_apply_task(std::size_t task_index, const WaveStep& step) noexcept {
    auto& state = *wave_;
    const auto& task = state.tasks[task_index];
    const auto tier = state.sorted[task.first].chunk->wave->tier;
    if (!step.runs[tier]) return;
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto first_x = task.half == 0U ? 0 : size / 2;
    const auto last_x = task.half == 0U ? size / 2 : size;
    const auto round = step.round;
    const bool hybrid = config_.wave_flow.hybrid.enabled != 0;
    const auto columns = last_x - first_x;
    const bool measured = config_.wave_flow.rest_ripple != 0 || config_.wave_flow.lod != 0;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
    // Every face of a row at once; only cells that change are then visited.
    const bool by_row = state.kernels.vector && !state.full_solve && !hybrid && columns <= 64 && columns % 8 == 0 && task.count != 0;
    std::uint32_t key[64];
    if (by_row) for (std::int32_t k = 0; k < columns; ++k)
        key[k] = wave_transfer_key(state.sorted[task.first].coord.x * size + first_x + k);
#endif
    for (std::uint32_t c = 0; c < task.count; ++c) {
        const auto& entry = state.sorted[task.first + c];
        auto& chunk = *entry.chunk;
        auto& wave = *chunk.wave;
        auto& half = wave.half[task.half];
        const Chunk* const left = wave.left != nullptr && step.runs[wave.left->wave->tier] ? wave.left : nullptr;
        const Chunk* const right = wave.right != nullptr && step.runs[wave.right->wave->tier] ? wave.right : nullptr;
        const auto origin_x = entry.coord.x * size;
        const auto origin_y = entry.coord.y * size;
        std::int64_t through[64] = {}; // by column, for rest_ripple
        for (std::int32_t ly = 0; ly < size; ++ly) {
            if (ly < wave.min_y || ly >= wave.max_y) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
            const auto y = origin_y + ly;
            const auto begin_x = std::max(first_x, wave.left_x(ly));
            const auto end_x = std::min(last_x, wave.right_x(ly));
            if (begin_x >= end_x) continue;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            // Nothing crosses a quiet row whose two outer faces are zero as well.
            if (WaveChunk::has(wave.still_rows, task.half, ly)) {
                const bool east_zero = WaveChunk::has(wave.edge_rows, task.half, ly) || wave.flux[row + static_cast<std::size_t>(last_x) - 1U] == 0;
                const auto* const west = first_x != 0 ? &wave : left == nullptr ? nullptr : left->wave.get();
                const auto west_half = first_x != 0 ? 0U : 1U;
                if (east_zero && (west == nullptr || (WaveChunk::has(west->still_rows, west_half, ly) && WaveChunk::has(west->edge_rows, west_half, ly)) ||
                                  west->flux[row + static_cast<std::size_t>(first_x != 0 ? first_x : size) - 1U] == 0)) continue;
            }
#endif
            auto incoming = begin_x > wave.left_x(ly)
                ? wave_transfer(wave.flux[row + static_cast<std::size_t>(begin_x) - 1U], origin_x + begin_x - 1, y, round)
                : begin_x == 0 && left != nullptr && left->wave->included(size - 1, ly)
                    ? wave_transfer(left->wave->flux[row + stride - 1U], origin_x - 1, y, round) : 0;
            // Every outgoing face is zero; only boundary inflow can change a
            // cell. The verifier executes the original row anyway.
            const bool apply_claim = wave.zero_flux[task.half] && incoming == 0;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            if (apply_claim) continue;
#endif
            const bool clean = wave.clean[task.half];
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            // The last face can be closed, by the chunk's edge or a paused region: literal below.
            const bool closed_edge = end_x == size ? right == nullptr || !right->wave->included(0, ly) : end_x >= wave.right_x(ly);
            if (by_row && !clean && begin_x == first_x && end_x == last_x && !closed_edge && !wave.split_rows) {
                std::int32_t out[64], delta[64];
                auto changed = state.kernels.transfers(wave.flux.data() + row + static_cast<std::size_t>(first_x), key,
                    static_cast<std::uint32_t>(y) * 3093U + round * 2333U, WaveFlowParameters::kFluxShift, incoming, out, delta, columns);
                if (measured) for (std::int32_t k = 0; k < columns; ++k) through[k] += std::abs(out[k]);
                if (state.time_tasks && end_x == size) half.work.boundary_transfers += static_cast<std::uint64_t>(std::abs(out[columns - 1]));
                if (changed == 0U) continue;
                if (size <= 128) WaveChunk::put(wave.calm_rows, task.half, ly, false);
                wave.settled[task.half].fixed &= ~changed;
                half.touch(first_x + std::countr_zero(changed), ly);
                half.touch(first_x + 63 - std::countl_zero(changed), ly);
                std::uint64_t moved = 0;
                auto peak = half.peak;
                for (; changed != 0U; changed &= changed - 1U) {
                    const auto k = std::countr_zero(changed);
                    const auto before_face = k == 0 ? incoming : out[k - 1];
                    peak = std::max({peak, std::abs(before_face), std::abs(out[k])});
                    moved += static_cast<std::uint64_t>(std::abs(delta[k]));
                    const auto i = row + static_cast<std::size_t>(first_x + k);
                    auto& cell = chunk.cells[i];
                    if (cell.material_value() == Material::Water) {
                        const auto before = static_cast<std::int32_t>(cell.state_a_value());
                        const auto after = before + delta[k];
                        if (after > 0 && after <= 65535) { // wet before and after: only its mass
                            cell.set_state_a(static_cast<std::uint16_t>(after));
                            ++half.changed;
                            continue;
                        }
                        wave_write_mass(chunk, i, before, after, half);
                    } else wave_write_mass(chunk, i, 0, delta[k], half);
                }
                half.peak = peak;
                half.moved += moved;
                continue;
            }
#endif
            if (hybrid) {
                wave_apply_hybrid_row(chunk, task.half, ly, begin_x, end_x, origin_x, y, round, measured ? through : nullptr);
                continue;
            }
            for (auto lx = begin_x; lx < end_x; ++lx) {
                // Interior faces of a clean half carry nothing.
                if (clean && lx == begin_x + 1 && end_x - begin_x > 2) { lx = end_x - 1; incoming = 0; }
                const auto i = row + static_cast<std::size_t>(lx);
                // An all-zero face run, including its incoming face, can
                // neither supply nor consume a unit. No transfer dither,
                // contact or state update depends on evaluating these zeros.
                if ((lx & 7) == 0 && incoming == 0 && lx + 8 <= end_x) {
                    const auto* q = wave.flux.data() + i;
                    if ((q[0] | q[1] | q[2] | q[3] | q[4] | q[5] | q[6] | q[7]) == 0) {
                        lx += 7;
                        continue;
                    }
                }
                const bool face_open = lx + 1 < wave.right_x(ly) ||
                    (lx + 1 == size && right != nullptr && right->wave->included(0, ly));
                const auto outgoing = face_open ? wave_transfer(wave.flux[i], origin_x + lx, y, round) : 0;
                const auto delta = incoming - outgoing;
                const auto magnitude = std::max(std::abs(incoming), std::abs(outgoing));
                if (measured) through[(lx - first_x) & 63] += std::abs(outgoing);
                incoming = outgoing;
                if (delta == 0) continue;
#if defined(CYBERSAND_WAVE_VERIFY_NOWET)
                if (apply_claim) std::terminate();
#endif
                auto& cell = chunk.cells[i];
                const auto before = cell.material_value() == Material::Water
                                        ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
                wave.settled[task.half].fixed &= ~(std::uint64_t{1} << ((lx - first_x) & 63));
                wave_write_mass(chunk, i, before, before + delta, half);
                half.touch(lx, ly);
                half.peak = std::max(half.peak, magnitude);
                half.moved += static_cast<std::uint64_t>(std::abs(delta));
            }
            if (state.time_tasks && end_x == size)
                half.work.boundary_transfers += static_cast<std::uint64_t>(std::abs(incoming));
        }
        // The mean over sixteen columns: one surface cell jitters by more than a small
        // wave carries, and a narrow stream still counts.
        if (measured) for (std::size_t k = 0; k < 64U; k += 16U)
            half.flow = std::max(half.flow, std::accumulate(through + k, through + k + 16U, std::int64_t{0}) / 16);
    }
}

// #1015 hybrid. Both sides of a face evaluate this same pure function of the
// face's retained flux and its donor's reconcile factor, so mass is conserved.
namespace {
[[nodiscard]] inline std::int32_t wave_scaled(std::int32_t flux, std::uint32_t donor_scale) noexcept {
    return static_cast<std::int32_t>((static_cast<std::int64_t>(flux) * donor_scale) >> 16);
}
}  // namespace

// Reconcile: a donor whose outgoing faces would together take more than it
// holds has every outgoing face scaled down by one common factor. Reads the
// flux written by the preceding barrier; writes only its own cells' factors.
void World::wave_reconcile_task(std::size_t task_index, const WaveStep&) noexcept {
    auto& state = *wave_;
    const auto& task = state.tasks[task_index];
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto first_x = task.half == 0U ? 0 : size / 2;
    const auto last_x = task.half == 0U ? size / 2 : size;
    for (std::uint32_t c = 0; c < task.count; ++c) {
        auto& chunk = *state.sorted[task.first + c].chunk;
        auto& wave = *chunk.wave;
        const auto* left = wave.left;
        const auto* right = wave.right;
        for (std::int32_t ly = wave.min_y; ly < wave.max_y; ++ly) {
            const auto begin_x = std::max(first_x, wave.left_x(ly));
            const auto end_x = std::min(last_x, wave.right_x(ly));
            if (begin_x >= end_x) continue;
            const auto row = static_cast<std::size_t>(ly) * stride;
            // A factor is read only through a nonzero face of its own cell, so a
            // row whose faces are all zero needs none (the apply pass skips it too).
            std::int32_t boundary = 0;
            if (begin_x > wave.left_x(ly)) boundary = wave.flux[row + static_cast<std::size_t>(begin_x) - 1U];
            else if (begin_x == 0 && left != nullptr && left->wave->included(size - 1, ly)) boundary = left->wave->flux[row + stride - 1U];
            if (wave.zero_flux[task.half] && boundary == 0) continue;
#if !defined(CYBERSAND_WAVE_VERIFY_NOWET)
            if (WaveChunk::has(wave.still_rows, task.half, ly) && boundary == 0 && wave.flux[row + static_cast<std::size_t>(last_x) - 1U] == 0) continue;
#endif
            for (auto lx = begin_x; lx < end_x; ++lx) {
                const auto i = row + static_cast<std::size_t>(lx);
                std::int32_t left_flux = 0;
                if (lx > wave.left_x(ly)) left_flux = wave.flux[i - 1U];
                else if (lx == 0 && left != nullptr && left->wave->included(size - 1, ly)) left_flux = left->wave->flux[row + stride - 1U];
                if (left_flux == 0 && wave.flux[i] == 0) continue;
                const auto& cell = chunk.cells[i];
                const auto mass = cell.material_value() == Material::Water ? static_cast<std::int64_t>(cell.state_a_value()) : 0;
                std::int64_t out = 0;
                int faces = 0;
                const bool right_open = lx + 1 < wave.right_x(ly) ||
                    (lx + 1 == size && right != nullptr && right->wave->included(0, ly));
                if (right_open && wave.flux[i] > 0) { out += wave.flux[i]; ++faces; }
                if (left_flux < 0) { out -= left_flux; ++faces; }
                // Each dithered face can round up by one unit.
                const auto limit = std::max<std::int64_t>(0, mass - (faces > 1 ? 1 : 0)) << WaveFlowParameters::kFluxShift;
                const auto donor = out <= limit ? WaveChunk::kScaleOne : static_cast<std::uint32_t>((limit << 16) / out);
                wave.scale[i] = donor;
                // Throughflow: an open (falling or Empty) cell accepts at most its
                // free room plus what it sends on itself this round, over all faces.
                // Resting Water may still overfill: that is how a crest rises.
                const auto meta = wave.meta[i];
                const bool open = (meta & WaveChunk::kSolid) == 0U &&
                    ((meta & WaveChunk::kWet) == 0U || (meta >> WaveChunk::kDepthShift) == WaveChunk::kFalling);
                std::int64_t in = 0;
                if ((meta & WaveChunk::kSolid) == 0U) {
                    if (right_open && wave.flux[i] < 0) in -= wave.flux[i];
                    if (left_flux > 0) in += left_flux;
                }
                // Only the open surface band is capped: sealed passages and deep Water
                // still transmit pressure through overfill (communicating vessels).
                // ...and so is any unsealed cell beside falling Water, where flow
                // toward a drain or brink would otherwise pile up into a geyser.
                const auto falling_at = [&](const Chunk* owner, std::size_t k) noexcept {
                    return owner != nullptr && (owner->wave->meta[k] >> WaveChunk::kDepthShift) == WaveChunk::kFalling &&
                           (owner->wave->meta[k] & WaveChunk::kWet) != 0U;
                };
                const bool beside_falling = !open &&
                    ((lx > 0 ? falling_at(&chunk, i - 1U) : left != nullptr && left->wave->included(size - 1, ly) &&
                                                             falling_at(left, row + stride - 1U)) ||
                     (lx + 1 < size ? falling_at(&chunk, i + 1U) : right != nullptr && right->wave->included(0, ly) &&
                                                                  falling_at(right, row)));
                const bool surface_band = (meta & WaveChunk::kGainMask) == WaveChunk::kGainNormal || beside_falling;
                const auto& h = config_.wave_flow.hybrid;
                const bool sealed = (meta & WaveChunk::kGainMask) == WaveChunk::kGainConfined;
                const auto compress = open ? 0 : sealed ? std::int64_t{65535}
                    : surface_band ? static_cast<std::int64_t>(h.compress) : static_cast<std::int64_t>(h.compress_deep);
                // Credit only outflow the receiving cell can take this round: an
                // open receiver's own free room bounds what this cell passes on.
                // The receiver's own onward flow (its far face, away from this
                // cell) counts too: a moving curtain is throughflow, not a wall.
                const auto passable = [&](const Chunk* owner, std::size_t k, std::int64_t face, std::int64_t onward) noexcept {
                    const auto m = owner->wave->meta[k];
                    const bool recv_open = (m & WaveChunk::kSolid) == 0U &&
                        ((m & WaveChunk::kWet) == 0U || (m >> WaveChunk::kDepthShift) == WaveChunk::kFalling);
                    if (!recv_open) return face;
                    const auto& c = owner->cells[k];
                    const auto held = c.material_value() == Material::Water ? static_cast<std::int64_t>(c.state_a_value()) : 0;
                    return std::min(face, (std::max<std::int64_t>(0, state.maximum - held) << WaveFlowParameters::kFluxShift) +
                                          std::min(std::max<std::int64_t>(0, onward), held << WaveFlowParameters::kFluxShift));
                };
                std::int64_t credit = 0;
                if (right_open && wave.flux[i] > 0) {
                    // Receiver to the right; its onward face is its own right face.
                    if (lx + 1 < size) credit += passable(&chunk, i + 1U, wave.flux[i], wave.flux[i + 1U]);
                    else credit += passable(right, row, wave.flux[i], right->wave->flux[row]);
                }
                if (left_flux < 0) {
                    // Receiver to the left; its onward face is its own left face (leftward = negative).
                    if (lx > 1) credit += passable(&chunk, i - 1U, -left_flux, -static_cast<std::int64_t>(wave.flux[i - 2U]));
                    else if (lx == 1) credit += passable(&chunk, i - 1U, -left_flux,
                        left != nullptr && left->wave->included(size - 1, ly) ? -static_cast<std::int64_t>(left->wave->flux[row + stride - 1U]) : 0);
                    else credit += passable(left, row + stride - 1U, -left_flux, -static_cast<std::int64_t>(left->wave->flux[row + stride - 2U]));
                }
                const auto room = ((std::max<std::int64_t>(0, state.maximum - mass) + compress) << WaveFlowParameters::kFluxShift) +
                                  ((std::min(out, credit) * donor) >> 16);
                wave.rscale[i] = in <= room ? WaveChunk::kScaleOne : static_cast<std::uint32_t>((room << 16) / in);
            }
        }
    }
}

// DISCHARGE-005 drain slot. Walks at most `slot` cells along the receiver's
// row, beyond the receiver, in the pour direction. Reads only start-of-round
// meta written by the column pass (no cell of this flux pass), so every face
// sees the same answer whatever the task order. A missing, paused or excluded
// neighbour counts as a wall: unknown space never earns outward speed.
bool World::wave_hybrid_slot_confined(const Chunk& receiver, std::int32_t x, std::int32_t ly,
                                      bool rightward) const noexcept {
    const auto size = config_.chunk_size;
    const auto row = static_cast<std::size_t>(ly) * static_cast<std::size_t>(size);
    const Chunk* owner = &receiver;
    const int step = rightward ? 1 : -1;
    for (std::int32_t k = 0; k < config_.wave_flow.hybrid.slot; ++k) {
        x += step;
        if (x < 0) { owner = owner->wave->left; x = size - 1; }
        else if (x == size) { owner = owner->wave->right; x = 0; }
        if (owner == nullptr || !owner->wave->solve || !owner->wave->included(x, ly)) return true;
        const auto meta = owner->wave->meta[row + static_cast<std::size_t>(x)];
        if ((meta & WaveChunk::kSolid) != 0U) return true;
        if ((meta & WaveChunk::kWet) != 0U && (meta >> WaveChunk::kDepthShift) != WaveChunk::kFalling) return true;
    }
    return false;
}

// The hybrid apply of one row: scaled transfers, and the horizontal velocity
// of unsupported Water as the mass-weighted mean of what stays and arrives.
void World::wave_apply_hybrid_row(Chunk& chunk, std::uint8_t half_index, std::int32_t ly,
                                  std::int32_t begin_x, std::int32_t end_x, std::int64_t origin_x, std::int64_t y,
                                  std::uint32_t round, std::int64_t* through) noexcept {
    auto& state = *wave_;
    auto& wave = *chunk.wave;
    auto& half = wave.half[half_index];
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    const auto row = static_cast<std::size_t>(ly) * stride;
    const auto* left = wave.left;
    const auto* right = wave.right;
    std::int32_t incoming = 0, incoming_v = 0;
    const auto first = row + static_cast<std::size_t>(begin_x);
    if (begin_x > wave.left_x(ly)) {
        const auto f = wave.flux[first - 1U];
        incoming = wave_transfer(wave_scaled(f, f > 0 ? std::min(wave.scale[first - 1U], wave.rscale[first])
                                                      : std::min(wave.scale[first], wave.rscale[first - 1U])), origin_x + begin_x - 1, y, round);
        incoming_v = wave.fv[first - 1U];
    } else if (begin_x == 0 && left != nullptr && left->wave->included(size - 1, ly)) {
        const auto f = left->wave->flux[row + stride - 1U];
        incoming = wave_transfer(wave_scaled(f, f > 0 ? std::min(left->wave->scale[row + stride - 1U], wave.rscale[first])
                                                      : std::min(wave.scale[first], left->wave->rscale[row + stride - 1U])), origin_x - 1, y, round);
        incoming_v = left->wave->fv[row + stride - 1U];
    }
    for (auto lx = begin_x; lx < end_x; ++lx) {
        const auto i = row + static_cast<std::size_t>(lx);
        const bool face_open = lx + 1 < wave.right_x(ly) ||
            (lx + 1 == size && right != nullptr && right->wave->included(0, ly));
        std::int32_t outgoing = 0;
        if (face_open && wave.flux[i] != 0) {
            const auto f = wave.flux[i];
            const auto& far = lx + 1 < size ? wave : *right->wave;
            const auto k = lx + 1 < size ? i + 1U : row;
            const auto factor = f > 0 ? std::min(wave.scale[i], far.rscale[k]) : std::min(far.scale[k], wave.rscale[i]);
            outgoing = wave_transfer(wave_scaled(f, factor), origin_x + lx, y, round);
        }
        if (through != nullptr) through[(lx - (half_index == 0U ? 0 : size / 2)) & 63] += std::abs(outgoing);
        const auto outgoing_v = static_cast<std::int32_t>(wave.fv[i]);
        const auto delta = incoming - outgoing;
        if (incoming != 0 || outgoing != 0) {
            const auto first_x = half_index == 0U ? 0 : size / 2;
            wave.settled[half_index].fixed &= ~(std::uint64_t{1} << ((lx - first_x) & 63));
            auto& cell = chunk.cells[i];
            const auto before = cell.material_value() == Material::Water ? static_cast<std::int32_t>(cell.state_a_value()) : 0;
            const auto after = before + delta;
            const auto meta = wave.meta[i];
            const bool resting = (meta & WaveChunk::kWet) != 0U && (meta >> WaveChunk::kDepthShift) != WaveChunk::kFalling;
            if (resting || after <= 0) {
                wave.vx[i] = 0;
            } else {
                const auto kept = static_cast<std::int64_t>(before - std::max(0, -incoming) - std::max(0, outgoing));
                const auto momentum = static_cast<std::int64_t>(wave.vx[i]) * kept +
                    (incoming > 0 ? static_cast<std::int64_t>(incoming) * incoming_v : 0) +
                    (outgoing < 0 ? static_cast<std::int64_t>(-outgoing) * outgoing_v : 0);
                wave.vx[i] = static_cast<std::int16_t>(std::clamp<std::int64_t>(momentum / after, -1024, 1024));
            }
            if (delta != 0) {
                wave_write_mass(chunk, i, before, after, half);
                half.touch(lx, ly);
                half.peak = std::max(half.peak, std::max(std::abs(incoming), std::abs(outgoing)));
                half.moved += static_cast<std::uint64_t>(std::abs(delta));
            }
        }
        incoming = outgoing;
        incoming_v = outgoing_v;
    }
    if (state.time_tasks && end_x == size)
        half.work.boundary_transfers += static_cast<std::uint64_t>(std::abs(incoming));
}

bool World::set_wave_interests(std::span<const RectI64> interests) {
    if (wave_ == nullptr || tick_in_progress_ || interests.size() > kMaximumWaveInterests) return false;
    for (const auto& r : interests)
        if (r.width < 0 || r.height < 0 ||
            r.x > std::numeric_limits<std::int64_t>::max() - r.width ||
            r.y > std::numeric_limits<std::int64_t>::max() - r.height) return false;
    wave_interests_.assign(interests.begin(), interests.end());
    return true;
}

int World::wave_tier(std::int64_t x, std::int64_t y) const noexcept {
    if (wave_ == nullptr) return -1;
    const auto* chunk = find_chunk(address(x, y).chunk);
    if (chunk == nullptr || !chunk->wave->wanted || !chunk->wave->liquid) return -1;
    return chunk->wave->tier;
}

// The chunk columns that hold a body cell, in order.
void World::list_body_columns() {
    auto& state = *wave_;
    state.body_columns.clear();
    if (!transient_obstacles_->occupied_indices.empty()) {
        const auto& mask = transient_obstacles_->region;
        const auto width = static_cast<std::size_t>(mask.width);
        for (const auto index : transient_obstacles_->occupied_indices) {
            const auto column = address(mask.x + static_cast<std::int64_t>(index % width), mask.y).chunk.x;
            if (state.body_columns.empty() || state.body_columns.back() != column) state.body_columns.push_back(column);
        }
        std::sort(state.body_columns.begin(), state.body_columns.end());
        state.body_columns.erase(std::unique(state.body_columns.begin(), state.body_columns.end()), state.body_columns.end());
    }
}

// Give every stretch of live Water its law for this tick. A stretch is an unbroken run
// of chunks in one column that are active or beside one that is, so falling Water never
// meets a seam. Chunks that the tick will skip as dry or still take part: what is
// skipped is derived, and a restored World skips less.
void World::choose_wave_tiers() {
    auto& state = *wave_;
    list_body_columns();
    auto& live = state.live;
    live.clear();
    for (const auto& [coord, chunk] : chunks_) if (chunk->wave->wanted) live.push_back({coord, chunk.get()});
    std::sort(live.begin(), live.end(), [](const WaveState::Entry& a, const WaveState::Entry& b) {
        return a.coord.x != b.coord.x ? a.coord.x < b.coord.x : a.coord.y < b.coord.y;
    });
    const auto& tune = config_.wave_flow;
    const auto size = static_cast<std::int64_t>(config_.chunk_size);
    using Stretch = WaveState::Stretch;
    auto& stretches = state.stretches;
    stretches.clear();
    for (std::size_t first = 0; first < live.size();) {
        auto last = first + 1U;
        while (last < live.size() && live[last].coord.x == live[first].coord.x &&
               live[last].coord.y == live[last - 1U].coord.y + 1) ++last;
        const auto x0 = live[first].coord.x * size, x1 = x0 + size;
        const auto y0 = live[first].coord.y * size, y1 = (live[last - 1U].coord.y + 1) * size;
        bool reason = std::binary_search(state.body_columns.begin(), state.body_columns.end(), live[first].coord.x);
        std::uint8_t before = 2;
        std::int64_t flow = 0;
        std::uint64_t held = 0;
        for (auto at = first; at < last; ++at) {
            const auto& wave = *live[at].chunk->wave;
            reason = reason || wave.reason;
            before = std::min(before, wave.tier);
            flow = std::max(flow, wave.flow);
            held = std::max(held, wave.held);
        }
        if (reason) held = tick_index_ + static_cast<std::uint64_t>(tune.lod_hold);
        auto gap = wave_interests_.empty() ? std::int64_t{0} : std::numeric_limits<std::int64_t>::max();
        for (const auto& r : wave_interests_) {
            const auto apart = [](std::int64_t a0, std::int64_t a1, std::int64_t b0, std::int64_t b1) -> std::int64_t {
                // A distant camera may be across the entire signed coordinate range.
                const auto start = std::max(a0, b0), end = std::min(a1, b1);
                if (start <= end) return 0;
                const auto distance = static_cast<std::uint64_t>(start) - static_cast<std::uint64_t>(end);
                return static_cast<std::int64_t>(std::min<std::uint64_t>(distance, 65536U + 8192U + 1U));
            };
            gap = std::min(gap, std::max(apart(x0, x1, r.x, r.x + r.width), apart(y0, y1, r.y, r.y + r.height)));
        }
        const auto near = static_cast<std::int64_t>(tune.lod_near) + (before == 0U ? tune.lod_band : 0);
        const auto far = static_cast<std::int64_t>(tune.lod_far) + (before <= 1U ? tune.lod_band : 0);
        std::uint8_t tier = gap <= near ? 0 : gap <= far ? 1 : 2;
        if (tier == 2U && tune.lod_lively != 0 && flow > tune.lod_lively) tier = 1;
        if (reason || held > tick_index_) tier = 0;
        for (auto at = first; at < last; ++at) {
            auto& wave = *live[at].chunk->wave;
            // A strong distant wave still takes the coarse cadence. Keep far
            // damping so its own motion cannot prevent settling indefinitely.
            wave.beyond_far = gap > far;
            wave.held = held;
            wave.reason = false;
        }
        stretches.push_back({first, last, tier, before});
        first = last;
    }
    // Near and far never touch: between them a stretch is at least coarse. Stretches are
    // in order of column, so each looks back at the column before and is looked back at.
    const auto touches = [&](const Stretch& a, const Stretch& b) {
        return live[a.first].coord.x + 1 == live[b.first].coord.x &&
               live[a.first].coord.y <= live[b.last - 1U].coord.y && live[b.first].coord.y <= live[a.last - 1U].coord.y;
    };
    for (std::size_t b = 0; b < stretches.size(); ++b)
        for (auto a = b; a-- > 0U && live[stretches[a].first].coord.x + 1 >= live[stretches[b].first].coord.x;) {
            if (!touches(stretches[a], stretches[b])) continue;
            if (stretches[a].tier == 0U && stretches[b].tier == 2U) stretches[b].tier = 1;
            if (stretches[b].tier == 0U && stretches[a].tier == 2U) stretches[a].tier = 1;
        }
    auto& counts = state.diagnostics;
    counts.last_tier_chunks = {};
    for (const auto& stretch : stretches) {
        const auto chunks = static_cast<std::uint32_t>(stretch.last - stretch.first);
        counts.last_tier_chunks[stretch.tier] += chunks;
        if (stretch.tier < stretch.before) counts.tier_promotions += chunks;
        if (stretch.tier > stretch.before) counts.tier_demotions += chunks;
        for (auto at = stretch.first; at < stretch.last; ++at) {
            auto& wave = *live[at].chunk->wave;
            if (wave.tier != stretch.tier) { wave.settled = {}; wave.still = 0; }
            wave.tier = stretch.tier;
        }
    }
}

// Exact rest. A solve reads only cells, retained flux, bodies and which
// neighbours are solved. If none of those changed since a solve that itself
// changed nothing and left every flux at zero, solving again is the identity.
// Whole chunk columns are rested, and only between columns that are equally
// still: a moving neighbour two columns away cannot cross a chunk in one tick.
// A neighbour left out as dry air is no change, for air holds nothing a still chunk reads.
// The chunk below is one: whether it is solved decides if its top row counts as a floor.
// Rested chunks keep counting towards sleep exactly as solved ones do, so the
// authoritative state, its hash and every later wake match the full solve.
bool World::rest_wave_columns() {
    auto& state = *wave_;
    const auto& tune = config_.wave_flow;
    // Gas pockets add an input this certificate does not track, and the hybrid
    // without spill reports no falling cells to rule its velocities out. Its drain slot
    // looks further sideways than one tick's flow, and with a wake peak of zero nothing
    // ever counts towards sleep.
    const bool usable = !state.full_solve && !config_.bulk_pressure_pockets && tune.wake_peak > 0 &&
        (tune.hybrid.enabled == 0 || tune.spill.enabled) &&
        config_.chunk_size >= 16 * std::max(1, static_cast<int>(tune.substeps)) + (tune.hybrid.enabled != 0 ? tune.hybrid.slot : 0);
    if (usable && tune.lod == 0) list_body_columns(); // distance detail listed them already
    for (const auto& entry : state.sorted) {
        auto& wave = *entry.chunk->wave;
        std::uint8_t neighbourhood = 0, bit = 1;
        for (std::int64_t dy = -1; dy <= 1; ++dy)
            for (std::int64_t dx = -1; dx <= 1; ++dx) {
                if (dx == 0 && dy == 0) continue;
                const auto* other = find_chunk({entry.coord.x + dx, entry.coord.y + dy});
                if (other != nullptr && other->wave->wanted) neighbourhood = static_cast<std::uint8_t>(neighbourhood | bit);
                bit = static_cast<std::uint8_t>(bit << 1U);
            }
        const auto* below = find_chunk({entry.coord.x, entry.coord.y + 1});
        const bool bodies = !transient_obstacles_->occupied_indices.empty();
        const auto& mask = transient_obstacles_->region;
        std::array<std::int64_t, 16> bounds{wave.min_x, wave.min_y, wave.max_x, wave.max_y,
            wave.row_min[0], wave.row_min[1], wave.row_max[0], wave.row_max[1],
            // With no body anywhere a solve certifies dry columns that it could not before.
            (wave.split_rows ? 1 : 0) + (wave.paused_east[0] ? 2 : 0) + (wave.paused_east[1] ? 4 : 0) +
                (bodies ? 8 : 0) + (below != nullptr && below->wave->solve ? 16 : 0),
            selected_core_region_ ? selected_core_region_->max_x : -1, state.film, tune.substeps,
            bodies ? mask.x : 0, bodies ? mask.y : 0, bodies ? mask.width : 0, bodies ? mask.height : 0};
        if (!usable || wave.woken || neighbourhood != wave.neighbourhood || bounds != wave.still_bounds) wave.still = 0;
        wave.neighbourhood = neighbourhood;
        wave.still_bounds = bounds;
    }
    if (!usable) return false;
    const auto column_end = [&](std::size_t from) {
        auto to = from;
        while (to < state.sorted.size() && state.sorted[to].coord.x == state.sorted[from].coord.x) ++to;
        return to;
    };
    const auto is_still = [&](std::size_t from, std::size_t to) {
        for (auto at = from; at < to; ++at) if (state.sorted[at].chunk->wave->still < 2U) return false;
        return !std::binary_search(state.body_columns.begin(), state.body_columns.end(), state.sorted[from].coord.x);
    };
    std::size_t kept = 0;
    bool rested = false, previous_still = true;
    std::int64_t previous_x = 0;
    for (std::size_t first = 0; first < state.sorted.size();) {
        const auto last = column_end(first);
        const auto x = state.sorted[first].coord.x;
        const bool still = is_still(first, last);
        const bool west = first == 0 || previous_x != x - 1 || previous_still;
        const bool east = last == state.sorted.size() || state.sorted[last].coord.x != x + 1 || is_still(last, column_end(last));
        for (auto at = first; at < last; ++at) {
            const auto entry = state.sorted[at];
            if (!(still && west && east)) { state.sorted[kept++] = entry; continue; }
            auto& wave = *entry.chunk->wave;
#if defined(CYBERSAND_WAVE_VERIFY_REST)
            wave.rest_claim = true;
            state.sorted[kept++] = entry;
            continue;
#endif
            wave.solve = false;
            if (state.awake[wave.tier] && wave.quiet < static_cast<std::uint32_t>(tune.sleep_after)) ++wave.quiet;
            rested = true;
        }
        previous_still = still;
        previous_x = x;
        first = last;
    }
    state.sorted.resize(kept);
    return rested;
}

void World::advance_wave_flow(TickStats& stats) {
    using Clock = std::chrono::steady_clock;
    const auto elapsed = [](Clock::time_point from) {
        return static_cast<std::uint64_t>(
            std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now() - from).count());
    };
    auto& state = *wave_;
    auto& diagnostics = state.diagnostics;
    ++diagnostics.ticks;
    auto started = Clock::now();
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);

    state.film = liquid_surface_adhesion_enabled_ ? config_.water_experiment_policy.film() >> config_.wave_flow.adhesion_shift : 0;
    const auto included_chunk = [&](ChunkCoord coord, WaveChunk& wave) {
        wave.min_x = wave.min_y = 0;
        wave.max_x = wave.max_y = size;
        wave.split_rows = false;
        if (!selected_core_region_) return true;
        const auto ox = coord.x * size, oy = coord.y * size;
        const auto first = scheduler_geometry_.core_for_cell(ox, oy);
        const auto last = scheduler_geometry_.core_for_cell(ox + size - 1, oy + size - 1);
        if (has_simulation_regions()) {
            const auto& mask = interest_masks_->selected;
            wave.min_x = wave.min_y = size;
            wave.max_x = wave.max_y = 0;
            for (int band = 0; band != 2; ++band) {
                const auto y = first.y + band;
                const bool west = mask.contains(first.x, y);
                const bool east = mask.contains(first.x + 1, y);
                wave.paused_east[band] = !mask.contains(first.x + 2, y);
                wave.row_min[band] = west ? 0 : east ? 64 : size;
                wave.row_max[band] = east ? size : west ? 64 : 0;
                if (!west && !east) continue;
                wave.min_x = std::min(wave.min_x, wave.row_min[band]);
                wave.max_x = std::max(wave.max_x, wave.row_max[band]);
                wave.min_y = std::min(wave.min_y, band * 64);
                wave.max_y = (band + 1) * 64;
            }
            wave.split_rows = wave.max_y - wave.min_y == size &&
                (wave.row_min[0] != wave.row_min[1] || wave.row_max[0] != wave.row_max[1] ||
                 wave.paused_east[0] != wave.paused_east[1]);
            return wave.max_y > 0;
        }
        const auto& region = *selected_core_region_;
        if (last.x < region.min_x || first.x > region.max_x ||
            last.y < region.min_y || first.y > region.max_y) {
            wave.max_x = wave.max_y = 0;
            return false;
        }
        const auto core = config_.scheduling_core_size;
        if (first.x < region.min_x)
            wave.min_x = static_cast<std::int32_t>((region.min_x - first.x) * core - positive_mod(ox, core));
        if (first.y < region.min_y)
            wave.min_y = static_cast<std::int32_t>((region.min_y - first.y) * core - positive_mod(oy, core));
        if (last.x > region.max_x)
            wave.max_x = static_cast<std::int32_t>((region.max_x - first.x + 1) * core - positive_mod(ox, core));
        if (last.y > region.max_y)
            wave.max_y = static_cast<std::int32_t>((region.max_y - first.y + 1) * core - positive_mod(oy, core));
        return true;
    };

    // A chunk is active while its Water moved recently or an owner edit, kernel
    // write or body mask touched it. Active chunks and their eight neighbours
    // are solved, so motion can always enter a neighbour in the same tick.
    state.grow.clear();
    for (const auto& [coord, chunk] : chunks_) {
        auto& wave = *chunk->wave;
        wave.active = included_chunk(coord, wave) &&
            (wave.woken || wave.quiet < static_cast<std::uint32_t>(config_.wave_flow.sleep_after));
        wave.solve = false;
        if (!wave.active || chunk->non_empty_cell_count == 0U) continue;
        // Liquid on an edge row or column needs a resident destination. Workers
        // never allocate, so the owner admits the neighbour here.
        const auto* cells = chunk->cells.data();
        bool edge[4] = {false, false, false, false}; // left, right, up, down
        const ChunkCoord wanted[4] = {{coord.x - 1, coord.y}, {coord.x + 1, coord.y}, {coord.x, coord.y - 1}, {coord.x, coord.y + 1}};
        bool missing[4];
        for (std::size_t k = 0; k < 4U; ++k) missing[k] = find_chunk(wanted[k]) == nullptr;
        if (!missing[0] && !missing[1] && !missing[2] && !missing[3]) continue;
        for (std::int32_t k = 0; k < size; ++k) {
            const auto step = static_cast<std::size_t>(k);
            const auto may_enter = [&](int dx, int dy) {
                return !has_simulation_regions() || simulation_includes_cell(coord.x * size + dx, coord.y * size + dy);
            };
            edge[0] = edge[0] || (missing[0] && wave.included(0, k) && cells[step * stride].material_value() == Material::Water && may_enter(-1, k));
            edge[1] = edge[1] || (missing[1] && wave.included(size - 1, k) && cells[step * stride + stride - 1U].material_value() == Material::Water && may_enter(size, k));
            edge[2] = edge[2] || (missing[2] && wave.included(k, 0) && cells[step].material_value() == Material::Water && may_enter(k, -1));
            edge[3] = edge[3] || (missing[3] && wave.included(k, size - 1) && cells[(stride - 1U) * stride + step].material_value() == Material::Water && may_enter(k, size));
        }
        for (std::size_t k = 0; k < 4U; ++k) {
            if (!edge[k]) continue;
            if (!wave_chunk_coordinate_fits(wanted[k], size)) { ++diagnostics.boundary_refusals; continue; }
            // Do not allocate offscreen recipients for paused work.
            if (selected_core_region_ && !has_simulation_regions()) {
                const auto x = coord.x * size + (k == 0U ? -1 : k == 1U ? size : wave.min_x);
                const auto y = coord.y * size + (k == 2U ? -1 : k == 3U ? size : wave.min_y);
                const auto at = scheduler_geometry_.core_for_cell(x, y);
                const auto& region = *selected_core_region_;
                if (at.x < region.min_x || at.x > region.max_x || at.y < region.min_y || at.y > region.max_y) continue;
            }
            state.grow.push_back(wanted[k]);
        }
    }
    std::sort(state.grow.begin(), state.grow.end());
    state.grow.erase(std::unique(state.grow.begin(), state.grow.end()), state.grow.end());
    for (const auto coord : state.grow) {
        // Capacity is an explicit outcome: an unadmitted neighbour stays a wall.
        if (chunks_.size() >= config_.maximum_chunk_count) { ++diagnostics.capacity_refusals; continue; }
        auto& created = ensure_chunk(coord);
        created.wave->active = included_chunk(coord, *created.wave);
    }

    state.sorted.clear();
    for (const auto& [coord, chunk] : chunks_) {
        auto& wave = *chunk->wave;
        if (!included_chunk(coord, wave)) { wave.solve = wave.wanted = false; wave.still = 0; continue; }
        bool solve = wave.active;
        for (std::int64_t dy = -1; dy <= 1 && !solve; ++dy)
            for (std::int64_t dx = -1; dx <= 1 && !solve; ++dx) {
                const auto* other = find_chunk({coord.x + dx, coord.y + dy});
                solve = other != nullptr && other->wave->active;
            }
        wave.solve = wave.wanted = solve;
        if (!solve) wave.still = 0;
    }
    if (config_.wave_flow.lod != 0) choose_wave_tiers();
    // Coarse Water takes every second round of the World's count, far Water fewer still.
    const auto takes = [&](std::uint32_t tier, std::uint32_t round) {
        return tier == 0U || round % (tier == 1U ? 2U : 2U * static_cast<std::uint32_t>(config_.wave_flow.lod_far_period)) == 0U;
    };
    auto& awake = state.awake;
    awake = {true, false, false};
    for (std::uint32_t n = 1; n <= config_.wave_flow.substeps; ++n)
        for (std::uint32_t tier = 1; tier < 3U; ++tier) awake[tier] = awake[tier] || takes(tier, state.round + n);
    // What falls through dry air wakes every chunk it crosses. Without Water in a
    // chunk or beside it, a solve would only age it: do just that.
    auto& skipped = state.skipped; skipped.clear();
    const auto holds_liquid = [&](const Chunk* chunk) {
        if (chunk == nullptr || chunk->non_empty_cell_count == 0U) return false;
        auto& wave = *chunk->wave;
        // A chunk that was wet is looked at whole now and then; a dry one where it was written.
        const bool whole = wave.liquid && (tick_index_ + static_cast<std::uint64_t>(chunk->coordinate.x * 7 + chunk->coordinate.y)) % 32U == 0U;
        if (whole || (!wave.liquid && wave.new_min_x <= wave.new_max_x)) {
            const auto x0 = whole ? 0 : std::max(wave.new_min_x, 0), x1 = whole ? size - 1 : std::min(wave.new_max_x, size - 1);
            const auto y0 = whole ? 0 : std::max(wave.new_min_y, 0), y1 = whole ? size - 1 : std::min(wave.new_max_y, size - 1);
            wave.liquid = false;
            for (auto y = y0; y <= y1 && !wave.liquid; ++y) {
                const auto* row = chunk->cells.data() + static_cast<std::size_t>(y) * stride;
                wave.liquid = std::any_of(row + x0, row + x1 + 1, [](const auto& cell) { return cell.material_value() == Material::Water; });
            }
        }
        wave.new_min_x = wave.new_min_y = 1 << 20; wave.new_max_x = wave.new_max_y = -1;
        return wave.liquid;
    };
    for (const auto& [coord, chunk] : chunks_) {
        auto& wave = *chunk->wave;
        wave.stirs = wave.active && (holds_liquid(chunk.get()) || wave.border || !wave.dry_settled);
    }
    for (const auto& [coord, chunk] : chunks_) {
        auto& wave = *chunk->wave;
        if (!wave.solve) continue;
        bool wet = false, stirred = false;
        for (std::int64_t dy = -1; dy <= 1 && !(wet && stirred); ++dy)
            for (std::int64_t dx = -1; dx <= 1 && !(wet && stirred); ++dx) {
                const auto* other = find_chunk({coord.x + dx, coord.y + dy});
                if (other == nullptr) continue;
                wet = wet || holds_liquid(other); stirred = stirred || other->wave->stirs;
            }
        if (stirred && (wet || !wave.dry_settled)) {
            wave.dry_settled = !wet;
            state.sorted.push_back({coord, chunk.get()});
            continue;
        }
#if defined(CYBERSAND_WAVE_VERIFY_DRY_SKIP)
        if (!wet) for (std::size_t at = 0; at < chunk->cells.size(); ++at)
            if (chunk->cells[at].material_value() == Material::Water || wave.flux[at] != 0) std::terminate();
#endif
        skipped.push_back(&wave);
        wave.woken = false;
        if (awake[wave.tier] && wave.quiet < static_cast<std::uint32_t>(config_.wave_flow.sleep_after)) ++wave.quiet;
    }
    for (auto* wave : skipped) { wave->solve = false; wave->border = false; wave->still = 0; }
    for (const auto& entry : state.sorted) entry.chunk->wave->border = false;
    std::sort(state.sorted.begin(), state.sorted.end(), [](const WaveState::Entry& a, const WaveState::Entry& b) {
        return a.coord.x != b.coord.x ? a.coord.x < b.coord.x : a.coord.y < b.coord.y;
    });
    const bool rested = rest_wave_columns();
    if (state.time_tasks) diagnostics.wake_rest_ns += elapsed(started);
    state.tasks.clear();
    std::size_t tallest = 0;
    for (std::size_t first = 0; first < state.sorted.size();) {
        auto count = std::size_t{1};
        while (first + count < state.sorted.size() &&
               state.sorted[first + count].coord.x == state.sorted[first].coord.x &&
               state.sorted[first + count].coord.y == state.sorted[first + count - 1U].coord.y + 1)
            ++count;
        if (count > static_cast<std::size_t>(std::numeric_limits<std::int32_t>::max() / size))
            throw std::length_error("wave_flow column exceeds its bounded scratch index range");
        if (!awake[state.sorted[first].chunk->wave->tier]) { first += count; continue; }
        state.tasks.push_back({static_cast<std::uint32_t>(first), static_cast<std::uint32_t>(count), 0U});
        state.tasks.push_back({static_cast<std::uint32_t>(first), static_cast<std::uint32_t>(count), 1U});
        tallest = std::max(tallest, count);
        first += count;
    }
    std::uint32_t hushed = 0;
    for (const auto& entry : state.sorted) {
        auto& wave = *entry.chunk->wave;
        const auto solved = [this](ChunkCoord coord) -> Chunk* {
            auto* chunk = find_chunk(coord);
            return chunk != nullptr && chunk->wave->solve ? chunk : nullptr;
        };
        wave.left = solved({entry.coord.x - 1, entry.coord.y});
        wave.right = solved({entry.coord.x + 1, entry.coord.y});
        wave.above = find_chunk({entry.coord.x, entry.coord.y - 1});
        wave.below = find_chunk({entry.coord.x, entry.coord.y + 1});
        wave.right_paused = false;
        if (has_simulation_regions()) {
            wave.right_paused = wave.paused_east[wave.min_y / 64];
        } else if (selected_core_region_) {
            const auto right_core = scheduler_geometry_.core_for_cell((entry.coord.x + 1) * size, entry.coord.y * size);
            wave.right_paused = right_core.x > selected_core_region_->max_x;
        }
        wave.half = {};
        wave.deep_rise = state.maximum; // both halves read it; only the owner writes it
        wave.hushed = false;
        if (config_.wave_flow.rest_ripple != 0) {
            std::uint64_t latest = 0;
            for (std::int64_t dy = -1; dy <= 1; ++dy)
                for (std::int64_t dx = -1; dx <= 1; ++dx)
                    if (const auto* other = find_chunk({entry.coord.x + dx, entry.coord.y + dy}); other != nullptr)
                        latest = std::max(latest, other->wave->lively);
            wave.hushed = tick_index_ > latest + static_cast<std::uint64_t>(config_.wave_flow.rest_ripple_ticks);
        }
        wave.hushed = wave.hushed || (wave.tier != 0U && wave.beyond_far);
        hushed += wave.hushed ? 1U : 0U;
    }
    diagnostics.last_hushed_chunks = hushed;
    diagnostics.last_column_flow = 0;
    // Slots in order of x; a task's neighbours are the slots one half to either side.
    state.slots.clear();
    state.beside.clear();
    std::int64_t last_half = 0;
    for (const auto& task : state.tasks) {
        const auto half = state.sorted[task.first].coord.x * 2 + task.half;
        std::uint32_t slot = 0;
        // Tasks come as pairs of halves for each group of a chunk column.
        if (!state.beside.empty() && half <= last_half) slot = static_cast<std::uint32_t>(state.beside.size() - static_cast<std::size_t>(last_half - half) - 1U);
        else {
            const bool joined = !state.beside.empty() && half == last_half + 1;
            slot = static_cast<std::uint32_t>(state.beside.size());
            if (joined) state.beside.back()[1] = slot;
            state.beside.push_back({joined ? slot - 1U : WaveState::kNone, WaveState::kNone});
            last_half = half;
        }
        state.slots.push_back(slot);
    }
    if (const auto wanted = state.beside.size() * 4U * config_.wave_flow.substeps; wanted > state.pending_size) {
        state.pending = std::make_unique<std::atomic<std::uint32_t>[]>(wanted);
        state.pending_size = wanted;
    }
    if (const auto wanted = state.tasks.size() * 4U * config_.wave_flow.substeps; wanted > state.claimed_size) {
        state.claimed = std::make_unique<std::atomic<std::uint8_t>[]>(wanted);
        state.claimed_size = wanted;
    }
    state.first_open.store(0U, std::memory_order_relaxed);
    // Scratch grows only when the tallest solved column grows.
    if (state.scratch.size() < state.tasks.size()) state.scratch.resize(state.tasks.size());
    const auto rows = tallest * stride;
    for (std::size_t index = 0; index < state.tasks.size(); ++index) {
        auto& scratch = state.scratch[index];
        if (scratch.mass.size() < rows) {
            scratch.mass.resize(rows);
            scratch.weight.resize(rows);
            scratch.flags.resize(rows);
            scratch.inside.resize(rows);
            scratch.events.resize(rows + 1U);
            scratch.uneven.resize(rows);
            scratch.solids.resize(rows);
            scratch.lazy.resize(rows);
            if (size > 128) scratch.prior.resize(stride / 2U + 2U);
            scratch.clusters.resize(WaveState::kSweepColumns * WaveState::kClusters);
            scratch.segments.resize(WaveState::kSweepColumns * WaveState::kSegments);
            if (config_.wave_flow.hybrid.enabled != 0) {
                scratch.hvx.resize(rows);
                scratch.hvy.resize(rows);
            }
        }
    }
    // Hybrid release: decided once per tick by the owner, never by a worker.
    const auto& spill = config_.wave_flow.spill;
    const bool hybrid = spill.enabled && config_.ballistic_water.enabled && spill.launch_budget > 0;
    // At least one free parcel slot opens the release; the per-tick budget is
    // clamped to the free slots when the launches run. A full pool is counted.
    const bool room = ballistic_parcels_.size() < config_.ballistic_water.capacity;
    if (hybrid && !state.launch_backoff && !room) ++diagnostics.launch_capacity_skips;
    state.launch = hybrid && !state.launch_backoff && room;
    state.launch_backoff = false;
    if (hybrid)
        for (std::size_t index = 0; index < state.tasks.size(); ++index) {
            auto& scratch = state.scratch[index];
            if (scratch.launch.capacity() < WaveSpillConfig::kLaunchCandidatesPerTask)
                scratch.launch.reserve(WaveSpillConfig::kLaunchCandidatesPerTask);
            scratch.launch.clear();
            scratch.launch_overflow = 0;
        }
    if (config_.wave_flow.lod_crumb != 0)
        for (std::size_t index = 0; index < state.tasks.size(); ++index) {
            auto& crumbs = state.scratch[index].crumbs;
            if (crumbs.capacity() < WaveState::kCrumbs) crumbs.reserve(WaveState::kCrumbs);
            crumbs.clear();
        }
    state.mask_present = !transient_obstacles_->occupied_indices.empty();
    state.occupied_mask_bounds = {};
    if (state.mask_present) {
        const auto& mask = transient_obstacles_->region;
        const auto mask_width = static_cast<std::size_t>(mask.width);
        auto min_x = mask_width, min_y = static_cast<std::size_t>(mask.height);
        std::size_t max_x = 0, max_y = 0;
        auto& wave_column_first_row = transient_obstacles_->wave_column_first_row;
        auto& wave_column_last_row = transient_obstacles_->wave_column_last_row;
        const bool columns = wave_column_first_row.size() == mask_width && wave_column_last_row.size() == mask_width;
        const auto& occupied = transient_obstacles_->occupied_indices;
        if (columns && occupied.size() > mask_width) {
            std::fill(wave_column_first_row.begin(), wave_column_first_row.end(), std::numeric_limits<std::uint64_t>::max());
            std::fill(wave_column_last_row.begin(), wave_column_last_row.end(), 0U);
        } else if (columns) for (const auto index : occupied) {
            wave_column_first_row[index % mask_width] = std::numeric_limits<std::uint64_t>::max();
            wave_column_last_row[index % mask_width] = 0U;
        }
        // Bodies come as rows of neighbouring cells, so one division serves a whole run.
        for (std::size_t i = 0; i < occupied.size();) {
            const auto x = occupied[i] % mask_width, y = occupied[i] / mask_width;
            std::size_t count = 1;
            while (i + count < occupied.size() && x + count < mask_width && occupied[i + count] == occupied[i] + count) ++count;
            i += count;
            min_x = std::min(min_x, x); max_x = std::max(max_x, x + count - 1U);
            min_y = std::min(min_y, y); max_y = std::max(max_y, y);
            if (!columns) continue;
            auto* const first = wave_column_first_row.data() + x;
            auto* const last = wave_column_last_row.data() + x;
            for (std::size_t k = 0; k < count; ++k) first[k] = std::min<std::uint64_t>(first[k], y);
            for (std::size_t k = 0; k < count; ++k) last[k] = std::max<std::uint64_t>(last[k], static_cast<std::uint64_t>(y) + 1U);
        }
        // Entries were admitted by set_transient_obstacle from representable
        // global coordinates, even if the allocated region extends beyond an
        // int64 endpoint. Do not form the allocated region's endpoint here.
        state.occupied_mask_bounds = {
            mask.x + static_cast<std::int64_t>(min_x),
            mask.y + static_cast<std::int64_t>(min_y),
            static_cast<std::int64_t>(max_x - min_x + 1U),
            static_cast<std::int64_t>(max_y - min_y + 1U)};
    }
    diagnostics.prepare_nanoseconds += elapsed(started);
    diagnostics.last_falling_units = diagnostics.last_falling_cells = 0;
    diagnostics.last_tasks = static_cast<std::uint32_t>(state.tasks.size());
    diagnostics.last_solved_chunks = static_cast<std::uint32_t>(state.sorted.size());
    diagnostics.solved_chunks += state.sorted.size();
    if (state.tasks.empty()) {
        // The round phases the transfer dither and is hashed. Rested columns
        // still count as solved, so it advances as if they had been visited.
        // A far-only scene can have no due tasks this tick. Its next
        // due round must remain reachable even with no nearby activity.
        if (rested || !state.sorted.empty()) {
            state.round += static_cast<std::uint32_t>(config_.wave_flow.substeps);
            diagnostics.rounds += static_cast<std::uint64_t>(config_.wave_flow.substeps);
        }
        return;
    }

    using Pass = void (World::*)(std::size_t, const WaveStep&) noexcept;
    struct Stage { Pass pass; std::uint32_t kind; WaveStep step; };
    std::array<Stage, 4U * WaveFlowParameters::kMaximumSubsteps> stages;
    std::size_t stage_count = 0;
    const bool reconciles = config_.wave_flow.hybrid.enabled != 0;
    for (std::uint8_t substep = 0; substep < config_.wave_flow.substeps; ++substep) {
        ++state.round;
        const std::array<bool, 3> runs{true, takes(1U, state.round), takes(2U, state.round)};
        for (std::size_t tier = 0; tier < 3U; ++tier) state.column_pass[tier] += runs[tier] ? 1U : 0U;
        const WaveStep step{state.round, state.column_pass, substep + 1 == config_.wave_flow.substeps, runs};
        ++diagnostics.rounds;
        stages[stage_count++] = {&World::wave_column_task, 0U, step};
        stages[stage_count++] = {&World::wave_flux_task, 1U, step};
        if (reconciles) stages[stage_count++] = {&World::wave_reconcile_task, 2U, step};
        stages[stage_count++] = {&World::wave_apply_task, 3U, step};
    }
    const auto count = state.tasks.size();
    for (std::size_t index = 0; index < count; ++index) state.scratch[index].pass_ns = {};
    struct Dispatch {
        World* world;
        WaveState* state;
        const Stage* stages;
        std::size_t count, slots, stages_used;
        void run(std::size_t job) const noexcept {
            const auto& stage = stages[job / count];
            const auto index = job % count;
            const auto begin = Clock::now();
            (world->*stage.pass)(index, stage.step);
            state->scratch[index].pass_ns[stage.kind] += static_cast<std::uint64_t>(
                std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now() - begin).count());
        }
    } const dispatch{this, &state, stages.data(), count, state.beside.size(), stage_count};
    const auto solving = Clock::now();
    std::uint32_t participants = 1;
    // A drain slot can look past the strip beside a pour when strips are narrow.
    const bool chained = parallel_ != nullptr && parallel_->pool != nullptr && count >= 2U &&
        (config_.chunk_size >= 128 || config_.wave_flow.hybrid.slot == 0);
    if (chained) {
        const auto slots = state.beside.size();
        for (std::size_t stage = 0; stage < stage_count; ++stage)
            for (std::size_t slot = 0; slot < slots; ++slot) state.pending[stage * slots + slot].store(0U, std::memory_order_relaxed);
        for (std::size_t stage = 0; stage < stage_count; ++stage)
            for (const auto slot : state.slots) state.pending[stage * slots + slot].fetch_add(1U, std::memory_order_relaxed);
        for (std::size_t job = 0; job < stage_count * count; ++job) state.claimed[job].store(0U, std::memory_order_relaxed);
        // The pool hands out jobs in order. The worker given job n does not have to run
        // job n: it runs the earliest one that is ready and that nobody has taken. A job
        // depends only on earlier ones, so the earliest unfinished job is always either
        // running or ready, and as many jobs are run as were handed out.
        parallel_->pool->dispatch(stage_count * count, const_cast<Dispatch*>(&dispatch), +[](void* raw, std::size_t) noexcept {
            const auto& all = *static_cast<const Dispatch*>(raw);
            auto& state = *all.state;
            const auto ready = [&](std::size_t job) noexcept {
                const auto stage = job / all.count;
                if (stage == 0U) return true;
                const auto slot = state.slots[job % all.count];
                const auto* const before = state.pending.get() + (stage - 1U) * all.slots;
                const auto done = [before](std::uint32_t at) noexcept {
                    return at == WaveState::kNone || before[at].load(std::memory_order_acquire) == 0U;
                };
                return done(slot) && done(state.beside[slot][0]) && done(state.beside[slot][1]);
            };
            const auto jobs = all.stages_used * all.count;
            for (std::uint32_t turns = 0;; ++turns) {
                auto job = state.first_open.load(std::memory_order_relaxed);
                bool leading = true;
                // Look no further than the next pass over the same strips.
                for (const auto end = std::min(jobs, job + 2U * all.count); job < end; ++job) {
                    if (state.claimed[job].load(std::memory_order_relaxed) != 0U) {
                        if (leading) state.first_open.store(job + 1U, std::memory_order_relaxed); // a hint: every job below is taken
                        continue;
                    }
                    leading = false;
                    if (!ready(job)) continue;
                    if (state.claimed[job].exchange(1U, std::memory_order_acquire) != 0U) continue;
                    all.run(job);
                    state.pending[job / all.count * all.slots + state.slots[job % all.count]].fetch_sub(1U, std::memory_order_release);
                    return;
                }
                if (turns < 64U) detail::pause_briefly(); else std::this_thread::yield();
            }
        }, {.trial = true, .most = static_cast<std::uint32_t>(count)});
        participants = parallel_->pool->participating_workers();
    } else if (parallel_ != nullptr && parallel_->pool != nullptr && count >= 2U) {
        for (std::size_t stage = 0; stage < stage_count; ++stage) {
            struct Pass1 { const Dispatch* all; std::size_t first; } one{&dispatch, stage * count};
            parallel_->pool->dispatch(count, &one, +[](void* raw, std::size_t index) noexcept {
                const auto& pass = *static_cast<const Pass1*>(raw);
                pass.all->run(pass.first + index);
            });
            participants = std::max(participants, parallel_->pool->participating_workers());
        }
    } else for (std::size_t job = 0; job < stage_count * count; ++job) dispatch.run(job);
    diagnostics.maximum_participants = std::max(diagnostics.maximum_participants, participants);
    stats.worker_threads_observed = std::max(stats.worker_threads_observed, participants);
    diagnostics.tasks += stage_count * count;
    {
        // The passes overlap now: share the time the tick waited by the work each took.
        const auto waited = elapsed(solving);
        std::array<std::uint64_t, 4> total{}, longest{};
        for (std::size_t index = 0; index < count; ++index) {
            const auto& scratch = state.scratch[index];
            for (std::size_t kind = 0; kind < 4U; ++kind) {
                total[kind] += scratch.pass_ns[kind];
                longest[kind] = std::max(longest[kind], scratch.pass_ns[kind]);
            }
            if (state.time_tasks) diagnostics.columns_reused += scratch.reused;
        }
        const auto all = static_cast<double>(std::max<std::uint64_t>(1U, total[0] + total[1] + total[2] + total[3]));
        const auto share = [&](std::uint64_t part) { return static_cast<std::uint64_t>(static_cast<double>(waited) * static_cast<double>(part) / all); };
        diagnostics.column_nanoseconds += share(total[0]);
        diagnostics.flux_nanoseconds += share(total[1]);
        diagnostics.apply_nanoseconds += share(total[2] + total[3]);
        if (state.time_tasks) {
            diagnostics.column_job_max_ns += longest[0]; diagnostics.column_job_sum_ns += total[0];
            diagnostics.flux_job_max_ns += longest[1]; diagnostics.flux_job_sum_ns += total[1];
            diagnostics.apply_job_max_ns += longest[2] + longest[3]; diagnostics.apply_job_sum_ns += total[2] + total[3];
        }
    }

    // Owner-side reduction: activity, render dirtiness and occupancy.
    started = Clock::now();
    bool loaded_oil = false;
    std::uint64_t invalid = 0;
    std::int64_t population = 0;
    diagnostics.last_falling_units = diagnostics.last_falling_cells = 0;
    for (const auto& entry : state.sorted) {
        auto& chunk = *entry.chunk;
        auto& wave = *chunk.wave;
        if (!awake[wave.tier]) continue; // it took no round: nothing moved, and it grows no older
        std::int32_t peak = 0, delta = 0;
        std::int64_t flow = 0;
        std::uint32_t transitions = 0;
        bool pending_flux = false, still = true;
        WaveHalf bounds;
        for (const auto& half : wave.half) {
            flow = std::max(flow, half.flow);
            peak = std::max(peak, half.peak);
            delta += half.non_empty_delta;
            diagnostics.moved_units += half.moved;
            if (state.time_tasks) {
                diagnostics.column_rows += half.work.column_rows;
                diagnostics.deep_rows += half.work.deep_rows;
                diagnostics.deep_columns += half.work.deep_columns;
                diagnostics.internal_faces += half.work.internal_faces;
                diagnostics.boundary_faces += half.work.boundary_faces;
                diagnostics.boundary_transfers += half.work.boundary_transfers;
                diagnostics.body_columns += half.work.body_columns;
                diagnostics.body_presses += half.work.body_presses;
                diagnostics.pool_columns += half.work.pool_columns;
                diagnostics.pool_rows += half.work.pool_rows;
            }
            diagnostics.spill_units += half.spill_units;
            diagnostics.relief_units += half.relief_units;
            diagnostics.spill_faces += half.spill_faces;
            diagnostics.last_falling_units += half.falling_units;
            diagnostics.last_falling_cells += half.falling_cells;
            loaded_oil = loaded_oil || half.oil_last >= 0;
            invalid += half.invalid;
            transitions += half.transitions;
            if (half.transitions != 0U && pressure_ != nullptr) pressure_->bulk_gas_dirty = true;
            pending_flux = pending_flux || half.pending_flux;
            stats.moved_cells += half.changed;
            still = still && half.changed == 0U && half.falling_cells == 0U && half.spill_units == 0U &&
                    half.relief_units == 0U && half.oil_last < 0 && half.invalid == 0U;
            if (half.max_x >= half.min_x) { bounds.touch(half.min_x, half.min_y); bounds.touch(half.max_x, half.max_y); }
        }
        wave.woken = false;
        wave.flow = flow;
        if (config_.wave_flow.rest_ripple != 0 && flow > config_.wave_flow.rest_ripple) wave.lively = tick_index_;
        diagnostics.last_column_flow = std::max(diagnostics.last_column_flow, static_cast<std::uint64_t>(flow));
        if (transitions != 0U) wave.liquid = true; // Looked at again before long.
        if (pending_flux) wave.dry_settled = false;
        still = still && peak == 0 && !pending_flux && transitions == 0U && bounds.max_x < bounds.min_x;
#if defined(CYBERSAND_WAVE_VERIFY_REST)
        if (wave.rest_claim && !still) std::terminate();
        wave.rest_claim = false;
#endif
        wave.still = still ? static_cast<std::uint8_t>(std::min(wave.still + 1, 2)) : std::uint8_t{0};
        if (peak >= config_.wave_flow.wake_peak || pending_flux) wave.quiet = 0;
        else if (wave.quiet < static_cast<std::uint32_t>(config_.wave_flow.sleep_after)) ++wave.quiet;
        chunk.non_empty_cell_count = static_cast<std::size_t>(static_cast<std::int64_t>(chunk.non_empty_cell_count) + delta);
        population += delta;
        if (bounds.max_x < bounds.min_x) continue;
        // Bulk Water changes material without individual cell notifications.
        // Publish its changed footprint to strain only, after joining workers.
        if (object_shard_mutations_ && transitions != 0U)
            object_shard_mutations_->load_rect(entry.coord.x * size + bounds.min_x, entry.coord.y * size + bounds.min_y,
                entry.coord.x * size + bounds.max_x, entry.coord.y * size + bounds.max_y);
#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)
        invalidate_botanical_noops(entry.coord.x * size + bounds.min_x, entry.coord.y * size + bounds.min_y,
            entry.coord.x * size + bounds.max_x, entry.coord.y * size + bounds.max_y);
#endif
        chunk.changed_this_tick = true;
        if (!chunk.dirty) {
            chunk.dirty = true;
            chunk.dirty_min_x = bounds.min_x; chunk.dirty_max_x = bounds.max_x;
            chunk.dirty_min_y = bounds.min_y; chunk.dirty_max_y = bounds.max_y;
        } else {
            chunk.dirty_min_x = std::min(chunk.dirty_min_x, bounds.min_x);
            chunk.dirty_max_x = std::max(chunk.dirty_max_x, bounds.max_x);
            chunk.dirty_min_y = std::min(chunk.dirty_min_y, bounds.min_y);
            chunk.dirty_max_y = std::max(chunk.dirty_max_y, bounds.max_y);
        }
        // Other materials react to Water that arrived or left: keep the
        // touched activity blocks (and their border neighbours) scheduled.
        if (peak < config_.wave_flow.wake_peak && transitions == 0U) continue;
        const auto block = config_.activity_block_size;
        // One cell of margin: a neighbour of a changed cell may sit in the next block.
        const auto wake_min_x = std::max(bounds.min_x - 1, 0), wake_max_x = std::min(bounds.max_x + 1, size - 1);
        const auto wake_min_y = std::max(bounds.min_y - 1, 0), wake_max_y = std::min(bounds.max_y + 1, size - 1);
        for (auto by = wake_min_y / block; by <= wake_max_y / block; ++by)
            for (auto bx = wake_min_x / block; bx <= wake_max_x / block; ++bx) {
                auto& activity = chunk.activity_blocks[static_cast<std::size_t>(by) *
                    static_cast<std::size_t>(chunk.activity_blocks_per_axis) + static_cast<std::size_t>(bx)];
                activity.active = true;
                activity.changed_this_tick = true;
                activity.quiet_ticks = 0;
            }
        chunk.active = true;
        const auto origin_x = entry.coord.x * size, origin_y = entry.coord.y * size;
        // Walk the perimeter one activity block at a time so blocks in
        // neighbouring chunks along a touched edge are woken, not only corners.
        for (auto x = bounds.min_x;; x = std::min(x + block, bounds.max_x)) {
            wake_cell_neighborhood(origin_x + x, origin_y + bounds.min_y, false);
            wake_cell_neighborhood(origin_x + x, origin_y + bounds.max_y, false);
            if (x == bounds.max_x) break;
        }
        for (auto y = bounds.min_y;; y = std::min(y + block, bounds.max_y)) {
            wake_cell_neighborhood(origin_x + bounds.min_x, origin_y + y, false);
            wake_cell_neighborhood(origin_x + bounds.max_x, origin_y + y, false);
            if (y == bounds.max_y) break;
        }
    }
    // Spreading changes how many cells hold Water without changing its
    // quantity: keep the native ledger's cell population exact.
    apply_wave_population(population);
    diagnostics.merge_nanoseconds += elapsed(started);
    if (invalid != 0) throw std::runtime_error("wave_flow produced a Water mass outside its carrier");
    if (state.launch) {
        // Serial, in strip order: the same launches for every worker count.
        // Each one is an exact transfer from its cell to one parcel.
        started = Clock::now();
        const auto& law = config_.ballistic_water;
        auto budget = static_cast<std::int32_t>(std::min<std::size_t>(static_cast<std::size_t>(spill.launch_budget),
            config_.ballistic_water.capacity - ballistic_parcels_.size()));
        // Thin an over-budget full face evenly through the entire nomination
        // sequence, instead of always spending the pool slots on the top rows.
        std::uint64_t nominees = 0;
        if (spill.full_face != 0)
            for (std::size_t index = 0; index < state.tasks.size(); ++index) nominees += state.scratch[index].launch.size();
        const auto quota = static_cast<std::uint64_t>(budget);
        const bool thinning = nominees > quota;
        auto phase = thinning ? mix64(state.round) % nominees : 0;
        bool held = false;
        for (std::size_t index = 0; index < state.tasks.size(); ++index) {
            auto& scratch = state.scratch[index];
            if (scratch.launch_overflow != 0U) { diagnostics.launch_deferrals += scratch.launch_overflow; held = true; }
            for (const auto& face : scratch.launch) {
                if (thinning) {
                    phase += quota;
                    if (phase < nominees) { ++diagnostics.launch_deferrals; held = true; continue; }
                    phase -= nominees;
                }
                if (budget == 0) { ++diagnostics.launch_deferrals; held = true; continue; }
                std::int64_t spawn_x = 0, spawn_y = 0;
                if (!BallisticWaterConfig::spawn_cell_center_q(face.x, face.side, spawn_x) ||
                    !BallisticWaterConfig::spawn_cell_center_q(face.y, 0, spawn_y)) {
                    ++diagnostics.launch_refusals;
                    held = true;
                    continue;
                }
                // Integer sqrt(2 g h) in q per tick; h is the head in cells.
                const auto energy = static_cast<std::uint64_t>(2 * law.gravity_q) * static_cast<std::uint64_t>(face.head) *
                                    static_cast<std::uint64_t>(BallisticWaterConfig::kQ) / static_cast<std::uint64_t>(state.maximum);
                std::uint64_t root = 0;
                for (std::uint64_t bit = std::uint64_t{1} << 20; bit != 0; bit >>= 1)
                    if ((root + bit) * (root + bit) <= energy) root += bit;
                // A fixed, position-keyed spread keeps a sheet from flying as one line.
                const auto key = mix64(static_cast<std::uint64_t>(face.x) * 0x9e3779b97f4a7c15ULL ^
                                       static_cast<std::uint64_t>(face.y) * 0xc2b2ae3d27d4eb4fULL ^ state.round);
                auto speed = static_cast<std::int64_t>(root) * spill.launch_speed / 256;
                speed += speed * static_cast<std::int64_t>(key & 63U) / 256;
                if (face.crest_speed_q >= 0) speed += face.crest_speed_q;
                speed = std::min<std::int64_t>(speed, law.max_speed_q);
                const auto drop = face.crest_speed_q >= 0 ? 0 : static_cast<std::int32_t>((key >> 8) & 15U);
                const auto result = launch_ballistic_water_internal(face.x, face.y, spawn_x, spawn_y,
                    static_cast<std::int32_t>(face.side * speed), drop, 0, static_cast<std::uint32_t>(face.quantity), true);
                if (result.outcome != BallisticLaunchOutcome::Launched) { ++diagnostics.launch_refusals; held = true; continue; }
                if (face.crest_speed_q >= 0) ballistic_parcels_.back().coyote_left = static_cast<std::uint8_t>(spill.coyote_ticks);
                ++diagnostics.launched_parcels;
                diagnostics.launched_units += result.quantity;
                --budget;
            }
        }
        state.launch_backoff = held;
        diagnostics.launch_nanoseconds += elapsed(started);
    }
    if (config_.wave_flow.lod != 0 && config_.wave_flow.lod_crumb != 0) drop_wave_crumbs();
    if (loaded_oil) advance_floating_oil();
}

// The one place where Wave loses Water, and only because the author allowed it: far
// stretches give up loose drops and films, each booked as consumed, until the limit.
std::uint64_t World::wave_crumb_limit() const noexcept {
    const auto& state = *wave_;
    const auto& tune = config_.wave_flow;
    const auto held = quantity_.water_visible + quantity_.water_overfill + quantity_.water_ballistic + state.crumb_units;
    return held / 1'000'000U * static_cast<std::uint64_t>(tune.lod_crumb_limit) +
                       held % 1'000'000U * static_cast<std::uint64_t>(tune.lod_crumb_limit) / 1'000'000U;
}

void World::drop_wave_crumbs() {
    auto& state = *wave_;
    const auto& tune = config_.wave_flow;
    const auto limit = wave_crumb_limit();
    for (std::size_t index = 0; index < state.tasks.size(); ++index)
        for (const auto& [x, y] : state.scratch[index].crumbs) {
            const auto at = address(x, y);
            auto* const chunk = find_chunk(at.chunk);
            auto& cell = chunk->cells[at.index];
            const auto units = static_cast<std::uint64_t>(cell.state_a_value());
            // The flux of the round may have fed it since, or emptied it.
            if (cell.material_value() != Material::Water || units > static_cast<std::uint64_t>(tune.lod_crumb)) continue;
            if (state.crumb_units + units > limit) return;
            record_quantity_transition(Material::Water, static_cast<std::uint16_t>(units), 0, Material::Empty, 0, 0, nullptr,
                                       {QuantityKind::ExternalEdit, kQuantityNoRule});
            cell = Chunk::Cell::for_material(Material::Empty);
            cell.set_epoch(update_epoch_);
            --chunk->non_empty_cell_count;
            state.crumb_units += units;
            ++state.diagnostics.crumbs;
            // This is no reason to bring the stretch near.
            auto* const west = find_chunk(address(x - 1, y).chunk);
            const bool reason = chunk->wave->reason, west_reason = west != nullptr && west->wave->reason;
            reset_wave_cell(x, y);
            chunk->wave->reason = reason;
            mark_water_moved(*chunk, at.local_x, at.local_y);
            if (west != nullptr) west->wave->reason = west_reason;
        }
}

// Only the owner calls this, after the three Wave passes and ballistic launches.
void World::advance_floating_oil() {
    const auto& state = *wave_;
    const auto size = config_.chunk_size;
    const auto stride = static_cast<std::size_t>(size);
    // Vertical motion needs an open top. Lateral spreading also needs a
    // connected Water-backed surface and at least three Oil cells on the donor.
    constexpr int reach = 16, max_depth = 64;
    const auto surface_cell = [&](std::int64_t x, std::int64_t y) {
        const auto a = address(x, y);
        const auto* chunk = find_chunk(a.chunk);
        if (!chunk || !chunk->wave->solve || !chunk->wave->included(a.local_x, a.local_y) ||
            (state.mask_present && obstacle_at(x, y) != 0)) return Material::Wall;
        return chunk->cells[a.index].material_value();
    };
    // Retiring an endpoint clears both incident horizontal faces. Hold an
    // endpoint at a selected-region edge until its neighbouring core resumes.
    const auto faces_selected = [&](std::int64_t x, std::int64_t y) {
        return !selected_core_region_ ||
            (simulation_includes_cell(x - 1, y) && simulation_includes_cell(x + 1, y));
    };
    const auto oil_available = [&](std::int64_t x, std::int64_t y) {
        const auto a = address(x, y);
        return find_chunk(a.chunk)->cells[a.index].epoch_value() != update_epoch_ && faces_selected(x, y);
    };
    // Pre-admit thermal storage before changing a tuple outside the material-job halo.
    const auto move_oil = [&](std::int64_t x, std::int64_t y, std::int64_t tx, std::int64_t ty) {
        if (stored_temperature(x, y) != config_.ambient_temperature)
            ensure_temperature_field(*find_chunk(address(tx, ty).chunk));
        move_cell(x, y, tx, ty, false, nullptr);
    };
    // Wave keeps excess volume underneath an impermeable cap. Let an exposed
    // slick follow it by one grid row. Moving just the end Oil cell preserves
    // the whole slick's occupancy and transports its complete stored tuple.
    // The gap between the rise and fall thresholds keeps a level interface quiet.
    const auto follow_water = [&](std::int64_t x, std::int64_t top, std::int64_t bottom) {
        const auto water_y = bottom + 1;
        const auto water = stored_state_a(x, water_y);
        const auto maximum = state.maximum;
        if (water > state.oil_lift_threshold() && oil_available(x, bottom) && faces_selected(x, top - 1)) {
            const auto rise = static_cast<std::uint16_t>(std::min<int>(water - maximum, maximum));
            const auto temperature = stored_temperature(x, water_y);
            if (temperature != config_.ambient_temperature)
                ensure_temperature_field(*find_chunk(address(x, bottom).chunk));
            move_oil(x, bottom, x, top - 1);
            write_transferred_water(x, water_y, static_cast<std::uint16_t>(water - rise));
            write_transferred_water(x, bottom, rise);
            set_temperature(x, bottom, temperature);
            return true;
        }
        if (water >= state.oil_drop_threshold() || !oil_available(x, top) || !faces_selected(x, water_y) ||
            surface_cell(x, water_y + 1) != Material::Water) return false;
        const auto below = stored_state_a(x, water_y + 1);
        if (below < maximum || below + water > std::min(65535, state.oil_lift_threshold())) return false;
        // Only consolidate Water of equal temperature. Otherwise ordinary
        // withdrawal can empty the cell without mixing unlike thermal states.
        if (stored_temperature(x, water_y) != stored_temperature(x, water_y + 1)) return false;
        if (stored_temperature(x, top) != config_.ambient_temperature)
            ensure_temperature_field(*find_chunk(address(x, water_y).chunk));
        write_transferred_water(x, water_y, 0);
        write_transferred_water(x, water_y + 1, static_cast<std::uint16_t>(below + water));
        move_cell(x, top, x, water_y, false, nullptr);
        return true;
    };
    for (const auto& entry : state.sorted) {
        const auto& wave = *entry.chunk->wave;
        for (std::int32_t h = 0; h < 2; ++h) {
            const auto& half = wave.half[static_cast<std::size_t>(h)];
            for (auto ly = half.oil_first; ly <= half.oil_last; ++ly) {
                const auto bottom = entry.coord.y * size + ly;
                // Keep every bounded search and its one-cell air clearance representable.
                constexpr int margin = max_depth + reach + 3;
                if (bottom < std::numeric_limits<std::int64_t>::min() + margin ||
                    bottom > std::numeric_limits<std::int64_t>::max() - margin) continue;
                for (auto lx = h == 0 ? 0 : size / 2; lx < (h == 0 ? size / 2 : size); ++lx) {
                    const auto x = entry.coord.x * size + lx;
                    if (x < std::numeric_limits<std::int64_t>::min() + reach + 1 ||
                        x > std::numeric_limits<std::int64_t>::max() - reach - 1) continue;
                    const auto idx = static_cast<std::size_t>(ly) * stride + static_cast<std::size_t>(lx);
                    if (entry.chunk->cells[idx].material_value() != Material::Oil ||
                        surface_cell(x, bottom + 1) != Material::Water) continue;
                    int depth = 0;
                    while (depth < max_depth && surface_cell(x, bottom - depth) == Material::Oil) ++depth;
                    const auto top = bottom - depth + 1;
                    if (surface_cell(x, top - 1) != Material::Empty || follow_water(x, top, bottom)) continue;
                    if (depth < 3 || !oil_available(x, top)) continue;
                    auto target_x = x, target_y = top;
                    auto best = depth - 1;
                    const auto direction = deterministic_direction(x, bottom);
                    for (const auto dx : {direction, -direction}) {
                        auto surface = top;
                        for (int d = 1; d <= reach; ++d) {
                            const auto nx = x + d * dx;
                            // Follow a connected surface by at most one row per column.
                            // On a rise both columns need open air at the higher level.
                            auto next = surface;
                            const auto air = surface_cell(nx, next - 1);
                            if (air == Material::Water || air == Material::Oil) {
                                if (surface_cell(nx - dx, next - 2) != Material::Empty ||
                                    surface_cell(nx, next - 2) != Material::Empty) break;
                                --next;
                            } else if (air != Material::Empty) {
                                break;
                            } else if (surface_cell(nx, next) == Material::Empty) {
                                ++next;
                            }
                            auto value = surface_cell(nx, next);
                            int thickness = 0;
                            while (thickness < max_depth && value == Material::Oil)
                                value = surface_cell(nx, next + ++thickness);
                            if (value != Material::Water) break;
                            if (thickness < best && faces_selected(nx, next - 1)) {
                                best = thickness;
                                target_x = nx;
                                target_y = next - 1;
                            }
                            surface = next;
                            if (best == 0) break;
                        }
                        if (best == 0) break;
                    }
                    if (target_x == x) continue;
                    move_oil(x, top, target_x, target_y);
                }
            }
        }
    }
}
