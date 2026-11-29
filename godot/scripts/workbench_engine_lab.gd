extends Window

# ENGINE-LAB-001: second-layer Workbench controls; no modal warnings.
# Only the explicitly saved native worker request persists between launches.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const ObservationCapture = preload("res://scripts/workbench_observation_capture.gd")
const WORKER_PATH: String = "user://cybersand-engine-lab-workers.json"
const BENCH_SECONDS: float = 10.0

var host: Control
var workbench: Control
var _widgets: Dictionary = {}
var _syncing: bool = false
var _status: Label
var _output: TextEdit
var _capturing: bool = false
var _trace_running: bool = false
var _trace_scripted: bool = false
var _test_it_process_pid: int = -1
var _default_fps: int = 0
var _default_vsync: int = 1
var _default_rapier_hz: int = 60
var _publication_status: Label
var _observation = ObservationCapture.new()
var _observation_status: Label
var _observation_output: TextEdit
var _observation_last: Dictionary = {}
var _observation_previous: Dictionary = {}
var _observation_mode: OptionButton
var _observation_last_input_id: int = -1
var _observation_runtime: Dictionary = {}
var _observation_environment: Dictionary = {}
var _observation_work_usec: int = 0
var _observation_callbacks: int = 0

# Short field labels must retain a horizontal minimum width. The original
# HFlowContainer let the label shrink to one glyph and then expanded its
# SpinBox to the label's many-line height (Owner Windows screenshot).
func _label(parent: Control, caption: String) -> Label:
	var item := Label.new()
	item.text = caption
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.clip_text = true
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(item)
	return item

# Explanatory prose is allowed to wrap, but only inside the full-width column.
func _note(parent: Control, caption: String) -> Label:
	var item := Label.new()
	item.text = caption
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item

func _row(parent: Control) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.custom_minimum_size.y = 36
	result.add_theme_constant_override("separation",12)
	parent.add_child(result)
	return result

func _spin(parent: Control, key: String, title_text: String,
		low: int, high: int, initial: int, callback: Callable) -> SpinBox:
	var line: HBoxContainer = _row(parent)
	var caption := _label(line,title_text)
	caption.custom_minimum_size.x = 390
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field := SpinBox.new()
	field.min_value = float(low)
	field.max_value = float(high)
	field.step = 1
	field.value = float(initial)
	field.custom_minimum_size = Vector2(155,32)
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	field.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(field)
	field.value_changed.connect(func(value: float) -> void:
		if not _syncing: callback.call(int(value)))
	_widgets[key] = field
	return field

func _check(parent: Control,key: String,title_text: String,
		initial: bool,callback: Callable) -> CheckButton:
	var field := CheckButton.new()
	field.text = title_text
	field.custom_minimum_size.y = 34
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	field.button_pressed = initial
	field.toggled.connect(func(value: bool) -> void:
		if not _syncing: callback.call(value))
	parent.add_child(field)
	_widgets[key] = field
	return field

