# Independent Step/gallery interface review

**Finding:** the local observer reproduces a preexisting difference between completed Step authority and an immediately observed paused gallery boundary on both published B and 006C. It does not establish the precise cause of the hosted original gallery failure. No 006C change to pause, Step, scheduling or acknowledgement authority was found. The original failure remains a failure for admission.

This is an independent source and evidence review by the render specialist. The [machine-readable review](STEP-GALLERY-BOUNDARY-INDEPENDENT-REVIEW.json) records source hashes, all four result/log hashes, unchanged Main function hashes, missing-ticket observations and limitations. Evidence is `evidence/step-gallery-boundary-bccb`; observer source is `a230893d240f0994f1eb0e0621688e40d21341d7`, SHA-256 `05fbb4cd14d161139ed33a9873eda6dba7bc59c6b9f3917c14c96c47fd737cb5`. B is `cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f`.

## What the evidence proves

The independent replay verified 1,028 exact one-tick Steps and 3,112 observer checks, source/runtime receipts, natural process completion, unchanged static CPU image hashes and current uploaded generation/revision fences. The observed literal predicate is `host.paused and bool(worker.paint_state().paused)`.

| Process | Steps | Predicate false | Current completion ticket | No current ticket |
|---|---:|---:|---:|---:|
| B, first | 257 | 92 | 89 | 3 |
| C, first | 257 | 117 | 114 | 3 |
| C, second | 257 | 75 | 71 | 4 |
| B, second | 257 | 51 | 50 | 1 |
| Total | 1,028 | 335 | 324 | 11 |

In all 335 local false observations, host pause is true while copied paint pause and the retained Main snapshot pause are false. The 324 tickets join the observed immutable publication serial, generation, tick, revision and current Step serial. Each of the remaining 11 rows retains an older disposition; that disposition cannot prove the current Step's pathway. They remain explicitly unassigned.

## Why the source permits this observation

In the unchanged B worker, a Step sets `local_paused=false`. `_consume_paint` copies `paused = local_paused and _paused`. `_publish_paused_step_locked` explicitly issues a healthy publication ticket without relabeling the ticking turn paused or advancing pause acknowledgement. `_paused_step_completion_matches_locked` binds the current publication and control fences without requiring the copied pause flag.

Unchanged SharedWorkbench `native_step_completion_matches` and `reconcile_step_completion` can clear `step_pending` from that healthy completed turn without requiring `paint_state.paused`. By contrast, the original gallery's `laboratory_screenshot` checks the immediate paused predicate before its material-publication wait. These are distinct observable boundaries, even when the completed material image is authoritative.

Worker, SharedWorkbench, original gallery and original completed-image Step source bytes all equal B. Eleven relevant Main function spans—including Step admission/adoption, snapshot consumption, frame-state publication and `finish_texture_upload`—also equal B. The complete Main diff and the changed presentation helpers contain no new authority writes or calls. Presentation cost can nevertheless change when an existing asynchronous boundary is observed.

## Limits and 006B/007 handoff

The hosted failure's instantaneous operands and ticket were not retained. **Which operand was false there, and whether that failure followed this same pathway, remain unknown.** Four process counts do not establish equal failure probability or a causal scheduling regression.

This observer overrides the inherited `run`, uses a static 512×512 wall scene and evaluates the exact gallery predicate. It does not execute the full original Step fixture, actual gallery capture or Mature population. Image checks authenticate current generation/revision fences and before/after CPU bytes, not per-Step GPU readbacks. Paint state and Main snapshot are not one atomic read: 116 observations already have paint pause true while Main's retained snapshot pause remains false.

The only terminal-false arm became paused one diagnostic frame later at the same tick. That observation occurs after all immediate predicate samples; it repairs no original assertion. The observer also omits the material-domain certificate from its runtime hash list, so this narrow receipt is not complete presentation-source custody.

006B/007 should reconcile and qualify completed Step, immutable image and gallery pause boundaries together, preserving exact ticks, image authority, generation fences, honest pause acknowledgement and unchanged original acceptance. Capture the hosted operands and current-ticket relationship before assigning its cause. No worker, ACK, gallery, fixture, deadline or production change was made in this review.
