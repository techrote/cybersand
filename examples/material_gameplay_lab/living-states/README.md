# Preserved living habitats at tick 8192

These four ZIP files preserve **actual completed native biological progress**
from the material laboratory's frozen version-3 recipes. Each contains the
verbatim `state.cyps` exported by the existing native physical-state serializer,
an exact `custody.json`, and a short opening guide. They are neither painted
material-ID reconstructions nor newly authored approximations of mature growth.

| Native habitat state | ZIP bytes | Native payload bytes | Physical hash at tick 8192 |
|---|---:|---:|---|
| [Living Ruin, unassisted](mig001_living_ruin_unassisted_tick8192.zip) | 88,827 | 8,374,816 | `6debe73944f4a694` |
| [Living Ruin, Oak pruned](mig001_living_ruin_intervention_tick8192.zip) | 75,212 | 8,374,816 | `288c92115d4e1c3c` |
| [Fungal Hollow, unassisted](mig001_fungal_hollow_unassisted_tick8192.zip) | 52,106 | 8,128,690 | `d4117dd5f5a76d74` |
| [Fungal Hollow, catwalk ignition](mig001_fungal_hollow_intervention_tick8192.zip) | 52,346 | 8,128,690 | `f2b33f2b531c4bc3` |

The four ZIP files total 268,491 bytes. Windows Explorer can extract them
directly. All raw and ZIP SHA-256 values are retained in the
[packaging receipt](../../../docs/operations/material-interaction-gameplay-laboratory-001/evidence/living-native-v3-continuation-packaging.json).
The ZIP timestamps are fixed for deterministic packaging; the receipt retains
the actual native capture file times separately.

## What was preserved and verified

The actual codec is **CYPS version 6**, with physical hash version 6. Its existing
native serialization retains the clock, cell state, scheduling information and
WaveFlow state. This includes Megaflora's compact nutrient, development, role and
parent-direction fields. The native code is unchanged.

Each original World ran from the final authored recipe to tick 8192. The
registered intervention, when selected, occurred at tick 4096. Its saved
endpoint matched the earlier repeated native control/intervention receipt.
The serializer wrote `state.cyps`; a fresh matching native World then imported
the bytes read back from that file. Completed tick, census, Water state sum,
material-plane SHA-256, native state hash and physical hash matched. Exporting
the restored World reproduced **every native serialized byte**.

Original and restored Worlds then advanced to ticks 8256, 8320, 8384 and 8448.
All those comparisons and serialized bytes matched. The retained file remains
the tick-8192 state; the extra 256 ticks are its continuation witness.

ZIP extraction was independently checked against the raw bytes. Each extracted
state was subsequently reopened in a fresh Godot process and advanced through
the same continuation endpoints against its recorded uninterrupted witness.
The [continuation receipt](../../../docs/operations/material-interaction-gameplay-laboratory-001/evidence/living-native-v3-continuation.json)
and [fresh-process reopening receipt](../../../docs/operations/material-interaction-gameplay-laboratory-001/evidence/living-native-v3-zip-reopen.json)
retain these checks.

The generation source was `59015339050b50aa7256149132cb9ee43c9c9cc9`, with
provider SHA-256
`91db5db4e035d04f52494c7f04850d5bf52030167e2eab006e59874fda9c6f8a`.
The final reopening helper is `0103e074f1731f2b348f832c83e14c110ff7c076`, SHA-256
`74c6a31c5cd1285fbbdfad307590cd2b14655fd7dd652b43ba1e2ec142ba2d9f`.
Execution used pinned `4.7.stable.official.5b4e0cb0f`, Linux x86-64, one worker,
WaveFlow, the full 1024×512 simulation window and default-off material
primitives. The loaded native library SHA-256 was
`e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
There are no live actors, mechanical owners or ObjectShard ownership records
to reconstruct in these native habitat states.

## Existing application loading boundary

The ordinary Workbench's **Save start [Ctrl+S] / Load start** actions preserve
and reconstruct authored starts. The admitted
[loader](../../../godot/scripts/shared_workbench.gd) reads Setup JSON,
flattened material baselines, STRATA documents and generated-start records. It
does **not** accept a raw CYPS file or this ZIP as a complete graphical World.
Opening the laboratory gallery remains the normal route to the playable seed
habitats; those starts are separate from these progressed-state archives.

Pixelboats' **Open live voyage** accepts its own `.cyboat` envelope, including
required host/body/capsule metadata. PixelTanks owns a separate continuation
contract and its admitted path refuses Wave. Persistent-area continuation is
restricted to its own Current/FreeMass profile. None is an ordinary raw-CYPS
import route for these WaveFlow habitats. Renaming this payload or inventing
missing host metadata would not make a valid saved application session.

The supported restoration used here is the existing
`CyberDemoBridge.import_physical_state` API. The small
[replay script](../../../godot/tests/preserve_material_gameplay_living.gd)
calls it through a fresh matching native adapter. This mission adds no new
GUI importer and does not imply that an evolved graphical Workbench session
was saved. An ordinary live-habitat save/open path is a demonstrated future
workflow opportunity now that native continuation has been verified.

## Reopen an extracted state

Use the corresponding source checkout and admitted native runtime. The retained
executions were Linux runs; the following PowerShell syntax is supplied for a
source-matched Windows build, whose execution is not claimed by these receipts.

```powershell
Expand-Archive .\mig001_living_ruin_unassisted_tick8192.zip -DestinationPath .\living-ruin-state
$env:MIG001_LIVING_RESTORE_FILE = (Resolve-Path .\living-ruin-state\state.cyps).Path
$env:MIG001_LIVING_STATE_OUTPUT = "$env:TEMP\cybersand-living-reopen"
& 'C:\path\to\Godot_v4.7-stable_win64_console.exe' --headless --audio-driver Dummy `
  --path 'C:\path\to\cybersand\godot' `
  --script res://tests/preserve_material_gameplay_living.gd
```

On Linux, after extraction:

```sh
MIG001_LIVING_RESTORE_FILE=/absolute/extracted/state.cyps \
MIG001_LIVING_STATE_OUTPUT=/tmp/living-reopen \
Godot --headless --audio-driver Dummy --path godot \
  --script res://tests/preserve_material_gameplay_living.gd
```

Keep `custody.json` beside `state.cyps`. The script checks the payload digest,
imports the native file, compares its tick-8192 identity, continues 256 ticks
and writes `results.json`. It fails explicitly on an incompatible codec,
catalogue or runtime. It does not repaint the saved material IDs as a fallback.

## Retained refusals and apparatus correction

CYSD1 export genuinely refused all four Worlds with
`wave_flow_v1 CYSD1 state export is not admitted`; originals remained unchanged.
The wider supported CYPS6 payload was used without changing the Water law.
The narrow CYSD1 level codec is not an exact native continuation format.

The initial fresh-process checker incorrectly reported census differences
because Godot parses JSON numbers as floats while native census values are
integers. Physical/material hashes and reserialized native bytes already
matched. The final helper compares each count's exact numeric value without
rounding or tolerance. Its successful reopening receipt and the
[initial apparatus failure](../../../docs/operations/material-interaction-gameplay-laboratory-001/evidence/living-native-v3-zip-reopen-initial-apparatus.json)
are both retained. No native state bytes were changed by that correction.
