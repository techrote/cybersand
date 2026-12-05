extends RefCounted
## Same-space Workbench particle owner. Main alone advances physics.
const RADIUS_SETTING := "physics/rapier/fluid/fluid_particle_radius_2d"
const WORLD_RADIUS_META: StringName = &"cybersand_salva_particle_radius"
const WORLD_BOUNDARY_FORCE_META: StringName = &"cybersand_salva_boundary_force_coefficient"
const WORLD_ADMISSION_OWNERS_META: StringName = &"cybersand_salva_admission_owners"
const MAX_PARTICLES := 8192
const MAX_ADMISSION := 2048
var particle_limit := 2048
var density := 1000.0
# Genuine selected-backend XSPH effect. Not native Water chemistry or SI tuning.
var viscosity_coefficient := 0.1
var mechanical_segments := 4
var displaced := 0
# 0 keeps the backend default. Salva core sets the coarse boundary layer so
# the particles sample block walls, not exact pixel-run terrain.
var collision_mask := 0
var collision_layer := 0
# Optional point test (Callable(point, radius) -> bool) that refuses admission
# inside the coarse liquid boundary.
var admission_blocker: Callable
var _parent: Node
var _bridge: CyberRapierOwnedSession
var _world: World2D
var _fluid: Node2D
var _space := RID()
var _native_generation := -1
var _owner_generation := -1
var _extent := Vector2i.ZERO
var _radius := 4.0
var _authority := "external"
var _enabled := false
var _fault := ""
var _points := PackedVector2Array()
var _expected_count := 0
var _population_revision := 0
var _pending: Dictionary = {}
var _retirement: Dictionary = {}
var _next_ticket := 1
var _prepared_step := -1
var _observed_step := -1
var _steps := 0
var _advanced_seconds := 0.0
var _created := 0
var _removed := 0
var _refused := 0
var _last_observation_usec := 0
var _last_admission_usec := 0
var _terrain_revision := -1
var _handoff: Dictionary = {}

static func create_workbench_world(radius: float = 4.0) -> World2D:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not is_finite(radius) or radius <= 0.0 or radius > 32.0:
		return null
	var previous: Variant = ProjectSettings.get_setting(RADIUS_SETTING, null)
	ProjectSettings.set_setting(RADIUS_SETTING, radius)
	var world := World2D.new()
	var space: RID = world.space # Force lazy construction inside the scope.
	ProjectSettings.set_setting(RADIUS_SETTING, previous)
	if not space.is_valid(): return null
	world.set_meta(WORLD_RADIUS_META, radius)
	world.set_meta(WORLD_BOUNDARY_FORCE_META, ProjectSettings.get_setting("physics/rapier/fluid/fluid_boundary_coefficient",0.00001))
	return world

static func create_world(radius: float = 4.0) -> World2D:
	return create_workbench_world(radius)

static func radius_for(parent: Node) -> float:
	if not is_instance_valid(parent): return -1.0
	var world: World2D = parent.get_world_2d() if parent is CanvasItem else parent.get_viewport().world_2d
	return float(world.get_meta(WORLD_RADIUS_META, 20.0)) if world != null else -1.0

