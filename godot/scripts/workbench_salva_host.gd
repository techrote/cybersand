extends RefCounted

# Main owns every callback; this joins particles to its actual Workbench World.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const PhysicalSession = preload("res://scripts/physical_actor_session.gd")
const RADIUS: float = 4.0
var host: Control
var selected := false
var last_receipt: Dictionary = {}
var _empty_viewport: SubViewport
var _empty_bridge: RefCounted
var _rebind_needed := false
var _handoff: Dictionary = {}
var _bound_native_generation := -1
var _last_native_tick := -1
var _completed_steps := 0
var _mechanical_usec := PackedInt64Array()
var _step_started_usec := 0
var _owner_rebuild_requested := false

func configure(owner: Control) -> void:
	host = owner
	selected = OS.get_cmdline_user_args().has("--salva-flow")
	_rebind_needed = selected

func set_enabled(value: bool) -> Dictionary:
	if host == null or host.shared_workbench == null:
		return _receipt(false, "Open Workbench before selecting Salva Flow.")
	if not value:
		if not _handoff.is_empty() or host.workbench_salva.has_owned_liquid():
			return _receipt(false, "Erase particle Water or reset the World before returning to native authoring.")
		var disabled: Dictionary = host.workbench_salva.set_enabled(false)
		if not disabled.get("accepted", false): return disabled
		host.workbench_salva.shutdown("empty_particle_owner_disabled")
		selected = false
		_rebind_needed = false
		_close_empty_space()
		return _receipt(true, "Native liquid authoring selected.")
	selected = true
	_rebind_needed = not host.workbench_salva.is_enabled()
	pump()
	return last_receipt.duplicate(true)

func requested_radius() -> float:
	return RADIUS if selected else 0.0

func pump() -> void:
	if not selected or not _rebind_needed or host == null: return
	if host.shared_workbench == null or host.shared_workbench.applied.is_empty() \
			or not host.pending_microscenario_apply.is_empty() or host._pending_physical_candidate != null \
			or host.latest_snapshot == null or host.simulation_worker.has_failed():
		_receipt(false, "Waiting for the current Workbench World to finish installation.")
		return
	var parent: Node
	var radius := RADIUS
	if host.physical_actor_session != null:
		parent = host.physical_actor_session
		var actual_radius: float = host.workbench_salva.radius_for(parent)
		if not host.rapier_bridge is Bridge or not host.rapier_bridge.production_owner_active() \
				or not is_equal_approx(actual_radius, RADIUS):
			if _owner_rebuild_requested:
				_receipt(false, "The retained mechanical owner could not be configured for Salva Flow.")
				return
			_owner_rebuild_requested = true
			var accepted: bool = host.shared_workbench.apply(host.shared_workbench.applied.duplicate(true),
				true, 0, false, not host.paused, {}, {}, false)
			if not accepted:
				_owner_rebuild_requested = false
				_receipt(false, host.microscenario_error)
			else:
				_receipt(true, "Preparing the existing Workbench mechanical owner for Salva Flow.")
			return
		radius = actual_radius
	else:
		if _empty_viewport == null and not _create_empty_space(): return
		parent = _empty_viewport
	var generation: int = host.latest_snapshot.physics_world_generation
	var bound: Dictionary = host.workbench_salva.bind(parent, host.rapier_bridge,
		generation, host.world_extent, radius)
	if not bound.get("accepted", false):
		last_receipt = bound
		return
	var enabled: Dictionary = host.workbench_salva.set_enabled(true)
	if not enabled.get("accepted", false):
		last_receipt = enabled
		return
	if not _handoff.is_empty():
		var restored: Dictionary = host.workbench_salva.restore_handoff()
		if not restored.get("accepted", false):
			last_receipt = restored
			host.paused = true
			return
		_handoff.clear()
	_bound_native_generation = generation
	_last_native_tick = host.latest_snapshot.tick_index
	_rebind_needed = false
	_owner_rebuild_requested = false
	if _empty_viewport != null: host.last_hard_surface_revision = -1
	host.sync_hard_surface_colliders(host.latest_snapshot)
	_receipt(true, "Salva Flow uses this Workbench World, terrain and mechanical owner.")

