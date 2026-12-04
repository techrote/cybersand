# Firefox Threaded startup forensics 003 — experimental HOLD

Source evaluator: run 47382710261, artifact 15864923693, exact inner ZIP
a0c4664ee1f4d4e927e479982a9958267898951d872ffe63e35626ce8a010860.
Predecessor source 5f67d6730e51877ecb129b69272855b5e83ebf7a, tree 8523c7a7fd24ff59426e0a0987f1dd13e5f76778.
No original evaluator edits, production-policy changes or automatic retries.

## Recovered evidence

- Original run 46808848188, attempt 1 artifact 15571275604:
  d1659d2f762d81c191f7311772c35fc69d7645c146c18ed3713677ad5a7f628d;
  attempt 2 artifact 15862999601:
  7ab344c5910e0282f104ba7265736327cd3921ac1cacd26d1546d3dc2770d003.
  Both archives contain 21 entries, downloaded and ZIP CRC checked. Attempt 1 has
  no contender exception receipt; attempt 2 has executable-memory allocation
  warning and InternalError: out of memory at loadDylibs / receiveInstance.
- Successor Windows Firefox Threaded job 145217888610, artifact 15865353588:
  f0e4d479bce0cb0a8503c1522430afb98aa0980510f6da8266810f2ac24d9d34.
  42/42 requests finished; 32/32 Worker constructors and Playwright Worker
  receipts; last request finished at ~3127 ms; terminal snapshot at ~120188 ms.
  Visible/focused, isolated, loader 100%, runtime and scene absent. Same
  executable-memory warning and out-of-memory stack as original attempt 2.
- Matched successor Chromium Threaded artifact 15868665906: 24 checks passed,
  32 Worker constructions, runtime and scene published; successor Windows
  Firefox Compatibility artifact 15865319853: 24 checks passed, no Workers.
  All downloaded archives passed CRC and matched advertised SHA-256.
  Windows harness copies normalize CRLF to the same Git blobs as Linux copies.
  The predecessor helper itself was not separately copied; its Git identity
  exists, but direct archived-byte authentication remains unavailable.

Generated index.js: receiveInstance invokes asynchronous loadDylibs without
awaiting/rejecting runtime readiness. loadDylibs adds a run dependency and
removes it only on success. Pthread loading occurs later in preRun, so 32
constructed Worker objects cannot establish that the load message was sent.
The exact failing dynamic library and executable-memory constraint remain
unresolved. Do not infer the first original attempt had the same exception.

## Registered experimental arms

Control = unchanged predecessor served package, new harness custody only.
Observe = separate derivative with bounded main-realm generated-code events
for main instantiation, dynamic library entry/rejection/completion, per-Worker
load send/loaded ack/run send, runtime initialization and publication.
Reject = observe plus a pre-runtime dynamic-link rejection bridge through
Emscripten readiness and Godot SafeEngine promises, requesting termination of
the not-yet-dispatched pool. It does not remove a failed startup dependency,
retry, start partial runtime, alter worker count or claim memory correction.
The harness may terminate the wait early only for a visible explicit refusal;
that is a failed launch. Cleanup requests are not proof of physical retirement.

The Windows Firefox/Linux Chromium matrix runs the real persistence route
with pinned artifact bytes and existing 120-second launcher deadline.
Candidate indices and checksum inventories are separately retained. No new
native build is claimed; generated derivatives are not production evaluators.
Initial local preparation of both generated variants passed Node syntax and
sealed-payload checks against the actual predecessor package. Browser results,
mixed-profile, paused/active-owner, repeated samples, failing-library identity
and resource-limit causality remain pending; no correction claim.
