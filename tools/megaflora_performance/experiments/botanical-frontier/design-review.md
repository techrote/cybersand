# Botanical no-op certificate: proof boundary and costs

This is a narrowly scoped exact-computation experiment, based on the A5+B1
checkpoint `85fcad8363c90688d9049eb90000575bf8e6ecbc`. The existing activity
blocks, source admission, scan order, material state, random inputs and worker
ownership remain authoritative. A cache hit avoids a repeated Megaflora kernel
call; it does not remove that source from native visitation or put its activity
block to sleep. It cannot make an unchanged historical maturity precondition
become true at an earlier semantic tick.

## Why a certificate can be reused

A certificate is created only after the literal kernel returned unchanged and
attempted no cell write. The source must not participate in generic pair
reactions. Aquatic botanical planners, including Marsh Reed, are excluded because
their operation also depends on prepared destination storage. Visible hot,
Acid and ToxicSludge contacts are excluded because an unchanged result can
retain a later time-dependent opportunity.

For the remaining paths, Specialist A independently found the kernel inputs to
be the fixed source coordinate, immutable species traits and visible radius-one
material/state tuples. There is no biological tick-rate change. A write attempt
that was refused is deliberately not cached: available storage, admission or
other write conditions can later change without the same local tuple mutation.
Nutrient amounts, tissue roles, development, structural dependencies, conflict
ordering and finite resource accounting still use the literal existing kernel.

The enclosing source checks remain before cache lookup, including epoch and
transient-mask admission. The generic pending reaction wake after the kernel
cannot be required on a cache hit because pair-reaction sources are excluded.
Hot and chemical no-write keep-active paths cannot be cached. The verification
build reruns the original kernel on every hit and refuses a write, attempted
write or excluded neighborhood.

## Publication and invalidation

| Event | Required action |
| --- | --- |
| Earlier mutation in the same job | The current job's bounded mutation boxes veto an intersecting radius-one cache hit immediately. Waiting for the phase merge would be incorrect. |
| Mutation from another completed job | At the phase barrier, invalidate each touched mutation box expanded by one cell, including adjacent storage chunks. |
| Newly created certificates in a phase | Publish **all** affected source chunk summaries before processing **any** phase invalidation. Otherwise an earlier result could incorrectly skip a later result's newly populated chunk. |
| Direct painting, erase, state or temperature edit, serial motion, ballistic write | Existing neighborhood wake publication invalidates the same radius-one region. |
| Pressure updates | Direct wake or recorded job effects provide the same mutation witness. |
| Wave bulk commit | Explicit invalidation uses the complete changed bounds before the ordinary wake loop can stop early. |
| Transient mask replacement | Existing changed-cell neighborhood publication invalidates affected certificates. |
| Simulation coverage change | Clear all published certificate bytes and summaries at the coverage transition. |
| Fresh allocation or physical restoration | Start with zero certificate bytes; reconstructed biological state is authoritative. |
| World clear | Destroy resident caches and reset the World summary. |
| Effect-buffer overflow | V3 fails closed when pending mutation or activity publication has overflowed; the normal failed-World handling remains authoritative. |

Same-phase jobs retain the existing scheduler's non-overlapping source/read/write
ownership contract. They can write different bytes in the same storage chunk,
but never a shared packed word. Workers do not write the World/chunk summary
booleans or clear neighboring cache bytes. Only the coordinator performs shared
invalidation after the phase has completed. No new synchronization primitive,
global organism graph or unbounded dependency queue is introduced.

Bounding boxes intentionally invalidate or veto more than the exact changed
cells. This can reduce the optimization's benefit; it cannot establish a false
certificate. Summaries also remain conservatively true after all cached flora
has disappeared, until a coverage reset or World clear. A landscape that once
contained flora can consequently retain maintenance work after that flora is
removed. This is a measurable limitation, not a memory leak.

## Bounded storage and instrumentation

The prototype allocates one disposable byte for **every resident cell**, including
ordinary material and empty halo chunks. It is not a lazy botanical-only
allocation. The actual eight-byte `Cell` and physical snapshots are unchanged.
For 8,388,608 resident cells the flag arrays use 8 MiB; the scale configuration's
2,048 admitted chunks of 128 by 128 cells permits 32 MiB of flags. The latter is
the resident-cap envelope, not the authored visible-world area. Chunk vector
headers, summary booleans and per-job publication fields are additional.

Both current used-storage and maximum reservation estimates include the flag
capacity, including capacity for not-yet-resident chunks. Existing estimates
still exclude allocator internals, thread stacks and host presentation storage;
they must not be described as measured process RSS.

