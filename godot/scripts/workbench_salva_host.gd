extends RefCounted

# Main owns every callback; this joins particles to its actual Workbench World.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const PhysicalSession = preload("res://scripts/physical_actor_session.gd")
const FluidSession = preload("res://scripts/workbench_salva_session.gd")
const HybridWater = preload("res://scripts/workbench_hybrid_water.gd")
const Boundary = preload("res://scripts/workbench_salva_boundary.gd")
# Coarse liquid boundary (2026-12-05): block size in cells, 0 = exact terrain,
# -1 = automatic (4). On a settled Sand bank no radius-5 particle entered the
# Sand with 4- or 8-cell blocks (exact terrain: 117 of 720 samples did); 8-cell
# blocks pinned part of an Oil layer under Water, 4-cell blocks did not.
const BOUNDARY_BLOCKS := [-1, 0, 1, 2, 4, 8, 16]
var _boundary_request := -1
var _boundary_revision := -1
var _boundary_available := false
var _relocation_pending := {}
const BOUNDARY_TILE_BUDGET := 64
var boundary_block := -1
# Trim each solid block's top to its first solid row (cell-accurate floors).
var boundary_trim := true
var boundary := Boundary.new()
# Only wet/dry and nominal granular relocation run in the contact adapter.
# Water quantity exchange uses the existing homogeneous HybridWater journal.
var coupling_enabled := true
var coupling_params := {"wet":true,"erode":true,"erode_speed":45.0,"soaked_ticks":120,"damp_ticks":1800}
var coupling_stats := {"wetted":0,"dried":0,"eroded":0,"erode_fast":0,"erode_front":0,
	"absorbed_cells":0,"absorbed_particles":0,"lava_cells":0,"fires":0,"quenched":0,"ignited":0,
	"native_usec":0,"native_usec_total":0,"applied":0,"posted":0,"refused":0,"busy_observations":0,
	"water_contacts":0,"oil_contacts":0,"thermal_contacts":0,"last_code":""}
var _coupling_ticket := 0
var _wet_queue := 0
var _wet_recovery := 0
var _drying_posted_tick := -1
# Optional automatic contact/settled return within the authored Hybrid
# Waterworks regions. Never include external brush Water or Oil in its ledger.
var settle_enabled := true
var settle_speed := 20.0
var settle_ticks := 180
var _contact_scope: Dictionary = {}
var _contact_calm := 0
var _contact_last_step := -1000
var _contact_placement_attempt := 0
var settle_stats := {"settled_tiles":0,"settled_particles":0,"woken_tiles":0,"deposited_cells":0,
	"contact_requests":0,"return_requests":0,"requested_return_particles":0,"last_code":""}
# Calm water (2026-12-05): when no particle has moved faster than calm_speed
# for calm_ticks completed steps, Salva runs 1 solver step per tick instead of
# the configured count; any faster particle restores it on the next tick.
var calm_steps_enabled := true
var calm_speed := 24.0
var calm_ticks := 45
var _calm_count := 0
var calm_active := false
const RADIUS: float = 4.0
# Salva core (2026-12-05): selectable particle radius. Big particles keep a
# fun, sloshy bulk at a fraction of the particle count; the presentation draws
# one interpolated pixel surface from them. Solver segments follow the radius
# (a bigger particle tolerates a longer step). Hybrid native exchange keeps
# the qualified radius-4 lattice.
# Every whole size 1-20 (owner, 2026-12-05): tiny particles leak through walls
# (a possible "radiation" look) and huge ones make organic globules.
const RADII := [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0]
var particle_radius: float = RADIUS
# 0: steps per tick follow the particle size; 1..4: fixed (owner experiment).
var steps_override := 0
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
var _hybrid_fluid: RefCounted
var _hybrid: RefCounted
var _hybrid_lifecycle_receipt: Dictionary = {}
# Salva oil (2026-12-05): a second, lighter particle fluid in the same space and
# solver. Oil and Water then float, layer and slosh together with no native
# exchange. Native Oil chemistry (burning, mixing rules) stays with native
# cells; this population is only the bulk-liquid analog. Thicker than Water.
# Measured (radius 5, Oil under Water, 120 x 40 each): real-oil density 800
# needed ~1,400 ticks to cross the Water; 700 left 8% under at 900; 600
# floated 98% within 300 ticks. XSPH 0.3 beat 0.1 (slower) and 0.6 (stuck).
var oil_density := 600.0
var oil_viscosity := 0.3
var _oil_fluid: RefCounted

func configure(owner: Control) -> void:
	host = owner
	selected = OS.get_cmdline_user_args().has("--salva-flow")
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with("--salva-radius=") and float(value.substr(15)) in RADII:
			particle_radius = float(value.substr(15))
		if value.begins_with("--salva-segments="):
			steps_override = clampi(int(value.substr(17)), 0, 8)
		if value.begins_with("--salva-boundary=") and int(value.substr(17)) in BOUNDARY_BLOCKS:
			boundary_block = int(value.substr(17))
		if value == "--salva-boundary-untrimmed": boundary_trim = false
		if value == "--salva-no-coupling": coupling_enabled = false
		if value == "--salva-no-calm-steps": calm_steps_enabled = false
		if value == "--salva-no-settle": settle_enabled = false
	_rebind_needed = selected

