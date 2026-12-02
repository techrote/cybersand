# Botanical performance qualification apparatus

`compare.py` compiles the same `native/bench/megaflora_performance_compare.cpp`
against a frozen Git control and a copied, content-addressed candidate. It keeps
compiler commands, source inputs, binary hashes, partial failures, complete
traces and original snapshot identities. A dirty candidate is labelled as such.

```sh
python3 tools/megaflora_performance/compare.py \
  --control-ref 867b31fcb3bee9a7b092e74641e30053fe1bb27a \
  --output build/megaflora-comparison --compiler g++ --quick
```

Use `--full` for one/two/four/six workers, 32/48/128-cell chunk boundaries and
four-tick trace intervals. Quick mode uses one/four workers, 48/128-cell chunks
and sixteen-tick intervals. Both include forced epoch, edit, mask, region and
restoration boundaries. `--scenario` and `--workers` explicitly label a partial
development matrix. `--candidate-root` supports an isolated implementation lane.
`--sanitizers` enables ASan and UBSan without disabling leak detection. Windows
Developer Command Prompt execution accepts `--compiler cl` without sanitizers.

## What the comparison proves

Six diagnostic families cover the 31 seeded species together, six woody species,
fungi, wetland growth, dormant structural tissue and ordinary mixed materials.
These bounded fixtures are not substitutes for the monumental morphology atlas.
All coordinates span negative storage addresses, and several authored structures
straddle chunk/core boundaries. Edits cover finite resource addition, masked
donors, support removal, Fire, Acid, painting, erasure, temperature changes and
simulation-region exclusion/re-entry. Current/FreeMass restore at tick 832 must
reserialize to identical bytes and continue with identical physical hashes.

Each comparison requires matching intermediate physical hashes, content hashes
and **actual decompressed bytes** for every emitted canonical cell and CYPS
checkpoint. The dense cell projection includes material ID, all 16 state-a bits,
all state-b bits and stored temperature, including Empty cells. The CYPS bytes
also preserve epochs, activity/deadlines and the remaining supported physical
state. Matching populations or pictures alone cannot pass. Configured-worker
changes require a separate explicit worker-parity comparison. Differences in
observed visits or scheduler work are disclosed even when physical state agrees.

Raw checkpoints are losslessly compressed after execution. Their inventory
binds both compressed and original byte hashes; admission rechecks both before
comparison. Missing phases, changed bytes, damaged custody and failed restores
are errors. `test_compare.py` contains adversarial synthetic tests of those
refusals; those tests are not native runtime evidence.

## Timing and acceptance boundaries

The diagnostic records native tick durations outside its observers, but hashing,
serialization and captures can change subsequent cache state. Its times must
not be presented as primary optimisation speedups. Use the unchanged
`megaflora_scale.cpp` campaign for botanical performance and the registered
Material Renaissance campaign for the unchanged 95% retention gate.

The original 8,192-tick pre-cut-rest refusal is retained. Exact per-tick
optimisation does not make a still-growing organism mature earlier in semantic
time. The separately registered 32,768-tick pre-cut fixture is the applicable
rest-qualified damage comparison. No gate, horizon or organism is weakened.

This apparatus qualifies native Current/FreeMass continuation only. It does not
establish Wave Flow live-state continuation, Godot graphical behavior, physical
Windows performance or owner acceptance.
