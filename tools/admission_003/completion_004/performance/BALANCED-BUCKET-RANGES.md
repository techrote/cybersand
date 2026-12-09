# Balanced outer range dispatch — isolated compiler experiment

Baseline application: `413b074f0af3f29bbb08e4787cfdaba2eabc9eff`, tree
`ef3f85bebea620c62587783e8d8e646441df3185` (candidate R).

This candidate replaces only the two outer eight-ID switch wrappers with
balanced signed integer range comparisons. Each original inner case, shared
label, floating-point operation, loop and default remains byte-for-byte present.
Removing the added preprocessor blocks reconstructs the complete original P
shader. Native OpenGL retains that original token stream. The five existing
source-identity registries are resealed for these exact shader bytes.

The two range trees partition every signed 32-bit selector into seven disjoint
intervals. Unknown and negative values reach an unchanged inner default. The
new selectors use only less-than comparisons, without arithmetic, division,
bit-mask narrowing, duplication of the shared 114/119 body, or new helper calls.
There are at most three outer comparisons before an original inner switch.

The purpose is to test whether the compiler handles these outer branches more
efficiently than the already measured eight-ID wrapper switches. Source proof
is not a performance result. This is distinct from converting structured-fill
if chains into switches, which has retained negative startup evidence.

Run the additive reconstruction and selector proof with:

```sh
python tools/admission_003/completion_004/performance/verify_bucket_range.py --output range-proof.json
```

Any actual Windows comparison must use the same pinned engine, genuine native
and Rapier runtimes, unchanged original imports, seven-variable fresh profiles,
and balanced baseline/candidate/candidate/baseline order. The independently
reviewed compiler-module observer correction may be present in both diagnostic
roots. It must not hold the producer alive, move required work out of the
original startup interval, or prewarm undisclosed caches. The full emitted DXBC
must be joined to each producer and reproduced by its separate compiler trial.

No original application, numerical, Main60, Mature, physical or admission pass
is claimed by this source record. Integration requires actual compiler and
original workload benefit, numerical qualification and independent review.
All failed and adverse observations must be retained.
