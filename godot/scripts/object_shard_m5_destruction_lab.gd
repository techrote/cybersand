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
const RENAISSANCE_SCENARIOS: Array[String] = ["Capacity relief tower","Timber splinters","Steel frame","Blank authoring","Moving structure","Rubble basin","Compact lifecycle","Mixed destruction","Population challenge","Chemical destruction","Brick crumble"]
var _renaissance_queue: RefCounted
var _scenario: int = 0
var _tool: int = 0
var _compact_slot: int = 0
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
var _representation_overlay: bool = true
var _last_diagnostic_export: Dictionary = {}
var _component_inspection: Dictionary = {}
var _representation_policy: RefCounted = RepresentationPolicy.new()
var _auto_route_after_cut: bool = false
var _auto_retire_resting: bool = false
var _policy_resume_after_retirement: bool = false
var _last_policy_frontier: Dictionary = {}
var _last_policy_usec: int = 0
var _detail_scroll: ScrollContainer



func _ready() -> void:
	_paused = true
	_extent = Vector2i(512,256)
	_population = 16
	_lab_smoke = OS.get_cmdline_user_args().has("--m5-renaissance-smoke")
	_make_ui()
	_world_sprite = Sprite2D.new()
	_world_sprite.centered = false
	_world_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_world_sprite)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_selection)
	add_child(_overlay)
	get_viewport().size_changed.connect(_layout)
	_replace_world()
	_layout()
	print("OBJECT_SHARD_M5_RENAISSANCE_READY ",JSON.stringify({"ok":not _stopped,"scene":scene_file_path,
		"scene_path":scene_file_path,"project_path":ProjectSettings.globalize_path("res://"),
		"executable_path":OS.get_executable_path(),"display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"experimental":true,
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
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left",32)
	margin.add_theme_constant_override("margin_right",32)
	margin.add_theme_constant_override("margin_top",20)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	var heading := Label.new()
	heading.text = "CYBERSAND / DESTRUCTION WORKSHOP"
	heading.add_theme_font_size_override("font_size",26)
	heading.add_theme_color_override("font_color",Color("#86e2ca"))
	column.add_child(heading)
	var subtitle := Label.new()
	subtitle.text = "EXPERIMENTAL · DRAFT / HOLD     16 full bodies · native structural debris · 4 reusable compact slots · one simulation"
	column.add_child(subtitle)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",10)
	column.add_child(controls)
	_button(controls,"Reset selected scenario",func() -> void: _mixed_mode = false; _replace_world())
	_pause_button = _button(controls,"Resume",_toggle_pause)
	_button(controls,"Single interval",_single_interval)
	_button(controls,"Cut selected",_split_selected)
	_static_release = _button(controls,"Promote painted structures",_promote_renaissance_structures)
	_moving_release = _button(controls,"Release native",func() -> void: _queue_renaissance_route(false))
	_compact_release = _button(controls,"Release compact",func() -> void: _queue_renaissance_route(true))
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation",10)
	column.add_child(settings)
	_segment_picker = _selector(settings,"Mechanical segments",SEGMENTS,2,func(index: int) -> void: _segments = SEGMENTS[index])
	var timing := CheckButton.new()
	timing.text = "Timing diagnostics"
	timing.toggled.connect(_renaissance_timing)
	settings.add_child(timing)
	var overlay_toggle := CheckButton.new()
	overlay_toggle.text = "Representation overlay"
	overlay_toggle.button_pressed = true
	overlay_toggle.toggled.connect(func(enabled: bool) -> void: _representation_overlay = enabled)
	settings.add_child(overlay_toggle)
	_button(settings,"New mixed demonstration",_start_mixed)
	_button(settings,"Complete pending transfer",_complete_pending)
	_button(settings,"Ordinary material workshop",func() -> void: _leave_scene("res://object_shard_workshop.tscn"))
	_make_renaissance_controls(column)
	_status = Label.new()
	column.add_child(_status)
	_notice = Label.new()
	_notice.add_theme_color_override("font_color",Color("#e6cf89"))
	column.add_child(_notice)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_detail_scroll.clip_contents = true
	layer.add_child(_detail_scroll)
	_detail_panel = VBoxContainer.new()
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail_panel)
	var selected := Label.new()
	selected.text = "SELECTED COHERENT MATERIAL"
	selected.add_theme_font_size_override("font_size",20)
	_detail_panel.add_child(selected)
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
	_paused = true
	_pause_button.text = "Resume"
	_stopped = false
	_clock = 0.0
	_intervals = 0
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
	if _world == null or not _world.diagnostic_reset({"extent":_extent,"workbench":true,"workers":1}):
		_stop("The source-matched native World is unavailable.")
		return
	_world.set_simulation_window_enabled(false)
	if _scenario == 5:
		_world.diagnostic_fill_rect(Vector2i(8,160),Vector2i(3,64),1)
		_world.diagnostic_fill_rect(Vector2i(501,160),Vector2i(3,64),1)
	if not _world.diagnostic_fill_rect(Vector2i(0,224),Vector2i(512,4),1) or not _world.simulation_tick():
		_stop("Native terrain setup was refused.")
		return
	_owner = MaterialOwner.new()
	var admitted: Dictionary = _owner.initialize_material_owner(_host,_world,Rect2i(Vector2i.ZERO,_extent),156.0)
	if not admitted.get("accepted",false):
		_stop("The material owner refused initialization.")
		return
	# Fixed, grid-aligned parents isolate the current conservative placement
	# domain. Released lattice claims use their separately declared motion law.
	var population: int = 0 if _scenario == 3 else 16
	for index: int in range(population):
		if not _author_renaissance_parent(index):
			_stop("Structural scenario authoring was refused.")
			return
	var synchronized: Dictionary = _owner.synchronize_population()
	if not synchronized.get("accepted",false) or _owner._material_bodies.size() != population:
		_stop("The selected scenario did not install its expected coherent population.")
		return
	_hold_renaissance_sources()
	_renaissance_queue = TransitionQueue.new()
	_renaissance_queue.initialize(_owner)
	_authoring_queue.clear()
	_batch_selection.clear()
	_diagnostic_events.clear()
	_component_inspection.clear()
	_representation_policy.reset()
	_last_policy_frontier.clear()
	_policy_resume_after_retirement = false
	_static_release.disabled = not _owner.has_method("request_m5_transfer") or not _owner.m5_status().get("ok",false)
	_moving_release.disabled = _static_release.disabled
	_compact_release.disabled = _static_release.disabled or not _owner.has_method("request_m5_microfragment")
	_notice.text = "Select a structure, cut its bridge, then choose native or compact routing. Paint on empty terrain and promote it in the blank scenario. Most scenario sources remain stationary; released fragments move."
	if _static_release.disabled:
		_stop("This native runtime does not expose source-matched M5 transfer admission.")
		return
	_rate_started_usec = Time.get_ticks_usec()
	_rate_started_tick = _world.get_tick_index()
	_observed_rate = 0.0
	_layout()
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


func _present() -> void:
	super._present()
	if _owner == null or _stopped or not _frame.get("ok",false):
		return
	var status: Dictionary = _owner.m5_status()
	_display_compacts = status.get("microfragments",[]).duplicate(true)
	_display_claims = status.get("motion",[]).duplicate(true)
	var counts: Array = _renaissance_census(status)
	var lines: Array[String] = []
	for compact: Dictionary in _display_compacts:
		lines.append("%d: %d cells / generation %s / %s" % [int(compact.slot),compact.inventory.size(),str(compact.observation.destination_generation),"resting" if compact.observation.sleeping else "moving"] if compact.active else "%d: available" % int(compact.slot))
	var elapsed: int = Time.get_ticks_usec()-_rate_started_usec
	if elapsed>=1000000:
		_observed_rate = float(int(_frame.tick)-_rate_started_tick)*1000000.0/float(elapsed)
		_rate_started_usec = Time.get_ticks_usec()
		_rate_started_tick = int(_frame.tick)
	_status.text = "Full %d / 16   Compact %d / 4   Moving native %d   Motion deposited %s   Frontier %d   %.1f ticks/s   Segments %d" % [_owner._material_bodies.size(),int(status.get("microfragment_count",0)),int(status.get("motion_active",0)),str(status.get("debris",{}).get("deposited",0)),int(_frame.tick),_observed_rate,_segments]
	_m5_details.text = "COMPLETE MATERIAL CENSUS\nRedBrick %d / Wood %d / SteelPlate %d\n\nCOMPACT SLOTS\n%s\n\nHeld material %d cells\nTransfer %s\nRetirement %s\n\nShift-click: batch up to four sources\nSpace: pause / resume\nPeriod: one native interval\n\nRetirement requires actual rest, ambient RedBrick, native support and projection within 0.05 cell. Ineligible fragments retain custody. Paint and chemistry may refuse while compact material is active." % [int(counts[43]),int(counts[7]),int(counts[62]),"\n".join(lines),int(status.get("held_atoms",0)),str(status.get("phase","Empty")),str(status.get("retirement",{}).get("phase","Empty"))]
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
	if _diagnostics_enabled and _auto_retire_resting:
		_m5_details.text += "\nCompact policy observation %.3f ms" % (float(_last_policy_usec)/1000.0)
	_overlay.queue_redraw()


func _draw_selection() -> void:
	super._draw_selection()
	for compact: Dictionary in _display_compacts:
		if not compact.get("active",false):
			continue
		var pose: Array = compact.observation.pose
		var width: int = int(compact.bounds[2])
		_overlay.draw_set_transform(_origin+Vector2(pose[0],pose[1])*_scale,float(pose[2]),Vector2.ONE*_scale)
		for atom: Dictionary in compact.inventory:
			var index: int = int(atom.local_index)
			_overlay.draw_rect(Rect2(Vector2(index%width,index/width),Vector2.ONE),Color("#b75947"))
		if _representation_overlay:
			_overlay.draw_rect(Rect2(Vector2.ZERO,Vector2(compact.bounds[2],compact.bounds[3])),Color("#f0d77a"),false,0.35)
		_overlay.draw_set_transform(Vector2.ZERO)
	if not _representation_overlay:
		return
	for claim: Dictionary in _display_claims:
		_overlay.draw_rect(Rect2(_origin+Vector2(claim.position[0],claim.position[1])*_scale,Vector2.ONE*_scale),Color("#71baf2"),false,0.65)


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
	if _presentation_clock >= 0.1:
		_presentation_clock = 0.0
		_present()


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
	if _scenario not in [4,10]:
		for row: Dictionary in _owner._material_bodies.values():
			row.node.gravity_scale = 0.0


func _make_renaissance_controls(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	column.add_child(row)
	var scenarios := OptionButton.new()
	for label: String in RENAISSANCE_SCENARIOS:
		scenarios.add_item(label)
	scenarios.item_selected.connect(func(index: int) -> void: _scenario = index)
	row.add_child(scenarios)
	var tools := OptionButton.new()
	for label: String in ["Select","Cut coherent cell","Erase support","Paint RedBrick","Paint Wood","Paint SteelPlate","Rectangle RedBrick","Place Acid","Wake native cell"]:
		tools.add_item(label)
	tools.item_selected.connect(func(index: int) -> void: _tool = index)
	row.add_child(tools)
	var slots := OptionButton.new()
	for slot: int in range(4):
		slots.add_item("Compact slot %d" % slot)
	slots.item_selected.connect(func(index: int) -> void: _compact_slot = index)
	row.add_child(slots)
	_button(row,"Retire if eligible",_retire_renaissance_compact)
	_button(row,"Impulse selected",_pulse_selected)
	_button(row,"Inspect component",_inspect_renaissance_component)
	_button(row,"Export diagnostics",_export_renaissance_diagnostics)
	var policy_row := HBoxContainer.new()
	policy_row.add_theme_constant_override("separation",12)
	column.add_child(policy_row)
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
	var size: Vector2 = get_viewport_rect().size
	_scale = maxf(1.0,minf((size.y-350.0)/float(_extent.y),(size.x-440.0)/float(_extent.x)))
	_origin = Vector2(36,310)
	_world_sprite.position = _origin
	_world_sprite.scale = Vector2.ONE * _scale
	_detail_scroll.position = Vector2(_origin.x+float(_extent.x)*_scale+32,_origin.y)
	_detail_scroll.size = Vector2(maxf(300.0,size.x-_detail_scroll.position.x-36),maxf(160.0,size.y-_origin.y-24.0))
	_detail_panel.custom_minimum_size = Vector2(maxf(280.0,_detail_scroll.size.x-22.0),0)
	_present()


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
	if _native_edit_pumping and _owner != null:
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
		_policy_resume_after_retirement = false
		_representation_policy.reset()
		_last_policy_frontier.clear()
	return retired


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
		"m5":status,"events":_diagnostic_events,"component_inspection":_component_inspection,"scope":"Detached diagnostic observations; not a live save or physical owner acceptance"}
	report["representation_policy"] = _representation_policy.status()
	report["policy_enabled"] = {"route_after_cut":_auto_route_after_cut,"resting_retirement":_auto_retire_resting}
	var path: String = "user://m5-renaissance-%d.json" % Time.get_unix_time_from_system()
	var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		_notice.text = "Diagnostic export failed: "+str(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(report,"\t",true,true))
	_last_diagnostic_export = {"path":path,"bytes":file.get_length(),"schema":report.schema}
	file.close()
	_notice.text = "Diagnostics written to "+ProjectSettings.globalize_path(path)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at := Vector2i(_world_sprite.to_local(event.position).floor())
		if not Rect2i(Vector2i.ZERO,_extent).has_point(at):
			return
		if _tool == 0:
			if event.pressed and event.shift_pressed:
				_select_renaissance_batch(event.position)
			else:
				_batch_selection.clear()
				super._unhandled_input(event)
		elif _tool == 6:
			if event.pressed:
				_rectangle_start = at
			elif _rectangle_start.x>=0:
				_queue_renaissance_rectangle(_rectangle_start,at)
				_rectangle_start = Vector2i(-1,-1)
		elif event.pressed:
			_apply_renaissance_tool(at,event.position)
		else:
			_last_painted = Vector2i(-1,-1)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0 and _tool in [2,3,4,5,7]:
		var at := Vector2i(_world_sprite.to_local(event.position).floor())
		if Rect2i(Vector2i.ZERO,_extent).has_point(at):
			_apply_renaissance_tool(at,event.position)
	else:
		super._unhandled_input(event)


func _select_renaissance_batch(screen: Vector2) -> void:
	for id: Variant in _sprites:
		var sprite: Sprite2D = _sprites[id]
		if Rect2(Vector2.ZERO,sprite.texture.get_size()).has_point(sprite.transform.affine_inverse()*screen):
			_selected = int(id)
			if _batch_selection.has(int(id)):
				_batch_selection.erase(int(id))
			elif _batch_selection.size()<4:
				_batch_selection.append(int(id))
			_notice.text = "Batch sources: "+str(_batch_selection)
			_present()
			return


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
			_authoring_queue.append({"position":origin+Vector2i(x,y),"material":43})


func _apply_renaissance_tool(at: Vector2i, screen: Vector2) -> void:
	_pause_renaissance_edit()
	if _owner == null or _stopped or _owner._m5_pending or (_renaissance_queue != null and _renaissance_queue.has_work()):
		return
	if _tool == 1 and _authoring_queue.is_empty():
		_cut_renaissance_cell(screen)
	elif _tool == 8 and _authoring_queue.is_empty():
		var cells: Array[Vector2i] = [at]
		var receipt: Dictionary = _owner.request_m5_native_wake(cells)
		_record_renaissance_event("native-fresh-wake",receipt)
		_notice.text = "Fresh native motion admitted." if receipt.get("accepted",false) else "Wake refused: "+str(receipt.get("reason","unknown"))
		_present()
	elif _tool in [2,3,4,5,7] and at != _last_painted and _authoring_queue.size()<256:
		var material: int = {2:0,3:43,4:7,5:62,7:12}[_tool]
		_authoring_queue.append({"position":at,"material":material})
		_last_painted = at


func _cut_renaissance_cell(screen: Vector2) -> void:
	for id: Variant in _sprites:
		var sprite: Sprite2D = _sprites[id]
		var local := Vector2i((sprite.transform.affine_inverse() * screen).floor())
		var shard: Dictionary = _owner._find_material(int(id))
		if not Rect2i(0,0,int(shard.width),int(shard.height)).has_point(local):
			continue
		var cell: int = local.y * int(shard.width) + local.x
		var receipt: Dictionary = _owner.request_material_action(int(id),cell,"erase")
		var geometry_ready: bool = false
		_record_renaissance_event("coherent-cell-cut",{"id":int(id),"cell":cell,"receipt":receipt})
		if receipt.get("ok",false):
			var installed: Dictionary = _owner.synchronize_population(false)
			geometry_ready = bool(installed.get("accepted",false))
			_notice.text = "Cut committed; route any disconnected component." if installed.get("accepted",false) else "Changed geometry remains held."
		else:
			_notice.text = "Cut refused: " + str(receipt.get("reason",receipt.get("outcome","unknown")))
		_selected = int(id)
		_present()
		if geometry_ready and _auto_route_after_cut:
			_policy_route_after_cut(int(id))
		return


func _pump_renaissance_authoring() -> void:
	_pause_renaissance_edit()
	if _owner == null or _owner._m5_pending:
		return
	var start: int = Time.get_ticks_usec()
	if _owner._m5_enabled and int(_owner.m5_status().get("microfragment_count",0))>0:
		var changes: Array = []
		var positions: Dictionary = {}
		while not _authoring_queue.is_empty() and changes.size()<16:
			var next: Dictionary = _authoring_queue[0]
			if positions.has(next.position):
				break
			positions[next.position] = true
			_authoring_queue.pop_front()
			changes.append({"position":next.position,"material":next.material,
				"state_a":24 if int(next.material)==12 else 0,"state_b":0,"temperature":200})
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
		var request: Dictionary = _authoring_queue.pop_front()
		if _owner._m5_enabled:
			var boundary: Dictionary = _owner._m5_operation("edit_barrier",null)
			if not boundary.get("ok",false):
				_notice.text = "Authoring boundary refused: " + str(boundary.get("reason","unknown"))
				_authoring_queue.clear()
				break
		var before: Dictionary = _world.object_shard_inspect_cell(request.position)
		var receipt: Dictionary = _world.object_shard_edit_cell(request.position,request.material,24 if int(request.material) == 12 else 0,0,200)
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
	if _renaissance_busy():
		return
	_pause_renaissance_edit()
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		return
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":int(shard.id),
		"impulse":Vector2(10.0,-18.0)*float(shard.mass),"torque":0.5*float(shard.inertia)}]
	var accepted: bool = _step(commands)
	_record_renaissance_event("owner-impulse",{"accepted":accepted,"commands":commands})
	_notice.text = "One impulse consumed by the selected owner. Subsequent routing still requires valid motion and placement."
	_present()


