extends VBoxContainer

const FlightWorkbench = preload("res://scripts/pixelflyers/workbench_flight.gd")
var pixel_flight = FlightWorkbench.new()
var _flight_status := Label.new()
# One shelf, one optional compact view. Only Flight captures painting.
enum ActivityView { EDIT, BOAT, FLIGHT }
var _activity_view := ActivityView.EDIT
var _shelf_was_collapsed := false
var _flight_view: bool:
	get: return _activity_view == ActivityView.FLIGHT
var _flight_lab_button: Button
var _flight_view_button: Button
var _flight_reset_button: Button
var _flight_burst_button: Button

const Setup = preload("res://scripts/workbench_setup.gd")
const LegacyPixelboats = preload("res://scripts/pixelboats_legacy_import.gd")
const WaterComparisonScenes = preload("res://scripts/workbench_water_comparison_scenes.gd")
const GeneratedMaps = preload("res://scripts/workbench_generated_map.gd")
const MaterialBaseline = preload("res://scripts/workbench_material_baseline.gd")
const MaterialHelp = preload("res://scripts/material_renaissance_help.gd")
const PaintEditor = preload("res://scripts/workbench_paint_editor_controller.gd")
const WorkbenchBridge = preload("res://scripts/workbench_physics_bridge.gd")

const StrataDocument = preload("res://scripts/depth/workbench_layer_document.gd")
const StrataController = preload("res://scripts/depth/workbench_strata_controller.gd")
const Fleet = Setup.Fleet
const ActorCatalog = Setup.ActorCatalog
const ActorInteraction = preload("res://scripts/workbench_actor_interaction.gd")
const AmbientAuthoring = preload("res://scripts/ambient/ambient_authoring.gd")
const RESPONSE_LABELS := ["LA-SA · selective arrivals","LA · all events","LA · events off","RFT · fixed 20"]
const PaintContext = preload("res://scripts/workbench_paint_context.gd")
const ZOOMS := [Vector2i(240,135),Vector2i(480,270),Vector2i(960,540)]
const TOOL_NAMES := ["Paint","Place body","Select body","Move selected","Place source","Grab physical part","Place / rotate (paused)"]
var actor_interaction: RefCounted
var input_policy: Node
var camera_navigation: Node
var actions: Node
var _pending_sandbox_demo := ""
var _pending_track_course := ""

var _generated_dialog := preload("res://scripts/workbench_generator_dialog.gd").new()
var _materials_lab_window: Window
var _materials_lab_panel: Control
var material_audition: RefCounted
var batch_lab: Window
var architecture_lab: Window
# These copied bytes are only a reconstructible authored starting baseline.
# The sole live World remains owned by the existing native simulation worker.
var _generated_active: Dictionary = {}
var _pending_generated: Dictionary = {}
var _pending_generator_install := ""
var _generated_save_name := ""
var _places_save_path := ""
var _pending_places_save_path := ""
var _pending_retain_generated := false
var _pending_water_comparison := ""
var _pending_material_demo := ""
var _pending_staged_liquid_selection: Dictionary = {}
const FoundryMeters = preload("res://scripts/workbench_foundry_meters.gd")
var _foundry_meters: Control
var _material_baseline: Dictionary = {}
var _pending_material_baseline: Dictionary = {}
var _flatten_request: Dictionary = {}
var _flatten_status: Dictionary = {"status":"idle"}
var _flatten_button: Button
var _flatten_confirmation := ConfirmationDialog.new()
var art_batches: Window
var engine_lab: Window
# A small session association is read once without constructing Art or opening
# any traffic archive. It binds native completions through profile outages.
var _art_history_session: Dictionary = {}
var art_history_persistence: Dictionary = {}
var host: Control
var applied: Dictionary = {}
var pilot_slot := -1
var _pilot_instance_id := 0
var _pending_pilot_id := -1
var _legacy_start_id := 0
var _pilot_returns: Dictionary = {}
var _roster_models: Array[String] = []
var _pilot_by_instance := "--pilot-by-instance" in OS.get_cmdline_user_args() or "--workbench" in OS.get_cmdline_user_args()

var _model_ids: Array[String] = []
var _actor_panel: Window
var _actor_configuration_button: Button
var _ambient_profile_editor: Window
var _ambient_overlay: Control
var _ambient_overlay_id := 0
var _pending_ambient_example := ""
var _pending_actor_workshop := false
var fire_enabled := false
var step_requested := false
var step_serial := 0
var step_pending := false
var _native_step_admission: Dictionary = {}
var message := ""
var _tool := OptionButton.new()
var _model := OptionButton.new()
var _roster := OptionButton.new()
var _actor_action: String = ""
var _liquid_action := false
var _pending_request_serial := 0
var _test_replacement_serial := 0
var presenting := false # A map is installed or on its way, and not yet named and framed.
# A committed but unadopted World cannot be edited through the retained
# document. Only fresh construction, never a retained patch, clears this.
var adoption_hold := ""
var holds: HBoxContainer
# Presentation receipt only: do not announce a loaded start until its existing
# owner transaction acknowledges. Failure clears this alongside that request.
var _authored_load_notice_serial := 0
var _instances := OptionButton.new()
var _material := OptionButton.new()
var _response := OptionButton.new()
var _camera := OptionButton.new()
var simulation_scope := preload("res://scripts/workbench_simulation_scope.gd").new()

var _applied_camera_mode := 0
var _focus_pending: bool = false
var _brush := SpinBox.new()
var _fire := CheckButton.new()
var _material_options := MenuButton.new()
var _material_options_pending_sequence: int = 0
var _material_options_startup_checked: bool = false
var _stream := CheckButton.new()
var _fields := {}
var _position := []
var _extent := []
var _details := VBoxContainer.new()
# Details scrolls inside a capped height so the toolbar rows above it never
# leave the top of the window (the toolbar grew with the equipment rows).
var _details_scroll := ScrollContainer.new()
const DETAILS_MAX_HEIGHT := 300
var _liquids: CyberLiquidComparisonPanel
var _detail_label := Label.new()
var _name := LineEdit.new()
var _status := Label.new()
# Always visible in ordinary, vehicle and ocean Workbench sessions. Reads the
# same immutable snapshot/Engine counters as the existing HUD and Engine Lab.
var _performance := Label.new()
var _performance_generation := -1
var _performance_backend := ""
var _performance_tick := -1
var _performance_started_usec := 0
var _performance_tick_hz := -1.0
var _performance_was_stopped := true
var _last_cell := Vector2i(-1,-1)
var _drag_button := 0
var _pan := false
var _stream_was_active := false
var _saved_view := {}
var _reload_rollback := {}
var _requested_response: String = "LA-SELECTIVE"
var _zoom := 1
var _last_status_ms := -1000
var _runtime_label := ""
var _processor_label := ""
var workspace_layout: Node
var scene_composer: RefCounted
var _start_in_drive := "--drive" in OS.get_cmdline_user_args()
var _start_in_patterns := "--patterns" in OS.get_cmdline_user_args()
var _start_in_worldsmith := "--worldsmith" in OS.get_cmdline_user_args()
var _start_in_paint := "--paint-desk" in OS.get_cmdline_user_args()
var _default_desk := false
var _start_in_playbook := "--playbook" in OS.get_cmdline_user_args()

var _start_in_scene := "--compose" in OS.get_cmdline_user_args() or _start_in_drive

var goal: Control
var wideworld: Node
var districts: Node
var fieldwork: Control

var frontier: Node
var places: ConfirmationDialog
var test_play: Node
var run_desk: Control
var navigator: Control
var patterns: Control
var worldsmith: Control
# Which authored document this is, for whatever is kept beside it. It lasts through edits, Undo,
# Save under any name, Flatten, Restore start and Breakable. Every other start is another document,
# and so is the same file opened again: nothing in a file says it is the one that was open.
var document_id := ""
var _same_document_serial := 0
var _carried_versions := {}

var layouts: Node


var study := preload("res://scripts/workbench_material_study.gd").new()

const Aviary = preload("res://scripts/depth/workbench_aviary.gd")
const ExemplarMaps = preload("res://scripts/workbench_exemplar_maps.gd")
const GenPlaces = preload("res://scripts/gen_places.gd")



var yard: Node
var playbook: Window
var helm: Control
var deckwalker: Control
var cableworks: Control
var route: Control
var demolition: Control
var theatre: Control
var breakable: Control
var foreground: Control



# WCX/BW-001 experimental Water spray controls (separate owner script).
var water_lab := preload("res://scripts/workbench_water_lab.gd").new()
var water_character := preload("res://scripts/workbench_water_character.gd").new()
var water_spray := preload("res://scripts/workbench_water_spray_panel.gd").new()
var pixelboats := preload("res://scripts/pixelboats_panel.gd").new()
var paint_editor: Control
var reciprocal_panel: Control
# Created only by the explicit Strata action or a layered document load. The
# ordinary startup keeps its existing World, presentation and publication path.
var strata: Node
var light_rig: Node
var lighting: PopupPanel
var clearance: Control                       # made the first time it is asked for
var display: PopupPanel
# A launcher receipt is emitted only after the existing worker acknowledges the
# first ordinary canvas. Argument recognition alone is not successful startup.
var _launch_admission_emitted := false
# IN-TOOLS #361 valve / drain / nozzle controls (separate owner script).
var equipment := preload("res://scripts/workbench_liquid_equipment_panel.gd").new()

func open_reciprocal() -> void:
	_cancel()
	if reciprocal_panel == null:
		reciprocal_panel = load("res://scripts/workbench_reciprocal_panel.gd").new()
		add_child(reciprocal_panel)
		move_child(reciprocal_panel,mini(4,get_child_count()-1))
		reciprocal_panel.mount(self)
	reciprocal_panel.open_panel()

func open_materials_lab() -> void:
	_cancel()
	if not is_instance_valid(_materials_lab_window):
		_materials_lab_window = Window.new()
		_materials_lab_window.hide()
		_materials_lab_window.title = "CyberSand / Materials Lab"
		_materials_lab_window.transient = true
		# Separate rendering keeps secondary UI in the existing rendering
		# context. The shared policy compensates the game's canvas scaling.
		preload("res://scripts/workbench_lab_window_policy.gd").configure(
			_materials_lab_window,get_window(),Vector2i(1520,900),Vector2i(1000,650))
		_materials_lab_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		_materials_lab_window.handle_input_locally = true
		add_child(_materials_lab_window)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side: String in ["left","right","top","bottom"]:
			margin.add_theme_constant_override("margin_" + side,10)
		_materials_lab_window.add_child(margin)
		var panel: Control = load("res://scripts/material_lab_panel.gd").new()
		if material_audition == null:
			material_audition = load("res://scripts/material_audition_controller.gd").new()
			material_audition.bind(self)
		panel.bind_current_scene(material_audition)
		_materials_lab_panel = panel
		panel.name = "MaterialsLabPanel"
		margin.add_child(panel)
		if preload("res://scripts/workbench_lab_window_policy.gd").uses_separate_rendering():
			# These pickers are constructed with the panel; catalogue/candidate
			# refreshes repopulate them without replacing their popup resources.
			for picker: OptionButton in panel.find_children("*","OptionButton",true,false):
				preload("res://scripts/workbench_lab_window_policy.gd").configure_popup_font(picker.get_popup())
			# FileDialog also embeds in the game root, rather than in the Lab's
			# compensated viewport. Give that existing picker the same pixel scale.
			var parent_scale: Vector2 = get_window().get_stretch_transform().get_scale()
			var available: Vector2 = get_window().get_visible_rect().size * minf(parent_scale.x,parent_scale.y)
			preload("res://scripts/workbench_lab_window_policy.gd").configure(panel._file,get_window(),
				Vector2i(available * 0.7),panel._file.min_size.max(panel._file.get_contents_minimum_size()))
			panel._file.about_to_popup.connect(func() -> void:
				preload("res://scripts/workbench_lab_window_policy.gd").fit_embedded(panel._file))
		panel.close_requested.connect(_materials_lab_window.hide)
		_materials_lab_window.close_requested.connect(_materials_lab_window.hide)
	_materials_lab_panel.set_policy_readback(host.tower_context.get("liquid_solver_policy",{}),"Workbench owner snapshot at opening; reopen to refresh")
	if _materials_lab_window.force_native: _materials_lab_window.current_screen = get_window().current_screen
	if _materials_lab_window.force_native:
		_materials_lab_window.popup_centered_clamped(Vector2i(1520,900),0.95)
	else:
		if not preload("res://scripts/workbench_lab_window_policy.gd").open(_materials_lab_window):
			refuse("Materials Lab needs a 1000×650 client plus its title bar inside the game window.")
			return
	if _materials_lab_window.force_native:
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(get_window().current_screen)
		if not _fit_materials_lab_native(usable,Vector2i(1520,900)):
			_materials_lab_window.hide()
			refuse("Materials Lab needs its 1000×650 client plus window borders inside the desktop work area (%d×%d)." % [usable.size.x,usable.size.y])

func _fit_materials_lab_native(usable: Rect2i, requested: Vector2i) -> bool:
	# Godot's centered-clamped popup uses the full monitor. Native decorations
	# can only be measured after showing; fit their outer rectangle to work area.
	var popup: Window = _materials_lab_window
	var before := {"client_position":popup.position,"client_size":popup.size,
		"outer_position":popup.get_position_with_decorations(),"outer_size":popup.get_size_with_decorations()}
	var chrome: Vector2i = popup.get_size_with_decorations() - popup.size
	var available: Vector2i = usable.size - chrome
	var receipt := {"requested_client_size":requested,"usable_position":usable.position,"usable_size":usable.size,
		"minimum_client_size":popup.min_size,"chrome":chrome,"before":before,"admitted":false}
	popup.set_meta("materials_lab_placement",receipt)
	if available.x < popup.min_size.x or available.y < popup.min_size.y: return false
	popup.size = requested.min(available).max(popup.min_size)
	var offset: Vector2i = popup.position - popup.get_position_with_decorations()
	popup.position = usable.position + (usable.size - popup.get_size_with_decorations()) / 2 + offset
	receipt["after"] = {"client_position":popup.position,"client_size":popup.size,
		"outer_position":popup.get_position_with_decorations(),"outer_size":popup.get_size_with_decorations()}
	receipt.admitted = usable.encloses(Rect2i(popup.position,popup.size)) and usable.encloses(
		Rect2i(popup.get_position_with_decorations(),popup.get_size_with_decorations()))
	popup.set_meta("materials_lab_placement",receipt)
	return receipt.admitted

func _row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",4)
	row.add_theme_constant_override("v_separation",2)
	parent.add_child(row)
	return row

