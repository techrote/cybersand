# Cumulative portable delivery implementation

Disposition: **Experimental / Draft / HOLD**. The assembler and independent
consumer are implemented. Local qualification covers Python syntax and thirty-six
bounded custody controls only. **No Windows executable, delivered archive,
PowerShell launch, or extracted application campaign was executed by this
specialist.** Actual source-matched Windows construction and execution remain
required after the corrected foundation is consumed from main.

## Selected engine and inherited defaults

The provisional foundation's actual packaging route is
package_mainline_convergence.py → package_production_convergence.py →
package_explore001_candidate.py. Its runtime-publication workflow downloads and
supplies Godot_v4.7-stable_win64.exe. The new assembler requires explicit
--engine-selection foundation-official and authenticates the official archive,
GUI, console and version against official_reference in the existing
third_party/workbench-godot.lock.json.

The separately retained cybersand_egl_handoff build and evaluation locks remain
unchanged. This evaluator does not substitute that engine or claim its
qualification. A different final foundation selection requires an explicit
source update and affected qualification; the assembler has no silent fallback.

Open CyberSand.cmd launches the ordinary project with --workbench and scalar
authoring. Consequently the foundation's owner-approved ordinary PressureFlow
launch configuration is retained by application code. The launcher does not
select or rewrite Water profiles. Open Native Single.cmd and Open Native
Burst.cmd explicitly set the existing authoring opt-ins. The separate row-span
experiment and artificial owner timing gates are disabled for these owner
launchers. No repository runtime pointer or global default is changed.

The delivered PowerShell launcher needs no Git, Python, compiler or separately
installed Godot. It checks the complete immutable payload, copies it into a
fresh writable run directory beside the evaluator, imports that copy, and waits
for genuine process exit. Persistent owner userdata is outside the sealed
payload under the adjacent CyberSand-Runs directory. Hosted smoke uses isolated
userdata, Compatibility/ANGLE and the application's actual drawn-World
readiness receipt; ordinary owner launching retains Compatibility driver
selection for the physical host.

The readiness receipt now includes policy and construction observations copied
by the native worker from the same authoritative World. Hosted ordinary smoke
requires the actual primary `--workbench` PressureFlow cached-dormant policy,
radius 2, native bulk transport, pour 8, inertia and ballistic enabled, and
Wave disabled. Both the delivered launcher and independent reducer check this
readback; staged fields or requested options are insufficient. The owner Open
route records the observation without imposing this fresh-profile smoke
predicate on an owner's persistent userdata.

## Runtime source custody

The assembler requires all three producer records:

- candidate-provenance.json, verified by the existing native_candidate_identity:
  exact commit, tree, complete normalized native input map, DLL size and SHA-256.
- Parent runtime-identity.json: exact source, production compiler identity,
  godot-cpp source/static library, toolchain lock and workflow identifiers.
- New mainline-feature-build.json: pinned LLVM-MinGW archive and installed
  toolchain files, SCons wheel/version, actual build-script hashes and retained
  godot-cpp/native build logs.

The package retains those records and logs. It archives canonical committed
application source, native inputs, assets, generation recipes, relevant
documentation, qualification helpers and dependency locks. Existing materialized
Windows Rapier and reciprocal-generator LFS identities are checked by the
retained stager. The app-local VC runtime and licences retain their verification.
The retained VC stager returns the DLL SHA-256 string, which is checked against
the staged DLL before entering vc_runtime_sha256. Build logs already written to
their final candidate paths are retained without copying a file over itself;
their attested size and hash are checked before and after retention.

A package-local native observation manifest keeps the existing Water/host
runtime identity route available. Its native source and file hash derive
exactly from the candidate proof; native inputs are listed without claiming
executed-script or mapped-module proof. The historical committed runtime record
is retained under a reference filename. This changes only the assembled
evaluator, not production source pointers.

The candidate-manifest.json seals every immutable delivered file and records
source, native inputs, engine selection, dependencies, launch policies and the
owner guide. The ZIP is compared against that exact ledger after writing.
Adjacent .assembly.json and .zip.sha256 records contain the inner archive
size/hash and manifest hash. Assembly status is expressly
assembled-not-execution-qualified.

## Producer commands

After successful pinned cross-compilation and parent runtime-identity creation,
retain the pinned SCons wheel as well as the LLVM-MinGW archive, then run:

    python tools/package_mainline_feature.py attest-build \
      --native-candidate build/mainline-feature-windows \
      --llvm-mingw-archive "$RUNNER_TEMP/llvm-mingw.tar.xz" \
      --scons-wheel "$RUNNER_TEMP/wheels/scons-4.10.1-py3-none-any.whl" \
      --scons-python "$RUNNER_TEMP/scons/bin/python" \
      --godot-cpp-log evidence/build-godot-cpp.log \
      --extension-log evidence/build-dll.log