func _button(parent: Control,caption: String,callback: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size.y = 32
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

func _section(parent: Control,caption: String) -> void:
	parent.add_child(HSeparator.new())
	var heading := _label(parent,caption)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func mount(controller: Control,wb: Control) -> void:
	# In case callers mount an existing window, hide before force_native.
	hide()
	host = controller
	workbench = wb
	title = "CyberSand / Engine Lab / performance experiments"
	transient = true
	WindowPolicy.configure(self,controller.get_window(),Vector2i(900,730),Vector2i(740,520))
	handle_input_locally = true
	hide()
	close_requested.connect(hide)
	close_requested.connect(func() -> void:
		if _observation.active: finish_observation("cancelled_window_closed"))
	set_process(false)
	set_process_input(false)
	_default_fps = Engine.max_fps
	_default_vsync = DisplayServer.window_get_vsync_mode()
	_default_rapier_hz = Engine.physics_ticks_per_second

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	var full := VBoxContainer.new()
	full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(full)
	_note(full,"ENGINE LAB · Live changes, current session · nonproduction experiment")
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	full.add_child(scroll)
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.custom_minimum_size.x = 650
	scroll.add_child(controls)
	_build_observation_controls(controls)

	_section(controls,"DISPLAY / RENDER")
	_spin(controls,"fps","Frame-rate cap (0 = uncapped)",0,240,Engine.max_fps,
		func(value: int) -> void: Engine.max_fps = value)
	var sync_row: HBoxContainer = _row(controls)
	var sync_label := _label(sync_row,"VSync mode")
	sync_label.custom_minimum_size.x = 390
	sync_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vsync := OptionButton.new()
	vsync.custom_minimum_size = Vector2(220,32)
	vsync.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vsync.size_flags_horizontal = Control.SIZE_SHRINK_END
	vsync.add_item("Disabled",DisplayServer.VSYNC_DISABLED)
	vsync.add_item("Enabled",DisplayServer.VSYNC_ENABLED)
	vsync.add_item("Adaptive",DisplayServer.VSYNC_ADAPTIVE)
	vsync.tooltip_text = "Adaptive VSync may fall back to enabled depending on graphics driver."
	vsync.select(_default_vsync if _default_vsync >= 0 and _default_vsync <= 2 else 1)
	vsync.item_selected.connect(func(index: int) -> void:
		if not _syncing: WindowPolicy.request_vsync(vsync.get_item_id(index)))
	sync_row.add_child(vsync)
	WindowPolicy.configure_popup_font(vsync.get_popup())
	_widgets["vsync"] = vsync
	var publication_row: HBoxContainer = _row(controls)
	var publication_label := _label(publication_row,"Material texture updates")
	publication_label.custom_minimum_size.x = 390
	publication_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var publication := OptionButton.new()
	publication.custom_minimum_size = Vector2(220,32)
	publication.add_item("Automatic")
	publication.add_item("Full texture control")
	publication.add_item("Incremental GPU updates")
	publication.tooltip_text = "Compare bounded staging uploads and GPU rectangle copies with full texture updates. Physics coupling and the material history stay intact."
	publication.item_selected.connect(func(index: int) -> void:
		if _syncing: return
		var mode: String = ["auto","full","blit"][index]
		if not host.set_material_publication_mode(mode):
			_status.text = "Texture mode could not be changed; the current material history is retained."
		_refresh_publication())
	publication_row.add_child(publication)
	WindowPolicy.configure_popup_font(publication.get_popup())
	_widgets["publication"] = publication
	_publication_status = _note(controls,"")
	_spin(controls,"render","Material snapshot publication target (Hz)",
		1,240,host.render_snapshot_hz,
		func(value: int) -> void: host.engine_lab_set_render_hz(value))
	_spin(controls,"ack","Render ACK delay (frame callbacks; 0 = immediate)",
		0,4,host.engine_lab_ack_delay_frames,
		func(value: int) -> void: host.engine_lab_set_ack_delay(value))
	_note(controls,"ACK remains mandatory after upload; changing its delay alters back-pressure.")

	_section(controls,"PIXEL / RAPIER CLOCKS")
	_spin(controls,"pixel","Native Pixel target tick cadence (Hz)",
		1,240,60,func(value: int) -> void:
			host.simulation_worker.set_engine_lab_pixel_pacing(
				value,(_widgets["sample_wake"] as CheckButton).button_pressed))
	_spin(controls,"rapier","Rapier callback cadence (Hz)",
		1,240,Engine.physics_ticks_per_second,
		func(value: int) -> void: host.engine_lab_set_rapier_hz(value))
	_note(controls,"Each simulation/flight step retains fixed 1/60 seconds. Non-60 cadence changes wall-clock simulation speed.")
	_check(controls,"wait_sample","Rapier waits for native sample completion (default)",
		host.engine_lab_wait_native_sample,func(value: bool) -> void: host.engine_lab_wait_native_sample = value)
	_check(controls,"sample_wake","Native worker wakes early on a new Rapier sample (default)",
		bool(host.simulation_worker.engine_lab_pixel_pacing().sample_wake),func(value: bool) -> void:
			host.simulation_worker.set_engine_lab_pixel_pacing(
				int((_widgets["pixel"] as SpinBox).value),value))
	_note(controls,"Uncheck both for independent clocks. Stale responses and uninstalled terrain remain refused; asynchronous material contact needs separate qualification.")

	_section(controls,"NATIVE WORKER TOPOLOGY (NEXT LAUNCH)")
	var saved: int = int(ProjectSettings.get_setting("cybersand/native_worker_threads",0))
	if FileAccess.file_exists(WORKER_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORKER_PATH))
		if parsed is Dictionary:
			saved = clampi(int(parsed.get("native_threads",saved)),0,32)
	_spin(controls,"workers","Native worker count (0 = automatic)",
		0,16,saved,func(_value: int) -> void: pass)
	_button(controls,"Save worker request for next launch",_save_workers)

	_section(controls,"OVERRIDES / QUICK PRESETS")
	_check(controls,"advanced","Advanced override — unlock up to 1000 Hz and 32 workers",
		false,func(value: bool) -> void:
			for key: String in ["fps","render","pixel","rapier"]:
				(_widgets[key] as SpinBox).max_value = 1000 if value else 240
			(_widgets["workers"] as SpinBox).max_value = 32 if value else 16)
	var actions: HBoxContainer = _row(controls)
	_button(actions,"Restore baseline",reset_baseline)
	_button(actions,"Uncouple Pixel + Rapier",func() -> void:
		_set_toggle("wait_sample",false)
		_set_toggle("sample_wake",false)
		host.engine_lab_wait_native_sample = false
		host.simulation_worker.set_engine_lab_pixel_pacing(
			int((_widgets["pixel"] as SpinBox).value),false))
	_button(actions,"Unlock FPS",func() -> void:
		_set_spin("fps",0)
		(_widgets["vsync"] as OptionButton).select(0)
		Engine.max_fps = 0
		WindowPolicy.request_vsync(DisplayServer.VSYNC_DISABLED))

	_section(controls,"10-SECOND REAL CLOCK / FLIGHT BENCHMARK")
	_note(controls,"Capture actual completed native ticks, Rapier steps, render uploads, process frames, guard vetoes, and elapsed wall time.")
	var tests: HBoxContainer = _row(controls)
	_button(tests,"Measure while I fly",func() -> void: start_benchmark(false))
	_button(tests,"Repeatable four-direction input",func() -> void: start_benchmark(true))
	_note(controls,"Scripted pilot: +X, -Y, -X, +Y, switching every 60 completed Rapier steps; same input sequence at every setting.")
	_section(controls,"ACTUAL RENDERED-FRAME POSE TRACE (10 SECONDS)")
	_note(controls,"Compare live/bound/drawn Rapier poses with requested and pixel-snapped camera offsets, guard reasons and framebuffer projection. Opt-in; no disk writes during flight.")
	var pose_trace_buttons: HBoxContainer = _row(controls)
	_button(pose_trace_buttons,"Trace poses: manual",func() -> void: start_pose_trace(false))
	_button(pose_trace_buttons,"Trace poses: scripted",func() -> void: start_pose_trace(true))
	_button(pose_trace_buttons,"Stop trace",finish_pose_trace)
	_button(controls,"TEST IT → ZIP (automated 2048 Needle / Free & Follow A/B)",launch_test_it)
	_note(controls,"Writes JSON Lines to the local Godot user-data directory. Captures each Main overlay frame, up to the explicit 12,000-frame buffer; dropped frames are counted.")
	_output = TextEdit.new()
	_output.editable = false
	_output.custom_minimum_size.y = 105
	_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_output)
	_status = _note(full,"Ready.")
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()

