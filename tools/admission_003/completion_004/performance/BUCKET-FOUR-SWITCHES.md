# Isolated four-ID grouping of the existing complete-shader switches

Disposition: Experimental / Draft / HOLD. This source-only candidate is disarmed. It has no actual compiler, original numerical, Main, Mature or physical acceptance credit.

The candidate starts from published P, commit `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. It contains none of the other experimental shader changes. It tests a narrower grouping of the same existing building-finish and material-flair switches used by the separately measured eight-ID candidate `ea6b6cd628beefeb8913d9821baa5c85a3822dba`.

## Shared labels remain one literal body

The ANGLE route adds an outer signed integer `selector / 4` dispatch. Each inner group normally has at most four literal case labels. The original building labels114 and119 share one body and cross quotient28/29. The transform unions those two outer labels:

```glsl
switch (id / 4) {
    // Other groups retain their own original cases.
    case 28:
    case 29: {
        switch (id) {
            // The unchanged original112..119 clauses appear here once,
            // including the original114/119 shared-label chain.
        }
        break;
    }
}
```

The unioned group therefore retains eight original labels in their original order. No shared body is copied, split, moved past another original clause or evaluated twice. Original84/85 and flair14/15 remain within their ordinary four-ID groups. The transformation explicitly rejects unexpected noncontiguous group ordering or another unreviewed cross-group chain.

Every selected case body, each original break target, the original no-op defaults and all pre/post arithmetic remain literal. The additional outer break exits only the selected outer group. An unknown selector reaches an identical default, whether its quotient selects a known group or not. Signed division by positive four is defined over every signed32 value, including INT32_MIN. No negative selector is converted to unsigned or shifted.

## Exact source boundary

Only the two existing large switches receive wrappers. The smaller building-cell preparation switch, all float expressions, helper calls, original loops, uniforms, both material histories, transforms, texture access, native source and published binaries are unchanged. No vertex function, varying, cache or production default is added.

All inserted tokens are inside the existing `CYBER_BOUNDED_CROSSFADE` conditional. Removing those exact blocks reconstructs the complete P shader byte for byte; the non-ANGLE path retains its original source. The newly inserted copies of the no-op default normalize whitespace only; their tokens are identical. The original final defaults and every original case body remain byte-identical. Wrappers start at the existing token boundary without leaving new whitespace-only lines. This corrects the optional whitespace warning observed at the isolated predecessor `aec1d5a4b81a114796d79eaeb93ca84d92e1e0e7`, without changing its shader tokens or altering the independently frozen eight-ID experiment. The five retained source registries change only to exact canonical, bounded, full-history and mask7 hashes.

`verify_bucket_four_switches.py` derives connected quotient groups from the original shared-label chains, retains every original case-body byte, reconstructs the full shader, checks the exact union28/29 exception and verifies all known cases plus representative signed32 boundaries. Its unknown-complement argument relies on the literal inner selector and defaults, with no changed scientific predicate or rendering tolerance.

## Required discrimination

The eight-ID candidate has an authenticated same-host complete-DXBC compiler reduction, but its original complete-shader Main still fails on the measured host. That evidence does not transfer to this source. The first useful discriminator for four-ID grouping is actual emitted HLSL/DXBC and balanced same-host compilation against both the proved eight-ID source and P. Original Main attribution and all applicable unchanged numerical populations remain necessary. More switches or shorter source do not establish a faster compiler or fragment path, and an increased instruction or ordinary-material cost must remain visible.

This source changes no watchdog, acceptance threshold, expected hash, authored workload, effect or default. It is not eligible for integration on source proof alone.
