# Isolated release oracle emission experiment

Status: research only; not adopted into the cumulative candidate.

Base: `20f7486413eae49c62dc81b59a6f006b1daac6d9` on the frozen cumulative source. The primary integration branch, runtimes and protected-source review pins remain unchanged.

## Exact source change

The private `World::physical_state_hash_oracle` declaration and definition are compiled only when `CYBERSAND_PHYSICAL_HASH_ORACLE` is defined. Their contents are unchanged. The canonical templated byte writer, production `ZeroRunFnv1a`, FNV constants, public physical and projection hash methods, object layout, live simulation laws and selected capture optimization are unchanged.

The independent archived-binary audit (run 47011050440, job 143928692990, artifact 15674239153) found that the frozen cumulative release executable retained both serial and accelerated template instantiations plus the oracle method. It also observed changes in non-hash function code generation relative to #815. Neither observation establishes the cause of measured performance differences. This experiment asks whether avoiding unused serial code emission affects code size, placement or matched runtime measurements.

## Caller and build contract review

`native/tests/test_physical_hash_oracle.cpp` is the only direct friend caller outside the implementation. Its direct calls require the oracle macro. Production calls in `physical_state_hash` and `liquid_comparison_hash`, the global comparison counter and counter accessor already have that guard.

The Makefile's full normal, address/undefined sanitizer and thread sanitizer targets compile all core and fixture translation units with `PHYSICAL_HASH_ORACLE_FLAGS`. `build_windows_msvc.bat` and the explicit Windows pressure qualification compile the full suite with `/DCYBERSAND_PHYSICAL_HASH_ORACLE`. The source-bound simulation builder rejects the standalone oracle target without `--physical-hash-oracle`, applies the macro to every core/target translation unit and defines the standalone-main macro for that target. Wave standalone targets that omit the direct oracle fixture remain compatible with macro-off builds.

The research driver will preserve the original cumulative and #815 controls, build all arms with the same release compiler/options and common harness, retain exact source/binary identities and inspect actual symbols. Oracle-enabled comparison and separate untimed exact-state/capture witnesses are required. Timing runs exclude hash traces and final hashes. All adverse and incomplete outcomes must remain visible.

## Admission and adoption boundary

No production benefit is claimed before execution. Native-only measurements do not establish graphical Workbench performance or the owner's 250 ms admission target. Any proposed adoption requires independent source review, protected-source transition review and fresh applicable cumulative qualification; this research does not repin protected files or publish a runtime.
