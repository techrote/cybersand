# Live body rotation inputs: isolated experiment

Base source: c877383205797aab4408250f6c942867d93e702b (candidate E).

Disposition: Experimental / Draft / HOLD. No production selection.

The previous exact-zero branch experiment passed numerical and live-body
controls but actual FXC output flattened the branch: all three live pixel
SINCOS instructions remained, with extra comparisons. That branch is not
carried into this experiment.

This candidate adds 35 conditional shader lines. The three original cos/sin
pairs read the same live float uniforms in vertex(), then flat high-precision
float2 varyings carry those values into the unchanged fragment matrix and
half-size comparisons. Pinned Godot 4.7 emits flat highp for these default float
varyings. Native OpenGL's conditional projection is byte-identical to E.
Cross-stage numerical identity is an execution obligation, not a source claim.

The isolated workflow reuses the reviewed own-head Windows producer, unchanged
original strict 106/212 and palette/cache/sampling/emission/history populations,
ordinary default/OFF Main, source/render/regional controls, and the exact prior
23-row live-body fixture and its independent reader. The fixture's historical
body_zero filename describes its origin; its signed-zero, nonzero, live-edit,
extent and invalid-input rows remain unchanged.

All original process deadlines, watchdogs, tolerances and native-source checks
remain literal. Each route uses the retained seven-root fresh profile and
actual same-run native/Rapier artifacts, with before/after source guards.
No Mature comparison or physical acceptance is armed by this workflow.

## Required next decision

1. Authenticate the original strict artifact and its naturally terminated
   process records, preserving both frozen-reference and candidate caches.
2. Use the existing angle_program_probe.extract_cache and DXBC bounds reader
   on those exact bytes. Save both actual vertex and pixel DXBC. Verify float
   flat transport, three body SINCOS in the vertex programme, and their absence
   from the fragment programme; preserve unexpected output as a failure.
3. Require the unchanged 23 body rows and original numerical/application lanes
   to pass. Only then consider a same-host original E/candidate/candidate/E
   comparison, with every original 1200-second child deadline intact.
4. Require actual useful end-to-end improvement before selection. If selected,
   include the affected body-stage controls in the final physical owner batch.

The measured existing Main guard and parameter-update costs total less than 1%
of paused returned-frame time. This bounds those CPU targets but does not
attribute the remainder to one shader or predict the effect of three SINCOS.
