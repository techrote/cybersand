---
title: Explicit full-history shader compilation boundary
status: Current
document-kind: audit
scope: Ordinary P5 shader and explicit experimental transport program; source and headless component checks only
canonical-for: []
last-reviewed: 2026-12-07
related-documents: [../../systems/material-appearance-and-rendering.md, ../../operations/testing-validation-and-replay.md, ../../reference/configuration-reference.md, ../../reference/status-and-roadmap.md, README.md]
---

# Explicit full-history shader compilation boundary

**Corrective candidate / Experimental / Draft/HOLD.** This isolated work starts
at `3c8bbff328f6e41e46941a01f3a06eca85e4af7f`, tree
`2b26981daeab08b5976a183c7a85c3ea6ba1e553`, on
`codex/admission-003-history-shader-contract`. The sparse worktree is
`C:/cybersand-admission-003/history-shader-contract`. The owner checkout, root
integration, sealed evaluator and previous evidence seals are untouched.

The unchanged original joined-source Main witness submitted generation 2 at
8.117 seconds and returned it at 84.101 seconds: a 75.984-second interval. It
failed its literal 60-second readiness predicate, naturally exiting at 100.100
seconds within the separate 600-second outer watchdog. Original 90-second
portable CMD gates remain separate. The whole interval is not attributed to
compilation. A separate own-process compiler call reproduced its exact pixel
DXBC in 69.2669023 seconds; that is supplemental API evidence, not Main or
portable qualification.

## Compilation and ownership contract

Ordinary compilation excludes side uniforms, half-float transport, alpha
limbs and side-resolution branches. Its fragment is the exact frozen P5 body
from `8a1c235842dc52fdd2929f631d81820d4d37348d`. The explicit
`CYBER_FULL_HISTORY_TRANSPORT` branch retains the exact `3c8bbff32` fragment.
This change adds no noise/material arithmetic rewrite, reduced effect, engine,
native, Rapier, driver or global setting change.

The selector shares one Shader per source and contract, rejecting code or
source-metadata mutations. Ordinary ANGLE keeps its bounded-crossfade prefix;
explicit full-history selection adds the transport prefix. Native OpenGL
returns its original source resource for either contract. Default helper
updates neither create nor parse the experimental Shader. Main's existing
exact `CYBERSAND_PALETTE_FULL_HISTORY=1` opt-in remains unchanged.

Final/cache materials share the selected resource; active side materials must
also share it. `side_shader_shared` reports that additional invariant.
Retirement inspects the actual uniform ABI independently of current canonical
admission or literal prefix, and clears the old ABI before shader replacement.
Ordinary retirement adds no unknown side fields. Edited caller sources are
preserved across contract changes rather than silently replaced with the
global source. Common scalar/texture parameters survive the replacement.
One bounded cached ABI inspection slot avoids reflection allocations on stable
ordinary updates; changes to resource identity or code invalidate that slot.

Only the three new experimental full-history probe setups change selection.
Their readers bind exact transport hashes/kind and actual side sharing. Frozen
Q shader/helper/adaptation, full 106 rows, first/steady/adverse/HDR predicates,
numeric limits, endpoint/grid/physical paths, natural ABBA/samples and all
watchdogs remain. Original P5 prepass, sampling, viewport-history and original
31 source-guard meanings are unchanged; the later three guards also remain.

## Reproduction and evidence limits

External evidence is under
`C:/cybersand-admission-003/evidence/history-shader-contract`. Receipts retain
actual input/log/engine hashes, commands, isolated APPDATA/LOCALAPPDATA/TMP/TEMP
and UTC process intervals. The minimal headless project has no native extension
or application World. The existing Godot 4.7 console SHA-256 is
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.

The first staging attempt omitted unchanged execution-policy JSON. Its 34
assertions passed but it emitted a policy context error; the attempt remains.
New complete-policy runs resolve that staging error. Review then added source,
variant, metadata, macro-header and downgrade retirement regressions. Component
results are recorded with their actual source delta, not as application gates.
The first metadata adversarial attempt hit its 60-second component wrapper:
Godot rejected a Variant integer-versus-Shader comparison and logged an absent
metadata lookup. That failed attempt and its profile log remain. The corrected
typed/has-metadata guard passes the same adverse population.

Final reviewed source, UTC 01:49:56.349208–01:50:01.177296: import, original
34-assertion source guard, existing 12-check contract guard and new 139-check
variant guard all exit zero without errors. The new guard checks actual
uniform lists, edits, both caches' metadata retarget/removal/wrong-type paths,
direct malformed requests, refusal, pre-swap retirement and common parameters.
`headless-reviewed-typed/execution.json` binds every command/input/log hash.
Shader LF SHA-256 is
`7dafec1f96e39a7bf7a47555c1cf6f9523bfb5655f73a78dea079065b5faf94f`.
`source-preservation-proof.json` independently hashes the exact P5 ordinary
fragment and 3c8 experimental fragment, plus the unchanged original probes.

Seven Python adversarial reader tests pass using synthetic receipts and a
mocked HDR-control predicate. They confer no rendering/scientific execution:

```powershell
python -X utf8 -B -m unittest discover -s tools/ci -p test_full_history_variant_readers.py
```

Short headless component checks overlap an agreed separate original mature
headless population (start UTC 01:34:16.341752); exact overlap intervals remain
in receipts. No startup/performance timing or causal claim uses those runs.
Actual ordinary/opt-in Main, native OpenGL, all original pixels and full106,
portable short/spaced paths, literal 60/90-second startup gates and fresh
final-source application/provenance qualification remain required. The original
1,200-second mature watchdog and 32,768 rectangle cap remain. This source
record authorizes no experimental production promotion or disposition change.

Documentation, M11 and repository checks were attempted in this deliberately
sparse worktree and fail on unmaterialized historical JSON/image/LFS targets;
no such targets were fabricated or expanded to force a pass. Full checks must
run after reviewed integration in the existing complete worktree. The frozen
33-question lexical retrieval run yields 19/33 canonical hit@1, 31/33 hit@5,
MRR@5 0.7298; the separate two contract questions yield 1/2, 2/2 and 0.6667.
Canonical facts were reviewed in their owning sections; lexical ranks are not
answer or runtime qualification.
