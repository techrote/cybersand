# Independent Water Lab pause acknowledgement projection review

**Source review: no blocking issue found. Runtime follow-up remains pending.** This review covers application `5f1f260aa4067f2a7ff6d15bbc8aac24e59e77db` over `8eed45faa2033888e109a1a907e84950cec386f6`. It grants no merge or product acceptance.

## Observed failure and bounded diagnosis

The original combined-app run `48706916918` retained eight passing original controls, a parser failure in the new owner fixture, and four Water Lab observations that stopped at the unchanged pause acknowledgement predicate. Its artifact is `16485171874`, SHA256 `5574ab430d114ca217f29ce27927d60278cc10416dd24aac78290ce3c8975aa9`.

The parent's artifact-only readback, run `48710351019`, job `149731793812`, confirmed all four actual Water installations at generation 4/tick 0 with the expected mode, policy hash and completed image. Their old Workbench extent was zero. After warmup they were paused, Water-active, and at native ticks 660/553/520/713, but the snapshot acknowledgement field was absent in every case. The bootstrap Workbench snapshot had acknowledgement 1. The original failed observations did not separately record the new request serial or the private owner acknowledgement value; neither value is inferred here.

Readback artifact `16485845204` is 362,632 bytes, SHA256 `db071a3bb09fd750045b9c92d75895b25b11e6864b376ae26f2ee3b371b89ac8`. These raw facts are attributed to that parent readback; this specialist independently reviewed the exact source and patch.

## Authority and exact reversal

The original [worker](https://github.com/techrote/cybersand/blob/8eed45faa2033888e109a1a907e84950cec386f6/godot/scripts/simulation_worker.gd) increments the pause request serial for frame intent in every world mode. The generic owner advances the acknowledgement only after consuming a paused turn that performed no native tick. The mechanical owner has its separate existing authority path.

The snapshot previously exported this acknowledgement only inside the nonzero Workbench-extent block. Correctly retiring that Workbench owner therefore removed the field from Water snapshots while leaving the existing request and acknowledgement machinery intact.

This conditional projection is inherited from [accepted main `05e8049`](https://github.com/techrote/cybersand/blob/05e8049054bc3b7ef8c87a809ffd1c57fcba972e/godot/scripts/simulation_worker.gd#L4669-L4694), worker blob `725667aef7e86ee2295bc9a49a712dd1e55f6d7e`, independently fetched for this review. C3’s successful Workbench retirement exposes it after entering Water. This bounded source comparison does not establish the field’s first introduction.

The reviewed change moves that same scalar export into the common snapshot dictionary. I reversed the insertion and restored the former assignment; the **entire worker then exactly matched the original bytes**:

| Item | Exact identity |
|---|---|
| Base worker | `4622872c203d67e1370edea9654f9ab7bcf1a874` |
| Reviewed worker | `ab22c11d87f48c7aac584987ba4f24437450e7f2` |
| Reviewed source tree | `bd4946489c2aee02138039933bf5079969dfc74b` |
| Supplemental owner fixture | `473fea0eaa02d4e65972199330b1e8a234bf54d9` |

Both runtime acknowledgement writes and initialization remain byte-identical. The publication function contains no acknowledgement writer, so moving its read earlier does not advance the counter. Request handling, paused-Step admission, tick, health, cancellation and generation fences are unchanged.

[SharedWorkbench.toggle_pause](https://github.com/techrote/cybersand/blob/8eed45faa2033888e109a1a907e84950cec386f6/godot/scripts/shared_workbench.gd#L1916-L1928), blob `e5881848c62ac5b8c4ac434e3533842ca41108e6`, synchronously calls `host.update_worker_frame_state()` before returning. The unchanged common observer subsequently reads the pause request serial. Its predicate therefore checks the submitted ticket against the published acknowledgement.

The supplemental fixture explicitly types the observed `WeakRef` and adds public request/acknowledgement census. Its actual Water Pause control requires a fresh request serial and the real snapshot acknowledgement at or above that request while paused. This strengthens the new fixture; the original Water helper predicate and watchdogs remain unchanged.

## Follow-up scope

Run the unchanged original Step-admission control, the corrected supplemental owner-transition fixture and the four actual Water Lab cells. Preserve the previous raw failures. Do not infer execution success from this source review or from ordinary READY.

The frozen follow-up source is `311da0ce40a1f18a0913cead9e554f1f259e0502`, tree `40a3a1639493967862c950aaf5d8a23217368def`, Godot tree `de1dcdf3ee69ec53a7a8df2efb0e0b409a37e31e`. Independent comparison against reviewed `5f1f260` confirms that only the supplemental fixture changes, to blob `b69e656e04bdd76e1b1c00f1dd81a96b4a50195b`. It adds five final-record observations: reference body count, native result-array length, pre-Play native tick, prior pause request and submitted pause request. Assertions and production code are unchanged; worker blob remains `ab22c11d87f48c7aac584987ba4f24437450e7f2`. The new observation values remain unexecuted at this review checkpoint.

The exact 8eed→5f comparison changes only the worker GDScript and supplemental GDScript fixture. No compiled native/build input changes; the genuine 7e/275 DLL remains the applicable runtime under the unchanged complete 163-input verifier. No rebuild, new snapshot architecture, additional native work or synthetic acknowledgement is justified.

The eleven unticketed Step observations remain unresolved. PR #966 remains Draft/HOLD.
