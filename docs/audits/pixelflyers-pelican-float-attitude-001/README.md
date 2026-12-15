# Pelican float-loss attitude investigation (2026-12-15)

This is dated evidence for the `test_aircraft_hydromechanics.gd` gate "real float loss
changes actual immersion and attitude". It grants no merge, Ready, publication or
qualification. The owner keeps #1013 integration, hosted qualification and Windows. All
runs here are isolated Linux headless; no Windows or rendered run was made.

## Identities

| Item | Value |
|---|---|
| Base | `codex/recover-air` at exact `ee90cffef15b116de2c8416861fa249ed8b7e4b3`, in a separate WSL worktree. The owner's checkout was not touched, and the branch head had already moved to `986563538`. |
| Committed Linux native at `ee90cffe` | `fd2fffd4…`. Provenance does not match the sources (`check_repository`), and it lacks `CyberAircraftStructure`, so the test cannot run on it ("Actual native aircraft geometry and pinned Rapier required"). |
| Native built from the exact `ee90cffe` sources (godot-cpp as used for #1040/#1042, 2 jobs) | `8b2858b22a361babc9361a4dfb58531de44bcba59849f4391004d827d828833c`. Used for every result below unless noted. |
| Lab native `lab1` (diagnostic switch only) | `eb7987802de77660ea1f64db8b120997b05471ed6f968cb1de18c5966bf2f928` |
| Rejected global-v1 native `fix1` | `9ebb5e01a05097c970c4df131c80859e1909c6b6e435cd17ea4b6cba5e7de9c4` |
| Rapier Linux | `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e` (pin unchanged) |
| Godot | 4.7-stable official, headless |
| Candidate | branch `claude/pelican-water-contact-001`, commit `fd998140f`. Catalogue and a new test only; it uses the exact-source native `8b2858b2…`. |

Raw per-tick reports are in WSL at `/home/i/air-001/runs/<label>/report.json` (147 MB in
total; not committed). [tools/](tools/) holds the exact scripts and
[results.txt](results.txt) the command results.

## Does it reproduce?

Yes, deterministically: two runs give identical results.

- **Checks:** 31,726, with one failure: "real float loss changes actual immersion and
  attitude". Every other assertion passes, including Water custody, the 352 pending
  pontoon cells, the mass and inertia ledgers, and full-immersion hydrostatic exactness.
- **End attitude at 600 steps:**

  | Case | Angle | y |
  |---|---|---|
  | Intact | 0.0854 rad | 119.79 |
  | Damaged | 0.2579 rad | 128.41 |

  |Δangle| = 0.1725, against the required > 0.2. The immersion part passes (Δy = 8.6 > 5).

## What the histories show (ticks 300–599)

Source: [histories.txt](histories.txt). Weight is m·g·dt with g = 156.

| Case (exact `ee90cffe`) | Buoyancy / weight | Non-hydro contact path / weight | Buoyancy torque | Contact torque | Late angle range |
|---|---|---|---|---|---|
| Intact | 0.759 | 0.229 | −10.31 | +10.51 | 0.053–0.095 |
| Damaged | 0.859 | 0.135 | −1.18 | +1.11 | 0.256–0.264 |
| Heavy ballast | 0.825 | 0.163 | −5.69 | +5.99 | 0.078–0.121 |

- **The contact path supports the hull.** The non-hydro part of the coupling row is the
  LA-SELECTIVE legacy, event and passive contact response, including Water
  contact/arrival impulses. For a v1 hydro owner it carries 14–23% of the weight and
  supplies a torque that almost exactly cancels the buoyancy torque.
- **Mass properties are consistent.**

  | Case | Mass | Inertia | Local COM |
  |---|---|---|---|
  | Intact | 5.024 | 740.6 | (3.46, 2.89) |
  | Damaged | 3.577 | 422.1 | (4.86, 0.83) |

  They are constant through each run. Removing the bottom pontoon raises the COM, as it
  should.
- **Cadence is clean.** There is one coupling row and one manual step per tick, with no
  position corrections.
- **Water custody** closes in every case.

## Phase sensitivity

The initial height was offset by −4 to +4 cells. Each row gives |Δangle| at tick 599 and,
over the late window, the share of ticks with |Δangle| > 0.2.

| Offset | Exact `ee90cffe` | Candidate |
|---|---|---|
| −4 | 0.213 (56%) | 0.539 (100%) |
| −2 | 0.185 (23%) | 0.565 (100%) |
| −1 | 0.177 (5%) | 0.561 (100%) |
| 0 | 0.172 (6–12%) | 0.540 (100%) |
| +1 | 0.184 (9%) | — |
| +2 | 0.153 (0%) | 0.578 (100%) |
| +4 | 0.184 (0%) | 0.580 (100%) |

The damaged hull is steady, while the intact hull rocks by about ±0.02–0.03. On the exact
base, the mean Δ (0.164–0.204) therefore straddles 0.2, and the pass or fail outcome
depends on phase. On the candidate the minimum over ticks 540–660 is 0.50.

## Causal tests

These are diagnostic-only inputs to a generated copy of the test
(`tools/air_mkdiag.py`). The original test file is unmodified.

| Arm | Intact late angle | Damaged late angle | Δ at 599 | Full original assertions |
|---|---|---|---|---|
| Exact | 0.076 | 0.258 | 0.172 | 1 failure |
| Apply hydro wrench only (contact path stripped) | 0.094 | 0.696 | 0.616 | — |
| Zero hydro torque only | 0.093 | 0.105 | 0.033 | — |
| Lab: v2 Water-contact exclusion applied to v1 | 0.103 | 0.689 | 0.616 | **pass** |
| Pelican under the existing maritime-v2 policy | 0.112 | 0.655 | 0.540 | **pass** |

- **Causality.** The attitude change comes from the buoyancy torque: zeroing it removes the
  change. The legacy Water contact path opposes it, and stripping that path restores the
  change. This is a controlled intervention, not a correlation.

## Independent physical witness

[witness-python.txt](witness-python.txt) and [witness-gdscript.txt](witness-gdscript.txt).
The witness uses no simulator force. It finds the quasi-static floating attitude from:
- the actual structure cells (the grid-to-body mapping was checked against the snapshot
  collision rectangles, with 0 mismatches);
- the actual mass and local COM;
- the model's own displaced-solid buoyancy law (ρ = 0.02);
- a flat waterline.

| Case | Witness angle | Submerged area needed |
|---|---|---|
| Intact | 0.183–0.186 | 251 |
| Damaged | 0.714–0.72 | 179 |

The witness therefore predicts Δ ≈ 0.53. The 0.2 gate is physically justified, not
suspect. On the exact base the hull floats high: wet area 190.7 against 251 intact, and
153.7 against 179 damaged. That is because contact supports part of the weight.

## Diagnosis

**Not a shared-dynamics bug.** The v1 policy keeps the legacy per-cell Water reaction by
design: `test_pixelboats_maritime_hydrodynamics` asserts "legacy v1 retains its original
Water reaction as a matched control". Making the exclusion global (`fix1`) breaks that
qualified control, so it is **rejected**.

**The defect is a configuration mismatch.** The Pelican's catalogue entry has no hydro
`model`, so it silently runs v1 while its description promises "displaced-volume
buoyancy".

**Smallest scoped fix (`fd998140f`):**
- The catalogue accepts an optional hydromechanics `model`, limited to the two existing
  qualified policies.
- The Pelican selects `maritime-v2`.

There are no native, Water, Rapier, PixelBoats, threshold or fixture changes.

**Regression.** `test_aircraft_hydrostatic_witness.gd` reuses the original cases and
checks that:
- contact support is below 3%;
- hydro support is 95–105%;
- each simulated late attitude is within 0.15 rad of its witness;
- the witness Δ exceeds 0.2.

It fails on `ee90cffe` (5 failures) and passes on the candidate.

## Tradeoffs and limits

- **Livelier flotation.** Without the legacy contact damping, the Pelican floats more
  lively: intact late angle 0.04–0.17 against 0.05–0.095, and Unweight ±0.2 against ±0.01.
  All original bounds still pass (intact end |v| = 4.1 against < 8).
- **Save compatibility.** The Pelican's definition hash changes. Workbench setups saved
  with the old hash are refused with the existing explicit "Definition changed for
  pxf_pelican. Reload definitions…" message; there is no silent migration.
- **Other v2 behaviour.** v2 also brings its distributed maritime forces and flow
  following. Only the cases in this test, plus `test_catalogue_flight`, were checked.
  Rendered tests (`test_aerogenesis_water_rendered`, `test_renaissance_rendered`) and
  Windows were not run.
- **Pre-existing failure.** `test_sustained_expedition` fails identically on both trees
  when run without its route argument.
- **Witness assumptions.** The witness ignores surface rise and dynamic effects, so its
  intact angle (0.18) is above the simulated 0.11. The regression allows 0.15 rad.
