#pragma once

#include <array>
#include <cstdint>

// WAVE-MT-001 wave_flow_v1 (experimental, opt-in): a bulk, strip-parallel Water
// law with retained face flux. It replaces the per-cell Water kernel for the
// World that enables it; no pressure head field, flood fill, gas topology or
// compartment state exists. Disabled is the default and allocates nothing.
//
// The law and its evidence are described in docs/architecture/wave-flow-v1.md.
namespace cybersand {

// Serialized, external forcing of the existing retained Water flux. This is
// an input actuator, not another liquid law: it never creates, removes or
// relocates Water. The next ordinary Wave round admits the actual transfer
// through its unchanged donor/capacity/boundary limits.
struct WaveFlowImpulseLimits {
    static constexpr std::int64_t kMaximumFaces = 4096;
    static constexpr std::int32_t kMaximumDelta = 64 * 4096;
    static constexpr std::int32_t kMaximumExternalFlux = 128 * 4096;
};

enum class WaveFlowImpulseOutcome : std::uint8_t {
    Applied, Disabled, WorldFailed, TickInProgress, InvalidRequest
};

struct WaveFlowImpulseResult {
    WaveFlowImpulseOutcome outcome = WaveFlowImpulseOutcome::InvalidRequest;
    std::uint32_t requested_faces = 0;
    std::uint32_t changed_faces = 0;
    std::uint32_t dry_faces = 0;
    std::uint32_t blocked_faces = 0;
    std::uint32_t nonresident_faces = 0;
    std::uint32_t paused_faces = 0;
    std::uint32_t saturated_faces = 0;
    std::int64_t applied_flux = 0; // signed sum, 1/4096 mass units per substep
};

// Integer triangle driver: zero -> positive -> zero -> negative -> zero.
// Inputs are already validated owner values. Phase is a completed semantic
// tick count, never display time. Exact integer arithmetic makes repeated
// executions and different worker counts receive the same external input.
[[nodiscard]] constexpr std::int32_t wave_driver_triangle(
    std::uint64_t phase, std::uint32_t period, std::int32_t amplitude) noexcept {
    if (period == 0U || amplitude == 0) return 0;
    const auto p = static_cast<std::int64_t>(phase % period) * 4;
    const auto n = static_cast<std::int64_t>(period);
    const auto triangle = p <= n ? p : (p <= 3 * n ? 2 * n - p : p - 4 * n);
    return static_cast<std::int32_t>(triangle * amplitude / n);
}

struct WaveFlowParameters {
    // 2: low-discrepancy transfer rounding, the rest rule and direct film
    // levelling. Version 1 Water never came to rest once disturbed.
    static constexpr std::uint16_t kVersion = 2;
    static constexpr std::int32_t kFluxShift = 12;      // flux sub-units per mass unit
    static constexpr std::int32_t kActiveRows = 32;     // rows below a surface that respond to head
    static constexpr std::int32_t kGain = 32;           // sub-units per unit of head per tick
    static constexpr std::int32_t kGainConfined = 4;    // sealed stacks accelerate 8x slower...
    static constexpr std::int32_t kStiffness = 256;     // ...so their overfill can be 8x stiffer
    static constexpr std::int32_t kDampShift = 7;       // flux loses 1/128 per tick
    static constexpr std::int32_t kCoast = 16;          // units a face may carry on inertia alone
    // A face may level 1/2^(kLevelShift + d) of its head difference per round,
    // d = ceil(log2(responding rows)) <= 5: 1/8 for one row, 1/256 for 32.
    static constexpr std::int32_t kLevelShift = 3;
    // A chunk stops being solved after this many consecutive ticks in which no
    // cell changed and every retained flux was zero. That is a fixed point of
    // the law: solving the chunk again would change nothing.
    static constexpr std::int32_t kSleepAfter = 30;
    static constexpr std::int32_t kWakePeak = 1;        // even one conserved unit must finish travelling
    // Rest. Whole units cannot level a one-unit step between two cells (moving
    // one only flips it), so a face whose heads differ by at most kRestHead
    // discards a flux below kStick. Flux below kCalm (an eighth of a unit per
    // round) loses 1/8 per round instead of 1/128: the residue of rounding to
    // whole units is absorbed, while a real wave is in that range only near
    // its turning points, where its energy is in the heads.
    static constexpr std::int32_t kRestHead = 1;
    static constexpr std::int32_t kStick = 512;
    static constexpr std::int32_t kCalm = 512;
    static constexpr std::int32_t kCalmDampShift = 3;
    static constexpr std::int32_t kMaximumMass = 32'000; // stop inflow to a sealed stack at this threshold
    static constexpr std::int32_t kEmptyPourShift = 2;
    static constexpr std::int32_t kFlowShareShift = 1;
    static constexpr std::int32_t kAdhesionShift = 1;
    static constexpr std::int32_t kMaximumHead = 1 << 26; // bounded derived head for extreme sealed columns
    static constexpr std::uint8_t kMaximumSubsteps = 8;

