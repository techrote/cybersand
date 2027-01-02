extends RefCounted

# Presentation and authored controls only. The existing Shared Workbench owns
# the World, Rapier session, painting, camera and prepared replacements.
const Config = preload("res://scripts/pixelboats_config.gd")
const Inlet = preload("res://scripts/pixelboat_inlet.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")
const MaritimeWorlds = preload("res://scripts/pixelboats_maritime_worlds.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Canvas = preload("res://scripts/pixelboats_canvas.gd")
const Navigation = preload("res://scripts/pixelboats_navigation.gd")
const LaboratoryPanel = preload("res://scripts/pixelboats_lab_panel.gd")
const Voyage = preload("res://scripts/pixelboats_persistence.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")

var wb: Control
var strip: HFlowContainer
var gauges: HBoxContainer

var window: Window
var sea := OptionButton.new()
var feel := OptionButton.new()
var metrics := Label.new()
var status := Label.new()
var scenario := OptionButton.new()
var solver := OptionButton.new()
var wave_enabled := CheckButton.new()
var amplitude := SpinBox.new()
var period := SpinBox.new()
var current := SpinBox.new()
var mass := SpinBox.new()
var inertia := SpinBox.new()
var flotation := SpinBox.new()
var heave_calm := SpinBox.new()
var pitch_calm := SpinBox.new()
var bow_rise := SpinBox.new()
var drag := SpinBox.new()
var slam := SpinBox.new()
var thrust := SpinBox.new()
var response := SpinBox.new()
var hydro_model := OptionButton.new()
var canvas := OptionButton.new()
var vessel := OptionButton.new()
var canvas_description := Label.new()
var vessel_description := Label.new()
var operation_description := Label.new()
var navigation: Control
var laboratory := LaboratoryPanel.new()
var persistence := Voyage.new()
var _preferred_canvas := Canvas.DEFAULT
var _preferred_vessel := str(Boat.ID)
var _camera_target := Vector2.INF
var _camera_velocity := Vector2.ZERO
var _pending_driver := 0
var _pending_generation := -1
var _pending_config: Dictionary = {}
var _pending_save := false
var _driver_install_pending: Dictionary = {}
var _spray_owned := false
var _spray_restore: Dictionary = {}
var _spray_requested_restore: Dictionary = {}
var _spray_target: Dictionary = {}
var _spray_queued := false
var _status := "Choose an inlet or spawn Inlet Runner from the ordinary Pilot / Place model selectors."
var _installed_scene := ""
var _hull_actor := 0
var _launch_scene := ""
var _inlet_trial := false
var _inlet_label := ""
var _last_measure_usec := 0
var _last_native_tick := -1
var _steps_per_second := 0.0
var _metrics_identity := -1
var _pilot_view := false
var _view_button: Button
var _water_button: Button
var _solver_restart: ConfirmationDialog
var _solver_restart_request: Dictionary = {}

func mount(workbench: Control) -> void:
	wb = workbench
	_load_preferences()
	laboratory.bind(self)
	persistence.bind(self)
	strip = wb._row(wb)
	strip.name = "PixelboatsControls"
	wb.move_child(strip,1)
	strip.hide()
	wb._label(strip,"BOATING")
	# Play, Step, Water and Boating are already present on the shared rail.
	_water_button = wb.workspace_layout._buttons["Water Lab…"]
	_water_button.tooltip_text = "Water law, native worker count, Wave rounds, sleep, transport and spray. Apply uses the ordinary retained World transaction."
	wb._picker(strip,sea,Config.SEAS.map(func(v: Dictionary) -> String: return v.label),
		func(index: int) -> void: change_sea(str(Config.SEAS[index].id)))
	wb._picker(strip,feel,Config.FEELS.map(func(v: Dictionary) -> String: return v.label),
		func(index: int) -> void: change_feel(str(Config.FEELS[index].id)))
	wb._button(strip,"Pilot / follow boat",pilot_boat)
	wb._button(strip,"Reset boat",reset_boat)
	wb._button(strip,"Physics Lab / F9",open_lab)
	wb._button(strip,"Save voyage…",persistence.choose_save)
	wb._button(strip,"Open voyage…",persistence.choose_open)
	_view_button = wb._button(strip,"Boating view",func() -> void: set_pilot_view(not _pilot_view))
	metrics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	metrics.custom_minimum_size.x = 360.0
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.text = "Vessel instruments"
	# Do not make controls stretch to the height of wrapped telemetry.
	gauges = HBoxContainer.new()
	gauges.name = "VesselInstruments"
	wb.add_child(gauges)
	wb.move_child(gauges,strip.get_index()+1)
	gauges.hide()
	gauges.add_theme_constant_override("separation",12)
	metrics.max_lines_visible = 2
	metrics.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	metrics.add_theme_color_override("font_color",Color("b2d5e3"))
	gauges.add_child(metrics)
	navigation = Navigation.new()
	gauges.add_child(navigation)

func _caption(parent: Control, text: String, size: int = 14) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size)
	parent.add_child(label)
	return label

