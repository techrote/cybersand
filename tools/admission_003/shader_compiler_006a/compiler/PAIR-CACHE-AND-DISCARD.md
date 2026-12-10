# Actual complete-pair programs and continued work after discard

The first standalone draw-pair screen produced the expected original-O2
component bytecodes, but its fixture failed its draw-counter assertion and
stopped after one of five rows. Its cache records are useful for diagnosis;
they are not a qualified producer or startup/numerical result.

## Exact failed-cohort custody

[Run48582462885](https://github.com/techrote/cybersand/actions/runs/48582462885)
artifact16423890542 has archive SHA256
`a9981928c9776a04db4584c3428ae18c6b7346a6ed4dd58a649896f347ff2e34`.
The raw archive retains both fresh application profiles and all cache bytes.
The original decoder finds the baseline program and correctly refuses both
pair programs because their fragment-workaround triplets are nondefault.

| Actual program | HLSL SHA256 | Full pixel DXBC SHA256 | Instructions |
|---|---|---|---:|
| B | `8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342` | `fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f` |19386|
| Building | `24ba5a7abc11a5979dcdc81e54769f66f67a47fc882cd31cc0e57fce64dfe5ce` | `710b750d9f30a8ae047eac6e93642bc46ae61cf6269006cdd7015a02023f0929` |8028|
| Complement | `941a6c612e46c856e7ae28e09e2d0f15a5fea4ecadbfefae1183524eede8d5ab` | `50697885c3f33ea735d246afda4369ac41020d5d78c0320759177812b16a1bb6` |13132|

All three whole vertex bytecodes are the original
`6e09c9753e93431e47385d630d99b9b214816c4feb374ec9e44ebd1b6b3fe151`.
Both complete pair pixel bytecodes equal their corresponding direct specimens
from [run48572953392](https://github.com/techrote/cybersand/actions/runs/48572953392),
compiled with the original E37A module and flags49152/0. This full-byte identity
allows the already retained disassembly to describe the actual captured GPU
programs. It does not make their different HLSL inputs identical compiler work.

## The workaround metadata is a D3D9 flag

Pinned ANGLE `aaebda1c5a40c15340d7a01a935a7c5398443272` declares the three
fields in this exact order: `skipOptimization`, `useMaxOptimization`, and
`enableIEEEStrictness`. Both pair caches contain raw `[1, 0, 0]`; B contains
`[0, 0, 0]`. Conditional-discard rewriting sets the first field as a D3D9 compiler
workaround. The pinned D3D11 path starts with O2 and consults only the IEEE
field; it does not consult either of the first two fields. This metadata alone
therefore does not establish changed D3D11 flags, nor observe an API invocation.

The primary sources were fetched at the exact revision and their Git blob
identities independently recomputed:

| Primary source | Git blob |
|---|---|
| [ShaderD3D.h](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/libANGLE/renderer/d3d/ShaderD3D.h) |`c4bb1864a9e23462753bf3b651ca0c6685d0c185`|
| [ShaderD3D.cpp](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/libANGLE/renderer/d3d/ShaderD3D.cpp) |`67d573d7775e12e4b43d5335346faa018cd5399c`|
| [Renderer11.cpp](https://github.com/google/angle/blob/aaebda1c5a40c15340d7a01a935a7c5398443272/src/libANGLE/renderer/d3d/d3d11/Renderer11.cpp) |`9a1ba6f4a8eaa88e0996aae0ec527e98c9e55664`|

`pair_cache_diagnostic.py` is an additive standalone reader. It preserves all
original tail-layout, output, stage, container and capacity assertions. It
accepts only raw000 or the observed100 metadata, requiring agreement with the
exact translated conditional-discard marker. It records both raw bytes and
named fields, and never changes cached bytes. The original qualified parser
and producer seal remain unchanged. The standalone adapter pins both parser
sources before use and retains its own natural-zero-exit/closed-process-tree
requirements; it grants no Main/cold, actual-flags or numerical credit.

The local controls decoded all three real programs, verified byte-for-byte
equivalence to the original parser for B, retained the original refusals for
both pair programs, and rejected30 metadata/layout corruptions. Both independent
specialists reviewed the parser, primary field mapping and standalone hook.

## Disjoint output did not establish disjoint work

The actual building disassembly has a cache `discard_nz` at line195 and the
material-ownership discard at line398. The complement's ownership discard is
at line402. Immediately after each ownership discard, ordinary material-base
arithmetic proceeds; there is no ownership conditional or return surrounding
the expensive remaining body. These are positions in the retained original
O2 disassemblies, not guessed source-to-instruction mappings.

Microsoft's [SM4/5 discard instruction specification](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/discard--sm4---asm-)
states that discarded pixel outputs are suppressed while execution continues
to support derivative computation. Consequently, an early discard by itself
does not prove the expensive nonowner work is skipped. This is a concrete
mechanism consistent with the first adverse whole-graph timing, not a measured
allocation of its cost to individual instructions or driver behavior.

The first row's whole-graph force-draw/synchronize sample was297174us for B and
968237us for the pair. Those are one sample each in a failed fixture, not a
steady-state qualification. A corrected complete screen must retain the same
work and repeat this measurement. The next source representation should put
the literal remaining work behind an explicit ownership condition while
retaining discard suppression. The original implicit TEXTURE sample must
remain before that condition; authored arithmetic, histories, all components
and final blending still need the actual original rendering gates.

## Retained records

`006a-evidence/specialist1-failed-pair-programs/diagnostic.json` preserves the
original parser's two nondefault-workaround refusals.
`006a-evidence/specialist1-failed-pair-decoded/` retains the three complete
actual HLSL/template/vertex/pixel programs and raw-cache identities from the
additive reader. `006a-evidence/specialist1-pair-cache-controls.json` records
the three positive controls and30 adverse refusals. No receipt labels the
failed fixture as complete or qualified.
