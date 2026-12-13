extends Node2D

const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
const POPULATIONS: Array[int] = [0,1,2,4,6,8,12]
const WORKERS: Array[int] = [1,2,4,6]
const SEGMENTS: Array[int] = [1,2,4,8,16]
const PRESETS: Array[String] = ["Falling timber","Acid / fragmentation","Lava / ignition"]
var _world: Object
var _owner: RefCounted
var _viewport: SubViewport
var _host: Node2D
var _world_sprite: Sprite2D
var _overlay: Node2D
var _sprites: Dictionary = {}
var _frame: Dictionary = {}
var _last_published_physics_step: int = -1
var _extent := Vector2i(256,256)
var _origin := Vector2(36,264)
var _scale: float = 2.5
var _population: int = 4
var _workers: int = 1
var _active_workers: int = 1
var _segments: int = 4
var _preset: int = 0
var _active_preset: int = 0
var _selected: int = 0
var _paused: bool = false
var _stopped: bool = false
var _clock: float = 0.0
var _presentation_clock: float = 0.0
var _intervals: int = 0
var _replacements: int = 0
var _last_interval_usec: int = 0
var _last_interval_observation: Dictionary = {}
var _terminal_interval_failure: Dictionary = {}
var _last_occupancy_usec: float = 0.0
var _diagnostics_enabled: bool = false
var _failures: Array[String] = []
var _pause_button: Button
var _preset_picker: OptionButton
var _population_picker: OptionButton
var _worker_picker: OptionButton
var _segment_picker: OptionButton
var _status: Label
var _notice: Label
var _detail: Label
var _detail_panel: Control
var _magnifier: TextureRect
var _smoke: bool = false
var _smoke_stage: int = 0
var _smoke_stage_steps: int = 0
var _smoke_total: int = 0
var _smoke_wood_target: int = 4
var _smoke_records: Array[Dictionary] = []
var _smoke_captures: Array[Dictionary] = []
var _smoke_capture_pending: bool = false


