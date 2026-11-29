extends "res://tests/test_workbench_netgraph.gd"
## Successor behavioral tests. The frozen graph geometry reference remains in
## test_workbench_netgraph.gd; these cases verify the new owner-facing controls.

func run() -> void:
	var metric := Model.new()
	var now: int = 1000000
	metric.reset(now)
	var values: Dictionary = observation(now, 0, 0)
	values.physical_step_count = 0
	values.engine_drawn_frames = 0
	metric.sample(now, values)
	for interval: int in range(1, 101):
		now += interval * 1000
		metric.observe_frame(now)
	values = observation(now, 100, 100)
	values.physical_step_count = 50
	values.engine_drawn_frames = 75
	metric.sample(now, values)
	var stats: Dictionary = metric.latest.frame_statistics
	check(stats.count == 100 and is_equal_approx(stats.p50_ms, 50.5), "callback distribution median uses actual intervals")
	check(is_equal_approx(stats.p95_ms, 95.05) and is_equal_approx(stats.p99_ms, 99.01), "p95 and p99 retain adverse callback tails")
	check(stats.stalls_over_50ms == 50 and stats.max_ms == 100.0, "stall count and peak remain visible")
	metric.reset(now)
	metric.sample(now, observation(now, 0, 0))
	for index: int in range(700):
		now += 10000
		metric.observe_frame(now)
	metric.sample(now, observation(now, 700, 700))
	check(metric.diagnostics().frame_history_size == 512 and metric.latest.frame_statistics.count == 512,
		"long callback observation has fixed 512-entry storage")
	check(metric.latest.frame_statistics.p99_ms == 10.0, "ring replacement retires old adverse intervals without hiding current ones")
	values = observation(now + 200000, 702, 701)
	values.physical_step_count = 51
	values.engine_drawn_frames = 76
	metric.sample(now + 200000, values)
	values = observation(now + 400000, 703, 701)
	values.physical_step_count = 53
	values.engine_drawn_frames = 81
	metric.sample(now + 400000, values)
	# The earlier in-window source was unavailable, so no interpolation through it.
	check(metric.latest.physics_steps_per_second < 0.0, "unavailable physical counter cannot create an invented rate")
	metric.reset(now)
	metric.sample(now + 200000, values)
	values.physical_step_count = 57
	values.engine_drawn_frames = 91
	metric.sample(now + 400000, values)
	check(metric.latest.physics_steps_per_second == 20.0 and metric.latest.engine_draws_per_second == 50.0,
		"physical completions and engine draw counters remain distinct")

	var host := FakeHost.new()
	var wb := FakeWorkbench.new()
	wb.host = host
	root.add_child(host)
	host.add_child(wb)
	host.add_child(host.world_view)
	host.world_view.size = Vector2(900, 480)
	var snapshot: RefCounted = host.latest_snapshot
	snapshot.physics_world_generation = 7
	snapshot.render_world_generation = 7
	snapshot.last_native_tick_world_generation = 7
	snapshot.backend_name = "native-phased"
	snapshot.tick_index = 0
	snapshot.published_usec = Time.get_ticks_usec()
	snapshot.last_native_tick_completed_usec = snapshot.published_usec
	var overlay := Overlay.new()
	overlay.mount(wb)
	await process_frame
	overlay.sample_now()
	check(overlay.presentation_mode() == "off" and overlay.diagnostic_snapshot().sampling_calls == 0,
		"OFF rejects accidental explicit collection and has zero observer work")
	overlay.set_presentation_mode("unregistered")
	check(overlay.presentation_mode() == "off", "unknown presentation mode cannot activate observer")
	for mode: String in ["micro", "compact", "expanded", "laboratory"]:
		overlay.set_presentation_mode(mode)
		overlay.set_process(false)
		var view: Dictionary = overlay.diagnostic_snapshot()
		check(view.mode == mode and view.observation_ceiling_hz == 5 and view.presentation_ceiling_hz == 2,
			"mode exposes its independent observation/presentation ceilings: " + mode)
		for line: String in view.lines:
			check(overlay._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Overlay.FONT_SIZE).x <= 302.0,
				"bounded telemetry row fits the configured width: " + line)
		check(overlay._history.is_empty() == (mode == "micro"), "Micro avoids geometry copying while other modes show histories: " + mode)
		await capture(overlay, "netgraph-mode-" + mode + ".png")
	overlay.set_ui_scale(1.5)
	check(overlay.scale == Vector2(1.5, 1.5) and overlay.position.x + overlay.size.x * 1.5 <= host.world_view.size.x,
		"independent UI scaling keeps the visible overlay inside the canvas")
	overlay.set_ui_scale(NAN)
	check(overlay.scale == Vector2(1.5, 1.5), "nonfinite saved scaling is refused")
	overlay.set_ui_scale(1.0)
	overlay.set_frozen(true)
	var frozen_stamp: int = overlay.diagnostic_snapshot().displayed_sample_usec
	var frozen_lines: PackedStringArray = overlay.diagnostic_snapshot().lines
	var next_sample: int = Time.get_ticks_usec() + 200000
	overlay.model.observe_frame(next_sample)
	overlay.sample_now(next_sample)
	check(overlay.model.latest.sample_usec == next_sample and overlay.diagnostic_snapshot().displayed_sample_usec == frozen_stamp,
		"freeze retains displayed snapshot while adverse/live observation continues")
	check(overlay.diagnostic_snapshot().lines == frozen_lines and frozen_lines[-1].contains("FROZEN"),
		"frozen presentation is explicitly labelled and does not drift")
	for frozen_mode: String in ["micro", "expanded", "laboratory"]:
		overlay.set_presentation_mode(frozen_mode)
		check(overlay.frozen and overlay.diagnostic_snapshot().displayed_sample_usec == frozen_stamp
			and overlay.diagnostic_snapshot().lines[-1].contains("FROZEN"),
			"frozen mode changes retain values and visible frozen disclosure: " + frozen_mode)
		check(overlay.diagnostic_snapshot().lines.size() == (2 if frozen_mode == "micro" else (10 if frozen_mode == "expanded" else 14)),
			"frozen mode changes recompose the expected presentation rows: " + frozen_mode)
		overlay.set_process(false)
	overlay.set_expanded(false)
	check(overlay.frozen and overlay.diagnostic_snapshot().lines.size() == 5 and overlay.diagnostic_snapshot().lines[-1].contains("FROZEN"),
		"legacy details toggle also preserves a correctly composed frozen presentation")
	var copied: Dictionary = overlay.diagnostic_snapshot()
	copied.latest.frame_statistics.p95_ms = 99999.0
	check(overlay.model.latest.frame_statistics.p95_ms != 99999.0, "diagnostic callers cannot mutate live nested percentile values")
	overlay.set_frozen(false)
	check(overlay.diagnostic_snapshot().displayed_sample_usec == next_sample,
		"unfreeze immediately presents the live observation")
	for index: int in range(32):
		overlay.bookmark("marker " + str(index))
	check(overlay._markers.size() == 16 and overlay._markers[0].label == "marker 16", "session markers evict oldest entries within a fixed bound")
	overlay.capture_snapshot("A")
	check(not overlay.compare_snapshot().available, "one capture cannot fabricate a comparison")
	overlay.capture_snapshot("B")
	check(overlay.compare_snapshot().available, "same-World observation snapshots compare descriptively")
	snapshot.physics_world_generation += 1
	overlay.sample_now(next_sample + 200000)
	overlay.capture_snapshot("new World")
	check(not overlay.compare_snapshot().available, "World replacement refuses a misleading before/after comparison")
	overlay.reset_observations()
	check(overlay._markers.is_empty() and not overlay.frozen and overlay._capture_a.is_empty(),
		"reset explicitly clears distributions, markers and comparisons")
	check(overlay.export_report("") == ERR_INVALID_PARAMETER, "export without explicit destination is refused")
	if OS.get_name() == "Linux":
		check(overlay.export_report("/dev/full") != OK, "full destination cannot report a successful diagnostic export")
	if not evidence_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(evidence_dir)
		var report_path: String = evidence_dir.path_join("observer-report.json")
		check(overlay.export_report(report_path) == OK, "explicit diagnostic export writes a bounded report")
		var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
		check(report is Dictionary and report.schema == "workbench-observer-report-v2" and report.scope.contains("passive"),
			"export remains a passive diagnostic document, separate from authored World data")
	overlay.set_presentation_mode("off")
	await process_frame
	check(not overlay.is_processing() and overlay.diagnostic_snapshot().sample_count == 0,
		"Off after extensive diagnostics retires collection work")
	host.queue_free()
	await process_frame
	if not evidence_dir.is_empty():
		var file := FileAccess.open(evidence_dir.path_join("netgraph-modes.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":1, "checks":checks, "failures":failures,
			"engine":Engine.get_version_info().string, "display_server":DisplayServer.get_name(),
			"captures":captures, "scope":"mode/precision/freeze/comparison controls; actual native performance separately qualified"}, "\t") + "\n")
		file.close()
	print("WB netgraph modes: %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)
