extends "res://scripts/object_shard_mechanical_workshop.gd"

## Opt-in Workbench-compatible view over the existing material owner. Rendering
## consumes its acknowledged snapshot; this scene owns no second simulation.
var _static_release: Button
var _moving_release: Button
var _compact_release: Button
var _m5_details: Label
var _lab_smoke: bool = false
var _lab_static_receipt: Dictionary = {}
var _lab_dynamic_receipt: Dictionary = {}
var _lab_published_intervals: int = 0
var _rate_started_usec: int = 0
var _rate_started_tick: int = 0
var _observed_rate: float = 0.0
var _mixed_mode: bool = false
var _display_micro: Dictionary = {}
var _lab_mixed_receipt: Dictionary = {}
const TransitionQueue = preload("res://scripts/object_shard_m5_transition_queue.gd")
const RepresentationPolicy = preload("res://scripts/object_shard_m5_representation_policy.gd")
const SceneGallery = preload("res://scripts/object_shard_m5_scene_gallery.gd")
# M5-TOWER-CONTINUATION-006: opt-in jam response. Off is the unassisted
# reference; Arrest stops a body at its previous pose against a packed jam;
# Bounce adds restitution 0.35 to the same arrest.
const JAM_MODES: Array = ["Off","Arrest","Bounce"]
const JAM_RESTITUTION: Array[float] = [0.0,0.0,0.35]
var _jam_mode: int = 0
var _interval_button: Button
var _jam_picker: OptionButton
var _sleep_toggle: CheckButton
var _debris_sleep: bool = false
# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: what sleeping rubble does with its weight.
const SLEEP_LOAD_MODES: Array = ["Weightless","Carried (wake)","Carried (rest)"]
var _sleep_load_mode: int = 0
var _sleep_load_picker: OptionButton
const RENAISSANCE_SCENARIOS: Array[String] = ["Capacity relief tower","Timber splinters","Steel frame","Blank authoring","Moving structure","Rubble basin","Compact lifecycle","Mixed destruction","Population challenge","Chemical destruction","Brick crumble"]
var _renaissance_queue: RefCounted
var _scenario: int = 0
var _tool: int = 0
var _compact_slot: int = 0
var _capacity_choice: OptionButton
var _active_compact_limit: int = 4
var _authoring_queue: Array[Dictionary] = []
var _batch_selection: Array[int] = []
var _rectangle_start := Vector2i(-1,-1)
var _last_painted := Vector2i(-1,-1)
var _display_compacts: Array = []
var _display_claims: Array = []
var _retirement_pumping: bool = false
var _native_edit_pumping: bool = false
var _diagnostic_events: Array[Dictionary] = []
var _last_admission_usec: int = 0
var _representation_overlay: bool = false
var _last_diagnostic_export: Dictionary = {}
var _component_inspection: Dictionary = {}
var _representation_policy: RefCounted = RepresentationPolicy.new()
var _auto_route_after_cut: bool = false
var _auto_retire_resting: bool = false
var _policy_resume_after_retirement: bool = false
var _last_policy_frontier: Dictionary = {}
var _last_policy_usec: int = 0
var _detail_scroll: ScrollContainer
var _control_column: VBoxContainer
var _scene_picker: OptionButton
var _tool_picker: OptionButton
var _support_picker: OptionButton
var _scene_help: Label
var _support_action: Button
var _reagent_action: Button
var _gallery_recipe: Dictionary = {}
var _gallery_support_group: int = 0
var _cleared_support_groups: Dictionary = {}
var _gallery_authored_receipt: Dictionary = {}
var _active_scenario: int = 0
var _impulse_direction: int = 0
var _impulse_speed: float = 18.0
var _rectangle_material: int = 43
var _cursor_cell := Vector2i(-1,-1)
var _show_supports: bool = true
var _advanced_controls: VBoxContainer
var _layout_queued: bool = false
var _cell_inspection: Dictionary = {}
var _cell_inspection_label: Label
var _material_labels: Dictionary = {}
var _material_colours: Dictionary = {}
var _compact_picker: OptionButton
var _cut_action: Button
var _impulse_action: Button
var _component_action: Button
var _selection_heading: Label
var _compact_cut_target: Dictionary = {}
var _compact_cut_texture: Texture2D
var _last_compact_cut_receipt: Dictionary = {}
var _world_clip: Control
var _world_content: Node2D
var _world_view_rect := Rect2()
# The fixed 60 Hz solver clock is independent of this presentation limit.
const MOTION_RATES: Array[int] = [10,20,30,60]
var _motion_rate := 30
var _motion_picker: OptionButton
var _view_zoom: int = 1
var _view_focus_world := Vector2(256,128)
var _view_picker: OptionButton
var _impulse_direction_picker: OptionButton
var _impulse_strength_picker: OptionButton
var _complete_action: Button
var _cancel_compact_action: Button
var _compact_cut_pumping: bool = false
var _compact_cut_last_frame: int = -1
var _compact_cut_started_usec: int = 0
var _compact_cut_pipeline: Array[Dictionary] = []
var _compact_pending_message: String = ""
var _shared_acceleration_scene: bool = false



func _ready() -> void:
	_paused = true
	_extent = Vector2i(512,256)
	_population = 16
	_lab_smoke = OS.get_cmdline_user_args().has("--m5-renaissance-smoke")
	_shared_acceleration_scene = OS.get_cmdline_user_args().has("--objectshard004-shared-acceleration")
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--m5-gallery":
			_scenario = SceneGallery.FIRST_SCENARIO
		elif argument.begins_with("--m5-scene="):
			var requested: int = SceneGallery.scenario_for_key(argument.trim_prefix("--m5-scene="))
			if requested >= 0:
				_scenario = requested
	_make_ui()
	_world_clip = Control.new()
	_world_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_clip.clip_contents = true
	add_child(_world_clip)
	_world_content = Node2D.new()
	_world_clip.add_child(_world_content)
	_world_sprite = Sprite2D.new()
	_world_sprite.centered = false
	_world_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_content.add_child(_world_sprite)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_selection)
	_world_content.add_child(_overlay)
	get_viewport().size_changed.connect(_layout)
	_replace_world()
	_layout()
	print("OBJECT_SHARD_M5_RENAISSANCE_READY ",JSON.stringify({"ok":not _stopped,"scene":scene_file_path,
		"scene_path":scene_file_path,"project_path":ProjectSettings.globalize_path("res://"),
		"executable_path":OS.get_executable_path(),"display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"experimental":true,
		"scenario":_active_scenario,"scene_key":_gallery_recipe.get("key","original-fixture"),
		"startup_failures":_failures,"startup_notice":_notice.text,
		"motion_contract":_owner.m5_motion_contract() if _owner != null else {},
		"recipe_schema":_gallery_recipe.get("schema","original-fixture"),
		"recipe_gravity":_gallery_recipe.get("gravity",60.0 if _shared_acceleration_scene else 156.0),
		"display_observation":_display_observation()}))
	if _lab_smoke:
		_run_lab_smoke.call_deferred()