class ExitWitness extends Node:
	var previous_scene: WeakRef
	var previous_world: WeakRef
	var space_id: int
	var report: Dictionary
	var frames: int = 0
	func _process(_delta: float) -> void:
		frames += 1
		if frames < 6:
			return
		var tree: SceneTree = get_tree()
		var failures: Array = report.failures
		if tree.current_scene == null or tree.current_scene.scene_file_path != "res://feature_launcher.tscn":
			failures.append("actual launcher transition")
		if previous_scene.get_ref() != null:
			failures.append("old material workshop released")
		if previous_world.get_ref() != null:
			failures.append("old actual native World released")
		if tree.get_meta(&"_cybersand_physics_space_leases_v1",{}).has(space_id):
			failures.append("retired mechanical lease released")
		if not (tree.get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty():
			failures.append("all replaced mechanical generations released their leases")
		report["ok"] = failures.is_empty()
		report["failures"] = failures
		print("OBJECT_SHARD_WORKSHOP_SMOKE ",JSON.stringify(report))
		tree.quit(0 if failures.is_empty() else 1)
		set_process(false)


func _ready() -> void:
	_smoke = OS.get_cmdline_user_args().has("--object-shard-mechanical-smoke")
	_make_ui()
	_world_sprite = Sprite2D.new()
	_world_sprite.centered = false
	_world_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_sprite.z_index = 0
	add_child(_world_sprite)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_selection)
	add_child(_overlay)
	get_viewport().size_changed.connect(_layout)
	_replace_world()
	_layout()
	if _smoke:
		_run_smoke.call_deferred()
	print("OBJECT_SHARD_MECHANICAL_WORKSHOP_READY ",JSON.stringify({"ok":not _stopped,
		"scene":scene_file_path,"engine":Engine.get_version_info().string,"platform":OS.get_name(),
		"scope":"opt-in same-World material consumer; ordinary Structures default unchanged"}))


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side: String in ["left","right"]:
		margin.add_theme_constant_override("margin_" + side,32)
	margin.add_theme_constant_override("margin_top",20)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / DESTRUCTIBLE MATTER"
	title.add_theme_font_size_override("font_size",26)
	title.add_theme_color_override("font_color",Color("#86e2ca"))
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "DRAFT / HOLD   Coherent material • native chemistry • continuing fragments   |   F2 returns to launcher"
	column.add_child(subtitle)
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation",12)
	column.add_child(settings)
	_preset_picker = OptionButton.new()
	for label: String in PRESETS:
		_preset_picker.add_item(label)
	_preset_picker.item_selected.connect(func(index: int) -> void:
		_preset = index
		_population_picker.disabled = index != 0)
	settings.add_child(_preset_picker)
	_population_picker = _selector(settings,"Spawn population",POPULATIONS,3,func(index: int) -> void: _population = POPULATIONS[index])
	_worker_picker = _selector(settings,"Native workers",WORKERS,0,func(index: int) -> void: _workers = WORKERS[index])
	_segment_picker = _selector(settings,"Segments",SEGMENTS,2,func(index: int) -> void: _segments = SEGMENTS[index])
	_button(settings,"New world",_replace_world)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",10)
	column.add_child(controls)
	_pause_button = _button(controls,"Pause",_toggle_pause)
	_button(controls,"Single interval",_single_interval)
	_button(controls,"Split selected",_split_selected)
	_button(controls,"Upward pulse",_pulse_selected)
	_button(controls,"Acid",func() -> void: _reagent(12))
	_button(controls,"Lava",func() -> void: _reagent(8))
	_button(controls,"Return material to terrain",_reabsorb_selected)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation",12)
	column.add_child(navigation)
	_button(navigation,"Physics Workshop",func() -> void: _leave_scene("res://rapier_synthesis.tscn"))
	_button(navigation,"Destruction Workshop (Experimental)",func() -> void: _leave_scene("res://object_shard_m5_destruction.tscn"))
	_button(navigation,"Launcher",func() -> void: get_node("/root/FeatureNavigation").return_to_launcher())
	var timing := CheckButton.new()
	timing.text = "Timing diagnostics"
	timing.toggled.connect(func(enabled: bool) -> void: _diagnostics_enabled = enabled)
	navigation.add_child(timing)
	_status = Label.new()
	column.add_child(_status)
	_notice = Label.new()
	_notice.add_theme_color_override("font_color",Color("#e6cf89"))
	column.add_child(_notice)
	_detail_panel = VBoxContainer.new()
	layer.add_child(_detail_panel)
	var heading := Label.new()
	heading.text = "SELECTED MATERIAL"
	heading.add_theme_font_size_override("font_size",21)
	heading.add_theme_color_override("font_color",Color("#86e2ca"))
	_detail_panel.add_child(heading)
	_magnifier = TextureRect.new()
	_magnifier.custom_minimum_size = Vector2(280,120)
	_magnifier.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_magnifier.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_magnifier.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_panel.add_child(_magnifier)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_size_override("font_size",17)
	_detail_panel.add_child(_detail)