func _set_spin(key: String,value: int) -> void:
	_syncing = true
	(_widgets[key] as SpinBox).value = value
	_syncing = false

func _set_toggle(key: String,value: bool) -> void:
	_syncing = true
	(_widgets[key] as CheckButton).button_pressed = value
	_syncing = false

func _save_workers() -> void:
	var file: FileAccess = FileAccess.open(WORKER_PATH,FileAccess.WRITE)
	if file == null:
		_status.text = "Could not save worker setting."
		return
	file.store_string(JSON.stringify({"native_threads":int((_widgets["workers"] as SpinBox).value)})+"\n")
	file.close()
	_status.text = "Native workers saved. Close and relaunch the Workbench to apply."

func reset_baseline() -> void:
	_set_spin("fps",_default_fps)
	_set_spin("render",60)
	_set_spin("pixel",60)
	_set_spin("rapier",_default_rapier_hz)
	_set_spin("ack",0)
	_set_toggle("wait_sample",true)
	_set_toggle("sample_wake",true)
	Engine.max_fps = _default_fps
	WindowPolicy.request_vsync(_default_vsync)
	(_widgets["vsync"] as OptionButton).select(
		_default_vsync if _default_vsync >= 0 and _default_vsync <= 2 else 1)
	host.engine_lab_set_render_hz(60)
	host.engine_lab_set_rapier_hz(_default_rapier_hz)
	host.engine_lab_set_ack_delay(0)
	host.engine_lab_wait_native_sample = true
	host.simulation_worker.set_engine_lab_pixel_pacing(60,true)
	host.set_material_publication_mode("full")
	_refresh_publication()
	_status.text = "Baseline rates, coupling and ACK restored. Saved worker setting unchanged."

