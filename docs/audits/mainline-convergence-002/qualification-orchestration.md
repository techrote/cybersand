# Complete cumulative qualification orchestration

Status: infrastructure implemented and locally checked; hosted cumulative
execution has not yet been claimed by this record. The integration remains Draft
and physical owner acceptance remains outstanding.

## Admission and source custody

`.github/workflows/mainline-convergence-qualification.yml` runs only after a
request-only checkpoint changes `.github/mainline-convergence-qualification-request.json`
on `integration/mainline-convergence-002`. Its source check requires the exact
checkout, clean tracked source, the full request schema, a single expected
implementation parent, a monotonically increasing request sequence and complete
ancestry from accepted main and both donors. Changing an implementation file in
the request commit is refused. The final atomic checkpoint may additionally
change exactly `tools/ci/mainline_runtime_publish_request.json`, with its strict
scope, sequence and identical expected parent; full qualification and publication
then execute the same SHA. Creating or editing the workflow does not request
the campaign.

The execution source is the request commit. Its implementation parent is recorded
separately; neither a local integration commit nor an earlier donor is relabelled
as that executed source. The actual source, tree, binary and build-input ledgers
remain in execution artifacts.

## Preserved gates

The wrapper calls the existing Native, Godot and derived-state workflows at the
same source. Their complete current inventories, assertions, execution budgets,
artifact custody and failure behavior are retained. Their normal Draft behavior
and existing trigger scopes remain unchanged. The explicit push request provides
the owner-authorized complete campaign while the principal PR remains Draft.

Reusable Godot job names have the exact caller prefix `full-godot / `. The
artifact custodian accepts that one explicit prefix in addition to the original
standalone spelling. It still requires the complete matrix and actual successful
producer attempts; it never substitutes an older artifact for a failed or missing
new execution. The unchanged Linux and Windows shard verifiers consume those
receipts.

Additional jobs preserve the eight-channel differential corpus, coordinate and
epoch boundaries, the independent full-law TSan spill control, production Wave
sanitizer paths, the physical hash oracle, the complete registered MSVC x64/x86
source list and actual Windows worker polling/lifetime qualification. The hash
oracle uses the separate native specialist's explicit builder flag; performance
controls reject an oracle-instrumented build.

## Matched controls

The same current harness builds accepted main, #815, #800 and the cumulative
source in sparse independent worktrees. Downloaded executable hashes, exact
native input inventory and committed input bytes are checked before execution.
An independent cumulative full-law control supports differential qualification.
Three repetitions of each Linux predecessor/cumulative performance comparison
retain the original complete windows and all raw observations. Lifecycle
qualification remains separately attributed. The principal owns the companion
Windows native comparison workflow and owner benchmark package.

Native transient masks, native throughput, hosted measurements and owner
graphical observations remain distinct. This orchestration establishes no
physical Mixed2048 latency result or graphical capacity claim.

## Local verification

On 2026-12-02, the request guard passed 11 adversarial tests, the control-input
custodian passed eight tests, the Godot attempt custodian passed 12 tests, and the
unchanged Linux and Windows shard verifier suites passed 16 and 50 tests. The
active CI-provider policy check passed. YAML parsing and `git diff --check` passed.
These are infrastructure checks, not substitute Native, MSVC, Godot or performance
execution results. Hosted receipts must be attached after the explicit campaign.