func _button(parent: Control, label: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = label
	result.pressed.connect(action)
	parent.add_child(result)
	return result


func _selector(parent: Control, label: String, values: Array[int], selected: int, action: Callable) -> OptionButton:
	var heading := Label.new()
	heading.text = label
	parent.add_child(heading)
	var choice := OptionButton.new()
	for value: int in values:
		choice.add_item(str(value))
	choice.select(selected)
	choice.item_selected.connect(action)
	parent.add_child(choice)
	return choice


func _layout() -> void:
	var size: Vector2 = get_viewport_rect().size
	_scale = maxf(1.0,minf((size.y - 300.0) / float(_extent.y),(size.x - 440.0) / float(_extent.x)))
	_origin = Vector2(36,264)
	_world_sprite.position = _origin
	_world_sprite.scale = Vector2.ONE * _scale
	_detail_panel.position = Vector2(_origin.x + float(_extent.x) * _scale + 32,_origin.y)
	_detail_panel.size = Vector2(maxf(300.0,size.x - _detail_panel.position.x - 36),650)
	_present()


func _replace_world() -> void:
	if not _retire_world():
		return
	# Reflect programmatic replacements as well as ordinary control changes.
	# Authored population stays distinct from a later fragment roster.
	_preset_picker.select(_preset)
	_population_picker.select(POPULATIONS.find(_population))
	_population_picker.disabled = _preset != 0
	_worker_picker.select(WORKERS.find(_workers))
	_segment_picker.select(SEGMENTS.find(_segments))
	_pause_button.text = "Resume" if _paused else "Pause"
	_stopped = false
	_clock = 0.0
	_intervals = 0
	_last_interval_observation.clear()
	_terminal_interval_failure.clear()
	_selected = 0
	_replacements += 1
	_active_workers = _workers
	_active_preset = _preset
	_extent = Vector2i(256,256) if _preset == 0 else Vector2i(128,128)
	_viewport = SubViewport.new()
	_viewport.world_2d = World2D.new()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	PhysicsServer2D.space_set_active(_viewport.world_2d.space,false)
	_host = Node2D.new()
	_viewport.add_child(_host)
	_world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not _world.diagnostic_reset({"extent":_extent,"workbench":true,"workers":_workers}):
		_stop("Native World could not be created.")
		return
	_world.set_simulation_window_enabled(false)
	var floor_y: int = 218 if _preset == 0 else 100
	if (not _world.diagnostic_fill_rect(Vector2i(0,floor_y),Vector2i(_extent.x,4),1)
		or not _world.simulation_tick()):
		_stop("Native terrain did not reach its initial completed boundary.")
		return
	_owner = MaterialOwner.new()
	var admission: Dictionary = _owner.initialize_material_owner(_host,_world,
		Rect2i(Vector2i.ZERO,_extent),156.0 if _preset == 0 else 0.0)
	if not admission.get("accepted",false):
		_stop("Material owner refused admission: " + str(admission.get("reason","unknown")))
		return
	if _preset == 0:
		for index: int in range(_population):
			var origin := Vector2i(25 + (index % 4) * 55,30 + (index / 4) * 48)
			_author_wood(origin,Vector2i(15,6))
		_notice.text = "Click a body to select it. Split it, lift it, then return settled material to terrain. New world applies population and worker settings."
	else:
		# A complete native chamber catches a reagent that legitimately moves
		# through a diagonal opened by corrosion or changing contact raster.
		# Its walls are boundary-rooted terrain, never another free body.
		for x: int in range(66):
			_wall(Vector2i(x,29))
			_wall(Vector2i(x,33))
		for y: int in range(30,33):
			_wall(Vector2i(57,y))
			_wall(Vector2i(65,y))
		_author_wood(Vector2i(59 if _preset == 1 else 60,31),Vector2i(5 if _preset == 1 else 3,1))
		_notice.text = "Chemistry chamber: gravity is off to isolate native contact. Add Acid repeatedly, or Lava, and watch actual material changes and fragments."
	var synced: Dictionary = _owner.synchronize_population()
	if not synced.get("accepted",false):
		_stop("Native material admission paused: " + str(synced.get("reason","unknown")))
	_layout()


func _author_wood(origin: Vector2i, size: Vector2i) -> void:
	for y: int in range(size.y):
		for x: int in range(size.x):
			var written: Dictionary = _world.object_shard_edit_cell(origin + Vector2i(x,y),7,71,0,900)
			if not written.get("ok",false):
				_stop("Native Wood construction refused.")
				return


func _retire_world() -> bool:
	if _owner != null:
		_owner.shutdown()
		# UI actions and scene transitions run outside solver query callbacks.
		# The adapter itself retains World2D and its bodies if retirement is
		# requested from inside a query; never discard that custody here.
		if _owner._material_retirement_pending:
			_stop("Material retirement is waiting for the current mechanical segment.")
			return false
	_owner = null
	_world = null
	_host = null
	if is_instance_valid(_viewport):
		_viewport.free()
	_viewport = null
	for sprite: Sprite2D in _sprites.values():
		sprite.free()
	_sprites.clear()
	_frame.clear()
	_last_published_physics_step = -1
	if is_instance_valid(_world_sprite):
		_world_sprite.texture = null
	return true


func cancel_playable_session_recovery() -> void:
	_retire_world()


func _exit_tree() -> void:
	_retire_world()


func _leave_scene(path: String) -> void:
	if _retire_world():
		get_tree().change_scene_to_file(path)


func _toggle_pause() -> void:
	_paused = not _paused
	_clock = 0.0
	_pause_button.text = "Resume" if _paused else "Pause"


func _single_interval() -> void:
	_paused = true
	_pause_button.text = "Resume"
	_step()
	_present()


func _stop(message: String) -> void:
	_stopped = true
	_paused = true
	_failures.append(message)
	if is_instance_valid(_notice):
		_notice.text = message + " Create a new world to continue."


func _interval_refusal_detail(result: Dictionary) -> String:
	var controller: Dictionary = result.get("status",result)
	var native_receipt: Dictionary = controller.get("last_native_receipt",{})
	var rejected: Dictionary = native_receipt.get("native_result",{})
	var diagnostic: Dictionary = rejected.get("motion_diagnostic",{})
	var predicate: String = str(diagnostic.get("predicate",""))
	var description: String = ""
	match predicate:
		"claim_already_penetrated": description = "native debris already intersects owned geometry"
		"contact_quantization_adds_energy": description = "the representable contact impulse would add energy"
		"contact_chain_destination_unavailable": description = "the debris contact chain has no qualified destination"
		"simultaneous_contact_requires_coupled_response": description = "simultaneous body contacts need an unqualified coupled response"
		"contact_velocity_capacity": description = "the contact exceeds the retained native velocity limit"
	if not description.is_empty():
		return description+" ["+predicate+"]"
	return predicate if not predicate.is_empty() and predicate!="none" else str(result.get("reason","unknown"))


func _step(commands: Array[Dictionary] = []) -> bool:
	if _stopped or _owner == null:
		return false
	var occupancy_before: int = 0
	if _diagnostics_enabled:
		occupancy_before = int(_owner.material_snapshot().metrics.occupancy_ns)
	var started: int = Time.get_ticks_usec() if _diagnostics_enabled else 0
	var native_tick_before: int = _world.get_tick_index()
	var physics_step_before: int = _owner._manual_step_count
	var result: Dictionary = _owner.run_material_interval(_segments,commands)
	# Partial failures retain the mechanical controller's actual time receipt
	# inside status; a missing top-level value must not report zero progress.
	var interval_status: Dictionary = result.get("status",result)
	_last_interval_observation = {"accepted":bool(result.get("accepted",false)),
		"native_tick_before":native_tick_before,"native_tick_after":_world.get_tick_index(),
		"physics_step_before":physics_step_before,"physics_step_after":_owner._manual_step_count,
		"segments_requested":_segments,"consumed_delta":interval_status.get("consumed_delta",0.0),
		"native_consumed_delta":interval_status.get("native_consumed_delta",0.0),
		"reason":result.get("reason","")}
	if _diagnostics_enabled:
		_last_interval_usec = Time.get_ticks_usec() - started
		_last_occupancy_usec = float(int(_owner.material_snapshot().metrics.occupancy_ns) - occupancy_before) / 1000.0
	if not result.get("accepted",false):
		# Preserve the first failed boundary before a reset or later inspection.
		# The complete receipt is retained only on failure, avoiding full custody
		# copies during ordinary successful gameplay.
		if _terminal_interval_failure.is_empty():
			_terminal_interval_failure = _last_interval_observation.duplicate(true)
			_terminal_interval_failure["last_published_native_tick"] = _frame.get("tick",-1)
			_terminal_interval_failure["last_published_physics_step"] = _last_published_physics_step
			_terminal_interval_failure["refusal_detail"] = _interval_refusal_detail(result)
			_terminal_interval_failure["receipt"] = result.duplicate(true)
			_terminal_interval_failure["commands"] = commands.duplicate(true)
			_terminal_interval_failure["material_owner"] = _owner.material_diagnostics()
			print("OBJECT_SHARD_TERMINAL_INTERVAL ",JSON.stringify(_terminal_interval_failure))
		_stop("Mechanical continuation held: %s. Native tick %d; physical step %d. View: last accepted tick %d / step %d. Export diagnostics retains the failed interval." % [
			_interval_refusal_detail(result),_world.get_tick_index(),_owner._manual_step_count,
			int(_frame.get("tick",-1)),_last_published_physics_step])
		return false
	_intervals += 1
	return true


func _process(delta: float) -> void:
	if _smoke and not _smoke_capture_pending:
		_smoke_update()
	elif not _paused and not _stopped:
		_clock = minf(0.25,_clock + delta)
		var budget: int = 4
		while _clock >= 1.0 / 60.0 and budget > 0:
			_clock -= 1.0 / 60.0
			budget -= 1
			if not _step():
				break
	_presentation_clock += delta
	if _presentation_clock >= 0.05:
		_presentation_clock = 0.0
		_present()


func _selected_shard(published: Dictionary = {}) -> Dictionary:
	if _owner == null:
		return {}
	var snapshot: Dictionary = _owner.material_snapshot() if published.is_empty() else published
	for shard: Dictionary in snapshot.get("shards",[]):
		if shard.has_body and int(shard.structural) > 0 and int(shard.id) == _selected:
			return shard
	for shard: Dictionary in snapshot.get("shards",[]):
		if shard.has_body and int(shard.structural) > 0:
			_selected = int(shard.id)
			return shard
	_selected = 0
	return {}


func _split_selected() -> void:
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		_notice.text = "Select an existing body first. Population zero has no material body to split."
		return
	var id: int = int(shard.id)
	var width: int = int(shard.width)
	var cut: int = width / 2
	var erased: int = 0
	for y: int in range(int(shard.height)):
		var fresh: Dictionary = _selected_shard()
		var cell: int = y * width + cut
		if fresh.is_empty() or int(fresh.id) != id or cell >= fresh.roles.size() or fresh.roles[cell] != 1:
			continue
		var action: Dictionary = _owner.request_material_action(id,cell,"erase")
		if not action.get("ok",false):
			_notice.text = "Cut refused: " + str(action.get("outcome","unknown"))
			return
		erased += 1
		var installed: Dictionary = _owner.synchronize_population(false)
		if not installed.get("accepted",false):
			_stop("Cut geometry is awaiting admission.")
			return
	var admitted: Dictionary = _owner.synchronize_population()
	if not admitted.get("accepted",false):
		_stop("Separated material is awaiting admission.")
	else:
		_notice.text = "Removed %d witnessed cells. Remaining material continues as %d mechanical bodies." % [erased,_owner.roster_status().body_ids.size()]
	_present()


func _pulse_selected() -> void:
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		return
	var commands: Array[Dictionary] = [{"kind":"impulse","body_id":int(shard.id),
		"impulse":Vector2(0.0,-18.0 * float(shard.mass)),"torque":0.0}]
	_step(commands)
	_notice.text = "Upward impulse delivered through the mechanical owner. Sleeping material wakes and continues with native contact."
	_present()


func _first_structural_cell(shard: Dictionary) -> int:
	for cell: int in range(shard.roles.size()):
		if shard.roles[cell] == 1:
			return cell
	return -1


func _wall(point: Vector2i) -> bool:
	return _world.object_shard_edit_cell(point,1,0,0,200).get("ok",false)


func _reagent(material: int) -> void:
	if _active_preset == 0:
		_notice.text = "Choose the Acid or Lava chamber and create a new world for a contained native chemistry experiment."
		return
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		_notice.text = "This chamber has no coherent Wood remaining. Create a new world to repeat the sequence."
		return
	var first: bool = _wood_count(_owner.material_snapshot()) == (5 if _active_preset == 1 else 3)
	var cell: int = _first_structural_cell(shard)
	if cell < 0:
		_notice.text = "This material has retired from the mechanical population. Select a continuing fragment."
		return
	if first:
		cell += 2 if _active_preset == 1 else 1
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	var target := Vector2i((pose * (Vector2(cell % int(shard.width),cell / int(shard.width)) + Vector2(0.5,0.5))).floor())
	var source: Vector2i = target + Vector2i(0,1 if first else -1)
	var closed_y: int = source.y + (1 if first else -1)
	var authored: bool = _wall(source + Vector2i(-1,0)) and _wall(source + Vector2i(1,0))
	for x: int in range(source.x + 2):
		authored = _wall(Vector2i(x,closed_y)) and authored
	for dx: int in [-1,1]:
		var diagonal: Vector2i = target + Vector2i(dx,0)
		if _world.rigid_body_id_at(diagonal.x,diagonal.y) == 0:
			authored = _wall(diagonal) and authored
	var synchronized: Dictionary = _owner.synchronize_population(false)
	var delivered: Dictionary = _world.object_shard_edit_cell(source,material,24 if material == 12 else 0,0,200 if material == 12 else 1200)
	if not authored or not synchronized.get("accepted",false) or not delivered.get("ok",false):
		_notice.text = "Reagent placement refused at the current native material boundary."
		return
	_notice.text = ("Acid" if material == 12 else "Lava") + " added to a boundary-rooted native chamber. Resume or single-step to observe the actual reaction."
	_present()


func _reabsorb_selected() -> void:
	var shard: Dictionary = _selected_shard()
	if shard.is_empty():
		return
	var action: Dictionary = _owner.request_material_action(int(shard.id),_first_structural_cell(shard),"reabsorb")
	if not action.get("ok",false):
		_notice.text = "Return requires slow, grid-aligned material and empty resident terrain destinations. Current result: " + str(action.get("outcome","refused"))
		return
	var returned: Dictionary = _owner.synchronize_population(false)
	if not returned.get("accepted",false):
		_stop("Material return has committed progress and needs completion: " + str(returned.get("reason","unknown")))
	else:
		_notice.text = "Material returned exactly once to native terrain after physical freeze, World transfer, and body retirement."
	_present()


func _wood_count(frame: Dictionary) -> int:
	if frame.is_empty():
		return 0
	var total: int = frame.world_material_counts[7]
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material == 7:
					total += 1
	return total


func _present() -> void:
	if _owner == null or _stopped:
		return
	_frame = _owner.material_snapshot(true)
	if not _frame.get("ok",false):
		return
	_last_published_physics_step = _owner._manual_step_count
	var pixels: PackedByteArray = _frame.world_rgba
	var image := Image.create_from_data(_extent.x,_extent.y,false,Image.FORMAT_RGBA8,pixels)
	if _world_sprite.texture == null or _world_sprite.texture.get_size() != Vector2(_extent):
		_world_sprite.texture = ImageTexture.create_from_image(image)
	else:
		(_world_sprite.texture as ImageTexture).update(image)
	var present: Dictionary = {}
	var sleeping: int = 0
	for shard: Dictionary in _frame.shards:
		if not shard.has_body:
			continue
		var id: int = int(shard.id)
		present[id] = true
		if not _sprites.has(id):
			var added := Sprite2D.new()
			added.centered = false
			added.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(added)
			_sprites[id] = added
		var sprite: Sprite2D = _sprites[id]
		if int(sprite.get_meta("material_revision",-1)) != int(shard.material_revision):
			var material_image := Image.create_from_data(int(shard.width),int(shard.height),false,Image.FORMAT_RGBA8,shard.rgba)
			if sprite.texture == null or sprite.texture.get_size() != Vector2(int(shard.width),int(shard.height)):
				sprite.texture = ImageTexture.create_from_image(material_image)
			else:
				(sprite.texture as ImageTexture).update(material_image)
			sprite.set_meta("material_revision",int(shard.material_revision))
		sprite.position = _origin + Vector2(float(shard.position_x),float(shard.position_y)) * _scale
		sprite.rotation = float(shard.rotation)
		sprite.scale = Vector2.ONE * _scale
		sleeping += 1 if shard.sleeping else 0
	for old: Variant in _sprites.keys():
		if not present.has(old):
			_sprites[old].free()
			_sprites.erase(old)
	var selected: Dictionary = _selected_shard(_frame)
	if selected.is_empty():
		_magnifier.texture = null
		_detail.text = "No mechanical body. Native terrain and the empty mechanical population continue through the same authoritative intervals."
	else:
		_magnifier.texture = _sprites[int(selected.id)].texture
		_detail.text = "Body %d  •  %s\n\n%d coherent cells\nMass %.3f   Inertia %.3f\nCentre of mass (%.2f, %.2f)\n\nPosition (%.2f, %.2f)\nVelocity (%.2f, %.2f)\nAngular velocity %.3f\n\nGeometry %d / installed %d\nMaterial revision %d\n\nClick a body in the world to inspect it. Space pauses; period advances one native interval." % [int(selected.id),"sleeping" if selected.sleeping else "active",int(selected.structural),float(selected.mass),float(selected.inertia),float(selected.com_x),float(selected.com_y),float(selected.position_x),float(selected.position_y),float(selected.vx),float(selected.vy),float(selected.angular_velocity),int(selected.geometry_revision),int(selected.applied_physics_revision),int(selected.material_revision)]
	_status.text = "Native tick %d    Mechanical intervals %d    Segments / interval %d    Bodies %d active / %d sleeping    Wood %d    Native workers %d" % [int(_frame.tick),_intervals,_segments,present.size() - sleeping,sleeping,_wood_count(_frame),_active_workers]
	if _diagnostics_enabled:
		_status.text += "    Last interval %.2f ms / occupancy %.2f ms / last solver segment %.2f ms" % [float(_last_interval_usec) / 1000.0,_last_occupancy_usec / 1000.0,_owner.last_step_time_ms()]
	_overlay.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,get_viewport_rect().size),Color("#0d151b"))
	draw_rect(Rect2(_origin - Vector2.ONE * 2,Vector2(_extent) * _scale + Vector2.ONE * 4),Color("#29434b"),false,2)


