extends "res://tests/test_workbench_netgraph.gd"
## Successor behavioral tests. The frozen graph geometry reference remains in
## test_workbench_netgraph.gd; these cases verify the new owner-facing controls.

var cadence_receipts: Array[Dictionary] = []


func scheduled_presentation_cases(overlay: Control, snapshot: RefCounted) -> void:
	# Exercise the production observation scheduler at its exact boundary with
	# positive monotonic epochs, independently of the visible refresh interval.
	var schedule_model := Model.new()
	schedule_model.reset(1000000)
	schedule_model.sample(1000000, observation(1000000, 0, 0))
	var early_due: bool = schedule_model.observe_frame(1199999)
	var boundary_due: bool = schedule_model.observe_frame(1200000)
	check(not early_due and boundary_due, "observation remains due at 200ms, not at the basic display interval")
	schedule_model.sample(1200000, observation(1200000, 1, 1))
	check(schedule_model.history().times_usec == PackedInt64Array([1000000, 1200000])
		and schedule_model.diagnostics().frame_history_size == 2,
		"sampling retains both real callback intervals and its separate timestamped history")

	snapshot.published_usec = Time.get_ticks_usec()
	snapshot.last_native_tick_completed_usec = snapshot.published_usec
	overlay.set_presentation_mode("compact")
	overlay.set_process(false)
	var display_before: Dictionary = overlay.diagnostic_snapshot()
	var compact_now: int = Time.get_ticks_usec()
	# run() has already established a positive earlier epoch. Seed one old
	# observation, then invoke the real scheduled callback between display slots.
	overlay.model.reset(compact_now - 1000000)
	overlay.sample_now(compact_now - 1000000, false, false)
	overlay._last_present_usec = compact_now - 600000
	snapshot.simulation_failed = true
	snapshot.last_tick_error = "cadence fixture refusal"
	var before: Dictionary = overlay.diagnostic_snapshot()
	overlay._process(0.0)
	var between: Dictionary = overlay.diagnostic_snapshot()
	check(between.sampling_calls == before.sampling_calls + 1
		and between.presentation_calls == before.presentation_calls,
		"Compact samples between its fixed 1Hz presentations after the former 2Hz boundary")
	check(between.latest.observation_profile == "core" and between.latest.state == "BLOCK"
		and between.latest.reason == "cadence fixture refusal"
		and between.displayed_sample_usec == display_before.displayed_sample_usec
		and between.lines == display_before.lines,
		"new adverse Compact observations stay live without an undisclosed extra presentation")
	check(between.latest.frame_statistics.available and between.latest.frame_statistics.count == 1
		and between.latest.frame_statistics.max_ms >= 1000.0
		and between.latest.frame_statistics.stalls_over_50ms == 1
		and overlay.model.history().times_usec[-1] == between.latest.sample_usec,
		"Compact keeps the actual adverse interval, percentiles and history while its display waits")
	overlay._last_present_usec = Time.get_ticks_usec() - 1000000
	overlay._process(0.0)
	var presented: Dictionary = overlay.diagnostic_snapshot()
	check(presented.presentation_calls == before.presentation_calls + 1
		and presented.displayed_sample_usec == presented.latest.sample_usec
		and presented.lines[1].contains("BLOCK")
		and presented.lines[-1].contains("obs<=5Hz view<=1Hz")
		and presented.observation_ceiling_hz == 5 and presented.presentation_ceiling_hz == 1,
		"Compact presents the latest adverse observation at its disclosed 1Hz boundary")
	cadence_receipts.append({"mode":"compact", "scheduled_sample_delta":between.sampling_calls - before.sampling_calls,
		"between_display_delta":between.presentation_calls - before.presentation_calls,
		"between_display_elapsed_usec":between.latest.sample_usec - (compact_now - 600000),
		"live_state":between.latest.state, "retained_display_sample_usec":between.displayed_sample_usec,
		"live_sample_usec":between.latest.sample_usec, "frame_statistics":between.latest.frame_statistics,
		"due_display_delta":presented.presentation_calls - before.presentation_calls,
		"footer":presented.lines[-1], "observation_ceiling_hz":presented.observation_ceiling_hz,
		"presentation_ceiling_hz":presented.presentation_ceiling_hz})
	snapshot.simulation_failed = false
	snapshot.last_tick_error = ""
	var explicit_before: Dictionary = overlay.diagnostic_snapshot()
	overlay.sample_now()
	var explicit_after: Dictionary = overlay.diagnostic_snapshot()
	check(explicit_after.sampling_calls == explicit_before.sampling_calls + 1
		and explicit_after.presentation_calls == explicit_before.presentation_calls + 1
		and explicit_after.latest.observation_profile == "full" and explicit_after.latest.exchange_ms >= 0.0,
		"explicit Compact refresh remains immediate and gathers full details between scheduled slots")

	for mode: String in ["expanded", "laboratory"]:
		overlay.set_presentation_mode(mode)
		overlay.set_process(false)
		var detailed_now: int = Time.get_ticks_usec()
		overlay.model.reset(detailed_now - 1000000)
		overlay.sample_now(detailed_now - 1000000, false, false)
		overlay._last_present_usec = detailed_now - 600000
		var detailed_before: Dictionary = overlay.diagnostic_snapshot()
		overlay._process(0.0)
		var deferred: Dictionary = overlay.diagnostic_snapshot()
		check(deferred.sampling_calls == detailed_before.sampling_calls + 1
			and deferred.presentation_calls == detailed_before.presentation_calls
			and deferred.scheduled_phase_deferrals == detailed_before.scheduled_phase_deferrals + 1
			and deferred.presentation_deferred,
			"coincident detailed acquisition defers presentation by one callback: " + mode)
		# Even if the next callback is also sample-due after host preemption,
		# presentation may not defer again.
		overlay._process(0.0)
		var detailed_after: Dictionary = overlay.diagnostic_snapshot()
		check(detailed_after.sampling_calls >= detailed_before.sampling_calls + 1
			and detailed_after.presentation_calls == detailed_before.presentation_calls + 1
			and not detailed_after.presentation_deferred,
			"detailed presentation completes on the next callback: " + mode)
		check(detailed_after.latest.observation_profile == "full"
			and detailed_after.latest.detail_status == "observed" and detailed_after.latest.exchange_ms >= 0.0
			and detailed_after.latest.frame_statistics.available
			and detailed_after.observation_ceiling_hz == 5 and detailed_after.presentation_ceiling_hz == 2
			and detailed_after.lines[-1].contains("obs<=5Hz view<=2Hz"),
			"detailed mode retains full metrics, percentiles and disclosed 2Hz presentation: " + mode)
		cadence_receipts.append({"mode":mode, "scheduled_sample_delta":deferred.sampling_calls - detailed_before.sampling_calls,
			"due_display_delta":detailed_after.presentation_calls - detailed_before.presentation_calls,
			"phase_deferrals":detailed_after.scheduled_phase_deferrals - detailed_before.scheduled_phase_deferrals,
			"phase_fallbacks":detailed_after.scheduled_phase_fallbacks - detailed_before.scheduled_phase_fallbacks,
			"observation_profile":detailed_after.latest.observation_profile,
			"footer":detailed_after.lines[-1], "observation_ceiling_hz":detailed_after.observation_ceiling_hz,
			"presentation_ceiling_hz":detailed_after.presentation_ceiling_hz})
	overlay.set_presentation_mode("micro")
	overlay.set_process(false)


