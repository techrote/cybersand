# WEB-RENAISSANCE-001 palette source transition

**Draft/HOLD pending owner browser evaluation and explicit acceptance.** This
record authenticates one reviewed presentation-consumer change under the
owner's explicit WEB-RENAISSANCE-001 implementation mandate. It does not admit
a material identity change, alter the immutable compatibility lock, or grant
merge/visual/performance acceptance. The mission is tracked by PR #805, using
its GitHub issue identifier 805.

## Exact source custody

- Protected consumer: `godot/shaders/material_palette.gdshader`.
- Previously admitted LF SHA-256:
  `57053b4c0aab9b9c7a811c017e0df752bfd1388319d5f7dfd49ff65677330f36`.
- Reviewed new LF SHA-256:
  `cfa8158749e7ab5094dbff0d0f383d8533f0d3a410e4e45553a29d0b28bc2b9a`.
- Retained source commit:
  `c330268ef40e72b776c455f676b9e18a0d0c0e64`.
- Accepted main comparison:
  `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.

The compatibility checker still authenticates these bytes from retained Git
history and requires this committed record. Its frozen baseline and identity
inputs are unchanged. A merge must retain this source commit rather than
squashing away the authenticated history.

## Change and preserved desktop path

The source adds explicit `CYBER_EFFICIENT_PALETTE` preprocessing around
procedural building/material finishes and decorative empty-cell particles.
Efficient retains the existing catalogue/program colour calculation, condition
response, liquid coverage, immutable material sampling, contact relief,
camera/cell mapping and physical overlays. Glow is initially disabled by the
shared host and remains separately selectable. Detailed retains the accepted
source behavior and remains the desktop default.

The shared selector explicitly recognizes WebGL2 instead of relying on Godot's
reported `opengl3` driver name. Both Web choices use the already established
ANGLE bounded previous-side crossfade; no current material or simulation law
is replaced. The Web default is visibly Efficient, with Detailed available in
the same toolbar. This is an owner-visible platform design choice, not a claim
of identical visuals between the two quality settings.

`tools/web/verify_palette_source.py` compares active source tokens after the
shader's supported conditional preprocessing. Against accepted main it found:

| Retained Detailed path | Tokens before/after | Token sequence SHA-256 |
|---|---:|---|
| Native OpenGL | 31,375 / 31,375 | `7987426b74b5dbbff69c7971de9d4c7a3b9102893a3292981c8ac31d1e7a5de5` |
| ANGLE bounded crossfade | 31,378 / 31,378 | `47357fc7857ccb8ade65f4988c3a33e9a9a680b8f189ed551755b84d4dc7a4a9` |

Both token sequences are exactly equal. Unsupported preprocessing directives
fail closed in that verifier. This establishes source equivalence for the
Detailed paths; it is not a claim about compiler-generated binary identity,
framebuffer equality on every driver or owner acceptance.

## Independent review and execution

The independent native/runtime lane re-ran the token comparison and reviewed
the shader, selector and pacing changes. Its retained
[review receipt](palette-independent-review.json) found no blocking authority
or source-equivalence issue. In particular:

- Empty's Efficient-only early return skips `apply_volume_and_contact`
  calculations whose mutations all exclude material ID 0. Its catalogue and
  program colour is retained, and neighbour relief still runs afterward.
- The Efficient-only rigid-body rejection uses half-width plus half-height,
  with an extra world-cell margin. This conservatively contains every finite
  rotated rectangle; candidates inside that bound still run the unchanged
  exact rotated-box test.
- Browser pacing accepts only one, two or eight catch-up callbacks, requires
  the synchronous owner, preserves the native/Rapier fixed tick rate and
  restores the predecessor engine budget when Main exits.

The review found two small host issues, both corrected before this source
commit: the tooltip now says optional glow initially starts off, and an initial
Efficient scene remembers pre-ready effect preferences before disabling them.
The live shared Workbench control then passed **24 checks** with pinned Godot
4.7 and the accepted Linux native/Rapier runtimes. It verifies exact native
physical hash, immutable material texture/revision, catalogue/program bytes,
first Detailed preference restoration, invalid-choice refusal, fixed tick rate
and owner retirement. The palette source/compile-bounds control passed **31
checks**; that headless result does not substitute for graphical execution.

Actual Firefox compatibility execution of the current Efficient shader is
retained in the [persistent-area browser record](browser-storage.md): ordinary
rendering, painting, native play, travel and exact fresh-VM restore passed.
Earlier source-bound Detailed/Efficient and pacing measurements remain separate
intermediate evidence. Final committed-source Firefox/Chromium qualification
and the owner's physical browser evaluation remain required.

## Reproduction

```sh
python3 tools/web/verify_palette_source.py \
  --baseline 2e8d81dd9510657e537e52a6e9e493e9576bf89c
godot --headless --path godot --script res://tests/test_palette_shader_compile_bounds.gd
godot --headless --path godot --script res://tests/test_material_presentation_quality.gd
python3 tools/material_catalogue/compatibility.py --check
```

Use the pinned engine and source-matched native runtimes for the Godot controls.
The last command authenticates the committed transition and refuses subsequent
unregistered source drift; no automatic accept/refresh path was introduced.
