# WB800-05: physical fingerprint and admission optimization research

Dated research record, 29 November 2026, Draft PR #800. It ranks optimizations of the
remaining Mixed2048 spawn halt, about 0.53–0.67 s per Place, Reset or Restore after
WB800-04. No production hash, commit-guard or World-destruction change landed in this
pass. Baseline and phase definitions:
[native admission phases](2026-11-29-workbench-native-admission-phases.md). Three
prototypes or benchmarks were used, all scratch-only. Their sources (patcher, benchmark,
scripts) are retained outside the repository in the session notes folder
`wb800-05-prototypes/`.

## 1. Exact physical-hash acceleration (prototypes 1 and 2)

**Where the time goes.** `World::physical_state_hash_impl` is FNV-1a over a canonical
byte stream: initial value `1469598103934665603` (the code's own constant, which is
not the textbook 64-bit FNV offset basis), prime 1099511628211, one serial `xor`
and `multiply` per byte. The owner scenes run native Wave Flow (`owner_start.gd`
requires it). With Wave on, the stream contains, for every resident chunk,
`flux` (4 bytes), `weight` (4 bytes) and `meta` (1 byte) for all 16,384 cells: about
42 MB on a 2048² canvas, overwhelmingly zero. Each non-empty cell adds about 30 more
bytes, most of them zero (the high bytes of 64-bit x and y, the u16 material, overfill,
flow and gas). The real Mixed2048 start has 259,132 input cells; the benchmark fixture,
built from the same stamps as `test_workbench_rectangles_memo`, has 263,457.

**Exact transformation.**
- *Zero runs.* For FNV-1a, `h ^= 0; h *= P` is `h *= P`, so a run of n zero bytes is
  exactly `h *= P^n mod 2^64` (a 65-entry power table, chained for longer runs). The
  prototype adds this inside `hash_byte`/`hash_integer` with a pending-zero counter
  flushed before any non-zero byte and before `return hash`. Integer fields stop at
  their highest non-zero byte.
- *Wave spans.* An all-zero Wave cell (`flux | weight == 0 && meta == 0`) adds 9
  pending zeros without per-byte work.

The byte stream, ordering, initial value, versions and both liquid comparison
projections are unchanged. Only the arithmetic for zero bytes is batched.

**Parity.**
- A dual-check build computes both the original and the accelerated digest for every
  `physical_state_hash()` and `liquid_comparison_hash()` call and aborts on any
  difference. Across the complete native suite (196 tests: PressureFlow, Wave,
  ballistic, inertial, projections, ticked and worker-parity Worlds) it made **39,890
  comparisons with 0 mismatches**.
- The benchmark Worlds produced identical physical and quiescent digests across the
  original and prototype builds, for example `dc603e6fb9fd9a70` and `33397c06fc8b8c24`
  for Mixed2048 with Wave.

**Isolated throughput** (WSL g++ `-O3`, Ryzen 5 5600X, median of 9):

| World | Original | Zero runs | Zero runs + Wave spans | No arithmetic (traversal bound) |
|---|---:|---:|---:|---:|
| Mixed2048 fixture + Wave | 59.1 ms | 43.0 | **18.0** | 35–48 |
| same after 20 ticks | 60.1 | 43.7 | **19.9** | 35 |
| Mixed2048 fixture, no Wave | 16.8 | 15.5 | 13.7 | 12.8 |
| dense synthetic (1.52 M cells) | 48.9 | 32.7 | 30.6 | 21.5 |

The original's 59–60 ms matches the 58–63 ms measured in game, so the fixture is
representative. The "no arithmetic" column replaced FNV with an addition but still
walked fields byte by byte. That walk, not the multiply chain, is what the Wave spans
remove.

**Expected end-to-end.** The physical hash runs three times per Mixed2048 spawn: inside
the candidate facts capture, as the retained-World preparation hash, and in the commit
guard. That is 3 × 58–63 ms ≈ 180 ms today, or about 3 × 18–20 ≈ 57 ms after the change:
**about 120 ms less per Mixed2048 spawn**, roughly 0.6 → 0.48 s, plus about 15 ms on
Wave512. This is a qualified estimate from isolated throughput. It needs a physical
B-C-C-B.

## 2. Redundant traversal and evidence reuse

| Observation | When | Can change before commit? | Covered by | Decision |
|---|---|---|---|---|
| Candidate physical hash | facts capture | No. The private candidate is only read (`const World*`) after its facts | n/a | Already reused for the terrain step (`db31294df`) |
| Retained-World hash (prep) and guard hash (commit) | prep, commit | The worker neither ticks nor edits the retained World while a candidate is pending. Paint is refused; request, settings and reset changes retire the candidate | Construction generation, adapter revision, cadence/window fences | Keep both: no audit yet proves every native World mutation bumps a fence; body masks are deliberately outside the physical hash; the guard is the only full-content check. Accelerate it (§1) instead |
| Host evidence observation (prep and commit) | both turns | Inputs are the same receipt and command (the commit turn requires an identical command), but it also re-reads files on disk | none (fresh file evidence by design) | Do not reuse across turns (that would change the evidence contract). Accelerate it exactly (below) |

