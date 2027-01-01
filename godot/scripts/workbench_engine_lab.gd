extends Window

# ENGINE-LAB-001: second-layer Workbench controls; no modal warnings.
# Only the explicitly saved native worker request persists between launches.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const WorkerPreferences = preload("res://scripts/workbench_worker_preferences.gd")
const WORKER_PATH: String = WorkerPreferences.PATH
const BENCH_SECONDS: float = 10.0

var host: Control
var workbench: Control
var _widgets: Dictionary = {}
var _syncing: bool = false
var _status: Label
var _live_status: Label
var _output: TextEdit
var _capturing: bool = false
var _trace_running: bool = false
var _capture_scripted: bool = false
var _capture_serial: int = 0
var _capture_kind: String = ""
var _capture_timer: Timer
var _capture_deadline_usec: int = 0
var _capture_owner: Dictionary = {}
var _capture_before: Dictionary = {}
var _capture_settings: Dictionary = {}
var _test_it_process_pid: int = -1
var _default_fps: int = 0
var _default_vsync: int = 1
var _default_rapier_hz: int = 60
var _owns_session_settings: bool = false
var _publication_status: Label

func _ready() -> void:
	# The session check runs only during an explicitly requested capture.
	set_process(false)

func _process(_delta: float) -> void:
	if _capturing and not _capture_matches_session():
		cancel_capture("Workbench paused, changed owner or started a replacement.")

