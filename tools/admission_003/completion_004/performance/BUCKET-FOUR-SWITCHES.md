# Isolated folded four-ID switch dispatch

Disposition: Experimental / Draft / HOLD. This source has no actual compiler, original numerical, Main, Mature or physical acceptance credit.

This bounded correction follows the published four-ID source `5b719d52c8993f1dbb0985f848314ef7618757f7`, tree `1f584a37b4e2a66b6aa4f4d6dce81073af7edf11`. Its whole shader still reconstructs published P, `4ef3b80abec9ffb29186467ba11258abb538ef3b`, tree `f22108570a1da921814793ddae503590a213b89d`. None of the other experimental shader changes is included.

## Actual compiler observation requiring this correction

Run48287683256 retained all four actual complete programs. Although the prior source shared one inner block between outer labels28 and29, actual FXC output contained two inner switches with the same original112–119 case population. Their token bodies were43,112 and42,972 bytes, not byte-identical. Pixel DXBC grew from589,072 to633,152 bytes and reported instructions from19,312 to20,858. The emitted program therefore did not preserve the source-level expectation of a single shared body.

That diagnostic run failed because the first P live-module observer returned `EnumProcessModulesEx failed (winerror 299)`. Its actual producer completed naturally and its program was extracted, but no corresponding API trial ran. The available C/C/P compile observations were66.1136347,57.8575494 and64.1463243 seconds. They do not establish balanced compiler improvement or superiority over the separately measured eight-ID source. The failure and every original result remain retained.

## Fold the selector before the outer switch

The building dispatch now uses exactly:

```glsl
int building_bucket = id / 4;
if (building_bucket == 29) building_bucket = 28;
switch (building_bucket) {
    // Other groups retain their original case bodies.
    case 28: {
        switch (id) {
            // The original112,113,114,119,115,116,117,118 clauses.
        }
        break;
    }
}
```

There is one outer label28 and no outer label29. The original114/119 shared-label chain and the entire original112–119 inner sequence remain byte-identical and occur once in source. The flair dispatch remains the same four-ID grouping, with no selector fold.

Signed integer division by positive four is defined for every signed32 value, including INT32_MIN. Quotient29 has exactly the four positive preimages116,117,118 and119. All four were already mapped to the shared original group; folding them to28 therefore changes no selected inner clause. Every other quotient is unchanged. A negative or unknown selector continues to reach an identical no-op default. No unsigned conversion, bit shift or arithmetic overflow is introduced.

## Preserved source boundary

All inserted tokens remain guarded by `CYBER_BOUNDED_CROSSFADE`. Removing the exact inserted blocks reconstructs the complete P shader byte for byte. Every original case body, original break target, original final default, float expression, loop, helper, texture operation, history path and body transform is unchanged. New copies of the no-op default only normalize whitespace. The five source registries contain only exact new canonical, bounded, full-history and mask7 hashes. Native source, published binaries, runtime provenance, production defaults, effects, workload and deadlines are unchanged.

`verify_bucket_four_switches.py` derives the original shared-label groups, verifies the one quotient fold and its exact preimage, checks all registered case bodies and representative signed32 boundaries, verifies the unknown-selector complement, and reconstructs the whole source. This proves source selection equivalence; it does not assert that FXC will stop duplicating the body.

## Required discrimination

The next compiler observer compares authentic eight-ID source and this folded four-ID source in8/C/C/8 order on one host, using unchanged original helpers and watchdogs. It must inspect actual emitted HLSL/DXBC, preserve every adverse observation and independently authenticate the compiler. Original numerical, Main, Mature and final-source application requirements remain separate. No adoption follows from shorter source, fewer expected joins or an incomplete compiler comparison.
