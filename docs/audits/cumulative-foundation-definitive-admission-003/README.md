# Cumulative foundation definitive admission 003

The owner requested completion through mainline merge on 6 December 2026.
Correctness, watchdog, runtime provenance and graphical gates remain mandatory.
The candidate remains Draft/HOLD until applicable qualification completes.

Frozen P5: `8a1c235842dc52fdd2929f631d81820d4d37348d`.
PR #966 is stacked on #958, #932 and #930; final admission must reach main
with reviewed history preserved.

The runtime-delivery workflow adds explicit manual `use_committed_selection`,
false by default. Ordinary requests retain same-run builds. Manual mode uses
exactly `tools/cumulative_mechanical/runtime-selection.json` after producer
identities are committed. Original archive authentication, complete input
custody, application populations, portable consumers and watchdogs remain.
An intentionally skipped producer admits consumers only in this explicit
mode. A failed fresh producer cannot be bypassed.

This supplies the source-selected evidence required by the unchanged
[publication verifier](../../../tools/rapier_production/PUBLICATION.md).
Publication remains restricted to its eight library/provenance paths.
Committed-checkout execution and final-source admission remain separate.
This preparation checkpoint claims no repaired implementation or final pass.
