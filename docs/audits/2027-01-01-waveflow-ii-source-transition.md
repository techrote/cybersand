---
title: WaveFlow II protected World inputs
status: Current
document-kind: audit
scope: WAVEFLOW-RENAISSANCE-II source transition for the material catalogue, Draft/HOLD
last-reviewed: 2027-01-01
related-documents: [2026-12-29-structures-source-transition.md, 2026-12-31-waveflow-renaissance-2.md]
---

# WaveFlow II protected World inputs

WAVEFLOW-RENAISSANCE-II remains Draft/HOLD. The Structures checkpoint
`73a0aa23717697b9c990a59bb28c3f759c475632` and main
`e05f658fb41845a35e2cb6573b4443c8fce071ca` agree on the protected inputs.
The integrated World checkpoint is `d6fc3dbbf81f36da1f3d7ce706d86577f8697f65`.

| Protected input | Previous LF SHA-256 | Candidate LF SHA-256 |
|---|---|---|
| `native/include/cybersand/world.hpp` | `7eb4842a8c4f332d33a2f6ce3537a8aedbfac3f549eb1b74ee11ebabbb1eefa9` | `5c5b1a8ce189b55d8a8f13c257d8f1254b1eadfd12482b7e940f7b8ce918458e` |
| `native/src/world.cpp` | `27978d9342f693b5350ac5890f47856605dbd046093d6d73c2048adc0db2ac1d` | `b4fbd2d6b04d6af76266af8ffe98a8981daf21a08e2fef5a00cda6ea311b5d8d` |
| `native/src/world_pressure.inc` | `e096a62478bedf391db02604030c1f652a32fb4ef20b149372c050976e9e4199` | `ebd66e77faeb93e091d093dbd804611864598fb3bf6e918b3fb3e1e5e227eccc` |
| `native/src/world_wave.inc` | `17b83a0db3c0633f78d72a17689e7db7477b29dc37f0d230676da10e002cd999` | `320371b08d75bef9a06eb9012769d1f01e68af26087b08e090c81f2df9c87289` |

World declares the row caches, levelling scratch, detail interests and retune
API. Its tick invalidates derived row facts on writes and orders head transfers
by connected body and height. The Wave implementation keeps the existing
material state layout and structure load notifications. It changes scheduling,
adds optional rest and distance controls and retains the existing Gameplay
coefficients. The pressure file carries optional Wave checkpoint fields and
hashes. Default saves omit the extension. No stock ID, generated descriptor,
reaction pair, palette entry or capability reader changes. The catalogue
guard still verifies every other protected input against the previous chain.
Solver timing, physical equivalence and playability require separate evidence.
