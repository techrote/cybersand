class_name CyberPixelTanksRuntime
extends Node
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const ArticulatedVehicle = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Objects = preload("res://scripts/pixeltanks/pixeltanks_objects.gd")
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Bridge = preload("res://scripts/pixeltanks/pixeltanks_physics_bridge.gd")
const DT: float = 1.0/60.0
const HISTORY_LIMIT: int = 600
const RECTANGLE_CAP: int = 32768

class PartOwner extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array
	func bodies() -> Array[RigidBody2D]:
		return [body]
	func collision_rects(_index: int) -> Array:
		return rectangles

var world: Object
var vehicle: Node2D
var equipment: Node2D
var objects: Node2D
var terrain: RefCounted
var bridge: RefCounted
var viewport: SubViewport
var config: Dictionary = {}
var environment: Dictionary = {}
var tick: int = 0
var paused: bool = true
var failed: bool = false
var last_error: String = ""
var history: Array[Dictionary] = []
var view := Rect2i(0,0,512,288)
var _terrain_sprite: Sprite2D
var _camera: Camera2D
var _texture: ImageTexture
var _terrain_revision: int = -1
var _render_revision: int = -1
var _render_view := Rect2i()
var _snapshot_serial: int = 0
var _bodies: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _last_step_usec: int = 0
var _last_material_usec: int = 0
var _last_collider_usec: int = 0
var _last_render_usec: int = 0
var _run_started_usec: int = 0
var _run_steps: int = 0
var _topology_dirty: bool = false
var _adopted_container: Node

func configure(value: Dictionary) -> bool:
	if not is_inside_tree(): return _refuse("Workshop needs a scene owner.")
	var extent: Variant = value.get("extent",Vector2i(1024,512))
	var model: String = str(value.get("vehicle","scout"))
	var architecture: String = str(value.get("architecture","sampled"))
	var env_id: String = str(value.get("environment","suspension"))
	if not extent is Vector2i or not Worlds.valid_extent(extent): return _refuse("Unsupported canvas.")
	var definition: Dictionary = Definitions.entry(model,architecture)
	if value.get("definition") is Dictionary: definition = value.definition.duplicate(true)
	var problem: String = Definitions.validate(definition)
	if not problem.is_empty(): return _refuse(problem)
	var layout: Dictionary = Worlds.definition(env_id,extent)
	if layout.is_empty(): return _refuse("Unknown environment.")
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		return _refuse("Matching native and Rapier runtimes are required.")
	var next_world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not next_world.has_method("mechanical_terrain_command"): return _refuse("This runtime predates PixelTanks.")
	if not next_world.diagnostic_reset({"extent":extent,"mechanical_world":true,
			"workers":clampi(int(value.get("workers",1)),1,8),"telemetry":false,
			"workbench":true,"wave_flow":false}):
		return _refuse("Native canvas admission refused: "+str(next_world.get_last_tick_error()))
	next_world.set_simulation_window_enabled(false)
	next_world.set_cadence_lod_enabled(false)
	if not Worlds.build(next_world,layout): return _refuse("Environment construction refused.")
	var next_viewport := SubViewport.new()
	next_viewport.name = "PixelTanksWorld"
	next_viewport.world_2d = World2D.new()
	next_viewport.size = Vector2i(960,540)
	next_viewport.disable_3d = true
	next_viewport.transparent_bg = false
	next_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(next_viewport)
	var next_vehicle: Node2D = ArticulatedVehicle.new() if int(definition.get("section_count",1))==2 else Vehicle.new()
	next_viewport.add_child(next_vehicle)
	if next_vehicle.configure(definition,layout.spawn,next_viewport.world_2d.space) != OK:
		next_viewport.free()
		return _refuse("Vehicle construction refused.")
	var next_equipment: Node2D = Equipment.new()
	next_viewport.add_child(next_equipment)
	if next_equipment.configure(next_vehicle.chassis_body(),definition.equipment,next_viewport.world_2d.space,1) != OK:
		next_vehicle.shutdown()
		next_viewport.free()
		return _refuse("Equipment construction refused.")
	close()
	world = next_world
	viewport = next_viewport
	vehicle = next_vehicle
	equipment = next_equipment
	objects = Objects.new()
	viewport.add_child(objects)
	objects.configure(float(definition.gravity))
	terrain = Terrain.new()
	terrain.configure(world,extent)
	config = value.duplicate(true)
	config.merge({"extent":extent,"vehicle":model,"architecture":architecture,
		"environment":env_id,"definition":definition},true)
	environment = layout
	tick = 0
	_snapshot_serial = 0
	_terrain_revision = -1
	_render_revision = -1
	history.clear()
	paused = true
	failed = false
	last_error = ""
	_run_started_usec = Time.get_ticks_usec()
	_run_steps = 0
	if vehicle.has_signal("topology_changed"):
		vehicle.topology_changed.connect(func() -> void: _topology_dirty = true)
	if not _rebuild_body_map(): return false
	_terrain_sprite = Sprite2D.new()
	_terrain_sprite.centered = false
	_terrain_sprite.z_index = -100
	_terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(_terrain_sprite)
	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = false
	viewport.add_child(_camera)
	_camera.make_current()
	set_view(Rect2i(Vector2i(layout.spawn)-Vector2i(160,144),Vector2i(512,288)))
	if not _sync_terrain(): return false
	refresh_render(true)
	return true

