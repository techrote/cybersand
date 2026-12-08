---
title: ADR-017 — Exact material-domain program construction
document-kind: decision
status: Current
canonical-for: [exact-material-domain-construction-decision]
scope: Experimental Draft/HOLD admission003 candidate; complete immutable material domains, narrow startup selection and independent qualification
keywords: [ANGLE, material domain, cold startup, immutable publication, shader construction, conservative fallback]
related-documents: [../systems/material-appearance-and-rendering.md, ../architecture/rendering-and-gameplay-bridges.md, ../reference/configuration-reference.md]
last-reviewed: 2026-12-08
---

# ADR-017 — Exact material-domain program construction

## Context

The original installed-world60, portable90 and graphical Mature1200 gates remain
binding. Pinned ANGLE program construction can include substantial CPU compiler
work. Removing source text alone proves neither a faster first returned world
nor faster steady rendering. Earlier arithmetic/helper-sharing experiments
remain rejected with their original numerical and timing outcomes.

On source `589d697e1eee4e516347e899aae0bae21e1d0843`, the original Windows Main
fixture returned its first requested world at 33.871 seconds with the all-five-
families-absent program and 59.523 seconds with the complete program. Both fixtures
completed 125 checks naturally. These separate hosted observations do not establish
paired hardware speedup, driver-cache coldness or portable/physical acceptance.
The same source's all-mask Windows Mature arm timed out at 1200.082 seconds;
ordinary Windows Mature completed naturally at 1164.954 seconds. The machines
used different Intel/AMD CPU families. The failure blocks admission even though
that comparison cannot establish specialization as its cause.

Source and raw artifacts are retained by [run 47965962769](https://github.com/techrote/cybersand/actions/runs/47965962769).
Its failed real aggregate remains authoritative for that scoped attempt.

## Decision

Use an exact native value scanner over both complete immutable R8/RG8 uploaded
planes. Include Empty for existing boundary and Water projection semantics.
Only the canonical shader digest and its five explicit material-ID dispatch
intervals may be transformed. Replace an absent family's complete function body;
retain every other expression, call argument, live LUT arm, effect and precision
stage. No global shader-text cache or mutable asynchronous Image is introduced.

The default candidate selects only mask 31: all five families absent from both
current and previous history. Exact environment value `0` selects the complete original
program; exact `1` enables the broader proved-mask investigation. Unknown nonempty
values, unsupported publication modes, custom resources, edited source, foreign
callbacks and exhausted capacities conservatively retain the complete program.
Introducing any optional family under default policy restores that program
before drawing; its compilation remains inside actual readiness measurements.

The main-thread certificate owns two texture records and revokes a bound variant
before an upload changes bytes. It checks actual current/previous sampler,
drawable, extent, filter, source and callback custody. It retains private Image
payload ownership through submission. The native helper retains no World,
Godot object, mutable pointer or worker authority. Proof capacity remains
4,194,304 pixels / 8,388,608 bytes per plane; derived storage remains four source
identities with at most 31 variants each. Existing presentation and 32,768 rectangle
caps remain unchanged.

## Consequences and qualification

Shader provenance identifies the bounded-crossfade rendering contract separately
from the actual specialization, absent-family bits and complete program hash.
All original material, numerical, sampling, history, Main, launcher, Mature,
native/sanitizer/scientific, application and publication gates remain required.
The additional 31-mask population supplements the original controls.

Post-cold diagnostics may inspect only their own naturally terminated process's
sealed cache and observed compiler. Separate D3DCompile/device/shader timings
are not internal engine timings or cold readiness credit. Whole-DXBC equality
is required before attributing a recreated pixel program. Shader size and
instruction counts remain descriptive evidence.

This decision is implemented under **Experimental / Draft / HOLD**. Reversal
uses explicit `0` and the complete original shader without removing any material,
control or effect. Fresh combined-source execution and physical owner acceptance
are prerequisites for promotion or merge.
