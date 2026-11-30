---
title: WEB-RENAISSANCE-001 bounded Web preview final native gate
status: Current
document-kind: audit
scope: Exact final source and fresh hosted native preview/cancellation/attestation controls; browser latency remains separately qualified
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [WEB-RENAISSANCE-001-HANDOVER.md, docs/audits/2026-11-30-web-renaissance/WEB-RENAISSANCE-001-CONTINUATION.md, docs/audits/2026-11-30-web-renaissance/browser-modern-tools.md]
---

# Bounded Web preview: final native gate

The corrected source
[`dd352f7d2c17ddb06a75f83761589c6a4871b2d6`](https://github.com/techrote/cybersand/commit/dd352f7d2c17ddb06a75f83761589c6a4871b2d6)
passed **65 checks with zero failures** in fresh hosted native CI, job
`141927165908`, at 14:42:14 UTC on 30 November 2026.
The [original-log-derived receipt](browser-preview-budget-final-native.json)
records exact source hashes and selected unchanged timestamped log lines.
This proves native correctness of the final scheduling logic and reconstructed
committed fixture. It does not measure browser preview latency.

## Change and boundary

The existing shared dialog performed one 2,048-cell native plane unit or one
8,192-cell color unit per process callback. A 512 proposal consequently needed
at least 160 callbacks even when more work could fit within one frame.
The actual ddc922c Chromium preview took 93.88 seconds, just beyond a generic
90-second UI wait; its final screenshot contained a verified native proposal.

Web now repeats those same private native units under a soft 8 ms budget, with
at most 32 iterations and 65,536 requested cells per callback. Color preparation
uses 1,024-cell units. Visibility, attempt serial, generator lifetime and phase
are checked between units; phase changes stop that callback. The native source
fence and explicit installation remain unchanged. Desktop keeps its existing
single-step behavior. Existing native calls and final digest/texture creation
remain atomic, so 8 ms is a scheduling target plus one atomic unit/finalization,
not a hard callback deadline.

An independent review caught that the shared `WebPolicy.inline_jobs()`
intentionally excludes threaded Web. The dialog's own preview has no Thread
path and stays synchronous in both exports. The final predicate is therefore
`OS.has_feature("web") or WebPolicy.inline_jobs()`: all Web exports use the
budget, while the native forced-policy fixture and normal desktop behavior
remain available.

Both native recipe admission and the shared dialog bound chunk size to 256.
The maximum 65,536-cell unit is admitted and progresses. A defensive terminal
refusal handles an invalid or oversized unit after admission, preventing an
otherwise unsupported first unit from remaining permanently pending.

## Actual fresh native results

| Recipe | Desktop callbacks | Forced browser callbacks | Longest observed control turn | Exact material SHA-256 |
|---|---:|---:|---:|---|
| GEN-007 Deepworks 512 |160|30|12.949 ms|`5dc2667ec29775ad93c5bf5a90445d565c7fd931599259a89c5b437549be9fd2`|
| strata-natural 512 |48|24|10.768 ms|`8918d3ad42b020ff5e386c8c5e23d30d7e05523769f16365bf8430eae84f88ea`|

The fixture compares complete materials, source/provenance/receipt packets and
color rasters across both scheduling policies. Cancellation during native and
color work removes installability and rejects stale attestation; explicit
restore recovers the exact previous accepted proposal. It also proves the
phase transition yields, unsupported GEN-007 2048 coverage remains refused,
an actual 256 chunk progresses once and yields, native 512 admission refuses,
and an oversized post-admission unit terminates.

These callback counts and turn timings belong to the native control host.
Actual Chromium threaded preview/install and responsiveness remain a separate
browser requirement. The harness now allows a bounded 180-second native preview
wait, reports elapsed/status, fails on visible refusal and retains every
source-qualified install/progression assertion.

## Source and evidence custody

Final product SHA-256:
`c18b45d8e18b1d0dac8f6b76f17e22d2f696e92453efbd3db2eebf5aa19b0a75`
(36,028 bytes). Committed fixture SHA-256:
`e41857fc7d30c2549f19c84c3de3fa30b037a814ea88008624cc4ba0a165ebf0`
(7,330 bytes).

The entire fetched decoded job log was 629,290 bytes with SHA-256
`2668ec9aefd6f118afc3bb9620edc580c3685f9d2afccabd4ea2718a5c588fb7`.
The receipt preserves selected original lines and that complete decoded-log
identity; it is not a substitute for the full log.

The execution workspace became unavailable after the local 65-check pass.
The initial product was reconstructed and matched its recorded pre-failure
hash exactly. The test was reconstructed from recorded patches without an
independent match to its lost original file hash. This subsequent fresh hosted
execution is therefore essential evidence for the committed candidate. The
later both-profile predicate change is explicitly a new source revision, not
a relabeling of the recovered initial product.

```sh
"$GODOT_BIN" --headless --path godot \
  --script res://tests/test_web_generator_preview_budget.gd
python3 tools/web_browser_smoke.py --directory build/web-threaded \
  --browser chromium --scenario tools --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/final-preview-browser --timeout-seconds 1200
```

Use a source-matched export and a fresh output directory. Keep the first
command's native scope separate from the second command's ordinary browser
input, rendered witnesses and native installation/progression evidence.
