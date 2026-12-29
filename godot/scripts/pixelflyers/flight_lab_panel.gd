extends Window

# Main-thread presentation only. Workbench owns preparation, transactions and
# scripted inputs; native cells and Rapier bodies never belong to this Window.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Experiments = preload("res://scripts/pixelflyers/lab_experiments.gd")
const Timing = preload("res://scripts/pixelflyers/timing_observation.gd")
const WEATHER := ["clear","crosswind","gusts","thermals","storm","shear","lab_clear","lab_headwind","lab_tailwind","lab_crosswind","lab_gust_damage","expedition","thermal_frontier","canyon","archipelago","storm_front","stratos","alpine_soaring","canyon_descent","thermal_archipelago","storm_corridor","industrial_airlift","mountain_wave"]
const WEATHER_LABELS := ["Clear","Crosswind","Gusts","Thermal updraft","Storm field","Altitude shear","Lab: calm","Lab: headwind","Lab: tailwind","Lab: vertical crosswind","Lab: gust / thermal / downdraft","Expedition cloud banks","Thermal frontier","Canyon ridge and lee flow","Coastal sea breeze","Moving storm front","Stratospheric layers","Alpine Soaring","Canyon Descent","Thermal Archipelago","Storm Corridor","Industrial Airlift","Mountain Wave"]
const FLIGHT_FIELDS := ["max_thrust","torque","angular_damping","aero_scale","wing_area","body_drag_coefficient","pump_multiplier","unweight_multiplier","assistance_scale","manual_aero_control_speed","separate_drag_centers"]
const FLIGHT_LABELS := ["Maximum thrust","Steering torque","Angular damping","Aerodynamic force scale","Lumped wing area","Body drag coefficient","Pump weight multiplier","Unweight multiplier","Assistance strength (0 off / 1 full)","Manual aero reference speed (0 = direct)","Separate attached drag center (0/1)"]

var workbench: Control
var host: Control
var tabs: TabContainer
var widgets: Dictionary = {}
var _mounted := false
var _syncing := false
var _refresh_seconds := 0.0
var _snapshot: Dictionary = {}
var _status: Label
var _aircraft_note: Label
var _environment_note: Label
var _navigation_status: Label
var _experiment_note: Label
var _telemetry: RichTextLabel
var _material_state: RichTextLabel
var _record_status: Label
var _map: NavigationStrip
var _history: HistoryPlot
var _vectors: ForceView
var _save_dialog: FileDialog
var _recorder = Experiments.new()
var _recording := false
var _record_identity := ""
var _record_last_tick := -1
var _record_last_time := -1.0
var _staged_atmosphere: Dictionary = {}

class NavigationStrip extends Control:
	var extent := Vector2i(512,512)
	var landmarks: Array = []
	var aircraft_position := Vector2.ZERO
	var has_aircraft := false

	func _draw() -> void:
		var area := Rect2(Vector2(10,8),Vector2(maxf(1.0,size.x-20),maxf(1.0,size.y-16)))
		draw_style_box(_background(),area)
		for landmark: Dictionary in landmarks:
			var point: Variant = landmark.get("position")
			if not point is Vector2: continue
			var location: Vector2 = area.position+Vector2(point.x/maxf(1,extent.x),point.y/maxf(1,extent.y))*area.size
			draw_circle(location,3.0,Color(0.65,0.76,0.8))
		if has_aircraft:
			var fraction := Vector2(aircraft_position.x/maxf(1,extent.x),aircraft_position.y/maxf(1,extent.y))
			var marker := area.position+fraction.clamp(Vector2.ZERO,Vector2.ONE)*area.size
			draw_circle(marker,5.0,Color(0.42,0.94,0.91))
			draw_line(marker-Vector2(0,8),marker+Vector2(0,8),Color.WHITE,1.0)

	static func _background() -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.035,0.055,0.075)
		box.border_color = Color(0.18,0.28,0.36)
		box.set_border_width_all(1)
		return box

class HistoryPlot extends Control:
	var rows: Array = []
	var metric := "speed"
	var tint := Color(0.4,0.9,0.85)

	func _draw() -> void:
		var area := Rect2(Vector2(10,12),Vector2(maxf(1.0,size.x-20),maxf(1.0,size.y-24)))
		draw_style_box(NavigationStrip._background(),area)
		var points := PackedVector2Array()
		var values: Array[float] = []
		for row: Dictionary in rows:
			var value: Variant = row.get(metric)
			if (value is float or value is int) and is_finite(float(value)): values.append(float(value))
		if values.size()<2: return
		var low: float = values.min()
		var high: float = values.max()
		var span := maxf(high-low,0.001)
		for index: int in values.size():
			points.append(area.position+Vector2(float(index)/(values.size()-1)*area.size.x,
				(1.0-(values[index]-low)/span)*area.size.y))
		draw_polyline(points,tint,1.5,true)
		var font := ThemeDB.fallback_font
		draw_string(font,area.position+Vector2(7,18),"%s  %.3f … %.3f" % [metric,low,high],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE)

