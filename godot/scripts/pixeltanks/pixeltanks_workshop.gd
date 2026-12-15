extends Control
const WaterPanel = preload("res://scripts/pixeltanks/pixeltanks_water_panel.gd")
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const MachineryRuntime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const Experiments = preload("res://scripts/pixeltanks/pixeltanks_experiments.gd")
var runtime: Node
var _water_panel: RefCounted
var _mechanogenesis: bool = false
var _diagnostics: bool = false
var _advanced_controls: Array[Control]=[]
var _sidebar: VBoxContainer
var _hud: Label
var _operating_state: Label
var _help_dialog: AcceptDialog
var _camera_mode: OptionButton
var _canvas: TextureRect
var _vehicles: OptionButton
var _worlds: OptionButton
var _canvases: OptionButton
var _architecture: OptionButton
var _materials: OptionButton
var _fleet_picker: OptionButton
var _placing_vehicle: String = ""
var _object_kind: OptionButton
var _placing: String = ""
var _experiment: OptionButton
var _status: Label
var _controls: Label
var _telemetry: RichTextLabel
var _map: Control
var _pause: Button
var _follow: bool = true
var _painting: bool = false
var _equipment_mode: bool = false
var _brake_latch_button: Button
var _support_friction: SpinBox
var _support_friction_label: Label
var _equipment_pose: String = ""
var _pose_controls: Array[Button]=[]
const EXCAVATOR_POSES: Dictionary={"carry":Vector3(-1.50,-.05,-1.20),"cut":Vector3(0,.90,-.80),"deep_cut":Vector3(-.10,1.30,-.45),"place":Vector3(-.50,.65,-.65)}
var _focused: bool = true
var _rearm: bool = true
var _slow: bool = false
var _precision_drive: bool = false
var _precision_button: Button
var _terrain_assist_button: Button
var _track_runs_button: Button
var _traction_control_button: Button
var _consolidated_soil_button: CheckButton
var _bearing_soil_button: CheckButton
var _terrain_assist: bool = false
var _slow_credit: float = 0.0
var _refresh_clock: float = 0.0
var _zoom: int = 1
var _camera_center := Vector2.ZERO
var _experiment_tick: int = -1
var _experiment_name: String = ""
var _message: String = ""
var _closed: bool = false
var _tuning: Dictionary = {}
var _native_workers: SpinBox
var _smoke_frames: int = 0
var _smoke_persistence: String = ""
var _trace: Control
var _trace_mode: OptionButton
var _definition_dialog: Window
var _definition_text: CodeEdit
var _definition_status: Label
var _definition_file: FileDialog
var _pointer_viewport_position := Vector2.ZERO
var _pointer_observed: bool = false
var _launcher_ready_receipt: String = OS.get_environment("CYBERSAND_LAUNCH_READY_RECEIPT")
var _launcher_expected_world: String = ""
var _launcher_submitted_world: String = ""
var _launcher_completed_draws: int = 0

func _ready() -> void:
	_mechanogenesis = "--pixeltanks-mechanogenesis" in OS.get_cmdline_user_args() \
		or str(get_tree().get_meta("cybersand_feature","")) == "pixeltanks"
	var mechanogenesis: bool = _mechanogenesis
	runtime = MachineryRuntime.new() if mechanogenesis else Runtime.new()
	add_child(runtime)
	_build_ui()
	if mechanogenesis:
		_architecture.add_item("Raycast virtual tracks · Mechanogenesis")
		_architecture.select(Definitions.ARCHITECTURES.find("raycast_virtual"))
		_vehicles.select(_vehicle_ids().find("excavator"))
		_worlds.select(Worlds.ENVIRONMENTS.find("expedition"))
		_canvases.select(Worlds.CANVASES.find(Vector2i(8192,1024)))
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--pixeltanks-world="):
				var index: int = Worlds.ENVIRONMENTS.find(argument.get_slice("=",1))
				if index>=0: _worlds.select(index)
			if argument.begins_with("--pixeltanks-vehicle="):
				var index: int = _vehicle_ids().find(argument.get_slice("=",1))
				if index>=0: _vehicles.select(index)
		_recommend_canvas(_worlds.selected)
		_sidebar.visible = false
		for control: Control in _advanced_controls: control.visible=false
		_canvases.set_item_disabled(Worlds.CANVASES.find(Vector2i(8192,2048)),true)
		_canvases.set_item_tooltip(Worlds.CANVASES.find(Vector2i(8192,2048)),"Mechanogenesis currently admits up to 8,388,608 native cells.")
	# Apply an explicit launch extent after environment recommendations. Exact
	# catalogue names avoid accepting overflow, partial or unsupported dimensions.
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--pixeltanks-canvas="): continue
		var requested: String = argument.trim_prefix("--pixeltanks-canvas=")
		var selected: int = -1
		for index: int in range(Worlds.CANVASES.size()):
			var extent: Vector2i = Worlds.CANVASES[index]
			if requested == "%dx%d" % [extent.x,extent.y] and extent.x*extent.y <= 8388608:
				selected = index
				break
		if selected < 0:
			push_error("PixelTanks canvas refused: use a listed widthxheight extent with at most 8,388,608 cells.")
			get_tree().quit(1)
			return
		_canvases.select(selected)
	_open()
	if not runtime.active() or runtime.failed or not runtime.last_error.is_empty():
		push_error("PixelTanks startup refused: "+runtime.last_error)
		if "--pixeltanks-smoke" in OS.get_cmdline_user_args(): get_tree().quit(1)
		return
	print("PIXELTANKS_WORKSHOP_READY")
	print("PIXELTANKS_USER_DATA_DIR: "+OS.get_user_data_dir())
	if not _launcher_ready_receipt.is_empty():
		_launcher_expected_world = str(runtime.world.get_instance_id())
		RenderingServer.frame_pre_draw.connect(_launcher_frame_submitted)
		RenderingServer.frame_post_draw.connect(_launcher_frame_returned)
	if "--pixeltanks-smoke" in OS.get_cmdline_user_args():
		if "--pixeltanks-save-on-smoke" in OS.get_cmdline_user_args(): _smoke_persistence = "create"
		elif "--pixeltanks-reopen-on-smoke" in OS.get_cmdline_user_args(): _smoke_persistence = "reopen"
		if not _smoke_persistence.is_empty() and not _prepare_smoke_continuation():
			get_tree().quit(1)
			return
		_smoke_frames = 120
		runtime.set_paused(false)

# The installed launcher opts into this observation with the same environment
# as Main. It cannot be satisfied by script loading, a headless frame, a hidden
# canvas, or a different native World created after the requested initial one.
func _launcher_world_ready() -> bool:
	return not _launcher_ready_receipt.is_empty() and not _closed and is_inside_tree() \
		and DisplayServer.get_name() != "headless" and runtime != null and runtime.active() \
		and not runtime.failed and not runtime.world.has_failed() and runtime.last_error.is_empty() \
		and str(runtime.world.get_instance_id()) == _launcher_expected_world \
		and runtime.bridge.is_initialized() and runtime.bridge.pending_hard_surface_chunks() == 0 \
		and is_instance_valid(_canvas) and _canvas.is_visible_in_tree() \
		and _canvas.size.x > 0.0 and _canvas.size.y > 0.0 \
		and _canvas.texture == runtime.viewport.get_texture()

func _launcher_frame_submitted() -> void:
	_launcher_submitted_world = ""
	if _launcher_world_ready(): _launcher_submitted_world = _launcher_expected_world

func _launcher_frame_returned() -> void:
	if _launcher_submitted_world != _launcher_expected_world or not _launcher_world_ready():
		_launcher_completed_draws = 0
		return
	_launcher_completed_draws += 1
	if _launcher_completed_draws < 2: return
	var canvas_image: Image = runtime.viewport.get_texture().get_image()
	var window_image: Image = get_viewport().get_texture().get_image()
	if canvas_image.is_empty() or window_image.is_empty(): return
	var extent: Vector2i = runtime.config.extent
	# Probe only the boundary cells. The native adapter validates the actual
	# installed extent; a requested UI size alone cannot satisfy this receipt.
	var boundary: bool = bool(runtime.world.mechanical_terrain_snapshot(extent-Vector2i.ONE,Vector2i.ONE).get("ok",false)) \
		and not bool(runtime.world.mechanical_terrain_snapshot(Vector2i(extent.x,0),Vector2i.ONE).get("ok",false)) \
		and not bool(runtime.world.mechanical_terrain_snapshot(Vector2i(0,extent.y),Vector2i.ONE).get("ok",false))
	if not boundary: return
	var water: Dictionary = Runtime.WaterSettings.applied(runtime.world)
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var receipt := {"schema":"cybersand-pixeltanks-launch-ready-v1","ok":true,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"process_id":OS.get_process_id(),"executable_path":OS.get_executable_path(),
		"project_path":ProjectSettings.globalize_path("res://"),"scene_path":scene_file_path,
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"video_adapter":RenderingServer.get_video_adapter_name(),"launch_arguments":Array(OS.get_cmdline_user_args()),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name),
		"native_world_id":_launcher_expected_world,"first_requested_world_drawn":true,
		"completed_draws":_launcher_completed_draws,"native_extent_verified":boundary,
		"canvas_framebuffer":[canvas_image.get_width(),canvas_image.get_height()],
		"window_framebuffer":[window_image.get_width(),window_image.get_height()],
		"mechanogenesis":_mechanogenesis,"environment":str(runtime.environment.id),
		"environment_title":str(runtime.environment.title),"vehicle":str(runtime.config.definition.id),
		"extent":[extent.x,extent.y],"paused":runtime.paused,"native_tick":int(runtime.world.get_tick_index()),
		"native_water":water,"native_water_options":water.get("wave",{}).get("construction_options",{}),
		"native_water_solver":water.get("policy",{}),"native_workers_effective":int(runtime.world.get_worker_threads()),
		"rapier_initialized":runtime.bridge.is_initialized(),"pending_hard_chunks":0}
	var output := FileAccess.open(_launcher_ready_receipt,FileAccess.WRITE)
	_launcher_disconnect()
	_launcher_ready_receipt = ""
	if output == null:
		push_error("PixelTanks launcher could not write its readiness receipt")
		get_tree().call_deferred("quit",1)
		return
	output.store_string(JSON.stringify(receipt)+"\n")
	output.close()
	print("PIXELTANKS_LAUNCH_READY ",JSON.stringify(receipt))
	if OS.get_environment("CYBERSAND_LAUNCH_QUIT_AFTER_READY") == "1": get_tree().call_deferred("quit",0)

