# Reviewed World source transition: hard-surface bit-copy boundaries

Draft PR #800 (WB800-03), source `0b374c087e3b59d6dcba0d0ad901bc5a7c43b6ff`. This
record admits only the protected `native/src/world.cpp` source transition. It is not
runtime qualification, CI custody or merge acceptance.

- From LF SHA-256: `95d0409161d854aa11d6f1620645ae702ba379d1c76a72563f1a0f70239fc71c`.
- To LF SHA-256: `ff834290732d8c83dafd35a35dc3b865e43e820ad377834bb9a740b8a1892972`.

## Change

Only `World::copy_hard_surface_bits` changes:

1. **Validation, before any destination word is written:**
   - The non-positive and non-multiple-of-64 refusal is retained.
   - The last included x and y coordinates must be representable (`std::overflow_error`).
     The exclusive endpoint need not be, matching `copy_material_cells` and
     `copy_render_cells`.
   - The word count and height must be exact `size_t` values (`std::length_error`).
   - Their product must fit the destination (`std::invalid_argument`).
2. **Traversal:** it is bounded by an offset from the region origin instead of a
   computed `end_x`. Row coordinates are `region.y + row` within the validated range.

The bit position, the per-chunk run structure and the hard-surface table are unchanged.
Current callers pass Workbench extents (at most 2048, multiples of 64, origin 0) and
see identical output. The tile-exact, worker-parity, projection-equality and
collider-rectangle tests still pass. No movement, chemistry, thermal, scheduling,
Water, quantity, hash or material-identity behavior changes.

## Defects demonstrated against the pre-fix source (`95d04091…`)

| Build | Result |
|---|---|
| 32-bit i686 Windows, new boundary test | Terminates with `0xC0000094` (STATUS_INTEGER_DIVIDE_BY_ZERO): the 2^32 word count truncates to 0 and is then used as a divisor |
| 64-bit AddressSanitizer/UBSan, new boundary test | `runtime error: signed integer overflow: 9223372036854775745 + 64 cannot be represented in type 'long int'` (the old exclusive `end_x`) |

## Qualification of the corrected source

| Build | Result |
|---|---|
| Linux g++ | 195 tests passed |
| AddressSanitizer/UBSan | hard-surface and stored-cell groups clean |
| 32-bit i686 Windows (PE32 under WoW64) | 195 tests passed |

The new test, `Hard-surface bits respect host and coordinate boundaries`, covers:

- Negative coordinates and cross-chunk traversal, checked against per-cell reads.
- Zero, negative and non-multiple-of-64 dimensions.
- A word count of 2^32 and a height of 2^32 + 1.
- An undersized destination and an overflowing product.
- Last included x and y one past `INT64_MAX`.
- Maximal and minimal representable regions whose exclusive end is unrepresentable.
- An exact-capacity region crossing zero.

Every refusal is checked to leave a sentinel destination untouched.

## Bit-index narrowing correction (WB800-03B)

Source `6ed7bad0465037c3f8db92e90fa6557bc34f24f7` changes one expression in
`World::copy_hard_surface_bits`. The bit offset `processed + offset` was narrowed to
`size_t` before dividing by 64. A 32-bit host could therefore accept a valid word count
(below 2^32 words) and still place a bit at or beyond offset 2^32 in the wrong word. The
word and bit now come from `cybersand::bit_rows::position`, computed in 64-bit
arithmetic. Only the word index, which is below the validated `size_t` word count, is
narrowed. Bit order and output are unchanged.

- From LF SHA-256: `ff834290732d8c83dafd35a35dc3b865e43e820ad377834bb9a740b8a1892972`.
- To LF SHA-256: `d1652272d189640aa7af647a9bb2f521746a6f94edc4aec99616a36c68ce4dc3`.

The regression `Hard-surface bit positions stay exact beyond 2^32` drives the production
helper at offsets from 0 through 2^37 - 1, without a multi-gigabyte destination. On the
32-bit i686 Windows build it reports `32-bit size_t; original narrowed arithmetic wrong
for 7 of 15 offsets` (every offset at or beyond 2^32), and asserts that divergence.
Linux g++ (196), AddressSanitizer/UBSan and 32-bit Windows (196) all passed.

A bounded inspection of `copy_hard_surface_bits` and `copy_stored_cells` found no other
narrowing, overflow or indexing defect:
- Row products are bounded by the validated destination.
- Run offsets are below the validated width.
- Chunk-local indices are bounded by the chunk size.
- Coordinates derive from origin plus an offset no greater than the validated last
  included coordinate.
