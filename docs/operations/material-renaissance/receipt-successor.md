# Current-source liquid receipt oracle

The Renaissance catalogue adds Resin 135, MorphGel 142, RepairGel 144 and GreyGoo
149 as CellularYield liquids. The current liquid-policy envelope therefore has
15 assignments and 67 words. The existing transport schema still covers 81
materials and 39,529 words. It has not been expanded: the new liquid viscosity
controls are the separately qualified Materials Lab consumers.

## Historical evidence remains frozen

The 25 October 2026 Windows capture and its four measured physical hashes remain
unchanged in `PHYSICAL_FACTS` and in
[`liquid-run-receipt-vectors.json`](../../reference/liquid-run-receipt-vectors.json).
The complete historical JSON SHA256 remains
`5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8`;
the historical C++ include remains
`e0b7c9ccedb6ae299cf1ec50090075722f48b750b2351c653b14f62a13dde538`.

The independent Python encoder now binds those archived vectors to their
explicit historical source identities, rather than combining old measured
Windows facts with a later catalogue. It reproduces and checks the complete
historical bytes and both immutable artifact hashes. `--write` refuses a
historical-only request and writes only separate current artifacts.

The new
[`liquid-run-receipt-renaissance-vectors.json`](../../reference/liquid-run-receipt-renaissance-vectors.json)
and
[`liquid_run_receipt_renaissance_vectors.inc`](../../../native/tests/liquid_run_receipt_renaissance_vectors.inc)
are an explicit successor. Oracle-envelope schema 2 identifies the successor;
the native run/construction receipt encoding remains version 1. The current
native test retains the seven historical identities as nonmatching controls and
rejects the original historical policy envelope with `StaleCapabilityMatrix`.
All existing provenance, invalid setup, normalization-binding, native refusal,
retained-state and preparation-transaction checks still execute.

## New native facts, separate from independent receipt encoding

[`liquid_run_receipt_facts_probe.cpp`](../../../native/tests/liquid_run_receipt_facts_probe.cpp)
constructs the same four fixtures through the production World/preparation
APIs. It asserts every material/a/b/temperature tuple in the 8×8 fixture domain,
the declared Water quantities and normalization counters, and the actual native
15-liquid/81-transport readback before reporting facts. It does not decode a
native receipt or provide bytes to the Python receipt encoder.

On 30 November 2026 at 16:54 UTC the probe was compiled and run on Linux x86_64
with GCC 14.2.0, C++20 and `-O1`, using the frozen production inputs from
`40cdf8e5fa12a57cd729460798ee4f44710a6c00`. The local integration head was
`8e73501872a4a6edbf8c6217441ec17f14c09a43`; no production source was changed for
this repair. The input manifest and reused native object hashes are retained in
the `receipt-successor` mission evidence directory.

| Fixture | Historical Windows physical hash | Newly measured Linux physical hash | Exact cell/quantity control |
| --- | ---: | ---: | --- |
| Empty | 5616549901072788646 | 13301273069652934230 | No nondefault cells; zero Water and normalization counters |
| Selected region | 3978184822077514841 | 13033569700842941085 | Same empty payload; selected 0..7 region, no applied range at tick 0 |
| Pressure extension | 1353700890374999180 | 11846805113611583107 | Same empty payload; declared PressureFlow extension |
| Normalized Water | 8248698509232541560 | 7776153657418781720 | Only `(x=2,y=1,material=3,a=255,b=0,temp=200)`; baseline/visible 255, gross produced 127/consumed 127 |

The complete physical hash explicitly includes the liquid policy digest, which
itself binds catalogue and capability identities. These hashes are therefore
source-specific evidence. A change in them is not an isolated comparison of
cell physics. The physical-hash implementation is byte-identical to accepted
main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`; its extracted function SHA256 is
`b35299115afd1091d2fa8d6ebbc34d658bb5eaa646129bc309cff6912736afd4`.

The probe's empty payload hash is
`613436ef3f0806009c1ff29628f5aea3fe22f4d87bc0b60935a94d76fbc66da3`;
its normalized payload hash is
`8be69a6007281ba5974faad280f58c7480ad1960758e233e9c1ea06314e28d1c`.
Both match the independent encoding of the original declared cell tuples.
All four measured policy digests also match the independent explicit current
assignment encoding. This separates physical tuple checks from the expected
change in source-bound policy/receipt identity.

The probe executable SHA256 is
`aec2d24512b3f06f24a5f705b93d3a853533a66d6f5ad10d34cce0515054b9f3`;
its raw fact output SHA256 is
`5d242a094c86d92be075d169263a251431fdb82f3e4f73c7e6cd7a1ec5d14804`.
The committed probe has the same source bytes as the captured standalone probe;
the receipt records the actual scratch compilation pathname. This is a local
Linux source qualification, not a Windows runtime capture or independent proof
of all simulation laws. The deliberately fabricated Windows runtime claim in
the `caller_claims` fixture remains an unverified claim; it is not the platform
provenance of these new measurements.

## Qualification and callers

The independently constructed current receipt bytes match all seven complete
native `.bin` outputs. The focused native suite passed 80 checks with output
capture enabled. Four Python tests cover historical immutability, current
artifacts, old-source byte rejection, corruption, missing fixture coverage,
missing new liquid assignments and a wrong measured physical fact. No assertion
was removed or production law changed to obtain the result.

The existing documentation workflow and repository validation command continue
to work: the default `--check` now verifies both generations explicitly. Scoped
commands are available for separate log entries:

```sh
python3 tools/lcb/liquid_run_receipt_contract.py --check
python3 tools/lcb/liquid_run_receipt_contract.py --check --scope historical
python3 tools/lcb/liquid_run_receipt_contract.py --check --scope current
python3 tools/lcb/test_liquid_run_receipt_contract.py
python3 tools/lcb/liquid_run_receipt_contract.py --check --native-dir NATIVE_VECTOR_DIRECTORY
```

Set `CYBERSAND_LCB_RECEIPT_VECTOR_OUTPUT` when running the native receipt test to
produce the seven `.bin` files for the last command. `--native-dir` selects the
current successor unless `--scope historical` is explicit. Historical mode is
for an actually matching historical executable, never a way to relabel current
native facts as the old capture. The new probe is a standalone diagnostic and
is not added to the normal core suite's source list or runtime.