func bind(parent: Node, bridge: CyberRapierOwnedSession, native_generation: int,
		extent: Vector2i, actual_space_radius: float = 4.0,
		authority_domain: String = "external") -> Dictionary:
	if not _on_main_thread(): return _refuse("main_thread_required")
	if _bridge != null or is_instance_valid(_fluid): return _refuse("already_bound")
	if not is_instance_valid(parent) or not parent.is_inside_tree() or bridge == null \
		or not bridge.is_initialized() or native_generation < 0 or extent.x < 1 or extent.y < 1 \
		or not is_finite(actual_space_radius) or actual_space_radius <= 0.0 or actual_space_radius > 32.0 \
		or authority_domain not in ["external", "native_transfer"]:
		return _refuse("binding_arguments")
	var world: World2D = parent.get_world_2d() if parent is CanvasItem else parent.get_viewport().world_2d
	if world == null or not world.space.is_valid() or world.space != bridge.physics_space():
		return _refuse("same_owned_workbench_space_required")
	if not ClassDB.class_exists(&"Fluid2D") or not ClassDB.class_exists(&"RapierPhysicsServer2D") \
		or str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) != "Rapier2D":
		return _refuse("selected_fluid_runtime_unavailable")
	for method: StringName in [&"get_points", &"get_velocities", &"add_points_and_velocities", &"delete_points"]:
		if not ClassDB.class_has_method(&"Fluid2D", method): return _refuse("selected_fluid_method_" + str(method))
	if absf(radius_for(parent) - actual_space_radius) > 0.0001: return _refuse("actual_space_radius_mismatch")
	_parent = parent
	_bridge = bridge
	_world = world
	_space = world.space
	_native_generation = native_generation
	_owner_generation = bridge.generation()
	_extent = extent
	_radius = actual_space_radius
	_authority = authority_domain
	_observed_step = bridge.manual_step_count()
	_enabled = false
	_fault = ""
	_points = PackedVector2Array()
	_expected_count = 0
	_population_revision = 0
	_pending = {}
	_retirement = {}
	_next_ticket = 1
	_prepared_step = -1
	_steps = 0
	_advanced_seconds = 0.0
	_created = 0
	_removed = 0
	_refused = 0
	_terrain_revision = -1
	_register_admission_owner()
	return _receipt("bound")

func _register_admission_owner() -> void:
	var owners: Dictionary = _world.get_meta(WORLD_ADMISSION_OWNERS_META,{})
	owners[get_instance_id()] = weakref(self)
	_world.set_meta(WORLD_ADMISSION_OWNERS_META,owners)

func _unregister_admission_owner() -> void:
	if _world == null: return
	var owners: Dictionary = _world.get_meta(WORLD_ADMISSION_OWNERS_META,{})
	owners.erase(get_instance_id())
	if owners.is_empty(): _world.remove_meta(WORLD_ADMISSION_OWNERS_META)
	else: _world.set_meta(WORLD_ADMISSION_OWNERS_META,owners)

# A Water authoring gesture and a native transfer are separate quantity owners,
# but both occupy this same physical space. Read their completed cached points
# only on admission; never add a second backend readback or a per-step copy.
func _seed_occupied_positions(buckets: Dictionary, spacing: float) -> bool:
	for point: Vector2 in _points: _bucket_insert(buckets,point,spacing)
	var owners: Dictionary = _world.get_meta(WORLD_ADMISSION_OWNERS_META,{})
	var stale: Array = []
	for identity: Variant in owners:
		var reference: WeakRef = owners[identity] as WeakRef
		var peer: RefCounted = reference.get_ref() if reference != null else null
		if peer == null:
			stale.append(identity)
			continue
		if peer == self: continue
		if peer._world != _world or peer._space != _space:
			stale.append(identity)
			continue
		if not peer._binding_current() or peer._native_generation != _native_generation \
				or not peer._fault.is_empty() or peer._prepared_step >= 0 \
				or (not peer._points.is_empty() and peer._observed_step != _bridge.manual_step_count()):
			return false
		# Pending deletions remain occupied until their completed observation.
		for point: Vector2 in peer._points: _bucket_insert(buckets,point,spacing)
		# A newly rebound owner can still hold its value handoff before restore.
		# Reserve those positions until the same synchronous handoff completes.
		if not peer._handoff.is_empty() and peer._expected_count == 0:
			for point: Vector2 in peer._handoff.positions: _bucket_insert(buckets,point,spacing)
	for identity: Variant in stale: owners.erase(identity)
	_world.set_meta(WORLD_ADMISSION_OWNERS_META,owners)
	return true

func set_enabled(value: bool) -> Dictionary:
	if not _on_main_thread(): return _refuse("main_thread_required")
	if value:
		if not _binding_current(): return _refuse("workbench_physical_owner_unavailable")
		if not _fault.is_empty(): return _refuse(_fault)
		if not _enabled and _expected_count == 0 and _pending.is_empty(): _observed_step = _bridge.manual_step_count()
		_enabled = true
		return _receipt("enabled")
	if has_owned_liquid(): return _refuse("clear_particle_liquid_and_complete_its_retirement_first")
	_enabled = false
	_retire_empty_fluid()
	return _receipt("disabled")

func is_enabled() -> bool:
	return _enabled

func has_owned_liquid() -> bool:
	return _expected_count > 0 or not _pending.is_empty() or not _handoff.is_empty() \
		or (not _fault.is_empty() and is_instance_valid(_fluid))