func set_enabled(value: bool) -> Dictionary:
	if host == null or host.shared_workbench == null:
		return _receipt(false, "Open Workbench before selecting Salva Flow.")
	if not value:
		if not _coupling_quiescent(): return _receipt(false,"Finish the current native contact observation before changing liquid ownership.")
		if _hybrid_owns_quantity():
			return _receipt(false, "Return transferred Water to native capacity and finish pending transactions before changing liquid ownership.")
		if not _handoff.is_empty() or host.workbench_salva.has_owned_liquid() or _oil_owned():
			return _receipt(false, "Erase particle Water and Oil or reset the World before returning to native authoring.")
		var disabled: Dictionary = host.workbench_salva.set_enabled(false)
		if not disabled.get("accepted", false): return disabled
		host.workbench_salva.shutdown("empty_particle_owner_disabled")
		_contact_scope.clear()
		_contact_calm = 0
		_close_hybrid("empty_particle_owner_disabled")
		_close_oil("empty_particle_owner_disabled")
		_close_boundary()
		selected = false
		_rebind_needed = false
		_close_empty_space()
		return _receipt(true, "Native liquid authoring selected.")
	selected = true
	_rebind_needed = not host.workbench_salva.is_enabled()
	pump()
	return last_receipt.duplicate(true)

func requested_radius() -> float:
	return particle_radius if selected else 0.0

# Measured on the owner's blocky adv2 canvas (2026-12-05): 5 and 6 keep every
# particle at 2 segments, 7+ at 1. Radius 4 keeps its qualified 4 (at 2 one
# particle and at 1 fifty passed a wall). The Steps per tick override can go lower.
# Small sizes (2026-12-05, brushed water-silly-adv2 with the coarse boundary,
# windowed): radius 3 at 2 steps 14.6 ms (1 escaped in 600 ticks), radius 2 at
# 4 steps 39.8 ms (5 escaped; 70 at 2 steps). Radius 4 keeps its qualified 4.
static func segments_for(radius: float) -> int:
	if radius < 3.0: return 4
	if radius < 4.0: return 2
	if radius < 5.0: return 4
	return 2 if radius < 7.0 else 1

func steps_per_tick() -> int:
	return steps_override if steps_override > 0 else segments_for(particle_radius)

# Takes effect on the next tick (the session claims its segments before each step).
func set_steps_override(steps: int) -> Dictionary:
	steps_override = clampi(steps, 0, 8)
	calm_active = false
	_calm_count = 0
	if host != null and host.workbench_salva != null:
		host.workbench_salva.mechanical_segments = steps_per_tick()
	if _oil_fluid != null: _oil_fluid.mechanical_segments = steps_per_tick()
	return _receipt(true, "Salva steps per tick: %s." % ("automatic (%d)" % steps_per_tick() if steps_override == 0 else str(steps_override)))

# Changing the radius rebuilds the particle space (Salva copies the radius
# when a space is created), so it requires no particle-owned Water.
func set_particle_radius(radius: float) -> Dictionary:
	if not radius in RADII: return _receipt(false, "Unsupported particle size.")
	if is_equal_approx(radius, particle_radius): return _receipt(true, "Particle size unchanged.")
	if not selected:
		particle_radius = radius
		return _receipt(true, "Particle size %d staged for Salva Flow." % int(radius))
	var off: Dictionary = set_enabled(false)
	if not off.get("accepted", false): return off
	particle_radius = radius
	return set_enabled(true)

