# MAINLINE-CONVERGENCE-002: reviewed native source union

Programme [#838](https://github.com/techrote/cybersand/issues/838), principal
[Draft PR #878](https://github.com/techrote/cybersand/pull/878). This record
authenticates the initial cumulative source; it does not grant runtime,
performance, package, merge, or physical owner acceptance.

## Source custody

Reviewed source commit: `40df42bf1159aad9da480195b61028597c60f153`.
Its exact tree is `fc9d3043c7424f7cdd9ed8dc4f0f0440152a7fc1`.
Accepted main `7b991938a2b66e3d82e062873eac654eada02282`, native donor
`dcb3d450e14232cea143ff8b2227b9e9f2792c05` (#815), and admission donor
`485cb89e7e50bdddb7681abfc6b271ed430cfc84` (#800) are all retained ancestors.
The first normal merge is `71cda0c564688c5eb7435678f1e55abedc8a1825`;
the reviewed source is its normal two-parent merge with #800.

GitHub command-line write credentials were unavailable. The connected GitHub
app published the same reviewed trees as multi-parent Git commits. Both tree
hashes were independently compared before creating the branch. The local
intake commits `c63fc1bbaedbc37d076f926e9f6b6854d3296a2a` and
`4a2a0c978469ac1dff45cf0b848047ed44cd963f` have identical trees to the first
and second published merges respectively. This is an identity mapping, not a
claim that the commit IDs are equal. See [source-custody.json](source-custody.json).

## Reviewed protected transitions

| Protected source | Previously admitted LF SHA-256 (#815) | Cumulative LF SHA-256 |
|---|---|---|
| `native/src/world.cpp` | `4f4cd03f8720d31b6c1dd7f989632664df7acb5e3c61acfebb87becc5441df97` | `c64f2cd9c5925d65ce38b0dad94abab55477743dc6975b3a1d05c690a9e3af3b` |
| `native/src/world_pressure.inc` | `1cb8628740938f4785cfbf41b184463dfab9c4cdba1a35a632664bdb0ea6d485` | `d1c7985bc310c2303afb5965939b209c91e3303524a957123d2bced9025f5c95` |

`native/src/world_quantity.inc` is exactly the previously reviewed #800 source,
LF SHA-256 `7c9fe1be85ae43d1be57b144ea631f0832f9bfbf23d2231dcc3e868c431eee97`,
from source `6fedc4f448fa4bd11c0ff5a3ba445af3d133c2ab`. Its existing transition
from `4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489`
and original review record remain active unchanged.

The compatibility checker requires one linear authenticated chain per protected
file. Concatenating the two donor forks would fail that contract. Following the
#838 preflight, the active chain follows #815, then these reviewed transitions.
All #800 World/pressure transition commits and original records remain intact
in the merged history. Their final hashes are
`ef6923075e79557dee0d070d75acf6ef2406b12a72c5d4a90152067d7974327a`
and `96a5a9b0de19509d0719dfc831131fb515835e0001852d57854ab1a95d022a85`.
The checker, frozen compatibility lock, catalogue identity inputs and ancestry
rules are unchanged. No unreviewed repinning or alternate checker is introduced.

## Engineering review

The principal and native specialist reviewed the cumulative World source against
both donor deltas. All #815 Wave v2, epoch clearing, activity summaries, resident
iteration and synchronous destruction changes remain. #800 adds read-only
stored-cell capture, representable hard-surface copy bounds and exact zero-run
FNV evaluation of the existing physical stream. Pressure restoration still
reconstructs #815's derived wake summary; hashing is templated over the existing
serial byte sink and the zero-run sink. Quantity and Wave-discharge helpers
accept both sinks without changing byte order or included fields.

The only textual merge conflict was the native-extension include block. Both
`worker_poll_wait.hpp` and `cybersand/hard_surface_rectangles.hpp` are retained.
The automatically merged native and application interfaces were reviewed rather
than replacing either donor wholesale. Accepted-main maintenance and artifact
custody remain inherited. Eight-byte cells, material laws and IDs, save schemas,
default solver/renderer/Structures settings and the rectangle bound are unchanged.

## Executed evidence and remaining gates

The independent native lane's optimized standalone witness passed 426 direct
World comparisons and 3,702 production physical/projection comparisons against
the serial per-byte oracle, with zero differences. It combines epoch rollovers,
read-only bulk capture, Wave masks and owner edits, and 1/4/12 workers. All 21
derived-state invariant cases passed with the oracle enabled. Twelve 800-tick
epoch traces (1/4/12 workers, dense/sparse/small/no-directory) were byte-identical.
Portable polling passed 2,000 joined lifetimes and all 23 injected Win32 controls.
The harness checkpoint is `23b5fdf3` over the identical initial native union;
compiler/input/binary records are retained by that lane.

The subsequent independent local full-suite run passed **197/197 native tests**
and **43,592 production fingerprint comparisons**, with zero differences.
It used the exact optimized O2/g1 native core and O0/g0 test translation
units to fit available compiler memory. The complete configuration, source
dependency and object identities, failures, and result digests are bound in
[native-local-qualification.json](native-local-qualification.json). The
standalone and full-suite oracle populations overlap and are not pooled.

These are local Linux diagnostic results. The complete differential corpus,
independent fallback/sanitizer builds, MSVC,
full target-OS application qualification, fresh runtime publication and the
portable evaluator remain separate required gates. Historical donor results
retain their original source and hardware scopes. Host-killed compiler attempts
are retained as infrastructure failures. Further native changes require their
own later reviewed transition and fresh applicable qualification. Draft/HOLD.
