---
title: PixelFlyers post-976 independent visual and focus review
status: Current
document-kind: reference
scope: Actual Windows and managed Linux captures, native Lab focus, performance and measurement limitations
canonical-for: [pixelflyers-post976-visual-evidence]
last-reviewed: 2026-12-13
related-documents: [../../operations/pixelflyers-post976-atmospheric-recovery-001/README.md]
---

# PixelFlyers — independent Windows and managed Linux visual review

**Disposition: Experimental / Draft / HOLD.** Frozen application `ae8e0fe99842be0162051645bd6e3809d9cc5853`, tree `6043923cec7a0a11595ce01b38688612365bf2dd`. This review inspected hosted artifacts and encoded an existing Windows PNG timeline. No engine was launched, no CI run dispatched, and no application, fixture or qualification predicate was changed.

## Findings

Windows native Flight & Wind Lab passes **100 application checks and its formal observer** on ANGLE / Microsoft Basic Render Driver. Its continuous sequence passes **373 checks with 163 recorded frames**. The native Lab, force telemetry, actual force-history chart, aircraft, material delivery and ordinary Water controls are visibly present in authentic application screenshots.

Managed Linux under **Xvfb plus Openbox 3.6.1** passes **108 native Lab application checks**, with three actual child-window framebuffer images and five completed input/focus observations. Its formal outer runner still exits 1 because the frozen validator explicitly requires `context.display == "Windows"`. The receipt correctly reports `X11`. The exact exception is `ValueError: Live Flight Lab requires actual Windows display and pinned Godot 4.7`. This is a platform-contract rejection by the observer after successful native Lab execution. It is not a remaining native-focus failure. The aggregate hosted result remains failed; it was not rewritten.

The independent, read-only OS observer records **19 active Lab window observations** during that Linux live test, including the native title `CyberSand / PixelFlyers / Flight & Wind Lab`, Godot window class and PID 4453. The first active-Lab record is at 12:47:21.582120 UTC with window `0x40004b`; later Lab windows are also observed. Openbox readiness is corroborated by the root and owner `_NET_SUPPORTING_WM_CHECK` property and `_NET_WM_NAME = "Openbox"`. The engine's terminal JSON equals its saved receipt. All three image hashes match. The before/after execution maps are identical across **1,833 inputs**, and the full native manifest is unchanged across **230 native inputs and three builder inputs**.

Retain the earlier bare-Xvfb run's native-focus timeout at five checks, with no captured observations or images. The managed follow-up establishes successful real native focus without an external focus actuator or predicate override. It supports an environment-dependent focus explanation; it does not retrospectively prove every causal detail of the original timeout.

## Capture integrity and retained adverse results

The Windows evidence ZIP matches artifact 16675695239: **18,017,240 bytes**, SHA256 `dbb7a4ff5bf1cf69793d18a602f14d8efef850317403cb7bd2d8c1117eccf6ee`. The managed Linux evidence ZIP matches artifact 16675101570: **17,016,684 bytes**, SHA256 `524c199f528e9a337cae5e01d29ebdf3b50da9529c9b1dad46bdf550e3b91826`. Both ZIP CRC scans pass. Every original continuous PNG hash matches its receipt: **163 Windows and 196 managed Linux frames**. All **24 Windows gallery/live images** and three managed Linux native Lab images match their respective receipts.

The exact black captures remain in the original PNGs and corresponding produced encodings. The managed Linux population is identified here by its original PNG evidence:

| Population | Frame | Captured viewport | Phase | Timestamp in receipt | Hold until next recorded frame |
|---|---:|---|---|---:|---:|
| Windows | 41 | Native Flight Lab, 972 × 728 | Weather configuration | 16.874244 s | 0.168597 s |
| Windows | 118 | Native Flight Lab, 972 × 728 | Laboratory damage | 28.814518 s | 0.198746 s |
| Managed Linux | 44 | Native Flight Lab, 1040 × 760 | Weather configuration | 16.802321 s | 0.178626 s |
| Managed Linux | 124 | Native Flight Lab, 1040 × 760 | Laboratory damage | 28.638800 s | 0.250752 s |

These are all-black captures of the newly opened child viewport. Later recorded child or primary viewport images are readable. The evidence does not establish whether the blank image was user-visible window presentation or an early viewport-readback issue. Openbox did **not** eliminate this adverse result. A suitable continuation is a focused child-window presentation/readback readiness investigation; no current predicate should be weakened to make it disappear.

## What the continuous footage establishes

The compact NIMBUS sequence uses **explicit bounded hover assistance**, ordinary input events, calm conditions followed by gusts, ordinary payload release, and a player-accessible Lab structural cut. It is a continuous timestamped series of application framebuffer captures, with no synthetic aircraft images or assembled unrelated scenes.

Windows releases **120 Water cells**, reducing cargo from 256 to 136 and mass from 5.2480 to 4.2880. The Lab cut removes **36 structure cells**, reducing structure from 258 to 222 and mass to 3.8422; inertia changes from 525.2780 to 516.3899. Managed Linux releases **68 Water cells**, reducing cargo to 188 and mass to 4.7040; its same 36-cell cut reduces mass to 4.2582 and inertia from 537.6373 to 527.8028. The different cargo counts reflect the distinct observed execution populations and must not be merged into one claim.

Both sequences retain control and propulsion fractions of **1.0**. They therefore show actual geometry, mass and inertia changes followed by continued assisted flight, **not** demonstrated loss of control authority, collision-caused damage, or controlled powered emergency recovery. The separate native-wall structural apparatus has its own physical scope and does not gain a powered-recovery claim from its screenshots.