    // Workbench authoring bounds. These bound kinetic tuning without exposing
    // fixed-point representation or allowing one donor to overdraw through
    // two opposing faces in a single apply pass.
    static constexpr std::int32_t kMaximumActiveRows = 32;
    static constexpr std::int32_t kMaximumGain = 512;
    static constexpr std::int32_t kMaximumFloorGain = 4096;
    static constexpr std::int32_t kMaximumStiffness = 4096;
    static constexpr std::int32_t kMaximumDampingShift = 16;
    static constexpr std::int32_t kMaximumCoast = 65535;
    static constexpr std::int32_t kMaximumLevelShift = 16;
    static constexpr std::int32_t kMaximumSleepAfter = 3600;
    static constexpr std::int32_t kMaximumWakePeak = 65535;
    static constexpr std::int32_t kMaximumRestHead = 65535;
    static constexpr std::int32_t kMaximumStick = 65535;
    static constexpr std::int32_t kMaximumCalm = 65535;
    static constexpr std::int32_t kMaximumTunedMass = 65535;
    static constexpr std::int32_t kMaximumPourShift = 8;
    static constexpr std::int32_t kMaximumAdhesionShift = 8;
};

// WAVE-WATERWALL-001 exposed-face spill (experimental, off by default). An
// approximation, not physics: Water resting beside open air discharges through
// that face at a share of the cell per round, unsupported Water falls several
// cells per round and stays a coherent stream unless it is dense, and bulk
// flow running down a real surface slope may exceed the wave coast limit.
// No storage is added; every transfer uses the existing conserved faces.
struct WaveSpillConfig {
    static constexpr std::int32_t kMaximumFall = 8;
    static constexpr std::int32_t kMaximumShareShift = 8;
    static constexpr std::int32_t kMaximumDraw = 127;
    static constexpr std::int32_t kMaximumDrawHead = 65535;
    static constexpr std::int32_t kMaximumStream = 255;
    static constexpr std::int32_t kMaximumLaunchBudget = 4096;
    static constexpr std::int32_t kMaximumLaunchSpeed = 512;
    static constexpr std::uint32_t kLaunchCandidatesPerTask = 512;
    bool enabled = false;
    std::int32_t fall = 3;         // cells unsupported Water falls per round, 1..8
    std::int32_t share_shift = 1;  // an exposed face sheds 1/2^n of its cell per round, 1..8
    std::int32_t draw = 64;        // units per round a bulk face may carry, 0..127 (0: coast only)
    std::int32_t deep_draw = 0;    // feed limit beside a stack of >=5 responding rows; 0 uses draw
    std::int32_t draw_head = 255;  // adverse head (mass units) above which the coast limit applies again
    std::int32_t stream = 128;     // falling Water denser than this (mass units) spreads sideways, 0..255
    // Hybrid release, used only when ballistic_water_v1 is enabled on the same
    // World: an exposed face beside Empty air hands its share to one ballistic
    // parcel thrown outward at launch_speed / 256 of sqrt(2 g h), instead of
    // moving it through the face. Bounded per tick; a refused or deferred
    // launch leaves the Water in its cell and the next tick spills natively.
    std::int32_t launch_min = 16;      // smallest share (mass units) worth a parcel, 1..255
    std::int32_t launch_budget = 256;  // parcels launched per tick, 0..4096 (0: never launch)
    std::int32_t launch_speed = 256;   // / 256 of sqrt(2 g h), 0..512
    // Look controls for the release:
    std::int32_t stream_share = 0;     // n/256 of each thrown face share keeps pouring as a vertical grid stream, 0..255
    std::int32_t catch_falling = 1;    // 1: parcels older than the self-contact grace merge into falling Water (blobs); 0: they pass through
    // n/256 of each thrown face share additionally pours from the face cell as a
    // vertical grid stream, without reducing the throw, 0..255. The pool feed
    // refills the face, so the stream is drawn from the volume behind it.
    std::int32_t stream_draw = 0;
    // Sheet flow through each exposed resting row, in mass units per full cell
    // of outward head per round. Deeper rows pour while the upper two can throw.
    std::int32_t sheet_rate = 0;   // 0..127, 0 keeps the original discharge
    std::int32_t coyote_ticks = 0; // 0..8 gravity-free flight ticks for a thrown crest
    std::int32_t full_face = 0;    // 0: historical selection, 1: throw from all exposed resting rows
    [[nodiscard]] bool operator==(const WaveSpillConfig&) const = default;
};

// WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015, experimental, off by default).
// Native bulk discharge without parcels. Requires spill (its falling-Water
// classification); supplementary releases may stay off. Three changes:
//  * one-sided donor allocation: a face may draw up to the whole donor; a
//    reconcile pass scales a donor's outgoing faces so they never overdraw it;
//  * falling Water carries a horizontal velocity and an accelerating fall
//    speed, so a curtain leaves the wall, thins and stops choking the brink;
//  * the brink hands its face velocity to the Water it pours.
// Every transfer still goes through the conserved faces or the column pass.
struct WaveHybridConfig {
    std::int32_t enabled = 0;   // 0: the preceding Wave law exactly
    std::int32_t coast = 128;   // per-face inertia limit for wet-wet faces, units/round (replaces coast/draw)
    std::int32_t face_shift = 0; // exposed face sheds 1/2^n of its donor per round, 0..8
    std::int32_t gravity = 4;   // fall acceleration, 1/16 cell per round^2, 1..64
    std::int32_t launch = 16;   // fall speed of Water that just lost support, 1/16 cell per round, 0..255
    std::int32_t vmax = 128;    // maximum fall speed, 1/16 cell per round, 16..255
    std::int32_t carry = 512;   // n/256 of the brink face velocity handed to poured Water, 0..512
    std::int32_t drag = 2;      // falling horizontal velocity lost per round, n/256, 0..256
    std::int32_t receive_shift = 0; // receiving room share for falling/empty receivers, 0..2
    // Net inflow (units/round) a resting cell may take beyond its free room and
    // its own simultaneous outflow. Bounds convergence (crest growth, piling at a
    // blocked drain) without capping free-flowing velocity, 1..65535.
    std::int32_t compress = 4;
    // The same for deep, unsealed Water away from the surface band. Low values
    // stop a fountain over a busy drain but slow communicating vessels, 1..65535.
    std::int32_t compress_deep = 65535;
    // A resting wet-wet face draws at most 1/2^n of its donor per round, 0..2.
    std::int32_t share_shift = 1;
    // Restoring gain for wet faces below the responding band (deep Water), 0..64.
    // Zero keeps deep Water horizontally still; it then drains only through
    // the top rows and exposed faces. Pure relaxation: no wave inertia is kept.
    std::int32_t deep_flow = 4;
    // Pour speed follows the brink's depth: the inherited sideways speed is at
    // most carry_depth/256 cell per round per (sqrt(head units) - 16), so the
    // first cell of depth throws nothing, 0..64 (0: no cap).
    // A thin film then drops almost straight down; a deep pour still arcs out.
    std::int32_t carry_depth = 6;
    // DISCHARGE-005 drain slot, 0..32 (0: the #1015 law exactly). Water poured
    // from a resting face into open air inherits the brink's sideways speed
    // only if that open run stays clear for `slot` cells. A pour into a
    // confined slot (the run ends at resting Water or a solid sooner), such as
    // a plughole, keeps no sideways speed. Its two sides then no longer cross
    // and fan out below the hole or stack overfill into upward jets; the open
    // brink of a ledge still throws its pour outward. Not in
    // WAVE_HYBRID_FIELDS: hashed only when nonzero, so slot 0 keeps every
    // existing hybrid hash.
    std::int32_t slot = 0;
    [[nodiscard]] bool operator==(const WaveHybridConfig&) const = default;
};
#define WAVE_HYBRID_FIELDS(X) X(coast) X(face_shift) X(gravity) X(launch) X(vmax) X(carry) X(drag) X(receive_shift) X(compress) X(compress_deep) X(share_shift) X(deep_flow) X(carry_depth)

struct WaveFlowConfig {
    bool enabled = false;
    // Keep the historical byte width: the physical hash binds integer width.
    std::uint8_t substeps = 1;
    std::int32_t active_rows = WaveFlowParameters::kActiveRows;
    std::int32_t gain = WaveFlowParameters::kGain;
    std::int32_t gain_confined = WaveFlowParameters::kGainConfined;
    std::int32_t stiffness = WaveFlowParameters::kStiffness;
    std::int32_t damp_shift = WaveFlowParameters::kDampShift;
    std::int32_t coast = WaveFlowParameters::kCoast;
    std::int32_t level_shift = WaveFlowParameters::kLevelShift;
    std::int32_t sleep_after = WaveFlowParameters::kSleepAfter;
    std::int32_t wake_peak = WaveFlowParameters::kWakePeak;
    std::int32_t rest_head = WaveFlowParameters::kRestHead;
    std::int32_t stick = WaveFlowParameters::kStick;
    std::int32_t calm = WaveFlowParameters::kCalm;
    std::int32_t calm_damp_shift = WaveFlowParameters::kCalmDampShift;
    std::int32_t maximum_mass = WaveFlowParameters::kMaximumMass;
    std::int32_t empty_pour_shift = WaveFlowParameters::kEmptyPourShift;
    std::int32_t flow_share_shift = WaveFlowParameters::kFlowShareShift;
    std::int32_t adhesion_shift = WaveFlowParameters::kAdhesionShift;
    // Pool-to-pool restoring gain. Zero inherits gain. Dry fronts and shallow
    // Water keep ordinary gain, and sealed stacks keep gain_confined.
    std::int32_t deep_gain = 0;
    // Fraction /256 of each adjacent retained wet-face velocity used per
    // round. At 64 an alternating one-face ripple loses all its old momentum.
    std::int32_t flux_smoothing = 0;
    // Restoring gain at a shallow advancing toe on continuous solid terrain.
    // Zero uses the ordinary face law, including static thin-film leveling.
    std::int32_t floor_gain = 0;
    WaveSpillConfig spill{};
    WaveHybridConfig hybrid{};
    // How hard Wave Water pushes transient bodies (Rapier actors). Observation
    // only: it changes the contact impulse offered to the body owner, never the
    // Water law, so it is not part of physical identity.
    //   body_push          n/256 of the original per-cell push, 0..1024
    //   body_push_by_mass  1: each contact is scaled by its cell's Water mass
    //                      (a faint trickle presses ~1% of a full cell); 0: per cell
    std::int32_t body_push = 256;
    std::int32_t body_push_by_mass = 0;
    // Quiet rest (0: off, exactly the law without it). The lively damping that lets
    // waves travel also lets ripples nobody can see run for ever, and every one of
    // them is solved. Where the columns of faces in a chunk and beside it have passed no
    // more than `rest_ripple` units in a round (the mean of any sixteen neighbours) for
    // `rest_ripple_ticks`, the settling damping of set_wave_settling applies until
    // something moves more. A wave one cell high passes about 127 units.
    std::int32_t rest_ripple = 0;         // 0..1024 mass units per column and round
    std::int32_t rest_ripple_ticks = 120; // 1..3600
    // Distance detail (0: off, every drop under the full law). Water far from every
    // interest given to World::set_wave_interests is solved by one of two cheaper laws:
    //   near    the full law, every round;
    //   coarse  one round of twice the length in every two: half the work, the same
    //           speed of flow, waves a little slower, no thrown spray;
    //   far     the coarse round only once in `lod_far_period`, with the settling
    //           damping: slow, and soon asleep.
    // A stretch of Water is near whatever its distance while something other than Water
    // changes it (an edit, a breach, a reaction; not its own spray) or a body touches its
    // columns, and for `lod_hold` ticks after. Strong flow keeps it at least coarse.
    // Quantity stays exact in every tier unless `lod_crumb` allows a loss.
    std::int32_t lod = 0;
    std::int32_t lod_near = 768;      // cells from an interest under the full law, 0..65536
    std::int32_t lod_far = 2048;      // cells beyond which the far law begins, 0..65536
    std::int32_t lod_band = 256;      // further out than that before detail is given up, 0..8192
    std::int32_t lod_hold = 120;      // ticks near after the last reason, 0..3600
    std::int32_t lod_lively = 512;    // flow (see rest_ripple) that forbids the far law, 0..65535; 0: none does
    std::int32_t lod_far_period = 2;  // 1..8
    // Far Water only. A loose drop or a film of at most this many units may be given up,
    // and never more than `lod_crumb_limit` millionths of the World's Water altogether.
    std::int32_t lod_crumb = 0;       // 0..64 mass units; 0 loses nothing
    std::int32_t lod_crumb_limit = 1000; // 0..100000
    [[nodiscard]] bool operator==(const WaveFlowConfig&) const = default;
};

// Cumulative, diagnostic only. Times are wall-clock inside World::tick.
// Preserve the qualified-v2 member order; Workbench tuning does not alter this
// diagnostic structure's existing layout.
struct WaveFlowDiagnostics {
    std::uint64_t ticks = 0;
    std::uint64_t rounds = 0;
    std::uint64_t tasks = 0;            // strip tasks dispatched (all passes)
    std::uint64_t solved_chunks = 0;    // chunk visits (one per chunk per tick)
    std::uint64_t moved_units = 0;      // lateral mass units transferred
    std::uint64_t capacity_refusals = 0; // missing neighbour admissions refused; quantity stays resident
    std::uint64_t boundary_refusals = 0; // coordinate-fringe neighbours treated as walls
    std::uint64_t prepare_nanoseconds = 0;
    std::uint64_t column_nanoseconds = 0;
    std::uint64_t flux_nanoseconds = 0;
    std::uint64_t apply_nanoseconds = 0;
    std::uint64_t merge_nanoseconds = 0;
    std::uint32_t last_tasks = 0;        // strip tasks per pass in the last tick
    std::uint32_t last_solved_chunks = 0;
    std::uint32_t maximum_participants = 0; // distinct pool workers in one dispatch
    std::uint64_t storage_bytes = 0;     // solver-owned side storage currently allocated
    // WAVE-WATERWALL-001 spill, appended; all zero while spill is disabled.
    std::uint64_t spill_units = 0;       // mass units moved through exposed faces (resting donor, open receiver)
    std::uint64_t relief_units = 0;      // mass units dense falling Water shed sideways
    std::uint64_t spill_faces = 0;       // exposed-face transfers (face-rounds that moved at least one unit)
    std::uint64_t last_falling_units = 0; // Water mass that was unsupported in the last round
    std::uint64_t last_falling_cells = 0;
    std::uint64_t launched_parcels = 0;  // hybrid: exposed-face shares handed to ballistic parcels
    std::uint64_t launched_units = 0;
    std::uint64_t launch_refusals = 0;   // launches the parcel owner refused (capacity, spawn cell); Water stayed
    std::uint64_t launch_deferrals = 0;  // nominated faces beyond the per-tick budget or the per-strip list
    std::uint64_t launch_nanoseconds = 0;
    std::uint64_t launch_capacity_skips = 0; // ticks with no free parcel slot; exposed faces spilled through the grid
    // Opt-in diagnostic sums. The slowest job in each barrier contributes
    // to *_max, all participating jobs to *_sum. These overlap pass time.
    std::uint64_t column_job_max_ns = 0, column_job_sum_ns = 0;
    std::uint64_t flux_job_max_ns = 0, flux_job_sum_ns = 0;
    std::uint64_t apply_job_max_ns = 0, apply_job_sum_ns = 0;
    std::uint64_t wake_rest_ns = 0; // within prepare, through rest selection
    std::uint64_t columns_reused = 0; // wet vertical stacks reused per round
    // Opt-in work counts. Deep rows are included in column_rows. Faces
    // count admitted positions before zero-run skips; transfers count
    // absolute Water units crossing a chunk seam, counted by its west side.
    std::uint64_t column_rows = 0, deep_rows = 0, deep_columns = 0;
    std::uint64_t internal_faces = 0, boundary_faces = 0, boundary_transfers = 0;
    std::uint64_t body_columns = 0, body_presses = 0;
    // Pool columns settled as one packed run, and their rows (in column_rows too).
    std::uint64_t pool_columns = 0, pool_rows = 0;
    std::uint32_t last_hushed_chunks = 0; // solved under the settling damping of rest_ripple
    std::uint64_t last_column_flow = 0;   // the largest flow rest_ripple was compared with
    // Distance detail: chunks solved or waiting under each law this tick, how many
    // ever changed law, and what was given up.
    std::array<std::uint32_t, 3> last_tier_chunks{};
    std::uint64_t tier_promotions = 0, tier_demotions = 0;
    std::uint64_t crumbs = 0, crumb_units = 0;
};

}  // namespace cybersand
