# Godot post-observation bit export

Research / Draft-HOLD. This is a runtime-only diagnostic of the retained addon
contact controls. It neither builds an addon nor changes the selected backend.

The Windows source-built campaign matched the Linux causal topology outcomes,
but 42 of 360 parsed observations differed in their decimal rendering. Every
differing position/linear-velocity value maps to the same f32 value. The original
exact inequality remains preserved in the platform receipts. This follow-on
captures numeric bytes to distinguish actual observed values from JSON formatting.

## Fixed experiment

Each OS runs exactly 16 Godot processes: the existing `contact-anchor` and
`contact-nonanchor` cases, four previously built addon variants, requested worker
counts one/four, and one repeat. No timestep, shape, contact, mutation or oracle
definition changes. The source preparation asserts that deleting the added print
and appended helper recovers the original GDScript byte for byte. Case/oracle
function text also remains identical.

The original JSON print executes first, after the case has completed its physics
observations and cleanup. The added print then traverses the retained result
Variants. It performs no physics-server call, world read or mutation. It exports
all float-valued fields, in a complete sorted-path sequence, as f64 and f32 bytes.
The original physical observations must still equal the matching retained
platform/variant/case/worker/repeat-zero row. Only `godot`, `thread_environment`
and `thread_name_counts` are excluded from that comparison; the Godot build hash
and requested worker environment receive their own checks.

**f64 bytes directly encode the retained GDScript FLOAT Variant. f32 bytes are a
projection for general float fields.** For the declared `Vector2` position and
linear-velocity components in this standard-precision build, the retained double
is an exact widening of the component's f32 value. The runner rejects
`OS.has_feature("double")`. Byte export preserves signed zero. Nine constants
(the seven observed rounding values plus positive/negative zero) independently
compare default JSON, full-precision JSON and exact bytes inside each process.
These controls add no physics process or world.

This interpretation is supported by the pinned Godot 4.7 sources:

- [Variant FLOAT storage](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/variant/variant.h) is double.
- [PackedByteArray bindings](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/variant/variant_call.cpp) accept doubles for both encoding methods; the float method narrows.
- [Binary encoders](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/io/marshalls.h) preserve the corresponding IEEE bits and emit little-endian integer bytes.
- [Vector2](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/math/vector2.h) uses `real_t`; [OS feature detection](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/os/os.cpp) reports the double-precision build flag.
- [JSON](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/io/json.cpp) defaults to reduced precision, and collapses both zero signs even with full precision. [String conversion](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/core/string/ustring.cpp) uses host `snprintf` for the default path and grisu2 for the full-precision path.

## Exact reused inputs

| Target | Original run / artifact | Original archive SHA-256 |
| --- | --- | --- |
| Linux | `46558576195` / `15444494276` | `5ae5d693d9f3edba2f326f87052c00b3e2a2d8a410b870fa58213cf5a6a40a0b` |
| Windows | `46568458334` / `15450087005` | `a54967d603ab6609a6b7a021f9ac1d33770f7604d8f5faf2efc1dd7e9a3c8fd2` |

The runner checks each reused library and baseline campaign against the archived
build receipt. It acquires the same official Godot 4.7 executable hashes as those
campaigns, including both Windows console and companion main executable. It
never invokes Cargo. API authorization is removed on cross-host redirects and
removed from the driver/Godot environment; it is absent from saved commands.

## Run

Use Python 3.12.10 on Ubuntu 24.04 or Windows 2022 with `PYTHONUTF8=1`, LF source
checkout, and Actions `contents: read` / `actions: read` permissions. Provide an
Actions read token through `GH_TOKEN` or `GITHUB_TOKEN` for archive acquisition.

```sh
python research/rapier-backend-forensics-001/platform-bit-export/run.py \
  --work-dir /tmp/rapier-bits-work --output /tmp/rapier-bits-output
```

Use the runner's target-specific temporary directory on Windows. Upload the
complete output directory even on failure: it contains prepared source/diff,
original and bit-export observations, command streams and incremental results.
The work directory holds the downloaded original archive and binaries. A
20-minute hosted timeout is ample; actual physics processes are short, with a
45-second watchdog each.

`--artifact-archive` and `--godot` permit local reuse with the same hash gates.
`--prepare-only --target Windows` validates source preparation without claiming
Windows execution. Byte equality is an observation of this finite replay, not a
universal determinism guarantee or a diagnosis of the owner's different coupled
fixture. The initial exact decimal inequality is never reclassified as equal.

## Executed result

[Hosted run 46572986099](https://github.com/techrote/cybersand/actions/runs/46572986099)
completed both jobs at source `799e896b0a30fb4b0c36b60d5cecb97c7b2a2a2f`, tree
`7d8885f627a9782e0ae7186e32a26589511d48b4`. Both used the exact archived libraries
and pinned Godot executables; no addon compilation occurred. The
[independent review](hosted/cross-host-review.json) passed 25,124 checks with no
errors. The [custody receipt](hosted/acquisitions.json) records both acquired ZIP
digests and their Actions artifact identities; [compact results](hosted/compact-results.json)
preserve source identities, baseline joins and per-row numeric-export hashes.

| Observation | Actual result |
| --- | --- |
| Godot processes | 16 Linux + 16 Windows |
| Original same-platform observations retained | 32/32 |
| Matched cross-platform process pairs | 16 |
| Numeric field pairs | 4,048; 253 per process |
| Direct retained-Variant f64 bytes | Equal in all 16 pairs |
| General f32 projections | Equal in all 16 pairs |
| Original decimal JSON | Equal in 2/16 pairs; unequal in 14 |
| Seven known nonzero f32 values | Same bytes and full-precision text, differing default JSON on both hosts |
| Positive and negative zero | Different byte encodings preserved; both JSON modes output `0.0` |

The observations establish the formatter boundary for this finite fixture.
They do not claim equality of unobserved state or diagnose the synthesis owner's
earlier coupled-platform differences. The historical 318/360 exact parsed-JSON
comparison stays unchanged. The separate [local preflight](local-preflight.json)
ran 16 Linux processes before hosted publication; it is apparatus validation,
not an additional cross-platform campaign.