func _binding_current() -> bool:
	return _on_main_thread() and is_instance_valid(_parent) and _parent.is_inside_tree() \
		and _bridge != null and _bridge.is_initialized() and _world != null \
		and _bridge.generation() == _owner_generation and _bridge.physics_space() == _space \
		and _world.space == _space

func _ensure_fluid() -> bool:
	if is_instance_valid(_fluid): return true
	if not is_finite(density) or density <= 0.0 or not is_finite(viscosity_coefficient) or viscosity_coefficient < 0.0 or viscosity_coefficient > 1.0:
		_fault = "fluid_property_range"
		return false
	if viscosity_coefficient > 0.0 and not ClassDB.class_exists(&"FluidEffect2DViscosityXSPH"):
		_fault = "selected_viscosity_runtime_unavailable"
		return false
	# Fluid2D copies this setting but cannot retune an existing space.
	var previous: Variant = ProjectSettings.get_setting(RADIUS_SETTING, null)
	ProjectSettings.set_setting(RADIUS_SETTING, _radius)
	_fluid = ClassDB.instantiate(&"Fluid2D") as Node2D
	ProjectSettings.set_setting(RADIUS_SETTING, previous)
	if _fluid == null:
		_fault = "fluid_creation_failed"
		return false
	_fluid.name = "WorkbenchSalvaLiquid"
	_fluid.set_as_top_level(true)
	_fluid.transform = Transform2D.IDENTITY
	_fluid.set("density", density)
	_fluid.set("debug_draw", false)
	_fluid.set("lifetime", 0.0)
	_parent.add_child(_fluid)
	if viscosity_coefficient > 0.0:
		var viscosity: Resource = ClassDB.instantiate(&"FluidEffect2DViscosityXSPH")
		viscosity.set("fluid_viscosity_coefficient",viscosity_coefficient)
		viscosity.set("boundary_adhesion_coefficient",0.0)
		var effects: Array[Resource] = [viscosity]
		_fluid.set("effects",effects)
	_fluid.set_process(false)
	_fluid.set_physics_process(false)
	if collision_mask > 0:
		_fluid.set("collision_layer", collision_layer)
		_fluid.set("collision_mask", collision_mask)
	if _fluid.get_world_2d() != _world or absf(float(_fluid.get("radius")) - _radius) > 0.0001:
		_fault = "fluid_space_or_radius_mismatch"
		return false
	return true

func set_collision_groups(layer: int, mask: int) -> void:
	collision_layer = layer
	collision_mask = mask
	if is_instance_valid(_fluid):
		_fluid.set("collision_layer", layer if mask > 0 else 1)
		_fluid.set("collision_mask", mask if mask > 0 else 1)

