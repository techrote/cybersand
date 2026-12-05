# Windows terminal JSON decoding correction

Read-only publication preflight of the original
[Windows application artifact 15813895203](https://github.com/techrote/cybersand/actions/runs/47272336770)
found a qualification apparatus mismatch before the fresh application source
freeze. The 83,986,158-byte original ZIP has SHA-256
`ef30927c57286c4284cac04a85fdd37ffe6bc0373539b9d4707752d3792d9056` and describes
source `e5a3cd523fac560fc42b2d56e0c3beac807309e7`.

All original raw log hashes match their process rows. Exactly three of the 99
terminal reports differ from their UTF-8 log records:

| Case | Affected observation | First divergence |
| --- | --- | --- |
| `cumulative-session-native` | Capture-cancelled status | `·` became `Â·` |
| `cumulative-navigation-status` | Water scenario status | `·` and `²` became `Â·` and `Â²` |
| `cumulative-instance-selection` | Two owner-acknowledgement refusal messages | `·` became `Â·` |

The producer used `Path.read_text(errors='replace')`, which selects the host's
default text encoding. Decoding each original raw log as Windows cp1252 exactly
reproduces its stored terminal report. The independent publication verifier
correctly decodes the original bytes as UTF-8 and refuses the mismatch. Thus
the original application assertions and natural zero exits remain recorded
passes, but this archive cannot pass strict publication preparation. Neither
the original reports nor their classifications are rewritten.

The correction makes captured Godot log reads explicitly UTF-8 in the common
executor and application, package, extracted review, committed runtime,
independent registry, window-close, biology and diagnostic consumers. It
preserves each raw file, SHA-256, process limit, assertion and strict publication
equality check. Compiler output and unrelated source reads are unchanged.

Two causal controls execute real child processes emitting UTF-8 terminal JSON.
One reproduces the observed cp1252 default at the observer boundary; the other
executes Python under `LC_ALL=C`, `PYTHONUTF8=0` and
`PYTHONCOERCE_C_LOCALE=0`. The legacy omitted-encoding read disagrees in both
controls, while the corrected producer preserves the exact original bytes and
Unicode report. All 13 common qualification controls, 41 publication controls,
eight extracted registry controls and three biology receipt controls passed
locally. Fresh hosted Windows execution remains necessary to qualify the
corrected candidate's actual 99-row application envelope.

Specialist B independently read the same unchanged archive and corroborated
the exact three-row/Windows-codepage diagnosis in
[the independent readback](windows-terminal-utf8-independent-readback.json).
This finding does not close the separately retained Windows first-draw or
extracted graphical initialization failures. Disposition remains **Draft/HOLD**.
