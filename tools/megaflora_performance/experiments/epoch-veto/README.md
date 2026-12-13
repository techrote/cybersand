# Botanical same-job epoch witness experiment

Registered 3 December 2026 during MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004.
This is a separate computational experiment, not an acceptance-contract change.
The frozen selected control is `58186571629d0eba0cd9616b14b04b60921c77a5`.
No historical source-address, dispatch extraction or biological-law experiment
is adopted here. The original cost, maturity, ordinary-tail and publisher gates
remain unchanged.

## Observed cost and proposed mechanism

An unchanged diagnostic build completed the original 512-square forest for all
32,768 ticks on an Intel Xeon Platinum 8573C, GCC 14.2, one worker pinned to CPU 4.
Its 9,005 active ticks contained 226,780,225 visits and 4,034,499 moved sources.
Execution accounted for about 96.69% of active native time; merge accounted for
about 1.90%. Its rest p50 was 1.169 microseconds, including diagnostic overhead.
These observations do not establish owner performance or justify a new mature
scheduler. Original per-tick rows are retained separately with source custody.

The existing same-job mutation boxes can veto a botanical no-op certificate
because two distant writes bracket an unchanged source. The proposed refinement
keeps the box check, then observes the eight source-neighbour cell epochs. In the
admitted ordinary backend, every actual cell mutation stamps its current epoch.
If none of the eight neighbours has that epoch, the intersecting box contains
no write to the cached dependency plane. The source itself was already refused
by `update_cell` when its epoch equals the current update epoch.

The scan covers **all eight neighbours**, independent of which dirty entry first
intersects. An early successful return is therefore a witness for the entire
radius-one plane, including writes represented by later dirty entries. It is
not a claim that only the first dirty box matters. The centre tuple is separately
protected: `update_cell` tests its epoch before reading material or the cache
bit. A same-job source replacement or state update therefore never reaches this
refinement. Earlier-phase mutations clear the source bit at the existing merge;
direct edits clear it immediately. A changed source cannot retain an eligible
old certificate by merely acquiring a non-current epoch on the next tick.

The proposal changes only `botanical_cache_clean`, reached after a resident
botanical certificate lookup. It adds no ordinary cell-write bookkeeping, job
storage, cell storage, allocation, activity authority or biological work. The
original coordinator invalidation and serial path remain unchanged. The define
`CYBERSAND_DISABLE_BOTANICAL_EPOCH_VETO` restores the original same-job veto.

## Write-path proof and conservative exclusions

| Mutation path | Epoch witness | Treatment |
| --- | --- | --- |
| `write_cell` | Replacement tuple is stamped before `JobEffects::record` | Includes Empty/erasure, consumed donors, state-only and repeated writes |
| `move_cell` | Both destination and vacated/swapped source are stamped | Covers both radius-one dependency planes |
| `transfer_water` | Both endpoints are stamped after any Empty conversion | Consumed Water and changed finite quantities remain witnessed |
| Pressure witness | Some paths permit a missing cell stamp | Any installed pressure backend uses the unchanged whole-box veto |
| Inertial sidecar update | State-only changes can be recorded without cell stamp | Any enabled inertial backend uses the unchanged whole-box veto |
| Direct edit, temperature, mask, ballistic and Wave publication | Existing immediate or full-bounds invalidation | No refinement of these paths |

The direct-write census also examined every `set_state_a`, `set_state_b`,
`set_epoch`, whole `Chunk::Cell` replacement and stored-temperature assignment in
`native/src/world.cpp` and its included `world_*.inc` files. The additional paths
outside the three ordinary worker writers are:

| Direct writer | Why it cannot bypass this witness |
| --- | --- |
| `set_with_quantity_kind` | Owner edit stamps the cell and calls `wake_cell_neighborhood`, which invalidates the full radius-one cache region |
| `set_temperature` | Owner edit need not stamp the cell; its same immediate invalidation removes the source or neighbour certificate before any scan |
| `move_cell` temperature lambda | Its source and destination tuples have already been stamped; no independent unstamped worker temperature writer exists |
| `write_transferred_water` | Ballistic owner publication stamps every endpoint and invalidates immediately |
| `wave_write_mass` | Existing positive Water mass can change without a fresh epoch; Wave runs in `begin_tick` before any cellular scan and its owner reduction invalidates the complete changed bounds, including interior cells, before returning |
| Pressure `remove_mass` / `add_mass` | The optional `mark_epoch` form can omit a stamp; every installed pressure backend is excluded from refinement |
| Native Restore decoder | Writes a newly constructed World with no resident botanical certificates; restored epochs are not trusted as cached results |
| `begin_tick` epoch wrap | The owner clears old epochs before events, Wave, jobs or cache reads; no worker clears or rolls back an epoch |

`world_megaflora.inc`'s `ctx.cells` assignments construct a local planner context,
not persistent World cells. The material-specific registers reside behind
`PrecisionStorage` setters; there are no alternative `.a`, `.b`, `.material` or
raw `.bits` writes to persistent cells in these World implementations. Transient
mask edits keep their existing immediate invalidation. Pressure and inertial
sidecar writes keep the original veto even if their visible tuple is unchanged.