func _button(row: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.text = caption
	if OS.has_feature("web"):
		if caption in ["Structures / Mechanics…","Reciprocal assembly…"]:
			button.disabled = true
			button.tooltip_text = "This tool requires the desktop owner or external executable. It is unavailable in this browser evaluator."
		elif not CyberWebCapabilities.physics().ok and caption in ["Boating…","Configuration…","Place at X/Y","Replace with model","Save reset spawn","Use body position","Move to X/Y"]:
			button.disabled = true
			button.tooltip_text = "Actor and vehicle physics require a source-built Rapier browser runtime; this evaluator supports native cellular simulation."
	button.pressed.connect(func() -> void:
		_commit_field(button.get_viewport())
		action.call())
	row.add_child(button)
	return button

func _label(row: Control, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	row.add_child(label)

func _picker(row: Control, picker: OptionButton, names: Array, action: Callable = Callable()) -> void:
	picker.focus_mode = Control.FOCUS_ALL
	if picker in [_model,_roster,_instances]:
		picker.fit_to_longest_item = false
		picker.clip_text = true
		picker.custom_minimum_size.x = 190
		picker.get_popup().max_size = Vector2i(800,500)
	for caption: String in names:
		picker.add_item(caption)
	if action.is_valid(): picker.item_selected.connect(action)
	row.add_child(picker)

func _spin(row: Control, caption: String, field: SpinBox, low: float, high: float, step: float, value: float) -> SpinBox:
	_label(row,caption)
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = value
	field.custom_minimum_size.x = 78
	field.get_line_edit().focus_entered.connect(_cancel)
	row.add_child(field)
	return field

func setup(controller: Control, recovery: Dictionary = {}, recovery_sources: Dictionary = {}) -> void:
	host = controller
	if host.get_tree().has_meta("workbench_welcome"):
		host.get_tree().remove_meta("workbench_welcome")
		_start_in_playbook = recovery.is_empty()
		_default_desk = true
	# The feature launcher can enter the ordinary Workbench without flags.
	# Keep the standalone boat and flight entry points on their own defaults.
	if not host.get_tree().has_meta("cybersand_pixelboats_start") and not host.get_tree().has_meta("pixelflyers_requested"):
		_pilot_by_instance = true
	pixel_flight.mount(self)
	# No previous Art conversation or profile session is read at game startup.
	_art_history_session = {"state":"no_session","source":"","error":""}
	host.tower_panel.refresh(false,0,{})
	var layout: Control = host.get_node("Layout")
	for child: Control in layout.get_children():
		if child != host.world_view: child.hide()
	layout.add_child(self)
	layout.move_child(self,0)
	input_policy = preload("res://scripts/workbench_input_policy.gd").new()
	add_child(input_policy)
	input_policy.mount(self)
	camera_navigation = preload("res://scripts/workbench_camera_navigation.gd").new()
	add_child(camera_navigation)
	camera_navigation.mount(self)
	host.world_view.custom_minimum_size = Vector2(0,180)
	host.world_view.mouse_filter = Control.MOUSE_FILTER_STOP
	host.world_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.world_view.gui_input.connect(_world_input)
	var compact := Theme.new()
	compact.default_font_size = 13
	theme = compact
	var row := _row(self)
	_label(row,"Pilot")
	_picker(row,_roster,["Choose flyer…"],_roster_changed)
	_fill_roster()
	_button(row,"Play / Pause [P]",toggle_pause)
	_button(row,"Step [.]",step_once)
	_flight_reset_button = _button(row,"Reset selected [R]",reset_selected)
	_button(row,"Restore start",restore_start)
	_button(row,"New blank",new_canvas)
	_button(row,"New from generator…",func() -> void: _generated_dialog.open_new())
	_button(row,"GEN Places…",open_places)
	_button(row,"Reciprocal assembly…",open_reciprocal)
	_button(row,"Materials Lab…",open_materials_lab)
	_button(row,"Structures / Mechanics…",func() -> void: host.open_workbench_mechanics())
	_button(row,"Destruction Workshop (Experimental)…",func() -> void: workspace_layout.request_launcher_exit("destruction_workshop"))
	_button(row,"Strata Theatre…",open_strata)
	_button(row,"Water Lab…",func() -> void:
		if pixelboats._pilot_view: pixelboats.open_water_lab()
		else: water_lab.open())
	_button(row,"Boating…",pixelboats.open)
	_flight_lab_button = _button(row,"Flight & Wind Lab…",pixel_flight.open)
	_flight_view_button = _button(row,"Flight view",func() -> void: set_flight_view(not _flight_view))
	engine_lab = preload("res://scripts/workbench_engine_lab.gd").new()
	engine_lab.name = "EngineLab"
	# Window nodes default visible. Keep it hidden *before* entering
	# the scene tree so mount() may select force_native without Godot refusal.
	engine_lab.hide()
	add_child(engine_lab)
	engine_lab.mount(host,self)
	_button(row,"Engine Lab…",func() -> void: engine_lab.open())
	_picker(row,_camera,["Free camera","Follow selected","Overview"],func(i: int) -> void: set_camera(i))
	_button(row,"−",func() -> void: zoom_by(1))
	_button(row,"+",func() -> void: zoom_by(-1))
	_button(row,"Display…",func() -> void: display.open()).tooltip_text = "Fullscreen, resolution, cell size and lighting. Alt+Enter toggles fullscreen."
	_actor_configuration_button = _button(row,"Configuration…",open_actor_composition)
	_button(row,"Art batches",open_art_batches)
	_button(row,"Batch Lab…",open_batch_lab)
	_button(row,"Architecture…",open_architecture_lab)
	_button(row,"Details",func() -> void: _details.visible = not _details.visible)
	var navigation := get_node("/root/FeatureNavigation")
	navigation.navigation_failed.connect(refuse)
	row = _row(self)
	_picker(row,_tool,TOOL_NAMES)
	_tool.item_selected.connect(func(_index: int) -> void: _cancel())
	var names: Array = []
	_model_ids = _compact_model_ids()
	for id: String in _model_ids: names.append(ActorCatalog.entry(id).get("name",id))
	_label(row,"Place model")
	_picker(row,_model,names)
	_model.tooltip_text = "Model for Place at X/Y, cursor placement, and Replace selected. Use Pilot to switch immediately."
	_button(row,"Place at X/Y",func() -> void: place(model_choice(),entered_position()))
	_label(row,"Instance")
	_picker(row,_instances,[],func(i: int) -> void:
		# OptionButton changes before the owner can refuse a pending request.
		# Keep its displayed choice bound to the admitted actor selection.
		if not select_instance(_instances.get_item_id(i)):
			_instances.select(_instances.get_item_index(selected_id())))
	_button(row,"Focus",func() -> void: camera_navigation.focus_inspected())
	_button(row,"Replace with model",replace_selected)
	_button(row,"Remove",remove_selected)
	_picker(row,_material,Setup.MATERIAL_NAMES,func(i: int) -> void:
		if paint_editor != null:
			var id: int = _material.get_item_id(i)
			paint_editor.select_material(id)
			if not applied.is_empty() and id in Setup.MATERIALS: applied.material = id
		elif not applied.is_empty(): applied.material = Setup.MATERIALS[i])
	_spin(row,"Radius",_brush,2,24,1,8)
	_brush.value_changed.connect(func(value: float) -> void:
		if not applied.is_empty(): applied.brush = maxi(2,int(value)))
	_button(row,"Source at X/Y",func() -> void: place_source(Vector2i(entered_position())))
	_flight_burst_button = _button(row,"Burst [B]",burst)
	_stream.text = "Stream ≤600 ticks"
	_stream.focus_mode = Control.FOCUS_NONE
	_stream.toggled.connect(stream)
	row.add_child(_stream)
	row = _row(self)
	for axis: String in ["X","Y"]:
		_position.append(_spin(row,axis,SpinBox.new(),0,2047,0.01,200))
	_button(row,"Save reset spawn",save_spawn)
	_button(row,"Use body position",capture_spawn)
	_button(row,"Move to X/Y",move_selected)
	_picker(row,_response,RESPONSE_LABELS,func(i: int) -> void: _requested_response = Setup.RESPONSES[i])
	_button(row,"Apply settings",apply_settings)
	_button(row,"Defaults",defaults)
	_fire.text = "Thruster fire"
	_fire.focus_mode = Control.FOCUS_NONE
	_fire.toggled.connect(func(enabled: bool) -> void:
		fire_enabled = enabled
		if not applied.is_empty(): applied.fire = enabled)
	row.add_child(_fire)
	_material_options.text = "Material options"
	_material_options.focus_mode = Control.FOCUS_NONE
	_material_options.tooltip_text = "Opt-in native experiments. Checks show acknowledged state. Compact wet/profile state is not encoded by current physical saves; incompatible changes refuse."
	var material_popup := _material_options.get_popup()
	material_popup.hide_on_checkable_item_selection = false
	for item: Array in [[1,"Wet Sand / absorption"],[101,"Damp cohesion"],
			[102,"Heat drying"],[104,"Damp quench"],[108,"Mud slurry"],
			[2,"Behaviour evaluation profiles"]]:
		material_popup.add_check_item(item[1],item[0])
	material_popup.about_to_popup.connect(_refresh_material_options)
	material_popup.id_pressed.connect(_request_material_option)
	row.add_child(_material_options)
	# All Water configuration and equipment live in one bounded, scrollable window.
	# Only a single entry point remains in the Workbench toolbar.
	water_lab.build(self)
	water_spray.build(host,self,_row,entered_position,water_lab.pages)
	water_character.build(host,self,_row,water_lab.pages["character"])
	equipment.build(host,self,_row,entered_position,water_lab.pages["equipment"])
	_details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details_scroll.custom_minimum_size.y = DETAILS_MAX_HEIGHT
	_details_scroll.hide()
	add_child(_details_scroll)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_scroll.add_child(_details)
	_details.visibility_changed.connect(_details_visibility_changed)
	_details.hide()
	simulation_scope.mount(self,_row(_details))
	row = _row(_details)
	for key: String in Setup.DEFAULT_OPTIONS:
		var low := 5.0 if key == "budget" else (1.0 if key == "boost_multiplier" else (0.01 if key in ["mass_multiplier","inertia_multiplier"] else 0.0))
		var high := 80.0 if key == "budget" else (8.0 if key == "boost_multiplier" else 64.0)
		_fields[key] = _spin(row,key.replace("_multiplier"," ×").capitalize(),SpinBox.new(),low,high,1 if key == "budget" else 0.01,Setup.DEFAULT_OPTIONS[key])
	_button(row,"Reload JSON + reset",reload_definitions)
	row = _row(_details)
	for axis: String in ["New width","height"]:
		_extent.append(_spin(row,axis,SpinBox.new(),512,Setup.CanvasLimits.maximum_side(),64,512 if OS.has_feature("web") else 2048))
	_name.text = "my-canvas"
	_name.custom_minimum_size.x = 150
	_name.focus_entered.connect(_cancel)
	row.add_child(_name)
	var save_start_button := _button(row,"Save start [Ctrl+S]",save_setup)
	var load_start_button := _button(row,"Load start",load_setup)
	if OS.has_feature("web"):
		host.install_browser_pacing_control(_details)
	save_start_button.tooltip_text = water_lab.AUTHORED_WATER_SCOPE
	load_start_button.tooltip_text = water_lab.AUTHORED_WATER_SCOPE
	add_child(_generated_dialog)
	_generated_dialog.mount(self)
	paint_editor = PaintEditor.new()
	add_child(paint_editor)
	move_child(paint_editor,2)
	paint_editor.mount(self)
	actor_interaction = ActorInteraction.new()
	actor_interaction.mount(self)
	paint_editor.deferred_brush_finished.connect(func(token: int, result: Dictionary) -> void:
		if art_batches != null: art_batches.executor.manual_finished(token,result))
	paint_editor.history_action_finished.connect(func(receipt: Dictionary) -> void:
		if art_batches != null: art_batches.history_edited(receipt))
	# Native history remains available independently of Art and its session log.
	_name.reparent(paint_editor)
	_name.tooltip_text = "Name of the authored starting map; Save does not capture evolved simulation."
	save_start_button.reparent(paint_editor)
	load_start_button.reparent(paint_editor)
	var import_boat_button := _button(paint_editor,"Import Pixelboats v1 start",import_pixelboats_predecessor)
	import_boat_button.tooltip_text = "Explicitly import an exact PR #814 authored start under a new name. Preserves the original file; rechecks current five-body geometry and capacity. Does not import live physics snapshots."
	if OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
		import_boat_button.disabled = true
		import_boat_button.tooltip_text = "Pixelboats migration requires a source-built Rapier browser runtime. Use Import start… for supported cellular authored layouts."
	_flatten_button = _button(paint_editor,"Flatten / Bake History…",_flatten_pressed)
	_flatten_button.tooltip_text = "Make the current stored materials the new baseline and discard earlier construction/Undo history. The live World keeps running. Save remains separate."
	_flatten_confirmation.title = "Flatten / Bake History"
	_flatten_confirmation.dialog_text = "Make the current material layout the new authored baseline?\nEarlier construction and Undo/Redo history will be discarded.\nThe live simulation and actors continue unchanged. This does not Save."
	_flatten_confirmation.ok_button_text = "Flatten history"
	_flatten_confirmation.confirmed.connect(func() -> void: request_flatten())
	add_child(_flatten_confirmation)
	if OS.has_feature("web"): _material.set_meta(&"native_material_picker",true)
	_material.clear()
	for material_id: int in host.simulation_worker.paint_materials():
		if material_id == 132: _material.add_separator("Industrial & energetic")
		if material_id == 139: _material.add_separator("Programmable matter")
		if material_id == 150: _material.add_separator("Living flora")
		if material_id == 157: _material.add_separator("Living critters")
		if material_id == 161: _material.add_separator("Experimental laboratory")
		if material_id == 167: _material.add_separator("Large plants")
		if material_id == 198: _material.add_separator("Fuses, heat, seals and sieves")
		if material_id == 214: _material.add_separator("Soil, moss, lichen and silk")
		if material_id == 222: _material.add_separator("Logic, senses and actuators")
		if material_id == 233: _material.add_separator("Swelling clay")
		_material.add_item("%s · %d" % [host.material_name(material_id).capitalize(),material_id],material_id)
		var play_help: String = MaterialHelp.for_material(material_id)
		if not play_help.is_empty(): _material.set_item_tooltip(_material.item_count-1,play_help)
	_brush.min_value = 0
	_brush.tooltip_text = "Radius in cells. Zero paints one cell; [ and ] adjust width."
	_liquids = host.playable_session_panel.policy_editor
	host.simulation_worker.set_quick_liquids(true)
	_liquids.reparent(water_lab.pages["advanced"])
	_liquids.use_one_shot_normalization()
	_liquids.water_family_selected.connect(water_spray.stage_advanced_water_family)
	_button(_row(water_lab.pages["advanced"]),"Apply liquid selection",apply_liquids)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_detail_label)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A long receipt must not grow the toolbar off the top of the window; the
	# full status stays readable in the tooltip.
	_status.max_lines_visible = 2
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	holds = preload("res://scripts/workbench_holds.gd").new()
	add_child(holds)
	add_child(_status)
	_status.theme_changed.connect(_update_status_minimum_height)
	_performance.name = "WorkbenchPerformance"
	_performance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_performance.max_lines_visible = 2
	_performance.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_performance)
	_performance.theme_changed.connect(_update_status_minimum_height)
	_update_status_minimum_height()
	_flight_status.name = "PixelFlyersInstruments"
	_flight_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flight_status.max_lines_visible = 3
	_flight_status.mouse_filter = Control.MOUSE_FILTER_PASS
	_flight_status.add_theme_color_override("font_color",Color("a8e6ef"))
	_flight_status.tooltip_text = "Aircraft measurements from completed physics. Altitude is above the canvas bottom, not terrain clearance. W/S thrust · A/D torque · Ctrl Pump · Space Unweight · Shift Brace · F Boost · Q/E trim · R airbrake · T flaps · V dispense · C collect · B ballast · G drop · P pause."
	_flight_status.hide()
	add_child(_flight_status)
	workspace_layout = preload("res://scripts/workbench_workspace_layout.gd").new()
	add_child(workspace_layout)
	workspace_layout.mount(self)
	pixelboats.mount(self)
	DisplayServer.window_set_title("CyberSand · Development workbench")
	_processor_label = "%s · %d logical CPUs" % [OS.get_processor_name(),OS.get_processor_count()]
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var binary_hash := "" if OS.has_feature("web") else FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary)
	if OS.has_feature("web"):
		_processor_label = "%d browser-reported logical CPUs" % CyberWebCapabilities.reported_logical_threads()
		var identity: Dictionary = preload("res://scripts/web_capture_identity.gd").read()
		binary_hash = str(identity.get("native",{}).get("wasm_sha256","unavailable"))
	_runtime_label = "%s · Godot %s · native %s · definitions %s" % [OS.get_name(),Engine.get_version_info().string,binary_hash.left(12),Fleet.registry_hash().left(12)]
	workspace_layout.finish_mount()
	# Reuse current layout ownership: flight controls join the persistent quick
	# actions. Water Lab, engine controls, Stop and the control shelf stay reachable.
	_flight_lab_button.reparent(workspace_layout.quick_actions)
	_flight_view_button.reparent(workspace_layout.quick_actions)
	actions = preload("res://scripts/workbench_actions.gd").new()
	add_child(actions)
	actions.mount(self)
	study.mount(self)

	actions.register_action("save.receipt","Last save · show or hide location","Select the path, copy it or open its folder after saving.",toggle_save_location)

	goal = preload("res://scripts/workbench_goal.gd").new()
	goal.mount(self)
	wideworld = preload("res://scripts/workbench_wideworld_tour.gd").new()
	wideworld.mount(self)
	districts = preload("res://scripts/workbench_kettle_tour.gd").new()
	districts.mount(self)
	fieldwork = preload("res://scripts/workbench_fieldwork.gd").new()
	fieldwork.mount(self)

	frontier = preload("res://scripts/workbench_frontier.gd").new()
	frontier.mount(self)
	actions.register_action("gen.places","GEN Places · waterworks, hillsides, buried districts","Generate a stretch of land with its works, water, rock and horizon as four editable layers.",open_places)
	actions.register_action("gen.places.view","GEN Places · next view","The whole stretch, then each district wide and close. The same framing on every map.",GenPlaces.next_view.bind(self))

	yard = preload("res://scripts/workbench_mixed_yard.gd").new()
	yard.mount(self)
	actions.register_action("yard.playbook","Playbook · Browse maps",
		"Find and replay editable challenges by activity, vehicle or tool. Preview before replacing your map.",open_playbook)
	route = preload("res://scripts/workbench_route.gd").new()
	route.mount(self)
	demolition = preload("res://scripts/workbench_demolition.gd").new()
	demolition.mount(self)
	theatre = preload("res://scripts/workbench_collapse_theatre.gd").new()
	theatre.mount(self)
	breakable = preload("res://scripts/workbench_breakable.gd").new()
	breakable.mount(self)
	foreground = preload("res://scripts/workbench_foreground.gd").new()
	foreground.mount(self)
	helm = preload("res://scripts/workbench_helm.gd").new()
	helm.mount(self)
	cableworks = preload("res://scripts/cableworks_controls.gd").new()
	cableworks.mount(self)
	deckwalker = preload("res://scripts/deckwalker.gd").new()
	deckwalker.mount(self)
	register_actor_interpolation()


	actions.register_action("tools.pixelflyers","Flight & Wind Lab","Select aircraft, weather and environments; inspect the running flight.",pixel_flight.open)
	test_play = preload("res://scripts/workbench_test_play.gd").new()
	test_play.mount(self)
	run_desk = preload("res://scripts/workbench_runs.gd").new()
	run_desk.mount(self)
	layouts = preload("res://scripts/workbench_layout_slots.gd").new()
	layouts.mount(self)
	navigator = preload("res://scripts/workbench_navigator.gd").new()
	navigator.mount(self,recovery_sources.get("compact",_default_desk or "--desk" in OS.get_cmdline_user_args()))
	actions.register_action("studio.worldsmith","Worldsmith · build with pieces","Save part of a map as a working piece. Place it, try it and use it again anywhere.",open_worldsmith)
	actions.register_action("studio.patterns","Patterns · stamp, tile, ribbon","Make reusable material motifs and review batches on a decorative plane.",open_patterns)



	actions.register_action("paint.recipes","Reaction recipes","Place a working fuse, lock, clock or lift, then add its trigger.",func() -> bool:
		paint_editor._creative_popup.popup_centered(Vector2i(360,470))
		return true)
	actions.register_action("aviary.open","Brass Heron Aviary","Replace the paused map with an editable four-layer Acrobat crossing.",Aviary.open.bind(self))
	lighting = preload("res://scripts/workbench_lighting_panel.gd").new()
	lighting.mount(self)
	light_rig = preload("res://scripts/workbench_light_rig.gd").new()
	add_child(light_rig)
	light_rig.mount(self)
	actions.register_action("lights.place","Lights · place and aim","Spots, strips, patterned projectors and a sky key. Drag them in the World.",light_rig.open.bind(0))
	actions.register_action("lights.backdrops","Backdrops · skyline, mist, 3D city","Sheets behind the drawn layers, each with its own depth and parallax.",light_rig.open.bind(1))
	display = preload("res://scripts/workbench_display_panel.gd").new()
	display.mount(self)
	holds.mount(self)
	actions.register_action("view.display","Display · fullscreen, resolution, cell size","Window mode, monitor, render resolution, exact cells and actor edge smoothing.",display.open)
	actions.register_action("view.fullscreen","Display · toggle borderless fullscreen","Alt+Enter",display.toggle_fullscreen)
	actions.register_action("view.lighting","Lighting · relief, lamp light, night","Preview authored lights and daylight in WebGL. Shadows and relief need Vulkan." if OS.has_feature("web") else "Opt-in Vulkan lighting. Needs the Mobile or Forward+ renderer.",lighting.open)
	actions.register_action("view.clearance","Clearance · where the selected machine fits","Green is room for the whole machine, amber looks open but is too tight. Paused only; changes nothing.",toggle_clearance)
	for map: Array in ExemplarMaps.available(): actions.register_action("map."+str(map[0]),"Map · "+str(map[1]),str(map[2]),ExemplarMaps.open.bind(self,str(map[0])))

	actions.register_action("studio.isolate","Compare Play only","Toggle scenery at the current camera. Comparison blocks painting.",compare_play)
	if host.has_method(&"persistent_bootstrap_pending") and host.call(&"persistent_bootstrap_pending"): return
	if recovery.is_empty(): districts.forget_water()
	if recovery.is_empty() and test_play.start_child(): return
	var map_asked := ExemplarMaps.asked(get_tree())
	var places_asked := GenPlaces.asked(get_tree())
	if recovery.is_empty() and applied.is_empty() and not map_asked.is_empty():
		ExemplarMaps.open.call_deferred(self,map_asked)
	elif recovery.is_empty() and applied.is_empty() and not places_asked.is_empty():
		GenPlaces.open_asked.call_deferred(self,places_asked)
	elif recovery.is_empty() and get_tree().get_meta("pixelflyers_requested",false):
		var environment := "aerolab"
		var aircraft := "pxf_wisp"
		for argument: String in OS.get_cmdline_user_args():
			if argument.begins_with("--pixelflyers-environment="):
				var proposed := argument.trim_prefix("--pixelflyers-environment=")
				if proposed in FlightWorkbench.Environments.IDS: environment = proposed
			if argument.begins_with("--pixelflyers-aircraft="):
				var proposed := argument.trim_prefix("--pixelflyers-aircraft=")
				if FlightWorkbench.Aircraft.has_model(proposed) and proposed!=FlightWorkbench.Aircraft.FRAGMENT: aircraft = proposed
		pixelflyers_environment.call_deferred(environment,FlightWorkbench.Environments.DEFAULTS[environment],aircraft)
	elif recovery.is_empty() and get_tree().has_meta("cybersand_pixelboats_start"):
		var boating_scene := str(get_tree().get_meta("cybersand_pixelboats_start","inlet"))
		var boating_model := StringName(str(get_tree().get_meta("cybersand_pixelboats_start_model","")))
		get_tree().remove_meta("cybersand_pixelboats_start")
		get_tree().remove_meta("cybersand_pixelboats_start_model")
		pixelboats.load_scene.call_deferred(boating_scene,{},Vector2i.ZERO,boating_model)
	elif recovery.is_empty() and get_tree().has_meta("cybersand_frontier"):
		var source := str(get_tree().get_meta("cybersand_frontier"))
		get_tree().remove_meta("cybersand_frontier")
		frontier.create.call_deferred(source)
	elif recovery.is_empty() and get_tree().has_meta("cybersand_mixed_yard"):
		var course := str(get_tree().get_meta("cybersand_mixed_yard"))
		get_tree().remove_meta("cybersand_mixed_yard")
		# Direct launch is the same staged pool choice as Structures → Native
		# workers. Scope it to fresh yard starts. Restores, voyages and authored
		# starts continue to use their own acknowledged settings.
		# Only accept the existing explicit choices on the Structures panel.
		if applied.is_empty() and not host.workbench_water_options.has("workbench_worker_threads"):
			for arg: String in OS.get_cmdline_user_args():
				if arg in ["--yard-workers=1","--yard-workers=2","--yard-workers=4","--yard-workers=6"]:
					host.workbench_water_options["workbench_worker_threads"] = int(arg.get_slice("=",1))
					break
		yard.create.call_deferred(course)
	elif recovery.is_empty() and get_tree().get_meta("cybersand_aviary",false):
		get_tree().remove_meta("cybersand_aviary")
		Aviary.open.call_deferred(self)
	elif recovery.is_empty() and get_tree().get_meta("cybersand_kettle",false):
		get_tree().remove_meta("cybersand_kettle")
		districts.create.call_deferred()
	elif recovery.is_empty() and get_tree().get_meta("cybersand_wideworld",false):
		get_tree().remove_meta("cybersand_wideworld")
		wideworld.create.call_deferred("--wideworld-buffered" in OS.get_cmdline_user_args(),"--wideworld-signal" in OS.get_cmdline_user_args(),
			"--meridian" in OS.get_cmdline_user_args() or "--meridian-play" in OS.get_cmdline_user_args() or "--overdue" in OS.get_cmdline_user_args(),
			"--overdue" in OS.get_cmdline_user_args())
	elif recovery.is_empty(): new_canvas.call_deferred()
	else:
		get_tree().remove_meta("cybersand_pixelboats_start")
		get_tree().remove_meta("cybersand_pixelboats_start_model")
		# Replacing Main during recovery must not replay startup dialogs.
		_start_in_playbook = false
		if not str(recovery_sources.get("start_name","")).is_empty(): _name.text = recovery_sources.start_name
		_reopen.call_deferred(recovery,recovery_sources)


# What a restart has to bring back beside the Play cells: the layers drawn around them,
# the light the map was in, and where the user was looking. Who flies is the start's to say.
# `play_on` starts the clock again.
func _carried(play_on: bool = false) -> Dictionary:
	var kept := {"origin":host.camera_origin,"size":host.current_view_size,
		"zoom":_zoom,"camera":_applied_camera_mode,"look":lighting.values.duplicate(),"play":play_on}
	if applied.get("deckwalker",{}).has("industry") and is_instance_valid(workspace_layout):
		kept["industry_desk"] = {"collapsed":workspace_layout.collapsed,"performance":workspace_layout.group_visible("performance")}
	if not _generated_active.is_empty(): kept["generated_save_name"] = _generated_save_name
	if not _places_save_path.is_empty(): kept["places_save_path"] = _places_save_path
	if is_instance_valid(strata) and strata.has_document(): kept["layers"] = strata.layer_owner.document()
	kept["document_id"] = document_id
	kept["versions"] = worldsmith.variants.slots if is_instance_valid(worldsmith) else _carried_versions
	if breakable != null: kept["breakable"] = breakable.choices()
	if camera_navigation != null: kept["map_views"] = camera_navigation.map_views()
	return kept


# The start a restart carried over, in the Main that replaced the one it was asked in.
func _reopen(start: Dictionary, sources: Dictionary) -> void:
	var carried: Dictionary = sources.get("carried",{})
	var lost := ""
	if carried.has("layers") and not ensure_strata()._prepare(carried.layers): lost = str(message)
	if not apply(start,false,0,false,false,sources.get("generated_packet",{}),sources.get("material_baseline",{}),false,
			{},{},false,{},{},bool(sources.get("restore_accepted_water",false))):
		if is_instance_valid(strata): strata.cancel_candidate()
		return
	if not carried.has("size"): _test_replacement_serial = _pending_request_serial
	if not str(carried.get("document_id","")).is_empty():
		document_id = carried.document_id
		_same_document_serial = _pending_request_serial
		_carried_versions = carried.get("versions",{})
	_pending_generator_install = carried.get("generator_install","")
	_generated_save_name = carried.get("generated_save_name","")
	_pending_places_save_path = carried.get("places_save_path","")
	if carried.has("map"): # Another map, opened out of a World that Structures held.
		_pending_pilot_id = 1
		ExemplarMaps._present.call_deferred(self,carried.map,_pending_request_serial)
	elif carried.has("size"):
		if carried.has("industry_desk") and is_instance_valid(workspace_layout):
			workspace_layout.set_collapsed(carried.industry_desk.collapsed)
			if workspace_layout.group_visible("performance")!=carried.industry_desk.performance:
				workspace_layout.toggle_group("performance")
		_saved_view = {"origin":carried.origin,"size":carried.size}
		if carried.has("map_views") and not carried.map_views.is_empty():
			camera_navigation.offer_after_install.call_deferred(carried.map_views, _pending_request_serial)
		_zoom = int(carried.zoom)
		_select_camera_mode(int(carried.camera))
		lighting.suggest(carried.look)
	if breakable != null:
		breakable.choose(carried.get("breakable",{}))
		if carried.get("play",false): breakable.play_on()
	if not lost.is_empty(): message = "The map is back without its rear layers. "+lost


func open_playbook() -> bool:
	if not is_instance_valid(playbook):
		playbook = load("res://scripts/workbench_playbook.gd").new()
		playbook.mount(self)
	return playbook.open()


func open_patterns() -> bool:
	if not host.paused or busy() or applied.is_empty(): return refuse("Pause on a ready map to arrange material patterns.")
	if not navigator.goto("paint"): return false
	var studio: Control = workspace_layout.studio
	if not is_instance_valid(patterns):
		patterns = load("res://scripts/depth/workbench_patterns.gd").new()
		studio.left.add_child(patterns)
		patterns.mount(studio,self)
	return patterns.open()


## The authored structures of a World that nothing runs yet. The one way in for a document made
## outside the Structures panel. "" when it is the map's now; otherwise why it is not.
func adopt_structures(doc: Dictionary) -> String:
	if applied.is_empty(): return "Open a map first."
	if host.workbench_mechanical_active() or _mechanical_owner_retired(): return "Switch Breakable or Structures off before editing the start."
	var error := Setup.Structures.problem(doc,Setup.extent_of(applied),Setup._stamp_material)
	if not error.is_empty(): return error
	if doc == Setup.Structures.fresh(): applied.erase("structures")
	else: applied.structures = doc.duplicate(true)
	if is_instance_valid(foreground): foreground.install(doc.foreground)
	return ""


# Once the map that was asked for is named and framed, and then only once.
func _open_worldsmith_when_ready() -> void:
	_start_in_worldsmith = false
	await get_tree().process_frame
	while is_inside_tree() and (presenting or busy() or _pending_request_serial != 0): await get_tree().process_frame
	if is_inside_tree() and open_worldsmith():
		if not host.paused: toggle_pause()
		worldsmith.show_page("shelf")


func open_worldsmith() -> bool:
	if applied.is_empty(): return refuse("Open a map first.")
	if not navigator.goto("paint"): return false
	var studio: Control = workspace_layout.studio
	if not is_instance_valid(worldsmith):
		worldsmith = load("res://scripts/worldsmith/worldsmith.gd").new()
		studio.left.add_child(worldsmith)
		worldsmith.mount(studio,self)
		if not _carried_versions.is_empty(): worldsmith.variants.slots = _carried_versions
		_carried_versions = {}
	return worldsmith.open()


func register_actor_interpolation() -> void:
	if not host.has_method("workbench_actor_interpolation_status"): return
	var active: bool = host.workbench_actor_interpolation_status().enabled
	actions.register_action("view.actor_smoothing","Toggle actor interpolation · " + ("On" if active else "Off"),
		"Smooth actor motion between completed poses. Adds up to one turn of visual delay. Paused edits always show exact poses.",
		host.toggle_workbench_actor_interpolation)


func _ensure_art_batches() -> Window:
	# No panel/provider/conversation state exists until the owner opens Art.
	if not is_instance_valid(art_batches):
		art_batches = load("res://scripts/art_batch_panel.gd").new()
		art_batches.wb = self
		# Executor calls are also permitted before the Window receives its first
		# _process callback (e.g. an explicit hidden-panel agent transaction).
		# Bind immediately, while preserving lazy panel/provider construction.
		art_batches.executor.wb = self
		art_batches.hide()
		add_child(art_batches)
	return art_batches


func open_art_batches() -> void:
	_cancel()
	_ensure_art_batches().open_window()


func open_batch_lab() -> void:
	_cancel()
	# Optional and lazy: ordinary Workbench startup creates no tile workers,
	# provider sessions, experiment files or render targets.
	if not is_instance_valid(batch_lab):
		batch_lab = load("res://scripts/batch_lab/batch_lab_panel.gd").new()
		batch_lab.wb = self
		batch_lab.hide()
		add_child(batch_lab)
	batch_lab.popup_centered_clamped(Vector2i(1180,780),0.92)


func capture_batch_source(region: Rect2i) -> Dictionary:
	return await preload("res://scripts/batch_lab/batch_lab_source.gd").capture(self,region)


func open_architecture_lab() -> void:
	_cancel()
	if not is_instance_valid(architecture_lab):
		architecture_lab = load("res://scripts/batch_lab/architecture_stage_panel.gd").new()
		architecture_lab.wb = self
		architecture_lab.hide()
		add_child(architecture_lab)
	architecture_lab.popup_centered_clamped(Vector2i(1160,780),0.92)


func toggle_save_location() -> bool:
	var meta := preload("res://scripts/export_path_actions.gd").META
	var receipt: Control = _status.get_meta(meta,null) if _status.has_meta(meta) else null
	if not is_instance_valid(receipt): return refuse("Save a start first.")
	receipt.visible = not receipt.visible
	return true


func compare_play() -> bool:
	if not is_instance_valid(strata) or not strata.enabled():
		return refuse("Enable a STRATA layer stack before comparing its Play plane.")
	return strata.set_play_preview(not strata.presenter.play_preview)


func ensure_strata() -> Node:
	if not is_instance_valid(strata):
		strata = StrataController.new()
		add_child(strata)
		strata.mount(self)
	return strata


func open_strata() -> void:
	if host.has_method(&"persistent_operation_allowed"):
		var reason: String = host.call(&"persistent_operation_allowed", "strata", {})
		if not reason.is_empty():
			refuse("Strata Theatre requires the ordinary Workbench. Leave the persistent-area profile through Launcher first.")
			return
	_cancel()
	ensure_strata().open_panel()


func strata_play_edit_reason() -> String:
	# Copy, Fill and history can start without a new canvas gesture. A held
	# lease cannot service their captures, even when its last texture is valid.
	var held := _held_owner_reason()
	if not held.is_empty(): return held
	return strata.play_edit_reason() if is_instance_valid(strata) else ""


