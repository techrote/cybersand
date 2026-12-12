# Fresh Windows Pause and cold presentation readback

4 December 2026. **Draft/HOLD.** This checkpoint records the first two completed
jobs from the five-case [focused Windows campaign](https://github.com/techrote/cybersand/actions/runs/47361203732).
Both original cases passed. Neither result establishes a causal correction of
its predecessor failure, full-regression qualification or physical owner acceptance.
The Water and two botanical jobs were still executing when this partial record
was assembled.

## Source and independent artifact custody

Both jobs used source `108592f32add50cfbc125168e8f1a1089f93b9be`, tree
`3b2c9e1fcd0c6841adad4d7572fe7bb1d18ed4ef`. The exact source, native/Rapier pair
and official Godot engine remained unchanged before and after execution. Both
source checks reported a clean tracked tree. The original full-regression
registry supplied the case, display mode, selectors and watchdog.

The [machine-readable readback](fresh-windows-early-readback.json) records the
GitHub archive IDs, archive byte counts and SHA-256 values, source/runtime pins,
original raw-log and receipt hashes, fixture hashes and original results.
An independent download verified each ZIP against the GitHub artifact digest,
checked every ZIP member CRC, rejected unsafe paths and symbolic-link members,
and checked raw-log hashes against the execution receipt. Console-launcher and
actual-engine hashes remain separately named: the Windows console wrapper is
`d8055fb8…`, and the engine process reports `b2ca888d…`.

| Original case | Actual result | Original watchdog | Original failure disposition |
| --- | --- | ---: | --- |
| `test_workbench_running_workshop` | 18 checks, no failures, natural exit 0, 27.654 s; headless | 3,940 s | Unresolved nonreproduction |
| `test_workbench_presentation_submission` | 12 checks, no failures, natural exit 0, 82.147 s; graphical | 1,200 s | Unresolved nonreproduction; cold startup remains slow |

The passing import processes are retained separately: 14.941 seconds for Pause
and 14.149 seconds for presentation, each with its original 1,200-second
allowance. They are not included in the case durations above.

## Ordinary Pause

The original single Pause action was accepted. Its bounded observer recorded
`paused=false` before and `paused=true` afterward in process frame 2,270. Physical
tick 840 and published native tick 678 remained unchanged across the transition.
The owner was not retired; terrain was ready; native failure, pending install,
physical operation, Step, paint, reciprocal and flatten flags were false. Frame,
physical, published-native and persistent-authoring error fields were empty.

The exact original 14-second running observation and original assertions remain
in force. This is another passing replay with useful guard evidence. The original
Windows failure lacked those before/after guards, so it cannot be assigned a
cause from this later successful transition. It remains unresolved.

## Graphical cold presentation

The unchanged stock graphical held-limb case used the compatibility renderer,
ANGLE, safe render thread and Microsoft Basic Render Driver. Its first draw was
recorded at 62.924 seconds; the second draw at 64.984 seconds had the requested
512-by-512 world applied and `ready=true`. That meets the existing 90-second
mount gate. All twelve original placement and generation-fence checks passed.

The original failing run reached its first draw at 93.425 seconds and missed the
same gate. No product or shader change between these observations establishes a
causal fix. The fresh result demonstrates successful completion on this hosted
Windows run, while the minute-long cold mount remains a performance limitation.
The snapshot serial advanced from 215 to 3,990 before the first draw, with native
tick zero, and to 4,086 by readiness. These counters demonstrate publication
progress; they do not identify CPU thread ownership, GPU execution time or
scanout.

The fixture reports `engine_atomic_admission=false` and its scope is stock
graphical paused multipart placement. This evidence does not admit an unsupported
atomic presentation mode.

## Remaining work

Retain all original full-regression classifications. Read back the Water and
botanical cases independently when their raw artifacts arrive. If those cases
repeat their timeouts, use their actual frontiers to select focused observations
of publication, callback and draw boundaries without changing workloads,
deadlines, the material catalogue or renderer defaults.
