class_name CyberPixelTanksRuntime
extends Node
const WaterSettings = preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const ArticulatedVehicle = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Objects = preload("res://scripts/pixeltanks/pixeltanks_objects.gd")
const Metrics = preload("res://scripts/pixeltanks/pixeltanks_metrics.gd")
const Presentation = preload("res://scripts/pixeltanks/pixeltanks_presentation.gd")
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Bridge = preload("res://scripts/pixeltanks/pixeltanks_physics_bridge.gd")
const DT: float = 1.0/60.0
const HISTORY_LIMIT: int = 600
const RECTANGLE_CAP: int = 32768
const FLEET_LIMIT: int = 4
const FLEET_GENERATION_LIMIT: int = 2147483647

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
var fleet: Array[Dictionary] = []
var selected_vehicle: int = 0
var _slot_generations := PackedInt32Array([0,0,0,0])
var _body_members := PackedInt32Array()
var _chassis_indices := PackedInt32Array()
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
var metrics: RefCounted = Metrics.new()
var _presentation_style: RefCounted
var _last_machinery_usec: int=0
var _last_projection_usec: int=0
var _last_locomotion_usec: int=0
var _sleeping_bodies: int=0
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

# Small construction seam for separately owned machinery laboratories. The
# default Workshop still constructs exactly its original equipment and owner.
func _create_equipment() -> Node2D:
	return Equipment.new()

func _create_continuation_candidate() -> Node:
	return load("res://scripts/pixeltanks/pixeltanks_runtime.gd").new()

func _finish_material_receipts() -> bool:
	return true

func _advance_equipment(apparatus: Node2D, controls: Dictionary, delta: float) -> void:
	apparatus.advance(controls, delta)

# Native World remains resident; the bounded soil history follows local contacts.
func _terramechanics_region(_layout: Dictionary, extent: Vector2i) -> Rect2i:
	return Rect2i(Vector2i.ZERO,extent)

func _configure_soil(owner: Object, region: Rect2i, consolidated: bool, pressure: bool = false, distributed: bool = false, berms: bool = false, bearing: bool = false) -> bool:
	if bearing:
		return owner.has_method("mechanical_terramechanics_configure_bearing_profile") and owner.mechanical_terramechanics_configure_bearing_profile(region.position,region.size,consolidated,pressure,distributed,berms,true)
	if distributed or berms:
		return owner.has_method("mechanical_terramechanics_configure_pressure_profiles") and owner.mechanical_terramechanics_configure_pressure_profiles(region.position,region.size,consolidated,pressure,distributed,berms)
	if pressure:
		return owner.has_method("mechanical_terramechanics_configure_experiment") and owner.mechanical_terramechanics_configure_experiment(region.position,region.size,consolidated,true)
	if consolidated:
		return owner.has_method("mechanical_terramechanics_configure_profile") and owner.mechanical_terramechanics_configure_profile(region.position,region.size,true)
	return owner.mechanical_terramechanics_configure(region.position,region.size)

func configure(value: Dictionary) -> bool:
	var activation_started: int=Time.get_ticks_usec()
	if not is_inside_tree(): return _refuse("Workshop needs a scene owner.")
	var assembly_id: Variant = value.get("assembly_id",1)
	var assembly_generation: Variant = value.get("assembly_generation",1)
	if not _valid_assembly_identity(assembly_id,assembly_generation):
		return _refuse("Invalid mechanical assembly identity.")
	var extent: Variant = value.get("extent",Vector2i(1024,512))
	var model: String = str(value.get("vehicle","scout"))
	var architecture: String = str(value.get("architecture","sampled"))
	var env_id: String = str(value.get("environment","suspension"))
	if not value.get("consolidated_shear",false) is bool: return _refuse("Invalid soil profile selection.")
	var consolidated: bool = bool(value.get("consolidated_shear",false))
	if not value.get("pressure_consolidation",false) is bool: return _refuse("Invalid pressure profile selection.")
	var pressure: bool = bool(value.get("pressure_consolidation",false))
	if not value.get("distributed_pressure",false) is bool or not value.get("gravity_bounded_berms",false) is bool: return _refuse("Invalid distributed pressure or berm profile selection.")
	var distributed: bool = bool(value.get("distributed_pressure",false))
	var berms: bool = bool(value.get("gravity_bounded_berms",false))
	if not value.get("bearing_redistribution",false) is bool: return _refuse("Invalid bearing redistribution profile selection.")
	var bearing: bool = bool(value.get("bearing_redistribution",false))
	if not extent is Vector2i or not Worlds.valid_extent(extent): return _refuse("Unsupported canvas.")
	var definition: Dictionary = Definitions.entry(model,architecture)
	if value.get("definition") is Dictionary: definition = value.definition.duplicate(true)
	var problem: String = Definitions.validate(definition)
	if not problem.is_empty(): return _refuse(problem)
	if (consolidated or pressure or distributed or berms or bearing) and str(definition.track_architecture)!="raycast_virtual": return _refuse("Experimental soil requires selected virtual tracks.")
	var layout: Dictionary = Worlds.definition(env_id,extent)
	if layout.is_empty(): return _refuse("Unknown environment.")
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		return _refuse("Matching native and Rapier runtimes are required.")
	var next_world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not next_world.has_method("mechanical_terrain_command"): return _refuse("This runtime predates PixelTanks.")
	var water: Dictionary = WaterSettings.native_options(value.get("water",{}))
	if not bool(water.get("ok",false)): return _refuse(str(water.get("reason","Water configuration refused.")))
	var native_options := {"extent":extent,"mechanical_world":true,
		"workers":clampi(int(value.get("workers",1)),1,8),"telemetry":false,"workbench":true}
	native_options.merge(water.options,true)
	if not next_world.diagnostic_reset(native_options):
		return _refuse("Native canvas admission refused: "+str(next_world.get_last_tick_error()))
	next_world.set_simulation_window_enabled(false)
	next_world.set_cadence_lod_enabled(false)
	if not Worlds.build(next_world,layout): return _refuse("Environment construction refused.")
	if str(definition.track_architecture) == "raycast_virtual":
		if not next_world.has_method("mechanical_terramechanics_configure"):
			return _refuse("Raycast specimen requires the source-built Terramechanics runtime.")
		var region: Rect2i = _terramechanics_region(layout,extent)
		if not _configure_soil(next_world,region,consolidated,pressure,distributed,berms,bearing):
			return _refuse("Bounded native Terramechanics owner refused.")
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
	var next_equipment: Node2D = _create_equipment()
	next_viewport.add_child(next_equipment)
	var equipment_spec: Dictionary = definition.equipment.duplicate(true)
	equipment_spec["gravity"] = float(definition.gravity)
	if next_equipment.configure(next_vehicle.chassis_body(),equipment_spec,next_viewport.world_2d.space,int(assembly_id)) != OK:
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
	fleet = [{"id":int(assembly_id),"generation":int(assembly_generation),
		"definition":definition.duplicate(true),"vehicle":vehicle,"equipment":equipment}]
	_slot_generations = PackedInt32Array([0,0,0,0])
	_slot_generations[int(assembly_id)-1] = int(assembly_generation)
	selected_vehicle = 0
	terrain = Terrain.new()
	terrain.configure(world,extent)
	if not _bind_fleet_material_owners():
		return _refuse("Material owner admission refused.")
	config = value.duplicate(true)
	config["water"] = Dictionary(water.settings).duplicate(true)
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
	if str(environment.get("edition",""))=="mechanogenesis-001":
		_presentation_style=Presentation.new()
		_presentation_style.configure(_terrain_sprite)
	viewport.add_child(_terrain_sprite)
	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = false
	viewport.add_child(_camera)
	_camera.make_current()
	set_view(Rect2i(Vector2i(layout.spawn)-Vector2i(160,144),Vector2i(512,288)))
	if not _sync_terrain(): return false
	refresh_render(true)
	metrics.reset((Time.get_ticks_usec()-activation_started)/1000.0)
	return true