func strata_edit_action(action: String) -> Dictionary:
	return strata.route_editor_action(action) if is_instance_valid(strata) else {"handled":false}


func open_actor_composition() -> void:
	if is_instance_valid(_actor_configuration_button) and _actor_configuration_button.disabled:
		refuse(_actor_configuration_button.tooltip_text)
		return
	_cancel()
	if not is_instance_valid(_actor_panel):
		_actor_panel = load("res://scripts/workbench_actor_panel.gd").new()
		_actor_panel.hide()
		add_child(_actor_panel)
		_actor_panel.mount(self)
		_actor_panel.interaction_mode_requested.connect(actor_interaction.set_mode)
		_actor_panel.manipulation_settings_requested.connect(actor_interaction.configure)
		_actor_panel.capacity_requested.connect(set_sandbox_capacity)
		_actor_panel.demo_requested.connect(load_actor_sandbox)
		_actor_panel.placement_requested.connect(actor_interaction.place_exact)
		_actor_panel.tuning_requested.connect(set_actor_tuning)
	_actor_panel.refresh(true)
	_actor_panel.popup_centered_clamped(Vector2i(900,700),0.9)


func actor_sandbox_state() -> Dictionary:
	return actor_interaction.state() if actor_interaction != null else {}


func actor_placement_pose(id: int) -> Dictionary:
	if actor_interaction == null: return {}
	var current = actor_interaction.manipulator()
	return current.capture_actor(id) if current != null else {}


func set_sandbox_capacity(value: Dictionary) -> bool:
	if not _editable_authored_world(): return false
	var error := Setup.SandboxCapacity.error(value)
	if not error.is_empty(): return refuse(error)
	var next := applied.duplicate(true)
	next["sandbox_capacity"] = value.duplicate(true)
	error = Setup.validate(next,false)
	if not error.is_empty(): return refuse(error)
	# Updating the admitted budget uses the existing prepared-owner protocol.
	# No actors are deleted and no body count is silently clipped.
	if not apply(next,true,0,false,not host.paused,{},{},false): return false
	message = "Preparing capacity · %d actors / %d bodies / %d proxies. Existing poses and terrain retained; controllers restart." % [value.logical_limit,value.body_limit,value.proxy_limit]
	return true


func set_actor_tuning(id: int, options: Dictionary) -> bool:
	if not _editable_authored_world(): return false
	var next := applied.duplicate(true)
	var selected := actor(next,id)
	if selected.is_empty(): return refuse("Select an existing actor before applying physical tuning.")
	selected.options = options.duplicate(true)
	var error := Setup.validate(next,false)
	if not error.is_empty(): return refuse(error)
	if not apply(next,true,0,false,not host.paused,{},{},false): return false
	message = "Preparing physical tuning for #%d · existing poses and terrain retained; controllers restart." % id
	return true


func load_actor_sandbox(kind: String, count: int = 64) -> bool:
	if not _editable_authored_world(): return false
	var candidate: Dictionary = preload("res://scripts/workbench_actor_sandbox.gd").build(kind,session_policy(),count)
	if candidate.is_empty(): return refuse("Sandbox example could not be built within the physical resource limits.")
	if not apply(candidate,false,0,false,false,{},{},false): return false
	_pending_sandbox_demo = kind
	message = "Preparing %s playground with %d real actors…" % [kind,candidate.actors.size()]
	return true


func commit_actor_placement(source: Dictionary, proposed: Dictionary) -> bool:
	if not _editable_authored_world(): return false
	if not host.paused: return refuse("Pause an installed session before committing placement.")
	var session = host.physical_actor_session
	if session == null or session.run_id != str(source.get("run_id","")) or session.epoch != int(source.get("epoch",-1)):
		return refuse("The physical owner changed during placement; no authored data was modified.")
	if source.has("pointer_hit") and session.workbench_grab_body(source.pointer_hit) == null:
		return refuse("The displayed part changed during placement; start a new preview.")
	var id := int(source.get("instance_id",0))
	var next := applied.duplicate(true)
	var selected := actor(next,id)
	if selected.is_empty(): return refuse("The selected actor no longer exists.")
	# Prepared adoption retains every other assembly too. Released, fixed or
	# reattached equipment has a different live joint graph that an authored
	# reconstruction cannot faithfully preserve. Refuse before staging anything.
	for retained: Dictionary in applied.actors:
		var pose: Dictionary = session.capture_workbench_assembly(int(retained.id))
		if pose.is_empty(): return refuse("An assembly is unavailable; placement left the world unchanged.")
		if not str(pose.get("pose_error","")).is_empty():
			return refuse("Cannot preserve #%d: %s Reset that actor before authored placement." % [int(retained.id),str(pose.pose_error)])
	var latest: Dictionary = session.capture_workbench_assembly(id)
	if latest.is_empty() or latest.parts != source.get("parts",[]):
		return refuse("The actor pose changed during placement; start a new preview.")
	var confirmed: Dictionary = ActorInteraction.Manipulator.placement_preview(latest,proposed.position,float(proposed.rotation))
	if confirmed.is_empty() or not confirmed.valid: return refuse("Place every physical part inside the canvas.")
	selected.erase("pixelflyers_motion")
	selected.spawn = [confirmed.position.x,confirmed.position.y]
	selected["spawn_rotation_degrees"] = rad_to_deg(float(confirmed.rotation))
	next.selected = id
	var overrides := {id:{"position":confirmed.position,"retained_parts":confirmed.parts}}
	if not apply(next,true,0,false,false,{},{},false,overrides): return false
	_actor_action = "Placed / rotated"
	message = "Preparing #%d placement once · current articulation retained; momentum is cleared for this actor; controllers restart." % id
	return true


func set_flight_view(enabled: bool) -> void:
	if enabled and not pixel_flight.has_aircraft(applied): return
	if enabled or _flight_view:
		_set_activity_view(ActivityView.FLIGHT if enabled else ActivityView.EDIT)


func set_boating_view(enabled: bool) -> void:
	if enabled or _activity_view == ActivityView.BOAT:
		_set_activity_view(ActivityView.BOAT if enabled else ActivityView.EDIT)


func _set_activity_view(next: ActivityView) -> void:
	if next == _activity_view or not is_instance_valid(workspace_layout): return
	_cancel()
	if _activity_view == ActivityView.EDIT:
		_shelf_was_collapsed = workspace_layout.collapsed
	_activity_view = next
	# Switching directly between categories must not overwrite the original
	# shelf state. Explicitly expanding Controls always returns to editing.
	if next != ActivityView.EDIT:
		workspace_layout.set_collapsed(true)
	elif workspace_layout.collapsed:
		workspace_layout.set_collapsed(_shelf_was_collapsed)
	if is_instance_valid(_flight_view_button):
		_flight_view_button.text = "Workbench view" if _flight_view else "Flight view"
	pixelboats.show_pilot_view(next == ActivityView.BOAT)


func _compact_model_ids() -> Array[String]:
	# Keep the ordinary paint toolbar compact. The expandable composition panel
	# contains all families; placed non-flyers remain directly available here.
	var result: Array[String] = []
	for index: int in Fleet.count(): result.append(Fleet.stable_id(index))
	for model: StringName in ActorCatalog.Boats.IDS: result.append(str(model))
	result.append(Setup.BARREL)
	for a: Dictionary in applied.get("actors",[]):
		if str(a.model) not in result: result.append(str(a.model))
	return result


func open_ambient_profile(id: int) -> void:
	var a := actor(applied, id)
	if a.is_empty() or not ActorCatalog.AmbientActuator.supports(str(a.model)):
		refuse("Inspect an actor with a supported procedural locomotion adapter.")
		return
	_cancel()
	if not is_instance_valid(_ambient_profile_editor):
		_ambient_profile_editor = load("res://scripts/ambient/ambient_profile_editor.gd").new()
		_ambient_profile_editor.hide()
		add_child(_ambient_profile_editor)
		_ambient_profile_editor.mount(self)
	_ambient_profile_editor.open_for(id)



# Scene-local reusable profiles are authored data. Assignments are explicit
# copies, so saving a library entry cannot silently change an existing actor.
func ambient_library() -> Dictionary:
	var current: Dictionary = applied.get("ambient_authoring", AmbientAuthoring.blank())
	return AmbientAuthoring.canonicalize(current)


func set_ambient_library(library: Dictionary, expected_library: Dictionary, expected_run: String, expected_epoch: int) -> bool:
	if not _editable() or host.physical_actor_session == null: return false
	var session: Variant = host.physical_actor_session
	if str(session.run_id) != expected_run or int(session.epoch) != expected_epoch:
		return refuse("World changed; refresh the staged profile library.")
	if ambient_library() != expected_library:
		return refuse("Profile library changed elsewhere; refresh before applying.")
	var error: String = AmbientAuthoring.validate(library)
	if not error.is_empty(): return refuse(error)
	var next: Dictionary = applied.duplicate()
	next["ambient_authoring"] = AmbientAuthoring.canonicalize(library)
	if JSON.stringify(next).to_utf8_buffer().size() > Setup.BYTE_LIMIT:
		return refuse("The authored scene and profile library exceed the save-file budget.")
	applied["ambient_authoring"] = next.ambient_authoring
	message = "Profile library saved in this authored scene. Existing actor copies are unchanged; use Save start to persist."
	return true


func apply_ambient_group(ids: Array, profile: Dictionary, expected: Dictionary) -> bool:
	if not _editable() or host.physical_actor_session == null: return false
	var session: Variant = host.physical_actor_session
	if ids.is_empty() or ids.size() > ActorCatalog.MAX_AMBIENT_CONTROLLERS \
		or not expected.has_all(["run_id", "epoch", "actors"]) or not expected.actors is Dictionary \
		or str(expected.run_id) != str(session.run_id) or int(expected.epoch) != int(session.epoch):
		return refuse("Invalid or stale group selection; refresh it before applying.")
	var seen: Dictionary = {}
	var transactions: Array[Dictionary] = []
	var next: Dictionary = applied.duplicate(true)
	for value: Variant in ids:
		if not value is int or value <= 0 or seen.has(value):
			return refuse("Group selection contains an invalid or repeated actor.")
		var id: int = value
		seen[id] = true
		var current: Dictionary = actor(applied, id)
		var staged: Variant = expected.actors.get(str(id))
		if current.is_empty() or not staged is Dictionary \
			or not staged.has_all(["model", "hash", "control"]) \
			or str(staged.model) != str(current.model) or str(staged.hash) != str(current.hash) \
			or not staged.control is Dictionary or staged.control != ActorCatalog.control_for(current):
			return refuse("A selected actor disappeared or changed; refresh the group. No actor was changed.")
		var control: Dictionary = ActorCatalog.control_for(current)
		control.source = "policy"
		control.policy = "ambient"
		control.enabled = true
		control["ambient"] = profile.duplicate(true)
		var error: String = ActorCatalog.control_error(str(current.model), control)
		if not error.is_empty(): return refuse("#%d: %s. No group member was changed." % [id, error])
		control.ambient = ActorCatalog.AmbientProfile.canonicalize(control.ambient)
		transactions.append({"instance_id":id, "configuration":control,
			"expected_configuration":ActorCatalog.control_for(current)})
		actor(next, id)["control"] = control.duplicate(true)
	var error: String = Setup.validate(next, false)
	if not error.is_empty(): return refuse(error)
	if JSON.stringify(next).to_utf8_buffer().size() > Setup.BYTE_LIMIT:
		return refuse("Group profiles exceed the authored save-file budget.")
	if not session.set_workbench_controls(transactions, str(expected.run_id), int(expected.epoch)):
		return refuse(str(session.last_error))
	# The owner acknowledged every replacement before authored assignments change.
	for item: Dictionary in transactions:
		var id: int = item.instance_id
		actor(applied, id)["control"] = item.configuration.duplicate(true)
		_controller_edited(id,item.configuration)
		if id == pilot_id():
			_cancel()
			_pilot_instance_id = 0
			pilot_slot = -1
	_sync_roster()
	message = "Applied %s to %d inhabitants together; physical poses and resources retained." % [str(profile.get("name", "profile")), transactions.size()]
	return true


func set_ambient_overlay(id: int, enabled: bool) -> void:
	_ambient_overlay_id = id if enabled and not actor(applied, id).is_empty() else 0
	if _ambient_overlay_id > 0 and not is_instance_valid(_ambient_overlay):
		_ambient_overlay = load("res://scripts/ambient/ambient_debug_overlay.gd").new()
		host.get_node("Layout/World").add_child(_ambient_overlay)
	if is_instance_valid(_ambient_overlay) and _ambient_overlay_id == 0: _ambient_overlay.hide()


func load_ambient_example(example_id: String) -> bool:
	if not _editable(true): return false
	var candidate: Dictionary = preload("res://scripts/ambient/ambient_examples.gd").make(example_id, session_policy())
	if candidate.is_empty(): return refuse("Unknown ambient example.")
	if not apply(candidate, false, 0, false, false, {}, {}, false): return false
	_pending_ambient_example = example_id
	message = "Preparing native ambient scene; existing materials and actor owners remain active until acknowledgement."
	return true


func set_pilot_by_instance(enabled: bool) -> void:
	# Switching how we browse must not seize control or place an actor.
	if enabled == _pilot_by_instance: return
	_pilot_by_instance = enabled
	_fill_roster()
	_sync_roster()


func _fill_roster() -> void:
	# A popup from the previous document must not select a row in this one.
	_roster.get_popup().hide()
	_roster.clear()
	_roster_models.clear()
	_roster.add_item("Observer" if _pilot_by_instance else "Observer / no human pilot",0)
	if _pilot_by_instance:
		# Authored IDs remain stable when a peer is removed and its slot is
		# reused. Never use the OptionButton index or model as that identity.
		for a: Dictionary in applied.get("actors",[]):
			var model := str(a.model)
			if not ActorCatalog.supports(model,"human"): continue
			_roster_models.append(model)
			_roster.add_item("#%d · %s" % [a.id,ActorCatalog.entry(model).name],int(a.id))
			_roster.set_item_tooltip(_roster.item_count-1,model)
		_roster.tooltip_text = "Pilot an installed instance. Use Place to add a model. Observer releases human input."
		return

	var available := []
	for index: int in Fleet.count(): available.append(Fleet.stable_id(index))
	for model: StringName in ActorCatalog.Boats.IDS: available.append(str(model))
	for a: Dictionary in applied.get("actors",[]):
		if a.model not in available: available.append(a.model)
	for model_id: String in available:
		if not ActorCatalog.supports(model_id,"human"): continue
		_roster_models.append(model_id)
		_roster.add_item(str(ActorCatalog.entry(model_id).name),_roster_models.size())
	_roster.tooltip_text = "Choose the human pilot explicitly. Inspecting an actor does not change its controller."


func _sync_roster() -> void:
	if pixelboats != null: pixelboats.laboratory.pilot_changed()
	if _pilot_by_instance:
		_roster.select(_roster.get_item_index(pilot_id()))
		return

	var piloted := actor(applied,pilot_id())
	_roster.select(_roster_models.find(str(piloted.get("model","")))+1)


func _roster_changed(index: int) -> void:
	if _pilot_by_instance:
		# Restore the admitted choice before the normal busy and hold gates.
		_sync_roster()
		if index < 0 or index >= _roster.item_count: return
		var id := _roster.get_item_id(index)
		if id == 0:
			if _editable(): release_pilot()
		else:
			pilot_instance(id)
		return

	_sync_roster()
	if index == 0:
		if _editable(): release_pilot()
	elif index <= _roster_models.size(): pilot_model(_roster_models[index-1])


func pilot_id() -> int:
	return _pilot_instance_id


func tracked_pilot() -> bool:
	return pilot_slot >= 0 and preload("res://scripts/pixeltanks/workbench_tracked_profile.gd").has_model(str(actor(applied,pilot_id()).get("model","")))


func pilot_description() -> String:
	var a := actor(applied,pilot_id())
	return "Observer" if a.is_empty() else "#%d %s" % [pilot_id(),a.model]


func release_pilot() -> void:
	pixel_flight.cancel_experiment()
	_cancel()
	_pilot_instance_id = 0
	pilot_slot = -1
	if applied.has("deckwalker"): deckwalker.changed_pilot()
	_sync_roster()
	message = "Human input released; autonomous controllers continue."


# Hand back can leave a non-human producer driving an authored Human.
# Read the live assignment for labels and the next takeover's return target.
func live_control(a: Dictionary) -> Dictionary:
	if host.physical_actor_session != null:
		var live: Dictionary = host.physical_actor_session.workbench_configuration(int(a.id))
		if not live.is_empty(): return live
	return ActorCatalog.control_for(a)


func pilot_instance(id: int) -> bool:
	if not deckwalker.pressure.fleet.allow_pilot(id): return false
	if not _editable(): return false
	var a := actor(applied,id)
	if a.is_empty() or not ActorCatalog.supports(str(a.model),"human"):
		return refuse("This actor cannot be piloted.")
	var prior := live_control(a)
	var control := ActorCatalog.control_for(a)
	control.source = "human"
	control.enabled = true
	var flight: bool = deckwalker.pressure.fleet.enlisted(id)
	if not _commit_control(id,control,false,flight): return false
	# Remember a takeover only after acknowledgement, including a stopped
	# controller. Re-selecting the same pilot must not overwrite the return.
	# Fleet owns its own release. Neither its live policy nor direct control
	# should replace a parked pad's authored controller in a Course or start.
	if not flight and (prior.source != "human" or not prior.enabled): _pilot_returns[id] = prior
	pixel_flight.cancel_experiment()
	_cancel()
	_pilot_instance_id = id
	pilot_slot = host.physical_actor_session.slot_for_instance(id)
	if applied.has("deckwalker"): deckwalker.changed_pilot()
	select_instance(id)
	_sync_roster()
	message = "Piloting %s. Other actors keep their own controllers." % pilot_description()
	if host.paused: message += " Press Play / Pause [P] to enable movement."
	return true


# Deliberate paused Scene/Drive choice. Course actions, inspection and
# transient takeovers use pilot_instance only and cannot rewrite this ID.
func choose_start_pilot(id: int) -> bool:
	if not host.paused: return pilot_instance(id)
	if deckwalker.pressure.fleet.enlisted(id):
		return refuse("Flight pads start parked. Choose another starting pilot and deploy after loading.")
	if not _editable_authored_world() or not pilot_instance(id): return false
	applied.start_pilot = id
	_legacy_start_id = 0
	message = "Pilot #%d · Save start and Test use this instance. Jobs keep their own drivers." % id
	return true


func hand_back_pilot() -> bool:
	var id := pilot_id()
	var a := actor(applied,id)
	if a.is_empty(): return refuse("No human pilot to hand back.")
	pixel_flight.cancel_experiment()
	var control: Dictionary = _pilot_returns.get(id,ActorCatalog.default_control(str(a.model))).duplicate(true)
	if not _pilot_returns.has(id) and control.source == "human":
		# Models without a scripted driver can still coast and be reclaimed.
		control.source = "scripted" if ActorCatalog.supports(str(a.model),"scripted") else "passive"
	# A fallback hand-back changes producer, never the authored starting item.
	control.usable_index = ActorCatalog.control_for(a).usable_index
	# The session gets the prior producer. The starting actor must remain
	# a valid Human in the document, even while a script drives it live.
	if not _commit_control(id,control,true): return false
	_pilot_returns.erase(id)
	message = "Handed #%d back to %s control%s." % [id,control.source,"" if control.enabled else " (decisions stopped)"]
	return true


func set_actor_control(id: int, control: Dictionary) -> bool:
	if not _commit_control(id,control): return false
	_controller_edited(id,control)
	return true


func _controller_edited(id: int, control: Dictionary) -> void:
	_pilot_returns.erase(id)
	if id == applied.get("start_pilot",0) and (control.source != "human" or not control.enabled):
		applied.erase("start_pilot")


func _commit_control(id: int, control: Dictionary, hand_back: bool = false, live_only: bool = false) -> bool:
	if deckwalker.pressure.fleet.enlisted(id) and (not control.get("enabled",false) or control.get("source")!="human"):
		return refuse("Use flight orders or remove this pad in Rules first.")
	# Disabling encounters suspends decisions but retains assigned roles.
	if not deckwalker.pressure.config.is_empty():
		for unit: Dictionary in deckwalker.pressure.config.threats.units:
			if id==unit.id: return refuse("Remove this encounter role in Rules before changing its controller.")
	if not _editable() or host.physical_actor_session == null: return false
	var a := actor(applied,id)
	if a.is_empty(): return refuse("Unknown actor instance.")
	var error := ActorCatalog.control_error(str(a.model),control)
	if not error.is_empty(): return refuse(error)
	if id == pilot_id(): _cancel()
	if not host.physical_actor_session.set_workbench_control(id,control):
		return refuse(host.physical_actor_session.last_error)
	if not live_only and (not hand_back or id != applied.get("start_pilot",0)):
		a.control = control.duplicate(true)
	if id == pilot_id() and (control.source != "human" or not control.enabled):
		_pilot_instance_id = 0
		pilot_slot = -1
	_sync_roster()
	message = "#%d · %s · %s; live pose and resources retained." % [id,control.source,"enabled" if control.enabled else "decisions stopped"]
	return true


func apply_actor_equipment(id: int, usable_index: int) -> bool:
	if not _editable(): return false
	if applied.has("deckwalker") and id == applied.deckwalker.actor:
		return refuse("Choose the starting rack in Deckwalker (Ctrl+Shift+D). Use Cycle to swap live heads.")
	var next := applied.duplicate(true)
	var a := actor(next,id)
	if a.is_empty(): return refuse("Unknown actor instance.")
	var config := ActorCatalog.control_for(a)
	config.usable_index = usable_index
	var error := ActorCatalog.control_error(str(a.model),config)
	if not error.is_empty(): return refuse(error)
	a.control = config
	if not apply(next,true,0,false,not host.paused,{},{},false): return false
	_actor_action = "Re-equipped"
	message = "Preparing starting equipment; live terrain and body poses are retained, controller/resource state restarts."
	return true


func actor_observation(id: int, issue: bool = false) -> Dictionary:
	if host.physical_actor_session == null: return {}
	if issue: return host.physical_actor_session.workbench_policy_observation(id)
	var slot: int = host.physical_actor_session.slot_for_instance(id)
	return host.physical_actor_session._view(slot,false) if slot >= 0 else {}


func submit_actor_policy(id: int, command: Dictionary) -> bool:
	if busy() or host.paused or host.physical_actor_session == null:
		return refuse("Play an installed actor session before submitting a policy action.")
	if not host.physical_actor_session.submit_workbench_policy(id,command):
		return refuse(host.physical_actor_session.last_error)
	message = "Policy command accepted for #%d; consumption remains leased to physical ticks." % id
	return true


func load_mixed_actor_workshop() -> bool:
	if not _editable(true): return false
	var candidate := Setup.builtin(Setup.MIXED_ACTOR_LABEL,session_policy())
	if candidate.is_empty(): return refuse("Mixed Actor Workshop is unavailable.")
	if not apply(candidate,false,0,false,false,{},{},false): return false
	_pending_actor_workshop = true
	return true


func _commit_field(input_viewport: Viewport = null) -> void:
	# Windows retain independent focused fields. Commit the clicked child
	# first, then main X/Y or other pending parent input consumed by its action.
	# Main-window and default callers still visit their viewport exactly once.
	var viewports: Array[Viewport] = [get_viewport()]
	if input_viewport != null and input_viewport != viewports[0]: viewports.push_front(input_viewport)
	for viewport: Viewport in viewports:
		var focus := viewport.gui_get_focus_owner()
		if focus is LineEdit and focus.get_parent() is SpinBox: focus.get_parent().apply()
		if focus != null: focus.release_focus()

func selected_id() -> int:
	return int(applied.get("selected",0))

func model_choice() -> String:
	return _model_ids[_model.selected] if _model.selected >= 0 and _model.selected < _model_ids.size() else Setup.BARREL

func entered_position() -> Vector2:
	return Vector2(_position[0].value,_position[1].value)

func actor(setup_data: Dictionary, id: int) -> Dictionary:
	for a: Dictionary in setup_data.get("actors",[]):
		if int(a.id) == id: return a
	return {}

func toggle_clearance() -> bool:
	if clearance == null:
		clearance = load("res://scripts/workbench_clearance.gd").new()
		clearance.mount(self)
	return clearance.toggle()


func body_state(id: int) -> Dictionary:
	if id <= 0 or host.physical_actor_session == null: return {}
	return host.physical_actor_session.workbench_actor_state(id)

func refuse(reason: String) -> bool:
	message = "Refused · " + reason.trim_prefix("MicroScenario rejected; ")
	return false

