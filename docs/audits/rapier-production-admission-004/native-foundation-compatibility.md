# Frozen native-foundation compatibility rehearsal

This is an isolated compiled Linux experiment. It does not merge #878 into the
production branch, publish a new runtime, qualify Windows, or clear the native
programme's independently retained Wave spill diagnostic timeout.

## Source and build custody

The native donor is `ac0c0da661f56ed017243e214742b74e287bd3d5` from #878.
Its native sources and the selected production physics sources were integrated
in the isolated `rehearsal/rapier-native-admission-004` history. The actual native
build source is `6c332b798e8d09e2f43150aa533e9a88d2ac4983`, tree
`730bd477c383c03e3016601650344138d6decc95`. Native source integration was clean.
The nine initial conflicts concerned documentation, existing runtime pointers,
the MSVC wrapper and a native test allocation spelling. The wrapper retains
both programmes' existing checks; stale pointers were deliberately not published.

The diagnostic library SHA-256 is
`3856d1d7e561731df65739d748a333cf7feedf2db1bba8fc3f13638e521039bf`
(5,592,928 bytes). This local build uses GCC 14.2 / GNU ld 2.44 through the
existing explicit diagnostic toolchain-drift option. It does **not** satisfy
the production GCC 13.3 / ld 2.42 build contract. The pinned godot-cpp source
is `101ae38034304346a46ea9ea84ae156d3e860496`; its actual static library SHA-256
is `007a8e0048aca9b1680390e12f7fa0c34e1ee96ae6baf512526cad55910e486a`.

The selected Rapier library remains the original qualified `ec375537` Linux
build, SHA-256 `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
Godot is the pinned `4.7.stable.official.5b4e0cb0f`, executable SHA-256
`f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75`.
The actual harness verifies every native compiled input and build-tool input
against the original build source before permitting later application-only
corrections. It never invents a release manifest for this diagnostic library.

## Actual execution and discovered correction

The original frozen union ran 23 processes. Twenty-two passed. The prepared
admission diagnostic completed its own 212 assertions, but emitted 514 engine
body-leak diagnostics, so the strict executor correctly failed that process.
The defect was in production reference/trial retirement: those prepared owners
have no owned-session object, so the base close path skipped their overridden
bridge cleanup and freed their private World first.

The core correction now retires every prepared owner through its existing
polymorphic close contract, preserves `RetirementCustody` until the bridge is
actually retired, and retains that custody on ordinary and early-refusal Main
paths. Repeated preparation resets the existing readiness counters. No new
stepper, native material mutation, or extra physical advancement is introduced.
The dedicated original-source control fails four expected assertions; the
expanded corrected core fixture passes 112 checks and was independently replayed.

The corrected isolated application source is
`ab6d0045a2c89608f49f3ba321658019d1747470`, tree
`3d0fcb0f9034edc60e56ca533cbe629aeb45a1bc`. Its **26/26 actual processes pass**,
with natural zero exits, zero captured engine diagnostics, and unchanged
immutable project files. This includes import, both Workbench routes, both
native replacement routes, exact consumed-origin identity, native geometry and
mass properties, coherent roster admission, prepared World ownership/capacity,
the native prepared host, consumer wrench and unsupported-boundary witnesses,
reference/trial retirement and continued native trial progression.

The same native union also compiled and executed its complete source-derived
normal native suite: **197/197 tests pass**. Its fingerprint oracle compared
43,592 actual production hashes without a difference. Render-copy checks retain
153,284 assertions over 8,338,180 bytes. These tests are distinct from hosted
sanitizer, MSVC, graphical, and physical-owner qualification.

## Integration boundary

Prepared World admission, native epoch and occupancy handling, material-effect
ordering, actual owned mechanics, replacement, and detached completed
observations are compatible in the executed Linux union. The raw logs and
receipts retain the initial failed union as well as the corrected successor.
The reproducible harness and exact local history are retained with that evidence.

Select the core retirement correction before a cumulative native/physics merge.
Rebuild the merged runtime using the production toolchains, then repeat the
complete native and application gates on both platforms. A clean textual
integration and this successful diagnostic execution do not grant production
runtime identity or physical acceptance to the union.