func _display_observation(read_rendered_texture: bool = false) -> Dictionary:
	var window_pixels: Vector2i = get_window().size
	var logical_size: Vector2 = get_viewport().get_visible_rect().size
	var screen_pixels: Vector2i = Vector2i.ZERO
	var rendered_pixels: Vector2i = Vector2i.ZERO
	if DisplayServer.get_name() != "headless":
		screen_pixels = DisplayServer.screen_get_size()
		if read_rendered_texture:
			var actual_texture: ViewportTexture = get_tree().root.get_texture()
			if actual_texture != null:
				var actual_image: Image = actual_texture.get_image()
				if actual_image != null:
					rendered_pixels = Vector2i(actual_image.get_width(),actual_image.get_height())
	return {"window_pixels":[window_pixels.x,window_pixels.y],
		"rendered_viewport_pixels":[rendered_pixels.x,rendered_pixels.y],
		"logical_size":[logical_size.x,logical_size.y],
		"screen_pixels":[screen_pixels.x,screen_pixels.y],
		"configured_target":[int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height"))]}


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	# Text should retain antialiased strokes when the hosted window is scaled
	# below the 1920x1080 logical canvas. World material pixels stay nearest.
	margin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left",32)
	margin.add_theme_constant_override("margin_right",32)
	margin.add_theme_constant_override("margin_top",20)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	_control_column = column
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	column.resized.connect(_queue_renaissance_layout)
	var heading := Label.new()
	heading.text = "CYBERSAND / DESTRUCTION LABORATORY"
	heading.add_theme_font_size_override("font_size",26)
	heading.add_theme_color_override("font_color",Color("#86e2ca"))
	column.add_child(heading)
	var subtitle := Label.new()
	subtitle.text = "EXPERIMENTAL · DRAFT / HOLD     Create · cut · collapse · repeat     Space pauses · Period steps · F2 returns"
	column.add_child(subtitle)
	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("separation",10)
	column.add_child(controls)
	_button(controls,"Reset selected scenario",func() -> void: _mixed_mode = false; _replace_world())
	_pause_button = _button(controls,"Resume",_toggle_pause)
	_interval_button = _button(controls,"Single interval",_single_interval)
	_cut_action = _button(controls,"Cut selected",_request_selected_cut)
	_static_release = _button(controls,"Promote painted structures",_promote_renaissance_structures)
	_moving_release = _button(controls,"Release native",func() -> void: _queue_renaissance_route(false))
	_compact_release = _button(controls,"Release compact",func() -> void: _queue_renaissance_route(true))
	var settings := HFlowContainer.new()
	settings.add_theme_constant_override("separation",10)
	column.add_child(settings)
	_segment_picker = _selector(settings,"Mechanical segments",SEGMENTS,2,func(index: int) -> void: _segments = SEGMENTS[index])
	_worker_picker = _selector(settings,"Native workers on reset",WORKERS,0,func(index: int) -> void: _workers = WORKERS[index])
	var jam_heading := Label.new()
	jam_heading.text = "Jam response"
	settings.add_child(jam_heading)
	_jam_picker = OptionButton.new()
	for mode: String in JAM_MODES:
		_jam_picker.add_item(mode)
	_jam_picker.selected = _jam_mode
	_jam_picker.tooltip_text = "Off: a packed debris jam holds play (reference). Arrest: the jammed body stops at its previous pose. Bounce: it rebounds (restitution 0.35).\nTower: try 2 mechanical segments with Bounce, or 8 with either response. At 4 the Tower can still stop."
	_jam_picker.item_selected.connect(_set_jam_mode)
	settings.add_child(_jam_picker)
	_sleep_toggle = CheckButton.new()
	_sleep_toggle.text = "Debris sleep"
	_sleep_toggle.tooltip_text = "Experimental. Resting native rubble skips motion. Sleeping weight controls its load on supports. Small support movements may not wake it. Switch off to wake all."
	_sleep_toggle.button_pressed = _debris_sleep
	_sleep_toggle.toggled.connect(_set_debris_sleep)
	settings.add_child(_sleep_toggle)
	_sleep_load_picker = OptionButton.new()
	for label: String in SLEEP_LOAD_MODES:
		_sleep_load_picker.add_item("Sleeping weight: " + label)
	_sleep_load_picker.select(_sleep_load_mode)
	_sleep_load_picker.tooltip_text = "What sleeping rubble does with its weight (only while Debris sleep is on).\nWeightless: the original sleep; resting rubble stops pressing on what holds it.\nCarried (wake): its weight and turning effect still reach the supporting body every step, as awake rubble's would. Loaded supports stay awake.\nCarried (rest): the same weight is held as a steady force on the support, so a settled support can sleep and still carries it the moment it is disturbed."
	_sleep_load_picker.item_selected.connect(_set_sleep_load_mode)
	settings.add_child(_sleep_load_picker)
	var timing := CheckButton.new()
	timing.text = "Timing diagnostics"
	timing.toggled.connect(_renaissance_timing)
	settings.add_child(timing)
	var overlay_toggle := CheckButton.new()
	overlay_toggle.text = "Representation overlay"
	overlay_toggle.button_pressed = _representation_overlay
	overlay_toggle.toggled.connect(func(enabled: bool) -> void: _representation_overlay = enabled; _present())
	settings.add_child(overlay_toggle)
	_button(settings,"New mixed demonstration",_start_mixed)
	_complete_action = _button(settings,"Complete pending transfer",_request_pending_transfer)
	_cancel_compact_action = _button(settings,"Cancel pending cut",_request_cancel_compact_cut)
	_cancel_compact_action.tooltip_text = "Cancel before the original fragment is frozen for replacement. Later cuts must be completed. If cancellation cleanup is held, click again to retry it."
	_button(settings,"Ordinary material workshop",func() -> void: _leave_scene("res://object_shard_workshop.tscn"))
	_make_renaissance_controls(column)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_color_override("font_color",Color("#e6cf89"))
	column.add_child(_notice)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_detail_scroll.clip_contents = true
	layer.add_child(_detail_scroll)
	_detail_panel = VBoxContainer.new()
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail_panel)
	_cell_inspection_label = Label.new()
	_cell_inspection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cell_inspection_label.add_theme_font_size_override("font_size",16)
	_cell_inspection_label.add_theme_color_override("font_color",Color("#a8c6ce"))
	_cell_inspection_label.visible = false
	_detail_panel.add_child(_cell_inspection_label)
	_selection_heading = Label.new()
	_selection_heading.text = "SELECTED COHERENT MATERIAL"
	_selection_heading.add_theme_font_size_override("font_size",20)
	_detail_panel.add_child(_selection_heading)
	_magnifier = TextureRect.new()
	_magnifier.custom_minimum_size = Vector2(280,100)
	_magnifier.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_magnifier.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_magnifier.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_panel.add_child(_magnifier)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_size_override("font_size",16)
	_detail_panel.add_child(_detail)
	_m5_details = Label.new()
	_m5_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_m5_details.add_theme_font_size_override("font_size",15)
	_detail_panel.add_child(_m5_details)


func _replace_world() -> void:
	if not _retire_world():
		return
	_pause_button.disabled = false
	_interval_button.disabled = false
	_active_scenario = _scenario
	_compact_cut_target.clear()
	_compact_cut_texture = null
	_last_compact_cut_receipt.clear()
	_compact_cut_pumping = false
	_compact_cut_last_frame = -1
	_compact_cut_started_usec = 0
	_compact_cut_pipeline.clear()
	_view_zoom = 1
	_view_focus_world = Vector2(_extent)*0.5
	_view_picker.select(0)
	_gallery_recipe = SceneGallery.recipe(_active_scenario)
	if _shared_acceleration_scene and not _gallery_recipe.is_empty():
		# A separately versioned owner assessment retains the original recipe.
		_gallery_recipe = _gallery_recipe.duplicate(true)
		_gallery_recipe["historical_schema"] = _gallery_recipe.schema
		_gallery_recipe["historical_gravity"] = _gallery_recipe.gravity
		_gallery_recipe["schema"] = "cybersand.objectshard004.shared-acceleration-scene.v1"
		_gallery_recipe["gravity"] = 60.0
		_gallery_recipe["domain"] = str(_gallery_recipe.domain).replace("Explicit slow-fall scene (gravity 24).", "Shared-acceleration recut assessment.")+" Owner assessment v1 uses shared acceleration 60 cells/s²."
		_gallery_recipe["instructions"] = str(_gallery_recipe.instructions).replace("Slow-fall recutting:","Recutting:")
	_gallery_authored_receipt.clear()
	_gallery_support_group = 0
	_cleared_support_groups.clear()
	_paused = true
	_pause_button.text = "Resume"
	_stopped = false
	_clock = 0.0
	_intervals = 0
	_last_interval_observation.clear()
	_terminal_interval_failure.clear()
	_selected = 0
	_replacements += 1
	_extent = Vector2i(512,256)
	_viewport = SubViewport.new()
	_viewport.world_2d = World2D.new()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	PhysicsServer2D.space_set_active(_viewport.world_2d.space,false)
	_host = Node2D.new()
	_viewport.add_child(_host)
	_world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if _world == null or not _world.diagnostic_reset({"extent":_extent,"workbench":true,"workers":_workers}):
		_stop("The source-matched native World is unavailable.")
		return
	_active_workers = _workers
	_world.set_simulation_window_enabled(false)
	if _scenario == 5:
		_world.diagnostic_fill_rect(Vector2i(8,160),Vector2i(3,64),1)
		_world.diagnostic_fill_rect(Vector2i(501,160),Vector2i(3,64),1)
	if not _world.diagnostic_fill_rect(Vector2i(0,224),Vector2i(512,4),1) or not _world.simulation_tick():
		_stop("Native terrain setup was refused.")
		return
	_owner = MaterialOwner.new()
	_active_compact_limit = _capacity_choice.get_selected_id()
	_compact_slot = 0
	_compact_picker.clear()
	for slot: int in range(_active_compact_limit):
		_compact_picker.add_item("Compact slot %d" % slot)
	var admitted: Dictionary = _owner.initialize_material_owner(_host,_world,Rect2i(Vector2i.ZERO,_extent),
		float(_gallery_recipe.get("gravity",60.0 if _shared_acceleration_scene else 156.0)),
		"shared_uniform60" if _shared_acceleration_scene else "diagnostic_fixed60",_active_compact_limit)
	if not admitted.get("accepted",false):
		_stop("The material owner refused initialization.")
		return
	if _debris_sleep:
		var sleep_result: Dictionary = _owner.set_debris_sleep(true)
		if not sleep_result.get("accepted", false):
			_stop("Debris sleep refused: " + str(sleep_result.get("reason", "unknown")))
			return
	if _sleep_load_mode != 0 and _owner.has_method("set_debris_sleep_load"):
		var load_result: Dictionary = _owner.set_debris_sleep_load(_sleep_load_mode)
		if not load_result.get("accepted", false):
			_stop("Sleeping weight refused: " + str(load_result.get("reason", "unknown")))
			return
	if _jam_mode != 0:
		var jam: Dictionary = _owner.set_contact_arrest(true,JAM_RESTITUTION[_jam_mode])
		if not jam.get("accepted",false):
			_stop("Jam response refused: " + str(jam.get("reason","unknown")))
			return
	# Fixed, grid-aligned parents isolate the current conservative placement
	# domain. Released lattice claims use their separately declared motion law.
	var population: int = int(_gallery_recipe.expected_bodies) if not _gallery_recipe.is_empty() else (0 if _scenario == 3 else 16)
	if not _gallery_recipe.is_empty():
		_gallery_authored_receipt = _author_gallery_recipe()
		if not _gallery_authored_receipt.get("accepted",false):
			_stop("Gallery authoring refused: " + str(_gallery_authored_receipt.get("reason","unknown")))
			return
	else:
		for index: int in range(population):
			if not _author_renaissance_parent(index):
				_stop("Structural scenario authoring was refused.")
				return
	var synchronized: Dictionary = _owner.synchronize_population()
	if not synchronized.get("accepted",false) or _owner._material_bodies.size() != population:
		_gallery_authored_receipt["synchronization"] = synchronized.duplicate(true)
		_stop("The selected scenario installed %d / %d coherent bodies (%s)." % [_owner._material_bodies.size(),population,str(synchronized.get("reason","unknown"))])
		return
	_hold_renaissance_sources()
	_renaissance_queue = TransitionQueue.new()
	_renaissance_queue.initialize(_owner)
	_authoring_queue.clear()
	_batch_selection.clear()
	_diagnostic_events.clear()
	_component_inspection.clear()
	_cell_inspection.clear()
	_cell_inspection_label.visible = false
	_representation_policy.reset()
	_last_policy_frontier.clear()
	_policy_resume_after_retirement = false
	_static_release.disabled = not _owner.has_method("request_m5_transfer") or not _owner.m5_status().get("ok",false)
	_moving_release.disabled = _static_release.disabled
	_compact_release.disabled = _static_release.disabled or not _owner.has_method("request_m5_microfragment")
	_notice.text = "Select a structure, cut its bridge, then choose native or compact routing. Paint on empty terrain and promote it in the blank scenario. Most scenario sources remain stationary; released fragments move."
	_refresh_gallery_controls()
	if _static_release.disabled:
		_stop("This native runtime does not expose source-matched M5 transfer admission.")
		return
	_rate_started_usec = Time.get_ticks_usec()
	_rate_started_tick = _world.get_tick_index()
	_observed_rate = 0.0
	_layout()
	if _gallery_recipe.has("recut_recipe"):
		_impulse_direction = int(_gallery_recipe.recut_recipe.spin_direction)
		_impulse_speed = float(_gallery_recipe.recut_recipe.spin_strength)
		_impulse_direction_picker.select(_impulse_direction)
		for item: int in range(_impulse_strength_picker.item_count):
			if _impulse_strength_picker.get_item_id(item)==int(_impulse_speed):
				_impulse_strength_picker.select(item)
		_tool = 0
		_tool_picker.select(0)
		_set_renaissance_view(int(_gallery_recipe.initial_zoom))
		_notice.text = str(_gallery_recipe.domain)
	if _scenario == 7:
		_seed_renaissance_mixed()


func _transfer_selected(dynamic: bool) -> Dictionary:
	_paused = true
	_pause_button.text = "Resume"
	var selected: Dictionary = _selected_shard()
	if selected.is_empty() or not _owner.has_method("request_m5_transfer"):
		_notice.text = "Select an admitted body with a detached component."
		return {"accepted":false,"reason":"selected_transfer_unavailable"}
	var result: Dictionary = _owner.request_m5_transfer(int(selected.id),dynamic)
	if result.get("accepted",false):
		_notice.text = "Detached structural material admitted to moving native debris. Resume or single-step." if dynamic else "Detached RedBrick placed into native terrain through the acknowledged transfer."
	else:
		_notice.text = "Transfer held or refused: " + str(result.get("reason",result.get("outcome","unknown")))
	_present()
	return result


func _start_mixed() -> void:
	_scenario = 7
	_mixed_mode = true
	_replace_world()


func _seed_renaissance_mixed() -> void:
	if _stopped or _owner == null:
		return
	var ids: Array = _owner._material_bodies.keys()
	ids.sort()
	for index: int in range(2):
		_selected = int(ids[index])
		_split_selected()
		if _stopped:
			return
	_selected = int(ids[0])
	var compact: Dictionary = _transfer_compact()
	_selected = int(ids[1])
	var native: Dictionary = _transfer_selected(true) if compact.get("accepted",false) else {}
	_lab_mixed_receipt = {"compact":compact,"native":native}
	if not compact.get("accepted",false) or not native.get("accepted",false):
		_notice.text = "Mixed demonstration held at its actual transfer boundary."
		return
	_notice.text = "Mixed World ready: sixteen full bodies, one compact fragment and native RedBrick debris. Resume to observe their shared motion and contact."
	_present()


func _transfer_compact() -> Dictionary:
	_paused = true
	_pause_button.text = "Resume"
	var selected: Dictionary = _selected_shard()
	if selected.is_empty() or _owner == null:
		return {"accepted":false,"reason":"selected_transfer_unavailable"}
	var result: Dictionary = _owner.request_m5_microfragment(int(selected.id))
	_notice.text = "Compact RedBrick fragment admitted. Its exact material remains in the Registry. Resume or single-step." if result.get("accepted",false) else "Compact transfer held or refused: " + str(result.get("reason",result.get("outcome","unknown")))
	_present()
	return result


func _complete_pending() -> void:
	_pause_renaissance_edit()
	if _owner == null:
		return
	if _owner.has_method("continue_m5_micro_split") and bool(_owner.m5_status().get("compact_split",{}).get("pending",false)):
		var receipt: Dictionary = _owner.continue_m5_micro_split()
		_publish_compact_cut_receipt(receipt,"compact-cell-cut-forward")
		return
	if _owner._m5_native_edit_pending:
		_native_edit_pumping = true
	elif _renaissance_queue != null and _renaissance_queue.has_work():
		_renaissance_queue.resume_known_pending()
	elif _owner._m5_retirement_pending:
		_retirement_pumping = true
	elif _owner._m5_pending:
		var receipt: Dictionary = _owner.continue_m5_transfer("",1)
		_record_renaissance_event("transfer-forward",receipt)
		_notice.text = "Forward completion: "+str(receipt.get("phase",receipt.get("reason","held")))
	else:
		_notice.text = "No pending material transition."


func _stop(message: String) -> void:
	super._stop(message)
	if is_instance_valid(_status):
		_status.text = "Held   Last published tick %d   Reset selected scenario to continue" % int(_frame.get("tick", -1))
	if is_instance_valid(_pause_button):
		_pause_button.text = "Held"
		_pause_button.disabled = true
	if is_instance_valid(_interval_button):
		_interval_button.disabled = true


func _interval_refusal_detail(result: Dictionary) -> String:
	var detail := super._interval_refusal_detail(result)
	if detail not in ["native_semantic_completion", "native_semantic_completion_failed"] or _world == null:
		return detail
	var contact: Dictionary = _world.object_shard_m5_status().get("native_contact", {})
	if not contact.get("held", false):
		return detail
	var reason := str(contact.get("hold_reason", ""))
	match reason:
		"native_contact_quantized_energy":
			return "rounding the debris impulse would add energy [" + reason + "]"
		"native_contact_incompatible_tie":
			return "debris met conflicting blockers at the same time [" + reason + "]"
	return reason if not reason.is_empty() else detail


func _present() -> void:
	_compact_pending_message = ""
	super._present()
	# The clipping container is presentation only. Its child transform cancels
	# its placement, preserving the existing World-to-screen coordinate map.
	for sprite: Sprite2D in _sprites.values():
		if sprite.get_parent()!=_world_content:
			sprite.reparent(_world_content,false)
	if _owner == null or _stopped or not _frame.get("ok",false):
		return
	var status: Dictionary = _owner.m5_presentation_status(_representation_overlay) if _owner.has_method("m5_presentation_status") else _owner.m5_status()
	# Native presentation values are already detached; these consumers only
	# read them. Avoid another deep copy of the optional 4,096-claim overlay.
	_display_compacts = status.get("microfragments",[])
	_display_claims = status.get("motion",[])
	if int(status.get("microfragment_count",0))>0:
		_load_renaissance_material_presentation()
	var counts: Array = _renaissance_census(status)
	var lines: Array[String] = []
	for compact: Dictionary in _display_compacts:
		lines.append("%d: %d cells / generation %s / %s" % [int(compact.slot),compact.inventory.size(),str(compact.observation.destination_generation),"resting" if compact.observation.sleeping else "moving"] if compact.active else "%d: available" % int(compact.slot))
	var elapsed: int = Time.get_ticks_usec()-_rate_started_usec
	if elapsed>=1000000:
		_observed_rate = float(int(_frame.tick)-_rate_started_tick)*1000000.0/float(elapsed)
		_rate_started_usec = Time.get_ticks_usec()
		_rate_started_tick = int(_frame.tick)
	var native_count := int(status.get("motion_active", 0))
	var native_label := "Moving native %d" % native_count
	if _debris_sleep:
		var sleepers := int(status.get("debris", {}).get("asleep_now", 0))
		native_label = "Native %d (%d asleep)" % [native_count, sleepers]
		if _sleep_load_mode != 0 and _owner.has_method("debris_sleep_load_status"):
			var carried: Dictionary = _owner.debris_sleep_load_status()
			native_label += ", weight on %d bodies" % int(carried.get("charged_owners", 0)) if _sleep_load_mode == 2 \
				else ", %d carried" % int(carried.get("last_skipped", 0))
	_status.text = "Full %d / 16   Compact %d / %d   %s   Deposit events %s   Frontier %d   %.1f ticks/s   Segments %d" % [_owner._material_bodies.size(),int(status.get("microfragment_count",0)),_active_compact_limit,native_label,str(status.get("debris",{}).get("deposited",0)),int(_frame.tick),_observed_rate,_segments]
	if _owner.has_method("request_m5_micro_split") and _owner._m5_split_pending:
		var cut_phase: String = str(status.get("compact_split",{}).get("phase","unknown"))
		_compact_pending_message = "Cut cleanup held. Retry Cancel pending cut." if cut_phase=="Cancelled" else "Cut pending at %s. Simulation and reset remain held." % cut_phase
		# This persistent state line is separate from the last input notice:
		# a refused Reset or Step must not hide the required cleanup action.
		_status.text += "\n" + _compact_pending_message
	var environmental: Array[String] = []
	for item: Array in [[3,"Water"],[2,"Sand"],[12,"Acid"],[8,"Lava"],[6,"Fire"],[4,"Smoke"]]:
		if int(counts[int(item[0])])>0:
			environmental.append("%s %d" % [str(item[1]),int(counts[int(item[0])])])
	var environmental_text: String = "\n"+" / ".join(environmental) if not environmental.is_empty() else ""
	_m5_details.text = "MATERIAL CENSUS · ALL OWNERS\nRedBrick %d / Wood %d / SteelPlate %d\nWall %d%s\n\nCOMPACT SLOTS\n%s\n\nHeld material %d cells\nTransfer %s\nRetirement %s\n\nShift-click: batch up to four sources\nSpace: pause / resume\nPeriod: one native interval\n\nRetirement requires actual rest, ambient RedBrick, native support and projection within 0.05 cell. Ineligible fragments retain custody. Paint and chemistry may refuse while compact material is active." % [int(counts[43]),int(counts[7]),int(counts[62]),int(counts[1]),environmental_text,"\n".join(lines),int(status.get("held_atoms",0)),str(status.get("phase","Empty")),str(status.get("retirement",{}).get("phase","Empty"))]
	if _diagnostics_enabled:
		_m5_details.text += "\n\nOwner interval %.2f ms\nWorst transfer stage %.2f ms\nBudget checked between indivisible operations." % [float(_last_interval_usec)/1000.0,float(_last_admission_usec)/1000.0]
	if not _component_inspection.is_empty():
		var inspected: Dictionary = _component_inspection
		var selected: Dictionary = _selected_shard()
		var captured: Dictionary = inspected.get("capture",{})
		var fresh: bool = str(selected.get("id",0))==str(inspected.get("source_id",-1)) and str(selected.get("material_revision",0))==str(inspected.get("material_revision",-1))
		fresh = fresh and str(selected.get("generation",0))==str(captured.get("source_generation",-1)) and str(selected.get("geometry_revision",0))==str(captured.get("geometry_revision",-1))
		fresh = fresh and str(_frame.get("tick",0))==str(captured.get("captured_tick",-1))
		_m5_details.text += "\n\nCOMPONENT INSPECTION\n"+("Fresh capture" if fresh else "Stale capture: inspect again")
		_m5_details.text += "\n"+str(inspected.get("summary","No supported detached component."))
	_m5_details.text += "\n\nPOLICY\nRoute after cut: %s / resting retirement: %s" % ["on" if _auto_route_after_cut else "off","on" if _auto_retire_resting else "off"]
	if not _gallery_recipe.is_empty():
		_m5_details.text += "\n\nSCENE\n" + str(_gallery_recipe.title) + "\n" + str(_gallery_recipe.domain)
	if not _batch_selection.is_empty():
		_m5_details.text += "\n\nSELECTED BATCH\n" + str(_batch_selection)
	if _diagnostics_enabled and _auto_retire_resting:
		_m5_details.text += "\nCompact policy observation %.3f ms" % (float(_last_policy_usec)/1000.0)
	if not _cell_inspection.is_empty():
		_cell_inspection_label.visible = true
		var cell: Dictionary = _cell_inspection.payload
		var coordinate: Array = _cell_inspection.local_cell if _cell_inspection.has("local_cell") else _cell_inspection.world_cell
		_cell_inspection_label.text = "CLICKED MATERIAL\n%s · %s (%d)\n%s cell (%d, %d)\nState A %d · State B %d · temperature %d\nSnapshot at tick %d; current tick %d. Click material again to refresh.\n" % [
			str(_cell_inspection.owner_label),str(cell.material_name),int(cell.material),
			"Local" if _cell_inspection.has("local_cell") else "World",int(coordinate[0]),int(coordinate[1]),
			int(cell.state_a),int(cell.state_b),int(cell.temperature),int(_cell_inspection.tick),int(_frame.tick)]
	_present_compact_cut_target()
	_overlay.queue_redraw()


func _present_compact_cut_target() -> void:
	var selected_compact: bool = not _compact_cut_target.is_empty()
	_cancel_compact_action.disabled = _owner == null or not _owner.has_method("cancel_m5_micro_split") or not _owner._m5_split_pending
	_cut_action.text = "Cut compact cell" if selected_compact else "Cut selected"
	_cut_action.disabled = selected_compact and (bool(_compact_cut_target.get("retired",false)) or _renaissance_busy())
	_impulse_action.disabled = selected_compact
	_component_action.disabled = selected_compact
	_moving_release.disabled = selected_compact
	_compact_release.disabled = selected_compact
	_selection_heading.text = "SELECTED COMPACT MATERIAL" if selected_compact else "SELECTED COHERENT MATERIAL"
	if not selected_compact:
		return
	_magnifier.texture = _compact_cut_texture
	var matching: bool = false
	var free_slots: int = 0
	for compact: Dictionary in _display_compacts:
		if not compact.get("active",false):
			free_slots += 1
		elif int(compact.slot)==int(_compact_cut_target.slot) and compact.observation==_compact_cut_target.observation:
			matching = true
	var selection_state: String = "Source retired by completed cut; select a child cell." if _compact_cut_target.get("retired",false) else ("Completed source observation still matches." if matching else "Observation changed. Reselect a compact cell before cutting.")
	_detail.text = "Slot %d · generation %s\nSelected local cell (%d, %d) · index %d\n%s\n\nCut compact cell removes exactly this cell and creates two compact children. It requires ambient zero-state RedBrick, two disconnected children, two already-free slots and unchanged source geometry. Verified World supports and owned-body contact are allowed; foreign contact is refused.\n\nFree slots now: %d / %d. Refusals retain existing material and report the actual owner reason." % [
		int(_compact_cut_target.slot),str(_compact_cut_target.generation),int(_compact_cut_target.local.x),int(_compact_cut_target.local.y),
		int(_compact_cut_target.atom.local_index),selection_state,free_slots,_active_compact_limit]
	if not _last_compact_cut_receipt.is_empty():
		_detail.text += "\n\nLast compact cut: %s · %s" % [str(_last_compact_cut_receipt.get("phase","refused")),str(_last_compact_cut_receipt.get("reason",""))]
		if _last_compact_cut_receipt.get("pending",false):
			_detail.text += "\nNative cancellation is acknowledged. Retry Cancel pending cut for retained helper cleanup." if _last_compact_cut_receipt.phase=="Cancelled" else "\nPending custody retained. Complete pending transfer explicitly continues the same transaction. Cancellation is admitted only before freeze."
	if _diagnostics_enabled and not _compact_cut_pipeline.is_empty():
		var last: Dictionary = _compact_cut_pipeline.back()
		_detail.text += "\n\nCut scheduling: %d bounded calls; last owner %.3f ms, whole call %.3f ms. Request elapsed %.3f ms includes frame scheduling. These are wall times, not owner-machine FPS." % [
			_compact_cut_pipeline.size(),float(last.owner_elapsed_usec)/1000.0,float(last.whole_elapsed_usec)/1000.0,float(last.elapsed_since_request_usec)/1000.0]


# Children keep their parent's coordinate frame. Cache only exposed edges
# at selection time so sibling cells and padding are never highlighted.
var _compact_outline := PackedVector2Array()


static func _inventory_outline(inventory: Array, width: int) -> PackedVector2Array:
	var occupied: Dictionary = {}
	for atom: Dictionary in inventory:
		var index := int(atom.local_index)
		occupied[Vector2i(index % width,index / width)] = true
	var lines := PackedVector2Array()
	for cell: Vector2i in occupied:
		var p := Vector2(cell)
		if not occupied.has(cell + Vector2i.UP):
			lines.append(p)
			lines.append(p + Vector2.RIGHT)
		if not occupied.has(cell + Vector2i.RIGHT):
			lines.append(p + Vector2.RIGHT)
			lines.append(p + Vector2.ONE)
		if not occupied.has(cell + Vector2i.DOWN):
			lines.append(p + Vector2.ONE)
			lines.append(p + Vector2.DOWN)
		if not occupied.has(cell + Vector2i.LEFT):
			lines.append(p + Vector2.DOWN)
			lines.append(p)
	return lines


func _draw_selection() -> void:
	if _compact_cut_target.is_empty():
		super._draw_selection()
	if _show_supports and not _gallery_recipe.is_empty():
		var groups: Array = _gallery_recipe.get("support_groups",[])
		if _gallery_support_group>=0 and _gallery_support_group<groups.size() and not _cleared_support_groups.has(_gallery_support_group):
			for rectangle: Rect2i in groups[_gallery_support_group].rectangles:
				_overlay.draw_rect(Rect2(_origin+Vector2(rectangle.position)*_scale,Vector2(rectangle.size)*_scale),Color("#f0d77a"),false,1.5)
		for reagent: Dictionary in _gallery_recipe.get("reagent",[]):
			_overlay.draw_circle(_origin+(Vector2(reagent.position)+Vector2(0.5,0.5))*_scale,maxf(3.0,_scale*1.5),Color("#7ee76c"),false,1.5)
	if _rectangle_start.x>=0 and _cursor_cell.x>=0:
		var first := Vector2i(mini(_rectangle_start.x,_cursor_cell.x),mini(_rectangle_start.y,_cursor_cell.y))
		var size := Vector2i(absi(_rectangle_start.x-_cursor_cell.x)+1,absi(_rectangle_start.y-_cursor_cell.y)+1)
		var colour := Color("#86e2ca") if size.x*size.y<=256 else Color("#ff867d")
		_overlay.draw_rect(Rect2(_origin+Vector2(first)*_scale,Vector2(size)*_scale),Color(colour,0.12),true)
		_overlay.draw_rect(Rect2(_origin+Vector2(first)*_scale,Vector2(size)*_scale),colour,false,1.5)
	for id: int in _batch_selection:
		if _sprites.has(id):
			var sprite: Sprite2D = _sprites[id]
			var points := PackedVector2Array()
			var size: Vector2 = sprite.texture.get_size()
			for point: Vector2 in [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y),Vector2.ZERO]:
				points.append(sprite.transform*point)
			_overlay.draw_polyline(points,Color("#d4b6ff"),2.0)
	for compact: Dictionary in _display_compacts:
		if not compact.get("active",false):
			continue
		var pose: Array = compact.observation.pose
		var width: int = int(compact.bounds[2])
		_overlay.draw_set_transform(_origin+Vector2(pose[0],pose[1])*_scale,float(pose[2]),Vector2.ONE*_scale)
		for atom: Dictionary in compact.inventory:
			var index: int = int(atom.local_index)
			_overlay.draw_rect(Rect2(Vector2(index%width,index/width),Vector2.ONE),_material_colours.get(int(atom.material),Color.MAGENTA))
		if _representation_overlay:
			_overlay.draw_rect(Rect2(Vector2.ZERO,Vector2(compact.bounds[2],compact.bounds[3])),Color("#f0d77a"),false,0.35)
		if not _compact_cut_target.is_empty() and int(compact.slot)==int(_compact_cut_target.slot) and str(compact.observation.destination_generation)==str(_compact_cut_target.generation):
			if not _compact_outline.is_empty():
				_overlay.draw_multiline(_compact_outline,Color("#86e2ca"),clampf(1.5 / _scale,0.12,0.45))
			_overlay.draw_rect(Rect2(Vector2(_compact_cut_target.local),Vector2.ONE),Color("#ffffff"),false,0.25)
		_overlay.draw_set_transform(Vector2.ZERO)
	if not _representation_overlay:
		return
	for claim: Dictionary in _display_claims:
		_overlay.draw_rect(Rect2(_origin+Vector2(claim.position[0],claim.position[1])*_scale,Vector2.ONE*_scale),Color("#71baf2"),false,0.65)


