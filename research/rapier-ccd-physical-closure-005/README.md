# CCD005 — experimental physical closure / Draft / HOLD

Frozen #933 source `20e3e73aa62dea1a72c2e8ddaaf8c772b09be93f`, tree `1d4bfcd6591cc3f4d2b58cf6c3f450fb2f9f3ec2`. Selected Rapier 0.35.1 / addon 0.35.2 and existing cooperative BVH join retained. No production binary, default, fixture, M5 registry or ownership changes.

## Independently recovered CCD004 evidence

Run [47475755270](https://github.com/techrote/cybersand/actions/runs/47475755270), exact head above. Downloaded both ZIPs, verified SHA-256 against artifact API, matched raw original/marked terminal JSON to campaign.json, and checked fresh/candidate library bytes. Both 38/50 fresh, 48/50 fixed-ball patch. All ten fixed-wall cases improve; no established regression or other-family projection change. Worst completed-segment circle penetration 1.78419494628906 -> 0.000030517578125 px; original allowed 0.25 px. The two remaining cases are mode 2, segment count 1, native workers 1 and 6. Diagnostic 28,120 events per platform, marker attribution complete. Trace diagnostic physical projection unchanged. Existing patch SHA-256 `46c8a6488dc340f6606f46c93aca707d79a684ba977aa8f4914f607696326a50`.

| Platform | Artifact | ZIP SHA-256 | Fixed candidate binary SHA-256 |
|---|---|---|---|
| Linux | 15913189767 | 174524646eea7eb5769239da7fbce2737328424b949d2180fd2367749e5d7fcd | d97e6912adc8682797009a28d1a0875ecbfb9dc4bbc99ce85fd09d3e39828dfd |
| Windows | 15913533919 | 8bbd0e68c42c6646b5df87cff00c4603ff9989357f8420fee20a28b85705523a | 02a803f3155c1097864433d81e632309c58f936d46d3a75cae5fcf2aeb1a26de |

## Dynamic hypothesis and candidate

Mode 2 segment 1 trace: both bodies move 500 px; mover travels horizontally from (-500,0) to (0,0); target travels vertically from (-250,-250) to (-250,250). Target's stored query bound [-253,-247] × [-331,-169] is disjoint from mover swept bound [-505,5] × [-5,5], despite actual relative contact at 0.0081 s. The selected solver uses target end pose even for dynamic targets; merely expanding query bounds does not fix the temporal mismatch. The first-step activation trace also reports moving_fast=false before post-solve sweeps.

The new isolated Rust variant considers **disjoint** translated single-ball bullet versus translated single-cuboid nonbullet pairs using per-step swept bounds and target-local relative displacement. It applies a common accepted TOI fraction to both bodies only when no earlier ordinary clamp supersedes it; velocities remain untouched for ordinary contact resolution. No global substep increase. Constant rotation is allowed, angular motion/torque, hooks, sensors, compounds, initial contact, competing pairs, earlier target clamps, bullet-bullet pairs and larger cohorts are not admitted by this path. Explicit research caps 64 bullets / 256 qualifying targets / 256 hits return to the existing solver rather than truncating. No general joint or simultaneous-contact correctness claim: ordinary joint/contact participation is not yet independently fenced or qualified. **Do not adopt this new dynamic patch based solely on original displacement predicates.**

## Qualification

Copied, source-fenced CCD004 campaign preserves original 50-row physical oracle, historical controls, exact runtime/engine hashes, original repeats and trace projection. The new arm layers the dynamic patch only after the 48/50 fixed result reproduces. Additional 42 actual-engine witness rows per fresh/fixed/dynamic arm record rotated finite geometry, coherent two-piece body, crossing/near miss, multiple moving bodies and repeated wall encounters; elapsed time, detached states, direct contact availability/normal/impulse and retirement retained. Timing includes prepare and advance and is not isolated mechanical CPU cost. These are observations, not yet consumer physical acceptance. No actual M5 Registry, Coordinator, native debris or destruction authoring changed. Original and additional fixture trajectories and logs are hosted artifacts. Dynamic acceptance remains pending fresh builds, independent read of results, and independent contact/impulse/competition/rotation qualification.

## Handoff

The fixed-ball patch alone is the narrow qualified corpus donor for #924/M5 and cumulative work. See #933 and the comment on #924. The dynamic variant is experimental until actual Linux/Windows outcomes and later solver-response witnesses are reviewed. No merge, Ready promotion, selected runtime replacement, backend migration or owner acceptance.
