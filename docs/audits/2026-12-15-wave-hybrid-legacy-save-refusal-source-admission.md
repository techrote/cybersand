# Wave Hybrid legacy-save refusal exact-source registration — 15 December 2026

Mission: `WAVE-HYBRID-LEGACY-SAVE-REFUSAL-006`. Disposition: **Draft/HOLD**.
This is append-only source registration, not runtime publication, solver acceptance
or a claim that Hybrid has a physical-state continuation format.

Frozen botanical control: `867b31fcb3bee9a7b092e74641e30053fe1bb27a`.
Reviewed source: `ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2`, tree
`ca457615e7d9f94f0f669e62b853d5503587ccf0`. Its first parent is the retained
refinement source `a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`; the other parent
retains the independent Wave Hybrid implementation. The original three-path
[Hybrid registration](2026-12-13-wave-hybrid-005-source-admission.md) remains
unchanged at `18acc5f91fa041535a58c5791b6ab36c5a58158e`.

## Exact reviewed change

| Path | Previous LF SHA256 | Target LF SHA256 |
| --- | --- | --- |
| `native/src/world_pressure.inc` | `3d39f927e183c73cde70e1f379cf99615015573c901ecc74c03cd55f3e1b87f5` | `c1218019f11f9529784a4d8691bcb921bfb922f652288347011169646108f3a5` |

The complete target equals the first-parent bytes with exactly these two lines
inserted at the start of `World::save_physical_state()`:

```cpp
    if (config_.wave_flow.enabled && config_.wave_flow.hybrid.enabled != 0)
        throw std::logic_error("Wave Hybrid has no registered physical-state continuation");
```

The refusal precedes payload construction. An effective Hybrid World cannot
silently export a legacy packet that omits its Hybrid sidecar. The condition
does not alter the existing disabled-Hybrid serialization path, material identity,
catalogue schema, cell storage, Wave transport, numeric thresholds or ordinary
save bytes. It adds no serialization format, state translation or replay claim.
This record registers only the shown pressure-fragment bytes, not every change
in the larger source merge.

## Preserved controls and qualification boundary

All prior 90 records remain byte-for-byte unchanged. Their canonical JSON SHA256
is `9505ed7e18a6ab405fdb71b64a5e2c4d3785a4d2b138c89f7f64b60f075c3af6`.
The new mission owns only `native/src/world_pressure.inc` and follows the original
three Hybrid records. Existing scopes, hashes and material/ABI baselines stay
frozen. Ordered ancestry, exact committed target bytes, committed audit facts,
per-path continuity, regular-file and live-byte checks remain mandatory. The M5
reader retains source `743d80e1392d35f6c55c4155daf37fc72afe3ce5`; it is not relabelled
as this later serialization refusal.

Focused regressions authenticate the literal one-path scope and both full hashes,
the exact two-line insertion, unchanged prior records/scopes, preserved original
Hybrid identity, M5 reader separation, and refusals for wrong paths/hashes,
misordered or missing records and later source drift. No native build or runtime
execution is performed by this registration task. Fresh resulting-source native,
sanitizer, Godot, compatibility and scoped admission gates remain separate.

The original compatibility guard reads this record from Git `HEAD`, so an
uncommitted record must refuse admission. That pre-commit refusal is retained;
no working-tree fallback or audit exemption is introduced. The integrator must
commit the reviewed registration and rerun
`python tools/material_catalogue/compatibility.py --check` before claiming a pass.