**Prototype 3: host evidence cost** (headless Godot, local DLL, median of 7):
`runtime_observation` costs 23.8 ms. Of that, **20.1 ms is
`loaded_native_runtime_values()`**, which re-hashes the 6.9 MB native DLL through
Godot's `FileAccess::get_sha256` at about 345 MB/s. The extension config hash takes
0.3 ms. The observation runs on both turns, so about 40 ms per spawn on every scene;
on Wave512 that is about a fifth of its ~190 ms halt. Reading the file and hashing it
with the native `cybersand::Sha256` (SHA extensions, about 1.5–2 GB/s, shown identical
to SHA-256 by `test_native_sha256_paths`) should give the **same digest** for about
5–7 ms. That is a qualified estimate of **about 30 ms less per spawn on every scene**,
with evidence still observed fresh every time.

## 3. Retired World release (analysis only)

- **Measured.** In game the commit's explicit `pending.reset()` costs 16–25 ms
  (Mixed2048) and 3–4 ms (Wave512). Offline, destroying the equivalent Mixed2048 World,
  with or without Wave, ticked or not, costs 0.3–4.8 ms under glibc.
- **Principal costs (inferred).** Besides the World, the released candidate holds the
  *old* render exchange (three 2048² × 2-byte slots plus patch buffers, about 25 MB),
  the old Workbench sample and the Godot receipt and setup values. The old World also
  holds its chunks and Wave/temperature sidecars (about 70 MB). The larger cost on
  Windows is consistent with heap release and page decommit of many large blocks. It
  is not yet split; WB800-06 should add laps around the World, exchange and Workbench
  releases inside the existing commit clock before choosing a design.
- **Constraints.**
  - The World and its worker pool belong to the simulation owner; pool threads must be
    joined from outside the pool.
  - Release must stay on the worker, never on Main, and finish on `stop_worker` and
    quit.
  - Preparation already holds two complete Worlds (retained plus candidate), so
    deferring the old World's release until after adoption does not raise peak memory
    above today's preparation peak. It does extend how long that peak is held.
- **Assessment.** Deferring the whole release to the next worker turn only moves a
  16–25 ms stall into the first simulated ticks. A worthwhile version would release in
  bounded pieces (per chunk or per buffer) across later owner turns, with a
  drain-on-stop fence. This pass recommends measurement only, not asynchronous
  destruction.

## Ranked shortlist

| # | Change | Expected saving (Mixed2048 / Wave512) | Evidence | Risk and boundary |
|---|---|---|---|---|
| 1 | Exact zero-run FNV-1a and all-zero Wave-cell spans in `physical_state_hash_impl` | ~120 ms / ~15 ms | Isolated 59 → 18 ms; dual-check 39,890 comparisons, 0 mismatches | Protected `world_pressure.inc` and `world.cpp` (reviewed transition). Keep the byte stream; a power table; flush before every read and return; no change to callers |
| 2 | Native SHA-256 for the runtime DLL file hash in `loaded_native_runtime_values` | ~30 ms / ~30 ms | 20.1 ms of 23.8 ms per observation, ×2 per spawn | GDExtension-only. Same digest and fields; still a fresh read each observation |
| 3 | Skip chunks that cannot contribute in the cell loop (no non-empty cells, no temperature, pressure or inertial sidecars) | a few ms (unmeasured) | All their cells are already skipped individually | Exact only under those conditions; Wave chunk data still hashed |
| 4 | Split and then bound the retired release | up to ~16–25 ms / ~3 ms | Measured total only | Design question; measure first (§3) |

**Rejected:**
- A different or SIMD hash, or combining per-chunk digests: these change identity, or
  FNV-1a's serial chain doesn't permit them.
- Removing or caching the retained-World hash or commit guard: no proof that fences
  cover every mutation.
- Reusing the host evidence observation across turns: an evidence-contract change.
- Whole asynchronous destruction: it moves the stall and isn't sized yet.

## Recommended WB800-06 scope

Implement shortlist items 1 and 2 as two separate, exact changes.
1. **Item 1** with a permanent native dual-implementation regression: the original
   per-byte stream kept in tests as an oracle, compared across the existing hash-heavy
   fixtures and both projections. It also needs a reviewed protected-source transition,
   plus the 32-bit Windows, sanitizer and full native runs.
2. **Item 2** with a Godot regression that its digest equals `FileAccess.get_sha256` on
   the loaded runtime.

Then run one physical B-C-C-B on Mixed2048 and Wave512, recording on and off. Expect
roughly 150 ms less per Mixed2048 spawn and 45 ms less per Wave512 spawn. Add release
sub-laps (item 4 measurement only). Leave the commit guard, evidence semantics and
World destruction otherwise unchanged.

## Test correction in this pass

`7f866ba1e`: the Restore memo's over-budget regression now uses a fixture that really
exceeds `MAX_RUNS` (33,792 unmergeable runs). It requires the refusal, an untouched
memo, a repeated refusal on resubmission and a continued hit for the earlier
successful entry (22 checks, 0 failures).