All admitted ordinary `JobEffects::record` callsites were enumerated. No ordinary
worker clears an epoch. Epoch reset occurs at the owner-only beginning of a wrap
tick, before workers execute. Repeated writes retain the current epoch, including
moving away from or emptying a location. Neighbourhood queries remain inside the
same radius-one read ownership used by the literal kernel; cross-chunk reads use
the normal address map. Missing chunks cannot contain a successful recorded
write. Job mutation or activity overflow still refuses a hit before refinement.

Empty cells are dependency sites even though they never execute a botanical
source kernel. Creating, consuming, erasing or vacating such a site stamps its
new tuple, including `Material::Empty`, so it still prevents a stale neighbour
hit. Repeated same-position mutations retain the current epoch. Writes before a
chunk first requests cache storage remain in the original dirty boxes: allocation
and publication still precede **every** job's invalidation at the phase barrier,
and a missing cache remains a literal evaluation throughout worker execution.

Temporal eligibility is not inferred from epochs. The original certificate
predicate remains authoritative: no write was attempted, the complete hot and
chemical contact plane was safe, and aquatic species, Marsh Reed and all
materials with pair reactions remain excluded. Epochs refine only whether an
already-admissible certificate was spatially invalidated inside the current job.
RNG evolution, scheduled temporal wakes, proposal count and order, and nutrient
or support observations are unchanged. The new reads occupy exactly the
radius-one ownership domain already read by the literal botanical kernel; they
add no cross-job communication or mutable shared metadata.

This is a proof for the current write paths, not permission for future writers
to omit the existing mutation and epoch contracts. Unsupported paths keep the
original bounding-box fallback. The literal-on-hit verifier remains mandatory.

## Registered comparison and selection

Before inspecting candidate timing, the local comparison is fixed to two ABBA/
BAAB blocks of the unchanged forest-512 and fungal-512 windows at one worker on
CPU 4, with complete 32,768/8,192 tick horizons and original 600-native-second
allowance. All source inputs, binaries, compiler flags, host observations, raw
rows, adverse tails and incomplete executions must be retained. The original
unchanged-source plain binary is the control. Profiling/census and verification
builds are separate; their times are not performance claims.

Five percent active-forest acceleration is the development nomination target;
an adverse fungal or ordinary observation prevents automatic selection and
requires review. This target does not weaken any original acceptance threshold.
The existing 95% ordinary median floor and 1.10 p99 ceiling remain authoritative.
Original large-forest and damage windows, actual Windows, AMD ordinary admission,
source-bound runtime publication and physical owner acceptance remain distinct.

Exactness first compares complete native and CYPS states, work, snapshots and
worker populations using the retained apparatus. Builds enable the independent
literal-on-hit and local-neighbour oracles. Additional focused mutations cover
signed chunk seams, late writes in broad boxes, consumed/erased cells, support
loss, finite resources, epoch rollover, masks and the explicit backend fallback.
If the implementation or proof fails, retain the source and adverse receipt and
leave it unselected.

## Retained first result and registered follow-up

The first complete 16-process experiment on the registered source
`e76bd45b56dfd42594252638b9358fa65fd9a254` passed all deterministic tick-work,
recipe, event and intermediate census comparisons. Its forest active throughput
ratio was 1.3410408093, with median active-p99 ratio 0.6658313798. The fungal
active throughput ratio was 0.9871616516, with **adverse active-p99 ratio
1.2522723517**. The whole-window fungal p99 ratio was 0.9236101482. These phase
distinctions are retained; the adverse active tail prevents automatic selection.
Control forest active throughput varied from 166.12 to 242.91 ticks/second on
this shared host. Variation is a limitation, not grounds to discard a row.

Before further timing, register a separate four-block ABBA/BAAB population for
both unchanged fungal-512 and fungal-1024 square cases, using the **same built
binaries**, CPU 4, one worker, complete 8,192-tick horizons and the original
600-native-second allowance. Analyze every run and all active/rest/wrap windows;
retain the first population independently and report pooled and per-population
results. Do not select only favorable blocks, adjust phase boundaries, modify
the candidate, or treat the follow-up as replacement admission evidence.
Independent census and phase-profile builds will examine the extra neighbour
witness work and avoided literal botanical calls for the woody and fungal
populations. Their diagnostic timings are not production performance evidence.

## Development nomination and limits

The mechanism is nominated for independent principal review and **combined
final-source qualification only**. It is not automatically selected for
production. `development-result.json` binds the executed source, plain binaries,
source manifests and every retained evidence report. Raw outputs remain in the
mission evidence package; no earlier adverse population is overwritten.