# Lifts particles out of newly solid boundary rectangles (Sand landing on the
# liquid). The backend has no in-place move (set_points_and_velocities
# appends, measured 2026-12-05, and delete_points takes effect at the next
# step), so a lift is a relocation: lifted copies are added now, just above
# their rectangle and with no downward speed, and the covered originals are
# retired through the ordinary deferred retirement. The count is unchanged
# after the next step. Returns -1 when the population cannot mutate now (the
# caller keeps the rectangles for later), else the number lifted.
func displace_out_of(rectangles: Array[Rect2], transfer_idle: bool = false, solid_query: Callable = Callable()) -> int:
	if not is_instance_valid(_fluid): return 0
	if not _mutation_ready(): return -1
	# A replaced collider packet may supersede several previous packets. Test
	# the current installed geometry, rather than accumulating stale additions.
	var hits := PackedInt32Array()
	for index: int in range(_points.size()):
		var point: Vector2 = _points[index]
		var blocked := false
		if solid_query.is_valid():
			blocked = bool(solid_query.call(point, _radius))
		else:
			for rectangle: Rect2 in rectangles:
				var closest := point.clamp(rectangle.position, rectangle.end)
				if point.distance_squared_to(closest) < _radius * _radius:
					blocked = true
					break
		if blocked: hits.append(index)
	if hits.is_empty(): return 0
	# A native journal's external debit/return is exclusive. Only the idle
	# journal permits an internal same-quantity relocation.
	if _authority == "native_transfer" and not transfer_idle: return -1
	var velocities: PackedVector2Array = _fluid.call("get_velocities")
	if velocities.size() != _points.size(): return -1
	var spacing: float = _radius * 1.75
	var buckets: Dictionary = {}
	if not _seed_occupied_positions(buckets, spacing): return -1
	var query := PhysicsShapeQueryParameters2D.new()
	var query_shape := CircleShape2D.new()
	query_shape.radius = _radius * 0.75
	query.shape = query_shape
	query.collision_mask = 0xffffffff
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if state == null: return -1
	var bounds := Rect2(Vector2.ONE * _radius, Vector2(_extent) - Vector2.ONE * _radius * 2.0)
	var lifted := PackedVector2Array()
	var lifted_velocities := PackedVector2Array()
	for index: int in hits:
		var point: Vector2 = _points[index]
		var found := false
		# Bounded lift, with lateral clearance alternatives. Preflight every
		# destination before mutating; an obstructed population stays owned.
		for rise: int in range(1, 17):
			for offset: int in [0, -1, 1, -2, 2]:
				var candidate := point + Vector2(float(offset) * _radius, -float(rise) * _radius)
				if not bounds.has_point(candidate) or _near_particle(buckets, candidate, spacing): continue
				if solid_query.is_valid() and bool(solid_query.call(candidate, _radius)): continue
				if not solid_query.is_valid():
					var blocked := false
					for rectangle: Rect2 in rectangles:
						if candidate.distance_squared_to(candidate.clamp(rectangle.position, rectangle.end)) < _radius * _radius:
							blocked = true
							break
					if blocked: continue
				query.transform = Transform2D(0.0, candidate)
				if not state.intersect_shape(query, 1).is_empty(): continue
				lifted.append(candidate)
				_bucket_insert(buckets, candidate, spacing)
				var velocity: Vector2 = velocities[index]
				lifted_velocities.append(Vector2(velocity.x, minf(velocity.y, 0.0)))
				found = true
				break
			if found: break
		if not found: return -2
	# add then observe then request deferred deletion; never retire first.
	var before := _expected_count
	_fluid.call("add_points_and_velocities", lifted, lifted_velocities)
	_observe()
	if not _fault.is_empty() or _points.size() != before + lifted.size():
		_quarantine("lift_admission_unconfirmed")
		return -2
	_expected_count = _points.size()
	_created += lifted.size()
	_population_revision += 1
	var token := "internal_relocation:%d:%d" % [_native_generation, _population_revision]
	var receipt: Dictionary = request_retirement(hits, _population_revision, token)
	if not receipt.get("accepted", false):
		_quarantine("lift_retirement_refused")
		return -2
	displaced += lifted.size()
	return lifted.size()

# Top (minimum y) of this population's particles within half_width of x, or
# INF when the column holds none. Uses the backend's spatial query.
func column_top(x: float, half_width: float) -> float:
	if not is_instance_valid(_fluid): return INF
	var found: Variant = _fluid.call("get_particles_in_aabb", Rect2(x - half_width, 0.0, 2.0 * half_width, float(_extent.y)))
	var top := INF
	for index: int in found:
		if index >= 0 and index < _points.size(): top = minf(top, _points[index].y)
	return top

func snapshot_positions() -> PackedVector2Array:
	return _points

# Completed-observation velocities (a backend copy; call once per tick at most).
func velocities() -> PackedVector2Array:
	return _fluid.call("get_velocities") if is_instance_valid(_fluid) else PackedVector2Array()

# Retires the particle nearest each position (within 1.5 radii). Returns the
# positions that could not be matched or retired now, for a later retry.
func retire_near(positions: PackedVector2Array) -> PackedVector2Array:
	if positions.is_empty() or not is_instance_valid(_fluid): return PackedVector2Array()
	if not _mutation_ready(): return positions
	var chosen := {}
	for point: Vector2 in positions:
		var found: Variant = _fluid.call("get_particles_in_circle", point, _radius * 1.5)
		for index: int in found:
			if not chosen.has(index):
				chosen[index] = true
				break
	if chosen.is_empty(): return PackedVector2Array()
	var indices := PackedInt32Array(chosen.keys())
	indices.sort()
	var receipt: Dictionary = request_retirement(indices, _population_revision)
	return PackedVector2Array() if receipt.get("accepted", false) else positions

