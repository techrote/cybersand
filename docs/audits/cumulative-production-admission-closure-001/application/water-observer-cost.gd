extends "res://tests/test_workbench_water_composition_native.gd"

var profile_rows: Array[Dictionary] = []

func percentile(values: Array[float], fraction: float) -> float:
	var ordered := values.duplicate()
	ordered.sort()
	return ordered[mini(ordered.size()-1, int(ceil(float(ordered.size())*fraction))-1)]

func profile_frames(label: String, count: int) -> void:
	var times: Array[float] = []
	var before_tick: int = host.physical_actor_session.tick
	var before_native: int = snapshot().tick_index
	var start := Time.get_ticks_usec()
	var last := start
	for index: int in range(count):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(float(now-last)/1000.0)
		last=now
	var row: Dictionary = {"label":label,"frames":count,"seconds":float(last-start)/1000000.0,
		"p50_ms":percentile(times,0.50),"p95_ms":percentile(times,0.95),
		"p99_ms":percentile(times,0.99),"worst_ms":times.max(),
		"actor_tick_before":before_tick,"actor_tick_after":host.physical_actor_session.tick,
		"native_tick_before":before_native,"native_tick_after":snapshot().tick_index,
		"observer_connected":RenderingServer.frame_post_draw.is_connected(observe_frame),
		"frame_valid":host.workbench_presentation_frame.get("valid",false),
		"water_proofs":host.workbench_presentation_frame.get("water_proofs",{}).size(),
		"stored_observations":observations.size(),"pid":OS.get_process_id()}
	profile_rows.append(row)
	print("WATER_OBSERVER_PROFILE ",JSON.stringify(row))
	var stream := FileAccess.open(OS.get_environment("CYBERSAND_WATER_PROFILE_OUTPUT"),FileAccess.WRITE)
	stream.store_string(JSON.stringify({"diagnostic_only":true,"rows":profile_rows,"failures":failures},"  "))
	stream.close()

func _run() -> void:
	var loaded: Control = load("res://main.tscn").instantiate()
	loaded.set_script(FocusHost)
	host=loaded
	root.add_child(host)
	root.size=Vector2i(1280,800)
	RenderingServer.frame_post_draw.connect(observe_frame)
	RenderingServer.frame_pre_draw.connect(record_stock_draw)
	host.workbench_presentation_submitted.connect(record_atomic_draw)
	if not await until(func() -> bool: return host.shared_workbench != null and not host.shared_workbench.applied.is_empty(),90000):
		quit(2)
		return
	ui=host.shared_workbench
	if not await install() or not await pause_owner():
		quit(3)
		return
	stage="diagnostic_paused_water"
	await profile_frames("warmup_original_observer",60)
	for label: String in ["observer_on_1","observer_off_1","observer_off_2","observer_on_2"]:
		if label.begins_with("observer_off"):
			if RenderingServer.frame_post_draw.is_connected(observe_frame): RenderingServer.frame_post_draw.disconnect(observe_frame)
		else:
			if not RenderingServer.frame_post_draw.is_connected(observe_frame): RenderingServer.frame_post_draw.connect(observe_frame)
		await profile_frames(label,60)
	if RenderingServer.frame_post_draw.is_connected(observe_frame): RenderingServer.frame_post_draw.disconnect(observe_frame)
	RenderingServer.frame_pre_draw.disconnect(record_stock_draw)
	host.workbench_presentation_submitted.disconnect(record_atomic_draw)
	host.queue_free()
	await process_frame
	print("WATER_OBSERVER_DIAGNOSTIC_COMPLETE ",JSON.stringify({"failures":failures,"rows":profile_rows.size()}))
	quit(0 if failures.is_empty() else 1)