func pump() -> void:
	_pump_boundary()
	_consume_coupling()
	_post_drying_only()
	if _hybrid != null:
		_hybrid.pump()
		var hybrid_status: Dictionary = _hybrid.state()
		if not str(hybrid_status.get("fault", "")).is_empty() and host != null:
			host.paused = true
			host.microscenario_error = "Hybrid Water ownership held: " + str(hybrid_status.fault)
	if not selected or not _rebind_needed or host == null: return
	if host.shared_workbench == null or host.shared_workbench.applied.is_empty() \
			or not host.pending_microscenario_apply.is_empty() or host._pending_physical_candidate != null \
			or host.latest_snapshot == null or host.simulation_worker.has_failed():
		_receipt(false, "Waiting for the current Workbench World to finish installation.")
		return
	var parent: Node
	var radius := particle_radius
	if host.physical_actor_session != null:
		parent = host.physical_actor_session
		var actual_radius: float = host.workbench_salva.radius_for(parent)
		if not host.rapier_bridge is Bridge or not host.rapier_bridge.production_owner_active() \
				or not is_equal_approx(actual_radius, particle_radius):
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
	host.workbench_salva.mechanical_segments = steps_override if steps_override > 0 else segments_for(radius)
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
	var oil: Dictionary = _bind_oil(parent, generation, radius)
	if not oil.get("accepted", false):
		last_receipt = oil
		host.paused = true
		host.microscenario_error = "Salva Oil could not join this Workbench owner: " + str(oil.get("reason", ""))
		return
	_bound_native_generation = generation
	_wet_recovery = 1 # Request an initial bounded wet-state scan even without particles.
	_drying_posted_tick = -1
	_bind_boundary()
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
	viewport.world_2d = host.workbench_salva.create_world(particle_radius)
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
	_close_hybrid("empty_world_replacement")
	if preserve and host.workbench_salva.is_enabled():
		_handoff = host.workbench_salva.take_handoff()
		if not _handoff.get("accepted", false):
			host.paused = true
			host.microscenario_error = "Particle ownership could not be captured for the committed replacement."
			return
		# The oil session keeps its own value handoff until the rebind restores it.
		if _oil_fluid != null and _oil_fluid.is_enabled():
			var oil_handoff: Dictionary = _oil_fluid.take_handoff()
			if not oil_handoff.get("accepted", false):
				host.paused = true
				host.microscenario_error = "Particle Oil ownership could not be captured for the committed replacement."
				return
	else:
		host.workbench_salva.shutdown("explicit_world_replacement")
		_close_oil("explicit_world_replacement")
		_handoff.clear()
	_close_boundary()
	_close_empty_space()
	_reset_coupling()
	_bound_native_generation = -1
	_rebind_needed = selected

func replacement_allowed(preserve: bool) -> String:
	if not _coupling_quiescent(): return "World replacement refused while a native Salva contact receipt is in flight."
	if _hybrid_owns_quantity():
		return "World replacement refused: return transferred Water to native capacity and finish Hybrid Water transactions first. Unfinished ownership cannot be silently discarded."
	if not _handoff.is_empty():
		return "Finish restoring retained particle ownership before replacing this World."
	if preserve and host.workbench_salva.is_enabled():
		var state: Dictionary = host.workbench_salva.snapshot()
		var oil_retiring: int = int(_oil_fluid.telemetry().get("pending_retire", 0)) if _oil_fluid != null else 0
		if int(state.get("pending_retire", 0)) + oil_retiring > 0:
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
	_coupling_quiescent()
	_contact_scope.clear()
	_close_hybrid("whole_unsaved_workbench_closed")
	host.workbench_salva.shutdown("workbench_closed")
	_close_oil("workbench_closed")
	_close_boundary()
	_handoff.clear()
	_close_empty_space()
	selected = false
	host = null

func allow_mechanical_step() -> bool:
	if _empty_viewport == null: return true
	if not selected or _rebind_needed: return false
	return host.workbench_salva.has_owned_liquid() \
		or (_hybrid_fluid != null and _hybrid_fluid.has_owned_liquid()) or _oil_owned() \
		or not _empty_bridge.roster_status().get("body_ids", PackedInt64Array()).is_empty()

func before_step(snapshot: CyberSimulationSnapshot, single_step: bool) -> Dictionary:
	if not selected: return {"accepted": true}
	if _rebind_needed or not host.workbench_salva.is_enabled() or snapshot == null:
		return {"accepted": false, "reason": "salva_owner_pending"}
	if snapshot.physics_world_generation != _bound_native_generation:
		return {"accepted": false, "reason": "salva_native_generation"}
	if not host._workbench_terrain_installed(snapshot):
		return {"accepted": false, "reason": "salva_terrain_pending"}
	if block_size() > 0 and (not boundary.ready() or not _boundary_available \
			or (block_size() == 1 and _boundary_revision != snapshot.hard_surface_revision)):
		return {"accepted": false, "reason": "salva_boundary_pending"}
	if not _relocations_can_step(): return {"accepted":false,"reason":"salva_relocation_pending"}
	_join_bodies_to_boundary_layer()
	if host.physical_actor_session == null and not single_step and snapshot.tick_index <= _last_native_tick:
		return {"accepted": false, "reason": "salva_native_tick_pending"}
	# Both populations observe one owner interval. Validate all read-only
	# predicates before either records a prepared frontier; a refused second
	# population cannot strand the first in an interval that never advanced.
	var preflight: Dictionary = host.workbench_salva.can_prepare_step(
		_bound_native_generation, snapshot.hard_surface_revision)
	if not preflight.get("accepted", false): return preflight
	if _hybrid_fluid != null:
		preflight = _hybrid_fluid.can_prepare_step(_bound_native_generation, snapshot.hard_surface_revision)
		if not preflight.get("accepted", false): return preflight
	if _oil_fluid != null:
		preflight = _oil_fluid.can_prepare_step(_bound_native_generation, snapshot.hard_surface_revision)
		if not preflight.get("accepted", false): return preflight
	var admission: Dictionary = host.workbench_salva.before_step(
		_bound_native_generation, snapshot.hard_surface_revision)
	if admission.get("accepted", false) and _hybrid_fluid != null:
		admission = _hybrid_fluid.before_step(_bound_native_generation, snapshot.hard_surface_revision)
	if admission.get("accepted", false) and _oil_fluid != null:
		admission = _oil_fluid.before_step(_bound_native_generation, snapshot.hard_surface_revision)
	if admission.get("accepted", false): _step_started_usec = Time.get_ticks_usec()
	return admission

