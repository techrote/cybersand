# Independent review of original hosted extension proof

Historical evidence review for CI-QUALIFICATION-RENAISSANCE-001, 2 December 2026.
Reviewed execution: [run 46994186488, attempt 1](https://github.com/techrote/cybersand/actions/runs/46994186488/attempts/1),
source `598fee78337703965a68debdb2335954e8cabbc3`, tree
`ee5cb22862270e6610eaa5adadcac8a47cf5cd80`. This is build evidence only.

## Windows original artifact authentication

The original artifact `15666258475`,
`native-compile-proof-windows-46994186488-1`, is 10,677,900 bytes. Its ZIP SHA-256
matches the provider digest:
`bc29ea85cd91545092cad97519af481695c24b46129b677411b9d419fdd8b869`.
Independent verification checked ZIP CRCs, unique member names and exact extracted
bytes for every one of its 61 members. It also verified:

- All 39 original process-log hashes: dependency preparation, four full builds,
  and 34 compiler/linker commands in the two bounded parallel arms.
- All 382 recorded native/build input hashes against the actual published Git
  source, including the experiment and build scripts.
- Exact clean source, tree, run and attempt envelopes in every original receipt.
- Exact embedded receipt equality, four unchanged before/after identities,
  all four actual retained DLL hashes and sizes, and original memory sample
  hashes, sample counts, RSS maxima and minimum available-memory values.

The frozen reviewed experiment reducer independently reproduces the recorded
failure: **`Paired runtime bytes differ`**. Every full command exited naturally
with code zero. None of that converts the failed byte-equality gate into a pass.

## Observed build outcomes

| Registered arm | Jobs | Original elapsed seconds | Actual DLL SHA-256 |
|---|---:|---:|---|
| A1 | 1 | 55.485859 | `cc341e1a048dfeafbbc074005913fe81c20cad45709a6d6f958f968db09dbe9c` |
| B1 | 2 | 30.169764 | `ab69a9fbbdbc527fc5c5dc240dbb04123db620e70a8d3b8f4efb53c562053b68` |
| B2 | 2 | 30.272427 | `0d41e5a1793989576502742ced41d29cccc3662ec4cf20da810f4e9a27f0df32` |
| A2 | 1 | 55.612708 | `aa49963432574b26b89eb444d47233fadb199de7c9f1def0114f3d2cd4d1e9f8` |

Each DLL is 6,901,760 bytes. The elapsed observations are retained, but the
registered comparison failed. They do not establish a performance admission,
workflow reduction or account-wide runner-minute saving.

## Byte-level diagnosis and correction boundary

Each later DLL differs from A1 at exactly 14 offsets. Six bytes at offsets
4,575,141 through 4,575,146 are the random suffix in the embedded export DLL name
`.runtime.dll.partial.<suffix>` in `.rdata`. Eight bytes at offsets 5,035,040
through 5,035,047 are in the `.buildid` section. The PE timestamp is zero in all
four artifacts, and section layouts match. The serial A2 DLL differs from serial
A1 at the same offsets, so this is not an observed distinction confined to the
parallel arm.

The builder uses `mktemp` for atomic output staging, and the generated staging
basename is present in the linker output. A separately reviewed correction can
place a fixed output basename inside a unique private directory on the same
filesystem while retaining atomic final publication. Fresh registered builds
must then test exact equality. No binary rewriting, ignored ranges or normalized
hash replaces the original registered contract.

**PERFORMANCE HOLD.** The original failed artifact, original receipts and raw
logs remain unchanged. Behavioural qualification, cumulative qualification and
owner acceptance remain separate. Linux and any successor proof are not covered
by this original Windows result.

The adjacent [machine-readable independent review](hosted-extension-independent-review.json)
retains exact archive, source, receipt, runtime and memory observations. The
read-only replay script and original payloads are retained outside Git in the
mission evidence bundle.