func _renaissance_timing(enabled: bool) -> void:
	_diagnostics_enabled = enabled
	if _owner != null:
		_owner._m5_record_timings = enabled


func _inspect_renaissance_component() -> Dictionary:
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
	if int(status.get("microfragment_count",0))>=4: compact_reasons.append("all four slots retained")
	var summary: String = "%d occupied cells / %d×%d / %d exact rectangles\nMaterials %s\nNative: %s\nCompact: %s\nActual reservation and physical eligibility remain required." % [captured.atoms.size(),width,height,rectangles.size()/4,str(materials),"candidate" if native_reasons.is_empty() else ", ".join(native_reasons),"candidate" if compact_reasons.is_empty() else ", ".join(compact_reasons)]
	_component_inspection = {"source_id":str(source.id),"material_revision":str(source.material_revision),
		"capture":captured.duplicate(true),"actual_source":inspected.physical.duplicate(true),"materials":materials,
		"exact_rectangles":Array(rectangles),"native_refusals":native_reasons,"compact_refusals":compact_reasons,
		"summary":summary,"admission_granted":false,"owns_material":false}
	_notice.text = "Detached component inspected. Routing still uses a fresh authoritative reservation."
	_record_renaissance_event("component-inspection",_component_inspection)
	_present()
	return _component_inspection.duplicate(true)
