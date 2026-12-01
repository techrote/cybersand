# Windows addon controls

Research / Draft-HOLD. This follow-on checks whether the four measured Linux
addon source variants load and satisfy the same finite topology/contact
contracts on hosted Windows x64. It does not change CyberSand's selected backend
or constitute physical owner acceptance.

The source is addon 0.36.1 at
`7bd25b62de20078419f059e6a157df5ded350902`, with the same lock, features, Rust
1.100.1 and full upstream release profile. The three cumulative source patches
are the exact preserved Linux inputs. Expected observations reuse the
[pre-execution hypotheses](../addon-removal/candidate-hypotheses.json):
24, 66, 78 and 90 correct observations per 90-process source variant.

## Platform apparatus

[portability.json](portability.json) pins all eight original apparatus inputs
and describes the complete platform transformation. It changes only library
names, Windows extension selectors, the platform guard, the exact console
executable hash and the unused audio driver's selection. Both Windows Godot
executables are independently hashed after checking the official archive digest.
The console launcher and its main executable remain together.

The pinned [Godot console wrapper source](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/windows/console_wrapper_windows.cpp)
already creates a kill-on-close Windows Job Object, launches the main process
suspended, assigns it to the job, then resumes it. It forwards standard handles
and the child exit code. This resolves the generic concern that killing a timed
out launcher could leave its Godot child holding the captured output pipes.
The source observation is specific to this pinned wrapper; no general process
tree-containment claim is made for arbitrary launchers or Cargo child processes.

The fixture GDScript, all 15 case definitions and the product oracle are
unchanged. Preparation checks the latter two functions byte-for-byte and
preserves [the generated diff](windows-apparatus.patch). The
[local preparation record](apparatus-preparation.json) is source/syntax evidence,
not a Windows execution result. No local compiler or Windows executable ran.

Each source variant runs three fresh processes under each requested worker
setting, 1 and 4. The inherited Linux `/proc` worker inventory is empty on
Windows, so configured worker labels must not be reported as measured worker
participation. The headless fixture uses Dummy audio; graphical and audio
behavior are outside this experiment.

```powershell
python research/rapier-backend-forensics-001/addon-windows/run.py `
  --source C:/scratch/pinned-addon `
  --work-dir C:/scratch/new-windows-work `
  --output C:/scratch/windows-results
```

The runner preserves the actual applied apparatus diff, input/output hashes,
archive/member identities, compilation diagnostics, all four DLLs, and every
runtime observation. A completed apparatus process does not turn an expected
topology failure into a passing backend result. Results are unclaimed until the
hosted artifact is acquired and checked against these inputs and hypotheses.