func _launcher_disconnect() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_launcher_frame_submitted):
		RenderingServer.frame_pre_draw.disconnect(_launcher_frame_submitted)
	if RenderingServer.frame_post_draw.is_connected(_launcher_frame_returned):
		RenderingServer.frame_post_draw.disconnect(_launcher_frame_returned)

func _toggle_track_runs() -> void:
	if runtime == null or not runtime.active(): return
	var requested: bool = _track_runs_button.button_pressed
	if not runtime.vehicle.set_approach_run(1.0 if requested else 0.0):
		_track_runs_button.set_pressed_no_signal(false)
		_message = "Track runs need the selected virtual-track crawler."
		return
	_message = "Track runs on: banks and steps load the inclined track ends; loose soil carries their load." if requested else "Track runs off: original station contacts."

func _toggle_traction_control() -> void:
	if runtime == null or not runtime.active(): return
	var requested: bool = _traction_control_button.button_pressed
	if not runtime.vehicle.set_traction_control(1.0 if requested else 0.0):
		_traction_control_button.set_pressed_no_signal(false)
		_message = "Traction control needs the selected virtual-track crawler."
		return
	_message = "Traction control on: belts spin only as fast as their grip can use, so loose soil is dug less." if requested else "Traction control off: original belt demand."

func _button(parent: Node, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _label(parent: Node, caption: String, font_size: int = 15) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size",font_size)
	parent.add_child(l)
	return l

func _picker(parent: Node, options: Array) -> OptionButton:
	var p := OptionButton.new()
	p.focus_mode = Control.FOCUS_NONE
	for value: Variant in options: p.add_item(str(value))
	parent.add_child(p)
	return p

func _vehicle_ids() -> Array[String]:
	return Definitions.workshop_ids() if _mechanogenesis else Definitions.ids()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#101922")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation",8)
	margin.add_child(root)
	var heading := HBoxContainer.new()
	root.add_child(heading)
	var title: Label = _label(heading,"PIXELTANKS  /  MECHANOGENESIS" if _mechanogenesis else "PIXELTANKS  /  MECHANICAL WORKSHOP",24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_water_panel = WaterPanel.new()
	_water_panel.build(self)
	_button(heading,"Water settings",func() -> void: _water_panel.open())
	_button(heading,"Controls · F1",_show_help)
	_button(heading,"Engineering · F3",_toggle_diagnostics)
	_button(heading,"Shared Workbench",_open_shared_workbench)
	_button(heading,"Menu · F2",_return_to_launcher)
	var row := HFlowContainer.new()
	root.add_child(row)
	_vehicles = _picker(row,_vehicle_ids())
	_fleet_picker = _picker(row,["1 · SCOUT"])
	_fleet_picker.item_selected.connect(_select_fleet)
	_architecture = _picker(row,["Sampled suspension · Genesis","Physical suspended wheels · reference","24 physical links · laboratory"])
	_advanced_controls.append(_architecture)
	_worlds = _picker(row,Worlds.NAMES)
	_worlds.item_selected.connect(_recommend_canvas)
	var sizes: Array[String] = []
	for extent: Vector2i in Worlds.CANVASES: sizes.append(Worlds.canvas_label(extent))
	_canvases = _picker(row,sizes)
	_canvases.select(1)
	_button(row,"Build selected world",_open)
	_button(row,"Add chosen vehicle",func() -> void:
		runtime.set_paused(true)
		_rearm = true
		_painting = false
		_placing = ""
		_placing_vehicle = _vehicle_ids()[_vehicles.selected]
		_message = "Click clear space to add "+_placing_vehicle+"; four-machine maximum. Esc cancels.")
	_button(row,"Retire selected",_retire_vehicle)
	_pause = _button(row,"Play · P",_toggle_pause)
	_advanced_controls.append(_button(row,"Step · .",_single_step))
	_button(row,"Reset",_open)
	_advanced_controls.append(_button(row,"Slow ¼",func() -> void: _slow = not _slow))
	_precision_button=_button(row,"Precision drive",func() -> void: _precision_drive=_precision_button.button_pressed)
	_precision_button.toggle_mode=true
	_precision_button.tooltip_text="Slower drive demand for positioning and loaded travel."
	if _mechanogenesis:
		_terrain_assist_button=_button(row,"Terrain assist",func() -> void: _terrain_assist=_terrain_assist_button.button_pressed)
		_terrain_assist_button.toggle_mode=true
		_terrain_assist_button.tooltip_text="Experimental load/slip belt demand governor; rated braking retained. Unavailable for articulation."
		_track_runs_button=_button(row,"Track runs",_toggle_track_runs)
		_track_runs_button.toggle_mode=true
		_track_runs_button.tooltip_text="Optional inclined front/rear track runs: banks and steps ahead or behind carry load and traction within the same motor and friction budget. On loose soil their load and shear reach the native terrain. Orange overlay marks loaded runs. Off is the original contact model."
		_traction_control_button=_button(row,"Traction control",_toggle_traction_control)
		_traction_control_button.toggle_mode=true
		_traction_control_button.tooltip_text="Optional: each belt spins only as fast as the slip that already delivers its available grip. Same pulling force; less surplus spin, so loose soil is dug and churned less. Off is the original drive demand."
		_consolidated_soil_button=CheckButton.new()
		_consolidated_soil_button.text="Consolidated soil (next build)"
		_consolidated_soil_button.tooltip_text="Experimental native compaction-dependent shear excavation. Applied only when building a new world; retained in continuation."
		row.add_child(_consolidated_soil_button)
		_bearing_soil_button=CheckButton.new()
		_bearing_soil_button.text="Bearing V4 (next build)"
		_bearing_soil_button.tooltip_text="Existing opt-in pressure consolidation, gravity-bounded berms and full-footprint redistribution. Stable default is off. Strict held-load restart still fails in the recovered application; ordinary loaded travel, wet terrain and climbing evidence is separate."
		_bearing_soil_button.toggled.connect(func(on: bool) -> void:
			_consolidated_soil_button.disabled=on
			if on: _consolidated_soil_button.set_pressed_no_signal(false))
		row.add_child(_bearing_soil_button)
	_button(row,"Save continuation",_save)
	_button(row,"Reopen",_load)
	_advanced_controls.append(_button(row,"Export log",_export))
	var tools := HFlowContainer.new()
	root.add_child(tools)
	_button(tools,"Drive / equipment · Tab",_toggle_equipment)
	_brake_latch_button = _button(tools,"Latch brake · H",_toggle_brake_latch)
	_brake_latch_button.toggle_mode = true
	_brake_latch_button.tooltip_text = "Latches the selected vehicle's finite brake. H or this button deliberately releases it; switching mode, selection or focus keeps it engaged. Down remains a held brake."
	_support_friction_label = _label(tools,"Foot friction",13)
	_support_friction = SpinBox.new()
	_support_friction.min_value = 0.0
	_support_friction.max_value = 1.0
	_support_friction.step = 0.05
	_support_friction.value = 0.85
	_support_friction.custom_minimum_size.x = 90
	_support_friction.tooltip_text = "Actual support-foot contact friction, 0 (slippery) to 1 (highest). Affects the selected machine now and persists in its saved continuation. Foot contact and finite support loads are still required."
	_support_friction.value_changed.connect(_set_support_friction)
	tools.add_child(_support_friction)
	_pose_controls.append(_button(tools,"Carry pose",func() -> void: _choose_equipment_pose("carry")))
	_pose_controls.append(_button(tools,"Cut pose",func() -> void: _choose_equipment_pose("cut")))
	_pose_controls.append(_button(tools,"Place pose",func() -> void: _choose_equipment_pose("place")))
	_pose_controls.append(_button(tools,"Deep cut",func() -> void: _choose_equipment_pose("deep_cut")))
	for button: Button in _pose_controls: button.tooltip_text="Moves finite actuator targets. H latches the brake; Down holds it; O deploys supports. Manual equipment axes cancel the preset."
	_camera_mode = _picker(tools,["Follow chassis","Frame equipment","Free inspection"])
	_camera_mode.item_selected.connect(func(index: int) -> void: _follow = index!=2)
	_button(tools,"Zoom −",func() -> void: _zoom = mini(3,_zoom+1))
	_button(tools,"Zoom +",func() -> void: _zoom = maxi(0,_zoom-1))
	_advanced_controls.append(_button(tools,"Vehicle definition…",_open_definition))
	_button(tools,"Paint terrain",func() -> void:
		_painting = not _painting
		runtime.clear_actions())
	_materials = _picker(tools,["Sand","Concrete","Stone","Water","Ice","Raw clay","Erase"])
	_object_kind = _picker(tools,["Cargo crate · mass 2","Heavy crate · mass 6","Girder · mass 8"])
	_button(tools,"Place object",func() -> void:
		runtime.set_paused(true)
		_rearm = true
		_painting = false
		_placing_vehicle = ""
		_placing = ["crate","heavy_crate","girder"][_object_kind.selected]
		_message = "Click clear canvas space to place "+_placing+". Esc cancels; P resumes.")
	_button(tools,"Overlays",func() -> void:
		if runtime.active(): runtime.vehicle.show_overlay = not runtime.vehicle.show_overlay)
	_experiment = _picker(tools,Experiments.labels())
	_advanced_controls.append(_experiment)
	_advanced_controls.append(_button(tools,"Run experiment",_run_experiment))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)
	_canvas = TextureRect.new()
	_canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_canvas.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(640,360)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.gui_input.connect(_canvas_input)
	split.add_child(_canvas)
	var side := VBoxContainer.new()
	_sidebar = side
	side.custom_minimum_size.x = 300
	split.add_child(side)
	_label(side,"ENGINEERING",19)
	_telemetry = RichTextLabel.new()
	_telemetry.custom_minimum_size = Vector2(300,260)
	_telemetry.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_telemetry.bbcode_enabled = true
	side.add_child(_telemetry)
	_trace_mode = _picker(side,["Speed and track","Slip","Suspension","Motor and actuators","Winch load","Step timings"])
	_trace_mode.item_selected.connect(func(_index: int) -> void: _trace.queue_redraw())
	_trace = Control.new()
	_trace.custom_minimum_size = Vector2(300,88)
	_trace.draw.connect(_draw_trace)
	side.add_child(_trace)

	_label(side,"Parameters apply on rebuild",14)
	for item: Array in [["chassis_mass","Chassis mass",0.25,80.0,0.25],["spring_stiffness","Spring",5.0,1000.0,5.0],
			["spring_damping","Damping",0.0,80.0,1.0],["drive_torque","Motor torque",1.0,8000.0,50.0],
			["target_speed","Track target",2.0,120.0,1.0]]:
		var line := HBoxContainer.new()
		side.add_child(line)
		var label: Label = _label(line,str(item[1]),13)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spin := SpinBox.new()
		spin.min_value = float(item[2])
		spin.max_value = float(item[3])
		spin.step = float(item[4])
		spin.custom_minimum_size.x = 125
		line.add_child(spin)
		_tuning[str(item[0])] = spin
	var worker_line := HBoxContainer.new()
	side.add_child(worker_line)
	var worker_label: Label = _label(worker_line,"Native workers",13)
	worker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_native_workers = SpinBox.new()
	_native_workers.min_value = 1
	_native_workers.max_value = 8
	_native_workers.step = 1
	_native_workers.value = 1
	_native_workers.custom_minimum_size.x = 125
	worker_line.add_child(_native_workers)
	_button(side,"Rebuild with these parameters",func() -> void: _open(true))
	_map = Control.new()
	_map.custom_minimum_size.y = 48
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_map_input)
	root.add_child(_map)
	_hud = _label(root,"",16)
	_hud.add_theme_color_override("font_color",Color("#e4c477"))
	_operating_state = _label(root,"",13)
	_operating_state.add_theme_color_override("font_color",Color("#9cbec8"))
	_operating_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls = _label(root,"",13)
	_status = _label(root,"",14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _open(custom: bool = false) -> void:
	_equipment_pose=""
	_equipment_mode=false
	_placing = ""
	_placing_vehicle = ""
	_experiment_tick = -1
	_rearm = true
	var model: String = _vehicle_ids()[_vehicles.selected]
	var architecture: String = Definitions.ARCHITECTURES[_architecture.selected]
	var definition: Dictionary = Definitions.entry(model,architecture)
	if custom:
		for key: String in _tuning: definition[key] = float(_tuning[key].value)
	var settings := {"extent":Worlds.CANVASES[_canvases.selected],
		"environment":Worlds.ENVIRONMENTS[_worlds.selected],"vehicle":model,
		"architecture":architecture,"definition":definition,"workers":int(_native_workers.value),
		"water":_water_panel.requested()}
	if is_instance_valid(_consolidated_soil_button) and _consolidated_soil_button.button_pressed: settings["consolidated_shear"]=true
	if is_instance_valid(_bearing_soil_button) and _bearing_soil_button.button_pressed:
		settings.merge({"pressure_consolidation":true,"gravity_bounded_berms":true,"bearing_redistribution":true},true)
	if not runtime.configure(settings):
		_message = runtime.last_error
		return
	_canvas.texture = runtime.viewport.get_texture()
	if _mechanogenesis:
		for member: Dictionary in runtime.fleet: member.vehicle.show_overlay=_sidebar.visible
	_camera_center = runtime.observation().position
	_sync_definition_controls()
	_message = "%s · %s · %s" % [definition.name,runtime.environment.title,Worlds.canvas_label(settings.extent)]
	if _mechanogenesis: _message += " · P to run. "+str(runtime.environment.get("brief",""))
	_follow = true

func _rebuild_water(water: Dictionary) -> bool:
	if runtime == null or not runtime.active(): return false
	var settings: Dictionary = runtime.config.duplicate(true)
	settings["water"] = water.duplicate(true)
	if not runtime.configure(settings):
		_message = runtime.last_error
		return false
	_canvas.texture = runtime.viewport.get_texture()
	_camera_center = runtime.observation().position
	_rearm = true
	_equipment_pose = ""
	_equipment_mode = false
	_experiment_tick = -1
	_placing = ""
	_placing_vehicle = ""
	_sync_definition_controls()
	_message = "Applied Water settings to a fresh "+str(runtime.environment.title)+". P to run."
	return true

func _sync_definition_controls() -> void:
	if runtime == null or not runtime.active(): return
	var definition: Dictionary = runtime.config.definition
	_native_workers.value = int(runtime.world.get_worker_threads())
	if _water_panel != null: _water_panel.sync_runtime()
	if is_instance_valid(_consolidated_soil_button): _consolidated_soil_button.set_pressed_no_signal(bool(runtime.config.get("consolidated_shear",false)))
	if is_instance_valid(_bearing_soil_button):
		_bearing_soil_button.set_pressed_no_signal(bool(runtime.config.get("bearing_redistribution",false)))
		_consolidated_soil_button.disabled=_bearing_soil_button.button_pressed
	for key: String in _tuning: _tuning[key].value = float(definition[key])
	var model_index: int = _vehicle_ids().find(str(definition.id))
	if model_index>=0: _vehicles.select(model_index)
	_architecture.select(Definitions.ARCHITECTURES.find(str(definition.track_architecture)))

func _select_fleet(index: int) -> void:
	_equipment_pose=""
	if runtime == null or not runtime.active() or not runtime.select_vehicle(index): return
	_rearm = true
	_equipment_mode = false
	_sync_definition_controls()
	_follow = true
	_camera_center = runtime.observation().position
	_message = "Controlling "+str(runtime.config.definition.name)+". Other machines continue physical simulation."

func _single_step() -> void:
	_experiment_tick = -1
	_rearm = true
	runtime.set_paused(true)
	runtime.step({},true)

func _toggle_pause() -> void:
	_experiment_tick = -1
	_rearm = true
	runtime.set_paused(not runtime.paused)

func _toggle_brake_latch() -> void:
	if runtime == null or not runtime.active() or runtime.failed: return
	runtime.vehicle.set_brake_latched(not bool(runtime.vehicle.brake_latched))
	_sync_brake_controls()
	_message = "Brake latched on the selected vehicle. H or Release brake deliberately releases it." if runtime.vehicle.brake_latched else "Brake released. Down still provides the ordinary held brake."

func _sync_brake_controls() -> void:
	if not is_instance_valid(_brake_latch_button): return
	var active: bool = runtime != null and runtime.active() and not runtime.failed
	var latched: bool = active and bool(runtime.vehicle.brake_latched)
	_brake_latch_button.disabled = not active
	_brake_latch_button.set_pressed_no_signal(latched)
	_brake_latch_button.text = "Release brake · H" if latched else "Latch brake · H"

func _set_support_friction(value: float) -> void:
	if runtime == null or not runtime.active() or runtime.failed: return
	if not runtime.equipment.set_support_friction(value):
		_message = "Support friction refused: use a finite value from 0 to 1."
		return
	_message = "Support-foot friction %.2f on the selected machine. Deploy O and check feet touching before loading." % value

func _toggle_equipment() -> void:
	_equipment_mode = not _equipment_mode
	_rearm = true
	runtime.clear_actions()

func _save() -> void:
	_equipment_pose=""
	runtime.set_paused(true)
	var result: Dictionary = Persistence.save(runtime)
	_message = "Continuation saved." if result.get("ok",false) else str(result.get("reason","Save failed."))
	if result.get("ok",false): preload("res://scripts/export_path_actions.gd").show_for(_status,str(result.path))

func _load() -> void:
	_equipment_pose=""
	_experiment_tick = -1
	_rearm = true
	var result: Dictionary = Persistence.restore(runtime)
	if result.get("ok",false):
		_canvas.texture = runtime.viewport.get_texture()
		_camera_center = runtime.observation().position
		_sync_definition_controls()
		_message = "Reopened paused. Native material/cargo and mechanical poses retained; recovery tethers and lifting hooks released."
	else: _message = str(result.get("reason","Load failed."))

func _export() -> void:
	if not runtime.active():
		_message = "Build a Workshop before exporting telemetry."
		return
	var directory: String = "user://pixeltanks/logs"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var path: String = directory+"/session-"+str(Time.get_unix_time_from_system()).replace(".","-")+".json"
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		_message = "Cannot write session log."
		return
	file.store_string(JSON.stringify(_json_value({"schema":1,"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"config":Definitions.portable(runtime.config.get("definition",{})),
		"extent":str(runtime.config.get("extent")),"state":runtime.observation(),
		"bounded_history":runtime.history,"terrain":runtime.terrain.history(),
		"scope":"per-session model and measured values; no SI pressure or exact replay claim"}),"\t"))
	file.close()
	_message = "Session log exported."
	preload("res://scripts/export_path_actions.gd").show_for(_status,path)

func _json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x,value.y]
	if value is Vector3: return [value.x,value.y,value.z]
	if value is Rect2i or value is Rect2: return {"origin":_json_value(value.position),"size":_json_value(value.size)}
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value: result[str(key)] = _json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(_json_value(item))
		return result
	if value is Color: return value.to_html()
	return value

