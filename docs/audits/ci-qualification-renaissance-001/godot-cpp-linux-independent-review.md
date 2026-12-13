# Independent Linux dependency build readback

Independent review on 3 December 2026 authenticated the complete Linux build
population from [run 47000118979, attempt 1](https://github.com/techrote/cybersand/actions/runs/47000118979/attempts/1).
The registered source is `ac41be10a748c51001e69922f3ef9ceeadef7990`, tree
`b3afbbf864c9db21db1265e1068310405809ed07`. The original workflow conclusion
remains **failure** because its Windows experiment encountered the separately
preserved [archive-decoding refusal](godot-cpp-original-refusal-review.md).

## Original custody and complete inventory

Artifact **15669558676** contains 14,626,791 ZIP bytes with SHA-256
`09b3de2cb2569ac4b6ee298ad5901b17a4395f1c088edfca80744ef070141994`.
Independent readback checked the provider's size and digest, all 27 original
members and CRCs, and exact equality of extracted member bytes. All 267
registered build-input hashes match the actual published Git source.

Original producer job **143890124241** is independently bound through its API
source/run/attempt metadata and decoded upload log. Its recorded artifact ID,
ZIP digest and upload size match this exact artifact, and artifact creation is
inside the producer's execution envelope. The original Linux job conclusion is
success; the workflow conclusion remains failure.

The original frozen reducer from `eec544dddc808c8ce23287637fa9839ae69023e7`
returns passed, complete=true with no failures for the original four rows. All
four timed command receipts match their original files, the exact registered
source/run/attempt and natural success; all eight command and source-preparation
logs verify. The original commands explicitly record the required 2/4/4/2 job
sequence. Complete source, compiler and configuration identity holds before
and after each arm. The generated inventories contain exactly 1,089 compiled
objects and 2,135 generated inputs, equal across all four arms.

The retained library has 84,962,728 bytes and SHA-256
`bc5f860471475c745ebad2b45988607a15c9a35c6996b0f08fea37570e6ef666`.
The reviewer decoded and hashed **all 1,089 actual member payloads**. Their
ordered names and content hashes match the recorded inventory, and the full
`(basename, hash)` multiset matches all path-indexed compiled objects. Legitimate
duplicate member names retain their separate contents and multiplicities.
Every original memory-sample file hash, sample count, maximum sampled process
tree RSS and minimum host available-memory value was also checked.

## Same-worker measurements

All four arms used fresh source and build roots on the same hosted worker with
four logical CPUs. OS caches were not cleared. The measured command is the
dependency build; shared checkout, tool acquisition, evidence transfer and
the rest of the workflow are outside this denominator.

| Arm | SCons jobs | Build wall seconds | Aggregate child CPU seconds | Peak sampled tree RSS bytes | Minimum host available bytes |
|---|---:|---:|---:|---:|---:|
| A1 | 2 | 341.195349 | 672.284751 | 458,522,624 | 15,031,640,064 |
| B1 | 4 | 265.016431 | 974.360426 | 674,263,040 | 14,975,336,448 |
| B2 | 4 | 265.426137 | 976.220530 | 739,332,096 | 14,915,772,416 |
| A2 | 2 | 347.827729 | 683.877928 | 483,168,256 | 15,140,102,144 |

The two-job mean was **344.511539 seconds** and the four-job mean was
**265.221284 seconds**, an observed **23.0153% reduction**. That saves
**79.290255 seconds, or 1.321504 unweighted dependency-build runner-minutes,
per build** within this registered population.

Aggregate waited-child CPU rose from 678.081340 to 975.290478 seconds,
**43.8309% higher**. These aggregate values include the command's descendants
and may include apparatus queries; this experiment does not attribute the
increase to individual compiler or ownership processes. The largest sampled
four-job process tree was 739,332,096 bytes and the lowest recorded host
available memory was 14,915,772,416 bytes. Sampling is observational and does
not establish an unsampled absolute peak.

## Admission boundary

**PERFORMANCE GO — correctness and benefit established within the registered
Linux dependency-build population.** Source and build-product equivalence are
independently authenticated, and the improvement is measured in two arms per
configuration on one worker. This supports a narrowly bounded Linux dependency
concurrency candidate with the CPU tradeoff retained in its admission record.

This result does not qualify Windows dependency builds, application behaviour,
ordinary native or graphical tests, whole-workflow speedup, or account-wide
runner economics. It does not turn the original workflow green. A production
change still needs the frozen cumulative source's applicable full qualification
and a separate admission decision. No cross-run compiled objects or historical
test results were reused by these arms.

The adjacent [machine-readable review](godot-cpp-linux-independent-review.json)
records exact arm timings, original receipt hashes and verifier identity.
Original archives, receipts, memory samples and logs remain outside Git.