func _build_window() -> void:
	window = Window.new()
	window.hide()
	window.title = "CyberSand / Pixelboats — World and vessel"
	window.size = Vector2i(880,680)
	window.min_size = Vector2i(660,480)
	window.transient = true
	window.exclusive = false
	WindowPolicy.configure(window,wb.get_window(),Vector2i(920,720),Vector2i(660,480))
	window.theme = wb.theme
	wb.add_child(window)
	window.close_requested.connect(close)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,14)
	window.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	margin.add_child(outer)
	_caption(outer,"PIXELBOATS / WORLD AND VESSEL",22)
	_caption(outer,"Pilot a real rigid hull through simulated Water. Wave forcing, hull tuning and painting all use the ordinary Workbench owners.")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	scroll.add_child(body)
	_caption(body,"Start a boating scene",17)
	var row: HFlowContainer = wb._row(body)
	wb._picker(row,scenario,Config.SCENES.map(func(v: Dictionary) -> String: return v.label),_select_environment)
	row = wb._row(body)
	wb._picker(row,canvas,Canvas.presets().map(func(v: Dictionary) -> String: return str(v.label)+" · "+str(v.role)),_select_canvas)
	wb._picker(row,vessel,Boat.IDS.map(func(id: StringName) -> String: return str(Boat.definition(id).name)),
		func(_index: int) -> void: _update_operation_description())
	for index: int in Canvas.PRESETS.size():
		if str(Canvas.PRESETS[index].id) == _preferred_canvas: canvas.select(index)
	for index: int in Boat.IDS.size():
		if str(Boat.IDS[index]) == _preferred_vessel: vessel.select(index)
	canvas_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(canvas_description)
	vessel_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(vessel_description)
	operation_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(operation_description)
	_update_canvas_description()
	row = wb._row(body)
	wb._label(row,"Water law")
	wb._picker(row,solver,Config.SOLVERS.map(func(v: Dictionary) -> String: return v.label))
	wb._button(row,"Water Lab…",open_water_lab)
	row = wb._row(body)
	wb._button(row,"Create selected world",func() -> void:
		_preferred_canvas = str(Canvas.PRESETS[canvas.selected].id)
		_preferred_vessel = str(Boat.IDS[vessel.selected])
		_save_preferences()
		var settings := Config.defaults(str(Config.SCENES[scenario.selected].id))
		settings.solver = str(Config.SOLVERS[solver.selected].id)
		load_scene(str(settings.scene),settings,Canvas.extent(_preferred_canvas),StringName(_preferred_vessel)))
	wb._button(row,"Restart same scene with selected law…",_confirm_solver_restart)
	wb._button(row,"Restore scene start",func() -> void: wb.restore_start())
	_caption(body,"Create and Restart replace the canvas with a fresh authored start. Restart uses the current scene, canvas size and primary vessel, not the picker size/model. Save your current voyage first. For retained-world tuning, use Water Lab → Apply solver / tuning; custody checks may refuse a change.")
	_caption(body,"Sea conditions · live native forcing",17)
	row = wb._row(body)
	wave_enabled.text = "Wave / current driver"
	wave_enabled.focus_mode = Control.FOCUS_NONE
	row.add_child(wave_enabled)
	wb._spin(row,"Strength",amplitude,0,64,0.5,6)
	wb._spin(row,"Period / ticks",period,32,600,1,120)
	wb._spin(row,"Current",current,-32,32,0.5,0)
	row = wb._row(body)
	wb._button(row,"Apply sea conditions",apply_wave_fields)
	wb._button(row,"Restore named sea",func() -> void: change_sea(str(Config.SEAS[sea.selected].id)))
	_caption(body,"A bounded strip at the far shore pushes existing Water. Negative current opposes the boat's forward direction. Strength and current are cell-model controls, not ocean metres. Changes preserve phase and live Water; acknowledgements appear below.")
	_caption(body,"Neutral flotation uses original Water with impact spray off. Other boating starts enable physical impact spray: overlapping Water launches as native parcels and re-enters the same material ledger. Water Lab → Transport & spray exposes its bounded controls.")
	_caption(body,"Hull and propulsion · prepared physical tuning",17)
	row = wb._row(body)
	wb._picker(row,hydro_model,["Original wet-surface forces","Maritime hull and planing forces"])
	_caption(body,"Maritime forces use the actual hull dimensions, immersion and Water-relative velocity. Existing voyages retain their selected model. New maritime expeditions select the maritime model explicitly.")
	row = wb._row(body)
	wb._spin(row,"Load ×",mass,0.25,2.5,0.05,1)
	wb._spin(row,"Inertia ×",inertia,0.25,3,0.05,1)
	wb._spin(row,"Flotation ×",flotation,0.1,4,0.05,1)
	row = wb._row(body)
	wb._spin(row,"Water drag ×",drag,0,4,0.05,1)
	wb._spin(row,"Entry resistance ×",slam,0,4,0.05,1)
	row = wb._row(body)
	wb._spin(row,"Heave calm (s)",heave_calm,0,1,0.05,0)
	wb._spin(row,"Pitch calm (s)",pitch_calm,0,1,0.05,0)
	wb._spin(row,"Bow rise ×",bow_rise,0,4,0.05,1)
	heave_calm.tooltip_text = "Reduce vertical motion relative to Water at the surface. Zero keeps the original response. Does not hold position."
	pitch_calm.tooltip_text = "Damp rocking at the surface. Higher settings also resist piloting input. Zero keeps the original response."
	bow_rise.tooltip_text = "Scale the turning effect of thrust about the hull. 1 uses the original lever arm. No added propulsion."
	row = wb._row(body)
	wb._spin(row,"Thrust ×",thrust,0,3,0.05,1)
	wb._spin(row,"Throttle response",response,0.25,10,0.05,2.4)
	wb._button(row,"Apply hull tuning",apply_hull_fields)
	_caption(body,"Hull tuning uses the existing prepared replacement: live terrain and current poses are retained, controllers restart. More load changes draft and stability. No automatic self-righting is added. The Physics Lab controls persistent ballast, trim, flood valves and bilge pumping.")
	_caption(body,"Water law comparison",17)
	_caption(body,"Use the Water law picker above when creating or restarting an experiment. Wave forcing is available for Wave Flow; other laws use their own transport. For live spray, native worker count, Wave rounds and all advanced Water settings, use Water Lab on the shared toolbar or in Commands. No solver is guaranteed to be faster on every workload.")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = _status
	outer.add_child(status)
	row = wb._row(outer)
	wb._button(row,"Pilot and close",func() -> void: pilot_boat(); close())
	wb._button(row,"Close",close)
	_caption(outer,Boat.controls()+" P: play/pause. R: reset selected. F9: Physics Lab. Water Lab: solver / tuning. Mouse: live Brush/Eraser.",12)
	_solver_restart = ConfirmationDialog.new()
	_solver_restart.hide()
	_solver_restart.title = "Restart boating comparison?"
	_solver_restart.ok_button_text = "Restart fresh scene"
	window.add_child(_solver_restart)
	_solver_restart.confirmed.connect(_restart_selected_solver)
	_solver_restart.canceled.connect(func() -> void: _solver_restart_request.clear())

func open_water_lab() -> void:
	if wb == null: return
	close()
	wb.water_lab.select_tab(0)
	wb.water_lab.open()

