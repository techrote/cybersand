# Bounded read recovery, 2 December 2026

Disposition: **SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE** for this isolated
transport correction, subject to independent review and cumulative exact-source
qualification. This is a CI-only candidate; no merge or production publication
is implied.

## Demonstrated gap and correction

Accepted main `7b991938a2b66e3d82e062873eac654eada02282` uses
`performance_history.GitHub` both for advisory history and the mandatory
`godot_attempt_custody` resolver. Its authenticated GET previously aborted on the
first transient HTTP or socket failure. A temporary metadata outage could
therefore force a separate coverage-job rerun after all behavioral work had
already finished.

The candidate retries the same read at most twice after HTTP 408, 429, 500, 502,
503 or 504, a connection reset/abort/refusal, a timeout, temporary DNS failure,
or an incomplete response. Backoff is one then two seconds unless a valid
`Retry-After` requests a delay of at most thirty seconds. A longer or malformed
server backoff is not ignored: the read fails. Every read, redirect, page and
retry shares the original operation deadline; no retry creates a new allowance.
Principal review added a post-read deadline check: a blocked read returning
bytes or EOF at/after that deadline is refused. The existing socket operation
timeout remains at most thirty seconds; an in-flight read may take that bound
to return before refusal. The result is never accepted late, and the hosted
outer timeout is unchanged.

Each retry starts from the original API GET, discarding all partial response
bytes and reacquiring any signed storage redirect. Repository authorization is
attached only to `api.github.com`. Redirect scheme, credentials, port, count,
payload bounds, strict JSON and downstream archive/digest validation remain
mandatory. Authentication/authorization failures, missing or expired artifacts,
permanent DNS/TLS errors, malformed JSON and identity/coverage refusals receive
no automatic retry or historical-success fallback.

Only sanitized retry reason and delay observations are retained. Neither token
values, API request paths nor signed storage URLs are included in that list.
Transient recovery cannot turn a producer failure into success, change selected
artifact IDs, replace a failed attempt, or satisfy a behavioral gate.

## Local qualification

The implementation and controls are in `tools/ci/performance_history.py` and
`tools/ci/test_performance_history.py`. On Linux x86_64, Python 3.12.16:

| Command | Actual result | Scope |
|---|---|---|
| `python3 tools/ci/test_performance_history.py` | 47 tests passed, 11.405 s | 31 retained controls plus 16 added transport/observation controls |
| `python3 tools/ci/test_job_performance.py` | 6 tests passed | Accepted retained-execution timing attribution |
| `python3 tools/ci/check_ci_provider_policy.py` | Passed | Provider and runner routing unchanged |
| `git diff --check` | Passed | Patch whitespace |

The added controls cover a recovered 503, exhausted 502s, permanent HTTP errors,
resets/timeouts/temporary DNS, TLS/permanent DNS refusal, numeric and dated
`Retry-After`, excess/invalid backoff, a deadline shared across multiple calls,
already-exhausted allowance, discarded partial bodies, repeated early EOF,
malformed JSON/oversized payload refusal, fresh signed redirects without token
forwarding, and unsafe/excessive redirect refusal. Clock-controlled fault
fixtures validate the actual transport implementation without waiting through
network-scale failures. They are sensitivity tests, not hosted speed samples.

## Cost and remaining limits

The success path adds no request and no delay. One recoverable transient read
adds one GET and its declared backoff; repeated failure adds at most two GET
attempts. Redirects and reads remain inside the existing shared deadline.
This proves a bounded local recovery mechanism. It does **not** establish a
hosted outage rate, saved runner-minutes, billing change, or end-to-end speedup.
Those quantities remain unmeasured; no numerical saving is claimed.

Original logs and attempt-specific artifact names are unchanged. A failed
producer, missing latest artifact or mismatched source remains a qualification
failure and still requires appropriate corrective action or an explicit rerun.
Behavioral tests always execute freshly under their existing contracts.

## Admission and reversal

Admit this transport change independently of any scheduling or compilation
candidate after source review and ordinary applicable tooling/hosted gates.
No permissions, dependencies, runner labels, matrix caps, publication leases or
test inventories change. Reversal is the focused transport/test commit revert;
the prior behavior is immediate failure on the first transient GET. Historical
failed and successful observations retain their original identities either way.

Canonical CI runbook synchronization is owned by the mission principal. Runtime
contracts, native/compiler inputs, package extraction, scientific workloads,
owner controls and physical acceptance are unaffected.

## Constructor allowance sensitivity follow-up

Independent specialist review found an inherited optional-constructor edge:
`GitHub(timeout=float("nan"))` and an infinite override could admit a mocked
response after a clock advance from 100 to 1000 because comparisons with the
nonfinite deadline did not establish expiry. Current production callers use the
validated finite policy default; no original hosted evidence is invalidated by
this synthetic observation.

The constructor now accepts `None` for the existing policy default, or an
explicit finite positive integer/float allowance. Booleans, zero, negative,
nonfinite, nonnumeric and unrepresentable numeric values fail before creating
the HTTP opener. Eleven malformed-value controls prove no request-capable
client is set up; positive controls preserve the one shared deadline and the
policy-default behavior. The complete history and custody suites pass **67
tests in 22.657 seconds**, including all existing retry, redirect, truncated
read, post-read expiry and source/attempt controls.

The [compact original witness and correction register](transport-allowance-review.json)
retains the observed pre-correction outcomes, changed file hashes and original
control-output hash. Raw output remains outside Git. This is a safety correction
with no measured hosted turnaround benefit; reverting this isolated guard and
its controls restores the prior constructor behavior without changing source,
artifact selection, test coverage or runtime publication.
