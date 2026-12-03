# Additive compact evaluator implementation

## Scope and selection

The selected native architecture and the complete engineering archive are
unchanged. `tools/material_convergence/compact.py` derives an ordinary application
view from that archive. It reuses the source-pinned offline verifier already in
the material source and the private-copy launch sequence reviewed at native
convergence checkpoint `ac0c0da661f56ed017243e214742b74e287bd3d5`.

The complete raw parent archive hash, complete member set and every original
member hash are validated first. The reviewed canonical execution-source helper
then checks every registered source input against the candidate verified by the
clean current checkout. Selected application member bytes are copied without
normalization. The unchanged complete candidate and engineering manifest remain
in the compact payload. The three-field desktop verifier view points to that
original candidate and its raw hash; it does not replace the material source
identity contract.

The compact payload retains all project resources, world-generation examples,
material catalogue, exact native/Rapier DLLs, pinned Godot and relevant notices.
Compiler, Python, Git history and benchmark tools remain in the unchanged full
package. Source-authoring operations retain their explicit missing-checkout
refusal. Ordinary material selection, authored landscapes and native editing
use the existing application implementation.

## Construction and actual consumption

After the ordinary engineering archive has been sealed, use its unchanged
producer sidecar as the input identity:

```powershell
$parent = Get-Content $EngineeringIdentity -Raw | ConvertFrom-Json
python -B tools/material_convergence/compact.py build --output $CompactDirectory --archive $EngineeringArchive --archive-sha256 $parent.archive_sha256 --manifest-sha256 $parent.package_manifest_sha256 --source-sha $env:GITHUB_SHA
if ($LASTEXITCODE -ne 0) { throw 'Compact derivation refused' }
python -B tools/material_convergence/compact.py seal --output $CompactDirectory --archive $CompactArchive
if ($LASTEXITCODE -ne 0) { throw 'Compact seal refused' }
```

Upload the compact ZIP and its own `.identity.json` separately from the unchanged
engineering artifact. Each of the two independent Windows consumers downloads
the actual compact ZIP, compares its identity to the producer output and runs:

```powershell
python -B tools/material_convergence/compact_execution.py --archive $DownloadedCompactArchive --archive-sha256 $ExpectedCompactArchiveSha256 --source-sha $env:GITHUB_SHA --evidence $FreshCompactEvidence
if ($LASTEXITCODE -ne 0) { throw 'Actual compact evaluator execution failed' }
```

Retain all receipt/log/frame evidence outside the sealed archive. Preserve both
original full-package consumers; these supplemental commands do not replace
either one. A compact failure leaves the complete package available and keeps
compact delivery unqualified. Assembly or synthetic controls cannot provide the
actual execution verdict.

## Preserved scientific contracts

The existing application validators accept an optional extracted-project path.
Their default source-checkout path is unchanged. They still authenticate the
complete source candidate against the clean canonical checkout and the actual
executed native DLL. The optional path verifies every registered Godot input
before execution under the existing text normalization policy. After import,
only the three explicitly named portable editor cache/bootstrap files may hold
generated cache state; all remaining registered project source inputs are checked
again. Every original sealed compact member is rehashed after execution.

The compact consumer invokes the original material audition, all thirteen new
landscapes, all ten established landscapes, mature/rest/cut/live-edit/reopen
diagnostic, and full 198-slot graphical presentation. It preserves the exact
forty-frame and twenty-frame validators and every original scene and process
watchdog, including Tropical and Megatransect. It separately exercises the actual
shipped launcher from an unrelated working directory using the existing
nonce-bound native Workbench readback and screenshot verifier.

## Executed development controls and limits

Local controls use synthetic, explicitly non-executable payloads. They establish
raw-before-canonical ordering, refusal of missing parent source, changed canonical
source, changed native/application members, omitted dependencies, unexpected
payload, unsafe Windows paths and invalid disposition. Protocol controls verify
the shipped launcher path, unrelated working directory, complete original family
dispatch, failure propagation and refusal to claim Windows execution on another
OS. They do not execute Godot or Windows.

The authenticated predecessor manifest projects to 1,651 selected parent files
after adding the two new required source members, versus its original 31,363
files. Its selected maximum relative path is 82 characters. The final generated
manifest and wrapper members are additional. No final compressed byte size or
actual compact Windows pass is claimed by this implementation record.

## Inherited optional generator limitation

An additional exact-manifest review found that the predecessor's
`godot/tools/gentek_reciprocal.exe` member is its 132-byte Git LFS pointer,
SHA-256 `81913a0ed51c9bdcd1ed38822a8e545bdce6ebe5c08c94f78b761d2e91402486`.
That value agrees across the frozen Git blob, full Windows candidate execution
ledger and original full package manifest. The Linux reciprocal executable is
also a 132-byte pointer, SHA-256
`b1651de48ed909e0589ca746abe016f4c0536ee2b5aa761aa39a00c88483a1e5`.

This is an inherited limitation of a separate architectural-generator route,
not an actually executed generator runtime. The compact builder deliberately
preserves those original bytes. Silently materializing them would change the
registered full execution-input identity. Downstream Workbench composition must
admit the appropriate source-bound generator runtime separately. No material
or botanical qualification result is represented as reciprocal-generator
execution evidence.