func _axis(negative: Key, positive: Key) -> float:
	return float(Input.is_physical_key_pressed(positive))-float(Input.is_physical_key_pressed(negative))

func _choose_equipment_pose(preset: String) -> void:
	if not runtime.active() or preset not in EXCAVATOR_POSES or str(runtime.config.definition.equipment.get("kind","none"))!="excavator": return
	_equipment_pose=preset
	_equipment_mode=true
	_rearm=true
	runtime.clear_actions()
	_message=preset.capitalize()+" command · finite actuators; H latches brake, O supports. Manual equipment axes cancel."

func _pose_axis() -> Vector3:
	if _equipment_pose.is_empty(): return Vector3.ZERO
	var rows: Array=runtime.equipment.refresh_observation().get("actuators",[])
	if rows.size()!=3:
		_equipment_pose=""
		return Vector3.ZERO
	var target: Vector3=EXCAVATOR_POSES[_equipment_pose]
	var rate: float=maxf(.001,float(runtime.config.definition.equipment.get("actuator_speed",1.2))*Runtime.DT)
	var command:=Vector3.ZERO
	var settled: bool=true
	for index: int in range(3):
		var difference: float=target[index]-float(rows[index].target)
		command[index]=clampf(difference/rate,-.4,.4)
		settled=settled and absf(difference)<.001
	if settled: _equipment_pose=""
	return command

