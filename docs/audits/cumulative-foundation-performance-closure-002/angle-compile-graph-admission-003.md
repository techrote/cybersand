# ANGLE compile-graph checkpoint — 6 December 2026

**Disposition: Experimental / Draft / HOLD.** This is a bounded corrective
checkpoint for ADMISSION-003, not final-source or portable acceptance.

## Source and changed behavior

The palette base is frozen P5 `8a1c235842dc52fdd2929f631d81820d4d37348d`,
SHA-256 `03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f`.
The recoverable work branch is `codex/admission-003-startup`, based on the
separate five-emission-LOD checkpoint `b95a342b1522740385a56dbee93c58bd3a8d24d8`.
The new guarded palette is
`626c489ad742b7150bcafcebf7f3349f1ed281bb4d2163d035745ab00011c31b`.

The existing ANGLE-only `CYBER_BOUNDED_CROSSFADE` selection also guards three
compiler-graph changes:

- Nine mutually exclusive building `cell_field` callsites share one guarded
  evaluation. IDs 90/101/106/108/111/112/113/122/126 retain their original argument
  expressions, helper search order and strict nearest/second comparisons.
- Eight legacy-flair `swirl_field` callsites share one primary and one secondary
  evaluation. Flair 13/29/39/40/43/44 retain the original arguments, primary then
  secondary ordering, color operations and Renaissance-family bypass. Unknown
  material IDs and custom flair still use the original dispatch rules.
- The three ordered `fbm3` samples execute through one loop site. A flat integer
  varying is assigned the literal 3 by the vertex program; there is no mutable
  uniform, quality setting or caller-dependent count. The three coordinate
  expressions and final left-associated weighted sum are retained.

The guard projection was mechanically checked: its native-OpenGL effective
source equals the old effective source byte-for-byte, and its ANGLE effective
source equals the measured candidate body byte-for-byte. Native authority,
immutable texture lifetime, cache sharing, current/previous aliases, framebuffer
sampling, effects, live edits, Godot/Rapier and the 32768 rectangle cap are unchanged.
Source arithmetic equivalence does not establish identical compiled floating-point
results: selected arguments can change constant folding, so original visual gates
remain mandatory.

## Positive compiler attribution

Sixteen bounded startup stack samples enter active Microsoft `D3DCompile`
Optimize/GenerateCode work. The loaded System32 compiler is 10.0.26100.9711,
SHA-256 `0f89c19165fd83a05e39bea601a06007e6a8814d55e2adf913902926231f843e`.
The sampled run is diagnostic, with its CPU-load and suspension caveats retained.

The ordinary isolated EGL disk cache supplies HLSL and final DXBC without reading
process memory. Reconstructing the pinned ANGLE output-signature stub and
compiling offline reproduces the original **entire 598376-byte DXBC** exactly,
SHA-256 `a4ab59afb860b1612559ee985e03930a2006105482506342a2bd150eab7b7a7a`,
in 78.348 s, with no Godot, simulation or GPU-rendering workload. The executable
SHEX chunk is 593388 bytes; the original program uses 19645 instruction slots.
This is positive CPU compiler attribution, not an inference from zero GPU queries.

An installed signed SDK Redist 10.0.26100.7705 control takes 70.383 s and emits the
identical DXBC. A sequential pair does not prove a version benefit. No compiler
dependency, global DLL, driver, power setting or owner cache is changed or selected.

## Preliminary actual-engine result

One fresh isolated P5 archive/profile diagnostic uses Godot 4.7 stable5b4e0cb0f,
the authenticated selected native/Rapier payload, 1920x1080 and physical TITAN RTX
ANGLE/D3D11, driver 32.0.15.8180. Its overlays are the unguarded equivalent palette
`9fc1ccf526c13995dd0340e09e3bbdd3bb9a72f445442fdf49d92232fcd42322`,
the independently byte-qualified canonical emission
`35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d`,
and separately identified non-readback Main source/hash witnessing. It is not
an execution of this entire commit or the joined full-history/RTE source.

