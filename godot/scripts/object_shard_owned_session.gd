extends "res://scripts/mechanical_interval_session.gd"

# Main-thread opt-in consumer of the production owner. The native World keeps
# every material identity and transaction. Scene nodes/resources represent its
# completed ownership receipts; this adapter never advances a separate solver.
const ORDINARY_BODIES: int = 16 # What an owner has unless it asks for more, up to the native limit.
const MAX_MATERIAL_BODIES: int = 256
const MAX_MATERIAL_SHAPES: int = 512
const MAX_TERRAIN_CHUNKS: int = 4096 # 64 by 64 cells each: the whole of the largest canvas
const MATERIAL_GRAVITY: float = 156.0
var _material_host: Node2D
var _material_bodies: Dictionary = {}
var _material_terrain: Dictionary = {}
var _material_frame: Dictionary = {}
var _material_session: int = 0
var _material_incarnation: int = 0
var _material_fault: String = ""
var _material_pose_serial: int = 0
var _material_events: Array[Dictionary] = []
var _geometry_usec: int = 0
var _terrain_usec: int = 0
var _material_gravity: float = MATERIAL_GRAVITY
var _material_lifetime_started: bool = false
var _material_retirement_pending: bool = false
var _material_world_custody: World2D
var _material_bounds := Rect2i()
# Activation is awake; the selected solver alone decides subsequent sleep.
var _material_awake_activations: int = 0
var _material_sleep_requests_awakened: int = 0
# Explicit M5 routing suppresses automatic re-promotion of rubble.
var _m5_enabled: bool = false
var _m5_pending: bool = false
var _m5_source_id: int = 0
var _m5_transaction: int = 0
var _m5_micro_destination: RefCounted
var _m5_retirement_pending: bool = false
var _m5_retirement_transaction: int = 0
var _m5_native_edit_pending: bool = false
var _m5_stage_timings: Array[Dictionary] = []
var _m5_record_timings: bool = false
var _m5_motion_contract: String = "shared_uniform60"


var _compact_capacity: int = 4
var _body_capacity: int = ORDINARY_BODIES

const ActorBinding = preload("res://scripts/object_shard_actor_binding.gd")
var _shared_actors: RefCounted
var shared_sample: Dictionary = {}
var shared_result: Dictionary = {}
var shared_refusal: Dictionary = {}
var shared_contact_trace_enabled := false


func bind_workbench_actors(session: Node) -> Dictionary:
	# The caller has handed off the existing actor space and removed its
	# old static terrain. Seed the immutable masks before first discovery.
	if not _material_boundary() or _interval_phase != "idle" or _interval_id != 0 \
			or _shared_actors != null or not _material_bodies.is_empty() or _m5_enabled:
		return {"accepted":false, "reason":"shared_initial_boundary"}
	if not _same_time(_material_gravity, MATERIAL_GRAVITY) or _m5_motion_contract != "shared_uniform60":
		return {"accepted":false, "reason":"shared_structures_gravity"}
	var candidate := ActorBinding.new()
	var failure := candidate.bind(self, session)
	if not failure.is_empty():
		return {"accepted":false, "reason":failure}
	var sample: Dictionary = candidate.seed(self)
	if sample.is_empty():
		return _material_hold("shared_initial_occupancy")
	_shared_actors = candidate
	shared_sample = sample
	return {"accepted":true, "reason":"shared_actors_bound", "session":sample.session,
		"epoch":sample.epoch, "actor_parts":sample.bodies.size(), "proxies":sample.states.size() / 17}


func shared_contact_trace() -> Array:
	if not _on_owner_thread() or _shared_actors == null: return []
	return _shared_actors.trace.duplicate(true)


func advance_segment(full_evidence: bool = true) -> Dictionary:
	if _shared_actors != null and _on_owner_thread() and _interval_phase == "prepared":
		var issue: String = _shared_actors.ready(self, _completed_segments == 0)
		if not issue.is_empty(): return _interval_refuse(issue)
	return super.advance_segment(full_evidence)


func complete_interval() -> Dictionary:
	var result: Dictionary = super.complete_interval()
	if not result.get("accepted",false) or _shared_actors == null: return result
	# A geometry continuation or a fresh discovery can change occupancy.
	# Freeze Workbench response at the completed native tick, before either
	# continuation or rig callback, and keep it paired with that last sample.
	var response: Dictionary = _completed_hulls if not _completed_hulls.is_empty() else _native_world.workbench_coupling_results()
	_completed_hulls = {}
	shared_sample = _shared_actors.complete(self)
	if shared_sample.is_empty():
		return _interval_quarantine("shared_actor_completion")
	if not response.get("valid",false) or response.get("sample_tick",-1) != _native_tick_before \
			or response.get("session") != shared_sample.session or response.get("epoch") != shared_sample.epoch:
		return _interval_quarantine("shared_actor_response_frontier")
	shared_result = response
	if shared_refusal.get("interval",-1) == _interval_id:
		result["unsupported_requests"] = shared_refusal.counts.duplicate()
	result["actor_step"] = _shared_actors.session.tick
	result["actor_session"] = shared_sample.session
	result["actor_epoch"] = shared_sample.epoch
	return result


func initialize_material_owner(host: Node2D, world: Object, bounds: Rect2i,
		gravity: float = MATERIAL_GRAVITY, native_motion_contract: String = "shared_uniform60", compact_capacity: int = 4,
		body_capacity: int = ORDINARY_BODIES) -> Dictionary:
	if _material_lifetime_started or not _material_fault.is_empty():
		return {"accepted":false,"reason":"material_owner_single_lifetime"}
	if not _on_owner_thread() or not is_instance_valid(host) or not host.is_inside_tree():
		return {"accepted":false,"reason":"material_host"}
	if not host.global_transform.is_equal_approx(Transform2D.IDENTITY):
		return {"accepted":false,"reason":"native_coordinates_require_identity_host"}
	if not is_instance_valid(world) or not world.is_class("CyberNativeCellWorld"):
		return {"accepted":false,"reason":"actual_native_world_required"}
	if not is_finite(gravity) or gravity < 0.0 or gravity > 1000.0:
		return {"accepted":false,"reason":"material_gravity"}
	if native_motion_contract not in ["shared_uniform60","diagnostic_fixed60"]:
		return {"accepted":false,"reason":"native_motion_contract"}
	var status: Dictionary = world.object_shard_status()
	if not status.get("attached",false):
		var attached: Dictionary = world.object_shard_attach(bounds, compact_capacity) if body_capacity == ORDINARY_BODIES \
			else world.object_shard_attach(bounds, compact_capacity, body_capacity)
		if not attached.get("ok",false):
			return {"accepted":false,"reason":"native_attachment","native_receipt":attached}
		status = world.object_shard_status()
	if compact_capacity not in [4,8,16] or int(status.get("compact_slots", -1)) != compact_capacity:
		return {"accepted":false,"reason":"compact_capacity_mismatch"}
	_compact_capacity = compact_capacity
	if body_capacity < ORDINARY_BODIES or body_capacity > MAX_MATERIAL_BODIES or int(status.get("max_bodies",-1)) != body_capacity:
		return {"accepted":false,"reason":"body_capacity_mismatch"}
	_body_capacity = body_capacity
	roster_shape_capacity = MemberRoster.MAX_SHAPES * body_capacity / ORDINARY_BODIES
	if int(status.get("active_bodies",0)) != 0 or status.get("promotion_pending",false):
		return {"accepted":false,"reason":"existing_material_population_requires_reconstruction"}
	var no_bodies: Array[RigidBody2D] = []
	var error: Error = initialize_cohort(host.get_world_2d().space,no_bodies,PackedVector2Array(),PackedInt64Array())
	if error != OK:
		return {"accepted":false,"reason":"mechanical_owner","error":error}
	_material_lifetime_started = true
	_material_bounds = bounds
	_material_host = host
	_material_world_custody = host.get_world_2d()
	_material_gravity = gravity
	_m5_motion_contract = native_motion_contract
	_material_session = int(status.session)
	_material_incarnation = int(status.world_incarnation)
	if canvas_frame: _install_canvas_frame()
	var bound: Dictionary = bind_native_world(world)
	if not bound.get("accepted",false):
		shutdown()
		return bound
	return synchronize_population(false)


# The cells end at the canvas edge, so a loose piece must rest there too. One
# cell inside the edge keeps its conservative raster on the canvas. Only loose
# pieces meet this frame; actors keep their own rules at the edge.
# The ordinary Workbench asks for it. The M5 routes read back mask 1 exactly.
var canvas_frame: bool = false
const FRAME_LAYER: int = 1 << 19
const FRAME_DEPTH: float = 256.0


func _install_canvas_frame() -> void:
	var frame := StaticBody2D.new()
	frame.name = "CanvasFrame"
	frame.collision_layer = FRAME_LAYER
	frame.collision_mask = 0
	var inner := Rect2(_material_bounds).grow(-1.0)
	var outer := inner.grow(FRAME_DEPTH)
	for side: Rect2 in [Rect2(outer.position,Vector2(outer.size.x,FRAME_DEPTH)),
			Rect2(Vector2(outer.position.x,inner.end.y),Vector2(outer.size.x,FRAME_DEPTH)),
			Rect2(Vector2(outer.position.x,inner.position.y),Vector2(FRAME_DEPTH,inner.size.y)),
			Rect2(Vector2(inner.end.x,inner.position.y),Vector2(FRAME_DEPTH,inner.size.y))]:
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = side.size
		collision.shape = shape
		collision.position = side.get_center()
		frame.add_child(collision)
	_material_host.add_child(frame)


func _material_boundary() -> bool:
	return (_on_owner_thread() and _initialized and _native_is_current()
		and _interval_phase in ["idle","ready"] and not _interval_dispatch
		and _queued_commands.is_empty() and _material_fault.is_empty())


func _material_hold(reason: String, detail: Dictionary = {}) -> Dictionary:
	_material_fault = reason
	_cohort_fault = "material_" + reason
	return {"accepted":false,"reason":reason,"detail":detail.duplicate(true),
		"requires_world_replacement":true,"consumed_delta":_consumed_delta}


var _installed_grid: Array = []
var _installed_version: int = 0 # Of that grid, as native counts them; 0 if it does not.


var _roster_later := false
var _roster_due := false
var _hold_roster := false # Several shapes are being installed; the roster is checked once after the last.


func _read_material_frame(full_evidence: bool = true, frozen_grid: bool = false) -> bool:
	# This private synchronization frame is never a public/presentation cache.
	# material_snapshot() always asks native for fresh complete current carriers.
	if frozen_grid and not full_evidence and served_covers and not _m5_enabled and _native_world.has_method("object_shard_pending_snapshot"):
		_material_frame = _native_world.object_shard_pending_snapshot()
	elif frozen_grid and not full_evidence and _native_world.has_method("object_shard_sync_snapshot"):
		_material_frame = _native_world.object_shard_sync_snapshot()
	else:
		_material_frame = _native_world.object_shard_snapshot(false,full_evidence)
	return (_material_frame.get("ok",false) and int(_material_frame.get("session",0)) == _material_session
		and int(_material_frame.get("world_incarnation",0)) == _material_incarnation)


# Bounding boxes taken in as pieces in one turn, or 0 for all there is. A cut can free a
# dozen large parts at once, and taking them all in one frame stops the picture.
var intake_area: int = 0
# And how many pieces, small or large: each one born rebuilds the ground around it.
var intake_pieces: int = 0
# The turn being counted, and what it has taken so far: a cut and what gives way after it
# can both ask within one turn.
var _intake_tick: int = -1
var _intake_taken: int = 0
var _intake_born: int = 0


func synchronize_population(discover: bool = true, maximum_operations: int = 256) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	_roster_later = not _m5_enabled
	_roster_due = false
	var result: Dictionary = _synchronize_population(discover, maximum_operations)
	_roster_later = false
	if _roster_due:
		_roster_due = false
		var roster: Dictionary = _reconcile_material_members()
		if not roster.get("accepted",false): return roster
		if result.has("roster"): result.roster = roster_status()
	_cost("synchronize_usec", Time.get_ticks_usec() - started)
	return result


func _shed(discovery: Dictionary) -> bool:
	return discovery.get("ok",false) and str(discovery.get("detail","")).begins_with("small ")


func _intake_full() -> bool:
	return (intake_area > 0 and _intake_taken >= intake_area) or (intake_pieces > 0 and _intake_born >= intake_pieces)


func _synchronize_population(discover: bool, maximum_operations: int) -> Dictionary:
	if _m5_pending:
		return {"accepted":false,"reason":"m5_transfer_pending","custody":m5_status()}
	if _m5_enabled:
		discover = false
	_terrain_read = false
	if not _material_boundary() or maximum_operations < 1 or maximum_operations > 512:
		return {"accepted":false,"reason":"material_boundary","fault":_material_fault}
	var deferred: Dictionary = {}
	var tick: int = _native_world.get_tick_index()
	if tick != _intake_tick:
		_intake_tick = tick; _intake_taken = 0; _intake_born = 0
	if _intake_full(): discover = false
	for operation: int in range(maximum_operations):
		if not _read_material_frame(false,true):
			return _material_hold("native_material_readback")
		var reabsorption: Dictionary = _material_frame.get("reabsorption",{})
		if reabsorption.get("present",false):
			var returned: Dictionary = _synchronize_reabsorption(reabsorption)
			if not returned.get("accepted",false):
				return returned
			continue
		var changed: bool = false
		# Each piece acknowledges its own shape, so one frame and one roster
		# check serve them all. A retirement keeps its own place in the order.
		var batch: Array = []
		if not _m5_enabled:
			for shard: Dictionary in _material_frame.shards:
				if not _material_bodies.has(int(shard.id)) or not shard.get("geometry_pending",false): continue
				if shard.rectangles.is_empty(): break
				batch.append(shard)
		if batch.size() > 1:
			_hold_roster = true
			var refused: Dictionary = {}
			for shard: Dictionary in batch:
				var placed: Dictionary = _install_material_geometry(shard)
				if not placed.get("accepted",false):
					refused = placed
					break
			_hold_roster = false
			if not refused.is_empty(): return refused
			if not _roster_later:
				var together: Dictionary = _reconcile_material_members()
				if not together.get("accepted",false): return together
			for shard: Dictionary in batch:
				if not _ack_material(shard,"GeometryInstalled"): return _material_hold("native_geometry_acknowledgement")
			continue
		for shard: Dictionary in _material_frame.shards:
			if _material_bodies.has(int(shard.id)) and shard.get("geometry_pending",false):
				var installed: Dictionary = _install_material_geometry(shard)
				if not installed.get("accepted",false):
					return installed
				var kind: String = "BodyRetired" if installed.get("retired",false) else "GeometryInstalled"
				if not _ack_material(shard,kind):
					return _material_hold("native_geometry_acknowledgement")
				changed = true
				break
		if changed:
			continue
		var promotion: Dictionary = _material_frame.promotion
		if promotion.get("present",false):
			var shard: Dictionary = _find_material(int(promotion.id)) if _m5_enabled else _synchronized_row(int(promotion.id))
			if shard.is_empty():
				return _material_hold("promotion_inventory_missing")
			match str(shard.lifecycle):
				"Prepared":
					var reserved: Dictionary = _reserve_material_body(shard)
					if not reserved.get("accepted",false):
						if reserved.get("deferred",false):
							deferred = reserved
							discover = false
							continue
						return reserved
					if not _ack_material(shard,"PhysicsReserved"):
						return _material_hold("native_reservation_acknowledgement")
					# What is still loose after a large intake waits for the next turn.
					_intake_taken += int(shard.width)*int(shard.height)
					_intake_born += 1
					if _intake_full(): discover = false
				"CommittedInactive":
					var terrain: Dictionary = _install_required_terrain(promotion.chunks)
					if not terrain.get("accepted",false):
						return terrain
					if not _ack_material(shard,"TerrainInstalled",{"chunks":_required_chunks(promotion.chunks,terrain.chunks)}):
						return _material_hold("native_terrain_acknowledgement")
					if not _m5_enabled:
						# That receipt changed the piece's phase and nothing else in its row,
						# so it can be set moving on the same reading.
						var ready: Dictionary = shard.duplicate()
						ready["lifecycle"] = "ReadyToActivate"
						var moving: Dictionary = _activate_material_body(ready)
						if not moving.get("accepted",false): return moving
						if not _ack_material(ready,"BodyActivated"):
							return _material_hold("native_activation_acknowledgement")
				"ReadyToActivate", "MaskApplied":
					var activated: Dictionary = _activate_material_body(shard)
					if not activated.get("accepted",false):
						return activated
					if not _ack_material(shard,"BodyActivated"):
						return _material_hold("native_activation_acknowledgement")
				_:
					return _material_hold("unknown_promotion_phase",promotion)
			continue
		# Normal reconciliation uses the complete live shape validation,
		# but only a promotion or repair needs per-chunk receipts.
		var terrain: Dictionary = _install_material_terrain(false)
		if not terrain.get("accepted",false):
			return terrain
		# The sparse projection returns every current inventory ID. Identity,
		# dimensions and mass are replaced on activation or geometry install.
		var retained: Variant = _material_frame.get("retained_ids",{})
		if retained is Dictionary: for shard: Dictionary in _material_frame.shards:
			if shard.get("owns_inventory",false):
				retained[int(shard.id)] = true
			if _material_bodies.has(int(shard.id)):
				_material_bodies[int(shard.id)].native = _cached_native_identity(shard)
		for id: Variant in _material_bodies.keys():
			if not retained.has(id):
				var retired: Dictionary = _retire_material_body(int(id))
				if not retired.get("accepted",false):
					return retired
		if discover:
			var discovery: Dictionary = _native_world.object_shard_prepare_next()
			# A census in progress changes nothing a frame would show. A small part
			# that turns to rubble asks nothing of the solver: one frame, read after
			# the last of them, shows them all.
			var steps: int = 0
			var shed: bool = false
			while str(discovery.get("detail","")).begins_with("Discovering") or _shed(discovery):
				shed = shed or _shed(discovery)
				steps += 1
				if steps >= 200: break
				discovery = _native_world.object_shard_prepare_next()
			_cost("survey_steps", steps) # What the World's worker had not already done.
			if discovery.get("ok",false):
				continue
			if str(discovery.get("detail","")).begins_with("Survey waits"):
				discover = false
				# Small losses are waiting to be looked into together. This frame stands.
				if not shed and steps == 0 and _terrain_read_back():
					return {"accepted":true,"reason":"material_population_current","operations":operation + 1,
						"body_count":_material_bodies.size(),"roster":roster_status(),
						"native_tick":int(_material_frame.tick),"admission":_material_frame.admission.duplicate(true),"deferred_admission":deferred}
			if str(discovery.get("outcome","")) not in ["Busy","Capacity","Unsupported","UnknownBoundary"]:
				return _material_hold("native_discovery",discovery)
			if shed: continue
			# This frame already said that nothing is waiting and nothing changed.
			var known: Dictionary = _material_frame.admission
			if steps == 0 and _terrain_read_back() and str(discovery.get("outcome","")) == "Busy" and known.get("census_complete",false) \
					and int(known.get("pending_mutations",1)) == 0 and int(known.get("eligible",1)) == 0:
				return {"accepted":true,"reason":"material_population_current","operations":operation + 1,
					"body_count":_material_bodies.size(),"roster":roster_status(),
					"native_tick":int(_material_frame.tick),"admission":known.duplicate(true),"deferred_admission":deferred}
			if not _read_material_frame(false,true):
				return _material_hold("native_discovery_readback")
			if not _material_frame.admission.get("census_complete",false):
				continue
		if not _terrain_read_back(): return _material_hold("material_terrain_current_readback")
		return {"accepted":true,"reason":"material_population_current","operations":operation + 1,
			"body_count":_material_bodies.size(),"roster":roster_status(),
			"native_tick":int(_material_frame.tick),"admission":_material_frame.admission.duplicate(true),
			"deferred_admission":deferred}
	# A finite discovery budget defers admission without consuming native or
	# mechanical time. A staged material transaction remains paused for retry.
	return {"accepted":false,"reason":"material_synchronization_deferred","deferred":true,
		"operations":maximum_operations,"native_tick":int(_material_frame.get("tick",-1))}