func _mutation_ready() -> bool:
	return _enabled and _fault.is_empty() and _binding_current() and _prepared_step < 0 \
		and _pending.is_empty() and _bridge.manual_step_count() == _observed_step \
		and _bridge.pending_hard_surface_chunks() == 0 and _bridge.hard_surface_install_failure().is_empty()

func admit(requested: PackedVector2Array, velocity: Vector2 = Vector2.ZERO) -> Dictionary:
	if _authority != "external": return _refuse("native_transfer_population_requires_transaction")
	return _admit(requested, velocity, "")

func admit_transferred(requested: PackedVector2Array, velocity: Vector2, transfer_token: String) -> Dictionary:
	if _authority != "native_transfer" or transfer_token.is_empty(): return _refuse("native_transfer_token_required")
	return _admit(requested, velocity, transfer_token)

func _admit(requested: PackedVector2Array, velocity: Vector2, transfer_token: String) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	if not _mutation_ready(): return _refuse("population_boundary_unavailable")
	if requested.is_empty() or requested.size() > MAX_ADMISSION or not velocity.is_finite() \
		or velocity.length() > 4096.0 or not is_finite(density) or density <= 0.0:
		return _refuse("admission_arguments")
	for point: Vector2 in requested:
		if not point.is_finite(): return _refuse("nonfinite_admission")
	var limit: int = clampi(particle_limit, 1, MAX_PARTICLES)
	if _expected_count >= limit: return _refuse("particle_capacity")
	var admitted := PackedVector2Array()
	var spacing: float = _radius * 1.75
	var buckets: Dictionary = {}
	if not _seed_occupied_positions(buckets,spacing): return _refuse("peer_particle_boundary_unavailable")
	var query := PhysicsShapeQueryParameters2D.new()
	var query_shape := CircleShape2D.new()
	query_shape.radius = _radius * 0.75
	query.shape = query_shape
	query.collision_mask = 0xffffffff
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if state == null: return _refuse("owned_space_query_unavailable")
	var bounds := Rect2(Vector2(_radius, _radius), Vector2(_extent) - Vector2.ONE * _radius * 2.0)
	for point: Vector2 in requested:
		if admitted.size() >= limit - _expected_count: break
		if not bounds.has_point(point) or _near_particle(buckets, point, spacing): continue
		if admission_blocker.is_valid() and bool(admission_blocker.call(point, _radius)): continue
		query.transform = Transform2D(0.0, point)
		if not state.intersect_shape(query, 1).is_empty(): continue
		admitted.append(point)
		_bucket_insert(buckets, point, spacing)
	# External authoring permits partial admission; native escrow is all-or-none.
	if admitted.is_empty() or (not transfer_token.is_empty() and admitted.size() != requested.size()):
		return _refuse("occupied_or_capacity")
	if not _ensure_fluid(): return _refuse(_fault)
	var velocities := PackedVector2Array()
	velocities.resize(admitted.size())
	velocities.fill(velocity)
	_fluid.call("add_points_and_velocities", admitted, velocities)
	var before: int = _expected_count
	_observe()
	if not _fault.is_empty() or _points.size() != before + admitted.size():
		return _quarantine("particle_admission_unconfirmed")
	_expected_count = _points.size()
	_created += admitted.size()
	_population_revision += 1
	_last_admission_usec = Time.get_ticks_usec() - started
	var receipt: Dictionary = _receipt("admitted" if admitted.size() == requested.size() else "partially_admitted")
	receipt.merge({"requested": requested.size(), "admitted": admitted.size(),
		"refused_points": requested.size() - admitted.size(), "transfer_token": transfer_token,
		"admitted_points": admitted})
	return receipt

func _bucket_insert(buckets: Dictionary, point: Vector2, spacing: float) -> void:
	var key := Vector2i(floori(point.x / spacing), floori(point.y / spacing))
	if not buckets.has(key): buckets[key] = []
	buckets[key].append(point)

func _near_particle(buckets: Dictionary, point: Vector2, spacing: float) -> bool:
	var key := Vector2i(floori(point.x / spacing), floori(point.y / spacing))
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			for other: Vector2 in buckets.get(key + Vector2i(x, y), []):
				if point.distance_squared_to(other) < spacing * spacing: return true
	return false

