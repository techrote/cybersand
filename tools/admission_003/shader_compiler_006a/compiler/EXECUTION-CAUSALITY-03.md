# Compact neighbour predicate: actual executable and diagnostic limits

The `neighbor_complement` preflight in
[run 48597037356](https://github.com/techrote/cybersand/actions/runs/48597037356)
used exact source `65414409617a8613ce717cefe33894cb672570c7`.
Provider artifact `16431769570` has ZIP SHA256
`8d66e306b2222ca6064608e53207c0d63ba3f925ce45011b7f4591f5259f92d2`.
Independent replay verified all 585 archive members and 43 committed source
inputs, plus original process/log/request/stage, HLSL, whole DXBC, disassembly
and per-chunk identities. The standalone preflight lives under the explicit
archive prefix `affected-pixels`; the entire archive population remains checked.

## The intended branch survives and the predicate becomes smaller

| Program | Complete HLSL SHA256 | Whole DXBC SHA256 | Instructions | Declared temporaries |
| --- | --- | --- | ---: | ---: |
| B | `8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342` | `fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f` | 19,386 | 25 |
| Complement | `69fce2249965e0783ceb6142a1aa98d887b8a2294c8236ef1986ea9a8c3f2340` | `0e8e8975668e2ca3d7aa169033b7df30921b65f4acace2618513d929963c0cad` | 19,346 | 25 |

The actual candidate eligibility span contains 17 instructions. The previous
union representation contained 57 over the corresponding span, including its
detail-dependent control. An actual `if_nz` still encloses the four neighbour
samples and their coordinate/decode expressions; its rejected path supplies
the already-proven zero vector. The actual program retains all 17 catalogue
switches and 124 case-label occurrences, all 1,200 `dp3` instructions, all 55
static explicit-LOD samples and the original implicit sample. Static sample
counts stay unchanged because the original gather remains available on its
eligible path; execution skips it only for the proven unused-ID classes.

The scalar-expression consumer proof remains separate from the executable
result: `neighbor_predicate.py` covers the complete signed-ID partition and
the original detail comparison, including NaN and infinity classes. The
actual HLSL retains that complement predicate and uses it consistently for
gather, volume/contact and relief eligibility.

## Fewer vector instructions do not mean fewer noise evaluations

The candidate contains 50 fewer `frc` instructions than B, but this is a
vector-packing difference. Counting every written component gives 4,214 `frc`
components in B, in the previous union candidate and in this complement.

| Program | One-component `frc` | Two-component | Three-component | Four-component | Written components |
| --- | ---: | ---: | ---: | ---: | ---: |
| B | 1,025 | 680 | 51 | 419 | 4,214 |
| Union | 982 | 675 | 70 | 418 | 4,214 |
| Complement | 930 | 720 | 56 | 419 | 4,214 |

This does not establish a noise/hash removal, physical register occupancy or a
rendering speedup. Actual dynamic branches, vector lowering and host execution
determine cost.

## Initial frame vectors do not establish useful performance improvement

The source-pinned original reader reported finite exact B/candidate/stable
frames in the four full-HD component scenes. Numerical replay belongs to the
independent qualification authority. Its untrimmed initial timing summaries
show these median changes:

| Original or explicitly named scene | Candidate median change |
| --- | ---: |
| Water | -0.22% |
| Catalogue Workbench component | +0.55% |
| Large botanical fixture | +1.32% |
| Explicit legacy Plant cell panel | -0.33% |

These are diagnostic values, not accepted FPS comparisons. The initial
producer performed texture `get_image()` inventory after warmup and before
the first timestamp. This both shortened observation zero and drained the
graphics queue: Water blocks begin around 1, 14 and 31 milliseconds before
the roughly 850-millisecond sustained workload appears. All samples remain
in the archive. No trimming, reconstruction or retroactive relabelling is
permitted. The corrected producer moves that inventory before the unchanged
24 warmup callbacks and requires the new post-draw boundary marker.

The observed adapter is Microsoft's software Basic Render Driver through
ANGLE. The pinned engine does not expose GPU timestamps on this route.
Component wall intervals therefore do not measure physical-GPU shader time,
active Main gameplay or ordinary Workbench UI performance. Neither the small
initial changes nor the smaller predicate justify production selection.

Independent custody receipt: `reviews/neighbor-complement-48597037356.json`,
SHA256 `72cd6c2f604c4f1c10e992dc419d8d65fee4de2510b7092f260580e1d636afa9`.
The repeatable reader is `review_execution_programs.py --prefix affected-pixels`.
