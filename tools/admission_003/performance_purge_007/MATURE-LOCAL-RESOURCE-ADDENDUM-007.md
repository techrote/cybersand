# Mature 007 — local resource addendum

**Current disposition: FAILED / INCOMPLETE. No Mature pass, physical performance acceptance or merge authorization.**

This addendum supersedes only the pending-retry status in native review checkpoint
`e2bde0b6d51ae660810990644fa2002734e90036`. That earlier checkpoint remains a
historical record. It does not replace either original attempt or rewrite any
qualification result.

## Unchanged source and obligation

Both local attempts used primary application
`5d0cf68a91ceae671802b2a01ed488e8e09d7577`, the genuine B native runtime compiled
from `5feaf97c9bde0525b360bbb3f25a978d75aaddc6`, and retained Rapier source
`ec3755372b78ab6929c86492b8e2a9eeeb3cfe52`. The complete 163-file raw native/build
scope and modes were authenticated equivalent; no fresh compilation was claimed.

Both preserved the original real-display fixture, 32,768 growth ticks, 257
literal rest Steps, cut/response/reopening assertions and 1,200-second case
deadline. The separate graphical wrapper had an explicit 2,500-second bound.
Neither deadline expired. These runs are qualification attempts on Linux
Xorg/llvmpipe, not TITAN RTX gameplay measurements.

## The two original outcomes

| Attempt | Original case result | Last original progress | Qualification outcome |
|---|---|---|---|
| 1 | SIGKILL, return code −9 after 66.104 s | Growth tick 1,530 | Failed; no terminal result. |
| 2 | SIGKILL, return code −9 after 130.992 s | Growth tick 5,587 at application elapsed 127,584 ms | Failed; no terminal result. |

Neither emitted an engine/script error before its final recorded progress.
Earlier progress and successful assertions cannot convert a signal death into
successful natural completion.

Attempt 1 overlapped delivery's graphical smoke from
**00:23:22.597091 to 00:24:00.652207 UTC on 11 December 2026**
(subprocess duration 37.984876 s). No valid peak RSS or before/after OOM-counter
population was retained for that attempt. Its termination cause remains
unresolved; the second attempt does not retroactively establish it.

Attempt 2 was the one authorized retry after resource preparation, with other
local Godot jobs idle. It added the existing external process-tree observer and
a bounded read-only host memory journal. Other shared-host activity was not
fully attributable. Its supervisor call boundaries were
**00:49:07.013070 to 00:51:18.019825 UTC on 11 December 2026**.
The wrapper itself returned ordinary exit code 1 after 142.358835 s, retaining
the original failing result.

## What the additional resource evidence establishes

| Observation in attempt 2 | Retained measurement |
|---|---:|
| Original process-tree samples | 130, at a configured 1.0 s interval |
| Peak simultaneous sampled tree RSS | 1,421,094,912 bytes |
| Maximum observed per-process VmHWM, root or descendant | 1,421,582,336 bytes |
| Observed process-tree CPU | 307.73 s |
| Sampler wall cost | 0.083042146 s |
| Host OOM counter before the case | 44 |
| Host OOM counter at 00:51:17.247181 UTC | 44 |
| Host OOM counter after termination, 00:51:18.019087 UTC | **45** |
| Host shared memory before/after the case | 5,298,656 / 6,472,260 KiB |
| Lowest sampled host available memory | 1,103,332 KiB |

The sampler reported no observation errors. It bound the engine root by
PID/start identity `832/4471855` and one observed descendant by `903/4472465`.
CPU is a sampled lower bound and shared resident pages may be counted more than
once. The per-process peak above must not be presented as a GPU allocation or
as the whole-host peak.

The OOM-counter increment and SIGKILL are temporally coincident. This is evidence
of a host OOM event at the termination boundary. Kernel victim records and
allocation-origin attribution remain unavailable. The global shared-memory
increase is not established as a rendering, simulation, publication or feature
regression.

Xorg was a sibling of the adapter and outside the engine-rooted sampler;
its RSS and peak were not recorded. All explicit artifact, log and seven fresh
profile/TEMP/TMP destinations were under `/workspace/library-files`, verified
as ext4 on `/dev/vdc`. Only ordinary Xorg lock/socket paths used `/tmp`.
Internal Mesa/Xorg shared allocations were not separately observed. Those
output-path checks do not identify the owner of the rising host shared memory.

## Recovery and next qualification context

Complete local records remain under the mission recovery root:

- `native-evidence/final-primary-mature-original/`
- `native-evidence/final-primary-mature-display/`
- `native-evidence/final-primary-mature-isolated/`
- `native-evidence/final-primary-mature-isolated-display/`

Attempt 2 used the unchanged prepared driver
`native-evidence/run_original_mature_isolated_007.py`, SHA256
`36268d28aede30e0b50708eef2b9fb8c8e88c9840e4701572f94fe38fcb5ffe9`.
Its complete display-wrapper process log has SHA256
`2fd7d5d1305914e5a9c651ddc7ce0ce5eb6494e830b810aed96643253442730a`.

The workspace went offline after the full receipts were written and the
measurements above were read back. At publication of this addendum, those full
raw files remain host-dependent; this captured metadata is not a substitute
for recovering their complete populations.

No third local retry was launched. The proposed next context is one dedicated
hosted original Mature case, with the same work and deadlines, authentic
retained-runtime custody and original result readers. Its result must be
recorded separately. A resource explanation does not constitute qualification
or authorize weakening the original contract.