func begin_interval(segment_count: int, interval_delta: float = 1.0 / 60.0) -> Dictionary:
	if _shared_actors != null and _on_owner_thread():
		if not _same_time(interval_delta, ActorBinding.DELTA):
			return _interval_refuse("shared_actors_require_60hz_interval")
		var issue: String = _shared_actors.ready(self)
		if not issue.is_empty(): return _interval_refuse(issue)
	if _m5_enabled and _m5_motion_contract == "shared_uniform60" and int(m5_status().get("motion_active",0)) > 0:
		var contract: Dictionary = m5_motion_contract()
		if not contract.get("accepted",false):
			return _m5_refusal_with_custody({"accepted":false,"reason":contract.reason,"motion_contract":contract})
	if _m5_enabled and _interval_phase == "idle" and _native_is_current():
		var bodies: Array = []
		for id: Variant in _material_bodies:
			bodies.append({"id":int(id),"node":_material_bodies[id].node})
		var contacts: Dictionary = _m5_operation("bind_native_contacts",null,
			{"space":_space,"full_bodies":bodies},false)
		if not contacts.get("accepted",false):
			return contacts
	return super.begin_interval(segment_count,interval_delta)


# 0 = legacy API, 1 = native cohort and worker hulls, 2 = also join a
# motion job per segment (diagnostic only, adds a dependency barrier).
var worker_mode: int = (2 if "--segment-worker" in OS.get_cmdline_user_args() else 1) \
	if "--independent-simulation" in OS.get_cmdline_user_args() else 0


func run_material_interval(segment_count: int = 4, commands: Array[Dictionary] = [], background: bool = false) -> Dictionary:
	# A prepared or frozen transfer intentionally differs from its last live
	# mechanical observation. Refuse before validating or stepping that resource.
	if _m5_pending:
		return {"accepted":false,"reason":"m5_transfer_pending"}
	if _m5_micro_destination != null:
		var compact_ready: Dictionary = _m5_micro_destination.validate_before_interval()
		if not compact_ready.get("accepted",false):
			return compact_ready
	# The last turn closed on exactly this: every piece placed, every part looked for.
	# If nothing was asked of native since, only the solver's own answer is still due.
	var settled: bool = not _settled.is_empty() and not _m5_enabled and _native_world.object_shard_answers() == _settled
	_settled = PackedInt64Array()
	if settled:
		_terrain_read = false
		if not _terrain_read_back(): return _material_hold("material_terrain_current_readback")
	else:
		var synchronized: Dictionary = synchronize_population()
		if not synchronized.get("accepted",false):
			return synchronized
	if not commands.is_empty():
		var submitted: Dictionary = submit_commands({"generation":_generation,"roster_revision":_roster_revision,
			"sequence":_accepted_sequence + 1,"target_step":_manual_step_count + 1,"commands":commands})
		if not submitted.get("accepted",false):
			return submitted
	if solver_steps != _shared_steps:
		if not _native_world.object_shard_set_motion_share(solver_steps): return {"accepted":false,"reason":"native_motion_share"}
		_shared_steps = solver_steps
	if not _rest_sealed.is_empty():
		_rest_check_sealed("before_begin")
	var admitted: Dictionary = begin_interval(segment_count)
	if not _rest_sealed.is_empty():
		_rest_check_sealed("begin_interval")
	if not admitted.get("accepted",false):
		return admitted
	for index: int in range(segment_count):
		var preparing := Time.get_ticks_usec()
		var prepared: Dictionary = prepare_segment(worker_mode if background else 0)
		_cost("prepare_usec", Time.get_ticks_usec() - preparing)
		if not prepared.get("accepted",false):
			return prepared
		# This synchronous owner consumes only success/accounting here. Any
		# interrupted or refused segment still returns full current custody.
		var advanced: Dictionary = advance_segment(false)
		if not advanced.get("accepted",false):
			return advanced
	if background and _native_world.has_method("mechanical_async_submit") and _native_world.mechanical_async_submit(_lease_request()):
		return {"pending":true,"accepted":false}
	return finish_material_interval()


var _closing_turn: bool = false
var _settled := PackedInt64Array() # What native had answered when the last turn closed.
# Which of the turn's solver steps has just been taken, counted from one, and how long
# each is. The same numbers whether the World is told of each or of all together.
var _solver_part: int = 0


func solver_segment() -> int:
	return _completed_segments * solver_steps + _solver_part


func solver_segment_delta() -> float:
	return _segment_delta / solver_steps


func _between_solver_steps(part: int) -> void:
	if _shared_actors == null or not (shared_contact_trace_enabled or _shared_actors.session.reads_segments()): return
	_solver_part = part
	ClassDB.class_call_static(EXPECTED_SERVER_CLASS, &"space_flush_queries", _space)
	if shared_contact_trace_enabled: _shared_actors.record_segment_contacts(self)
	_shared_actors.observe_bearing(self)
	_solver_part = 0


var _shared_steps: int = 1 # The solver steps native was last told one motion stands for.


func finish_material_interval() -> Dictionary:
	var completed: Dictionary = complete_interval()
	if not _rest_sealed.is_empty():
		_rest_check_sealed("complete_interval")
	if not completed.get("accepted",false):
		return completed
	_closing_turn = true
	var continued: Dictionary = synchronize_population()
	_closing_turn = false
	if not continued.get("accepted",false):
		completed["continuation"] = continued
		completed["accepted"] = false
		completed["reason"] = "completed_interval_population_pending"
	elif str(continued.get("reason","")) == "material_population_current" and _native_world.has_method("object_shard_answers"):
		_settled = _native_world.object_shard_answers()
	return completed


# M5-TOWER-CONTINUATION-006 opt-in jam arrest (default off). Native decides
# every arrest; this owner only restores the exact previous transform it
# recorded before the step and applies the authenticated velocity.
var _contact_arrest_enabled: bool = false
var _contact_arrest_restitution: float = 0.0
var _rewind_transforms: Array[Transform2D] = []
var _rewind_rotations: Dictionary = {}
# The selected backend re-derives a binary32 rotation basis from the stored
# angle; a restored transform returns its exact origin and a basis within this
# bound (1e-5 per component, about 1e-5 rad). Anything larger is refused.
const REWIND_BASIS_TOLERANCE: float = 1.0e-5


static func _rewind_matches(actual: Transform2D, target: Transform2D) -> bool:
	return (actual.origin == target.origin
		and absf(actual.x.x - target.x.x) <= REWIND_BASIS_TOLERANCE and absf(actual.x.y - target.x.y) <= REWIND_BASIS_TOLERANCE
		and absf(actual.y.x - target.y.x) <= REWIND_BASIS_TOLERANCE and absf(actual.y.y - target.y.y) <= REWIND_BASIS_TOLERANCE)


func set_debris_sleep(enabled: bool) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world == null or not _native_world.has_method("object_shard_set_debris_sleep"):
		return {"accepted": false, "reason": "debris_sleep_unavailable"}
	if _stepping or _interval_dispatch or _interval_phase in ["prepared", "dispatching", "awaiting_native"]:
		return {"accepted": false, "reason": "between_segments_required"}
	return _native_world.call("object_shard_set_debris_sleep", enabled)


# OBJECTSHARD-M5-SLEEP-LOAD-TRANSMISSION-001: 0 Off (legacy sleep, no load),
# 1 Wake (sleepers' weight reaches the support like awake rubble; keeps it awake),
# 2 Rest (same weight and moment held as a solver force; a settled support may sleep).
func set_debris_sleep_load(mode: int) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world == null or not _native_world.has_method("object_shard_set_debris_sleep_load"):
		return {"accepted": false, "reason": "debris_sleep_load_unavailable"}
	if _stepping or _interval_dispatch or _interval_phase in ["prepared", "dispatching", "awaiting_native"]:
		return {"accepted": false, "reason": "between_segments_required"}
	return _native_world.call("object_shard_set_debris_sleep_load", mode)


func debris_sleep_load_status(full: bool = false) -> Dictionary:
	if not _on_owner_thread() or _native_world == null or not _native_world.has_method("object_shard_debris_sleep_load_status"):
		return {}
	return _native_world.call("object_shard_debris_sleep_load_status", full)


func set_contact_arrest(enabled: bool, restitution: float = 0.0) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world == null or not _native_world.has_method("object_shard_set_contact_arrest"):
		return {"accepted": false, "reason": "contact_arrest_unavailable"}
	# Only between segments: a stepping, dispatching or prepared segment has no
	# pre-step rewind frontier recorded for a newly enabled arrest.
	if _stepping or _interval_dispatch or _interval_phase in ["prepared", "dispatching", "awaiting_native"]:
		return {"accepted": false, "reason": "between_segments_required"}
	var result: Dictionary = _native_world.call("object_shard_set_contact_arrest", enabled, restitution)
	if result.get("accepted", false):
		_contact_arrest_enabled = bool(result.get("enabled", false))
		_contact_arrest_restitution = float(result.get("restitution", 0.0))
	return result


func contact_arrest_status() -> Dictionary:
	return {"enabled": _contact_arrest_enabled, "restitution": _contact_arrest_restitution}


# OBJECTSHARD-SUPPORTED-REST-001 (research, default off). Native certifies an
# owner that has rested at one exact pose under repeated arrests; this owner
# then sleeps it in the solver at the rewound pose with zero velocity, and
# clears sleeping again when native publishes a wake. The solver may also wake
# it (contact, impulse); native then drops the certificate.
var _supported_rest_enabled: bool = false


func set_supported_rest(mode: int) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world == null or not _native_world.has_method("object_shard_set_supported_rest"):
		return {"accepted": false, "reason": "supported_rest_unavailable"}
	if _stepping or _interval_dispatch or _interval_phase in ["prepared", "dispatching", "awaiting_native"]:
		return {"accepted": false, "reason": "between_segments_required"}
	var result: Dictionary = _native_world.call("object_shard_set_supported_rest", mode)
	if result.get("accepted", false):
		_supported_rest_enabled = int(result.get("mode", 0)) != 0
	return result


func supported_rest_status(full: bool = false) -> Dictionary:
	if not _on_owner_thread() or _native_world == null or not _native_world.has_method("object_shard_supported_rest_status"):
		return {}
	var status: Dictionary = _native_world.call("object_shard_supported_rest_status", full)
	status["session_enabled"] = _supported_rest_enabled
	status["gravity_resets"] = _rest_gravity_resets
	status["gravity_reset_impulse"] = _rest_gravity_impulse
	if full:
		status["wake_witness"] = _rest_wake_witness.duplicate(true)
	return status


# Rest instructions (two-phase because the selected backend wakes a body whose
# transform changed since its last step): "arm" is a zero-velocity arrest
# rewind that also holds this body's gravity for its next step; "seal" is
# velocity-only on an armed body: restore its gravity and sleep it; "release"
# restores gravity and stays awake; "wake" clears sleeping. Anything else, or
# an instruction that does not match its exact form, is refused.
var _rest_armed: Dictionary = {}
# Evidence only: sealed bodies and where the first non-native wake was seen.
var _rest_sealed: Dictionary = {}


func _rest_check_sealed(point: String) -> void:
	for rid: Variant in _rest_sealed.keys():
		if not (rid as RID).is_valid() or not bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)):
			_rest_sealed.erase(rid)
			_cost("rest_woken_" + point, 1)


func _rest_action(response: Dictionary, rewind: bool, target: Vector2, target_angular: float, rid: RID) -> String:
	var action: String = str(response.get("rest", ""))
	if action == "":
		return "" if not bool(response.get("sleeping", true)) else "invalid"
	if not _supported_rest_enabled and action in ["arm", "seal"]:
		return "invalid"
	var zero: bool = target == Vector2.ZERO and target_angular == 0.0
	match action:
		"arm":
			return action if rewind and zero and not bool(response.get("sleeping", true)) else "invalid"
		"seal":
			return action if (not rewind and zero and bool(response.get("sleeping", false))
				and _rest_armed.has(rid)) else "invalid"
		"release", "wake":
			return action if not bool(response.get("sleeping", true)) else "invalid"
	return "invalid"


func _apply_rest_action(rid: RID, action: String) -> void:
	match action:
		"arm":
			if not _rest_armed.has(rid):
				_rest_armed[rid] = {"gravity_scale": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)),
					"step": _manual_step_count}
			PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		"seal", "release", "wake":
			if action == "seal":
				_rest_sealed[rid] = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
			else:
				_rest_sealed.erase(rid)
			if _rest_armed.has(rid):
				PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, float(_rest_armed[rid].gravity_scale))
				_rest_armed.erase(rid)
	if action != "":
		_cost("rest_" + action, 1)


# Safety: an armed body never stays weightless past one further step without
# an instruction (a refused or missing seal restores its gravity here).
func _expire_rest_arms() -> void:
	for rid: Variant in _rest_armed.keys():
		if _manual_step_count - int(_rest_armed[rid].step) > 1:
			if (rid as RID).is_valid():
				PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, float(_rest_armed[rid].gravity_scale))
			_rest_armed.erase(rid)
			_cost("rest_arm_expired", 1)


func _rest_sleeping_count() -> int:
	var count: int = 0
	for rid: RID in _body_rids:
		if rid.is_valid() and bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)):
			count += 1
	return count


var _rest_asleep_before: Array[int] = []
var _rest_wake_witness: Array = []


# Evidence only: which colliders touch a body the solver woke during a step.
func _rest_touching(rid: RID, margin: float = 0.05) -> Array:
	var touching: Array = []
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if state == null:
		return touching
	var body_transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	for index: int in range(mini(PhysicsServer2D.body_get_shape_count(rid), 8)):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape_rid = PhysicsServer2D.body_get_shape(rid, index)
		query.transform = body_transform * PhysicsServer2D.body_get_shape_transform(rid, index)
		query.margin = margin
		query.exclude = [rid]
		for hit: Dictionary in state.intersect_shape(query, 8):
			var other: RID = hit.get("rid", RID())
			var collider: Object = hit.get("collider", null)
			var label: String = "other"
			if collider is StaticBody2D:
				label = "static:" + str((collider as Node).name).left(24)
			elif _body_rids.has(other):
				label = "material_body:" + ("asleep" if bool(PhysicsServer2D.body_get_state(other, PhysicsServer2D.BODY_STATE_SLEEPING)) else "awake")
			elif other.is_valid() and PhysicsServer2D.body_get_mode(other) == PhysicsServer2D.BODY_MODE_RIGID:
				label = "rigid:" + ("asleep" if bool(PhysicsServer2D.body_get_state(other, PhysicsServer2D.BODY_STATE_SLEEPING)) else "awake")
			if not touching.has(label):
				touching.append(label)
	return touching


# Evidence only (OBJECTSHARD-SUPPORTED-REST-001): direct solver state of chosen
# bodies right after each Rapier step ("solver") and after each accepted native
# segment ("native"), bounded. No decision reads it.
var _motion_trace_ids: Array[int] = []
var _motion_trace: Array = []
# Evidence only (P1 qualification): an optional observer called after each
# solver step ("solver") and each accepted native segment ("native"). Unset by
# default; it must not mutate physics or native state. No decision reads it.
var diagnostic_step_observer: Callable = Callable()


func set_motion_trace(ids: Array[int]) -> void:
	_motion_trace_ids = ids.duplicate()
	_motion_trace.clear()


func motion_trace(clear: bool = false) -> Array:
	var copy: Array = _motion_trace.duplicate(true)
	if clear:
		_motion_trace.clear()
	return copy


func _trace_motion(phase: String) -> void:
	if _motion_trace_ids.is_empty() or _motion_trace.size() >= 8192:
		return
	for id: int in _motion_trace_ids:
		if not _material_bodies.has(id) or not is_instance_valid(_material_bodies[id].node):
			continue
		var rid: RID = _material_bodies[id].node.get_rid()
		var t: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var v: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		_motion_trace.append({"phase": phase, "id": id, "rid": str(rid.get_id()), "solver_step": _manual_step_count,
			"segment": _completed_segments, "interval": _interval_id, "x": t.origin.x, "y": t.origin.y,
			"rotation": t.get_rotation(), "vx": v.x, "vy": v.y,
			"omega": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
			"gravity_scale": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE))})


func _after_native_segment() -> void:
	if shared_contact_trace_enabled and _shared_actors != null:
		_shared_actors.record_segment_contacts(self)
	_trace_motion("native")
	if diagnostic_step_observer.is_valid():
		diagnostic_step_observer.call("native")


# The selected backend integrates gravity into a sleeping body's velocity
# without moving it. A sealed body still asleep at its exact sealed transform
# is held by its certified support: that stored velocity is the support
# reaction, removed here (counted, with the removed impulse) so it never
# leaks out on wake. A moved or woken body is never touched.
var _rest_gravity_resets: int = 0
var _rest_gravity_impulse: float = 0.0