func after_step(snapshot: CyberSimulationSnapshot, single_step: bool) -> Dictionary:
	if not selected: return {"accepted": true}
	var result: Dictionary = host.workbench_salva.after_step(_bound_native_generation)
	if result.get("accepted", false) and _hybrid_fluid != null:
		result = _hybrid_fluid.after_step(_bound_native_generation)
	if result.get("accepted", false) and _oil_fluid != null:
		result = _oil_fluid.after_step(_bound_native_generation)
	if result.get("accepted", false):
		_completed_steps += 1
		_post_coupling()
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
		"pending_owner": _rebind_needed, "receipt": last_receipt.duplicate(true),
		"hybrid": hybrid_state(), "hybrid_lifecycle": _hybrid_lifecycle_receipt.duplicate(true),
		"oil": _oil_fluid.telemetry() if _oil_fluid != null else {},
		"boundary": boundary_telemetry(), "coupling": coupling_stats.duplicate(), "settle": settle_stats.duplicate(),
		"contact_exchange":{"enabled":not _contact_scope.is_empty(),"scope":"mass8 FreeMass radius 4; separate transferred population; authored regions only",
			"pending_ticket":_coupling_ticket,"wet_recovery_tiles":_wet_recovery,"calm_intervals":_contact_calm,
			"thermal_and_oil_transfer":"held; observations only"}}

func hybrid_enable() -> Dictionary:
	if host == null or not selected or _rebind_needed or not host.workbench_salva.is_enabled():
		return {"accepted": false, "reason": "Select Salva Flow and wait for its actual Workbench owner first."}
	if _hybrid != null: return {"accepted": true, "reason": "Hybrid Water is already attached.", "state": hybrid_state()}
	if not is_equal_approx(particle_radius, RADIUS):
		return {"accepted": false, "reason": "Hybrid Water exchange uses the radius-4 particle lattice; choose particle size 4 first."}
	if host.shared_workbench.busy() or not host.pending_microscenario_apply.is_empty():
		return {"accepted": false, "reason": "Wait for the current Workbench transaction."}
	var parent: Node = host.physical_actor_session if host.physical_actor_session != null else _empty_viewport
	var service := FluidSession.new()
	service.particle_limit = 64 # Fixed-region experimental ownership and one-batch recovery.
	if block_size() > 0:
		service.collision_layer = Boundary.FLUID_LAYER
		service.collision_mask = Boundary.FLUID_MASK
		service.admission_blocker = _boundary_blocks
	var bound: Dictionary = service.bind(parent, host.rapier_bridge,
		_bound_native_generation, host.world_extent, RADIUS, "native_transfer")
	if not bound.get("accepted", false): return bound
	var enabled: Dictionary = service.set_enabled(true)
	if not enabled.get("accepted", false):
		service.shutdown("hybrid_bind_refused")
		return enabled
	var controller := HybridWater.new()
	var queued: Dictionary = controller.bind(host.simulation_worker, service, _bound_native_generation)
	if not queued.get("accepted", false):
		service.shutdown("hybrid_native_bind_refused")
		return queued
	_hybrid_fluid = service
	_hybrid = controller
	return {"accepted": true, "reason": "Experimental Hybrid Water is binding to the existing Workbench World."}

func hybrid_convert(source: Rect2i, points: PackedVector2Array, velocity: Vector2 = Vector2.ZERO) -> Dictionary:
	if _hybrid == null: return {"accepted": false, "reason": "Enable experimental Hybrid Water first."}
	if host.shared_workbench.busy() or not host.pending_microscenario_apply.is_empty():
		return {"accepted": false, "reason": "Wait for the current Workbench transaction."}
	if not _relocation_pending.is_empty(): return {"accepted":false,"reason":"salva_relocation_pending"}
	return _hybrid.convert_to_particles(source, points, velocity)

func hybrid_return(destination: Rect2i, region: Rect2, maximum_count: int = 1) -> Dictionary:
	if _hybrid == null: return {"accepted": false, "reason": "Enable experimental Hybrid Water first."}
	if host.shared_workbench.busy() or not host.pending_microscenario_apply.is_empty():
		return {"accepted": false, "reason": "Wait for the current Workbench transaction."}
	if not _relocation_pending.is_empty(): return {"accepted":false,"reason":"salva_relocation_pending"}
	return _hybrid.return_particles(destination, region, maximum_count)

func hybrid_retry_deposit(destination: Rect2i) -> Dictionary:
	if _hybrid == null: return {"accepted": false, "reason": "Enable experimental Hybrid Water first."}
	return _hybrid.retry_deposit(destination)