func _rebuild_body_map() -> bool:
	if bridge != null: bridge.shutdown()
	_bodies = vehicle.bodies()
	_bodies.append_array(equipment.bodies())
	if is_instance_valid(objects): _bodies.append_array(objects.bodies())
	_sizes = vehicle.body_sizes()
	_sizes.append_array(equipment.body_sizes())
	if is_instance_valid(objects): _sizes.append_array(objects.body_sizes())
	var own_bodies: Array[RigidBody2D] = vehicle.assembly_bodies()
	own_bodies.append_array(equipment.bodies())
	equipment.exclude_assembly_bodies(own_bodies)
	var assembly_equipment: Array[RigidBody2D] = equipment.bodies()
	assembly_equipment.append_array(equipment.attached_payload_bodies())
	vehicle.register_equipment_bodies(assembly_equipment)
	bridge = Bridge.new()
	if bridge.initialize(viewport.world_2d.space,_bodies,_sizes) != OK:
		_fail("Rapier body admission refused.")
		return false
	var owners: Array = []
	var owner_definitions: Array = []
	var chassis_parts: int = vehicle.bodies().size()
	var machinery_parts: int = chassis_parts+equipment.bodies().size()
	for i: int in range(_bodies.size()):
		var part := PartOwner.new()
		part.body = _bodies[i]
		if i<chassis_parts: part.rectangles = vehicle.collision_rects(i)
		elif i<machinery_parts: part.rectangles = equipment.collision_rects(i-chassis_parts)
		else: part.rectangles = objects.collision_rects(i-machinery_parts)
		owners.append(part)
		owner_definitions.append({"instance_id":i+1,"workbench_options":{"budget":20.0,"response":"LA-SELECTIVE"}})
	if bridge.configure_instances(owner_definitions,owners,1) != OK:
		_fail("Cellular body ownership admission refused.")
		return false
	if not world.mechanical_refresh_coupling():
		_fail("Mechanical occupancy reconstruction refused.")
		return false
	_topology_dirty = false
	_terrain_revision = -1
	_snapshot_serial = 0
	return true

func _refuse(reason: String) -> bool:
	last_error = reason
	return false

func active() -> bool:
	return world != null and is_instance_valid(vehicle) and bridge != null

func clear_actions() -> void:
	if is_instance_valid(vehicle): vehicle.clear_actions()
	if is_instance_valid(equipment): equipment.clear_actions()

func set_paused(value: bool) -> void:
	clear_actions()
	paused = value

func _fail(reason: String) -> void:
	last_error = reason
	failed = true
	paused = true
	clear_actions()

