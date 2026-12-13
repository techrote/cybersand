# Graphics evidence scope addendum

This is a concise reconstruction of findings already committed locally in
5847b774b331610439fa7984c958a6bb388d801e and integrated locally by the parent as
35493550b before the workspace outage. It is not a byte-identical recovery of those
five files and does not replace the feature-decision matrix. The source review is
bound to cb372da107f94e37d151ad29543889fec035fc38, whose Godot subtree is
b6c50acd27c115ea18d8c56f998c42236b405fb6, identical to production 5d0cf68.
No fresh execution is claimed by this addendum.

## Conclusions that the current evidence supports

**Hardware-accelerated owner gameplay governs substantial graphical selection.**
Linux llvmpipe and hosted WARP/ANGLE results remain numerical correctness and
causal evidence. Substantial graphical features, original paths and experimental
alternatives remain recoverable. The primary candidate keeps 006A, exact upload,
emission reuse, compact RGBA and other optional graphical mechanisms OFF by
default. No permanent graphical exclusion follows from software renderer cost.

The cache-capacity mechanism depends on the effective Water presentation mode.
For the observed integer-origin 480×270 logical view, the paired cache in ordinary
mode 0 uses 968×274 = 265,232 texels and fits. Coverage/oriented modes 1/2 use
1,936×548 = 1,060,928 paired texels, above the unchanged 1,048,576 cap; compact
RGBA uses 968×548 = 530,464. Fractional phase, side limits and the ordinary display
admission heuristic remain relevant. This is not a universal mode-0 improvement
or a claim that every nominal 480×270 camera produces those exact dimensions.
The authentic published-B ordinary Water receipt records mode 0 and an active
968×274 cache: SHA256
aae694bd54722b59f62c99e6e9d21b88fa81bf13277553a066de6371db6b7b1b.

The initial small software component ablation compared base-finish direct
68.487 ms, full-effects direct 144.883 ms and full-effects cached 54.592 ms.
The simple-direct and full-cached arms do not hold caching constant; they cannot
establish that removing graphical features beats the cached full renderer.
The fixture used a 256×144 logical world, Water mode2, a 1920×1080 target and
96 callback intervals per arm, with no native simulation. Raw report SHA256:
f84f25e6efe3fb4bbd0b0d144fb6ee6a5510f9d376069cc08f4cc3a0bc577b02.

The 640×360 software timing change from 156.978 to 96.554 ms crosses a capacity
boundary: the original paired arm refuses caching and executes direct rendering,
while compact RGBA admits its cache. It is not a measurement of two active
cache layouts alone. The adverse p99 observation remains part of that evidence.
Raw report SHA256:
d788269127df5cf98bff62a94c041c1ae5945d579f121a1a2979d8861e162e7d.

Compact-cache and full-history numerical populations have different contracts.
All 33 compact cases happened to be exact in the recorded native-OpenGL software
run, including the additional capacity-boundary case. That boundary retains its
original quantization allowance; exactness is an observed result. The separate
48-case opaque full-history run at 960×540 passed its original tolerance bounds,
with nonzero RGB/code differences: maximum linear RGB 0.00390625, relative
RGB 0.00193050193050193, alpha 0 and RGBA8 code delta 1. First and steady frames
matched; compact RGBA refused the unsupported full-history transport and the
original paired transport ran. Do not describe those 48 cases as byte-exact or as
the two-case physical-resolution row-wrap supplement. Their raw log SHA256 is
281939d1ed665cadbd21d1b626c921346200991cd196c98680acbb997eda37f3.
The compact raw log SHA256 is
2b0c92c48f33982edb8c3d49555cc0808a4030670261d9e5768e3b9156c61acc.

The approximately122–138 ms upload-call observations came from the inherited
006B application source 02ee99eb882890301af2946c4566ab8b64e587eb, not from an
accepted-main/B/owner-GPU matched comparison. Its historical observer source was
60796d925e60df6277e57a572af7ef815262a221, hosted run 48589240923.
The measured backend-call portion included waits, scheduling and synchronous
notifications. It was not GPU execution time and does not establish that 006C
introduced the bottleneck. Original four 64-Step arms reported upload/backend
means 138.346703125/137.081375,130.3603125/129.133125,
121.899015625/120.6715625 and132.844203125/131.575421875 ms.

The donor 006C no-native presentation change 58.804→41.116 ms is a combined
presentation observation, not the isolated benefit of either reuse mechanism.
Retain its adverse active-scene evidence: botanical Step mean +8.55% and
median +17.44%; live-body mean block +4.67% and Step p99 +30.61%. The same-host
physical owner comparison is still required before choosing defaults.

## Default-OFF source review

In actual Main, disabled exact upload bypasses the standalone publication helper,
and disabled emission reuse bypasses its content/program proof work, target
reuse and return observer. The existing domain publisher guards exact byte
extraction, equality and retained peer content behind the explicit exact-upload
flag. Inherited image duplication, native domain classification, texture updates
and certificate callbacks remain existing B work. The standalone helper itself
can still extract image bytes if another caller directly invokes its disabled
publish method; Main's gate is therefore material to this conclusion.

OFF does retain additional scalar fields, empty arrays and one unconditional
domain comparison-start timestamp. Main also constructs material_publication_status
inside every accepted-upload cadence record before checking whether the optional
owner-gameplay recorder exists. The added exact-upload and emission helper status
methods create bounded small dictionaries there. That cost is not restricted to
external diagnostics. Its runtime cost has not been measured and is not described
as zero or substantial. The separate boundary diagnostic's OFF path references an
existing profile dictionary and retains dormant branches.

The scoped recommendation is to preserve existing default-OFF boundaries and
literal alternatives, then measure these bounded costs in a matched active
application before making another production change. No solver, physical-state,
completed-image or source-proof contract is weakened by this review.