func _create_empty_space() -> bool:
	var viewport := SubViewport.new()
	viewport.name = "WorkbenchMechanicalSpace"
	viewport.size = Vector2i(2, 2)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.world_2d = host.workbench_salva.create_world(RADIUS)
	host.add_child(viewport)
	var bridge := Bridge.new()
	bridge.production_owned_requested = true
	var bodies: Array[RigidBody2D] = []
	var error: Error = bridge.initialize_cohort(viewport.world_2d.space, bodies,
		PackedVector2Array(), PackedInt64Array())
	if error != OK:
		bridge.shutdown()
		var custody := PhysicalSession.RetirementCustody.new(bridge, viewport.world_2d)
		custody.retry()
		host._retain_physics_custody(custody)
		viewport.free()
		_receipt(false, "Workbench could not acquire the Salva mechanical owner: %d" % error)
		return false
	host.rapier_bridge.shutdown()
	host.rapier_bridge = bridge
	host.rapier_start_error = OK
	host.last_hard_surface_revision = -1
	_empty_viewport = viewport
	_empty_bridge = bridge
	return true

func _receipt(accepted: bool, reason: String) -> Dictionary:
	last_receipt = {"accepted": accepted, "reason": reason, "selected": selected}
	return last_receipt.duplicate(true)

func before_world_install(preserve: bool) -> void:
	if not selected and _empty_viewport == null: return
	if preserve and host.workbench_salva.is_enabled():
		_handoff = host.workbench_salva.take_handoff()
		if not _handoff.get("accepted", false):
			host.paused = true
			host.microscenario_error = "Particle ownership could not be captured for the committed replacement."
			return
	else:
		host.workbench_salva.shutdown("explicit_world_replacement")
		_handoff.clear()
	_close_empty_space()
	_bound_native_generation = -1
	_rebind_needed = selected

func replacement_allowed(preserve: bool) -> String:
	if not _handoff.is_empty():
		return "Finish restoring retained particle ownership before replacing this World."
	if preserve and host.workbench_salva.is_enabled():
		var state: Dictionary = host.workbench_salva.snapshot()
		if int(state.get("pending_retire", 0)) > 0:
			return "Single-step once to acknowledge particle erasure before changing mechanical bodies."
	return ""

func _close_empty_space() -> void:
	if _empty_viewport == null: return
	_empty_bridge.shutdown()
	var custody := PhysicalSession.RetirementCustody.new(_empty_bridge, _empty_viewport.world_2d)
	custody.retry()
	host._retain_physics_custody(custody)
	if host.rapier_bridge == _empty_bridge:
		host.rapier_bridge = CyberRapierPhysicsBridge.new()
	_empty_viewport.free()
	_empty_viewport = null
	_empty_bridge = null
	host.last_hard_surface_revision = -1

func close() -> void:
	if host == null: return
	host.workbench_salva.shutdown("workbench_closed")
	_handoff.clear()
	_close_empty_space()
	selected = false
	host = null

func allow_mechanical_step() -> bool:
	if _empty_viewport == null: return true
	if not selected or _rebind_needed: return false
	return host.workbench_salva.has_owned_liquid() \
		or not _empty_bridge.roster_status().get("body_ids", PackedInt64Array()).is_empty()

func before_step(snapshot: CyberSimulationSnapshot, single_step: bool) -> Dictionary:
	if not selected: return {"accepted": true}
	if _rebind_needed or not host.workbench_salva.is_enabled() or snapshot == null:
		return {"accepted": false, "reason": "salva_owner_pending"}
	if snapshot.physics_world_generation != _bound_native_generation:
		return {"accepted": false, "reason": "salva_native_generation"}
	if not host._workbench_terrain_installed(snapshot):
		return {"accepted": false, "reason": "salva_terrain_pending"}
	if host.physical_actor_session == null and not single_step and snapshot.tick_index <= _last_native_tick:
		return {"accepted": false, "reason": "salva_native_tick_pending"}
	var admission: Dictionary = host.workbench_salva.before_step(
		_bound_native_generation, snapshot.hard_surface_revision)
	if admission.get("accepted", false): _step_started_usec = Time.get_ticks_usec()
	return admission

func after_step(snapshot: CyberSimulationSnapshot, single_step: bool) -> Dictionary:
	if not selected: return {"accepted": true}
	var result: Dictionary = host.workbench_salva.after_step(_bound_native_generation)
	if result.get("accepted", false):
		_completed_steps += 1
		_last_native_tick = snapshot.tick_index + int(single_step and host.physical_actor_session == null)
		if _mechanical_usec.size() >= 2048: _mechanical_usec.remove_at(0)
		_mechanical_usec.append(Time.get_ticks_usec() - _step_started_usec)
	else:
		host.paused = true
		host.microscenario_error = "Salva observation refused: " + str(result.get("reason", "unknown"))
	return result

func diagnostics() -> Dictionary:
	return {"selected": selected, "bound_native_generation": _bound_native_generation,
		"last_native_tick": _last_native_tick, "completed_steps": _completed_steps,
		"mechanical_usec": _mechanical_usec.duplicate(), "handoff_owned": not _handoff.is_empty(),
		"pending_owner": _rebind_needed, "receipt": last_receipt.duplicate(true)}
