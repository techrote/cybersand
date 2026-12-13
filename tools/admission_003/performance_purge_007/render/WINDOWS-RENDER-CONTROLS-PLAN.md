# Focused Windows rendering controls — offline reconstruction

**Status: drafted and source-reviewed; syntax checking and all Windows execution are pending.**
This request runs seven focused controls against the production Godot tree of
cb372da107f94e37d151ad29543889fec035fc38. It does not establish playable
TITAN RTX performance, Main60, cold90, or complete application qualification.

The local planning commit
646a10812029eb8e9c989b7d680676327c46a7d9 was not remotely available when the
workspace went offline. This JSON/adapter reconstructs the same seven case
selections, profile intent, original readers and 1200-second process allowances.
**It does not claim byte identity with that local plan.** Its 39 critical source
inputs were independently retrieved as exact Git blobs from cb372; the adapter
checks both cb372's tree entries and the actual staged bytes before importing
the original runners, then records SHA256 identities.

## Caller API

~~~python
report = run_controls(
    repo,                 # complete checkout with HEAD exactly cb372
    project,              # the checkout's already-imported repo/godot directory
    godot,                # pinned Godot 4.7 Windows console executable
    output,               # a new directory, must not exist
    plan,                 # WINDOWS-RENDER-CONTROLS-PLAN.json path or parsed dict
    reference=reference,  # byte-exact frozen P3 material_palette.gdshader
    admission_started=began, # optional same-process wrapper monotonic start, before preflight/import
)
~~~

~~~text
python tools/admission_003/performance_purge_007/render/run_render_controls.py ^
  --repo C:\source ^
  --project C:\source\godot ^
  --godot C:\engine\Godot_v4.7-stable_win64_console.exe ^
  --output C:\evidence\render-controls ^
  --reference C:\evidence\frozen-p3-palette.gdshader
~~~

The default plan is beside the adapter. The function returns the complete receipt;
the CLI exits nonzero if any process, original reader, source check or raw-frame
receipt fails. A failed case retains its evidence and the independent later cases
still run when the full original watchdog, process cleanup allowance and evidence reserve fit the aggregate
allowance. The adapter has a 5,400-second aggregate admission allowance and
120-second evidence reserve. It refuses to start a later case unless at least
the full 1,200-second case clock, original process cleanup allowance and
120-second evidence reserve remain. The cleanup allowance comes unchanged from
execution_policy.godot_process_cleanup_seconds() (240 seconds at source scale1),
so the current required remainder is1,560 seconds. Remaining cases are listed as
not run and the overall
receipt is incomplete, never passed. No admitted fixture clock is shortened.
The hosted wrapper passes its monotonic start through admission_started, so
preflight and the original import consume the same 5,400-second allowance.
A supplied start must be finite and not in the future. A standalone API caller
that omits it starts admission accounting when the adapter begins.
An unexpected supervisor exception aborts, rather than risking a second
process while the first process's ownership is uncertain.

The project must be the checkout's repo/godot directory and HEAD must remain cb372.
The adapter does not replace runner.ROOT or mutate the parent watchdog environment.
It refuses any inherited original watchdog scale other than 1.

The parent must first authenticate the complete application and retained runtime
manifests/source equivalence, install the genuine **5fea** native and **ec375**
Rapier Windows binaries, authenticate the official engine archive, and complete
the original project import. The adapter additionally checks the actual console,
DLL and frozen-reference bytes. It never labels these retained binaries as a fresh
cb372 build. Frozen P3 is exported as binary Git output, without text reencoding.

## Exact process selection

| Process | Original script | Profile | Population |
|---|---|---|---|
| source-off | test_selective_render_union_007 | All four render options OFF | 108 checks |
| source-selected | test_selective_render_union_007 | All four render options ON | 108 checks |
| sampling-selected | probe_foundation_palette_sampling | Selected | Full 24 rows; original sampling_complete |
| rgba-selected | probe_palette_rgba_cache_007 | Selected | Full 33 rows, including domain masks 31/7 and capacity boundary |
| upload-selected | test_exact_material_upload_006c | Selected | 114 checks and 18 actual texture readbacks |
| emission-selected | probe_graphical_006c_emission_reuse | Selected | 1,081 checks, 86 rows, 362 raw HDR files |
| full-history-wide-selected | probe_foundation_palette_full_history | Selected; --foundation-full-history-wide | Two original 1920×1080 row-wrap cases; original validate |

The four options are 006A Water-neighbour reuse, exact material upload, emission
reuse and compact RGBA cache. Presentation-boundary diagnostics and static-region
cache remain OFF; source-default material-domain policy remains unchanged.
Inherited CYBERSAND_, MEGAFLORA_ and ARCHITECTURE_ variables are removed before
each case's explicit configuration is installed. No 006B priority or cadence
policy is selected in this B-native request.

Each case is a separate original runner.run_case call with a fresh seven-root
profile from the original fresh_environment helper. Graphical commands explicitly
request gl_compatibility and opengl3_angle; terminal records must confirm ANGLE.
The original supervisor retains process ownership, strict engine/script-error
handling, timeout diagnostics and cleanup. Both ordinary and graphical registered
allowances must still equal 1200 seconds at scale 1.

## Raw evidence and interpretation

The adapter writes render-controls.json incrementally, retains each original full
process log and diagnostic/artifact directory, and independently hashes the actual
emission image-data files against their reported receipts. Profile directories
are siblings named OUTPUT-profiles; exclude those reproducible shader/profile
caches from evidence archives. They remain separate from the raw evidence.
Fresh profiles alone do not establish cold global driver caches.

Compact-cache controls require exact equality for the original 32 ordinary/domain
cases. The additional capacity-boundary case keeps the original quantization
bounds. All 33 happened to be exact in the earlier Linux software run; that is an
observation, not an expanded Windows requirement. The two full-history wide rows
retain the original one-RGBA8-code, relative-RGB 1/512 and alpha 1/1024 limits.
Do not combine them with the separate 48-row opaque or transparent populations.

The sampling and full-history readers are imported unchanged. Their original CLIs
are not invoked because those historical entry points choose literal variant
hashes or clear the donor option environment. Calling the original reader with
the source-authenticated selected variant preserves its numerical assertions.

Positive compact-cache frames are not all written by the original fixture.
Retain its raw row populations and hashes without claiming that un-emitted raw
images exist. Emission does emit its complete raw image population; a missing
write now makes this adapter fail evidence validation.

## Remaining obligations

The original 48-case opaque full-history run, 48-case transparent run, source and
lifecycle campaigns, Main60, genuine cold90 and physical owner gameplay remain
separate obligations. This bounded request does not replace the 109-job,
1,376-descriptor original campaign. The Main60/Mature adapter preserves its own
original fixtures, including the unshortened 32,768-growth-tick Mature workload.
Software-hosted ANGLE results, if successful, provide correctness evidence only;
they do not select graphical defaults or establish a physical GPU speedup.

No fixture, production default, qualification threshold or acceptance criterion
is changed by these three support files. PR #966 remains Draft/HOLD.