func _input_state() -> Dictionary:
	if _water_panel != null and _water_panel.visible(): return {}
	if not _focused or _painting or (is_instance_valid(_definition_dialog) and _definition_dialog.visible): return {}
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: return {}
	if _rearm:
		if not Input.is_anything_pressed(): _rearm = false
		return {}
	var drive: float = _axis(KEY_A,KEY_D)
	if Input.is_physical_key_pressed(KEY_LEFT): drive = -1.0
	if Input.is_physical_key_pressed(KEY_RIGHT): drive = 1.0
	var action: Dictionary = {"drive":0.0 if _equipment_mode else drive*(.25 if _precision_drive else 1.0),
		"brake":Input.is_physical_key_pressed(KEY_DOWN) or (not _equipment_mode and Input.is_physical_key_pressed(KEY_S)),
		"pump":Input.is_physical_key_pressed(KEY_CTRL),"unweight":Input.is_physical_key_pressed(KEY_SPACE),
		"brace":Input.is_physical_key_pressed(KEY_SHIFT),"ballast":Input.is_physical_key_pressed(KEY_B),
		"trim":0.0 if _equipment_mode else _axis(KEY_Q,KEY_E),
		"ride":_axis(KEY_T,KEY_R),"kick":Input.is_physical_key_pressed(KEY_F),
		"drop_weight":Input.is_physical_key_pressed(KEY_G),"anchor":Input.is_physical_key_pressed(KEY_X),
		"winch":Input.is_physical_key_pressed(KEY_C),"outriggers":Input.is_physical_key_pressed(KEY_O),
		"reel":_axis(KEY_Z,KEY_V),"tool":Input.is_physical_key_pressed(KEY_M),
		"dump":Input.is_physical_key_pressed(KEY_N)}
	if _mechanogenesis: action["terrain_assist"] = _terrain_assist and not _equipment_mode
	var content: Rect2 = _content_rect()
	var mouse: Vector2 = _canvas_pointer_position()
	if content.has_point(mouse) and content.size.x > 0.0 and content.size.y > 0.0:
		var target: Vector2 = Vector2(runtime.view.position)+(mouse-content.position)/content.size*Vector2(runtime.view.size)
		action["aim"] = target-runtime.equipment.tether_mount_point()
	var manual_axis:=Vector3(_axis(KEY_S,KEY_W),_axis(KEY_A,KEY_D),_axis(KEY_Q,KEY_E)) if _equipment_mode else Vector3.ZERO
	if manual_axis.length_squared()>0.0: _equipment_pose=""
	if _equipment_mode or not _equipment_pose.is_empty(): action["equipment_axis"]=manual_axis if manual_axis.length_squared()>0.0 else _pose_axis()
	return action

func _physics_process(_delta: float) -> void:
	if _smoke_frames > 0 and (runtime == null or not runtime.active() or runtime.failed):
		push_error("PixelTanks smoke failed: "+str(runtime.last_error if runtime != null else "no runtime"))
		get_tree().quit(1)
		return
	if runtime == null or not runtime.active() or runtime.failed or runtime.paused: return
	_slow_credit += 0.25 if _slow else 1.0
	if _slow_credit < 1.0: return
	_slow_credit -= 1.0
	var action: Dictionary = _experiment_action() if _experiment_tick >= 0 else _input_state()
	if _smoke_persistence=="create":
		action = {"drive":0.3 if runtime.tick<70 else 0.0,"ballast":runtime.tick==30,
			"drop_weight":runtime.tick==90,"brake":runtime.tick>=70}
	runtime.step(action)
	if _experiment_tick >= 0:
		_experiment_tick += 1
		if _experiment_tick >= Experiments.duration(_experiment_name):
			runtime.set_paused(true)
			_experiment_tick = -1
			_message = "Experiment finished: %d semantic steps. Inspect results and export the bounded session log." % Experiments.duration(_experiment_name)
	if _smoke_frames > 0:
		_smoke_frames -= 1
		if _smoke_frames == 0:
			if _smoke_persistence=="create" and not _write_smoke_continuation():
				get_tree().quit(1)
				return
			print("PIXELTANKS_OWNER_LAUNCH_COMPLETE: "+str(runtime.tick))
			get_tree().quit(1 if runtime.failed else 0)

