# Independent review of paused capture servicing

4 December 2026. **Draft/HOLD.** Specialist B reviewed the held principal
candidate `8fc646460eb84ad626345fb725e1de477aa83b34`. The candidate adds a
seventeen-line worker change and a local causal probe. This is a source review,
not an application qualification or an admission of the candidate into the
preserved evaluator.

## Reviewed ownership and fences

The additional service loop is called only from the existing native worker after
its ordinary paint service. It requires the worker to remain running and paused,
an existing busy paint owner, no pending replacement request, and operation kind
`capture`. It never invokes native simulation, edit admission, another World,
Rapier, or a second mechanical owner.

The guard and the following `_consume_paint(true)` call have a mutex boundary
between them. Under the existing single-owner contract this does not admit a
new request: only that same owner clears the busy slot; `paint_queue` refuses a
held slot; and after completion a new request must first occupy `_paint_pending`,
which the service guard refuses. The candidate does not consume a second capture
or a queued edit in its accelerated path.

Each original 4,096-cell executor slice reconstructs the current context and
checks cancellation epoch, World generation, authored-baseline generation,
native revision, tick, construction settings and current pause. Scene commands
and `paint_stop` advance the cancellation epoch. A Play request is checked again
inside the normal consume boundary. World replacement and pending source changes
retain their original refusal. The native source and body-coverage checks are
unchanged, and the complete original read result is required for successful
capture.

Mechanical acquisition still refuses active authoring or a retained capture
receipt, stops and joins the native worker, and rechecks admission before
transferring custody. The new helper is not called by the mechanical owner pump.
No new owner or World pointer crosses that boundary.

## Retirement and failure paths

A pending cancellation during a finite read slice takes effect at the next
unchanged slice boundary. A completed capture may already have a successful
receipt when cancellation arrives; the existing paint controller separately
retires its follow-on Fill/history action. The original Workbench regression
explicitly covers cancellation after capture completion and before receipt
consumption. Faster reads must retain that test.

Stopping the worker clears `_running`, advances the paint epoch and joins the
thread. The service helper exits when `_running` becomes false; it introduces no
new wait or independent thread. Native failure remains refused through the
normal consume context. The extra capture slices use the existing const
`stored_material_at` and `rigid_body_id_at` bindings; they neither advance the
native World nor create a new native failure-producing operation between those
owner checks. Existing partial-edit handling is unchanged because edit slices
are excluded.

The time condition is checked **between** original bounded slices. One slice can
finish after the existing scheduled interval ends. This is bounded slice
servicing with the original finite-unit latency, not a hard preemption deadline.
The original publication follows that worker turn; no original test deadline,
cell budget, slice size, renderer selection or production default changes.

## Review result and qualification boundary

No blocking source-custody, replacement, cancellation or second-owner defect was
identified in this candidate. The local probe checks complete captured values,
source generation/revision/tick equality and timing. It does not itself establish
cancellation, replacement, retained history, graphical performance or the full
13-scene application requirement.

Before product admission, retain the original
`test_paint_editor_executor`, `test_paint_editor_native`,
`test_paint_editor_workbench` and `test_art_undo` controls, together with a matched
complete application replay on the actual candidate. Any elapsed-time benefit
must remain separate from the unchanged original censored observations. The
predecessor and the failed frozen `c6fb494a…` evaluator attempt remain distinct from this held
candidate.
