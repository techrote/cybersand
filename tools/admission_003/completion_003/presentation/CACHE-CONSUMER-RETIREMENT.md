# Retire inactive palette texture consumers

## Demonstrated defect

Candidate A `2d017008a96ad3878d8544fde251c521aed63e1a` actual Windows Main domain ABBA, run48064864448/job147475463771, retained the selected program for the first changed Step but restored it for the second. The inactive presentation cache could still hold the former current ImageTexture in its TextureRect. That native synchronous observer correctly prevents the immutable-publication certificate from trusting the callback set on the recycled slot.

A disabled cache no longer needs that drawable binding. Keeping it adds an unnecessary consumer and defeats otherwise valid repeated same-mask publications. This correction does not trust or allowlist the native TextureRect callback.

## Bounded correction

All three combined-cache retirement exits clear cache sampling/write flags, disable the target, and detach the inactive drawable texture. Side retirement similarly clears the actual side ABI, disables both targets, and detaches their drawables. Main's live drawable, current image and previous image remain bound. Ordinary and explicit full-history activation bind their exact planes before re-enabling draws.

A regional target frozen after a successful fill is still active. Its existing returned-fill and alias guards do not call retirement, so its texture remains bound. The original eight-cell halo, immutable current/previous bytes, 1048576-texel cap, default-OFF policy and revocation contracts are unchanged.

## Review and execution

Specialist2 independently reviewed the production diff and the R8/RG8 two-publication and reactivation controls. The existing lifecycle650 population remains intact with36 additive controls. All686 pass against the corrected helper; the exact same fixture against unchanged candidate A fails18 relevant assertions, including the missing second ping-pong retention.

The original139-check full-history resource control,54-check regional ownership,86-check prefix ownership, full18-row prepass,48-row/48-adverse full-history comparison,34-row fixed-region,12-row joint-domain and16-row prefix render controls all complete naturally with zero failures. Original tolerances, samples and watchdogs are unchanged. The prepass exercises disable/direct/re-enable on every row; full-history exercises retirement and reactivation across grid/raster and endpoint transitions; prefix coverage includes pending-fill shrink and foreign-write fallback.

[The local receipt](cache-retirement-controls.json) binds the exact helper, fixture, engine, independently supplied native input and raw log hashes. These Linux Mesa functional controls supply no Windows performance or final-source qualification. The next combined candidate must re-run actual Main changed Steps and original applications on its authenticated runtime.