func _draw() -> void:
	draw_rect(get_viewport_rect(),Color("#0d151b"),true)
	if _world_view_rect.has_area():
		draw_rect(_world_view_rect.grow(2.0),Color("#29434b"),false,2.0)


func _process(delta: float) -> void:
	_pump_renaissance_work()
	if not _paused and not _stopped:
		_clock = minf(0.25,_clock + delta)
		var start: int = Time.get_ticks_usec()
		var operations: int = 0
		while _clock >= 1.0 / 60.0 and operations < 4 and Time.get_ticks_usec() - start < 8000:
			_clock -= 1.0 / 60.0
			operations += 1
			if not _step():
				break
	_presentation_clock += delta
	if _paused or _motion_rate == 10:
		# Paused edits and owner operations may change the same tick.
		if _presentation_clock >= 0.1:
			_presentation_clock = 0.0
			_present()
	elif _presentation_clock >= 1.0 / _motion_rate:
		# Carry fractional frame time without replaying missed frames.
		if _world.get_tick_index() != int(_frame.get("tick",-1)):
			_presentation_clock = fmod(_presentation_clock,1.0 / _motion_rate)
			_present()


func _set_motion_rate(index: int) -> void:
	_motion_rate = MOTION_RATES[index]
	_presentation_clock = 0.0


func _run_lab_smoke() -> void:
	var problems: Array[String] = []
	var capture_enabled: bool = not OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE").is_empty() and DisplayServer.get_name() != "headless"
	if _stopped or _owner == null or not _owner.has_method("request_m5_transfer"):
		problems.append("actual_M5_owner_unavailable")
	else:
		if capture_enabled:
			await _capture_smoke("m5-capacity-before")
		_split_selected()
		_lab_static_receipt = _transfer_selected(false)
		if not _lab_static_receipt.get("accepted",false):
			problems.append("static_transfer")
		if capture_enabled:
			await _capture_smoke("m5-static-native-placement")
		_replace_world()
		_split_selected()
		_lab_dynamic_receipt = _transfer_selected(true)
		if not _lab_dynamic_receipt.get("accepted",false):
			problems.append("dynamic_transfer")
		for index: int in range(90):
			if not _step():
				problems.append("continued_interval")
				break
			_lab_published_intervals += 1
		_present()
		if capture_enabled:
			await _capture_smoke("m5-moving-native-debris")
		_start_mixed()
		if not _lab_mixed_receipt.get("compact",{}).get("accepted",false) or not _lab_mixed_receipt.get("native",{}).get("accepted",false):
			problems.append("mixed_transfer")
		else:
			for index: int in range(120):
				if not _step():
					problems.append("mixed_continued_interval")
					break
			_present()
			var counts: int = int(_frame.world_material_counts[43])
			for shard: Dictionary in _frame.shards:
				if shard.owns_inventory:
					for material: int in shard.materials:
						counts += int(material == 43)
			var mixed_status: Dictionary = _owner.m5_status()
			counts += mixed_status.get("microfragment",{}).get("inventory",[]).size()
			counts += int(mixed_status.get("held_atoms",0))
			if counts != 814 or not mixed_status.get("microfragment",{}).get("active",false):
				problems.append("mixed_complete_material_census")
		if capture_enabled:
			await _capture_smoke("m5-mixed-destruction")
	var final: Dictionary = _owner.m5_status() if _owner != null and _owner.has_method("m5_status") else {}
	var bodies: int = _owner._material_bodies.size() if _owner != null else 0
	var retired: bool = _retire_world()
	problems.append_array(_failures)
	print("M5_RENAISSANCE_LAB_RESULT ",JSON.stringify({"ok":problems.is_empty() and retired,"failures":problems,
		"scene_path":scene_file_path,"project_path":ProjectSettings.globalize_path("res://"),
		"executable_path":OS.get_executable_path(),"display":DisplayServer.get_name(),
		"display_observation":_display_observation(true),
		"static_transfer":_lab_static_receipt,"dynamic_transfer":_lab_dynamic_receipt,"completed_intervals":_lab_published_intervals,
		"mixed_transfer":_lab_mixed_receipt,
		"full_body_count":bodies,"final_m5_status":final,"owner_retired":retired,"captures":_smoke_captures,
		"scope":"experimental Workbench scene; no physical owner acceptance"},"",true,true))
	get_tree().quit(0 if problems.is_empty() and retired else 1)


