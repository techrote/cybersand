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