func open() -> void:
	if not WindowPolicy.open(self):
		workbench.refuse("Engine Lab needs a 740×520 client plus borders inside the game window. Enlarge the window to open it.")
		return
	if is_instance_valid(workbench.netgraph):
		_observation_mode.select(maxi(0,["off","micro","compact","expanded","laboratory"].find(workbench.netgraph.presentation_mode())))
	_refresh()

func _sample() -> Dictionary:
	return {"time_usec":Time.get_ticks_usec(),
		"process_frames":Engine.get_process_frames(),
		"physics_frames":Engine.get_physics_frames(),
		"native_ticks":int(host.latest_snapshot.tick_index) if host.latest_snapshot != null else -1,
		"rapier_steps":host.physical_actor_session.tick if host.physical_actor_session != null else -1,
		"render_uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"guard":host.workbench_presentation_totals.duplicate(true),
		"fps_now":Engine.get_frames_per_second(),
		"frame_time_ms":host.frame_time_ms,
		"camera_origin":[host.camera_origin.x,host.camera_origin.y]}

func configuration() -> Dictionary:
	var pacing: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	return {"fps_cap":Engine.max_fps,"vsync":int(DisplayServer.window_get_vsync_mode()),
		"rapier_target_hz":Engine.physics_ticks_per_second,
		"pixel_target_hz":pacing.target_hz,"native_wake_on_sample":pacing.sample_wake,
		"render_target_hz":host.render_snapshot_hz,
		"render_ack_delay_frames":host.engine_lab_ack_delay_frames,
		"material_publication":host.material_publication_status(),
		"rapier_waits_for_native_sample":host.engine_lab_wait_native_sample,
		"native_workers_current_request":int(ProjectSettings.get_setting("cybersand/native_worker_threads",0)),
		"native_workers_next_launch":int((_widgets["workers"] as SpinBox).value)}

