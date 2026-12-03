# Sequence 2 native simulation qualification

The five complete native suites passed every registered case and compared every reported production hash with the independent per-byte oracle. The native aggregate accepted all six registered families. These results belong to source `1d92833f4429a88b2e798f54a9c3758193657da2`, tree `cf017b21a080a15f952a5a74b86c3749fe89d8ee`, run `47020087562`, attempt 1. The separate Godot aggregate and publication jobs have their own receipts and conclusions. [Workflow run](https://github.com/techrote/cybersand/actions/runs/47020087562)

## Production and suite identity

The 55 production headers and 34 implementation files have the same Git tree IDs as qualified sequence 1 source `20f7486413eae49c62dc81b59a6f006b1daac6d9`. The corrected test tree is `382c6212c0db9e0304ae754cc6b2dbe0299b689a`. Its sole difference from sequence 1 moves eight large pressure setup `World` fixtures to heap ownership, preserving their constructors, lifetimes and assertions. The sequence 1 Windows x64 run had stopped after case 152 and its wrapper had reported success. The isolated reproduction recorded stack overflow `0xC00000FD`. Each sequence 2 Windows log was checked against all 197 registered names in order and both oracle witnesses. [Header tree](https://github.com/techrote/cybersand/tree/1d92833f4429a88b2e798f54a9c3758193657da2/native/include) · [Implementation tree](https://github.com/techrote/cybersand/tree/1d92833f4429a88b2e798f54a9c3758193657da2/native/src) · [Fixture recovery](msvc-fixture-recovery.md)

| Full suite | Cases in registration order | Direct World comparisons | Interim / final production hashes | Differences |
|---|---:|---:|---:|---:|
| [Linux normal](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143960110249) | 197 | 426 | 40,663 / 43,592 | 0 |
| [Linux ASan and UBSan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143960110177) | 197 | 426 | 40,663 / 43,592 | 0 |
| [Linux TSan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143960110195) | 197 | 426 | 40,663 / 43,592 | 0 |
| [Windows MSVC x64](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713137) | 197 | 426 | 40,663 / 43,592 | 0 |
| [Windows MSVC x86](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713001) | 197 | 426 | 40,663 / 43,592 | 0 |

Linux logged x86 SHA-extension and portable dual-path parity. Windows logged the portable SHA fallback and exit code zero on both architectures. The native Linux aggregate accepted normal, ASan/UBSan, TSan, soliding normal, soliding ASan and worldgen. [Aggregate and source-bound manifests](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15680785592)

| Windows receipt | Test executable SHA-256 | Complete test log SHA-256 |
|---|---|---|
| [MSVC x64](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15678837628) | `9ae037f0f71f8d6a75d054d32b651be9cc4acb0eb3c3931ecde28cfea9ed828b` | `a26cea5d819279a32ce7d784311a65d06ff4bd987b5d2d7e388f6ee038925286` |
| [MSVC x86](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15679497512) | `42e9dcb64b45e3c90c3f565f390e5981b5d31f76cc1ccc4fac018568ed1fd4ea` | `29df6bb41bf2325123fc66b9e7b767f5159ce82257dd847307399b8123143d23` |

## Derived state, worker lifetimes and Wave

All five invariant modes passed 21 registered commands each. Each mode exercised continuation, residency lifetime and sparse deadlines, then empty work, coordinate limits and four epoch-directory modes at 1, 4 and 12 workers. The 60 independently recorded 800-tick epoch runs had the same combined stdout/stderr digest, `c7e457a9f2ee49e79f30db485ffab733a26fe144386afd240f28faf4a41688b2`. [Normal](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713729) · [Verify](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713855) · [Fallback](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713840) · [ASan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713720) · [TSan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713579)

Windows x64 completed six platform checks, including simultaneous worker lifetimes. The first separate 2,000-lifetime helper process recorded 59 handles before and after. The measurement process recorded 58 before and after 2,000 lifetimes and qualified the high-resolution timer path in 24 polling measurements across eight groups. Linux normal, ASan and TSan each ran 2,000 lifetimes, three platform checks and 23 simulated Win32 contract controls. [Windows x64 platform and measurement output](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959713137)

The three production Wave fingerprint builds each completed flow, spill and body-boundary children with exit code zero. Their standalone hash-oracle invocations each recorded 426 direct World comparisons and 3,702 production hashes with zero differences. The separately instrumented spill check completed under its original 1,200-second case deadline. [Normal](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959712908) · [ASan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959712874) · [TSan](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959712885) · [Diagnostic spill](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143959712836)

## Differential evidence

The two corpus logs contain exactly the registered fixture, build and worker-count combinations. Each row has eight channels, the required tick count, both process exits zero and no divergent tick. All 111 final physical hashes also agree with the matching sequence 1 receipts. The tests compared every tick from cold start against the independent accepted-main executable at `7b991938a2b66e3d82e062873eac654eada02282`. Each logged executable digest was checked against the producing control manifest. The candidate verify build repeats the full computation and checks the Wave claims. [Canonical trace parser](https://github.com/techrote/cybersand/blob/1d92833f4429a88b2e798f54a9c3758193657da2/tools/simulation_qualification/differential.py) · [Fixture registry](https://github.com/techrote/cybersand/blob/1d92833f4429a88b2e798f54a9c3758193657da2/tools/simulation_qualification/cases.py)

| Corpus | Fixtures | Comparisons | Eight-channel compared ticks | First divergent tick |
|---|---:|---:|---:|---|
| [Wave traces and receipts](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15682511350) | 23 | 55 | 19,500 | None |
| [Wide traces and receipts](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15683495730) | 25 | 56 | 17,900 | None |

The Wave job separately ran 30 mask/epoch comparisons at 1, 4 and 12 workers, with 19,920 compared ticks. Each 120-tick coordinate-limits trace matched stdout digest `b0d5ca9dd215005b2b1600c9aed3d2c2af11de215b660a2ccd8dfc1398956307`. The 800-tick dense, sparse, small and absent-directory epoch traces all matched `3f80b8ce3e6f95063528fd9480f78ca6fcbeb3da21b50d58b006c6e1cdc5d592`. The accepted, candidate and verification children each completed successfully. [Boundary command and receipt](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143961155210) · [Wide command and receipt](https://github.com/techrote/cybersand/actions/runs/47020087562/job/143961155087)

## Worker counts and measurement scope

In `engine_bench`, `workers_observed` records the largest count of distinct workers that claimed work in any one ordinary phased-core dispatch during the measured ticks. Inline execution contributes one participant for nonempty work. The statistic omits warmup and does not measure simultaneous CPU occupancy. With six requested workers, 9 of 24 Linux rows observed five participants and 15 observed six. On Windows, 22 of 24 observed five and two observed six. All 24 rows at each of 1, 2 and 4 requested workers reached that count on each OS. Linux retained 414 timed fixture, 48 lifecycle and 96 worker-scaling observations. Windows retained 414, 72 and 96 respectively. The focused Windows replay records the original higher lava and blast CPU observations and the distribution measured in the 12 fresh pairs per fixture. [Linux measurements](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15680931481) · [Windows measurements](https://github.com/techrote/cybersand/actions/runs/47020087562/artifacts/15679359817) · [Windows CPU replay](windows-reactive-cpu-replay.md)

The native jobs above executed on hosted Linux and Windows. The per-byte oracle compares hash implementations within each executing architecture. Cross-width saved-world fingerprint compatibility and Web runtime behavior retain their separate handover scope. The Emscripten assessment in the source review comes from code inspection. [Native source review](native-source-and-qualification-review.md)