class ForceView extends Control:
	var values: Dictionary = {}
	var enabled := true
	const COLORS := {"thrust":Color(0.9,0.64,0.3),"lift":Color(0.35,0.9,0.65),
		"drag":Color(0.95,0.45,0.45),"effective_weight":Color(0.65,0.7,0.95),
		"assistance_force":Color(0.3,0.85,0.95)}

	func diagram_vectors() -> Dictionary:
		# Existing receipt forces, in world axes. All arrows share one scale;
		# unavailable/nonfinite components cannot hide the other measured forces.
		var components: Dictionary = {}
		var largest: float = 1.0
		for key: String in COLORS:
			var value: Variant = values.get(key)
			if not value is Vector2 or not value.is_finite(): continue
			var magnitude: float = sqrt(float(value.x)*float(value.x)+float(value.y)*float(value.y))
			if magnitude<0.0001: continue
			components[key] = value
			largest = maxf(largest,magnitude)
		var arrows: Dictionary = {}
		var available: float = maxf(0.0,minf(size.x,size.y))*0.36
		for key: String in components:
			var force: Vector2 = components[key]
			arrows[key] = Vector2(float(force.x)/largest*available,float(force.y)/largest*available)
		return arrows

	func _draw() -> void:
		draw_style_box(NavigationStrip._background(),Rect2(Vector2.ZERO,size))
		if not enabled: return
		var centre := size*0.5
		draw_circle(centre,4.0,Color.WHITE)
		var arrows: Dictionary = diagram_vectors()
		for key: String in arrows:
			var arrow: Vector2 = arrows[key]
			var ending := centre+arrow
			draw_line(centre,ending,COLORS[key],2.0,true)
			var back := -arrow.normalized()*7.0
			draw_line(ending,ending+back.rotated(0.5),COLORS[key],2.0,true)
			draw_line(ending,ending+back.rotated(-0.5),COLORS[key],2.0,true)

func mount(controller: Control) -> void:
	if _mounted: return
	_mounted = true
	workbench = controller
	host = controller.get("host") as Control
	hide()
	title = "CyberSand / PixelFlyers / Flight & Wind Lab"
	transient = true
	exclusive = false
	handle_input_locally = true
	theme = controller.theme
	WindowPolicy.configure(self,controller.get_window(),Vector2i(1040,760),Vector2i(740,520))
	close_requested.connect(_close)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	var full := VBoxContainer.new()
	full.add_theme_constant_override("separation",8)
	margin.add_child(full)
	var title_label := _note(full,"PIXELFLYERS · FLIGHT & WIND LAB")
	title_label.add_theme_font_size_override("font_size",21)
	_note(full,"Pilot aircraft, inspect wind and forces, carry materials and change aircraft structure in the same running World.")
	tabs = TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	full.add_child(tabs)
	_build_deck(_page("Flight deck"))
	_build_flight(_page("Flight & atmosphere"))
	_build_material(_page("Material laboratory"))
	_build_experiments(_page("Experiments"))
	_build_telemetry(_page("Telemetry"))
	_status = _note(full,"Choose an aircraft and environment, then create a flight.")
	_status.custom_minimum_size.y = 40
	var footer := HFlowContainer.new()
	full.add_child(footer)
	_button(footer,"Pause / resume",func() -> void: _call_workbench("toggle_pause",[],"Pause / resume"))
	_button(footer,"One step",func() -> void: _call_workbench("step_once",[],"Single step"))
	_button(footer,"Return to flight",_close)
	_build_export()
	_update_descriptions()
	set_process(true)

func open() -> void:
	if not _mounted: return
	if workbench.has_method("_cancel"): workbench.call("_cancel")
	refresh()
	_sync_staged_controls()
	WindowPolicy.open(self)

func _close() -> void:
	if workbench!=null and workbench.has_method("_cancel"): workbench.call("_cancel")
	hide()

func _process(delta: float) -> void:
	if not _mounted or (not visible and not _recording): return
	_refresh_seconds += delta
	if _refresh_seconds<0.15: return
	_refresh_seconds = 0.0
	refresh()

