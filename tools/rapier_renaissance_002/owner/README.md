# CYBERSAND RAPIER-RENAISSANCE-002 Windows research

**Draft/HOLD.** This is a bounded research instrument. It is not a production release or a production-qualified evaluator.

## Start a measurement

Extract the archive into a new folder and keep its source, engine and launcher together. Double-click **Run Water Research.cmd**, **Run Runner Research.cmd** or **Run Mixed Research.cmd**. The instrument verifies its inputs, imports a private copy of the application, warms up, measures 300 completed physical steps, checks public Pause/Step and closes.

The source is accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; the exact research source, stock Godot 4.7 executable and accepted native/Rapier hashes are recorded in `RR002-RESEARCH-PACKAGE.json`. Other-platform libraries and external authoring compilers are omitted. This package supports the included research fixtures rather than the entire authoring toolkit.

## Examine physical behaviour

**Open Interactive Water.cmd** and **Open Interactive Workshop.cmd** add a five-minute interval after the initial measured sequence. The Workbench initially pauses. Use the ordinary Play, Pause, Step and actor controls to inspect response. Let the interval finish to obtain a complete final record.

For Water, examine entry, resting response, rotation, terrain contact and recovery after manipulation. Accepted-main Water is contact/density coupling; it is not the supplementary Pixelboats displaced-volume buoyancy model. For the mixed workshop, examine apparent weight, articulation, predictability, contact jitter and whether edits produce understandable changes.

Record a separate note with fixture ID, the action, the visible result, whether it is repeatable, and whether the behaviour feels deliberately stylised or mechanically inconsistent. A script passing its checks does not record owner physical acceptance.

## Timing comparison

To run without rendering, open PowerShell in the package folder and use:

```powershell
.\Run-Research.ps1 -Fixture app-water-4-512 -Headless
```

Run rendered and headless cases separately. Close unrelated heavy applications, keep the same power/performance settings, and alternate candidate and control runs when comparing them. Record any background activity. Do not change worker count, fixture, warm-up or geometry between a claimed matched comparison.

## Evidence and isolation

Each launch creates a new `diagnostics/<timestamp>` directory. `launch.json` records host, source, runtime, configuration and process identity. `result.json` retains original step observations and lifecycle results. Keep both standard-output and standard-error files, including failures. Zip that timestamped directory to share an evaluation.

The application runs from a private copied project with separate user directories. The sealed package source and any accepted installation are left unchanged. The package does not install system components or update the selected physics dependency.

## If a run fails

Retain the output. A timeout, failed import, refused transaction or failed assertion is research evidence. Do not delete the failed run and report only a later successful retry. Input verification failures should be resolved by using a fresh extraction of the same archive; do not edit its manifest to accept changed bytes.
