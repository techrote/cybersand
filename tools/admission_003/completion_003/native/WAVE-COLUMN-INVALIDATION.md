# Exact deferred column invalidation — isolated candidate

This candidate starts from source `2a74964be045636db367a83e5355a209f8ef10d3` (F). It changes only `native/src/world.cpp` and `native/src/world_wave.inc` in production. It is experimental and unselected until differential physical traces, original native populations, measured application benefit and final-source qualification support integration.

## Demonstrated path and correction

The original Megatransect observation found native Wave column work to be a major cost. Native phased workers already record the inclusive local x/y bounds of every mutated cell in bounded `JobEffects`. The owner merges those effects after its worker barrier. The existing merge discarded that precise x information and requested a complete dry-column reset for both halves of each touched chunk.

The candidate retains the exact x union in two fixed `uint64_t` words inside each private `WaveChunk`. There is no allocation, new user setting, changed cadence, altered physical law or reduced simulation population. The original `woken`, `clean`, `empty_derived` and `dry_reset` writes remain unchanged. The fixed16-byte private storage is accounted through the existing `sizeof(WaveChunk)` storage accounting.

An exact mask is recorded only for the existing bounded deferred-effect rectangle in chunks of at most128 columns. This includes the original Workbench's128-column native chunks; its64-cell scheduling cores are a distinct geometry. Unknown writes, ordinary owner edits, reset, mask and region changes use the original generic wake and set every bit. A later precise write cannot narrow an already pending unknown wake. Multiple precise effects union their bits. Each column task reads and retires only its own half's word, after the existing owner/worker barrier. A full64-bit range uses the explicit all-ones value and never evaluates a shift by64.

## Eligibility and physical equivalence

At the original column-reset point, unchanged original dry/inert marks can survive only when all these existing facts hold: the chunk has at most128 columns; the currently selected half covers every row and the whole half width; no occupied body mask exists; and the prior flux barrier's `zero_flux` proof says every outgoing face in the half is zero. Every other case executes the literal original whole-half clear. `CYBERSAND_WAVE_VERIFY_NOWET` always executes that literal clear as an independent reference.

The zero-flux condition is necessary. The original scatter clears retained outgoing flux when a column becomes newly dry; retaining an old mark without that condition could retain fractional flux. In eligible halves those faces are already zero, so the original retirement has no effect. Changed columns still lose both marks and execute the original column, flux and apply laws. Positive Water writes and generic owner/mask/region transitions still invalidate their original marks. Cross-chunk inflow and overfill keep their original full fallbacks.

The original dry mark can include Oil. A live Oil nomination requires positive Water below that lid in the vertical group, which makes at least one chunk's dry mark zero and prevents the existing all-chunks-dry skip. No nomination, pressure law, flux pass, body impulse, falling counter, material/state mutation or publication is removed. The physical hash still includes the original `dry_reset`, dry, clean, flux, weight and metadata fields; the new pending words convey only redundant invalidation bounds and are never serialized or hashed.

## Required evidence

The unchanged original Wave and spill suites must run against both frozen F and the candidate with identical compiler inputs and flags. Retain the two historical spill pin failures already reproduced at D/E under pinned GCC13; do not replace their pins or reclassify their original verdicts.

`test_wave_column_invalidation.cpp` is an additive differential observer. It compares every physical/state/content and Water/body-effect checkpoint across chunk sizes32,64,128 and256, real deferred Sand/Oil/flora mutations, half/chunk boundaries, sequences of owner/deferred writes, partial/full selection, body-mask entry/removal, wet/dry scenes and cleared/reconstructed worlds. It records actual selected core bounds and storage bytes separately. Execute the unchanged observer against frozen F, normal candidate and the candidate with the literal NOWET path, for1/4/12 workers. Existing original empty-derived, signed-mask and body-boundary traces remain independent controls. Sequence labels alone do not prove that two wakes overlap while the same reset is pending; diagnostic counts must identify any such overlap actually exercised.

A separate explicitly diagnostic frozen-source copy must prove that the normal eligibility actually retains at least one untouched nonzero mark. An all-fallback trace is insufficient. Its identical scientific rows must still match frozen F and the literal candidate. Such a hit witness provides no timing or original application credit. Any meaningful performance claim requires the unchanged original workload and balanced same-host execution after scientific parity.

Any integration needs a new separately named ordered source-admission record for these exact two paths. The earlier frozen E admission hashes and historical requirements remain unchanged.

The first committed prototype used two32-bit words and stopped at64-column chunks. Its948-row1/4/12-worker differential traces matched all physical fields, with an exact8-byte-per-chunk storage increase, but it could not affect the original128-column application. It remains an unselected historical prototype. The current128-column carrier requires fresh qualification and no prior prototype pass is transferred.
