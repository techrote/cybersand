# Final-source runtime and original-landscape evidence

This checkpoint records actual hosted results for application source
`6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, source tree
`b73f3d399a52b0877a0cd9c9733215dea3058cfc`, from
[run 47004333542, attempt 1](https://github.com/techrote/cybersand/actions/runs/47004333542).
The evidence branch is storage for these observations; its own native tree is
not the implementation being qualified.

**Draft/HOLD.** This checkpoint does not establish complete production admission,
Windows graphical acceptance, independent portable delivery, runtime publication,
or physical owner acceptance. Those remain separate source-bound requirements.

## Runtime builds

Both provider ZIPs were downloaded, hashed, checked for unsafe/duplicate members,
CRC-checked, and extracted. The original source validator then authenticated
each binary against the frozen checkout, all 128 native inputs and 2,907
execution inputs. Both receipts identify the exact run and attempt and report
no toolchain drift. Native executable bytes are retained by the provider build
artifacts; this evidence checkpoint does not publish development runtimes.

| Runtime | Actual binary bytes | SHA-256 | Compiler |
| --- | ---: | --- | --- |
| Windows DLL | 7,030,272 | `0c72ef2bffa9b83cdd85743f9d0dec8535faaeab7d5bfacfb4f642f2be5df7fc` | LLVM-MinGW clang/LLD 23.1.0 |
| Linux SO | 5,770,104 | `2bf53533107df0d053756ca9aded881d6109e8cbf589b2419c85c6e307c58d56` | GCC 13.3.0 / GNU ld 2.42 |

The original candidate and toolchain receipts are retained byte-for-byte.
Windows MSVC native testing is a separate workflow job; the DLL above is the
cross-built runtime that the actual Windows application jobs consume.

## Original ten landscapes on Linux

[Job 143911212398](https://github.com/techrote/cybersand/actions/runs/47004333542/job/143911212398)
passed. The actual graphical process completed naturally in 381.896689 seconds
under its unchanged 1,800-second process bound. Its original 1,084 checks include
the native 198-slot catalogue, all 31 paid-growth endpoints, exact shared Water
quantity, ordinary painting/Undo/Redo, authored Save/Reopen and all ten original
scene windows. The independent read-only review accepted all twenty exact
before/after PNGs, their hashes, native publication acknowledgements, complete
material censuses, original extents, tick targets and scene watchdogs.

Forest succession completed 4,109 observed semantic ticks against the original
4,096 target in 76.562446 seconds under its 480-second scene bound. These are
hosted ordinary Workbench observations, separate from native benchmark rates
and physical Ryzen/TITAN RTX performance.

`linux-legacy.zip` is the complete, original provider evidence ZIP: 44 members,
6,386,337 bytes, SHA-256
`b9ae5fe35ad90e62fb00f8751aeca8aacf658a91c4c9e91c0a7c59bf383621d0`.
It contains the original process receipts/logs, readback, twenty captures and
the bounded generated test user data. It contains no replacement screenshots.

## Reproduce the independent review

Obtain the exact build artifacts from the same run:

- [Windows build 15671616836](https://github.com/techrote/cybersand/actions/runs/47004333542/artifacts/15671616836), saved as `windows-build.zip`.
- [Linux build 15671474633](https://github.com/techrote/cybersand/actions/runs/47004333542/artifacts/15671474633), saved as `linux-build.zip`.

Place these beside the retained `linux-legacy.zip`, and use a clean checkout of
the stated application source containing its `native`, `godot`, `tools`,
`materials` and `examples/worldgen` inputs:

```sh
python3 revalidate.py --source-root /path/to/frozen-checkout --downloads /path/to/these-artifacts
```

The helper verifies the original ZIP digests, safely extracts disposable copies,
rechecks exact runtime custody and invokes the frozen strict legacy validator.
It does not repeat target-platform execution or transfer a predecessor result.
The helper itself was executed against the retained original artifacts.

## Recovery boundary

The local executor reset during qualification. These three provider artifacts
were reacquired and all checks were repeated against a fresh private checkout.
Earlier published evidence at `88e670fd92030578ad69ed80f678333217e2ec4e` remains
reachable. This checkpoint does not claim recovery of any unpublished local
performance trace lost during that reset.