func chronological_history_cases() -> void:
	# Independent scalar traversal of the original ring semantics. Cover empty,
	# partial, full and repeatedly wrapped populations, with unavailable values.
	var ring := Model.new()
	var now: int = 1000000
	ring.reset(now)
	for index: int in range(2 * Model.CAPACITY + 7):
		if index in [0, 1, Model.CAPACITY - 1, Model.CAPACITY, Model.CAPACITY + 1, 2 * Model.CAPACITY, 2 * Model.CAPACITY + 6]:
			var expected_times := PackedInt64Array()
			var expected_frames := PackedFloat64Array()
			var expected_native := PackedFloat64Array()
			var expected_publications := PackedFloat64Array()
			for offset: int in range(ring._count):
				var slot: int = posmod(ring._next - ring._count + offset, Model.CAPACITY)
				expected_times.append(ring._times[slot])
				expected_frames.append(ring._frame_peaks[slot])
				expected_native.append(ring._native_rates[slot])
				expected_publications.append(ring._publication_rates[slot])
			var history: Dictionary = ring.history()
			check(history.times_usec == expected_times and history.frame_peak_ms == expected_frames
				and history.native_steps_per_second == expected_native
				and history.material_publications_per_second == expected_publications,
				"packed history matches scalar oracle at population " + str(index))
			if not expected_times.is_empty():
				var copy: PackedInt64Array = history.times_usec
				copy[0] = -999
				check(ring.history().times_usec == expected_times, "returned history cannot alter the live ring")
		now += Model.REFRESH_USEC + index % 3
		ring.observe_frame(now)
		var values: Dictionary = observation(now, index, index)
		if index % 7 == 0:
			values.erase("material_serial")
		ring.sample(now, values)
	ring.reset(now)
	check(ring.history().times_usec.is_empty(), "reset exposes no retired ring entries")


