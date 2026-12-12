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


func _ready() -> void:
	_paused = true
	_extent = Vector2i(512,256)
	_population = 16
	_lab_smoke = OS.get_cmdline_user_args().has("--m5-synthesis-smoke")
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
	print("OBJECT_SHARD_M5_LAB_READY ",JSON.stringify({"ok":not _stopped,"scene":scene_file_path,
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
	heading.text = "CYBERSAND / MATERIAL-PRESERVING DESTRUCTION"
	heading.add_theme_font_size_override("font_size",26)
	heading.add_theme_color_override("font_color",Color("#86e2ca"))
	column.add_child(heading)
	var subtitle := Label.new()
	subtitle.text = "EXPERIMENTAL · DRAFT / HOLD     16 full bodies · native RedBrick debris · 1 compact fragment · one simulation"
	column.add_child(subtitle)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",10)
	column.add_child(controls)
	_button(controls,"New capacity tower",func() -> void: _mixed_mode = false; _replace_world())
	_pause_button = _button(controls,"Resume",_toggle_pause)
	_button(controls,"Single interval",_single_interval)
	_button(controls,"Cut selected",_split_selected)
	_static_release = _button(controls,"Place as native material",func() -> void: _transfer_selected(false))
	_moving_release = _button(controls,"Release moving debris",func() -> void: _transfer_selected(true))
	_compact_release = _button(controls,"Release compact fragment",_transfer_compact)
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation",10)
	column.add_child(settings)
	_segment_picker = _selector(settings,"Mechanical segments",SEGMENTS,2,func(index: int) -> void: _segments = SEGMENTS[index])
	var timing := CheckButton.new()
	timing.text = "Timing diagnostics"
	timing.toggled.connect(func(enabled: bool) -> void: _diagnostics_enabled = enabled)
	settings.add_child(timing)
	_button(settings,"New mixed demonstration",_start_mixed)
	_button(settings,"Complete pending transfer",_complete_pending)
	_button(settings,"Ordinary material workshop",func() -> void: _leave_scene("res://object_shard_workshop.tscn"))
	_status = Label.new()
	column.add_child(_status)
	_notice = Label.new()
	_notice.add_theme_color_override("font_color",Color("#e6cf89"))
	column.add_child(_notice)
	_detail_panel = VBoxContainer.new()
	layer.add_child(_detail_panel)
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
	if not _world.diagnostic_fill_rect(Vector2i(0,224),Vector2i(512,4),1) or not _world.simulation_tick():
		_stop("Native terrain setup was refused.")
		return
	_owner = MaterialOwner.new()
	var admitted: Dictionary = _owner.initialize_material_owner(_host,_world,Rect2i(Vector2i.ZERO,_extent),156.0 if _mixed_mode else 0.0,"diagnostic_fixed60")
	if not admitted.get("accepted",false):
		_stop("The material owner refused initialization.")
		return
	# Fixed, grid-aligned parents isolate the current conservative placement
	# domain. Released lattice claims use their separately declared motion law.
	for index: int in range(16):
		var origin := Vector2i(45 + (index % 8) * 56,40 + (index / 8) * 64)
		for y: int in range(5):
			for x: int in range(11):
				if x == 5 and y != 2:
					continue
				var edit: Dictionary = _world.object_shard_edit_cell(origin + Vector2i(x,y),43,0,0,200)
				if not edit.get("ok",false):
					_stop("Ambient RedBrick construction was refused.")
					return
	var synchronized: Dictionary = _owner.synchronize_population()
	if not synchronized.get("accepted",false) or _owner._material_bodies.size() != 16:
		_stop("The capacity tower did not install sixteen actual coherent bodies.")
		return
	_static_release.disabled = not _owner.has_method("request_m5_transfer") or not _owner.m5_status().get("ok",false)
	_moving_release.disabled = _static_release.disabled
	_compact_release.disabled = _static_release.disabled or not _owner.has_method("request_m5_microfragment")
	_notice.text = "Select a brick pair, cut its bridge, then choose a native release. Resume to follow debris. Parents are stationary for the admitted placement domain."
	if _static_release.disabled:
		_stop("This native runtime does not expose source-matched M5 transfer admission.")
		return
	_rate_started_usec = Time.get_ticks_usec()
	_rate_started_tick = _world.get_tick_index()
	_observed_rate = 0.0
	_layout()


func _transfer_selected(dynamic: bool) -> Dictionary:
	_paused = true
	_pause_button.text = "Resume"
	var selected: Dictionary = _selected_shard()
	if selected.is_empty() or not _owner.has_method("request_m5_transfer"):
		_notice.text = "Select an admitted body with a detached component."
		return {"accepted":false,"reason":"selected_transfer_unavailable"}
	var result: Dictionary = _owner.request_m5_transfer(int(selected.id),dynamic)
	if result.get("accepted",false):
		_notice.text = "Detached RedBrick admitted to moving native debris. Resume or single-step." if dynamic else "Detached RedBrick placed into native terrain through the acknowledged transfer."
	else:
		_notice.text = "Transfer held or refused: " + str(result.get("reason",result.get("outcome","unknown")))
	_present()
	return result


func _start_mixed() -> void:
	_mixed_mode = true
	_replace_world()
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
	if _owner == null or not _owner._m5_pending:
		_notice.text = "No pending transfer requires forward completion."
		return
	var result: Dictionary = _owner.continue_m5_transfer()
	_notice.text = "Committed transfer completed." if result.get("accepted",false) else "Transfer remains held: " + str(result.get("reason",result.get("outcome","unknown")))
	_present()


func _present() -> void:
	super._present()
	if _owner == null or _stopped or not _frame.get("ok",false):
		return
	var native_brick: int = int(_frame.world_material_counts[43])
	var coherent_brick: int = 0
	var deferred: int = 0
	for shard: Dictionary in _frame.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				coherent_brick += int(material == 43)
		deferred += int(shard.get("fragment_deferred",false))
	var m5: Dictionary = _owner.m5_status() if _owner.has_method("m5_status") else {}
	_display_micro = m5.get("microfragment",{}).duplicate(true)
	var selected: Dictionary = _selected_shard(_frame)
	if not selected.is_empty():
		_detail.text = "Body %d · %s\n%d coherent RedBrick cells\nMass %.2f · inertia %.2f\nVelocity (%.2f, %.2f) · spin %.3f\nGeometry %d / installed %d\nMaterial revision %d" % [
			int(selected.id),"sleeping" if selected.sleeping else "active",int(selected.structural),
			float(selected.mass),float(selected.inertia),float(selected.vx),float(selected.vy),float(selected.angular_velocity),
			int(selected.geometry_revision),int(selected.applied_physics_revision),int(selected.material_revision)]
	var elapsed: int = Time.get_ticks_usec() - _rate_started_usec
	if elapsed >= 1000000:
		_observed_rate = float(int(_frame.tick) - _rate_started_tick) * 1000000.0 / float(elapsed)
		_rate_started_usec = Time.get_ticks_usec()
		_rate_started_tick = int(_frame.tick)
	_status.text = "Full coherent bodies %d / 16   RedBrick native %d · coherent %d   Deferred parents %d   Native tick %d   %.1f ticks/s   Segments %d" % [
		_owner._material_bodies.size(),native_brick,coherent_brick,deferred,int(_frame.tick),_observed_rate,_segments]
	if _diagnostics_enabled:
		_status.text += "   Last interval %.2f ms" % (float(_last_interval_usec) / 1000.0)
	if m5.get("ok",false):
		var debris: Dictionary = m5.get("debris",{})
		var compact: Dictionary = m5.get("microfragment",{})
		var compact_cells: int = compact.get("inventory",[]).size()
		_m5_details.text = "MATERIAL OWNERSHIP\n\nPhase: %s\nMoving debris: %d\nDeposited cells: %s\nRevoked motion claims: %s\nCommitted transfer custody: %d cells\n\nWorld + full + compact + custody: %d RedBrick cells\nTransaction %s · generation %s" % [
			str(m5.get("phase","No transfer")),int(debris.get("active",0)),str(debris.get("deposited",0)),str(debris.get("revoked",0)),
			int(m5.get("held_atoms",0)),native_brick + coherent_brick + compact_cells + int(m5.get("held_atoms",0)),
			str(m5.get("transaction",0)),str(m5.get("destination_generation",0))]
		_m5_details.text += "\n\nCompact fragments: %d / 1\nCompact-owned RedBrick: %d cells\nCompact geometry limit: 16 exact rectangles" % [int(compact.get("active",false)),compact_cells]
	else:
		_m5_details.text = "No M5 owner status is available."
	_m5_details.text += "\n\nCompact fragments remain active custody until whole-world disposal. Their dry-material domain refuses subsequent edits. Cut both parents before mixing destinations. Managed native edits may revoke debris motion.\n\nSpace: pause / resume\nPeriod: one native interval"
	_overlay.queue_redraw()


func _draw_selection() -> void:
	super._draw_selection()
	if not _display_micro.get("active",false):
		return
	var actual: Dictionary = _display_micro.get("physical",{})
	if not actual.get("verified",false):
		return
	# The existing drawing surface consumes completed ownership and pose values.
	# It never integrates, extrapolates or interpolates a mechanical resource.
	var pose: Array = _display_micro.observation.pose
	var width: int = int(_display_micro.bounds[2])
	_overlay.draw_set_transform(_origin + Vector2(pose[0],pose[1]) * _scale,float(pose[2]),Vector2.ONE * _scale)
	for atom: Dictionary in _display_micro.inventory:
		var at: int = int(atom.local_index)
		_overlay.draw_rect(Rect2(Vector2(at % width,at / width),Vector2.ONE),Color("#b75947"))
	_overlay.draw_rect(Rect2(Vector2.ZERO,Vector2(_display_micro.bounds[2],_display_micro.bounds[3])),Color("#f0d77a"),false,0.35)
	_overlay.draw_set_transform(Vector2.ZERO)


func _process(delta: float) -> void:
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
	print("M5_SYNTHESIS_LAB_RESULT ",JSON.stringify({"ok":problems.is_empty() and retired,"failures":problems,
		"scene_path":scene_file_path,"project_path":ProjectSettings.globalize_path("res://"),
		"executable_path":OS.get_executable_path(),"display":DisplayServer.get_name(),
		"display_observation":_display_observation(true),
		"static_transfer":_lab_static_receipt,"dynamic_transfer":_lab_dynamic_receipt,"completed_intervals":_lab_published_intervals,
		"mixed_transfer":_lab_mixed_receipt,
		"full_body_count":bodies,"final_m5_status":final,"owner_retired":retired,"captures":_smoke_captures,
		"scope":"experimental Workbench scene; no physical owner acceptance"}))
	get_tree().quit(0 if problems.is_empty() and retired else 1)
