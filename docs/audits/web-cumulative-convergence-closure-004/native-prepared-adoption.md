# 004 native increment A: prepared payload and bounded stored copy

Parent: 7bb8ddd2b441d43ae415db0660166f1a8198a21e. Frozen cumulative donor: 9c80df0d4db2a2ce9b74885b5ee097030e82531f. #878: 6639cedf0ba6c357d871d0be56aaf5a8982a2f47. #887 material source: 382be4d1f4459edb1d66ae48d7010be0e64c6ec6.

Exact donor blobs:
- native/include/cybersand/water_normalization.hpp: 0c513df949707ece55c9ec1ad09cdb9f9e7ac319
- native/include/cybersand/liquid_run_receipt_native_capture.hpp: 0023df762ad3b15d763084f718cf1623b54669f1
- native/include/cybersand/prepared_world.hpp: fcd4026252131fdeeafd89bf92700557f3f6bbee
- native/include/cybersand/bit_rows.hpp: 07b6d931984d5c4430ba5a17a47d65fa31fca68f
- native/tests/test_liquid_run_receipt.cpp: 3da0da961091e2f80e652dd4af1807b4e4645220

The World declaration and implementation use exact donor sections for hard-surface bits and stored row copies, not whole-file replacement. The source retains the 003 material implementation, original SHA-256 portability header, worker scheduling, physical hashing and application ownership. No object-shard mechanical code, active Claude liquid solver branch, or desktop capacity promotion is imported.

The streaming payload writer, complete stored row scan, count-checked one-pass prepared capture and no-normalization hash reuse are adopted as one coherent native group. Admission still checks actual full-domain bytes and immutable counts. The donor receipt tests are retained; the existing source-bound standalone native/WASM probe now includes a separate field-at-a-time original payload oracle, stored-lane equality, hard-surface bit equality, coordinate preflight guards, changed tuple and extra-cell refusal, and invalid candidate isolation. Diagnostic builder times are stderr only, not parity inputs.

Status at commit: implementation, NOT qualification. Both real WASM profiles, native and combined sanitizer checks, actual browser routes and package evidence must be assessed on this commit. No performance benefit inferred from source alone.

Remaining: physical hash and wave/active metadata reconciliation; hard-surface rectangle packet adoption; cumulative bridge/session ownership; matched editor; expanded browser corpus and large botanical performance. No mainline merge or readiness claim.
