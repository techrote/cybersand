# ObjectShard chemistry: cumulative liquid-policy identity reconciliation

This is a test-domain correction for the cumulative candidate. No native
chemical law, physical state, default policy, material assignment or production
hash implementation changes. The original failed execution remains a failed
execution in the accompanying receipts.

## Observed failure and independent reproduction

The original `test_object_shard_chemistry` failed with `World activity/traversal
parity failed` on the cumulative native implementation. The hosted normal and
sanitized jobs in campaign `47257961362` both retained this failure. Local
execution reproduced it before any assertion was changed. Running the other
six ObjectShard binaries independently produced their original passing results;
the old aggregate target had stopped at the chemistry failure.

The original sixteen tuple/timing and complete quantity-ledger trajectories
still matched. All sixteen full physical-hash trajectories differed. Rebuilding
the actual original source `30e1cddd3d678456df10f52f7a2fb2210a9daaad`
reproduced every original tuple, accounting and raw physical oracle. These raw
tables remain unchanged in the executable test.

The cause is the construction identity bound by `World::physical_state_hash`.
The original default liquid policy has eleven assignments. Material Renaissance
adds exactly material IDs 135, 142, 144, 149 and 161 on their existing admitted
cellular family/reference variant. The first eleven assignments are identical.
The catalogue and capability identities also change, as required for the
expanded catalogue. This difference exists before the first native tick.

| Identity | Original source | Cumulative donor 7794b15d |
|---|---|---|
| Assignments | 11 | 16 |
| Serialized policy words | 55 | 70 |
| Catalogue SHA-256 | `82b5ab9a6e87ae817072390105052f8a5ac6d0ee22b3301cd973efdfc7fdbad3` | `ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257d` |
| Capability SHA-256 | `33c608f875e3d8b5730f1d3b81a54dbeff9579b433e061535610a8bfa276e237` | `c957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92` |
| Default policy SHA-256 | `4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a` | `a278664c10302a61f6b564344ef36e085a8ccdc77e4907e40629d9af4e9cccb8` |

## Exact comparison frontier

The fixture uses CYPS2 and an unconfigured transport policy. The reconciliation
retains every byte before the liquid-policy word count at byte 51. It excludes
only that four-byte count and its complete, independently checked policy
envelope: bytes `[51,275)` in the original state and `[51,335)` in the cumulative
state. It retains every subsequent byte up to the final 32-byte SHA-256 footer.
The footer is independently verified against the entire original serialized
state before comparison; it necessarily differs when the policy envelope
changes. No cell, epoch, activity, deadline, traversal, temperature, interest,
quantity or event bytes are discarded or rewritten.

The test refuses another format, a nonzero transport-envelope count, a malformed
policy extent, a serialized envelope different from the actual World policy,
or an invalid complete-state checksum. Its policy assertions are frozen
independently against the authenticated original and cumulative donor sources:
exact material IDs, family and variant assignments, empty parameter blocks,
policy version, catalogue digest, capability digest and canonical policy hash.
Unknown future policy changes fail instead of entering an open-ended exception.

Every initial and intermediate state contributes its normalized byte count and
all 32 SHA-256 bytes to a trajectory digest. The sixteen expected trajectories
were generated exclusively by executing the actual original engine. All 2,964
original and cumulative per-frame trace records are byte-identical, including
negative logical coordinates and the original 520-tick epoch-wrap case. Their
trace SHA-256 is
`c02cb5332b9ae6d9131c5481b33343f6b2e1b7e8d4a1e14d7f35f087f1c61a1d`.
The full cumulative physical hash also equals the retained literal byte-hash
oracle on every frame; the optimized hash is never replaced by a reduced hash.

Negative controls corrupt the full checksum, alter an excluded assignment with
a repaired checksum, change the transport layout, and alter included bytes in
pre-policy configuration, the semantic clock and terminal state. Every expected
refusal or digest change is required by the executable test.

## Qualification and retained observations

The cumulative chemistry test passes 7,778 checks in the normal build. This
includes the original actual World chemical-decision controls and all original
fixture populations. The accompanying JSON receipt records the normal and
sanitized executions, compiler flags, original failure, original-source oracle
execution, complete frame witnesses and independent specialist review.

The initial local parallel sanitizer compilation was killed while compiling
the large World translation unit. That incomplete build is retained as an
infrastructure observation. Its bounded retry compiles that translation unit
serially with `-g1` instead of `-g`, preserving `-O1`, AddressSanitizer,
UndefinedBehaviorSanitizer and frame pointers. This changes debug-information
volume, not checks or native simulation behavior.

LeakSanitizer then refused the local ptraced execution environment with a fatal
error. That seven-suite execution is abnormal and INCONCLUSIVE, including any
assertions printed before process termination. A distinct execution disables
only leak detection and retains AddressSanitizer/UndefinedBehaviorSanitizer;
its result cannot establish leak freedom or replace hosted full sanitizer
qualification. Both original outputs are preserved separately.

Both aggregate ObjectShard Makefile targets now execute all seven original
binaries and return nonzero if any fails. A retained negative control ran the
uncorrected chemistry binary through the new aggregate target: chemistry failed,
the four subsequent suites still executed, and `make` returned nonzero.

Specialist A independently inspected the byte boundaries, complete policy
definitions, every per-frame witness, frozen original trajectory constants and
unchanged original raw table. The separate independent review receipt records
that result. This closes the identified source-domain mismatch for these
sixteen chemistry fixtures. It does not establish unrelated material maturity,
mechanical CCD, throughput parity, coherent reconstruction or owner acceptance.

## Reproduction

The normal cumulative target remains `make objectshard-test`, and sanitizer
qualification remains `make objectshard-sanitize`. Defining
`OBJECTSHARD_CONTINUATION_TRACE` when compiling the chemistry fixture emits one
JSON record for every initial and intermediate serialized continuation.

To reproduce original-source witnesses, compile the same chemistry fixture with
`OBJECTSHARD_BASELINE_ORACLE` against the original source's World, material rules,
scheduler geometry and settled discovery implementations and headers. This mode
requires the frozen original policy identity and original raw physical oracles;
it cannot certify an arbitrary source by skipping comparisons. The fixture's
recipe, population, cadence, tick count and original tuple/accounting tables are
unchanged in both modes.