func _rebuild_body_map() -> bool:
	if bridge != null: bridge.shutdown()
	_bodies.clear()
	_sizes.clear()
	_body_members.clear()
	_chassis_indices.clear()
	var owners: Array = []
	var owner_definitions: Array = []
	for member_index: int in range(fleet.size()):
		var member: Dictionary = fleet[member_index]
		var crawler: Node2D = member.vehicle
		var apparatus: Node2D = member.equipment
		_chassis_indices.append(_bodies.size())
		var parts: Array[RigidBody2D] = crawler.bodies()
		var chassis_parts: int = parts.size()
		parts.append_array(apparatus.bodies())
		var sizes_value: PackedVector2Array = crawler.body_sizes()
		sizes_value.append_array(apparatus.body_sizes())
		var attached: Array[RigidBody2D] = apparatus.bodies()
		attached.append_array(apparatus.attached_payload_bodies())
		crawler.register_equipment_bodies(attached)
		apparatus.exclude_assembly_bodies(crawler.assembly_bodies())
		for i: int in range(parts.size()):
			var part := PartOwner.new()
			part.body = parts[i]
			part.rectangles = crawler.collision_rects(i) if i<chassis_parts else apparatus.collision_rects(i-chassis_parts)
			owners.append(part)
			_bodies.append(parts[i])
			_sizes.append(sizes_value[i])
			_body_members.append(member_index)
			owner_definitions.append({"instance_id":owners.size(),"workbench_options":{"budget":20.0,"response":"LA-SELECTIVE"}})
	if is_instance_valid(objects):
		var parts: Array[RigidBody2D] = objects.bodies()
		var sizes_value: PackedVector2Array = objects.body_sizes()
		for i: int in range(parts.size()):
			var part := PartOwner.new()
			part.body = parts[i]
			part.rectangles = objects.collision_rects(i)
			owners.append(part)
			_bodies.append(parts[i])
			_sizes.append(sizes_value[i])
			_body_members.append(-1)
			owner_definitions.append({"instance_id":owners.size(),"workbench_options":{"budget":20.0,"response":"LA-SELECTIVE"}})
	bridge = Bridge.new()
	if bridge.initialize(viewport.world_2d.space,_bodies,_sizes) != OK:
		_fail("Rapier body admission refused.")
		return false
	for index: int in range(fleet.size()):
		var crawler: Node2D = fleet[index].vehicle
		var profile: Dictionary = crawler.hydromechanics_profile()
		if not profile.is_empty() and bridge.configure_hydromechanics(_chassis_indices[index],profile,crawler.water_propulsor_mount())!=OK:
			_fail("Hydromechanical body admission refused.")
			return false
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
	for member: Dictionary in fleet:
		if is_instance_valid(member.vehicle): member.vehicle.clear_actions()
		if is_instance_valid(member.equipment): member.equipment.clear_actions()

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
	_last_machinery_usec=0
	_last_locomotion_usec=0
	_refresh_grapple_targets()
	for member_index: int in range(fleet.size()):
		var member: Dictionary = fleet[member_index]
		var crawler: Node2D = member.vehicle
		var apparatus: Node2D = member.equipment
		var controls: Dictionary = input if member_index==selected_vehicle else {}
		var attached: Array[RigidBody2D] = apparatus.bodies()
		attached.append_array(apparatus.attached_payload_bodies())
		crawler.register_equipment_bodies(attached)
		apparatus.exclude_assembly_bodies(crawler.assembly_bodies())
		var controller_started: int=Time.get_ticks_usec()
		crawler.advance(controls,DT,Callable(terrain,"probe"))
		_last_locomotion_usec+=Time.get_ticks_usec()-controller_started
		if not str(crawler.fault).is_empty():
			_fail(str(crawler.fault))
			return observation()
		var apparatus_started: int=Time.get_ticks_usec()
		_advance_equipment(apparatus,controls,DT)
		_last_machinery_usec+=Time.get_ticks_usec()-apparatus_started
		if not str(apparatus.fault).is_empty():
			_fail(str(apparatus.fault))
			return observation()
		attached = apparatus.bodies()
		attached.append_array(apparatus.attached_payload_bodies())
		crawler.register_equipment_bodies(attached)
		apparatus.exclude_assembly_bodies(crawler.assembly_bodies())
	if _topology_dirty and not _rebuild_body_map(): return observation()
	var drives: Array[bool] = []
	var driving: bool = absf(float(input.get("drive",0.0)))>0.001 or bool(input.get("tool",false))
	for member_index: int in _body_members: drives.append(driving and member_index==selected_vehicle)
	var preview: Dictionary = bridge.preview_sample(drives)
	if preview.is_empty() or not world.mechanical_prepare_occupancy(preview.states,preview.geometry,
			preview.bodies,preview.session,preview.epoch):
		_fail("Native mechanical occupancy refused.")
		return observation()
	var material_start: int = Time.get_ticks_usec()
	var requests: Array[Dictionary] = []
	for member: Dictionary in fleet:
		for request: Dictionary in member.equipment.material_requests():
			request["assembly_generation"] = int(member.generation)
			requests.append(request)
	for receipt: Dictionary in terrain.apply_requests(requests):
		var admitted: bool = false
		for member: Dictionary in fleet:
			if int(member.id)==int(receipt.get("bucket_id",-1)) and int(member.generation)==int(receipt.get("assembly_generation",-1)):
				admitted = member.equipment.accept_material_receipt(receipt)
				break
		if not admitted:
			_fail("Native material receipt refused before mechanical sampling.")
			return observation()
	if not _finish_material_receipts():
		_fail("Native material accounting refused before mechanical sampling.")
		return observation()
	var projection_started: int=Time.get_ticks_usec()
	if str(fleet[0].definition.track_architecture) == "raycast_virtual":
		# The Track Lab impulse is already applied. Only conservative native
		# deformation runs here, under the same preview occupancy and clock.
		var contact_batches: Array[Dictionary] = []
		for member: Dictionary in fleet:
			contact_batches.append({"id":int(member.id),"generation":int(member.get("generation",1)),
				"rows":member.vehicle.raycast_contact_rows()})
		var receipt: Dictionary = terrain.apply_raycast_fleet(contact_batches,tick,requests.is_empty())
		if not bool(receipt.get("ok",false)):
			_fail("Native Terramechanics refused: "+str(receipt.get("reason","unknown")))
			return observation()
	else:
		var vehicle_before: Dictionary = vehicle.refresh_observation()
		var contacts: Array = vehicle.wheel_contacts()
		terrain.apply_track_contacts(contacts,float(input.get("drive",0.0)),
			float(vehicle_before.get("effective_gravity_multiplier",1.0)))
	_last_projection_usec=Time.get_ticks_usec()-projection_started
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
	metrics.native_completed()
	_snapshot_serial += 1
	bridge.apply_packet(_snapshot_serial,world.workbench_coupling_results())
	if not bool(bridge.last_application.get("accepted",false)):
		_fail("Cellular response refused: "+str(bridge.last_application.get("refusal","unknown")))
		return observation()
	for result: Dictionary in bridge.last_application.get("bodies",[]):
		if result.has("refusal"):
			_fail("Synchronous body response refused: "+str(result.refusal))
			return observation()
	for index: int in range(fleet.size()):
		var controls: Dictionary = input if index==selected_vehicle else {}
		fleet[index].vehicle.apply_water_drive(controls,DT,bridge.hydromechanics_receipt(_chassis_indices[index]))
	if not _sync_terrain(): return observation()
	var physical_before: int=bridge.manual_step_count()
	bridge.step()
	if bridge.manual_step_count()!=physical_before+1:
		_fail("Rapier did not complete exactly one physical step.")
		return observation()
	metrics.rapier_completed()
	for member: Dictionary in fleet: member.vehicle.complete_step()
	if is_instance_valid(objects): objects.refresh()
	tick += 1
	_run_steps += 1
	_sleeping_bodies=0
	for body: RigidBody2D in _bodies:
		if bool(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)): _sleeping_bodies+=1
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		if not pose.is_finite() or not velocity.is_finite():
			_fail("Non-finite mechanical state.")
			break
	for member: Dictionary in fleet:
		var equipment_view: Dictionary = member.equipment.refresh_observation()
		if not str(equipment_view.get("fault","")).is_empty(): _fail(str(equipment_view.fault))
		if not str(member.vehicle.fault).is_empty(): _fail(str(member.vehicle.fault))
	_last_step_usec = Time.get_ticks_usec()-started
	var state: Dictionary = observation(false)
	var compression: float = 0.0
	var suspension_samples: int = 0
	for wheel: Dictionary in state.vehicle.get("wheels",[]):
		compression += float(wheel.get("compression",0.0))
		suspension_samples += 1
	var actuator_effort: float = 0.0
	for actuator: Dictionary in state.equipment.get("actuators",[]):
		actuator_effort += absf(float(actuator.get("applied_torque",0.0)))
	history.append({"tick":tick,"position":state.position,"velocity":state.velocity,
		"step_ms":_last_step_usec/1000.0,"native_ms":state.native_ms,
		"physics_ms":state.physics_ms,"contacts":state.vehicle.get("contact_count",0),
		"slip":state.vehicle.get("slip_ratio",0.0),
		"speed":state.vehicle.get("travel_speed",state.velocity.x),"track_speed":state.vehicle.get("track_speed",0.0),
		"compression":compression/maxi(1,suspension_samples),"ride":state.vehicle.get("ride_offset",0.0),
		"drive_torque":state.vehicle.get("motor_torque",0.0),"actuator_effort":actuator_effort,
		"angular_velocity":state.vehicle.get("angular_velocity",0.0),
		"winch":state.equipment.get("tether",{}).get("tension",0.0)})
	if history.size() > HISTORY_LIMIT: history.pop_front()
	for member: Dictionary in fleet:
		member.vehicle.queue_redraw()
		member.equipment.queue_redraw()
	_last_step_usec=Time.get_ticks_usec()-started
	if not failed:
		metrics.coupled_completed({"step":_last_step_usec/1000.0,"native":float(world.get_simulation_time_ms()),
			"rapier":bridge.last_step_time_ms(),"machinery":_last_machinery_usec/1000.0,"contacts":_last_projection_usec/1000.0,
			"geometry":_last_collider_usec/1000.0,"crop":_last_render_usec/1000.0})
	state["step_ms"]=_last_step_usec/1000.0
	var completed_metrics: Dictionary=metrics.report()
	state["metrics"]=completed_metrics
	state["semantic_steps_per_second"]=float(completed_metrics.get("coupled_steps_per_second",0.0))
	state["native_ticks_per_second"]=float(completed_metrics.get("native_ticks_per_second",0.0))
	state["rapier_steps_per_second"]=float(completed_metrics.get("rapier_steps_per_second",0.0))
	history[-1]["step_ms"]=_last_step_usec/1000.0
	return state