func erase_disc(center: Vector2, brush_radius: float) -> Dictionary:
	if not center.is_finite() or not is_finite(brush_radius) or brush_radius <= 0.0: return _refuse("erase_arguments")
	var ids := PackedInt32Array()
	for index: int in range(_points.size()):
		if _points[index].distance_squared_to(center) <= brush_radius * brush_radius: ids.append(index)
	return erase_indices(ids, _population_revision)

func erase_region(region: Rect2) -> Dictionary:
	if not region.position.is_finite() or not region.size.is_finite() or region.size.x <= 0.0 or region.size.y <= 0.0:
		return _refuse("erase_arguments")
	var ids := PackedInt32Array()
	for index: int in range(_points.size()):
		if region.has_point(_points[index]): ids.append(index)
	return erase_indices(ids, _population_revision)

func clear() -> Dictionary:
	var ids := PackedInt32Array()
	ids.resize(_points.size())
	for index: int in range(ids.size()): ids[index] = index
	return erase_indices(ids, _population_revision)

func erase_indices(indices: PackedInt32Array, expected_revision: int) -> Dictionary:
	if _authority != "external": return _refuse("native_transfer_retirement_requires_transaction")
	return request_retirement(indices, expected_revision)

func request_retirement(indices: PackedInt32Array, expected_revision: int, transfer_token: String = "") -> Dictionary:
	if not _mutation_ready(): return _refuse("population_boundary_unavailable")
	if expected_revision != _population_revision: return _refuse("stale_particle_observation")
	if _authority == "native_transfer" and transfer_token.is_empty(): return _refuse("native_transfer_token_required")
	if indices.is_empty(): return _receipt("nothing_to_retire")
	if not is_instance_valid(_fluid): return _refuse("particle_population_unavailable")
	var seen: Dictionary = {}
	for index: int in indices:
		if index < 0 or index >= _expected_count or seen.has(index): return _refuse("retirement_indices")
		seen[index] = true
	# Indices address this frozen mutation frontier, never persistent identity.
	_pending = {"ticket": _next_ticket, "generation": _native_generation,
		"owner_generation": _owner_generation, "population_revision": _population_revision,
		"target_step": _observed_step + 1, "count": indices.size(), "transfer_token": transfer_token}
	_next_ticket += 1
	_fluid.call("delete_points", indices.duplicate())
	var receipt: Dictionary = _receipt("retirement_pending")
	receipt["retirement"] = _pending.duplicate(true)
	return receipt

# Read-only preflight lets the host check every coexisting population before
# preparing any of them. No counters, claims or prepared frontiers change here.
func can_prepare_step(native_generation: int, terrain_revision: int) -> Dictionary:
	if not _on_main_thread(): return {"accepted":false,"reason":"main_thread_required"}
	if not _enabled: return {"accepted":true,"reason":"inactive"}
	var reason := "ready"
	if not _binding_current() or native_generation != _native_generation:
		reason = "native_or_mechanical_generation_changed"
	elif not _fault.is_empty(): reason = _fault
	elif _prepared_step >= 0 or _bridge.manual_step_count() != _observed_step:
		reason = "unobserved_or_duplicate_mechanical_step"
	elif _bridge.pending_hard_surface_chunks() != 0 or not _bridge.hard_surface_install_failure().is_empty():
		reason = "terrain_not_committed"
	elif terrain_revision < 0: reason = "terrain_revision_required"
	elif mechanical_segments < 1 or mechanical_segments > 16: reason = "mechanical_segment_capacity"
	return {"accepted":reason=="ready","reason":reason,"generation":_native_generation,
		"owner_generation":_owner_generation,"target_step":_observed_step+1}

func before_step(native_generation: int, terrain_revision: int) -> Dictionary:
	var admission := can_prepare_step(native_generation,terrain_revision)
	if not admission.accepted:
		if admission.reason == "unobserved_or_duplicate_mechanical_step": return _quarantine(admission.reason)
		return _refuse(admission.reason)
	if admission.reason == "inactive": return admission
	if not _bridge.set_fluid_step_segments(get_instance_id(), mechanical_segments if _expected_count > 0 else 0):
		return _refuse("mechanical_segments_unavailable")
	_terrain_revision = terrain_revision
	_prepared_step = _observed_step + 1
	return _receipt("prepared")