Manual video review sampled 0.00, 10.00, 15.12 and 25.04 seconds of the Windows encoding. At 15.12 seconds an actual blue material trail appears below the aircraft and the HUD reads cargo 136/256. By 25.04 seconds the smaller airframe and 222-cell structure reading are visible. Exhaustive PNG hashing and all-black pixel analysis complement this sparse visual inspection; this review does not claim to have manually watched every frame.

## Practical performance, with capture overhead separated

These are hosted **software-renderer** results for the same compact NIMBUS scene, not an estimate of owner GPU performance. Each uncaptured phase lasts approximately ten measured wall seconds; telemetry and memory observers remain active, but GPU readback and PNG encoding are disabled. Captured phases include those costs. Native elapsed work, observed native tickrate, mechanical processing, weather update and memory are separate quantities.

| Measurement | Windows uncaptured median / p95 | Windows captured median / p95 | Managed Linux uncaptured median / p95 | Managed Linux captured median / p95 |
|---|---:|---:|---:|---:|
| Reported render FPS | 10 / 11 | 6 / 10 | 19 / 20 | 13 / 14 |
| Mechanical step | 88 / 127 µs | 101 / 182 µs | 96 / 203 µs | 105 / 175 µs |
| Copied native step duration | 3,917.4 / 8,795.9 µs | 4,837.9 / 15,482.0 µs | 4,945.951 / 7,536.579 µs | 4,740.072 / 7,343.469 µs |
| Shared weather update | 6 / 8 µs | 2 / 8 µs | 4 / 6 µs | 4 / 6 µs |
| GPU readback plus PNG | Disabled | 105,038 / 110,091 µs | Disabled | 43,180 / 45,341 µs |

Windows has **67 uncaptured samples over 10.080039 s**. Counter deltas give **10.0198 rendered frames/s, 28.3729 native ticks/s and 28.0753 physical steps/s**. The captured statistics use 155 nonpaused samples. Managed Linux has **94 uncaptured samples over 10.061748 s**, giving **19.3803 rendered frames/s, 19.4797 native ticks/s and 19.3803 physical steps/s**; captured statistics use 188 samples. The managed Linux OS focus observer and Openbox are part of that workload. It remains a separate population from the original bare-Xvfb run.

Windows Godot tracked-static memory has uncaptured median **183,526,105 bytes**, p95 **185,232,821 bytes**, maximum **185,586,609 bytes**. During capture its median is **199,307,321 bytes**, p95 **199,933,791 bytes**, maximum **200,048,864 bytes**. Render-memory counters are separately retained in the JSON.

**Windows engine RSS is unqualified.** The raw runner's 4,939,776-byte peak measures only the launched console wrapper PID. The pinned Godot Windows console wrapper starts the GUI engine as a separate process using `CreateProcessW`; the frozen Python runner samples only `process.pid`. Specialist B independently checked that source and the packaged runner. The raw receipt is preserved, but its “engine process RSS” label cannot be accepted. Managed Linux launches the engine directly and its sampled process RSS peaks at **1,039,114,240 bytes**, including startup. Tracked-static and render-memory counters do not equal total process RSS.

The weather timing measures the shared weather update, not the full per-aircraft spatial-field query cost. Copied native timing can repeat between observations and is not substituted for measured tickrate.

## Recommended authentic media

The following paths are relative to the Windows artifact's `windows/` directory:

| Media | What is visibly supported |
|---|---|
| `rendered/flight-depot.png` | Clear Wisp, landing structures, Water reservoir and retained ordinary toolbar, including Water Lab and Boating. |
| `live-rendered/live-telemetry.png` | Real native Lab, force vectors, telemetry and experiment controls. |
| `live-rendered/live-history.png` | Actual retained force-history plot with readable controls; short sample history only. |
| `aerogenesis-gallery/water/nimbus-actual-water-delivery.png` | Close aircraft and released native Water. Separate apparatus, cargo 180/256. |
| `aerogenesis-gallery/destruction/coherent-engine-separation.png` | Aircraft and detached passive material fragment together; no powered-recovery inference. |
| `renaissance-gallery/canyon_descent-principal.png` | Terrain slope, platform structure, Kestrel and route minimap; paused bounded snapshot, not route completion. |

`renaissance-gallery/thermal_archipelago-principal.png` is weaker scene evidence: Pelican and the minimap are readable, but this camera view is dominated by sky and does not show the islands or Water. The scene collection should not be described as uniformly polished from these captures alone.

The managed Linux `live_input/live-telemetry.png` is a useful platform witness because it corroborates the actual OS focus and successful native Lab operation despite the formal Windows-only observer rejection.

## Authentic Windows MP4

`windows-continuous-gameplay.mp4` is **1,062,428 bytes**, SHA256 **`e0693fed1fe7dbb15e5ba791fef53c34231e8147d26a557368cda9aac2de17a2`**. The file has H.264 video at 1280 × 720, no audio, duration **25.44 s**, and 164 encoded frames from the 163 original PNGs plus the original timeline's terminal hold. The original source span is 25.336339 s. The final 0.08-second hold and muxer timebase quantization are recorded; nominal 25 Hz video timebase is not application render FPS.

Encoding used the existing exact-duration concat timeline, bounded decoder/filter/encoder threads to one, and applied only aspect-preserving size normalization/padding required for the different child/main viewport dimensions. There was no frame invention, interpolation, reordered footage, removed black frame or speedup. Original receipt, verified JSON, timeline and PNG hashes were unchanged. `windows-encoding.json`, `windows-ffprobe.json` and `windows-encode.log` preserve command, provenance and verification.

The accompanying `visual-review.json` records exact hashes, all image checks, before/after payload and structure values, focus observations, source custody and full measured summary fields. Specialist B's `windows-physical-qualification-review.json` separately owns physical qualification and the detailed Windows runtime/package custody audit.
