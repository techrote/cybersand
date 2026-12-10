# 006B actual application scheduling reversal

## Finding and scope

The actual ANGLE Wall companion demonstrates a reversible scheduling cause of
the observed idle-workload delay. With the same native owner, unchanged polling,
and the same running application, Ready-to-Running p99 changed from **58.3314 ms
before** an owner-only relative-priority change to **0.0348 ms during** it, then
returned to **58.4104 ms after restoration**. Waiting-to-Ready median remained
approximately **0.535 ms**. The unchanged reference process retained roughly
58 ms Ready-to-Running p99 in all three periods.

This is direct evidence that ready-thread resumption is a large, recoverable
component of this actual hosted application's cadence loss. It does not identify
individual timer-expiration timestamps, establish every historical B stall's
cause, identify the competing threads' renderer modules, or select a default
production priority. Required pacing remains present. The heavier SandWater
observation below establishes a material limit to the result.

## Exact application and observer

[Hosted run 48582678820](https://github.com/techrote/cybersand/actions/runs/48582678820)
completed successfully on 10 December 2026. The separate observer was
`9baa53702a98b09dc86d13b41ce62fc40f83f6e2`, tree
`acbb0828332713ea2f2ee4773184b497e5dbb0f1`. The clean application remained
`3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9`, tree
`2137678404f1b41ca3b51fca5507aa1cbeb23f57`. The genuine DLL came from producer
[48569329047](https://github.com/techrote/cybersand/actions/runs/48569329047):
SHA256 `2fbca7dde1ee2b5ac0ad62ba1d9facd1f1966f3de7dd71f7ff51afe6b06909ab`.
Both arms used the same authenticated official Godot 4.7 executable, console
launcher and Rapier DLL. This is the frozen companion application, not a new
Published B or original Mature performance admission.

| Artifact | ID | Original ZIP SHA256 |
| --- | --- | --- |
| Wall | 16422932535 | `6d7c6bdf984734d8db2f3630fdf027130caa2bdd472dcef7bc820b16ec5124be` |
| SandWater | 16423408326 | `1e994752ffe9cc12267c06645bc68f7f3ae0a5c7cc596909c82fe145c7ed49a9` |

Each fixture ran reference then intervention sequentially on one Windows host.
Each process completed exactly 120 warmup plus 1,800 measured native ticks with
one requested worker. Physical identities agreed within each fixture:

- Wall: `7c71d262da8b49ed0058ff8c773e10fbd1d12147695fe5b99ca23bbf867de014`.
- SandWater: `e55b994c5dc445aef41330b9cdcd475385aedfeb5c9211c4ce281dc215863a8d`.

The original supervisor, fixed-work count, 60 Hz rate, strict three-interval
debt-reset rule, physical work, publication and terminal fence remained intact.
The original high-resolution helper and full 250 microsecond polling pattern
were used throughout both processes.

## What the trace joins

Only after the existing post-warmup marker and successful activation of an
owned, uniquely named WPR session did the controller perform the reversal. It
held a query-only handle to the actual native owner, independently joined its
thread creation identity to the policy controller's private handle, and verified
the controller's original engine-child process identity before any write.

The phases requested two unchanged seconds, eight seconds with relative
priority zero or plus one according to assignment, then two restored seconds.
Actual API-write uncertainty is excluded from the three raw-QPC bands. The
owner-plus-one exposure, measured conservatively from before the first write
through after restoration, was 8.0549314 seconds for Wall and 8.0007878 seconds
for SandWater. Every readback retained process class ABOVE_NORMAL (32768) and
enabled dynamic priority boosts; only the one owner thread's relative priority
changed, from zero to one and back to zero. Original session cleanup and
restoration completed.

Each scheduler chain requires an observed Waiting switch-out, one Ready event,
and a subsequent switch-in of the retained owner. Ambiguous, missing and
boundary-crossing chains remain excluded. One-QPC-tick cross-CPU order is not
treated as established. Preempted Ready intervals are reported separately.
These are whole-owner scheduler events, not a per-helper or timer-expiration
join. The raw QPC frequency was 10 MHz. No Godot/QPC epoch equivalence is used
here, and no native-tick cadence is assigned to an individual QPC band.

## Wall: delay disappears and returns

| Assignment and phase | Complete waiting chains | Waiting-to-Ready p99, ms | Ready-to-Running p95, ms | Ready-to-Running p99, ms | Ready fraction of band | Ready intervals ≥50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Reference, pre | 472 | 0.7044 | 26.0254 | 58.4352 | 81.72% | 13 |
| Reference, middle | 1,838 | 0.9598 | 23.0689 | 58.3051 | 81.11% | 58 |
| Reference, post | 446 | 0.5790 | 21.0175 | 58.5991 | 82.32% | 16 |
| Owner +1, pre | 512 | 0.5796 | 21.0252 | 58.3314 | 81.62% | 18 |
| Owner +1, active | 12,592 | 0.9717 | 0.0156 | 0.0348 | 2.53% | 0 |
| Owner +1, restored | 471 | 0.9712 | 23.0281 | 58.4104 | 81.05% | 18 |

The owner-plus-one band's Ready worst case was 15.0504 ms, compared with
59.2470 ms before and 59.3356 ms after. Its long-Ready rate of at least 50 ms
changed from 8.46 per second to zero and then 8.91 per second. This rate and
the fraction of elapsed band avoid presenting the larger number of successful
short waits as if it were an equal observation population.

![Wall ready-resumption reversal, with unchanged reference](timing-priority-reversal-wall.svg)

The plot's six source rows are retained in `timing-priority-reversal-wall.csv`.
`timing_plot_reversal.py` reproduces the figure from the qualified machine-readable
review; it performs no independent evidence admission.

Switch-in dynamic priority was predominantly 12 before the intervention,
13 or 14 during it, and 12 after restoration. The explicit API policy and these
ETW values are separate witnesses; the trace does not establish the origin of
each dynamic boost. Scheduled Running occupied approximately 5.44%, 11.80% and
6.25% of those three bands. This includes intervening interrupts and is not
GetThreadTimes CPU. During the active band, Waiting-to-Ready still totaled
6,884.0841 ms of 8,054.9002 ms: legitimate pacing was retained, and the additional
short-poll execution has a measurable scheduling cost.

The complete, separately timed 1,800-tick Wall records were 35.626391 seconds
and 33.992970 seconds, with 50.5271 and 52.9235 Hz native start cadence. Native
call means were 0.043135 and 0.046499 ms. Whole-observation owner CPU was
2,062.5 and 2,125 ms, and application frame p95 was 88.098 and 89.929 ms.
Only about eight seconds of the second process had changed policy, and both
processes were traced. These whole-process values do not constitute a balanced
untraced production speed comparison. The intended result here is reversible
attribution of ready resumption, not an overall throughput claim.

## SandWater: heavier work limits the benefit

The longer SandWater fixture reached native-call means of 17.0639 and
16.9167 ms, with approximately 84% of one core attributed to the native owner.
Whole fixed-work completion was **39.552219 seconds reference versus
39.707191 seconds intervention**; frame p95 was 161.952 versus 162.013 ms.
This pair provides no overall completion improvement.

The intervention process had only 2, 66 and 3 complete Waiting-to-Ready-to-Running
chains in its pre, active and restored bands. Their Ready p99 values were
5.7960, 0.6714 and 5.9236 ms, but the tiny outer populations cannot support the
strong wait-tail inference available for Wall. The separately classified
preempted-Ready populations were 108, 291 and 185; their p99 values were
43.9928, 15.9917 and 78.6564 ms. This is consistent with a scheduling response
to the intervention while substantial computation, preemption and application
contention still dominate the heavy route. It supplies no universal 60 Hz
guarantee and should not be substituted for the earlier 600-tick workload.

## Independent replay and remaining decision

All four actual traces were replayed from the preserved decoded records using
the sealed application's original helpers and genuine decoder identity.
No Windows decoder execution is claimed for the Linux replay. All 16,500
complete waiting chains, all three band metrics per process, both whole-worker
detail files per process and every physical-work readback match the original
derived JSON values. Detail bytes differ only by Windows CRLF versus LF; this
is recorded as normalized-byte and JSON-value equality, not identical raw SHA.
The decoder receipts contain no property errors or truncation, and the original
whole-worker admission checks preserve the loss and scope gates.

The independent addendum at `6f6c98665` also validates the complete read-only
outer policy snapshots, their scalar types and successful queries, their
bracketing of the bands, and their containment inside the owned WPR interval.
It does not rewrite the frozen observer or original records.

Recovery paths under the mission root are
`evidence/hosted/priority-reversal-48582678820/` for original ZIPs and artifacts,
and `evidence/hosted/priority-reversal-independent-<fixture>-<assignment>/`
for fresh replay outputs. The machine-readable review is
`evidence/hosted/priority-reversal-independent-review.json`, SHA256
`7742fb93f4bda0a691ece45cc9ace1aba7fd5f35374f7f037a286397dc6cbdb6`.
It retains exact application, policy, ETL, decoded, decoder and replay hashes.

The justified next step is qualification of the explicitly scoped, reversible,
default-OFF owner policy, with separately controlled wait-mechanism ablation
and genuine new producer inputs. Any reduction in short-poll overhead must be
measured together with cadence, frame responsiveness, CPU and exact physical
work. The unrestricted long-wait synthetic regression remains rejected until
the relevant production mechanism is independently qualified. This finding
does not grant original Mature, Step, scientific or default-runtime admission.