func _refresh_grapple_targets() -> void:
	var targets: Array[RigidBody2D] = objects.bodies() if is_instance_valid(objects) else []
	for member: Dictionary in fleet:
		var connected: Array[RigidBody2D] = member.vehicle.assembly_bodies()
		for body: RigidBody2D in member.vehicle.bodies():
			if body not in connected: targets.append(body)
	for member: Dictionary in fleet:
		var admitted: Array[RigidBody2D] = targets.duplicate()
		for other: Dictionary in fleet:
			if other.id==member.id: continue
			for held: RigidBody2D in other.equipment.attached_payload_bodies(): admitted.erase(held)
		if member.equipment.has_method("set_grapple_targets"): member.equipment.set_grapple_targets(admitted)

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

func observation(include_metrics: bool = true) -> Dictionary:
	var measured: Dictionary=metrics.report() if include_metrics else {}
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
		"fleet":fleet_observation(),"selected_vehicle":selected_vehicle,
		"collider_count":bridge.hard_surface_shape_count() if bridge != null else 0,
		"native_ms":float(world.get_simulation_time_ms()) if world != null else 0.0,
		"physics_ms":bridge.last_step_time_ms() if bridge != null else 0.0,
		"step_ms":_last_step_usec/1000.0,"material_ms":_last_material_usec/1000.0,
		"collider_ms":_last_collider_usec/1000.0,"crop_ms":_last_render_usec/1000.0,
		"semantic_steps_per_second":float(measured.get("coupled_steps_per_second",0.0)),
		"native_ticks_per_second":float(measured.get("native_ticks_per_second",0.0)),
		"rapier_steps_per_second":float(measured.get("rapier_steps_per_second",0.0)),
		"metrics":measured,"machinery_ms":_last_machinery_usec/1000.0,"contact_projection_ms":_last_projection_usec/1000.0,
		"locomotion_ms":_last_locomotion_usec/1000.0,"sleeping_bodies":_sleeping_bodies,
		"active_native_blocks":int(world.get_active_blocks_last_tick()) if world!=null else 0,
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
	if _presentation_style!=null: _presentation_style.update(crop,view,config.extent)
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

