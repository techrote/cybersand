# Reviewed Wave checkpoint source transition

Programme PIXELBOATS-RENAISSANCE-001, Draft PR #816, recovered source commit
`efba120ddd86963bd8ca49cb02ab97dea665b5e6`, changes the protected consumer
`native/src/world_pressure.inc` from LF SHA-256
`70c617cea5556bb6121aba3b09af37ee7774fb6c08719dcf60b7042b72566817` to
`13b5a2eeaa9ae7ba426efb2d7804512e7e00cc20947dcdb1c1418d1515239707`.

This record admits only these reviewed source bytes. The catalogue JSON,
material IDs, descriptor values, reaction ordinals, compatibility lock and
existing source transition history are unchanged. A future change to this
protected file requires another separately pinned transition.

## Scope of the source review

The complete prefix before the persistence section is byte-identical to
predecessor `99a28299703b94bb4403b27c2cfcd88852e134f1`. That prefix contains
the numerical pressure integration and all existing physical hash streams.
The new code adds the explicit CYPS6 format for the already distinct Wave hash
version 6; Wave previously refused exact physical-state saves.

CYPS6 carries each Wave tuning field, retained face flux, per-cell head and
metadata required by sleeping regions, dry/clean certificates, chunk wake
state, round phase and launch backoff. It includes finite body occupancy and
the per-parcel coyote counter used by Wave spill. Native task pointers,
temporary worker outputs, redundant empty-region certificates and process
capacities are rebuilt rather than serialized.

All added writer fields are conditional on Wave. Format2..5 writer paths
retain their prior wire layout. The loader still refuses a saved/requested
Water-law mismatch, checks the existing integrity digest, and validates the
new extension/version flags, finite mask dimensions and sorted body IDs,
bounded flux/head fields and parcel grace. Existing Wave save-refusal tests
were replaced by round-trip assertions; legacy-image-with-Wave-request
refusals remain.

## Qualification boundaries

The original local implementation was compiled with diagnostic GCC -O0 and
passed two 180-tick capture plus 128-tick continuation fixtures, using four
workers before capture and one after restoration. Both retained exact
physical hashes and Water ledgers, with spill disabled and enabled, and
refused corrupted, truncated and unknown-format payloads.

The execution environment then became unavailable. The recovered source
named above was reconstructed from that implementation and the immutable
predecessor. Its formatting differs, its mask decoder additionally rejects
coordinate overflow, and its test also covers occupied-body variants. The
original passing output does not qualify these recovered bytes. Fresh CI
native, sanitizer, legacy-regression and Godot owner tests remain required.
The masked local rerun did not return before environment loss and is not
claimed as passing.

This implementation review identifies an additive persistence contract.
Independent adversarial review and physical Windows evaluation remain
separate release gates. Nothing here authorizes automatic mainline merge.