func _reset_sealed_gravity() -> void:
	for rid: Variant in _rest_sealed.keys():
		if not (rid as RID).is_valid() or not bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)):
			continue
		if Transform2D(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)) != _rest_sealed[rid]:
			continue
		var linear: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		if linear == Vector2.ZERO and angular == 0.0:
			continue
		_rest_gravity_resets += 1
		_rest_gravity_impulse += linear.length() * float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		var slot: int = _body_rids.find(rid)
		if slot >= 0:
			_linear_velocities[slot] = Vector2.ZERO
			_angular_velocities[slot] = 0.0
			_sleeping[slot] = true
			# Keep the completed publication (native's readback) in step: the
			# pending completed sample, or an already materialized one.
			if _observation_pending and slot < _completed_linear.size():
				_completed_linear[slot] = Vector2.ZERO
				_completed_angular[slot] = 0.0
				_completed_sleeping[slot] = true
			var published: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
			if published.size() >= (slot + 1) * 10:
				published[slot * 10 + 3] = 0.0
				published[slot * 10 + 4] = 0.0
				published[slot * 10 + 5] = 0.0
				published[slot * 10 + 9] = 1.0
				_publication["states"] = published
		_cost("rest_gravity_reset", 1)


func _after_mechanical_step() -> void:
	if not _rest_sealed.is_empty():
		_reset_sealed_gravity()
	_trace_motion("solver")
	if diagnostic_step_observer.is_valid():
		diagnostic_step_observer.call("solver")
	if not _rest_sealed.is_empty():
		_rest_check_sealed("in_step")
	if not _rest_armed.is_empty():
		_expire_rest_arms()
	if _supported_rest_enabled:
		_cost("sleeping_after_step", _rest_sleeping_count())
		for slot: int in _rest_asleep_before:
			var rid: RID = _body_rids[slot]
			if rid.is_valid() and not bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)):
				_cost("solver_woke", 1)
				if _rest_wake_witness.size() < 64:
					var woken_id: int = -1
					for id: Variant in _logical_slots:
						if int(_logical_slots[id]) == slot:
							woken_id = int(id)
					_rest_wake_witness.append({"slot": slot, "id": woken_id, "step": _manual_step_count,
						"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
						"touching": _rest_touching(rid), "within_1": _rest_touching(rid, 1.0),
						"within_3": _rest_touching(rid, 3.0)})


func _before_mechanical_segment() -> void:
	if _shared_actors != null:
		shared_sample = {}
		shared_result = {}
		_shared_actors.prepare(_completed_segments == 0)
	if not _rest_sealed.is_empty():
		_rest_check_sealed("before_step")
	if _supported_rest_enabled:
		_cost("sleeping_before_step", _rest_sleeping_count())
		_rest_asleep_before.clear()
		for slot: int in range(_body_rids.size()):
			if _body_rids[slot].is_valid() and bool(PhysicsServer2D.body_get_state(_body_rids[slot], PhysicsServer2D.BODY_STATE_SLEEPING)):
				_rest_asleep_before.append(slot)
	_rewind_transforms.clear()
	_rewind_rotations.clear()
	_rewind_transforms.assign(_transforms)
	for id: int in _material_bodies:
		var body: Dictionary = _material_bodies[id]
		_rewind_rotations[id] = [float(body.get("rotation", 0.0)), float(body.get("wrapped_rotation", 0.0))]


func _contact_compact_response_preflight(receipt: Dictionary) -> Dictionary:
	# Read actual compact resources at this consumed segment without advancing
	# collect_completed() or any helper/native interval clock.
	var native_result: Dictionary = receipt.get("native_result", {})
	var cohort: Array = native_result.get("microfragment_observation_cohort", [])
	var physical_cohort: Array = native_result.get("microfragment_physical_cohort", [])
	if cohort.size() > _compact_capacity or physical_cohort.size() != cohort.size():
		return {"accepted": false, "reason": "contact_response_compact_cohort"}
	var helper_count: int = 0
	if _m5_micro_destination != null:
		for helper_slot: Dictionary in _m5_micro_destination._slots.values():
			if not helper_slot.get("installed", false):
				return {"accepted": false, "reason": "contact_response_compact_pending_resource"}
			helper_count += 1
	if helper_count != cohort.size():
		return {"accepted": false, "reason": "contact_response_compact_incomplete_cohort"}
	var physical_slots: Dictionary = {}
	var physical_by_resource: Dictionary = {}
	for physical: Dictionary in physical_cohort:
		var resource: String = str(physical.get("resource_id", ""))
		if resource.is_empty() or physical_by_resource.has(resource):
			return {"accepted": false, "reason": "contact_response_compact_physical_identity"}
		var physical_slot: int = int(physical.get("slot", -1))
		if (physical_slot < 0 or physical_slot >= _compact_capacity or physical_slots.has(physical_slot)
				or not physical.get("verified", false)):
			return {"accepted": false, "reason": "contact_response_compact_physical_slot"}
		physical_slots[physical_slot] = true
		physical_by_resource[resource] = physical
	var rows: Array = cohort.duplicate(true)
	var by_transaction: Dictionary = {}
	var rewinds: Dictionary = {}
	for response: Dictionary in receipt.get("contact_responses", []):
		if response.get("representation", "") == "compact" and response.get("pose_rewind", false):
			var submitted: Dictionary = response.get("compact_submitted", {})
			var rewind_transaction: int = int(submitted.get("transaction", "0"))
			if (rewind_transaction <= 0 or rewinds.has(rewind_transaction) or not _contact_arrest_enabled
					or typeof(response.get("rewind_transform")) != TYPE_TRANSFORM2D):
				return {"accepted": false, "reason": "contact_arrest_compact_response"}
			rewinds[rewind_transaction] = response
	for index: int in range(rows.size()):
		var source: Dictionary = rows[index]
		var transaction: int = int(source.get("transaction", "0"))
		if (transaction <= 0 or str(transaction) != str(source.get("transaction", ""))
				or by_transaction.has(transaction) or _m5_micro_destination == null
				or not _m5_micro_destination._slots.has(transaction)):
			return {"accepted": false, "reason": "contact_response_compact_transaction"}
		var helper_slot: Dictionary = _m5_micro_destination._slots[transaction]
		if not helper_slot.get("installed", false):
			return {"accepted": false, "reason": "contact_response_compact_not_installed"}
		var actual: Dictionary = _m5_micro_destination._read_slot(helper_slot)
		if actual.is_empty():
			return {"accepted": false, "reason": "contact_response_compact_resource"}
		for key: String in ["resource_id", "space_id", "owner_generation", "destination_generation", "transaction", "reservation_generation", "component_digest", "geometry_revision"]:
			if str(source.get(key, "")) != str(actual.get(key, "")):
				return {"accepted": false, "reason": "contact_response_compact_identity"}
		if (str(source.get("completed_tick", "")) != str(_native_world.get_tick_index())
				or str(source.get("physics_step", "")) != str(_manual_step_count)
				or not physical_by_resource.has(str(source.resource_id))):
			return {"accepted": false, "reason": "contact_response_compact_frontier"}
		var physical: Dictionary = physical_by_resource[str(source.resource_id)]
		var source_pose: Array = source.get("pose", [])
		# An arrested compact's native row is already its previous pose; the
		# solver still holds the submitted readback until this owner restores it.
		if rewinds.has(transaction):
			var submitted: Dictionary = rewinds[transaction].compact_submitted
			for key: String in ["resource_id", "transaction", "pose_serial", "physics_step", "completed_tick"]:
				if str(submitted.get(key, "")) != str(source.get(key, "")):
					return {"accepted": false, "reason": "contact_arrest_compact_identity"}
			source_pose = submitted.get("pose", [])
		var transform: Transform2D = actual.transform
		var velocity: Vector2 = actual.velocity
		# Compare native continuous and actual principal angles separately.
		if (source_pose.size() != 6 or transform.origin != Vector2(source_pose[0], source_pose[1])
				or transform.get_rotation() != physical.get("wrapped_rotation")
				or source_pose[2] != physical.get("continuous_rotation")
				or velocity != Vector2(source_pose[3], source_pose[4])
				or actual.angular_velocity != source_pose[5] or actual.sleeping != source.get("sleeping")):
			return {"accepted": false, "reason": "contact_response_compact_actual_frontier"}
		by_transaction[transaction] = {"index": index, "source": source.duplicate(true),
			"helper_slot": helper_slot, "slot": int(physical.get("slot", -1)),
			"rid": helper_slot.rid, "transform": transform}
		if rewinds.has(transaction):
			by_transaction[transaction]["rewind_transform"] = rewinds[transaction].rewind_transform
	var plans: Array[Dictionary] = []
	var seen: Dictionary = {}
	for response: Dictionary in receipt.get("contact_responses", []):
		if response.get("representation", "full") != "compact":
			continue
		var before: Dictionary = response.get("compact_before", {})
		var after: Dictionary = response.get("compact_after", {})
		var transaction: int = int(before.get("transaction", "0"))
		if seen.has(transaction) or not by_transaction.has(transaction):
			return {"accepted": false, "reason": "contact_response_compact_owner"}
		seen[transaction] = true
		var compact: Dictionary = by_transaction[transaction]
		if before != compact.source or int(response.get("slot", -1)) != int(compact.slot):
			return {"accepted": false, "reason": "contact_response_compact_before"}
		for key: String in ["resource_id", "space_id", "owner_generation", "destination_generation", "transaction", "reservation_generation", "component_digest", "geometry_revision", "completed_tick", "physics_step", "pose_serial"]:
			if after.get(key) != before.get(key):
				return {"accepted": false, "reason": "contact_response_compact_after_identity"}
		var target_pose: Array = after.get("pose", [])
		if target_pose.size() != 6 or target_pose.slice(0, 3) != (before.pose as Array).slice(0, 3):
			return {"accepted": false, "reason": "contact_response_compact_after_pose"}
		var target := Vector2(float(target_pose[3]), float(target_pose[4]))
		var target_angular: float = float(target_pose[5])
		var compact_action: String = _rest_action({"rest": response.get("rest", ""), "sleeping": after.get("sleeping", true)},
			bool(response.get("pose_rewind", false)), target, target_angular, compact.rid)
		if compact_action == "invalid":
			return {"accepted": false, "reason": "contact_response_compact_after_pose"}
		if (not target.is_finite() or not is_finite(target_angular)
				or target.x != float(target_pose[3]) or target.y != float(target_pose[4])):
			return {"accepted": false, "reason": "contact_response_compact_velocity"}
		var plan: Dictionary = {"representation": "compact", "rid": compact.rid,
			"transform": compact.transform, "linear": target, "angular": target_angular,
			"compact_row": rows[int(compact.index)], "helper_slot": compact.helper_slot,
			"sleep": compact_action == "seal", "rest": compact_action}
		if compact.has("rewind_transform"):
			if not response.get("pose_rewind", false):
				return {"accepted": false, "reason": "contact_arrest_compact_plan"}
			var rewind: Transform2D = compact.rewind_transform
			if rewind.origin != Vector2(float(target_pose[0]), float(target_pose[1])):
				return {"accepted": false, "reason": "contact_arrest_compact_target"}
			plan["transform"] = rewind
			plan["rewind"] = true
		elif response.get("pose_rewind", false):
			return {"accepted": false, "reason": "contact_arrest_compact_plan"}
		plans.append(plan)
	for transaction: int in rewinds:
		if not seen.has(transaction):
			return {"accepted": false, "reason": "contact_arrest_compact_owner"}
	return {"accepted": true, "rows": rows, "plans": plans}


