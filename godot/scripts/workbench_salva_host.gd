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
const BOUNDARY_BLOCKS := [-1, 0, 2, 4, 8, 16]
const BOUNDARY_TILE_BUDGET := 64
var boundary_block := -1
# Trim each solid block's top to its first solid row (cell-accurate floors).
var boundary_trim := true
var boundary := Boundary.new()
# Salva cell coupling (2026-12-05): wet and wash Sand, absorb native Water and
# Oil, quench Lava and Fire, ignite particle Oil. See salva_cell_coupling.inc.
var coupling_enabled := true
var coupling_params := {"wet": true, "erode": true, "absorb": true, "lava": true, "fire": true, "ignite": true,
	"erode_speed": 45.0, "soaked_ticks": 120, "damp_ticks": 1800}
var coupling_stats := {"wetted": 0, "dried": 0, "eroded": 0, "erode_fast": 0, "erode_front": 0, "absorbed_cells": 0, "absorbed_particles": 0,
	"lava_cells": 0, "fires": 0, "quenched": 0, "ignited": 0, "native_usec": 0, "native_usec_total": 0, "applied": 0, "posted": 0}
var _last_coupling_serial := 0
# Settled handoff (2026-12-05): a 64x64 tile whose Water particles (and every
# neighbouring tile's) stay under settle_speed for settle_ticks hands its
# particles back to native Water: (2r)^2 cells each, where they rest. Its
# native Water is then not absorbed again until a particle faster than
# wake_speed comes within one tile, after which contact absorption pulls the
# pool back into particles locally.
var water_viscosity := 0.1
var settle_enabled := true
# Per-tile settling (owner toggle): settles calm tiles one by one. Deposited
# native Water leaks into neighbouring particle tiles, which absorb it, drop
# new particles and wake the pool: a ping-pong between the two solvers that
# the owner wants kept as a selectable behaviour. Default: whole bodies.
var settle_per_tile := false
var settle_speed := 20.0
var wake_speed := 60.0
var settle_ticks := 180
var _tile_calm := {}
var _settled := PackedByteArray()
var _pending_deposits := PackedVector2Array()
var settle_stats := {"settled_tiles": 0, "settled_particles": 0, "woken_tiles": 0, "deposited_cells": 0}
var _wet_queue := 0
# Calm water (2026-12-05): when no particle has moved faster than calm_speed
# for calm_ticks completed steps, Salva runs 1 solver step per tick instead of
# the configured count; any faster particle restores it on the next tick.
var calm_steps_enabled := true
var calm_speed := 24.0
var calm_ticks := 45
var _calm_count := 0
var calm_active := false
var _absorb_water := {}
var _absorb_oil := {}
var _retire_water := PackedVector2Array()
var _retire_oil := PackedVector2Array()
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

# Salva thread cap (2026-12-05). Salva's parallel loops run on Rayon's global
# pool, which defaults to every logical core and then competes with the native
# pixel simulation's workers. Measured windowed on a 6-core/12-thread CPU,
# brushed water-silly-adv2, stock runtime, three interleaved repeats each:
# radius 5 / 2 steps 9.2 -> 5.6 ms with 4 threads (-39%), radius 3 / 2 steps
# 16.2 -> 10.8 ms (-33%), radius 2 / 4 steps 38.2 -> 35.1 ms (-8%). Rayon reads
# RAYON_NUM_THREADS once, when the global pool first starts, so this must run
# before any Salva step. An explicit environment value wins.
static func salva_thread_cap() -> int:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with("--salva-threads="): return clampi(int(value.substr(16)), 0, 64)
	return clampi(OS.get_processor_count() / 3, 2, 4)

var salva_threads := 0

