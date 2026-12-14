---
title: PixelFlyers post-976 frozen evaluator and qualification handoff
status: Current
document-kind: reference
scope: Immutable ae8e0fe application delivery, exact hosted artifacts, retained failures and bounded continuation
canonical-for: [pixelflyers-post976-frozen-delivery]
last-reviewed: 2026-12-13
related-documents: [README.md, ../pixelflyers-post976-owner-guide.md, ../../research/pixelflyers/post976-hosted-linux-qualification.md, ../../research/pixelflyers/post976-hosted-windows-qualification.md, ../../research/pixelflyers/post976-final-visual-review.md]
---

# Frozen evaluator and qualification handoff

**Usable assessment candidate; Experimental / Draft / HOLD. Do not merge.**

[Implementation PR #1013](https://github.com/techrote/cybersand/pull/1013) and the
isolated [three-file persistence prerequisite #1014](https://github.com/techrote/cybersand/pull/1014)
remain draft. Current operational scope and the feature register are in
[the recovery README](README.md). The portable application is frozen; later CI
and documentation work does not silently change the evaluator.

## Download and verify

[Download the Windows candidate artifact](https://github.com/techrote/cybersand/actions/runs/49109616496/artifacts/16674462019).
GitHub may require sign-in. Its outer artifact contains the actual portable ZIP
and companion identity record. The separately delivered file with the exact
name below is the same inner ZIP, not the GitHub outer artifact.

| Identity | Exact value |
| --- | --- |
| Portable ZIP | `CyberSand-PixelFlyers-ae8e0fe99842-Windows.zip` |
| ZIP size | **103,218,986 bytes** |
| ZIP SHA256 | `b499d40b60762cfd8f60b85a2a255afcf0415d92754481084827d570b2db87ba` |
| Application commit | `ae8e0fe99842be0162051645bd6e3809d9cc5853` |
| Application tree | `6043923cec7a0a11595ce01b38688612365bf2dd` |
| Native Windows DLL size | 10,254,336 bytes |
| Native Windows DLL SHA256 | `301f179a6ac90282115ce3ef919bca4240b0a47a236e1a063b40e8a1553fb78f` |
| Rapier DLL SHA256 | `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22` |
| Archive members | 2,540 files, 244,454,971 expanded bytes |
| Manifest / source comparison | 2,539 manifest files / 2,520 source-map entries |
| Candidate workflow | `af2615ab6c06413e4301cb3f63ee406d27b72d00` |
| Independent audit workflow | `f87937f7f48ca3a6e14b793181b5d3a241e6d923` |

The GitHub outer artifact is 103,219,628 bytes, SHA256
`9c5e896ad98f195e01f4e08d3b476f707b5ecf661fbe83c509d90862233abcc4`.
The two archive identities are intentionally distinct.

Extract the portable ZIP to a new short path, run **Verify Package.cmd**, then
**Start PixelFlyers.cmd**. The launch opens a paused compact AEROLAB with Wisp.
The package includes Godot 4.7, original pinned Rapier, fresh native DLL, required
signed VC runtime dependencies, retained licences and **READ-ME.md**. Use
**Collect Diagnostics.cmd** if reporting a problem. Thirteen additional
environment launchers are included; their availability is not qualification of
every route.

## Source and archive custody

[Independent audit run 49111131016](https://github.com/techrote/cybersand/actions/runs/49111131016)
passed **47 checks**. It verifies the API artifact identity, both ZIP CRCs and
safe paths, all member and manifest bytes, source files against frozen Git,
all 230 native inputs plus three builder inputs, fresh native provenance,
engine/Rapier/licence/VC staging records and all launchers. Missing, extra and
unresolved LFS files are rejected. Windows signed-runtime staging previously
verified Authenticode; the Linux audit verifies that record and the exact bytes,
rather than claiming to repeat Windows certificate validation.

The final audit artifact is
[16674702439](https://github.com/techrote/cybersand/actions/runs/49111131016/artifacts/16674702439),
421,768 bytes, SHA256
`271e7e993d8821431e6bd0f0b4b24d09173cc50658deaf995138c6d5add6c87f`.
Its `audit.json` SHA256 is
`7f29522c0bc3155b5c95826da9dac73845d11f322cc0b08bbbc5639007f50601`.
A separate specialist review passed 19 custody checks, SHA256
`70217fc11a966bea46f0128772aacb044cecd2b9ff4553cecc086dd94544aacb`.
Root also rechecked the final downloaded inner ZIP and every manifested file.

The current branch contains the frozen application plus three subsequent scoped
workflow files and final evidence documentation. Publication must preserve that
boundary. It does not update repository-wide admitted-runtime provenance or turn
this candidate into mainline.

## Hosted execution matrix

| Execution | Result | Exact scope |
| --- | --- | --- |
| [Original run 49104838650](https://github.com/techrote/cybersand/actions/runs/49104838650) | Windows build PASS; Linux overall FAIL | Linux 36/37 application, native 10/10 normal/sanitizer, atmosphere, landing, rendered and continuous pass. Pelican and original bare-Xvfb Lab focus fail. |
| Original Windows evaluator in that run | Pre-application FAIL | Sixteen historical long Git paths blocked checkout. It is not a flight or native failure. |
| [Recovery 49108357824](https://github.com/techrote/cybersand/actions/runs/49108357824) | Pre-application FAIL | Long-path checkout/source verification passed; old external Microsoft licence URL returned 404. |
| [Actual Windows 49109616496](https://github.com/techrote/cybersand/actions/runs/49109616496) | Overall FAIL, candidate retained | Fresh extraction/launcher/import pass. Application 36/37, only Pelican fails. Landing, original gallery, atmosphere/destruction/Water gallery, six-expedition gallery, native Lab and continuous-input gates pass. |
| [Initial Linux follow-up 49110780636](https://github.com/techrote/cybersand/actions/runs/49110780636) | Workflow validation rejection | Invalid job-level runner context; no runner/application execution. Corrected workflow uses GITHUB_ENV after runner assignment. |
| [Managed Linux 49111130962](https://github.com/techrote/cybersand/actions/runs/49111130962) | Application Lab PASS108; outer observer FAIL | Actual native focus/input works under Openbox; unchanged observer requires Windows display and rejects X11. Source/native immutable before and after. |
| [Delivery audit 49111131016](https://github.com/techrote/cybersand/actions/runs/49111131016) | PASS47 | Independent archive/source/provenance review; no new flight or rebuild. |

The fixed Windows preparation uses the already admitted retained-licence helper.
Backend versions and native/compiler inputs are not changed to bypass the two
pre-application failures. The final Windows source and extracted-file checks
remain valid after all application execution. The all-Windows-gates evaluator
artifact is correctly skipped because Pelican fails; the earlier independently
verified candidate is the delivered archive.

## Evidence artifacts and media

| Population | Artifact | Bytes | SHA256 |
| --- | --- | ---: | --- |
| Linux original | [16673907486](https://github.com/techrote/cybersand/actions/runs/49104838650/artifacts/16673907486) | 21,623,657 | `ae84d24bc8e371f6540decb2e2fa7ceae5e4435160fa407c693a2525ba813ba9` |
| Windows original | [16675695239](https://github.com/techrote/cybersand/actions/runs/49109616496/artifacts/16675695239) | 18,017,240 | `dbb7a4ff5bf1cf69793d18a602f14d8efef850317403cb7bd2d8c1117eccf6ee` |
| Linux Openbox follow-up | [16675101570](https://github.com/techrote/cybersand/actions/runs/49111130962/artifacts/16675101570) | 17,016,684 | `524c199f528e9a337cae5e01d29ebdf3b50da9529c9b1dad46bdf550e3b91826` |
| Portable audit | [16674702439](https://github.com/techrote/cybersand/actions/runs/49111131016/artifacts/16674702439) | 421,768 | `271e7e993d8821431e6bd0f0b4b24d09173cc50658deaf995138c6d5add6c87f` |

The continuous Windows MP4 is 1,062,428 bytes, SHA256
`e0693fed1fe7dbb15e5ba791fef53c34231e8147d26a557368cda9aac2de17a2`,
25.44 seconds from 163 timestamped original PNGs plus the terminal hold.
The original Linux MP4 is 1,005,372 bytes, SHA256
`8c3df980fd43567c3606e1b8ac0ccc293acbf85740df9a668ef013d8309f81b2`,
25.4 seconds from 199 original PNGs plus its terminal hold. Neither has invented
frames, interpolation, removed black frames or a speedup. Video timebase is not
application FPS. Size normalization/padding accommodates child/main viewport
dimensions.

These sequences show bounded hover-assisted Nimbus flight, calm/gust comparison,
actual Water release and a Lab structural cut followed by continued assisted
operation. Windows releases 120 cells; original/managed Linux release 68.
The 36-cell cut changes geometry/mass/inertia but these particular recordings
retain control and propulsion fractions at 1.0. They do not demonstrate an
actual collision or powered emergency recovery. Independent native impact,
ordinary actor contact and manual landing have separate receipts.

## Remaining work, bounded by the evidence

- **Pelican:** investigate the same asymmetric pontoon-removal fixture on both
  platforms. The deeper flotation response passes; angular deltas 0.172510 and
  0.169407 fail greater-than-0.2. Establish physically justified model/fixture
  correction without casually relaxing the acceptance condition.
- **Child-window capture:** investigate readiness of newly opened Lab framebuffers
  and distinguish actual presented blank windows from early readback. Windows
  frames 41/118, original Linux 45 and managed Linux 44/124 remain in evidence.
- **Platform contract:** separate Linux and Windows live-Lab observer requirements
  explicitly. Preserve the successful 108 actual Linux checks and the failed
  Windows-only wrapper as distinct results.
- **Windows memory:** sample the actual engine process or verified process tree.
  The current console-wrapper working set does not measure engine RSS.
- **Physical breadth:** add controlled fixed-wing, crosswind and actual
  damaged-aircraft landing witnesses, then retained severe-storm/endurance routes.
  Existing gallery captures and three short traversals do not substitute for them.
- **Owner assessment:** inspect ordinary controls, handling, camera, accessible
  Water configuration and practical GPU performance on the immutable package.
  No owner local machine was used or controlled in this mission.

Conserved gas/heat coupling, wakes, autonomous navigation and broader aircraft AI
remain deferred. They are not prerequisites for evaluating the recovered
reusable system. Preserve the current package during assessment and produce a
new source-bound evaluator for any later application corrections.