Retain the wheel using the existing hash-locked build requirements:

    python -m pip download --require-hashes --no-deps \
      -r tools/requirements-build.txt --dest "$RUNNER_TEMP/wheels"

Upload the entire candidate directory, including its two retained build logs.
The Windows consumer then assembles the exact same source:

    python tools/package_mainline_feature.py build --native-candidate build/mainline-feature-windows --engine-selection foundation-official --engine-archive "$env:RUNNER_TEMP/godot-win47.zip" --engine-notices "$env:RUNNER_TEMP/godot-notices" --vc-runtime "$env:RUNNER_TEMP/vc-runtime" --output build/mainline-feature-evaluator --archive build/mainline-feature-evaluator.zip

Publish these three files together as the evaluator Actions artifact:

- mainline-feature-evaluator.zip
- mainline-feature-evaluator.assembly.json
- mainline-feature-evaluator.zip.sha256

The native proof and assembler source must identify the final cumulative commit.
An earlier or source-equivalent Windows runtime is refused for distribution.
The parent workflow remains responsible for the completed-foundation gate,
exact-source campaign dependencies and artifact upload/download custody.

## Independent downloaded-artifact execution

On a separate Windows job, download the published Actions artifact as its
original outer ZIP and obtain its expected SHA-256 independently from artifact
custody. Run the consumer from the same committed verifier source:

    python tools/mainline_feature/qualify_portable.py --artifact-archive C:\evidence\downloaded-artifact.zip --artifact-sha256 <independently-authenticated-outer-sha256> --inner-member mainline-feature-evaluator.zip --assembly-member mainline-feature-evaluator.assembly.json --expected-source <final-40-character-commit> --expected-tree <final-40-character-tree> --output C:\evidence\mainline-feature-extracted --short-root C:\cs-mf --spaced-root "C:\CyberSand Feature Evaluation"

Both extraction destinations and the output directory must be absent. The
consumer verifies every outer member, the inner archive, its manifest and the
entire pristine payload. It invokes the actual delivered primary CMD launcher
from an unrelated working directory. The application must report an installed,
actually drawn ordinary World, its actual native primary configuration, and
exit naturally.

The consumer authenticates the byte-identical private runtime created by that
launcher, allowing only Godot's import cache, valid generated UIDs, and the six
exact reviewed Strata texture descriptors. Those descriptors bind the committed
source-image hash and every import setting and resource path; only a newly
generated UID and CRLF/LF spelling may vary. Existing delivered descriptors
retain their authored settings and UIDs exactly, allowing only line-ending
normalization against the canonical archived bytes. Arbitrary changed or new
descriptors are refused. The consumer then freezes the resulting inventory and
calls the shared run_interactions.run_population with a mandatory verifier
before and after every process. All ten A–F graphical processes run for each
extraction, preserving the original populations and strict reducer thresholds.
The spaced-path execution directory also contains spaces.

Success requires two ordinary launcher executions, twenty graphical interaction
processes, genuine natural exits, source-matched native receipts, the A–F
readback/persistence predicates, and unchanged original payload/inner/outer ZIP
hashes. An incomplete, skipped, timed-out or interrupted campaign remains failed
or interrupted. Results are written incrementally to qualification.json; the
MAINLINE_FEATURE_PORTABLE_QUALIFICATION terminal record is successful only
after the complete population.

### Independent extraction jobs and full reduction

The default --path-mode both retains the complete sequential execution above.
CI can run two independent Windows jobs against the identical downloaded
published artifact, using --path-mode short or --path-mode spaced. The selected
root is required; the unused root may be omitted. Each job still runs all ten
graphical interaction processes and one ordinary launcher, preserving every
existing process deadline and qualification threshold. This divides the
aggregate runtime across jobs without reducing the population.

For the short job, use the same artifact/source/member arguments above with:

    --path-mode short --short-root C:\cs-mf --output C:\evidence\mainline-feature-short

For the spaced job:

    --path-mode spaced --spaced-root "C:\CyberSand Feature Evaluation" --output C:\evidence\mainline-feature-spaced

A successful single job records status=scope-passed, completed=true,
portable_qualification_complete=false, ten graphical processes and one ordinary
launcher. It does not claim the complete portable qualification. Download both
qualification.json records and run the reducer, which may run on Linux:

    python tools/mainline_feature/qualify_portable.py reduce --short-report downloaded/short/qualification.json --spaced-report downloaded/spaced/qualification.json --expected-source <final-40-character-commit> --expected-tree <final-40-character-tree> --artifact-sha256 <independently-authenticated-outer-sha256> --output evidence/portable-reduction.json

