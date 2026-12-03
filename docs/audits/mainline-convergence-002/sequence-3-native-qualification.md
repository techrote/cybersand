# Sequence 3 native qualification witnesses

This ledger records native jobs executed against `6639cedf0ba6c357d871d0be56aaf5a8982a2f47`, tree `c06912202c8f03b495f446e6eec7f553a87fadd7`, in run `47027779666`, attempt 1. The two production trees are `613d85a9347737ee1d1ef1a370c0d48d8a52a7a9` for 55 headers and `3036fda127ff1f2ddd1c8262a9f9d9a6de3f05be` for 34 implementation files. The registered test tree is `382c6212c0db9e0304ae754cc6b2dbe0299b689a`. All three match sequence 2 byte for byte. [Sequence 3 run](https://github.com/techrote/cybersand/actions/runs/47027779666) · [Sequence 2 native evidence](sequence-2-native-qualification.md)

## Full suites and native aggregate

Each of the five complete suite logs contains every registered case name in order, followed by the final case count and per-byte oracle witness. Both Windows executables exited zero. Linux exercised SHA-extension/portable parity. Windows exercised the portable compression path.

| Full suite | Registered cases | Direct World comparisons | Interim production hashes | Final production hashes | Differences |
|---|---:|---:|---:|---:|---:|
| [Linux normal](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985739140) | 197 | 426 | 40,663 | 43,592 | 0 |
| [Linux ASan and UBSan](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985739066) | 197 | 426 | 40,663 | 43,592 | 0 |
| [Linux TSan](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985739122) | 197 | 426 | 40,663 | 43,592 | 0 |
| [Windows MSVC x64](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223165) | 197 | 426 | 40,663 | 43,592 | 0 |
| [Windows MSVC x86](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223080) | 197 | 426 | 40,663 | 43,592 | 0 |

| Windows evidence | Executable SHA-256 | Complete test log SHA-256 |
|---|---|---|
| [x64](https://github.com/techrote/cybersand/actions/runs/47027779666/artifacts/15682896809) | `2e89778ce478c2ba9b3b7398e3fdd2e649eb8c2ddb0f095e72d15e19d94254bd` | `85e507cc111fb956dfba01c75d072fccfe2a698430df9c5d3af53bf7c3c3bb61` |
| [x86](https://github.com/techrote/cybersand/actions/runs/47027779666/artifacts/15683321199) | `cf7e0846dc05c26614da056ba55ae02cb45d31c2034ba92cf5e46efd4d764ee4` | `1a1dd891acca57b770abbc6cf132d83c6b88b082d8479702086373e5da70efc8` |

The source-bound Linux aggregate received six of six families and recorded success for normal, ASan/UBSan, TSan, soliding normal, soliding ASan and worldgen. It also recorded a successful provider policy check. [Aggregate job](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143995232344) · [Aggregate receipt](https://github.com/techrote/cybersand/actions/runs/47027779666/artifacts/15682344140)

## Derived state and native workers

Normal, verify, fallback, ASan and TSan each completed all 21 registered commands with zero child failures. The inventory covers three persistent-area/sparse-activity checks and 18 worker-count/build-directory scenarios. All 60 800-tick epoch logs from four directory modes at 1, 4 and 12 workers shared combined-output SHA-256 `c7e457a9f2ee49e79f30db485ffab733a26fe144386afd240f28faf4a41688b2`. Linux normal, ASan and TSan each completed 2,000 supported-platform lifetimes, three platform checks and 23 simulated Win32 contract checks. [Normal](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223772) · [Verify](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223797) · [Fallback](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223846) · [ASan](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223878) · [TSan](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223821)

Windows x64 separately completed six real platform checks, including simultaneous lifetimes. Its two independent 2,000-lifetime processes reported 59→59 and 58→58 handles respectively. The actual polling probe qualified its high-resolution timer path with 24 timing observations in eight groups. [Windows x64 log](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223165) · [Retained Windows helper output](https://github.com/techrote/cybersand/actions/runs/47027779666/artifacts/15682896809)

## Full-law TSan spill diagnostic

The original `tsan-verify` diagnostic exceeded its 1,200-second child deadline at 03:48:58 UTC. Its receipt reports a null return code, `passed=false` and complete retained-output SHA-256 `fc0c8bf554f98eb7729316381df2b20166d6dc1e3ac3c22baf3b226a5a3b6ce3`. The captured 61 program-output lines match the first 61 lines of the completed sequence 2 diagnostic exactly. The last of 41 observed PASS lines was `sealed reservoir is untouched`. Six subcases and the completion trailer remained unwitnessed. The original log contains no assertion failure or TSan report. The timeout is an observed required-job failure. [Original job](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223075) · [Original archive](https://github.com/techrote/cybersand/actions/runs/47027779666/artifacts/15682134067) · [Sequence 2 successful diagnostic](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959712836)

The isolated exact-source retry started on a fresh hosted runner with the same target, compiler selection, `tsan-verify` build flags, `TSAN_OPTIONS=halt_on_error=1` and canonical 1,200-second child watchdog. It checks the detached source commit, tree and tracked diff. Its post-run comparison uses the original immutable artifact ID and whole-ZIP SHA-256 `947418bf9dcac1f67b91706ed62b4384506239ce58de89038e92d1b13fb6f521` to compare the complete build manifest and executable digest. [Retry job](https://github.com/techrote/cybersand/actions/runs/47031001517/job/143995546828) · [Isolated workflow](https://github.com/techrote/cybersand/blob/58f8f78269cdd0137ec326f1a8e664a5d71401ee/.github/workflows/mainline-sequence3-diagnostic-spill-replay.yml)

## Wave fingerprints and differentials

The normal and ASan production fingerprint builds each completed all three registered children, flow, spill and body boundary. Their standalone oracle processes each compared 426 direct World states and 3,702 production hashes with zero differences. [Normal job](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223178) · [ASan job](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223193)

At 04:03 UTC, the `fingerprint-wave (tsan)`, Wave differential, wide differential and isolated full-law retry jobs remained active. Their outcomes require their own completed receipts. [TSan fingerprint](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143985223150) · [Wave differential](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143986657968) · [Wide differential](https://github.com/techrote/cybersand/actions/runs/47027779666/job/143986658024)
