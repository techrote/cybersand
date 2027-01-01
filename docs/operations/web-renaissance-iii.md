---
title: Web Renaissance III engineering journal
status: Current
document-kind: guide
scope: Draft Web recovery, source ledger, qualification and handoff
canonical-for: [web-renaissance-iii]
last-reviewed: 2027-01-01
related-documents: [web-threading.md, ../reference/status-and-roadmap.md]
---

# Web Renaissance III

Draft offline evaluation. See the latest entry for the tested source and gaps.

## Run locally

Choose the Threaded evaluator on a machine with cross-origin isolation
and SharedArrayBuffer. Compatibility uses a single cellular worker. Extract
the ZIP and run **Open CyberSand.cmd** on Windows. Keep the server open.
See the [owner guide](../../tools/web/OWNER-TESTING.txt) for browser selection
and backup instructions. For unpacked static files use the source command
`python tools/serve_web.py --directory PATH --open`. Both previews are local.
The standalone page needs HTTP. Opening index.html from disk will fail.

| Goal | Working path | Boundary |
|---|---|---|
| Play | Choose Cableworks, Open map, P, Play view. Aim above, hold Space, A/D and X/Z. Use Pad for touch controls. | Real rope, actor and body state. Touch evidence uses browser emulation. |
| Equipment | Choose Deckwalker, Industry or Pressure. Comma changes gear, M uses it. In Pressure stay clear of pad 3, press 1, W and backtick. | Obstructions can refuse launch. No experimental NPC or equipment branches. |
| Collapse | Matterworks, P, Click blasts on the tall foundry flue | A hopper blast can release grains alone. A severed flue releases a body. |
| Create | New Workbench, paint, undo, step or P. Use Layers for STRATA. | 512–2048 per side in multiples of 64, at most 2097152 cells. Selected maps only. |
| Lighting | Edit fixtures in the shared Workbench | Up to 24 fixture previews. Vulkan relief and occlusion are unavailable. |
| Display | Balanced by default, Fast for simpler shading | ANGLE and Reference can stall a desktop driver. Software GL is slow. |
| Storage | Save start and Load start for local layouts, Download start for backup | One mounted writer per origin. A transient tab must download first. Starts omit evolved state. |
| Resume | Persistent areas, save and download a checkpoint | Wait for confirmation. Eviction protection is separate. Firefox Threaded admits one VM per origin. |

The build uses [the pinned toolchain](../../third_party/web-toolchain.lock.json)
and [the dedicated workflow](../../.github/workflows/web-renaissance-iii.yml).
The workflow records a clean checkout, separate native and Web godot-cpp
builds, the editor adapter, side module, application manifest, static files,
evaluator receipt and browser checks. Use `python tools/package_web.py
--directory PATH --output NEW.zip --check-reproducible`, then
`python tools/package_web.py --verify NEW.zip`. Reproduction refers to
packaging identical sealed inputs. No independent compiler or PCK
byte-reproduction claim.

## 2027-01-01 03:57 UTC · recovery ledger