func _author_renaissance_parent(index: int) -> bool:
	var material: int = 7 if _scenario == 1 else (62 if _scenario == 2 else 43)
	var side: int = 3 if _scenario == 6 else (8 if _scenario == 8 else 5)
	var width: int = 2 if _scenario == 1 else side
	var height: int = 8 if _scenario == 1 else side
	var origin := Vector2i(20 + index * 28,40 + (index % 4) * 28)
	if _scenario == 8:
		origin = Vector2i(14 + (index % 8) * 60,35 + (index / 8) * 58)
	elif _scenario == 10:
		origin = Vector2i(72 + (index % 4) * 100,218 - (index / 4) * 6)
	for y: int in range(height):
		for x: int in range(width * 2 + 1):
			if x == width and y != height / 2:
				continue
			if _scenario == 2 and y < height - 1 and x not in [0,width-1,width+1,width*2]:
				if x != width or y != height / 2:
					continue
			var receipt: Dictionary = _world.object_shard_edit_cell(origin+Vector2i(x,y),material,0,0,200)
			if not receipt.get("ok",false):
				return false
	return true


func _hold_renaissance_sources() -> void:
	if (not _gallery_recipe.is_empty() and bool(_gallery_recipe.hold_sources)) or (_gallery_recipe.is_empty() and _active_scenario not in [4,10]):
		for row: Dictionary in _owner._material_bodies.values():
			row.node.gravity_scale = 0.0


func _author_gallery_recipe() -> Dictionary:
	var prepared: Dictionary = SceneGallery.payloads(_gallery_recipe)
	if not prepared.get("accepted",false):
		return {"accepted":false,"reason":"invalid_authored_recipe","errors":prepared.errors}
	var expected: Dictionary = {}
	var written: int = 0
	for cell: Dictionary in prepared.cells:
		var payload: Dictionary = _renaissance_authoring_payload(cell)
		var receipt: Dictionary = _world.object_shard_edit_cell(payload.position,payload.material,
			payload.state_a,payload.state_b,payload.temperature)
		if not receipt.get("ok",false):
			return {"accepted":false,"reason":"native_gallery_write","written":written,"cell":payload,"receipt":receipt}
		written += 1
		expected[int(payload.material)] = int(expected.get(int(payload.material),0))+1
	return {"accepted":true,"key":_gallery_recipe.key,"schema":_gallery_recipe.schema,
		"authored_cells":written,"authored_material_counts":expected,"expected_bodies":_gallery_recipe.expected_bodies,
		"environment":_gallery_recipe.environment,"workers_requested":_active_workers}


func _refresh_gallery_controls() -> void:
	_support_picker.clear()
	for group: Dictionary in _gallery_recipe.get("support_groups",[]):
		_support_picker.add_item(str(group.name))
	_support_picker.disabled = _support_picker.item_count == 0
	_support_action.disabled = _support_picker.disabled
	_reagent_action.disabled = (_gallery_recipe.get("reagent",[]) as Array).is_empty()
	if _gallery_recipe.is_empty():
		_scene_help.text = "Choose a Gallery scene for authored collapse experiments, or use Blank authoring to build your own. Shift-click selects up to four sources."
	else:
		_scene_help.text = str(_gallery_recipe.title) + " · " + str(_gallery_recipe.instructions)
		_notice.text = str(_gallery_recipe.domain)
	if is_instance_valid(_scene_picker):
		_scene_picker.select(_active_scenario)
	_queue_renaissance_layout()


func _remove_gallery_supports() -> Dictionary:
	_pause_renaissance_edit()
	if _renaissance_busy():
		return {"accepted":false,"reason":"workshop_transition_pending"}
	var cells: Array[Vector2i] = SceneGallery.support_cells(_gallery_recipe,_gallery_support_group)
	if cells.is_empty() or cells.size()>256:
		return {"accepted":false,"reason":"support_group_unavailable_or_over_capacity"}
	# A marker is an authored location, not a right to erase new material.
	# Preflight the entire gesture; a body, edited terrain or previous removal
	# causes an explicit no-write refusal before the queue is populated.
	for point: Vector2i in cells:
		var actual: Dictionary = _world.object_shard_inspect_cell(point)
		if actual.get("owner","") != "World" or int(actual.get("material",-1)) != 1:
			var refused: Dictionary = {"accepted":false,"reason":"marked_support_changed","position":point,"actual":actual}
			_notice.text = "Marked support changed or is occupied. Inspect it or erase selected native cells explicitly."
			_record_renaissance_event("gallery-support-refusal",refused)
			return refused
	_authoring_queue.append({"support_removal":cells,"group":_gallery_support_group})
	var receipt: Dictionary = {"accepted":true,"scene":_gallery_recipe.key,
		"group":_gallery_support_group,"queued_cells":cells.size(),"committed":false}
	_notice.text = "Marked World supports queued for witnessed removal, terrain rebuilding and physical wake. Resume after acknowledgement to continue the collapse."
	_record_renaissance_event("gallery-support-queued",receipt)
	return receipt


func _add_gallery_reagent() -> Dictionary:
	_pause_renaissance_edit()
	if _renaissance_busy():
		return {"accepted":false,"reason":"workshop_transition_pending"}
	var cells: Array = _gallery_recipe.get("reagent",[])
	if cells.is_empty() or cells.size()>256:
		return {"accepted":false,"reason":"gallery_reagent_unavailable"}
	for cell: Dictionary in cells:
		var actual: Dictionary = _world.object_shard_inspect_cell(cell.position)
		if actual.get("owner","") != "World" or int(actual.get("material",-1)) != 0:
			_notice.text = "A marked reagent inlet is occupied. Wait for it to clear before adding another charge."
			return {"accepted":false,"reason":"gallery_reagent_destination_occupied","actual":actual}
	for cell: Dictionary in cells:
		var queued: Dictionary = cell.duplicate(true)
		queued["expected_material"] = 0
		_authoring_queue.append(queued)
	var receipt: Dictionary = {"accepted":true,"scene":_gallery_recipe.key,"queued_cells":cells.size(),"committed":false}
	_record_renaissance_event("gallery-reagent-queued",receipt)
	_notice.text = "Reagent charges queued. Resume after native acknowledgement to observe the actual material reaction."
	return receipt


func _select_next_renaissance_body() -> void:
	if _owner != null and _owner.has_method("request_m5_micro_split") and _owner._m5_split_pending:
		_notice.text = "The compact cut keeps its selected source until custody completes."
		return
	_compact_cut_target.clear()
	if _owner == null:
		return
	var ids: Array = _owner._material_bodies.keys()
	ids.sort()
	if ids.is_empty():
		return
	var index: int = ids.find(_selected)
	_selected = int(ids[(index+1)%ids.size()])
	_batch_selection.clear()
	_present()


func _make_renaissance_controls(column: VBoxContainer) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("separation",9)
	column.add_child(row)
	_scene_picker = OptionButton.new()
	for label: String in RENAISSANCE_SCENARIOS:
		_scene_picker.add_item(label)
	for entry: Dictionary in SceneGallery.ENTRIES:
		_scene_picker.add_item("Gallery · " + str(entry.title))
	_scene_picker.select(_scenario)
	_scene_picker.tooltip_text = "Choose an authored scene, then Reset selected scenario. Existing experiments retain their original indices."
	_scene_picker.item_selected.connect(func(index: int) -> void:
		_scenario = index
		_notice.text = "Selected " + _scene_picker.get_item_text(index) + ". Reset selected scenario to load its authored start.")
	row.add_child(_scene_picker)
	_tool_picker = OptionButton.new()
	for label: String in ["Select / inspect","Cut coherent cell","Erase native cell","Paint RedBrick","Paint Wood","Paint SteelPlate","Rectangle material","Place Acid","Wake native cell","Place Wall support","Paint Water","Paint Sand","Place Lava","Ignite coherent Wood","Stamp recut module","Wake RedBrick"]:
		_tool_picker.add_item(label)
	_tool_picker.item_selected.connect(func(index: int) -> void:
		if _owner != null and _owner.has_method("request_m5_micro_split") and _owner._m5_split_pending:
			_tool_picker.select(_tool)
			_notice.text = "The compact cut keeps its tool and source until custody completes."
			return
		_tool = index
		if index in [1,13,15]:
			_compact_cut_target.clear()
		_rectangle_start = Vector2i(-1,-1)
		_last_painted = Vector2i(-1,-1)
		_notice.text = "Tool: " + _tool_picker.get_item_text(index) + (". Drag a region; maximum 256 cells." if index in [6,15] else ". Click or drag inside the World."))
	row.add_child(_tool_picker)
	var rectangle_material := OptionButton.new()
	for material: Dictionary in [{"label":"Region: RedBrick","id":43},{"label":"Region: Wood","id":7},
		{"label":"Region: SteelPlate","id":62},{"label":"Region: Wall support","id":1},
		{"label":"Region: Water","id":3},{"label":"Region: Sand","id":2},{"label":"Region: erase","id":0}]:
		rectangle_material.add_item(material.label,int(material.id))
	rectangle_material.item_selected.connect(func(index: int) -> void: _rectangle_material = rectangle_material.get_item_id(index))
	row.add_child(rectangle_material)
	var direction := OptionButton.new()
	_impulse_direction_picker = direction
	for label: String in ["Push up","Push right","Push down","Push left","Spin clockwise","Spin anticlockwise"]:
		direction.add_item(label)
	direction.item_selected.connect(func(index: int) -> void: _impulse_direction = index)
	row.add_child(direction)
	var strength := OptionButton.new()
	_impulse_strength_picker = strength
	for speed: int in [8,18,36,60]:
		strength.add_item("Impulse " + str(speed),speed)
	strength.select(1)
	strength.item_selected.connect(func(index: int) -> void: _impulse_speed = float(strength.get_item_id(index)))
	row.add_child(strength)
	_impulse_action = _button(row,"Impulse selected",_pulse_selected)
	var gallery_row := HFlowContainer.new()
	gallery_row.add_theme_constant_override("separation",9)
	column.add_child(gallery_row)
	_support_picker = OptionButton.new()
	_support_picker.item_selected.connect(func(index: int) -> void: _gallery_support_group = index; _overlay.queue_redraw())
	gallery_row.add_child(_support_picker)
	_support_action = _button(gallery_row,"Remove marked supports",_remove_gallery_supports)
	_reagent_action = _button(gallery_row,"Add marked reagent",_add_gallery_reagent)
	var supports := CheckButton.new()
	supports.text = "Mark scene supports"
	supports.button_pressed = _show_supports
	supports.toggled.connect(func(enabled: bool) -> void: _show_supports = enabled; _overlay.queue_redraw())
	gallery_row.add_child(supports)
	_button(gallery_row,"Select next body",_select_next_renaissance_body)
	_component_action = _button(gallery_row,"Inspect component",_inspect_renaissance_component)
	_button(gallery_row,"Export diagnostics",_export_renaissance_diagnostics)
	_view_picker = OptionButton.new()
	for label: String in ["View: whole World","View: 2×","View: 4×"]:
		_view_picker.add_item(label)
	_view_picker.tooltip_text = "Presentation zoom only. All material outside the view continues in the same native and mechanical World."
	_view_picker.item_selected.connect(func(index: int) -> void: _set_renaissance_view([1,2,4][index]))
	gallery_row.add_child(_view_picker)
	_button(gallery_row,"Focus selection",_focus_renaissance_selection)
	_motion_picker = _selector(gallery_row,"View Hz",MOTION_RATES,MOTION_RATES.find(_motion_rate),_set_motion_rate)
	_motion_picker.tooltip_text = "Target for visible updates during play. Higher rates cost more CPU. Use 10 for the original cadence. Simulation time is unchanged."
	_scene_help = Label.new()
	_scene_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scene_help.add_theme_color_override("font_color",Color("#a8c6ce"))
	column.add_child(_scene_help)
	var advanced_toggle := CheckButton.new()
	advanced_toggle.text = "Representation policies and compact retirement"
	advanced_toggle.toggled.connect(func(enabled: bool) -> void: _advanced_controls.visible = enabled; _queue_renaissance_layout())
	column.add_child(advanced_toggle)
	_advanced_controls = VBoxContainer.new()
	_advanced_controls.visible = false
	column.add_child(_advanced_controls)
	var compact_row := HFlowContainer.new()
	_advanced_controls.add_child(compact_row)
	_capacity_choice = OptionButton.new()
	for limit: int in [4,8,16]:
		_capacity_choice.add_item("%d slots on reset" % limit,limit)
	_capacity_choice.tooltip_text = "Compact fragment capacity for the next scene. More slots allow more recuts and can increase contact cost. The current scene is unchanged."
	compact_row.add_child(_capacity_choice)
	_compact_picker = OptionButton.new()
	_compact_picker.item_selected.connect(func(index: int) -> void: _compact_slot = index)
	compact_row.add_child(_compact_picker)
	_button(compact_row,"Retire if eligible",_retire_renaissance_compact)
	var policy_row := HFlowContainer.new()
	policy_row.add_theme_constant_override("separation",12)
	_advanced_controls.add_child(policy_row)
	var route_toggle := CheckButton.new()
	route_toggle.text = "Route after cut (experimental)"
	route_toggle.toggled.connect(func(enabled: bool) -> void: _auto_route_after_cut = enabled)
	policy_row.add_child(route_toggle)
	var rest_toggle := CheckButton.new()
	rest_toggle.text = "Retire eligible resting fragments"
	rest_toggle.toggled.connect(_set_renaissance_rest_policy)
	policy_row.add_child(rest_toggle)
	var policy_note := Label.new()
	policy_note.text = "60 intervals residence · 30 intervals observed rest · owner checks still required"
	policy_row.add_child(policy_note)