func configure(owner: Control) -> void:
	host = owner
	salva_threads = salva_thread_cap()
	if salva_threads > 0 and OS.get_environment("RAYON_NUM_THREADS").is_empty():
		OS.set_environment("RAYON_NUM_THREADS", str(salva_threads))
	selected = OS.get_cmdline_user_args().has("--salva-flow")
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with("--salva-radius=") and float(value.substr(15)) in RADII:
			particle_radius = float(value.substr(15))
		if value.begins_with("--salva-segments="):
			steps_override = clampi(int(value.substr(17)), 0, 8)
		if value.begins_with("--salva-boundary=") and int(value.substr(17)) in BOUNDARY_BLOCKS:
			boundary_block = int(value.substr(17))
		if value == "--salva-boundary-untrimmed": boundary_trim = false
		if value == "--salva-boundary-packed": boundary.packed = true
		if value == "--salva-boundary-convex": boundary.convex = true
		if value.begins_with("--salva-convex-epsilon="): boundary.convex_epsilon = clampf(float(value.substr(23)), 0.5, 8.0)
		if value == "--salva-boundary-oriented":
			boundary.packed = true
			ProjectSettings.set_setting("physics/rapier/logic/oriented_concave_polyline_2d", true)
		if value == "--salva-no-coupling": coupling_enabled = false
		if value == "--salva-no-calm-steps": calm_steps_enabled = false
		if value == "--salva-no-settle": settle_enabled = false
		if value == "--salva-settle-tiles": settle_per_tile = true
		# Solver experiments (2026-12-05): kernel reach in particle radii (read
		# when a physics space is created) and Water XSPH viscosity.
		if value.begins_with("--salva-smoothing="):
			ProjectSettings.set_setting("physics/rapier/fluid/fluid_smoothing_factor", clampf(float(value.substr(18)), 1.0, 4.0))
		if value.begins_with("--salva-xsph="):
			water_viscosity = clampf(float(value.substr(13)), 0.0, 1.0)
	_rebind_needed = selected

func set_enabled(value: bool) -> Dictionary:
	if host == null or host.shared_workbench == null:
		return _receipt(false, "Open Workbench before selecting Salva Flow.")
	if not value:
		if _hybrid_owns_quantity():
			return _receipt(false, "Return transferred Water to native capacity and finish pending transactions before changing liquid ownership.")
		if not _handoff.is_empty() or host.workbench_salva.has_owned_liquid() or _oil_owned():
			return _receipt(false, "Erase particle Water and Oil or reset the World before returning to native authoring.")
		var disabled: Dictionary = host.workbench_salva.set_enabled(false)
		if not disabled.get("accepted", false): return disabled
		host.workbench_salva.shutdown("empty_particle_owner_disabled")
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
	host.workbench_salva.viscosity_coefficient = water_viscosity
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
	if block_size() > 0 and not boundary.ready():
		return {"accepted": false, "reason": "salva_boundary_pending"}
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
		_post_coupling()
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
		"pending_owner": _rebind_needed, "receipt": last_receipt.duplicate(true),
		"hybrid": hybrid_state(), "hybrid_lifecycle": _hybrid_lifecycle_receipt.duplicate(true),
		"oil": _oil_fluid.telemetry() if _oil_fluid != null else {},
		"boundary": boundary_telemetry(), "coupling": coupling_stats.duplicate(), "settle": settle_stats.duplicate()}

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
		service.admission_blocker = boundary.blocks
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
	return _hybrid.convert_to_particles(source, points, velocity)

func hybrid_return(destination: Rect2i, region: Rect2, maximum_count: int = 1) -> Dictionary:
	if _hybrid == null: return {"accepted": false, "reason": "Enable experimental Hybrid Water first."}
	if host.shared_workbench.busy() or not host.pending_microscenario_apply.is_empty():
		return {"accepted": false, "reason": "Wait for the current Workbench transaction."}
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
	var blocker := boundary.blocks if block_size() > 0 else Callable()
	for population: RefCounted in _populations():
		population.set_collision_groups(Boundary.FLUID_LAYER, mask)
		population.admission_blocker = blocker
	if block_size() <= 0:
		_close_boundary()
		return
	boundary.bind(host.rapier_bridge.physics_space())
	boundary.columns = maxi(1, host.world_extent.x / Boundary.CHUNK)
	boundary.block_size = block_size()
	host.simulation_worker.set_fluid_boundary(block_size(), BOUNDARY_TILE_BUDGET, boundary_trim)

func _pump_boundary() -> void:
	if host == null or not boundary.is_bound() or host.latest_snapshot == null: return
	var packet: PackedInt32Array = host.latest_snapshot.fluid_boundary_chunk_rectangles
	if not packet.is_empty(): boundary.queue(packet)
	# The first install is complete before Salva may step; later sand and terrain
	# changes stream in a bounded number of chunks per frame.
	boundary.process(4096 if not boundary.installed_once else 64, 0 if not boundary.installed_once else 2000)
	if not boundary.added.is_empty():
		# A population that cannot mutate now (a retirement awaiting its step)
		# keeps the rectangles until the next frame.
		var deferred := false
		for population: RefCounted in _populations():
			if population.displace_out_of(boundary.added) < 0: deferred = true
		if not deferred or boundary.added.size() > 2048: boundary.added.clear()