func _exit_tree() -> void:
	cancel_capture("Workbench session closed.")
	# Engine Lab labels these overrides as current-session experiments. Restore
	# the observed entry values before another scene captures a new baseline.
	# An unmounted helper owns no global settings; teardown needs no live host.
	if _owns_session_settings:
		Engine.max_fps = _default_fps
		Engine.physics_ticks_per_second = _default_rapier_hz
		WindowPolicy.request_vsync(_default_vsync)
		_owns_session_settings = false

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
	_default_fps = Engine.max_fps
	_default_vsync = DisplayServer.window_get_vsync_mode()
	_default_rapier_hz = Engine.physics_ticks_per_second
	_owns_session_settings = true
	var pacing: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	var saved: int = WorkerPreferences.read_saved(int(ProjectSettings.get_setting(WorkerPreferences.SETTING,0)))
	# Range must be chosen before SpinBox.value is assigned: raising the limit
	# afterward cannot recover a value the control has already clipped.
	var advanced_initial: bool = saved > 16 or _default_fps > 240 or _default_rapier_hz > 240 \
		or host.render_snapshot_hz > 240 or int(pacing.target_hz) > 240
	var rate_limit: int = 1000 if advanced_initial else 240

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

	_section(controls,"DISPLAY / RENDER")
	_spin(controls,"fps","Frame-rate cap (0 = uncapped)",0,rate_limit,Engine.max_fps,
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
		else:
			_status.text = "Texture mode request accepted. Requested and Active modes are shown above."
		_refresh_publication())
	publication_row.add_child(publication)
	WindowPolicy.configure_popup_font(publication.get_popup())
	_widgets["publication"] = publication
	_publication_status = _note(controls,"")
	_spin(controls,"render","Material snapshot publication target (Hz)",
		1,rate_limit,host.render_snapshot_hz,
		func(value: int) -> void: host.engine_lab_set_render_hz(value))
	_spin(controls,"ack","Render ACK delay (frame callbacks; 0 = immediate)",
		0,4,host.engine_lab_ack_delay_frames,
		func(value: int) -> void: host.engine_lab_set_ack_delay(value))
	_note(controls,"ACK remains mandatory after upload; changing its delay alters back-pressure.")

	_section(controls,"PIXEL / RAPIER CLOCKS")
	_spin(controls,"pixel","Native Pixel target tick cadence (Hz)",
		1,rate_limit,int(pacing.target_hz),func(value: int) -> void:
			host.simulation_worker.set_engine_lab_pixel_pacing(
				value,(_widgets["sample_wake"] as CheckButton).button_pressed))
	_spin(controls,"rapier","Rapier callback cadence (Hz)",
		1,rate_limit,Engine.physics_ticks_per_second,
		func(value: int) -> void: host.engine_lab_set_rapier_hz(value))
	_note(controls,"Each simulation/flight step retains fixed 1/60 seconds. Non-60 cadence changes wall-clock simulation speed.")
	_check(controls,"wait_sample","Rapier waits for native sample completion (default)",
		host.engine_lab_wait_native_sample,func(value: bool) -> void: host.engine_lab_wait_native_sample = value)
	_check(controls,"sample_wake","Native worker wakes early on a new Rapier sample (default)",
		bool(pacing.sample_wake),func(value: bool) -> void:
			host.simulation_worker.set_engine_lab_pixel_pacing(
				int((_widgets["pixel"] as SpinBox).value),value))
	_note(controls,"Uncheck both for independent clocks. Stale responses and uninstalled terrain remain refused; asynchronous material contact needs separate qualification.")

	_section(controls,"NATIVE WORKER TOPOLOGY (NEXT WORKBENCH SESSION)")
	if OS.has_feature("web"):
		var worker_row := _row(controls)
		var worker_label := Label.new()
		worker_label.text = "Native workers (next session)"
		worker_row.add_child(worker_label)
		var choice := OptionButton.new()
		var allowed: Array[int] = preload("res://scripts/web_execution_policy.gd").allowed_worker_requests()
		for count: int in allowed: choice.add_item("Automatic" if count == 0 else str(count),count)
		if saved not in allowed:
			choice.add_item("Unsupported saved request: %d" % saved,saved)
			choice.set_item_disabled(choice.item_count-1,true)
		choice.select(choice.get_item_index(saved))
		choice.tooltip_text = "Worker request for each native World. Allowed counts do not qualify aggregate capacity across overlapping private owners. Unsupported imported requests are refused."
		worker_row.add_child(choice)
		_widgets["workers"] = choice
		if OS.has_feature("threads"):
			_note(controls,"Overlapping resident, Batch, Architecture and Materials Lab workloads still require browser qualification. Compatibility mode or a request of 1 uses serial native pools; Firefox contention remains under investigation.")
	else:
		_spin(controls,"workers","Native worker count (0 = automatic)",
			0,32 if advanced_initial else 16,saved,func(_value: int) -> void: pass)
	_button(controls,"Save worker request for next Workbench session",_save_workers)

	_section(controls,"OVERRIDES / QUICK PRESETS")
	_check(controls,"advanced","Advanced target rates — up to 1000 Hz; browser worker limits remain" if OS.has_feature("web") else "Advanced override — unlock up to 1000 Hz and 32 workers",
		advanced_initial,_set_advanced_limits)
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
	_button(tests,"Cancel capture",func() -> void: cancel_capture("Cancelled by user."))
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
	# Periodic counters must not erase the result or recovery guidance from
	# the latest explicit action. Keep one bounded result beside live data.
	_live_status = _note(full,"")
	_status = _note(full,"Ready.")
	_status.tooltip_text = "Latest action result. Live counters update above."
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

func _set_advanced_limits(enabled: bool) -> void:
	for key: String in ["fps","render","pixel","rapier"]:
		(_widgets[key] as SpinBox).max_value = 1000 if enabled else 240
	if not OS.has_feature("web"): (_widgets["workers"] as SpinBox).max_value = 32 if enabled else 16