func _page(caption: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	return body

func _note(parent: Control, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _section(parent: Control, caption: String) -> void:
	parent.add_child(HSeparator.new())
	var label := _note(parent,caption)
	label.add_theme_font_size_override("font_size",17)

func _row(parent: Control, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var label := _note(row,caption)
	label.custom_minimum_size.x = 180
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row

func _options(parent: Control, key: String, caption: String, entries: Array, labels: Array = []) -> OptionButton:
	var row := _row(parent,caption)
	var select := OptionButton.new()
	select.custom_minimum_size.x = 320
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index: int in entries.size():
		select.add_item(str(labels[index] if index<labels.size() else entries[index]))
		select.set_item_metadata(index,entries[index])
	row.add_child(select)
	WindowPolicy.configure_popup_font(select.get_popup())
	widgets[key] = select
	return select

func _selected(key: String) -> Variant:
	var control: OptionButton = widgets[key]
	return control.get_item_metadata(control.selected) if control.selected>=0 else null

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 34
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _switch(parent: Control, key: String, caption: String, operation: String) -> CheckButton:
	var control := CheckButton.new()
	control.text = caption
	control.toggled.connect(func(value: bool) -> void:
		if not _syncing: _edit(operation,{"enabled":value}))
	parent.add_child(control)
	widgets[key] = control
	return control

func _slider(parent: Control,key: String,caption: String,low: float,high: float,increment: float,initial: float) -> void:
	var row := _row(parent,caption)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = increment
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x = 150
	row.add_child(slider)
	var value := SpinBox.new()
	value.min_value = low
	value.max_value = high
	value.step = increment
	value.value = initial
	value.custom_minimum_size.x = 115
	row.add_child(value)
	slider.value_changed.connect(value.set_value_no_signal)
	value.value_changed.connect(slider.set_value_no_signal)
	widgets[key] = value
	widgets[key+"_slider"] = slider

func _build_deck(parent: Control) -> void:
	var ids := Aircraft.ids()
	var names: Array = []
	for id: String in ids: names.append(str(Aircraft.record(id).name))
	_options(parent,"aircraft","Aircraft",ids,names).item_selected.connect(func(_index: int) -> void: _update_descriptions())
	_aircraft_note = _note(parent,"")
	var environment_names: Array = []
	for id: String in Environments.IDS: environment_names.append(Environments.TITLES[id])
	_options(parent,"environment","Environment",Environments.IDS,environment_names).item_selected.connect(func(_index: int) -> void: _update_descriptions())
	var canvas_names: Array = []
	for extent: Vector2i in Environments.CANVASES: canvas_names.append(Environments.canvas_label(extent))
	_options(parent,"canvas","Canvas (height × width)",Environments.CANVASES,canvas_names).select(3)
	_environment_note = _note(parent,"")
	var buttons := HFlowContainer.new()
	parent.add_child(buttons)
	_button(buttons,"Create selected flight world",func() -> void:
		_call_workbench("pixelflyers_environment",[_selected("environment"),_selected("canvas"),_selected("aircraft")],"Create flight world"))
	_button(buttons,"Replace selected aircraft",func() -> void: _edit("replace",{"model":_selected("aircraft")}))
	_note(parent,"Create flight world replaces the current authored canvas. Save current flight below retains a snapshot. Replace aircraft retains the environment and creates a fresh selected airframe.")
	_section(parent,"CURRENT FLIGHT SNAPSHOT")
	var snapshot_row := _row(parent,"Snapshot name")
	var snapshot_name := LineEdit.new()
	snapshot_name.text = "pixelflyers-flight"
	snapshot_name.max_length = 48
	snapshot_name.custom_minimum_size.x = 240
	snapshot_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	snapshot_name.tooltip_text = "Use 1–48 letters, digits, underscores or hyphens. Saving the same name replaces its earlier snapshot."
	snapshot_row.add_child(snapshot_name)
	widgets["snapshot_name"] = snapshot_name
	var snapshot_buttons := HFlowContainer.new()
	parent.add_child(snapshot_buttons)
	widgets["snapshot_save"] = _button(snapshot_buttons,"Save current flight",func() -> void: _snapshot_action(false))
	widgets["snapshot_reopen"] = _button(snapshot_buttons,"Reopen named flight",func() -> void: _snapshot_action(true))
	widgets["snapshot_scope"] = _note(parent,"Save keeps current material identities plus aircraft geometry, cargo, atmosphere and motion. Reopen replaces the active world and starts paused. World fractional fluid quantities reset to material defaults; flow, pressure, heat and timers restart, and airborne World parcels are not saved.")
	_section(parent,"NAVIGATION")
	_map = NavigationStrip.new()
	_map.custom_minimum_size = Vector2(450,110)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_map)
	_navigation_status = _note(parent,"Select an aircraft to see distances to nearby landmarks.")
	_note(parent,"Dots show authored landmarks; the bright marker is the observed aircraft position. This overview does not scan the cellular World.")
	_section(parent,"FLIGHT CONTROLS")
	_note(parent,"W / Up thrust · S / Down reverse where supported · A / D torque\nCtrl Pump · Space Unweight · Shift Brace · F Boost · R Airbrake · T Flaps\nB Ballast · Q / E Trim · G Drop Weight · V Dispense · C Collect material\nBoth Pump and Unweight restore neutral effective gravity. The flight model uses forces and torque.")

func _build_flight(parent: Control) -> void:
	_options(parent,"model","Force model",Flight.MODELS,["Thrust driven","Lumped lift and drag","Distributed surfaces"])
	_button(parent,"Apply force model",func() -> void: _edit("model",{"model":_selected("model")}))
	_options(parent,"assistance","Assistance",Flight.ASSISTANCE,["Manual","Attitude assistance","Velocity assistance","Hover assistance","Altitude hold","Glide attitude assistance"])
	_button(parent,"Apply assistance",func() -> void: _edit("assistance",{"value":_selected("assistance")}))
	var switches := HFlowContainer.new()
	parent.add_child(switches)
	_switch(switches,"glide","Glide / propulsion off","glide")
	_switch(switches,"airbrake","Airbrake","airbrake")
	_switch(switches,"flaps","Variable surfaces","flaps")
	_switch(parent,"unlimited_energy","Unlimited laboratory energy","unlimited_energy")
	_section(parent,"PROPULSION AND RESPONSE TUNING")
	_options(parent,"flight_field","Parameter",FLIGHT_FIELDS,FLIGHT_LABELS).item_selected.connect(func(_index: int) -> void: _stage_flight_parameter())
	_slider(parent,"flight_value","Staged value",0.0,5000.0,1.0,640.0)
	_button(parent,"Apply selected flight parameter",func() -> void:
		_edit("flight",{"field":str(_selected("flight_field")),"value":float(widgets.flight_value.value)}))
	_note(parent,"Tuning uses the same bounded runtime force model. The wing-area control affects lumped lift; distributed surfaces retain their authored areas and surviving material fractions.")
	_section(parent,"MASS AND TRIM")
	_slider(parent,"ballast","Additional inertial mass",0.0,20.0,0.1,0.0)
	_button(parent,"Apply actual ballast",func() -> void: _edit("ballast",{"value":widgets.ballast.value}))
	_slider(parent,"trim","Aerodynamic trim",-1.0,1.0,0.05,0.0)
	_button(parent,"Apply aerodynamic trim",func() -> void: _edit("trim",{"value":widgets.trim.value}))
	_note(parent,"Ballast changes actual mass. Trim adjusts aerodynamic response; Pump and Unweight change effective weight while held. These are separate mechanisms.")
	_section(parent,"ATMOSPHERIC FIELDS")
	_options(parent,"weather","Field preset",WEATHER,WEATHER_LABELS)
	_button(parent,"Stage field preset",_stage_weather)
	_slider(parent,"density","Effective air density",0.0,4.0,0.05,1.0)
	_slider(parent,"wind_x","Horizontal wind",-160.0,160.0,1.0,0.0)
	_slider(parent,"wind_y","Vertical wind (+ down)",-120.0,120.0,1.0,0.0)
	_slider(parent,"turbulence","Turbulence amplitude",0.0,80.0,1.0,0.0)
	_button(parent,"Apply staged atmosphere",_apply_weather)
	var weather_controls := HFlowContainer.new()
	parent.add_child(weather_controls)
	# Keep presentation separate from staged atmospheric physics.
	for item: Array in [["sky_visible","Sky"],["weather_visible","Clouds & plumes"],["wind_visible","Wind field"]]:
		var key: String = item[0]
		var toggle := CheckBox.new()
		toggle.text = item[1]
		toggle.toggled.connect(func(enabled: bool) -> void: workbench.pixel_flight.set(key,enabled))
		weather_controls.add_child(toggle)
		widgets[key] = toggle
	_note(parent,"Shared weather follows completed physics steps. Pause freezes it; adding aircraft does not restart it. Bounded local clouds and engine plumes are atmospheric proxies and never debit native matter.")
	_note(parent,"Analytic density, wind, gusts and thermals alter relative airflow. Smoke, vapour, dust and rain in the authored environments are finite native materials; field controls do not create material.")

func _build_material(parent: Control) -> void:
	_note(parent,"Material removal updates the native local cells, collision geometry, mass properties and surviving aerodynamic regions at Workbench's safe reconstruction boundary.")
	_switch(parent,"environment_damage","Environmental material reactions (experimental)","environment_damage")
	_switch(parent,"impact_damage","Progressive impact damage and coherent breakup","impact_damage")
	_note(parent,"Impact damage uses measured contact impulse with bounded local erosion. It is a game-scale failure model. The last cell remains as an outbox carrier; refused transfers retain material.")
	_note(parent,"Enable contact-driven material failure to let nearby native materials react with exposed aircraft cells. Reactions use the existing simulation rules and can pause briefly while the changed structure is installed.")
	var actions := HFlowContainer.new()
	parent.add_child(actions)
	_button(actions,"Remove wing material",func() -> void: _edit("damage_wing"))
	_button(actions,"Cut tail connection",func() -> void: _edit("cut_tail"))
	_button(actions,"Sever control linkage",func() -> void: _edit("cut_linkage"))
	_button(actions,"Sever engine support",func() -> void: _edit("cut_engine"))
	_button(actions,"Detach components",func() -> void: _edit("fragment"))
	_button(actions,"Breach cargo compartment",func() -> void: _edit("breach_cargo"))
	_button(actions,"Restore airframe",func() -> void: _edit("restore"))
	_section(parent,"PAYLOAD AND MASS")
	var payload_actions := HFlowContainer.new()
	parent.add_child(payload_actions)
	_button(payload_actions,"Refill laboratory inventory",func() -> void: _edit("refill"))
	_button(payload_actions,"Drop physical ballast",func() -> void: _edit("drop_weight"))
	_note(parent,"V dispenses the selected aircraft's real stored material into empty world cells. Accepted transfers debit stock and body mass; blocked cells retain stock. Refill is an explicit laboratory material source. NIMBUS carries Water; HELIX and ATLAS-AIR carry Sand.")
	_material_state = RichTextLabel.new()
	_material_state.bbcode_enabled = false
	_material_state.fit_content = true
	_material_state.selection_enabled = true
	_material_state.custom_minimum_size.y = 170
	parent.add_child(_material_state)
	_note(parent,"Detached material remains owned until accepted into the World. Fragments inherit rigid-body motion; the whole-cell material outlet places cells at rest. Water collection accepts only complete cells under the current native water law.")

func _build_experiments(parent: Control) -> void:
	_options(parent,"experiment","Preset",Experiments.IDS,Experiments.TITLES).item_selected.connect(func(_index: int) -> void: _update_descriptions())
	_experiment_note = _note(parent,"")
	var controls := HFlowContainer.new()
	parent.add_child(controls)
	_button(controls,"Prepare preset",func() -> void: _experiment("prepare"))
	_button(controls,"Run repeatable inputs",func() -> void: _experiment("run"))
	_button(controls,"Stop scripted inputs",func() -> void: _experiment("stop"))
	_note(parent,"Prepare constructs the preset world and initial aircraft. Run applies the preset's bounded controls through the actual aircraft runtime. Structural events may pause for safe reconstruction; they are recorded as interruptions. Outcomes require observing the run.")
	_section(parent,"BOUNDED SESSION RECORDING")
	var record_controls := HFlowContainer.new()
	parent.add_child(record_controls)
	_button(record_controls,"Start recording",start_recording)
	_button(record_controls,"Stop recording",stop_recording)
	_button(record_controls,"Export JSON log",func() -> void: _save_dialog.popup_centered_ratio(0.7))
	_record_status = _note(parent,"Recording is off. History retains at most 1,024 observations; export is explicit.")
	_options(parent,"history_metric","History metric",["speed","altitude","mass","lift_magnitude","drag_magnitude","assistance_force_magnitude","payload_stock","aerodynamic_usec"],
		["Speed","Altitude above canvas bottom","Aircraft mass","Lift magnitude","Drag magnitude","Assistance force magnitude","Payload cells","Aerodynamic calculation µs"]).item_selected.connect(func(_index: int) -> void: _refresh_history())
	_history = HistoryPlot.new()
	_history.custom_minimum_size = Vector2(450,150)
	_history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_history)
	_note(parent,"The panel samples copied runtime observations. It does not invent unavailable metrics or equate render FPS with semantic throughput. Logs identify semantic ticks, sampling gaps and session identity.")

func _build_telemetry(parent: Control) -> void:
	_telemetry = RichTextLabel.new()
	_telemetry.bbcode_enabled = false
	_telemetry.selection_enabled = true
	_telemetry.fit_content = true
	_telemetry.custom_minimum_size.y = 250
	parent.add_child(_telemetry)
	var toggle := CheckButton.new()
	toggle.text = "Force diagram (world axes, common autoscale)"
	toggle.button_pressed = true
	parent.add_child(toggle)
	_vectors = ForceView.new()
	_vectors.custom_minimum_size = Vector2(450,190)
	parent.add_child(_vectors)
	toggle.toggled.connect(func(value: bool) -> void: _vectors.enabled=value; _vectors.queue_redraw())
	_note(parent,"Orange thrust · green lift · red drag · violet effective weight · cyan assistance. Diagram arrows share a current-frame force scale. Atmosphere and aerodynamic values are game-scale planar approximations.")

func _build_export() -> void:
	_save_dialog = FileDialog.new()
	_save_dialog.title = "Export PixelFlyers experiment log"
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.add_filter("*.json","PixelFlyers experiment log")
	_save_dialog.current_file = "pixelflyers-experiment.json"
	_save_dialog.file_selected.connect(func(path: String) -> void:
		var error: String = _recorder.export_json(path)
		_status.text = "Exported experiment log: "+path if error.is_empty() else error)
	add_child(_save_dialog)

func _edit(operation: String, values: Dictionary = {}) -> void:
	_call_workbench("pixelflyers_edit",[operation,values],operation.replace("_"," ").capitalize())

func _call_workbench(method: String, arguments: Array, label: String) -> Variant:
	if workbench==null or not workbench.has_method(method):
		_status.text = label+" is unavailable in this runtime."
		return false
	var result: Variant = workbench.callv(method,arguments)
	if result is bool:
		_status.text = label+" requested." if result else label+" was refused; inspect the Workbench status."
	elif result is Dictionary:
		_status.text = str(result.get("reason",result.get("status",label+" requested.")))
	else: _status.text = label+" requested."
	return result

func _snapshot_action(reopen: bool) -> void:
	var label: String = str(widgets.snapshot_name.text).strip_edges()
	if label.is_empty() or label.length()>48:
		_status.text = "Use 1–48 letters, digits, underscores or hyphens for the snapshot name."
		return
	for character: String in label:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_":
			_status.text = "Use 1–48 letters, digits, underscores or hyphens for the snapshot name."
			return
	widgets.snapshot_name.text = label
	_call_workbench("pixelflyers_load_snapshot" if reopen else "pixelflyers_save_snapshot",[label],
		"Reopen flight snapshot" if reopen else "Save current flight")

func _stage_weather() -> void:
	var extent: Vector2i = _snapshot.get("extent",Vector2i(2048,1024))
	var config := Atmosphere.preset(str(_selected("weather")),Vector2(extent))
	_staged_atmosphere = config.duplicate(true)
	_set_range("density",float(config.density))
	_set_range("wind_x",float(config.wind[0]))
	_set_range("wind_y",float(config.wind[1]))
	_set_range("turbulence",float(config.turbulence))
	_status.text = "Field preset staged. Apply staged atmosphere to change the running aircraft."

func _set_range(key: String, value: float) -> void:
	var control: SpinBox = widgets[key]
	control.value = value

func _apply_weather() -> void:
	var extent: Vector2i = _snapshot.get("extent",Vector2i(2048,1024))
	var config: Dictionary = _staged_atmosphere.duplicate(true) if not _staged_atmosphere.is_empty() \
		else Atmosphere.preset(str(_selected("weather")),Vector2(extent))
	config.density = float(widgets.density.value)
	config.minimum_density = minf(float(config.minimum_density),float(config.density))
	config.wind = [float(widgets.wind_x.value),float(widgets.wind_y.value)]
	config.turbulence = float(widgets.turbulence.value)
	_edit("atmosphere",{"configuration":config})

func _select_value(key: String,value: Variant) -> void:
	var select: OptionButton = widgets[key]
	for index: int in select.item_count:
		if select.get_item_metadata(index)==value:
			select.select(index)
			return

func _stage_flight_parameter() -> void:
	var key := str(_selected("flight_field"))
	var limits: Array = Flight.LIMITS[key]
	var increment := 0.0001 if key=="aero_scale" else 0.05 if key in ["angular_damping","body_drag_coefficient","pump_multiplier","unweight_multiplier","assistance_scale"] else 1.0
	for name_value: String in ["flight_value","flight_value_slider"]:
		var control: Range = widgets[name_value]
		control.min_value = float(limits[0])
		control.max_value = minf(float(limits[1]),5000.0)
		control.step = increment
	var profile: Dictionary = _snapshot.get("state",{}).get("flight",Flight.default_profile())
	_set_range("flight_value",float(profile.get(key,1.0 if key=="assistance_scale" else 0.0)))

func _sync_staged_controls() -> void:
	var state: Dictionary = _snapshot.get("state",{})
	if state.is_empty(): return
	_select_value("model",state.get("flight",{}).get("model","thrust"))
	_select_value("assistance",state.get("assistance","manual"))
	_set_range("ballast",float(state.get("ballast",0.0)))
	_set_range("trim",float(state.get("trim",0.0)))
	_stage_flight_parameter()
	var config: Dictionary = state.get("atmosphere",{})
	if config.is_empty(): return
	_staged_atmosphere = config.duplicate(true)
	_set_range("density",float(config.density))
	_set_range("wind_x",float(config.wind[0]))
	_set_range("wind_y",float(config.wind[1]))
	_set_range("turbulence",float(config.turbulence))
	_select_value("weather",_snapshot.get("environment",{}).get("weather","clear"))

func _experiment(action: String) -> void:
	_call_workbench("pixelflyers_experiment",[str(_selected("experiment")),action],"Experiment "+action)

func _update_descriptions() -> void:
	if _aircraft_note!=null and widgets.has("aircraft"):
		_aircraft_note.text = str(Aircraft.record(str(_selected("aircraft"))).get("description","No aircraft definitions available."))
	if _environment_note!=null:
		var scene := Environments.build(str(_selected("environment")))
		_environment_note.text = str(scene.get("description",""))
	if _experiment_note!=null:
		var definition := Experiments.definition(str(_selected("experiment")))
		_experiment_note.text = "%s · %s · %d semantic ticks\n%s" % [str(definition.get("aircraft","")).to_upper(),
			str(definition.get("environment","")).to_upper(),int(definition.get("duration_ticks",0)),str(definition.get("qualification",""))]

func refresh() -> void:
	if workbench==null or not workbench.has_method("pixelflyers_snapshot"): return
	var flight: Variant = workbench.get("pixel_flight")
	if flight != null:
		for key: String in ["sky_visible","weather_visible","wind_visible"]:
			widgets[key].set_pressed_no_signal(flight.get(key))
	var value: Variant = workbench.call("pixelflyers_snapshot")
	if value is Dictionary: observe(value)

func observe(value: Dictionary) -> void:
	_snapshot = value.duplicate(true)
	var observation: Dictionary = value.get("observation",{})
	var aircraft: Dictionary = observation.get("pixelflyers",{})
	var state: Dictionary = value.get("state",{})
	var force: Dictionary = aircraft.get("forces",{})
	var structure: Dictionary = aircraft.get("structure",{})
	var cargo: Dictionary = aircraft.get("payload",{})
	var motion := _motion(observation,aircraft,value.get("extent",Vector2i.ZERO))
	if _telemetry!=null:
		_telemetry.text = _telemetry_text(value,observation,aircraft,motion)
		_telemetry.text += _measured_text(value,aircraft)
		if aircraft.has("energy"):
			_telemetry.text += "\nAbstract propulsion energy: %s / 100 · %s" % [_number(aircraft.energy),"unlimited laboratory supply" if bool(aircraft.get("unlimited_energy",false)) else "finite resource"]
	if _material_state!=null:
		_material_state.text = _material_text(structure,cargo,aircraft.get("payload_receipt",{}),observation)
		if aircraft.has("leaking"):
			_material_state.text += "\nCargo leak flag: "+("breached; releases while running" if bool(aircraft.leaking) else "inactive")
	if _vectors!=null:
		_vectors.values = force
		_vectors.queue_redraw()
	if _map!=null:
		_map.extent = value.get("extent",Vector2i(512,512))
		_map.landmarks = value.get("environment",{}).get("landmarks",[])
		_map.has_aircraft = motion.get("position") is Vector2
		if _map.has_aircraft: _map.aircraft_position = motion.position
		_map.queue_redraw()
		if _map.has_aircraft and _navigation_status!=null:
			var nearest: Array = []
			for landmark: Dictionary in _map.landmarks:
				if landmark.get("position") is Vector2:
					nearest.append({"label":str(landmark.get("label",landmark.get("id","Landmark"))),
						"distance":Vector2(landmark.position).distance_to(motion.position)})
			nearest.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.distance<b.distance)
			var captions: PackedStringArray = []
			for index: int in mini(3,nearest.size()): captions.append("%s: %.0f cells" % [nearest[index].label,nearest[index].distance])
			_navigation_status.text = "Nearby · "+" · ".join(captions)
	_syncing = true
	for key: String in ["glide","airbrake","flaps","unlimited_energy","environment_damage","impact_damage"]:
		if widgets.has(key): widgets[key].set_pressed_no_signal(bool(state.get(key,false)))
	_syncing = false
	if _recording: _record(value,observation,aircraft,motion)