func _layout() -> void:
	_layout_queued = false
	if not is_instance_valid(_world_sprite) or not is_instance_valid(_detail_scroll):
		return
	var size: Vector2 = get_viewport_rect().size
	var top: float = maxf(310.0,_control_column.global_position.y+_control_column.size.y+18.0)
	var fit_scale: float = maxf(0.5,minf((size.y-top-30.0)/float(_extent.y),(size.x-440.0)/float(_extent.x)))
	_world_view_rect = Rect2(Vector2(36,top),Vector2(_extent)*fit_scale)
	_world_clip.position = _world_view_rect.position
	_world_clip.size = _world_view_rect.size
	_world_content.position = -_world_clip.position
	_scale = fit_scale*float(_view_zoom)
	_origin = _world_view_rect.position if _view_zoom==1 else _world_view_rect.get_center()-_view_focus_world*_scale
	_world_sprite.position = _origin
	_world_sprite.scale = Vector2.ONE * _scale
	_detail_scroll.position = Vector2(_world_view_rect.end.x+32,_world_view_rect.position.y)
	var detail_width: float = maxf(300.0,size.x-_detail_scroll.position.x-36)
	# Derive the child minimum from the requested width, not a container size
	# clamped by its previous child minimum during a wrapping-header resize.
	_detail_panel.custom_minimum_size = Vector2(maxf(280.0,detail_width-22.0),0)
	_detail_scroll.size = Vector2(detail_width,maxf(160.0,size.y-_world_view_rect.position.y-24.0))
	if _stopped:
		# Export, zoom and resize can change the projection after a failed
		# interval. Only reproject the last published frame, never resample.
		for shard: Dictionary in _frame.get("shards", []):
			var sprite: Sprite2D = _sprites.get(int(shard.id))
			if shard.has_body and is_instance_valid(sprite):
				sprite.position = _origin + Vector2(shard.position_x, shard.position_y) * _scale
				sprite.scale = Vector2.ONE * _scale
		_overlay.queue_redraw()
	else:
		_present()
	queue_redraw()


func _compact_occupied_centre(compact: Dictionary) -> Vector2:
	var centre := Vector2.ZERO
	var width: int = int(compact.bounds[2])
	for atom: Dictionary in compact.inventory:
		centre += Vector2(int(atom.local_index)%width,int(atom.local_index)/width)+Vector2(0.5,0.5)
	return centre/maxi(1,compact.inventory.size())


func _renaissance_selection_centre() -> Vector2:
	if not _compact_cut_target.is_empty():
		for compact: Dictionary in _display_compacts:
			if compact.get("active",false) and int(compact.slot)==int(_compact_cut_target.slot) and str(compact.observation.destination_generation)==str(_compact_cut_target.generation):
				var pose: Array = compact.observation.pose
				return Transform2D(float(pose[2]),Vector2(pose[0],pose[1]))*_compact_occupied_centre(compact)
		if _compact_cut_target.get("retired",false):
			var pose: Array = _compact_cut_target.pose
			return Transform2D(float(pose[2]),Vector2(pose[0],pose[1]))*_compact_occupied_centre(_compact_cut_target)
	if not _cell_inspection.is_empty() and _cell_inspection.get("representation","")=="native":
		return Vector2(_cell_inspection.world_cell[0],_cell_inspection.world_cell[1])+Vector2(0.5,0.5)
	var selected: Dictionary = _selected_shard()
	if not selected.is_empty():
		return Vector2(float(selected.position_x),float(selected.position_y))+Transform2D(float(selected.rotation),Vector2.ZERO)*(Vector2(int(selected.width),int(selected.height))*0.5)
	return Vector2(_extent)*0.5


func _set_renaissance_view(zoom: int) -> void:
	if zoom not in [1,2,4]:
		return
	_view_focus_world = _renaissance_selection_centre()
	_view_zoom = zoom
	_view_picker.select([1,2,4].find(zoom))
	_layout()
	if _stopped:
		_notice.text = "Held at the last published frame. Reset selected scenario to continue."
		return
	_notice.text = "Whole World view restored." if zoom==1 else "View %d× focused on the selected material. Focus selection recentres it; material outside this clipped view remains simulated." % zoom


func _focus_renaissance_selection() -> void:
	_set_renaissance_view(2 if _view_zoom==1 else _view_zoom)


func _queue_renaissance_layout() -> void:
	if not _layout_queued:
		_layout_queued = true
		_layout.call_deferred()


func _renaissance_busy() -> bool:
	return _owner == null or _stopped or _owner._m5_pending or not _authoring_queue.is_empty() or (_renaissance_queue != null and _renaissance_queue.has_work())


func _pause_renaissance_edit() -> void:
	_paused = true
	_clock = 0.0
	_pause_button.text = "Resume"


func _record_renaissance_event(kind: String, receipt: Dictionary) -> void:
	_diagnostic_events.append({"kind":kind,"native_tick":_world.get_tick_index() if _world != null else -1,"receipt":receipt.duplicate(true)})
	if _diagnostic_events.size()>128:
		_diagnostic_events.pop_front()


func _queue_renaissance_route(compact: bool) -> Dictionary:
	_pause_renaissance_edit()
	if not _compact_cut_target.is_empty():
		_notice.text = "Select a full coherent body to release a detached component. Compact-cell cuts use Cut compact cell."
		return {"accepted":false,"reason":"selected_target_is_compact"}
	if _renaissance_busy():
		return {"accepted":false,"reason":"workshop_transition_pending"}
	var ids: Array[int] = _batch_selection.duplicate()
	if ids.is_empty():
		var shard: Dictionary = _selected_shard()
		if not shard.is_empty():
			ids.append(int(shard.id))
	var requests: Array[Dictionary] = []
	for id: int in ids:
		requests.append({"id":id,"destination":"compact" if compact else "native"})
	var queued: Dictionary = _renaissance_queue.enqueue(requests)
	_notice.text = "Bounded component batch queued." if queued.get("accepted",false) else "Routing refused: "+str(queued.get("reason","unknown"))
	_record_renaissance_event("route-queued",queued)
	return queued


func _promote_renaissance_structures() -> void:
	_pause_renaissance_edit()
	if _renaissance_busy():
		return
	if _owner._m5_enabled:
		_notice.text = "Fresh coherent discovery is available before the first M5 transfer. Existing full structures can still be cut and routed."
		_record_renaissance_event("authored-promotion",{"accepted":false,"reason":"promotion_after_m5_not_admitted"})
		return
	var receipt: Dictionary = _owner.synchronize_population()
	_hold_renaissance_sources()
	_record_renaissance_event("authored-promotion",receipt)
	_notice.text = "Authored discovery completed within ordinary capacity." if receipt.get("accepted",false) else "Promotion held: "+str(receipt.get("reason","unknown"))
	_present()


func _retire_renaissance_compact() -> void:
	_pause_renaissance_edit()
	if _renaissance_busy():
		return
	var receipt: Dictionary = _owner.request_m5_micro_retirement(_compact_slot,"Prepared")
	_retirement_pumping = receipt.get("accepted",false)
	_notice.text = "Retirement prepared; material credit and physical retirement remain separately acknowledged." if _retirement_pumping else "Compact retained: "+str(receipt.get("reason",receipt.get("outcome","unknown")))
	_record_renaissance_event("retirement-preparation",receipt)


func _pump_renaissance_work() -> void:
	if _compact_cut_pumping and _owner != null:
		_pump_compact_cut()
	elif _native_edit_pumping and _owner != null:
		_pause_renaissance_edit()
		var receipt: Dictionary = _owner.continue_m5_native_edit()
		_record_renaissance_event("native-authoring-terrain",receipt)
		_native_edit_pumping = false
		if receipt.get("accepted",false):
			_notice.text = "Native authoring and selected terrain acknowledged. Earlier fragments remain live."
		else:
			_notice.text = "Native authoring held: "+str(receipt.get("reason","unknown"))
	elif _renaissance_queue != null and _renaissance_queue.has_work():
		_pause_renaissance_edit()
		var progress: Dictionary = _renaissance_queue.pump()
		if not _renaissance_queue.has_work():
			var results: Array = _renaissance_queue.results()
			var admitted: int = 0
			for row: Dictionary in results:
				admitted += int(row.accepted)
			_last_admission_usec = int(progress.worst_indivisible_stage_usec)
			_notice.text = "Batch completed: %d admitted / %d requested." % [admitted,results.size()]
			_record_renaissance_event("batch-complete",{"status":progress,"results":results})
			_batch_selection.clear()
		elif progress.stalled:
			_notice.text = "Transition held at its actual commitment boundary; inspect diagnostics."
	elif _retirement_pumping and _owner != null:
		_pause_renaissance_edit()
		var receipt: Dictionary = _owner.continue_m5_micro_retirement("",1)
		if not _owner._m5_pending:
			_retirement_pumping = false
			_notice.text = "Native deposition and physical retirement acknowledged. Compact capacity is reusable."
			_record_renaissance_event("retirement-complete",receipt)
			if _policy_resume_after_retirement and _auto_retire_resting and not _stopped:
				_paused = false
				_pause_button.text = "Pause"
			_policy_resume_after_retirement = false
		elif not receipt.get("ok",false) and str(receipt.get("reason","")) != "m5_retirement_forward_completion_deferred":
			_retirement_pumping = false
			_policy_resume_after_retirement = false
			_notice.text = "Retirement held: "+str(receipt.get("reason",receipt.get("outcome","unknown")))
			_record_renaissance_event("retirement-held",receipt)
	elif not _authoring_queue.is_empty():
		_pump_renaissance_authoring()


func _toggle_pause() -> void:
	if _policy_resume_after_retirement and _owner != null and _owner._m5_retirement_pending:
		_policy_resume_after_retirement = false
		_notice.text = "Retirement will finish; the World will remain paused."
		return
	if _renaissance_busy():
		_notice.text = "Complete the current owner operation before advancing time."
		return
	super._toggle_pause()


func _single_interval() -> void:
	if _renaissance_busy():
		_notice.text = "Complete the current owner operation before advancing time."
		return
	super._single_interval()


func _retire_world() -> bool:
	if _owner != null and (_owner._m5_pending or (_renaissance_queue != null and _renaissance_queue.has_work())):
		if is_instance_valid(_notice):
			_notice.text = "Finish the actual material transition before replacing this World."
		return false
	var retired: bool = super._retire_world()
	if retired:
		_renaissance_queue = null
		_authoring_queue.clear()
		_display_compacts.clear()
		_display_claims.clear()
		_batch_selection.clear()
		_retirement_pumping = false
		_native_edit_pumping = false
		_compact_cut_pumping = false
		_policy_resume_after_retirement = false
		_representation_policy.reset()
		_last_policy_frontier.clear()
	return retired


func prepare_feature_navigation_exit() -> bool:
	# F2 uses the same authoritative and physical retirement barrier as Reset
	# and the ordinary-workshop button. A refused exit keeps this Lab available
	# for explicit completion or cancellation cleanup.
	return _retire_world()


func _renaissance_census(status: Dictionary) -> Array:
	var counts: Array = Array(_frame.world_material_counts)
	for shard: Dictionary in _frame.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material != 0:
					counts[material] += 1
	for compact: Dictionary in status.get("microfragments",[]):
		for atom: Dictionary in compact.inventory:
			counts[int(atom.material)] += 1
	for atom: Dictionary in status.get("held_inventory",[]):
		counts[int(atom.material)] += 1
	return counts


