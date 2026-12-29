extends HBoxContainer

# Optional additional view of the normal pilot and course actions.
# No separate controller, tick source or saved steering state.
var wb: Control
var trace = preload("res://scripts/workbench_helm_trace.gd").new()
var _pause: Button
var _hold: Button
var _release: Button
var _keys := {}
var _focus: Button
var _goal: Label
var _erase: Button
var _log: Button

func mount(bench: Control) -> void:
	wb = bench
	name = "Helm"
	hide()
	wb.add_child(self)
	set_process(false)
	wb.actions.register_action("drive.helm","Drive · Helm strip","Pilot, focus, pause, release all and inspect the current job.",toggle)
	trace.mount(wb)

func toggle() -> bool:
	if visible and wb.host.workbench_toggle_hold:
		wb.host.set_workbench_toggle_hold(false)
	set_open(not visible)
	return true

func set_open(value: bool) -> void:
	if value and not is_instance_valid(_pause): _build()
	visible = value
	set_process(value)
	if visible: _refresh()
	elif trace.enabled: trace.stop()

func _button(caption: String, action: Callable, hint: String) -> Button:
	var button: Button = wb._button(self,caption,action)
	button.focus_mode = FOCUS_NONE
	button.tooltip_text = hint
	return button

func _build() -> void:
	_pause = _button("Resume",wb.toggle_pause,"Play or pause [P]. Pause releases the controls.")
	_pause.custom_minimum_size.x = 68
	_hold = _button("Toggle hold",func() -> void: wb.host.set_workbench_toggle_hold(not wb.host.workbench_toggle_hold),
		"Latch a direction with one tap. Repeat to release, tap the opposite to reverse. Off by default.")
	_hold.toggle_mode = true
	_hold.custom_minimum_size.x = 112
	_release = _button("Release all",_release_all,"Cancel the pilot command. Release physical keys before the next tap.")
	_release.add_theme_color_override("font_color",Color("ffad88"))
	for key: Key in [KEY_A,KEY_D,KEY_W,KEY_S]:
		var b := _button(OS.get_keycode_string(key),_tap.bind(key),"Tap to engage or release this direction.")
		b.toggle_mode = true
		b.custom_minimum_size.x = 32
		b.add_theme_color_override("font_pressed_color",Color("ffdb71"))
		_keys[key] = b
	_focus = _button("Focus",_focus_job,"Follow the current pilot.")
	_focus.custom_minimum_size.x = 102
	_goal = Label.new()
	_goal.size_flags_horizontal = SIZE_EXPAND_FILL
	_goal.clip_text = true
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_goal.add_theme_color_override("font_color",Color("9bead7"))
	add_child(_goal)
	_erase = _button("Eraser",_erase_switch,"PAINT · switch between left-drag Eraser and Brush. Right-drag also erases.")
	_erase.toggle_mode = true
	_log = _button("Trace",_trace_switch,"Record the last 512 input and step intervals locally. Stop to save in user://.")
	_log.toggle_mode = true
	_button("Shot",_shot,"Save only the Workbench viewport to the local profile.")
	_button("×",toggle,"Close the strip, turn off Toggle hold and stop tracing.")

func _release_all() -> void:
	trace.note("release_all")
	wb.host.cancel_playable_course_input()
	_refresh()

func _tap(key: Key) -> void:
	if not wb.host.workbench_tap(key,true): wb.message = "Resume and release held controls before tapping."
	_refresh()

func _focus_job() -> void:
	wb.scene_composer.live.track()
	trace.note("focus")
	_refresh()

func _erase_switch() -> void:
	wb.paint_editor.select_tool("Brush" if _erasing() else "Eraser")
	trace.note("paint",{"tool":wb.paint_editor.tool_name()})
	_refresh()

func _erasing() -> bool:
	return wb._tool.selected == 0 and wb.paint_editor.tool_name()=="Eraser"

func _shot() -> void:
	var viewport := get_viewport()
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport) or not is_inside_tree(): return
	var path := "user://helm-%d-%d.png" % [OS.get_process_id(),Time.get_ticks_usec()]
	if viewport.get_texture().get_image().save_png(path)==OK:
		trace.note("shot",{"path":path})
		wb.message = "Saved "+path
	else: wb.message = "Could not save the Workbench view."

func _trace_switch() -> void:
	if trace.enabled: trace.stop()
	else: trace.start()
	_refresh()

func _process(_dt: float) -> void:
	if visible and is_instance_valid(_pause): _refresh()

func _refresh() -> void:
	var host: Control = wb.host
	_pause.text = "Resume" if host.paused else "Pause"
	var mode: bool = host.workbench_toggle_hold
	var keys: String = host.workbench_latched_movement()
	_hold.set_pressed_no_signal(mode)
	_hold.text = ("Hold · " + (keys if not keys.is_empty() else "idle")) if mode else "Toggle hold"
	_release.disabled = wb.pilot_slot < 0 and keys.is_empty()
	for key: Key in _keys:
		var b: Button = _keys[key]
		b.visible = mode and (key in [KEY_A,KEY_D] or not wb.tracked_pilot())
		b.disabled = host.paused or wb.pilot_slot < 0 or host._actor_input_rearm
		b.set_pressed_no_signal(host._workbench_latch.held(key))
	_focus.text = "Focus #%d" % wb.pilot_id() if wb.pilot_slot>=0 else "Observer"
	_focus.disabled = wb.pilot_slot<0
	_focus.tooltip_text = wb.pilot_description()+" · Follow this pilot. Use the radio to take the next job."
	_erase.set_pressed_no_signal(_erasing())
	_log.set_pressed_no_signal(trace.enabled)
	_log.text = "● Trace" if trace.enabled else "Trace"
	var task: String = wb.route.status()
	if wb.route._rows.is_empty(): task = wb.pilot_description() + " · Focus pilot"
	if wb.route.progress < wb.route._rows.size():
		var row: Dictionary = wb.route._rows[wb.route.progress]
		if row.action == "survey":
			var field: Control = wb.fieldwork
			var ready: bool = is_instance_valid(field.strip) and field.strip.visible and field._row.get("label","")==row.survey
			var action := "Inspect" if not ready else ("Erase → Watch" if field._row.gate.is_empty() else str(field.operate.text))
			if ready and not field._phase.is_empty(): action = "Measuring…"
			task = task.replace("Fieldwork",action)
		elif host.paused and row.actor==wb.pilot_id() and wb.route._held.is_empty():
			task = "%02d/%02d   %s   ·   Resume" % [wb.route.progress+1,wb.route._rows.size(),row.label]
	if not host.paused and mode and host._actor_input_rearm and wb.pilot_slot>=0:
		task = "Release held controls to rearm · " + task
	_goal.text = task
	_goal.tooltip_text = task

func _exit_tree() -> void:
	if trace.enabled: trace.stop()