func fleet_observation() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in range(fleet.size()):
		var member: Dictionary = fleet[index]
		var body: RigidBody2D = member.vehicle.chassis_body()
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		result.append({"id":member.id,"generation":int(member.get("generation",1)),
			"name":str(member.definition.name),"position":pose.origin,
			"selected":index==selected_vehicle,"body_count":member.vehicle.bodies().size()+member.equipment.bodies().size()})
	return result

func select_vehicle(index: int) -> bool:
	if index<0 or index>=fleet.size() or failed: return false
	clear_actions()
	selected_vehicle = index
	history.clear()
	vehicle = fleet[index].vehicle
	equipment = fleet[index].equipment
	config.definition = fleet[index].definition.duplicate(true)
	config.vehicle = str(config.definition.id)
	config.architecture = str(config.definition.track_architecture)
	last_error = ""
	return true

func _construct_member(definition: Dictionary, position: Vector2, id: int) -> Dictionary:
	var problem: String = Definitions.validate(definition)
	if not problem.is_empty() or not position.is_finite() or id<1 or id>FLEET_LIMIT:
		_refuse(problem if not problem.is_empty() else "Invalid vehicle placement.")
		return {}
	var crawler: Node2D = ArticulatedVehicle.new() if int(definition.get("section_count",1))==2 else Vehicle.new()
	viewport.add_child(crawler)
	if crawler.configure(definition,position,viewport.world_2d.space)!=OK:
		crawler.shutdown()
		crawler.free()
		_refuse("Vehicle construction refused.")
		return {}
	var apparatus: Node2D = _create_equipment()
	viewport.add_child(apparatus)
	var equipment_spec: Dictionary = definition.equipment.duplicate(true)
	equipment_spec["gravity"] = float(definition.gravity)
	if apparatus.configure(crawler.chassis_body(),equipment_spec,viewport.world_2d.space,id)!=OK:
		apparatus.shutdown()
		apparatus.free()
		crawler.shutdown()
		crawler.free()
		_refuse("Equipment construction refused.")
		return {}
	crawler.topology_changed.connect(func() -> void: _topology_dirty = true)
	return {"id":id,"generation":1,"definition":definition.duplicate(true),"vehicle":crawler,"equipment":apparatus}

func _overlaps_registered(pose: Transform2D, size_value: Vector2) -> bool:
	# Rapier broadphase publication can lag a newly authored body until a step.
	# Check declared matching rectangles now, then retain the backend query.
	for index: int in range(_bodies.size()):
		var body: RigidBody2D = _bodies[index]
		if not is_instance_valid(body): continue
		var other: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var delta: Vector2 = other.origin-pose.origin
		var separated: bool = false
		var axes: Array[Vector2] = [pose.x.normalized(),pose.y.normalized(),other.x.normalized(),other.y.normalized()]
		for axis: Vector2 in axes:
			var first_radius: float = absf(pose.x.dot(axis))*size_value.x*0.5+absf(pose.y.dot(axis))*size_value.y*0.5
			var second_radius: float = absf(other.x.dot(axis))*_sizes[index].x*0.5+absf(other.y.dot(axis))*_sizes[index].y*0.5
			if absf(delta.dot(axis))>first_radius+second_radius+0.5:
				separated = true
				break
		if not separated: return true
	return false

