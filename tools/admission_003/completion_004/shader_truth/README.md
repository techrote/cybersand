# Actual Godot predicate translation witness

This additive diagnostic renders the exact two predicate bodies from three frozen
sources: original P (`4ef3b80a`), the failed oversized-literal candidate
(`ed6f59f6`), and its isolated split-half correction (`a7aca74f`). Full commit,
tree and canonical shader hashes are fixed in the observer. Only function names
change to let all three bodies execute in one actual Godot shader.

The observer requires the original pinned official Godot 4.7 Windows archive and
the actual Compatibility / ANGLE renderer. It does not execute CyberSand, load a
native runtime, substitute an original fixture, or award startup, performance or
physical owner acceptance. All existing numerical populations remain required.

The 992 signed 32-bit inputs include every byte material ID, negative values,
word boundaries, and both signed extremes. Raw RGBA8 bytes transport the input;
eleven output bit-plane rows independently reconstruct all 32 bits of every
actual GPU input. Two rows return the two predicates for all three sources.
Two further rows expose each candidate's actual translated low solid word,
using the exact dynamic mask expression from its source. Output channels are
literal boolean zero/one with opaque alpha; there is no numerical tolerance.

The expected diagnostic result is exact baseline/corrected truth for all 1,984
predicate evaluations per source, plus the failed candidate's six observed solid
misclassifications at IDs 1, 7, 9, 13, 28 and 29. The failed candidate must expose
`0x80000000`; the corrected candidate must expose `0xb0002282`. A missing
negative witness, corrupted input transport, changed source or changed capture
fails the diagnostic. Failed candidate outputs remain failures of that candidate.

The source proof and extracted desktop-GLSL component proof previously performed
on `ed6f59f6` did not include Godot's literal conversion. They do not establish
Godot equivalence. The retained actual Godot CPU parser witness and emitted
ANGLE HLSL independently locate the narrowing of unsuffixed `0xb0002282` before
the outer `uint` conversion. This diagnostic executes the exact functions after
that translation on the actual renderer.

Preparation and local reader controls:

```sh
python -B tools/admission_003/completion_004/shader_truth/predicate_truth.py prepare --output /absolute/fresh-project
python -B -m unittest discover -s tools/admission_003/completion_004/shader_truth -p 'test_*.py' -v
```

Actual Windows execution:

```powershell
python -B tools/admission_003/completion_004/shader_truth/predicate_truth.py run --observer-source <exact-observer-commit> --godot-archive C:\absolute\Godot_v4.7-stable_win64.exe.zip --output C:\absolute\fresh-evidence
```

The standalone diagnostic has a 180-second process boundary. This does not
change any original application deadline. All seven profile variables receive
separate fresh directories. A fresh profile does not establish cold driver or
GPU caches. The receipt retains source bodies and hashes, generated shader and
input bytes, engine identities, command, raw log, actual renderer identity,
raw readback and PNG, negative witness, source checks before/after, and hashes.
The two unchanged official engine executables are authenticated in the receipt
and excluded from the hosted evidence artifact to avoid duplicate large files.