func start_benchmark(scripted: bool) -> void:
	if _capturing or _observation.active: return
	if workbench.applied.is_empty() or host.paused:
		_status.text = "Start Play before capturing an active session."
		return
	if scripted and not host.engine_lab_set_scripted_input(true):
		_status.text = "Select a human-controlled flyer and start Play."
		return
	_capturing = true
	_status.text = "Recording ten seconds..."
	var before: Dictionary = _sample()
	var settings: Dictionary = configuration()
	await get_tree().create_timer(BENCH_SECONDS).timeout
	if scripted: host.engine_lab_set_scripted_input(false)
	var after: Dictionary = _sample()
	var elapsed: float = maxf(0.001,
		float(int(after.time_usec)-int(before.time_usec))/1000000.0)
	var counts: Dictionary = {}
	for key: String in ["process_frames","physics_frames","native_ticks",
			"rapier_steps","render_uploaded_serial"]:
		counts[key] = int(after[key])-int(before[key])
	var guard: Dictionary = {}
	for key: String in after.guard:
		guard[key] = int(after.guard[key])-int(before.guard.get(key,0))
	var report: Dictionary = {"schema":"engine-lab-001-actual-clock-v1",
		"input_mode":"four_direction_60_steps_per_leg" if scripted else "manual",
		"elapsed_seconds":elapsed,"settings":settings,
		"before":before,"after":after,"counts":counts,"guard_delta":guard,
		"render_callback_fps":float(counts.process_frames)/elapsed,
		"native_actual_hz":float(counts.native_ticks)/elapsed,
		"rapier_actual_hz":float(counts.rapier_steps)/elapsed}
	var stamp: String = Time.get_datetime_string_from_system().replace(":","-")
	var filename: String = "user://engine-lab-"+stamp+("-scripted" if scripted else "-manual")+".json"
	var file: FileAccess = FileAccess.open(filename,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"  ")+"\n")
		file.close()
	_output.text = JSON.stringify({"settings":settings,"mode":report.input_mode,
		"elapsed":elapsed,"render_fps":report.render_callback_fps,
		"native_hz":report.native_actual_hz,"rapier_hz":report.rapier_actual_hz,
		"guard":guard},"  ")
	_status.text = "Saved "+ProjectSettings.globalize_path(filename) if file != null else "Capture completed, file could not be saved"
	_capturing = false

# Launch a fresh-proc deterministic suite. This is deliberately separate from
# the existing authored World, uses bundled Godot and one local ZIP, and does
# not silently install tools or upload anything. Duplicate clicks are refused.
func launch_test_it() -> void:
	if OS.get_name() != "Windows":
		_status.text = "Test It executable is Windows-only. Use the native CI fixture on other hosts."
		return
	if _test_it_process_pid > 0 and OS.is_process_running(_test_it_process_pid):
		_status.text = "Test It is already running as process %d." % _test_it_process_pid
		return
	var test_file: String = ProjectSettings.globalize_path("res://../Run-Test-It.ps1")
	if not FileAccess.file_exists(test_file):
		_status.text = "Missing packaged Run-Test-It.ps1; extract the complete current ZIP."
		return
	var process: int = OS.create_process("powershell.exe",
		PackedStringArray(["-NoProfile","-ExecutionPolicy","Bypass","-File",test_file,"-Publication"]),true)
	if process <= 0:
		_status.text = "Failed to start Test It PowerShell process; run Test It.cmd instead."
		return
	_test_it_process_pid = process
	_status.text = ("Test It started in separate process %d. Results: Test-It-Results/*.zip. "+
		"Close or pause this Workbench to avoid sharing GPU load.") % process


func start_pose_trace(scripted: bool) -> void:
	if _capturing or _observation.active: return
	if workbench.applied.is_empty() or host.paused:
		_status.text = "Start Play before tracing the Workbench presentation."
		return
	if scripted and not host.engine_lab_set_scripted_input(true):
		_status.text = "Select a human-controlled flyer and start Play before scripted tracing."
		return
	if not host.begin_workbench_pose_trace(configuration()):
		if scripted: host.engine_lab_set_scripted_input(false)
		_status.text = "Pose trace unavailable; install a physical Workbench session."
		return
	_trace_running = true
	_trace_scripted = scripted
	_capturing = true
	_status.text = "Pose trace active: every displayed overlay frame, up to 10 seconds."
	await get_tree().create_timer(BENCH_SECONDS).timeout
	if _trace_running: finish_pose_trace()