func _draw_selection() -> void:
	if _sprites.has(_selected):
		var sprite: Sprite2D = _sprites[_selected]
		var corners := PackedVector2Array()
		var size: Vector2 = sprite.texture.get_size()
		for point: Vector2 in [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y),Vector2.ZERO]:
			corners.append(sprite.transform * point)
		_overlay.draw_polyline(corners,Color("#86e2ca"),1.5)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_toggle_pause()
		elif event.keycode == KEY_PERIOD:
			_single_interval()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id: Variant in _sprites:
			var sprite: Sprite2D = _sprites[id]
			if Rect2(Vector2.ZERO,sprite.texture.get_size()).has_point(sprite.transform.affine_inverse() * event.position):
				_selected = int(id)
				_present()
				break


func _run_smoke() -> void:
	_smoke = true
	_paused = true
	_preset = 0
	_population = 12
	_workers = 1
	_segments = 4
	_smoke_stage = 0
	_smoke_stage_steps = 0
	_replace_world()


func _smoke_check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)


func _request_smoke_capture(label: String) -> bool:
	if OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE").is_empty() or DisplayServer.get_name() == "headless":
		return false
	_smoke_capture_pending = true
	_capture_smoke.call_deferred(label)
	return true


func _capture_smoke(label: String) -> void:
	_present()
	await RenderingServer.frame_post_draw
	var directory: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("object-shard-%s.png" % label)
	var rendered: Image = get_tree().root.get_texture().get_image()
	var saved: bool = rendered != null and rendered.save_png(path) == OK
	_smoke_check(saved,"actual rendered material capture: " + label)
	_smoke_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width() if rendered != null else 0,
		"height":rendered.get_height() if rendered != null else 0})
	_smoke_capture_pending = false


