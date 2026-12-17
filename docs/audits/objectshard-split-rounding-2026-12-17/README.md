# OBJECTSHARD-SPLIT-ROUNDING-001 evidence record (2026-12-17)

Dated evidence for the [guide](../../operations/objectshard-split-rounding-001.md).
No merge, CI dispatch, runtime publication or committed binary change.

## Identity

- Base `409e81e77e31ac27b0a5d3e80f23146c33b07953`; branch `claude/objectshard-split-rounding`.
- WSL2 Ubuntu 24.04, `g++-13` 13.3.0, toolchain drift allowed (not a release build);
  Godot 4.7 Linux `f85bbc6b…`, Rapier2D 0.35.2 Linux `e2be5d38…`, headless.
- Linux extensions built from this branch:
  fallback on `ce83c29c2dc9ff04032e6fa24b7bc3a5605bc9e1c8c86eb7d0a7f9f3c3893392`;
  control (scratch copy with `chain_split_rounding_{false}`) `9dbf47c5b8450120beedac69e0c7bd37cfbbf0e19b341e5138c4008c70e04580`.
- Native test binary `ac1eefba…`; offline lab `da840fb7…`.

## Native

```sh
S="native/src/world.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp native/src/object_shard.cpp native/src/object_shard_coordinator.cpp"
g++-13 -std=c++20 -O2 -pthread -Inative/include $S native/tests/test_object_shard_native_contact.cpp -o t && ./t
```

[native-contact-test.txt](native-contact-test.txt): 1,529 checks, 0 failures;
fuzz 100,000 chains: 86,600 incumbent acceptances unchanged byte for byte,
13,400 rescued, 0 still refused in this sample, 0 invariant violations.
Coordinator test 563,788/0; `world_renaissance_probe` 2,476,427; contact
science 1,202,838; chain-axes science 1,688,558.

## Corpus replay

`tools/objectshard_m5/dense_contact/chain_quantization_lab.cpp` now also calls
the integrated production path:

```sh
g++-13 -std=c++20 -O2 -Inative/include tools/objectshard_m5/dense_contact/chain_quantization_lab.cpp -o lab
./lab --witness
./lab 200000 < docs/audits/objectshard-dense-contact-2026-12-17/chain-records.txt
```

[lab-output.jsonl](lab-output.jsonl): real 48/48 integrated (fallback selected
2, incumbent 46, 0 changed acceptances); fuzz 199,999/200,000 integrated
(fallback 27,084, 0 changed acceptances; the remaining grazing push refuses).
Timing on incumbent-refused 64-carrier chains: incumbent 4.8 µs, integrated
6.6 µs mean, 6.7 µs max.

## Application A/B

Probe `godot/tests/probe_object_shard_dense_contact.gd`, Jam Off, one worker,
Tower routes 1,800 steps, Loaded Levers 600 intervals after the cap removal.
[application-ab.json](application-ab.json):

| Route | Control (off) | Fallback (on) | World hash |
| --- | --- | --- | --- |
| Loaded Levers 2 seg | hold tick 203 `contact_quantization_adds_energy` | 1 fallback; hold tick 296 `native_contact_quantized_energy` | differs after 203 |
| Loaded Levers 4 seg | completes (tick 721) | completes, 0 fallbacks | `31f27536…` both |
| Loaded Levers 8 seg | completes | completes, 0 fallbacks | `3fb81730…` both |
| Tower late 693 | completes 1,800 | completes, 0 fallbacks | `f2e1df6d…` both |
| Tower late 694 | completes | completes, 0 fallbacks | `6647f243…` both |
| Tower late 701 | completes | completes, 0 fallbacks | `67b74911…` both |

Repeat runs of Tower 693 and Levers 4 in both arms reproduce the same hashes.
Moving past one hold is not route completion: the 2-segment levers route
still holds at 296.

Regressions on the fallback build: `test_object_shard_m5_tower_jam_response.gd`
46/0; `test_object_shard_lever_holds.gd --segments=2` 45/0;
`test_object_shard_sleep_load.gd --segments=4` 75/0;
`test_object_shard_sleep_load_lifecycle.gd` 114/0;
`test_rapier_constant_load_semantics.gd` 11/0.

## Gaps

No Windows run, no hosted CI, no graphical capture. Real chain samples remain
few. The tick-296 single-carrier owner-exchange refusal and the grazing-push
corpus case remain.