func _export_renaissance_diagnostics() -> void:
	if _owner == null:
		return
	_present()
	var status: Dictionary = _owner.m5_status()
	var report: Dictionary = {"schema":"cybersand.m5.renaissance.owner-diagnostic.v1","scene":scene_file_path,
		"engine":Engine.get_version_info(),"platform":OS.get_name(),"display":_display_observation(),
		"native_tick":_world.get_tick_index(),"complete_material_counts":_renaissance_census(status),
		"m5":status,"events":_diagnostic_events,"component_inspection":_component_inspection,
		"last_interval":_last_interval_observation,"terminal_interval_failure":_terminal_interval_failure,
		"stopped":_stopped,"failure_messages":_failures,"notice":_notice.text,
		"physical_timing":{"target_native_hz":60,"segments_per_interval":_segments,
			"observed_native_hz":_observed_rate,"material_gravity":_owner._material_gravity,
			"motion_contract":_owner.m5_motion_contract()},
		"cell_inspection":_cell_inspection,"compact_cut_target":_compact_cut_target,"compact_cut_receipt":_last_compact_cut_receipt,
		"compact_cut_pipeline":{"pumping":_compact_cut_pumping,"operations":_compact_cut_pipeline,
			"scope":"At most one bounded owner call per process frame; monotonic main-thread wall time includes scheduling and publication separately"},
		"presentation_view":{"motion_target_hz":_motion_rate,"zoom":_view_zoom,"focus_world":[_view_focus_world.x,_view_focus_world.y],
			"clip":[_world_view_rect.position.x,_world_view_rect.position.y,_world_view_rect.size.x,_world_view_rect.size.y]},
		"scope":"Detached diagnostic observations; not a live save or physical owner acceptance"}
	report["representation_policy"] = _representation_policy.status()
	report["policy_enabled"] = {"route_after_cut":_auto_route_after_cut,"resting_retirement":_auto_retire_resting}
	report["authored_scene"] = {"scenario":_active_scenario,"key":_gallery_recipe.get("key","original-fixture"),
		"title":_gallery_recipe.get("title",RENAISSANCE_SCENARIOS[_active_scenario] if _active_scenario<RENAISSANCE_SCENARIOS.size() else ""),
		"environment":_gallery_recipe.get("environment","original"),"recipe_receipt":_gallery_authored_receipt,
		"workers_requested":_active_workers,"support_group":_gallery_support_group}
	var path: String = "user://m5-renaissance-%d.json" % Time.get_unix_time_from_system()
	var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		_notice.text = "Diagnostic export failed: "+str(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(report,"\t",true,true))
	_last_diagnostic_export = {"path":path,"bytes":file.get_length(),"schema":report.schema}
	file.close()
	_notice.text = "Diagnostics written. The complete path is below."
	preload("res://scripts/export_path_actions.gd").show_for(_notice,path)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_cursor_cell = Vector2i(_world_sprite.to_local(event.position).floor()) if _world_view_rect.has_point(event.position) else Vector2i(-1,-1)
		if _rectangle_start.x>=0:
			_overlay.queue_redraw()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_select_next_renaissance_body()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			_rectangle_start = Vector2i(-1,-1)
			_batch_selection.clear()
			_overlay.queue_redraw()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at := Vector2i(_world_sprite.to_local(event.position).floor())
		if not _world_view_rect.has_point(event.position) or not Rect2i(Vector2i.ZERO,_extent).has_point(at):
			if not event.pressed:
				_rectangle_start = Vector2i(-1,-1)
				_last_painted = Vector2i(-1,-1)
				_overlay.queue_redraw()
			return
		if _tool == 0:
			if event.pressed and event.shift_pressed:
				_select_renaissance_batch(event.position)
			elif event.pressed:
				_batch_selection.clear()
				_inspect_renaissance_cell(event.position)
		elif _tool in [6,15]:
			if event.pressed:
				_rectangle_start = at
				_cursor_cell = at
			elif _rectangle_start.x>=0:
				if _tool == 15:
					_wake_brick_region(_rectangle_start,at)
				else:
					_queue_renaissance_rectangle(_rectangle_start,at)
				_overlay.queue_redraw()
				_rectangle_start = Vector2i(-1,-1)
		elif event.pressed:
			_apply_renaissance_tool(at,event.position)
		else:
			_last_painted = Vector2i(-1,-1)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0 and _tool in [2,3,4,5,7,9,10,11,12]:
		var at := Vector2i(_world_sprite.to_local(event.position).floor())
		if _world_view_rect.has_point(event.position) and Rect2i(Vector2i.ZERO,_extent).has_point(at):
			_apply_renaissance_tool(at,event.position)
	else:
		super._unhandled_input(event)


func _select_renaissance_batch(screen: Vector2) -> void:
	if _owner != null and _owner.has_method("request_m5_micro_split") and _owner._m5_split_pending:
		_notice.text = "The compact cut keeps its selected source until custody completes."
		return
	var hit: Dictionary = _renaissance_body_at(screen)
	if hit.is_empty():
		return
	_compact_cut_target.clear()
	_selected = int(hit.id)
	if _batch_selection.has(_selected):
		_batch_selection.erase(_selected)
	elif _batch_selection.size()<4:
		_batch_selection.append(_selected)
	_notice.text = "Batch sources: "+str(_batch_selection)
	_present()


func _renaissance_body_at(screen: Vector2) -> Dictionary:
	if _owner == null or not _world_view_rect.has_point(screen):
		return {}
	for id: Variant in _sprites:
		var sprite: Sprite2D = _sprites[id]
		var local := Vector2i((sprite.transform.affine_inverse()*screen).floor())
		var shard: Dictionary = _owner._find_material(int(id))
		if shard.is_empty() or not Rect2i(0,0,int(shard.width),int(shard.height)).has_point(local):
			continue
		var cell: int = local.y*int(shard.width)+local.x
		if cell<shard.roles.size() and int(shard.roles[cell]) == 1:
			return {"id":int(id),"cell":cell,"local":local}
	return {}


func _load_renaissance_material_presentation() -> void:
	# A cold, read-only lookup from the loaded native catalogue. It is never
	# consulted by authoring, chemical rules or representation eligibility.
	# Compact admission currently requires ambient, zero-state RedBrick, so its
	# native base colour is also the full-coherent material pixel colour.
	if _material_labels.is_empty() and ClassDB.class_exists(&"CyberDemoBridge"):
		var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
		if bridge != null and bridge.has_method("inspect_material_catalogue"):
			var catalogue: Dictionary = bridge.inspect_material_catalogue()
			for entry: Dictionary in catalogue.get("materials",[]):
				_material_labels[int(entry.id)] = str(entry.name)
				var rgba: Array = entry.get("rgba",[])
				if rgba.size()==4:
					_material_colours[int(entry.id)] = Color8(int(rgba[0]),int(rgba[1]),int(rgba[2]),int(rgba[3]))


func _renaissance_material_name(material: int) -> String:
	_load_renaissance_material_presentation()
	return str(_material_labels.get(material,"material %d" % material))


func _renaissance_compact_at(screen: Vector2) -> Dictionary:
	if not _world_view_rect.has_point(screen):
		return {}
	var world_point: Vector2 = (screen-_origin)/_scale
	for compact: Dictionary in _display_compacts:
		if not compact.get("active",false):
			continue
		var pose: Array = compact.observation.pose
		var transform := Transform2D(float(pose[2]),Vector2(float(pose[0]),float(pose[1])))
		var local := Vector2i((transform.affine_inverse()*world_point).floor())
		var width: int = int(compact.bounds[2])
		if not Rect2i(0,0,width,int(compact.bounds[3])).has_point(local):
			continue
		for atom: Dictionary in compact.inventory:
			if int(atom.local_index) == local.y*width+local.x:
				return {"slot":int(compact.slot),"generation":str(compact.observation.destination_generation),
					"local":local,"atom":atom.duplicate(true),"pose":pose.duplicate(),
					"observation":compact.observation.duplicate(true),"bounds":compact.bounds.duplicate(),
					"inventory":compact.inventory.duplicate(true)}
	return {}


func _inspect_renaissance_cell(screen: Vector2) -> Dictionary:
	if not _world_view_rect.has_point(screen):
		return {"ok":false,"reason":"outside_view"}
	if _owner == null or _stopped or _renaissance_busy():
		return {"ok":false,"reason":"completed_material_frontier_required"}
	# Refresh the detached published geometry once on explicit inspection. No
	# additional native claim traversal is added to the presentation loop.
	_present()
	var at := Vector2i(((screen-_origin)/_scale).floor())
	if not Rect2i(Vector2i.ZERO,_extent).has_point(at):
		return {"ok":false,"reason":"outside_world"}
	var observation: Dictionary = {"ok":true,"tick":int(_frame.tick),"world_cell":[at.x,at.y],
		"native_instance_id":str(_world.get_instance_id()),"owns_material":false,
		"scope":"Detached clicked payload; does not admit a transfer or preserve a live save"}
	var hit: Dictionary = _renaissance_body_at(screen)
	if not hit.is_empty():
		_compact_cut_target.clear()
		var shard: Dictionary = _owner._find_material(int(hit.id))
		var index: int = int(hit.cell)
		_selected = int(hit.id)
		observation.merge({"representation":"full","source_id":str(hit.id),"generation":str(shard.generation),
			"material_revision":str(shard.material_revision),"geometry_revision":str(shard.geometry_revision),
			"local_cell":[hit.local.x,hit.local.y],"local_index":index,"owner_label":"Coherent body %s" % str(hit.id),
			"payload":{"material":int(shard.materials[index]),"state_a":int(shard.states_a[index]),
				"state_b":int(shard.states_b[index]),"temperature":int(shard.temperature[index])}})
	else:
		var compact: Dictionary = _renaissance_compact_at(screen)
		if not compact.is_empty():
			_pause_renaissance_edit()
			_compact_cut_target = compact.duplicate(true)
			_compact_outline = _inventory_outline(compact.inventory,int(compact.bounds[2]))
			_compact_cut_target["tick"] = int(_frame.tick)
			var compact_image: Image = Image.create(int(compact.bounds[2]),int(compact.bounds[3]),false,Image.FORMAT_RGBA8)
			compact_image.fill(Color.TRANSPARENT)
			for atom: Dictionary in compact.inventory:
				var local_index: int = int(atom.local_index)
				compact_image.set_pixel(local_index%compact_image.get_width(),local_index/compact_image.get_width(),_material_colours.get(int(atom.material),Color.MAGENTA))
			_compact_cut_texture = ImageTexture.create_from_image(compact_image)
			_compact_slot = int(compact.slot)
			_compact_picker.select(_compact_slot)
			observation.merge({"representation":"compact","slot":compact.slot,"generation":compact.generation,
				"local_cell":[compact.local.x,compact.local.y],"local_index":int(compact.atom.local_index),
				"owner_label":"Compact slot %d · generation %s" % [compact.slot,compact.generation],
				"payload":{"material":int(compact.atom.material),"state_a":int(compact.atom.state_a),
					"state_b":int(compact.atom.state_b),"temperature":int(compact.atom.temperature)}})
		else:
			_compact_cut_target.clear()
			var native: Dictionary = _world.object_shard_inspect_cell(at)
			if not native.get("ok",false):
				return native.duplicate(true)
			observation.merge({"representation":"native" if native.get("owner","")=="World" else "projected",
				"owner_label":"Native World" if native.get("owner","")=="World" else str(native.get("owner","unknown")),
				"native_readback":native.duplicate(true),
				"payload":{"material":int(native.material),"state_a":int(native.state_a),
					"state_b":int(native.state_b),"temperature":int(native.temperature)}})
	observation.payload["material_name"] = _renaissance_material_name(int(observation.payload.material))
	_cell_inspection = observation.duplicate(true)
	_detail_scroll.scroll_vertical = 0
	_notice.text = "Paused on compact material. Cut compact cell targets this exact slot, generation and occupied cell; it needs two already-free slots." if observation.representation == "compact" else "%s inspected. Payload snapshot is shown above the coherent-body controls." % observation.owner_label
	_present()
	return observation.duplicate(true)


# Inspect a bounded selection. The native owner rechecks every claim
# and current payload together before granting fresh motion.
func _wake_brick_region(first: Vector2i, last: Vector2i) -> Dictionary:
	if _renaissance_busy():
		_notice.text = "Wake unavailable until the current operation finishes. Reset a held scene."
		return {"accepted":false,"reason":"busy"}
	_pause_renaissance_edit()
	var bounds := Rect2i(Vector2i.ZERO,_extent)
	if not bounds.has_point(first) or not bounds.has_point(last):
		_notice.text = "Drag inside the World."
		return {"accepted":false,"reason":"outside"}
	var origin := Vector2i(mini(first.x,last.x),mini(first.y,last.y))
	var size := Vector2i(absi(first.x-last.x)+1,absi(first.y-last.y)+1)
	if size.x*size.y > 256:
		_notice.text = "Wake refused. Select a smaller rectangle of up to 256 cells."
		return {"accepted":false,"reason":"area"}
	var cells: Array[Vector2i] = []
	for y: int in range(size.y):
		for x: int in range(size.x):
			var point := origin+Vector2i(x,y)
			var actual: Dictionary = _world.object_shard_inspect_cell(point)
			if actual.get("owner","") == "World" and int(actual.get("material",-1)) == 43:
				cells.append(point)
	if cells.is_empty():
		_notice.text = "Select settled World RedBrick. The tool skips other materials and owned bodies."
		return {"accepted":false,"reason":"empty"}
	var receipt: Dictionary = _owner.request_m5_native_wake(cells)
	_record_renaissance_event("native-region-wake",receipt)
	_present()
	if receipt.get("accepted",false):
		_notice.text = "%d RedBrick cells admitted. Resume to move them. Jam Off may hold under load." % cells.size()
	else:
		_notice.text = "Wake refused. Select unclaimed ambient World bricks. " + str(receipt.get("reason","unknown"))
	return receipt


func _queue_renaissance_rectangle(first: Vector2i, last: Vector2i) -> void:
	if _renaissance_busy():
		return
	var origin := Vector2i(mini(first.x,last.x),mini(first.y,last.y))
	var size := Vector2i(absi(first.x-last.x)+1,absi(first.y-last.y)+1)
	if size.x*size.y>256:
		_notice.text = "Rectangle refused before mutation: maximum 256 cells per gesture."
		return
	_pause_renaissance_edit()
	for y: int in range(size.y):
		for x: int in range(size.x):
			_authoring_queue.append({"position":origin+Vector2i(x,y),"material":_rectangle_material})


func _apply_renaissance_tool(at: Vector2i, screen: Vector2) -> void:
	_pause_renaissance_edit()
	if _owner == null or _stopped or _owner._m5_pending or (_renaissance_queue != null and _renaissance_queue.has_work()):
		return
	if _tool in [1,13] and _authoring_queue.is_empty():
		_coherent_renaissance_cell(screen,"erase" if _tool == 1 else "ignite")
	elif _tool == 14 and _authoring_queue.is_empty():
		_stamp_renaissance_recut_module(at)
	elif _tool == 8 and _authoring_queue.is_empty():
		var cells: Array[Vector2i] = [at]
		var receipt: Dictionary = _owner.request_m5_native_wake(cells)
		_record_renaissance_event("native-fresh-wake",receipt)
		_notice.text = "Fresh native motion admitted." if receipt.get("accepted",false) else "Wake refused: "+str(receipt.get("reason","unknown"))
		_present()
	elif _tool in [2,3,4,5,7,9,10,11,12] and at != _last_painted and _authoring_queue.size()<256:
		var material: int = {2:0,3:43,4:7,5:62,7:12,9:1,10:3,11:2,12:8}[_tool]
		_authoring_queue.append({"position":at,"material":material})
		_last_painted = at


func _cut_renaissance_cell(screen: Vector2) -> void:
	_coherent_renaissance_cell(screen,"erase")