func step(input: Dictionary = {}, manual: bool = false) -> Dictionary:
	if not active() or failed or (paused and not manual): return observation()
	var started: int = Time.get_ticks_usec()
	var assembly_equipment: Array[RigidBody2D] = equipment.bodies()
	assembly_equipment.append_array(equipment.attached_payload_bodies())
	vehicle.register_equipment_bodies(assembly_equipment)
	vehicle.advance(input,DT,Callable(terrain,"probe"))
	equipment.advance(input,DT)
	assembly_equipment = equipment.bodies()
	assembly_equipment.append_array(equipment.attached_payload_bodies())
	vehicle.register_equipment_bodies(assembly_equipment)
	if _topology_dirty and not _rebuild_body_map(): return observation()
	var drives: Array[bool] = []
	drives.resize(_bodies.size())
	drives.fill(absf(float(input.get("drive",0.0))) > 0.001 or bool(input.get("tool",false)))
	var preview: Dictionary = bridge.preview_sample(drives)
	if preview.is_empty() or not world.mechanical_prepare_occupancy(preview.states,preview.geometry,
			preview.bodies,preview.session,preview.epoch):
		_fail("Native mechanical occupancy refused.")
		return observation()
	var material_start: int = Time.get_ticks_usec()
	for receipt: Dictionary in terrain.apply_requests(equipment.material_requests()):
		equipment.accept_material_receipt(receipt)
	var vehicle_before: Dictionary = vehicle.refresh_observation()
	var contacts: Array = vehicle.wheel_contacts()
	terrain.apply_track_contacts(contacts,float(input.get("drive",0.0)),
		float(vehicle_before.get("effective_gravity_multiplier",1.0)))
	_last_material_usec = Time.get_ticks_usec()-material_start
	# Cargo receipts change mass, inertia and velocity before final sampling.
	var sample: Dictionary = bridge.pack_sample(drives)
	if sample.is_empty() or not world.prepare_workbench_coupling(sample.states,sample.geometry,
			sample.bodies,sample.session,sample.epoch,true):
		_fail("Native mechanical sample refused.")
		return observation()
	if not bool(world.simulation_tick()):
		_fail("Native tick failed: "+str(world.get_last_tick_error()))
		return observation()
	_snapshot_serial += 1
	bridge.apply_packet(_snapshot_serial,world.workbench_coupling_results())
	if not bool(bridge.last_application.get("accepted",false)):
		_fail("Cellular response refused: "+str(bridge.last_application.get("refusal","unknown")))
		return observation()
	for result: Dictionary in bridge.last_application.get("bodies",[]):
		if result.has("refusal"):
			_fail("Synchronous body response refused: "+str(result.refusal))
			return observation()
	if not _sync_terrain(): return observation()
	bridge.step()
	vehicle.complete_step()
	if is_instance_valid(objects): objects.refresh()
	tick += 1
	_run_steps += 1
	for body: RigidBody2D in _bodies:
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		if not pose.is_finite() or not velocity.is_finite():
			_fail("Non-finite mechanical state.")
			break
	var equipment_view: Dictionary = equipment.refresh_observation()
	if not str(equipment_view.get("fault","")).is_empty(): _fail(str(equipment_view.fault))
	_last_step_usec = Time.get_ticks_usec()-started
	var state: Dictionary = observation()
	history.append({"tick":tick,"position":state.position,"velocity":state.velocity,
		"step_ms":_last_step_usec/1000.0,"native_ms":state.native_ms,
		"physics_ms":state.physics_ms,"contacts":state.vehicle.get("contact_count",0),
		"slip":state.vehicle.get("slip_ratio",0.0),
		"winch":state.equipment.get("tether",{}).get("tension",0.0)})
	if history.size() > HISTORY_LIMIT: history.pop_front()
	vehicle.queue_redraw()
	equipment.queue_redraw()
	return state

func _sync_terrain() -> bool:
	var started: int = Time.get_ticks_usec()
	var revision: int = int(world.get_hard_surface_revision())
	if revision != _terrain_revision:
		var chunks: PackedInt32Array = world.get_hard_surface_chunk_rectangles()
		if not bridge.queue_hard_surface_chunk_snapshot(chunks):
			_fail("Hard-surface chunk packet refused.")
			return false
		# Complete changed chunks before stepping. Unchanged attached shapes
		# survive the existing incremental extractor and bridge replacement.
		bridge.process_hard_surface_collider_budget(4096,0)
		if bridge.pending_hard_surface_chunks() != 0 or bridge.hard_surface_shape_count() > RECTANGLE_CAP:
			_fail("Terrain collider capacity reached.")
			return false
		_terrain_revision = revision
	_last_collider_usec = Time.get_ticks_usec()-started
	return true

