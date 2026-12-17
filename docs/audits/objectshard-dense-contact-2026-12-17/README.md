# OBJECTSHARD-DENSE-CONTACT-RESEARCH-001 evidence record (2026-12-17)

Research only. **Production source is unchanged** on this branch; no merge,
publication, CI dispatch or default change. Base: Codex's application commit
`535530b529e6b2c82154cf80df6bb834d7f84c84` (lever contact handling over
sleeping weight); branch `claude/objectshard-dense-contact-research`.

## Builds and identities

- WSL2 Ubuntu 24.04, `g++-13` 13.3.0 (toolchain drift allowed, not a release
  build); Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux `e2be5d38…`, headless.
- The Linux binary committed at `535530b5` (`ad02bdf4…`) predates the lever
  integration (last changed at `b67ab22ab3`); it has no `orthogonal_owner_ties`
  and reproduces the old Tower holds. All conclusions below use builds from source:
  - `535530b5` source: `75e7667592814f565954c3d9e7cd39598e6819c646024782c0382f69a0e4f31c`.
  - `535530b5` source + scratch stderr witness (`tools/objectshard_m5/dense_contact/apply_scratch_witness.py`,
    applied to a copy only): `b30b29bdb251a5fb855d02de9474d885cd609b2633ba623376928d8f6d39db97`.
  - `6f60f4f4` + read-only `last_refusal` (before the lever rule): `8717187edcb9c0e4dba4c55201fdf2c4bc3c1f65e944b9b8ff21027cb4714ae6`.

## Routes and first refusals

Probe: `godot/tests/probe_object_shard_dense_contact.gd` (last user arg is JSON).
Tower order follows Codex's probe175: routes 1–4 (1, 3 compact; 2, 4 native),
shelf 0 at tick 700, shelf 1 plus compact cut of module 6 at the late tick,
1,800 steps, one worker, four segments, Jam Off. Summaries in
[route-witnesses.json](route-witnesses.json).

| Route | Pre-lever build | `535530b5` source |
| --- | --- | --- |
| Tower late 693 | hold at tick 928 | **completes 1,800** (1 orthogonal tie resolved) |
| Tower late 694 | completes | completes |
| Tower late 701 | hold at tick 1,423 | **completes 1,800** (2 resolved) |
| Loaded Levers, 2 segments | — | hold at tick 203 (82 after the cap removal) |

**Tower 928 / 1,423** (pre-lever build): the same owner-contact tie, both times
at carrier (183,180) moving left-down (q (−5, 45−4/15) and (−8, 69)), entry 0,
touching the owner face (182,180) normal (+1,0), its corner (182,181), and a
live rubble claim below (183,181) normal (0,−1) → `native_contact_incompatible_tie`.
This is the orthogonal peer/owner tie class already resolved by the lever rule.
Geometric/simultaneous-contact, not numerical; now closed on `535530b5`.

**Loaded Levers, 2 segments, tick 203**: `protected_motion_claim` /
`contact_quantization_adds_energy` (all five production candidates). Witness
([chain-witness-lines.jsonl](chain-witness-lines.jsonl), record 1):

- Owner: the 56-unit coherent block left on lever 2, velocity (−1.909, 0.544),
  ω −0.248, contact normal (−0.980, 0.201), fraction 0.350, chain axis −x,
  8 members, cells (251..244,153).
- Member x velocities q256: −28, −22 ×6, −26. The exact simultaneous solution
  (`chain_response_axes`, 6 active constraints) gives the rear seven the common
  −160/7 = −22.857 q, leaves the front one separating, and gives the body
  **zero impulse** (λ₀ = 0). Energy 1021.7408 → 1020.8933 (dissipative).
- Quantization is shared-direction per axis: nearest/ceil (−23 ×7) gains
  x-momentum and energy (1021.9077 > 1021.7408); floor (−22 ×7) loses momentum
  the body would have to supply by pulling (`BodyTension`). The x lattice
  (0.234 cells/s) is 15× coarser than y (1/64 cells/s).
- Classification: **numerical projection** of an inelastic rubble-on-rubble
  merge onto the velocity lattice. Not a geometric jam (destination found), not
  budget, not ordering (the body is not part of the response).

## Offline lab

`tools/objectshard_m5/dense_contact/chain_quantization_lab.cpp` with the
production headers. Commands (WSL, repository root `$R`):