func busy(replacing: bool = false) -> bool:
	if not replacing and not adoption_hold.is_empty(): return true
	# A retained aircraft Apply already owns presentation intents and the
	# temporary pause while it waits for the native acknowledgement.
	if pixel_flight.pending.get("operation","") == "apply": return true
	return (host.has_method(&"persistent_operation_allowed") and not str(host.call(&"persistent_operation_allowed","authoring",{})).is_empty()) \
		or not host.pending_microscenario_apply.is_empty() or step_pending or host.simulation_worker.has_failed() \
		or is_flatten_pending() or (paint_editor != null and paint_editor.busy()) \
		or (reciprocal_panel != null and reciprocal_panel.busy()) \
		or (pixelboats != null and pixelboats.persistence.busy())

func flight_apply_intent() -> Dictionary:
	return {"epoch":host._physical_epoch,"generation":host.last_uploaded_world_generation,
		"session":host.physical_actor_session.get_instance_id() if host.physical_actor_session != null else 0,
		"pilot":_pending_pilot_id,"action":_actor_action,"liquid":_liquid_action,"view":_saved_view.duplicate()}

func flight_apply_current(prior: Dictionary) -> bool:
	return _pending_request_serial == 0 and host.pending_microscenario_apply.is_empty() \
		and prior.epoch == host._physical_epoch and prior.generation == host.last_uploaded_world_generation \
		and host.physical_actor_session != null and prior.session == host.physical_actor_session.get_instance_id()

func rollback_flight_apply(prior: Dictionary, resume: bool) -> void:
	# No prepared serial was assigned. The normal completion/refusal path
	# cannot retire the command's labels, selection and reserved Pilot ID.
	if not flight_apply_current(prior): return
	_pending_pilot_id = prior.pilot
	_actor_action = prior.action
	_liquid_action = prior.liquid
	_saved_view = prior.view
	if resume and host.paused and not busy() and host._workbench_frame_error.is_empty() \
			and str(host.tower_context.get("workbench_refusal","")).is_empty() \
			and (pixel_flight.weather == null or not pixel_flight.weather.quarantined):
		toggle_pause()

func persistent_stage_authoring(authoring: Dictionary) -> void:
	_pending_generated = authoring.get("generated_packet",{}).duplicate(true)
	_pending_material_baseline = authoring.get("material_baseline",{}).duplicate(true)
	_pending_retain_generated = false
	_pending_request_serial = int(host.pending_microscenario_apply.get("serial",0))

func persistent_restore_camera(camera: Dictionary) -> void:
	if camera.is_empty(): return
	var origin: Variant = camera.get("origin")
	var size: Variant = camera.get("size")
	if not origin is Array or origin.size() != 2 or not size is Array or size.size() != 2: return
	if not is_finite(float(origin[0])) or not is_finite(float(origin[1])): return
	_zoom = clampi(int(camera.get("zoom",1)),0,ZOOMS.size()-1)
	_select_camera_mode(clampi(int(camera.get("mode",0)),0,2))
	host.current_view_size = Vector2i(clampi(int(size[0]),1,Setup.MAX_CANVAS_SIDE),clampi(int(size[1]),1,Setup.MAX_CANVAS_SIDE))
	host.camera_origin = Vector2(origin[0],origin[1])

# Held owners are idle, not busy. Let a fresh Restore or Load replace them,
# but never feed their unaccepted motion back into edits or pilot changes.
func _held_owner_reason() -> String:
	if not adoption_hold.is_empty(): return adoption_hold
	if not is_instance_valid(host): return "Workbench is not ready."
	if not host.has_method("workbench_mechanical_active"): return ""
	if not host._workbench_frame_error.is_empty(): return host._workbench_frame_error
	if host.workbench_mechanical_active(): return host.workbench_mechanics.fault
	return ""

func _editable(replacing: bool = false) -> bool:
	if not replacing:
		var held := _held_owner_reason()
		if not held.is_empty(): return refuse(held)
	if _mechanical_owner_retired(): return refuse("Structures has retired this native World. Restore start before continuing.")
	if busy(replacing) or applied.is_empty():
		return refuse("Wait for the current owner transaction.")
	return true

func _mechanical_owner_retired() -> bool:
	return host.has_method("workbench_mechanical_replacement_required") \
		and not host.workbench_mechanical_active() and host.workbench_mechanical_replacement_required()

func _mechanical_can_advance() -> bool:
	# A held lease retains custody for Restore start. Its owner no longer
	# pumps intervals, so even a single accepted Step would never complete.
	if not host.has_method("workbench_mechanical_active") or not host.workbench_mechanical_active(): return true
	if host.workbench_mechanics.active(): return true
	var reason: String = host.workbench_mechanics.fault
	return refuse((reason if not reason.is_empty() else "Structures is stopping") + ". Restore start before continuing.")

func _flatten_pressed() -> void:
	if is_flatten_pending():
		cancel_flatten()
		return
	var layer_guard := strata_play_edit_reason()
	if not layer_guard.is_empty():
		refuse("Flatten changes Play material history. " + layer_guard)
		return
	_cancel()
	_flatten_confirmation.popup_centered(Vector2i(550,190))

func open_places() -> void:
	if places == null:
		places = preload("res://scripts/gen_places_dialog.gd").new()
		places.mount(self)
	places.open()

func is_flatten_pending() -> bool:
	return not _flatten_request.is_empty()

func get_flatten_status() -> Dictionary:
	return _flatten_status.duplicate(true)

func _refuse_flatten(reason: String) -> Dictionary:
	refuse(reason)
	_flatten_status = {"status":"failed","reason":reason}
	return {"ok":false,"reason":reason}

func request_flatten(capacity_bytes: int = Setup.CanvasLimits.MATERIAL_BYTES) -> Dictionary:
	if is_instance_valid(frontier) and frontier.queue!=null:
		return _refuse_flatten("Finish Ridgeline and wait for the producer to close before flattening.")

	if host != null and host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active():
		return _refuse_flatten("Flatten cannot capture native coherent-material inventory. Save the authored start or restore it to turn Structures off.")
	if actor_interaction != null: actor_interaction.cancel("flatten")
	var layer_guard := strata_play_edit_reason()
	if not layer_guard.is_empty(): return _refuse_flatten("Flatten changes Play material history. " + layer_guard)
	if host == null or applied.is_empty(): return _refuse_flatten("No native Workbench is installed.")
	if is_flatten_pending(): return {"ok":false,"reason":"Flatten is already preparing."}
	if host.simulation_worker.has_failed():
		return _refuse_flatten("Native owner failed. Save the settled authored start, then restart the application and Load it.")
	if busy(): return _refuse_flatten("Wait for the current owner/paint transaction before Flatten.")
	if paint_editor != null and (paint_editor.dragging or paint_editor.recovery_required()):
		return _refuse_flatten("Finish the paint gesture, or Undo the partial edit, before Flatten.")
	if art_batches != null:
		var executor: RefCounted = art_batches.executor
		if executor.active or executor.waiting or not executor.manual.is_empty() or not executor.manual_inflight.is_empty():
			return _refuse_flatten("Agent drawing is queued or executing. Stop/wait for its native acknowledgement, then retry Flatten.")
	var state: Dictionary = host.simulation_worker.paint_state()
	if bool(state.get("busy",false)) or bool(state.get("art_busy",false)) or bool(state.get("legacy_busy",false)) \
			or bool(state.get("transition_busy",false)):
		return _refuse_flatten("Wait for all native edits and their completion receipts before Flatten.")
	var requested_usec := Time.get_ticks_usec()
	var admitted: Dictionary = host.simulation_worker.material_capture_request(int(state.get("generation",-1)),capacity_bytes)
	if not admitted.get("ok",false): return _refuse_flatten(str(admitted.get("reason","Native material capture refused.")))
	_flatten_request = {"token":int(admitted.token),"generation":int(state.generation),
		"extent":Setup.extent_of(applied),"edits":applied.edits.duplicate(true),"started_usec":requested_usec}
	_flatten_status = {"status":"pending","token":int(admitted.token),"reason":"Capturing native stored materials…"}
	if _flatten_button != null: _flatten_button.text = "Cancel Flatten"
	message = "Flatten · capturing native stored materials; previous history retained until validation completes…"
	return admitted

func cancel_flatten(reason: String = "Flatten cancelled; previous authoring history retained.") -> void:
	if not is_flatten_pending(): return
	if _flatten_request.get("study",false): study.cancelled(reason)
	if host != null and is_instance_valid(host) and host.simulation_worker != null:
		host.simulation_worker.material_capture_cancel(int(_flatten_request.token))
	_flatten_request = {}
	_flatten_status = {"status":"failed","reason":reason}
	if _flatten_button != null: _flatten_button.text = "Flatten / Bake History…"
	message = reason

func _poll_flatten() -> void:
	if not is_flatten_pending(): return
	var poll_usec := Time.get_ticks_usec()
	var captured: Dictionary = host.simulation_worker.material_capture_poll(int(_flatten_request.token))
	var transfer_usec := Time.get_ticks_usec()-poll_usec
	if captured.is_empty(): return
	if not captured.get("ok",false):
		cancel_flatten("Flatten failed · "+str(captured.get("error","Incomplete native material capture.")))
		return
	if int(captured.get("request_token",-1)) != int(_flatten_request.token) \
			or int(captured.get("generation",-1)) != int(_flatten_request.generation) \
			or Setup.extent_of(applied) != _flatten_request.extent or applied.edits != _flatten_request.edits:
		cancel_flatten("Flatten refused · stale native capture or changed authored history.")
		return
	var stage_usec := Time.get_ticks_usec()
	var staged := MaterialBaseline.stage(captured,_flatten_request.extent)
	if staged.has("error"):
		cancel_flatten("Flatten refused · "+str(staged.error))
		return
	var candidate := applied.duplicate(true)
	candidate.edits = []
	var error := Setup.validate(candidate)
	if not error.is_empty():
		cancel_flatten("Flatten refused · "+error)
		return
	if _flatten_request.get("study",false):
		study.complete(captured,staged.baseline,candidate)
		return
	stage_usec = Time.get_ticks_usec()-stage_usec
	var adoption_usec := Time.get_ticks_usec()
	var finished: Dictionary = host.simulation_worker.material_capture_finish(int(_flatten_request.token),true)
	if not finished.get("ok",false):
		cancel_flatten("Flatten refused · "+str(finished.get("reason","Native owner changed.")))
		return
	# The complete validated plane already exists. Only authoring references and
	# history change here; no prepared World, actor API, pause or simulation call.
	_material_baseline = staged.baseline
	if is_instance_valid(frontier) and frontier.raw:
		frontier.raw = false
		if is_instance_valid(frontier.row): frontier.row.hide()

	_generated_active = {}
	applied = candidate
	if paint_editor != null: paint_editor.flattened()
	if art_batches != null:
		art_batches.stop_all("History flattened; pending model responses retired")
		art_batches.executor.canvas_changed()
	_flatten_status = {"status":"complete","reason":"","sha256":_material_baseline.sha256,
		"byte_count":_material_baseline.cells.size(),"extent":_material_baseline.extent,
		"generation":int(captured.generation),"native_generation":captured.get("native_generation",-1),
		"revision":captured.get("revision",-1),"tick":captured.get("tick",-1),
		"authoring_generation":finished.authoring_generation,"capture_usec":captured.get("capture_usec",0),
		"copy_usec":captured.get("copy_usec",0),"native_boundary_usec":captured.get("native_boundary_usec",0),
		# transfer_usec is only the worker-result handoff; native_boundary_usec
		# includes the complete GDScript/native call and owned buffer creation.
		"transfer_usec":transfer_usec,"stage_usec":stage_usec,"adoption_usec":Time.get_ticks_usec()-adoption_usec,
		"total_usec":Time.get_ticks_usec()-int(_flatten_request.started_usec)}
	_flatten_request = {}
	if _flatten_button != null: _flatten_button.text = "Flatten / Bake History…"
	message = "Flattened %s · %d bytes (2/cell). Earlier history discarded; live World unchanged. Save start when ready." % [
		str(_material_baseline.extent),_material_baseline.cells.size()]

func record_pixelboat_experiment_step(snapshot: CyberSimulationSnapshot, joined_liquid: Variant = null) -> void:
	pixelboats.laboratory.record_completed_step(snapshot)
	if is_instance_valid(helm) and helm.trace.enabled: helm.trace.completed()
	if is_instance_valid(goal): goal.completed_step()
	if applied.has("deckwalker"):
		# Structures finishes before the presentation snapshot is adopted.
		var liquid: Dictionary = joined_liquid if joined_liquid!=null else snapshot.lab_context.get("workbench_equipment",{})
		deckwalker.completed_step(liquid)
	if is_instance_valid(route) and applied.has(Setup.ROUTE_EVENTS) and deckwalker.failed.is_empty(): route.completed_step()
	if applied.has("deckwalker"): deckwalker.publish()
	if is_instance_valid(demolition) and demolition.running(): demolition.completed_step()
	if is_instance_valid(run_desk) and run_desk.recorder.recording: run_desk.track_step()



func _exit_tree() -> void:
	if is_instance_valid(run_desk): run_desk.retire()

	pixelboats.shutdown()
	if actor_interaction != null: actor_interaction.cancel("closed")
	cancel_flatten("Flatten cancelled during shutdown; no baseline was adopted.")
	if reciprocal_panel != null: reciprocal_panel.cancel("Workbench exited; experimental generation cancelled.")
	if is_instance_valid(strata): strata.shutdown()

# On edits, build other actors at their actual positions while leaving the
# saved spawn recipe intact. A deliberate restore/load uses saved spawns.
# Machines that start where the document says, and not where one of that number was.
var apply_anew: Array = []

func apply(candidate: Dictionary, preserve: bool = false, reset_id: int = 0,
		convert_liquid_inventory: bool = false, resume_play: bool = false,
		generated_packet: Dictionary = {}, material_baseline: Dictionary = {},
		apply_staged_water: bool = true, pose_overrides: Dictionary = {}, authoring_patch: Dictionary = {},
		retain_layers: bool = false, checkpoint: Dictionary = {}, saved_bodies: Dictionary = {},
		restore_accepted_water: bool = false) -> bool:
	if preserve:
		var held := _held_owner_reason()
		if not held.is_empty() and not (holds != null and holds.continuing):
			# Preserve explicit actor Reset for a cancelled equipment
			# frame, without authorizing an edit or a stale World transfer.
			if not adoption_hold.is_empty() or not host._workbench_frame_allows_reset \
					or reset_id <= 0 or candidate != applied or not pose_overrides.is_empty() \
					or not authoring_patch.is_empty() or convert_liquid_inventory or resume_play:
				return refuse(held)
	if not authoring_patch.is_empty() and not host.simulation_worker.workbench_scope_whole():
		return refuse("Select Whole canvas in Details before a retained authoring patch.")

	if host.get("physical_actor_session") != null and host.physical_actor_session.has_tracked_cargo():
		return refuse("Empty the bucket and wait for the material transfer before changing actors or maps.")

	if OS.has_feature("web") and not CyberWebCapabilities.physics().ok and candidate.get("actors",[]) is Array and not candidate.get("actors",[]).is_empty():
		return refuse("This browser evaluator supports native materials and Water. Actor and vehicle definitions need a qualified Rapier runtime; the current world is retained.")
	if host.has_method("workbench_mechanical_active") and (host.workbench_mechanical_active() or _mechanical_owner_retired()):
		if preserve: return refuse("This operation replaces native ownership. End mechanics / Restore start first; ordinary material painting remains available.")
		# A mechanical restart carries Play only. Prepared decorative Worlds
		# belong to the current Main and cannot be adopted after its teardown.
		if is_instance_valid(strata) and strata.replacement_pending():
			return refuse("End mechanics / Restore start before opening a layered Strata document.")
		if not checkpoint.is_empty() or not saved_bodies.is_empty():
			return refuse("End mechanics / Restore start before opening a voyage. The saved Water and vessel state have not been replaced.")
		# A generator install can replace Main itself. Carry the source of the
		# transaction separately from the immutable, attested material packet.
		if not generated_packet.is_empty() and not _pending_generator_install.is_empty():
			return host.workbench_restart(candidate,generated_packet,material_baseline,restore_accepted_water,
				_name.text,{"generator_install":_pending_generator_install})
		return host.workbench_restart(candidate,generated_packet,material_baseline,restore_accepted_water,"",_carried() if retain_layers else {})
	if not pixel_flight.applying and (not pixel_flight.pending.is_empty() or not pixel_flight._save_name.is_empty()):
		return refuse("Wait for the current aircraft transaction.")
	# Retaining live cells while rebuilding actor ownership would orphan
	# placed frames and mint a second copy of spent starting stock. Cast edits
	# remain available on a freshly restored, unplayed ordinary start.
	if preserve and applied.get("deckwalker",{}).has("industry"):
		var session: Node = host.physical_actor_session
		if not host.paused or session==null or session.tick>0 or session.industry_tick>0:
			return refuse("Use Again before changing the cast or settings. Live Industry stock and machines share the current World.")
	if preserve and not pixel_flight.applying and pixel_flight.has_aircraft(applied):
		return pixel_flight.queue_apply([candidate,preserve,reset_id,convert_liquid_inventory,resume_play,
			generated_packet,material_baseline,apply_staged_water,pose_overrides,authoring_patch,retain_layers,
			checkpoint,saved_bodies,restore_accepted_water])
	if is_instance_valid(strata) and strata.authoring_busy(): return refuse("Finish or stop Strata native authoring before replacing its source.")
	if busy(not preserve): return refuse("Wait for the current owner transaction.")
	var observed: bool = host._owner_gameplay != null
	var request_serial: int = host._microscenario_request_serial+1
	var started_usec: int = Time.get_ticks_usec() if observed else 0
	if not authoring_patch.is_empty() and (not preserve or reciprocal_panel == null \
			or not reciprocal_panel.attests(candidate,authoring_patch)):
		return refuse("Construction history must match the current validated experimental proposal.")
	if preserve and paint_editor != null and paint_editor.recovery_required():
		return refuse("Undo the partial paint edit or Restore start before retaining the live World.")
	if preserve and host.physical_actor_session != null:
		for rig: Variant in host.physical_actor_session._rigs:
			if rig != null and rig.has_method("pixelboat_owns_water") and bool(rig.call("pixelboat_owns_water")):
				return refuse("Bilge all vessel compartments before rebuilding actors while retaining this world. Restore start explicitly resets both the world and its compartments.")
	if preserve:
		if applied.is_empty(): return refuse("No installed session to retain.")
		# A retained request can change ownership/settings, never substitute a
		# different starting paint history for the native cells being copied.
		if authoring_patch.is_empty():
			candidate = candidate.duplicate()
			candidate.edits = applied.edits
	var error := Setup.validate(candidate,not preserve)
	if observed:
		host._owner_gameplay.spawn_phase("authored_validation",started_usec,
			{"accepted":error.is_empty(),"retained_cells":preserve,"actors":candidate.get("actors",[]).size()},request_serial,host)
	if not error.is_empty(): return refuse(error)
	if candidate.has("ambient_authoring"):
		candidate = candidate.duplicate()
		candidate["ambient_authoring"] = AmbientAuthoring.canonicalize(candidate.ambient_authoring)
	if not preserve and not generated_packet.is_empty() \
			and candidate.edits.size() > Setup.native_rectangle_budget():
		return refuse("This installed native runtime cannot reopen that detailed generated start; rebuild its GDExtension.")
	if preserve and art_batches != null and art_batches.executor.active:
		art_batches.executor.stop("Settings changed; finishing current chunk")
		return refuse("Finishing the current drawing chunk; retry after its acknowledgment.")
	if preserve and not generated_packet.is_empty():
		return refuse("Cannot import generated cells while preserving a live session.")
	if not material_baseline.is_empty() and (preserve or not generated_packet.is_empty()):
		return refuse("A standalone material baseline requires a fresh authored-start construction.")
	var generation := {}
	var material_packet := {}
	if not material_baseline.is_empty():
		error = MaterialBaseline.validate_document(candidate,material_baseline)
		if not error.is_empty(): return refuse(error)
		material_packet = MaterialBaseline.native_packet(material_baseline,candidate.edits)
	if not generated_packet.is_empty():
		var meta := GeneratedMaps.provenance(generated_packet)
		error = GeneratedMaps.valid_provenance(meta,Setup.extent_of(candidate))
		if not error.is_empty(): return refuse(error)
		if not generated_packet.get("cells") is PackedByteArray or \
				GeneratedMaps.digest(generated_packet.cells) != meta.sha256:
			return refuse("Generated material bytes changed after preview.")
		generation = GeneratedMaps.native_packet(meta,generated_packet.cells,candidate.edits)
	var runs := []
	if not preserve and generation.is_empty() and material_packet.is_empty():
		var recipe := Setup.rectangles(candidate)
		if recipe.has("error"): return refuse(recipe.error)
		runs = recipe.runs
		if runs.size() / 5 > Setup.native_rectangle_budget():
			return refuse("This installed native runtime cannot reopen that detailed authored start; rebuild its GDExtension.")
	# Retained authoring transfers the current native cells. Stamp replay and
	# its rectangle limit apply only when constructing an authored start.
	var definitions_started_usec: int = Time.get_ticks_usec() if observed else 0
	var definitions := Setup.physical_definitions(candidate)
	if not checkpoint.is_empty():
		if preserve or not host.paused: return refuse("Pause before restoring a live voyage into a fresh owner.")
		if saved_bodies.size() != definitions.size(): return refuse("Voyage actor roster differs from its saved setup.")
		for definition: Dictionary in definitions:
			var saved: Dictionary = saved_bodies.get(int(definition.instance_id),{})
			if str(saved.get("model","")) != str(definition.model) or not saved.get("parts") is Array or saved.parts.is_empty():
				return refuse("Voyage physical actor identity is incomplete.")
			definition.position = saved.parts[0].get("position",Vector2.INF)
			definition.retained_parts = saved.parts.duplicate(true)
			if saved.has("boat"): definition.pixelboat_state = saved.boat.duplicate(true)
	if preserve:
		for a: Dictionary in definitions:
			if int(a.instance_id) == reset_id or int(a.instance_id) in apply_anew: continue
			if host.physical_actor_session != null:
				var existing_pose: Dictionary = host.physical_actor_session.capture_workbench_assembly(int(a.instance_id))
				if not str(existing_pose.get("pose_error","")).is_empty():
					return refuse("Cannot retain #%d: %s Reset that actor before changing the composition." % [int(a.instance_id),str(existing_pose.pose_error)])
			if pose_overrides.has(int(a.instance_id)):
				var pose: Dictionary = pose_overrides[int(a.instance_id)]
				a.position = pose.position
				a.retained_parts = pose.retained_parts.duplicate(true)
				continue
			var state := body_state(int(a.instance_id))
			if not state.is_empty():
				a.position = state.position
				if state.get("retained_parts",[]).size() > 1:
					a.retained_parts = state.retained_parts.duplicate(true)
				else:
					a.retained_motion = {"rotation":state.rotation,"linear_velocity":state.linear_velocity,
						"angular_velocity":state.angular_velocity}
					if a.has("pixelflyers"):
						var prepared := ActorCatalog.definition(str(a.model),a.pixelflyers)
						a.retained_motion.linear_velocity = FlightWorkbench.Structure.velocity_after_com_shift(state.linear_velocity,float(state.angular_velocity),float(state.rotation),state.center_of_mass,prepared.parts[0].center_of_mass)
		_saved_view = {"origin":host.camera_origin,"size":host.current_view_size}
	else:
		_saved_view.clear()
	if observed:
		host._owner_gameplay.spawn_phase("actor_recipe_and_retained_motion",definitions_started_usec,
			{"actors":definitions.size(),"reset_id":reset_id},request_serial,host)
	if art_batches != null: art_batches.executor.canvas_changed(false)
	_cancel()
	# Publish the current owner view before preparation captures its settings
	# revision; the first rendered frame must not invalidate startup construction.
	host.update_worker_frame_state()
	var retained_selection := {}
	# A deliberate marine scenario/voyage installs its own selected law. Do not
	# restore another scene's staged solver over that accepted native policy.
	# Retained edits and Restore keep the current owner's unsubmitted controls.
	var fresh_marine := not preserve and not restore_accepted_water and candidate.get("pixelboats") is Dictionary
	if not apply_staged_water and not applied.is_empty() and not fresh_marine and _liquids != null:
		retained_selection = {"policy":_liquids.requested_policy.duplicate(),
			"normalize":_liquids.normalize_water.button_pressed,"geometry":_liquids.geometry_picker.selected,
			"dirty":_liquids._dirty}
	var water: Dictionary = {} if preserve else districts.tend_water(candidate,apply_staged_water,restore_accepted_water,retained_selection)
	if not water.is_empty(): retained_selection = water.selection
	if observed:
		host._owner_gameplay.spawn_phase("workbench_request_assembly",started_usec,
			{"retained_cells":preserve,"authored_runs":runs.size()/5,
			"authored_runs_memo_hit_flag":Setup.last_rectangles_memo_hit if not runs.is_empty() else -1},request_serial,host)
	var ok: bool = host.workbench_apply(candidate,definitions,runs,Setup.extent_of(candidate),
		PackedInt32Array(candidate.liquid_policy),candidate.normalize,int(candidate.rule_radius),
		str(candidate.response),preserve,convert_liquid_inventory,resume_play,generation,material_packet,apply_staged_water,authoring_patch,{},checkpoint,restore_accepted_water,water.get("options",{}))
	if not ok: return refuse(host.microscenario_error)
	_pending_staged_liquid_selection = retained_selection
	_pending_generated = generated_packet.duplicate(true)
	_pending_material_baseline = material_baseline.duplicate(false)
	_pending_retain_generated = preserve
	_pending_places_save_path = ""
	_pending_request_serial = int(host.pending_microscenario_apply.serial)
	_test_replacement_serial = _pending_request_serial if not preserve and not applied.is_empty() else 0
	if preserve or retain_layers: _same_document_serial = _pending_request_serial
	districts.water_asked(water,_pending_request_serial)
	pixel_flight.replacement_submitted(_pending_request_serial,preserve)
	if is_instance_valid(strata): strata.play_apply_submitted(_pending_request_serial,preserve or retain_layers)
	return true