Remote main and worktree base e05f658fb41845a35e2cb6573b4443c8fce071ca,
tree 9700aaaff28392bf44b5031cb93fb924e1e23179. Branch
`renaissance/web-reconciliation-20270101` at C:\cs-web3 preserves the original
dirty checkout. Merge base with [#1044](https://github.com/techrote/cybersand/pull/1044)
6d6859f319895a873bb15a1c39587063a15a6527, left/right count 1067/117.
Both #1023 c2eca5ef0889b9ed1eb1d9f0bd1f1d01a919f1f9 and #1028
3b861e5e2b026e837c31ea12bd912fb32f67d632 are ancestors of 3b099d1ac97eb5c7b7ba5634f4cc15be34005ca6.

| Classification | Reconciliation from [#997 R06](https://github.com/techrote/cybersand/issues/997) and source |
|---|---|
| Admitted | #1012 via 0a172ca675c7b7ece438703c8ff7f10b568d8d6d. Keep today's read_path in setup, generated maps, material baselines and STRATA. Keep desktop starts, WaveFlow, mechanisms and reaction kernels. |
| Unique donor | Loader, browser transport and storage, callback owner turns, private preparation, generator budgeting, first-draw guards, STRATA opacity and Firefox unresolved-symbol batching. |
| Superseded | Web Demo entry, 198 slots, old generator. Use feature_launcher, generation_places.cpp, 329 slots through ID 328, ID16 plus finish8 baselines and RGBA8 Play publications. The 132–197 specimen is a subset. |
| Incompatible | A desktop pacing thread join cannot be required of a synchronous owner. Transfer only between completed callbacks, keep roster and generation guards, block ordinary turns during leases and resume refusals without spawning a thread. Exclude desktop processes, browser seven-area expedition, old workflows, binaries and hosting. |
| Missing | Large scenes, contention, file round trips and gameplay need fresh evidence. No #1098 or unadmitted NPC or equipment imports. |

The [donor decision](https://github.com/techrote/cybersand/blob/3b099d1ac97eb5c7b7ba5634f4cc15be34005ca6/docs/operations/web-cumulative-qualification-004.md)
records [31/44](https://github.com/techrote/cybersand/actions/runs/49709803360)
at eb532dfc745b8227b4e01b889d4d316147f81e50. The [later result](https://github.com/techrote/cybersand/pull/1044#issuecomment-7773953147)
is **34/44** at the PR head. [Run 49803012125](https://github.com/techrote/cybersand/actions/runs/49803012125)
failed seven jobs. Firefox 11/11 and 9/11, Chromium 9/11 and 5/11
(Compatibility then Threaded). Keep failures for captures, second launcher,
catalogue, shell and STRATA. Four paired reports were separate.
Cached scissor plus flush or first-draw deferral failed contention. Stock command
queries are a control and do not guarantee GPU completion.

## 04:00–04:16 UTC · first integration

Uncommitted e05f658 plus Web changes. Ubuntu 24.04 WSL, pinned Godot
4.7 stable 5b4e0cb0f, SCons 4.10.1, Emscripten 4.0.20, godot-cpp 101ae380,
LFS Rapier2D 0.35.2. Restored with tools/web/prepare_toolchain.py. Built both
profiles with tools/build_web.py --compile-only then --export-only, 1200 s
compiler and 240 s import/export limits. Added CollisionShape2D and JSON
bindings. Local WASM SHA-256 values follow.

- Compatibility 52df5be4f58df2fbdd83aa80c5546e166128fdc54ebcc9832af4af913a564ef8
- Threaded 4cdae95e8712a43492142cde062d9565f3b8ef80abbbbfbc3cbe88af58b5eca1

Linux headless test_web_synchronous_owner.gd passed 67 checks with the retained
editor library. Windows 4.7 headless on DLL 4986bf6b passed 90 catalogue and
11 pilot pad checks. MSVC 19.38 /O2 native/tests/test_presentation_material_domain.cpp
passed 131894 checks. Desktop OpenGL and ANGLE fixture preview passed 11 each.
Browser storage probes passed 15 each with synthetic mount receipts. 15 Python
staging, loader, shell and toolchain tests passed.

Initial application inventories 4fd385608a7febe825a70f8dd2679ed385c4d171d0eb8bb84e7bc7f732b774a6
and 4f911b9831d0495571018120121aaf34e315f15d13a2bb65e781834b9ef29636
reached the launcher and Rapier probe on Windows Playwright 1.56.1 Chromium
Compatibility and Firefox Threaded. Both stalled entering Workbench for minutes
and were terminated. Chromium Threaded with desktop ANGLE failed the 60 s wait
and 95 s watchdog. The GPU process was CPU-bound.

Balanced uses the shared shader sampling, LUTs, water coverage, actor overlay,
state tints and camera. It simplifies procedural finishes and omits ambient
particles. The two expensive comparison paths stay selectable.
Chromium Compatibility application inventory
12ee36a8e3fbb316f97c9ed34cc540bf12a7f63a807625fd8ac1cb98943bb2be,
1366×768, ANGLE D3D11 TITAN RTX with instrumented GL calls. Launcher 19.09 s,
editor capture 42.41 s. P reached ticks 140 and 232. WASM capacity rose from
173670400 to 300154880 bytes. Program queries took up to 3147 ms,
scissor up to 28 ms and one blit 442 ms. Concurrent activity and changed
inputs prevent an isolated speed claim. Threaded inventory
d640e8caf58754c24d53537e41ca8a7b65af4a46ef312412bc0419c6c6764d43
moved the Cableworks pilot x149.69 to 180.82 with D at ticks 171–266.
Missing machine artwork caused a decompression warning. Add the raw .art file
and repeat. Next verify file transactions, drawing, mechanics and contention.

## 04:16–04:28 UTC · draft and production provenance

[Draft #1099](https://github.com/techrote/cybersand/pull/1099) opened from
05b12eeb393994506e8a9821fd382484d3837aff. Clean WSL builds using
`python tools/build_web.py --profile compat` and `--profile threaded` with
separate godot-cpp trees and the retained Linux import library. The hashes
below identify the application manifest and Web side module respectively.

| Profile | Application | Native |
|---|---|---|
| Compatibility | ad1c4676bfbffa3c5f60456c5096e45edd69f393a7607663919b577c615f1aed | e56ec83527967079f214acdaf1ba57f7d8e5a8d674b4f87761cca47fcb6b5f96 |
| Threaded | eeee12766d103b474577d1d0403f41e197911597fd1865fe5cd89b39734b0223 | 9f00bda0a83f6cd71d89bfcd94023af14c5b6954e225fd7ff189d09cc231289c |

Windows 1280×800, headless Playwright 1.56.1. Chromium 141.0.7390.37
D3D11 and Firefox 142.0.1 Compatibility passed tools/web/test_play_files.mjs
16/16 each in 33.334 and 103.382 s. Real paint revision 2→199, save,
reload, reopen, truncated refusal and independent import. Identical 714 B
SHA-256 3a7db28e7a3fddfa69fa79923e055fd69ce3b308d1555d3543fc70a0cc9a7116.
Chromium Compatibility passed test_play_persistence.mjs 25/25 in 86.836 s
after correcting observation readiness and the expected adjacent Godot warning.
Three areas, second-tab exclusion, close and retry, exact restore, bad checksum
refusal and independent bookmark. Revision 4, game tick 27, 19605276-byte
CYSPBACK f8e8ee346e937176ffcd5f83a7edec5e9ddc850fd7fe716435af06c2a9224776.
Firefox missed its 60 s seed wait under overlapping tests. No Firefox pass
for this transaction. Headless test_web_authored_workbench.gd 27/27.

Balanced pre-commit STRATA controls on the preceding two inventories,
tools/web/test_play_strata.mjs at 1366×768. Chromium Compatibility 25.195 s,
Firefox Threaded 66.534 s. Rear stroke changed 2016 cells and 1105 pixels.
Independent adjacent planes, Undo, Redo and reopen passed. Three redundant
uploads totaling 1572864 bytes avoided per opening. Identical 1982 B backup
7cab19cf465225725960a185545a42f13f07fc52cd379b155cade01becc5498e.

The [installed evaluator](https://github.com/techrote/cybersand/actions/runs/53087378308)
and repository provenance failed on the changed native header.
[World Art](https://github.com/techrote/cybersand/actions/runs/53087378309)
rejected transitive browser preloads in a desktop-only stage.
65dc139d3e07c9b58fab05cd35d2797a23c98e0e restored both native files.
Read RGBA8 as twice as many RG8 elements. A family 81–197 must
appear in R. Aliases may retain extra shader code. Never use this
conservative mask as an inventory. Repository check and 69 Windows STRATA
checks passed. Windows one-worker native probe repeated FreeMass and
WaveFlow for 16 ticks, IDs 255 and 256, Sentry 327→328 and isolated 327,
two Brine cells, 18360 WaveFlow units. Final physical hashes a73dbda27b52370c
and ce1defb14753b818.

c92c7a67cf59fbc7471b3ae53ef0385035d1a5d1 loads Web shader adapters only on
demand. Standalone art staging passed 19 unit tests, graphical case skipped.
Added two in-flight WebGL fences with nonblocking rAF polling, fallback
and a stock query control. Compare actual contention next.
The retired checker replay at 727b91073cfdc074a06b78659f8732188d9d0885
passed 18 records and 28 hashes against 05ea45fda7bdd7b0150eb86c4922c202e89e08f4.

## 04:29 UTC · real physical controls on 05b12

Windows Chromium TITAN RTX D3D11 Threaded with Auto (six), 1280×800, P,
keyboard, pointer and on-screen pad. Development copy of play_workbench.mjs.
The first D assertion occurred while airborne after reeling. Wait for landing
before testing grounded motion. Each passing case paused and rechecked the
unchanged tick. No console or page errors. FPS column is one movement sample.

| Start | Interaction | Ready s | FPS | Paused tick | Max observed WASM capacity, bytes |
|---|---|---:|---:|---:|---:|
| Cableworks | Span 48.45, tension 160.15, release, x149.56→157.36, pad left without painting | 29.5 | 57 | 390 | 723386368 |
| Deckwalker | Borer to Water Lance, six accepted uses, jump/right | 36.9 | 48 | 147 | 1551040512 |
| Industry | Borer to Cement, jump/right | 41.0 | 24 | 66 | 1447755776 |
| Pressure | Pod to sling, pilot Midge 3 y548.50→523.27 and return | 35.0 | 23 | 219 | 1476067328 |

Compatibility Stockworks 1536×896 ran ticks 0→35. Firefox Threaded,
masked D3D11 device, Cableworks 77.3 s including launcher, span 58.9,
tension 237.2, pad movement and frozen tick 243. Samples 11–25 FPS.
Two 05b12 rollback archives in C:\web3-results\previous were each sealed
twice with identical bytes and served by PowerShell 5.1 from spaced paths.
Compatibility 73895b36270401313bd879ffb03e5e9382343fb1272934835635ff46b0f58245,
Threaded 25f2d56d95c10e15d0dfeb84708e405c573a4d171147bafeb757b463ff391958.

## 04:30–04:35 UTC · contention, cold GL and the current material registry

Windows Playwright 1.56.1 on clean c92c7a67cf59fbc7471b3ae53ef0385035d1a5d1.
Application manifests 45bc54772514dcd057b73baa740ba06be7675efec58dfe6fc3146e4da6a1f1c5
and 59b7b4e112b0ad63106d5074ea38179cb330a0f2065586752c2ac913ad3e26f8,
Compatibility then Threaded. WASM side modules respectively
e89f828c11cec45043de4efa81db86175c05262ae621ecd0b83af1881e5a2aa5
and 943f7b1eb102ea63c7da4da8fc6b430c36a2a0e8e81f60de9453ce09242f164b.

`node tools/web/test_play_native.mjs BROWSER URL DESKTOP.json OUT` compared
the exact one-worker private probe d27e72e1f8b39df7343719471ff3c4827cc2faf284841d95f7a11bbad89e119d
with the twice repeated Windows baseline from test_web_native_probe.gd.
Chromium Compatibility 5.961 s and Firefox Threaded 22.946 s, 120 s watchdog.
Ticks 0, 8, 16 matched, including RGBA8 and physical hashes. Sorted compact
sample JSON SHA-256 96143936ea6cf21d5ec063ac2e57ef25af702bf8f19c893d80d2f9d80f445d40.
Chromium Threaded Balanced STRATA passed in 28.140 s with the earlier
stroke, pixels, upload savings and identical reopened backup.

`node tools/web/test_frame_contention.mjs chromium URL OUT MODE DRIVER Stockworks WIDTH`
with stock and bounded, d3d11 1366×768 Threaded Auto or swiftshader
1280×720 Compatibility one worker. Balanced, 240 s watchdog, 15 s captures.
Same-context second launcher while the first was advancing. Verify a transient
mount, nonuniform pixels, positive concurrent frame and tick deltas, then
close first and reload second into exclusive ownership. All four passed.

| GPU · mode | Solo submissions/s | Native ticks/s | Second launcher ms | Shared capture ms | Shared submissions/s |
|---|---:|---:|---:|---:|---:|
| TITAN RTX · stock | 52.05 | 58.50 | 5880 | 186 | 4.48 |
| TITAN RTX · bounded | 60.04 | 55.71 | 5599 | 923 | 5.37 |
| SwiftShader · stock | 2.54 | 5.09 | 7764 | 1583 | 1.33 |
| SwiftShader · bounded | 2.61 | 5.22 | 5662 | 1670 | 1.31 |

Single samples, six-second solo window, 500 ms native observer and other
activity on this host. Capture regressed on the bounded hardware sample.
Submissions count offscreen blits, not displayed frames. Retain `?gpu=stock`
for comparison. Two in-flight frames and zero-timeout fence polls allow the
event loop to schedule other contexts. A lost fence, context change or
non-rAF scheduler reverts to command queries. No readiness waiver or timeout
extension. Software rendering remains slow on this scene.

## 04:35–04:40 UTC · lifetime, storage and a mechanical failure

Clean 1efce195a4a562b220c801da0f1d12524a097111 exported with the preceding
source-verified side modules. Application inputs
2295b596baa8f3882ed19421573903b0ca8790e615d413dade13046e0905e013 (Compatibility)
and 8cffb12f63dd583bb86606634b18185a14dd8eb091f9b801084c68ecc3d1f3be
(Threaded). Added commit-only browser storage. Before this change Firefox
spent 32.31 s in two first host frame gaps, then completed five transactions
covering 88217572 bytes before its seed timeout. A staged first manifest
could have stranded a partial profile. Keep prepare operations private and
only publish after the existing owner fence and manifest CAS. Reject a dirty
flush containing temporary files or lacking current.cypm. Windows controller
test went from six failures to 71 checks passing, storage primitive 93 passed.

`node tools/web/test_runtime_lifetime.mjs chromium URL OUT TASK` on Windows,
1280×800, 210 s watchdog. Threaded memory passed three ticks each for
FreeMass and WaveFlow on 512², 1024² and 2048×1024, six workers. Full wide
packet sizes 1048576, 4194304, 8388608. Linear capacity reached 360185856 B.
Threaded play opened Cableworks three times, ran to ticks 28/30/30, paused,
F2 and confirmed return. Every cycle retired 11 active pthreads to 4,
capacity plateaued at 723386368 and reloading reset to 173670400 bytes.
No claim about RSS. Without isolation Threaded refused before invoking
the engine. Compatibility shell with no test flag passed browser fullscreen
entry/exit, 1024×640 resize, panel bounds, Escape and canvas focus.

Staged Linux editor cases caught a missing --workbench argument and a test
recipe path outside the export. Updated runner and independent command
reconstruction together. A further nine failures were caused by a suspended
fixture assuming immediate admission. Drive the real admission callback.
Windows inline generation now passes 193 assertions, ordinary desktop 166.
Python staging, loader and packaging 19 passed, Linux shard verifier tests
18 passed, browser shell six passed. Docs, repository, provider and scheduling
passed. Retrieval 31/33 top-k, 20 first.

Threaded Matterworks intact tick 18, hopper 272 cells, flue 250 cells,
one loose body at 75, five broken at 136 and paused 155. Compatibility
Matterworks and Cableworks instead held at tick 3 with material_interval_readback.
A diagnostic build exposed thread construction failure on tick 4 in
ObjectShard's Beside executor. 931f9e44dd656d05165b17c22490fcd0fed9785e
selects an inline implementation only in the non-pthread compiler include path.
It runs the same strain job. Existing publish order remains owner-controlled.
The header is bound to the Web compiler receipt. Desktop and Threaded retain
the admitted executor. Next repeat real releases, including Compatibility.

## 04:42–04:49 UTC · published integrated candidate and handoff race

Integrated draft 7bb70119e98ca9782dc18dfc4e0ac8a6b325984d,
tree 32a1fde56e7206c1e4e25cec1d74cd0f15fd0112. [Hosted build](https://github.com/techrote/cybersand/actions/runs/53089991067)
started. Local pinned WSL exports verify the 931f9e44 side-module inputs with
--export-only. Retained Linux editor 132a5d154c. No public hosting.

| Receipt | Compatibility | Threaded |
|---|---|---|
| Application | b0908571a1b93e852a52994b3d06847b7361d8f392f944dad8fc4fd2a441685e | 316bcffa373073d67cfdfed9b0b2d31cf8c375d94af4be7e9f3bcf48355d258f |
| Native | 7dde277a607378b86497022aa6854b592c2a16405257abd57266a90f7e6cc979 | 1b3712a3ea56cd05667f2b73db5765be97f61837ad0a91ea10c58b11c3d1217a |
| Windows ZIP | a7ab6ac11b437998a35b4ac6f73b9f5af54d8411112e6b77f3aa464135450c97 | a402345f495c32892016d8c5b8ddc8cb16bfb4fac1c0897e46fbeadf125205f5 |
| Static ZIP | b0428348b3dc4f4de2cd242e16d23f54160a6449527ab12db6de5d9f5a9b64ac | cf3b38696005a705e227d0d90095ef5af92e7144721d62717f99f9acafae16a0 |

Both evaluators packaged twice and verified with tools/package_web.py.
Windows extracted Open CyberSand.cmd -NoOpen -Port 8761 and 8762 launched
verified localhost previews. Keep these builds for rollback. Later results
continue in [the draft journal](https://github.com/techrote/cybersand/pull/1099).

- Chromium Compatibility passed Cableworks, tension 164.7 and frozen tick 416.
  Matterworks passed tick 4, released one body and broke five pieces, frozen
  tick 146. Desktop with --map=matterworks --desk passed 15 checks including
  body y25→52.03. Flue blast removed 248 desktop cells, 250 at browser
  1280×800. Chromium touch emulation on Threaded passed 18 checks, x149.66
  to 153.73, drag out, release, keyboard reversal, DOM focus and zero paint.
  No physical touchscreen test.
- Chromium Compatibility and Firefox Threaded repeated the exact native digest.
  Fast STRATA on Chromium Threaded passed 2016 cells, 1105 pixels and identical
  1982 B backup in 30.091 s. Fast uses fixed Water coverage, simpler burning
  and omits neighbour relief, piece shadows, ambient particles and vapour.
  Balanced remains default.
- Three-area publication on 1efce195 passed 26/26 in both browsers.
  49010052 bytes in three seed transactions versus 102922218 in six.
  Firefox 54.911 s seed, 315.973 s full case, Chromium 11.992 and 77.026 s.
  On 7bb70119 Compatibility Chromium repeated 26/26 with exact restore at
  tick 32. Backup SHA-256 bb71ee4864f57eccb9707b2822f74ef4f40d30580fcc3402112035c2b59c958f.
  Firefox passed 16 authored checks in 116.409 s. The 714 B layout matched
  05b12. Chromium context loss, explicit reload and mount recovery passed.
- Threaded Stockworks Fast TITAN RTX 1920×1080 measured 59.86 submissions/s
  and 55.87 native ticks/s. SwiftShader Compatibility 1280×720 Fast measured
  3.48 and 6.63. Firefox Threaded 1280×720 Fast measured 6.15 and 11.63
  under overlapping load, refused the second VM and transferred ownership
  on reload. Same six-second sampling method.
- 1920×1080 Chromium Balanced reached a second launcher in 7615 ms but
  reloaded into a transient mount immediately after closing the first tab.
  Reload needs to queue behind a departing document. Also 22/23 staged
  headless tests passed. test_web_start_menu still expected three choices.
  Verify four labels and ordering. Test handoff with a real lock held
  across reload and a delayed release. Preserve immediate cold refusal.

## 04:50–04:54 UTC · reload admission and the evaluator

The previous Windows Threaded launcher served the real Deckwalker starts on
localhost:8762, Chromium 141 D3D11, Balanced, six workers. Deckwalker accepted
eight Water Lance uses, paused tick 180. Industry changed to Cement and paused
at 61. Pressure correctly refused launch twice while the pilot obstructed
the Midge, and contact in a third run prevented the expected climb. Jumping
left kept the pad clear. The Midge rose y548.50→541.84, control returned to
the runner and both ticks stopped at 236.

8e7c8dbb6f9cc38f2d02807283e1f750d7898500 queues a cancellable Web Lock
for up to a second on explicit reload only. Normal contenders still take
the immediate nonblocking path. The first handover harness incorrectly used
a single-page context. With the multi-page fixture, Chromium Compatibility
and Threaded denied a live competing writer at 1009 and 1016 ms and admitted
the next mount on actual release at 121 and 65 ms. No late grant after
cancellation. The original 1920×1080 Balanced case passed including exclusive
transfer, 6146 ms second launcher. The startup watchdog remains 180 s.
The corrected start menu passed 28 checks. The [draft record](https://github.com/techrote/cybersand/pull/1099)
will retain the final full-source build and artifact links without
changing the application commit after qualification.

## 04:54–05:05 UTC · independent operation of the packaged game

f705af85f84d374a19a942d264e761af4de93881, tree
5d870fd1b5d0811163a7f0e2ca19d57227342cfb. Clean WSL exports validated the
unchanged 931f9e44 native input inventory. Local import used the retained
Linux editor adapter. [Source rebuild](https://github.com/techrote/cybersand/actions/runs/53091113701)
recompiles the editor adapter too. Application inventory SHA-256 follows.

- Compatibility dcd601ee0dacc22b2a53f4e224b0cdccb3b4b4acc3a4203ab5da46528ffa6cbb
- Threaded ce10b8c5461033c61fe12b2bd825a8d87594c4b77ed58f8b14e2384c7732f40d

Godot Linux staged tests 23/23. Windows Playwright 1.56.1 Chromium
141.0.7390.37 TITAN RTX D3D11 at 1280×800 Balanced via play_workbench.mjs.
Timings include starting the browser and choosing the map, with overlapping
workloads. FPS is a sample during action. Pause held in every case.

| Start | Workers | Ready s | FPS | Observed |
|---|---:|---:|---:|---|
| Cableworks | 1 | 27.59 | 59 | Rope tension 161.63, keyboard x146→154, pad x159→155 |
| Matterworks | 1 | 30.15 | 43 | 272 plate and 250 flue cells, one loose body, five broken supports |
| Deckwalker | 6 | 36.63 | 41 | Six Water Lance uses and jump |
| Industry | 6 | 34.38 | 27 | Cement selected and jump |
| Pressure | 6 | 39.37 | 16 | Midge 3 launched, climbed y548.50→545.87, runner resumed |

The first Matterworks test waited for incorrectly encoded punctuation in two
blast readbacks. Correcting the assertions passed on the unchanged export.
Chromium Compatibility and Firefox 142.0.1 Threaded matched all six desktop
native samples in 8.142 and 30.213 s. Chromium Threaded Fast and Firefox
Compatibility Balanced STRATA passed in 30.219 and 79.792 s respectively.
2016 changed rear cells, 1105 sampled pixels, no other layer changed,
1572864 upload bytes avoided, undo, redo, export and confirmed import.
1982 B SHA-256 7cab19cf465225725960a185545a42f13f07fc52cd379b155cade01becc5498e.

Chromium Compatibility persistent profiles 26/26 in 84.735 s, seed 16.189 s,
three transactions, 49010052 bytes. Transfer recovered tick 33. Corruption
refused, import and bookmark passed. 19605276 B checkpoint SHA-256
4f058510efdee01ccce0dc5bf94ba4e08fd9708b147d33b4dd55123ac3630776.
Firefox authored files 16/16 in 119.443 s, revision 2→199, save and reopen,
corrupt rejection and confirmed import, three identical 714 B downloads
3a7db28e7a3fddfa69fa79923e055fd69ce3b308d1555d3543fc70a0cc9a7116.

Both Windows launch choices served the extracted distribution. Three Threaded
Cableworks starts retired 11 active pthreads to four each time. Linear capacity
plateaued at 723386368 B, reload 173670400 B. Compatibility memory probe six
cases through 2048×1024 peaked at 300154880 B. Verified real lock handover,
WebGL context loss and reload, ordinary fullscreen, Escape and focus at
1024×640. Local paired ZIP 65139302 B SHA-256
ff9e65f17aa87248d0ee0cfed8e432cc77ef0fec8230eb76ff90c410f4f392bd.
Keep this rollback build. Earlier [7bb70119](https://github.com/techrote/cybersand/actions/runs/53089991067)
also passed both hosted jobs.

Additional private habitat qualification failed at 512² after 10.458 s.
Neither the donor nor main implements diagnostic_botanical_census. The
demo inspector also assumes a fixed 1024 boundary. Use the current native
ledger, stored state readback and Water quantity in this private test.
Check raw finite nutrient potential against the original limit and full
RGBA publication. The corrected Linux desktop trial on f705af85 plus
probe da951a19173b4a0d0a5f9023ad26af618946229e52f84ccf0f127fed69c03966
passed 576/320/320/320 ticks, eight oak cells removed per damage operation.
Require the same 28 completed native checkpoints in both browser profiles.

## 05:06–05:17 UTC · completed habitats and independent profile locks

c9672a13acd14f30b7282d1eea7c874755e3daa5 tree
b6ec1548b69eed673d8b7890d00d339f1204ef3b. Staged changes since f705af85
limited to runtime provenance, web_material_corpus.gd and its new test.
Both hosted f705af85 jobs passed. Downloaded and verified
[Compatibility](https://github.com/techrote/cybersand/actions/runs/53091113701/artifacts/18383310253)
and [Threaded](https://github.com/techrote/cybersand/actions/runs/53091113701/artifacts/18383345027).
Keep [c9672a13](https://github.com/techrote/cybersand/actions/runs/53092303932)
and its local 65152709 B paired rollback ZIP SHA-256
f4ab6d4f467cb53eebcc47494d2778a8ef82b8eaddb93f1bda7e1483f807559a.
Windows localhost:8781 Threaded and :8782 Compatibility application inputs

- Threaded aa90af444d55b37977572f5078b7e6e39dc1b739ff7bbcd19c671c53a360c776
- Compatibility ffd268f2445b79f8d580bdbdabea57ecbf2b99afca337b7e3587d6a09f067df1

24 Linux headless Web scripts passed within 120 s each. Authored test first
rejected a JSON path then passed 27 checks with its required --workbench.
Windows Chromium 141 compared Linux desktop histories with
`test_play_native.mjs chromium URL habitats.json OUT growth` (440 s watchdog).
Threaded 29.821 s, Compatibility 23.758 s. Identical 66 paint IDs, 32 ticks,
wide probes, Water, growth and damage. 28 checkpoints for all 31 populations,
physical hashes, material copies and closed Water. Largest extent at tick 256
held 15525 oak, 26293 grass, 6513 Myco Network and 1561 lily cells.
Eight oak cells removed, then 64 further ticks. Firefox Threaded and Chromium
Compatibility matched all desktop spot samples in 39.146 and 9.406 s.

Chromium Balanced 1280×800 under load passed all five gameplay cases.
Threaded Deckwalker, Industry and Pressure 24/24/14 sampled FPS, five Water
Lance uses, Cement and Midge y548.5→541.84. Compatibility Matterworks 35
and Cableworks 58–60. 18 touch emulation checks passed. Three launches
retired 11 active pthreads to four, 723320832 B steady, reload 173670400 B.
Both browsers refused Threaded without isolation headers before invoking
the engine. Loss, reload, fullscreen, focus and exclusive handoff passed.
One Firefox Compatibility run reported no WebGL2. Fresh unchanged run passed
Cableworks in 67.965 s at 23–24 sampled FPS. Pause held at tick 242.

Chromium Threaded Fast and Firefox Compatibility Balanced STRATA passed in
34.4 and 98.6 s. Same pixels and bytes as f705af85. Chromium Compatibility
added a Spot at (232,139), strength 2.9 with breakable mount. Deleting,
disabling or globally hiding changed 3315/3315 sampled pixels. Reopening
and restoring returned exact RGB values. Three identical 2426 B CYSSTRAT
downloads e3427c379752bef24666ae30bc11889bdd398cc52156db93e2a6a7eadcfeedff.
Mount damage and Vulkan shadow rendering are outside this result.

Stockworks, bounded queue peak two, six-second samples under load, two-tab
startup and verified transfer. Same 240 s limit.

| Renderer | Dimensions | Submissions/s | Native ticks/s | Second launcher ms | Shared capture ms |
|---|---|---:|---:|---:|---:|
| TITAN RTX Threaded Balanced | 1920×1080 | 49.95 | 54.10 | 7087 | 465 |
| TITAN RTX Threaded Fast | 1920×1080 | 48.27 | 54.09 | 6551 | 509 |
| SwiftShader Compatibility Fast | 1280×720 | 3.16 | 5.99 | 6611 | 2305 |

Firefox Compatibility 16/16 authored in 116.417 s. First Chromium profile
Retry 42 ms after close received another busy refusal and timed out at 60 s.
No conflicting write or new World. Fresh unchanged run passed 26/26 in
88.572 s, exact tick 33. Revision 4 SHA-256
aaf1bc5fbf9bdea0628dcb5eea44acfcd7c5cb2e1c22daa4185df9dc27920f30.
Give retiring owners a cancellable one-second Web Lock queue on explicit
Retry only. Chromium and Firefox storage_probe.mjs with this change passed
18/18 each, including cancellation and handoff. Live-owner refusal at
1027 and 1011 ms. Verify real overlap with CYBERSAND_WEB_OVERLAP_RETRY=1.
New tools/web/pair_windows.py reproduced the same 62 profile files and
launcher from the verified packages, adding receipts. Six tests passed.

## 05:17–05:28 UTC · Windows pair and deterministic lock overlap

5a99760caef19af8977d99f91b429f9a98f67f92 tree
746b696bc5edd1dd0ddf2a9daad9c7dd2af1feff. [Paired build](https://github.com/techrote/cybersand/actions/runs/53093444460).
Both preceding c9672a13 hosted jobs passed. Clean Linux exports at 5a99760c
changed three profile scripts plus provenance. The WSL and hosted build
distinction in the f705af85 entry still applies.

| Local artifact | SHA-256 |
|---|---|
| Compatibility inputs | 26e0d84c9d23f5fedf405934730bd510369884988dfbfcc8ee5cdf7a18e8368f |
| Threaded inputs | 1e26a72dc0601ef7649067a287558fdd8cabe48a447418bbbfcc03c9ced82abd |
| Windows pair, 65153524 B | e7be1c35ca4f05f2d043359b1437e1905abd38dba21b83caec9073458f05687b |
| Static Compatibility | d1036aa14735711972b1c256de3a27fcee658d07dfe9456159fe8d9acc08e536 |
| Static Threaded | 4acbbb83b162164a8f7e65faf5860536e421869fad1ac3b7a7f77d0a5ff2743f |

From two sealed individual archives, run
`python tools/web/pair_windows.py --directory INPUT --output OUTPUT.zip --source-commit FULL_SHA`.
All five ZIPs reproduced. Corrected a literal backslash-n in the external
static inventory JSON and checked every member again. No change to ZIP bytes.
The paired Windows console launched both profiles from a spaced path.
24/24 staged Linux tests, 25 Python and six browser shell unit tests passed.
Repository, docs and both CI policies passed. Retrieval 21/33 rank one,
31/33 top k. The M11 checker is retired. See the pinned replay above.

Windows on Ryzen 5 5600X, TITAN RTX, same Playwright versions. Compatibility
Chromium at localhost:8792 forced an actual queued retry behind a live owner,
then closed that owner. All 27 checks passed in 76.145 s. Exact saved tick 33,
all three hashes, corrupt refusal, independent import and bookmark.
Firefox reached 23/27 including overlap, exact tick 20, reload, refusal and
import before the full 360 s timeout at final bookmark activation. Retain
this failure. Repeat without parallel load at the same limit.

Chromium Threaded at localhost:8791 and Compatibility matched the full
desktop growth specimens in 20.582 and 24.792 s. Firefox Threaded and
Chromium Compatibility matched the native spot series in 35.265 and 10.419 s.
STRATA Chromium Fast 28.984 s and Firefox Balanced 63.659 s, and manual
light restoration passed. Handover, memory, loss, focus and three retirements
passed. Active pthread count 11→4, linear capacity 723320832 B, reload
173670400 B. These are capacities, not process memory measurements.

All five Chromium gameplay checks passed at 1280×800 Balanced, zero browser
errors. Whole-host CPU includes concurrent work. Ready times include browser
launch, selection and captures. FPS samples are instantaneous.

| Start | Profile | Ready s | Host CPU | FPS | Witness |
|---|---|---:|---:|---:|---|
| Cableworks | Threaded | 37.128 | 94.7% | 53 | Rope length 48.45, release and movement |
| Deckwalker | Threaded | 40.693 | 74.0% | 47 | Six Water Lance uses |
| Industry | Threaded | 41.383 | 73.8% | 37 | Cement extruder |
| Pressure | Threaded | 39.238 | 71.2% | 26 | Midge y548.50→544.37 and return |
| Matterworks | Compatibility | 26.316 | 55.7% | 42 | One loose, five broken at tick 152 |

18/18 Chromium emulated touch checks at 1366×768, x149.66→164.58 without
painting. Materials Lab completed a 120-tick lava–Water reaction, reference
comparison and reopen. Lava density changed from 2600 to 2666, then reverted.
Loading the downloaded profile kept 2600 active until Apply. The first two
automated reports failed on the 512-control observation cap and stale labels.
The visible last-location row also exposed a deleted MEMFS staging filename.
Suppress that desktop shortcut for Web downloads. Keep the validated file
envelope and show the actual suggested download name. Add a regression
covering the native reaction, replay, named settings and all four revisions.
