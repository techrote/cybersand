---
title: ObjectShard M4 shared source-query index isolation
status: Historical record
document-kind: audit
scope: Authentic AD4 extracted evaluator failure, real Git controls and bounded source-query correction
canonical-for: []
last-reviewed: 2026-11-29
related-documents: [README.md, extracted-index-integrity-review.md, input-identity-boundary-review.md]
---

# Shared source-query index isolation

**Draft/HOLD. The sequence-13 evaluator failed its final integrity check. The
sequence-14 correction requires fresh hosted and independently extracted Windows
qualification. No merge, default activation or physical acceptance is claimed.**

## Preserved original failure

Application `ad4f76126597709dc7a6a55d71963f372c8a1576`, tree
`332fb1891cbe7f9d056b5d28fe4dcc73033d98e5`, includes accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`.
[Delivery run 46262145743](https://github.com/techrote/cybersand/actions/runs/46262145743)
ended with 25 successful jobs, one failure and one skip. Fresh extracted Windows
job 141371209467 downloaded and executed the exact uploaded evaluator, then
failed the actual shipped `Verify Evaluator.cmd` with
`Changed evaluator payload: source/.git/index`. The linker audit and guarded
runtime publication were skipped; no runtime child commit was produced.

The [original failed execution artifact](https://github.com/techrote/cybersand/actions/runs/46262145743/artifacts/15317669434)
is 112,720,561 bytes, SHA-256
`fc24e024481de76648aa1ea13deb569085377415de0fbf6ac12ec16d90bc32a6`.
It preserves all original outcomes, both exact index files and the complete
sequential expected-file census: 27,012 matches and one index mismatch among
27,013 expected files. The census is not atomic and does not inventory unexpected
files. Its narrower 71 M4 cases, 44 declared accepted-feature cases, four owner
launcher invocations, loaded-module observations and collector passed their
original readers. Those passes do not qualify the failed evaluator.

Independent byte parsing of the two 1,168,850-byte version-2 indexes verifies
8,784 entries, valid SHA-1 trailers, identical paths/object IDs/modes/stages/flags,
the exact committed tree and identical TREE extension bytes. The 8,160 changed
entries differ only in cached creation/modification timestamps. Exactly 97,264
timestamp bytes and the 20-byte checksum differ. Original index SHA-256:
`eded676c6655267a188d23a683d1d6826bc4ac3e0bebb6a9dccd1ba5b06bdb7d`;
captured current index:
`a8396c51e48190b6c311d33fe8bdc6dfb3970fc63802755d23298c98d38c5c92`.
No original bytes are normalized, restored or exempted from validation.

The first actual M4 import telemetry row records 14:11:49.185505 UTC; the captured
index mtime is 14:11:49.920674 UTC. The source computes that row's timestamp
before its telemetry source query. This is a consistent call-order correlation,
not proof identifying the hosted writing process. A scoped Git diff can refresh
entries outside its pathspec, so the broad changed-path set cannot distinguish
the two inherited source-query callers below. The older sequence-11 failure has
no captured post-execution index; this newer evidence does not fill that gap.

## Reproduced mechanisms and correction

The existing M4 script admission already isolated its name-only diff. Two other
reachable inherited callers still used the real index: native source admission
before and after the M4 campaign, and timing telemetry recorded after cases.
Independent disposable real-Git controls reproduced original index writes for
both callers with unchanged text and binary source. They also retained dirty
native refusal and exact telemetry patch hashes. These are source-custody
controls, not application, physics or Windows execution.

One shared `tools/ci/readonly_git.py` helper now serves all three queries:

| Caller | Original comparison retained | Result retained |
| --- | --- | --- |
| Native candidate source | `diff --exit-code HEAD -- native/include native/src godot/native_extension` | Clean source proceeds; dirty source still raises exit code 1 with the original diff output. |
| Execution telemetry | `diff --binary HEAD` | The original decoded/stripped patch hash or null observation, cache and metadata fields remain unchanged. |
| M4 script admission | `diff --name-only -z HEAD -- ...` | Exact NUL-delimited path semantics, allowed runtime overlay and dirty-source rejection remain unchanged. |

The helper copies the selected index byte-for-byte to a temporary directory
outside the source tree and supplies `GIT_INDEX_FILE` only to the one subprocess.
Git's comparison flags and refresh policy are unchanged. Index discovery and the
diff share one remaining operation allowance. The original index is checked in
a `finally` path on success or failure; an external mutation is refused and is
not repaired. Temporary copies are cleaned. Native direct-script and namespace
import routes both remain supported.

The helper is explicitly recorded in generic and Windows regression input
inventories and the classic Lab qualifier's dependency list. The mainline runtime
publisher records both it and the changed telemetry module. M4 and accepted
feature inventories already discover `tools/ci` recursively. The M/P/C compiler
driver tuple is unchanged because it imports neither module. Strict package,
extracted-route, compound-scenario and failure-capture readers remain unchanged.

## Verification and remaining gates

The local first executions passed 28 readonly-source test methods, all 71
mainline contract tests (including those 28), and nine telemetry/native-reader
tests. The real-Git cases cover clean and dirty text/binary source, staged and
deleted changes, native untracked refusal, split indexes, original patch-output
comparison, private-copy cleanup and both import routes. Controlled clock and
mutation cases exercise deadline and `finally` guards; three parser controls are
explicitly reader-only. The separate strict payload negative still refuses a
changed raw index even when HEAD and working content agree.

Independent fixed-call replay preserved all original Git bytes and process
environment in clean and dirty native/telemetry arms. Native dirty source still
returned exit code 1 with identical output. Telemetry clean source still returned
null; dirty text and binary patch hashes matched the original queries exactly.
The unchanged original query comparators still refreshed cached timestamps.
All three specialists reviewed the correction or its original raw controls.

Request sequence 14 requalifies the resulting source and packages it again for
a fresh independent Windows download/extract/execute. The sequence-13 final
failure remains failed. Broader full-GDE Windows failures from both sequence-13
attempts also remain recorded: retained-Water startup, actor-picking startup and
Batch Lab native-owner deadline. The index correction does not claim to explain
or repair those application readiness failures. Native/Godot application code,
accepted-main semantics, material/geometry limits, the 16-body capacity and the
separate M5 successor are unchanged by this source-custody correction.