func _empty_assembly_space(member: Dictionary) -> bool:
	var parts: Array[RigidBody2D] = member.vehicle.bodies()
	parts.append_array(member.equipment.bodies())
	var sizes_value: PackedVector2Array = member.vehicle.body_sizes()
	sizes_value.append_array(member.equipment.body_sizes())
	var exclusions: Array[RID] = []
	for body: RigidBody2D in parts: exclusions.append(body.get_rid())
	for i: int in range(parts.size()):
		var pose: Transform2D = PhysicsServer2D.body_get_state(parts[i].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		if _overlaps_registered(pose,sizes_value[i]): return false
		var half: Vector2 = sizes_value[i]*0.5+Vector2.ONE
		var bounds := Rect2(pose*Vector2(-half.x,-half.y),Vector2.ZERO)
		for corner: Vector2 in [Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]: bounds = bounds.expand(pose*corner)
		var rect := Rect2i(Vector2i(bounds.position.floor()),Vector2i(bounds.end.ceil())-Vector2i(bounds.position.floor()))
		if not Rect2i(Vector2i.ZERO,config.extent).encloses(rect): return false
		var sample: Dictionary = world.mechanical_terrain_snapshot(rect.position,rect.size)
		var cells: PackedByteArray = sample.get("cells",PackedByteArray())
		if not sample.get("ok",false) or cells.count(0)!=cells.size(): return false
		var shape := RectangleShape2D.new()
		shape.size = sizes_value[i]+Vector2.ONE
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = pose
		query.collision_mask = 1
		query.exclude = exclusions
		if not PhysicsServer2D.space_get_direct_state(viewport.world_2d.space).intersect_shape(query,1).is_empty(): return false
	return true

static func _valid_assembly_identity(id: Variant, generation: Variant) -> bool:
	return id is int and int(id)>=1 and int(id)<=FLEET_LIMIT \
		and generation is int and int(generation)>=1 and int(generation)<=FLEET_GENERATION_LIMIT

func _member_index_for_id(id: int) -> int:
	for index: int in range(fleet.size()):
		if int(fleet[index].id)==id: return index
	return -1

func _available_fleet_slot() -> int:
	for id: int in range(1,FLEET_LIMIT+1):
		if _member_index_for_id(id)<0 and _slot_generations[id-1]<FLEET_GENERATION_LIMIT: return id
	return 0

func _bind_fleet_material_owners() -> bool:
	for id: int in range(1,FLEET_LIMIT+1):
		var generation: int = int(_slot_generations[id-1])
		if generation==0: continue
		if not terrain.admit_equipment_owner(id,generation): return false
		if _member_index_for_id(id)<0 and not terrain.withdraw_equipment_owner(id,generation): return false
	return true

func _native_bucket_retirement_refusal(id: int) -> String:
	var cargo: Dictionary = world.mechanical_cargo_state()
	if not bool(cargo.get("ok",false)) or not cargo.get("buckets") is Array \
		or not cargo.get("parcels") is PackedInt32Array or cargo.parcels.size()%5!=0:
		return "Native cargo custody is unavailable; retain the machine."
	var matches: int = 0
	for bank: Variant in cargo.buckets:
		if not bank is Dictionary or not bank.get("bucket_id") is int:
			return "Malformed native cargo custody; retain the machine."
		if int(bank.bucket_id)!=id: continue
		matches += 1
		if bank.get("remaining",-1)!=0 or bank.get("carried_density",-1)!=0 or bank.get("carried_mass",-1.0)!=0.0:
			return "Deposit every native cargo cell before retiring or reusing this machinery slot."
	if matches!=1: return "Native cargo slot is unavailable or ambiguous."
	for offset: int in range(0,cargo.parcels.size(),5):
		if int(cargo.parcels[offset])==id:
			return "Native cargo parcels still belong to this machinery slot."
	return ""

func vehicle_retirement_refusal(index: int = -1) -> String:
	if not active() or failed: return "No healthy mechanical World is available."
	if fleet.size()<=1: return "Keep at least one machine in the Workshop."
	if index==-1: index = selected_vehicle
	if index<0 or index>=fleet.size(): return "Unknown machinery selection."
	var member: Dictionary = fleet[index]
	if not terrain.equipment_owner_is_current(int(member.id),int(member.generation)):
		return "Material ownership has changed; retain this machine for recovery."
	var custody: String = _native_bucket_retirement_refusal(int(member.id))
	if not custody.is_empty(): return custody
	var apparatus: Node2D = member.equipment
	if apparatus.has_method("retirement_refusal"):
		var reason: String = str(apparatus.retirement_refusal())
		if not reason.is_empty(): return reason
	var observed: Dictionary = apparatus.refresh_observation()
	if int(observed.get("bucket_cells",0))!=0 or float(observed.get("bucket_mass_estimate",0.0))!=0.0:
		return "The equipment still carries material; deposit it before retirement."
	if int(observed.get("pending_material_requests",0))!=0:
		return "Finish the pending material transaction before retiring this machine."
	if bool(observed.get("grapple_attached",false)) or not apparatus.attached_payload_bodies().is_empty():
		return "Release the independent payload before retiring this machine."
	if bool(observed.get("tether",{}).get("active",false)):
		return "Release the anchor or winch before retiring this machine."
	var owned: Array[RigidBody2D] = member.vehicle.bodies()
	var connected: Array[RigidBody2D] = member.vehicle.assembly_bodies()
	for body: RigidBody2D in owned:
		if body not in connected:
			return "This machine owns released ballast; retain it until World replacement."
	owned.append_array(apparatus.bodies())
	for other: Dictionary in fleet:
		if int(other.id)==int(member.id): continue
		for payload: RigidBody2D in other.equipment.attached_payload_bodies():
			if payload in owned: return "Another machine holds this assembly; release its hook first."
		# Same main-thread owner boundary as the existing grapple admission. A
		# weak target reference never becomes a serialized or native body handle.
		var tether: Variant = other.equipment.get("_tether")
		if tether is Dictionary and not tether.is_empty():
			var target: Variant = tether.get("target_ref")
			if target is WeakRef and target.get_ref() in owned:
				return "Another machine is towing this assembly; release its tether first."
	return ""

func retire_vehicle(index: int = -1) -> bool:
	if index==-1: index = selected_vehicle
	var reason: String = vehicle_retirement_refusal(index)
	if not reason.is_empty(): return _refuse(reason)
	var selected_id: int = int(fleet[selected_vehicle].id)
	var member: Dictionary = fleet[index]
	if not terrain.withdraw_equipment_owner(int(member.id),int(member.generation)):
		return _refuse("Material owner retirement refused.")
	clear_actions()
	# All admission completes before the bridge, constraints or bodies change.
	# The empty native bank and monotonic slot generation remain in the World.
	if bridge != null:
		bridge.shutdown()
		bridge = null
	member.equipment.shutdown()
	member.vehicle.shutdown()
	member.equipment.free()
	member.vehicle.free()
	fleet.remove_at(index)
	var next_index: int = _member_index_for_id(selected_id)
	if next_index<0: next_index = mini(index,fleet.size()-1)
	select_vehicle(next_index)
	if not _rebuild_body_map() or not _sync_terrain(): return false
	_refresh_grapple_targets()
	refresh_render(true)
	last_error = ""
	return true

func spawn_vehicle(definition: Dictionary, position: Vector2) -> bool:
	if not active() or failed or fleet.size()>=FLEET_LIMIT:
		return _refuse("Build a World with space for at most four machines.")
	if (str(fleet[0].definition.track_architecture)=="raycast_virtual") != (str(definition.get("track_architecture",""))=="raycast_virtual"):
		return _refuse("Keep the selected traction architecture consistent within a fleet.")
	var slot: int = _available_fleet_slot()
	if slot < 1: return _refuse("All reusable machinery slots are occupied or exhausted.")
	var custody: String = _native_bucket_retirement_refusal(slot)
	if not custody.is_empty(): return _refuse(custody)
	var member: Dictionary = _construct_member(definition,position,slot)
	if member.is_empty(): return false
	if not _empty_assembly_space(member):
		member.equipment.shutdown()
		member.vehicle.shutdown()
		member.equipment.free()
		member.vehicle.free()
		return _refuse("Place the complete machine in clear space inside the World.")
	member.generation = int(_slot_generations[slot-1])+1
	if not terrain.admit_equipment_owner(slot,int(member.generation)):
		member.equipment.shutdown()
		member.vehicle.shutdown()
		member.equipment.free()
		member.vehicle.free()
		return _refuse("Material owner generation admission refused.")
	_slot_generations[slot-1] = int(member.generation)
	fleet.append(member)
	if not _rebuild_body_map() or not _sync_terrain(): return false
	select_vehicle(fleet.size()-1)
	return true

func spawn_object(kind: String, position: Vector2) -> bool:
	if not active() or failed or not position.is_finite() or not is_instance_valid(objects):
		return _refuse("No active mechanical world.")
	var definition: Dictionary = Objects.definition(kind,float(config.definition.gravity))
	if definition.is_empty() or objects.count()>=Objects.LIMIT:
		return _refuse("Unknown object or sixteen-object limit reached.")
	var size_value: Vector2 = definition.body_size
	if _overlaps_registered(Transform2D(0.0,position),size_value):
		return _refuse("Object placement overlaps a registered mechanical body.")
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
	if bool(world.get_wave_flow_status().get("enabled",false)):
		return {"ok":false,"reason":"PixelTanks Wave continuation is not admitted in this development baseline. Existing saved continuation is retained."}
	var persistence: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var native_bytes: PackedByteArray = persistence.export_physical_state(world)
	if native_bytes.is_empty(): return {"ok":false,"reason":"Native continuation serialization refused."}
	var primary: Dictionary = fleet[0]
	var extra: Array[Dictionary] = []
	for index: int in range(1,fleet.size()):
		var member: Dictionary = fleet[index]
		extra.append({"id":member.id,"generation":int(member.get("generation",1)),"definition":member.definition.duplicate(true),
			"vehicle":member.vehicle.capture_state(),"equipment":member.equipment.export_state()})
	var state: Dictionary = {"ok":true,"schema":1,"kind":"pixeltanks-continuation",
		"extent":config.extent,"environment":config.environment,"water":config.get("water",WaterSettings.profile(0)).duplicate(true),
		"definition":primary.definition.duplicate(true),"workers":int(world.get_worker_threads()),"native":native_bytes,
		"cargo":world.mechanical_cargo_state(),"vehicle":primary.vehicle.capture_state(),
		"equipment":primary.equipment.export_state(),"objects":objects.capture_state(),"tick":tick,"view":view,
		"fleet_extra":extra,"selected_vehicle":selected_vehicle,
		"fleet_identity":{"schema":1,"primary_id":int(primary.id),
			"primary_generation":int(primary.get("generation",1)),"slot_generations":_slot_generations.duplicate()},
		"constraints":"live recovery tethers released; articulated constraints reconstructed",
		"replay":"native continuation and mechanical poses; Rapier solver caches are not serialized"}
	if str(primary.definition.track_architecture) == "raycast_virtual":
		var soil: PackedByteArray = world.mechanical_terramechanics_save()
		if soil.is_empty(): return {"ok":false,"reason":"Native soil continuation refused."}
		state["terramechanics"] = soil
		if bool(config.get("consolidated_shear",false)): state["consolidated_shear"] = true
		if bool(config.get("pressure_consolidation",false)): state["pressure_consolidation"] = true
		if bool(config.get("distributed_pressure",false)): state["distributed_pressure"] = true
		if bool(config.get("gravity_bounded_berms",false)): state["gravity_bounded_berms"] = true
		if bool(config.get("bearing_redistribution",false)): state["bearing_redistribution"] = true
	return state

static func _continuation_fleet_identity(state: Dictionary) -> Dictionary:
	var raw: Variant = state.get("fleet_identity")
	var primary_id: Variant = 1
	var primary_generation: Variant = 1
	var counters := PackedInt32Array([0,0,0,0])
	var explicit: bool = state.has("fleet_identity")
	if explicit:
		if not raw is Dictionary or raw.get("schema")!=1 or not raw.get("slot_generations") is PackedInt32Array:
			return {}
		primary_id = raw.get("primary_id")
		primary_generation = raw.get("primary_generation")
		counters = raw.slot_generations.duplicate()
		if counters.size()!=FLEET_LIMIT: return {}
		for generation: int in counters:
			if generation<0 or generation>FLEET_GENERATION_LIMIT: return {}
	if not _valid_assembly_identity(primary_id,primary_generation): return {}
	if explicit and counters[int(primary_id)-1]!=int(primary_generation): return {}
	counters[int(primary_id)-1] = int(primary_generation)
	var seen: Dictionary = {int(primary_id):true}
	var extra: Variant = state.get("fleet_extra",[])
	if not extra is Array or extra.size()>FLEET_LIMIT-1: return {}
	for record: Variant in extra:
		if not record is Dictionary: return {}
		var id: Variant = record.get("id")
		var generation: Variant = record.get("generation",1)
		if not _valid_assembly_identity(id,generation) or seen.has(int(id)): return {}
		if explicit and counters[int(id)-1]!=int(generation): return {}
		seen[int(id)] = true
		counters[int(id)-1] = int(generation)
	return {"primary_id":int(primary_id),"primary_generation":int(primary_generation),"slot_generations":counters}

func _restore_extra_members(value: Variant) -> bool:
	if not value is Array or value.size()>FLEET_LIMIT-1: return false
	for record: Variant in value:
		if not record is Dictionary or not record.get("definition") is Dictionary or not record.get("id") is int:
			return false
		var generation: Variant = record.get("generation",1)
		if not _valid_assembly_identity(record.id,generation) or _member_index_for_id(int(record.id))>=0: return false
		if _slot_generations[int(record.id)-1]!=int(generation): return false
		if (str(fleet[0].definition.track_architecture)=="raycast_virtual") != (str(record.definition.get("track_architecture",""))=="raycast_virtual"): return false
		var member: Dictionary = _construct_member(record.definition,environment.spawn,int(record.id))
		if member.is_empty(): return false
		member.generation = int(generation)
		fleet.append(member)
		if not member.vehicle.restore_state(record.get("vehicle",{})): return false
		if member.equipment.restore_state(record.get("equipment",{}))!=OK: return false
	return true

func _cargo_consistent() -> bool:
	var cargo: Dictionary = world.mechanical_cargo_state()
	if not bool(cargo.get("ok",false)): return false
	var occupied: Dictionary = {}
	for member: Dictionary in fleet:
		var bucket: Dictionary = member.equipment.export_state()
		if int(bucket.get("bucket_id",-1))!=int(member.id): return false
		var found: bool = false
		for bank: Dictionary in cargo.get("buckets",[]):
			if int(bank.get("bucket_id",-1))!=int(member.id): continue
			found = int(bank.get("remaining",-1))==int(bucket.get("bucket_cells",-2)) and 				is_equal_approx(float(bank.get("carried_mass",-1.0)),float(bucket.get("bucket_mass",-2.0)))
			occupied[int(member.id)] = true
			break
		if not found: return false
	for bank: Dictionary in cargo.get("buckets",[]):
		if not occupied.has(int(bank.get("bucket_id",-1))) and int(bank.get("remaining",-1))!=0: return false
	return true

func restore_state(state: Dictionary) -> bool:
	if state.get("schema") != 1 or state.get("kind") != "pixeltanks-continuation" or not state.get("extent") is Vector2i \
		or not state.get("definition") is Dictionary or not state.get("native") is PackedByteArray:
		return _refuse("Unsupported continuation.")
	# Validate every typed continuation argument before constructing a candidate.
	# A valid checksum does not imply a well-formed semantic envelope.
	if not state.get("tick") is int or int(state.tick)<0 \
		or not state.get("workers",1) is int or int(state.get("workers",1))<1 or int(state.get("workers",1))>8 \
		or not state.get("vehicle",{}) is Dictionary or not state.get("equipment",{}) is Dictionary \
		or not state.get("cargo",{}) is Dictionary or not state.get("objects",{}) is Dictionary \
		or not state.get("fleet_extra",[]) is Array or not state.get("selected_vehicle",0) is int \
		or not state.get("view",Rect2i(0,0,512,288)) is Rect2i:
		return _refuse("Malformed continuation fields; running workshop retained.")
	var identity: Dictionary = _continuation_fleet_identity(state)
	if identity.is_empty(): return _refuse("Malformed fleet identity; running Workshop retained.")
	var restored_view: Rect2i = state.get("view",Rect2i(0,0,512,288))
	var definition: Dictionary = state.definition
	var raycast: bool = str(definition.get("track_architecture","")) == "raycast_virtual"
	if not state.get("bearing_redistribution",false) is bool or (bool(state.get("bearing_redistribution",false)) and not raycast):
		return _refuse("Invalid saved bearing redistribution profile.")
	if not state.get("distributed_pressure",false) is bool or not state.get("gravity_bounded_berms",false) is bool or ((bool(state.get("distributed_pressure",false)) or bool(state.get("gravity_bounded_berms",false))) and not raycast):
		return _refuse("Invalid saved distributed pressure or berm profile; running workshop retained.")
	if not state.get("pressure_consolidation",false) is bool or (bool(state.get("pressure_consolidation",false)) and not raycast):
		return _refuse("Invalid saved pressure profile; running workshop retained.")
	if not state.get("consolidated_shear",false) is bool or (bool(state.get("consolidated_shear",false)) and not raycast):
		return _refuse("Invalid saved soil profile; running workshop retained.")
	if raycast:
		if not state.get("terramechanics") is PackedByteArray or state.terramechanics.is_empty():
			return _refuse("Missing native soil continuation; running workshop retained.")
	elif state.has("terramechanics"):
		return _refuse("Unexpected soil continuation; running workshop retained.")
	var candidate: Node = _create_continuation_candidate()
	add_child(candidate)
	var settings := {"extent":state.extent,"environment":str(state.get("environment","suspension")),
		"vehicle":str(definition.get("id","scout")),"architecture":str(definition.get("track_architecture","sampled")),
		"definition":definition,"workers":int(state.get("workers",1)),"water":state.get("water",{}),
		"assembly_id":int(identity.primary_id),"assembly_generation":int(identity.primary_generation)}
	if bool(state.get("consolidated_shear",false)): settings["consolidated_shear"] = true
	if bool(state.get("pressure_consolidation",false)): settings["pressure_consolidation"] = true
	if bool(state.get("distributed_pressure",false)): settings["distributed_pressure"] = true
	if bool(state.get("gravity_bounded_berms",false)): settings["gravity_bounded_berms"] = true
	if bool(state.get("bearing_redistribution",false)): settings["bearing_redistribution"] = true
	if not candidate.configure(settings):
		last_error = candidate.last_error
		candidate.free()
		return false
	candidate._slot_generations = identity.slot_generations.duplicate()
	var persistence: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var stage: String = "native physical state"
	var admitted: bool = persistence.import_physical_state(candidate.world,state.native)
	if admitted: admitted = state.get("tick") is int and int(state.tick) >= 0 and int(state.tick) == int(candidate.world.get_tick_index())
	if admitted:
		var saved_extent: Vector2i = state.extent
		admitted = bool(candidate.world.mechanical_terrain_snapshot(saved_extent-Vector2i.ONE,Vector2i.ONE).get("ok",false)) \
			and not bool(candidate.world.mechanical_terrain_snapshot(Vector2i(saved_extent.x,0),Vector2i.ONE).get("ok",false)) \
			and not bool(candidate.world.mechanical_terrain_snapshot(Vector2i(0,saved_extent.y),Vector2i.ONE).get("ok",false))
	if admitted: admitted = candidate.world.mechanical_restore_cargo(state.get("cargo",{}))
	if admitted and raycast:
		stage = "paired native soil continuation"
		var region: Rect2i = _terramechanics_region(candidate.environment,state.extent)
		admitted = _configure_soil(candidate.world,region,bool(state.get("consolidated_shear",false)),bool(state.get("pressure_consolidation",false)),bool(state.get("distributed_pressure",false)),bool(state.get("gravity_bounded_berms",false)),bool(state.get("bearing_redistribution",false)))
		if admitted: admitted = candidate.world.mechanical_terramechanics_restore(state.terramechanics)
	if admitted:
		stage = "vehicle bodies and detached payload"
		admitted = candidate.vehicle.restore_state(state.get("vehicle",{}))
	if admitted:
		stage = "equipment bodies and targets"
		admitted = candidate.equipment.restore_state(state.get("equipment",{})) == OK
	if admitted:
		stage = "additional mechanical assemblies"
		admitted = candidate._restore_extra_members(state.get("fleet_extra",[]))
	if admitted:
		stage = "native/equipment cargo agreement"
		admitted = candidate._cargo_consistent()
	if admitted:
		stage = "loose physical objects"
		admitted = candidate.objects.restore_state(state.get("objects",{"schema":1,"next_id":1,"entries":[]}))
	if admitted:
		stage = "selected vehicle"
		admitted = state.get("selected_vehicle",0) is int and candidate.select_vehicle(int(state.get("selected_vehicle",0)))
	if admitted: admitted = candidate._rebuild_body_map()
	if not admitted:
		candidate.close()
		candidate.free()
		return _refuse("Continuation refused at "+stage+"; running workshop retained.")
	# Publish validated reconstruction to scene nodes before their next tree
	# flush can overwrite backend poses with stale construction transforms.
	# This is reconstruction only, never physical actuation.
	for body: RigidBody2D in candidate._bodies:
		var rid: RID=body.get_rid()
		var restored_pose: Transform2D=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var restored_velocity: Vector2=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var restored_omega: float=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var restored_sleep: bool=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)
		# Semantic saves preserve motion, not the solver's sleep cache. A newly
		# constructed part can still carry its default sleeping flag; applying
		# that flag after nonzero restored motion would erase the motion.
		if restored_velocity.length_squared()>0.0 or restored_omega!=0.0: restored_sleep=false
		body.global_transform=restored_pose
		body.force_update_transform()
		body.reset_physics_interpolation()
		body.linear_velocity=restored_velocity
		body.angular_velocity=restored_omega
		body.sleeping=restored_sleep
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM,restored_pose)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,restored_velocity)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,restored_omega)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,restored_sleep)
	candidate.bridge.refresh_all_states()
	candidate.terrain.configure(candidate.world,state.extent)
	if not candidate._bind_fleet_material_owners():
		candidate.free()
		return _refuse("Restored material ownership refused.")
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
	fleet = candidate.fleet
	selected_vehicle = candidate.selected_vehicle
	_slot_generations = candidate._slot_generations.duplicate()
	_body_members = candidate._body_members
	_chassis_indices = candidate._chassis_indices
	terrain = candidate.terrain
	bridge = candidate.bridge
	config = candidate.config
	environment = candidate.environment
	_bodies = candidate._bodies
	_sizes = candidate._sizes
	_presentation_style = candidate._presentation_style
	metrics.reset()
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
	for member: Dictionary in fleet:
		for connection: Dictionary in member.vehicle.topology_changed.get_connections():
			member.vehicle.topology_changed.disconnect(connection.callable)
		member.vehicle.topology_changed.connect(func() -> void: _topology_dirty = true)
	_topology_dirty = false
	# The construction seam is dynamically typed. Supply typed replacement
	# arrays, and do not clear arrays now shared by the adopted live owner.
	var retired_fleet: Array[Dictionary] = []
	var retired_bodies: Array[RigidBody2D] = []
	candidate.fleet = retired_fleet
	candidate._body_members = PackedInt32Array()
	candidate._chassis_indices = PackedInt32Array()
	candidate.world = null
	candidate.viewport = null
	candidate.vehicle = null
	candidate.equipment = null
	candidate.objects = null
	candidate.terrain = null
	candidate.bridge = null
	candidate._bodies = retired_bodies
	_render_revision = -1
	set_view(restored_view)
	refresh_render(true)
	return true

func close() -> void:
	clear_actions()
	if bridge != null: bridge.shutdown()
	for member: Dictionary in fleet:
		if is_instance_valid(member.equipment): member.equipment.shutdown()
		if is_instance_valid(member.vehicle): member.vehicle.shutdown()
	fleet.clear()
	if is_instance_valid(objects): objects.close()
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
	_presentation_style = null
	_texture = null
	_bodies.clear()
	_sizes.clear()
	_body_members.clear()
	_chassis_indices.clear()
	selected_vehicle = 0
	_slot_generations = PackedInt32Array([0,0,0,0])

func _exit_tree() -> void:
	close()