func hybrid_state() -> Dictionary:
	if _hybrid == null: return {"enabled": false, "phase": "inactive", "save_refused": false}
	var state: Dictionary = _hybrid.state()
	state["enabled"] = true
	state["particles"] = _hybrid_fluid.telemetry()
	return state

func hybrid_snapshot() -> Dictionary:
	return _hybrid_fluid.snapshot() if _hybrid_fluid != null else {}

func _hybrid_owns_quantity() -> bool:
	return _hybrid != null and (bool(_hybrid.state().get("save_refused", true)) \
		or _hybrid_fluid.has_owned_liquid())

func _close_hybrid(reason: String) -> void:
	if _hybrid == null: return
	_hybrid_lifecycle_receipt = _hybrid.state()
	_hybrid_lifecycle_receipt["close_reason"] = reason
	_hybrid_lifecycle_receipt["population_retirement"] = _hybrid_fluid.shutdown(reason)
	_hybrid = null
	_hybrid_fluid = null

# Binds (or, after a preserved replacement, rebinds and restores) the oil
# population in the same parent, space and radius as the Water population.
func _bind_oil(parent: Node, generation: int, radius: float) -> Dictionary:
	if _oil_fluid == null:
		_oil_fluid = FluidSession.new()
		_oil_fluid.density = oil_density
		_oil_fluid.viscosity_coefficient = oil_viscosity
	var bound: Dictionary = _oil_fluid.bind(parent, host.rapier_bridge, generation, host.world_extent, radius)
	if not bound.get("accepted", false): return bound
	_oil_fluid.mechanical_segments = host.workbench_salva.mechanical_segments
	_oil_fluid.particle_limit = host.workbench_salva.particle_limit
	var enabled: Dictionary = _oil_fluid.set_enabled(true)
	if not enabled.get("accepted", false): return enabled
	return _oil_fluid.restore_handoff()

func _oil_owned() -> bool:
	return _oil_fluid != null and _oil_fluid.has_owned_liquid()

func _close_oil(reason: String) -> void:
	if _oil_fluid == null: return
	_oil_fluid.shutdown(reason)
	_oil_fluid = null

func oil() -> RefCounted:
	return _oil_fluid

func oil_snapshot() -> Dictionary:
	return _oil_fluid.snapshot() if _oil_fluid != null else {}

# --- Coarse liquid boundary -------------------------------------------------
func _bind_boundary() -> void:
	var mask := Boundary.FLUID_MASK if block_size() > 0 else 0
	var blocker := _boundary_blocks if block_size() > 0 else Callable()
	for population: RefCounted in _populations():
		population.set_collision_groups(Boundary.FLUID_LAYER, mask)
		population.admission_blocker = blocker
	if block_size() <= 0:
		_close_boundary()
		return
	boundary.bind(host.rapier_bridge.physics_space())
	boundary.columns = maxi(1, host.world_extent.x / Boundary.CHUNK)
	boundary.rows = maxi(1, host.world_extent.y / Boundary.CHUNK)
	_boundary_request = host.simulation_worker.set_fluid_boundary(block_size(), BOUNDARY_TILE_BUDGET, boundary_trim)

func _pump_boundary() -> void:
	if host == null or not boundary.is_bound() or host.latest_snapshot == null: return
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var identity: Dictionary = snapshot.fluid_boundary_identity
	if int(identity.get("request",-1)) != _boundary_request or int(identity.get("mode",-1)) != block_size() \
			or int(identity.get("generation",-1)) != _bound_native_generation:
		return
	var packet: PackedInt32Array = snapshot.fluid_boundary_chunk_rectangles
	_boundary_available = bool(identity.get("available",false)) and not packet.is_empty()
	if not _boundary_available: return
	if not boundary.queue(packet):
		_boundary_available = false
		return
	# Cold and subsequent installs are budgeted. Salva will not step or admit
	# liquid until the actual changed-chunk roster has finished.
	boundary.process(64, 2000)
	# Mark each existing population once, not one queue per changed rectangle.
	# Recheck actual installed geometry at a coherent packet frontier.
	if not boundary.added.is_empty():
		for population: RefCounted in _populations():
			_relocation_pending[population.get_instance_id()] = true
		boundary.added.clear()
	if boundary.ready():
		_boundary_revision = int(identity.get("revision",-1))
		for population: RefCounted in _populations():
			var key: int = population.get_instance_id()
			if not _relocation_pending.has(key): continue
			var transfer_idle: bool = population != _hybrid_fluid or (_hybrid != null and bool(_hybrid.relocation_ready()))
			var none: Array[Rect2] = []
			var moved: int = population.displace_out_of(none, transfer_idle, boundary.blocks)
			if moved >= 0: _relocation_pending.erase(key)
			elif moved == -2: last_receipt = {"accepted":false,"reason":"salva_relocation_clearance_or_observation_held"}

# A queued backend deletion must get its one completion step; otherwise an
# unresolved overlap blocks advance. No new admissions until this is cleared.
func _relocations_can_step() -> bool:
	for population: RefCounted in _populations():
		if _relocation_pending.has(population.get_instance_id()) and int(population.telemetry().get("pending_retire",0)) == 0:
			return false
	return true