func _populations() -> Array[RefCounted]:
	var result: Array[RefCounted] = []
	if host != null and host.workbench_salva != null: result.append(host.workbench_salva)
	if _oil_fluid != null: result.append(_oil_fluid)
	if _hybrid_fluid != null: result.append(_hybrid_fluid)
	return result

func _reset_coupling() -> void:
	_tile_calm.clear()
	_settled = PackedByteArray()
	_pending_deposits = PackedVector2Array()
	_absorb_water.clear()
	_absorb_oil.clear()
	_absorb_attempt.clear()
	_retire_water = PackedVector2Array()
	_retire_oil = PackedVector2Array()
	_last_coupling_serial = 0
	if host != null and host.latest_snapshot != null and not host.latest_snapshot.salva_coupling.is_empty():
		_last_coupling_serial = int(host.latest_snapshot.salva_coupling.get("serial", 0))

func _close_boundary() -> void:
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
	boundary_block = block
	if selected and not _rebind_needed and host.workbench_salva.is_enabled():
		_close_boundary()
		_bind_boundary()
	return _receipt(true, "Salva boundary: %s." % ("exact terrain" if block_size() == 0 else "%d-cell blocks with packed powders" % block_size()))

func boundary_telemetry() -> Dictionary:
	var result := boundary.telemetry()
	result["block"] = block_size()
	if host != null and host.latest_snapshot != null: result["native_ms"] = host.latest_snapshot.fluid_boundary_time_ms
	return result

# --- Cell coupling --------------------------------------------------------
func _post_coupling() -> void:
	if not coupling_enabled or host == null or host.simulation_worker == null: return
	var water: RefCounted = host.workbench_salva
	var water_points: PackedVector2Array = water.snapshot_positions() if water.has_method("snapshot_positions") else PackedVector2Array()
	var oil_points := PackedVector2Array()
	var oil_velocities := PackedVector2Array()
	if _oil_fluid != null and _oil_fluid.has_owned_liquid():
		oil_points = _oil_fluid.snapshot_positions()
		oil_velocities = _oil_fluid.velocities()
		if oil_velocities.size() != oil_points.size(): oil_velocities.resize(oil_points.size())
	var water_velocities: PackedVector2Array = water.velocities()
	if water_velocities.size() != water_points.size(): water_velocities.resize(water_points.size())
	# With no particles left, keep calling while wet Sand still has to dry.
	if water_points.is_empty() and oil_points.is_empty() and _wet_queue == 0 and _pending_deposits.is_empty(): return
	host.simulation_worker.post_salva_coupling({"water_points": water_points, "water_velocities": water_velocities,
		"oil_points": oil_points, "oil_velocities": oil_velocities, "radius": particle_radius,
		"params": _coupling_params(), "generation": _bound_native_generation})
	coupling_stats.posted += 1

# Without particles no mechanical step completes (and none posts coupling);
# wet Sand still has to dry, so post an empty input once per native tick.
var _drying_posted_tick := -1
func _post_drying_only() -> void:
	if (_wet_queue <= 0 and _pending_deposits.is_empty()) or not coupling_enabled or host == null or host.latest_snapshot == null or not selected: return
	if host.workbench_salva.has_owned_liquid() or (_oil_fluid != null and _oil_fluid.has_owned_liquid()): return
	var tick: int = int(host.latest_snapshot.tick_index)
	if tick == _drying_posted_tick: return
	_drying_posted_tick = tick
	host.simulation_worker.post_salva_coupling({"water_points": PackedVector2Array(), "water_velocities": PackedVector2Array(),
		"oil_points": PackedVector2Array(), "oil_velocities": PackedVector2Array(), "radius": particle_radius,
		"params": _coupling_params(), "generation": _bound_native_generation})

# The posted parameters: the shared settings plus this tick's handoff data.
func _coupling_params() -> Dictionary:
	var params := coupling_params.duplicate()
	if settle_enabled and not _settled.is_empty(): params["settled_tiles"] = _settled
	params["rescue"] = boundary.packed
	if not _pending_deposits.is_empty():
		params["deposit_water"] = _pending_deposits
		_pending_deposits = PackedVector2Array()
	return params