static func _motion(observation: Dictionary, aircraft: Dictionary, extent: Vector2i) -> Dictionary:
	var result: Dictionary = {}
	for key: String in ["position","velocity","angular_velocity"]:
		if observation.has(key): result[key] = observation[key]
	if observation.has("rotation"): result["angle"] = observation.rotation
	for key: String in ["mass","inertia"]:
		if aircraft.has(key): result[key] = aircraft[key]
	if result.get("position") is Vector2 and extent.y>0: result["altitude"] = extent.y-result.position.y
	return result

static func _number(value: Variant, digits: int = 2) -> String:
	if (value is int or value is float) and is_finite(float(value)): return ("%.*f" % [digits,float(value)])
	return "unavailable"

static func _vector(value: Variant) -> String:
	return "(%.2f, %.2f)" % [value.x,value.y] if value is Vector2 and value.is_finite() else "unavailable"

static func _telemetry_text(value: Dictionary, observation: Dictionary, aircraft: Dictionary, motion: Dictionary) -> String:
	if aircraft.is_empty(): return "Select or create a PixelFlyers aircraft to inspect its actual runtime state."
	var force: Dictionary = aircraft.get("forces",{})
	var atmosphere: Dictionary = aircraft.get("atmosphere",{})
	var velocity: Variant = motion.get("velocity")
	var experiment: Dictionary = value.get("experiment",{})
	return "%s · %s · %s\nPosition %s   Altitude %s cells above canvas bottom\nVelocity %s   Speed %s cells/s\nAngular velocity %s rad/s   Acceleration %s\nMass %s   Inertia %s   Centre of mass %s\nThrust %s   Lift %s\nDrag %s   Effective weight %s\nAssistance force %s   Assistance mode %s\nRelative airflow %s   Local wind %s   Density %s\nAero calculation %s µs   Semantic tick %s   Native tick %s\nRender FPS %s   Experiment %s · tick %s · %s" % [
		str(observation.get("model","")),str(aircraft.get("flight_model","")),"paused" if bool(value.get("paused",false)) else "running",
		_vector(motion.get("position")),_number(motion.get("altitude")),_vector(velocity),_number(velocity.length() if velocity is Vector2 else null),
		_number(motion.get("angular_velocity")),_vector(aircraft.get("acceleration")),_number(motion.get("mass")),_number(motion.get("inertia")),_vector(aircraft.get("center_of_mass")),
		_vector(force.get("thrust")),_vector(force.get("lift")),_vector(force.get("drag")),_vector(force.get("effective_weight")),
		_vector(force.get("assistance_force")),str(force.get("assistance","unavailable")),
		_vector(force.get("relative_velocity")),_vector(atmosphere.get("wind")),_number(atmosphere.get("density")),
		_number(force.get("aerodynamic_usec")),str(value.get("semantic_tick","unavailable")),str(value.get("native_tick","unavailable")),
		_number(value.get("render_fps")),str(experiment.get("id","none")),str(experiment.get("tick",0)),"running" if bool(experiment.get("running",false)) else "idle"]


