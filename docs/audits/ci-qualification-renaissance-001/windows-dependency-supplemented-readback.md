# Windows dependency experiment: supplemented readback and HOLD

**Routine Windows compilation remains at SCons 2 without the prospective COFF option.** The new four-arm experiment produced useful, independently checked measurements. Its original uploaded evidence packet is incomplete because four hidden wrapper copies were omitted. A separate, explicitly labeled immutable-source supplement allows diagnostic re-adjudication; it does not make the original upload complete or qualify Windows application behaviour.

## Exact execution and retained failure

The actual experiment is [run 47022481910](https://github.com/techrote/cybersand/actions/runs/47022481910), attempt 1, producer 143967371767, source e5f84f57d1f16cb5879a22179f19432b6226a485, tree 01643f450d0ca9ae9aab486f2e13069f89231ccf. It used one Ubuntu worker and fresh source/build roots in the registered 2/4/4/2 order. The added option, -mno-incremental-linker-compatible, was present in every arm. Complete 1,089-object command-plan comparisons retained every other compiler argument and the ordered archive commands. Compiler trace order was permitted to vary. The ordinary builder and production settings were unchanged.

The producer completed successfully. Original artifact 15679109769 is 17,363,300 bytes, SHA256 ae3081bb1f2cab03b45d498a38c656a973661e6f3093b3b5c47a0d2aa0cf058c, containing 95 members. The first independent readback, [47026521138](https://github.com/techrote/cybersand/actions/runs/47026521138), correctly refused the packet after its 16 collector and 23 adapter controls passed. Its original failure remains retained.

Both experiment upload steps omitted include-hidden-files. Consequently each arm's command-plans/.ci-renaissance-coff-SConstruct.py was excluded from the ZIP. The frozen reducer requires those bytes and reported FileNotFoundError. No build failure or failed assertion was converted into success, and the original ZIP was not rewritten.

## Explicit immutable-source supplement

The correction in [readback 47027963454](https://github.com/techrote/cybersand/actions/runs/47027963454), source 777f8a78497f1c47e8f4452209bcc53211693a6b, tree f3849be23ef3be14d734300d6430bfb9c23a7b81, uses reviewed adapter blob b3a6aae23b953c638db64efe23b9c5aa599a3b42. All 27 adapter adverse controls and the collector controls passed before replay. Four new controls refuse changed source bytes, a wrong registered source hash, a wrong per-arm plan hash and an unexpectedly present original wrapper.

The supplement retrieves the exact 526-byte input from tools/ci/godot_cpp_coff_sconstruct.py at the frozen experiment source, Git blob 8580c99fdbeaf29c10fa7895ce5c48baf7be9b6e, SHA256 66dff96da38e39dec0aad6d4db6989756c3fc04b7f73ac8fc33281bb1256de6d. This hash must match the full build-input registration, the COFF registration and all four original plan records. The bytes enter a separate replay directory at exactly the four missing paths. The original ZIP and extracted originals remain unchanged.

The machine-readable result deliberately retains three separate findings:

| Finding | Result |
|---|---|
| Original producer's recorded execution verdict | Passed and complete |
| Original uploaded packet's independent adjudication | Failed and incomplete |
| Frozen adjudication with the declared immutable-source supplement | Passed and complete |

The successful readback authenticates 272 frozen build-input hashes, original source/run/attempt/job bindings, all archive-format negative controls, every original plan and execution receipt/log, all retained archive-member bytes, preservation records and raw memory aggregates. It does not reacquire the entire toolchain or execute a new build.

Future upload-only correction a89babcd71c58b53916317b49227b8e620cd81d7 adds include-hidden-files:true to both steps in .github/workflows/ci-renaissance-windows-godot-cpp-repro-proof.yml. The frozen experiment source and original packet remain unchanged. No full build was repeated to repair the report.

## Original measurements

The original four elapsed times are 169.440848998, 138.356146690, 138.468099707 and 166.746281296 seconds. Every arm contains 1,089 objects and 2,135 generated inputs, with equal complete inventories. Each retained archive is 66,374,316 bytes with SHA256 fb1f21a634e34a924f2fcdd590d97c77c26d9e7586a0304b38cc9fc74fc08c05. Identical library bytes share one content-addressed payload while the four original receipts and inventories remain separate.

| Original measurement | Two jobs | Four jobs |
|---|---:|---:|
| Mean dependency build wall time | 168.093565147 s | 138.412123199 s |
| Mean recorded child CPU | 333.544474500 s | 522.567994500 s |
| Largest sampled descendant RSS sum | 341,700,608 bytes | 562,757,632 bytes |
| Minimum sampled host available memory | 15,412,998,144 bytes | 15,193,382,912 bytes |

The observed dependency-stage wall reduction is **17.6576907763%**, or 29.6814419485 seconds and **0.4946906991 unweighted runner-minutes per build**. Recorded child CPU increases **56.6711591560%**. Child CPU includes waited descendants and may include apparatus queries. Sampled RSS sums may count shared pages more than once and are not physical peak-memory measurements.

The host reported four logical CPUs, Intel Xeon 6973P-C, Ubuntu image 20261122.23.1. Sampled clang concurrency reached two and four respectively; overall descendant process counts were larger. Source/build roots were fresh, while operating-system caches were not cleared. These are fixed, same-worker dependency observations with two samples per setting. They are not a whole-workflow, account-wide, Windows-runtime or cross-host causal estimate.

After the executor returned, a separate local read of the original ZIP verified its digest and independently recomputed the original archive hash, complete inventory equality, all raw memory aggregates and wall/CPU calculations. Those values match the hosted supplemented readback.

## Disposition and evidence

- **Original packet: CORRECTIVE ENGINEERING REQUIRED.** Four original uploaded copies remain missing. The future upload fix addresses the mechanism, without relabeling this packet.
- **Supplemented diagnostic: READY WITH IDENTIFIED OPERATIONAL LIMITATIONS.** The immutable source supplement is explicit and independently reviewed; the measurements and retained byte identities are useful within that scope.
- **Routine Windows option or SCons 4: PERFORMANCE HOLD.** The original packet is incomplete, the compiler option still needs applicable full extension/runtime/Windows behavioural qualification, and the CPU cost increase is material. No production default changes follow.

Corrected readback artifact 15681946968 is 28,197,408 bytes, SHA256 a6f1df0102a2fd590ec0fbd79e7f8c3e4daf64ce7b39a161e6de69b466b5e8bc. Its complete original producer log is 887,086 UTF-8 bytes, SHA256 1164cd1e8cbef8598053271168ab25e4662b8b307234decbf9119384218385dc. The compact source/measurement packet is Git blob 622cd0d5aa739f45ec2955894467c9ff3b2563c3. The failed readback, original provider archive and declared supplement all remain separately attributable.