func _consume_coupling() -> void:
	if host == null or host.latest_snapshot == null or not selected or _rebind_needed: return
	var result: Dictionary = host.latest_snapshot.salva_coupling
	if result.is_empty() or int(result.get("serial", 0)) <= _last_coupling_serial: return
	_last_coupling_serial = int(result.serial)
	if int(result.get("generation", -1)) != _bound_native_generation: return
	for key: String in ["wetted", "dried", "eroded", "erode_fast", "erode_front", "absorbed_cells", "lava_cells", "fires"]:
		coupling_stats[key] += int(result.get(key, 0))
	_wet_queue = int(result.get("wet_queue", 0))
	settle_stats.deposited_cells += int(result.get("deposited", 0))
	_update_settle(result.get("tile_speeds", PackedFloat32Array()))
	_update_calm(float(result.get("max_speed", INF)))
	coupling_stats.native_usec = int(result.get("usec", 0))
	coupling_stats.native_usec_total += int(result.get("usec", 0))
	coupling_stats.applied += 1
	_retire_water.append_array(result.get("quenched", PackedVector2Array()))
	_retire_oil.append_array(result.get("ignited", PackedVector2Array()))
	coupling_stats.quenched += (result.get("quenched", PackedVector2Array()) as PackedVector2Array).size()
	coupling_stats.ignited += (result.get("ignited", PackedVector2Array()) as PackedVector2Array).size()
	# Packed (hollow) boundary: relocate particles reported inside solid cells.
	var rescue_water: PackedVector2Array = result.get("rescue_water", PackedVector2Array())
	if not rescue_water.is_empty(): coupling_stats.rescued = int(coupling_stats.get("rescued", 0)) + maxi(0, host.workbench_salva.relocate_pairs(rescue_water))
	var rescue_oil: PackedVector2Array = result.get("rescue_oil", PackedVector2Array())
	if not rescue_oil.is_empty() and _oil_fluid != null: coupling_stats.rescued = int(coupling_stats.get("rescued", 0)) + maxi(0, _oil_fluid.relocate_pairs(rescue_oil))
	_accumulate(_absorb_water, result.get("absorbed_water", PackedInt32Array()))
	_accumulate(_absorb_oil, result.get("absorbed_oil", PackedInt32Array()))
	if not _retire_water.is_empty(): _retire_water = host.workbench_salva.retire_near(_retire_water)
	if not _retire_oil.is_empty() and _oil_fluid != null: _retire_oil = _oil_fluid.retire_near(_retire_oil)
	_admit_absorbed(_absorb_water, host.workbench_salva)
	if _oil_fluid != null: _admit_absorbed(_absorb_oil, _oil_fluid)

# Native reports per 2r bucket; pooling into 4r buckets keeps remainders from
# stranding (2r buckets turned 3,641 absorbed cells into only 14 particles).
func _accumulate(buckets: Dictionary, packed: PackedInt32Array) -> void:
	var size := maxi(1, int(round(4.0 * particle_radius)))
	for offset: int in range(0, packed.size() - 2, 3):
		var key := Vector2i(int(floor(packed[offset] / float(size))) * size + size / 2,
			int(floor(packed[offset + 1] / float(size))) * size + size / 2)
		buckets[key] = int(buckets.get(key, 0)) + packed[offset + 2]

# Every (2r)^2 absorbed native cells become one particle near where they were
# taken (the same quantity as Load start as particles' lattice). One batched
# admission per tick: each full bucket places its particle on top of the local
# particle column (the bucket centre is usually inside the body), alternating
# sides on later attempts.
const ABSORB_SIDE := [0.0, -1.0, 1.0, -2.0, 2.0]
var _absorb_attempt := {}

func _admit_absorbed(buckets: Dictionary, population: RefCounted) -> void:
	if buckets.is_empty(): return
	var cells_per_particle := maxi(1, int(round(4.0 * particle_radius * particle_radius)))
	var points := PackedVector2Array()
	var owners := {}
	for key: Vector2i in buckets:
		if int(buckets[key]) < cells_per_particle: continue
		var attempt: int = int(_absorb_attempt.get(key, 0))
		_absorb_attempt[key] = attempt + 1
		var x: float = key.x + ABSORB_SIDE[attempt % ABSORB_SIDE.size()] * 2.0 * particle_radius
		var top: float = population.column_top(x, particle_radius)
		var point := Vector2(x, minf(float(key.y), top - 2.0 * particle_radius) if is_finite(top) else float(key.y))
		points.append(point)
		owners[point] = key
		if points.size() >= 32: break
	if points.is_empty(): return
	var receipt: Dictionary = population.admit(points)
	if not receipt.get("accepted", false): return
	for point: Vector2 in receipt.get("admitted_points", PackedVector2Array()):
		var key: Vector2i = owners.get(point, Vector2i(-1, -1))
		if not buckets.has(key): continue
		buckets[key] = int(buckets[key]) - cells_per_particle
		_absorb_attempt.erase(key)
		coupling_stats.absorbed_particles += 1
		if int(buckets[key]) <= 0: buckets.erase(key)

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

