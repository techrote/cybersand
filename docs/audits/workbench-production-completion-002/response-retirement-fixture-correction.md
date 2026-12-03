# Retirement fixture correction after the first paired campaign

Historical evidence, 2026-12-03. The first paired campaign
[47021666592](https://github.com/techrote/cybersand/actions/runs/47021666592)
failed its additive native witness on both platforms. Its originals remain
unchanged. The ordinary actor population and this constructed owner-ordering
witness are separate requirements; neither replaces the other.

## Actual failure and correction

The Linux predecessor reached its registered 23 checks and two named failures,
but leaked engine resources. The repaired application reached 102 checks with
18 failures and the same resource leaks. The strict readers rejected both.
The original graphical actor cases passed 92 checks on both application arms.
The original Q4 fixture was then reproduced locally on the pinned engine:
102 checks, 18 failures, natural exit 1 and the same leak diagnostics.

Three fixture issues were established from their source and actual execution:

- `pack_body_states()` advances and embeds its legacy sample serial on every
  call. Seventeen pose-equality checks compared changing publication metadata.
  The corrected fixture reads actual RID transforms and linear/angular
  velocities without publishing another sample. All original independent
  serial, native tick, physical tick, accepted-force and queue assertions remain.
- Actual Pause/Resume queues ordinary stop commands. The controlled fixture has
  no worker Thread to consume them before its next simulated owner turn. It now
  invokes the existing paused/coupling-only emissions consumer, with two new
  assertions proving that only actual stop commands are present and their
  consumption adds no native write, native tick, physical step or pose change.
  No queue is cleared directly and the production interstitial gate is unchanged.
- Detached Main/Shared controllers own nested RefCounted panels and unparented
  Controls. Fixture cleanup now traverses their actual script-owned nodes with
  cycle protection, while preserving explicit worker/session teardown.

The production Main and worker repair are unchanged. All original 115 intended
checks remain; the two cancellation checks raise the registered repaired
population to **117**. The corrected witness remains a constructed ordering,
not a reproduction of the earlier hosted actor schedule.

## Independent identity and strict-reader contract

The fixture blob is `80df5792fc82457ed9156bbbe3d1440015f15fbe`.
Its independently consumable source is
`4239af72e7cbd491e587bed1e407ac63727e4e91`, tree
`2bee3484bb8f1f71e76b031c2dc45cfadc865657`; only the fixture changes from its
independent predecessor. Local cumulative checkpoint
`f5dd71ed0b905cc19c3505ebe8066afa8069ab6b` reran the exact committed fixture:
117 checks, no failures, natural exit 0, confirmed cleanup and no engine leak
diagnostics. Those local executions do not qualify Windows or the final archive.

The cumulative reader requires all 117 checks and the recorded
`cancellation_consumption` observation. The reader also rejects the actual
`were leaked` diagnostic wording, including a standalone Canvas leak warning.
Earlier failures were already rejected by their accompanying ERROR/RID/resource
diagnostics; this closes the narrower standalone-warning case. Negative reader
tests preserve strict process, footer, observation and cleanup requirements.

The subsequent [paired campaign](response-retirement-paired-qualification.md)
executed this identical corrected fixture on both frozen production arms and
passed on Linux and Windows. The full cumulative and independent B campaigns
retain their original populations, source identities, time limits and failure
history; their actual outcomes are recorded in [the final ledger](cumulative-qualification.json).