func _process(delta: float) -> void:
	if _water_panel != null: _water_panel.refresh(delta)
	if runtime == null or not runtime.active(): return
	var state: Dictionary = runtime.observation()
	if _follow:
		var target: Vector2 = state.position+Vector2(clampf(state.velocity.x*1.5,-90,90),-25)
		if _camera_mode.selected==1 and runtime.equipment.has_method("tool_focus_point"):
			target = (Vector2(state.position)+Vector2(runtime.equipment.tool_focus_point()))*.5+Vector2(0,-16)
		_camera_center = _camera_center.lerp(target,1.0-exp(-delta*5.0))
	var sizes: Array[Vector2i] = [Vector2i(240,135),Vector2i(512,288),Vector2i(960,540),Vector2i(1024,576)]
	var view_size: Vector2i = sizes[_zoom]
	runtime.set_view(Rect2i(Vector2i(_camera_center-Vector2(view_size)*0.5),view_size))
	_refresh_clock += delta
	if _refresh_clock < 0.05: return
	_refresh_clock = 0.0
	runtime.refresh_render()
	_pause.text = "Play · P" if runtime.paused else "Pause · P"
	_controls.text = "EQUIPMENT: W/S boom · A/D stick · Q/E bucket · Down brake / H latch · M dig / hook · N release · Tab drive" if _equipment_mode else "DRIVE: A/D · S brake · Ctrl Pump · Space Unweight · Q/E trim · Shift Brace · F Kick · G drop · R/T height"
	_status.text = ("PAINT ON · left paint / right erase · " if _painting else "")+("SLOW ¼ · " if _slow else "")+_message
	if runtime.failed: _status.text = "HOLD: "+runtime.last_error
	if _fleet_picker.item_count!=state.fleet.size():
		_fleet_picker.clear()
		for member: Dictionary in state.fleet: _fleet_picker.add_item("%d · %s" % [member.id,member.name])
	for index: int in range(state.fleet.size()):
		var member: Dictionary = state.fleet[index]
		var caption: String = "%d · %s" % [member.id,member.name]
		if _fleet_picker.get_item_text(index)!=caption: _fleet_picker.set_item_text(index,caption)
	_fleet_picker.select(int(state.selected_vehicle))
	var v: Dictionary = state.vehicle
	var e: Dictionary = state.equipment
	_update_operational_hud(state,v,e)
	var totals: Dictionary = state.material.get("totals",{})
	var feet: Array = e.get("outriggers",[])
	var contacting_feet: int = 0
	for foot: Dictionary in feet:
		if int(foot.get("contact_count",0))>0: contacting_feet += 1
	var feet_label: String = "%d/%d%s" % [contacting_feet,feet.size()," deployed" if bool(e.get("outriggers_deployed",false)) else ""]
	var track_readings: String = "wheel contacts %d | slip %.2f" % [int(v.get("contact_count",0)),float(v.get("slip_ratio",0.0))]
	if not bool(v.get("contact_observation_valid",true)): track_readings="contacts / slip await completed physical turn"
	_telemetry.text = "[b]%s · %s[/b]\nstep %d | %.1f semantic/s\n%.1f rendered FPS\nposition %.1f, %.1f\nvelocity %.2f, %.2f\nmass %.2f | ballast %.2f\ngravity × %.2f | trim %.2f\n%s\nfeet touching %s\nmotor %.1f | load model %.1f\nbodies %d | terrain shapes %d\nnative workers %d\nstep %.2f ms | native %.2f ms\nRapier %.2f ms | terrain %.2f ms\npushed %d | collected %d | released %d\n\n[font_size=12]Spring force, slip, pressure and traction are model estimates. Body poses and velocities come from Rapier. Cargo is native-owned.\n\nAim mouse + X anchor / C winch · Z/V cable\nO outriggers · P pause · . step\nMiddle drag free camera; strip map to inspect distant regions. Camera never sleeps the simulation.[/font_size]" % [
		str(v.get("vehicle_id","")),str(v.get("architecture","")),state.tick,state.semantic_steps_per_second,
		Engine.get_frames_per_second(),state.position.x,state.position.y,state.velocity.x,state.velocity.y,
		float(v.get("mass",0.0)),float(v.get("ballast_mass",0.0)),float(v.get("effective_gravity_multiplier",1.0)),
		float(v.get("trim",0.0)),track_readings,feet_label,
		float(v.get("motor_torque",0.0)),float(v.get("normal_load_estimate",0.0)),
		state.body_count,state.collider_count,int(runtime.world.get_worker_threads()),state.step_ms,state.native_ms,state.physics_ms,state.collider_ms,
		int(totals.get("moved",0)),int(totals.get("collected",0)),int(totals.get("released",0))]
	var assembly_com: Vector2 = v.get("assembly_center_of_mass",v.get("center_of_mass",state.position))
	_telemetry.text += "\n\n[b]Actual load balance[/b]\nassembly COM %.2f, %.2f\nCOM from chassis %.2f, %.2f\nbucket mass %.2f\nCyan overlay cross includes tools and cargo." % [
		assembly_com.x,assembly_com.y,assembly_com.x-state.position.x,assembly_com.y-state.position.y,
		float(e.get("bucket_mass_estimate",0.0))]
	var tether: Dictionary = e.get("tether",{})
	_telemetry.text += "\n\n[b]Equipment / "+str(e.get("kind","none"))+"[/b]\njoints %d | bucket %d cells\nwinch %.1f / %.1f length\nterrain tools %.2f ms | crop %.2f ms\nGodot allocated %.1f MiB" % [int(v.get("joint_count",0))+int(e.get("joint_count",0)),int(e.get("bucket_cells",0)),float(tether.get("tension",0.0)),float(tether.get("length",0.0)),state.material_ms,state.crop_ms,state.memory_static_bytes/1048576.0]
	for actuator: Dictionary in e.get("actuators",[]):
		_telemetry.text += "\n%s: %.2f → %.2f | τ %.1f" % [str(actuator.name),float(actuator.angle),float(actuator.target),float(actuator.applied_torque)]
	var measured: Dictionary=state.get("metrics",{})
	var distribution: Dictionary=measured.get("step",{})
	_telemetry.text += "\n\n[b]Measured progress[/b]\nnative %.1f ticks/s | Rapier %.1f steps/s\ncoupled %.1f/s | recent %.2f s\nstep median / p95 / p99 %.2f / %.2f / %.2f ms\ncontrols %.2f ms | machinery %.2f ms\ncontact projection %.2f ms\nactive native blocks %d | sleeping bodies %d\nactivation %.1f ms" % [
		float(state.get("native_ticks_per_second",0)),float(state.get("rapier_steps_per_second",0)),float(state.semantic_steps_per_second),
		float(measured.get("window_seconds",0)),float(distribution.get("median",0)),float(distribution.get("p95",0)),float(distribution.get("p99",0)),
		float(state.get("locomotion_ms",0)),float(state.get("machinery_ms",0)),float(state.get("contact_projection_ms",0)),
		int(state.get("active_native_blocks",0)),int(state.get("sleeping_bodies",0)),float(measured.get("activation_ms",0))]
	var soil: Dictionary=state.material.get("terramechanics",{})
	if not soil.is_empty():
		_telemetry.text += "\n\n[b]Native ground[/b]\nassemblies %d | stations %d / %d\nexamined %d / %d cells\nrelocated %d / %d cells | lost %d\nhistory %d / %d columns | %.2f MiB\nsoil metrics %s | work %s\nrecovery %s | %d columns / %d moved" % [
			int(soil.get("assemblies",0)),int(soil.get("projected_contacts",0)),int(soil.get("contact_capacity",0)),
			int(soil.get("examined_cells",0)),int(soil.get("examination_budget",0)),int(soil.get("removed_cells",0)),
			int(soil.get("move_budget",0)),int(soil.get("lost_cells",0)),int(soil.get("history_count",0)),
			int(soil.get("history_capacity",0)),float(soil.get("history_storage_bytes",0))/1048576.0,
			"complete" if bool(soil.get("metrics_complete",false)) else "incomplete",
			"limited / deferred" if bool(soil.get("work_limited",false)) else "admitted",
			"visited" if bool(soil.get("recovery_applied",false)) else "deferred",
			int(soil.get("recovery_columns",0)),int(soil.get("recovery_moved_cells",0))]
		if bool(soil.get("history_limited",false)):
			_telemetry.text += "\nHistory capacity reached; existing history remains owned."
		_telemetry.text += "\nIncomplete soil metrics are not a full traction estimate."
	_map.queue_redraw()
	_trace.queue_redraw()