func _confirm_solver_restart() -> void:
	if wb == null: return
	if not wb.applied.has(Config.KEY) or wb.applied.get("actors",[]).is_empty():
		wb.refuse("Load an authored boating scene before restarting a solver comparison.")
		return
	if wb.busy() or pending():
		wb.refuse("Wait for the current owner transaction before restarting a comparison.")
		return
	if solver.selected < 0 or solver.selected >= Config.SOLVERS.size(): return
	var settings := _settings()
	settings.solver = str(Config.SOLVERS[solver.selected].id)
	var primary: Dictionary = wb.applied.actors[0]
	_solver_restart_request = {"settings":settings,"extent":Setup.extent_of(wb.applied),
		"model":StringName(str(primary.model)),"generation":int(wb.host.last_uploaded_world_generation)}
	_solver_restart.dialog_text = "Restart %s with %s at the current canvas size and primary vessel?\nThis replaces evolved Water, actor state, cargo, machinery, edits and voyage progress with a fresh authored start. Save the voyage first if you need it." % [
		Config.item(Config.SCENES,str(settings.scene)).label,Config.SOLVERS[solver.selected].label]
	_solver_restart.popup_centered()

func _restart_selected_solver() -> void:
	var request := _solver_restart_request.duplicate(true)
	_solver_restart_request.clear()
	if wb == null or request.is_empty(): return
	if wb.busy() or pending() or int(wb.host.last_uploaded_world_generation) != int(request.generation):
		wb.refuse("The World changed while confirming the comparison. Nothing was restarted.")
		return
	load_scene(str(request.settings.scene),request.settings,request.extent,request.model)

func open() -> void:
	if wb == null: return
	if OS.has_feature("web") and not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		wb.refuse("Boating requires a source-built Rapier browser runtime. Use Water Lab for native Water configuration in this evaluator.")
		return
	wb._cancel()
	if not is_instance_valid(window): _build_window()
	_sync_fields()
	WindowPolicy.open(window)

func close() -> void:
	if is_instance_valid(window): window.hide()
	if wb != null: wb.get_window().grab_focus()

func shutdown() -> void:
	set_pilot_view(false)
	persistence.shutdown()
	laboratory.shutdown()
	# The detailed Window is lazy. Its not-yet-parented controls are Nodes,
	# not reference-counted resources, and must be retired on ordinary exit.
	for node: Node in [status,scenario,solver,wave_enabled,amplitude,period,current,
			mass,inertia,flotation,heave_calm,pitch_calm,bow_rise,drag,slam,thrust,response,hydro_model,canvas,vessel,canvas_description,
			vessel_description,operation_description]:
		if is_instance_valid(node) and node.get_parent() == null: node.free()
	_pending_config.clear()
	_driver_install_pending.clear()
	_spray_target.clear()
	wb = null

func _settings() -> Dictionary:
	if wb != null and wb.applied.get(Config.KEY) is Dictionary:
		var settings: Dictionary = wb.applied[Config.KEY].duplicate(true)
		var actual := _accepted_solver(wb.host.tower_context)
		if not actual.is_empty(): settings.solver = actual
		return settings
	return Config.defaults()

func _accepted_solver(context: Dictionary) -> String:
	if wb == null or wb.busy() or wb.host.latest_snapshot == null: return ""
	var generation := int(wb.host.latest_snapshot.physics_world_generation)
	if generation != int(wb.host.last_uploaded_world_generation): return ""
	return Config.applied_solver(context,Setup.WATER,generation)

func _sync_applied_solver(actual: String) -> void:
	if actual.is_empty() or not wb.applied.get(Config.KEY) is Dictionary: return
	var changed: bool = str(wb.applied[Config.KEY].solver) != actual
	wb.applied[Config.KEY].solver = actual
	if not _driver_install_pending.is_empty(): _driver_install_pending.solver = actual
	if changed: _sync_fields()

func _first_boat() -> int:
	if wb == null: return 0
	var selected: Dictionary = wb.actor(wb.applied,wb.selected_id())
	if str(selected.get("model","")) in Boat.IDS: return int(selected.id)
	for actor: Dictionary in wb.applied.get("actors",[]):
		if str(actor.model) in Boat.IDS: return int(actor.id)
	return 0

func pilot_boat() -> bool:
	var id := _first_boat()
	if id == 0: return wb.refuse("Place Inlet Runner in this canvas or load a boating scene first.")
	if not wb.pilot_instance(id): return false
	wb.select_instance(id)
	wb._camera.select(1)
	wb.set_camera(1)
	return true

func reset_boat() -> bool:
	var id := _first_boat()
	if id == 0: return wb.refuse("No boat is installed in this canvas.")
	wb.select_instance(id)
	return wb.reset_selected()

func _policy_for(solver_id: String, base: PackedInt32Array) -> PackedInt32Array:
	var selected := Config.item(Config.SOLVERS,solver_id)
	if selected.is_empty() or wb._liquids == null or wb._liquids.bridge == null: return PackedInt32Array()
	for option: Dictionary in wb._liquids.bridge.liquid_policy_assignment_choices(base,Setup.WATER):
		if option.get("family","") == selected.family and option.get("variant","") == selected.variant and option.get("accepted",false):
			return PackedInt32Array(option.request)
	return PackedInt32Array()