func _save_workers() -> void:
	var requested: Variant = _requested_workers()
	if OS.has_feature("web"):
		var reason: String = preload("res://scripts/web_execution_policy.gd").worker_request_error(int(requested))
		if not reason.is_empty(): _status.text = reason; return
	var saved := WorkerPreferences.save_request(requested)
	if not saved.get("ok",false):
		_status.text = "Worker setting was not saved. " + str(saved.get("error",""))
		return
	_status.text = "Native workers saved. Return to the launcher and open a new Workbench to apply; the current worker is unchanged."
	if OS.has_feature("web"):
		preload("res://scripts/web_platform.gd").ensure(get_tree()).flush_user_storage()
		_status.text += " Browser storage synchronization requested."
	else:
		preload("res://scripts/export_path_actions.gd").show_for(_status,WORKER_PATH)

func reset_baseline() -> void:
	# Restore may follow an explicit return to the ordinary range. Keep the
	# displayed rates consistent with the captured session baseline.
	if _default_fps > 240 or _default_rapier_hz > 240:
		_set_toggle("advanced",true)
		_set_advanced_limits(true)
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
		"frame_time_ms":host.frame_time_ms}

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
		"native_workers_next_launch":int(_requested_workers())}

func _session_identity() -> Dictionary:
	if not is_instance_valid(host) or not is_instance_valid(workbench) \
			or host.latest_snapshot == null:
		return {}
	return {"host":host.get_instance_id(),
		"world_generation":int(host.latest_snapshot.render_world_generation),
		"request_serial":int(host._microscenario_request_serial),
		"actor_session":host.physical_actor_session.get_instance_id() \
			if host.physical_actor_session != null else 0,
		"pilot":workbench.pilot_id()}

func _capture_matches_session() -> bool:
	return is_instance_valid(host) and is_instance_valid(workbench) \
		and host.is_inside_tree() and workbench.is_inside_tree() \
		and not host.paused and host.pending_microscenario_apply.is_empty() \
		and not _capture_owner.is_empty() and _session_identity() == _capture_owner

func _can_start_capture() -> bool:
	if _capturing: return false
	if not is_instance_valid(host) or not is_instance_valid(workbench): return false
	if host.has_method("workbench_mechanical_active") and (host.workbench_mechanical_active() \
			or (host.has_method("workbench_mechanical_replacement_required") and host.workbench_mechanical_replacement_required())):
		_status.text = "Structures owns the active timeline. Use its interval and segment diagnostics; this actor capture is not admitted."
		return false
	if workbench.applied.is_empty() or host.paused or host.latest_snapshot == null:
		_status.text = "Start Play before capturing an active session."
		return false
	if not host.pending_microscenario_apply.is_empty():
		_status.text = "Wait for the requested Workbench replacement before capturing."
		return false
	if host.engine_lab_scripted_input or host.engine_lab_replay_active:
		_status.text = "Another scripted input experiment is active. Finish it before capturing."
		return false
	return true

func _begin_capture(kind: String, scripted: bool) -> void:
	_capture_serial += 1
	_capture_kind = kind
	_capture_scripted = scripted
	_capture_owner = _session_identity()
	_capturing = true
	_capture_timer = Timer.new()
	_capture_timer.one_shot = true
	_capture_timer.ignore_time_scale = true
	_capture_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_timer.timeout.connect(_capture_timeout.bind(_capture_serial))
	add_child(_capture_timer)
	_capture_deadline_usec = Time.get_ticks_usec() + int(BENCH_SECONDS * 1000000.0)
	_capture_timer.start(BENCH_SECONDS)
	set_process(true)

func _retire_capture() -> void:
	# Stopping the owned Timer prevents future delivery; the serial also refuses
	# a completion that was already queued before Stop and a new request.
	_capture_serial += 1
	if is_instance_valid(_capture_timer):
		_capture_timer.stop()
		_capture_timer.queue_free()
	_capture_timer = null
	_capture_deadline_usec = 0
	if _capture_scripted and is_instance_valid(host):
		host.engine_lab_set_scripted_input(false)
	_capture_scripted = false
	_capturing = false
	_trace_running = false
	_capture_kind = ""
	_capture_owner.clear()
	_capture_before.clear()
	_capture_settings.clear()
	set_process(false)