func _boundary_blocks(point: Vector2, radius: float) -> bool:
	if not _boundary_available or not boundary.ready() or not _relocation_pending.is_empty(): return true
	if block_size() == 1 and host.latest_snapshot != null \
			and _boundary_revision != host.latest_snapshot.hard_surface_revision: return true
	return boundary.blocks(point,radius)

func _populations() -> Array[RefCounted]:
	var result: Array[RefCounted] = []
	if host != null and host.workbench_salva != null: result.append(host.workbench_salva)
	if _oil_fluid != null: result.append(_oil_fluid)
	if _hybrid_fluid != null: result.append(_hybrid_fluid)
	return result

func _reset_coupling() -> void:
	# replacement_allowed requires the worker receipt to be quiescent.
	_contact_scope.clear()
	_contact_calm = 0
	_contact_last_step = -1000
	_contact_placement_attempt = 0
	_wet_queue = 0
	_wet_recovery = 0
	_drying_posted_tick = -1

func _close_boundary() -> void:
	_boundary_request = -1
	_boundary_revision = -1
	_boundary_available = false
	_relocation_pending.clear()
	boundary.clear()
	if host != null and host.simulation_worker != null: host.simulation_worker.set_fluid_boundary(0)

# The particles mask exact terrain (layer 1) out; bodies that liquid should
# push keep layer 1 for terrain and gain the boundary layer for Salva.
func _join_bodies_to_boundary_layer() -> void:
	if block_size() <= 0: return
	var rids: Variant = host.rapier_bridge.get("_body_rids")
	if not rids is Array: return
	for rid: RID in rids:
		if not rid.is_valid(): continue
		var layer: int = PhysicsServer2D.body_get_collision_layer(rid)
		if layer & Boundary.LAYER == 0: PhysicsServer2D.body_set_collision_layer(rid, layer | Boundary.LAYER)

func block_size() -> int:
	return boundary_block if boundary_block >= 0 else 4

func set_boundary_block(block: int) -> Dictionary:
	if not block in BOUNDARY_BLOCKS: return _receipt(false, "Unsupported boundary block size.")
	var next_block := 4 if block < 0 else block
	if next_block == block_size():
		boundary_block = block
		return _receipt(true, "Salva boundary unchanged.")
	if selected and (not _handoff.is_empty() or host.workbench_salva.has_owned_liquid() or _oil_owned() or _hybrid_owns_quantity()):
		return _receipt(false, "Clear external liquid and return transferred Water before changing boundary quality.")
	if not _coupling_quiescent(): return _receipt(false,"Finish the current native contact receipt before changing boundary quality.")
	_contact_scope.clear()
	_contact_calm = 0
	_calm_count = 0
	_set_calm(false)
	boundary_block = block
	if selected and not _rebind_needed and host.workbench_salva.is_enabled():
		_close_boundary()
		_bind_boundary()
	var label := "exact terrain" if block_size() == 0 else ("adaptive exact hard cells / packed powder" if block_size() == 1 else "%d-cell blocks with packed powders" % block_size())
	return _receipt(true, "Salva boundary: %s." % label)

func boundary_telemetry() -> Dictionary:
	var result := boundary.telemetry()
	result["block"] = block_size()
	result["ready"] = block_size() == 0 or (boundary.ready() and _boundary_available and _relocation_pending.is_empty())
	result["request"] = _boundary_request
	result["installed_hard_revision"] = _boundary_revision
	result["automatic_cell_coupling"] = coupling_enabled
	result["pending_relocation_owners"] = _relocation_pending.size()
	if host != null and host.latest_snapshot != null:
		result["native_ms"] = host.latest_snapshot.fluid_boundary_time_ms
		if block_size() == 1 and _boundary_revision != host.latest_snapshot.hard_surface_revision:
			result["ready"] = false
	return result

# --- Conservative contact and automatic journaled Water exchange -----------
func _coupling_quiescent() -> bool:
	if _coupling_ticket == 0: return true
	if host == null or host.simulation_worker == null: return false
	_consume_coupling(false)
	if _coupling_ticket == 0: return true
	if host.simulation_worker.cancel_queued_salva_coupling(_coupling_ticket):
		_coupling_ticket = 0
		return true
	return false

func _coupling_params() -> Dictionary:
	var params := coupling_params.duplicate()
	params["conservative_contact_v1"] = true
	for domain: String in ["absorb","lava","fire","ignite"]: params[domain] = false
	params.erase("deposit_water")
	params.erase("settled_tiles")
	return params

func _post_observation(water_points: PackedVector2Array, water_velocities: PackedVector2Array,
		oil_points: PackedVector2Array, oil_velocities: PackedVector2Array) -> void:
	if _coupling_ticket != 0:
		coupling_stats.busy_observations += 1
		return
	_coupling_ticket = host.simulation_worker.post_salva_coupling({"water_points":water_points,"water_velocities":water_velocities,
		"oil_points":oil_points,"oil_velocities":oil_velocities,"radius":particle_radius,
		"params":_coupling_params(),"generation":_bound_native_generation,"observation_step":_completed_steps})
	if _coupling_ticket > 0: coupling_stats.posted += 1