func _stamp_renaissance_recut_module(at: Vector2i) -> Dictionary:
	if _owner == null or _renaissance_busy():
		return {"accepted":false,"reason":"workshop_transition_pending"}
	var positions: Array[Vector2i] = []
	for block: int in range(4):
		for y: int in range(3):
			for x: int in range(3):
				positions.append(at+Vector2i(block*4+x,y))
	for x: int in [3,7,11]:
		positions.append(at+Vector2i(x,1))
	for position: Vector2i in positions:
		if not Rect2i(Vector2i.ZERO,_extent).has_point(position):
			_notice.text = "Recut module refused before writes: its 15×3 footprint must fit inside the World."
			return {"accepted":false,"reason":"recut_module_outside_world"}
		var actual: Dictionary = _world.object_shard_inspect_cell(position)
		if actual.get("owner","")!="World" or int(actual.get("material",-1))!=0:
			_notice.text = "Recut module refused before writes: all 39 destinations must be empty native cells."
			return {"accepted":false,"reason":"recut_module_destination_occupied"}
	_pause_renaissance_edit()
	for position: Vector2i in positions:
		_authoring_queue.append({"position":position,"material":43,"expected_material":0})
	var receipt: Dictionary = {"accepted":true,"queued_cells":positions.size(),"origin":[at.x,at.y],"bounds":[15,3]}
	_record_renaissance_event("recut-module-authored",receipt)
	_notice.text = "Queued 39 ambient RedBrick cells. Promote; Cut selected splits the centre neck. Release compact, let it clear its parent, then select the remaining neck cell and Cut compact cell."
	return receipt


func _cut_compact_selection(stop_after: String = "") -> Dictionary:
	_pause_renaissance_edit()
	if _compact_cut_target.is_empty() or _compact_cut_target.get("retired",false):
		return {"accepted":false,"reason":"select_current_compact_cell"}
	if _renaissance_busy():
		_notice.text = "Compact cut held: complete the current owner transaction first."
		return {"accepted":false,"reason":"workshop_transition_pending"}
	if not _owner.has_method("request_m5_micro_split"):
		var unsupported: Dictionary = {"accepted":false,"reason":"compact_recut_backend_unavailable"}
		_publish_compact_cut_receipt(unsupported,"compact-cell-cut")
		return unsupported
	var started: int = Time.get_ticks_usec()
	var receipt: Dictionary = _owner.request_m5_micro_split(int(_compact_cut_target.slot),int(_compact_cut_target.atom.local_index),stop_after,_compact_cut_target.observation,_compact_cut_target.atom)
	_last_admission_usec = Time.get_ticks_usec()-started
	_publish_compact_cut_receipt(receipt,"compact-cell-cut")
	return receipt


func _request_selected_cut() -> void:
	if _compact_cut_target.is_empty():
		_split_selected()
		return
	if _renaissance_busy():
		_notice.text = "Compact cut held: complete the current owner transaction first."
		return
	_compact_cut_pipeline.clear()
	_compact_cut_started_usec = Time.get_ticks_usec()
	_compact_cut_last_frame = Engine.get_process_frames()
	var before := _compact_cut_clock()
	_last_admission_usec = 0
	var receipt: Dictionary = _cut_compact_selection("Prepared")
	_record_compact_cut_operation("prepare",before,_compact_cut_started_usec,_last_admission_usec,receipt)
	_compact_cut_pumping = receipt.get("accepted",false) and _owner._m5_split_pending
	if _compact_cut_pumping:
		_notice.text = "Compact cut prepared. One bounded owner operation advances per frame; simulation and reset remain held."


func _request_pending_transfer() -> void:
	if _owner != null and _owner.has_method("continue_m5_micro_split") and _owner._m5_split_pending:
		if str(_owner.m5_status().get("compact_split",{}).get("phase",""))=="Cancelled":
			_notice.text = "The cut is cancelled, but resource cleanup is still held. Use Cancel pending cut to retry cleanup."
			return
		_pause_renaissance_edit()
		_compact_cut_pumping = true
		_compact_cut_last_frame = Engine.get_process_frames()
		if _compact_cut_started_usec == 0:
			_compact_cut_started_usec = Time.get_ticks_usec()
		_notice.text = "Explicitly continuing the retained compact cut, one bounded owner operation per frame."
		return
	_complete_pending()


func _request_cancel_compact_cut() -> Dictionary:
	_pause_renaissance_edit()
	# This explicit action stops the existing forward pump even if the owner
	# conservatively refuses cancellation at a later commitment frontier.
	_compact_cut_pumping = false
	if _owner == null or not _owner.has_method("cancel_m5_micro_split"):
		_notice.text = "Compact cancellation is unavailable in this owner."
		return {"accepted":false,"reason":"compact_cancel_backend_unavailable"}
	var started: int = Time.get_ticks_usec()
	var receipt: Dictionary = _owner.cancel_m5_micro_split()
	_last_admission_usec = Time.get_ticks_usec()-started
	_publish_compact_cut_receipt(receipt,"compact-cell-cut-cancel")
	return receipt


func _compact_cut_clock() -> Dictionary:
	return {"tick":_world.get_tick_index(),"physics_step":_owner._manual_step_count}


func _record_compact_cut_operation(operation: String, before: Dictionary, started: int, owner_usec: int, receipt: Dictionary) -> void:
	var finished: int = Time.get_ticks_usec()
	var after := _compact_cut_clock()
	_compact_cut_pipeline.append({"operation":operation,"process_frame":Engine.get_process_frames(),
		"started_usec":started,"finished_usec":finished,"owner_elapsed_usec":owner_usec,
		"other_main_thread_elapsed_usec":finished-started-owner_usec,"whole_elapsed_usec":finished-started,
		"elapsed_since_request_usec":finished-_compact_cut_started_usec,
		"tick_before":before.tick,"tick_after":after.tick,
		"physics_step_before":before.physics_step,"physics_step_after":after.physics_step,
		"accepted":bool(receipt.get("accepted",false)),"deferred":bool(receipt.get("deferred",false)),
		"phase":str(_last_compact_cut_receipt.get("phase","refused")),
		"reason":str(_last_compact_cut_receipt.get("reason","")),
		"transaction":_last_compact_cut_receipt.get("transaction",0),"owner_pending":_owner._m5_split_pending})
	if _compact_cut_pipeline.size()>64:
		_compact_cut_pipeline.pop_front()


func _pump_compact_cut() -> void:
	var frame: int = Engine.get_process_frames()
	if frame <= _compact_cut_last_frame:
		return
	_compact_cut_last_frame = frame
	_pause_renaissance_edit()
	var before := _compact_cut_clock()
	var started: int = Time.get_ticks_usec()
	var receipt: Dictionary = _owner.continue_m5_micro_split("",1)
	var owner_usec: int = Time.get_ticks_usec()-started
	_last_admission_usec = owner_usec
	_publish_compact_cut_receipt(receipt,"compact-cell-cut-frame")
	_record_compact_cut_operation("continue",before,started,owner_usec,receipt)
	# A bounded forward-completion receipt is expected between successful
	# stages. Every other refusal keeps custody and requires a new user action.
	var expected_deferred: bool = receipt.get("deferred",false) and receipt.get("reason","")=="micro_split_forward_completion_deferred"
	_compact_cut_pumping = _owner._m5_split_pending and (receipt.get("accepted",false) or expected_deferred)
	if _compact_cut_pumping:
		_notice.text = "Compact cut advancing at %s; simulation and reset remain held. One owner operation per frame." % str(_last_compact_cut_receipt.phase)
	elif _owner._m5_split_pending:
		_notice.text = "Compact cut stopped at %s: %s. Custody is retained. Use Complete pending transfer to retry explicitly." % [str(_last_compact_cut_receipt.phase),str(_last_compact_cut_receipt.reason)]


func _publish_compact_cut_receipt(receipt: Dictionary, event_kind: String) -> void:
	var split: Dictionary = receipt.get("compact_split",receipt.get("custody",{}).get("compact_split",{}))
	var owner_pending: bool = _owner != null and _owner.has_method("request_m5_micro_split") and _owner._m5_split_pending
	_last_compact_cut_receipt = {"accepted":bool(receipt.get("accepted",false)),
		"reason":str(receipt.get("reason",receipt.get("outcome",""))),"phase":str(split.get("phase","refused")),
		"pending":bool(split.get("pending",false)) or owner_pending,"source_slot":split.get("source_slot",_compact_cut_target.get("slot",-1)),
		"transaction":split.get("transaction",0),"material_committed":bool(split.get("material_committed",false)),
		"source_retirement":split.get("source_retirement",{}).duplicate(true)}
	_record_renaissance_event(event_kind,_last_compact_cut_receipt)
	if receipt.get("accepted",false) and split.get("phase","")=="Complete" and not _last_compact_cut_receipt.pending:
		_compact_cut_target["retired"] = true
		_notice.text = "Compact cut completed: one authored cell removed, two children installed, original resource retired. Select a child cell to inspect its own generation."
	elif receipt.get("accepted",false) and split.get("phase","")=="Cancelled" and not _last_compact_cut_receipt.pending:
		_notice.text = "Compact cut cancelled. The original fragment and all its material remain; reserved child bodies are released."
	elif split.get("phase","")=="Cancelled" and _last_compact_cut_receipt.pending:
		_notice.text = "The cut is cancelled, but resource cleanup is still held: %s. Retry Cancel pending cut. Simulation and reset remain blocked." % _last_compact_cut_receipt.reason
	elif _last_compact_cut_receipt.pending and _last_compact_cut_receipt.reason=="micro_split_cancel_after_freeze":
		_notice.text = "This cut has passed its cancellation point. Its material remains held. Use Complete pending transfer to finish the cut."
	elif _last_compact_cut_receipt.pending:
		_notice.text = "Compact cut holds custody at %s: %s. Complete pending transfer explicitly continues; simulation and reset remain blocked." % [str(split.get("phase","unknown")),_last_compact_cut_receipt.reason]
	else:
		var guidance: String = ""
		match _last_compact_cut_receipt.reason:
			"micro_split_cancel_after_freeze": guidance = " Cancellation is admitted only before freeze. Complete pending transfer explicitly finishes the retained cut."
			"Capacity": guidance = " Two compact slots must already be free; existing fragments keep custody."
			"Unsupported": guidance = " Select an ambient zero-state RedBrick neck cell whose removal makes exactly two connected children."
			"micro_split_stale_selection", "Stale": guidance = " Reselect the current compact cell at a completed interval."
			"micro_split_foreign_contact_partner": guidance = " A contacting body is outside the current verified owner cohort. Let it separate, then pause and reselect the neck."
			"micro_split_contact_report_capacity": guidance = " Too many contact points are present to verify every partner. Let the contact group separate, then retry."
			"DestinationUnavailable": guidance = " The retained geometry could not be verified as a subset of the current source. Reselect the fragment at a completed interval."
		_notice.text = "Compact cut refused: %s.%s" % [_last_compact_cut_receipt.reason,guidance]
	_present()


func _coherent_renaissance_cell(screen: Vector2, operation: String) -> void:
	var hit: Dictionary = _renaissance_body_at(screen)
	if hit.is_empty():
		_notice.text = "Point at an occupied coherent material cell. Empty shape bounds are not material."
		return
	_compact_cut_target.clear()
	var id: int = int(hit.id)
	var receipt: Dictionary = _owner.request_material_action(id,int(hit.cell),operation)
	var geometry_ready: bool = false
	_record_renaissance_event("coherent-cell-cut" if operation == "erase" else "coherent-cell-ignition",{"id":id,"cell":hit.cell,"receipt":receipt})
	if receipt.get("ok",false):
		var installed: Dictionary = _owner.synchronize_population(false)
		geometry_ready = bool(installed.get("accepted",false))
		_notice.text = ("Cut committed; route any disconnected component." if operation == "erase" else "Existing Wood combustion admitted. Resume to observe it; stateful transfer checks remain in force.") if geometry_ready else "Changed material remains held."
	else:
		_notice.text = "Material action refused: " + str(receipt.get("reason",receipt.get("outcome","unknown")))
	_selected = id
	_present()
	if geometry_ready and _auto_route_after_cut and operation == "erase":
		_policy_route_after_cut(id)


func _renaissance_authoring_payload(request: Dictionary) -> Dictionary:
	var payload: Dictionary = request.duplicate()
	var material: int = int(payload.material)
	var default_state: int = 24 if material == 12 else 0
	if material == 3:
		default_state = int(_world.get_water_experiment_policy().get("maximum",255))
	# A recipe can request a default Water charge with state zero. Real
	# imported states are not passed through this authored-start helper.
	payload["state_a"] = int(request.get("state_a",default_state))
	if material == 3 and int(payload.state_a) == 0:
		payload.state_a = default_state
	payload["state_b"] = int(request.get("state_b",0))
	payload["temperature"] = int(request.get("temperature",1200 if material == 8 else 200))
	return payload