static func _measured_text(value: Dictionary, aircraft: Dictionary) -> String:
	var text := ""
	var measured: Dictionary = value.get("performance",{})
	if not measured.is_empty():
		var timings: PackedStringArray = []
		for item: Array in [["step_usec","Rapier step"],["flush_usec","flush"],["collider_update_usec","last terrain rebuild"],
				["native_usec","last native tick"],["worker_step_usec","latest worker turn"],["snapshot_copy_usec","snapshot copy"],
				["render_exchange_usec","render capture (within snapshot copy)"],["hard_surface_packet_usec","terrain packet (within snapshot copy)"],
				["snapshot_publication_usec","snapshot publication"]]:
			if measured.has(item[0]): timings.append("%s %s µs" % [item[1],_number(measured[item[0]])])
		if not timings.is_empty(): text += "\nMeasured timings · "+" · ".join(timings)
		var counts: PackedStringArray = []
		for item: Array in [["body_count","bodies"],["body_collider_count","body colliders"],["terrain_collider_count","terrain colliders"],
				["collider_count","total colliders"],["active_blocks","cellular core jobs"],["scanned_cells","kernel cells"]]:
			if measured.has(item[0]): counts.append("%s %s" % [item[1],_number(measured[item[0]],0)])
		if not counts.is_empty(): text += "\n"+" · ".join(counts)
		text += "\nNative time retains the last material tick; paused worker turns can be newer. Cellular counts exclude Wave solver work."
		var timing: Dictionary = Timing.copied_identity(measured.get("timing",{}))
		if not timing.is_empty():
			text += "\nTiming snapshot %s · %s" % [str(timing.get("snapshot_serial","unavailable")),
				("paused publication" if timing.snapshot_paused else "running publication") if timing.has("snapshot_paused") else "publication state unavailable"]
			if timing.get("native_completion_valid",false):
				text += "\nNative completion · World %d · tick %d · body sample %d · age %s ms" % [
					int(timing.world_generation),int(timing.native_tick),int(timing.get("native_body_sample",-1)),
					_number(float(timing.native_age_usec)/1000.0)]
			else:
				text += "\nNative completion identity unavailable for this snapshot."
		if measured.has("godot_tracked_static_bytes"):
			text += "\nGodot static allocator: %s MiB" % _number(float(measured.godot_tracked_static_bytes)/1048576.0)
	var hydro: Dictionary = aircraft.get("hydromechanics",{})
	var native_hydro: Dictionary = hydro.get("native",{})
	if not native_hydro.is_empty():
		text += "\nAccepted Water coupling · sample %s · age %s · response scale %s" % [str(hydro.get("sample","unavailable")),str(hydro.get("age","unavailable")),_number(hydro.get("response_scale"))]
		text += "\nNative buoyancy impulse %s · resistance impulse %s" % [_vector(native_hydro.get("buoyancy_impulse")),_vector(native_hydro.get("resistance_impulse"))]
		text += "\nNative angular impulse · buoyancy %s · resistance %s" % [_number(native_hydro.get("buoyancy_torque")),_number(native_hydro.get("resistance_torque"))]
		text += "\nImmersed area %s / %s cells² · capacity scale %s" % [_number(native_hydro.get("wet_area")),_number(native_hydro.get("area")),_number(native_hydro.get("capacity_scale"))]
		text += "\nRaw native components; bridge response scaling is shown separately."
	return text

