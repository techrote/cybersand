# Live one-way collision mutation

The selected addon updates one-way shape metadata without refreshing an already
installed collider's contact-modification hooks. Enabling a one-way flag after
body attachment therefore leaves an ordinary two-way collider. Disabling the
last one-way flag leaves a stale modification hook. This is separate from the
relative-translation CCD experiment.

The correction routes the server operation through a body-owned setter. It
updates metadata and recomputes contact-filter, modification and callback flags
for every live collider on that body. The existing filter computation preserves
collision exceptions and conveyor behavior. A body may have several shapes, so
one enabled one-way child still requires the hook on its colliders. Detached
bodies retain their authored metadata; normal attachment installs their hooks.
An out-of-range index remains a no-op. An area RID is not treated as a body.

The local selected runtime reproduces a blocked rear-face transit: a radius 5
circle starts at y=30 with velocity −120 toward a fixed rectangle of half-height 2.
A correctly authored one-way collider lets it reach y=−50 after 40 steps. Enabling
the flag late instead stops it at y=6.999726 with zero vertical velocity. The
corrected runtime follows the canonical authored one-way trajectory exactly.

## Source and qualification scope

The isolated source correction is
`2fd180082a4bfb7ab86c4979e1e0d853e4fd896d`; its local Linux library SHA-256 is
`ab8dc5d62a04ce4087c24290213107a068ceb413e3e9c29247e120a2703aff7d`.
The source build passes the unchanged cooperative-join and raw-core boundary
gates. The unchanged 162-observation backend boundary campaign also passes.
This identity is a local candidate, not a published production runtime.

The source-bound apparatus at
`730a259006fa43ce42a3a2dbfecf4f5f73efc314` completes four natural processes,
448 World lifetimes and 19,488 semantic steps. Every candidate process passes
112/112 observations; the selected control passes 64/112. All 64 preservation
trajectories per pair are exactly unchanged.

The 48 corrected observations per pair comprise 16 actual blocked rear-face
transits and 32 changes in hook coherence or contact timing. In particular,
late-disable must behave exactly like a collider that was always solid; retaining
the old stale-hook trajectory is not the intended contract. This does not mean
48 distinct collision-mechanics defects were found.

The fixture covers solid and authored one-way controls, late enable and disable,
repeated enable, enable/disable/enable sequences, enabling while a child is
disabled and then restoring it, both approach directions, mutation before motion
or after five approach steps, shared resources in two shape slots, sibling
isolation, free-motion controls and two complete lifetime cycles. It checks every
authored pose and velocity, explicit awake state, exact semantic-step counts,
finite state, kinetic-energy bounds, contact impulses, retirement and natural
process exit. The caller may supply an immutable historical source-built control;
the unchanged runtime verifier checks it in a private sparse source checkout.

Fresh Linux and Windows hosted execution of the additive workflow gate and
independent readback remain required before final source selection. The gate
does not change any existing CCD acceptance threshold or historical corpus.

## Invalid apparatus attempts retained

The first invocation supplied an incorrect expected build-source SHA and was
refused before execution. The next version assumed that disabling sleep also
immediately changed the addon's cached pre-step active flag. It was refused by
the authored-state check. Its successor explicitly issues the wake command.

The first numerical oracle imposed a 0.05 px all-frame penetration limit on an
ordinary discrete 2 px per step collision and required zero reported contacts
through a nonblocking one-way overlap. Unchanged positive controls disproved both
assumptions. The corrected oracle derives the overlap bound from one discrete
translation, requires zero physical impulse and unchanged free motion through
the one-way face, and requires exact agreement with canonical authored or solid
trajectories. Original refused reports and their raw observations remain retained.
No failed predecessor result has been relabeled as a pass.

## Owned process completion

The numerical campaign above originally established parent exit. Successor
`93e7b2fa0db2ab1de2a86c8564b989ebf6b21ed4` reruns the complete four-process
differential under the existing process owner. On Windows it assigns a suspended
child to a Job before allowing execution, including the console launcher's GUI
descendant; on Linux it uses a scoped subreaper. A timeout, forced descendant
retirement or uncertain teardown cannot pass. All four local successor trees
retired naturally, with unchanged numerical results.

Actual process controls at `47d6113200b920e15b96555c6c3a2ddba8f901c5` also pass:
a natural exit is accepted; a timed-out parent and its child are refused and
retired; a zero-exit parent leaving a child is refused and retired. An unrelated
sentinel remains alive throughout and is retired only by its own caller. These
controls run on both hosted desktop platforms before the numerical gate. The
local receipts are retained in `docs/audits/rapier-completion-003/one-way-owned-execution.tar.gz`,
with an adjacent complete hash manifest. The earlier parent-only campaign remains
separate evidence; it is not relabeled as full descendant-retirement proof.
