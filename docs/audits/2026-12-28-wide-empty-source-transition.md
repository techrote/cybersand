---
status: Current
authority: Historical
scope: Material District render-copy source review
---

# Wide render snapshots after erasure

The [building envelope checkpoint](2026-12-27-envelope-source-transition.md)
at `8fe9a4352f845cd14d6c2d896694defacb753c61` admitted 318 slots.
The [erase correction](https://github.com/techrote/cybersand/commit/ca5de8f8325ef639f75c55eed85d3c29fc600eb7)
changes one input in that protected catalogue inventory. The original
checkpoint still authenticates the original bytes. The working tree must
match the later reviewed bytes for this file.

| Protected input | Envelope LF SHA-256 | Erase correction LF SHA-256 |
| --- | --- | --- |
| `native/src/world.cpp` | `e8364ed467e7c740b85ce1f47f5f3fafcdc50f06e26a7269b7b17a16b4dfab73` | `2bae653b2b6322513981301fcd8208fa4a06ed554e2edb94214a71b6a680da9c` |

Reviewing both copy loops shows that only the fourth byte of wide Empty
pixels changes. Full and dirty copies now agree with the zero-filled sparse
path even when another cell keeps the chunk resident. Nonempty pixels retain
255. The companion overlay in `native/src/world_ballistic.inc` explicitly sets
that byte to 255 when it projects Water onto Empty. Its LF SHA-256 changes
from `cf596ab3ca48f41fe175b5e24dd06547ba5e8add6b489f8e0ea1d06c06c56ed7`
to `c72233f21639c172b4009670f9be945a547d04203226a3fa73353822a54f7811`.

Neither edit changes the low or high ID byte, condition, finish plane,
two-channel refusal for wide IDs, eight-byte cell, catalogue, rules or
simulation. [The independent render-copy reference](../../native/tests/render_copy_reference.hpp)
checks snapshot bytes separately. This record establishes the source
transition only. It makes no runtime or performance claim.