func install_generated_start(candidate: Dictionary, packet: Dictionary) -> bool:
	if busy(): return refuse("Wait for the current native-owner transaction.")
	if packet.is_empty() or not _generated_dialog.attests(packet):
		return refuse("Generated map is not the current verified native preview; regenerate first.")
	# Explicit dialog confirmation is the only replacement path. No partial
	# native writes occur before the owner's acknowledged prepared commit.
	_pending_generator_install = _generated_dialog.install_kind()
	if not apply(candidate,false,0,false,false,packet):
		_pending_generator_install = ""
		return false
	message = "Installing verified GEN-007 terrain… " + water_lab.AUTHORED_WATER_SCOPE
	return true

# A replacement gets a new destination even if the previous map used the
# same seed and has not yet been saved. Save checks availability again.
func _unused_generated_name(kind: String, seed: int) -> String:
	return unused_start_name("%s-%d" % [kind,seed])

func unused_start_name(base: String) -> String:
	var label := base
	var copy := 1
	while label.nocasecmp_to(_name.text)==0 or FileAccess.file_exists(Setup._path(label)):
		copy += 1
		label = "%s-%d" % [base,copy]
	return label


# The liquid laws a new map takes over from this session. The Kettle only borrows its own.
func session_policy() -> PackedInt32Array:
	var own: PackedInt32Array = districts.lent_policy()
	return PackedInt32Array(applied.liquid_policy) if own.is_empty() else own

func new_canvas() -> bool:
	if _liquids == null or _liquids.bridge == null: return refuse("Native policy interface unavailable.")
	if not applied.is_empty() and not host.simulation_worker.has_failed() and not _editable(true): return false
	var size := Vector2i(int(_extent[0].value),int(_extent[1].value))
	var policy: PackedInt32Array = _liquids.bridge.default_liquid_policy() if applied.is_empty() else session_policy()
	if applied.is_empty(): policy = _owner_test_policy(policy)
	var candidate := Setup.fresh(policy,size)
	if not applied.is_empty(): candidate.rule_radius = int(applied.rule_radius)
	if host.simulation_worker.has_failed() or (host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active()): return host.workbench_restart(candidate)
	return apply(candidate,false,0,false,false,{},{},applied.is_empty())

# Owner-approved launch configuration (2026-12-04): --workbench starts with
# PressureFlow Water (cached_dormant, as in the owner's water-silly setup).
# main.gd pairs it with PF bulk, ballistic pour 8 and inertia. Other entry
# points and an already applied Water policy retain their selected law.
func _owner_test_policy(base: PackedInt32Array) -> PackedInt32Array:
	if not OS.get_cmdline_user_args().has("--workbench"): return base
	# Exact #922 initial-policy guard: Wave rides the FreeMass carrier.
	if bool(host.workbench_water_options.get("workbench_wave_flow", false)): return base
	for choice: Dictionary in _liquids.bridge.liquid_policy_assignment_choices(base, Setup.WATER):
		if str(choice.get("family", "")) == "pressure_flow_v1" and str(choice.get("variant", "")) == "cached_dormant" 				and bool(choice.get("accepted", false)):
			return PackedInt32Array(choice.request)
	return base

func load_water_comparison(scene_id: String) -> bool:
	if not _editable(true): return false
	if _liquids == null or _liquids.bridge == null: return refuse("Native policy interface unavailable.")
	var policy: PackedInt32Array = _liquids.requested_policy
	if policy.is_empty(): policy = PackedInt32Array(applied.liquid_policy)
	var checked: Dictionary = _liquids.bridge.validate_liquid_policy(policy)
	if not checked.get("accepted",false): return refuse(str(checked.get("refusal",{})))
	var candidate := WaterComparisonScenes.create(scene_id,policy)
	if candidate.is_empty(): return refuse("Unknown Water comparison scene.")
	candidate.rule_radius = maxi(int(candidate.rule_radius),int(checked.receipt.get("minimum_rule_radius",2)))
	# Explicit Load resets the authored scene with the requested law/tuning.
	# It never silently chooses a solver or modifies another law's options.
	if not apply(candidate): return false
	_pending_water_comparison = scene_id
	message = "Preparing Water comparison scene with requested solver / tuning…"
	return true

func _editable_authored_world() -> bool:
	if not _editable(): return false
	var reason := authored_world_change_block_reason()
	return true if reason.is_empty() else refuse(reason)

func authored_world_change_block_reason() -> String:
	if is_instance_valid(architecture_lab) and architecture_lab.authoring_busy():
		return "Wait for the current Architecture action before changing the authored World."
	return art_batches.history_block_reason() if is_instance_valid(art_batches) else ""

func load_material_audition_demo(scene_id: String) -> Dictionary:
	if not _editable(): return {"ok":false,"error":message}
	var reason := authored_world_change_block_reason()
	if not reason.is_empty(): return {"ok":false,"error":reason}
	if _liquids == null or _liquids.bridge == null:
		return {"ok":false,"error":"Native policy interface unavailable."}
	var policy: PackedInt32Array = PackedInt32Array(applied.get("liquid_policy",[]))
	if policy.is_empty(): policy = _liquids.bridge.default_liquid_policy()
	var candidate: Dictionary = preload("res://scripts/workbench_material_audition_scenes.gd").create(scene_id,policy)
	if candidate.is_empty(): return {"ok":false,"error":"Unknown material audition scene."}
	if not apply(candidate,false,0,false,false,{},{},false): return {"ok":false,"error":message}
	_pending_material_demo = scene_id
	message = "Installing material audition scene. Previous scene and its session profile are replaced."
	return {"ok":true,"status":"pending","scene_id":scene_id}

func set_simulation_scope(mode: String, margin: Vector2i = Vector2i(128,128)) -> bool:
	return simulation_scope.select(self,mode,margin)

func installed(candidate: Dictionary) -> void:
	var installed_request_serial := int(host.pending_microscenario_apply.get("serial",0))
	var matched_request := _pending_request_serial > 0 and _pending_request_serial == installed_request_serial
	var retained_cells := _pending_retain_generated and matched_request
	# Submission can still fail native preparation. Only the acknowledged
	# replacement of this World ends a Test attempt, even for identical maps.
	if installed_request_serial > 0 and installed_request_serial == _test_replacement_serial:
		test_play.replaced()
	_test_replacement_serial = 0
	simulation_scope.installed(host,retained_cells)
	var retained_flight_view := not _saved_view.is_empty()
	var selected_material: int = int(candidate.material)
	# Retained-cell settings replace the native owner, not the user's paint
	# choice. The authored setup's smaller material field cannot represent every
	# admitted native palette ID. Bind retention to the acknowledged request;
	# fresh Load/Restore still select the authored candidate's material.
	if _pending_retain_generated and _pending_request_serial > 0 \
			and _pending_request_serial == int(host.pending_microscenario_apply.get("serial",0)) \
			and paint_editor != null and paint_editor.material_id in host.simulation_worker.paint_materials():
		selected_material = paint_editor.material_id
	var generator_install := _pending_generator_install if installed_request_serial == _pending_request_serial \
		and installed_request_serial > 0 and not _pending_generated.is_empty() else ""
	_pending_generator_install = ""
	var new_generation := generator_install in ["architecture","generated"]
	var authored_load := generator_install=="saved" or (_authored_load_notice_serial > 0 \
		and _authored_load_notice_serial == installed_request_serial)
	_authored_load_notice_serial = 0
	if host._owner_gameplay != null:
		host._owner_gameplay.spawn_phase("owner_installed",0,
			{"actor_count":candidate.actors.size(),"selected_actor":candidate.selected,
			"native_tick":host.latest_snapshot.tick_index if host.latest_snapshot != null else -1},
			int(host.pending_microscenario_apply.get("serial",-1)),host)
	if art_batches != null: art_batches.executor.canvas_changed()
	_pending_request_serial = 0
	set_ambient_overlay(0, false)
	if not retained_cells:
		_pilot_returns.clear()
	else:
		for id: int in _pilot_returns.keys():
			var before := actor(applied,id)
			var after := actor(candidate,id)
			if before.is_empty() or after.is_empty() or before.model != after.model \
					or ActorCatalog.control_for(after).source != "human":
				_pilot_returns.erase(id)
	if not retained_cells:
		_places_save_path = _pending_places_save_path if matched_request else ""
	_pending_places_save_path = ""
	if not _pending_retain_generated:
		_generated_active = _pending_generated.duplicate(true)
		_material_baseline = _pending_material_baseline.duplicate(false)
	if new_generation:
		_name.text = _unused_generated_name(generator_install,int(_generated_active.recipe.seed))
		_generated_save_name = ""
	elif generator_install=="saved":
		_generated_save_name = _name.text
	_pending_generated.clear()
	_pending_material_baseline.clear()
	_pending_retain_generated = false
	var previously_had_actors: bool = not applied.get("actors",[]).is_empty()
	applied = candidate.duplicate(true)
	applied.erase(PaintContext.KEY)
	if document_id.is_empty() or installed_request_serial <= 0 or installed_request_serial != _same_document_serial:
		document_id = Crypto.new().generate_random_bytes(16).hex_encode()
		_carried_versions = {}
	_same_document_serial = 0
	if is_instance_valid(foreground):
		foreground.install(applied.get("structures",{}).get("foreground",[]),true)
	pixel_flight.installed.call_deferred(retained_flight_view,installed_request_serial)
	if is_instance_valid(strata): strata.play_installed()
	# List presentation never owns input. An explicit request (including a
	# voyage's Observer = 0) wins over both a live edit and a fresh document.
	# Legacy v2 starts put the preferred Human in selected. A non-pilotable
	# selection still allows the original first-enabled-Human default.
	var initial_cast := not retained_cells or not previously_had_actors
	var choose_initial := _pending_pilot_id < 0 and initial_cast
	var desired_pilot := _pilot_instance_id
	if _pending_pilot_id >= 0:
		desired_pilot = _pending_pilot_id
	elif choose_initial:
		desired_pilot = int(applied.get("start_pilot",applied.selected))
	_pending_pilot_id = -1
	_pilot_instance_id = 0
	pilot_slot = -1
	if host.physical_actor_session != null:
		var desired := actor(applied,desired_pilot)
		if not desired.is_empty() and ActorCatalog.control_for(desired).source == "human" and ActorCatalog.control_for(desired).enabled:
			_pilot_instance_id = desired_pilot
		elif choose_initial and not applied.has("start_pilot"):
			for a: Dictionary in applied.actors:
				if ActorCatalog.control_for(a).source == "human" and ActorCatalog.control_for(a).enabled:
					_pilot_instance_id = int(a.id)
					break
		# A retained selection or legacy preferred Human can be a newly
		# enrolled pad. All pads require departure clearance after install.
		for pad: Dictionary in applied.get("deckwalker",{}).get("pressure",{}).get("fleet",{}).get("units",[]):
			_pilot_returns.erase(int(pad.id))
			if _pilot_instance_id == pad.id:
				var runner := actor(applied,int(applied.deckwalker.actor))
				var control := ActorCatalog.control_for(runner)
				_pilot_instance_id = int(runner.id) if control.source == "human" and control.enabled else 0
		pilot_slot = host.physical_actor_session.slot_for_instance(_pilot_instance_id)
	if initial_cast: _legacy_start_id = 0 if applied.has("start_pilot") else pilot_id()
	if host.workbench_toggle_hold: _cancel()
	var roster_choice := _model.selected
	_model.clear()
	_model_ids = _compact_model_ids()
	for model_id: String in _model_ids: _model.add_item(ActorCatalog.entry(model_id).get("name",model_id))
	_model.select(clampi(roster_choice,0,_model.item_count-1))
	_fill_roster()
	_reload_rollback.clear()
	var policy: Dictionary = host.tower_context.get("liquid_solver_policy",{})
	if policy.has("envelope"): applied.liquid_policy = Array(policy.envelope)
	if _pending_staged_liquid_selection.is_empty():
		_liquids.requested_policy = PackedInt32Array(applied.liquid_policy)
		_liquids._dirty = false
		_liquids.geometry_picker.select(1 if int(applied.rule_radius) == 3 else 0)
		_liquids.normalize_water.set_pressed_no_signal(false)
	else:
		_liquids.requested_policy = _pending_staged_liquid_selection.policy
		_liquids._dirty = bool(_pending_staged_liquid_selection.dirty) or _liquids.requested_policy != PackedInt32Array(applied.liquid_policy)
		_liquids.geometry_picker.select(int(_pending_staged_liquid_selection.geometry))
		_liquids.normalize_water.set_pressed_no_signal(bool(_pending_staged_liquid_selection.normalize))
	_pending_staged_liquid_selection.clear()
	if host.pending_microscenario_apply.get("workbench_adopt_marine_controls",false):
		water_spray.adopt_marine_construction(host.microscenario_liquid_setup)
	if host.pending_microscenario_apply.get("workbench_adopt_authored_law",false):
		host.workbench_water_options.workbench_wave_flow = false
		water_spray._wave.set_pressed_no_signal(false)
		water_spray._update_wave_controls()
		water_spray._sync_studio_solver()
	_liquids._refresh_choices()
	var foundry: bool = _material_baseline.get("sha256","")==FoundryMeters.BASELINE
	if foundry and authored_load and not retained_cells:
		# The V2.5 copies stored Sand, even though the map opened with Oil.
		if selected_material==2 and int(candidate.brush)==2: selected_material=16
	var had_view := not _saved_view.is_empty()
	if had_view:
		host.camera_origin = _saved_view.origin
		host.current_view_size = _saved_view.size
		_saved_view.clear()
	elif generator_install=="architecture" or (foundry and not retained_cells):
		_select_camera_mode(2)
		_set_view(Vector2.ZERO,Setup.extent_of(applied))
	else:
		_select_camera_mode(0)
		_zoom = 1
		host.current_view_size = ZOOMS[_zoom]
		host.camera_origin = Vector2.ZERO
	var size := Setup.extent_of(applied)
	_extent[0].value = size.x
	_extent[1].value = size.y
	for axis: int in 2: _position[axis].max_value = size[axis]-1
	if paint_editor == null: _material.select(Setup.MATERIALS.find(int(applied.material)))
	_brush.set_value_no_signal(applied.brush)
	_requested_response = applied.response
	_response.select(Setup.RESPONSES.find(_requested_response))
	fire_enabled = applied.fire
	_fire.set_pressed_no_signal(fire_enabled)
	_stream.set_pressed_no_signal(false)
	_instances.clear()
	_instances.add_item("Observer",0)
	for a: Dictionary in applied.actors:
		_instances.add_item("%d · %s" % [int(a.id),str(a.model).capitalize()],int(a.id))
	select_instance(selected_id(),true,not initial_cast)
	if not applied.source.is_empty():
		host.workbench_source(Vector2i(applied.source[0],applied.source[1]),int(applied.source[2]),"configure")
	if not had_view and applied.actors.any(func(a:Dictionary)->bool:return str(a.model).begins_with("pixeltank_")):
		set_camera(2)

	if not _pending_water_comparison.is_empty():
		_name.text = "water-" + _pending_water_comparison
		_select_camera_mode(2)
		set_camera(2)
	equipment.installed(applied)
	for i: int in 3:
		host.world_shader.set_shader_parameter("rigid_body_data_%d" % i,Vector4(-1000,-1000,0,0))
	host.update_worker_frame_state()
	if paint_editor != null:
		paint_editor.installed()
		paint_editor.select_material(selected_material)
		_material.select(_material.get_item_index(selected_material))
	# Refreshing PAINT publishes its own tool status. The acknowledged native
	# installation, actor action and inventory receipt must remain the common
	# Workbench status after that refresh.
	var rounded_on_apply: bool = _liquid_action and bool(candidate.normalize)
	if not _actor_action.is_empty():
		_reveal_selected()
		var state := body_state(selected_id())
		message = "%s %s #%d at %s (session %d)." % [_actor_action,str(state.get("model","")).capitalize(),
			selected_id(),str(state.get("position","?")),host._physical_epoch]
		_actor_action = ""
	elif _liquid_action:
		_liquid_action = false
		message = "Liquid settings applied."
	elif OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
		message = ("Generated native terrain installed. Paint materials, explore Water Lab and save the authored start."
			if not _generated_active.is_empty() else
			"Paint materials, use Play / Pause or Step, and configure Water in Water Lab.")
	else:
		message = ("Generated native terrain installed. Place a flyer to explore; save the authored start when ready."
			if not _generated_active.is_empty() else
			"Use Pilot to switch control." if pilot_id()>0 else "Select an actor to pilot, or use Place model to add one.")
	var receipt: Dictionary = host.tower_context.get("liquid_construction_receipt",{}).get("workbench_conversion",{})
	message += _inventory_report(receipt,rounded_on_apply)
	if not _pending_water_comparison.is_empty():
		var scene := WaterComparisonScenes.description(_pending_water_comparison)
		message = "%s · %s" % [str(scene.get("label","Water comparison")),str(scene.get("help",""))]
		message += _inventory_report(receipt,rounded_on_apply)
		_pending_water_comparison = ""
	if _pending_actor_workshop:
		_pending_actor_workshop = false
		_name.text = Setup.MIXED_ACTOR_LABEL
		_select_camera_mode(2)
		set_camera(2)
		message = "Mixed Actor Workshop ready. Play, inspect an NPC, Pilot inspected, then Hand back. Paint remains available."
	if not _pending_track_course.is_empty():
		_name.text = _pending_track_course
		_pending_track_course = ""
		set_camera(2)
		message = "Track course ready. Pilot the selected crawler or edit the terrain."
	if not _pending_sandbox_demo.is_empty():
		_name.text = "actor-sandbox-" + _pending_sandbox_demo
		_select_camera_mode(2)
		set_camera(2)
		message = "%s ready · %d physical actors. Play to grab a part or paint; Pause to place / rotate an assembly." % [_pending_sandbox_demo.capitalize(),applied.actors.size()]
		_pending_sandbox_demo = ""
	if not _pending_material_demo.is_empty():
		var scene := preload("res://scripts/workbench_material_audition_scenes.gd").description(_pending_material_demo)
		_name.text = "materials-" + _pending_material_demo
		_select_camera_mode(2)
		set_camera(2)
		if scene.has("selected_material") and paint_editor != null:
			_brush.value = int(scene.get("brush",2))
			paint_editor.select_material(int(scene.selected_material))
		message = "%s · %s" % [str(scene.get("label","Material audition")),str(scene.get("help",""))]
		_pending_material_demo = ""
	if not _pending_ambient_example.is_empty():
		_name.text = _pending_ambient_example
		_pending_ambient_example = ""
		_select_camera_mode(2)
		set_camera(2)
		message = "Ambient scene ready. Play, paint Oil or Water nearby, inspect decisions, and edit Behaviour profile. Save stores the authored profile; runtime timers restart on reopen."
	if new_generation:
		message = "%s · Installed %d × %d. Save start to keep this map." % [_name.text,size.x,size.y]
	elif authored_load:
		message = "Loaded authored start · %s. Applied Water: %s. %s" % [
			_name.text,_water_identity(host.tower_context),water_lab.AUTHORED_WATER_SCOPE]
	if is_instance_valid(_actor_panel):
		if not retained_cells: _actor_panel.document_replaced()
		_actor_panel.refresh(true)
	if scene_composer != null: scene_composer.installed(retained_cells)
	if reciprocal_panel != null: reciprocal_panel.native_installed(candidate)
	pixelboats.installed()
	fieldwork.installed()
	wideworld.installed(installed_request_serial,retained_cells)
	districts.installed(installed_request_serial,retained_cells)
	frontier.installed(installed_request_serial,retained_cells)

	yard.installed(installed_request_serial)
	# Consume one initial view after the document has been installed. An
	# explicit art destination takes precedence over the general Scene switch.
	if _start_in_worldsmith:
		_open_worldsmith_when_ready()
	if _start_in_patterns:
		open_patterns.call_deferred()
	elif _start_in_paint:
		navigator.goto.call_deferred("paint")
	elif _start_in_scene:
		workspace_layout.open_scene.call_deferred(_start_in_drive)
	_start_in_scene = false
	_start_in_paint = false
	_start_in_patterns = false

	route.installed()
	deckwalker.installed()
	if not foundry and is_instance_valid(_foundry_meters):
		_foundry_meters.detach()
		_foundry_meters=null
	if foundry and not retained_cells and not had_view:
		if not is_instance_valid(_foundry_meters):
			_foundry_meters=FoundryMeters.new()
			_foundry_meters.attach(self)
		elif authored_load and not workspace_layout.canvas_only:
			workspace_layout.toggle_canvas()
	if candidate.has(PaintContext.KEY) and not retained_cells:
		PaintContext.restore(self,candidate[PaintContext.KEY])
	# Queue after the initial workspace choice. Later map loads stay in play.
	if _start_in_playbook:
		_start_in_playbook = false
		open_playbook.call_deferred()


	if not OS.get_environment("MAT_AUDITION_LAUNCHER_RECEIPT").is_empty():
		preload("res://tests/support/material_audition_launcher_witness.gd").attach(self)
	_report_launch_admission()

func _report_launch_admission() -> void:
	if _launch_admission_emitted or not "--workbench" in OS.get_cmdline_user_args(): return
	if host == null or host.latest_snapshot == null or host.simulation_worker == null: return
	var generation := int(host.latest_snapshot.render_world_generation)
	if generation <= 0 or applied.is_empty(): return
	_launch_admission_emitted = true
	var extent := Setup.extent_of(applied)
	print("STRATA_WORKBENCH_LAUNCH_ADMITTED " + JSON.stringify({
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"workbench_script":get_script().resource_path,
		"world_generation":generation,
		# Godot's RefCounted identity can have its signed 64-bit high bit set.
		# Text preserves every bit across JSON readers; zero remains invalid.
		"worker_id":str(host.simulation_worker.get_instance_id()),
		"extent":[extent.x,extent.y],
		"strata_enabled":is_instance_valid(strata) and strata.enabled(),
	}))


func _material_counts(counts: Dictionary) -> String:
	var names := PackedStringArray()
	var ids := counts.keys()
	ids.sort()
	for id: Variant in ids:
		var cells := int(counts[id])
		if cells > 0: names.append("%d %s" % [cells,host.material_name(int(id))])
	return ", ".join(names)


func _inventory_report(receipt: Dictionary, rounded_on_apply: bool) -> String:
	if receipt.is_empty(): return ""
	var halo := int(receipt.get("preserved_halo_cells",0))
	var clipped := int(receipt.get("clipped_material_cells",0))
	var losses := PackedStringArray()
	if clipped > 0:
		losses.append("%d cells beyond reserved storage (%s, %d visible Water units)" % [
			clipped,_material_counts(receipt.clipped_materials),int(receipt.clipped_visible_water)])
	# State can also be clipped from an Empty cell or gas compartment. These
	# counts are separate from the material ledger. Each clipped subset is
	# annotated on its total rather than counted twice.
	for field: Array in [["water_overfill","%d pressure overfill units"],["gas_amount","%d gas units"],
			["inertial_cells","inertial state in %d cells"],["pressure_flow_cells","pressure flow in %d cells"]]:
		var total := int(receipt.get("discarded_"+field[0],0))
		var beyond := int(receipt.get("clipped_"+field[0],0))
		if total > 0:
			var loss: String = field[1] % total
			if beyond > 0: loss += " (%d beyond storage)" % beyond
			losses.append(loss)
		elif beyond > 0:
			losses.append(field[1] % beyond + " beyond storage")
	if receipt.get("clipped_thermal_cells",0):
		losses.append("thermal state in %d cells beyond storage" % int(receipt.clipped_thermal_cells))
	if receipt.get("clipped_gas_labels",0):
		losses.append("%d gas labels beyond storage" % int(receipt.clipped_gas_labels))
	var added := int(receipt.get("normalization_produced",0))
	var removed := int(receipt.get("normalization_consumed",0))
	if not receipt.get("requested",false) and not rounded_on_apply and not added and not removed and halo == 0 and losses.is_empty(): return ""
	var report := " Water quantity %d → %d." % [int(receipt.water_before),int(receipt.water_after)]
	if rounded_on_apply or added or removed: report += " Rounding added %d and removed %d Water units." % [added,removed]
	if halo > 0:
		report += " Kept %d cells outside the canvas (%s), including %d visible Water units." % [
			halo,_material_counts(receipt.preserved_halo_materials),int(receipt.preserved_halo_visible_water)]
	if not losses.is_empty(): report += " Discarded " + ", ".join(losses) + "."
	return report