func load_scene(scene_id: String = "inlet", requested: Dictionary = {}, chosen_extent: Vector2i = Vector2i.ZERO, model: StringName = &"") -> bool:
	if wb.busy(): return wb.refuse("Wait for the current owner transaction.")
	if wb._liquids == null or wb._liquids.bridge == null: return wb.refuse("Native liquid policy interface unavailable.")
	if not ClassDB.class_has_method(&"CyberNativeCellWorld",&"set_water_driver"):
		return wb.refuse("Pixelboats needs its source-matched native runtime; this build has no Water driver.")
	# Only a direct, empty Workbench launch can request the review. Existing
	# voyages and expeditions do not acquire the trial by opening the panel.
	var launch := {}
	if scene_id == "inlet" and wb.applied.is_empty() and requested.is_empty():
		launch = Inlet.launch(OS.get_cmdline_user_args(),OS.get_environment("CYBERSAND_BOAT_TRIAL") == "1")
		if launch.has("error"): return wb.refuse(str(launch.error))
		if not launch.is_empty():
			if launch.harbour: scene_id = "flotation"
			chosen_extent = Canvas.extent(Canvas.DEFAULT)
			if launch.model != &"": model = launch.model
	var settings := Config.defaults(scene_id) if requested.is_empty() else requested.duplicate(true)
	settings.scene = scene_id
	var error := Config.validate(settings)
	if not error.is_empty(): return wb.refuse(error)
	var base: PackedInt32Array = wb._liquids.bridge.default_liquid_policy() if wb.applied.is_empty() else wb.session_policy()
	var policy := _policy_for(str(settings.solver),base)
	if policy.is_empty(): return wb.refuse("The requested boating Water law is unavailable in this native runtime.")
	var candidate := Scenes.create(scene_id,policy,chosen_extent)
	if candidate.is_empty(): return wb.refuse("Unknown boating scene.")
	candidate[Config.KEY] = settings
	var checked: Dictionary = wb._liquids.bridge.validate_liquid_policy(policy)
	if not checked.get("accepted",false): return wb.refuse(str(checked.get("refusal",{})))
	candidate.rule_radius = maxi(2,int(checked.receipt.get("minimum_rule_radius",2)))
	var actor: Dictionary = candidate.actors[0]
	if model != &"":
		if model not in Boat.IDS: return wb.refuse("Unknown vessel model.")
		actor.model = str(model)
		actor.hash = Setup.ActorCatalog.definition_hash(str(model))
		actor.control = Setup.ActorCatalog.default_control(str(model))
	var trial := bool(launch.get("trial",_inlet_trial))
	var surface: bool = scene_id in Inlet.SURFACE and settings.solver == "wave"
	actor.options = Inlet.options(str(settings.feel),StringName(str(actor.model)),trial and surface)
	if scene_id in MaritimeWorlds.ROUTES:
		actor.options.hydromechanics = Maritime.hydro(StringName(str(actor.model)))
		actor.options.boat["shaft_power"] = float(Boat.vessel_parameters(StringName(str(actor.model))).thrust)*40.0
		actor.options.boat["anchor_mode"] = "physical"
		actor.options.boat["initial_breach_a"] = 0.0
		if scene_id == "coastal_trench":
			actor.options.boat.ballast = Maritime.diving_ballast(StringName(str(actor.model)),float(actor.options.mass_multiplier))
			actor.options.boat.trim = Maritime.diving_trim(StringName(str(actor.model)),float(actor.options.boat.ballast),float(actor.options.mass_multiplier))
			actor.options.boat["level_trim"] = true
			actor.options.boat["initial_tank_fill"] = 0.0
	if not _spray_owned:
		_spray_restore = wb.host.tower_context.get("water_spray",{}).get("settings",{}).duplicate(true)
		_spray_requested_restore = wb.water_spray._requested.duplicate(true)
	# Match the displayed Wave control. Apply this only to the first start.
	# Subsequent scene loads retain the user's acknowledged Water tuning.
	var stage_push: bool = not launch.is_empty() and trial and surface
	var old_push: Variant = wb.host.workbench_water_options.get(Inlet.PUSH)
	if stage_push: wb.host.workbench_water_options[Inlet.PUSH] = 0
	if not wb.apply(candidate,false,0,false,false,{},{},false):
		if stage_push:
			if old_push == null: wb.host.workbench_water_options.erase(Inlet.PUSH)
			else: wb.host.workbench_water_options[Inlet.PUSH] = old_push
		return false
	if stage_push and wb.water_spray._wave_fields.has(Inlet.PUSH):
		wb.water_spray._wave_fields[Inlet.PUSH].set_value_no_signal(0)
	if not launch.is_empty():
		_inlet_trial = trial
		_inlet_label = "Trial" if trial else "Stock"
		_preferred_canvas = Canvas.DEFAULT
		_preferred_vessel = str(actor.model)
	_launch_scene = scene_id
	_status = "Preparing %s in the shared Workbench…" % Config.item(Config.SCENES,scene_id).label
	wb.message = _status
	close()
	return true

