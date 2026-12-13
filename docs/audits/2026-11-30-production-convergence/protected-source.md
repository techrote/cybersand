# Production convergence: protected-source review

Research provenance: [PR #804](https://github.com/techrote/cybersand/pull/804), canonical closure `c87b18e870c2428c1216dc3d5ba8f721c97fb833`. Production candidate: [PR #815](https://github.com/techrote/cybersand/pull/815), Draft/HOLD.

Accepted base: `2e8d81dd9510657e537e52a6e9e493e9576bf89c`. Reviewed source commit: `06807a3a484738f612015458c3f61bd2a154814a`. This is one deliberately reviewed combined transition over the complete inherited chain. The frozen compatibility lock, baseline, material catalogue, identity inputs and physical laws are unchanged.

| Protected owner | Previously admitted LF SHA-256 | Production LF SHA-256 |
|---|---|---|
| `native/src/world.cpp` | `9cdc78a8f14122c68f1d0357d75bf9b40dcb62c9ca563b6f33de2f5a0ddbda10` | `4f4cd03f8720d31b6c1dd7f989632664df7acb5e3c61acfebb87becc5441df97` |
| `native/src/world_pressure.inc` | `70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` | `1cb8628740938f4785cfbf41b184463dfab9c4cdba1a35a632664bdb0ea6d485` |

## Reviewed semantics

`world.cpp` combines Wave mask-local row coverage, exact parallel 8-bit epoch clearing, conservative scheduled-wake lower bounds, exact resident map-order caching and synchronous address-ordered chunk release. `world_pressure.inc` reconstructs the nonserialized wake summary after restoring authoritative block deadlines.

The principal reviewed the integrated source against both independent native lanes and the frozen research specifications. All activation and deadline paths remain owner-owned or merge under the existing worker barrier. The resident cache invalidates on insertion, reserve/rehash and clear. Destruction retains synchronous completion and an allocation-failure fallback. The pool dispatch contract retires borrowed contexts before returning.

Production refinements reserve resident-order capacity during admission, include derived storage in memory estimates, preserve the conservative body-mask fallback and add compile-time diagnostics. No PF2/ST1/H2/PF1/W5 changes are included. No #800 or #797 source is absorbed.

## Qualification boundary

This record authenticates reviewed source history; it does not substitute for production qualification. Candidate, combined, sanitizer, target-OS, runtime and owner acceptance results are recorded separately in the [convergence ledger](README.md). At this checkpoint those combined gates are pending. Native and runtime changes remain Draft/HOLD. A future accepted merge must preserve this source commit through a merge commit; squashing or rebasing would invalidate the chain.