func applied_water_label() -> String:
	var law := _water_identity(host.tower_context)
	if law.begins_with("Wave Flow"): return "Wave Flow"
	if "pressure" in law.to_lower(): return "PressureFlow"
	if law.begins_with("freemass/"): return "FreeMass"
	return law.trim_suffix("/default")


func _water_identity(context: Dictionary) -> String:
	if bool(context.get("wave_flow",{}).get("enabled",false)):
		return "Wave Flow (FreeMass carrier)"
	for assignment: Dictionary in context.get("liquid_solver_policy",{}).get("assignments",[]):
		if int(assignment.material)==CyberCellWorld.WATER:
			return "%s/%s" % [str(assignment.applied_family).trim_suffix("_v1"),assignment.applied_variant]
	return "pending"


func _update_status_minimum_height() -> void:
	# Status text refreshes independently of native publication and can wrap
	# from one line to two after a selection, edit or owner receipt. Reserve
	# both lines so that this ordinary update cannot move the canvas/camera
	# between two otherwise identical submitted frames. Recompute from the
	# effective theme so accessibility text scaling keeps its actual metrics.
	var font: Font = _status.get_theme_font("font")
	var line_height: float = font.get_height(_status.get_theme_font_size("font_size"))
	_status.custom_minimum_size.y = ceilf(line_height * 2.0 + _status.get_theme_constant("line_spacing"))
	_performance.custom_minimum_size.y = _status.custom_minimum_size.y

func _refresh_performance(context: Dictionary) -> void:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var now := Time.get_ticks_usec()
	if snapshot == null:
		_performance.text = "FPS %.0f · frame %.2f ms · waiting for simulation performance" % [Engine.get_frames_per_second(),host.frame_time_ms]
		_performance.tooltip_text = _performance.text
		_performance_started_usec = 0
		_performance_tick_hz = -1.0
		_performance_was_stopped = true
		return
	var generation := snapshot.render_world_generation
	var tick := snapshot.tick_index
	var backend := snapshot.backend_name
	var reset := generation != _performance_generation or backend != _performance_backend or tick < _performance_tick
	var stopped: bool = host.paused or snapshot.simulation_failed or not host.pending_microscenario_apply.is_empty()
	if reset or stopped or _performance_was_stopped or _performance_started_usec == 0:
		_performance_generation = generation
		_performance_backend = backend
		_performance_tick = tick
		_performance_started_usec = now
		_performance_tick_hz = 0.0 if stopped else -1.0
	elif now - _performance_started_usec >= 1000000:
		# Actual completed ticks per wall second, as in Engine Lab capture. A
		# World replacement or pause starts a new sample instead of mixing owners.
		_performance_tick_hz = float(tick-_performance_tick)*1000000.0/float(now-_performance_started_usec)
		_performance_tick = tick
		_performance_started_usec = now
	_performance_was_stopped = stopped
	var rate := "sampling" if _performance_tick_hz < 0.0 else "%.1f Hz" % _performance_tick_hz
	var request := "Auto" if snapshot.native_worker_request <= 0 else str(snapshot.native_worker_request)
	var workers := "%s requested / %d capacity" % [request,snapshot.scheduler_thread_capacity_hint]
	var participation := snapshot.native_worker_participation
	if not participation.is_empty() and int(participation.get("world_generation",-1)) == generation:
		workers += " / %d observed at tick %d" % [int(participation.get("workers_observed",0)),int(participation.get("completed_tick",-1))]
	if not backend.begins_with("native-"): workers = "scalar owner" if backend == "gdscript-serial-fallback" else backend
	_performance.text = "FPS %.0f · frame %.2f ms · %s %s · tick %.2f ms · worker step %.2f ms · Water %s\nRender exchange %.2f ms · snapshot copy %.2f ms · upload %.2f ms · workers %s" % [
		Engine.get_frames_per_second(),host.frame_time_ms,backend,rate,snapshot.simulation_time_ms,snapshot.worker_step_time_ms,_water_identity(context),
		snapshot.render_exchange_time_ms,snapshot.snapshot_copy_time_ms,host.upload_time_ms,workers]
	if simulation_scope.mode != "whole" or _details.visible:
		var area := simulation_scope.describe(self)
		if simulation_scope.mode != "whole": _performance.text = area+" · "+_performance.text
	var detail := _performance.text
	if size.x < 1250.0 * float(workspace_layout.text_scale)/100.0:
		_performance.text = "FPS %.0f · frame %.1f ms · %s %s · tick %.2f ms · workers %s" % [Engine.get_frames_per_second(),host.frame_time_ms,backend,rate,snapshot.simulation_time_ms,workers]
		if simulation_scope.mode!="whole": _performance.text += "\n"+simulation_scope.status.text
	_performance.tooltip_text = detail + "\nTick rate counts completed ticks from the named backend in this World over wall time; paused/preparing shows 0. Tick/worker/render timings are the latest copied sample. Observed worker participation is sampled by Details."


func _details_visibility_changed() -> void:
	_details_scroll.visible = _details.visible
	if is_instance_valid(host):
		if _details.is_visible_in_tree(): _cancel()
		host.simulation_worker.set_worker_participation_sampling(_details.is_visible_in_tree())


func _participation_report(snapshot: CyberSimulationSnapshot) -> String:
	if snapshot == null: return "Waiting for the native worker."
	var requested := "Auto" if snapshot.native_worker_request <= 0 else str(snapshot.native_worker_request)
	var result := "%s · native pool %s" % [_processor_label,requested]
	var sample := snapshot.native_worker_participation
	if sample.is_empty() or sample.world_generation != snapshot.render_world_generation:
		return result + " · waiting for a completed tick sample."
	result += ", capacity %d" % int(sample.worker_capacity)
	result += "\nTick %d · %d task claimants (peak in one cell-update phase) · cell-update phase jobs %s" % [
		sample.completed_tick,sample.workers_observed,str(sample.phase_jobs)]
	if sample.has("native_tick_ms"):
		var elapsed: float = sample.native_tick_ms
		var budget_ms := 1000.0/60.0
		result += " · %.2f ms (%.0f%% of the %.2f ms tick budget)" % [elapsed,100.0*elapsed/budget_ms,budget_ms]
	return result + ". An inline owner counts as one claimant. CPU utilization is a separate measure."


func select_instance(id: int, installing: bool = false, retained: bool = false) -> bool:
	if not installing and busy(): return refuse("Wait for owner acknowledgement.")
	var a := actor(applied,id)
	if a.is_empty() and id != 0: return refuse("Unknown instance.")
	_cancel()
	# An edit may split the legacy selection and pilot. Keep the document
	# itself current, including when an inspection returns to its old row.
	# A fresh load never changes the representation of the supplied start.
	if _legacy_start_id > 0 and (not installing or retained) and applied.get(Setup.ROUTE_EVENTS,[]).is_empty():
		var initial := actor(applied,_legacy_start_id)
		if initial.is_empty():
			_legacy_start_id = 0
		elif id == _legacy_start_id:
			applied.erase("start_pilot")
		else:
			var configuration := ActorCatalog.control_for(initial)
			if configuration.enabled and configuration.source == "human":
				applied.start_pilot = _legacy_start_id
	applied.selected = id
	_instances.select(_instances.get_item_index(id))
	var options: Dictionary = a.get("options",Setup.DEFAULT_OPTIONS)
	for key: String in _fields:
		_fields[key].value = options[key]
		var fleet_tuning: bool = Fleet.index_for_id(str(a.get("model",""))) >= 0
		var flight_plant: bool = str(a.get("model","")) in ActorCatalog.Flight.IDS or ActorCatalog.PixelFlyers.has_model(str(a.get("model","")))
		_fields[key].editable = not a.is_empty() and (fleet_tuning or key == "budget" or (not flight_plant and key in ["mass_multiplier","inertia_multiplier"]))
	if not a.is_empty():
		_position[0].value = a.spawn[0]
		_position[1].value = a.spawn[1]
	_sync_roster()
	if not installing:
		_reveal_selected()
		message = "Observer selected." if a.is_empty() else "Selected %s #%d." % [str(a.model).capitalize(),id]
	return true


func _reveal_selected() -> void:
	# Selection changes the inspector. Focus and Follow are the explicit
	# commands that move a deliberately placed Free camera.
	if _camera.selected != 1: return
	var state := body_state(selected_id())
	var visible_cells := Rect2(Vector2(host.camera_origin),Vector2(host.current_view_size))
	if not state.is_empty() and not visible_cells.grow(-8).has_point(state.position): focus_selected()


func _change_actor(candidate: Dictionary, id: int, label: String) -> bool:
	var observed := host._owner_gameplay != null
	var started_usec := Time.get_ticks_usec() if observed else 0
	var request_serial: int = host._microscenario_request_serial + 1
	if observed:
		host._owner_gameplay.spawn_phase("request",0,{"action":label,"actor_instance":id,
			"model":str(actor(candidate,id).get("model","")),"retained_cells":true,
			"actor_count":candidate.actors.size(),"fire_enabled":fire_enabled,
			"extent":[host.world_extent.x,host.world_extent.y],"paused":host.paused},request_serial,host)
	var accepted := apply(candidate,true,id,false,not host.paused,{},{},false)
	if observed:
		host._owner_gameplay.spawn_phase("request_return",started_usec,
			{"accepted":accepted,"actor_instance":id,"expected_epoch":host._physical_epoch+1},request_serial,host)
	if not accepted: return false
	_actor_action = label
	message = "Preparing %s #%d…" % [str(actor(candidate,id).model).capitalize(),id]
	return true


func pilot_model(model: String) -> bool:
	if busy() or applied.is_empty(): return refuse("Wait for the current owner transaction.")
	if not ActorCatalog.supports(model,"human"): return refuse("Unknown or unpiloted model.")
	for other: Dictionary in applied.actors:
		if other.model == model: return pilot_instance(int(other.id))
	var requested_id := int(applied.next_id)
	var current := actor(applied,selected_id())
	var ok: bool = _replace_actor(model) if not current.is_empty() and current.model != Setup.BARREL else place(model,entered_position())
	if ok: _pending_pilot_id = requested_id
	return ok


func place(model: String, pos: Vector2, rotation_degrees: float = 0.0) -> bool:
	if busy() or applied.is_empty(): return refuse("Wait for the current owner transaction.")
	var next := applied.duplicate(true)
	next.actors.append(Setup.instance(model,int(next.next_id),pos))
	if rotation_degrees != 0.0: next.actors.back()["spawn_rotation_degrees"] = rotation_degrees

	next.selected = next.next_id
	next.next_id = int(next.next_id)+1
	return _change_actor(next,int(next.selected),"Placed")

func replace_selected() -> bool:
	if busy() or selected_id() == 0: return refuse("Select a body before replacing it.")
	return _replace_actor(model_choice())


func _replace_actor(model: String) -> bool:
	var next := applied.duplicate(true)
	var old := actor(next,selected_id())
	var replacement := Setup.instance(model,int(next.next_id),Setup.point(old.spawn))
	# A model change keeps the selected instance's applied comparison tuning.
	# Independent placement and the explicit Defaults action still use defaults.
	for key: String in old.options:
		if key == "budget" or (key in ["mass_multiplier","inertia_multiplier"] and model not in ActorCatalog.Flight.IDS and not ActorCatalog.PixelFlyers.has_model(model)) \
				or (Fleet.index_for_id(model) >= 0 and key in Setup.DEFAULT_OPTIONS):
			replacement.options[key] = old.options[key]
		elif old.model == model:
			replacement.options[key] = old.options[key]
	if next.get("start_pilot",0) == old.id: next.erase("start_pilot")
	next.actors[next.actors.find(old)] = replacement
	next.selected = next.next_id
	next.next_id = int(next.next_id)+1
	return _change_actor(next,int(next.selected),"Switched to")

func duplicate_selected(pos: Vector2) -> bool:
	return preload("res://scripts/workbench_actor_copy.gd").duplicate_selected(self,pos)


func remove_selected() -> bool:
	if not _editable(): return false
	if selected_id() == 0: return refuse("Select an instance first.")
	var next := applied.duplicate(true)
	if next.get("start_pilot",0) == selected_id(): next.erase("start_pilot")
	next.actors.erase(actor(next,selected_id()))
	next.selected = 0
	return apply(next,true,0,false,not host.paused,{},{},false)

func save_spawn() -> bool:
	if not _editable(): return false
	if selected_id() == 0: return refuse("Select an instance first.")
	var next := applied.duplicate(true)
	var value := entered_position()
	actor(next,selected_id()).spawn = [value.x,value.y]
	var error := Setup.validate(next)
	if not error.is_empty(): return refuse(error)
	applied = next
	message = "Saved reset spawn at %s" % value
	return true

func capture_spawn() -> bool:
	var state := body_state(selected_id())
	if state.is_empty(): return refuse("No authoritative body position.")
	_position[0].value = state.position.x
	_position[1].value = state.position.y
	return save_spawn()

func move_selected() -> bool:
	if not _editable(): return false
	if selected_id() == 0: return refuse("Select an instance first.")
	var next := applied.duplicate(true)
	var pos := entered_position()
	actor(next,selected_id()).spawn = [pos.x,pos.y]
	return _change_actor(next,selected_id(),"Moved")

func reset_selected() -> bool:
	if host.simulation_worker.has_failed():
		if not _generated_active.is_empty() or not _material_baseline.is_empty():
			return refuse("Native owner failed. Save the settled authored start, then restart the application and Load it.")
		return host.workbench_restart(authored_start(),{},{},true,_name.text)
	if selected_id() == 0:
		if OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
			return refuse("No actor is selected in this cellular browser runtime. Use Restore start to reload the authored canvas.")
		return refuse("Choose a flyer under Pilot or select an instance to reset.")
	return _change_actor(applied,selected_id(),"Reset")

# A course borrows the helm. The inspector and a temporary producer can
# change during the voyage, while authored spawns and explicit control edits
# remain part of the start. _pilot_returns is cleared on explicit reassignment
# and on actor removal. Never mutate the live assignment while serializing.
func authored_start() -> Dictionary:
	if applied.get(Setup.ROUTE_EVENTS,[]).is_empty(): return applied
	var start := applied.duplicate()
	# A legacy split made while placing the cast is only an inspection
	# safeguard. A course authored afterwards names its own first driver.
	# Loading an explicit ID or using Pilot + start clears _legacy_start_id.
	if _legacy_start_id > 0 and start.get("start_pilot",0) == _legacy_start_id:
		start.erase("start_pilot")
	start.actors = applied.actors.duplicate(true)
	for a: Dictionary in start.actors:
		if _pilot_returns.has(int(a.id)) and a.id != start.get("start_pilot",0):
			var prior: Dictionary = _pilot_returns[int(a.id)].duplicate(true)
			prior.usable_index = ActorCatalog.control_for(a).usable_index
			a.control = prior
	var first := int(start.route_events[0].actor)
	var driver := actor(start,first)
	if not start.has("start_pilot") and not driver.is_empty():
		var control := ActorCatalog.control_for(driver)
		if control.enabled and control.source=="human": start.selected = first
	return start


func restore_structures_start(play_on: bool = false) -> bool:
	return host.workbench_restart(authored_start(),_generated_active,_material_baseline,true,_name.text,_carried(play_on))


func restore_start() -> bool:
	var draft := course_draft_block_reason()
	if not draft.is_empty() and not host.simulation_worker.has_failed(): return refuse(draft)
	if not pixel_flight.pending.is_empty() or not pixel_flight._save_name.is_empty():
		return refuse("Wait for the current aircraft transaction before restoring its World.")
	if applied.is_empty(): return refuse("No starting setup is installed.")
	if host.has_method("workbench_mechanical_active") and (host.workbench_mechanical_active() or _mechanical_owner_retired()):
		return restore_structures_start()
	if host.simulation_worker.has_failed():
		if not _generated_active.is_empty() or not _material_baseline.is_empty():
			return refuse("Native owner failed. Save the settled authored start, then restart the application and Load it.")
		return host.workbench_restart(authored_start(),{},{},true,_name.text,_carried())
	# Keep the author's comparison frame for an actor-free reset in this
	# same World. Loads, pilot starts and mechanical rebuilds own their views.
	var frame := {"origin":host.camera_origin,"size":host.current_view_size}
	var keep_frame: bool = applied.actors.is_empty() and _applied_camera_mode != 1
	var accepted := apply(authored_start(),false,0,false,false,_generated_active,_material_baseline,false,{},{},true,{},{},true)
	if accepted:
		_pending_places_save_path = _places_save_path
		if keep_frame: _saved_view = frame
	return accepted

func apply_settings() -> bool:
	if not _editable(): return false
	var next := applied.duplicate(true)
	next.response = _requested_response
	var a := actor(next,selected_id())
	if not a.is_empty():
		for key: String in _fields: a.options[key] = _fields[key].value
	return apply(next,true,0,false,not host.paused,{},{},false)

func defaults() -> bool:
	if not _editable(): return false
	var next := applied.duplicate(true)
	next.response = Setup.RESPONSES[0]
	var a := actor(next,selected_id())
	if not a.is_empty(): a.options = Setup.DEFAULT_OPTIONS.duplicate()
	return apply(next,true,0,false,not host.paused,{},{},false)

func reload_definitions(manifest: String = Fleet.DEFAULT_MANIFEST) -> bool:
	if not _editable(): return false
	var previous := Fleet.registry_snapshot()
	if not Fleet.reload_definitions(manifest): return refuse(Fleet.last_error())
	var next := applied.duplicate(true)
	for a: Dictionary in next.actors:
		a.hash = ActorCatalog.definition_hash(str(a.model))
	if not apply(next,true,selected_id(),false,not host.paused,{},{},false):
		Fleet.restore_registry(previous)
		return false
	_reload_rollback = previous
	return true

func apply_liquids() -> bool:
	if busy() or applied.is_empty(): return refuse("Wait for the current owner transaction.")
	var next := applied.duplicate(true)
	var validation: Dictionary = _liquids.bridge.validate_liquid_policy(_liquids.requested_policy)
	if not validation.get("accepted",false): return refuse(str(validation.get("refusal",{})))
	var wave_requested: Variant = host.workbench_water_options.get("workbench_wave_flow",false)
	if not wave_requested is bool: return refuse("Wave Flow selection requires a boolean value.")
	if wave_requested:
		var water_family := ""
		for assignment: Dictionary in validation.get("receipt",{}).get("assignments",[]):
			if int(assignment.get("material",-1)) == CyberCellWorld.WATER:
				water_family = str(assignment.get("applied_family",""))
		if water_family != "freemass_v1":
			return refuse("Wave Flow is an overlay on the FreeMass Water carrier. Choose FreeMass or turn Wave Flow off.")
		var ballistic_requested: Variant = host.workbench_water_options.get("workbench_ballistic",false)
		if not ballistic_requested is bool: return refuse("Ballistic Water selection requires a boolean value.")
	next.liquid_policy = Array(_liquids.requested_policy)
	next.normalize = _liquids.normalize_water.button_pressed
	next.rule_radius = maxi(_liquids.geometry_picker.get_selected_id(),int(validation.receipt.get("minimum_rule_radius",2)))
	if not apply(next,true,0,true,not host.paused): return false
	_liquid_action = true
	message = ("Preparing Wave Flow tuning… retained cells stay; face momentum resets."
		if wave_requested
		else "Preparing liquid settings…")
	return true

func _save_block_reason() -> String:
	if is_instance_valid(paint_editor):
		if is_instance_valid(paint_editor.gen_brush) and paint_editor.gen_brush.has_candidate():
			return "Apply or cancel the GEN preview first. Only applied cells are part of a start."
		if is_instance_valid(paint_editor.review) and paint_editor.review.has_candidate():
			return "Apply or close the art preview first. Only applied cells are part of a start."
	if is_instance_valid(patterns) and patterns.opened and not patterns.proof.plane.is_empty():
		return "Apply or cancel the pattern preview first. Only applied cells are part of a start."

	if is_instance_valid(frontier) and frontier.raw:
		return "Finish Ridgeline, then Flatten to retain the visited material plane before saving."

	if host == null or host.simulation_worker == null or applied.is_empty():
		return "No acknowledged authored start is available to save."
	if not host.pending_microscenario_apply.is_empty() or step_pending or is_flatten_pending():
		return "Wait for the current owner transaction before saving."
	if pixelboats.pending(): return "Wait for the native sea-condition acknowledgement before saving."
	if not pixel_flight.pending.is_empty() or not pixel_flight._save_name.is_empty():
		return "Wait for the aircraft transaction before saving."
	# Admission is not completion. Ordinary brush commands and both editors
	# retain the shared owner boundary until native work/receipts are settled.
	var edits: Dictionary = host.simulation_worker.paint_state()
	if bool(edits.get("busy",false)) or bool(edits.get("art_busy",false)) \
			or bool(edits.get("legacy_busy",false)) or bool(edits.get("transition_busy",false)) \
			or bool(edits.get("flatten_busy",false)):
		return "Wait for all native edits and their completion receipts before saving."
	if host.simulation_worker.has_failed():
		for stamp: Array in applied.edits:
			if stamp.size()==4:
				return "Legacy brush execution cannot be confirmed after native failure. Save refused; existing authoring history is retained."
	return ""

func course_draft_block_reason() -> String:
	if is_instance_valid(scene_composer) and is_instance_valid(scene_composer.designer) and scene_composer.designer.has_pending_draft():
		return "Course draft open. In Studio → Course, apply or revert the step first."
	return ""


func save_setup() -> bool:
	var draft := course_draft_block_reason()
	if not draft.is_empty(): return refuse(draft)
	if actor_interaction != null: actor_interaction.cancel("save_authored_start")
	var blocked := _save_block_reason()
	if not blocked.is_empty(): return refuse(blocked)
	if paint_editor != null and not paint_editor.save_allowed(): return false
	if art_batches != null:
		art_batches.executor.poll()
		var executor: RefCounted = art_batches.executor
		if executor.active or executor.waiting or not executor.manual.is_empty() or not executor.manual_inflight.is_empty():
			return refuse("Drawing still queued or executing; Stop/wait before saving.")
	# Polling can settle a receipt or admit deferred work. Recheck every edit
	# fence, but do not reject a settled authored document merely because its
	# live native owner is quarantined. This Save never reads that World.
	blocked = _save_block_reason()
	if not blocked.is_empty(): return refuse(blocked)
	if paint_editor != null and not paint_editor.save_allowed(): return false
	var layered: bool = is_instance_valid(strata) and strata.has_document()
	var places := applied.has(Setup.GEN_PLACES)
	var path := Setup._path(_name.text)
	var owns_places_path := not _places_save_path.is_empty() and _places_save_path == path
	if places and not owns_places_path and FileAccess.file_exists(path):
		return refuse("A start named %s already exists. Choose an unused name or open that start to edit it." % _name.text)
	if not _generated_active.is_empty() and _name.text!=_generated_save_name \
			and FileAccess.file_exists(Setup._path(_name.text)):
		return refuse("A start named %s already exists. Choose an unused name for this generated map." % _name.text)
	if layered:
		if not strata.save_named(_name.text,not places or owns_places_path): return false
	else:
		var start := PaintContext.snapshot(self)
		var dressed := false
		if not _material_baseline.is_empty():
			for i: int in range(2,_material_baseline.cells.size(),3):
				if _material_baseline.cells[i] != 0: dressed = true; break
		Setup.stamp_looks(start,dressed)
		var error := MaterialBaseline.write_named(_name.text,start,_material_baseline) if not _material_baseline.is_empty() else (
			GeneratedMaps.write_named(_name.text,start,_generated_active)
			if not _generated_active.is_empty() else Setup.write_named(_name.text,start))
		if not error.is_empty(): return refuse(error)
	if places: _places_save_path = path
	if not _generated_active.is_empty(): _generated_save_name = _name.text
	if not OS.has_feature("web"):
		preload("res://scripts/export_path_actions.gd").show_for(_status,path)
	if reciprocal_panel != null:
		var evidence_error: String = reciprocal_panel.save_evidence(_name.text)
		if not evidence_error.is_empty():
			message = evidence_error + ". " + water_lab.AUTHORED_WATER_SCOPE
			if OS.has_feature("web"):
				preload("res://scripts/workbench_browser_files.gd").saved(self,path)
			return true
	if not layered:
		message = ("Saved flattened material start · " if not _material_baseline.is_empty() else "Saved generated starting map · " if not _generated_active.is_empty()
			else "Saved starting setup · ") + _name.text
	if host.simulation_worker.has_failed():
		message += ". Native owner remains failed; restart the application and Load this start. Failed runtime state was not captured."
	if host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active():
		message += ". Authored start only: moving material, evolved chemistry and mechanical state are not captured; Structures reopens off."
	if material_audition != null:
		var material_state: Dictionary = material_audition.material_audition_state()
		if material_state.get("changes_behavior",false):
			message += ". Material audition profile is separate: save it in Materials Lab and reapply after loading."
	message = message.trim_suffix(".") + ". " + water_lab.AUTHORED_WATER_SCOPE
	if OS.has_feature("web"):
		preload("res://scripts/workbench_browser_files.gd").saved(self,path)
	return true

