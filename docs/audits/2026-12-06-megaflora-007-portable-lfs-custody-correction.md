# Megaflora 007 portable Windows LFS source-custody correction

6 December 2026 UTC. **Draft/HOLD**, no production waiver.

Original source-preserved candidate: `023fd847a904a1e05d549acd3de6c7178445145a`.
Failed original portable producer: [run 47593677129](https://github.com/techrote/cybersand/actions/runs/47593677129), Windows producer job 145912023859.
Stage 9 `Assemble and seal frozen Draft payload` failed with `ValueError: Candidate source inputs changed` from the unchanged `tools/ci/run_material_audition_qualification.py` verifier. Its candidate input receipt from artifact 15962291758 records `godot/tools/gentek_reciprocal.exe` at SHA-256 `81913a0ed51c9bdcd1ed38822a8e545bdce6ebe5c08c94f78b761d2e91402486`.

That digest is the exact Git LFS pointer committed at 023fd:
```
version https://git-lfs.github.com/spec/v1
oid sha256:6da5e8c4f88783073dbeb3e0526b4434dc0183c056960e2c679ade03c68d484d
size 3283968
```
Original workflow hydrated this file IN PLACE with `git lfs pull` before calling `qualification.verify`. The historical source receipt is therefore supposed to refuse that mutation. This was a packaging-apparatus defect, not a native candidate source mismatch.

## Corrective implementation

- Keep the original `gentek_reciprocal.exe` Git LFS pointer in the tracked frozen source checkout.
- `git lfs fetch` downloads the signed-size object into the immutable Git LFS object store **without replacing the tracked file**. Rapier's bin object can still be hydrated because the native candidate source-input inventory explicitly excludes `godot/addons/**/bin/**`.
- `.github/qualification/megaflora_007_package.py` retains the original `qualification.verify` call unchanged and requires the complete unchanged candidate source ledger and native DLL receipt to match.
- `copy_lfs` handles either an already hydrated file or an exact pointer plus downloaded object. Both paths validate original commit's pointer, SHA-256 object identity and byte length before copying. Unknown pointer changes, missing objects and mismatches FAIL CLOSED.
- The operator workflow's checkout and candidate source SHAs remain frozen. No Godot assets, materials, binary, 31 starts, Windows source or scientific requirements are changed.

This apparatus fix is **NOT** evidence of an archive, a successful Windows graphical Workbench, independent consumer execution, merger readiness or owner acceptance. The corrected workflow needs a complete new matched producer and consumer.
