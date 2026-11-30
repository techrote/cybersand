# WB800 admission qualification package (PR #800)

These tools reproduce the physical and cross-runtime evidence for the Mixed2048 /
Wave512 Workbench admission work in Draft PR #800:
- WB800-05 research, WB800-06A exact fingerprint, WB800-06B streamed runtime-file
  SHA-256 and WB800-06C physical B-C-C-B.
- Results, identities and digests:
  [`docs/audits/wb800-admission-2026-11-30/`](../../docs/audits/wb800-admission-2026-11-30/).
- Analysis: [WB800-06C record](../../docs/audits/2026-11-30-wb800-06c-physical-qualification.md).

They produce **local diagnostic custody** only. The DLLs use a local godot-cpp build
and are not CI-published runtimes. They do not replace runtime publication,
the extracted Windows evaluator or owner acceptance.

| File | Purpose |
|---|---|
| `build_local_runtime.sh` | WSL llvm-mingw build of one exact commit's GDExtension (the CI compile line, never the oracle) |
| `run_spawn_local.py` | Runs the committed `tools/pubpres_mainline/run_spawn.py` witness with a local DLL; only the runtime custody reader is replaced |
| `run_bccb.sh` | B1 C1 C2 B2 campaign: Mixed2048 and Wave512, recording on and off, each arm in its own detached checkout |
| `reduce_bccb.py` | Phase medians, per-case admission, absolute-mark timeline, memory and compact `results-*.json` |
| `digest_witness.gd` + `run_digest_witness.ps1` | Deterministic cross-runtime witness. Prepares and commits Mixed2048 (Wave on and off) and Wave512 Workbench Worlds, ticks them, and diffs every receipt field and physical hash between two DLLs |
| `hash_bench.cpp` | Isolated `physical_state_hash()` throughput: production against the retained per-byte oracle, plus cross-build digests (`-DNO_ORACLE` against a pre-WB800-06A tree) |

## Reproduce WB800-06C

**Prerequisites.**
- Windows with a graphical session.
- Godot 4.7 stable (`Godot_v4.7-stable_win64.exe` for the witness; the `_console`
  variant for the headless digest witness).
- Git LFS.
- WSL Ubuntu 24.04 with llvm-mingw clang 23.1 and a pinned godot-cpp under
  `$WB800_TOOLCHAIN`.
- Keep the machine otherwise idle during the campaign.

1. **Build both runtimes.** Run in Git Bash; `W` is a scratch directory outside this
   checkout.
   ```bash
   for arm in B:68f08f8081c5d8ee31e494211605ad880e089813 C:87fe0b7aa5d79bf5ed9c74c05d07816faf578bf1; do
     git archive -o "$W/src-${arm%%:*}.tar" "${arm#*:}" native godot/native_extension
     wsl -d Ubuntu-24.04 bash tools/wb800_admission/build_local_runtime.sh \
       "$(wslpath -a "$W/src-${arm%%:*}.tar")" "${arm#*:}" "$(wslpath -a "$W/native-${arm%%:*}")"
   done
   ```
   The expected SHA-256 values are `36253ed7…` (B) and `54d7a9e1…` (C). They are
   reproducible only with the same toolchain and godot-cpp build; otherwise record
   the new values.
2. **Run the campaign** (about 30 minutes).
   `bash tools/wb800_admission/run_bccb.sh 68f08f808 87fe0b7aa "$W" C:/Godot_v4.7-stable_win64.exe`.
   All 16 processes must report `pass: true`.
3. **Reduce.**
   `python tools/wb800_admission/reduce_bccb.py "$W" --json "$W/results.json"`.
   Compare it with `docs/audits/wb800-admission-2026-11-30/results-06c.json`.
4. **Run the digest witness.**
   `.\tools\wb800_admission\run_digest_witness.ps1 -Godot <console exe> -Baseline $W\native-B -Candidate $W\native-C -Out $W\witness`.
   It must print `IDENTICAL: 105 lines`, and its lines must equal
   `digest-witness-06c.txt`.
5. **Clean up.** `git worktree remove "$W/src-B"; git worktree remove "$W/src-C"`.

**Isolated hash throughput (WB800-06A).** Compile `hash_bench.cpp` with the four
simulation sources at `-O3 -DNDEBUG`, once against the pre-change tree
(`-DNO_ORACLE`) and once against the current one. The expected result is that
digests match, and a Wave Mixed2048 hash takes about 58 ms before against 18 ms
after under clang 23.1.

**Runtime-file SHA-256 throughput (WB800-06B).** The Godot suite
`test_native_runtime_file_observation` prints
`NATIVE_RUNTIME_FILE_OBSERVATION_THROUGHPUT`.

## Interpreting results

- **Noise.** Arms of the same source differ by up to about 130 ms on a single
  Mixed2048 case. Compare medians across both arms of a side, and read single cases
  against the B1/B2 spread.
- **Expected differences.** Only runtime provenance may differ between B and C: the
  DLL SHA-256, the source commit and host evidence `current_file_sha256`. Any
  physical identity difference in the digest witness is a defect.
- **Caps.** Diagnostic fields are typed (`*_at_usec`, `*_duration_usec`, …),
  token-bound and capped: 40 worker commit marks, 48 per session row. They never
  feed a decision.