The reducer requires exactly one complete short report and one complete spaced
report, anchored to the expected source/tree and published outer hash. Both
must also identify the same inner archive, native DLL, payload manifest and
assembly record. Each must contain the full population, actual ordinary launch
readiness/natural exit, immutable-payload verification, execution-register
hashes, no errors and unchanged archive hashes. Missing or duplicate arms,
source/byte mismatches, reduced populations and false completion claims fail.
Only successful reduction declares the combined twenty graphical processes
and two ordinary launches complete. The reduced record retains the hashes of
both input reports. Reduction itself performs no application execution.

## Local controls and remaining validation

Executed locally:

    python -m py_compile tools/package_mainline_feature.py tools/mainline_feature/qualify_portable.py
    PYTHONDONTWRITEBYTECODE=1 python -m unittest discover -s tools/mainline_feature -p test_portable.py -v
    git diff --check

All thirty-six custody controls passed. They cover real ZIP round-trip/CRC hashing,
unexpected files, wrong hashes, case aliases, unsafe Windows member names,
linked members, refusing an existing extraction destination, exact generated
import metadata, changes to authored import settings and UIDs, redirected
resources, invalid or duplicated generated UIDs, unreviewed descriptors, changed
source artwork, source/runtime replacement and wrong-source/toolchain records.
They also exercise same-path build-log retention, changed-log refusal, the
retained VC stager's actual digest return and mutation refusal, and actual
naturally exiting subprocesses with clean and deliberately erroneous logs.
Additional split-path controls exercise path selection, exact full-population
reduction, missing/duplicate/extra arms, every joined source/runtime/archive
identity, incomplete or overclaimed reports, immutable-payload failure, failed
ordinary readiness, and actual reducer CLI success/failure with input hashes.
Native-observation controls additionally reject wrong primary arguments,
different observed owners, requested-only settings, wrong Water laws/variants,
missing or altered construction defaults, and mismatched saved policy identity.
They allow session-only construction tuning to differ after reopening while
requiring exact saved native policy readback. These are reducer controls, not
substitutes for the augmented actual graphical witness.
The shared Water reducer also requires the visible session-persistence notice,
its unclipped compact-window geometry at 1024×768, and the augmented 239 scalar
or 242 accelerated assertions. Missing scope text, clipped or malformed
geometry, and the older reduced population are refused. All pre-existing Water
predicates remain required.
The notice predicate distinguishes saved PF gas on/off inside the policy
envelope from session-only PF 2048 capacity and Fast PF gas cadence controls.
It must not falsely classify the saved gas flag as session-only.

Independent review found that the initial consumer admitted arbitrary changes
to existing import descriptors. This followup removes that allowance. Both the
delivered launcher and independent process reducer also reject every generic
ERROR: line, retaining the existing run_case error policy even when a process
exits zero. The launcher's userdata path uses a task-specific variable, avoiding
PowerShell's automatic PROFILE variable. These controls make no claim about
native execution, graphical behavior or PowerShell parsing on Windows.

Outstanding execution is precise: production cross-build plus attestation;
Windows assembler and actual launcher; authenticated published-artifact
download; both complete extracted populations; post-run immutable integrity;
and physical owner evaluation. Preserve Draft/HOLD until those gates and the
owner's admission decision are satisfied.

## Extracted-launch failure and required Windows correction gate

[Run 47700488330](https://github.com/techrote/cybersand/actions/runs/47700488330)
at `cf85f9e0a02474321cc60316ad3192adf31cf46f` reached Windows application
execution and evaluator assembly, but both independent extraction jobs failed
before Godot. Their launcher logs contain “The network path was not found.”
The qualifier passed a manually double-quoted CMD command as one element of a
Python argument list. Python then escaped its inner quotes under C argv rules,
which CMD does not interpret as intended.

The qualifier now passes the complete CMD command line as a string to the
existing owned-process runner. Its paths are quoted once for CMD; the exact
delivered Open CyberSand.cmd remains the entry, including its import and normal
application launch. The producer's unchanged CMD bytes are factored into
`windows_launcher_cmd` so a Windows control executes the same template.
This repair changes no native binary, engine policy, application default or
portable population.

Before package qualification, execute the actual Windows-only control:

    python tools/mainline_feature/test_windows_launcher.py --output build/mainline/windows-cmd-control --short-root C:\cs-mf-cmd-control --spaced-root "C:\CyberSand CMD Control"

Both roots and the output directory must be new. The control invokes the real
CMD template in each path from an unrelated working directory, checks the
PowerShell target's received source, mode, action and exact path arguments, and
requires natural exit through the retained owned-process gate. It also
reproduces the old malformed command as a required negative control in each
path. Its small PowerShell target records argument forwarding; it does not
pretend to execute Godot. The separate complete extracted application gates
remain mandatory. On Linux this control reports unsupported and exits 2.
The local construction assertions and syntax checks are not Windows proof.