func _recover_native_motion_constraint(receipt: Dictionary, payload: Dictionary, observation: Dictionary) -> Dictionary:
	if receipt.get("reason", "") != "native_motion_response_required":
		return {}
	var responses: Array = receipt.get("contact_responses", [])
	var poses: Array = payload.get("poses", []).duplicate(true)
	var states: PackedFloat64Array = observation.get("states", PackedFloat64Array()).duplicate()
	if (responses.is_empty() or responses.size() > _body_capacity + 4
			or states.size() != observation.get("body_ids", PackedInt64Array()).size() * 10):
		return {"accepted": false, "reason": "contact_response_roster"}
	var by_id: Dictionary = {}
	for pose: Dictionary in poses:
		var id: int = int(pose.get("id", 0))
		if id <= 0 or by_id.has(id):
			return {"accepted": false, "reason": "contact_response_pose_identity"}
		by_id[id] = pose
	var cost_start: int = Time.get_ticks_usec()
	var compacts: Dictionary = _contact_compact_response_preflight(receipt)
	_cost("recovery_compact_preflight_usec", Time.get_ticks_usec() - cost_start)
	if not compacts.get("accepted", false):
		return compacts
	var plans: Array[Dictionary] = compacts.plans
	var seen: Dictionary = {}
	# Validate every actual resource before changing the first velocity. A
	# refused contact retains the already consumed segment and all custody.
	for response: Dictionary in responses:
		var representation: String = str(response.get("representation", "full"))
		if representation == "compact":
			continue
		if representation != "full":
			return {"accepted": false, "reason": "contact_response_representation"}
		var id: int = int(response.get("id", 0))
		if (id <= 0 or seen.has(id) or not by_id.has(id)
				or not _material_bodies.has(id) or not _logical_slots.has(id)):
			return {"accepted": false, "reason": "contact_response_owner"}
		seen[id] = true
		var pose: Dictionary = by_id[id]
		var rewind: bool = bool(response.get("pose_rewind", false))
		var frontier_keys: Array[String] = ["session", "id", "generation", "body_generation", "geometry_revision", "pose_serial"]
		if not rewind:
			frontier_keys.append_array(["x", "y", "rotation"])
		for key: String in frontier_keys:
			if response.get(key) != pose.get(key):
				return {"accepted": false, "reason": "contact_response_frontier"}
		if rewind:
			# Native accepted the exact previous pose; the solver still holds the
			# submitted one. Restore only the transform recorded before the step.
			if (not (_contact_arrest_enabled or response.get("confined",false)) or response.get("submitted_x") != pose.get("x")
					or response.get("submitted_y") != pose.get("y") or response.get("submitted_rotation") != pose.get("rotation")
					or response.get("submitted_vx") != pose.get("vx") or response.get("submitted_vy") != pose.get("vy")
					or response.get("submitted_angular_velocity") != pose.get("angular_velocity")):
				return {"accepted": false, "reason": "contact_arrest_submitted_frontier"}
		elif (response.get("before_vx") != pose.get("vx") or response.get("before_vy") != pose.get("vy")
				or response.get("before_angular_velocity") != pose.get("angular_velocity")):
			return {"accepted": false, "reason": "contact_response_origin_velocity"}
		var record: Dictionary = _material_bodies[id]
		var slot: int = int(_logical_slots[id])
		if (not record.get("active", false) or not is_instance_valid(record.node)
				or slot < 0 or slot >= _body_rids.size() or record.node.get_rid() != _body_rids[slot]):
			return {"accepted": false, "reason": "contact_response_resource"}
		var rid: RID = _body_rids[slot]
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var linear: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var target := Vector2(float(response.get("vx", NAN)), float(response.get("vy", NAN)))
		var target_angular: float = float(response.get("angular_velocity", NAN))
		var full_action: String = _rest_action(response, rewind, target, target_angular, rid)
		if (transform != _transforms[slot] or transform.origin != Vector2(float(pose.x), float(pose.y))
				or linear != Vector2(float(pose.vx), float(pose.vy)) or angular != float(pose.angular_velocity)
				or not target.is_finite() or not is_finite(target_angular) or full_action == "invalid"):
			return {"accepted": false, "reason": "contact_response_actual_frontier"}
		var full_plan: Dictionary = {"representation": "full", "id": id, "slot": slot, "rid": rid, "transform": transform,
			"linear": target, "angular": target_angular, "sleep": full_action == "seal", "rest": full_action}
		if rewind:
			if slot >= _rewind_transforms.size() or not _rewind_rotations.has(id):
				return {"accepted": false, "reason": "contact_arrest_snapshot"}
			var previous: Transform2D = _rewind_transforms[slot]
			var rotations: Array = _rewind_rotations[id]
			var arrested := Vector2(float(response.get("x", NAN)), float(response.get("y", NAN)))
			# A pivot reuses the exact submitted solver basis. Never construct
			# a third orientation or accept a partially authenticated slide.
			if OS.get_environment("CYBERSAND_P1_COLUMN") == "1" and bool(response.get("slide",false)) and float(pose.rotation) == float(response.get("rotation",NAN)):
				previous = transform
				rotations = [float(pose.rotation), transform.get_rotation()]
			if float(rotations[0]) != float(response.get("rotation", NAN)):
				return {"accepted": false, "reason": "contact_arrest_previous_frontier"}
			if previous.origin != arrested:
				# Opt-in coupled slide arrest: native revalidated a pose that keeps
				# the previous rotation (basis) and slides along its support.
				if not bool(response.get("slide", false)) or not arrested.is_finite():
					return {"accepted": false, "reason": "contact_arrest_previous_frontier"}
				previous = Transform2D(previous.x, previous.y, arrested)
				_cost("slide_arrests", 1)
			full_plan["transform"] = previous
			full_plan["rewind"] = true
			full_plan["rotations"] = rotations
			full_plan["response"] = response
		plans.append(full_plan)
	# Native carriers have already moved under one bounded transaction. Install
	# their authenticated terrain census before admitting another solver step.
	# A displacement block moves no debris claim, so the terrain is the same.
	var terrain: Dictionary = {"accepted":true}
	var blocks_only: bool = receipt.get("claim_relocations", []).is_empty() and responses.all(
		func(response: Dictionary) -> bool: return bool(response.get("confined", false)))
	_cost("displacement_blocks", responses.size() if blocks_only else 0)
	if not blocks_only:
		cost_start = Time.get_ticks_usec()
		if not _read_material_frame(false):
			return {"accepted": false, "reason": "contact_response_material_frame"}
		_cost("recovery_frame_usec", Time.get_ticks_usec() - cost_start)
		cost_start = Time.get_ticks_usec()
		terrain = _install_material_terrain()
		_cost("recovery_terrain_usec", Time.get_ticks_usec() - cost_start)
	if receipt.get("claim_relocations", []).is_empty():
		_cost("responses_without_relocation", 1)
	if not terrain.get("accepted", false):
		return {"accepted": false, "reason": "contact_response_terrain"}
	for plan: Dictionary in plans:
		if plan.get("rewind", false):
			PhysicsServer2D.body_set_state(plan.rid, PhysicsServer2D.BODY_STATE_TRANSFORM, plan.transform)
		PhysicsServer2D.body_set_state(plan.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, plan.linear)
		PhysicsServer2D.body_set_state(plan.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, plan.angular)
		_apply_rest_action(plan.rid, str(plan.get("rest", "")))
		PhysicsServer2D.body_set_state(plan.rid, PhysicsServer2D.BODY_STATE_SLEEPING, bool(plan.get("sleep", false)))
	_material_pose_serial += 1
	for pose: Dictionary in poses:
		pose["pose_serial"] = _material_pose_serial
	for plan: Dictionary in plans:
		var actual: Transform2D = PhysicsServer2D.body_get_state(plan.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var linear: Vector2 = PhysicsServer2D.body_get_state(plan.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = float(PhysicsServer2D.body_get_state(plan.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var sleeping: bool = bool(PhysicsServer2D.body_get_state(plan.rid, PhysicsServer2D.BODY_STATE_SLEEPING))
		var pose_matches: bool = _rewind_matches(actual, plan.transform) if plan.get("rewind", false) else actual == plan.transform
		if not pose_matches or linear != plan.linear or angular != plan.angular or sleeping != bool(plan.get("sleep", false)):
			return {"accepted": false, "reason": "contact_response_selected_backend_readback",
				"detail": {"representation": plan.representation, "rewind": plan.get("rewind", false),
					"transform_equal": actual == plan.transform, "origin_delta": [actual.origin.x - plan.transform.origin.x, actual.origin.y - plan.transform.origin.y],
					"basis_delta": [actual.x.x - plan.transform.x.x, actual.x.y - plan.transform.x.y, actual.y.x - plan.transform.y.x, actual.y.y - plan.transform.y.y],
					"linear_delta": [linear.x - plan.linear.x, linear.y - plan.linear.y], "angular_delta": angular - plan.angular, "sleeping": sleeping}}
		if plan.representation == "compact":
			var row: Dictionary = plan.compact_row
			var values: Array = row.pose
			values[3] = linear.x
			values[4] = linear.y
			values[5] = angular
			row["sleeping"] = sleeping
			plan.helper_slot.velocity = linear
			plan.helper_slot.angular_velocity = angular
			plan.helper_slot.sleeping = sleeping
			continue
		var pose: Dictionary = by_id[plan.id]
		if plan.get("rewind", false):
			var rewound: Dictionary = plan.response
			pose["x"] = rewound.x
			pose["y"] = rewound.y
			pose["rotation"] = rewound.rotation
			var body: Dictionary = _material_bodies[plan.id]
			body.rotation = float(plan.rotations[0])
			body.wrapped_rotation = actual.get_rotation()
			_transforms[int(plan.slot)] = actual
			var rewind_offset: int = int(plan.slot) * 10
			states[rewind_offset] = actual.origin.x
			states[rewind_offset + 1] = actual.origin.y
			states[rewind_offset + 2] = actual.get_rotation()
		pose["vx"] = linear.x
		pose["vy"] = linear.y
		pose["angular_velocity"] = angular
		pose["sleeping"] = sleeping
		var slot: int = int(plan.slot)
		_linear_velocities[slot] = linear
		_angular_velocities[slot] = angular
		_sleeping[slot] = sleeping
		var offset: int = slot * 10
		states[offset + 3] = linear.x
		states[offset + 4] = linear.y
		states[offset + 5] = angular
		states[offset + 9] = 1.0 if sleeping else 0.0
	var corrected: Dictionary = observation.duplicate(true)
	corrected["states"] = states
	_publication["states"] = states.duplicate()
	cost_start = Time.get_ticks_usec()
	var constrained: Dictionary = _native_world.call("mechanical_segment_constrain",
		receipt.get("identity", {}), poses, compacts.rows)
	_cost("recovery_constrain_usec", Time.get_ticks_usec() - cost_start)
	constrained["contact_responses"] = responses.duplicate(true)
	constrained["claim_relocations"] = receipt.get("claim_relocations", []).duplicate(true)
	constrained["terrain_receipts"] = terrain.get("receipts", []).duplicate(true)
	return {"accepted": bool(constrained.get("accepted", false)),
		"reason": str(constrained.get("reason", "contact_response_refused")),
		"native_receipt": constrained, "observation": corrected}

func _material_motion_payload(observation: Dictionary) -> Dictionary:
	var poses: Array = []
	if (int(observation.get("generation",0)) != _generation
		or int(observation.get("roster_revision",0)) != _roster_revision
		or int(observation.get("stride",0)) != 10):
		return {} # The owner retains consumed time and quarantines malformed payloads.
	_material_pose_serial += 1
	var values: PackedFloat64Array = observation.states
	var ids: PackedInt64Array = observation.body_ids
	if values.size() != ids.size() * 10:
		return {}
	for slot: int in range(ids.size()):
		var id: int = ids[slot]
		if not _material_bodies.has(id):
			return {}
		var body: Dictionary = _material_bodies[id]
		var offset: int = slot * 10
		var wrapped: float = values[offset + 2]
		var rotation: float = float(body.rotation) + wrapf(wrapped - float(body.wrapped_rotation),-PI,PI)
		body.rotation = rotation
		body.wrapped_rotation = wrapped
		var shard: Dictionary = body.native
		poses.append({"session":_material_session,"id":id,"generation":int(shard.generation),
			"body_generation":int(shard.body_generation),"geometry_revision":int(body.revision),
			"pose_serial":_material_pose_serial,"x":values[offset],"y":values[offset + 1],
			"rotation":rotation,"vx":values[offset + 3],"vy":values[offset + 4],
			"angular_velocity":values[offset + 5],"sleeping":values[offset + 9] != 0.0})
	return {"poses":poses}


func _native_segment_payload(observation: Dictionary) -> Dictionary:
	var payload := _material_motion_payload(observation)
	if payload.is_empty(): return {}
	var immutable: Dictionary = {}
	if _shared_actors != null:
		immutable = _shared_actors.sample(self)
		if immutable.is_empty():
			return {} # A step was consumed. Quarantine instead of silently dropping occupancy.
	payload["workbench_sample"] = immutable
	return payload


# Owner-side witness for a refused commit: every body whose rectangles leave the
# admitted material bounds at the attempted pose (the native NotResident path
# leaves its motion diagnostic unpopulated). Empty when nothing left the
# bounds. Diagnostic only; native outcome, custody and consumed time unchanged.
func _refusal_witness(payload: Dictionary) -> Dictionary:
	var outside: Array = []
	for pose: Dictionary in payload.get("poses", []):
		var id: int = int(pose.id)
		if not _material_bodies.has(id): continue
		var rectangles: PackedInt32Array = _material_bodies[id].rectangles
		var transform := Transform2D(float(pose.rotation), Vector2(float(pose.x), float(pose.y)))
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for index: int in range(0, rectangles.size(), 4):
			for corner: Vector2 in [Vector2(rectangles[index], rectangles[index + 1]),
					Vector2(rectangles[index] + rectangles[index + 2], rectangles[index + 1]),
					Vector2(rectangles[index], rectangles[index + 1] + rectangles[index + 3]),
					Vector2(rectangles[index] + rectangles[index + 2], rectangles[index + 1] + rectangles[index + 3])]:
				var world: Vector2 = transform * corner
				low = low.min(world)
				high = high.max(world)
		if low.x < _material_bounds.position.x or low.y < _material_bounds.position.y \
				or high.x > _material_bounds.end.x or high.y > _material_bounds.end.y:
			outside.append({"id":id, "cells":rectangles.size() / 4, "attempted_pose":[float(pose.x), float(pose.y), float(pose.rotation)],
				"velocity":[float(pose.vx), float(pose.vy)], "footprint":[low.x, low.y, high.x, high.y]})
	if outside.is_empty():
		return {}
	return {"bounds":[_material_bounds.position.x, _material_bounds.position.y, _material_bounds.end.x, _material_bounds.end.y],
		"bodies_outside_bounds":outside}


func _cached_native_identity(shard: Dictionary) -> Dictionary:
	# Only roster/pose custody and the original physical benchmark consume this
	# private record. Full carriers, geometry and chemistry remain in the native
	# frame and public detached snapshots. Preserve every consumer identity check.
	return {"id":int(shard.id),"session":int(shard.session),
		"generation":int(shard.generation),"body_generation":int(shard.body_generation),
		"width":int(shard.width),"height":int(shard.height),"mass":float(shard.mass)}


func _find_material(id: int) -> Dictionary:
	# Authoring, transition policies and independent evidence callers already
	# consume complete rows here. Upgrade a private bounded synchronization
	# frame from current native authority before satisfying that contract.
	if _material_frame.get("evidence_scope", "") == "synchronization":
		_read_material_frame()
		# Quarantine makes the success predicate false, but native still returns
		# complete, current custody for this exact owner. Keep that observation
		# available to diagnostics; all mutations retain their existing gates.
		if (int(_material_frame.get("session",0)) != _material_session
			or int(_material_frame.get("world_incarnation",0)) != _material_incarnation
			or _material_frame.has("evidence_scope")
			or (not _material_frame.get("ok",false) and not _material_frame.get("quarantined",false))):
			return {}
	for shard: Dictionary in _material_frame.get("shards",[]):
		if int(shard.id) == id:
			return shard
	return {}


# A birth asks for identity, shape, mass and motion, and the synchronizer's own frame has
# all of them. Asking for the complete rows copied every cell of every piece, and thawed the
# ground, so that each birth looked at every tile of the World again.
func _synchronized_row(id: int) -> Dictionary:
	for shard: Dictionary in _material_frame.get("shards",[]):
		if int(shard.id) == id: return shard
	return {}


func _ack_material(shard: Dictionary, kind: String, extra: Dictionary = {}) -> bool:
	var receipt: Dictionary = {"kind":kind}
	for key: String in ["session","id","generation","transaction","body_generation",
		"payload_digest","geometry_revision","mask_digest","shape_digest"]:
		receipt[key] = shard[key]
	receipt.merge(extra,true)
	var witnessed_cut: bool = false
	if _m5_enabled and kind in ["GeometryInstalled","BodyRetired"]:
		var status: Dictionary = m5_status()
		if not status.get("ok",false):
			return false
		witnessed_cut = bool(status.get("continuing_geometry_pending",false))
		if witnessed_cut and int(status.get("continuing_geometry_source_id",0)) != int(shard.id):
			return false
	var acknowledged: Dictionary
	if witnessed_cut:
		if not _material_bodies.has(int(shard.id)):
			return false
		acknowledged = _m5_operation("cut_geometry",_material_bodies[int(shard.id)].node,{"receipt":receipt})
	else:
		acknowledged = _native_world.object_shard_acknowledge(receipt)
	if acknowledged.get("ok",false):
		if witnessed_cut and kind == "BodyRetired":
			if not _retire_material_body(int(shard.id)).get("accepted",false):
				return false
		_material_events.append({"operation":kind,"id":int(shard.id),"geometry_revision":int(shard.geometry_revision),
			"physics_step":_manual_step_count,"native_tick":_native_world.get_tick_index()})
		if _material_events.size() > 256:
			_material_events.pop_front()
		return true
	return false


func _valid_material_rectangles(rectangles: PackedInt32Array, maximum: int) -> bool:
	if rectangles.size() % 4 != 0 or rectangles.size() / 4 > maximum:
		return false
	for index: int in range(0,rectangles.size(),4):
		if rectangles[index + 2] <= 0 or rectangles[index + 3] <= 0:
			return false
	return true


func _new_material_shapes(rectangles: PackedInt32Array) -> Array[CollisionShape2D]:
	var shapes: Array[CollisionShape2D] = []
	for index: int in range(0,rectangles.size(),4):
		var collision := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(rectangles[index + 2],rectangles[index + 3])
		collision.shape = rectangle
		collision.position = Vector2(rectangles[index],rectangles[index + 1]) + rectangle.size * 0.5
		shapes.append(collision)
	return shapes


func _material_shapes_match(rid: RID, rectangles: PackedInt32Array) -> bool:
	if _reads_shapes < 0: _reads_shapes = 1 if is_instance_valid(_native_world) and _native_world.has_method("body_shapes_match") else 0
	if _reads_shapes == 1: return _native_world.body_shapes_match(rid,rectangles)
	if PhysicsServer2D.body_get_shape_count(rid) != rectangles.size() / 4:
		return false
	for index: int in range(rectangles.size() / 4):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var offset: int = index * 4
		var half := Vector2(rectangles[offset + 2],rectangles[offset + 3]) * 0.5
		var pose := Transform2D(0.0,Vector2(rectangles[offset],rectangles[offset + 1]) + half)
		if (PhysicsServer2D.shape_get_type(shape) != PhysicsServer2D.SHAPE_RECTANGLE
			or not Vector2(PhysicsServer2D.shape_get_data(shape)).is_equal_approx(half)
			or not PhysicsServer2D.body_get_shape_transform(rid,index).is_equal_approx(pose)):
			return false
	return true


var _reads_shapes: int = -1


# A collider that is switched off before it is removed takes its contacts with it,
# and the solver wakes nobody: what lay asleep on it stays in the air. Wake every
# piece that touches a rectangle which is no longer there.
func _wake_near(gone: Array[Rect2], except: int = -1,
		before := PackedInt32Array(), after := PackedInt32Array(), source := Transform2D.IDENTITY,
		sleepers: Dictionary = {}) -> void:
	if _m5_enabled or (gone.is_empty() and before.is_empty()): return
	if gone.is_empty() and _reads_lost():
		# A run of terrain replacements can wake sleepers but never moves
		# them or puts another piece to sleep. Its first reading covers all.
		if sleepers.is_empty():
			var asleep: Array[RigidBody2D] = []
			var boxes := PackedFloat32Array()
			for id: Variant in _material_bodies:
				var record: Dictionary = _material_bodies[id]
				if int(id) == except or not record.active or not record.node.sleeping: continue
				var pose: Transform2D = PhysicsServer2D.body_get_state(record.node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
				var box: Rect2 = (pose * Rect2(0,0,record.native.width,record.native.height)).grow(2.0)
				asleep.append(record.node)
				boxes.append_array(PackedFloat32Array([box.position.x,box.position.y,box.end.x,box.end.y]))
			sleepers.nodes = asleep
			sleepers.boxes = boxes
		if sleepers.nodes.is_empty(): return
		for index: int in _native_world.cover_lost(before,after,source,sleepers.boxes):
			var sleeper: RigidBody2D = sleepers.nodes[index]
			if sleeper.sleeping:
				sleeper.sleeping = false
				_cost("cover_wakes",1)
		return
	for id: Variant in _material_bodies:
		var record: Dictionary = _material_bodies[id]
		if int(id) == except or not record.active or not record.node.sleeping: continue
		# Most of the first impact has no sleeping body. Only compare the
		# old and new covers when a live sleeper actually needs that list.
		if gone.is_empty():
			gone = _gone(before,after,source)
			if gone.is_empty(): return
		var pose: Transform2D = PhysicsServer2D.body_get_state(record.node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var box: Rect2 = (pose * Rect2(0,0,record.native.width,record.native.height)).grow(2.0)
		if gone.any(func(rect: Rect2) -> bool: return box.intersects(rect)): record.node.sleeping = false


var _lost: int = -1 # Whether this library compares two covers itself.


func _reads_lost() -> bool:
	if _lost < 0: _lost = 1 if is_instance_valid(_native_world) and _native_world.has_method("cover_lost") else 0
	return _lost == 1


static func _gone(before: PackedInt32Array, after: PackedInt32Array, pose: Transform2D = Transform2D.IDENTITY) -> Array[Rect2]:
	var kept: Dictionary = {}
	for at: int in range(0,after.size(),4): kept[Vector4i(after[at],after[at+1],after[at+2],after[at+3])] = true
	var out: Array[Rect2] = []
	for at: int in range(0,before.size(),4):
		if not kept.has(Vector4i(before[at],before[at+1],before[at+2],before[at+3])): out.append(pose*Rect2(before[at],before[at+1],before[at+2],before[at+3]))
	return out


# A nibble changes a few rectangles of a hundred, and every change costs the
# whole body a rebuild. With steady shapes whatever stays keeps its slot, and
# record.placed is the cover in slot order. Off, slot and rectangle order are one,
# as the compact route requires.
var steady_shapes: bool = false
# Covers that the physics server holds without a scene node for each rectangle. Asked for
# before the owner starts, by a World that is meant to come down; it implies steady shapes.
const ServedCover = preload("res://scripts/served_cover.gd")
var served_covers: bool = false
# Loose pieces may give the solver a simplified outline instead of every step of a torn edge:
# straight-sided convex parts, no edge further than a cell from the real one. Their exact
# rectangles stay their identity; only what they collide with differs. Standing ground never does.
var outline_covers: bool = false


func _body_cover_matches(record: Dictionary) -> bool:
	var rid: RID = record.node.get_rid()
	return _native_world.outline_match(rid,record.placed) if record.get("outline",false) else _material_shapes_match(rid,record.placed)


func _place_rectangles(node: PhysicsBody2D, record: Dictionary, rectangles: PackedInt32Array) -> void:
	if record.get("outline",false):
		if served_covers:
			record.placed = _native_world.outline_install(node.get_rid(),record.placed,rectangles)
			return
		record.erase("outline")
		record.placed = PackedInt32Array()
	var placed: PackedInt32Array = record.placed
	if record.get("served",false):
		if served_covers:
			record.placed = _native_world.cover_install(node.get_rid(),placed,rectangles)
			return
		ServedCover.drop(node)
		record.erase("served")
	var standing: Array = node.get_children().filter(func(child: Node) -> bool: return child is CollisionShape2D)
	if not steady_shapes or _m5_enabled:
		for previous: Node in standing: previous.free()
		for fresh: CollisionShape2D in _new_material_shapes(rectangles): node.add_child(fresh)
		record.placed = rectangles.duplicate()
		return
	if standing.size() * 4 != placed.size():
		for previous: Node in standing: previous.free()
		standing.clear()
		placed.clear()
	var slots: Dictionary = {}
	for at: int in range(0,placed.size(),4): slots[Vector4i(placed[at],placed[at+1],placed[at+2],placed[at+3])] = at / 4
	var fresh: Array[Vector4i] = []
	for at: int in range(0,rectangles.size(),4):
		var rect := Vector4i(rectangles[at],rectangles[at+1],rectangles[at+2],rectangles[at+3])
		if not slots.erase(rect): fresh.append(rect)
	var spare: Array = slots.values()
	spare.sort()
	for index: int in mini(spare.size(),fresh.size()):
		var slot: int = spare[index]
		var rect: Vector4i = fresh[index]
		var size := Vector2(rect.z,rect.w)
		if placed[slot*4+2] != rect.z or placed[slot*4+3] != rect.w: (standing[slot].shape as RectangleShape2D).size = size
		standing[slot].position = Vector2(rect.x,rect.y) + size * 0.5
		for part: int in 4: placed[slot*4+part] = rect[part]
	for index: int in range(spare.size()-1,fresh.size()-1,-1):
		var slot: int = spare[index]
		standing[slot].free()
		for part: int in 4: placed.remove_at(slot*4)
	if fresh.size() > spare.size():
		var added := PackedInt32Array()
		for index: int in range(spare.size(),fresh.size()): added.append_array(PackedInt32Array([fresh[index].x,fresh[index].y,fresh[index].z,fresh[index].w]))
		for shape: CollisionShape2D in _new_material_shapes(added): node.add_child(shape)
		placed.append_array(added)
	record.placed = placed


func _material_mass_matches(node: RigidBody2D, shard: Dictionary) -> bool:
	var rid: RID = node.get_rid()
	return (is_equal_approx(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),float(shard.mass))
		and is_equal_approx(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)),float(shard.inertia))
		and Vector2(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)).is_equal_approx(
			Vector2(float(shard.com_x),float(shard.com_y))))


func _install_material_mass(node: RigidBody2D, shard: Dictionary) -> bool:
	if float(shard.mass) <= 0.0 or float(shard.inertia) <= 0.0:
		return false
	for key: String in ["mass","inertia","com_x","com_y"]:
		if not is_finite(float(shard[key])):
			return false
	node.mass = float(shard.mass)
	node.inertia = float(shard.inertia)
	node.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	node.center_of_mass = Vector2(float(shard.com_x),float(shard.com_y))
	return _material_mass_matches(node,shard)


func _reserve_material_body(shard: Dictionary) -> Dictionary:
	var id: int = int(shard.id)
	var rectangles: PackedInt32Array = shard.rectangles
	if _material_bodies.has(id) or rectangles.is_empty():
		return _material_hold("material_reservation_identity")
	if (_material_bodies.size() >= _body_capacity
		or not _valid_material_rectangles(rectangles,MAX_MATERIAL_SHAPES)
		or _material_shape_count() + rectangles.size() / 4 > roster_shape_capacity):
		return _cancel_material_precommit(shard,"material_reservation_capacity")
	var node := RigidBody2D.new()
	node.name = "CoherentMaterial_%d" % id
	node.freeze = true
	node.collision_layer = 0
	node.collision_mask = 0
	node.transform = Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	node.gravity_scale = _material_gravity / maxf(1.0,float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0)))
	node.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	node.max_contacts_reported = 32
	var material := PhysicsMaterial.new()
	material.friction = 0.78
	material.bounce = 0.0
	node.physics_material_override = material
	var placed: Variant = rectangles.duplicate()
	var outlined: bool = served_covers and outline_covers and not _m5_enabled
	if served_covers:
		ServedCover.keep(node)
		placed = _native_world.outline_install(node.get_rid(),PackedFloat32Array(),rectangles) if outlined \
			else _native_world.cover_install(node.get_rid(),PackedInt32Array(),rectangles)
	else: for shape: CollisionShape2D in _new_material_shapes(rectangles):
		node.add_child(shape)
	# Hold the authenticated resources outside the solver space until native
	# debit and terrain replacement have committed. This matches compact
	# reservation and avoids representation-specific collider-pair orientation.
	if not _install_material_mass(node,shard) or not _body_cover_matches({"node":node,"placed":placed,"outline":outlined}):
		node.free()
		return _material_hold("material_reservation_readback")
	_material_bodies[id] = {"node":node,"active":false,"revision":int(shard.geometry_revision),
		"rectangles":rectangles.duplicate(),"placed":placed,"served":served_covers,"outline":outlined,"native":_cached_native_identity(shard),
		"rotation":float(shard.rotation),"wrapped_rotation":node.transform.get_rotation()}
	_material_pose_serial = maxi(_material_pose_serial,int(shard.pose_serial))
	return {"accepted":true,"reason":"material_reserved"}


