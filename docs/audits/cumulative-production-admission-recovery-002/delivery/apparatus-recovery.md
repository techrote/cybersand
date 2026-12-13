# Recovered delivery apparatus corrections

Recovery date: 2026-12-04. Disposition: Draft/HOLD.

This recovery ports only the three reusable qualification corrections from
`7cfdb4af57761a3df820eccfca1f568afeee2693`. The separate frozen replay workflow
and telemetry-only Pause observer remain identified historical evidence; they
are not imported as product changes.

The cumulative graphical reviewer now expects the two full specimen IDs that
the unchanged application actually emits. Complete capture census, image bytes,
dimensions, hashes, and negative controls remain required. A separate
`--source-root` permits an independently identified reviewer to inspect a frozen
application checkout; all six supporting modules must still exactly match that
delivered source. The change does not replace application source or relax archive
identity.

The publication controls now write their declared LF bytes explicitly on Windows.
An explicit CRLF negative control preserves refusal of a different LFS pointer
identity. This fixes the synthetic positive fixture rather than normalizing
runtime evidence.

Recovery validation on Linux:

| Command | Result |
| --- | --- |
| `python3 tools/rapier_production/test_evaluator_archive.py` | 22 controls passed |
| `python3 tools/rapier_production/test_runtime_publication.py` | 42 controls passed |
| `git diff --check` | Passed |

The same donor apparatus already has actual Windows execution in
[run 47335119954](https://github.com/techrote/cybersand/actions/runs/47335119954).
Fresh GitHub inspection confirmed all three jobs succeeded. That run separately
identifies observer D3, delivered application T2 and published runtime R. It does
not retroactively turn the original failed delivery reviewer or full regression
into successful runs. No new Windows engine execution is claimed by the Linux
control recheck.