func _authored_load_feedback(accepted: bool) -> bool:
	if not accepted: return false
	_authored_load_notice_serial = int(host.pending_microscenario_apply.get("serial",0))
	message = "Opening authored start. " + water_lab.AUTHORED_WATER_SCOPE
	return true

func import_pixelboats_predecessor() -> bool:
	if OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
		return refuse("Pixelboats authored-start migration requires a source-built Rapier browser runtime. Use Import start for supported cellular layouts.")
	if not host.simulation_worker.has_failed() and not _editable(true): return false
	var result := LegacyPixelboats.read_named(_name.text)
	if result.has("error"): return refuse(result.error)
	var accepted: bool = host.workbench_restart(result.setup) if host.simulation_worker.has_failed() else apply(result.setup)
	if not accepted: return false
	_name.text = str(result.suggested_name)
	message = "Imported %d predecessor boat definition(s). Original file preserved; Save start writes %s. Current five-body vessels begin from the authored start." % [int(result.converted_actors),_name.text]
	return true

func load_setup(expected_places: Dictionary = {}) -> bool:
	var draft := course_draft_block_reason()
	if not draft.is_empty() and not host.simulation_worker.has_failed(): return refuse(draft)
	if not pixel_flight.pending.is_empty() or not pixel_flight._save_name.is_empty():
		return refuse("Wait for the current aircraft transaction before loading a snapshot.")
	if not host.simulation_worker.has_failed() and not _editable(true): return false
	var layered := StrataDocument.read_named(_name.text)
	if layered.has("error"): return refuse(layered.error)
	if not expected_places.is_empty() and not GenPlaces.saved_recipe_matches(layered,expected_places):
		return refuse("The named start does not match this Places recipe. Open it from My starts instead.")
	if layered.get("layered",false):
		if host.simulation_worker.has_failed(): return refuse("Restart the application before loading into a fresh native owner.")
		return _authored_load_feedback(ensure_strata().load_document(layered,true,Setup._path(_name.text)))
	var flattened := MaterialBaseline.read_named(_name.text)
	if flattened.has("error"): return refuse(flattened.error)
	if flattened.get("flattened",false):
		if host.simulation_worker.has_failed(): return refuse("Restart the application before loading into a fresh native owner.")
		return _authored_load_feedback(apply(flattened.setup,false,0,false,false,{},flattened.baseline))
	var generated := GeneratedMaps.read_named(_name.text)
	if generated.has("error"): return refuse(generated.error)
	if generated.get("generated",false):
		_generated_dialog.open_saved(generated.setup,generated.generation)
		return _authored_load_feedback(true)
	var result := Setup.read_named(_name.text)
	# Until the owner saves their own file of the name, "my-canvas" opens the
	# built-in water evaluation start, "bench-canvas" the whole-engine
	# benchmark and "stress-canvas" the heavy-activity stress start. A saved
	# file of the name always wins.
	if _name.text in Setup.EQUIPMENT_LABELS and not FileAccess.file_exists(Setup._path(_name.text)):
		return _authored_load_feedback(load_equipment_start(_name.text))
	if (_name.text in Setup.BUILTIN_LABELS or _name.text in Setup.ACTOR_LABELS) and not FileAccess.file_exists(Setup._path(_name.text)):
		if _liquids == null or _liquids.bridge == null: return refuse("Native policy interface unavailable.")
		result = {"setup":Setup.builtin(_name.text,_liquids.bridge.default_liquid_policy())}
	if result.has("error"): return refuse(result.error)
	if host.simulation_worker.has_failed(): return _authored_load_feedback(host.workbench_restart(result.setup))
	return _authored_load_feedback(apply(result.setup))

func art_authoring_state() -> Dictionary:
	var layer_guard := strata_play_edit_reason()
	# A target restriction is a refusal, not an in-flight transaction. Existing
	# Art polling must be able to drain/refuse queued work and honour Stop.
	if not layer_guard.is_empty(): return {"busy":false,"reason":"Art authoring targets Play. " + layer_guard}
	if is_flatten_pending(): return {"busy":true,"reason":"Wait for Flatten material capture and baseline adoption."}
	if paint_editor == null: return {"busy":false,"reason":""}
	if paint_editor.recovery_required():
		return {"busy":false,"reason":"Undo the partial human edit or Restore start before agent drawing."}
	var state: Dictionary = host.simulation_worker.paint_state()
	return {"busy":paint_editor.busy() or bool(state.get("busy",false)) or bool(state.get("legacy_busy",false)),"reason":""}

func begin_deferred_art_stroke(stroke: Array, token: int) -> bool:
	return paint_editor != null and paint_editor.begin_deferred_brush(stroke[0],stroke[1],stroke[2],token)

func art_changed_source() -> void:
	if paint_editor != null: paint_editor.invalidate_history("Agent drawing changed the source")

func art_record_receipt(executor: RefCounted, receipt: Dictionary, submission: int) -> void:
	if paint_editor != null: paint_editor.before_agent_receipt(receipt,submission)
	executor.remember(receipt.get("readback",[]))
	if paint_editor != null: paint_editor.after_agent_receipt(receipt)

func finish_art_history() -> void:
	if paint_editor != null: paint_editor.finish_agent_history()

func art_history_guard() -> String:
	if reciprocal_panel != null and reciprocal_panel.busy():
		return "Wait for reciprocal generation before changing World history."
	return art_batches.history_block_reason() if art_batches != null else ""

# Built-in #361 equipment starts. Each asks the native validator for one of
# the existing opt-in liquid presets (inertial Water by default) and sets
# ballistic Water for that World so the nozzle fires real parcels. Either can
# be refused; the start then keeps the policy it was given and the nozzle
# injects resting cells instead. Global defaults never change.
const EQUIPMENT_PRESETS := {Setup.LIQUID_LAB_LABEL:"Water: inertial",Setup.RESERVOIR_LAB_LABEL:"Water: pressure reference"}

func load_liquid_lab(ballistic: bool = true, preset_label: String = "") -> bool:
	return load_equipment_start(Setup.LIQUID_LAB_LABEL,ballistic,preset_label)

func load_equipment_start(label: String, ballistic: bool = true, preset_label: String = "") -> bool:
	if _liquids == null or _liquids.bridge == null: return refuse("Native policy interface unavailable.")
	if label not in Setup.EQUIPMENT_LABELS: return refuse("Unknown equipment start.")
	if not host.simulation_worker.has_failed() and not _editable(true): return false
	if preset_label.is_empty(): preset_label = EQUIPMENT_PRESETS[label]
	var policy: PackedInt32Array = _liquids.bridge.default_liquid_policy()
	var note := ""
	var preset := -1
	for index: int in CyberLiquidComparisonPanel.PRESETS.size():
		if CyberLiquidComparisonPanel.PRESETS[index].label == preset_label: preset = index
	var chosen: Dictionary = _liquids._preset(preset) if preset >= 0 else {"ok":false,"error":"preset missing"}
	if chosen.get("ok",false): policy = chosen.request
	else: note = " %s unavailable (%s); using the current policy." % [preset_label,str(chosen.get("error",""))]
	var candidate := Setup.builtin(label,policy)
	var checked: Dictionary = _liquids.bridge.validate_liquid_policy(policy)
	if checked.get("accepted",false):
		candidate.rule_radius = maxi(int(candidate.rule_radius),int(checked.receipt.get("minimum_rule_radius",2)))
	host.workbench_water_options["workbench_ballistic"] = ballistic
	water_spray._ballistic.set_pressed_no_signal(ballistic)
	if host.simulation_worker.has_failed() or (host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active()): return host.workbench_restart(candidate)
	if not apply(candidate): return false
	message = "Loading %s (%s): V valve, [ ] choose valve, G drain, H nozzle, J/K aim." % [label,preset_label] + note
	return true

func _cancel() -> void:
	if is_instance_valid(deckwalker): deckwalker.pressure.cancel()
	if host != null: host.cancel_playable_course_input()

func cancel_stroke() -> void:
	if is_instance_valid(deckwalker): deckwalker.pressure.cancel()
	if actor_interaction != null: actor_interaction.cancel("input_cancelled")
	if paint_editor != null: paint_editor.cancel_preview()
	if is_instance_valid(strata): strata.cancel_gesture()
	_drag_button = 0
	_pan = false
	_last_cell = Vector2i(-1,-1)
	_stream.set_pressed_no_signal(false)

func toggle_pause() -> bool:
	if host.paused and is_instance_valid(deckwalker) and not deckwalker.failed.is_empty():
		return refuse(deckwalker.failed+" · Again to rebuild the authored start.")
	if is_instance_valid(patterns) and patterns.opened: patterns.close()

	if not adoption_hold.is_empty(): return refuse(adoption_hold)
	if _mechanical_owner_retired(): return refuse("Structures has retired this native World. Restore start before continuing.")
	if not _mechanical_can_advance(): return false
	if applied.is_empty() or busy(): return refuse("Wait for the session.")
	if not host._workbench_frame_error.is_empty(): return refuse(host._workbench_frame_error)
	if not host.paused and host.workbench_mechanical_active() and not host.workbench_mechanics.settle_for_pause():
		return false
	_cancel()
	host.paused = not host.paused
	if not host.paused: message = message.trim_suffix(" Press Play / Pause [P] to enable movement.")

	# Worker cancellation is immediate. Mirror both edges in the session now,
	# even when Pause and Play occur between two physics callbacks.
	if host.physical_actor_session != null:
		host.physical_actor_session.set_suspended(host.paused)
	host.update_worker_frame_state()
	if not host.paused: host._publish_physical_body_state()
	return true

func step_once() -> bool:
	if is_instance_valid(patterns) and patterns.opened: patterns.close()

	if not _editable(): return false
	if not _mechanical_can_advance(): return false
	if not host._workbench_frame_error.is_empty(): return refuse(host._workbench_frame_error)
	if not host.paused: return refuse("Pause before requesting one step.")
	var stopped: String = host.tower_context.get("workbench_refusal","")
	if not stopped.is_empty(): return refuse(stopped)
	step_serial += 1
	_capture_native_step_admission()
	step_requested = true
	step_pending = true
	if host.has_method("try_enqueue_paused_workbench_step"):
		var admission: Dictionary = host.try_enqueue_paused_workbench_step(self,_native_step_admission)
		if admission.get("accepted",false):
			_native_step_admission["token"] = int(admission.token)
			step_requested = false
	return true

func _capture_native_step_admission() -> void:
	# This copied fence only permits earlier adoption. Ordinary Step admission
	# and the physical/script fallback paths retain their existing authority.
	_native_step_admission.clear()
	if host.physical_actor_session != null or host.latest_snapshot == null \
		or host.latest_snapshot.backend_name != "native-phased" \
		or host.latest_snapshot.simulation_failed: return
	var state: Dictionary = host.simulation_worker.paint_state()
	if not state.get("generation") is int or not state.get("tick") is int \
		or not state.get("paused") is bool: return
	var completion: Variant = state.get("paused_step_completion_ready",{})
	if not state.paused:
		if not completion is Dictionary or not completion.get("publication_serial") is int \
			or not completion.get("serial") is int or not completion.get("generation") is int \
			or not completion.get("tick") is int \
			or int(completion.publication_serial)!=host.latest_snapshot.serial \
			or int(completion.generation)!=int(state.generation) or int(completion.tick)!=int(state.tick) \
			or step_serial<=int(completion.serial): return
	var generation: int = int(state.get("generation",-1))
	var tick: int = int(state.get("tick",-1))
	if generation < 1 or tick < 0 \
		or host.latest_snapshot.physics_world_generation != generation \
		or host.latest_snapshot.tick_index != tick: return
	_native_step_admission = {"generation":generation,"tick":tick,"serial":step_serial}
	if not state.paused:
		_native_step_admission["completion_publication"] = int(completion.publication_serial)
		_native_step_admission["completion_step_serial"] = int(completion.serial)
	if host.latest_snapshot.lab_context.get("workbench_pause_ack_serial") is int:
		_native_step_admission["pause_ack"] = int(host.latest_snapshot.lab_context.workbench_pause_ack_serial)

func early_native_step_pending() -> bool:
	return step_pending and not step_requested and not _native_step_admission.is_empty() \
		and int(_native_step_admission.serial) == step_serial

func native_step_completion_matches(snapshot: CyberSimulationSnapshot, state: Dictionary) -> bool:
	if not early_native_step_pending() or snapshot == null or not host.paused \
		or host.physical_actor_session != null or snapshot.simulation_failed \
		or snapshot.backend_name != "native-phased" \
		or not str(snapshot.lab_context.get("workbench_refusal","")).is_empty(): return false
	if not state.get("generation") is int or not state.get("tick") is int \
		or not snapshot.lab_context.get("workbench_step_serial") is int: return false
	var generation: int = int(_native_step_admission.generation)
	var completed_tick: int = int(_native_step_admission.tick)+1
	return snapshot.physics_world_generation == generation \
		and snapshot.render_world_generation == generation \
		and int(state.get("generation",-1)) == generation \
		and snapshot.tick_index == completed_tick and int(state.get("tick",-1)) == completed_tick \
		and int(snapshot.lab_context.get("workbench_step_serial",-1)) == step_serial

func cancel_step() -> void:
	# Release the busy latch for Restore start without acknowledging this
	# serial. The next request always gets a fresh monotonic identity.
	step_requested = false
	step_pending = false
	_native_step_admission.clear()

func reconcile_step_completion() -> void:
	if not step_pending:
		_native_step_admission.clear()
		return
	if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty() \
		or (host.latest_snapshot != null and host.latest_snapshot.simulation_failed) \
		or not str(host.tower_context.get("workbench_refusal","")).is_empty():
		cancel_step()
		refuse(host._workbench_frame_error if not host._workbench_frame_error.is_empty() else str(host.tower_context.get("workbench_refusal","World failed")))
		return
	var state: Dictionary = host.simulation_worker.paint_state()
	var disposition: Variant = state.get("paused_step_disposition",{})
	if _native_step_admission.has("token") and disposition is Dictionary:
		var matches := true
		for key: String in ["token","generation","tick","serial"]:
			if not disposition.get(key) is int or int(disposition.get(key,-1))!=int(_native_step_admission.get(key,-2)):
				matches = false
		if matches and (str(disposition.get("state",""))=="cancelled" \
			or (str(disposition.get("state",""))=="completed" and state.get("generation") is int \
				and int(state.generation)!=int(_native_step_admission.generation))):
			cancel_step()
			refuse("Native Step retired ("+str(disposition.get("reason","owner changed"))+").")
			return
	if int(host.tower_context.get("workbench_step_serial",-1)) == step_serial:
		if not _native_step_admission.is_empty() and not native_step_completion_matches(
			host.latest_snapshot,state): return
		step_pending = false
		_native_step_admission.clear()

func paint(pos: Vector2i, material: int) -> bool:
	var held := _held_owner_reason()
	if not held.is_empty(): return refuse(held)

	if _mechanical_owner_retired(): return refuse("Structures has retired this native World. Restore start before editing.")
	if host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active():
		var admitted: Dictionary = host.workbench_mechanics.brush_admission(pos,int(applied.get("brush",0)))
		if not admitted.get("accepted",false):
			return refuse(str(admitted.get("message",admitted.get("reason","Mechanical material edit refused."))))
	var layer_guard := strata_play_edit_reason()
	if not layer_guard.is_empty(): return refuse(layer_guard)
	if paint_editor != null and paint_editor.recovery_required():
		return refuse("Undo the partial paint edit or Restore start before painting.")
	if art_batches != null:
		var deferred: int = art_batches.executor.defer_manual(pos,material)
		if deferred != 0: return deferred > 0
	if busy() or applied.is_empty(): return false
	if not CyberMaterialFinish.valid_value(material) \
			or (CyberMaterialFinish.material_of(material) not in Setup.MATERIALS and (CyberMaterialFinish.material_of(material) in Setup.STAGED_MATERIALS or not Setup._stamp_material(material))) or not Rect2i(Vector2i.ZERO,Setup.extent_of(applied)).has_point(pos): return false
	var stamp := [pos.x,pos.y,int(applied.brush),material]
	var new_stamp: bool = applied.edits.is_empty() or applied.edits.back() != stamp
	var has_baseline := not _generated_active.is_empty() or not _material_baseline.is_empty()
	if new_stamp and has_baseline and applied.edits.size() >= Setup.MAX_STAMPS:
		return refuse("Starting edit budget exhausted; Flatten again to consolidate the current materials.")
	if new_stamp and not has_baseline and applied.edits.size() >= Setup.MAX_STAMPS:
		# Compact the recorded history into the same cells' merged rectangles.
		var compacted := Setup.compact_edits(applied)
		if compacted.has("error"): return refuse(compacted.error)
		if compacted.edits.size() >= Setup.MAX_STAMPS:
			return refuse("Starting terrain is too detailed to record more paint (%d rectangles)." % Setup.MAX_RUNS)
		applied.edits = compacted.edits
	# The usual stroke path costs one record. Check coalesced capacity only when
	# the maximum possible row count would exceed the reconstruction budget.
	var runs := 2*int(applied.brush)+1
	for old: Array in applied.edits: runs += Setup.stamp_rows(old)
	if not has_baseline and new_stamp and runs > Setup.MAX_RUNS:
		applied.edits.append(stamp)
		# Transient capacity probe: compile directly so it neither copies the
		# stamps into nor evicts the installed start's Restore memo.
		var recipe := Setup.compile_rectangles(applied)
		applied.edits.pop_back()
		if recipe.has("error"): return refuse(recipe.error)
	if not host.queue_brush_mutation(pos.x,pos.y,int(applied.brush),material): return refuse("Worker refused brush.")
	if new_stamp: applied.edits.append(stamp)
	return true

func place_source(pos: Vector2i) -> bool:
	if applied.is_empty() or busy(): return refuse("Wait for the session.")
	var selected_material: int = paint_editor.material_id if paint_editor != null else int(applied.material)
	var next := applied.duplicate(true)
	next.source = [pos.x,pos.y,selected_material]
	var error := Setup.validate(next)
	if not error.is_empty(): return refuse(error)
	if not host.workbench_source(pos,selected_material,"configure"): return refuse("Worker refused source.")
	applied.source = next.source
	_stream.set_pressed_no_signal(false)
	return true

func burst() -> bool:
	if busy() or applied.get("source",[]).is_empty(): return refuse("Place a powder source first.")
	return host.workbench_source(Vector2i(applied.source[0],applied.source[1]),int(applied.source[2]),"burst")

func stream(enabled: bool) -> bool:
	if busy() or applied.get("source",[]).is_empty():
		_stream.set_pressed_no_signal(false)
		return refuse("Place a powder source first.")
	return host.workbench_source(Vector2i(applied.source[0],applied.source[1]),int(applied.source[2]),"stream" if enabled else "stop")

func _set_view(origin: Vector2, size: Vector2i) -> void:
	if applied.is_empty(): return
	var extent := Setup.extent_of(applied)
	# Asked for a different area: keep its centre and show all of it at an exact cell size.
	var asked := size.min(extent)
	var same: bool = asked == host.current_view_size
	host.current_view_size = asked
	if not same and display != null and display.whole():
		host.camera_origin = origin
		display.settle(extent)
		origin = host.camera_origin
	host.camera_origin = origin.clamp(Vector2.ZERO,Vector2(extent-host.current_view_size))
	# Main submits this camera to the optional simulation window each frame.
	# Whole canvas remains independent of presentation by default.

# The presentation sample may follow a different hull. Neither the
# inspector nor the pilot lease changes when a flight is being watched.
func follow_id() -> int:
	if deckwalker != null and _applied_camera_mode == 1:
		var watched: int = deckwalker.pressure.watch_id()
		if watched > 0: return watched
	return selected_id()

func _focus_point(view_id: int, target: Vector2) -> Vector2:
	# Only the selected PixelFlyer owns the ordinary velocity lead.
	return pixel_flight.camera_target(target) if view_id == selected_id() else target

func focus_selected(presentation: Dictionary = {}) -> void:
	var view_id := follow_id()
	if presentation.is_empty() and host != null:
		presentation = host.workbench_presentation_frame
	if presentation.is_empty() and host != null and (host.workbench_actor_authority() == "physical_owner"
			or host._workbench_presentation_mode() == "coherent"):
		_focus_pending = view_id > 0
		return
	if str(presentation.get("policy","")) in ["physical_owner","coherent"]:
		if int(presentation.get("follow_instance_id",-1)) != view_id:
			_focus_pending = view_id > 0
			return
		var selected: Vector2 = presentation.get("follow_target",Vector2.INF)
		_focus_pending = not selected.is_finite() and view_id > 0
		if selected.is_finite(): _set_view(_focus_point(view_id,selected)-Vector2(host.current_view_size)*0.5,host.current_view_size)
		return
	_focus_pending = false
	var state := body_state(view_id)
	if not state.is_empty(): _set_view(_focus_point(view_id,Vector2(state.position))-Vector2(host.current_view_size)*0.5,host.current_view_size)

func _select_camera_mode(index: int) -> void:
	if index != 1 and deckwalker != null:
		deckwalker.pressure.unwatch()
		if index == 2: deckwalker.pressure.clear_chart()
	_camera.select(index)
	_applied_camera_mode = index

func set_camera(index: int, keep_watch := false) -> void:
	if applied.is_empty() or index < 0 or index > 2: return
	if modal_input_blocked() or _camera_gesture_active() or _pan:
		# OptionButton has already changed its selection before item_selected.
		# Refusal must restore the admitted mode as well as leaving the view.
		_camera.select(_applied_camera_mode)
		refuse("Finish or cancel the current gesture/dialog before changing camera mode.")
		return
	if camera_navigation != null: camera_navigation.remember_view()
	_focus_pending = false
	if index == 1 and not keep_watch and deckwalker != null: deckwalker.pressure.unwatch()
	_select_camera_mode(index)
	if index == 2:
		_set_view(Vector2.ZERO,Setup.extent_of(applied))
	elif index == 1:
		# Following changes the target, not the chosen magnification.
		focus_selected(host.workbench_presentation_frame)
	# Choosing Free stops following without changing the view or magnification.

func zoom_by(direction: int, local_anchor: Vector2 = Vector2.INF, fine_override: bool = false) -> void:
	if applied.is_empty() or direction == 0 or modal_input_blocked(): return
	if actor_interaction != null and actor_interaction.actively_manipulating(): return
	var old_content: Rect2 = host.view_content_rect()
	if not old_content.has_area(): return
	var extent := Setup.extent_of(applied)
	var choices: Array[Vector2i] = []
	for candidate: Vector2i in ZOOMS:
		var size := candidate.min(extent)
		if size not in choices: choices.append(size)
	# The Kettle gets one full-height step before the whole map.
	if districts.ours(): choices.append(Vector2i(1820,1024))
	if extent not in choices: choices.append(extent)
	var current_area: int = host.current_view_size.x * host.current_view_size.y
	var next_size: Vector2i = host.current_view_size
	if direction < 0:
		for candidate: Vector2i in choices:
			if candidate.x*candidate.y < current_area: next_size = candidate
	else:
		for candidate: Vector2i in choices:
			if candidate.x*candidate.y > current_area:
				next_size = candidate
				break
	# A wheel event at a legal limit is a true no-op. In particular, zooming
	# out from Overview must never unexpectedly zoom back into the actor.
	if camera_navigation != null:
		var fine_size: Vector2i = camera_navigation.zoom_size(direction,extent,fine_override)
		if fine_size != Vector2i.ZERO: next_size = fine_size
	if display != null and display.whole():
		if camera_navigation != null: camera_navigation.remember_view(true)
		next_size = display.step(direction,extent)
		if next_size == Vector2i.ZERO: return
	elif next_size == host.current_view_size: return
	elif camera_navigation != null: camera_navigation.remember_view(true)
	if not local_anchor.is_finite() or not old_content.has_point(local_anchor):
		local_anchor = old_content.get_center()
	var anchor: Vector2 = host.PixelCamera.local_to_world(local_anchor,host.camera_origin,
		host.current_view_size,old_content)
	_focus_pending = false
	_select_camera_mode(0)
	var step_index := choices.find(next_size)
	if step_index >= 0: _zoom = mini(step_index,ZOOMS.size()-1)
	if display != null and display.whole(): host.current_view_size = next_size
	else: _set_view(host.camera_origin,next_size)
	# Keep the continuous requested camera; presentation rounds only at draw.
	var origin: Vector2 = host.PixelCamera.origin_for_anchor(anchor,local_anchor,
		host.current_view_size,host.view_content_rect())
	_set_view(origin,host.current_view_size)

func modal_input_blocked(except_window: Window = null) -> bool:
	if is_instance_valid(deckwalker):
		var rules: Window = deckwalker.pressure.panel
		if is_instance_valid(rules) and rules!=except_window and rules.visible: return true
	return input_policy != null and input_policy.modal_blocked(except_window)