In the plain v3 GCC 14.2 build, the full fungal specimen has 18 resident chunks.
The measured internal estimate rises from 90,459,560 to 90,820,584 bytes: 294,912
flag bytes, 576 bytes of chunk-header growth, and 65,536 bytes across the 8,192
reserved job results. The maximum reservation estimate rises by 33,685,504 bytes,
including all 2,048 chunks' flag and header capacity. This arithmetic corresponds
to 32 added header bytes per chunk and 8 per reserved job under this compiler's
layout. It is distinct from persistent cell storage, which is unchanged.

V3 requires only an essential per-job `botanical_cache_created` boolean. Separate
`CYBERSAND_BOTANICAL_NOOP_CENSUS` counters compile out of normal cache-on execution.
Native `visited_cells` continues to count admitted source visits. Cache hits count
avoided literal kernels; botanical census `Visits` counts only literal kernel
entries. Invalidated slots counts array slots cleared, including already-zero
slots; it is not a count of biological changes, unique cells or wake events.
Counter and oracle builds are separate from performance acceptance binaries.

The optional v3 census recorded 6,058,258 cache hits in the complete 8,192-tick
fungal case and 131,258,437 hits in the complete 32,768-tick forest. Those are
70.33% and 57.88% of all native source visits, respectively; the denominator also
includes ordinary materials, so these are not percentages of botanical calls.
The forest created 89,023,679 certificates and cleared 255,338,698 array slots.
This quantifies substantial maintenance and repeated recertification alongside
the avoided kernel calls. A shared-host fungal ABBA observed 1.0894 times the
plain cache-on native time when the optional census was enabled. Instrumented
times are excluded from acceptance, and this single sequence is not a universal
overhead bound.

Packed bitsets were not selected for the first prototype: independent workers
can own different cells in one machine word, making unsynchronized read/modify/
write unsafe. Byte flags keep the ownership proof direct at a bounded memory
cost. Tile and hierarchical representations remain research choices that need
their maintenance costs measured before replacing this representation.

## Source and evidence custody

V1, v2 and v3 are separate experiments. V1's adverse ordinary heavy-growth
retention and v2's borderline ordinary-liquid sample remain visible. V2's
independent full oracle result must not be reassigned to v3. V3 source is
`ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7`; it moves attempted-write tracking into
a botanical-only wrapper, makes census optional and adds the overflow guard.
The feature is default off in each experimental checkpoint.

GCC 14.2 / C++20 / O2 produces a byte-identical default-off `world.o` for v2 and
v3 versus the exact A5+B1 control. The shared object SHA-256 is
`3931d23edee3f9e1c6c7d1a8080713ef6395572d8706d7886bbe817168436665`.
This is one compiler/configuration observation, not a claim about all compilers.

Specialists A and C independently audited v2's eligibility and publication
paths. A separately audited v3's 15 botanical write sites, essential publication
boolean and fail-closed guard without finding a new semantic concern. Exact
oracle comparisons, sanitizer execution, ordinary material retention and source-
bound application qualification remain independent requirements. Neither visual
similarity nor matching final population is sufficient acceptance evidence.

## Integration seam and remaining research

The cache depends on the existing mutation publication contract. A future native
writer that bypasses direct neighborhood wake or phased mutation records must
either publish its complete touched bounds or conservatively clear the cache.
The same obligation applies to future mechanical removal, root uprooting, new
thermal writes and alternative material state import. Current transient body
masks use the ordinary visibility-change publication path; no mechanical tree
model is introduced here.

Future biological planners that read outside radius one, use global resource
state or retain new temporal no-op opportunities cannot inherit this certificate
without a fresh eligibility proof. Keep the literal-on-hit oracle in that review
process. New material identities should remain uncached until their kernel's
eligibility has been assessed; `RuleKernel::Megaflora` alone is not a permanent
guarantee that all future species obey today's assumptions.

Shared-engine adoption belongs to #838/#839. The B1 epoch certificate composes
with a future parallel epoch clear by retaining the coordinator's conservative
selection before dispatch. Frontier mutation invalidation is a separate seam:
existing #815 scheduler and resident-order changes must receive fresh combined
publication, restore and worker-parity tests. No native donor is imported as a
competing integration authority.

The census points to two concrete research costs: conservative mutation boxes
clear more cells than actually changed, and certification repeats neighborhood
hazard classification after a literal no-op. More precise dirty masks or returning
an audited eligibility result from the biological kernel could reduce that work.
Either changes maintenance or kernel interfaces and needs fresh ordinary-material
retention and exact trajectory evidence. They are not claimed improvements in
this checkpoint.
