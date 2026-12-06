extends "res://tests/test_living_landscapes_007_app.gd"

# Additional apparatus over unchanged authored application sources. Reopening
# here restores a seed recipe, not a mature live snapshot. Observe actual native
# biological change after reopening without requiring monotonic population gain.
const REOPEN_TICKS := 128
const REOPEN_SECONDS := 120
const ReopenWitnesses = preload("res://tests/megaflora_008_witnesses.gd")

func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	observed.living_landscapes_008_app_sha256 = FileAccess.get_sha256("res://tests/test_living_landscapes_008_app.gd")
	observed.living_landscapes_008_witnesses_sha256 = FileAccess.get_sha256("res://tests/megaflora_008_witnesses.gd")
	return observed

func megaflora_gallery(entries: Array) -> bool:
	for entry: Dictionary in entries:
		if not await super.megaflora_gallery([entry]): return false
		var id: String = entry.id
		# 007 writes its receipt to the final non-scene capture row. Bind that
		# actual receipt before another census appends more capture witnesses.
		var scene_index := ReopenWitnesses.bind_capture_receipt(witnesses, id)
		if not check(scene_index >= 0, "008 actual cut/reopen receipt binds its landscape: "+id): return false
		var extent := Vector2i(bench.applied.extent[0], bench.applied.extent[1])
		var before := await flora_census(extent)
		if before.is_empty(): return false
		if not check(before.megaflora_cells > 0 and before.megaflora_cells <= int(witnesses[scene_index].seed_edits),
			"008 reopened authored seed population, not mature state: "+id): return false
		var initial: Dictionary = worker.paint_state()
		var start_tick := int(initial.tick)
		var generation := int(initial.generation)
		var began := Time.get_ticks_usec()
		if not check(bench.toggle_pause() and not host.paused, "008 reopened ordinary Play starts: "+id): return false
		while int(worker.paint_state().tick) < start_tick+REOPEN_TICKS and Time.get_ticks_usec()-began < REOPEN_SECONDS*1000000:
			await process_frame
			if worker.has_failed(): break
		var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
		if not await pause_ack(): return false
		var final: Dictionary = worker.paint_state()
		if not check(not worker.has_failed() and int(final.generation) == generation and int(final.tick) >= start_tick+REOPEN_TICKS,
			"008 native evolution continues after authored reopen: "+id): return false
		var after := await flora_census(extent)
		if after.is_empty(): return false
		var changed := false
		for material: int in range(FIRST_FLORA, LAST_FLORA+1):
			changed = changed or int(before.counts[material]) != int(after.counts[material])
		if not check(changed, "008 native biological population changes after seed reopen: "+id): return false
		# The inherited 8 before/after frame pairs remain the registered population.
		# Record this additional evolution as an authoritative census witness.
		witnesses[scene_index]["post_reopen_evolution"] = {
			"native_backend":"CyberNativeCellWorld", "world_generation":generation,
			"first_tick":start_tick, "last_tick":int(final.tick),
			"requested_ticks":REOPEN_TICKS, "elapsed_seconds":elapsed,
			"watchdog_seconds":REOPEN_SECONDS, "counts_before":before, "counts_after":after,
			"biological_population_changed":changed, "exact_live_state_continuation_claimed":false}
	return failures.is_empty()