func _pump_renaissance_authoring() -> void:
	_pause_renaissance_edit()
	if _owner == null or _owner._m5_pending:
		return
	var start: int = Time.get_ticks_usec()
	if not _authoring_queue.is_empty() and _authoring_queue[0].has("support_removal"):
		var request: Dictionary = _authoring_queue.pop_front()
		var cells: Array[Vector2i] = []
		cells.assign(request.support_removal)
		var receipt: Dictionary = _owner.request_world_support_removal(cells)
		_record_renaissance_event("gallery-support-removal",{"group":request.group,"cells":cells.size(),"receipt":receipt,
			"elapsed_usec":Time.get_ticks_usec()-start})
		if not receipt.get("accepted",false):
			_notice.text = "Support removal refused: "+str(receipt.get("reason",receipt.get("outcome","unknown")))
			_authoring_queue.clear()
			return
		for point: Vector2i in cells:
			var actual: Dictionary = _world.object_shard_inspect_cell(point)
			if int(actual.get("material",-1)) != 0 and actual.get("owner","") == "World":
				_notice.text = "Support removal readback did not confirm every World cell. Diagnostics retained."
				return
		_cleared_support_groups[int(request.group)] = true
		_notice.text = "%d World support cells removed; terrain rebuilt and loaded structures woken. Resume to see whether the remaining supports hold." % int(receipt.get("removed_cells",0))
		_overlay.queue_redraw()
		return
	for request: Dictionary in _authoring_queue:
		if not request.has("expected_material"):
			continue
		var actual: Dictionary = _world.object_shard_inspect_cell(request.position)
		if actual.get("owner","") != "World" or int(actual.get("material",-1)) != int(request.expected_material):
			_record_renaissance_event("authored-gesture-refused",{"reason":"queued_native_destination_changed","request":request,"actual":actual})
			_notice.text = "Queued native destination changed; remaining gesture refused before further writes."
			_authoring_queue.clear()
			return
	if _owner._m5_enabled and int(_owner.m5_status().get("microfragment_count",0))>0:
		var changes: Array = []
		var positions: Dictionary = {}
		while not _authoring_queue.is_empty() and changes.size()<16:
			var next: Dictionary = _authoring_queue[0]
			if positions.has(next.position):
				break
			positions[next.position] = true
			_authoring_queue.pop_front()
			var payload: Dictionary = _renaissance_authoring_payload(next)
			changes.append({"position":payload.position,"material":payload.material,
				"state_a":payload.state_a,"state_b":payload.state_b,"temperature":payload.temperature})
		var receipt: Dictionary = _owner.request_m5_native_edit(changes,"Committed")
		_last_admission_usec = Time.get_ticks_usec()-start
		_record_renaissance_event("native-authoring-batch",{"changes":changes,"receipt":receipt,
			"elapsed_usec":_last_admission_usec,"indivisible_bound_guaranteed":false})
		_native_edit_pumping = bool(receipt.get("native_edit",{}).get("pending",false)) and receipt.get("accepted",false)
		if not receipt.get("accepted",false):
			_notice.text = "Native edit refused: "+str(receipt.get("reason",receipt.get("outcome","unknown")))
			_authoring_queue.clear()
		elif _native_edit_pumping:
			_notice.text = "Native material authored; selected terrain acknowledgement is pending."
		return
	var operations: int = 0
	var committed: int = 0
	while not _authoring_queue.is_empty() and operations < 16:
		if operations > 0 and Time.get_ticks_usec() - start >= 8000:
			break
		var request: Dictionary = _renaissance_authoring_payload(_authoring_queue.pop_front())
		if _owner._m5_enabled:
			var boundary: Dictionary = _owner._m5_operation("edit_barrier",null)
			if not boundary.get("ok",false):
				_notice.text = "Authoring boundary refused: " + str(boundary.get("reason","unknown"))
				_authoring_queue.clear()
				break
		var before: Dictionary = _world.object_shard_inspect_cell(request.position)
		var receipt: Dictionary = _world.object_shard_edit_cell(request.position,request.material,request.state_a,request.state_b,request.temperature)
		operations += 1
		_record_renaissance_event("native-authoring",{"position":[request.position.x,request.position.y],"material":request.material,"before":before,"receipt":receipt})
		if not receipt.get("ok",false):
			_notice.text = "Native edit refused: " + str(receipt.get("reason",receipt.get("outcome","unknown")))
			_authoring_queue.clear()
			break
		committed += 1
	if committed > 0:
		var synchronized: Dictionary = _owner.synchronize_population(false)
		if not synchronized.get("accepted",false):
			_notice.text = "Authored material awaits geometry acknowledgement."
			_authoring_queue.clear()
		else:
			_notice.text = "Authored %d cells this pump. Promote to discover full structures." % committed
	_record_renaissance_event("authoring-pump",{"committed":committed,"remaining":_authoring_queue.size(),"elapsed_usec":Time.get_ticks_usec()-start,"budget_usec":8000,"indivisible_bound_guaranteed":false})


func _split_selected() -> void:
	if not _compact_cut_target.is_empty():
		_cut_compact_selection()
		return
	_pause_renaissance_edit()
	if _renaissance_busy():
		_notice.text = "Finish the owner transition before cutting another source."
		return
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		_notice.text = "Select a coherent structure to cut."
		return
	var id: int = int(shard.id)
	var width: int = int(shard.width)
	var cut: int = width / 2
	var erased: int = 0
	for y: int in range(int(shard.height)):
		var fresh: Dictionary = _owner._find_material(id)
		var cell: int = y * width + cut
		if fresh.is_empty() or cell >= fresh.roles.size() or int(fresh.roles[cell]) != 1:
			continue
		var action: Dictionary = _owner.request_material_action(id,cell,"erase")
		_record_renaissance_event("coherent-column-cut",{"id":id,"cell":cell,"receipt":action})
		if not action.get("ok",false):
			_notice.text = "Cut refused: "+str(action.get("reason",action.get("outcome","unknown")))
			_present()
			return
		erased += 1
		var installed: Dictionary = _owner.synchronize_population(false)
		if not installed.get("accepted",false):
			_stop("Committed cut awaits actual parent geometry acknowledgement.")
			return
	_hold_renaissance_sources()
	_notice.text = "Removed %d structural cells. Choose a destination for each detached component." % erased
	_present()
	if erased > 0 and _auto_route_after_cut:
		_policy_route_after_cut(id)


func _policy_route_after_cut(id: int) -> Dictionary:
	if not _auto_route_after_cut or _renaissance_busy():
		return {"accepted":false,"reason":"experimental_routing_disabled_or_busy"}
	_selected = id
	_batch_selection.clear()
	var inspected: Dictionary = _inspect_renaissance_component()
	var motion_contract: Dictionary = _owner.m5_motion_contract()
	if not motion_contract.get("accepted",false) and inspected.has("native_refusals"):
		inspected = inspected.duplicate(true)
		inspected.native_refusals.append(str(motion_contract.reason))
	var decision: Dictionary = RepresentationPolicy.route(inspected)
	_record_renaissance_event("policy-route-candidate",decision)
	if not decision.get("accepted",false):
		_notice.text = "Component retained: "+str(decision.get("reason","no_supported_candidate"))
		return {"accepted":false,"policy":decision,"reason":decision.get("reason","no_supported_candidate")}
	var queued: Dictionary = _queue_renaissance_route(str(decision.destination)=="compact")
	return {"accepted":bool(queued.get("accepted",false)),"policy":decision,"queued":queued}


func _set_renaissance_rest_policy(enabled: bool) -> void:
	_auto_retire_resting = enabled
	_representation_policy.reset()
	_last_policy_frontier.clear()
	if not enabled:
		_policy_resume_after_retirement = false
	# Observe only at the next successfully completed interval. Enabling while
	# paused grants no residence/rest history and starts no transition.


func _observe_renaissance_policy() -> Dictionary:
	if not _auto_retire_resting or _renaissance_busy():
		return {"accepted":false,"reason":"experimental_retirement_disabled_or_busy"}
	var started: int = Time.get_ticks_usec()
	var frontier: Dictionary = _owner._m5_operation("compact_frontier",null)
	var observed: Dictionary = _representation_policy.observe(frontier)
	_last_policy_frontier = frontier.duplicate(true)
	_last_policy_usec = Time.get_ticks_usec()-started
	if not observed.get("accepted",false):
		_notice.text = "Resting policy retained all fragments: "+str(frontier.get("reason",observed.get("reason","unavailable")))
		return observed
	var candidate: Dictionary = observed.get("candidate",{})
	if candidate.is_empty():
		return observed
	# There is no await or solver operation between this completed observation
	# and the existing owner's fresh native reservation/resource verification.
	var receipt: Dictionary = _owner.request_m5_micro_retirement(int(candidate.slot),"Prepared")
	_representation_policy.record_attempt(candidate,receipt)
	_record_renaissance_event("policy-rest-preparation",{"candidate":candidate,"receipt":receipt})
	observed["preparation"] = receipt
	if receipt.get("accepted",false):
		_policy_resume_after_retirement = not _paused
		_pause_renaissance_edit()
		_retirement_pumping = true
		_notice.text = "Resting fragment passed owner preparation; material and resource retirement are pending."
	else:
		_notice.text = "Resting fragment retained: "+str(receipt.get("reason",receipt.get("outcome","unsupported")))
	return observed


func _step(commands: Array[Dictionary] = []) -> bool:
	if not super._step(commands):
		return false
	if _auto_retire_resting:
		_observe_renaissance_policy()
	return true


func _pulse_selected() -> void:
	if not _compact_cut_target.is_empty():
		_notice.text = "Select a full coherent body for bounded impulses. The compact cut target is retained."
		return
	if _renaissance_busy():
		return
	_pause_renaissance_edit()
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		return
	var speed: float = clampf(_impulse_speed,8.0,60.0)
	var direction := Vector2.ZERO
	var angular: float = 0.0
	match _impulse_direction:
		0: direction = Vector2.UP
		1: direction = Vector2.RIGHT
		2: direction = Vector2.DOWN
		3: direction = Vector2.LEFT
		4: angular = speed/36.0
		5: angular = -speed/36.0
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":int(shard.id),
		"impulse":direction*speed*float(shard.mass),"torque":angular*float(shard.inertia)}]
	var accepted: bool = _step(commands)
	_record_renaissance_event("owner-impulse",{"accepted":accepted,"commands":commands})
	if accepted:
		_notice.text = "One impulse consumed by the selected owner. Subsequent routing still requires valid motion and placement."
	_present()


func _set_debris_sleep(enabled: bool) -> void:
	if _owner != null:
		var applied: Dictionary = _owner.set_debris_sleep(enabled)
		if not applied.get("accepted", false):
			_sleep_toggle.set_pressed_no_signal(_debris_sleep)
			_notice.text = "Debris sleep unchanged: " + str(applied.get("reason", "refused"))
			return
	_debris_sleep = enabled
	_notice.text = ("Debris sleep on. Sleeping weight: " + SLEEP_LOAD_MODES[_sleep_load_mode]) if enabled else "Debris sleep off. All native rubble is awake."


func _set_sleep_load_mode(index: int) -> void:
	var mode: int = clampi(index, 0, SLEEP_LOAD_MODES.size() - 1)
	if _owner != null and _owner.has_method("set_debris_sleep_load"):
		var applied: Dictionary = _owner.set_debris_sleep_load(mode)
		if not applied.get("accepted", false):
			_sleep_load_picker.select(_sleep_load_mode)
			_notice.text = "Sleeping weight unchanged: " + str(applied.get("reason", "refused"))
			return
	_sleep_load_mode = mode
	_notice.text = ["Sleeping rubble is weightless (original sleep).",
		"Sleeping rubble keeps pressing on its support; loaded supports stay awake.",
		"Sleeping rubble keeps its weight as a steady force; a settled support may rest."][mode]


func _set_jam_mode(index: int) -> void:
	var requested := clampi(index,0,JAM_MODES.size()-1)
	if _stopped or _owner == null:
		# A held interval has no safe live configuration boundary.
		_jam_mode = requested
		_notice.text = "Jam response %s staged. Use Reset selected scenario to start a new World." % JAM_MODES[requested]
		return
	var applied: Dictionary = _owner.set_contact_arrest(requested != 0,JAM_RESTITUTION[requested])
	if not applied.get("accepted",false):
		_jam_picker.select(_jam_mode)
		_notice.text = "Jam response unchanged. " + str(applied.get("reason","refused"))
		return
	_jam_mode = requested
	_notice.text = "Jam response applied. " + str(JAM_MODES[requested])


func _renaissance_timing(enabled: bool) -> void:
	_diagnostics_enabled = enabled
	if _owner != null:
		_owner._m5_record_timings = enabled


func _inspect_renaissance_component() -> Dictionary:
	if not _compact_cut_target.is_empty():
		return {"accepted":false,"reason":"selected_target_is_compact"}
	if _renaissance_busy():
		return {"accepted":false,"reason":"workshop_transition_pending"}
	_pause_renaissance_edit()
	var source: Dictionary = _selected_shard()
	if source.is_empty():
		return {"accepted":false,"reason":"select_coherent_source"}
	var inspected: Dictionary = _owner._m5_operation("inspect",_owner._material_bodies[int(source.id)].node,
		{"id":int(source.id),"generation":int(source.generation)})
	if not inspected.get("ok",false):
		_notice.text = "Inspection refused: "+str(inspected.get("reason",inspected.get("outcome","unknown")))
		_record_renaissance_event("component-inspection",inspected)
		return inspected
	var captured: Dictionary = inspected.capture
	var width: int = int(captured.bounds[2])
	var height: int = int(captured.bounds[3])
	var occupied := PackedInt32Array()
	var native_material: bool = true
	var compact_material: bool = true
	var materials: Dictionary = {}
	for atom: Dictionary in captured.atoms:
		var material: int = int(atom.material)
		var ambient: bool = int(atom.state_a)==0 and int(atom.state_b)==0 and int(atom.temperature)==200 and int(atom.role)==1
		native_material = native_material and ambient and material in [43,7,62]
		compact_material = compact_material and ambient and material==43
		materials[material] = int(materials.get(material,0))+1
		var local: int = int(atom.local_index)
		occupied.append_array(PackedInt32Array([local%width,local/width]))
	# Geometry-only helper use: no initialization, resource creation or ownership.
	var geometry: RefCounted = preload("res://scripts/object_shard_microfragment_destination.gd").new()
	var rectangles: PackedInt32Array = geometry._cover(occupied)
	var pose: Array = captured.parent_pose
	var native_pose: bool = float(pose[0])==floorf(float(pose[0])) and float(pose[1])==floorf(float(pose[1])) and float(pose[2])==0.0 and float(pose[5])==0.0
	var status: Dictionary = _owner.m5_status()
	var native_reasons: Array[String] = []
	var compact_reasons: Array[String] = []
	if not native_material: native_reasons.append("material/state")
	if not native_pose: native_reasons.append("grid/angle/spin")
	if captured.atoms.size()>256: native_reasons.append("256-atom transfer budget")
	if int(status.get("motion_active",0))+captured.atoms.size()>4096: native_reasons.append("4096-claim budget")
	if not compact_material: compact_reasons.append("ambient RedBrick required")
	if captured.atoms.size()>64: compact_reasons.append("64-atom slot budget")
	if rectangles.size()/4>16: compact_reasons.append("16 exact rectangles")
	if int(status.get("microfragment_count",0))>=_active_compact_limit: compact_reasons.append("all compact slots retained")
	var summary: String = "%d occupied cells / %d×%d / %d exact rectangles\nMaterials %s\nNative: %s\nCompact: %s\nActual reservation and physical eligibility remain required." % [captured.atoms.size(),width,height,rectangles.size()/4,str(materials),"candidate" if native_reasons.is_empty() else ", ".join(native_reasons),"candidate" if compact_reasons.is_empty() else ", ".join(compact_reasons)]
	_component_inspection = {"source_id":str(source.id),"material_revision":str(source.material_revision),
		"capture":captured.duplicate(true),"actual_source":inspected.physical.duplicate(true),"materials":materials,
		"exact_rectangles":Array(rectangles),"native_refusals":native_reasons,"compact_refusals":compact_reasons,
		"summary":summary,"admission_granted":false,"owns_material":false}
	_notice.text = "Detached component inspected. Routing still uses a fresh authoritative reservation."
	_record_renaissance_event("component-inspection",_component_inspection)
	_present()
	return _component_inspection.duplicate(true)
