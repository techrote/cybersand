# Palette qualification with an explicit native candidate

Disposition: Experimental / Draft / HOLD. This record describes an execution
route and its custody controls. It does not claim that the 19 application cases
have passed on the cumulative source or that the foundation admission condition
has been satisfied.

## Reason and preserved scope

The retained palette route requires the installed native runtime to match its
committed LFS pointer and retained build provenance. Native Creative Authoring
and Strata change native inputs, so a fresh cumulative native build cannot pass
that retained-runtime contract. Promoting production pointers is outside this
mission.

The optional candidate route accepts the existing source-built artifacts from
the cumulative workflow. It invokes the unchanged
`tools/mainline_feature/runtime_identity.py verify` authority, including its use
of `native_candidate_identity.py`. The verifier requires the exact current Git
commit/tree, complete current native input inventory, compiler/dependency pins,
native executable format, artifact path, size and hash. Windows also retains
and verifies its original `candidate-provenance.json`.

Without candidate arguments, the original retained-runtime selection and
provenance checks remain active. Candidate mode replaces only the working
checkout's native binary after authentication; it changes no committed pointer,
retained provenance document, Rapier selection, application default or shader.
The original source archive still contains the retained pointer/provenance.
Only its explicit native candidate receives an alternative runtime check.

All 19 existing process cases remain: Linux eight visual-group cases and two
Main cold/warm processes; Windows seven visual-group cases and two Main
cold/warm processes. The six cohorts, original headless guard/integration cases,
actual rendered cases, backend predicates, raw-pixel comparisons, native atlas
parity, cache lineage, deadlines, compiler observations and natural-exit checks
are unchanged.

## Supported invocation

Use a candidate built at the exact source being evaluated. Source-equivalent
reuse from another application commit is deliberately refused. The candidate
directory must contain the original `runtime-identity.json` and platform
binary; Windows also requires `candidate-provenance.json`. Build logs and other
original producer files may remain beside them.

For one Linux cohort, after the existing pinned dependency preparation:

```sh
palette_source=$(git rev-parse HEAD)
xvfb-run --auto-servernum --server-args='-screen 0 1920x1080x24 -nolisten tcp' \
  python tools/play/run_palette_shader_qualification.py \
  --expected-source-sha "$palette_source" --godot-archive /path/to/pinned-godot.zip \
  --group visual --shard-index 0 --output /new/evidence/linux-visual-0 \
  --native-candidate /original/artifact/linux
```

Run both `visual` shards (`0`, `1`) and `main-cache` shard `0` on each original
platform. On Windows use the pinned Windows engine archive and omit `xvfb-run`.
The workflow supplies original backend arguments; no case population switches
are introduced.

Independent single-cohort readback requires the independently supplied original
candidate again:

```sh
python tools/play/run_palette_shader_qualification.py --verify-only \
  --expected-source-sha "$palette_source" --output /original/evidence/cohort \
  --native-candidate /independently/downloaded/artifact/linux
```

For complete suite readback, provide both platform candidates under `linux/`
and `windows/`:

```sh
python tools/play/run_palette_shader_qualification.py --verify-suite \
  --expected-source-sha "$palette_source" --output /original/six-cohorts \
  --native-candidates /independently/downloaded/artifacts
```

When selecting CI artifacts, additionally supply
`--native-candidate-run-id RUN_ID --native-candidate-attempt ATTEMPT` consistently
to execution and readback. The adapter requires the original manifest's
repository, source, run and attempt to match those caller-supplied identities.
A cohort cannot select candidate mode through its own report, omit the original
candidate during readback, or silently drop a producer expectation.

## Workflow wiring and retained evidence

The existing `palette-shader-qualification.yml` manual dispatch and reusable
`workflow_call` entry point have the same two optional
inputs: `native_candidate_run_id` and `native_candidate_attempt` (default `1`).
Leave the run ID empty for the original retained route. Supply a cumulative
build run at the workflow's exact source for candidate mode. Each consumer and
the independent reader downloads the exact named platform artifact:

`mainline-feature-runtime-PLATFORM-SOURCE-RUN-ATTEMPT`.

The cumulative workflow can call the same six cohorts after its existing
`native-build` dependency without creating another build authority:

```yaml
palette-retained:
  needs: [source, native-build]
  uses: ./.github/workflows/palette-shader-qualification.yml
  with:
    native_candidate_run_id: ${{ github.run_id }}
    native_candidate_attempt: ${{ github.run_attempt }}
```

This entry point leaves manual dispatch and ordinary retained-runtime triggers
unchanged. The caller must permit the existing `contents: read` and
`actions: read` token scopes. All source and artifact verification remains in
the called workflow and original runner.

The workflow downloads those artifacts independently in the reader job; it does
not use a cohort's retained copy as its expected build authority. Each cohort
also preserves unchanged copies of its selected native binary and manifests
under `source-built-native/`, with hashes in its existing sealed evidence
inventory. Readback compares these copies with the independently supplied
candidate and reuses the original native verifier. Rapier's committed LFS and
provenance checks remain mandatory.

Candidate mode adds one bounded artifact-download metadata step per cohort and
two in the independent reducer. Only those parent reservations change; every
original process and scientific allowance remains identical. Original retained
budgets remain unchanged. Candidate cohort envelopes remain within 360 minutes.

## Validation and outstanding execution

Focused controls use temporary Git repositories and clearly synthetic runtime
bytes. They invoke the actual native candidate verifier and cover both platform
formats, exact original copying, source/tree/input/path/hash/size/toolchain
mismatches, changed binary bytes, changed compiled inputs, disagreement in the
Windows companion manifest, wrong producer selection, omitted independent
candidate selection, changed retained copies and unchanged original case
allowances. They are custody evidence, never build or graphical application
evidence.

The original palette, checkout and Windows compiler controls remain in the
dependency-preparation population, with the focused candidate controls added
under both ordinary Python and `python -O`. YAML parsing, shell syntax and the
repository provider policy are checked separately.

Local validation passed 8 candidate controls, 40 original palette controls,
15 checkout controls and 14 Windows compiler-reader controls under each Python
mode: 154 control executions. This is Linux execution of portable custody
controls, including synthetic Windows-format fixtures; it is not Windows
application execution. The adjacent `palette-candidate-controls.json` binds the
tested implementation bytes and retained local log digests. `actionlint` was
not available for that original control run. The subsequent reusable-entry
change passed actionlint 1.7.12; its separately source-bound validation is in
`strata-candidate-controls.json`.

Required next execution: build the final cumulative candidate with the pinned
native toolchains, dispatch the unchanged six-cohort palette population with
those exact-source artifacts, and require its independent suite verdict. Final
mission qualification must still use the completed foundation accepted on main.