func observation() -> Dictionary:
	var vehicle_view: Dictionary = vehicle.refresh_observation() if is_instance_valid(vehicle) else {}
	var equipment_view: Dictionary = equipment.refresh_observation() if is_instance_valid(equipment) else {}
	var position: Vector2 = vehicle_view.get("position",Vector2.ZERO)
	var velocity: Vector2 = vehicle_view.get("velocity",Vector2.ZERO)
	if is_instance_valid(vehicle):
		var chassis: RigidBody2D = vehicle.chassis_body()
		if is_instance_valid(chassis):
			var pose: Transform2D = PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			position = pose.origin
			velocity = PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"tick":tick,"native_tick":int(world.get_tick_index()) if world != null else 0,
		"paused":paused,"failed":failed,"last_error":last_error,"position":position,"velocity":velocity,
		"vehicle":vehicle_view,"equipment":equipment_view,"body_count":_bodies.size(),
		"loose_object_count":objects.count() if is_instance_valid(objects) else 0,
		"collider_count":bridge.hard_surface_shape_count() if bridge != null else 0,
		"native_ms":float(world.get_simulation_time_ms()) if world != null else 0.0,
		"physics_ms":bridge.last_step_time_ms() if bridge != null else 0.0,
		"step_ms":_last_step_usec/1000.0,"material_ms":_last_material_usec/1000.0,
		"collider_ms":_last_collider_usec/1000.0,"crop_ms":_last_render_usec/1000.0,
		"semantic_steps_per_second":_run_steps*1000000.0/maxi(1,Time.get_ticks_usec()-_run_started_usec),
		"material":terrain.telemetry() if terrain != null else {},
		"history_count":history.size(),"memory_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
		"schedule":"sample-controls-preview-mask-tools-final-sample-native-colliders-rapier/v2"}

func set_view(requested: Rect2i) -> void:
	var extent: Vector2i = config.get("extent",Vector2i(512,512))
	var size_value := Vector2i(clampi(requested.size.x,128,mini(1024,extent.x)),
		clampi(requested.size.y,72,mini(768,extent.y)))
	var origin := Vector2i(clampi(requested.position.x,0,extent.x-size_value.x),
		clampi(requested.position.y,0,extent.y-size_value.y))
	view = Rect2i(origin,size_value)
	if is_instance_valid(_camera):
		_camera.position = Vector2(origin)+Vector2(size_value)*0.5
		_camera.zoom = Vector2(viewport.size)/Vector2(size_value)

func refresh_render(force: bool = false) -> bool:
	if not active() or _terrain_sprite == null: return false
	var revision: int = int(world.get_revision())
	if not force and revision == _render_revision and view == _render_view: return true
	var started: int = Time.get_ticks_usec()
	var crop: Dictionary = terrain.crop(view.position,view.size)
	var rgba: PackedByteArray = crop.get("rgba",PackedByteArray())
	if not bool(crop.get("ok",false)) or rgba.size() != view.size.x*view.size.y*4:
		return _refuse("Native view crop refused.")
	var img := Image.create_from_data(view.size.x,view.size.y,false,Image.FORMAT_RGBA8,rgba)
	if _texture == null or _texture.get_size() != Vector2(view.size):
		_texture = ImageTexture.create_from_image(img)
	else:
		_texture.update(img)
	_terrain_sprite.texture = _texture
	_terrain_sprite.position = Vector2(view.position)
	_render_revision = revision
	_render_view = view
	_last_render_usec = Time.get_ticks_usec()-started
	return true

func paint(point: Vector2i, material: int, radius: int = 5) -> bool:
	if not active() or failed: return false
	if point.x < 0 or point.y < 0 or point.x >= config.extent.x or point.y >= config.extent.y: return false
	world.paint_disc(point.x,point.y,clampi(radius,1,24),material)
	if not _sync_terrain(): return false
	refresh_render(true)
	return true