static func _material_text(structure: Dictionary, cargo: Dictionary, receipt: Dictionary, observation: Dictionary = {}) -> String:
	if structure.is_empty(): return "No material-backed aircraft is selected."
	var rectangles := 0
	var rectangle_counted := false
	for part: Dictionary in observation.get("parts",[]):
		if part.get("collision_rects") is Array:
			rectangles += part.collision_rects.size()
			rectangle_counted = true
	var transfer := "none"
	if not receipt.is_empty():
		transfer = "%s: %s / %s cells; %s" % [str(receipt.get("operation","")),str(receipt.get("accepted","?")),
			str(receipt.get("requested","?")),str(receipt.get("refusal","")) if not str(receipt.get("refusal","")).is_empty() else "accepted"]
	return "Material cells %s   Geometry revision %s\nStructural mass %s   Components %s   Collider rectangles %s\nPayload stock %s / %s   Material ID %s\nSupplied %s + collected %s − released %s = stock\nLast transfer %s   Pending detached material %s" % [
		str(structure.get("occupied_cells","unavailable")),str(structure.get("revision","unavailable")),_number(structure.get("mass")),
		str(structure.get("component_count","unavailable")),str(rectangles) if rectangle_counted else "unavailable",str(cargo.get("stock","unavailable")),
		str(cargo.get("capacity","unavailable")),str(cargo.get("material","unavailable")),str(cargo.get("supplied","unavailable")),
		str(cargo.get("collected","unavailable")),str(cargo.get("released","unavailable")),transfer,
		str(structure.get("pending_material_cells","unavailable"))]