func after_step(native_generation: int) -> Dictionary:
	if not _enabled: return {"accepted": true, "reason": "inactive"}
	if not _binding_current() or native_generation != _native_generation: return _quarantine("binding_changed_after_step")
	if _prepared_step < 0 or _bridge.manual_step_count() != _prepared_step: return _quarantine("mechanical_completion_unconfirmed")
	_observe()
	var pending_count: int = int(_pending.get("count", 0))
	if not _fault.is_empty() or _points.size() != _expected_count - pending_count:
		return _quarantine("completed_particle_population_mismatch")
	_observed_step = _prepared_step
	_prepared_step = -1
	_steps += 1
	_advanced_seconds += _bridge.fixed_delta()
	_population_revision += 1
	if pending_count > 0:
		_removed += pending_count
		_expected_count -= pending_count
		_retirement = _pending.duplicate(true)
		_retirement.merge({"accepted": true, "completed": true, "completed_step": _observed_step,
			"observed_remaining": _points.size(), "population_revision_after": _population_revision})
		_pending = {}
	if _expected_count != _created - _removed: return _quarantine("particle_quantity_ledger_mismatch")
	_retire_empty_fluid()
	return _receipt("completed")

func retirement_receipt(ticket: int) -> Dictionary:
	if int(_retirement.get("ticket", -1)) != ticket:
		return {"accepted": false, "completed": false, "reason": "retirement_not_confirmed"}
	return _retirement.duplicate(true)

func _observe() -> void:
	var started: int = Time.get_ticks_usec()
	_points = PackedVector2Array()
	if is_instance_valid(_fluid): _points = _fluid.call("get_points")
	_last_observation_usec = Time.get_ticks_usec() - started
	for point: Vector2 in _points:
		if not point.is_finite():
			_fault = "nonfinite_particle_observation"
			return

func _release_segment_claim() -> void:
	if _bridge != null and _bridge.is_initialized(): _bridge.set_fluid_step_segments(get_instance_id(),0)

func _retire_empty_fluid() -> void:
	if _expected_count == 0 and _pending.is_empty():
		if is_instance_valid(_fluid): _fluid.free()
		_fluid = null
		_release_segment_claim()

func snapshot() -> Dictionary:
	var result := telemetry()
	result["positions"] = _points.duplicate()
	return result

# Count/time diagnostics never copy the particle buffer. Rendering obtains the
# detached snapshot at a completed presentation boundary, not on every label.
func telemetry() -> Dictionary:
	var result: Dictionary = _receipt("observation")
	result.merge({"enabled": _enabled, "count": _expected_count,
		"pending_retire": int(_pending.get("count", 0)), "radius": _radius, "density": density,
		"xsph_viscosity": viscosity_coefficient,
		"boundary_force_coefficient": _world.get_meta(WORLD_BOUNDARY_FORCE_META,null) if _world != null else null,
		"particle_volume": 3.2 * _radius * _radius, "particle_limit": clampi(particle_limit, 1, MAX_PARTICLES),
		"steps": _steps, "advanced_seconds": _advanced_seconds, "mechanical_step": _observed_step,
		"terrain_revision": _terrain_revision, "created": _created, "removed": _removed,
		"external_created": _created if _authority == "external" else 0,
		"external_removed": _removed if _authority == "external" else 0,
		"refused": _refused, "observation_usec": _last_observation_usec,
		"admission_usec": _last_admission_usec, "fault": _fault,
		"same_workbench_space": _binding_current(), "fluid_allocated": is_instance_valid(_fluid),
		"native_world_extent": _extent, "handoff_particles": _handoff.get("count", 0),
		"last_retirement": _retirement.duplicate(true),
		"mutation_ready": _mutation_ready(),
		"pending_terrain_chunks": _bridge.pending_hard_surface_chunks() if _bridge != null else 0,
		"particle_segment_requirement": mechanical_segments,
		"solver_segments": _bridge.last_solver_segments() if _bridge != null else 0,
		"solver_segment_count": _bridge.solver_segment_count() if _bridge != null else 0})
	return result