func scalar_frame_statistics(ring: RefCounted, now: int) -> Dictionary:
	# Independent full oldest-first scan: do not share the candidate's early
	# exit or traversal order when deciding which callback values are eligible.
	var ordered := PackedFloat64Array()
	var first: int = now
	var stalls: int = 0
	for offset: int in range(ring._frame_count):
		var slot: int = posmod(ring._frame_next - ring._frame_count + offset, Model.FRAME_CAPACITY)
		if now - ring._frame_times[slot] > Model.FRAME_WINDOW_USEC:
			continue
		ordered.append(ring._frame_intervals[slot])
		first = mini(first, ring._frame_times[slot] - int(ring._frame_intervals[slot] * 1000.0))
		stalls += int(ring._frame_intervals[slot] > 50.0)
	ordered.sort()
	var percentiles := PackedFloat64Array([-1.0, -1.0, -1.0])
	if not ordered.is_empty():
		var fractions := PackedFloat64Array([0.5, 0.95, 0.99])
		for index: int in range(fractions.size()):
			var position: float = float(ordered.size() - 1) * fractions[index]
			percentiles[index] = lerpf(ordered[int(floor(position))], ordered[int(ceil(position))], position - floor(position))
	return {"available":not ordered.is_empty(), "count":ordered.size(),
		"p50_ms":percentiles[0], "p95_ms":percentiles[1], "p99_ms":percentiles[2],
		"max_ms":ordered[-1] if not ordered.is_empty() else -1.0,
		"stalls_over_50ms":stalls, "window_seconds":float(now - first) / 1000000.0, "sample_usec":now}


func check_frame_statistics(ring: RefCounted, now: int, label: String) -> void:
	var expected: Dictionary = scalar_frame_statistics(ring, now)
	var before_times: PackedInt64Array = ring._frame_times.duplicate()
	var before_intervals: PackedFloat64Array = ring._frame_intervals.duplicate()
	var before_count: int = ring._frame_count
	var before_next: int = ring._frame_next
	ring._refresh_frame_statistics(now)
	check(ring.frame_statistics == expected, "statistics match complete scalar population: " + label)
	check(ring._frame_times == before_times and ring._frame_intervals == before_intervals
		and ring._frame_count == before_count and ring._frame_next == before_next,
		"statistics refresh preserves stored callbacks: " + label)


func frame_statistics_tail_cases() -> void:
	var ring := Model.new()
	var now: int = 1000000
	ring.reset(now)
	check_frame_statistics(ring, now, "empty")
	var deltas := PackedInt64Array([1, 999, 1001, 16667, 33333, 49999, 50000, 50001, 100000, 225000, 1000000])
	for index: int in range(3200):
		var interval: int = 16667 if index < 800 else (225000 if index < 1600 else deltas[(index * 7 + index / 11) % deltas.size()])
		now += interval
		ring.observe_frame(now)
		if index < 20 or index % 113 == 0 or index in [510, 511, 512, 1023, 1024, 2047, 2048, 3199]:
			check_frame_statistics(ring, now, str(index))
			check_frame_statistics(ring, now + Model.FRAME_WINDOW_USEC, "inclusive cutoff " + str(index))
			check_frame_statistics(ring, now + Model.FRAME_WINDOW_USEC + 1, "expired " + str(index))
		if index in [1600, 2300]:
			now += 2 * Model.FRAME_WINDOW_USEC
			ring.observe_frame(now)
			check_frame_statistics(ring, now, "long gap " + str(index))
		if index == 2700:
			now -= 5
			ring.observe_frame(now)
			check_frame_statistics(ring, now, "clock rollback")
	check_frame_statistics(ring, now, "final wrapped population")