| Plain population | Executions | Active throughput ratio | Median active p99 ratio |
| --- | ---: | ---: | ---: |
| Original forest 512 square | 8 | 1.341041 | 0.665831 |
| Original fungal 512 square | 8 | 0.987162 | **1.252272** |
| Registered follow-up fungal 512 square | 16 | 0.996558 | 0.743079 |
| Registered follow-up fungal 1024 square | 16 | **0.984334** | 1.005868 |

The follow-up contains four balanced blocks per extent. The 512-square active
throughput ratios by block are 0.831991, 1.055150, 1.076852 and 0.963172. This
variation limits the generality of any local speed estimate. Pooling all 24
fungal-512 executions gives active retention 0.982191 and active-p99 ratio
0.881081; pooling does not erase the original adverse tail or the per-population
results. The 1024-square result includes a measured 1.5666% active median cost.

The separate exact-source census proves bounded work elimination:

| Population | Extra epoch scans | Avoided literal calls | Fraction of original literal calls | Avoided planners / original planners | Avoided blocked proposals / original blocked proposals |
| --- | ---: | ---: | ---: | ---: | ---: |
| Forest 512 square | 374,556 | 306,720 | 0.3296% | 238,830 / 63,052,556 (0.3788%) | 586,609 / 142,928,920 (0.4104%) |
| Fungal 512 square | 65,350 | 40,883 | 1.6113% | 28,287 / 2,115,259 (1.3373%) | 28,495 / 2,549,757 (1.1176%) |
| Fungal 1024 square | 337,249 | 230,058 | 1.8314% | 156,731 / 10,497,214 (1.4931%) | 165,780 / 12,812,080 (1.2939%) |

Every growth write, nutrient uptake, relay write, relay credit and unsupported
retirement count remains equal in each diagnostic pair. No simulation visit,
scheduled core, dirty region, invalidation or mature-state boundary changed.
No auxiliary or persistent production storage was added; the recorded native
storage estimates are identical. These facts establish the mechanism's scope.
They do **not** causally explain a 34% forest speedup from a 0.33% call reduction.
The instrumented forest execution phase was adverse, 35.7936 to 48.6748 seconds;
the instrumented fungal execution phases improved about 1.3% and 5.8%. These
observer-bearing runs remain diagnostic, including their adverse result.

Semantic development evidence consists of 32 matched trajectory processes,
16 source comparisons and 16 worker comparisons. Each set compares 432 complete
snapshot files and 1,344 trace observations. The later mutation renewal passed
33,179 checks, 3,190,392 verified cache hits and 12,463 epoch releases. It covers
signed seams, byte/packed geometry, source and neighbour erasure, finite donors,
repeated edits, epoch wrap, transient masks, all pressure variants, inertial
fallback and Wave's owner-before-cellular invalidation. Wave compares complete
stored tuples and retained flux across requested one/four-worker configurations;
its unsupported Restore remains unsupported. The original Wave execution did
not print actual participants; the following observer-only source amendment now
prints them for the cumulative qualification campaign.

The principal must decide whether this small refinement merits admission in the
cumulative implementation. All ordinary, original cost/maturity, large-forest,
cross-platform and runtime-publication gates still require execution on that
combined source. If the refinement is rejected, preserve the full experiment
and retain its independent mutation coverage where applicable. No scientific
contract is changed by either disposition.

## Final-source mutation invocation

The inherited hosted source job executed the residency sanitizer and an
ordinary mutation build through `tools/megaflora002/qualify.py`. It did not run
that fixture with literal-on-hit verification and explicit epoch-release census
coverage. The cumulative workflow should call the following dedicated runner
after committing the complete candidate; it authenticates its own Python inputs
and archives the native sources and apparatus from that same commit:

```sh
python3 tools/megaflora_performance/mutation_oracle.py \
  --source-sha "$GITHUB_SHA" --compiler g++-13 \
  --output evidence/botanical-mutation-oracle --timeout-seconds 1200
```

The callable tool retains fixed 1,800-second compiler-step watchdogs and a
1,200-second native execution allowance. The enclosing job watchdog remains
applicable. `--sanitizers` enables ASan/UBSan; the ordinary invocation already
enables the literal-on-hit and neighbourhood read oracles in every translation
unit. MSVC is supported through `--compiler cl --static-runtime`. Its timing is
diagnostic and never contributes to the production performance threshold.

The reader requires all 19 geometry/backend/configured-worker receipts, including
both Wave configurations, substantial cache reuse and a nonzero number of exact
epoch releases. It records actual worker participation separately; serial
execution reports zero dispatched worker threads. The original Wave persistence
restriction remains explicit. Complete sources, compiler flags, binary identity,
output log, coverage and host identity remain under the output directory.

The source-scope companion adds the explicit 004 mission to the existing exact
transition guard, admitting only `world.cpp`, `world.hpp` and the optional census
header under that mission. It leaves the global native path set unchanged and
does not register a transition automatically. The principal must bind the final
retained implementation commits, exact byte hashes and committed audit records.
Separate ordinary-dispatch fragments require their own deliberately enumerated
source scope; the botanical companion grants no wildcard permission.