func _smoke_update() -> void:
	if _smoke_stage < 0:
		return
	if _stopped or _smoke_total > 2400:
		_smoke_check(false,"ordinary workshop continuation completed within its finite budget")
		_finish_smoke()
		return
	if _smoke_stage == 30:
		_preset = 0
		_population = 0
		_workers = 6
		_segments = 16
		_replace_world()
		_smoke_stage = 4
		_smoke_stage_steps = 0
	for step: int in range(8):
		if not _step():
			return
		_smoke_total += 1
		_smoke_stage_steps += 1
		var frame: Dictionary = _owner.material_snapshot()
		if _smoke_stage == 0 and _smoke_stage_steps == 180:
			_smoke_check(_owner.roster_status().body_ids.size() == 12,"ordinary native population admitted")
			_split_selected()
			_smoke_check(_owner.roster_status().body_ids.size() == 13,"ordinary cut admits continuing fragment")
			_pulse_selected()
			_smoke_records.append({"case":"fall_contact_split_wake","bodies":_owner.roster_status().body_ids.size(),"native_tick":frame.tick})
			_smoke_stage = 1
			_smoke_stage_steps = 0
			if _request_smoke_capture("fall-contact-fragments"):
				return
		elif _smoke_stage == 1 and _smoke_stage_steps == 24:
			_preset = 1
			_replace_world()
			_reagent(12)
			_smoke_wood_target = 4
			_smoke_stage = 2
			_smoke_stage_steps = 0
		elif _smoke_stage == 2 and _wood_count(frame) == _smoke_wood_target:
			if _smoke_wood_target == 4:
				_smoke_check(_owner.roster_status().body_ids.size() == 2,"actual Acid creates two mechanical fragments")
			if _smoke_wood_target > 0:
				_smoke_wood_target -= 1
				_reagent(12)
				if _smoke_wood_target == 3 and _request_smoke_capture("actual-acid-fragments"):
					return
			else:
				_smoke_check(int(frame.accounting.destroyed[7]) == 5 and int(frame.accounting.authored_destroyed[7]) == 0,
					"repeated actual Acid consumes fragments without synthetic erasure")
				_smoke_records.append({"case":"repeated_acid","destroyed_wood":frame.accounting.destroyed[7],"native_tick":frame.tick})
				_preset = 2
				_replace_world()
				_reagent(8)
				_smoke_stage = 3
				_smoke_stage_steps = 0
		elif _smoke_stage == 3 and int(frame.accounting.external_ignitions) > 0:
			_smoke_records.append({"case":"actual_lava_ignition","external_ignitions":frame.accounting.external_ignitions,"native_tick":frame.tick})
			if _request_smoke_capture("actual-lava-ignition"):
				_smoke_stage = 30
				return
			_preset = 0
			_population = 0
			_workers = 6
			_segments = 16
			_replace_world()
			_smoke_stage = 4
			_smoke_stage_steps = 0
		elif _smoke_stage == 4 and _smoke_stage_steps == 20:
			_smoke_check(_owner.roster_status().body_ids.is_empty(),"ordinary zero-body population continues")
			_smoke_records.append({"case":"empty_population","native_workers":6,"segments":16,"intervals":20})
			_finish_smoke()
			return
		if _smoke_stage_steps > 1024:
			_smoke_check(false,"actual chemistry reached its expected bounded continuation")
			_finish_smoke()
			return


func _finish_smoke() -> void:
	_smoke_stage = -1
	_paused = true
	var witness := ExitWitness.new()
	witness.previous_scene = weakref(self)
	witness.previous_world = weakref(_world)
	witness.space_id = _viewport.world_2d.space.get_id()
	witness.report = {"failures":_failures.duplicate(),"cases":_smoke_records.duplicate(true),
		"captures":_smoke_captures.duplicate(true),"display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"completed_intervals":_smoke_total,"world_replacements":_replacements,
		"engine":Engine.get_version_info().string,"platform":OS.get_name()}
	get_tree().root.add_child(witness)
	get_node("/root/FeatureNavigation").return_to_launcher()