Import takes 23.1686 s. Main naturally exits 0 in 49.0121 s. Requested generation 2
submits at 7.739 s and returns at 48.661 s, a 40.922 s interval. The diagnostic sum is
72.1807 s. No shader error is logged. The owned child records 48.8841 s OS wall and
50.9531 CPU seconds (46.8125 user / 4.140625 kernel), read after exit rather than
sampled during rendering. These are whole-process totals, not per-frame budgets.

The resulting pixel DXBC is 498308 bytes, SHA-256
`788cbabfece98047982275c0bf5986f7ebbc64aff54dc631e68b16910e450936`,
with 16393 instruction slots. The vertex DXBC for this fixed-count path assigns
`mov o8.x,l(3)`. The unchanged requested-generation returned-frame readiness
predicate supplies the receipt; a generic UI frame is not credited.

This direct-engine diagnostic has a 90 s application watchdog **excluding** its
separate import. It does not replace the original supplied-launcher 90 s total or
60 s graphical protocol. NVIDIA driver-cache coldness is unverified; owner-wide
caches are preserved. Original owner P5 ANGLE 58.030 s installed / 80.255 s total and
the later quiet P5 diagnostic 70.206 s submission interval/79.137 s app duration
remain distinct protocol/environment observations, not a matched causal pair.
Before the final diagnostic, outside any timed window, OS total CPU is 4.1–5.2%,
processor performance 111–114% of nominal, and the active scheme is Balanced.
WMI reports nominal 3.701 GHz; it is not a live boost-clock measurement. CPU package
temperature and thermal-throttling attribution remain unknown.

## Regression, retained failures and remaining gates

The original 31 compile-bound assertions are retained; three additional checks
protect the fixed vertex bound and absence of a mutable count in actual shader
uniform metadata. All 34 pass in an isolated Windows headless execution after
successful import. This is source/selector/capacity regression evidence only.

Earlier scalar/indexed four-corner loops, literal-four forced loops and two-row
noise compiler controls hit their unchanged 180 s diagnostic watchdogs and remain
rejected. Grouped/balanced dispatch, identity fences, standalone cell-loop and
fBm variants did not close startup. Shared-cell alone compiles offline in 65.57 s;
shared-cell+swirl without the fixed-three loop still takes 72.728 s in Main.
All partial logs and failed variants remain in the external evidence packet.

The full original 106 numerical rows, 44 emission arms, genuine supplied-launcher
90s and graphical60s protocols, mature 1200 s population, presentation tails,
portable acceptance and exact-source remote gates still govern the joined source.
This record does not change any tolerance, watchdog, population or Draft/HOLD.

Documentation and retained-M11 checks pass. The retrieval evaluation executes
successfully (31/33 canonical hits at its configured k; answer sufficiency remains
separate). `check_repository.py` retains the existing Windows/Linux committed
native source-input rebuild mismatches in this P5 worktree. This shader patch
changes no native input or payload; the joined source's corrected producer
selection and final exact-source repository gate remain required. The failed
local repository check is retained in `checkpoint-repository-check.log`.

## Recoverable evidence and reproduction

External evidence root:
`C:/cybersand-admission-003/evidence/startup`.
It contains `ANGLE-COLD-STARTUP-INVESTIGATION.md`,
`startup-diagnostic-ledger.json`, `offline-baseline-byte-equivalence.json`,
`guarded-compile-graph-freeze.json`, all source generators, normal cache extracts,
compiler receipts and raw application logs. The frozen original inner archive is
SHA-256 `a70c9eec502b81eda146442ac422ec9f56de3cfa8ff3a96d2e92661ce9560bcd`.

Reproduction uses `run_startup_diagnostic.py` with the explicitly recorded shader,
emission and Main-witness overlays, fresh APPDATA/LOCALAPPDATA and the original
engine arguments in each `result.json`. `run_guarded_compile_regression.py`
retains the exact headless command, executable/test/shader hashes and profile
paths. `compile_hlsl_offline.py` records input hash, flags 0xc000, main/ps_5_0,
the actual loaded compiler path/hash and output identity. These helpers are
external diagnostic apparatus, not production implementation or admission gates.