func _capture_timeout(serial: int) -> void:
	if not _capturing or serial != _capture_serial: return
	if not _capture_matches_session():
		cancel_capture("Workbench paused, changed owner or started a replacement.")
		return
	# A Timer created during a frame can consume that frame's elapsed delta,
	# including time before this request began. It is only a wake-up source:
	# the request's monotonic deadline decides whether the interval is complete.
	var remaining_usec: int = _capture_deadline_usec - Time.get_ticks_usec()
	if remaining_usec > 0:
		_capture_timer.start(float(remaining_usec) / 1000000.0)
		return
	if _capture_kind == "trace":
		finish_pose_trace()
	else:
		_finish_benchmark()

func cancel_capture(reason: String = "Cancelled by user.") -> void:
	if not _capturing: return
	var report: Dictionary = {"capture_status":"cancelled", "reason":reason,
		"capture_request":_capture_serial, "session_identity":_capture_owner.duplicate(true)}
	if _trace_running and is_instance_valid(host):
		# Keep the partial trace inspectable while explicitly recording that it
		# was cancelled. Closing its existing host capture releases observers.
		host.workbench_pose_trace.observe_event({"event":"engine_lab_capture_cancelled",
			"time_usec":Time.get_ticks_usec(), "reason":reason,
			"capture_request":_capture_serial})
		report["partial_trace"] = host.finish_workbench_pose_trace()
	_retire_capture()
	if is_instance_valid(_output): _output.text = JSON.stringify(report,"  ")
	if is_instance_valid(_status): _status.text = "Capture cancelled · " + reason

func start_benchmark(scripted: bool) -> void:
	if not _can_start_capture(): return
	if scripted and not host.engine_lab_set_scripted_input(true):
		_status.text = "Select a human-controlled flyer and start Play."
		return
	_begin_capture("benchmark", scripted)
	_status.text = "Recording ten seconds..."
	_capture_before = _sample()
	_capture_deadline_usec = int(_capture_before.time_usec) + int(BENCH_SECONDS * 1000000.0)
	_capture_settings = configuration()

func _finish_benchmark() -> void:
	var before: Dictionary = _capture_before.duplicate(true)
	var settings: Dictionary = _capture_settings.duplicate(true)
	var owner: Dictionary = _capture_owner.duplicate(true)
	var serial: int = _capture_serial
	var scripted: bool = _capture_scripted
	var after: Dictionary = _sample()
	var elapsed: float = maxf(0.001,
		float(int(after.time_usec)-int(before.time_usec))/1000000.0)
	var counts: Dictionary = {}
	for key: String in ["process_frames","physics_frames","native_ticks",
			"rapier_steps","render_uploaded_serial"]:
		counts[key] = int(after[key])-int(before[key])
		if int(counts[key]) < 0:
			cancel_capture("Session counters restarted; no combined rate was published.")
			return
	var guard: Dictionary = {}
	for key: String in after.guard:
		guard[key] = int(after.guard[key])-int(before.guard.get(key,0))
	var report: Dictionary = {"schema":"engine-lab-001-actual-clock-v1",
		"capture_status":"completed", "capture_request":serial, "session_identity":owner,
		"input_mode":"four_direction_60_steps_per_leg" if scripted else "manual",
		"elapsed_seconds":elapsed,"settings":settings,
		"before":before,"after":after,"counts":counts,"guard_delta":guard,
		"render_callback_fps":float(counts.process_frames)/elapsed,
		"native_actual_hz":float(counts.native_ticks)/elapsed,
		"rapier_actual_hz":float(counts.rapier_steps)/elapsed}
	var stamp: String = Time.get_datetime_string_from_system().replace(":","-")
	var filename: String = "user://engine-lab-"+stamp+"-"+str(before.time_usec) \
		+("-scripted" if scripted else "-manual")+".json"
	var file: FileAccess = FileAccess.open(filename,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"  ")+"\n")
		file.close()
	_retire_capture()
	_output.text = JSON.stringify({"capture_status":"completed", "capture_request":serial,
		"path":ProjectSettings.globalize_path(filename) if file != null else "",
		"settings":settings,"mode":report.input_mode,
		"elapsed":elapsed,"render_fps":report.render_callback_fps,
		"native_hz":report.native_actual_hz,"rapier_hz":report.rapier_actual_hz,
		"guard":guard},"  ")
	_status.text = "Capture saved." if file != null else "Capture completed, file could not be saved"
	if file != null: preload("res://scripts/export_path_actions.gd").show_for(_status,filename)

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
		_status.text = "Test It requires the separate engineering component (Run-Test-It.ps1)." \
			if OS.get_environment("WB_WORKBENCH_EVALUATOR") == "1" else \
			"Missing packaged Run-Test-It.ps1; extract the complete current ZIP."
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
	if not _can_start_capture(): return
	var settings: Dictionary = configuration()
	settings["capture_request"] = _capture_serial + 1
	settings["session_identity"] = _session_identity()
	if not host.begin_workbench_pose_trace(settings):
		_status.text = "Pose trace unavailable; install a physical Workbench session."
		return
	if scripted and not host.engine_lab_set_scripted_input(true):
		host.workbench_pose_trace.observe_event({"event":"engine_lab_capture_cancelled",
			"time_usec":Time.get_ticks_usec(), "reason":"Scripted input was not admitted."})
		host.finish_workbench_pose_trace()
		_status.text = "Select a human-controlled flyer and start Play before scripted tracing."
		return
	_begin_capture("trace", scripted)
	_trace_running = true
	_status.text = "Pose trace active: every displayed overlay frame, up to 10 seconds."


