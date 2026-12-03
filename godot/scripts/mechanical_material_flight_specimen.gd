extends RefCounted

# A deliberately bounded convergence specimen: native ObjectShard Wood and
# terrain, the production owner, and the unchanged donor flight force model.
# Authored aerodynamic regions classify native material provenance; they never
# duplicate inventory or substitute aircraft support/linkage authority.
const MaterialOwner = preload("res://scripts/mechanical_material_consumer_owner.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const DT: float = 1.0 / 60.0
const EXTENT := Vector2i(256, 256)
const ORIGIN := Vector2i(40, 120)
const WING := Rect2i(12, 0, 13, 13)
const TAIL := Rect2i(0, 2, 7, 9)
const FUSELAGE := Rect2i(0, 5, 36, 3)
const CONTROL_CELL := Vector2i(18, 6)
const INITIAL_WOOD: int = 280

var owner: RefCounted
var adapter: RefCounted
var native: Object
var elapsed: float = 0.0
var last: Dictionary = {}
var worker_count: int = 1
var segment_count: int = 4
var erased_cells: int = 0
var _view: SubViewport
var _host: Node2D
var _retired: bool = true
var _failed: bool = false
var _launched: bool = false
var _bound_revision: int = 0
var _geometry: Array = []
var _controllers: Dictionary = {}
var _material_cache: Dictionary = {}
var _gravity: float = 30.0
var _aerodynamics: bool = true
var _wind_enabled: bool = true


func initialize(tree: SceneTree, workers: int = 1, segments: int = 4,
		gravity: float = 30.0, aerodynamics: bool = true, wind: bool = true) -> Dictionary:
	if not _retired or owner != null or workers not in [1, 2, 4, 6] or segments not in [1, 2, 4, 6, 8] \
		or not Commands.number(gravity, 0.0, 1000.0):
		return {"ok": false, "reason": "material_flight_configuration"}
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not ClassDB.class_exists(&"CyberNativeCellWorld"):
		return {"ok": false, "reason": "native_owner_thread_required"}
	_retired = false
	worker_count = workers
	segment_count = segments
	_gravity = gravity
	_aerodynamics = aerodynamics
	_wind_enabled = wind
	_view = SubViewport.new()
	_view.world_2d = World2D.new()
	tree.root.add_child(_view)
	PhysicsServer2D.space_set_active(_view.world_2d.space, false)
	_host = Node2D.new()
	_view.add_child(_host)
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not native.diagnostic_reset({"extent": EXTENT, "workbench": true, "workers": workers}):
		return _fault("native_world", {})
	native.set_simulation_window_enabled(false)
	if not native.diagnostic_fill_rect(Vector2i(0, 216), Vector2i(256, 8), 1) or not native.simulation_tick():
		return _fault("native_terrain", {})
	owner = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(_host, native, Rect2i(Vector2i.ZERO, EXTENT), gravity)
	if not admitted.get("accepted", false):
		return _fault("material_owner", admitted)
	var authored: int = 0
	for y: int in range(13):
		for x: int in range(36):
			var cell := Vector2i(x, y)
			if not WING.has_point(cell) and not TAIL.has_point(cell) and not FUSELAGE.has_point(cell):
				continue
			var edit: Dictionary = native.object_shard_edit_cell(ORIGIN + cell, 7, 170, 0, 400)
			if not edit.get("ok", false):
				return _fault("native_airframe_authoring", edit)
			authored += 1
	if authored != INITIAL_WOOD:
		return _fault("native_authoring_census", {"authored": authored})
	var synced: Dictionary = synchronize()
	if not synced.get("ok", false):
		return synced
	last = {"ok": true, "family": "material_glider", "mechanical_steps": 0,
		"native_tick": native.get_tick_index(), "elapsed": elapsed, "erased_cells": erased_cells,
		"active_bodies": snapshot().body_ids.size(), "scope": scope()}
	return last.duplicate(true)


func _profile() -> Dictionary:
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.gravity = _gravity
	profile.max_thrust = 0.0
	profile.aero_scale = 0.1 if _aerodynamics else 0.0
	profile.max_acceleration = 120.0
	profile.max_angular_acceleration = 20.0
	profile.angular_damping = 1.2
	profile.torque = 6000.0
	profile.body_drag_area = 36.0
	profile.surfaces[0].area = WING.size.x * WING.size.y
	profile.surfaces[0].camber = 0.5
	profile.surfaces[1].area = TAIL.size.x * TAIL.size.y
	return profile


func synchronize() -> Dictionary:
	if _retired or _failed:
		return {"ok": false, "reason": "material_flight_lifecycle"}
	var result: Dictionary = owner.synchronize_population()
	if not result.get("accepted", false):
		return _fault("material_population", result)
	var roster: Dictionary = owner.roster_status()
	if int(roster.roster_revision) != _bound_revision:
		if adapter != null:
			adapter.retire()
		adapter = null
		_geometry.clear()
		if not roster.body_ids.is_empty():
			adapter = Adapter.new()
			var bound: Dictionary = adapter.bind(owner, owner.capture_for_commands, owner.consumer_identity)
			if not bound.get("ok", false):
				return _fault("material_consumer_binding", {"binding": bound, "capture": owner.capture_for_commands()})
			_geometry = owner.consumer_configuration().bodies.duplicate(true)
		_bound_revision = int(roster.roster_revision)
	var retained: Dictionary = {}
	for id: int in roster.body_ids:
		retained[id] = true
		if not _controllers.has(id):
			var controller: RefCounted = Flight.new()
			if not controller.configure(_profile()):
				return _fault("material_flight_profile", {})
			_controllers[id] = controller
	for id: Variant in _controllers.keys():
		if not retained.has(id):
			_controllers[id].cancel()
			_controllers.erase(id)
			_material_cache.erase(id)
	return {"ok": true, "reason": "native_geometry_and_roster_current", "roster_revision": _bound_revision}


func _material(shard: Dictionary) -> Dictionary:
	var id: int = int(shard.id)
	var identity: Array = [shard.body_generation, shard.material_revision, shard.geometry_revision]
	if _material_cache.has(id) and _material_cache[id].identity == identity:
		return _material_cache[id].value.duplicate(true)
	var regions: Array = []
	var has_control: bool = false
	var fuselage_cells: int = 0
	for entry: Array in [["main_wing", WING], ["tail", TAIL]]:
		var region: Rect2i = entry[1]
		var count: int = 0
		var sum := Vector2.ZERO
		for cell: int in range(shard.roles.size()):
			if int(shard.roles[cell]) != 1 or int(shard.materials[cell]) != 7:
				continue
			var local := Vector2i(cell % int(shard.width), cell / int(shard.width))
			var provenance: Vector2i = Vector2i(int(shard.origin_x), int(shard.origin_y)) + local - ORIGIN
			if provenance == CONTROL_CELL:
				has_control = true
			if entry[0] == "main_wing" and FUSELAGE.has_point(provenance):
				fuselage_cells += 1
			if region.has_point(provenance):
				count += 1
				sum += Vector2(local) + Vector2(0.5, 0.5)
		regions.append({"id": entry[0], "area_fraction": float(count) / (region.size.x * region.size.y),
			"center": sum / count if count > 0 else Vector2(float(shard.com_x), float(shard.com_y))})
	var value: Dictionary = {"aerodynamic_surfaces": regions, "control_authority": 1.0 if has_control else 0.0,
		"propulsion_fraction": 0.0, "body_drag_area": float(fuselage_cells) / FUSELAGE.size.y}
	_material_cache[id] = {"identity": identity, "value": value.duplicate(true), "profile_current": false}
	return value


func _air(position: Vector2, time: float) -> Dictionary:
	# Caller-owned analytic field. Sampling follows actual native-derived surface
	# centroids and mechanical consumed time, with no second atmosphere clock.
	var wind := Vector2.ZERO
	if _wind_enabled:
		wind = Vector2(1.5 * sin(position.y / 80.0 + time * 0.2), 0.3 * sin(position.x / 60.0))
	return {"valid": true, "density": 1.0, "wind": wind}


func turn(controls: Dictionary) -> Dictionary:
	if _retired or _failed or not Commands.number(controls.get("drive", 0.0), -1.0, 1.0) \
		or not Commands.number(controls.get("steer", 0.0), -1.0, 1.0) or not controls.get("brake", false) is bool:
		return {"ok": false, "reason": "material_flight_controls_or_lifecycle"}
	var start: int = Time.get_ticks_usec()
	var synced: Dictionary = synchronize()
	if not synced.get("ok", false):
		return synced
	var admitted: Dictionary = owner.begin_interval(segment_count)
	if not admitted.get("accepted", false):
		return _fault("material_flight_interval", admitted)
	var plans: Array = []
	var contacts: int = 0
	var terrain_contacts: int = 0
	var terrain_impulse := Vector2.ZERO
	for segment: int in range(segment_count):
		var prepared: Dictionary = owner.prepare_segment()
		if not prepared.get("accepted", false):
			return _fault("material_flight_preparation", prepared)
		if adapter != null:
			var sample: Dictionary = adapter.sample()
			if not sample.get("ok", false):
				return _fault("material_flight_sample", {"sample": sample, "capture": owner.capture_for_commands()})
			var material_frame: Dictionary = owner.consumer_material_frame()
			var by_id: Dictionary = {}
			for shard: Dictionary in material_frame.shards:
				if shard.get("has_body", false):
					by_id[int(shard.id)] = shard
			var intents: Array = []
			plans.clear()
			for id: int in sample.snapshot.body_ids:
				var body: Dictionary = sample.bodies[id]
				var pose: Transform2D = body.pose
				var material: Dictionary = _material(by_id[id])
				var motion: Dictionary = {"position": pose.origin, "velocity": body.velocity,
					"angle": pose.get_rotation(), "angular_velocity": body.omega, "mass": body.mass,
					"inertia": body.inertia, "center_of_mass": body.com}
				var controller: RefCounted = _controllers[id]
				if not _material_cache[id].profile_current:
					var profile: Dictionary = controller.configuration()
					if not is_equal_approx(profile.body_drag_area, material.body_drag_area):
						var continuation: Dictionary = controller.continuation_state()
						profile.body_drag_area = material.body_drag_area
						if not controller.configure(profile) or not controller.restore_continuation(continuation):
							return _fault("material_fuselage_geometry", {})
					_material_cache[id].profile_current = true
				var command_time: float = elapsed + float(owner.interval_status().consumed_delta)
				var air: Dictionary = _air(pose.origin, command_time)
				air["surface_samples"] = []
				for point: Dictionary in controller.sampling_points(motion, material):
					var local_air: Dictionary = _air(point.position, command_time)
					air.surface_samples.append({"id": point.id, "density": local_air.density, "wind": local_air.wind})
				var retained_control: bool = float(material.control_authority) > 0.0
				var model: Dictionary = controller.advance(motion,
					{"thrust": 0.0, "glide": true, "powered": false,
						"torque": float(controls.get("steer", 0.0)) if retained_control else 0.0,
						"flaps": retained_control and float(controls.get("drive", 0.0)) > 0.0,
						"airbrake": retained_control and float(controls.get("drive", 0.0)) < 0.0,
						"brace": retained_control and bool(controls.get("brake", false))}, air, sample.segment_delta, material)
				var translated: Dictionary = Forces.flight(sample, id, model)
				if not translated.get("ok", false):
					return _fault("material_aerodynamic_translation", {"translation": translated, "model": model})
				intents.append_array(translated.intents)
				if not _launched:
					intents.append({"kind": "central_impulse", "body_id": id, "vector": Vector2(28.0, 0.0) * float(body.mass), "torque": 0.0})
				plans.append({"id": id, "material": material, "model": model,
					"native_material_revision": by_id[id].material_revision,
					"native_geometry_revision": by_id[id].geometry_revision})
			var delivered: Dictionary = adapter.deliver(sample.ticket, intents)
			if not delivered.get("ok", false):
				return _fault("material_flight_delivery", delivered)
		var advanced: Dictionary = owner.advance_segment()
		if not advanced.get("accepted", false):
			return _fault("material_flight_advancement", advanced)
		_launched = true
		var terrain_rids: Dictionary = {}
		for terrain: Dictionary in owner._material_terrain.values():
			if is_instance_valid(terrain.node):
				terrain_rids[terrain.node.get_rid()] = true
		for record: Dictionary in owner._material_bodies.values():
			if not record.active or not is_instance_valid(record.node):
				continue
			var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(record.node.get_rid())
			if state != null:
				contacts += state.get_contact_count()
				for contact: int in range(state.get_contact_count()):
					if terrain_rids.has(state.get_contact_collider(contact)):
						var impulse: Vector2 = state.get_contact_impulse(contact)
						if impulse.length_squared() > 0.0000000001:
							terrain_contacts += 1
							terrain_impulse += impulse
	var completed: Dictionary = owner.complete_interval()
	if not completed.get("accepted", false):
		return _fault("material_flight_native_continuation", completed)
	elapsed += DT
	synced = synchronize()
	if not synced.get("ok", false):
		return synced
	last = {"ok": true, "family": "material_glider", "mechanical_steps": snapshot().step,
		"native_tick": native.get_tick_index(), "elapsed": elapsed, "segment_count": segment_count,
		"active_bodies": snapshot().body_ids.size(), "contact_observations": contacts,
		"terrain_response_observations": terrain_contacts, "terrain_impulse": terrain_impulse,
		"erased_cells": erased_cells, "plan": {"bodies": plans}, "interval": completed,
		"turn_usec": Time.get_ticks_usec() - start,
		"consumer_cost": adapter.statistics() if adapter != null else {}, "scope": scope()}
	return last.duplicate(true)


func damage(operation: String) -> Dictionary:
	if _retired or _failed or operation not in ["erode_wing", "sever_tail"] or owner.interval_status().phase != "idle":
		return {"ok": false, "reason": "material_damage_boundary"}
	var removed: int = 0
	var receipts: Array = []
	for edit: int in range(4 if operation == "erode_wing" else 3):
		var target: Dictionary = {}
		for shard: Dictionary in owner.material_snapshot(false).get("shards", []):
			if not shard.get("has_body", false):
				continue
			for cell: int in range(shard.roles.size()):
				if int(shard.roles[cell]) != 1 or int(shard.materials[cell]) != 7:
					continue
				var local := Vector2i(cell % int(shard.width), cell / int(shard.width))
				var original: Vector2i = Vector2i(int(shard.origin_x), int(shard.origin_y)) + local - ORIGIN
				if (operation == "erode_wing" and WING.has_point(original) and original != CONTROL_CELL) \
					or (operation == "sever_tail" and original.x == 9 and original.y >= 5 and original.y < 8):
					target = {"id": int(shard.id), "cell": cell}
					break
			if not target.is_empty():
				break
		if target.is_empty():
			break
		var receipt: Dictionary = owner.request_material_action(target.id, target.cell, "erase")
		receipts.append(receipt)
		if not receipt.get("ok", false):
			return _fault("native_material_damage", {"removed": removed, "receipts": receipts})
		removed += 1
		erased_cells += 1
		var updated: Dictionary = owner.synchronize_population(false)
		if not updated.get("accepted", false):
			return _fault("damage_geometry_acknowledgement", updated)
	var synced: Dictionary = synchronize()
	if not synced.get("ok", false):
		return synced
	last["erased_cells"] = erased_cells
	last["active_bodies"] = snapshot().body_ids.size()
	last["plan"] = {}
	return {"ok": true, "operation": operation, "removed": removed, "erased_cells": erased_cells,
		"active_bodies": snapshot().body_ids.size(), "roster_revision": _bound_revision, "receipts": receipts,
		"scope": "explicit native Workbench erasure; no corrosion or complete aircraft support-law claim"}


func snapshot() -> Dictionary:
	return owner.observe() if owner != null and not _retired else {}


func geometry() -> Array:
	return _geometry.duplicate(true)


func material_snapshot(include_world: bool = true) -> Dictionary:
	return owner.material_snapshot(include_world) if owner != null and not _retired else {}


func cancel_controls() -> void:
	for controller: RefCounted in _controllers.values():
		controller.cancel()


func resources() -> Dictionary:
	return {"retained_worlds": 1 if is_instance_valid(_view) else 0,
		"bodies": owner._material_bodies.size() if owner != null else 0,
		"terrain_rids": owner._material_terrain.size() if owner != null else 0}


func retire() -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return {"ok": false, "complete": false, "reason": "owner_thread"}
	_retired = true
	if adapter != null:
		adapter.retire()
	cancel_controls()
	if owner != null:
		owner.shutdown()
		if owner._material_retirement_pending or owner._initialized:
			return {"ok": true, "complete": false, "reason": "material_owner_retirement_pending"}
	if is_instance_valid(_view):
		_view.free()
	_view = null
	_host = null
	native = null
	_controllers.clear()
	_material_cache.clear()
	_geometry.clear()
	return {"ok": true, "complete": true, "reason": "material_flight_retired"}


func _fault(reason: String, detail: Dictionary) -> Dictionary:
	_failed = true
	last = {"ok": false, "reason": reason, "detail": detail.duplicate(true),
		"interval": owner.interval_status() if owner != null else {},
		"recovery": "create a fresh World; committed material and mechanical evolution cannot be rolled back"}
	return last.duplicate(true)


func scope() -> String:
	return "Native Wood glider: surviving-cell aerodynamic regions, actual gravity, geometry and mass changes, continuing fragments and terrain contact. Erasure is an explicit material edit. Full PixelFlyers support/linkage and atmosphere application remain separate."