func take_handoff() -> Dictionary:
	if not _mutation_ready(): return _refuse("complete_pending_particle_retirement_before_actor_replacement")
	if not _handoff.is_empty(): return _refuse("handoff_already_pending")
	var velocities := PackedVector2Array()
	if is_instance_valid(_fluid): velocities = _fluid.call("get_velocities")
	if velocities.size() != _expected_count: return _quarantine("handoff_velocity_count")
	for velocity: Vector2 in velocities:
		if not velocity.is_finite(): return _quarantine("handoff_nonfinite_velocity")
	_handoff = {"schema": "cybersand.workbench.salva-handoff.v1", "generation": _native_generation,
		"owner_generation": _owner_generation, "population_revision": _population_revision,
		"positions": _points.duplicate(), "velocities": velocities, "count": _expected_count,
		"radius": _radius, "density": density, "xsph_viscosity": viscosity_coefficient, "created": _created, "removed": _removed,
		"steps": _steps, "advanced_seconds": _advanced_seconds, "authority": _authority,
		"particle_limit": particle_limit, "retirement": _retirement.duplicate(true)}
	# Values own the represented liquid between physical Worlds. Destruction of
	# the old fluid is acknowledged synchronously through its resource lifetime;
	# this handoff does not masquerade as native absorption or particle deletion.
	if is_instance_valid(_fluid): _fluid.free()
	_release_segment_claim()
	_unregister_admission_owner()
	_fluid = null
	_enabled = false
	_parent = null
	_bridge = null
	_world = null
	_space = RID()
	_points = PackedVector2Array()
	_expected_count = 0
	return {"accepted": true, "reason": "handoff_held", "count": int(_handoff.count)}

func restore_handoff() -> Dictionary:
	if _handoff.is_empty(): return _receipt("no_handoff")
	if not _binding_current() or not _enabled or _expected_count != 0 or is_instance_valid(_fluid):
		return _refuse("handoff_destination_unavailable")
	if _radius != float(_handoff.radius) or _authority != str(_handoff.authority):
		return _refuse("handoff_representation_changed")
	density = float(_handoff.density)
	viscosity_coefficient = float(_handoff.xsph_viscosity)
	particle_limit = int(_handoff.particle_limit)
	if int(_handoff.count) > 0:
		if not _ensure_fluid(): return _refuse(_fault)
		_fluid.call("add_points_and_velocities", _handoff.positions, _handoff.velocities)
		_observe()
		if not _fault.is_empty() or _points != _handoff.positions:
			return _quarantine("handoff_admission_unconfirmed")
	_expected_count = int(_handoff.count)
	_created = int(_handoff.created)
	_removed = int(_handoff.removed)
	_steps = int(_handoff.steps)
	_advanced_seconds = float(_handoff.advanced_seconds)
	_population_revision = int(_handoff.population_revision) + 1
	# Old retirement receipts remain keyed to the old native/owner generation.
	_retirement = _handoff.retirement.duplicate(true)
	_handoff = {}
	return _receipt("handoff_restored")

func shutdown(reason: String = "world_replacement") -> Dictionary:
	if not _on_main_thread(): return _refuse("main_thread_required")
	var result := {"accepted": true, "reason": reason, "generation": _native_generation,
		"owner_generation": _owner_generation, "authority": _authority,
		"discarded_particles": _expected_count + int(_handoff.get("count", 0)),
		"pending_retire": int(_pending.get("count", 0)), "completed_steps": _steps,
		"advanced_seconds": _advanced_seconds, "fault": _fault}
	# Explicit World replacement discards its generation, never a native return.
	if is_instance_valid(_fluid): _fluid.free()
	_release_segment_claim()
	_unregister_admission_owner()
	_fluid = null
	_enabled = false
	_parent = null
	_bridge = null
	_world = null
	_space = RID()
	_points = PackedVector2Array()
	_expected_count = 0
	_pending = {}
	_prepared_step = -1
	_handoff = {}
	return result

func _receipt(reason: String) -> Dictionary:
	return {"accepted": true, "reason": reason, "generation": _native_generation,
		"owner_generation": _owner_generation, "population_revision": _population_revision,
		"authority": _authority}

func _refuse(reason: String) -> Dictionary:
	_refused += 1
	return {"accepted": false, "reason": reason, "generation": _native_generation,
		"owner_generation": _owner_generation, "population_revision": _population_revision}

func _quarantine(reason: String) -> Dictionary:
	_fault = reason
	return _refuse(reason)

func _on_main_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()