func _post_coupling() -> void:
	if host == null or host.simulation_worker == null or (not coupling_enabled and not calm_steps_enabled): return
	var water: RefCounted = host.workbench_salva
	var water_points: PackedVector2Array = water.snapshot_positions()
	var water_velocities: PackedVector2Array = water.velocities()
	var oil_points := PackedVector2Array()
	var oil_velocities := PackedVector2Array()
	if _oil_fluid != null and _oil_fluid.has_owned_liquid():
		oil_points = _oil_fluid.snapshot_positions()
		oil_velocities = _oil_fluid.velocities()
	var valid: bool = water_points.size() == water_velocities.size() and oil_points.size() == oil_velocities.size()
	var speed := 0.0
	var samples: int = water_velocities.size() + oil_velocities.size()
	for velocity: Vector2 in water_velocities:
		speed = maxf(speed,velocity.length()) if velocity.is_finite() else INF
	for velocity: Vector2 in oil_velocities:
		speed = maxf(speed,velocity.length()) if velocity.is_finite() else INF
	_update_calm(speed if valid and samples > 0 else INF)
	if not coupling_enabled or not valid: return
	if _hybrid_fluid != null and _hybrid_fluid.has_owned_liquid():
		var transferred: PackedVector2Array = _hybrid_fluid.snapshot_positions()
		var velocities: PackedVector2Array = _hybrid_fluid.velocities()
		if transferred.size() != velocities.size(): return
		_update_contact_settle(transferred,velocities)
		water_points.append_array(transferred)
		water_velocities.append_array(velocities)
	else:
		_contact_calm = 0
	if water_points.is_empty() and oil_points.is_empty() and _wet_queue <= 0 and _wet_recovery <= 0: return
	_post_observation(water_points,water_velocities,oil_points,oil_velocities)

# Continue drying the same native World even after leaving Salva authoring.
func _post_drying_only() -> void:
	if (_wet_queue <= 0 and _wet_recovery <= 0) or not coupling_enabled or host == null or host.latest_snapshot == null or _rebind_needed: return
	if host.latest_snapshot.physics_world_generation != _bound_native_generation: return
	if _coupling_ticket != 0: return
	if host.workbench_salva.has_owned_liquid() or _oil_owned() or (_hybrid_fluid != null and _hybrid_fluid.has_owned_liquid()): return
	var tick: int = int(host.latest_snapshot.tick_index)
	if tick == _drying_posted_tick: return
	_drying_posted_tick = tick
	_post_observation(PackedVector2Array(),PackedVector2Array(),PackedVector2Array(),PackedVector2Array())

func _consume_coupling(allow_exchange: bool = true) -> void:
	if host == null or host.simulation_worker == null or _coupling_ticket <= 0: return
	var result: Dictionary = host.simulation_worker.poll_salva_coupling(_coupling_ticket)
	if result.is_empty(): return
	if int(result.get("ticket",-1)) != _coupling_ticket: return
	if not host.simulation_worker.acknowledge_salva_coupling(_coupling_ticket): return
	_coupling_ticket = 0
	coupling_stats.last_code = str(result.get("code","contact_receipt_missing"))
	if int(result.get("generation",-1)) != _bound_native_generation or not result.get("ok",false):
		coupling_stats.refused += 1
		return
	for key: String in ["wetted","dried","eroded","erode_fast","erode_front"]:
		coupling_stats[key] += int(result.get(key,0))
	_wet_queue = int(result.get("wet_queue",0))
	_wet_recovery = int(result.get("wet_recovery_tiles",0))
	coupling_stats.native_usec = int(result.get("usec",0))
	coupling_stats.native_usec_total += int(result.get("usec",0))
	coupling_stats.applied += 1
	var water_contacts: PackedInt32Array = result.get("water_contacts",PackedInt32Array())
	coupling_stats.water_contacts += water_contacts.size()/3
	coupling_stats.oil_contacts += (result.get("oil_contacts",PackedInt32Array()) as PackedInt32Array).size()/3
	coupling_stats.thermal_contacts += (result.get("thermal_contacts",PackedInt32Array()) as PackedInt32Array).size()/3
	if allow_exchange and selected and not _rebind_needed and _completed_steps-int(result.get("observation_step",-1000)) in [0,1,2]:
		_consider_contact_take(water_contacts)

