extends "res://tests/measure_workbench_netgraph.gd"
## Explicit diagnostic apparatus: the inherited native fixture and measurement
## lifecycle remain unchanged. These draw ablations never qualify acceptance.
const TRACE_CAPACITY: int = 8192
var diagnostic_variant: String = ""
var probe_installed: bool = false
var callback_times := PackedInt64Array()
var post_draw_times := PackedInt64Array()
var callback_total: int = 0
var post_draw_total: int = 0
var probe_label: Label


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-draw-probe="):
			diagnostic_variant = argument.trim_prefix("--wb-draw-probe=")
	callback_times.resize(TRACE_CAPACITY)
	post_draw_times.resize(TRACE_CAPACITY)
	process_frame.connect(_record_callback)
	RenderingServer.frame_post_draw.connect(_record_post_draw)
	super._initialize()


func _record_callback() -> void:
	callback_times[callback_total % TRACE_CAPACITY] = Time.get_ticks_usec()
	callback_total += 1


func _run() -> void:
	if not check(diagnostic_variant in ["off", "normal", "instrumented", "text_only", "graph_only"], "explicit registered diagnostic variant"):
		await finish()
		return
	await super._run()


func _record_post_draw() -> void:
	post_draw_times[post_draw_total % TRACE_CAPACITY] = Time.get_ticks_usec()
	post_draw_total += 1


func service_registered_source() -> void:
	super.service_registered_source()
	if probe_installed or not is_instance_valid(ui): return
	if not check(diagnostic_variant in ["off", "normal", "instrumented", "text_only", "graph_only"], "explicit registered diagnostic variant"):
		return
	check(enabled == (diagnostic_variant != "off") and presentation_mode == "compact" \
		and workload == "paused_small" and duration == 30.0, "diagnostic preserves registered paused Compact fixture")
	probe_installed = ui.netgraph.configure_draw_probe(diagnostic_variant)
	check(probe_installed, "production draw path accepts explicit diagnostic variant")
	var label := Label.new()
	probe_label = label
	label.name = "DiagnosticProbeDisclosure"
	label.text = "DIAGNOSTIC ONLY / NOT ACCEPTANCE / %-12s" % diagnostic_variant
	label.position = Vector2(20.0, 260.0)
	label.size = Vector2(650.0, 24.0)
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 14)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 4095
	root.add_child(label)
	result.diagnostic_disclosure = {"position":[20.0,260.0], "size":[650.0,24.0], "font_size":14,
		"prefix":"DIAGNOSTIC ONLY / NOT ACCEPTANCE / "}


func _trace(values: PackedInt64Array, total: int) -> Dictionary:
	var first: int = int(result.get("measurement_started_monotonic_usec", -1))
	var last: int = int(result.get("measurement_ended_monotonic_usec", -1))
	var retained: Array[int] = []
	var measured: Array[int] = []
	for index: int in range(mini(total, TRACE_CAPACITY)):
		var stamp: int = values[posmod(total - mini(total, TRACE_CAPACITY) + index, TRACE_CAPACITY)]
		retained.append(stamp)
		if stamp >= first and stamp <= last:
			measured.append(stamp)
	return {"capacity":TRACE_CAPACITY, "total":total, "overwritten":maxi(0, total - TRACE_CAPACITY),
		"first_retained_usec":retained[0] if not retained.is_empty() else -1,
		"last_retained_usec":retained[-1] if not retained.is_empty() else -1,
		"measurement_usec":measured,
		"covers_measurement_start":not retained.is_empty() and retained[0] <= first}


func finish() -> void:
	# The base fixture constructs its result after warmup, so this static
	# apparatus declaration is emitted again alongside the actual result.
	result.diagnostic_disclosure = {"position":[probe_label.position.x,probe_label.position.y],
		"size":[probe_label.size.x,probe_label.size.y], "font_size":probe_label.get_theme_font_size("font_size"),
		"prefix":"DIAGNOSTIC ONLY / NOT ACCEPTANCE / "} if is_instance_valid(probe_label) else {}
	result.diagnostic_banner_text = probe_label.text if is_instance_valid(probe_label) else ""
	result.diagnostic_variant = diagnostic_variant
	result.production_mode = "compact" if enabled else "off"
	result.diagnostic_only = true
	result.probe_installed = probe_installed
	result.diagnostic_scope = "Subregion wall timers and draw ablations; not acceptance, OS CPU consumption, GPU execution or physical display cadence"
	result.callback_trace = _trace(callback_times, callback_total)
	result.frame_post_draw_trace = _trace(post_draw_times, post_draw_total)
	if is_instance_valid(ui) and ui.get("netgraph") != null:
		result.draw_probe = ui.netgraph.draw_probe_snapshot()
	check(probe_installed, "diagnostic apparatus actually installed")
	await super.finish()
