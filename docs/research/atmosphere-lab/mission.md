---
title: ATMOSPHERE-LAB-001 mission and evidence
status: Current
document-kind: reference
scope: Draft-HOLD atmospheric research source, representation choice and cloud qualification; excludes owner flight-feel acceptance
canonical-for: [atmosphere-lab-evidence]
last-reviewed: 2026-12-01
related-documents: [../../systems/atmosphere-lab.md, ../../operations/atmosphere-lab-evaluation.md, wind.md, clouds.md, plumes.md]
---

# ATMOSPHERE-LAB-001 mission and evidence

**Research / Draft-HOLD.** This laboratory gives PixelFlyers a reusable spatial
environment without taking ownership of aircraft forces, native materials,
Rapier, destruction or game design. Source is on
[`research/pixelflyers-atmosphere-lab-001`](https://github.com/techrote/cybersand/tree/research/pixelflyers-atmosphere-lab-001),
with [draft PR #828](https://github.com/techrote/cybersand/pull/828).
The handoff owner is `PIXELFLYERS-AEROGENESIS-001` or an explicit successor.

The [system contract](../../systems/atmosphere-lab.md) owns interfaces and limits;
the [evaluation guide](../../operations/atmosphere-lab-evaluation.md) owns launch
and controls. This record owns experimental disposition and executed evidence.

## Source identity and execution scope

The accepted-main starting point was
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
PixelFlyers donor PR #820 was read at
`72bdd54d154520fe40944d00aa50cbd2754b51d1`; its positive-down cells/second convention
informed the neutral seam. No donor flight implementation was imported.
The mission used one principal and exactly three concurrent specialist agents:
wind/terrain, clouds/vapour, and combustion/particulates.

Wind, particulate, and cloud/source components were delivered independently in
`ccc85ea5a94cb6bea18966439d4ebba8f2a3cd0e`,
`8af66f1131894c41198c8a7d42f3dd3540817a0d`, and
`afc9e68b864e15b509626a48f245c12d5a87f4df`.
The recovered composition, thirteen specimens, evaluator, air-query and integration
regressions were published in `abe7e5a8d3369b5f932e3b2879a7fc1ead898cb1`.

Cloud executors reset during delivery preparation. Published components survived;
some uncommitted integration and harness files required reconstruction. Earlier
development results do not qualify reconstructed source. Fresh runs use manifests
containing every staged input hash, the exact runtime, source commit and dirty-state
disclosure. Failed and partial campaigns remain separate from final evidence.
The runtime is the repository-pinned official Godot
`4.7.stable.official.5b4e0cb0f`, not the host's unrelated default installation.

## Representation decision

| Candidate | Useful property | Cost or loss | Disposition |
|---|---|---|---|
| Full coarse world vector grid | Simple direct interpolation | Storage and update work grow with world width; distant history still needs policy | Rejected for default ownership |
| Procedural analytical primitives | Pointwise queries anywhere, coherent flow, no activation seam | Bounded primitive visits per query; authored terrain approximation | Selected for authoritative environmental velocity |
| Local tiled/scalar field | Growth, mixing, condensation, evaporation and rain-like conversion | Dynamic state is local; finite differences and semi-Lagrangian transport dissipate detail | Selected for clouds and humidity |
| Sparse active volumes/puffs | Natural smoke, dust and exhaust lifetimes; low empty-space cost | Pool overflow/discard, no pressure solution, inspection costs scale with active puffs | Selected for particulates |
| Hybrid field and particles with derived velocity cache | Shared wind and bounded local work; components remain separable | Spatial interpolation and at most two-tick age in cached transport | Recommended composition; direct mode retained as a control |

This is not a general CFD solver. The global field combines prevailing flow,
altitude shear, compact gusts, vortices, thermal columns and downdrafts. Three
analytic stream-function scales provide coherent curl turbulence; only that term
is divergence-free. The complete authored velocity need not conserve mass.
Ridge lift follows a prescribed compact ridge slope, with a lee rotor;
valley channeling, canopy disturbance and sea-breeze proxies use bounded kernels.
Native terrain and Water are not sampled automatically.

Clouds transport humidity, condensate, precipitation and temperature anomaly in a
bounded double-buffered scalar window. Saturation depends on temperature and
altitude/pressure proxies, with finite condensation, evaporation and decay.
Puffs use a packed fixed-capacity pool with finite source and particle lifetimes,
wind transport, spreading, cooling, buoyancy and settling. Smoke, dust, ash,
exhaust and optically transparent clean heat retain distinct profiles.
No source transfers conserved native material or claims predictive meteorology.

## Research grounding and deliberate approximations

[Bridson, Hourihan and Nordenstam's curl-noise paper](https://www.cs.ubc.ca/~rbridson/docs/bridson-siggraph2007-curlnoise.pdf)
motivates coherent procedural flow from a curl rather than independent random
velocity samples. This implementation uses a small sinusoidal stream function;
it does not implement that paper's full noise or boundary construction.

[Harris and colleagues' cloud-dynamics work](https://markmark.net/cloudsim/harrisGH2003.pdf)
provides context for transported moisture and phase exchange. The laboratory's
fixed-budget scalar rules are a game approximation; it does not reproduce their
fluid equations or claim the same physical result. Detailed laws, capacity
receipts and source-specific limitations live in the [wind](wind.md),
[cloud](clouds.md) and [particulate](plumes.md) research notes.

## Qualification apparatus

The [standalone stager](../../../tools/atmosphere_lab/stage.py) copies only these
GDScript modules, scene and fixtures into a fresh project. No native GDExtension
or Rapier binary is required. The [qualification harness](../../../tools/atmosphere_lab/qualify.py)
requires successful process exit, exactly one typed summary from the expected
suite, positive assertions, no failures and no Godot error lines. It retains
original logs, per-case commands/timeouts and source/runtime hashes.

The [capture harness](../../../tools/atmosphere_lab/capture.py) requires a real
graphical display, exact specimen/tick/mode/dimensions, a decoded PNG and matching
per-image receipt. Thirteen natural specimens plus three diagnostic captures
exercise wind, lift, cloud density and heat presentation. Python harness
regressions include malformed summaries, mismatched identities and damaged images.

The scoped [GitHub-hosted workflow](../../../.github/workflows/atmosphere-lab.yml)
runs the laboratory while the PR remains Draft. Linux and Windows qualify their
own semantic replay; cross-platform bit identity is not promised. Windows packaging
tests invoke the actual extracted generated launcher, including refusal cases,
from paths containing spaces and a different working directory.

The replacement local executor refuses graphical display-server sockets. Local
headless evaluator checks exercise scene and input code but are not pixel evidence.
Actual rendered specimens and portable Windows launch evidence are assigned to
the hosted jobs. No owner physical Windows evaluation or flight-feel claim is made.

## Evidence ledger

The complete local software campaign tested clean source
`872020345ef9ea8dd77afb64db9d38e1e39f045c` on Linux x86_64 with pinned Godot 4.7.
**All eleven suites passed, with 1,220 assertions.** The
[source manifest, commands, complete structured results and receipt](evidence/software-8720203.json)
bind the result to actual bytes; each retained original log has its SHA256 in that
receipt. The Python acceptance harness separately passed sixteen tests, including
parameterized malformed-summary and damaged-image cases.

| Suite | Assertions | Qualification scope |
|---|---:|---|
| Wind | 264 | Seeded coherent flow, sign conventions, finite sources, bounds and terrain proxies |
| Clouds | 150 | Scalar sources, phase exchange, drift/decay, focus continuity and deterministic state |
| Plumes | 212 | Source lifetime, advection, buoyancy/settling, bounded pool and optical integration |
| Source bridge | 134 | Copied event validation, mappings, bounded batches and partial admission |
| World | 173 | Thirteen specimens, replay, capacity, clock, query ownership and quarantine |
| Air query | 24 | Full 1,024-puff fixture; 1,000 air-only queries avoid any puff-pool scan |
| Velocity cache | 47 | Affine interpolation, finite-capacity admission and failed-rebuild publication |
| Composition edges | 57 | Huge finite input, transactional configuration and analytic mode without unused cache |
| Evaluator | 58 | Scene/input behavior, diagnostics and reset consistency; headless, not pixels |
| Performance | 66 | Fixed-population workloads, cache accuracy/cost and observed packed buffers |
| Traversal | 35 | Long run, distant activation, world-width comparison and source retirement |

The [repository receipts](evidence/repository-8720203.json) record passing current
documentation, repository identity, provider/scheduling policy, and retained M11
integrity checks. Native/Rapier LFS binaries were deliberately not materialized
for this independent lab; that check is not native runtime acceptance. An initial
repository check refused missing companion expected-fact files; restoring the
pinned companion at `6a58311982941b75f46e22109a0829e5acb83c7e` resolved it without
changing a gate. Both outcomes are retained.

The new atmospheric retrieval question reaches its canonical contract at rank
one. The unchanged frozen set reaches 31/33 canonical documents in its top five;
the existing Q19 and Q32 misses remain visible. Retrieval rank is not answer
correctness.

[Hosted campaign 46557603152](https://github.com/techrote/cybersand/actions/runs/46557603152)
tested the same source. Windows passed all 1,220 software checks and all thirteen
actual extracted-launcher cases, including changed/missing payload refusals and
real engine exit-code propagation. Linux passed all sixteen decoded 1440 × 900
graphical captures on X11/llvmpipe. These are source-specific intermediate results.

The Windows capture gate correctly **failed all sixteen images**: the hosted
desktop clamped the window, yielding 1028 × 642 frames. The failed artifact and
original logs remain attached to that run. The subsequent capture-only fix renders
at an exact 1440 × 900 base viewport, independently of the smaller OS window,
while recording actual window dimensions separately. This follows Godot's
[documented viewport stretch behavior](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html).
The strict image-size assertion is retained.

Visual review also found that uniformly high humidity in several authored weather
scenes condensed across the entire active rectangle, creating a soft fog box.
The revised specimens use localized wet volumes and source-driven humidity to
form cloud structure. The thermal-street dose is strengthened locally so rising
columns still develop clouds at tick 240. Cloud laws and residency budgets are
unchanged. The density diagnostic now separates blue-to-amber cloud extinction
from natural shading and violet puffs.

### Qualified hosted checkpoint

Clean source `710e304bd87f1844a851a53d0e05ab7ed82c01a8` passed
[hosted campaign 46560373685](https://github.com/techrote/cybersand/actions/runs/46560373685)
on both Linux and Windows. The [retained checkpoint index](evidence/hosted-710e304.json)
records source hashes, artifact identities, campaign receipts and individual image
hashes. The accompanying
[Documentation/provenance run 46560373690](https://github.com/techrote/cybersand/actions/runs/46560373690)
also passed, including current documentation, provider/action syntax, retained M11,
repository/LFS identity and retrieval checks. Its historical and source-only
checks do not imply current native runtime acceptance.

| Gate | Linux hosted | Windows hosted |
|---|---|---|
| Godot semantic suites | 11 passed / 1,220 assertions | 11 passed / 1,220 assertions |
| Python harness acceptance tests | 16 passed | 16 passed |
| Endurance route | 18,000 ticks / 600 simulated seconds | 18,000 ticks / 600 simulated seconds |
| Actual rendered specimens | 16/16 decoded at 1440 × 900 | 16/16 decoded at 1440 × 900 |
| Actual extracted portable launchers | Not a Linux packaging claim | 13/13 cases passed |

The graphical campaign captures all thirteen Natural specimens and the additional
vertical-flow, cloud-density and heat modes at tick 240 (eight semantic seconds).
Independent review decoded all 32 PNGs and checked their archive, manifest and
source identities. The cloud bank is localized in clear surrounding air; vapour
forms a curved fading trail; four faint thermal-street cloud groups develop; fire
smoke and ground dust participate in the same wind. The storm frame shows useful
precipitation and flow diagnostics, with a modest cloud at this time. These static
frames complement the dynamics tests; they are not time-series proof by themselves.
Vector and lattice controls are implemented and headless/input-tested, but this
gallery does not separately qualify those overlays enabled.

Windows records a 1028 × 749 OS window while producing the required 1440 × 900
framebuffer. The prior incorrect-resolution failure remains retained. The earlier
captured timing label reads `0.00 ms` because batch capture did not collect the
interactive timing samples; subsequent evaluator source correctly says
`not sampled` when that sample list is empty. The measured performance receipt
below is the timing authority, not either image label.

Review/download routes for this qualified checkpoint:

- [Linux software receipts](https://github.com/techrote/cybersand/actions/runs/46560373685/artifacts/15446086756)
  and [Windows software receipts](https://github.com/techrote/cybersand/actions/runs/46560373685/artifacts/15445053482).
- [Linux rendered gallery](https://github.com/techrote/cybersand/actions/runs/46560373685/artifacts/15445218025)
  and [Windows rendered gallery](https://github.com/techrote/cybersand/actions/runs/46560373685/artifacts/15445972214).
- [Windows portable evaluator and launcher receipts](https://github.com/techrote/cybersand/actions/runs/46560373685/artifacts/15445817655).

The inner evaluator ZIP is `CyberSand Atmosphere Lab 710e304bd87f.zip`, SHA256
`f16df8296cc26740a4552d9035dc60168912b69c87fdb609c57bd9502647b2a2`.
Its launcher qualification covers verification, headless and graphical scene
startup, editor startup, actual exit-code propagation and eight changed/missing
payload refusals, including paths with spaces and an unrelated working directory.
The artifact wrapper has a different digest recorded in the checkpoint index.
Hosted artifacts have thirty-day retention, expiring on 2026-12-31; committed
source, structured local receipts and this checkpoint index remain available.

This is a source-specific qualified checkpoint, not an attestation of future
edits. The draft PR links the latest source-sensitive campaign. The final delivery
retains **Research / Draft-HOLD** and the absence of owner physical flight evaluation.

## Measured performance and traversal

The clean-source local performance fixture warms up for thirty ticks, then measures
300 sequential update calls with the full admitted puff population retained.
Every third tick also updates cloud scalars and the cache. Wall-time measurements
are advisory on a shared cloud host, exclude rendering and aircraft forces, and
are not a guaranteed frame budget or owner-hardware prediction.

| Active workload | Mean update | p95 update | Maximum update | Steady packed bytes |
|---|---:|---:|---:|---:|
| 640 cloud cells / 1,024 puffs / cached | 4.024 ms | 11.446 ms | 19.389 ms | 76,728 |
| 1,280 cloud cells / 1,024 puffs / cached | 5.970 ms | 18.520 ms | 27.057 ms | 98,872 |
| 640 cloud cells / 2,048 puffs / cached | 5.627 ms | 14.205 ms | 21.508 ms | 131,000 |
| 1,280 cloud cells / 2,048 puffs / cached | 6.975 ms | 15.387 ms | 34.842 ms | 153,144 |
| 640 cloud cells / 1,024 puffs / analytic | 12.059 ms | 22.067 ms | 47.495 ms | 74,752 |

A separate representative four-source field compares 2,048 query locations at
three cache pitches. These errors are observations, not universal bounds for
every possible authored field. Aircraft queries always remain direct.

| Pitch | Cached vectors | Rebuild mean | Same-tick RMS error | Maximum error |
|---|---:|---:|---:|---:|
| 32 cells | 805 | 5.310 ms | 0.313 cells/s | 1.062 cells/s |
| 64 cells | 247 | 1.624 ms | 1.172 cells/s | 3.682 cells/s |
| 128 cells | 88 | 0.566 ms | 3.957 cells/s | 11.562 cells/s |

At the recommended pitch 64, cached queries averaged 0.557 microseconds versus
7.241 microseconds for direct evaluation in that fixture. Ages zero, one and two
semantic ticks are recorded separately in the complete receipt. Smaller pitch
buys accuracy at more rebuild work; pitch 128 loses appreciably more structure.
The default 64 is a transport compromise, not a change to the neutral wind query.

The endurance route completes **18,000 ticks / 600 simulated seconds** at a nominal
900 cells/s, including a 7,906-cell single-tick jump and 61 full finite-state
snapshots. It keeps 640 active scalar cells and 247 cached vectors. This route
uses intermittent sources, reaching nineteen observed puffs; dense fixed-pool
stress is the separate table above. All 59 finite wind and 59 plume sources expire,
921 puffs retire by age and 1,116 by residency, and final dynamic counts are zero.
The route activates 396,232 cells cumulatively while retaining only 640 at once.

The same 300-tick local route in 8,192-wide and 524,288-wide worlds produces
matching state and exactly 50,599 direct queries and 48,659 cache samples built
in each. A jump to x=523776 activates only 640 destination cells. Across 3,825
representative direct-field pairs straddling 32-cell boundaries, a 0.02-cell
position separation produces a maximum 0.007146-cells/s velocity difference.
These fixtures distinguish global analytical continuity from explicit local
material discard; they do not promise persistent remote weather.

## Integration recommendation

Adopt standalone `Wind.sample(position, tick)` first when only ambient flow is
needed. It provides velocity, density proxy, positive-up flow and turbulence
without allocating cloud or particulate components. Adopt the composed
`AtmosphereWorld` when material participation or visibility is useful;
its `air_sample(position)` avoids puff scanning but the composed owner still
allocates the scalar window and puff pool. Use copied source observations
through the optional bridge; retain per-target refusal/partial-admission receipts.

Default local budgets are 640 cloud cells, 1,024 puffs, 32 persistent emitters and
247 cached vectors. The packed steady payload is 76,728 bytes: 20,480 scalar bytes,
54,272 puff bytes and 1,976 cache bytes, excluding bounded metadata, temporary
rebuild scratch, snapshots, renderer resources and engine overhead. The cache
can be disabled without changing the aircraft wind query.

Remaining integration decisions belong downstream: force interpretation, native
event sampling and deduplication, persistent remote weather, saved live state,
renderer adoption and aircraft feel. High-speed travel preserves analytical
velocity; it deliberately discards departing dynamic atmosphere and regenerates
distant background without catching up skipped simulation.