func finish_pose_trace() -> void:
	if not _trace_running: return
	_trace_running = false
	if _trace_scripted: host.engine_lab_set_scripted_input(false)
	_trace_scripted = false
	_capturing = false
	var report: Dictionary = host.finish_workbench_pose_trace()
	_output.text = JSON.stringify(report,"  ")
	_status.text = ("Pose trace saved: "+str(report.get("path","")) +
		" | frames "+str(report.get("frames",0)) +
		" | dropped "+str(report.get("dropped",0))) \
		if report.get("status","")=="saved" else "Pose trace failed: "+JSON.stringify(report)


func _refresh_publication() -> void:
	if host == null or _publication_status == null: return
	var state: Dictionary = host.material_publication_status()
	var modes: Array[String] = ["auto","full","blit"]
	var index: int = modes.find(str(state.get("requested_mode","auto")))
	_syncing = true
	(_widgets["publication"] as OptionButton).select(maxi(0,index))
	_syncing = false
	var labels := {"auto":"Automatic", "full":"Full texture", "blit":"Incremental GPU"}
	var explanation := str(state.get("fallback_reason",""))
	_publication_status.text = "Requested: %s | Active: %s | last update: %s bytes%s" % [
		str(labels.get(state.get("requested_mode","auto"),"Automatic")),
		str(labels.get(state.get("backend","pending"),"Pending")),str(state.get("submitted_bytes",0)),
		(" | "+explanation) if not explanation.is_empty() else ""]

func _refresh() -> void:
	if not visible or host == null or _status == null or _capturing or _observation.active: return
	_refresh_publication()
	var state: Dictionary = _sample()
	var pace: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	_status.text = "FPS %.0f  |  native tick %d  |  Rapier step %d  |  render serial %d  |  Pixel target %dHz  |  guard vetoes %d" % [
		float(state.fps_now),int(state.native_ticks),int(state.rapier_steps),
		int(state.render_uploaded_serial),int(pace.target_hz),
		int(state.guard.get("budget_vetoes",0))]
	var timing: Dictionary = host.workbench_presentation_frame.get("material_timing",{})
	if not timing.is_empty():
		var material_age: int = int(timing.get("material_age_usec",-1))
		var upload_interval: int = int(timing.get("upload_interval_usec",-1))
		_status.text += "\nMaterial age %s  |  blend %.1f ms  |  measured upload interval %s" % [
			"%.1f ms" % (float(material_age)/1000.0) if material_age>=0 else "unknown",
			float(timing.get("blend_duration_usec",0))/1000.0,
			"%.1f ms" % (float(upload_interval)/1000.0) if upload_interval>0 else "unknown"]


func _build_observation_controls(parent: Control) -> void:
	_section(parent,"PASSIVE PERFORMANCE OBSERVATION")
	_note(parent,"Observe this World without changing settings or injecting input. Leave controls untouched for ten seconds; inputs and source/configuration changes are disclosed. Live windows are descriptive, not matched-start benchmarks.")
	var modes := _row(parent)
	var mode_caption := _label(modes,"Netgraph detail")
	mode_caption.custom_minimum_size.x = 120
	_observation_mode = OptionButton.new()
	for label: String in ["Off", "Micro", "Compact", "Expanded", "Laboratory"]:
		_observation_mode.add_item(label)
	_observation_mode.item_selected.connect(func(index: int) -> void:
		if is_instance_valid(workbench.netgraph):
			workbench.netgraph.set_presentation_mode(["off","micro","compact","expanded","laboratory"][index]))
	modes.add_child(_observation_mode)
	var actions := _row(parent)
	_button(actions,"Observe current World · 10 s",start_observation)
	_button(actions,"Cancel capture",func() -> void: finish_observation("cancelled_by_user"))
	_button(actions,"Mark event",func() -> void:
		if _observation.active:
			_observation.mark(Time.get_ticks_usec(),"Owner marker"))
	var inspect := _row(parent)
	_button(inspect,"Freeze / resume graph",func() -> void:
		if is_instance_valid(workbench.netgraph): workbench.netgraph.set_frozen(not workbench.netgraph.frozen))
	_button(inspect,"Reset graph history",func() -> void:
		if is_instance_valid(workbench.netgraph): workbench.netgraph.reset_observations())
	_button(inspect,"Compare last two",compare_observations)
	_button(inspect,"Export last capture",export_observation)
	_observation_status = _note(parent,"No observation captured. Netgraph starts Off.")
	_observation_output = TextEdit.new()
	_observation_output.editable = false
	_observation_output.custom_minimum_size.y = 100
	_observation_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_observation_output)