func set_contact_exchange(enabled: bool, environment: Dictionary = {}) -> Dictionary:
	if not enabled:
		_contact_scope.clear()
		_contact_calm = 0
		return _receipt(true,"Automatic contact exchange off; journaled Water remains recoverable with Return / Retry.")
	if not coupling_enabled or not selected or _rebind_needed or _hybrid == null or not is_equal_approx(particle_radius,RADIUS):
		return _receipt(false,"Load Hybrid Waterworks at radius 4 with contact coupling enabled.")
	var state: Dictionary = _hybrid.state()
	if state.get("phase","") != "ready" or not bool(state.get("native",{}).get("balanced",false)):
		return _receipt(false,"Wait for the conservative FreeMass Water journal to be ready.")
	if int(environment.get("world_generation",-1)) != _bound_native_generation:
		return _receipt(false,"Contact regions do not belong to this native World.")
	if not environment.get("source",null) is Rect2i or not environment.get("destination",null) is Rect2i or not environment.get("pickup",null) is Rect2:
		return _receipt(false,"Authored contact source, return region and pickup required.")
	var source: Rect2i = environment.source
	var destination: Rect2i = environment.destination
	var pickup: Rect2 = environment.pickup
	var bounds := Rect2i(Vector2i.ZERO,host.world_extent)
	if not bounds.encloses(source) or not bounds.encloses(destination) or not Rect2(bounds).encloses(pickup) or not pickup.has_area() \
			or not source.has_area() or not destination.has_area() or source.get_area() > 4096 or destination.get_area() > 4096 or source.intersects(destination):
		return _receipt(false,"Invalid or overlapping bounded Waterworks regions.")
	_contact_scope = {"source":source,"destination":destination,"pickup":pickup,"generation":_bound_native_generation}
	_contact_calm = 0
	_contact_last_step = _completed_steps - 12
	return _receipt(true,"Automatic Water contact exchange enabled in the authored source; only journaled particles may settle into the return region.")

func _contact_ready() -> bool:
	if _contact_scope.is_empty() or _hybrid == null or _hybrid_fluid == null or host == null or host.paused: return false
	if int(_contact_scope.generation) != _bound_native_generation or host.shared_workbench.busy() or not host.pending_microscenario_apply.is_empty(): return false
	return _relocation_pending.is_empty() and _hybrid.relocation_ready()

func _consider_contact_take(contacts: PackedInt32Array) -> void:
	if not _contact_ready() or _completed_steps - _contact_last_step < 12: return
	if int(_hybrid_fluid.snapshot().get("count",0)) >= 64: return
	var source: Rect2i = _contact_scope.source
	var offsets := [0,-8,8,-16,16]
	for at: int in range(0,contacts.size()-2,3):
		var point := Vector2i(contacts[at],contacts[at+1])
		if contacts[at+2] != 3 or not source.has_point(point): continue
		var local_source := source.intersection(Rect2i(point-Vector2i(12,12),Vector2i(25,25)))
		if local_source.get_area() < 64: continue
		var target := Vector2(point)+Vector2(float(offsets[_contact_placement_attempt%offsets.size()]),-12.0)
		_contact_placement_attempt += 1
		_contact_last_step = _completed_steps
		# Journal revalidates native quantity; FluidSession validates actual
		# peer/terrain/capacity admission. A refusal refunds or retains escrow.
		var receipt: Dictionary = _hybrid.convert_to_particles(local_source,PackedVector2Array([target]),Vector2.ZERO)
		settle_stats.last_code = str(receipt.get("reason","contact_take_requested"))
		if receipt.get("accepted",false): settle_stats.contact_requests += 1
		return

func _update_contact_settle(positions: PackedVector2Array, velocities: PackedVector2Array) -> void:
	if not settle_enabled or _contact_scope.is_empty() or positions.is_empty() or positions.size() != velocities.size():
		_contact_calm = 0
		return
	var pickup: Rect2 = _contact_scope.pickup
	for i: int in positions.size():
		if not positions[i].is_finite() or not velocities[i].is_finite() or not pickup.has_point(positions[i]) or velocities[i].length() >= settle_speed:
			_contact_calm = 0
			return
	_contact_calm += 1
	if _contact_calm < settle_ticks or _completed_steps - _contact_last_step < 12 or not _contact_ready(): return
	var count := mini(8,positions.size())
	_contact_last_step = _completed_steps
	var receipt: Dictionary = _hybrid.return_particles(_contact_scope.destination,pickup,count)
	settle_stats.last_code = str(receipt.get("reason","settled_return_requested"))
	if receipt.get("accepted",false):
		settle_stats.return_requests += 1
		settle_stats.requested_return_particles += count
		_contact_calm = 0

func _update_calm(max_speed: float) -> void:
	if not calm_steps_enabled or steps_per_tick() <= 1:
		_set_calm(false)
		return
	_calm_count = _calm_count + 1 if max_speed < calm_speed else 0
	_set_calm(_calm_count >= calm_ticks)

# Water and Oil only: Hybrid Water keeps its qualified radius-4 segments.
func _set_calm(value: bool) -> void:
	if value == calm_active: return
	calm_active = value
	var segments := 1 if value else steps_per_tick()
	if host != null and host.workbench_salva != null: host.workbench_salva.mechanical_segments = segments
	if _oil_fluid != null: _oil_fluid.mechanical_segments = segments
	if value: coupling_stats.calm_entries = int(coupling_stats.get("calm_entries", 0)) + 1
