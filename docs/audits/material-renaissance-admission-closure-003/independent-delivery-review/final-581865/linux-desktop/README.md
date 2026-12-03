# Actual final-source Linux desktop byte review

**Passed for source `58186571629d0eba0cd9616b14b04b60921c77a5`, tree
`ded21457c3c6dbdee19a1c0c52032825272bafb5`, run `47066389080`, attempt 1.**
The original Linux application job `144118160226` completed successfully.
This independent observer then downloaded the actual producer ZIP and reread
its bytes with the unchanged frozen-source validators. It did not execute a
second application or publish a runtime.

| Original artifact | Exact ZIP bytes | Regular members |
|---|---:|---:|
| [Linux runtime 15700096071](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15700096071) | 2,329,169 | 7 |
| [Linux application 15706041043](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15706041043) | 51,022,762 | 492 |
| [Original ten landscapes 15701360473](https://github.com/techrote/cybersand/actions/runs/47066389080/artifacts/15701360473) | 6,392,032 | 44 |

All **543 original members** were hashed. The [review](review.json) records all
original GitHub metadata, outer archive hashes, complete member inventories,
source/runtime ledgers, original receipt hashes and individual landscape
observations. The actual Linux runtime is
`2bf53533107df0d053756ca9aded881d6109e8cbf589b2419c85c6e307c58d56`.

## Complete application population

The frozen validators accepted all 23 landscapes, the complete 198-slot material
presentation, the exact 40 current-scene capture contract, 26 extended-landscape
before/after frames and the exact 20 original-landscape frames. Headless and
graphical ordinary-material audition, cumulative Renaissance application,
mature rest/cutting/live editing/authored reopening, and native-profile normal
and sanitizer completion records also passed their existing checks.

The original import/application natural-exit receipts were independently read
with their unchanged watchdogs. The thirteen-landscape application completed
in 1,496.195047 seconds under its 7,200-second process limit. The mature/cut/edit/
reopen application completed in 1,365.545156 seconds under 3,600 seconds; the
original ten-landscape application completed in 344.280244 seconds under 1,800.
All recorded process exit codes were zero.

Within the original Workbench observations, Tropical Megaforest completed
4,097 ticks in 153.331333 seconds against its unchanged 600-second scene bound.
Botanical Megatransect completed 2,051 ticks in 223.586562 seconds against its
unchanged 1,200-second bound. These graphical observations are distinct from
native-only benchmark windows, original early-cut maturity and complete-world
mature-rest qualification.

The original mature/cut application receipt also preserves a positive,
fixture-specific recolonization observation. The ordinary PAINT cut at tick
33,026 removed exactly 2,670 botanical cells from its complete 4,608-coordinate
plane. Independent recomputation of all before/erased/after material arrays
finds 1,968 previously botanical coordinates occupied by botanical material
after 677 response steps and the required final 32 idle steps. Total botanical
tissue nevertheless falls from 130,711 cells before damage to 58,706 afterward.
The [graphical recovery review](graphical-recovery-review.json) retains these
counts, the exact original recipe identity and receipt hash. Authored reopening
returns to 62 seed cells with the recorded 13-cell Sand edit and tick zero.
This actual graphical result does not substitute for the historically recorded
native zero-regrowth statement or the failed 8,192-tick maturity condition.
The [historical attribution review](../../historical-zero-attribution/README.md)
preserves the original statements and distinguishes their still-unlocated zero
receipt from an independently rehashed positive predecessor application.

The two selected original frames are convenient visual copies; their hashes
match the full application inventory. Giant Tree Sanctuary shows developed
trunks, branches and roots at its registered growth window. Megatransect shows
the complete wide authored habitat layout. Neither picture alone proves
maturity, biological regeneration or physical Windows acceptance.

- [Giant Tree Sanctuary](selected-frames/megaflora002-tree-sanctuary.png)
- [Botanical Megatransect](selected-frames/megaflora002-megatransect.png)

## Original-byte retention

All three actual ZIPs are preserved unchanged as **31 ordered binary parts**,
totalling **59,743,963 bytes**, in this directory. The
[part inventory](original-archive-parts.json) supplies every exact part identity
and the complete original ZIP identity; [API custody](original-api-custody.json)
retains the original provider metadata. Concatenation reconstructs each ZIP
without normalization or recompression. For example, from this directory:

```python
import hashlib, json
from pathlib import Path

index = json.loads(Path("original-archive-parts.json").read_text())
for role, archive in index["archives"].items():
    target = Path("/tmp") / ("material-final-linux-" + role + ".zip")
    with target.open("xb") as output:
        for part in archive["parts"]:
            raw = Path(part["path"]).read_bytes()
            assert len(raw) == part["bytes"]
            assert hashlib.sha256(raw).hexdigest() == part["sha256"]
            output.write(raw)
    assert target.stat().st_size == archive["archive_bytes"]
    with target.open("rb") as original:
        assert hashlib.file_digest(original, "sha256").hexdigest() == archive["archive_sha256"]
```

The registered independent desktop requirement includes the separate Windows
producer chain as well. Windows source application, actual delivered-archive
consumers, LFS publication and physical acceptance retain their own scopes.
No result here supplies those missing observations or waives another gate.
