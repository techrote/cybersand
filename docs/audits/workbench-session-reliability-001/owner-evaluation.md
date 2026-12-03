# Portable Workbench owner evaluation

**Draft/HOLD — no portable evaluator was produced.** Windows qualification
recorded one unsuccessful execution out of 45. Package creation and independent
shipped-launcher execution were skipped.

## Source and evidence identity

| Item | Current record |
| --- | --- |
| Frozen application source | `2d12b471d28ef473c22a791f070fa128dd3f0316` |
| Frozen source tree | `32f665f43b9525b4a41b82345f9a02f73f346c6c` |
| Original qualification | [47009608375, attempt 1](https://github.com/techrote/cybersand/actions/runs/47009608375) |
| Evaluator artifact, archive and manifest | Not produced |
| Downloaded default-renderer launcher | Not executed; delivery job skipped |
| Physical Windows 11 owner acceptance | Not performed |

The [original Windows qualification artifact](https://github.com/techrote/cybersand/actions/runs/47009608375/artifacts/15676448868)
contains evidence: **20,633,833 bytes**, SHA-256
`464cf5cd3dbc49841d30aca68a02135691ac6c501ab019c49ccffda7b4d46216`.
The separate [read-only export](https://github.com/techrote/cybersand/actions/runs/47021335601)
authenticated the complete archive against that identity. Independent
reconstruction verified all 21 exported original members, 1,336,684 bytes, against
their byte counts and SHA-256 hashes. The export ran no application and produced
no evaluator.

The [Windows job](https://github.com/techrote/cybersand/actions/runs/47009608375/job/143930533788)
recorded 44 natural-zero passes and one failure. Native-session repeat 2 exited
naturally with status 1 after 100.529 seconds. Its original footer has three
checks and one failure: `actual native Workbench session is ready`. The existing
90-second readiness wait did not observe the compound ready condition; its
individual operands were not recorded. This execution did not reach the later
capture/cancellation checks. The underlying readiness cause remains unresolved.
The outer 1,200-second process watchdog was not reached. The standalone reducer
and package/delivery steps were not reached after the producer failed.

Review that failure and qualify a complete source-matched Windows matrix before
building a package. The routes below are prepared instructions; they have not
been exercised from a delivered evaluator.

## Opening a future qualified package

Download the declared GitHub artifact and retain its archive receipt. It will
contain the evaluator ZIP. Extract that complete ZIP into a writable folder;
keep **Open Workbench.cmd**, the engine executables and the `godot` directory
together. Double-click **Open Workbench.cmd**. It checks/imports the project and
then opens Workbench directly. The first opening can take additional import
time; the same import check runs on later openings. An unsuccessful import or
application exit preserves the actual status and leaves the console available.

The launcher keeps preferences and saved starts below its extracted
`userdata` directory. Reopen the same package to reuse that profile. Ordinary
opening does not launch a repeated test campaign. Separate **TEST IT** launcher
support is not included.

The intended owner system is **Windows 11, Ryzen 5 5600X, NVIDIA TITAN RTX,
1920×1080, Compatibility renderer**. Retain the shipped normal rendering route.
The hosted ANGLE results do not qualify the default-driver command or physical
owner hardware. The future `evaluation-manifest.json` must identify the actual
shipped source, engine, native extension, Rapier extension and every declared
file; later documentation commits do not replace that runtime identity.

## Deliberate owner routes

1. Use **New blank**, select an environment, and check camera, material,
   panels and Play/Pause. Return with **Menu [F2]**, then choose
   **Development workbench** for another session.
2. Use **New from generator…**, preview a supported recipe and confirm Place.
   Exercise **Reset selected [R]** and **Restore start**. Start another preview
   and use **Stop preview** or **Keep current map**; the installed map should
   remain usable. Allow preparation acknowledgements to complete.
3. Enter a name beside **Save start [Ctrl+S]**. Save, return through Menu/F2,
   and use the same name with **Load start** in a new Workbench. Complete any
   required preview/Place confirmation. Repeat after closing and reopening the
   application. This saves the supported **authored starting map** and its
   supported edits/settings, rather than a complete evolved physics simulation.
4. In **Engine Lab…**, edit and save a native worker request. The current request
   remains unchanged; the next new Workbench consumes the saved request.
   Advanced saved values should reopen accurately. Record requested count
   separately from pool capacity and observed participants.
5. With a supported flyer selected under **Pilot** and Play active, start
   **Measure while I fly**, use **Cancel capture**, then retry uninterrupted.
   For **Trace poses: manual**, **Stop trace** saves a partial trace;
   **Cancel capture** marks it cancelled. Pause a capture, resume, and verify
   the next request receives its own completion interval.
6. Hide and reopen Engine Lab, then return to the launcher and open another
   Workbench. Hide preserves current capture and temporary controls. Session
   exit restores entry **frame-rate cap**, VSync and Rapier callback cadence.
   **Restore baseline** leaves the saved worker request unchanged. Finally
   close normally and relaunch.

The [detailed checklist](OWNER-SESSION-CHECKLIST.md) gives exact save/cancellation
messages. Latest reported Engine Lab results should survive periodic counter
refresh. Texture request acceptance remains distinct from the separate Requested
and Active fields. The [registered S01–S10 manifest](../../../tools/ci/workbench_session_cases.json)
defines the supplementary automated routes.

## Reporting and remaining limits

Mark every route **pass**, **fail** or **not exercised**, with the actual archive
and manifest identities. Preserve the original ZIP, `evaluation-manifest.json`,
console output, relevant application log and any saved Engine Lab report or
partial trace. Include the environment/project and saved-start names, worker
request, temporary controls, exact action sequence and whether normal close
completed. Preserve relevant saved starts before retrying.

The prepared package gate requires fresh extraction into a path containing
spaces, an unrelated working directory, actual shipped CMD execution, cold
native admission, Menu/F2 navigation, natural process completion and unchanged
original package bytes. Its two invocations do not cover every packaged
Save/Reopen, settings or authoring route. Automated normal `SceneTree.quit`
also leaves the physical title-bar close interaction for the owner.

The [portable delivery contract](C/portable-evaluation.md) retains complete
process-owner records and existing descendant-retirement proof limitations.
Hosted source-checkout results remain separate from a downloaded package and
physical owner acceptance. No merge, Ready promotion or shared production
runtime publication is authorized by this page.