func _material_shape_count(excluding: int = -1) -> int:
	var count: int = 0
	for id: Variant in _material_bodies:
		if int(id) != excluding:
			count += (_material_bodies[id].rectangles as PackedInt32Array).size() / 4
	return count


func _cancel_material_precommit(shard: Dictionary, reason: String) -> Dictionary:
	var receipt: Dictionary = _native_world.object_shard_cancel_precommit({
		"native_instance_id":_native_instance,"shard_session":_material_session,
		"world_incarnation":_material_incarnation,"generation":_generation,
		"transaction":int(shard.transaction)})
	if (not receipt.get("accepted",false) or not _read_material_frame()
		or _material_frame.promotion.get("present",false)):
		return _material_hold("material_precommit_cancellation",receipt)
	return {"accepted":false,"deferred":true,"reason":reason,"native_receipt":receipt,
		"material_effects_committed":false,"shape_count":_material_shape_count(),
		"shape_capacity":roster_shape_capacity}


func _activate_material_body(shard: Dictionary) -> Dictionary:
	var id: int = int(shard.id)
	if not _material_bodies.has(id) or not shard.get("owns_inventory",false):
		return _material_hold("material_activation_identity")
	var record: Dictionary = _material_bodies[id]
	var node: RigidBody2D = record.node
	if not node.is_inside_tree():
		if (node.get_parent() != null or PhysicsServer2D.body_get_space(node.get_rid()).is_valid()
			or not node.freeze or node.collision_layer != 0 or node.collision_mask != 0):
			return _material_hold("material_activation_reserved_frontier")
		if not _m5_enabled:
			# Inside the space each of these makes the solver build every shape of the
			# body again. Outside it they cost nothing, and it arrives as it will be.
			node.freeze = false
			node.collision_layer = 1
			node.collision_mask = 1 | (FRAME_LAYER if canvas_frame else 0)
		_material_host.add_child(node)
		if not _install_material_mass(node,shard):
			return _material_hold("material_activation_mass")
	if not _material_mass_matches(node,shard) or record.rectangles != shard.rectangles or not _body_cover_matches(record):
		return _material_hold("material_activation_geometry")
	var velocity := Vector2(float(shard.vx),float(shard.vy))
	var angular: float = float(shard.angular_velocity)
	var mask: int = 1 | (FRAME_LAYER if canvas_frame else 0)
	if node.freeze: node.freeze = false
	if node.collision_layer != 1: node.collision_layer = 1
	if node.collision_mask != mask: node.collision_mask = mask
	node.linear_velocity = velocity
	node.angular_velocity = angular
	# FRAGMENT-CONTACT-004 (TIMBER-337): with the selected Rapier backend, a body
	# switched from frozen to rigid and put to sleep before it completes one
	# rigid step can obtain no contact with the static terrain it rests on. A
	# rotated fragment (the one-cell Wood split child at -3.12 rad) then fell
	# through the intact floor once woken. Activate awake; the native sleeping
	# request is replaced by awake activation. Rapier decides subsequent sleep;
	# no owner mutation may invalidate the completed sample or native payload.
	node.sleeping = false
	if not _m5_enabled: node.force_update_transform()
	var rid: RID = node.get_rid()
	if (PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID
		or PhysicsServer2D.body_get_space(rid) != _space
		or PhysicsServer2D.body_get_collision_layer(rid) != 1
		or PhysicsServer2D.body_get_collision_mask(rid) != node.collision_mask
		or bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING))
		or not Vector2(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).is_equal_approx(velocity)
		or not is_equal_approx(float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),angular)):
		return _material_hold("material_activation_readback")
	record.active = true
	record.native = _cached_native_identity(shard)
	_material_awake_activations += 1
	if bool(shard.sleeping): _material_sleep_requests_awakened += 1
	if _roster_later: # Several may come loose at once; the roster is read back once, after the last.
		_roster_due = true
		return {"accepted":true}
	return _reconcile_material_members()


func _reconcile_material_members() -> Dictionary:
	var members: Array[Dictionary] = []
	var ids: Array = _material_bodies.keys()
	ids.sort()
	for id: Variant in ids:
		var body: Dictionary = _material_bodies[id]
		if body.active:
			var shard: Dictionary = body.native
			members.append({"logical_id":int(id),"node":body.node,"size":Vector2(float(shard.width),float(shard.height)),
				"geometry_revision":int(body.revision)})
	var reconciled: Dictionary = reconcile_members(_generation,_roster_revision,members)
	return reconciled if reconciled.get("accepted",false) else _material_hold("material_roster",reconciled)


func _retire_material_body(id: int) -> Dictionary:
	var record: Dictionary = _material_bodies[id]
	record.active = false
	if is_instance_valid(record.node) and PhysicsServer2D.body_get_space(record.node.get_rid()).is_valid():
		_wake_near([PhysicsServer2D.body_get_state(record.node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)*Rect2(0,0,record.native.width,record.native.height)] as Array[Rect2],id)
	var retired: Dictionary = _reconcile_material_members()
	if not retired.get("accepted",false):
		return retired
	var node: RigidBody2D = record.node
	node.free()
	_material_bodies.erase(id)
	return {"accepted":true,"retired":true,"reason":"material_body_retired"}


func _install_material_geometry(shard: Dictionary) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var id: int = int(shard.id)
	var record: Dictionary = _material_bodies[id]
	if int(shard.geometry_revision) <= int(record.revision):
		return _material_hold("material_stale_geometry")
	var rectangles: PackedInt32Array = shard.rectangles
	if (not _valid_material_rectangles(rectangles,MAX_MATERIAL_SHAPES)
		or _material_shape_count(id) + rectangles.size() / 4 > roster_shape_capacity):
		return _material_hold("material_geometry_capacity_after_native_mutation")
	if rectangles.is_empty():
		if _m5_enabled:
			var status: Dictionary = m5_status()
			if status.get("continuing_geometry_pending",false):
				if int(status.get("continuing_geometry_source_id",0)) != id:
					return _material_hold("material_retirement_source_identity")
				# Keep the exact object/RID alive for native readback, but remove
				# every physical effect before its BodyRetired acknowledgement.
				var retiring: RigidBody2D = record.node
				retiring.freeze = true
				retiring.collision_layer = 0
				retiring.collision_mask = 0
				record.active = false
				var removed: Dictionary = _reconcile_material_members()
				if not removed.get("accepted",false):
					return removed
				for previous: Node in retiring.get_children():
					if previous is CollisionShape2D:
						previous.free()
				if retiring.get_parent() != null:
					retiring.get_parent().remove_child(retiring)
				return {"accepted":true,"retired":true,"reason":"material_cut_resource_detached"}
		return _retire_material_body(id)
	var node: RigidBody2D = record.node
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var old_com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var shapes_changed: bool = rectangles != record.rectangles
	var mass_changed: bool = not _material_mass_matches(node,shard)
	if shapes_changed:
		# A little interior corrosion can change exact rectangles without
		# changing a single collider. Mass and the native receipt still move on.
		var previous: Variant = record.placed
		_place_rectangles(node,record,rectangles)
		if record.get("outline",false) and previous == record.placed:
			_cost("outline_unchanged",1)
		else:
			_wake_near([],id,record.rectangles,rectangles,pose)
			_cost("cover_replaced",1)
	if ((shapes_changed or mass_changed) and not _install_material_mass(node,shard)) or not _body_cover_matches(record):
		return _material_hold("material_geometry_readback_after_mutation")
	if shapes_changed or mass_changed:
		var shift: Vector2 = pose.basis_xform(Vector2(float(shard.com_x),float(shard.com_y)) - old_com)
		node.global_transform = pose
		node.linear_velocity = velocity + Vector2(-shift.y,shift.x) * angular
		node.angular_velocity = angular
		node.sleeping = false
		# A node's transform otherwise reaches the solver at the end of the frame:
		# before or after the next step, depending on how many turns share it.
		if not _m5_enabled: node.force_update_transform()
	record.revision = int(shard.geometry_revision)
	record.rectangles = rectangles.duplicate()
	record.native = _cached_native_identity(shard)
	# Within one synchronization the roster is read back once, after the last change to it.
	if _roster_later: _roster_due = true
	var reconciled: Dictionary = {"accepted":true} if _hold_roster or _roster_later else _reconcile_material_members()
	_geometry_usec = Time.get_ticks_usec() - started
	return reconciled


# A cut asks for receipts of the few chunks it opened. Replace what changed, and
# read back and sign for the ones asked about.
func _install_required_terrain(required: Array) -> Dictionary:
	if _m5_enabled or not _material_frame.get("terrain_chunks",[]).is_read_only(): return _install_material_terrain()
	var terrain: Dictionary = _install_material_terrain(false)
	if not terrain.get("accepted",false): return terrain
	var receipts: Array = []
	for wanted: Dictionary in required:
		var installed: Dictionary = _material_terrain.get(int(wanted.id),{})
		if installed.is_empty(): continue
		# A signature needs the solver's own answer for what it signs. Every other
		# collider is read once, before the next step.
		if not _terrain_shapes_match(installed.node.get_rid(),installed.placed): return _material_hold("material_terrain_current_readback")
		receipts.append({"id":int(wanted.id),"revision":installed.revision,"digest":installed.digest})
	return {"accepted":true,"chunks":receipts}


# Read only. This owner keeps its terrain apart from the ordinary bridge it extends, so it answers for its own tiles.
func collision_tiles() -> Array: return _material_terrain.keys() if _material_host != null else super.collision_tiles()


func collision_tile(id: int) -> PackedInt32Array:
	return _material_terrain.get(id,{}).get("rectangles",PackedInt32Array()) if _material_host != null else super.collision_tile(id)


func _install_material_terrain(receipts: bool = true) -> Dictionary:
	if not _rest_sealed.is_empty():
		_rest_check_sealed("before_terrain")
	var started := Time.get_ticks_usec()
	var result: Dictionary = _install_material_terrain_inner(receipts)
	_cost("terrain_install_usec",Time.get_ticks_usec()-started)
	if not _rest_sealed.is_empty():
		_rest_check_sealed("terrain_install")
	return result


func _install_material_terrain_inner(want_receipts: bool = true) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var chunks: Array = _material_frame.get("terrain_chunks",[])
	# Reuse only the completed immutable grid's structural preflight. A new
	# snapshot can never certify live Rapier state. Read every shape back on
	# the owner thread even on hits, and use normal installation for edits.
	if not want_receipts and is_same(chunks,_installed_grid) and chunks.is_read_only() \
			and _material_terrain.size() == chunks.size():
		# The same frozen grid was read back shape by shape before this turn's
		# step. Closing the turn adds no step, so the next read back, before the
		# next step, is the one that matters.
		if not _terrain_read_back(): return _material_hold("material_terrain_current_readback")
		_terrain_usec = Time.get_ticks_usec() - started
		return {"accepted":true,"chunks":[]}
	# Native replaces only the rows that changed. An identical frozen row was
	# checked and installed as it stands; the whole set is still read back once
	# before the next step.
	var standing: Array = _installed_grid if not want_receipts and _installed_grid.size() == chunks.size() and chunks.is_read_only() else []
	var stood: int = _installed_version
	_installed_grid = []
	_installed_version = 0
	if chunks.size() > MAX_TERRAIN_CHUNKS:
		return _material_hold("material_terrain_capacity")
	# The ordinary bridge applies this global ceiling before installing any
	# native terrain. Chunk-local limits cannot replace the shared bound when
	# this owner is enabled in the ordinary Workbench. Preflight the complete
	# successor so an oversized publication cannot partially replace colliders.
	var total_rectangles: int = 0
	var rows: Array = []
	var whole: bool = true
	var looked: bool = not _m5_enabled and _native_world.has_method("terrain_changes")
	var version: int = int(_material_frame.get("terrain_version",0)) if looked and chunks.is_read_only() else 0
	if version > 0 and stood > 0 and not standing.is_empty():
		# The same tiles in the same order, and native knows which of them changed since.
		total_rectangles = int(_material_frame.terrain_rectangles)
		if total_rectangles > MAX_HARD_SURFACE_RECTANGLES:
			return _material_hold("material_terrain_global_capacity",{
				"rectangle_count":total_rectangles,"rectangle_capacity":MAX_HARD_SURFACE_RECTANGLES})
		rows = Array(_native_world.object_shard_terrain_since(stood))
		for index: int in rows:
			if not _valid_material_rectangles(chunks[index].rectangles,4096): return _material_hold("material_terrain_shapes")
		whole = false
	elif looked:
		var look: Dictionary = _native_world.terrain_changes(chunks,standing,4096)
		if not look.sound: return _material_hold("material_terrain_shapes")
		total_rectangles = int(look.rectangles)
		if total_rectangles > MAX_HARD_SURFACE_RECTANGLES:
			return _material_hold("material_terrain_global_capacity",{
				"rectangle_count":total_rectangles,"rectangle_capacity":MAX_HARD_SURFACE_RECTANGLES})
		if not standing.is_empty() and look.same_grid: # The same tiles in the same order: only what changed needs a look.
			rows = Array(look.changed)
			whole = false
	else: for index: int in chunks.size():
		var chunk: Dictionary = chunks[index]
		var rectangles: PackedInt32Array = chunk.rectangles
		if (standing.is_empty() or not is_same(chunk,standing[index])) and not _valid_material_rectangles(rectangles,4096):
			return _material_hold("material_terrain_shapes")
		total_rectangles += rectangles.size() / 4
		if total_rectangles > MAX_HARD_SURFACE_RECTANGLES:
			return _material_hold("material_terrain_global_capacity",{
				"rectangle_count":total_rectangles,"rectangle_capacity":MAX_HARD_SURFACE_RECTANGLES})
	if whole: rows = range(chunks.size())
	var receipts: Array = []
	var present: Dictionary = {}
	var missing := {}
	var sleepers := {}
	for index: int in rows:
		var chunk: Dictionary = chunks[index]
		var id: int = int(chunk.id)
		if not standing.is_empty() and is_same(chunk,standing[index]):
			present[id] = true
			continue
		if present.has(id):
			return _material_hold("material_terrain_duplicate")
		present[id] = true
		# Every rectangle was validated in the complete preflight above.
		# Always retain the subsequent live PhysicsServer shape comparison.
		var rectangles: PackedInt32Array = chunk.rectangles
		var previous: Dictionary = _material_terrain.get(id,missing)
		if not previous.is_empty() and (int(chunk.revision) < int(previous.revision)
			or (int(chunk.revision) == int(previous.revision) and str(chunk.digest) != str(previous.digest))):
			return _material_hold("material_terrain_stale")
		if previous.is_empty() or int(chunk.revision) != int(previous.revision):
			_cost("terrain_rebuilt_chunks", 1)
			if not previous.is_empty() and str(chunk.digest) == str(previous.digest):
				_cost("terrain_rebuilt_same_digest", 1)
			var before: PackedInt32Array = previous.get("rectangles",PackedInt32Array())
			var steady: bool = (steady_shapes or served_covers) and not _m5_enabled and not previous.is_empty() and not rectangles.is_empty()
			var placing := Time.get_ticks_usec()
			var node: StaticBody2D = previous.node if steady else StaticBody2D.new()
			if steady:
				# No step comes between, so the tile may change where it stands. What
				# stays keeps its slot, and what rests on it keeps its contacts.
				_place_rectangles(node,previous,rectangles)
				_cost("terrain_place_usec",Time.get_ticks_usec()-placing)
				if not _terrain_shapes_match(node.get_rid(),previous.placed): return _material_hold("material_terrain_readback")
				previous.merge({"revision":int(chunk.revision),"digest":str(chunk.digest),"rectangles":rectangles},true)
				collision_cover.note(id)
				_wake_near([],-1,before,rectangles,Transform2D.IDENTITY,sleepers)
				if want_receipts: receipts.append({"id":id,"revision":previous.revision,"digest":previous.digest})
				continue
			node.name = "NativeTerrain_%d" % id
			node.collision_layer = 0
			node.collision_mask = 0
			var placed: PackedInt32Array = rectangles.duplicate()
			if served_covers:
				ServedCover.keep(node)
				placed = _native_world.cover_install(node.get_rid(),PackedInt32Array(),rectangles)
			else: for shape: CollisionShape2D in _new_material_shapes(rectangles):
				node.add_child(shape)
			_material_host.add_child(node)
			_cost("terrain_place_usec",Time.get_ticks_usec()-placing)
			if not _terrain_shapes_match(node.get_rid(),placed):
				node.free()
				return _material_hold("material_terrain_readback")
			if not previous.is_empty():
				previous.node.collision_layer = 0
				previous.node.collision_mask = 0
			node.collision_layer = 1
			node.collision_mask = 1
			if not previous.is_empty():
				previous.node.free()
			_material_terrain[id] = {"node":node,"revision":int(chunk.revision),"digest":str(chunk.digest),"rectangles":rectangles,"placed":placed,"served":served_covers}
			collision_cover.note(id)
			if not previous.is_empty(): _wake_near([],-1,before,rectangles,Transform2D.IDENTITY,sleepers)
		var installed: Dictionary = _material_terrain[id]
		if not _terrain_shapes_match(installed.node.get_rid(),installed.placed):
			return _material_hold("material_terrain_current_readback")
		if want_receipts: receipts.append({"id":id,"revision":installed.revision,"digest":installed.digest})
	# Native snapshot() is the complete fixed grid, including empty chunks.
	# Empty rows replace the old shape set above; absent IDs retire their node.
	for old_id: Variant in _material_terrain.keys() if whole else []:
		if not present.has(old_id):
			var retired: Dictionary = _material_terrain[old_id]
			retired.node.free()
			_material_terrain.erase(old_id)
			collision_cover.note(int(old_id))
	if chunks.is_read_only():
		# The lists for the read back name every tile of the World. When the grid they
		# name differs from this one in a few rows, only those rows are written again.
		if not whole and is_same(_terrain_listed,standing) and _terrain_bodies.size() == chunks.size():
			var listing := Time.get_ticks_usec()
			for index: int in rows:
				var installed: Dictionary = _material_terrain.get(int(chunks[index].id),missing)
				if installed.is_empty(): return _material_hold("material_terrain_current_readback")
				_terrain_bodies[index] = installed.node.get_rid()
				_terrain_covers[index] = installed.placed
			_terrain_listed = chunks
			_cost("terrain_list_usec",Time.get_ticks_usec()-listing)
			_cost("terrain_list_patched",rows.size())
		_installed_grid = chunks
		_installed_version = version
		_terrain_read = false
	_terrain_usec = Time.get_ticks_usec() - started
	return {"accepted":true,"chunks":receipts}