# --- Settled handoff --------------------------------------------------------
func _update_settle(speeds: PackedFloat32Array) -> void:
	if not settle_enabled or host == null: return
	var columns := maxi(1, host.world_extent.x / 64)
	var count := columns * maxi(1, host.world_extent.y / 64)
	if _settled.size() != count:
		_settled = PackedByteArray()
		_settled.resize(count)
		_tile_calm.clear()
	var present := {}
	var fast: Array[int] = []
	for offset: int in range(0, speeds.size() - 1, 2):
		var tile := int(speeds[offset])
		var speed: float = speeds[offset + 1]
		present[tile] = true
		_tile_calm[tile] = int(_tile_calm.get(tile, 0)) + 1 if speed < settle_speed else 0
		if speed > wake_speed: fast.append(tile)
	for tile: int in _tile_calm.keys():
		if not present.has(tile): _tile_calm.erase(tile)
	# Wake settled tiles that any particle enters (a settled tile has none),
	# and settled tiles next to fast particles.
	for tile: int in present:
		if _settled[tile] != 0:
			_settled[tile] = 0
			settle_stats.woken_tiles += 1
	for tile: int in fast:
		for neighbour: int in _neighbours(tile, columns, count, true):
			if _settled[neighbour] != 0:
				_settled[neighbour] = 0
				settle_stats.woken_tiles += 1
	# Settle whole connected bodies only: every particle tile 8-connected to a
	# calm tile must be calm too. Settling one tile at a time leaked its
	# native Water into neighbours, which absorbed it and woke the pool.
	var water: RefCounted = host.workbench_salva
	if not water.has_owned_liquid() or not bool(water.telemetry().get("mutation_ready", false)): return
	var tiles: Array[int] = []
	var visited := {}
	for seed: int in _tile_calm:
		if visited.has(seed) or int(_tile_calm[seed]) < settle_ticks: continue
		var component: Array[int] = [seed]
		var calm := true
		visited[seed] = true
		var cursor := 0
		while cursor < component.size():
			var tile: int = component[cursor]
			cursor += 1
			if int(_tile_calm.get(tile, 0)) < settle_ticks: calm = false
			for neighbour: int in _neighbours(tile, columns, count, false):
				if present.has(neighbour) and not visited.has(neighbour):
					visited[neighbour] = true
					component.append(neighbour)
		if calm: tiles.append_array(component)
	if settle_per_tile:
		# Ping-pong mode: up to 4 calm tiles whose particle neighbours are
		# half-calm, regardless of the rest of their body.
		tiles.clear()
		for tile: int in _tile_calm:
			if int(_tile_calm[tile]) < settle_ticks: continue
			var calm_neighbours := true
			for neighbour: int in _neighbours(tile, columns, count, false):
				if present.has(neighbour) and int(_tile_calm.get(neighbour, 0)) < settle_ticks / 2: calm_neighbours = false
			if calm_neighbours: tiles.append(tile)
			if tiles.size() >= 4: break
	if tiles.is_empty(): return
	var chosen := {}
	for tile: int in tiles: chosen[tile] = true
	var positions: PackedVector2Array = water.snapshot_positions()
	var indices := PackedInt32Array()
	var deposits := PackedVector2Array()
	for index: int in positions.size():
		var point := positions[index]
		var tile := int(point.y / 64.0) * columns + int(point.x / 64.0)
		if chosen.has(tile):
			indices.append(index)
			deposits.append(point)
	if indices.is_empty(): return
	var receipt: Dictionary = water.request_retirement(indices, int(water.snapshot().get("population_revision", -1)))
	if not receipt.get("accepted", false): return
	_pending_deposits.append_array(deposits)
	for tile: int in tiles:
		_settled[tile] = 1
		_tile_calm.erase(tile)
	settle_stats.settled_tiles += tiles.size()
	settle_stats.settled_particles += indices.size()

func _neighbours(tile: int, columns: int, count: int, include_self: bool) -> Array[int]:
	var result: Array[int] = []
	var tx := tile % columns
	var ty := tile / columns
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0 and not include_self: continue
			var x := tx + dx
			var y := ty + dy
			var index := y * columns + x
			if x >= 0 and x < columns and y >= 0 and index < count: result.append(index)
	return result
