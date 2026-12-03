# Qualification apparatus corrections and execution interruption

Candidate production source remains 06807a3a484738f612015458c3f61bd2a154814a. The first complete qualification request was c6c0335bd793d0b14a6966daa10e769eab670e3e, based on accepted main 2e8d81dd9510657e537e52a6e9e493e9576bf89c. These corrections change qualification and delivery tooling, not simulation laws or production native inputs.

## Synthetic Make checkout

Documentation/provenance run [46521565803](https://github.com/techrote/cybersand/actions/runs/46521565803), job 142211418865, failed nine synthetic Make tests because their temporary checkout copied Makefile but omitted its new native/tests/simulation_optimizations.mk include. The unchanged expanded soliding compiler contract itself passed. The corrected fixture copies that parse-time dependency. All twelve original tests then passed locally in 13.015 seconds before the executor outage. No failure assertion, source inventory, compiler flag or test was removed.

## Actual semantic completion in performance witnesses

The first benchmark campaign returned successful processes and timing JSON, but its inherited engine harness counted loop iterations without independently requiring the World to complete each requested semantic tick. The correction checks has_failed and completed_tick_index after every warm-up and measured tick, emits completed_ticks, and requires the reader to match warmup + ticks. Native production source is unchanged.

Review of the current World implementation confirmed that its failure path already rethrows into the harness's outer exception handler. No silent failed-tick path, false-success measurement, or production defect was found. The explicit completed-tick field strengthens the measurement receipt; it is not evidence that the original successful runs were invalid. Their timings remain provisionally reported until the matched rerun supplies the additional receipt. Request sequence 2 reruns the differential oracle and native timing/memory campaigns with the explicit completion guard. It also emits complete bounded JSON rows to job logs as well as artifacts. Its admission gate proves production native, application and focused-test inputs are byte-identical to the first qualification source before reusing that source's focused correctness evidence. Sanitizer coverage is extended as described below.

## Focused TSan spill allowance

The original [focused TSan job](https://github.com/techrote/cybersand/actions/runs/46521557200/job/142211770476) completed 23 of 24 cases. The unchanged test_wave_spill process reached its 600-second watchdog; no race was reported. Original evidence is retained in [artifact 15430436777](https://github.com/techrote/cybersand/actions/runs/46521557200/artifacts/15430436777), ZIP SHA-256 `6c6fa860caad43c381bff90c22aa305d3a289c27e92060c29063a83d63f9e933`.

Measured timing supports a bounded allowance correction: diagnostic flow was about 169 seconds under ASan and 350 seconds under TSan; body-boundary was about 146 versus 291 seconds; ASan spill required about 378 seconds. The follow-up permits 1,200 seconds for spill under TSan, retains every test/assertion, and reruns the original full-law spill control as well as optimized-path sanitizers. The [retry](https://github.com/techrote/cybersand/actions/runs/46527829427/job/142233802912) subsequently passed all 47 checks in about 767 seconds. Its executable SHA-256 `c6c8627ca2fa9d06c0689cbf936c464be97193a34862b6fada709d9c167768dc` is byte-identical to the timed-out executable; native and test input hashes also match. Its completed log SHA-256 `9915fd1b21b5a14b78b59f3803059ec85629dbe7cef564667301f7db3d6a6473` matches the other completed controls. [Artifact 15432000806](https://github.com/techrote/cybersand/actions/runs/46527829427/artifacts/15432000806) preserves the completed evidence. The original timeout remains a failure; the identical completed retry establishes the insufficient allowance.

## Optimized Wave paths under focused sanitizers

Review found that the first focused ASan/UBSan and TSan modes enabled CYBERSAND_WAVE_VERIFY_NOWET. That independent control deliberately executes the full Wave law instead of the W1/W3/W4 shortcuts. Its passing results qualify the diagnostic control. The complete ordinary Native sanitizer families did exercise optimized production paths, but the new focused coordinate/epoch/lifecycle witnesses needed the same optimized-path sanitizer coverage.

The follow-up changes only build-mode selection: ASan/UBSan and TSan retain epoch/activity/resident verification while allowing optimized Wave branches to execute. The verify and fallback modes retain the independent full-law control. The follow-up request reruns both focused sanitizer modes in addition to the eight-channel and measurement campaign. Original diagnostic-control results remain preserved; they are not relabelled as optimized-path sanitizer results. Optimized ASan/UBSan subsequently passed all 24 focused cases with leak scanning enabled; its build manifest confirms NOWET is absent and the other four diagnostic checks remain enabled. Its 18 lifecycle/coordinate/epoch observation logs match the original normal build.

## Runner search utility and bounded Linux retry

The sequence-2 Linux timing job [142233803107](https://github.com/techrote/cybersand/actions/runs/46527829427/job/142233803107) correctly refused an undersized scheduling-core reservation, but the added negative witness depended on an unavailable `rg` command. Its log contains both `rg: command not found` and the expected native refusal message. This is an undeclared apparatus dependency, not a simulation failure. The exact-line predicate now uses the runner's standard `grep -Fqx --`.

The timing step was consequently skipped; the independent `always()` lifecycle step completed all 48 trials. The original [artifact](https://github.com/techrote/cybersand/actions/runs/46527829427/artifacts/15429254634) remains retained (ZIP SHA-256 `0f5fde4c12599c793659859446bdcc1a3213800c7f2c2d8f87bac1f3688536c2`). Request sequence 3 reruns only Linux timing and its completion witness. It does not repeat the valid lifecycle, Windows, differential or sanitizer campaigns.

## Parent and child lockstep receipts

The completed application logs show that test_coupling_lockstep_desktop can include its successful CLI child's nine-assertion receipt followed by the parent's completed receipt. A generic one-summary rule would incorrectly reject this real passing output. The private production publisher now identifies the final parent summary, requires all three ordered parent-phase witnesses and validates any captured child summary. Child-only, missing-phase, failed-child and duplicate-parent outputs remain rejected. The established shared publisher and production test are unchanged; the new adversarial fixture records the observed output shape.

## Reactive timing confirmation

The corrected complete Linux campaign [46528788975](https://github.com/techrote/cybersand/actions/runs/46528788975) completed all 150 semantic timing rows. Combustion p50 medians were 15.841 ms for baseline and 16.667 ms for candidate (about 5.2% slower), with paired repeats 15.701/16.303, 16.118/16.667 and 15.841/20.831 ms. Other reactive medians were about 0.8–3.3% slower.

The same campaign also showed substantial variation in identical repeated island controls: the 8,192-square one-island argv, environment and semantic counters gave baseline p50 3.736 ms under the giga plan and 7.823 ms under density; candidate was 3.394 and 5.957 ms. This prevents attributing a small reactive timing difference to the implementation from that run alone.

Request sequence 4 runs the existing six reactive fixtures only, with five alternating baseline/candidate repetitions on a fresh runner. Source, workload, tunables, semantic work and assertions are unchanged. Original observations are retained regardless of the confirmation result; the campaign does not tune a benchmark to reproduce a reference value.

## Executor outage

The shared execution environment became unavailable during the session. Source, protected transitions and the first hosted campaign were already preserved remotely. All follow-up commits use the repository connector with exact parent leases. The three lanes reconstructed their small evidence records from previously observed results; unavailable local raw logs are explicitly identified and are not claimed as remotely preserved artifacts.

Local combined ASan/UBSan and TSan compilation attempts ended when the compiler was externally terminated, before producing test executables. They do not count as sanitizer passes. Hosted sanitizer jobs operate independently and supply the authoritative integrated results.

## Scope and disposition

Actual Windows timer tests passed 2,000 worker lifetimes without handle growth. The hosted machine exposed coarse ordinary short waits and a working high-resolution helper path; this is not evidence that a transient lapse occurred in a graphical application.

Runtime publication remains unarmed until the applicable combined correctness, sanitizer, platform and application gates justify it. Every delivery remains Draft/HOLD pending explicit owner physical acceptance. No mainline merge is authorized.