func start_recording() -> void:
	if not _recorder.begin(str(_selected("experiment")),{"source":"Workbench PixelFlyers snapshot","sampling":"Panel observations; semantic tick gaps are retained."}): return
	_recording = true
	_record_identity = ""
	_record_last_tick = -1
	_record_last_time = -1.0
	_status.text = "Recording copied aircraft observations."
	refresh()

func stop_recording() -> void:
	_recording = false
	_refresh_history()
	_status.text = "Recording stopped; retained samples remain available for export."

func _record(value: Dictionary, observation: Dictionary, aircraft: Dictionary, motion: Dictionary) -> void:
	var tick := int(value.get("semantic_tick",-1))
	var identity := "%s:%s:%s" % [str(observation.get("run_id","")),str(observation.get("epoch","")),str(observation.get("instance_id",""))]
	if aircraft.is_empty() or tick<0: return
	if _record_identity.is_empty():
		_record_identity = identity
		_recorder.metadata["session_identity"] = identity
		_recorder.metadata["world_extent"] = [int(value.get("extent",Vector2i.ZERO).x),int(value.get("extent",Vector2i.ZERO).y)]
	if identity!=_record_identity or tick<_record_last_tick:
		stop_recording()
		_status.text = "Recording stopped at aircraft/session reconstruction. Export this segment, then start another recording."
		return
	if tick==_record_last_tick: return
	var time_value: Variant = observation.get("simulation_time_seconds")
	if not (time_value is float or time_value is int) or not is_finite(float(time_value)):
		_status.text = "Recording awaits measured completed physics time."
		return
	var physical_time := float(time_value)
	if _record_last_time<0.0:
		_record_last_tick = tick
		_record_last_time = physical_time
		_recorder.metadata["step_time_source"] = "Completed physics time divided by actual semantic step interval."
		return
	var dt := (physical_time-_record_last_time)/maxi(1,tick-_record_last_tick)
	if not is_finite(dt) or dt<=0.0 or dt>1.0: return
	var performance: Dictionary = value.get("performance",{}).duplicate(true)
	if value.has("render_fps"): performance["render_fps"] = value.render_fps
	var recorded: bool = _recorder.record(tick,dt,motion,
		aircraft.get("forces",{}),aircraft.get("structure",{}),aircraft.get("payload",{}),performance,aircraft.get("hydromechanics",{}))
	if recorded:
		_record_last_tick = tick
		_record_last_time = physical_time
	_refresh_history()

func _refresh_history() -> void:
	if _history==null: return
	_history.rows = _recorder.samples()
	_history.metric = str(_selected("history_metric"))
	_history.queue_redraw()
	var result: Dictionary = _recorder.summary()
	_record_status.text = "%s · %d observations · %d retained / %d · %.2f wall seconds\nSemantic steps/wall second %s · %d refused samples" % [
		"Recording" if _recording else "Stopped",int(result.samples_recorded),int(result.samples_retained),int(result.sample_capacity),
		float(result.wall_seconds),_number(result.get("semantic_steps_per_wall_second")),int(result.refused_samples)]
