---
title: Machinery laboratory operation and cloud qualification
status: Current
document-kind: guide
scope: MACHINERY-LAB-001 graphical specimens, controls, evidence runner and Draft-HOLD handoff
canonical-for: [machinery-laboratory-operation]
last-reviewed: 2026-12-01
related-documents: [../systems/machinery-lab.md, ../research/machinery-lab-001/README.md, pixeltanks-evaluation.md]
---

# Machinery laboratory

The opt-in [scene](../../godot/machinery_lab.tscn) contains excavator, bulldozer,
recovery tractor, crane, engineering vehicle, telescope, movable ballast and two
planar turret specimens. The mechanisms use the selected real native/Rapier
runtime. **Research / Draft-HOLD; cloud execution is not physical owner acceptance.**

## Launch and operate

Use the repository's matching Godot 4.7, native extension and repaired Rapier
0.35.2. A mismatched or missing runtime is a refusal, not a fallback simulation.

```sh
godot --path godot res://machinery_lab.tscn
```

Choose a specimen. It starts paused. **Run** advances fixed semantic steps;
**Step** advances one. **Demo cycle** resets the selected apparatus and executes
an explicit bounded input schedule. Pause it to take control. A mouse click in
the recovery viewport selects the ray direction; attachment still requires a
valid physical target.

| Control | Effect |
| --- | --- |
| Space | Pause/resume; clear held controls |
| `.` | One fixed step |
| R | Replace the current World/fixture with its initial specimen |
| A / D | Native vehicle drive |
| W / S | Selected joint, carriage stroke or ballast trim |
| Tab | Next available articulated axis |
| Shift | Native vehicle brake |
| B | Deploy/fold physical supports where fitted |
| E / Q, excavator | Collect / deposit native material |
| E / Q, crane | Hook / release an independent payload |
| E / Q, recovery | Deploy winch / release |
| J / K, recovery | Reel in / pay out |
| E, bare actuator | Finite Pump effort burst |
| Hold Q, ballast | Unweight by moving the physical counterweight inward |
| X, slider | Bounded reciprocal Kick |
| C, ballast | Release the physical weight |

For the laboratory's Brace recipe, deploy supports with B where fitted and
release W/S so the joint motors hold their targets. Foot contact and the actual
load path determine the benefit. This UI does not invoke the inherited vehicle
`brace` damping experiment.

Blade profiles select free pushing, a level, a ramp or a trench. The visible
guide expresses a requested cut; only native cells within reach of the physical
blade can move. Native soil can slump afterwards. Choose reachable cutting
geometry and inspect actual moved material, rather than interpreting a guide
line as completed earthwork.

The excavator begins with a settled supported base and an explicitly authored
cutting bank. E captures native cells into its bounded native cargo bank. Moving
the boom/stick/bucket then transports the carried state. Q deposits only where
native placement succeeds. A blocked dump retains cargo. The crane begins with
an independently owned lifting load; hooking, lifting and release use actual
constraints. The engineering vehicle reuses the coherent articulated chassis.

The bare azimuth specimen is a top view with zero gravity; elevation is a side
view under gravity. They do not represent simultaneous three-dimensional yaw and
pitch. Fixed reaction frames are labelled in the viewport description. Ballast
uses a moving physical chassis.

## Save, reconstruct and inspect

**Save state** pauses and retains a semantic in-memory checkpoint. **Reconstruct**
validates a private fresh owner and adopts it only on success. The native path
uses existing native continuation/cargo contracts. Bare machinery includes its
public chassis state before restoring the tool. Live external hooks/tethers
release; controls clear. This UI checkpoint is not an automatic disk save. The
coupled custody test separately exercises the existing on-disk PixelTanks format.

The HUD reports completed steps, peak body/joint and capped-contact counts, timing
percentiles, selected targets, actual angles/extensions, cargo custody, support
state, hook/tether state, blade push transfers and bounded effort. Native-machine
step timing covers the coupled transaction; bare-mechanism step timing covers
control plus the bridge. The grade selector reflects the actual restored profile.
A refusal pauses the apparatus and
shows its reason. Focus loss also pauses and clears held input. Cloud scripts
exercise these routes; no keyboard/mouse handling-feel claim follows.

## Reproduce qualification

[qualify.py](../../tools/machinery_lab/qualify.py) requires a native candidate
recorded and installed by the existing exact-checkout tooling. It refuses source
changes during execution and mismatched engine/native/Rapier identities. Keep
each evidence output directory new; interrupted or failed runs are preserved.

```sh
python3 tools/machinery_lab/qualify.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --candidate build/candidate-linux --output evidence/machinery-core

xvfb-run --auto-servernum --server-args='-screen 0 1280x800x24 -nolisten tcp' \
  python3 tools/machinery_lab/qualify.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --candidate build/candidate-linux --output evidence/machinery-full \
  --graphical --soak

python3 tools/machinery_lab/qualify.py --native-variant o2 \
  --compiler g++-13 --output evidence/machinery-native-o2
python3 tools/machinery_lab/qualify.py --native-variant sanitize \
  --compiler g++-13 --output evidence/machinery-native-sanitize
```

The [dedicated workflow](../../.github/workflows/machinery-lab.yml) builds from
the exact checkout, runs standalone native O2 and ASan/UBSan witnesses, executes
sequential Linux suites with software OpenGL/Xvfb, and cross-builds an independent
Windows candidate for cloud smoke. Windows hosted execution is separate from
physical Windows acceptance. A partial published branch can run an explicitly
labelled component campaign; it cannot report the full machinery campaign.

The default core campaign runs controls, runtime/ownership, excavation,
crane/tools, recovery, recovery scenarios, coupled custody, loaded ballast/tools,
bucket collision and the three inherited support/native-terrain/excavation gates.
Linux full qualification additionally requests the coupled soak and actual
graphical suite. The inherited wrappers retain the original test contracts and
terminal markers. The collision witness uses a fixed zero-gravity reaction
frame; loaded cellular excavation has its own separate witness.

Required evidence includes original logs, unique terminal reports, full corpus
counts, source/runtime hashes, process measurements and rendered PNGs. Script
errors, leaks, nonfinite data, duplicate JSON keys, missing/truncated output,
nonzero exits, timeouts and skipped cases fail the runner. Graphical tests require
actual capture/deposition, blade movement, active winch tension, hook/lift and
actuator motion, followed by working/completed captures for all nine specimens.

The coupled soak executes 120,000 native/rigid ticks across twenty lifetimes and
sixty reconstructions, then a 2,400-step forty-body fleet stress case. Separate
winch and tool soaks cover 36,000 and two 30,000 fixed steps. Long tests yield
between batches while retaining fixed 1/60-second semantic time. This avoids
conflating simulated duration with wall-clock duration or queued frame resources.

## Handoff

Keep the branch and PR in Draft-HOLD. The [decision packet](../research/machinery-lab-001/README.md)
names qualified envelopes and rejected strategies. The PixelTanks owner selects
integration; the physics owner retains scheduling/backend authority; Terramechanics
owns deformable support, material strength and enduring earthwork behavior.
The [final cloud record](../research/machinery-lab-001/final-qualification.md)
identifies tested source `b5c04e0796bda6ee32e15f26280cb69f90a448b4`, all four
passing execution lanes, original receipts, rendered evidence and the separate
non-green repository-wide documentation/provenance gates.