func spawn_object(kind: String, position: Vector2) -> bool:
	if not active() or failed or not position.is_finite() or not is_instance_valid(objects):
		return _refuse("No active mechanical world.")
	var definition: Dictionary = Objects.definition(kind,float(config.definition.gravity))
	if definition.is_empty() or objects.count()>=Objects.LIMIT:
		return _refuse("Unknown object or sixteen-object limit reached.")
	var size_value: Vector2 = definition.body_size
	var rect := Rect2i(Vector2i((position-size_value*0.5-Vector2.ONE).floor()),Vector2i((size_value+Vector2(2,2)).ceil()))
	if not Rect2i(Vector2i.ZERO,config.extent).encloses(rect):
		return _refuse("Place the complete object inside the canvas.")
	var sample: Dictionary = world.mechanical_terrain_snapshot(rect.position,rect.size)
	var cells: PackedByteArray = sample.get("cells",PackedByteArray())
	if not bool(sample.get("ok",false)) or cells.count(0)!=cells.size():
		return _refuse("Choose an empty space above the terrain.")
	var shape := RectangleShape2D.new()
	shape.size = size_value+Vector2(1,1)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0,position)
	query.collision_mask = 1
	if not PhysicsServer2D.space_get_direct_state(viewport.world_2d.space).intersect_shape(query,1).is_empty():
		return _refuse("Object placement overlaps a mechanical body.")
	if not objects.add_object(kind,position): return _refuse("Object construction refused.")
	if not _rebuild_body_map() or not _sync_terrain(): return false
	objects.refresh()
	last_error = ""
	return true

func capture_state() -> Dictionary:
	if not active() or failed or not paused: return {"ok":false,"reason":"Pause before saving."}
	clear_actions()
	var persistence: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var native_bytes: PackedByteArray = persistence.export_physical_state(world)
	if native_bytes.is_empty(): return {"ok":false,"reason":"Native continuation serialization refused."}
	return {"ok":true,"schema":1,"kind":"pixeltanks-continuation",
		"extent":config.extent,"environment":config.environment,
		"definition":config.definition.duplicate(true),"native":native_bytes,
		"cargo":world.mechanical_cargo_state(),"vehicle":vehicle.capture_state(),
		"equipment":equipment.export_state(),"objects":objects.capture_state(),"tick":tick,"view":view,
		"constraints":"live recovery tethers released; articulated constraints reconstructed",
		"replay":"native continuation and mechanical poses; Rapier solver caches are not serialized"}