# Every terrain collider as the solver has it, once before each step. Closing a
# turn adds no step, so the next read back is the one that matters.
var _terrain_read: bool = false
# In how many turns every standing collider is read back once. A great World has tens of
# thousands, and reading them all before each step took half a frame. One: all, every turn.
var terrain_rounds: int = 1
var _terrain_round: int = 0
var _terrain_listed: Array = [] # The grid the two lists below name, chunk by chunk.
var _terrain_bodies: Array[RID] = []
var _terrain_covers: Array[PackedInt32Array] = []


func _terrain_shapes_match(rid: RID, rectangles: PackedInt32Array) -> bool:
	var started := Time.get_ticks_usec()
	var matches := _material_shapes_match(rid,rectangles)
	_cost("terrain_read_usec",Time.get_ticks_usec()-started)
	return matches


func _terrain_read_back() -> bool:
	if _closing_turn or _terrain_read: return true
	if not is_same(_terrain_listed,_installed_grid):
		var listing := Time.get_ticks_usec()
		_terrain_listed = []
		_terrain_bodies.clear()
		_terrain_covers.clear()
		for chunk: Dictionary in _installed_grid:
			var installed: Dictionary = _material_terrain.get(int(chunk.id),{})
			if installed.is_empty() or installed.revision != chunk.revision or installed.digest != chunk.digest: return false
			_terrain_bodies.append(installed.node.get_rid())
			_terrain_covers.append(installed.placed)
		_terrain_listed = _installed_grid
		_cost("terrain_list_usec",Time.get_ticks_usec()-listing)
		_cost("terrain_list_full",_installed_grid.size())
	var reading := Time.get_ticks_usec()
	if _reads_shapes == 1:
		var total: int = _terrain_bodies.size()
		if terrain_rounds > 1 and total > 0 and not _m5_enabled:
			# Edits were verified immediately in the install. Keep exactly the
			# same sweep length for standing shapes, but sample every layer on
			# each pass so dense lower streets don't all fall on one turn.
			var share := ceili(float(total)/terrain_rounds)
			var rounds := ceili(float(total)/share)
			if _terrain_round >= rounds: _terrain_round = 0
			var from := _terrain_round
			_terrain_round += 1
			if _native_world.bodies_shapes_mismatch(_terrain_bodies.slice(from,total,rounds),_terrain_covers.slice(from,total,rounds)) >= 0: return false
		elif _native_world.bodies_shapes_mismatch(_terrain_bodies,_terrain_covers) >= 0: return false
	else: for index: int in _terrain_bodies.size(): if not _material_shapes_match(_terrain_bodies[index],_terrain_covers[index]): return false
	_cost("terrain_read_usec",Time.get_ticks_usec()-reading)
	_terrain_read = true
	return true


func _required_chunks(required: Array, installed: Array) -> Array:
	var receipts: Array = []
	for wanted: Dictionary in required:
		for actual: Dictionary in installed:
			if int(actual.id) == int(wanted.id):
				receipts.append(actual.duplicate(true))
	return receipts


func _synchronize_reabsorption(value: Dictionary) -> Dictionary:
	var id: int = int(value.id)
	var shard: Dictionary = _find_material(id) if _m5_enabled else _synchronized_row(id)
	if str(value.phase) == "Prepared":
		if not _material_bodies.has(id):
			return _material_hold("reabsorption_body_missing")
		var record: Dictionary = _material_bodies[id]
		var node: RigidBody2D = record.node
		var expected := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
		var actual: Transform2D = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		if not expected.is_equal_approx(actual) or record.rectangles != shard.rectangles or not _body_cover_matches(record):
			return _material_hold("reabsorption_pose_changed")
		node.freeze = true
		node.collision_layer = 0
		node.collision_mask = 0
		record.active = false
		_wake_near([actual*Rect2(0,0,record.native.width,record.native.height)] as Array[Rect2],id)
		var removed: Dictionary = _reconcile_material_members()
		if not removed.get("accepted",false):
			return removed
		if (PhysicsServer2D.body_get_mode(node.get_rid()) != PhysicsServer2D.BODY_MODE_STATIC
			or PhysicsServer2D.body_get_space(node.get_rid()).is_valid()):
			return _material_hold("reabsorption_freeze_readback")
		if not _ack_material(value,"ReabsorptionFrozen"):
			return _material_hold("reabsorption_native_freeze_acknowledgement")
		return {"accepted":true}
	if str(value.phase) == "WorldCommitted":
		if _material_bodies.has(id):
			var retired: Dictionary = _retire_material_body(id)
			if not retired.get("accepted",false):
				return retired
		var terrain: Dictionary = _install_required_terrain(value.chunks)
		if not terrain.get("accepted",false):
			return terrain
		if not _ack_material(value,"ReabsorptionComplete",{"chunks":_required_chunks(value.chunks,terrain.chunks)}):
			return _material_hold("reabsorption_native_completion")
		return {"accepted":true}
	return _material_hold("reabsorption_unknown_phase",value)


func request_material_action(id: int, cell: int, operation: String) -> Dictionary:
	if _m5_pending:
		return {"accepted":false,"reason":"m5_transfer_pending"}
	if _m5_enabled and operation != "inspect":
		var fenced: Dictionary = _m5_operation("edit_barrier",null)
		if not fenced.get("ok",false):
			return fenced
	if not _material_boundary() or operation not in ["erase","ignite","inspect","reabsorb","lay","crumble"]:
		return {"accepted":false,"reason":"material_action_boundary"}
	var shard: Dictionary = {}
	if not _m5_enabled and operation in ["lay","crumble"] \
			and _native_world.has_method("object_shard_presentation_snapshot"):
		# Same native material and pose witnesses as the full inspector. No
		# public arrays are returned and the exact request is verified below.
		var current: Dictionary = _native_world.object_shard_presentation_snapshot()
		if not current.get("ok",false) or int(current.get("session",0)) != _material_session \
				or int(current.get("world_incarnation",0)) != _material_incarnation:
			return _material_hold("native_action_readback")
		for row: Dictionary in current.get("shards",[]):
			if int(row.id) == id:
				shard = row
				break
	else:
		if not _read_material_frame():
			return _material_hold("native_action_readback")
		shard = _find_material(id)
	if shard.is_empty() or cell < 0 or cell >= shard.materials.size() or int(shard.roles[cell]) != 1:
		return {"accepted":false,"reason":"structural_cell_required"}
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	var local := Vector2(cell % int(shard.width),cell / int(shard.width)) + Vector2(0.5,0.5)
	var position := Vector2i((pose * local).floor())
	var target: Dictionary = {"position":position,"owner":id,"cell":cell,
		"generation":int(shard.generation),"body_generation":int(shard.body_generation),
		"geometry_revision":int(shard.geometry_revision),"applied_physics_revision":int(shard.applied_physics_revision),
		"pose_serial":int(shard.pose_serial),"material_revision":int(shard.material_revision),
		"incarnation":int(shard.incarnations[cell]),
		"expected":{"material":int(shard.materials[cell]),"state_a":int(shard.states_a[cell]),
			"state_b":int(shard.states_b[cell]),"temperature":int(shard.temperature[cell])}}
	if _m5_enabled and operation == "erase":
		return _m5_operation("cut",_material_bodies[id].node,
			{"id":id,"generation":int(shard.generation),"cell":cell,"target":target})
	return _native_world.object_shard_workbench_action({"operation":operation,"position":position,"target":target,
		"native_instance_id":_native_instance,"shard_session":_material_session,
		"world_incarnation":_material_incarnation})


func _m5_operation(operation: String, node: Object, extra: Dictionary = {}, full_evidence: bool = true) -> Dictionary:
	var request: Dictionary = {"native_instance_id":_native_instance,"owner_generation":_generation,
		"world_incarnation":_material_incarnation,"transaction":_m5_transaction}
	request.merge(extra,true)
	if steady_shapes or served_covers: # This route names shapes by their rectangle's place in the cover, and their nodes.
		steady_shapes = false
		served_covers = false
		for record: Dictionary in _material_bodies.values()+_material_terrain.values():
			if record.get("served",false) or record.get("outline",false) or record.placed != record.rectangles: _place_rectangles(record.node,record,record.rectangles)
	var terrain: Array = []
	if operation in ["terrain","micro_retire_terrain","native_edit_terrain"] or operation.begins_with("micro_split_"):
		for id: Variant in _material_terrain:
			terrain.append({"id":int(id),"node":_material_terrain[id].node})
	if operation in ["native_edit_inspect","native_edit_commit","native_edit_terrain","cut"]:
		var full_bodies: Array = []
		for id: Variant in _material_bodies:
			full_bodies.append({"id":int(id),"node":_material_bodies[id].node})
		request["full_bodies"] = full_bodies
	var started: int = Time.get_ticks_usec()
	var receipt: Dictionary = _native_world.object_shard_m5_action(operation,request,node,terrain,full_evidence)
	var elapsed: int = Time.get_ticks_usec() - started
	receipt["owner_operation_usec"] = elapsed
	if _m5_record_timings:
		_m5_stage_timings.append({"operation":operation,"duration_usec":elapsed,
			"accepted":bool(receipt.get("ok",false)),"transaction":str(receipt.get("transaction",""))})
		if _m5_stage_timings.size() > 128:
			_m5_stage_timings.pop_front()
	return receipt


func m5_status() -> Dictionary:
	if not _on_owner_thread() or not _native_is_current() or not _native_world.has_method("object_shard_m5_status"):
		return {"ok":false,"reason":"source_matched_m5_runtime_required"}
	return _native_world.object_shard_m5_status()


# Read-only display values. Full source/resource evidence remains in m5_status().
# The ordinary lab requests active native trajectories only for its overlay.
func m5_presentation_status(include_motion: bool = false) -> Dictionary:
	if not _on_owner_thread() or not _native_is_current() or not _native_world.has_method("object_shard_m5_presentation_status"):
		return {"ok":false,"reason":"source_matched_m5_presentation_runtime_required"}
	return _native_world.object_shard_m5_presentation_status(include_motion)


# Before returning from synchronous orchestration, reconstruct the complete
# current owner evidence and preserve operation outcome/timing metadata.
func _m5_full_custody(receipt: Dictionary) -> Dictionary:
	var result: Dictionary = m5_status()
	for field: String in ["ok","accepted","reason","outcome","owner_operation_usec"]:
		if receipt.has(field): result[field] = receipt[field]
	return result


func _m5_refusal_with_custody(receipt: Dictionary) -> Dictionary:
	receipt["custody"] = m5_status()
	return receipt


func request_m5_microfragment(id: int, stop_after: String = "") -> Dictionary:
	return request_m5_transfer(id,false,stop_after,true)


func m5_motion_contract() -> Dictionary:
	var result: Dictionary = {"contract":_m5_motion_contract,"accepted":false,
		"coherent_acceleration":_material_gravity,"native_acceleration":60.0,
		"native_motion_law":"original_60_ballistic","physical":[],"owns_material":false}
	if not _material_boundary():
		result["reason"] = "motion_contract_owner_boundary"
		return result
	if _m5_motion_contract == "diagnostic_fixed60":
		result["accepted"] = true
		result["scope"] = "explicit historical distinct-acceleration control; no shared-gravity admission"
		return result
	if _material_gravity != 60.0:
		result["reason"] = "native_acceleration_mismatch"
		return result
	var default_gravity: float = float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
	var direction: Vector2 = ProjectSettings.get_setting("physics/2d/default_gravity_vector",Vector2.DOWN)
	if not is_finite(default_gravity) or default_gravity <= 0.0 or direction != Vector2.DOWN:
		result["reason"] = "native_uniform_gravity_required"
		return result
	# A space RID exposes its actual default area through the selected backend.
	# ProjectSettings alone does not authenticate a subsequently edited World2D.
	var area_gravity: Variant = PhysicsServer2D.area_get_param(_space,PhysicsServer2D.AREA_PARAM_GRAVITY)
	var area_direction: Variant = PhysicsServer2D.area_get_param(_space,PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR)
	var rounded_default: float = float(PackedFloat32Array([default_gravity])[0])
	if (typeof(area_gravity) not in [TYPE_FLOAT,TYPE_INT] or typeof(area_direction) != TYPE_VECTOR2
		or not is_finite(float(area_gravity)) or float(area_gravity) <= 0.0
		or float(area_gravity) != rounded_default or area_direction != Vector2.DOWN):
		result["reason"] = "native_space_gravity_mismatch"
		return result
	result["default_acceleration"] = default_gravity
	result["space_acceleration"] = float(area_gravity)
	result["space_direction"] = [area_direction.x,area_direction.y]
	# This owner admits a private uniform World2D. Area fields and custom force
	# integration require a separate physical contract.
	for candidate: Node in _material_host.get_viewport().find_children("*","Area2D",true,false):
		var area := candidate as Area2D
		if area.get_world_2d().space == _space:
			result["reason"] = "native_area_gravity_unqualified"
			return result
	var expected_scale: float = 60.0 / maxf(1.0,default_gravity)
	var rounded_scale: float = float(PackedFloat32Array([expected_scale])[0])
	var rounded_acceleration: float = float(PackedFloat32Array([float(area_gravity)*rounded_scale])[0])
	if rounded_acceleration != 60.0:
		result["reason"] = "native_effective_gravity_mismatch"
		return result
	for representation: int in range(2):
		if representation == 1 and _m5_micro_destination == null:
			continue
		var owned: Dictionary = _material_bodies if representation == 0 else _m5_micro_destination._slots
		for record: Dictionary in owned.values():
			if representation == 1 and not record.get("installed",false):
				continue
			var rid: RID
			if representation == 0:
				var node: RigidBody2D = record.node
				if not is_instance_valid(node) or node.custom_integrator:
					result["reason"] = "native_gravity_resource_unqualified"
					return result
				rid = node.get_rid()
			else:
				rid = record.rid
			if (not rid.is_valid() or PhysicsServer2D.body_get_space(rid) != _space
				or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID
				or PhysicsServer2D.body_is_omitting_force_integration(rid)):
				result["reason"] = "native_gravity_resource_unqualified"
				return result
			var scale: float = float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE))
			var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
			if direct == null:
				result["reason"] = "native_gravity_resource_unqualified"
				return result
			if scale != expected_scale and scale != rounded_scale:
				result["reason"] = "native_installed_gravity_mismatch"
				return result
			var installed_acceleration: float = float(PackedFloat32Array([float(area_gravity)*scale])[0])
			if installed_acceleration != 60.0:
				result["reason"] = "native_effective_gravity_mismatch"
				return result
			var observed: Vector2 = direct.get_total_gravity()
			# Initialization is per installed geometry/resource, never a permanent
			# exception for zero effective gravity. These fields record observations
			# only; they do not step physics or modify any material/physical state.
			var epoch: String = str(rid.get_id())+":"+str(record.get("revision",record.get("geometry_revision",0)))
			var first_step: int = _manual_step_count
			if str(record.get("_m5_gravity_epoch","")) == epoch:
				first_step = int(record.get("_m5_gravity_first_step",_manual_step_count))
			var integrated: bool = _manual_step_count > first_step
			result.physical.append({"resource_id":str(rid.get_id()),"representation":"full" if representation == 0 else "compact",
				"gravity_scale":scale,"installed_acceleration":installed_acceleration,
				"total_gravity":[observed.x,observed.y],"integrated_gravity_available":observed != Vector2.ZERO,
				"integration_since_first_observation":integrated,"first_observed_step":first_step})
			if observed != Vector2(0.0,60.0) and (observed != Vector2.ZERO or integrated):
				result["reason"] = "native_effective_gravity_mismatch"
				return result
			record["_m5_gravity_epoch"] = epoch
			record["_m5_gravity_first_step"] = first_step
	result["accepted"] = true
	result["scope"] = "actual uniform World2D field and full/compact RID acceleration60; trajectory qualification is separate"
	return result