func _observation_identity() -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	# Only Main-owned cached scalars and the owner's visible requests are read.
	# Do not acquire SimulationWorker's mutex or call a native/GPU query here.
	var settings := {"fps_cap":Engine.max_fps,"rapier_callback_hz":Engine.physics_ticks_per_second,
		"vsync_request":(_widgets.vsync as OptionButton).selected,
		"pixel_target_ui_request":(_widgets.pixel as SpinBox).value,
		"sample_wake_ui_request":(_widgets.sample_wake as CheckButton).button_pressed,
		"render_target_hz":host.render_snapshot_hz,"ack_delay_frames":host.engine_lab_ack_delay_frames,
		"wait_native_sample":host.engine_lab_wait_native_sample,
		"material_publication_request":host._material_publication_mode,
		"scope":"Main cached values and labelled UI requests; no worker configuration query during capture."}
	var layout: Node = workbench.workspace_layout
	return {"environment":_observation_environment,
		"world_generation":int(snapshot.physics_world_generation) if snapshot != null else -1,
		"world_size":[host.world_extent.x,host.world_extent.y],
		"window_size":[host.get_window().size.x,host.get_window().size.y],
		"content_scale_factor":host.get_window().content_scale_factor,
		"view_size":[host.current_view_size.x,host.current_view_size.y],
		"camera_mode":workbench._camera.selected,
		"workspace":{"preset":layout.preset,"density":layout.density,"text_scale":layout.text_scale,
			"collapsed":layout.collapsed,"tab":layout.tabs.current_tab},
		"blueprint":{"enabled":layout.blueprint.enabled,"spacing":layout.blueprint.grid_spacing,
			"coordinates":layout.blueprint.coordinates,"boundaries":layout.blueprint.boundaries},
		"paused":host.paused, "actors":workbench.applied.get("actors",[]).size(),
		"settings":settings, "runtime_provenance":_observation_runtime,
		"netgraph_mode":workbench.netgraph.presentation_mode() if is_instance_valid(workbench.netgraph) else "off",
		"netgraph_frozen":workbench.netgraph.frozen if is_instance_valid(workbench.netgraph) else false}


