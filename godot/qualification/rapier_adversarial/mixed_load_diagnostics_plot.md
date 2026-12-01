# Mixed-load evidence plate

`mixed_load_diagnostics_plot.py` renders the retained compound and single-collider
matched pairs as an optional research figure. It runs no engine and changes no
qualification thresholds. Its output does not establish graphical Godot or
production architecture acceptance.

The current reader admits the two retained fixture revisions listed in
`ADMITTED_FIXTURES`, the pinned Linux Godot 4.7 executable and Rapier runtime
identities, and the local matched-pair receipt layout. A new fixture revision or
a different campaign layout requires an explicit reader review. It never
executes the source copied into an evidence bundle.

## Generate the plate

Python 3.10 or later is sufficient for evidence validation. Rendering additionally
uses an existing `matplotlib` installation; no production dependency is added.
Run from the repository root, with the two complete retained evidence
directories available:

```sh
python3 godot/qualification/rapier_adversarial/mixed_load_diagnostics_plot.py \
  --compound-dir /evidence/mixed-load-direct16-v1 \
  --single-dir /evidence/mixed-load-single-collider-direct16-v1 \
  --output-dir /evidence/visuals/plate-v1
```

Use `--validate-only` without `--output-dir` to check the inputs without loading
matplotlib. Existing output directories are rejected to preserve earlier renders.
Each successful render writes:

- `mixed_load_plate.svg`, with vector geometry and editable text;
- `mixed_load_plate.png`, at 180 DPI by default (`--dpi` accepts 72–300);
- `plotted_data.json`, containing the actual witness checkpoints, case outcomes,
  counts, latency quantiles and receipt/sample identities;
- `manifest.json`, binding every consumed input, generated output and the exact
  renderer source by SHA256, with Python/matplotlib versions and rendering scope.

The manifest starts incomplete and becomes complete only after both images and
the plotted-data file exist. The retained input identities are also printed on
the plate. These hashes establish consistency with the supplied evidence; they
are not an independent signature of the machine that produced it.

## What the panels show

The first two panels show recorded position and velocity at every 15 completed
requested turns, plus an explicitly calculated analytic reference at those same
times. Actual observations are separate points, with no lines, interpolation or
invented intermediate motion. The renderer combines the two geometries' witness
markers only when their recorded position and velocity sequences are exactly
equal. Both original sequences remain in `plotted_data.json`.

The frozen controls execute the first 30 integrations and retain 180 completed
turns in these inputs. The plot verifies that precise semantic flag sequence,
the matched initial 30 state digests, the subsequent constant physical digest,
the registered cutoff contact witness, and the original position/velocity
failure signatures. Continuing to observe stale contacts cannot establish that
the world continued integrating. This witness concerns its own body in the
loaded world; it does not establish fairness across every contact island.

The timing panel recomputes nearest-rank p50, p95, p99 and maximum from the live
cases' actual samples after the 30-turn warmup. Frozen control service-call
times are excluded because they represent no post-cutoff physics integration.
The adjacent count panel shows total registered shapes and the load bodies'
reported contact points at turn 30. Reported points can include duplicate
body-side observations and are not unique contact-pair counts. The compound
performance failure is retained; these serial cloud observations do not isolate
a causal speedup factor.

The lower panels reconstruct the final pile from the recorded, quantized final
body poses and the collider dimensions in the admitted source. Each rectangle
uses its actual final translation and rotation. The source's compound tiles
exactly cover the same 8-by-8 footprint as each single-collider reference body.
The final projection must reproduce the last sample's state digest before it
can be drawn. These are reconstructed diagrams, not engine screenshots. The
isolated witness lies outside the cropped pile view.

## Exercise the evidence checks

The companion script uses copies of the supplied real evidence to check rejection
of stale hashes, a missing identity binding, missing physical oracle invocation,
an unbound final pose, an invented semantic integration, a relaxed physical
threshold and an unrelated control failure. The latter changes update ordinary
artifact hashes so the physical and semantic checks must detect the defect.
The original inputs are checked again afterward.

```sh
python3 godot/qualification/rapier_adversarial/mixed_load_diagnostics_plot_test.py \
  --compound-dir /evidence/mixed-load-direct16-v1 \
  --single-dir /evidence/mixed-load-single-collider-direct16-v1 \
  --report /evidence/visuals/integrity-tests-v1.json
```

This integrity suite requires no engine or plotting package. Its report clearly
labels the corruptions as synthetic tests and records all original input hashes.
It does not replace the laboratory's shared receipt reader, physical regression
tests or platform qualification.
