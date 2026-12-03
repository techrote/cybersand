# Pinned COFF reproducibility option probe

Disposition: **source prepared for independent review; actual pinned probe NOT RUN.** The workflow is isolated to `qualification/ci-renaissance-coff-repro-proof-001` and explicit manual requests. The principal controls publication and capacity. It has one standard Ubuntu 24.04 worker, read-only repository permission, a run-unique concurrency group and a 30-minute outer bound. This is not part of routine qualification.

## Question and original negative evidence

The corrected Windows dependency experiment [47003976799](https://github.com/techrote/cybersand/actions/runs/47003976799) failed its full archive/object byte-equality gate. Its [complete original-byte diagnosis](windows-dependency-reproducibility.md) found only standard COFF timestamps changing, including the repeated two-job control. The previous failed result remains failed. Routine Windows SCons stays at two jobs.

This probe asks whether the already pinned LLVM-MinGW 20260826 / Clang 23.1.0 driver accepts `-mno-incremental-linker-compatible`, produces repeatable original objects and archives for tiny fixed source fixtures, and links unchanged fixture DLL bytes. [Clang's driver reference](https://clang.llvm.org/docs/ClangCommandLineReference.html) documents the option; [its user manual](https://clang.llvm.org/docs/UsersManual.html#clang-cl) describes the related deterministic COFF output and the incremental-linking compatibility tradeoff. The actual pinned driver must establish support through execution; current documentation alone does not do so.

## Fixed population and strict result

The order is **control, reproducible, reproducible, control**, with three fresh objects per arm and no compiler cache. Two long object basenames intentionally coincide while their source functions and bytes differ. All source bytes and other compiler settings are identical across arms; a prefix map removes the fresh arm directory from compiler paths. Only the two middle arms add the candidate option. A bounded 1.1-second separation between arms keeps the original whole-second timestamp control sensitive.

Each arm sequentially compiles all three objects, archives them, links a fixed-basename DLL with every archive member included, and inspects its three expected exports. The fixture linker explicitly suppresses the image timestamp in every arm. This setting is part of this tiny diagnostic fixture and does not change the production link command. No cross-compiled DLL execution is claimed.

All original files, receipts and logs are retained before reduction. Acceptance requires the complete four-arm and 24-command population; clean exact source/tree/run/attempt/job identity; unchanged pinned compiler, driver configuration, CRT/static-link input, build-script and environment identities; original natural process success; exact raw-log hashes; complete fixed source/object/archive/DLL inventories; and exact archive payload order, bytes and duplicate-basename multiplicity. The reducer hashes and parses the same immutable original archive buffer.

Both reproducible arms must have zero object timestamps and identical unmodified full source/object/archive/DLL bytes. Both control arms must have nonzero, different object timestamps. Every compared object must retain all original bytes outside its COFF timestamp. All four linked DLLs must be byte-for-byte identical, valid AMD64 PE32+ DLLs with zero image timestamps, and contain exactly the three fixture exports. Missing receipts, changed payloads, ineffective options, contradictory process outcomes and incomplete controls fail. There is no hash normalization or file rewriting.

## Input identity and evidence

The workflow downloads the exact routine toolchain archive and verifies SHA-256 `cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65`. The tool rechecks this acquisition and records exact driver, Clang, linker, archiver and inspector identities, all target CRT/static-library and compiler-resource inputs, driver configuration files and relevant experiment/process-owner source hashes. It rejects injected compiler flags, toolchain drift and dry-run overrides. Source and toolchain identity are observed before and after every arm.

Original evidence uploads under `coff-repro-proof-<run>-<attempt>` with 90-day retention, including unsuccessful and partially completed arms. An actual executed command returning nonzero is a failed probe even if its log prints a success footer. The original negative receipt and any partial object remain visible. Source/admission/setup failures remain separately labelled invalid apparatus.

## Validation, limits and reversal

Seventeen local controls cover complete synthetic COFF/PE evidence, missing/duplicate/reordered arms, source/attempt/pin/configuration errors, contradictory exits, original log/receipt loss, an omitted or ineffective option, duplicate-basename content substitution, changed object/DLL bytes, missing exports, insensitive controls, symlink redirection, malformed headers and missing input identity. One control runs an actual local process that writes a partial original object and a success footer before naturally exiting 19; the overall probe retains the object/receipt and fails. The synthetic format fixtures and ordinary local process control are not pinned compiler execution.

Independent review found that the first probe reducer used ordinary JSON decoding and could discard a contradictory duplicate `returncode` field in an original receipt. The correction uses the existing strict JSON reader, binds that module in the build-input inventory, and explicitly rejects duplicate fields and nonfinite numbers. Command schema, exact arm/operation label and the original registered finite watchdog policy are also authenticated. The original synthetic witness remains retained; no hosted outcome was affected.

The shared dependency and extension proof controls also remain required. Provider and scheduling policy checks preserve the literal hosted runner and the existing routine matrix caps. Actionlint and independent source review must complete before the principal considers a hosted launch.

A successful probe would support only this documented option on these three tiny fixtures. It would justify considering a separately registered fresh full godot-cpp experiment, whose exact build flags, generated inputs, complete archives, raw runtime identity and downstream applicable qualification remain independent obligations. It would not admit four-job Windows builds, establish a speedup, create reusable compiled artifacts, publish a runtime or alter ordinary scientific/behavioural gates. Reversal deletes the isolated workflow, tool, controls and registration; no production setting changes.