func finish_pose_trace() -> void:
	if not _trace_running: return
	if not _capture_matches_session():
		cancel_capture("Workbench paused, changed owner or started a replacement.")
		return
	var report: Dictionary = host.finish_workbench_pose_trace()
	_retire_capture()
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
	var labels := {"auto":"Automatic", "full":"Full texture", "blit":"Incremental GPU",
		"spans":"GPU spans", "tiles":"GPU tiles"}
	var explanation := str(state.get("fallback_reason",""))
	_publication_status.text = "Requested: %s | Active: %s | last update: %s bytes%s" % [
		str(labels.get(state.get("requested_mode","auto"),"Automatic")),
		str(labels.get(state.get("backend","pending"),"Pending")),str(state.get("submitted_bytes",0)),
		(" | "+explanation) if not explanation.is_empty() else ""]

func _refresh() -> void:
	if host == null or _live_status == null or _capturing: return
	_refresh_publication()
	var state: Dictionary = _sample()
	var pace: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	_live_status.text = "FPS %.0f  |  native tick %d  |  Rapier step %d  |  render serial %d  |  Pixel target %dHz  |  guard vetoes %d" % [
		float(state.fps_now),int(state.native_ticks),int(state.rapier_steps),
		int(state.render_uploaded_serial),int(pace.target_hz),
		int(state.guard.get("budget_vetoes",0))]
	var timing: Dictionary = host.workbench_presentation_frame.get("material_timing",{})
	if not timing.is_empty():
		var material_age: int = int(timing.get("material_age_usec",-1))
		var upload_interval: int = int(timing.get("upload_interval_usec",-1))
		_live_status.text += "\nMaterial age %s  |  blend %.1f ms  |  measured upload interval %s" % [
			"%.1f ms" % (float(material_age)/1000.0) if material_age>=0 else "unknown",
			float(timing.get("blend_duration_usec",0))/1000.0,
			"%.1f ms" % (float(upload_interval)/1000.0) if upload_interval>0 else "unknown"]

func _requested_workers() -> Variant:
	if OS.has_feature("web"): return (_widgets["workers"] as OptionButton).get_selected_id()
	return (_widgets["workers"] as SpinBox).value
