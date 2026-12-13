# Local clipping evidence

These are complete four-run observations from the original native source
`867b31fcb3bee9a7b092e74641e30053fe1bb27a` and exact frontier v3 source
`ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7`. Every candidate translation unit was
compiled with the cache and its every-hit literal-kernel oracle enabled.
The run is an exact semantic diagnostic, with no timing or scaling claim.

`report.json` records exact source trees, all native input hashes, compiler,
flags, binary identities, processes and outcome. `build-receipts` retains the
individual compilation and link receipts. The two `native-source-*.tar.gz`
archives retain every hashed native source/header byte, so reconstruction does
not depend on availability of an intermediate specialist Git commit. They do
not contain compiled executables. `apparatus.cpp` is identical in both builds;
the source driver and shared compilation helper are retained in `apparatus`.

`runs` contains every original response CSV and every losslessly compressed
physical/canonical snapshot. The inventories identify both compressed and
original bytes. All four runs match the original bytes independently reviewed
by Specialist C in `independent-review-all-workers.json`. The producer rebuilt
both sources completely after that earlier object-linked campaign; the verifier
checks that the fresh builds reproduced every independently reviewed byte.

The earlier unsuccessful terminal-foliage seam search remains under
`negative-terminal-seam-discovery`. It refused before mutation; the one-cell
aerial-stem clip is a separately defined positive diagnostic.

Run `python3 verify.py` from this directory, or invoke it by its complete path.
It checks source archives, apparatus identities, complete physical/canonical
bytes, all four source/worker comparisons, independent-review hashes, actual
removal and recolonisation, all root structures, finite credit, and the complete
4,096-tick response. It does not require a compiler or the original build paths.

For a native rerun from the repository, use
`tools/megaflora_performance/local_clipping.py` as documented in
[the diagnostic guide](../../local-clipping.md). When an intermediate Git
checkpoint is unavailable, extract the appropriate native source archive and
copy `apparatus.cpp` to `native/bench/megaflora_local_clipping.cpp`. The source
inventory and compiler commands in the receipt identify the complete inputs;
all four native core objects and the apparatus must use the same feature flags.
The candidate's two defines are `CYBERSAND_BOTANICAL_NOOP_CACHE` and
`CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE`; the original control uses neither.