func restore_state(state: Dictionary) -> bool:
	if state.get("schema") != 1 or state.get("kind") != "pixeltanks-continuation" or not state.get("extent") is Vector2i \
		or not state.get("definition") is Dictionary or not state.get("native") is PackedByteArray:
		return _refuse("Unsupported continuation.")
	var definition: Dictionary = state.definition
	var candidate := CyberPixelTanksRuntime.new()
	add_child(candidate)
	var settings := {"extent":state.extent,"environment":str(state.get("environment","suspension")),
		"vehicle":str(definition.get("id","scout")),"architecture":str(definition.get("track_architecture","sampled")),
		"definition":definition}
	if not candidate.configure(settings):
		last_error = candidate.last_error
		candidate.free()
		return false
	var persistence: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var stage: String = "native physical state"
	var admitted: bool = persistence.import_physical_state(candidate.world,state.native)
	if admitted: admitted = state.get("tick") is int and int(state.tick) >= 0 and int(state.tick) == int(candidate.world.get_tick_index())
	if admitted:
		var saved_extent: Vector2i = state.extent
		admitted = bool(candidate.world.mechanical_terrain_snapshot(saved_extent-Vector2i.ONE,Vector2i.ONE).get("ok",false)) \
			and not bool(candidate.world.mechanical_terrain_snapshot(Vector2i(saved_extent.x,0),Vector2i.ONE).get("ok",false)) \
			and not bool(candidate.world.mechanical_terrain_snapshot(Vector2i(0,saved_extent.y),Vector2i.ONE).get("ok",false))
	if admitted: admitted = candidate.world.mechanical_refresh_coupling()
	if admitted: admitted = candidate.world.mechanical_restore_cargo(state.get("cargo",{}))
	if admitted:
		stage = "vehicle bodies and detached payload"
		admitted = candidate.vehicle.restore_state(state.get("vehicle",{}))
	if admitted:
		stage = "equipment bodies and targets"
		admitted = candidate.equipment.restore_state(state.get("equipment",{})) == OK
	if admitted:
		stage = "native/equipment cargo agreement"
		var cargo: Dictionary = candidate.world.mechanical_cargo_state()
		var bucket: Dictionary = candidate.equipment.export_state()
		var stored_count: int = -1
		var stored_mass: float = -1.0
		for bank: Dictionary in cargo.get("buckets",[]):
			if int(bank.get("bucket_id",-1)) == int(bucket.get("bucket_id",-2)):
				stored_count = int(bank.get("remaining",-1))
				stored_mass = float(bank.get("carried_mass",-1.0))
		admitted = bool(cargo.get("ok",false)) and stored_count == int(bucket.get("bucket_cells",-2)) \
			and is_equal_approx(stored_mass,float(bucket.get("bucket_mass",-2.0)))
	if admitted:
		stage = "loose physical objects"
		admitted = candidate.objects.restore_state(state.get("objects",{"schema":1,"next_id":1,"entries":[]}))
	if admitted: admitted = candidate._rebuild_body_map()
	if not admitted:
		candidate.close()
		candidate.free()
		return _refuse("Continuation refused at "+stage+"; running workshop retained.")
	candidate.bridge.refresh_all_states()
	candidate.terrain.configure(candidate.world,state.extent)
	candidate._terrain_revision = -1
	if not candidate._sync_terrain():
		candidate.free()
		return _refuse("Restored collider state refused.")

	# Keep the admitted viewport in its original tree. Reparenting would
	# invoke body exit callbacks and retire the just-validated assembly.
	close()
	_adopted_container = candidate
	world = candidate.world
	viewport = candidate.viewport
	vehicle = candidate.vehicle
	equipment = candidate.equipment
	objects = candidate.objects
	terrain = candidate.terrain
	bridge = candidate.bridge
	config = candidate.config
	environment = candidate.environment
	_bodies = candidate._bodies
	_sizes = candidate._sizes
	_terrain_sprite = candidate._terrain_sprite
	_camera = candidate._camera
	_texture = candidate._texture
	_terrain_revision = candidate._terrain_revision
	_snapshot_serial = 0
	tick = maxi(0,int(state.get("tick",0)))
	paused = true
	failed = false
	last_error = ""
	history.clear()
	_run_started_usec = Time.get_ticks_usec()
	_run_steps = 0
	for connection: Dictionary in vehicle.topology_changed.get_connections():
		vehicle.topology_changed.disconnect(connection.callable)
	vehicle.topology_changed.connect(func() -> void: _topology_dirty = true)
	candidate.world = null
	candidate.viewport = null
	candidate.vehicle = null
	candidate.equipment = null
	candidate.objects = null
	candidate.terrain = null
	candidate.bridge = null
	candidate._bodies = []
	_render_revision = -1
	set_view(state.get("view",Rect2i(0,0,512,288)))
	refresh_render(true)
	return true

func close() -> void:
	clear_actions()
	if bridge != null: bridge.shutdown()
	if is_instance_valid(equipment): equipment.shutdown()
	if is_instance_valid(objects): objects.close()
	if is_instance_valid(vehicle): vehicle.shutdown()
	if is_instance_valid(viewport): viewport.free()
	if is_instance_valid(_adopted_container): _adopted_container.free()
	_adopted_container = null
	world = null
	vehicle = null
	equipment = null
	objects = null
	terrain = null
	bridge = null
	viewport = null
	_camera = null
	_terrain_sprite = null
	_texture = null
	_bodies.clear()
	_sizes.clear()

func _exit_tree() -> void:
	close()
