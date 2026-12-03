# Frozen publication source-contract refusal and separate corrective diagnostic

The selected implementation remains `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` (tree `b73f3d399a52b0877a0cd9c9733215dea3058cfc`). Its complete publication verifier **failed**. Both original Windows consumers, the complete owner archive byte check, and the separate shipped-native comparison passed within their recorded scopes. None of those passes erases this publication refusal.

## Original failure

After correcting the first observer's incomplete source checkout, auxiliary run [47040170858](https://github.com/techrote/cybersand/actions/runs/47040170858), job 144026307457, authenticated all 2,907 execution and 128 native inputs, the complete owner ZIP, and the original Windows build plus both consumer ZIPs. Frozen `publication.verify_independent` then refused with:

> Independent archive source inputs differ from the authenticated candidate

The exact 1,616-byte failure receipt has SHA-256 `15f9098dc87889aaf8c6f74794f7ec97e266e37f542248e7b982928141ac8ef9`. Original decoded logs and provider artifact metadata are retained here. This refusal occurs before the remaining complete publication checks; those checks are not reported as passed.

## Established mechanism

The archive manifest records raw member bytes. Frozen `source_identity` records canonical execution bytes, converting CRLF to LF only for its existing `TEXT_SUFFIXES` and `TEXT_FILENAMES` lists. The publication guard incorrectly compares these different ledgers directly.

Exactly 34 of 2,907 entries differ; none is missing. Thirty PowerShell files use the repository's CRLF checkout rule. Two JSON and two text fixtures intentionally retain raw CRLF bytes in Git under a `-text` rule. Thus the defect is raw-versus-canonical ledger semantics, not solely checkout conversion. Independent principal and material-integrity reviews confirmed every raw digest against the sealed manifest and every canonical digest against both the candidate and frozen Git source. The complete path/digest proofs are retained.

## Narrow, unapplied correction

The standalone `../source_identity_successor.py` reads every required member from the actual ZIP, requires a unique regular member, checks its exact raw hash against the immutable manifest, then applies only the existing frozen CRLF policy and compares the resulting digest to the authenticated candidate. It does not normalize BOMs, whitespace, bare CR bytes, or unregistered binary suffixes.

`../publication-source-identity-successor.patch` is an **unapplied proposal** against frozen 6571. It adds that helper and replaces only the incorrect raw-versus-canonical predicate. All surrounding archive, runtime, candidate, launcher, application and native checks remain unchanged. No selected production file was edited. Independent A and B reviews verified exact helper AST parity and unchanged remaining statements.

Six dedicated tests passed, including binary, text mutation, BOM, bare-CR, missing, duplicate, directory and raw-manifest refusals. All 48 existing material-convergence tests passed with the proposed patch in a separate complete-input/Git-index fixture. Two preliminary incomplete test-fixture attempts failed during imports and are described in the retained local receipt; they are not counted as qualification.

The separately registered hosted diagnostic runs this standalone helper on actual owner archive bytes, retains the original 34 raw members, and rehashes the full inner archive afterward. Its success would qualify only this source-contract correction. It does **not** pass frozen 6571, run the full modified publication validator, publish runtimes, repeat Windows execution, or establish physical owner acceptance.

## Independent Windows path evidence

The original wrapper uses `C:\\Users\\RUNNER~1` while Python's strict path resolution records `C:\\Users\\runneradmin`. The auxiliary supplementary native-path assertion now derives its canonical extraction root from six successful engine/project commands across three hash-bound application receipts. Only that exact observed profile alias is admitted; every remaining extraction component, each role-specific executable and every output path stay fixed. The original literal assertion refusal remains preserved in Specialist B's native-only evidence. This separate observer correction was not the cause of the frozen publication refusal above.

## Original admission enforcement

The original final admission artifact is retained byte-for-byte in `original-admission.zip`. Its SHA-256 is `ccf0a3baddbd0ec037b96261a0e30f29f53f3f7f6c419c50ba5323faa07dcae2`; size 14,273 bytes. Re-running the unchanged reducer reproduced its exact register: 20 passed and two failed original execution gates. The failed original admission job naturally exited 1; the runtime publication job was skipped. The full campaign has 24 jobs, separate from its 22 execution-gate register.

The updated typed register adds the frozen publication source-contract failure as another mandatory blocker. Documentation, AMD p99, original early-cut, matched-largest control completion and runtime publication requirements retain their existing dispositions. **Draft/HOLD remains in force.**
