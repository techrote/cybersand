# MEGAFLORA-007 direction-elision native research donor

6 December 2026 UTC. Experimental-only / **Draft/HOLD**. Branch `research/megaflora-007-direction-elision`, based on `3c7819888b89afffb4037cc134fc04dd71e67d87`. This is a single-source-line **research** optimization. Not selected into PR #945.

## Exact source and design

Only `native/src/world_rule_prelude.inc` changes, replacing the direction calculation as follows:

```cpp
const auto direction = deterministic_direction(x, y);
const auto direction = kernel == RuleKernel::Megaflora ? 1 : deterministic_direction(x, y);
```

The original prelude LF SHA-256 is `d3ddfa25d15377239c8ac8bfc7ab90f668a4728badfa9704ee110a3e1b588478`. The locally tested candidate LF SHA-256 is `b75e9da8111333c48f427bc5ece6e997c1f8840b0c3bbe61626a9c0386f5b234`.

The `RuleKernel::Megaflora` body never consumes the prelude's stateless `direction` value; it uses the `megaflora::direction` structural encoding independently. All ordinary kernels retain `deterministic_direction(x,y)` with exactly the original coordinates and state. This is **not** an instruction to suppress biological updates, formation, local observations, nutrient transfer, cut recovery or worker scheduling.

## Independent local experiments — GCC 14.2 C++20 -O2

Four-process ABBA comparison (control, candidate, candidate, control), exact original #945 native source plus one line, fixed seed and 600-second case allowance.

| Case | Workers | Completed updates | Active throughput candidate/control | Result |
|---|---:|---:|---:|---|
| Botanical forest 512×512 | 1 | 32,768 | 1.0324648898 | Research improvement |
| Botanical forest 512×512 | 4 | 32,768 | 1.0571010521 | Research improvement |
| Botanical fungal 8192×1024 | 1 | 8,192 | 1.0156253917 | Research improvement |
| Botanical fungal 8192×1024 | 4 | 8,192 | 1.0629570555 | Research improvement |

The independent reviewer compared every single native work-ledger row (excluding native wall timing and incidental participating-worker counts), byte-identical seed recipes, all checkpoint snapshots, events and every semantic summary field. Content hashes matched in all four process repetitions.

These are single-host, local, non-admission timings. Positive results must not be extrapolated to AMD/Intel hosted cohorts, MSVC code layout, p99 ordinary-material admission or the actual graphical evaluator.

## Preservation and adoption status

The principal PR #945 remains on its selected `5e8e6b2f80a40c41bad7323a9f3a13754389f167` source-identical native baseline. The two scientific successor experiments, historical failures and frozen Windows build inputs are untouched. The new source is **not registered in the production exact-source admission chain**, has no ordinary material or Windows qualification and must not be promoted or merged.

Original fixed-time rest: historical FAIL; prospective Requirement A/B: qualified separately at frozen source; ordinary 95% retention, applicable 1.10 p99 ceiling, botanical tail/provenance, native worker parity and Windows portable Workbench remain explicit future gates. No merge, Ready, source substitution, material identity alteration, production publication or physical owner acceptance authorized.