func request_m5_transfer(id: int, dynamic: bool = false, stop_after: String = "", compact: bool = false) -> Dictionary:
	if not _material_boundary() or _m5_pending or not _native_world.has_method("object_shard_m5_action"):
		return {"accepted":false,"reason":"m5_owner_boundary"}
	if not compact:
		var contract: Dictionary = m5_motion_contract()
		if not contract.get("accepted",false):
			return _m5_refusal_with_custody({"accepted":false,"reason":contract.reason,"motion_contract":contract})
	var synced: Dictionary = synchronize_population(false)
	if not synced.get("accepted",false) or not _read_material_frame() or not _material_bodies.has(id):
		return {"accepted":false,"reason":"m5_source_missing","synchronization":synced}
	var shard: Dictionary = _find_material(id)
	# Only synchronous native preparation can omit its unused full receipt.
	# Compact installation consumes capture; explicit frontiers expose custody.
	# Native refusals and partial outcomes retain full current evidence.
	var prepared: Dictionary = _m5_operation("prepare_micro" if compact else "prepare",_material_bodies[id].node,
		{"id":id,"generation":int(shard.generation),"dynamic":dynamic},compact or not stop_after.is_empty())
	if not prepared.get("ok",false):
		return prepared
	_m5_enabled = true
	_m5_pending = true
	_m5_source_id = id
	_m5_transaction = int(prepared.transaction)
	if compact:
		if _m5_micro_destination == null:
			_m5_micro_destination = preload("res://scripts/object_shard_microfragment_destination.gd").new()
			var bound: Dictionary = _m5_micro_destination.initialize(self)
			if not bound.get("accepted",false):
				cancel_m5_preparation()
				return bound
		var capture: Dictionary = prepared.capture
		var occupied := PackedInt32Array()
		var width: int = int(capture.bounds[2])
		for atom: Dictionary in capture.atoms:
			occupied.append(int(atom.local_index) % width)
			occupied.append(int(atom.local_index) / width)
		var pose: Array = capture.proposed_pose
		var mass: Array = capture.mass
		var specification: Dictionary = {"transaction":_m5_transaction,
			"native_compact_slot":true,
			"reservation_generation":int(prepared.destination_generation),"destination_generation":int(prepared.destination_generation),
			"geometry_revision":1,"material_revision":int(capture.material_revision),"completed_tick":int(prepared.tick),
			"component_digest":str(capture.component_digest),"occupied":occupied,
			"position":Vector2(pose[0],pose[1]),"rotation":float(pose[2]),
			"velocity":Vector2(pose[3],pose[4]),"angular_velocity":float(pose[5]),
			"mass":float(mass[0]),"com":Vector2(mass[1],mass[2]),"inertia":float(mass[3])}
		var reserved: Dictionary = _m5_micro_destination.reserve_physics(specification)
		if not reserved.get("accepted",false):
			cancel_m5_preparation()
			return reserved
		var observed: Dictionary = _m5_operation("micro_reserved",_material_bodies[id].node,
			{"destination_resource":_m5_micro_destination._slots[_m5_transaction].rid})
		if not observed.get("ok",false):
			cancel_m5_preparation()
			return observed
	if stop_after == "Prepared":
		return prepared
	return continue_m5_transfer(stop_after)


func continue_m5_transfer(stop_after: String = "", max_operations: int = 6) -> Dictionary:
	if _m5_native_edit_pending or _m5_retirement_pending or _m5_split_pending:
		return {"accepted":false,"reason":"m5_distinct_pending_operation","custody":m5_status()}
	if not _material_boundary() or not _m5_pending or not _material_bodies.has(_m5_source_id):
		return {"accepted":false,"reason":"m5_pending_owner_required"}
	var record: Dictionary = _material_bodies[_m5_source_id]
	var node: RigidBody2D = record.node
	# Observe at each external entry. Successful native operations below already
	# return their actual completed status, including the exact credited prefix.
	# Reuse only within this synchronous Main call; every next mutation still
	# passes the native phase, generation, geometry and resource checks.
	var status: Dictionary = m5_status()
	var full_evidence: bool = not stop_after.is_empty()
	for operation_index: int in range(clampi(max_operations,1,6)):
		var receipt: Dictionary = {}
		match str(status.get("phase","")):
			"Prepared":
				node.freeze = true
				node.collision_layer = 0
				node.collision_mask = 0
				record.active = false
				var detached: Dictionary = _reconcile_material_members()
				if not detached.get("accepted",false):
					return _m5_refusal_with_custody(detached)
				receipt = _m5_operation("frozen",node,{},full_evidence)
			"CommittedHeld":
				if not _read_material_frame():
					return _m5_refusal_with_custody({"accepted":false,"reason":"m5_parent_readback"})
				var shard: Dictionary = _find_material(_m5_source_id)
				if int(record.revision) < int(shard.geometry_revision):
					var installed: Dictionary = _install_material_geometry(shard)
					if not installed.get("accepted",false):
						return _m5_refusal_with_custody(installed)
				receipt = _m5_operation("geometry",node,{},full_evidence)
			"SourceGeometryInstalled":
				if str(status.get("destination","")) == "microfragment":
					var slot: Dictionary = _m5_micro_destination._slots[_m5_transaction]
					if not slot.installed:
						var installed: Dictionary = _m5_micro_destination.install_physics(_m5_transaction,int(status.destination_generation))
						if not installed.get("accepted",false):
							return _m5_refusal_with_custody(installed)
					receipt = _m5_operation("micro_install",node,{},full_evidence)
				else:
					receipt = _m5_operation("reserve_placement",node,{},full_evidence)
			"DestinationReserved", "WorldPartiallyCommitted":
				# Read the known prefix before each intentional continuation. A
				# repeated old cursor cannot silently credit another batch.
				receipt = _m5_operation("commit_placement",node,{
					"expected_credited":int(status.get("world_credited_atoms",0)),"max_additional":256},full_evidence)
			"WorldCommitted":
				if not _read_material_frame():
					return _m5_refusal_with_custody({"accepted":false,"reason":"m5_world_readback"})
				var terrain: Dictionary = _install_material_terrain()
				if not terrain.get("accepted",false):
					return _m5_refusal_with_custody(terrain)
				receipt = _m5_operation("terrain",node,{},full_evidence)
			"Complete":
				if not _read_material_frame():
					return _m5_refusal_with_custody({"accepted":false,"reason":"m5_completion_readback"})
				PhysicsServer2D.body_set_space(node.get_rid(),_space)
				if PhysicsServer2D.body_get_space(node.get_rid()) != _space:
					return _m5_refusal_with_custody({"accepted":false,"reason":"m5_parent_reattachment_readback"})
				var activated: Dictionary = _activate_material_body(_find_material(_m5_source_id))
				if not activated.get("accepted",false):
					return _m5_refusal_with_custody(activated)
				# Changed geometry must rebuild live contact support. Restoring the
				# old completed sleeping flag after detach/reinsert can leave the
				# selected backend's retained body without effective support.
				# Waking changes no pose, velocity, material or semantic time.
				var source_rid: RID = node.get_rid()
				var was_sleeping: bool = PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_SLEEPING)
				var wake_pose: Transform2D = PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
				var wake_velocity: Vector2 = PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				var wake_angular: float = PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
				node.sleeping = false
				if (bool(PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_SLEEPING))
					or not Transform2D(PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_TRANSFORM)).is_equal_approx(wake_pose)
					or not Vector2(PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).is_equal_approx(wake_velocity)
					or not is_equal_approx(float(PhysicsServer2D.body_get_state(source_rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),wake_angular)):
					return _m5_refusal_with_custody(_material_hold("m5_parent_geometry_wake_readback"))
				status = _m5_full_custody(status)
				status["source_geometry_wake"]={"resource_id":str(source_rid.get_id()),"sleeping_before":was_sleeping,
					"sleeping_after":false,"unchanged_pose_and_velocity":true,"physics_step":_manual_step_count,
					"completed_tick":_native_world.get_tick_index(),"reason":"changed_geometry_contact_support"}
				_m5_pending = false
				status["accepted"] = true
				status["full_body_count"] = _material_bodies.size()
				status["active_full_body_count"] = roster_status().body_ids.size()
				return status
			"Quarantined":
				return {"accepted":false,"reason":"m5_quarantined_custody_requires_supported_recovery","custody":_m5_full_custody(status)}
			_:
				return {"accepted":false,"reason":"m5_unknown_phase","status":_m5_full_custody(status)}
		if not receipt.get("ok",false):
			# Preserve committed debit/credit. Never invent rollback or blind retry.
			return _m5_refusal_with_custody(receipt)
		if not stop_after.is_empty() and str(receipt.get("phase","")) == stop_after:
			return receipt
		status = receipt
	return {"accepted":false,"reason":"m5_forward_completion_deferred","custody":_m5_full_custody(status)}


func cancel_m5_preparation() -> Dictionary:
	if not _m5_pending or str(m5_status().get("phase","")) != "Prepared":
		return {"accepted":false,"reason":"m5_precommit_only"}
	var node: RigidBody2D = _material_bodies[_m5_source_id].node
	var prior: Dictionary = m5_status()
	var receipt: Dictionary = _m5_operation("cancel",node)
	if receipt.get("ok",false):
		if str(prior.get("destination","")) == "microfragment" and _m5_micro_destination != null and _m5_micro_destination._slots.has(_m5_transaction):
			var retired: Dictionary = _m5_micro_destination.cancel_prepared(_m5_transaction,int(prior.destination_generation))
			if not retired.get("accepted",false):
				return retired
		if not _read_material_frame():
			return {"accepted":false,"reason":"m5_cancel_readback"}
		PhysicsServer2D.body_set_space(node.get_rid(),_space)
		if PhysicsServer2D.body_get_space(node.get_rid()) != _space:
			return {"accepted":false,"reason":"m5_cancel_reattachment_readback"}
		var activated: Dictionary = _activate_material_body(_find_material(_m5_source_id))
		if not activated.get("accepted",false):
			return activated
		_m5_pending = false
	return receipt


func request_m5_micro_retirement(slot: int, stop_after: String = "") -> Dictionary:
	if not _material_boundary() or _m5_pending or _m5_micro_destination == null:
		return {"accepted":false,"reason":"m5_retirement_owner_boundary"}
	var status: Dictionary = m5_status()
	var rows: Array = status.get("microfragments",[])
	if slot < 0 or slot >= rows.size() or not bool(rows[slot].get("active",false)):
		return {"accepted":false,"reason":"m5_retirement_active_slot_required"}
	var prepared: Dictionary = _m5_operation("micro_retire_prepare",null,
		{"micro_slot":slot,"destination_generation":int(rows[slot].observation.destination_generation)})
	if not prepared.get("ok",false):
		return prepared
	_m5_pending = true
	_m5_retirement_pending = true
	_m5_retirement_transaction = int(prepared.retirement.transaction)
	if stop_after == "Prepared":
		return prepared
	return continue_m5_micro_retirement(stop_after)


func continue_m5_micro_retirement(stop_after: String = "", max_operations: int = 6) -> Dictionary:
	if not _material_boundary() or not _m5_retirement_pending or not _m5_pending:
		return {"accepted":false,"reason":"m5_retirement_pending_owner_required"}
	for operation_index: int in range(clampi(max_operations,1,6)):
		var status: Dictionary = m5_status()
		var retirement: Dictionary = status.get("retirement",{})
		var request: Dictionary = {"retirement_transaction":_m5_retirement_transaction}
		var receipt: Dictionary = {}
		match str(retirement.get("phase","")):
			"Prepared":
				receipt = _m5_operation("micro_retire_freeze",null,request)
			"Frozen", "WorldPartiallyCommitted":
				request["expected_credited"] = int(retirement.get("world_credited_atoms",0))
				request["max_additional"] = 64
				receipt = _m5_operation("micro_retire_credit",null,request)
			"WorldCommitted":
				if not _read_material_frame():
					return {"accepted":false,"reason":"m5_retirement_world_readback"}
				var terrain: Dictionary = _install_material_terrain()
				if not terrain.get("accepted",false):
					return terrain
				receipt = _m5_operation("micro_retire_terrain",null,request)
			"TerrainInstalled":
				receipt = _m5_operation("micro_retire_resource",null,request)
			"Complete":
				if not _read_material_frame():
					return {"accepted":false,"reason":"m5_retirement_completion_readback"}
				var released: Dictionary = _m5_micro_destination.release_acknowledged(
					int(retirement.original_transaction),int(retirement.destination_generation))
				if not released.get("accepted",false):
					return released
				_m5_pending = false
				_m5_retirement_pending = false
				status["accepted"] = true
				status["derived_shape_retirement"] = released
				return status
			"Quarantined":
				return {"accepted":false,"reason":"m5_retirement_quarantined","custody":status}
			_:
				return {"accepted":false,"reason":"m5_retirement_unknown_phase","custody":status}
		if not receipt.get("ok",false):
			receipt["custody"] = m5_status()
			return receipt
		if not stop_after.is_empty() and str(receipt.get("retirement",{}).get("phase","")) == stop_after:
			return receipt
	return {"accepted":false,"deferred":true,"reason":"m5_retirement_forward_completion_deferred","custody":m5_status()}


func request_world_support_removal(cells: Array[Vector2i]) -> Dictionary:
	if _shared_actors != null and not _shared_actors.current(self):
		return {"accepted":false,"reason":"world_support_stale_shared_session"}

	if not _material_boundary() or _m5_pending or cells.is_empty() or cells.size()>256:
		return {"accepted":false,"reason":"world_support_completed_owner_boundary_required"}
	if _m5_enabled and int(m5_status().get("microfragment_count",0))>0:
		if cells.size() > 64:
			return {"accepted":false,"reason":"Compact fragments limit a single support removal to 64 cells."}
		var changes: Array = []
		for cell in cells:
			changes.append({"position":cell,"material":0})
		var withdrawal := request_m5_native_edit(changes,"",true)
		if withdrawal.get("ok",false):
			withdrawal["removed_cells"] = cells.size()
			withdrawal["committed"] = true
			refresh_dynamic_states()
			_publish()
		return withdrawal
	# A specific erasure operation retains ordinary edit protection. It only
	# removes witnessed ambient World Wall; the native owner authenticates every
	# cell before its first write, including fringe contact and foreign custody.
	var receipt: Dictionary = _native_world.object_shard_remove_supports({
		"native_instance_id":_native_world.get_instance_id(),"shard_session":_material_session,
		"world_incarnation":_material_incarnation,"generation":_generation,
		"world_revision":_native_world.get_revision(),"cells":cells})
	if not receipt.get("accepted",false):
		return receipt
	var synchronized: Dictionary = synchronize_population(false)
	if not synchronized.get("accepted",false):
		return _material_hold("world_support_terrain_installation",{"removal":receipt,"terrain":synchronized})
	# Rapier does not automatically wake neighbours when a static collider is
	# withdrawn. Wake the bounded full cohort (including loads resting on loads)
	# after replacement terrain is installed; no pose, velocity, impulse or time
	# is fabricated. Re-publish the actual selected-backend readback immediately.
	var woken: Array[int] = []
	for id: Variant in _material_bodies:
		var body: Dictionary = _material_bodies[id]
		if body.get("active",false) and is_instance_valid(body.node):
			PhysicsServer2D.body_set_state(body.node.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,false)
			woken.append(int(id))
	refresh_dynamic_states()
	_publish()
	# A paused removal publishes the material wake, without consuming an actor
	# segment. Sampling the actor bridge here would require a real Rapier step
	# and can drain controller requests or invalidate the complete pose list.
	if _shared_actors != null and not _shared_actors.current(self):
		return _material_hold("world_support_lost_shared_session",receipt)
	var payload := _material_motion_payload(observe())
	if payload.is_empty(): return _material_hold("world_support_pose_publication",receipt)
	var acknowledged: Dictionary = _native_world.object_shard_accept_motion(payload.get("poses",[]))
	if not acknowledged.get("ok",false):
		return _material_hold("world_support_wake_publication",{"removal":receipt,"wake":acknowledged})
	receipt["committed"] = true
	receipt["woken_bodies"] = woken
	receipt["physics_step"] = _manual_step_count
	receipt["reason"] = "world_supports_removed_terrain_installed_actual_cohort_woken"
	return receipt


func request_m5_native_edit(changes: Array, stop_after: String = "", withdraw_support: bool = false) -> Dictionary:
	if not _material_boundary() or _m5_pending or not _m5_enabled or changes.is_empty() or changes.size() > 64:
		return {"accepted":false,"reason":"m5_native_edit_owner_boundary"}
	var inspected: Dictionary = _m5_operation("native_edit_inspect",null,{"changes":changes,"withdraw_support":withdraw_support})
	if not inspected.get("ok",false) or inspected.get("noop",false):
		return inspected
	var committed: Dictionary = _m5_operation("native_edit_commit",null,{"capture":inspected.capture,"withdraw_support":withdraw_support})
	_m5_native_edit_pending = bool(committed.get("native_edit",{}).get("pending",false))
	if not committed.get("ok",false):
		# An exceptional failure may have happened after a material write but
		# before a diagnostic receipt. Ask the native owner for actual custody.
		var observed: Dictionary = m5_status()
		_m5_native_edit_pending = bool(observed.get("native_edit",{}).get("pending",false))
		_m5_pending = _m5_native_edit_pending or bool(observed.get("pending",false))
		committed["custody"] = observed
		return committed
	_m5_pending = _m5_native_edit_pending
	if stop_after == "Committed":
		return committed
	return continue_m5_native_edit()