func installed() -> void:
	laboratory.installed()
	_camera_target = Vector2.INF
	_camera_velocity = Vector2.ZERO
	navigation.configure(Setup.extent_of(wb.applied),Scenes.landmarks(str(wb.applied.get(Config.KEY,{}).get("scene","")),Setup.extent_of(wb.applied)))
	_pending_driver = 0
	_pending_config.clear()
	_pending_save = false
	_driver_install_pending.clear()
	_metrics_identity = -1
	_last_measure_usec = 0
	_last_native_tick = -1
	_steps_per_second = 0.0
	var settings: Dictionary = wb.applied.get(Config.KEY,{})
	strip.visible = not settings.is_empty() or _first_boat() > 0
	if persistence.on_installed():
		_spray_target.clear()
		_launch_scene = ""
		_installed_scene = str(settings.get("scene",""))
		_sync_fields()
		return
	if settings.is_empty():
		if is_instance_valid(window): _sync_hull_fields()
		set_pilot_view(false)
		# An answer still owed by the World before this one is owed again by this one.
		_spray_queued = false
		if _spray_owned:
			_spray_owned = false
			_spray_target = _spray_restore.duplicate(true) if not _spray_restore.is_empty() else {"enabled":false,"jet_enabled":false}
			_spray_queued = false
			wb.water_spray._requested = _spray_requested_restore.duplicate(true)
		_installed_scene = ""
		return
	_installed_scene = str(settings.scene)
	var fresh_boating := not _spray_owned or not _launch_scene.is_empty()
	if not _spray_owned and _spray_restore.is_empty():
		_spray_restore = wb.host.tower_context.get("water_spray",{}).get("settings",{}).duplicate(true)
	_spray_owned = true
	_spray_target = {"enabled":_installed_scene!="neutral_flotation","launch_scale":1.4,"threshold":0.25,"budget":96,
		"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false} if fresh_boating else wb.host.tower_context.get("water_spray",{}).get("settings",{}).duplicate(true)
	wb.water_spray._requested.merge(_spray_target,true)
	_spray_queued = false
	# installed() runs inside the existing prepared-owner commit. Queue only
	# after that transaction has released its fence, before the first Play tick.
	_driver_install_pending = settings.duplicate(true)
	_sync_fields()
	if not _launch_scene.is_empty():
		_launch_scene = ""
		set_pilot_view(true)
		wb._name.text = "pixelboats-"+_installed_scene
		pilot_boat.call_deferred()
		wb.message = "%s ready · P to play. Water Lab opens solver and tuning. F9 opens machinery and ballast. Brush / Eraser stay live." % Config.item(Config.SCENES,_installed_scene).label
		if _inlet_trial and _installed_scene in Inlet.SURFACE and settings.solver == "wave":
			wb.message += "\nTrial hull · Push by amount is a whole-World Wave setting. Adjust it in Water Lab."
		if _installed_scene in MaritimeWorlds.ROUTES:
			wb.message += "\n"+MaritimeWorlds.guidance(_installed_scene,wb.host.world_extent)
		var admitted_actor: Dictionary = wb.actor(wb.applied,_first_boat())
		print("PIXELBOATS_SCENE_READY ",JSON.stringify({"scene":_installed_scene,"boat":_first_boat(),
			"model":str(admitted_actor.get("model","")),"width":wb.host.world_extent.x,"height":wb.host.world_extent.y,
			"world_generation":int(wb.host.last_uploaded_world_generation),"paused":wb.host.paused}))

func _submit_driver(settings: Dictionary, restart: bool, save_when_accepted: bool) -> bool:
	if wb.busy() or _pending_driver > 0: return wb.refuse("Wait for the current boating configuration acknowledgement.")
	if not wb.host.simulation_worker.has_method(&"queue_water_driver"):
		return wb.refuse("This native/worker runtime does not provide the boating water driver.")
	var actual := _accepted_solver(wb.host.tower_context)
	if actual.is_empty(): return wb.refuse("Waiting for the current native Water law acknowledgement.")
	var accepted_settings := settings.duplicate(true)
	accepted_settings.solver = actual
	var request := Config.driver(accepted_settings,Setup.extent_of(wb.applied),restart)
	if request.is_empty(): return wb.refuse("Invalid bounded boating driver request.")
	var generation := int(wb.host.tower_context.get("water_driver",{}).get("world_generation",-1))
	if generation < 0: return wb.refuse("Waiting for the source-matched native Water driver readback.")
	var serial := int(wb.host.simulation_worker.queue_water_driver(request,generation))
	if serial <= 0: return wb.refuse("The native owner is busy or changing. Sea conditions were not queued.")
	_pending_driver = serial
	_pending_generation = generation
	_pending_config = accepted_settings
	_pending_save = save_when_accepted
	_status = "Sea conditions queued; waiting for native acknowledgement."
	return true

func change_sea(id: String) -> bool:
	if not wb.applied.has(Config.KEY): return wb.refuse("Load a boating scene to use its bounded wave driver.")
	var next := Config.with_sea(_settings(),id)
	if next.is_empty(): return wb.refuse("Unknown sea profile.")
	return _submit_driver(next,false,true)

func apply_wave_fields() -> bool:
	if not wb.applied.has(Config.KEY): return wb.refuse("Load a boating scene before applying sea conditions.")
	var next := _settings()
	next.enabled = wave_enabled.button_pressed
	next.amplitude = amplitude.value
	next.period_ticks = int(period.value)
	next.current = current.value
	var error := Config.validate(next)
	if not error.is_empty(): return wb.refuse(error)
	return _submit_driver(next,false,true)

func _profile_options(id: String, model: StringName = Boat.ID) -> Dictionary:
	var surface: bool = _inlet_trial and str(wb.applied.get(Config.KEY,{}).get("scene","")) in Inlet.SURFACE
	return Inlet.options(id,model,surface and _accepted_solver(wb.host.tower_context) == "wave")

func change_feel(id: String) -> bool:
	if Config.item(Config.FEELS,id).is_empty(): return wb.refuse("Unknown physical-feel profile.")
	var model := StringName(str(wb.actor(wb.applied,_first_boat()).get("model",Boat.ID)))
	var options := _profile_options(id,model)
	var applied: Dictionary = wb.actor(wb.applied,_first_boat()).get("options",{})
	for key: String in ["flotation_damping","flotation_pitch_damping"]:
		if applied.has(key): options[key] = applied[key]
	var prior: Dictionary = applied.get("hydromechanics",{})
	if prior.get("model","") == "maritime-v2":
		var chosen := prior.duplicate(true)
		chosen.drag = options.hydromechanics.drag
		chosen.slam = options.hydromechanics.slam
		options.hydromechanics = chosen
		# A feel changes its declared mass, inertia, resistance and thrust.
		# Preserve the actual equipment configuration, solid loading and finite
		# power selection; a profile is not an implicit machinery reset.
		var rig: Variant = selected_rig()
		var retained: Dictionary = wb.actor(wb.applied,_first_boat()).get("options",{}).get("boat",{}).duplicate(true)
		if rig != null: retained = rig.pixelboat_state().get("parameters",retained).duplicate(true)
		var thrust_multiplier: float = options.boat.thrust_multiplier
		options.boat.merge(retained,true)
		options.boat.thrust_multiplier = thrust_multiplier
	var prior_boat: Dictionary = applied.get("boat",{})
	if prior_boat.has("thrust_pitch"): options.boat.thrust_pitch = prior_boat.thrust_pitch
	return _apply_options(options,id)

func apply_hull_fields() -> bool:
	var id := _first_boat()
	if id == 0: return wb.refuse("Select or place a boat before tuning it.")
	if id != _hull_actor:
		_sync_hull_fields()
		_status = "Vessel changed to #%d. Review the refreshed hull settings before applying." % id
		return wb.refuse(_status)
	var options: Dictionary = wb.actor(wb.applied,id).options.duplicate(true)
	options.mass_multiplier = mass.value
	options.inertia_multiplier = inertia.value
	var model := StringName(str(wb.actor(wb.applied,id).get("model",Boat.ID)))
	var hydro: Dictionary = Maritime.hydro(model) if hydro_model.selected == 1 else Boat.hydro_defaults(model)
	hydro.density=float(Boat.hydro_defaults().density)*flotation.value
	hydro.drag=drag.value
	hydro.slam=slam.value
	options["hydromechanics"]=hydro
	var rig: Variant = selected_rig()
	options["boat"] = rig.pixelboat_state().get("parameters",options.get("boat",Boat.boat_defaults())).duplicate(true) if rig != null else options.get("boat",Boat.boat_defaults()).duplicate(true)
	options.boat.thrust_multiplier = thrust.value
	options.boat.throttle_slew = response.value
	# Keep optional fields absent for stock settings and old voyages.
	if heave_calm.value > 0.0: options.flotation_damping = heave_calm.value
	else: options.erase("flotation_damping")
	if pitch_calm.value > 0.0: options.flotation_pitch_damping = pitch_calm.value
	else: options.erase("flotation_pitch_damping")
	if not is_equal_approx(bow_rise.value,1.0): options.boat.thrust_pitch = bow_rise.value
	else: options.boat.erase("thrust_pitch")
	return _apply_options(options,str(_settings().feel))

func _apply_options(options: Dictionary, profile_id: String) -> bool:
	if not wb._editable_authored_world(): return false
	if _pending_driver > 0: return wb.refuse("Wait for the sea-condition acknowledgement before replacing the physical owner.")
	var id := _first_boat()
	if id == 0: return wb.refuse("Place a boat before applying hull tuning.")
	var next: Dictionary = wb.applied.duplicate(true)
	wb.actor(next,id).options = options
	if next.has(Config.KEY): next[Config.KEY].feel = profile_id
	if not wb.apply(next,true,0,false,not wb.host.paused,{},{},false): return false
	_status = "Preparing hull tuning; live terrain and poses retained, controller state restarts."
	wb.message = _status
	return true

func _sync_fields() -> void:
	var settings := _settings()
	for pair: Array in [[sea,Config.SEAS,settings.sea],[feel,Config.FEELS,settings.feel],
			[scenario,Config.SCENES,settings.scene],[solver,Config.SOLVERS,settings.solver]]:
		var picker: OptionButton = pair[0]
		for index: int in pair[1].size():
			if index < picker.item_count and str(pair[1][index].id) == str(pair[2]): picker.select(index)
	if not is_instance_valid(window): return
	wave_enabled.set_pressed_no_signal(bool(settings.enabled))
	amplitude.set_value_no_signal(float(settings.amplitude))
	period.set_value_no_signal(float(settings.period_ticks))
	current.set_value_no_signal(float(settings.current))
	_sync_hull_fields()
	_update_operation_description()

func _sync_hull_fields() -> void:
	var id := _first_boat()
	_hull_actor = id
	window.title = "CyberSand / Pixelboats — World and vessel" + (" #%d" % id if id > 0 else "")
	var options: Dictionary = wb.actor(wb.applied,id).get("options",Setup.DEFAULT_OPTIONS)
	var hydro: Dictionary = options.get("hydromechanics",Boat.hydro_defaults())
	var engine: Dictionary = options.get("boat",Boat.boat_defaults())
	hydro_model.select(1 if hydro.get("model","") == "maritime-v2" else 0)
	mass.set_value_no_signal(float(options.mass_multiplier))
	inertia.set_value_no_signal(float(options.inertia_multiplier))
	flotation.set_value_no_signal(float(hydro.density)/float(Boat.hydro_defaults().density))
	heave_calm.set_value_no_signal(float(options.get("flotation_damping",0.0)))
	pitch_calm.set_value_no_signal(float(options.get("flotation_pitch_damping",0.0)))
	bow_rise.set_value_no_signal(float(engine.get("thrust_pitch",1.0)))
	drag.set_value_no_signal(float(hydro.drag))
	slam.set_value_no_signal(float(hydro.slam))
	thrust.set_value_no_signal(float(engine.thrust_multiplier))
	response.set_value_no_signal(float(engine.throttle_slew))

func pending() -> bool:
	return _pending_driver > 0 or not _driver_install_pending.is_empty() or not _spray_target.is_empty() or persistence.busy() or not persistence.restoring.is_empty()

## Hands the former spray to the World and reads its answer. Only a World being replaced holds this
## up: drawing may go on without a pause for as long as its author likes.
func settle() -> void:
	if _spray_target.is_empty() or wb == null or wb.applied.is_empty() or wb._pending_request_serial != 0 \
			or not wb.host.pending_microscenario_apply.is_empty() or wb.host.simulation_worker.has_failed(): return
	if not _spray_queued:
		_spray_queued = wb.host.simulation_worker.queue_water_spray(_spray_target)
		return
	if wb.host.latest_snapshot == null or int(wb.host.latest_snapshot.physics_world_generation) != int(wb.host.last_uploaded_world_generation): return
	var sprayed: Dictionary = wb.host.tower_context.get("water_spray",{})
	var actual: Dictionary = sprayed.get("settings",{})
	if _spray_target.keys().all(func(key: String) -> bool: return actual.has(key) and actual[key] == _spray_target[key]):
		_spray_target.clear()
	elif not str(sprayed.get("receipt",{}).get("refusal","")).is_empty():
		_status = "Physical spray refused: "+str(sprayed.receipt.refusal)
		_spray_target.clear()

func refresh(context: Dictionary) -> void:
	if wb == null or wb.applied.is_empty(): return
	var actual_solver := _accepted_solver(context)
	_sync_applied_solver(actual_solver)
	persistence.poll()
	var available: bool = wb.applied.has(Config.KEY) or _first_boat()>0
	var enabled: bool = available and wb.workspace_layout.show_instruments()
	strip.visible = enabled and wb.workspace_layout.group_visible("boats")
	metrics.visible = enabled and wb.workspace_layout.group_visible("instruments")
	navigation.visible = enabled and wb.workspace_layout.group_visible("navigation")
	gauges.visible = navigation.visible or metrics.visible
	var driver: Dictionary = context.get("water_driver",{})
	var receipt: Dictionary = driver.get("receipt",{})
	settle()
	if not _driver_install_pending.is_empty() and not wb.busy() and not actual_solver.is_empty():
		var to_install := _driver_install_pending.duplicate(true)
		if _submit_driver(to_install,true,false): _driver_install_pending.clear()
	if _pending_driver > 0 and int(receipt.get("request_id",-1)) == _pending_driver:
		var matched := int(receipt.get("world_generation",-2)) == _pending_generation
		if matched and bool(receipt.get("accepted",false)):
			if not actual_solver.is_empty(): _pending_config.solver = actual_solver
			if _pending_save: wb.applied[Config.KEY] = _pending_config.duplicate(true)
			_status = "%s applied · %s. Driver phase follows native ticks." % [Config.item(Config.SEAS,str(_pending_config.sea)).label,
				"forcing on" if _pending_config.enabled and _pending_config.solver == "wave" else "forcing off"]
		else:
			_status = "Sea conditions refused; previous authored settings retained. "+str(receipt.get("reason",receipt.get("refusal","Owner identity changed.")))
		_pending_driver = 0
		_pending_config.clear()
		_pending_save = false
		_sync_fields()
	if is_instance_valid(window):
		# This non-modal panel can stay open while inspecting another hull.
		# Vessel selection must not discard a draft of the shared sea settings.
		if window.visible and _hull_actor != _first_boat(): _sync_hull_fields()
		status.text = _status
	if available: laboratory.refresh(context)
	if not gauges.visible: return
	var now := Time.get_ticks_usec()
	var tick := int(wb.host.latest_snapshot.tick_index) if wb.host.latest_snapshot != null else -1
	var generation := int(driver.get("world_generation",wb.host.last_uploaded_world_generation))
	if _metrics_identity != generation:
		_metrics_identity = generation
		_last_measure_usec = now
		_last_native_tick = tick
	if now-_last_measure_usec >= 750000:
		_steps_per_second = maxf(0.0,float(tick-_last_native_tick)*1000000.0/float(now-_last_measure_usec))
		_last_measure_usec = now
		_last_native_tick = tick
	var vessel_id := _first_boat()
	var piloting: bool = vessel_id > 0 and wb.pilot_id() == vessel_id
	var mode := "Paused" if wb.host.paused else "Vessel #%d" % vessel_id
	var state: Dictionary = wb.body_state(vessel_id)
	if state.get("position") is Vector2: navigation.present(state.position)
	var velocity: Vector2 = state.get("linear_velocity",Vector2.ZERO)
	var angle := float(state.get("rotation",0.0))
	metrics.text = "%s · %.1f cells/s · pitch %+.0f° · sim %.1f steps/s · render %.0f fps" % [
		"W/S thrust · A/D pitch · T tow · Z/Y winch · F9 machinery" if piloting and not wb.host.paused else mode,
		velocity.x,rad_to_deg(wrapf(angle,-PI,PI)),0.0 if wb.host.paused else _steps_per_second,Engine.get_frames_per_second()]
	if not _inlet_label.is_empty() and _installed_scene in Inlet.SURFACE and actual_solver == "wave":
		metrics.text = _inlet_label + " start · " + metrics.text
	var water: Dictionary = context.get("wave_flow",{})
	metrics.text += " · Water %s · pool %d" % [wb._water_identity(context),int(water.get("workers_requested",0))]
	if bool(water.get("enabled",false)): metrics.text += " · %d rounds/tick" % int(water.get("substeps",1))
	var rig: Variant = selected_rig()
	if rig != null:
		var mechanics: Dictionary = rig.pixelboat_state()
		var flood: Dictionary = mechanics.get("flood_settings",{})
		var action: Dictionary = rig._boat_state
		if absf(float(action.get("throttle",0.0)))>0.2 and float(action.get("wetness",0.0))<0.05:
			metrics.text += " · Propeller has no Water contact"
		var weight_name := "Pump + Unweight neutral" if bool(action.get("pump",false)) and bool(action.get("unweight",false)) else "Pump" if bool(action.get("pump",false)) else "Unweight" if bool(action.get("unweight",false)) else "Weight"
		metrics.text += "\n%s %.2f×%s · Anchor %s · Drogue %s · Ballast %.1f · Trim %+.2f · Payload %d · Water %.2f · Bilge %s" % [
			weight_name,float(mechanics.get("gravity_multiplier",1.0))," · Brace" if bool(action.get("brace",false)) else "",
			str(mechanics.get("anchor_state","stowed")),str(mechanics.get("drogue_state","stowed")),
			float(mechanics.get("ballast",0)),float(mechanics.get("trim",0)),int(mechanics.get("payload_count",0)),
			float(mechanics.get("water_mass",0)),"on" if bool(flood.get("bilge",false)) else "off"]
		if int(mechanics.get("cargo_target",-1))>=0:
			metrics.text+=" · Cargo winch %.0f" % float(mechanics.get("cargo_load",0.0))
		var tow: Dictionary = wb.host.physical_actor_session.pixelboat_tow_state(_first_boat())
		if not tow.is_empty(): metrics.text += " · Tow %s / %.0f load / %.0f cells" % [str(tow.get("state","released")),float(tow.get("load",0.0)),float(tow.get("length",0.0))]
		if int(flood.get("version",1)) == 2:
			metrics.text += " · Tanks %.0f%% · Breaches %.0f/%.0f%%" % [100.0*float(mechanics.get("flooding",{}).get("quantity",0))/maxf(1.0,float(mechanics.get("flooding",{}).get("capacity",1))),100.0*float(flood.get("breach_a",0.0)),100.0*float(flood.get("breach_b",0.0))]
	var full_reading := metrics.text
	var short_reading := "%.1f cells/s    Pitch %+.0f°    %s" % [velocity.x,rad_to_deg(wrapf(angle,-PI,PI)),
		"W/S thrust · A/D pitch" if piloting and not wb.host.paused else mode]
	if rig!=null:
		var live: Dictionary = rig.pixelboat_state()
		short_reading += "\nAnchor %s    Ballast %.1f    Trim %+.2f    Payload %d" % [
			str(live.get("anchor_state","stowed")),float(live.get("ballast",0)),float(live.get("trim",0)),int(live.get("payload_count",0))]
	if "Propeller has no Water contact" in full_reading:
		short_reading = short_reading.get_slice("\n",0)+"\nPropeller has no Water contact"
	metrics.text = short_reading
	metrics.tooltip_text = full_reading+"\n"+_status
	if piloting:
		metrics.tooltip_text += "\n"+MaritimeWorlds.guidance(str(_settings().scene),wb.host.world_extent)+"\nT: tow; Z/Y: reel in/pay out; H: own-cargo recovery; V: bilge. F9 opens equipment, tanks and measurements. Ctrl / Space retain the optional gravity experiments; real Water ballast is controlled in the Flooding tab. Native tick rate is independent of rendering."

func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load("user://pixelboats-preferences.cfg") != OK: return
	var preferred := str(config.get_value("world","canvas",Canvas.DEFAULT))
	if Canvas.extent(preferred) != Vector2i.ZERO: _preferred_canvas = preferred
	var model := str(config.get_value("vessel","model",Boat.ID))
	if model in Boat.IDS: _preferred_vessel = model

func _save_preferences() -> void:
	var config := ConfigFile.new()
	config.set_value("world","canvas",_preferred_canvas)
	config.set_value("vessel","model",_preferred_vessel)
	var error := config.save("user://pixelboats-preferences.cfg")
	if error != OK: _status = "World selection is active; preferences could not be saved."

func _select_canvas(index: int) -> void:
	if index < 0 or index >= Canvas.PRESETS.size(): return
	if str(Canvas.PRESETS[index].id) == Canvas.PRINCIPAL:
		for scene_index: int in Config.SCENES.size():
			if str(Config.SCENES[scene_index].id) == "long_coast": scenario.select(scene_index)
	_update_canvas_description()

func _select_environment(index: int) -> void:
	if index < 0 or index >= Config.SCENES.size() or canvas.item_count == 0: return
	if str(Config.SCENES[index].id) == "long_coast":
		for canvas_index: int in Canvas.PRESETS.size():
			if str(Canvas.PRESETS[canvas_index].id) == Canvas.PRINCIPAL: canvas.select(canvas_index)
	elif str(Config.SCENES[index].id) == "neutral_flotation":
		for canvas_index: int in Canvas.PRESETS.size():
			if str(Canvas.PRESETS[canvas_index].id) == "compact": canvas.select(canvas_index)
		for solver_index: int in Config.SOLVERS.size():
			if str(Config.SOLVERS[solver_index].id) == "current": solver.select(solver_index)
	_update_canvas_description()

func _update_canvas_description() -> void:
	if canvas.selected < 0 or canvas.selected >= Canvas.PRESETS.size(): return
	var selected: Dictionary = Canvas.PRESETS[canvas.selected]
	var details := Canvas.describe(selected.extent)
	canvas_description.text = "Height × width: %s · %s · %s workload\n%d cellular positions; one RGBA8 plane %.1f MiB. Native simulation and save storage require additional memory. Active regions evolve outside the camera." % [
		details.label,selected.role,selected.workload,details.cell_count,float(details.rgba8_bytes)/1048576.0]
	_update_operation_description()

func _update_operation_description() -> void:
	if vessel.selected < 0 or vessel.selected >= Boat.IDS.size(): return
	var model: StringName = Boat.IDS[vessel.selected]
	var definition := Boat.definition(model)
	vessel_description.text = "%s — %s" % [definition.name,Maritime.role(model)]
	if scenario.selected < 0 or scenario.selected >= Config.SCENES.size() or canvas.selected < 0 or canvas.selected >= Canvas.PRESETS.size(): return
	var scene: Dictionary = Config.SCENES[scenario.selected]
	var extent: Vector2i = Canvas.PRESETS[canvas.selected].extent
	operation_description.text = str(scene.help)
	if str(scene.id) in MaritimeWorlds.ROUTES:
		operation_description.text += "\n"+MaritimeWorlds.guidance(str(scene.id),extent)

func open_lab() -> void:
	if OS.has_feature("web") and not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		if wb != null: wb.refuse("The boating laboratory requires a source-built Rapier browser runtime. Native Water controls remain available in Water Lab.")
		return
	close()
	laboratory.open()

func set_pilot_view(enabled: bool) -> void:
	if is_instance_valid(wb): wb.set_boating_view(enabled)

func show_pilot_view(enabled: bool) -> void:
	_pilot_view = enabled
	if is_instance_valid(_view_button): _view_button.text = "Authoring tools" if enabled else "Boating view"

func selected_rig() -> Variant:
	if wb == null or wb.host == null or wb.host.physical_actor_session == null: return null
	var session: Variant = wb.host.physical_actor_session
	var slot := int(session.slot_for_instance(_first_boat()))
	if slot < 0 or slot >= session._rigs.size(): return null
	return session._rigs[slot]

func experimental_action() -> Dictionary:
	return laboratory.experimental_action()

func follow_camera(presentation: Dictionary, delta: float) -> bool:
	if wb == null or wb.selected_id() != _first_boat() or _first_boat() <= 0: return false
	if int(presentation.get("follow_instance_id",-1)) != wb.selected_id(): return false
	var target: Vector2 = presentation.get("follow_target",Vector2.INF)
	if not target.is_finite(): return false
	var dt := clampf(delta,0.0001,0.1)
	var first := not _camera_target.is_finite() or target.distance_to(_camera_target) > 180.0
	if first:
		_camera_velocity = Vector2.ZERO
	else:
		_camera_velocity = _camera_velocity.lerp((target-_camera_target)/dt,1.0-exp(-3.0*dt))
	_camera_target = target
	var look_ahead := Vector2(clampf(_camera_velocity.x*0.65,-90.0,90.0),clampf(_camera_velocity.y*0.15,-24.0,24.0))
	var desired := target+look_ahead-Vector2(wb.host.current_view_size)*0.5
	var origin: Vector2 = wb.host.camera_origin
	if first: origin = desired
	elif origin.distance_to(desired) > 0.3: origin = origin.lerp(desired,1.0-exp(-5.0*dt))
	wb._set_view(origin,wb.host.current_view_size)
	return true
