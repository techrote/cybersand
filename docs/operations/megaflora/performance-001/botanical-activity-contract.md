---
title: Botanical activity, finite resources and exact frontier contract
status: Current
document-kind: guide
scope: Source-derived biological eligibility and reusable exact optimisation constraints
canonical-for: [megaflora-performance-botanical-activity-contract]
last-reviewed: 2026-12-02
related-documents: [README.md, botanical-kernel.md, frontier-eligibility-review.md, local-clipping.md]
---

# Botanical activity contract

The preserved biological law is a local, finite-resource computation. Mature
appearance alone is not enough to omit an invocation: support, visible hazards,
resource contacts and a newly available growth port can still change its
outcome. The adopted A1–A5 kernel reduces the cost of those decisions. The
separately reviewed native frontier remembers a proved no-op only until its
local inputs change.

This interpretation is bound to A5/B1 source
`85fcad8363c90688d9049eb90000575bf8e6ecbc` and the v3 frontier review at
`ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7`. The relevant laws are in
`native/src/world_megaflora.inc` and the `megaflora*.hpp` planners; the
[frontier review](frontier-eligibility-review.md) records the exact v3 source
hashes and invalidation proof. This guide does not alter those laws.

## What makes a location active

| Local condition | Work that remains meaningful | Change that can reactivate a no-op |
|---|---|---|
| Developing, funded skeleton with a valid port | Up to four ordered local proposals, paid growth and matching downstream relay | Target removal or differentiation, donor/receiver credit changes, support or environmental change |
| Non-root tissue with no credit and no adjacent usable donor | Support, hazards and any pending anchor establishment marker; no downstream growth or relay | Finite incoming relay, added NanoFeed/NutrientVein, eligible fungal substrate, support or hazard change |
| Terminal tissue proved to have no planner output | Complete visible hazard classification and directed support | Support mutation, visible Fire/chemical contact, or tissue-state replacement |
| Supported root with credit | Real root-outlet evaluation, receiver-owned uptake, bounded downstream/upstream transfers | Parent credit consumption, a new root outlet, soil/resource replacement or lost attachment |
| Unsupported root tip | A paid local attempt to reach terrain only while a real outlet and sufficient reserve exist; otherwise retirement | Nearby terrain/support changes; retirement itself changes adjacent inputs |
| Temporarily blocked growth port | Its ordered proposal may become valid after local erasure or replacement | Port contents, developmental state, tissue role or credit changes |
| Visible hot or chemical contact | Tick-dependent hazard decision and possibly an explicit activity wake without a write | This class is not certified by the frontier and continues literally |
| Aquatic displacement family, including MarshReed | Water displacement plus destination residency/storage admission | This class remains outside the frontier's present proof |

Terminal-plan classification is a projection of the existing planners, not a
new permanent cell state. It includes Dead/Dormant roles, the qualified woody
phase-three terminal cases, and non-colony terminal foliage. Colony foliage is
not generally terminal. Roots and anchors are not sent through this shortcut.
The property tests compare the projection with the original planners; future
planner changes must preserve or revise that proof.

The anchor's establishment marker records actual descendants without becoming
a new morphology heading. A child retains its directed Moore-neighbour parent.
Root descendants can support an established crown after replacing adjacent
soil, but an exhausted unsupported root tip cannot indefinitely sustain a
floating cycle. These distinctions explain why one unsuccessful proposal is
not sufficient evidence for permanent dormancy.

## Finite transport and repair

The existing state carrier keeps nutrient credit in the low byte and bounded
development in the high byte. The optimisations preserve both fields, tissue
roles, directed dependencies and proposal order. They add no persistent Cell
bytes and no organism graph. The frontier's separately accounted transient
resident-cell flags are reconstructable scheduling metadata, not biological
resource or persistence authority.

Receiver-owned uptake debits a real adjacent donor before credit is added.
NanoFeed, NutrientVein and eligible fungal timber remain distinct sources.
Ordinary finite-soil forest measurements contain no uptake from those three
classes; that observation did not justify removing their paths.

A successful growth commitment spends one source credit, plus any explicitly
transferred root bootstrap. Soil credit, carried credit during permitted tissue
differentiation, and matching developmental metadata remain part of the same
ordered commitment. Refused writes leave their credit with the donor. Relay
refills only matching empty downstream packets, with the original weight and
packet caps; roots preserve their eight-credit reserve and can refill a parent
only toward its existing 96-credit threshold. Coalescing transfers, changing
proposal order or treating a blocked receiver as an unlimited sink would
change the biological trajectory.

The [local clipping diagnostic](local-clipping.md) demonstrates the distinction:
one removed aerial stem cell is recolonised after one tick, with one net credit
spent after accounting for the 16 credits erased with the wound. Roots retain
their structure while legitimately redistributing credit. The
[registered broad cut](damage-response.md) is a different intervention with a
much larger structural response. Exact optimisation does not promise that
severely detached tissue survives, that every cut regrows, or that the original
8,192-tick rest deadline becomes biologically attainable.

## Three different kinds of reduced work

The measurements distinguish three layers:

1. **Biological work:** placement, tissue replacement, finite debit/credit,
   support retirement and actual movement. Exact candidate comparisons require
   the same physical trajectory and work outcomes.
2. **Repeated botanical computation:** tuple lookup, contact classification,
   eligibility, planning and no-op support/resource inspection. A1–A5 reduce
   its cost; a valid frontier hit omits a repeated kernel invocation.
3. **Native visitation and scheduling:** scanning active ownership regions,
   source admission, job coordination and epoch housekeeping. Frontier hits do
   not erase the original native visit or change commitment ownership. B1
   separately reduces redundant epoch clearing for already-normalised chunks.

The original full-scale development fixtures preserve 226,780,225 native visits
for the 512 × 512 forest and 8,614,610 for its fungal counterpart. A decrease in
kernel invocations therefore must not be reported as a decrease in those
native visit counts. A mature World can have zero biological visits while
suffering scheduler housekeeping latency; conversely, a developing forest can
perform many exact no-op kernel invocations while other cells legitimately
change. Phase timing and bounded observer counts are needed to separate them.

## Safe future extensions

A local no-op certificate can be reused by another material mechanism only
after its dependency set and side effects have been audited. The v3 proof
requires a deterministic local decision, no unrepresented temporal or global
input, no attempted write that could later be admitted, no unrecorded event or
wake, and complete mutation invalidation before a later eligible invocation.
Same-job writes, worker publication order, Wave updates, masks and restore are
all part of that requirement. Merely returning `false` is insufficient.

The retained conservative changed bounds deliberately invalidate more cells
than may have changed. Precise dirty-cell or dirty-row publication could reduce
recertification, but would add bookkeeping to mutation paths and must earn its
cost on both botanical and ordinary-material workloads. A cleared-slot count
includes already-zero bytes; it is not a count of live certificates lost or
biological wake events. No cache-miss or memory-bandwidth explanation follows
from these counters alone.

Crystalline growth or programmable matter may contain suitable local stable
subcases. Thermal diffusion, time-driven reactions and mechanical occupancy
have additional inputs that need their own proof. Reusing the reviewed native
seam is a potential extension of existing integration authorities; it is not
permission to add a universal event scheduler, permanent organism graph or
unqualified multirate biological model.