func start_observation() -> void:
	if _observation.active or _capturing: return
	if workbench.applied.is_empty() or host.latest_snapshot == null:
		_observation_status.text = "Install a ready World before observation."
		return
	_observation_runtime.clear()
	_observation_environment = {"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"engine":Engine.get_version_info().string,"os":OS.get_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"render_method":RenderingServer.get_current_rendering_method()}
	for path: String in ["res://addons/cybersand_native/runtime-provenance.json", "res://addons/cybersand_native/runtime-provenance.linux.json"]:
		if FileAccess.file_exists(path):
			var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if manifest is Dictionary:
				_observation_runtime[path.get_file()] = {"manifest_sha256":FileAccess.get_sha256(path),
					"declared_artifact_sha256":manifest.get("sha256"),
					"scope":"Manifest identity; in-app capture does not rehash the loaded native library."}
	if not _observation.begin(Time.get_ticks_usec(),_observation_identity(),_sample()):
		_observation_status.text = "Observation could not start; the current source is unavailable."
		return
	_observation_status.text = "Recording for ten seconds. World and settings remain under your control."
	_observation_last_input_id = -1
	_observation_work_usec = 0
	_observation_callbacks = 0
	set_process(true)
	set_process_input(true)


func _process(_delta: float) -> void:
	if not _observation.active: return
	var began := Time.get_ticks_usec()
	_observation_callbacks += 1
	if not _observation.identity_matches(_observation_identity()):
		finish_observation("invalid_source_or_configuration_changed")
	elif _observation.observe(Time.get_ticks_usec()):
		finish_observation()
	_observation_work_usec += Time.get_ticks_usec() - began


func _input(event: InputEvent) -> void:
	observe_input(event)


func observe_input(event: InputEvent) -> void:
	if not _observation.active: return
	if event.get_instance_id() == _observation_last_input_id: return
	_observation_last_input_id = event.get_instance_id()
	if event is InputEventKey and event.pressed and not event.echo:
		_observation.input_events += 1
	elif event is InputEventMouseButton and event.pressed:
		_observation.input_events += 1
	elif event is InputEventMouseMotion and event.relative.length_squared() > 0.0:
		_observation.input_events += 1
	elif event is InputEventJoypadButton and event.pressed:
		_observation.input_events += 1
	elif event is InputEventJoypadMotion:
		_observation.input_events += 1


func finish_observation(reason: String = "completed") -> void:
	if not _observation.active: return
	_observation_previous = _observation_last
	_observation_last = _observation.finish(Time.get_ticks_usec(),_observation_identity(),_sample(),reason)
	_observation_last["collector_elapsed_usec"] = _observation_work_usec
	_observation_last["collector_callbacks"] = _observation_callbacks
	_observation_last["collector_scope"] = "CPU-side elapsed callback region before completion; excludes final statistics/export and does not measure GPU time. Passive capture has its own disclosed observer cost."
	_observation_last["input_scope"] = "Keyboard, pointer and controller notifications delivered to the main Workbench or Engine Lab viewports; not OS-wide or every other native tool window."
	set_process(false)
	set_process_input(false)
	var states := {"completed":"Complete", "cancelled_by_user":"Cancelled", "cancelled_window_closed":"Cancelled on close",
		"invalid_source_or_configuration_changed":"Invalid: source or configuration changed", "invalid_counter_reset":"Invalid: counters reset",
		"incomplete_capacity":"Incomplete: sample capacity reached", "incomplete_window":"Incomplete observation window"}
	_observation_status.text = "%s · %d intervals · %d input events · %d dropped" % [
		str(states.get(_observation_last.status,_observation_last.status)),int(_observation_last.frame_distribution.count),
		int(_observation_last.input_events_observed),int(_observation_last.dropped_intervals)]
	var distribution: Dictionary = _observation_last.frame_distribution
	var rates: Dictionary = _observation_last.rates_per_second
	_observation_output.text = "Callback intervals (ms)   p50 %s   p95 %s   p99 %s   peak %s\n" % [
		_observation_number(distribution.p50_ms),_observation_number(distribution.p95_ms),
		_observation_number(distribution.p99_ms),_observation_number(distribution.max_ms)]
	_observation_output.text += "Completed per second     native %s   Rapier %s   uploads %s\n" % [
		_observation_number(rates.native_ticks),_observation_number(rates.rapier_steps),_observation_number(rates.render_uploaded_serial)]
	_observation_output.text += "Window %.2f s · Main and Lab input observations only\n" % float(_observation_last.elapsed_seconds)
	_observation_output.text += "Live World observation; full raw intervals and identities are available in Export."


func _observation_number(value: Variant) -> String:
	return "%.2f" % float(value) if value is float or value is int else "—"


func compare_observations() -> void:
	_observation_output.text = JSON.stringify(ObservationCapture.compare(_observation_previous,_observation_last),"  ")


func export_observation() -> void:
	if _observation_last.is_empty():
		_observation_status.text = "Capture an observation before exporting."
		return
	var path := "user://workbench-observation-%d.json" % Time.get_ticks_usec()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		_observation_status.text = "Cannot open the diagnostic export. Capture retained in this session."
		return
	var text := JSON.stringify(_observation_last,"  ") + "\n"
	file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or FileAccess.get_file_as_string(path) != text:
		_observation_status.text = "Diagnostic export verification failed. Capture retained in this session."
		return
	_observation_status.text = "Exported " + ProjectSettings.globalize_path(path)
