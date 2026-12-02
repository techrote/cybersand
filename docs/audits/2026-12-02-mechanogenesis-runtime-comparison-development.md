---
title: Mechanogenesis runtime comparison apparatus development evidence
status: Current
document-kind: audit
scope: Historical Linux apparatus development; unqualified local candidate, no owner acceptance
last-reviewed: 2026-12-02
related-documents: [../operations/pixeltanks-runtime-comparison.md]
---

# Mechanogenesis runtime comparison apparatus development evidence

This record preserves development evidence for the neutral full-runtime
comparison observer on 2 December 2026. It does **not** qualify the final
Mechanogenesis candidate or its performance. The candidate native extension was
the local GCC 14 diagnostic build, not the hosted GCC 13 production candidate.
The [current comparison guide](../operations/pixeltanks-runtime-comparison.md)
defines source admission and reproduction.

## Exact observed inputs

| Input | Identity |
| --- | --- |
| Original Genesis | `0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8` |
| Frozen Mechanogenesis project | `dbab9d28149bdae0aa6c2eb4fb844592c53ff97a` |
| Genesis native runtime | `a80f331cb444e6d4df1d66e6d26e4f18317fa1584894f4e7c3e22fb4db672a18` |
| Diagnostic Mechanogenesis native runtime | `58799de03d030e523e02a6389b691c31ce6fc39e8869961486220c4714b71aa8` |
| Shared repaired Rapier runtime | `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a` |
| Godot version | `4.7.stable.official.5b4e0cb0f` |
| Observed neutral GDScript | `aa403e43bee7ed0365f4237d0f5df90a61d9e2ec15af57cd2e7972dcffecc737` |
| Observed Python observer | `a621b54e7c2be7df5373cc06856b55b149c6692c5d15e2b06e1c2a6d01d36582` |

The complete manifests, engine hash, source inventories, configurations and raw
logs are in the mission evidence directory `compare-frozen-development-01`.
The subsequent Python change corrects the Windows Rapier basename to its existing
`libgodot_rapier...dll` name. No Windows execution is claimed by this Linux run.

## Actual runtime coverage

Six matched pairs used the original proving course at 1024 × 512 and Traverse at
8192 × 1024, with one, two and four actual Scout machines. Each machine carried
two authored mass units, witnessed as actual chassis mass 5. Every process
completed 180 settling turns, 30 driving warmup turns and 240 measured turns:
**450 native ticks, 450 direct Rapier steps and 450 coupled semantic turns**.
All twelve processes completed, preserved matching initial material fingerprints
and spawn positions, and retired every admitted body. Source and runtime
identities remained stable during this frozen run.

The primary Traverse machine began in actual Sand at x955.733. Unattended machines
were placed in distant original terrain regions. The corrected footprint-frame
candidate advanced 60.97 cells with one/two machines and 70.86 with four during the
240 measured turns; Genesis advanced 109.97 in each case. The different distance
is retained. These are matched duration workloads, not equal-distance or equal-law
claims. Candidate Traverse measurements relocated 528 native cells for one/two
machines and 562 for four; maximum retained soil history was 120/120/200 columns.

The following numbers demonstrate complete timing capture and preserve its
observed tails. They are **development observations under concurrent hosted
work**, not final comparative performance or owner hardware evidence.

| Loaded workload | Genesis full call median / p95 / p99 ms | Mechanogenesis full call median / p95 / p99 ms |
| --- | ---: | ---: |
| Proving, one machine | 1.125 / 2.387 / 4.563 | 1.780 / 2.839 / 4.140 |
| Proving, two machines | 1.748 / 2.524 / 4.133 | 2.771 / 3.194 / 4.464 |
| Proving, four machines | 2.630 / 3.684 / 4.356 | 5.082 / 5.859 / 6.341 |
| Traverse, one machine | 17.590 / 27.035 / 29.310 | 15.415 / 27.440 / 39.181 |
| Traverse, two machines | 16.629 / 25.935 / 31.056 | 18.231 / 28.023 / 34.941 |
| Traverse, four machines | 21.963 / 30.115 / 36.947 | 23.336 / 31.560 / 34.524 |

The raw receipt labels Godot static memory separately from sampled process RSS,
and cold activation separately from measured turns. During measured Traverse,
sampled process RSS was approximately 370–371 MB for Genesis and 378 MB for the
candidate. The process RSS observer samples at 50 ms and can miss short peaks.
No renderer FPS, GPU performance or physical owner acceptance was measured.

## Retained failures and corrections

- Early `compare-development-smoke-03` set the authored initial pose before
  constructor scene transforms were published. The first scene flush restored
  the original depot position, so its ticks did not exercise the intended Sand
  workload. It is superseded: the observer now awaits constructor publication
  and checks the authored pose after the first actual semantic turn.
- `compare-development-smoke-04` did exercise the loaded Sand bed but used the
  older cell-corner orientation. Its selected machine stalled while all three
  clocks advanced. Alpha's footprint-frame correction resolved that reproduced
  stall; the frozen dbab9d281 run above records positive loaded movement.
- The smoke-04 source guard detected concurrent product source changes and
  marked the entire campaign failed. Later development and final qualification
  use isolated frozen worktrees. The source guard was not relaxed.
- One/two/four-machine completeness and matching material fingerprints do not
  imply equal work: Mechanogenesis performs native soil transactions and
  updated locomotion, while original Genesis retains its original behavior.
- Seven evidence admission controls pass: missing completion at zero exit,
  mismatched independent clocks, incomplete timing series, omitted compiled
  soil source, wrong native bytes, unreceipted production mode and incompatible
  workload pairs are refused; percentile checks preserve slow tails.

## Documentation gates and remaining work

Focused retrieval found all six canonical answers within the top five and five
at rank one, including the new comparison question at rank one. Historical M11
integrity passed. Documentation validation retained six pre-existing missing
companion-workspace fact sources; it reported no new local link or corpus error
after registering this guide. Repository checks still report changed unpublished
native runtime provenance in this development checkout. These gates are not
represented as globally green.

The final source-bound campaign must use the actual hosted native candidate
receipt and frozen final product source, retain flat/idle/drive cases and longer
settled workloads, and report improvements and regressions independently of
physical traversal. Platform qualification, actual graphical operation and the
portable extracted Windows archive remain principal integration responsibilities.
