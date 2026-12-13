# WEB-RUNTIME-RESILIENCE-CLOSURE-002 — corrective checkpoint

Experimental / Draft / HOLD. No mainline merge or public deployment.

## Authority
- Frozen review parent: `76de0ad7593b8326c0b4d45f146f2a355fbdd18d` (PR #1011).
- Delivered predecessor application: `7120160bed54bf41e5716b2df268cd0517e1c162`.
- [Original campaign](https://github.com/techrote/cybersand/actions/runs/49094859725): Firefox Threaded second VM reported InternalError: out of memory during loadDylibs before requesting CyberSand's native side module.
- [Corrected transport retry](https://github.com/techrote/cybersand/actions/runs/49101742676): persistence passed; distinct contender stall before engine/native WASM or Worker requests, without captured OOM or HTTP failure.
- [Fresh producer](https://github.com/techrote/cybersand/actions/runs/49102707135) and [Chromium core](https://github.com/techrote/cybersand/actions/runs/49106494738) remain predecessor evidence. The predecessor runtime-capacity audit distinguishes measured payload and linear capacity from RSS and worker participation. No common cause is established.

## Corrective increment
The pinned Engine marker hosts a startup state machine and a 180-second wall-clock watchdog. Actual readiness requires the start promise, native registration and live launcher (or isolated Goblin) process frames. Resource Timing and exposed WASM linear capacity are observations, not peak-memory measurements. Failure cannot be reclassified by a late promise; the user must explicitly reload or close the failed document. The timer cannot execute in a completely blocked browser event loop, before this script is reached, or after browser termination.

Firefox Threaded alone uses immediate, origin/storage-partition Web Lock admission before startGame. This is a conservative experimental operational restriction, not a proved root-cause fix or the original simultaneous-VM pass. It also restricts distinct application profiles sharing that origin/partition. No browser-global exclusion. Before engine invocation, a safely acquired lease may be released; after invocation, document destruction releases the lease. F2/native profile ownership stays separate. Chromium and Compatibility retain existing multi-runtime semantics. No persistent storage, worker counts, native code, rendering, solver or Windows preview transport changes.

The existing v1 browser-shell asset schema and Windows preview code remain unchanged. The inline script is sealed by the HTML checksum and separately bound to a source digest in the build receipt; Python verifies that digest. Older retained packages remain readable.

## Qualification and support
Fresh candidate claims require actual source-bound browser execution. Prior passes do not qualify this candidate. Run clean startup/Workbench, ordinary persistence, backup, original contention predicate, separate Firefox refusal/transfer witness, forced initialization failure/watchdog and repeated starts. Isolated IDBFS remains Compatibility-only. A refusal is not a pass of the original simultaneous-VM test. Hardware acceleration and cross-origin persistence are not certified.

## Integration and rollback
Review the branch delta against frozen PR #1011 head, not against main alone. Preserve the Engine marker required by isolated Goblin generation. Other lanes own rendering/STRATA and functional parity/publication. No native interface change. Rebuild from exact merged source, rerun identity and lifecycle checks. Roll back by reverting this runtime delta on the integration branch and rebuilding; do not clear site data or overwrite an installed profile. Keep complete previous and candidate packages, manifests and portable backups separately.

## Hosted campaign
The dedicated workflow builds and seals both profiles from one source identity, then runs the original Workbench/persistence/backup/adversarial cases in Windows Firefox and Linux Chromium. The separately named runtime-resilience case uses the ordinary (non-web_test) launcher, observes actual engine admission and readiness, withholds an actual index.wasm response without changing the production watchdog duration, tests terminal-state stability and explicit reload. Firefox Threaded additionally tests same-origin refusal, incumbent frame progress, independent-context admission, transfer after closing the owner document and fresh independent-context readiness. Independent-context admission is not concurrent two-VM readiness. Original adversarial predicates are unchanged; Firefox Threaded refusal remains a distinct restriction, not an original pass. The Compatibility-only engine IDBFS invocation guard remains unchanged. The workflow records each case independently; negative outcomes remain failures.