func run() -> void:
	chronological_history_cases()
	frame_statistics_tail_cases()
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
	var profiled := Model.new()
	var profile_now: int = 1000000
	profiled.reset(profile_now)
	var detailed: Dictionary = observation(profile_now, 0, 0)
	detailed.exchange_ms = 2.5
	detailed.active_blocks = 17
	profiled.sample(profile_now, detailed)
	check(profiled.latest.observation_profile == "full" and profiled.latest.exchange_ms == 2.5,
		"legacy observation callers retain complete detailed semantics")
	for bucket: int in range(1, 97):
		if bucket == 90:
			profile_now += 200000
			profiled.observe_frame(profile_now)
		else:
			for frame: int in range(4):
				profile_now += 50000
				profiled.observe_frame(profile_now)
		var essential: Dictionary = observation(profile_now, bucket, bucket * 2)
		essential.observation_profile = "micro"
		essential.exchange_ms = 9.0
		profiled.sample(profile_now, essential)
	check(profiled.latest.observation_profile == "micro" and profiled.latest.exchange_ms < 0.0
		and profiled.latest.active_blocks < 0 and profiled.latest.detail_status == "unavailable_in_micro",
		"Micro retires prior/unused detailed fields rather than presenting stale values")
	check(not profiled.latest.frame_statistics.available and profiled.latest.frame_statistics.p99_ms < 0.0,
		"Micro discloses uncomputed percentiles while retaining actual intervals")
	var micro_history: Dictionary = profiled.history()
	check(micro_history.times_usec.size() == 96 and micro_history.times_usec[-1] - micro_history.times_usec[0] == 95 * 200000
		and micro_history.native_steps_per_second[-1] == 5.0 and micro_history.material_publications_per_second[-1] == 10.0,
		"Micro keeps all96 real timestamped native/publication observations at unchanged5Hz ceiling")
	var frame_count_before: int = profiled.diagnostics().frame_history_size
	var core: Dictionary = observation(profile_now, 96, 192)
	core.observation_profile = "core"
	profiled.sample(profile_now, core)
	check(profiled.latest.frame_statistics.available and profiled.latest.frame_statistics.max_ms == 200.0
		and profiled.latest.frame_statistics.stalls_over_50ms == 1
		and profiled.diagnostics().frame_history_size == frame_count_before,
		"detailed percentile recomputation includes the real adverse interval observed duringMicro")
	check(profiled.latest.exchange_ms < 0.0 and profiled.latest.detail_status == "unavailable_in_core",
		"Compact core keeps percentiles without fabricating expanded-only observations")
	core.observation_profile = "full"
	core.exchange_ms = 3.5
	profiled.sample(profile_now, core)
	check(profiled.latest.exchange_ms == 3.5 and profiled.latest.detail_status == "observed",
		"explicit full observation restores actual detailed values")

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
		check(view.mode == mode and view.observation_ceiling_hz == 5 and view.presentation_ceiling_hz == (1 if mode in ["micro", "compact"] else 2),
			"mode exposes its independent observation/presentation ceilings: " + mode)
		for line: String in view.lines:
			check(overlay._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Overlay.FONT_SIZE).x <= 302.0,
				"bounded telemetry row fits the configured width: " + line)
		check(overlay._history.is_empty() == (mode == "micro"), "Micro avoids geometry copying while other modes show histories: " + mode)
		await capture(overlay, "netgraph-mode-" + mode + ".png")
	overlay.set_presentation_mode("micro")
	overlay.set_process(false)
	# Negative explicit timestamps are the production "use current time"
	# sentinel. Ensure this fast fixture has a positive earlier sample epoch.
	while Time.get_ticks_usec() < 1200000:
		await process_frame
	var periodic_now: int = Time.get_ticks_usec()
	overlay.model.reset(periodic_now - 1000000)
	overlay.sample_now(periodic_now - 1000000, false, false)
	var presentations_before: int = overlay.diagnostic_snapshot().presentation_calls
	var samples_before: int = overlay.diagnostic_snapshot().sampling_calls
	overlay._last_present_usec = periodic_now - 600000
	overlay._process(0.0)
	check(overlay.diagnostic_snapshot().presentation_calls == presentations_before
		and overlay.diagnostic_snapshot().sampling_calls > samples_before,
		"Micro keeps actual scheduled observation while its fixed1Hz display is not yet due")
	overlay._last_present_usec = Time.get_ticks_usec() - 1000000
	overlay._process(0.0)
	check(overlay.diagnostic_snapshot().presentation_calls == presentations_before + 1
		and overlay.diagnostic_snapshot().lines[-1].contains("ui<=1Hz"),
		"Micro presents at its disclosed1Hz interval without changing observation cadence")
	scheduled_presentation_cases(overlay, snapshot)
	var state_now: int = Time.get_ticks_usec() + 4000000
	snapshot.published_usec = state_now
	snapshot.last_native_tick_completed_usec = state_now - 1000
	snapshot.simulation_time_ms = 1.0
	overlay.sample_now(state_now, false, false)
	check(overlay.model.latest.state == "RUN", "Micro fresh native completion reports RUN")
	snapshot.last_native_tick_completed_usec = state_now - 3000000
	overlay.sample_now(state_now + 1, false, false)
	check(overlay.model.latest.state == "WAIT", "Micro fresh mailbox with old native completion reports WAIT")
	snapshot.simulation_time_ms = 1000.0
	overlay.sample_now(state_now + 2, false, false)
	check(overlay.model.latest.state == "RUN", "Micro retains the four-times-long-tick completion grace")
	snapshot.published_usec = state_now - 3000000
	overlay.sample_now(state_now + 3, false, false)
	check(overlay.model.latest.state == "STALE" and overlay.model.latest.native_steps_per_second < 0.0,
		"Micro stale owner snapshots suppress current native throughput")
	snapshot.simulation_failed = true
	snapshot.last_tick_error = "native fixture failure"
	overlay.sample_now(state_now + 4, false, false)
	check(overlay.model.latest.state == "BLOCK" and overlay.model.latest.reason == "native fixture failure",
		"Micro explicit native failure has priority over stale observations")
	snapshot.simulation_failed = false
	snapshot.last_tick_error = ""
	snapshot.published_usec = Time.get_ticks_usec()
	snapshot.last_native_tick_completed_usec = snapshot.published_usec
	snapshot.simulation_time_ms = 1.0
	host.tower_context.workbench_refusal = "owner fixture refusal"
	overlay.sample_now(-1, false, false)
	check(overlay.model.latest.state == "BLOCK" and overlay.model.latest.reason == "owner fixture refusal",
		"Micro retains explicit ownership refusal disclosure")
	host.tower_context.clear()
	overlay.sample_now(-1, true, false)
	var pure_count: int = overlay.model.sample_count
	var pure_view: Dictionary = overlay.diagnostic_snapshot()
	check(pure_view.latest.observation_profile == "micro" and overlay.model.sample_count == pure_count,
		"pure diagnostic snapshot neither polls full details nor appends observation history")
	var old_display: Dictionary = overlay._display_data
	var old_stamp: int = old_display.sample_usec
	overlay.sample_now(-1, false, false)
	check(old_display.sample_usec == old_stamp, "cached presentation snapshot remains immutable across later observations")
	overlay.capture_snapshot("explicit Micro details")
	check(overlay.model.latest.observation_profile == "full" and overlay.model.latest.godot_static_bytes > 0,
		"explicit Micro capture gathers full details outside scheduled essential observation")
	var returned_full: Dictionary = overlay.sample_now()
	returned_full.state = "MUTATED"
	returned_full.frame_statistics.p99_ms = 99999.0
	check(overlay.model.latest.state != "MUTATED" and overlay._display_data.frame_statistics.p99_ms != 99999.0,
		"explicit full-sample return cannot mutate retained presentation or live values")
	overlay.sample_now(-1, true, false)
	overlay.set_frozen(true)
	var essential_stamp: int = overlay.diagnostic_snapshot().displayed_sample_usec
	overlay.set_presentation_mode("laboratory")
	check(overlay.frozen and overlay.diagnostic_snapshot().displayed_sample_usec == essential_stamp
		and overlay._display_data.observation_profile == "micro" and overlay._display_data.exchange_ms < 0.0,
		"frozen Micro toLaboratory preserves timestamp and exposes omitted details asunavailable")
	overlay.set_frozen(false)
	overlay.set_presentation_mode("compact")
	overlay.sample_now(-1, true, false)
	check(overlay.model.latest.observation_profile == "core" and overlay.model.latest.exchange_ms < 0.0,
		"scheduled Compact sample uses the explicit core profile")
	overlay.set_presentation_mode("laboratory")
	overlay.set_process(false)
	check(overlay.model.latest.observation_profile == "full" and overlay.model.latest.exchange_ms >= 0.0,
		"entering detailed mode refreshes full data before detailed presentation")
	overlay.reset_observations()
	overlay.set_ui_scale(1.5)
	check(overlay.scale == Vector2(1.5, 1.5) and overlay.position.x + overlay.size.x * 1.5 <= host.world_view.size.x,
		"independent UI scaling keeps the visible overlay inside the canvas")
	await capture(overlay, "netgraph-mode-laboratory-ui150.png")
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
	if DisplayServer.get_name() != "headless":
		overlay.set_presentation_mode("compact")
		overlay.set_process(false)
		prime_history(overlay, false, false)
		overlay._build_lines()
		var first_line_id: int = overlay._shaped_lines[0].get_instance_id()
		var chart_label_id: int = overlay._chart_cache["F ms"].label.get_instance_id()
		overlay._build_lines()
		check(overlay._shaped_lines[0].get_instance_id() == first_line_id
			and overlay._chart_cache["F ms"].label.get_instance_id() == chart_label_id,
			"unchanged text and graph labels retain their shaped resources")
		overlay._display_data = overlay._display_data.duplicate(true)
		overlay._display_data.engine_fps += 1.0
		overlay._build_lines()
		check(overlay._shaped_lines[0].get_instance_id() == first_line_id,
			"changed telemetry text reshapes its existing resource")
		var diagnostic_label := Label.new()
		diagnostic_label.position = Vector2(20, 260)
		diagnostic_label.size = Vector2(650, 24)
		diagnostic_label.clip_text = true
		diagnostic_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(diagnostic_label)
		for variant: String in ["normal", "instrumented", "text_only", "graph_only"]:
			check(overlay.configure_draw_probe(variant), "explicit draw diagnostic variant admitted: " + variant)
			diagnostic_label.text = "DIAGNOSTIC FIXTURE / NOT ACCEPTANCE / " + variant
			overlay.queue_redraw()
			await capture(overlay, "netgraph-probe-fixture-" + variant + ".png")
			var probe: Dictionary = overlay.draw_probe_snapshot()
			if variant == "normal":
				check(probe.records.is_empty() and probe.payload_bytes == 0,
					"ordinary drawing allocates no probe trace and records no subregions")
			else:
				check(probe.records.size() > 0 and probe.payload_bytes == 128 * 18 * 8,
					"explicit instrumentation uses its fixed preallocated draw ring")
				var row: Array = probe.records[-1]
				check((row[16] == 0 if variant == "graph_only" else row[16] == 5)
					and (row[17] == 0 if variant == "text_only" else row[17] == 3),
					"actual renderer follows body-text and graph ablation: " + variant)
		check(not overlay.configure_draw_probe("unknown"), "unknown draw diagnostic variant is refused")
		overlay.configure_draw_probe("normal")
		diagnostic_label.queue_free()
	var retained_display: Dictionary = overlay._display_data
	var retained_display_stamp: int = retained_display.get("sample_usec", -1)
	overlay.set_presentation_mode("off")
	await process_frame
	check(not overlay.is_processing() and overlay.diagnostic_snapshot().sample_count == 0,
		"Off after extensive diagnostics retires collection work")
	check(retained_display.get("sample_usec", -1) == retained_display_stamp and not retained_display.is_empty(),
		"disabling retires the display reference without mutating retained prior values")
	host.queue_free()
	await process_frame
	if not evidence_dir.is_empty():
		var file := FileAccess.open(evidence_dir.path_join("netgraph-modes.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":1, "checks":checks, "failures":failures,
			"engine":Engine.get_version_info().string, "display_server":DisplayServer.get_name(),
			"cadence_receipts":cadence_receipts,
			"captures":captures, "scope":"mode/precision/freeze/comparison controls; actual native performance separately qualified"}, "\t") + "\n")
		file.close()
	print("WB netgraph modes: %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)
