extends "res://tests/test_persistent_areas_workbench.gd"

# Run only with an explicit isolated expedition profile. The supervisor owns
# process timeout/RSS observation; the parent observes real Main retirement.
# This fixture changes no native law or test gate. It makes one checkpoint
# temporarily unreadable as a regular file, restores its exact bytes, and
# exercises the product's real failure, cooldown, retry and pressure policies.


func _private_starts() -> int:
	return int(worker.persistent_prefetch_poll(0).get("private_preparations_started",-1))


func _restore_checkpoint(path: String, retained_path: String, digest: String) -> bool:
	var removed := DirAccess.remove_absolute(path)
	var restored := DirAccess.rename_absolute(retained_path,path)
	return check(removed==OK and restored==OK and FileAccess.get_sha256(path)==digest,
		"temporary read fault is removed and the exact immutable checkpoint is restored")


func exercise_expedition_write() -> void:
	if not check(controller.active_area=="a" and host.paused and int(controller.clock.game_ticks)==0,
		"adverse expedition starts with actual paused native A at tick zero"): return
	# Hold the scheduler's next sample while arranging the isolated OS fault.
	# Native simulation and the requested private operation retain their normal
	# execution paths; no ownership result or completion interval is fabricated.
	controller._last_prediction_msec=Time.get_ticks_msec()+120000
	if not await expedition_config({"enabled":true,"deferred":true,"background":false,
		"prefetch":true,"budget_bytes":512*1024*1024}): return
	var cold: Dictionary=controller._cache.prediction_observation("g")
	if not check(cold.residency=="COLD" and cold.can_prepare,
		"chemical laboratory has no WARM/HOT copy and fits the normal speculative reservation"): return
	var active_before: Dictionary=controller._cache.entry("a").hot.duplicate(true)
	var paint_before: Dictionary=worker.paint_state().duplicate(true)
	var manifest_before: Dictionary=controller.manifest.duplicate(true)
	var requests_before:=int(controller._io_metrics.prefetch_requests)
	var starts_before:=_private_starts()
	var path:=str(controller.profile_path).path_join(str(controller.manifest.areas.g.blob))
	var retained_path:=path+".adverse-held"
	var digest:=FileAccess.get_sha256(path)
	if not check(digest==str(controller.manifest.areas.g.sha256)
		and not FileAccess.file_exists(retained_path),"original G checkpoint has its admitted whole-file digest"): return
	phase("actual speculative checkpoint read refusal")
	if not check(DirAccess.rename_absolute(path,retained_path)==OK,
		"isolated G checkpoint is held for exact restoration"): return
	if not check(DirAccess.make_dir_absolute(path)==OK,
		"temporary nonregular checkpoint produces a real native storage read refusal"):
		check(DirAccess.rename_absolute(retained_path,path)==OK,"checkpoint restored after fault setup refusal")
		return
	var admitted: bool=controller.request_prefetch("g")
	check(admitted,"explicit G intent reaches the normal prediction controller")
	var completed:=false
	if admitted:
		completed=await until(func() -> bool: return not controller._prefetch_busy,
			"failed checkpoint read retires its controller operation",30000)
	# Restore even after a failed assertion, before ordinary Save/exit or any
	# later inventory can observe the qualification-only filesystem mutation.
	if not _restore_checkpoint(path,retained_path,digest) or not completed: return
	var failed: Dictionary=controller._prefetch_state.duplicate(true)
	var paint_after: Dictionary=worker.paint_state()
	if not check(failed.status=="deferred" and str(failed.message).begins_with("Destination read refused:"),
		"native storage refusal remains a visible deferred preparation"): return
	check(_private_starts()==starts_before and int(controller._io_metrics.prefetch_requests)==requests_before+1,
		"failed read allocates no private native World")
	check(controller._cache.entry("g").hot.is_empty() and controller._cache.entry("g").warm.is_empty()
		and int(controller._cache.status().pending_reservations)==0,
		"failed read leaves no destination authority or speculative reservation")
	check(controller.active_ready and not controller.busy and not controller._quarantined
		and not controller._store._quarantined and controller.manifest==manifest_before
		and controller._cache.entry("a").hot==active_before
		and int(paint_after.generation)==int(paint_before.generation)
		and int(paint_after.revision)==int(paint_before.revision)
		and int(paint_after.tick)==int(paint_before.tick),
		"retryable read refusal preserves the actual current native owner, state and durable manifest")
	var retry_after:=int(controller._prediction_retry_after.get("g",0))
	controller._sample_prediction(Time.get_ticks_msec())
	check(retry_after>Time.get_ticks_msec() and not controller._prefetch_busy
		and controller._prediction_selection.skipped.get("g","")=="retry cooldown"
		and int(controller._io_metrics.prefetch_requests)==requests_before+1,
		"restored checkpoint is not retried by an early automatic scheduler sample")
	samples.append({"kind":"prediction_read_failure","target":"g","checkpoint_sha256":digest,
		"active_handle":active_before.handle,"private_starts_before":starts_before,
		"private_starts_after":_private_starts(),"retry_after_msec":retry_after,
		"failure":failed,"cache":controller._cache.status(controller.clock)})
	phase("cooldown expires while active simulation continues")
	var game_before:=int(controller.clock.game_ticks)
	if not check(bench.toggle_pause(),"ordinary Play resumes current native A during cooldown"): return
	while Time.get_ticks_msec()<=retry_after: await process_frame
	if not check(int(controller.clock.game_ticks)>game_before
		and int(controller._cache.entry("a").hot.handle)==int(active_before.handle),
		"real current-world ticks continue while failed prediction waits"): return
	var retry_tick:=int(controller.clock.game_ticks)
	controller._sample_prediction(Time.get_ticks_msec())
	if not check(controller._prefetch_busy and controller._prediction_selection.selected_area=="g",
		"automatic scheduler retries the retained explicit destination after cooldown"): return
	if not await until(func() -> bool:
		return not controller._prefetch_busy and not controller._cache.entry("g").hot.is_empty(),
		"retry validates checkpoint and imports the actual private G owner",90000): return
	var prepared: Dictionary=controller._cache.entry("g").hot.duplicate(true)
	check(_private_starts()==starts_before+1 and int(controller._cache.status().pending_reservations)==0,
		"one successful retry imports one bounded owner and retires its reservation")
	check(controller.active_area=="a" and int(controller._cache.entry("a").hot.handle)==int(active_before.handle)
		and int(controller.clock.game_ticks)>retry_tick and not bool(prepared.active),
		"private retry permits active progression and never activates its destination")
	samples.append({"kind":"prediction_retry_with_live_simulation","game_tick_before":retry_tick,
		"game_tick_after":int(controller.clock.game_ticks),"prepared_receipt":prepared,
		"prediction":controller.metrics.prefetch_records.back().duplicate(true),
		"cache":controller._cache.status(controller.clock)})
	if not check(bench.toggle_pause(),"ordinary Pause stops active simulation before memory policy change"): return
	if not await until(settled,"native owner settles before pressure policy"): return
	phase("scalar memory preflight with active simulation")
	controller._last_prediction_msec=Time.get_ticks_msec()+120000
	if not await expedition_config({"budget_bytes":1024*1024,"prefetch":true}): return
	controller.request_cancel()
	var pressure: Dictionary=controller._cache.status(controller.clock)
	if not check(pressure.over_budget and int(pressure.hot_count)==1
		and int(pressure.pending_reservations)==0,
		"small retention budget preserves only the mandatory active native owner"): return
	requests_before=int(controller._io_metrics.prefetch_requests)
	starts_before=_private_starts()
	game_before=int(controller.clock.game_ticks)
	controller._last_prediction_msec=Time.get_ticks_msec()
	if not check(bench.toggle_pause(),"ordinary Play continues under memory pressure"): return
	var observed_until:=Time.get_ticks_msec()+2200
	while Time.get_ticks_msec()<observed_until: await process_frame
	var decision: Dictionary=controller._prediction_selection.duplicate(true)
	check(str(decision.get("selected_area",""))=="" and decision.get("skipped",{}).size()==3,
		"actual automatic scheduler skips all three A neighbours under pressure")
	for id: String in ["b","c","g"]:
		check(decision.get("skipped",{}).get(id,"")=="memory or publication pressure",
			"scalar preflight explains refusal for "+id)
	check(int(controller._io_metrics.prefetch_requests)==requests_before and _private_starts()==starts_before
		and int(controller._cache.status().pending_reservations)==0,
		"preflight refusal starts no preparation, allocation or reservation")
	check(controller.active_ready and not controller.busy and controller.active_area=="a"
		and int(controller.clock.game_ticks)>game_before
		and int(controller._cache.entry("a").hot.handle)==int(active_before.handle),
		"memory refusal leaves current native simulation progressing with the same owner")
	samples.append({"kind":"prediction_memory_preflight","game_tick_before":game_before,
		"game_tick_after":int(controller.clock.game_ticks),"decision":decision,
		"requests_before":requests_before,"requests_after":int(controller._io_metrics.prefetch_requests),
		"private_starts_before":starts_before,"private_starts_after":_private_starts(),
		"cache":controller._cache.status(controller.clock)})
	if not check(bench.toggle_pause(),"Pause after pressure observation"): return
	if not await until(settled,"native owner settles after memory pressure"): return
	controller._last_prediction_msec=Time.get_ticks_msec()+120000
	if not await expedition_config({"budget_bytes":512*1024*1024,"prefetch":false}): return
	await save_current("restored normal policy durably saves after read refusal and memory pressure")
	await screenshot("expedition-adverse-final")