```sh
g++-13 -std=c++20 -O2 -I$R/native/include $R/tools/objectshard_m5/dense_contact/chain_quantization_lab.cpp -o lab
./lab --witness                                   # 3 deterministic witnesses, exit 1 on failure
./lab 200000 < $R/docs/audits/objectshard-dense-contact-2026-12-17/chain-records.txt
```

Candidate: **momentum-exact split quantization.** For each maximal run of equal
desired velocity (a merged block of the simultaneous solution), keep the run's
exact integer sum of lattice quanta along the chain axis (its internal impulse
conserves momentum; a run touching the body rounds its sum and the body takes
the exact reciprocal, trying nearest then floor/ceil); give the floor value to
every member and one extra quantum to the front-most members, so neighbours
only separate. Same admission as production: no chain tension, no tensile body
impulse, `energy_check`.

[lab-output.jsonl](lab-output.jsonl), seed 20261217:

| Set | Cases | Production | + jam split | Split | Production first, split fallback |
| --- | ---: | ---: | ---: | ---: | ---: |
| Real Workshop chains (levers 2/4 seg, Tower 693; the tick-203 refusal appears twice) | 48 | 46 | 46 | 48 | **48** |
| Fuzz: n 1–24, random cardinal axis, normals within ±69°, moving and spinning bodies | 200,000 | 172,915 | 177,248 | 199,871 | **199,999** |

Split invariants over all cases: zero chain tension, zero tensile body impulse,
every accepted result within one quantum of the continuous solution, total
momentum error ≤ 9.5×10⁻⁵ (binary32 body storage only). On its own it refuses
128 fuzz cases that production accepts (all energy: a coarse body-run rounding),
so it is only a fallback. The one case neither accepts is a grazing push
(λ₀ 0.28, body mass 363) where a single quantum of the body run exceeds the
dissipation; it remains a refusal.

Witnesses ([lab-witness.json](lab-witness.json)): W1 reduced tick-203 chain —
production and jam split refuse with `Energy`; split gives −22, −23 ×6, −26,
exact momentum, dissipative. W2 separating chain — unchanged. W3 real push —
resolves with no tension and no pulling.

**Sequential vs simultaneous.** A one-pass sequential pairwise inelastic merge
(body outward) still leaves approaching pairs in 7 / 48 real chains and
170,130 / 200,000 fuzz chains, and its result depends on order. The production
continuous response already solves each chain simultaneously and exactly; the
defect is only in its lattice projection.

**Cost** (per chain, mean ns): continuous solve 278 / 519 / 2,602 / 26,561 for
n = 1 / 4 / 16 / 64; production quantization 174 / 231 / 553 / 1,452; split
plus checks 49 / 70 / 166 / 423. Split is O(n) and runs only after production
refuses, so steady-state cost is unchanged.

## Recommendation (for Codex, not applied)

**2026-12-17 follow-up:** implemented as
[OBJECTSHARD-SPLIT-ROUNDING-001](../../operations/objectshard-split-rounding-001.md).

In `native_contact::quantize_chain_response`, after the existing five
candidates (and the opt-in half-step split) all fail, evaluate one more
candidate: the momentum-exact split above, built from the continuous
response's merged runs, with the body-touching run trying nearest, floor and
ceil of its integer sum. Accept it only through the unchanged tension, body
tension and `energy_check` gates. Default-on is justified: it never changes an
accepted outcome (production first) and replaces a refusal with an exact-momentum,
non-energy-increasing lattice response. Keep a switch for the incumbent control.
Regression: `--witness` W1–W3 plus a native lane test reproducing the levers
chain; then re-run Loaded Levers 2/4/8 segments and the Tower set.

## Remaining risks

- Real chain-response data is sparse (48 samples, 2 refusals); the fuzz
  distribution is synthetic.
- The grazing-push residual (≈1 in 200,000) still refuses.
- The levers route after tick 203 was not run with the candidate in place;
  later holds of other classes (e.g. `peer_contact_holds`) may follow.
- The ±1 quantum split separates equal neighbours by one quantum (0.234 cells/s
  in x); visually this is a slight spreading of a merged pile, not a jump.
- No Windows run; the committed Linux runtime at `535530b5` is stale relative to
  its source, so runtime-based routes need a rebuilt binary.