func _draw_trace() -> void:
	_trace.draw_rect(Rect2(Vector2.ZERO,_trace.size),Color("#182c37"))
	var mode: int = _trace_mode.selected if is_instance_valid(_trace_mode) else 0
	var fields: Array[String] = ["speed","track_speed"]
	var labels: Array[String] = ["chassis","track model"]
	var units: String = "cells/s"
	match mode:
		1:
			fields = ["slip"]
			labels = ["slip model"]
			units = "ratio"
		2:
			fields = ["compression","ride"]
			labels = ["compression model","ride target"]
			units = "cells"
		3:
			fields = ["drive_torque","actuator_effort"]
			labels = ["drive","actuator sum |effort|"]
			units = "model torque"
		4:
			fields = ["winch"]
			labels = ["tension model"]
			units = "model force"
		5:
			fields = ["step_ms","native_ms","physics_ms"]
			labels = ["total","native","Rapier"]
			units = "ms"
	if runtime == null or runtime.history.size()<2:
		_trace.draw_string(ThemeDB.fallback_font,Vector2(6,13),"Up to 600 semantic steps · "+units,HORIZONTAL_ALIGNMENT_LEFT,290,11,Color("#b4ced2"))
		return
	var scale_value: float = 0.001
	var signed_values: bool = false
	for sample: Dictionary in runtime.history:
		for field: String in fields:
			var value: float = float(sample.get(field,0.0))
			scale_value = maxf(scale_value,absf(value))
			if value<0.0: signed_values = true
	var top: float = 31.0
	var bottom: float = _trace.size.y-5.0
	var zero: float = (top+bottom)*0.5 if signed_values else bottom
	var height: float = (bottom-top)*0.5 if signed_values else bottom-top
	_trace.draw_line(Vector2(4,zero),Vector2(_trace.size.x-4,zero),Color("#3e5861"))
	_trace.draw_string(ThemeDB.fallback_font,Vector2(6,12),"%d steps · %s · %s%.2f" % [
		runtime.history.size(),units,"±" if signed_values else "0…",scale_value],HORIZONTAL_ALIGNMENT_LEFT,290,10,Color("#b4ced2"))
	var palette: Array[Color] = [Color("#f6cd66"),Color("#72c5d2"),Color("#d7a0d4")]
	var legend_x: float = 6.0
	for series: int in range(fields.size()):
		var points := PackedVector2Array()
		for index: int in range(runtime.history.size()):
			var sample: Dictionary = runtime.history[index]
			var x: float = 4.0+float(index)/(runtime.history.size()-1)*(_trace.size.x-8.0)
			points.append(Vector2(x,zero-float(sample.get(fields[series],0.0))/scale_value*height))
		_trace.draw_polyline(points,palette[series],1.0)
		_trace.draw_string(ThemeDB.fallback_font,Vector2(legend_x,25),labels[series],HORIZONTAL_ALIGNMENT_LEFT,165,11,palette[series])
		legend_x += ThemeDB.fallback_font.get_string_size(labels[series],HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+12.0

func _content_rect() -> Rect2:
	var scale_factor: float = minf(_canvas.size.x/960.0,_canvas.size.y/540.0)
	var image_size := Vector2(960,540)*scale_factor
	return Rect2((_canvas.size-image_size)*0.5,image_size)

func _canvas_pointer_position() -> Vector2:
	# Aim and editing consume the last mouse event delivered to this viewport.
	# Polling the desktop cursor can disagree with that event on a clipped or
	# unfocused hosted desktop. Recompute local coordinates after layout changes.
	if _pointer_observed:
		return _canvas.get_global_transform_with_canvas().affine_inverse()*_pointer_viewport_position
	return _canvas.get_local_mouse_position()

func _canvas_input(event: InputEvent) -> void:
	if not runtime.active(): return
	var content: Rect2 = _content_rect()
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0:
		_follow = false
		_camera_center -= event.relative/content.size*Vector2(runtime.view.size)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom = maxi(0,_zoom-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom = mini(3,_zoom+1)
	if not _placing_vehicle.is_empty() and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if content.has_point(event.position):
			var position: Vector2 = Vector2(runtime.view.position)+(event.position-content.position)/content.size*Vector2(runtime.view.size)
			var architecture: String = Definitions.ARCHITECTURES[_architecture.selected]
			if runtime.spawn_vehicle(Definitions.entry(_placing_vehicle,architecture),position):
				_select_fleet(runtime.selected_vehicle)
				_placing_vehicle = ""
			else: _message = runtime.last_error
		return
	if not _placing.is_empty() and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if content.has_point(event.position):
			var position: Vector2 = Vector2(runtime.view.position)+(event.position-content.position)/content.size*Vector2(runtime.view.size)
			if runtime.spawn_object(_placing,position):
				_message = "Placed "+_placing+". It is a physical object available to the winch and crane; P resumes."
				_placing = ""
			else: _message = runtime.last_error
		return
	if not _painting: return
	var local: Vector2 = _canvas_pointer_position()
	if not content.has_point(local): return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): return
	var cell := Vector2i(Vector2(runtime.view.position)+(local-content.position)/content.size*Vector2(runtime.view.size))
	var material_ids: Array[int] = [2,58,13,3,9,103,0]
	runtime.paint(cell,0 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else material_ids[_materials.selected],5)

func _draw_map() -> void:
	_map.draw_rect(Rect2(Vector2.ZERO,_map.size),Color("#182c37"))
	if runtime == null or not runtime.active(): return
	var extent: Vector2i = runtime.config.extent
	var route: PackedVector2Array=runtime.environment.get("surface_profile",PackedVector2Array())
	if route.size()>1:
		var points:=PackedVector2Array()
		for point: Vector2 in route: points.append(Vector2(point.x/extent.x*_map.size.x,22+point.y/extent.y*20))
		_map.draw_polyline(points,Color("#395c65"),1.0)
	var last_label_end: float=-100.0
	for marker: Dictionary in runtime.environment.landmarks:
		var point:=Vector2(float(marker.position.x)/extent.x*_map.size.x,20)
		_map.draw_line(point-Vector2(0,8),point+Vector2(0,8),Color("#5b8791"),1.0)
		var label_x: float=maxf(point.x+4,last_label_end+8)
		var label_width: float=minf(100,_map.size.x-label_x-2)
		if label_width>=30 and label_x-point.x<90:
			_map.draw_string(ThemeDB.fallback_font,Vector2(label_x,15),str(marker.name),HORIZONTAL_ALIGNMENT_LEFT,label_width,10,Color("#9cbdc5"))
			last_label_end=label_x+minf(label_width,ThemeDB.fallback_font.get_string_size(str(marker.name),HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)
	for member: Dictionary in runtime.fleet_observation():
		if not bool(member.selected): _map.draw_circle(Vector2(float(member.position.x)/extent.x*_map.size.x,27),3.0,Color("#72c5d2"))
	var x: float = runtime.observation().position.x/extent.x*_map.size.x
	_map.draw_circle(Vector2(x,27),4.0,Color("#f6cd66"))
	var camera_x: float = float(runtime.view.position.x)/extent.x*_map.size.x
	var camera_width: float = float(runtime.view.size.x)/extent.x*_map.size.x
	_map.draw_rect(Rect2(camera_x,1,camera_width,_map.size.y-2),Color("#acd5db"),false,1.0)

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and runtime.active():
		_follow = false
		_camera_center.x = event.position.x/maxf(1.0,_map.size.x)*runtime.config.extent.x
		var nearest_distance: float = INF
		for marker: Dictionary in runtime.environment.landmarks:
			var distance: float = absf(float(marker.position.x)-_camera_center.x)
			if distance < nearest_distance:
				nearest_distance = distance
				_camera_center.y = float(marker.position.y)-70.0

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer_viewport_position = event.position
		_pointer_observed = true
	if runtime == null: return
	if is_instance_valid(_definition_dialog) and _definition_dialog.visible: return
	if is_instance_valid(_help_dialog) and _help_dialog.visible: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: return
	var used: bool = true
	match event.physical_keycode:
		KEY_P: _toggle_pause()
		KEY_PERIOD: _single_step()
		KEY_TAB: _toggle_equipment()
		KEY_H: _toggle_brake_latch()
		KEY_F1: _show_help()
		KEY_F3: _toggle_diagnostics()
		KEY_HOME:
			_follow = true
			_camera_mode.select(0)
		KEY_L:
			if runtime.equipment.has_method("recenter_grade"):
				runtime.equipment.recenter_grade()
				_message = "Blade grade plane set from the current physical tool position."
		KEY_ESCAPE:
			_equipment_pose=""
			_placing = ""
			_placing_vehicle = ""
			_experiment_tick = -1
			runtime.set_paused(true)
			_rearm = true
		_: used = false
	if used: get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_equipment_pose=""
		_focused = false
		_rearm = true
		_experiment_tick = -1
		if runtime != null: runtime.clear_actions()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_rearm = true

func _run_experiment() -> void:
	var architecture: String = Definitions.ARCHITECTURES[_architecture.selected]
	var id: String = Experiments.IDS[_experiment.selected]
	var preset: Dictionary = Experiments.preset(id,architecture)
	var fallback: bool = preset.is_empty() and architecture=="linked_tracks"
	if fallback:
		preset = Experiments.preset(id,"sampled")
		_architecture.select(0)
	if preset.is_empty():
		_message = "Experiment configuration is unavailable."
		return
	var settings: Dictionary = preset.settings
	_architecture.select(Definitions.ARCHITECTURES.find(str(settings.architecture)))
	_worlds.select(Worlds.ENVIRONMENTS.find(str(settings.environment)))
	_vehicles.select(_vehicle_ids().find(str(settings.vehicle)))
	_canvases.select(Worlds.CANVASES.find(settings.extent))
	_open()
	if runtime.failed or not runtime.active() or not runtime.last_error.is_empty(): return
	if not Experiments.prepare(runtime,id):
		_message = "Experiment setup refused: "+runtime.last_error
		return
	_experiment_name = id
	_experiment_tick = 0
	runtime.set_paused(false)
	_message = "Running %s / %d semantic steps. %s Esc cancels." % [preset.label,preset.duration_ticks,preset.description]
	if fallback: _message += " This preset uses sampled suspension."

func _experiment_action() -> Dictionary:
	return Experiments.input_for(_experiment_name,_experiment_tick,runtime.observation())

func prepare_feature_navigation_exit() -> bool:
	if _closed: return true
	_closed = true
	_launcher_disconnect()
	set_process(false)
	set_physics_process(false)
	if is_instance_valid(_canvas): _canvas.texture=null
	if is_instance_valid(runtime): runtime.close()
	return not is_instance_valid(runtime) or (runtime.world==null and runtime.bridge==null)

func _return_to_launcher() -> void:
	var navigation: Node=get_node_or_null("/root/FeatureNavigation")
	if navigation!=null:
		navigation.return_to_launcher()
	elif prepare_feature_navigation_exit():
		get_tree().change_scene_to_file("res://feature_launcher.tscn")

func _open_shared_workbench() -> void:
	if not prepare_feature_navigation_exit(): return
	get_tree().set_meta("cybersand_feature","shared_workbench")
	get_tree().change_scene_to_file("res://main.tscn")

func _exit_tree() -> void:
	if not _closed: prepare_feature_navigation_exit()


func _open_definition() -> void:
	runtime.set_paused(true)
	_rearm = true
	if not is_instance_valid(_definition_dialog):
		_definition_dialog = Window.new()
		_definition_dialog.title = "PixelTanks vehicle definition"
		_definition_dialog.size = Vector2i(920,760)
		_definition_dialog.transient = true
		_definition_dialog.close_requested.connect(func() -> void: _definition_dialog.hide())
		add_child(_definition_dialog)
		var layout := VBoxContainer.new()
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_definition_dialog.add_child(layout)
		_label(layout,"Edit chassis, suspension, drivetrain and equipment. Apply constructs a new paused world.",15)
		_definition_text = CodeEdit.new()
		_definition_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_definition_text.gutters_draw_line_numbers = true
		_definition_text.add_theme_font_size_override("font_size",15)
		layout.add_child(_definition_text)
		var row := HBoxContainer.new()
		layout.add_child(row)
		_button(row,"Validate and build",_apply_definition)
		_button(row,"Save validated JSON",_save_definition)
		_button(row,"Open JSON…",func() -> void: _definition_file.popup_centered_ratio(0.65))
		_button(row,"Close",func() -> void: _definition_dialog.hide())
		_definition_status = _label(layout,"No live body handles or held controls are part of a definition.",13)
		_definition_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_definition_file = FileDialog.new()
		_definition_file.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_definition_file.access = FileDialog.ACCESS_FILESYSTEM
		_definition_file.filters = PackedStringArray(["*.json ; Vehicle definitions"])
		_definition_file.file_selected.connect(_read_definition)
		_definition_dialog.add_child(_definition_file)
	var definition: Dictionary = runtime.config.get("definition",Definitions.entry("scout"))
	_definition_text.text = JSON.stringify(Definitions.portable(definition),"\t")
	_definition_dialog.popup_centered()

func _decode_definition() -> Dictionary:
	if _definition_text.text.length()>65536:
		_definition_status.text = "Definition exceeds the 64 KiB authoring bound."
		return {}
	var parser := JSON.new()
	if parser.parse(_definition_text.text) != OK:
		_definition_status.text = "JSON line %d: %s" % [parser.get_error_line(),parser.get_error_message()]
		return {}
	if not parser.data is Dictionary:
		_definition_status.text = "A vehicle definition must be one JSON object."
		return {}
	var definition: Dictionary = Definitions.from_portable(parser.data)
	if definition.is_empty():
		_definition_status.text = "Definition refused: schema, geometry, motor, suspension or equipment bounds are invalid."
	return definition

func _apply_definition() -> void:
	var definition: Dictionary = _decode_definition()
	if definition.is_empty(): return
	var settings := {"extent":Worlds.CANVASES[_canvases.selected],
		"environment":Worlds.ENVIRONMENTS[_worlds.selected],"vehicle":str(definition.id),
		"architecture":str(definition.track_architecture),"definition":definition,"workers":int(_native_workers.value)}
	if is_instance_valid(_consolidated_soil_button) and _consolidated_soil_button.button_pressed: settings["consolidated_shear"]=true
	if not runtime.configure(settings):
		_definition_status.text = runtime.last_error
		return
	_canvas.texture = runtime.viewport.get_texture()
	if _mechanogenesis:
		for member: Dictionary in runtime.fleet: member.vehicle.show_overlay=_sidebar.visible
	_camera_center = runtime.observation().position
	_follow = true
	_rearm = true
	_experiment_tick = -1
	_sync_definition_controls()
	_message = "Built custom definition: "+str(definition.get("name",definition.id))
	_definition_dialog.hide()

func _save_definition() -> void:
	var definition: Dictionary = _decode_definition()
	if definition.is_empty(): return
	var path: String = "user://pixeltanks/definitions/custom.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		_definition_status.text = "Cannot open the definition file for writing."
		return
	file.store_string(JSON.stringify(Definitions.portable(definition),"\t")+"\n")
	file.flush()
	var result: Error = file.get_error()
	file.close()
	_definition_status.text = "Definition saved." if result==OK else "Definition write failed."
	if result==OK: preload("res://scripts/export_path_actions.gd").show_for(_definition_status,path)

func _read_definition(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		_definition_status.text = "Cannot read selected definition."
		return
	if file.get_length()>65536:
		file.close()
		_definition_status.text = "Definition exceeds the 64 KiB authoring bound."
		return
	_definition_text.text = file.get_as_text()
	file.close()
	_definition_status.text = "Opened for review. Validate and build to apply."

# Explicit packaged smoke probes preserve the owner's manual continuation.
func _prepare_smoke_continuation() -> bool:
	var expected: String = OS.get_environment("CYBERSAND_PIXELTANKS_PROFILE").replace("\\","/").to_lower()
	var actual: String = OS.get_user_data_dir().replace("\\","/").to_lower()
	if expected.is_empty() or not actual.begins_with(expected+"/"):
		push_error("PixelTanks user data escaped the source-specific profile: "+actual)
		return false
	if _smoke_persistence!="reopen": return true
	var receipt_path: String = "user://pixeltanks/evaluator-smoke.json"
	if not FileAccess.file_exists(receipt_path):
		push_error("Cold continuation receipt is absent.")
		return false
	var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(receipt_path))
	if not receipt is Dictionary or receipt.get("source","")!=OS.get_environment("CYBERSAND_SOURCE_REVISION") \
		or not receipt.get("position",null) is Array:
		push_error("Cold continuation source receipt differs.")
		return false
	var restored: Dictionary = Persistence.restore(runtime,"user://pixeltanks/evaluator-smoke.pxt")
	if not bool(restored.get("ok",false)):
		push_error("Cold continuation restore refused: "+str(restored.get("reason","unknown")))
		return false
	var state: Dictionary = runtime.capture_state()
	var expected_pose: Array = receipt.get("position",[])
	if not state.get("ok",false) or expected_pose.size()!=2 or runtime.tick!=int(receipt.get("tick",-1)) \
		or Persistence._hash(state.native).hex_encode()!=str(receipt.get("native_sha256","")) \
		or runtime.observation().body_count!=int(receipt.get("body_count",-1)) \
		or runtime.observation().position.distance_to(Vector2(float(expected_pose[0]),float(expected_pose[1])))>0.01:
		push_error("Cold continuation changed native state, tick or physical ownership.")
		return false
	_canvas.texture = runtime.viewport.get_texture()
	if _mechanogenesis:
		for member: Dictionary in runtime.fleet: member.vehicle.show_overlay=_sidebar.visible
	_camera_center = runtime.observation().position
	_sync_definition_controls()
	print("PIXELTANKS_COLD_REOPEN_VERIFIED: "+JSON.stringify(receipt))
	return true

func _write_smoke_continuation() -> bool:
	runtime.set_paused(true)
	if not runtime.paint(Vector2i(125,290),2,4):
		push_error("Cold continuation terrain authoring failed.")
		return false
	var saved: Dictionary = Persistence.save(runtime,"user://pixeltanks/evaluator-smoke.pxt")
	var state: Dictionary = runtime.capture_state()
	if not saved.get("ok",false) or not state.get("ok",false):
		push_error("Cold continuation could not be saved.")
		return false
	var observation: Dictionary = runtime.observation()
	if observation.body_count<2:
		push_error("Cold continuation probe did not create its independent payload.")
		return false
	var receipt := {"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"tick":runtime.tick,
		"position":[observation.position.x,observation.position.y],"body_count":observation.body_count,
		"native_sha256":Persistence._hash(state.native).hex_encode(),"user_data":OS.get_user_data_dir(),
		"payload_sha256":saved.sha256}
	var file := FileAccess.open("user://pixeltanks/evaluator-smoke.json",FileAccess.WRITE)
	if file==null:
		push_error("Cold continuation receipt could not be written.")
		return false
	file.store_string(JSON.stringify(receipt))
	file.flush()
	var result: Error = file.get_error()
	file.close()
	if result!=OK: return false
	print("PIXELTANKS_COLD_SAVE_COMPLETE: "+JSON.stringify(receipt))
	return true

func _recommend_canvas(index: int) -> void:
	if not is_instance_valid(_canvases): return
	var id: String = Worlds.ENVIRONMENTS[index]
	var recommended: int = Worlds.Expedition.IDS.find(id)
	if recommended>=0:
		var extent: Vector2i=Worlds.Expedition.RECOMMENDED[recommended]
		_canvases.select(Worlds.CANVASES.find(extent))
		if _mechanogenesis and is_instance_valid(_native_workers):
			# Matched 8M-cell workloads retain every turn and physical trace with
			# four workers. Scenario defaults do not replace saved/F3 settings.
			_native_workers.value=mini(4,maxi(1,OS.get_processor_count())) if extent.x*extent.y>=4096*1024 else 1

func _toggle_diagnostics() -> void:
	_diagnostics = not _sidebar.visible
	_sidebar.visible = _diagnostics
	if _mechanogenesis:
		for control: Control in _advanced_controls: control.visible=_diagnostics
		for member: Dictionary in runtime.fleet: member.vehicle.show_overlay=_diagnostics

func _update_operational_hud(state: Dictionary, vehicle_state: Dictionary, equipment_state: Dictionary) -> void:
	var tether: Dictionary = equipment_state.get("tether",{})
	var cargo: int = int(equipment_state.get("bucket_cells",0))
	var operation: Dictionary = equipment_state.get("operation",{})
	var title: String = str(operation.get("label",equipment_state.get("kind","none"))).capitalize()
	var winch: String = "line released"
	if bool(tether.get("active",false)):
		winch = "line %s · load %.0f" % ["taut" if float(tether.get("tension",0))>0 else "slack",float(tether.get("tension",0))]
	var mode: String = "PAUSED" if runtime.paused else "EQUIPMENT" if _equipment_mode else "DRIVING"
	var contact_valid: bool=bool(vehicle_state.get("contact_observation_valid",true))
	var motion_text: String="%.1f cells/s  |  slip %.0f%%  |  support %d" % [
		absf(float(vehicle_state.get("travel_speed",Vector2(state.velocity).length()))),100*float(vehicle_state.get("slip_ratio",0)),int(vehicle_state.get("contact_count",0))]
	if not contact_valid: motion_text="track readings pending"
	_hud.text = "%s  |  %s  |  %s  |  %s · %d cargo cells  |  ballast %.1f  |  %s" % [
		mode,str(runtime.config.definition.name),motion_text,title,cargo,float(vehicle_state.get("ballast_mass",0)),winch]
	for button: Button in _pose_controls: button.visible=str(equipment_state.get("kind","none"))=="excavator"
	_sync_brake_controls()
	var details: Array[String] = []
	if bool(vehicle_state.get("brake_latched",false)): details.append("BRAKE LATCHED · H releases")
	if _precision_drive: details.append("Precision drive")
	if _terrain_assist and not _equipment_mode:
		if int(runtime.config.definition.get("section_count",1))>1: details.append("Terrain assist unavailable for articulation")
		elif bool(vehicle_state.get("terrain_assist_active",false)): details.append("Terrain assist · %.0f%% demand" % (100.0*float(vehicle_state.get("terrain_assist_scale",1.0))))
		else: details.append("Terrain assist selected")
	if _track_runs_button != null:
		var runs_on: bool = float(vehicle_state.get("approach_run",0.0)) > 0.0
		_track_runs_button.set_pressed_no_signal(runs_on)
		if runs_on: details.append("Track runs · load %.0f" % float(vehicle_state.get("track_lab",{}).get("approach_load",0.0)))
	if _traction_control_button != null:
		var control_on: bool = float(vehicle_state.get("traction_control",0.0)) > 0.0
		_traction_control_button.set_pressed_no_signal(control_on)
		if control_on: details.append("Traction control · slip %.0f%%" % (100.0*float(vehicle_state.get("track_lab",{}).get("maximum_slip",0.0))))
	if not _equipment_pose.is_empty(): details.append(_equipment_pose.capitalize()+" target advancing")
	var feet: Array=equipment_state.get("outriggers",[])
	_support_friction.visible = not feet.is_empty()
	_support_friction_label.visible = not feet.is_empty()
	_support_friction.set_value_no_signal(float(equipment_state.get("support_friction",0.85)))
	if not feet.is_empty():
		var touching: int=0
		for foot: Dictionary in feet:
			if int(foot.get("contact_count",0))>0: touching+=1
		var deployed: bool=bool(equipment_state.get("outriggers_deployed",false))
		details.append("Supports %s · %d/%d feet touching" % ["deployed" if deployed else "stowed",touching,feet.size()])
		if deployed and not _equipment_mode: details.append("O stows supports for travel")
	var stalled: int=0
	var limited: int=0
	for actuator: Dictionary in equipment_state.get("actuators",[]):
		if bool(actuator.get("stalled",false)): stalled+=1
		elif bool(actuator.get("saturated",false)) and absf(float(actuator.get("error",0)))>.12: limited+=1
	if stalled>0: details.append("Implement stalled · change reach, load or support")
	elif limited>0: details.append("Actuator effort at its finite limit")
	var manoeuvre: String=str(vehicle_state.get("manoeuvre",""))
	if manoeuvre not in ["","neutral","legacy_loading"]: details.append(manoeuvre.capitalize())
	if not contact_valid: details.append("Track readings refresh on the next physical turn")
	elif int(vehicle_state.get("contact_count",0))==0: details.append("No track contact")
	elif float(vehicle_state.get("slip_ratio",0))>.55: details.append("Tracks slipping")
	if absf(float(vehicle_state.get("rotation",0)))>.85: details.append("High chassis pitch")
	_operating_state.text="  |  ".join(details)
	_operating_state.visible=not details.is_empty()
	if _mechanogenesis and not _equipment_mode:
		_controls.text = "A/D drive · S brake · Ctrl Pump · Space Unweight · Q/E trim · Shift Brace · F Kick · G drop · R/T ride · Tab equipment · F1 controls"
	elif _mechanogenesis:
		_controls.text = "W/S boom · A/D stick · Q/E bucket · Down brake / H latch · M dig / hook · N deposit / release · O outriggers · Tab drive · F1 controls"

func _show_help() -> void:
	runtime.set_paused(true)
	_rearm = true
	if not is_instance_valid(_help_dialog):
		_help_dialog = AcceptDialog.new()
		_help_dialog.title = "PixelTanks · Operator controls"
		_help_dialog.min_size = Vector2i(800,650)
		_help_dialog.dialog_text = """DRIVE AND SUSPENSION
A / D or arrows   Reverse / forward         S / Down   Brake and hold
Precision drive button   Quarter drive demand for careful positioning
Ctrl   Pump suspension         Space   Unweight         Shift   Brace / hold
Q / E   Trim suspension         R / T   Ride height         F   Kick
G   Release a carried ballast body (when fitted)
Raycast manoeuvres use finite suspension forces. Airborne controls cannot create traction.

POWERED EQUIPMENT — Tab switches drive / equipment
W / S   Boom or first axis       A / D   Stick or telescope       Q / E   Bucket
Down   Brake and hold in either mode; S operates the boom in equipment mode
H / Latch brake   Engage; H / Release brake deliberately releases it in either mode
The latch stays with each vehicle across mode, selection, focus and save/reopen.
Foot friction   Set actual support-foot friction from 0 to 1; deploy O before loading.
Carry / Cut / Place buttons move finite targets. Manual equipment axes cancel them.
M   Excavate / blade work / hook         N   Deposit cargo / release hook
O   Outriggers         L   Set blade grade plane at its current position
Captured matter remains native-owned and adds physical bucket mass.
Stop and brace before lifting. Overloaded actuators and cables have finite capacity.

ANCHOR AND RECOVERY
Aim mouse + X   Passive terrain anchor         Aim + C   Powered winch to terrain / body
V / Z   Retract / extend powered winch         X or C again   Release line
A cable is a bounded force interaction; the drawn line is its presentation.

WORKSHOP AND CAMERA
P   Pause / run         .   One coupled step         Escape   Pause / cancel placement
Wheel   Zoom         Middle drag   Free camera         Home   Follow chassis
Camera menu   Follow / frame equipment / free         Strip map   Distant inspection
Add chosen vehicle, then click clear space. Four machines share one World.
Paint terrain and Place object author real cells and physical objects.
Build selected world replaces the scene. Save before replacing a valued landscape.
F3   Engineering readings and parameters         F1   This reference

CONTINUITY
Save preserves native matter, cargo, poses, equipment, brake latches, foot friction and soil history.
Reopen reconstructs constraints paused; recovery tethers and lifting hooks release.
Rapier solver caches are not saved. Exact trajectory continuation is not promised.
Close this reference and press P to resume."""
		add_child(_help_dialog)
	_help_dialog.popup_centered()

func _retire_vehicle() -> void:
	if not runtime.active(): return
	if runtime.retire_vehicle():
		_select_fleet(runtime.selected_vehicle)
		_message="Empty machine retired. Native cargo and independent objects remain owned."
	else: _message=runtime.last_error
