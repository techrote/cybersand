extends "res://tests/test_persistent_areas_workbench.gd"

# External qualification witness for the frozen product tree. It uses ordinary
# Play and travel; the controller's own bounded handoff pause remains observable.
const LiveRoutes = preload("res://scripts/persistent_area_connectivity.gd")
const LIVE_ROUTE := ["b","a","c","b","f","b","a","b","a"]
const LIVE_TICKS := 6
const MARKER := Vector2i(480,450)
var live_rows: Array[Dictionary] = []
var live_summary := {}


func configure_host() -> void:
	# This fixture directly consumes --persistent-expedition by constructing
	# Main, so the first subsequent launcher must not consume it a second time.
	set_meta("cybersand_launch_args_consumed",true)


func live_progress(label: String) -> Dictionary:
	var before := {"area":controller.active_area,"native_tick":int(host.latest_snapshot.tick_index),
		"game_tick":int(controller.clock.game_ticks),"serial":int(host.latest_snapshot.serial),
		"render_frames":Engine.get_frames_drawn(),"started_usec":Time.get_ticks_usec(),"paused":host.paused}
	if not check(not host.paused and controller.active_ready and not controller.busy,
		"ordinary Play is active before "+label): return {}
	if not await until(func() -> bool:
		return (int(host.latest_snapshot.tick_index)>=int(before.native_tick)+LIVE_TICKS
			and int(controller.clock.game_ticks)>int(before.game_tick)),
		"six actual native ticks and game-time progress during "+label,45000): return {}
	if graphical: await RenderingServer.frame_post_draw
	var after := {"area":controller.active_area,"native_tick":int(host.latest_snapshot.tick_index),
		"game_tick":int(controller.clock.game_ticks),"serial":int(host.latest_snapshot.serial),
		"render_frames":Engine.get_frames_drawn(),"ended_usec":Time.get_ticks_usec(),"paused":host.paused}
	if not check(after.area==before.area and not after.paused and int(after.serial)>int(before.serial)
		and (not graphical or int(after.render_frames)>int(before.render_frames)),
		"same active native area and rendering progress without fixture Pause during "+label): return {}
	return {"before":before,"after":after}


func live_travel(id: String) -> bool:
	var source := str(controller.active_area)
	if not check(id in LiveRoutes.adjacent(source,true),"live arrival uses authored route "+source+" to "+id): return false
	var source_progress := await live_progress("departure "+source+" to "+id)
	if source_progress.is_empty(): return false
	var request_paused := bool(host.paused)
	var requested_usec := Time.get_ticks_usec()
	if not check(not request_paused,"travel intent is requested while ordinary Play remains active"): return false
	if graphical:
		if not await click(controller.panel._area_buttons[id]): return false
	else:
		if not check(controller.request_travel(id),"live travel request accepted"): return false
	if not await operation_finished("live acknowledged travel "+source+" to "+id): return false
	var arrival: Dictionary=controller.metrics.operation_records.back().duplicate(true)
	if not check(controller.active_area==id and not host.paused and arrival.kind=="travel"
		and arrival.target_area==id and arrival.status=="completed" and not bool(arrival.cancel_requested),
		"acknowledged destination resumes Play through the product handoff"): return false
	var destination_progress := await live_progress("arrival "+id)
	if destination_progress.is_empty(): return false
	var cache: Dictionary=controller._cache.status(controller.clock)
	if not check(int(cache.pending_reservations)<=controller.AreaCache.MAX_RESERVATIONS
		and int(cache.used_bytes)+int(cache.reserved_bytes)<=int(cache.budget_bytes),
		"live arrival remains inside the configured retained and speculative budget"): return false
	var row := {"source":source,"target":id,"request_paused":request_paused,
		"request_usec":requested_usec,"source_progress":source_progress,"arrival":arrival,
		"destination_progress":destination_progress,"cache":cache}
	live_rows.append(row)
	print("GEN006_EXPEDITION_LIVE_ARRIVAL ",JSON.stringify(row))
	return true


