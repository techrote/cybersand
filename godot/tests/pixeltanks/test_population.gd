extends SceneTree

# Actual production components in one native World and one Rapier space.
# Rendering is excluded from this bounded qualification harness.
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const Bridge = preload("res://scripts/pixeltanks/pixeltanks_physics_bridge.gd")
const DT: float = 1.0 / 60.0

class PartOwner extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array
	func bodies() -> Array[RigidBody2D]:
		return [body]
	func collision_rects(_index: int) -> Array:
		return rectangles

var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func distribution(values: Array) -> Dictionary:
	if values.is_empty(): return {}
	var sorted: Array = values.duplicate()
	sorted.sort()
	return {"count":sorted.size(),"p50":sorted[int((sorted.size()-1)*0.50)],
		"p95":sorted[int((sorted.size()-1)*0.95)],"p99":sorted[int((sorted.size()-1)*0.99)],
		"maximum":sorted.back()}

func inventory(world: Variant, extent: Vector2i, material: int) -> int:
	var snapshot: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO,extent)
	return PackedByteArray(snapshot.get("cells",PackedByteArray())).count(material)

func create_case(population: int, material: int, machinery: bool, model: String = "") -> Dictionary:
	var extent := Vector2i(1024,512) if machinery else Vector2i(512,512)
	var world: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	if not world.diagnostic_reset({"mechanical_world":true,"workbench":true,
			"extent":extent,"workers":1,"telemetry":false,"wave_flow":false}): return {}
	world.set_simulation_window_enabled(false)
	world.set_cadence_lod_enabled(false)
	if not world.diagnostic_fill_rect(Vector2i(0,320),Vector2i(extent.x,8),1): return {}
	if not world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(2,320),1): return {}
	if not world.diagnostic_fill_rect(Vector2i(extent.x-2,0),Vector2i(2,320),1): return {}
	if machinery:
		# Identical cells for both populations; only machine count changes.
		for index: int in range(4):
			if not world.diagnostic_fill_rect(Vector2i(160+index*220,300),Vector2i(64,20),2): return {}
	else:
		if not world.diagnostic_fill_rect(Vector2i(2,312),Vector2i(extent.x-4,8),material): return {}
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var vehicles: Array[Node2D] = []
	var apparatus: Array[Node2D] = []
	var bodies: Array[RigidBody2D] = []
	var sizes := PackedVector2Array()
	var parts: Array = []
	var owner_definitions: Array = []
	for actor: int in range(population):
		var vehicle: Node2D = Vehicle.new()
		viewport.add_child(vehicle)
		var model_id: String = model if not model.is_empty() else ("terraformer" if machinery else "scout")
		var definition: Dictionary = Definitions.entry(model_id,"sampled")
		var position := Vector2(100+actor*220,280)
		if vehicle.configure(definition,position,viewport.world_2d.space) != OK:
			viewport.free()
			return {}
		var equipment: Node2D = Equipment.new()
		viewport.add_child(equipment)
		if equipment.configure(vehicle.chassis_body(),definition.equipment,viewport.world_2d.space,actor+1) != OK:
			viewport.free()
			return {}
		var own: Array[RigidBody2D] = vehicle.bodies()
		own.append_array(equipment.bodies())
		equipment.exclude_assembly_bodies(own)
		vehicle.register_equipment_bodies(equipment.bodies())
		for part_index: int in range(vehicle.bodies().size()):
			var part := PartOwner.new()
			part.body = vehicle.bodies()[part_index]
			part.rectangles = vehicle.collision_rects(part_index)
			parts.append(part)
		for part_index: int in range(equipment.bodies().size()):
			var part := PartOwner.new()
			part.body = equipment.bodies()[part_index]
			part.rectangles = equipment.collision_rects(part_index)
			parts.append(part)
		bodies.append_array(own)
		sizes.append_array(vehicle.body_sizes())
		sizes.append_array(equipment.body_sizes())
		vehicles.append(vehicle)
		apparatus.append(equipment)
	for index: int in range(parts.size()):
		owner_definitions.append({"instance_id":index+1,
			"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}})
	var bridge = Bridge.new()
	if bridge.initialize(viewport.world_2d.space,bodies,sizes) != OK:
		viewport.free()
		return {}
	if bridge.configure_instances(owner_definitions,parts,1) != OK:
		bridge.shutdown()
		viewport.free()
		return {}
	if not world.mechanical_refresh_coupling():
		bridge.shutdown()
		viewport.free()
		return {}
	if not bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles()):
		bridge.shutdown()
		viewport.free()
		return {}
	bridge.process_hard_surface_collider_budget(4096,0)
	var terrain = Terrain.new()
	terrain.configure(world,extent)
	return {"world":world,"extent":extent,"viewport":viewport,"vehicles":vehicles,
		"apparatus":apparatus,"bodies":bodies,"bridge":bridge,"terrain":terrain,
		"revision":int(world.get_hard_surface_revision()),"tick":0,"failed":"",
		"step_ms":[],"native_ms":[],"material_ms":[],"physics_ms":[],
		"native_contacts":0,"native_displaced":0,"maximum_tool_commands":0}

func advance_case(value: Dictionary, count: int, action: Dictionary, track_ruts: bool = false) -> void:
	for step: int in range(count):
		if not str(value.failed).is_empty(): return
		var started: int = Time.get_ticks_usec()
		for index: int in range(value.vehicles.size()):
			value.vehicles[index].advance(action,DT,Callable(value.terrain,"probe"))
			value.apparatus[index].advance(action,DT)
		var drives: Array[bool] = []
		drives.resize(value.bodies.size())
		drives.fill(absf(float(action.get("drive",0.0)))>0.001 or bool(action.get("tool",false)))
		var preview: Dictionary = value.bridge.preview_sample(drives)
		if preview.is_empty() or not value.world.mechanical_prepare_occupancy(
				preview.states,preview.geometry,preview.bodies,preview.session,preview.epoch):
			value.failed = "occupancy admission"
			return
		var material_start: int = Time.get_ticks_usec()
		var commands: int = 0
		for equipment: Node2D in value.apparatus:
			var requests: Array = equipment.material_requests()
			commands += requests.size()
			if commands>8:
				value.failed = "global material command budget"
				return
			for receipt: Dictionary in value.terrain.apply_requests(requests):
				equipment.accept_material_receipt(receipt)
		value.maximum_tool_commands = maxi(int(value.maximum_tool_commands),commands)
		if track_ruts:
			# Matched single-machine surface cases only.
			var observation: Dictionary = value.vehicles[0].refresh_observation()
			value.terrain.apply_track_contacts(value.vehicles[0].wheel_contacts(),
				float(action.get("drive",0.0)),float(observation.get("effective_gravity_multiplier",1.0)))
		var material_ms: float = float(Time.get_ticks_usec()-material_start)/1000.0
		var sample: Dictionary = value.bridge.pack_sample(drives)
		if sample.is_empty() or not value.world.prepare_workbench_coupling(
				sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):
			value.failed = "final mechanical admission"
			return
		if not value.world.simulation_tick():
			value.failed = str(value.world.get_last_tick_error())
			return
		value.tick = int(value.tick)+1
		var packet: Dictionary = value.world.workbench_coupling_results()
		value.bridge.apply_packet(value.tick,packet)
		if not bool(value.bridge.last_application.get("accepted",false)):
			value.failed = str(value.bridge.last_application.get("refusal","packet"))
			return
		for row: Dictionary in value.bridge.last_application.get("bodies",[]):
			if row.has("refusal"):
				value.failed = str(row.refusal)
				return
		for row: Dictionary in packet.get("rows",[]):
			value.native_contacts = int(value.native_contacts)+int(row.get("contacts",0))
			value.native_displaced = int(value.native_displaced)+int(row.get("displaced",0))
		var revision: int = value.world.get_hard_surface_revision()
		if revision != int(value.revision):
			if not value.bridge.queue_hard_surface_chunk_snapshot(value.world.get_hard_surface_chunk_rectangles()):
				value.failed = "collider snapshot"
				return
			value.bridge.process_hard_surface_collider_budget(4096,0)
			value.revision = revision
		value.bridge.step()
		for vehicle: Node2D in value.vehicles:
			vehicle.complete_step()
		for body: RigidBody2D in value.bodies:
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			if not pose.is_finite() or not velocity.is_finite():
				value.failed = "nonfinite body"
				return
		value.step_ms.append(float(Time.get_ticks_usec()-started)/1000.0)
		value.native_ms.append(float(value.world.get_simulation_time_ms()))
		value.material_ms.append(material_ms)
		value.physics_ms.append(float(value.bridge.last_step_time_ms()))

func finish_case(value: Dictionary, label: String) -> Dictionary:
	var joints: int = 0
	var positions: Array = []
	var observations: Array = []
	for index: int in range(value.vehicles.size()):
		var vehicle: Dictionary = value.vehicles[index].refresh_observation()
		var equipment: Dictionary = value.apparatus[index].refresh_observation()
		joints += int(vehicle.get("joint_count",0))+int(equipment.get("joint_count",0))
		positions.append(vehicle.get("position",Vector2.ZERO))
		observations.append({"vehicle":vehicle,"equipment":equipment})
	var telemetry: Dictionary = value.terrain.telemetry()
	var result := {"case":label,"population":value.vehicles.size(),"ticks":value.tick,
		"extent":str(value.extent),"body_count":value.bodies.size(),"joint_count":joints,
		"hard_collider_count":value.bridge.hard_surface_shape_count(),
		"native_contacts":value.native_contacts,"native_overlap_displaced":value.native_displaced,
		"tool_transfer_totals":telemetry.totals,"maximum_tool_commands":value.maximum_tool_commands,
		"step_ms":distribution(value.step_ms),"native_ms":distribution(value.native_ms),
		"material_ms":distribution(value.material_ms),"physics_ms":distribution(value.physics_ms),
		"positions":positions,"observations":observations,"fault":value.failed,
		"scope":"shared actual native World and Rapier; rendering excluded; hosted-runner measurement"}
	expect(str(value.failed).is_empty(),label+" runs without refusal: "+str(value.failed))
	expect(value.terrain.history().size()<=240,label+" bounded material history")
	var references: Array[RigidBody2D] = value.bodies.duplicate()
	value.bridge.shutdown()
	for equipment: Node2D in value.apparatus: equipment.shutdown()
	for vehicle: Node2D in value.vehicles: vehicle.shutdown()
	value.viewport.free()
	for body: RigidBody2D in references:
		expect(not is_instance_valid(body),label+" physical body retired")
	return result

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	if not ClassDB.class_exists("CyberNativeCellWorld") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		expect(false,"source-matched native and actual Rapier available")
		_finish(started)
		return
	for material: int in [1,2,9,103]:
		var value: Dictionary = create_case(1,material,false)
		expect(not value.is_empty(),"surface fixture constructed "+str(material))
		if value.is_empty(): continue
		var before_sand: int = inventory(value.world,value.extent,2)
		var witness: Dictionary = value.terrain.probe(Vector2(200,280),Vector2(200,340))
		expect(bool(witness.get("hit",false)) and int(witness.get("material_id",-1))==material,
			"actual native surface identity "+str(material))
		advance_case(value,180,{})
		var start_x: float = value.vehicles[0].refresh_observation().position.x
		advance_case(value,180,{"drive":1.0},true)
		var final_x: float = value.vehicles[0].refresh_observation().position.x
		expect(inventory(value.world,value.extent,2)==before_sand,"surface traversal conserves Sand "+str(material))
		var row: Dictionary = finish_case(value,"surface_"+str(material))
		row["contact_model"] = witness
		row["drive_distance"] = final_x-start_x
		row["material_name"] = {1:"Wall",2:"Sand",9:"Ice",103:"RawClay"}[material]
		row["clay_semantics"] = "RawClay103 is immobile Solid; no cohesive deformation claim" if material==103 else ""
		rows.append(row)
		await process_frame
	for population: int in [1,4]:
		var value: Dictionary = create_case(population,2,true)
		expect(not value.is_empty(),"shared population constructed "+str(population))
		if value.is_empty(): continue
		var before_sand: int = inventory(value.world,value.extent,2)
		advance_case(value,120,{})
		advance_case(value,600,{"drive":0.4,"tool":true,"equipment_axis":Vector3(0.0,0.4,0.0)})
		var after_sand: int = inventory(value.world,value.extent,2)
		var cargo: Dictionary = value.terrain.cargo_state()
		var held: int = 0
		for bank: Dictionary in cargo.get("buckets",[]): held += int(bank.get("remaining",0))
		expect(after_sand+held==before_sand,"shared population exact Sand plus cargo "+str(population))
		expect(int(value.tick)==720,"shared population completes720 semantic ticks "+str(population))
		var row: Dictionary = finish_case(value,"population_"+str(population))
		row["initial_sand"] = before_sand
		row["final_sand_plus_cargo"] = after_sand+held
		row["track_ruts"] = false
		row["material_workload"] = "actual blade requests plus native moving-boundary displacement"
		rows.append(row)
		await process_frame
	_finish(started)

func _finish(started: int) -> void:
	print("PIXELTANKS_POPULATION_RESULT "+JSON.stringify({"schema":1,"checks":checks,
		"failures":failures,"rows":rows,"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"owner_hardware":false,"render_fps":null,"peak_process_rss_bytes":null}))
	quit(0 if failures.is_empty() else 1)