func _camera_gesture_active() -> bool:
	return (actor_interaction != null and actor_interaction.actively_manipulating()) \
		or (paint_editor != null and paint_editor.dragging) or _drag_button != 0 \
		or (reciprocal_panel != null and reciprocal_panel._dragging) \
		or (is_instance_valid(strata) and not strata._gesture.is_empty())

func _camera_world_input(event: InputEvent, exposed_window_route: bool = false) -> bool:
	# World.gui_input and the guarded exposed-window route retain covered
	# controls' routing. Presentation navigation precedes authoring locks; it never asks the native
	# worker for edit ownership, cancels a job, or retires a prepared proposal.
	var middle: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE
	var wheel: bool = event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]
	if not middle and not wheel and not (event is InputEventMouseMotion and _pan): return false
	if middle and not event.pressed:
		_pan = false
		return true
	if applied.is_empty() or modal_input_blocked() or _camera_gesture_active():
		_pan = false
		return true
	if middle:
		if host.view_content_rect().has_point(event.position):
			if camera_navigation != null: camera_navigation.remember_view()
			_pan = true
			_select_camera_mode(0)
			_focus_pending = false
		return true
	if wheel:
		if event.pressed and host.view_content_rect().has_point(event.position):
			zoom_by(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1,event.position,event.shift_pressed)
			if paint_editor != null: paint_editor.cursor = host.world_cell_from_pointer_position(event.position)
		return true
	if (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) == 0:
		_pan = false
		return true
	var area: Rect2 = host.view_content_rect()
	# Do not keep dragging through covered UI after capture leaves the canvas.
	var hovered := get_viewport().gui_get_hovered_control()
	if not exposed_window_route and hovered != null and hovered != host.world_view and not host.world_view.is_ancestor_of(hovered):
		_pan = false
		return true
	if area.has_area():
		var sensitivity: float = camera_navigation.pan_sensitivity if camera_navigation != null else 1.0
		_set_view(Vector2(host.camera_origin)-event.relative*Vector2(host.current_view_size)/area.size*sensitivity,host.current_view_size)
	if paint_editor != null: paint_editor.cursor = host.world_cell_from_pointer_position(event.position)
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and is_instance_valid(deckwalker):
		deckwalker.pressure.release(event.button_index)
	# Releases must retire a camera drag even over a toolbar. Secondary-window
	# releases are handled by the same scoped input policy.
	if _pan and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		_pan = false
	if modal_input_blocked():
		_pan = false
		return
	if is_instance_valid(deckwalker) and not deckwalker.pressure.config.is_empty() and deckwalker.pressure.fleet.pick(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(theatre) and theatre.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(demolition) and demolition.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(patterns) and patterns.active() and patterns.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(worldsmith) and worldsmith.active() and worldsmith.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if scene_composer != null and scene_composer.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(deckwalker) and not applied.is_empty() and deckwalker.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if host != null and not applied.is_empty() and host.workbench_toggle_hold_event(event):
		get_viewport().set_input_as_handled()
		return
	if host != null and not applied.is_empty() and pixelflyers_key(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(cableworks) and cableworks.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if actions != null and actions.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if _pan and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_pan = false
		get_viewport().set_input_as_handled()
		return
	if display != null and event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		display.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	# Unregistered Alt chords belong to the window manager/GUI, never paint or
	# actor tools. Ctrl/Meta editing chords still reach their existing owners.
	if event is InputEventKey and event.alt_pressed: return
	var actor_key_allowed: bool = not event is InputEventKey or not (event.ctrl_pressed or event.meta_pressed) or event.keycode == KEY_S
	if actor_key_allowed and actor_interaction != null and actor_interaction.global_input(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(strata) and strata.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if paint_editor != null and paint_editor.key_input(event):
		get_viewport().set_input_as_handled()
		return
	if host == null or applied.is_empty() or busy(): return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return
	if event is InputEventJoypadButton:
		var pads := Input.get_connected_joypads()
		if event.pressed and event.button_index == JOY_BUTTON_START and not pads.is_empty() and event.device == pads[0]:
			toggle_pause()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	# Modified chords belong to their explicit command or OS/text owner.
	# They must never fall through to camera cycling or actor replacement.
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return
	if event.keycode == KEY_F and not event.shift_pressed:
		if host._workbench_boat_piloted(): return
		var mode := (_camera.selected+1) % _camera.item_count
		set_camera(mode)
	elif event.keycode == KEY_TAB and focus == null and not applied.actors.is_empty():
		var current := _instances.selected-1
		var direction := -1 if event.shift_pressed else 1
		var next := posmod(current+direction,applied.actors.size())+1
		select_instance(_instances.get_item_id(next))
	elif event.keycode >= KEY_1 and event.keycode <= KEY_8 and not event.shift_pressed:
		var index: int = event.keycode-KEY_1
		if not Fleet.valid_index(index): return
		pilot_model(Fleet.stable_id(index))
	else: return
	get_viewport().set_input_as_handled()

func _submitted_pick_frame_valid(presentation: Dictionary) -> bool:
	var physical: bool = presentation.get("actor_authority","") == "completed_physics"
	if physical:
		var owner: Dictionary = presentation.get("physical_frame",{})
		if not presentation.get("valid",false) or not host.workbench_physical_frame_owned(owner) \
				or presentation.get("session") != owner.session or presentation.get("epoch") != owner.epoch \
				or presentation.get("world_generation") != owner.world_generation or presentation.get("rapier_step") != owner.step:
			return false
	if not host.workbench_presentation_submission_enabled():
		if physical: return presentation.is_read_only() and is_same(presentation,host._workbench_applied_actor_frame)
		return host._valid_workbench_mask_frame(presentation.get("mask_frame",{}))
	# An upload can precede actual draw admission. Its newer revision cannot
	# invalidate the actor still visible in the last submitted framebuffer.
	# Keep the receipt's own material join, its actual submission serial and
	# every live owner fence; retired Worlds never gain a live-pose fallback.
	if not presentation.is_read_only() or not bool(presentation.get("valid",false)) \
			or host.physical_actor_session == null \
			or not host._workbench_submission.connected() or not host._workbench_submission.source_valid(): return false
	var bridge: Variant = host.physical_actor_session.bridge
	if not bridge is WorkbenchBridge: return false
	var receipt: Dictionary = presentation.get("physical_frame" if physical else "mask_frame",{})
	var serial: Variant = presentation.get("submission_serial")
	return serial is int and int(serial)>0 and int(serial)==host._workbench_submission.committed_count \
		and presentation.get("submission_scope")=="actual_cpu_draw_admission_no_gpu_or_display_completion" \
		and presentation.get("session",-1)==bridge._session and presentation.get("epoch",-1)==bridge._epoch \
		and receipt.get("session",-1)==bridge._session and receipt.get("epoch",-1)==bridge._epoch \
		and presentation.get("world_generation",-1)==host.last_uploaded_world_generation \
		and receipt.get("world_generation",-1)==presentation.get("world_generation",-2) \
		and (physical or receipt.get("revision",-1)==presentation.get("material_revision",-2)) \
		and receipt.get("instances") is Dictionary


func presented_part_at(point: Vector2, padding: float = 0.0) -> Dictionary:
	var frame: Dictionary = host.workbench_presentation_frame
	if not frame.get("poses") is Dictionary or not _submitted_pick_frame_valid(frame): return {}
	return host.physical_actor_session.pick_workbench_part(point, frame, padding)


func _pick(pos: Vector2) -> void:
	var hit := presented_part_at(pos, 2.0)
	select_instance(int(hit.get("instance_id", 0)))


func _world_input(event: InputEvent) -> void:
	if modal_input_blocked(): return
	if is_instance_valid(deckwalker) and deckwalker.pressure.world_input(event): return
	if host.has_method("workbench_mechanical_active") and is_instance_valid(host.workbench_mechanics):
		var lab: Window = host.workbench_mechanics._panel
		if is_instance_valid(lab) and lab.visible and lab.world_input(event): return
	if is_instance_valid(demolition) and demolition.world_input(event): return
	if is_instance_valid(breakable) and breakable.world_input(event): return
	if is_instance_valid(lighting) and lighting.world_input(event): return
	if is_instance_valid(light_rig) and light_rig.world_input(event): return
	if host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active() \
			and host.workbench_mechanics.world_input(event): return
	if _camera_world_input(event): return
	var held := _held_owner_reason()
	if not held.is_empty():
		refuse(held)
		return

	if _flight_view: return
	if _mechanical_owner_retired():
		refuse("Structures has retired this native World. Restore start before editing.")
		return
	# An external reciprocal job owns this source until it settles, including
	# when its dock is hidden or territory painting is switched off. PAINT's
	# own gesture routing remains unchanged when that separate job is idle.
	if reciprocal_panel != null and reciprocal_panel.busy(): return
	if reciprocal_panel != null and reciprocal_panel.world_input(event): return
	if scene_composer != null and scene_composer.world_input(event): return
	if is_instance_valid(patterns) and patterns.active() and patterns.world_input(event): return
	if is_instance_valid(worldsmith) and worldsmith.active() and worldsmith.world_input(event): return


	if is_instance_valid(strata) and strata.world_input(event): return
	if actor_interaction != null and actor_interaction.world_input(event): return
	if not applied.is_empty() and paint_editor != null and paint_editor.world_input(event): return
	if applied.is_empty() or busy(): return
	if event is InputEventMouseButton:
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
		_commit_field()
		_drag_button = event.button_index if event.pressed else 0
		_last_cell = Vector2i(-1,-1)
	elif not event is InputEventMouseMotion: return
	var pos: Vector2i = host.world_cell_from_pointer_position(event.position, true)
	if pos.x < 0: return
	if _drag_button == 0 or pos == _last_cell: return
	_last_cell = pos
	if _drag_button == MOUSE_BUTTON_RIGHT or _tool.selected == 0:
		paint(pos,0 if _drag_button == MOUSE_BUTTON_RIGHT else int(applied.material))
		return
	_drag_button = 0
	match _tool.selected:
		1: place(model_choice(),Vector2(pos))
		# Actor contact is continuous geometry. Rounding the accepted pointer
		# to a material cell can move it outside a thin or clipped visible part.
		# Keep the same submitted camera and the picker's exact material fences.
		2: _pick(host.world_position_from_local_point(event.position, true))
		3:
			_position[0].value = pos.x
			_position[1].value = pos.y
			move_selected()
		4: place_source(pos)

func update_camera(presentation: Dictionary = {}, delta: float = 0.0) -> void:
	if not applied.is_empty() and display != null: display.settle(Setup.extent_of(applied))
	if applied.has("deckwalker") and _camera.selected == 1 and not _focus_pending and deckwalker.camera.follow(self,presentation,delta): return
	if not applied.is_empty() and _camera.selected == 1 and not _focus_pending and pixelboats.follow_camera(presentation,delta): return
	if not applied.is_empty() and _camera.selected == 1 and not _focus_pending and is_instance_valid(cableworks) \
			and cableworks._model() in cableworks.Settings.IDS and cableworks.camera.follow(self,presentation,delta): return
	if not applied.is_empty() and (_camera.selected == 1 or _focus_pending): focus_selected(presentation)

func _refresh_material_options() -> void:
	if host == null or host.simulation_worker == null: return
	var state: Dictionary = host.simulation_worker.get_material_primitives_configuration()
	var popup := _material_options.get_popup()
	var enabled := bool(state.get("ok",false)) and bool(state.get("available",false)) \
		and not bool(state.get("request_pending",false)) and _material_options_pending_sequence == 0
	for index: int in range(popup.item_count):
		var id := popup.get_item_id(index)
		var checked := bool(state.get("sand_wetting_enabled",false)) if id == 1 else \
			(bool(state.get("behaviour_primitives_enabled",false)) if id == 2 else \
			(int(state.get("absorption_mechanisms",0)) & (id - 100)) != 0)
		popup.set_item_checked(index,checked)
		popup.set_item_disabled(index,not enabled)
	if not _material_options_startup_checked:
		_material_options_startup_checked = true
		if not str(state.get("startup_refusal","")).is_empty():
			refuse(str(state.startup_refusal))
	if _material_options_pending_sequence > 0:
		var receipt: Dictionary = state.get("requests",{}).get(_material_options_pending_sequence,{})
		if int(receipt.get("sequence",-1)) == _material_options_pending_sequence:
			host.simulation_worker.acknowledge_material_primitives_configuration(_material_options_pending_sequence)
			_material_options_pending_sequence = 0
			if receipt.get("status","") == "applied":
				message = "Native material option applied to World generation %d." % int(receipt.observed_generation)
			else:
				refuse(str(receipt.get("reason","Native material option did not apply.")))


func _request_material_option(id: int) -> void:
	if host == null or host.simulation_worker == null: return
	var state: Dictionary = host.simulation_worker.get_material_primitives_configuration()
	var kind := "wetting" if id == 1 else ("profiles" if id == 2 else "mechanisms")
	var value: Variant
	if id == 1: value = not bool(state.get("sand_wetting_enabled",false))
	elif id == 2: value = not bool(state.get("behaviour_primitives_enabled",false))
	elif id in [101,102,104,108]: value = int(state.get("absorption_mechanisms",0)) ^ (id - 100)
	else: return
	var answer: Dictionary = host.simulation_worker.queue_material_primitives_configuration(
		kind,value,int(state.get("world_generation",-1)))
	if answer.get("accepted",false):
		_material_options_pending_sequence = int(answer.sequence)
		message = "Waiting for native material-configuration acknowledgment."
	else:
		refuse(str(answer.get("reason","Native material option refused.")))
	_refresh_material_options()


func _refresh_held_owner(reason: String) -> void:
	# The rig can be ahead of the last accepted World. In particular, a
	# gauge refresh would mark boat landmarks visited from that rejected pose.
	if pixelboats.persistence.busy():
		pixelboats.persistence._fail("Live voyage capture requires a healthy owner. Restore start.")
	elif not pixelboats.persistence.restoring.is_empty():
		pixelboats.persistence.poll()
	pixelboats.gauges.visible = false
	_flight_status.visible = false
	workspace_layout.update_activity(true,true)
	_status.text = "HELD · " + reason
	if not reason.contains("Restore start"): _status.text += ". Restore start before continuing."
	if not message.is_empty() and not message.contains(reason): _status.text += " · " + message
	_status.tooltip_text = _status.text
	if _details.is_visible_in_tree():
		_detail_label.text = _status.text + "\n" + _participation_report(host.latest_snapshot)
	if _performance.visible: _refresh_performance(host.tower_context)

func _process(_delta: float) -> void:
	if host == null: return
	if is_instance_valid(run_desk): run_desk.poll()

	pixel_flight.poll()
	holds.poll()
	water_character.poll()
	cableworks.refresh()
	deckwalker.refresh()
	# Restoring the ordinary shelf also restores canvas editing.
	if _activity_view != ActivityView.EDIT and workspace_layout != null and not workspace_layout.collapsed:
		_set_activity_view(ActivityView.EDIT)
	if _material_options_pending_sequence > 0 or not _material_options_startup_checked: _refresh_material_options()
	if actor_interaction != null: actor_interaction.poll()
	if _ambient_overlay_id > 0 and is_instance_valid(_ambient_overlay):
		var control: Dictionary = host.physical_actor_session.workbench_control(_ambient_overlay_id) if host.physical_actor_session != null else {}
		_ambient_overlay.present(control.get("diagnostics", {}), host.camera_origin.floor(), host.current_view_size, host.view_content_rect())
	_poll_flatten()
	if paint_editor != null and host.brush_preview != null: host.brush_preview.hide()
	reconcile_step_completion()
	if _pending_request_serial > 0 and host.pending_microscenario_apply.is_empty():
		if is_instance_valid(strata): strata.play_apply_failed()
		_pending_request_serial = 0
		_test_replacement_serial = 0
		_authored_load_notice_serial = 0
		_pending_places_save_path = ""
		_pending_generator_install = ""
		_pending_generated.clear()
		_pending_material_baseline.clear()
		_pending_retain_generated = false
		_pending_water_comparison = ""
		_pending_staged_liquid_selection.clear()
		_pending_material_demo = ""
		_pending_pilot_id = -1
		_pending_actor_workshop = false
		_pending_track_course = ""
		_pending_sandbox_demo = ""
		_pending_ambient_example = ""
		_actor_action = ""
		_liquid_action = false
		_saved_view.clear()
		_sync_roster()
		refuse(host.microscenario_error if not host.microscenario_error.is_empty() else "The requested change was not installed.")
	if not _reload_rollback.is_empty() and host.pending_microscenario_apply.is_empty() and pixel_flight.pending.is_empty():
		Fleet.restore_registry(_reload_rollback)
		_reload_rollback.clear()
	pixelboats.settle()
	if Time.get_ticks_msec()-_last_status_ms < 150: return
	_last_status_ms = Time.get_ticks_msec()
	if not host._workbench_frame_error.is_empty():
		_refresh_held_owner(host._workbench_frame_error)
		return
	if host.has_method("workbench_mechanical_active") and host.workbench_mechanical_active() \
			and not host.workbench_mechanics.fault.is_empty():
		_refresh_held_owner(host.workbench_mechanics.fault)
		return
	var cursor: Vector2i = host.world_cell_from_pointer_position(host.world_view.get_local_mouse_position(), true)
	var context: Dictionary = host.tower_context
	var source: Dictionary = context.get("workbench_source",{})
	if _stream_was_active and not source.get("stream_enabled",false):
		_stream.set_pressed_no_signal(false)
	_stream_was_active = source.get("stream_enabled",false)
	if host.physical_actor_overlay != null:
		host.physical_actor_overlay.show_workbench_source(source)
		var labels := {}
		# Names help while authoring. In play the machines speak for themselves unless the Lighting panel says otherwise.
		if host.physical_actor_session != null and (host.paused or lighting == null or bool(lighting.values.get("names",false))):
			for a: Dictionary in applied.get("actors",[]):
				var slot: int = host.physical_actor_session.slot_for_instance(int(a.id))
				var control := live_control(a)
				var role := "PILOT" if int(a.id) == pilot_id() else str(control.source)
				var caption := "#%d %s · %s" % [a.id,a.model,role]
				if _pilot_by_instance:
					# #2 and #4 may be the same model within one label width.
					# A human-capable peer has no live keyboard authority.
					if not control.enabled: role = "stopped"
					elif role == "human": role = "idle"
					caption = "#%d · %s" % [a.id,role]
				labels[slot] = {"text":caption,
					"color":Color("ffd37b") if int(a.id) == pilot_id() else (Color("c4b4ff") if control.source == "policy" else Color("82e3bb")),
					"selected":int(a.id) == selected_id()}
		host.physical_actor_overlay.show_actor_labels(labels)
	var gcr: Dictionary = context.get("workbench_gcr",{})
	var state := "Preparing" if not host.pending_microscenario_apply.is_empty() else ("Paused" if host.paused else "Playing")
	var reason: String = message
	# Show a current fault separately. Completed request errors are consumed
	# once above; an old rejection must not follow later successful actions.
	var owner_error: String = context.get("workbench_refusal","")
	if owner_error.is_empty() and gcr.get("valid") == false and gcr.get("reason") == "tracked_surface_unavailable":
		owner_error = "Tracked terrain unavailable · no body response applied."

	if host.latest_snapshot != null and host.latest_snapshot.simulation_failed:
		owner_error = host.latest_snapshot.last_tick_error
	if not owner_error.is_empty() and not reason.contains(owner_error):
		reason += " · " + owner_error
	_status.text = "%s · cell %s · %s · %s   |   source %d inserted / %d blocked" % [
		state,cursor,str(applied.get("extent","")),reason,int(source.get("inserted",0)),int(source.get("blocked",0))]
	_status.text += " · pilot " + pilot_description()
	if tracked_pilot():
		var drive: Dictionary = actor_observation(pilot_id()).get("pixeltanks",{})
		var gear: Dictionary = drive.get("equipment",{})
		_status.text += " · %d contacts · %.1f cells/s · %s" % [drive.get("contact_count",0),drive.get("chassis_speed",0.0),
			"BRAKE LATCHED [H]" if drive.get("brake_latched",false) else "S brake · H latch"]
		if not gear.is_empty():
			_status.text += " · %s · %d cells%s · feet %s" % [gear.kind,gear.get("bucket_cells",0),
				" pending" if gear.get("material_pending",false) else "", "down" if gear.get("outriggers_deployed",false) else "up"]

	_status.text += " · granular %s · active Water %s" % [gcr.get("response","pending"),_water_identity(context)]
	_status.tooltip_text = _status.text
	var instruments: bool = workspace_layout.show_instruments()
	_flight_status.text = pixel_flight.hud() if instruments and workspace_layout.group_visible("instruments") else ""
	if not _performance.visible: _performance_started_usec = 0
	_performance.visible = instruments and workspace_layout.group_visible("performance")
	_flight_status.visible = instruments and not _flight_status.text.is_empty()
	var flight_keys: bool = pixel_flight.pilot_controls_active()
	_flight_reset_button.text = "Reset selected" if flight_keys else "Reset selected [R]"
	_flight_burst_button.text = "Material burst" if flight_keys else "Burst [B]"
	if _performance.visible: _refresh_performance(context)
	elif _details.is_visible_in_tree(): simulation_scope.describe(self)
	workspace_layout.update_activity(host.paused,host.latest_snapshot != null and host.latest_snapshot.simulation_failed)
	water_spray.refresh(context)
	equipment.refresh(context)
	pixelboats.refresh(context)
	if _details.is_visible_in_tree():
		var selected := body_state(selected_id())
		var policy: Dictionary = context.get("liquid_solver_policy",{})
		var assignments := []
		for a: Dictionary in policy.get("assignments",[]):
			assignments.append("%s %s/%s" % [a.get("name",a.material),a.applied_family,a.applied_variant])
		var selected_row: Dictionary = {}
		var selected_body := -1
		if host.physical_actor_session != null:
			selected_body = host.physical_actor_session.bridge.actor_body_index(host.physical_actor_session.slot_for_instance(selected_id()))
		for receipt: Dictionary in gcr.get("rows",[]):
			if int(receipt.get("id",0))-1 == selected_body: selected_row = receipt
		var delivery: Dictionary = {}
		if host.physical_actor_session != null:
			var ledger: Dictionary = host.rapier_bridge.last_application
			for entry: Dictionary in ledger.get("bodies",[]):
				if int(entry.id)-1 == selected_body:
					delivery = entry
					break
			if delivery.is_empty(): delivery = {"refusal":ledger.get("refusal","pending")}
		var actual := "Observer" if selected.is_empty() else "%s #%d · mass %.3f · inertia %.3f · force ceiling %.2f · torque ceiling %.2f" % [
			selected.model,selected_id(),selected.mass,selected.inertia,selected.force_limit,selected.torque_limit]
		_detail_label.text = "%s\n%s\nWorld requested %s / native %s · body budget %s · native J %s / torque %s · arrivals %s · proxies %s\nRapier application %s\nLiquid r%d · %s\n%s" % [
			_runtime_label,actual,_requested_response,gcr.get("response","pending"),selected_row.get("budget","—"),selected_row.get("impulse","—"),
			selected_row.get("torque","—"),selected_row.get("arrival_count","—"),selected_row.get("proxy_count","—"),str(delivery),
			int(policy.get("maximum_rule_radius",0)),", ".join(assignments),str(ActorCatalog.entry(str(actor(applied,selected_id()).get("model",""))).get("controls",""))]
		_detail_label.text += "\nWorld limits · %s bodies, %s proxies, %s raster cells · arrivals %s bytes" % [
			gcr.get("body_limit","—"),gcr.get("proxy_limit","—"),gcr.get("world_mask_cell_limit","—"),gcr.get("arrival_storage_bytes","—")]
		_detail_label.text += "\n" + _participation_report(host.latest_snapshot)


func pixelflyers_environment(id: String, extent: Vector2i, aircraft: String) -> bool:
	return pixel_flight.load_environment(id,extent,aircraft)

func pixelflyers_edit(operation: String, values: Dictionary = {}) -> bool:
	return pixel_flight.edit(operation,values)

func pixelflyers_snapshot() -> Dictionary:
	return pixel_flight.snapshot()

func pixelflyers_key(event: InputEvent) -> bool:
	return pixel_flight.key(event)

func pixelflyers_save_snapshot(snapshot_name: String) -> bool:
	return pixel_flight.save_snapshot(snapshot_name)

func pixelflyers_experiment(id: String, action: String = "prepare") -> bool:
	return pixel_flight.experiment_control(id,action)


func pixelflyers_load_snapshot(snapshot_name: String) -> bool:
	var label: String = snapshot_name.strip_edges()
	if Setup._path(label).is_empty():
		return refuse("Use 1–48 letters, digits, underscores or hyphens for the snapshot name.")
	if not pixel_flight.pending.is_empty() or not pixel_flight._save_name.is_empty():
		return refuse("Wait for the current aircraft transaction before loading a snapshot.")
	if _name==null:
		return refuse("The Workbench snapshot controls are not mounted.")
	_name.text = label
	return load_setup()