func continue_m5_native_edit() -> Dictionary:
	if not _material_boundary() or not _m5_pending or not _m5_native_edit_pending:
		return {"accepted":false,"reason":"m5_native_edit_pending_owner_required"}
	var status: Dictionary = m5_status()
	var edit: Dictionary = status.get("native_edit",{})
	if str(edit.get("stage","")) == "Quarantined":
		return {"accepted":false,"reason":"m5_native_edit_quarantined","custody":status}
	if str(edit.get("stage","")) != "Committed":
		return {"accepted":false,"reason":"m5_native_edit_commit_required","custody":status}
	if not _read_material_frame():
		return {"accepted":false,"reason":"m5_native_edit_world_readback","custody":status}
	var terrain: Dictionary = _install_material_terrain()
	if not terrain.get("accepted",false):
		return terrain
	var acknowledged: Dictionary = _m5_operation("native_edit_terrain",null,{"reservation":edit.reservation})
	if not acknowledged.get("ok",false):
		acknowledged["custody"] = m5_status()
		return acknowledged
	_m5_native_edit_pending = false
	_m5_pending = false
	return acknowledged


func material_snapshot(include_world: bool = false) -> Dictionary:
	if not _on_owner_thread() or not _native_is_current():
		return {}
	return _native_world.object_shard_snapshot(include_world)


# The frozen rows this Workbench draws and picks from. Not for editing.
func presentation_snapshot() -> Dictionary:
	if not _on_owner_thread() or not _native_is_current(): return {}
	if not _native_world.has_method("object_shard_presentation_snapshot"): return _native_world.object_shard_snapshot(false)
	return _native_world.object_shard_presentation_snapshot()


func material_diagnostics() -> Dictionary:
	return {"generation":_generation,"roster_revision":_roster_revision,"body_count":_material_bodies.size(),
		"terrain_chunks":_material_terrain.size(),"fault":_material_fault,"pose_serial":_material_pose_serial,
		"geometry_usec":_geometry_usec,"terrain_usec":_terrain_usec,"events":_material_events.duplicate(true),
		"native_session":_material_session,"world_incarnation":_material_incarnation,
		"awake_activations":_material_awake_activations,"sleep_requests_awakened":_material_sleep_requests_awakened}


func shutdown() -> void:
	if not _on_owner_thread():
		return
	# Managed cuts and native edits carry their pending receipt in the native
	# owner, independently of the local fragment-transfer flag. Retiring the
	# base session after a refused native retirement would lose that live
	# binding and its space lease before forward completion is possible.
	var native_pending: bool = false
	if _native_is_current() and _native_world.has_method("object_shard_m5_status"):
		native_pending = bool(m5_status().get("pending",false))
	if _m5_pending or native_pending:
		_material_retirement_pending = true
		return # Keep source RID and the native owner available for forward completion.
	_material_retirement_pending = true
	super.shutdown()
	_finish_material_retirement()


func _retire_native_owner() -> void:
	super._retire_native_owner()
	_finish_material_retirement()


func _finish_material_retirement() -> void:
	# A callback may request retirement during query flushing. Scene bodies,
	# shapes and World2D must survive until consumed time and native retirement
	# have actually completed in the sole mechanical owner.
	if (not _material_retirement_pending or _initialized or _stepping or _interval_dispatch
		or _native_retirement_pending or _native_world != null):
		return
	# Base shutdown restores automatic integration. The shared Workbench
	# graph can outlive us until the next retirement retry. Never give
	# those actors an automatic step between manual retirement and release.
	if _shared_actors != null and _material_world_custody != null:
		PhysicsServer2D.space_set_active(_material_world_custody.space,false)
	if _m5_micro_destination != null:
		var retired: Dictionary = _m5_micro_destination.close_after_owner_retirement()
		if not retired.get("resources_retired",false):
			_material_fault = "micro_resources_pending_whole_owner_retirement"
			return
		_m5_micro_destination = null
	for record: Dictionary in _material_bodies.values():
		if is_instance_valid(record.node):
			record.node.free()
	for record: Dictionary in _material_terrain.values():
		if is_instance_valid(record.node):
			record.node.free()
	_material_bodies.clear()
	_installed_grid = []
	_material_terrain.clear()
	collision_cover.all()
	_material_frame.clear()
	_material_host = null
	_material_world_custody = null
	_shared_actors = null
	shared_sample = {}
	shared_result = {}
	shared_refusal = {}
	_material_retirement_pending = false


func request_m5_native_wake(cells: Array[Vector2i]) -> Dictionary:
	if not _material_boundary() or _m5_pending or cells.is_empty() or cells.size() > 256 or not _native_world.has_method("object_shard_m5_action"):
		return {"accepted":false,"reason":"native_wake_owner_or_cell_boundary"}
	var contract: Dictionary = m5_motion_contract()
	if not contract.get("accepted",false):
		return _m5_refusal_with_custody({"accepted":false,"reason":contract.reason,"motion_contract":contract})
	var synced: Dictionary = synchronize_population(false)
	if not synced.get("accepted",false):
		return synced
	var observed: Dictionary = _m5_operation("inspect_native_wake",null,{"positions":cells})
	if not observed.get("accepted",false):
		return observed
	var admitted: Dictionary = _m5_operation("wake_native",null,{
		"wake_contract":observed.wake_contract,"native_world_identity":observed.native_world_identity,
		"completed_tick":observed.completed_tick,"cells":observed.cells})
	if admitted.get("accepted",false):
		_m5_enabled = true
	return admitted


# Explicit compact recut. Ordinary routing policies remain unchanged.
var _m5_split_pending: bool = false
var _m5_split_transaction: int = 0
var _m5_split_disposal_pending: bool = false
var _m5_split_disposal_native_retired: bool = false
var _m5_split_disposal_world: Object
var _m5_split_disposal_helper: RefCounted
var _m5_split_disposal_custody: Dictionary = {}


func _m5_split_operation(operation: String, extra: Dictionary = {}) -> Dictionary:
	var full_bodies: Array = []
	for id: Variant in _material_bodies:
		full_bodies.append({"id":int(id),"node":_material_bodies[id].node})
	var request: Dictionary = {"split_transaction":_m5_split_transaction,
		"full_bodies":full_bodies,"physics_helper":_m5_micro_destination}
	request.merge(extra,true)
	return _m5_operation(operation,null,request)


func request_m5_micro_split(slot: int, local_index: int, stop_after: String = "",
		expected_source: Dictionary = {}, expected_atom: Dictionary = {}) -> Dictionary:
	if not _material_boundary() or _m5_pending or _m5_micro_destination == null:
		return {"accepted":false,"reason":"micro_split_owner_boundary"}
	var status: Dictionary = m5_status()
	var rows: Array = status.get("microfragments",[])
	if slot < 0 or slot >= rows.size() or not rows[slot].get("active",false):
		return {"accepted":false,"reason":"micro_split_active_slot_required"}
	var selected: Dictionary = {}
	for atom: Dictionary in rows[slot].inventory:
		if int(atom.local_index) == local_index:
			selected = atom.duplicate(true)
	if selected.is_empty():
		return {"accepted":false,"reason":"micro_split_exact_occupied_cell_required"}
	if (not expected_source.is_empty() and expected_source != rows[slot].observation) or (not expected_atom.is_empty() and expected_atom != selected):
		return {"accepted":false,"reason":"micro_split_stale_selection"}
	# Capacity is already impossible at this completed native frontier. Report
	# that stable reason before inspecting transient contact-cache partners from
	# an immediately preceding retirement. Native admission still repeats its
	# own capacity and complete contact/custody checks for every possible cut.
	var free_slots: int = 0
	for row: Dictionary in rows:
		if not row.get("active",false) and not row.get("retirement_pending",false):
			free_slots += 1
	if free_slots < 2:
		return {"accepted":false,"reason":"Capacity","free_slots":free_slots,"required_free_slots":2}
	var prepared: Dictionary = _m5_split_operation("micro_split_prepare",{"micro_slot":slot,
		"local_index":local_index,"source":rows[slot].observation.duplicate(true),"atom":selected})
	if not prepared.get("accepted",false):
		return prepared
	_m5_pending = true
	_m5_split_pending = true
	_m5_split_transaction = int(prepared.compact_split.transaction)
	if stop_after == "Prepared":
		return prepared
	return continue_m5_micro_split(stop_after)


func _reserve_m5_split_child(child: Dictionary) -> Dictionary:
	var transaction: int = int(child.transaction)
	if not _m5_micro_destination._slots.has(transaction):
		var occupied := PackedInt32Array()
		var width: int = int(child.bounds[2])
		for atom: Dictionary in child.atoms:
			occupied.append(int(atom.local_index) % width)
			occupied.append(int(atom.local_index) / width)
		var pose: Array = child.proposed_pose
		var mass: Array = child.mass
		var specification: Dictionary = {"transaction":transaction,
			"native_compact_slot":true,
			"reservation_generation":int(child.destination_generation),"destination_generation":int(child.destination_generation),
			"geometry_revision":1,"material_revision":int(child.material_revision),"completed_tick":int(child.captured_tick),
			"component_digest":str(child.component_digest),"occupied":occupied,
			"position":Vector2(pose[0],pose[1]),"rotation":float(pose[2]),"velocity":Vector2(pose[3],pose[4]),
			"angular_velocity":float(pose[5]),"mass":float(mass[0]),"com":Vector2(mass[1],mass[2]),"inertia":float(mass[3])}
		var reserved: Dictionary = _m5_micro_destination.reserve_physics(specification)
		if not reserved.get("accepted",false):
			return reserved
		# Recut children keep the exact source basis, including its binary32
		# rotation, rather than round-tripping it through an angle and new origin.
		var split: Dictionary = m5_status().compact_split
		var source: Dictionary = _m5_micro_destination._slots[int(split.source.transaction)]
		PhysicsServer2D.body_set_state(_m5_micro_destination._slots[transaction].rid,PhysicsServer2D.BODY_STATE_TRANSFORM,
			PhysicsServer2D.body_get_state(source.rid,PhysicsServer2D.BODY_STATE_TRANSFORM))
	return {"accepted":true,"transaction":transaction,"rid":_m5_micro_destination._slots[transaction].rid}


func continue_m5_micro_split(stop_after: String = "", max_operations: int = 10) -> Dictionary:
	if not _material_boundary() or not _m5_pending or not _m5_split_pending or _m5_micro_destination == null:
		return {"accepted":false,"reason":"micro_split_pending_owner_required"}
	for operation_index: int in range(clampi(max_operations,1,10)):
		var status: Dictionary = m5_status()
		var split: Dictionary = status.get("compact_split",{})
		var receipt: Dictionary = {}
		match str(split.get("phase","")):
			"Prepared":
				for child_index: int in range(2):
					var child: Dictionary = split.children[child_index]
					if child.get("reserved",false):
						continue
					var reserved: Dictionary = _reserve_m5_split_child(child)
					if not reserved.get("accepted",false):
						return _m5_refusal_with_custody(reserved)
					receipt = _m5_split_operation("micro_split_reserved",{"child":child_index,"destination_resource":reserved.rid})
					if receipt.get("accepted",false) and stop_after == "Child%dReserved" % child_index:
						return receipt
					break
			"Reserved":
				receipt = _m5_split_operation("micro_split_freeze")
			"Frozen":
				var installed_one: bool = false
				for child_index: int in range(2):
					var child: Dictionary = split.children[child_index]
					var raw: Dictionary = _m5_micro_destination._slots[int(child.transaction)]
					if raw.installed:
						continue
					var installed: Dictionary = _m5_micro_destination.install_physics(int(child.transaction),int(child.destination_generation))
					if not installed.get("accepted",false):
						return _m5_refusal_with_custody(installed)
					# One requested operation installs one actual child. Keep the
					# native Frozen fence until a later operation acknowledges
					# the complete installed pair; material remains at source.
					receipt = m5_status()
					receipt["accepted"] = true
					receipt["installed_child"] = installed
					installed_one = true
					if stop_after == "Child%dInstalled" % child_index:
						return receipt
					break
				if not installed_one:
					receipt = _m5_split_operation("micro_split_installed")
			"Installed":
				receipt = _m5_split_operation("micro_split_credit")
			"Credited":
				receipt = _m5_split_operation("micro_split_retire")
			"ResourceRetired":
				var released: Dictionary = _m5_micro_destination.release_split_source(_m5_split_transaction)
				if not released.get("accepted",false):
					return _m5_refusal_with_custody(released)
				receipt = _m5_split_operation("micro_split_complete")
			"Complete":
				_m5_pending = false
				_m5_split_pending = false
				status["accepted"] = true
				return status
			_:
				return {"accepted":false,"reason":"micro_split_held_custody_requires_explicit_completion_or_world_replacement","custody":status}
		if not receipt.get("accepted",false):
			return _m5_refusal_with_custody(receipt)
		if not stop_after.is_empty() and str(receipt.get("compact_split",{}).get("phase","")) == stop_after:
			return receipt
	return {"accepted":false,"deferred":true,"reason":"micro_split_forward_completion_deferred","custody":m5_status()}


func cancel_m5_micro_split() -> Dictionary:
	if not _material_boundary() or not _m5_pending or not _m5_split_pending:
		return {"accepted":false,"reason":"micro_split_precommit_owner_required"}
	var current: Dictionary = m5_status()
	var retained: Dictionary = current.get("compact_split",{})
	var cancelled: Dictionary
	if str(retained.get("phase","")) == "Cancelled" and int(retained.get("transaction",0)) == _m5_split_transaction:
		# Native cancellation already freed registered children. A refused
		# derived release must retry only the helper's remaining references.
		cancelled = current.duplicate(true)
		cancelled["accepted"] = true
	else:
		cancelled = _m5_split_operation("micro_split_cancel")
	if not cancelled.get("accepted",false):
		return cancelled
	var released: Dictionary = _m5_micro_destination.release_split_cancelled(_m5_split_transaction)
	if not released.get("accepted",false):
		return _m5_refusal_with_custody(released)
	_m5_pending = false
	_m5_split_pending = false
	cancelled["derived_shape_retirement"] = released
	return cancelled


func dispose_m5_micro_split_owner() -> Dictionary:
	# Explicit exceptional recovery only. No failed operation calls this method.
	if not _on_owner_thread() or _stepping or _interval_dispatch:
		return {"accepted":false,"reason":"micro_split_explicit_disposal_boundary"}
	if not _m5_split_disposal_pending:
		if not _material_boundary() or not _m5_pending or not _m5_split_pending:
			return {"accepted":false,"reason":"micro_split_explicit_disposal_boundary"}
		var held: Dictionary = m5_status()
		var requested: Dictionary = _m5_split_operation("micro_split_dispose")
		if not requested.get("accepted",false):
			return requested
		_m5_split_disposal_pending = true
		_m5_split_disposal_world = _native_world
		_m5_split_disposal_helper = _m5_micro_destination
		_m5_split_disposal_custody = held.duplicate(true)
	if (not is_instance_valid(_m5_split_disposal_world)
		or _m5_split_disposal_world.get_instance_id() != _native_instance
		or int(_m5_split_disposal_world.object_shard_status().get("world_incarnation",0)) != _material_incarnation
		or int(_m5_split_disposal_custody.compact_split.transaction) != _m5_split_transaction):
		return {"accepted":false,"disposal_pending":true,"reason":"micro_split_disposal_identity_changed",
			"held_material_before_disposal":_m5_split_disposal_custody.duplicate(true)}
	# Base retirement drops its World reference even when native retirement
	# refuses. This explicit split path retains that reference and every pending
	# fence until the native owner has actually acknowledged its RID population.
	if not _m5_split_disposal_native_retired:
		var native: Dictionary = _m5_split_disposal_world.mechanical_owner_retire({"generation":_generation})
		_native_retirement_receipt = native.duplicate(true)
		if not native.get("accepted",false):
			return {"accepted":false,"disposal_pending":true,"reason":"micro_split_native_disposal_refused",
				"resource_retirement":native.duplicate(true),"requires_world_replacement":true,
				"world_replacement_allowed":false,"held_material_before_disposal":_m5_split_disposal_custody.duplicate(true)}
		_m5_split_disposal_native_retired = true
		_native_world = null
		_native_retirement_pending = false
	_material_retirement_pending = true
	super.shutdown()
	_finish_material_retirement()
	var complete: bool = (not _initialized and not _native_retirement_pending and _native_world == null
		and _m5_micro_destination == null and _material_bodies.is_empty() and _material_terrain.is_empty()
		and _terrain_unreleased.is_empty() and _lease_space_id == 0)
	var acknowledgement: Dictionary = {}
	if complete:
		# Native reset remains fenced after raw RID retirement. The same bound
		# helper and retained World acknowledge actual pooled/SceneTree closure.
		acknowledgement = _m5_split_disposal_world.object_shard_m5_action("micro_split_disposal_complete",{
			"native_instance_id":_native_instance,"owner_generation":_generation,
			"world_incarnation":_material_incarnation,"split_transaction":_m5_split_transaction,
			"physics_helper":_m5_split_disposal_helper},null,[],true)
		complete = acknowledgement.get("accepted",false)
	if complete:
		if _material_fault == "micro_resources_pending_whole_owner_retirement":
			_material_fault = ""
		_m5_split_disposal_pending = false
		_m5_pending = false
		_m5_split_pending = false
		_m5_split_disposal_world = null
		_m5_split_disposal_helper = null
	return {"accepted":complete,"disposal_pending":_m5_split_disposal_pending,
		"reason":"micro_split_disposal_complete" if complete else "micro_split_derived_disposal_held",
		"requires_world_replacement":true,"natural_material_retirement":false,
		"world_replacement_allowed":complete,"held_material_before_disposal":_m5_split_disposal_custody.duplicate(true),
		"resource_retirement":_native_retirement_receipt.duplicate(true),
		"disposal_acknowledgement":acknowledgement.duplicate(true),
		"material_fault":_material_fault,"scope":"explicit whole-owner resource disposal; native matter remains until World replacement"}