func exercise_expedition_write() -> void:
	if not check(controller.active_area=="a" and host.paused and int(controller.clock.game_ticks)==0,
		"new isolated seven-area live witness begins at the exact initial frontier"): return
	if not check(FileAccess.get_sha256(get_script().resource_path)==OS.get_environment("GEN006_LIVE_FIXTURE_SHA256"),
		"external live fixture bytes match the supervisor receipt"): return
	if not await expedition_config({"prefetch":true}): return
	if not check(int(controller._cache_configuration.budget_bytes)==512*1024*1024
		and controller._cache_configuration.enabled,"live witness retains the accepted 512 MiB cache budget"): return
	if not check(await native_cell(MARKER)!=Setup.WALL,"live-route marker differs from the original native cell"): return
	if not check(bench.paint(MARKER,Setup.WALL),"ordinary persistent Wall marker admitted before Play"): return
	if not await until(func() -> bool: return not worker.paint_state().get("legacy_busy",false),
		"actual brush command drains before live native readback"): return
	if not check(await native_cell(MARKER)==Setup.WALL,"marker exists in the actual native World"): return
	var initial_materials := await native_materials(Rect2i(0,0,512,512))
	if initial_materials.is_empty(): return
	var initial_digest := material_digest(initial_materials.materials)
	var started := Time.get_ticks_usec()
	if not check(bench.toggle_pause(),"ordinary Play begins the repeated live expedition"): return
	for id: String in LIVE_ROUTE:
		if not await live_travel(id): return
	if not check(live_rows.size()==9 and controller.active_area=="a" and not host.paused,
		"nine actual live arrivals cover reversals and both authored shortcuts"): return
	if not check(bench.toggle_pause(),"ordinary Pause ends the complete live route"): return
	if not await until(settled,"active native owner settles after the live route"): return
	if not await expedition_config({"prefetch":false}): return
	if not await until(func() -> bool: return not controller._prefetch_busy and not controller._writeback.busy(),
		"speculative and writeback owners retire before the final durable observation"): return
	if not check(int(controller._cache.status().pending_reservations)==0,
		"completed live route has no stranded speculative reservation"): return
	if not check(await native_cell(MARKER)==Setup.WALL,"persistent edit survives repeated live departures and returns"): return
	var final_materials := await native_materials(Rect2i(0,0,512,512))
	if final_materials.is_empty(): return
	var final_digest := material_digest(final_materials.materials)
	if not check(final_digest!=initial_digest,"actual material cells evolve during the continuously played expedition"): return
	if not await save_current("live expedition final durable save"): return
	var ids := {}
	for id: String in AreaClock.EXPEDITION_IDS:
		var record: Dictionary=controller.manifest.areas[id]
		ids[id]={"native_sha256":record.native_sha256,"physical_hash":record.physical_hash,
			"completed_tick":record.completed_tick,"authored_source_sha256":record.authored_source_sha256,
			"authoring_sha256":record.authoring_sha256,"incarnation":record.incarnation}
	expected={"session_id":controller.manifest.session_id,"clock":controller.clock.duplicate(true),
		"areas":ids,"writer_pid":OS.get_process_id(),"marker":[MARKER.x,MARKER.y]}
	write_json(output.path_join("expected-live-reopen.json"),expected)
	live_summary={"route":LIVE_ROUTE,"elapsed_usec":Time.get_ticks_usec()-started,
		"initial_material_sha256":initial_digest,"final_material_sha256":final_digest,
		"native_game_ticks":int(controller.clock.game_ticks),"manifest":controller.manifest.duplicate(true),
		"cache":controller._cache.status(controller.clock),"scope":"Play remains requested throughout all nine transitions; the product briefly freezes native ownership for each safe handoff"}
	await screenshot("live-route-final-a")


func exercise_expedition_reopen() -> void:
	var loaded: Variant=JSON.parse_string(FileAccess.get_file_as_string(output.path_join("expected-live-reopen.json")))
	if not check(loaded is Dictionary and loaded.areas.size()==7 and loaded.areas.has_all(AreaClock.EXPEDITION_IDS),
		"fresh process receives exact seven-area live writer identities"): return
	expected=loaded
	if not check(int(expected.writer_pid)!=OS.get_process_id() and controller.active_area=="a" and host.paused
		and str(controller.manifest.session_id)==str(expected.session_id)
		and AreaClock.canonical(controller.clock)==AreaClock.canonical(expected.clock),
		"fresh process reopens the exact saved live world and accounted game time"): return
	for id: String in AreaClock.EXPEDITION_IDS:
		for key: String in expected.areas[id]:
			if not check(controller.manifest.areas[id][key]==expected.areas[id][key],
				"fresh process retains durable "+id+" "+key): return
	var restored: Dictionary=controller.manifest.duplicate(true)
	if not check(await native_cell(MARKER)==Setup.WALL,"fresh native A restores the persistent live-route edit"): return
	var game_before := int(controller.clock.game_ticks)
	if not await travel("b"): return
	if not check(int(controller.operation.plan_source_native_tick)==int(expected.areas.b.completed_tick),
		"subsequent travel resumes B from its saved live native frontier"): return
	if not await travel("a"): return
	if not check(int(controller.clock.game_ticks)==game_before and await native_cell(MARKER)==Setup.WALL,
		"fresh-process subsequent travel preserves game time and the live-route edit"): return
	live_summary={"writer_pid":expected.writer_pid,"initial_manifest":restored,
		"subsequent_route":["b","a"],"final_manifest":controller.manifest.duplicate(true)}
	await screenshot("live-route-fresh-reopen-a")


func _finish() -> void:
	if not output.is_empty():
		write_json(output.path_join("live-"+mode+".json"),{"schema":"gen006-live-expedition-witness-v1",
			"mode":mode,"pid":OS.get_process_id(),"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"external_fixture_sha256":OS.get_environment("GEN006_LIVE_FIXTURE_SHA256"),
			"checks_before_normal_exit":checks,"failures":failures,"graphical":graphical,
			"arrivals":live_rows,"summary":live_summary})
	await super._finish()
