# Art guide packaging admission correction

4 December 2026. **Draft/HOLD.** The first fresh collaborative Art
[run 47368876069](https://github.com/techrote/cybersand/actions/runs/47368876069)
at `c6fb494a5a67a055866bac5604774aaf503e8267` stopped before either platform's
application jobs. Its original result remains **infrastructure blocked before
application execution**, not an Art application failure or qualification pass.

The existing scope controls passed 30 tests and evaluator packaging passed seven.
Collaborative packaging passed 26 checks and correctly refused the newly added
relative link from the shipped owner guide to `ART-RECOVERY.md`: that audit is
not an immutable file inside the installed evaluator. This link was introduced
with the recovery's runtime-admission documentation. The package guard exposed
a documentation defect; its containment and hash requirements remain intact.

The correction makes that optional historical reference an immutable HTTPS
repository link at the already published source. All owner instructions remain
in the shipped guide, with no required external appendix. The
[readback](art-guide-packaging-recovery.json) binds the original artifact and
three raw logs, the failure class, correction and subsequent local controls.
All four existing admission test scripts now pass: 30 + 7 + 27 + 4 = 68 tests.
This verifies the apparatus correction locally, not the hosted application.

The original shared request still schedules collaboration, preview and capture.
A second explicit request path,
`tools/fixtures/cumulative-recovery-art-collaborative-request.json`, schedules
only the unchanged complete collaborative workflow on the recovery branch. It
allows the blocked collaboration to retry without duplicating the already
running preview/capture campaigns. Its JSON content is durable request metadata;
it does not select shorter tests or alter any gate. For example:

```json
{
  "schema": "cybersand.cumulative-recovery.art-collaborative-request.v1",
  "prior_failed_run": 47368876069,
  "scope": "Complete original collaborative workflow on both platforms",
  "preserve_original_workloads_and_deadlines": true,
  "disposition": "Draft/HOLD"
}
```

The hosted retry must execute the original populations and preserve its own
exact-source receipts before any application qualification claim is made.
