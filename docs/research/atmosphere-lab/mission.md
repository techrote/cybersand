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

Final source-bound qualification and performance receipts are being prepared.
The reconstructed root integration first passed 255 checks across `world`,
`air_query` and `evaluator`, with an explicitly dirty source manifest based on
`afc9e68b`. That narrow development run is not a complete endurance, graphical or
Windows qualification. The final ledger will name the tested source and platform
for each completed campaign, preserving limitations and failures.

## Integration recommendation

Adopt the analytical wind module and `air_sample(position)` first. Consumers can
use local velocity, density proxy, positive-up flow and turbulence without a
cloud renderer or particulate pool. Add the scalar window and puff pool only where
material participation or visibility is useful. Use copied source observations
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
