extends RefCounted

# The actor bridge is a borrower. It retains the rig roster, command leases,
# motion history and step numbering, but owns no terrain and never steps. The
# ObjectShard owner has the one PhysicsServer lease and one native interval.
const Capacity = preload("res://scripts/workbench_sandbox_capacity.gd")
# Match Coordinator::kFirstMutableBodyId and all supported compact profiles.
const MAX_IMMUTABLE_PROXIES := Capacity.MAX_BODIES - 64 - 16 # Numbers kept for loose pieces and compact fragments.
const DELTA := 1.0 / 60.0
const TRACE_LIMIT := 128

var session: Node
var _bridge: RefCounted
var _epoch: int
var _session_id: int
var _actor_step: int
var _actor_tick: int
var _next_serial: int
var _proxy_count: int
var _actor_rids: Dictionary = {}
var _idle: Array[bool] = []
var _pending: Dictionary = {}
var _segment_contacts: Array[Dictionary] = []
var trace: Array[Dictionary] = []


func bind(owner: RefCounted, actors: Node) -> String:
	if not is_instance_valid(actors) or not actors.has_method("pack_workbench_sample"):
		return "shared_physical_session_required"
	session = actors
	_bridge = session.bridge
	if not is_instance_valid(_bridge) or not _bridge.has_method("observe_shared_step"):
		return "shared_workbench_bridge_required"
	_session_id = _bridge._session
	_epoch = _bridge._epoch
	_actor_step = _bridge.manual_step_count()
	_actor_tick = session.tick
	if _session_id <= 0 or _epoch <= 0 or not current(owner):
		return "shared_actor_lease"
	# The native coordinator assigns mutable mask IDs from the top of
	# kMaximumTransientBodies down. Reserve full and compact slots before
	# admitting even the first actor sample so later promotion cannot alias.
	if _bridge._body_rids.is_empty() or _bridge._body_rids.size() != _bridge._members.size():
		return "shared_actor_roster"
	for slot: int in _bridge._members.size():
		var rid: RID = _bridge._body_rids[slot]
		var member: Dictionary = _bridge._members[slot]
		if not rid.is_valid() or _actor_rids.has(rid) or owner._body_rids.has(rid):
			return "shared_body_overlap"
		if member.first_proxy != _proxy_count + 1 or member.count < 1 or member.generation != _epoch:
			return "shared_actor_identity"
		_proxy_count += int(member.count)
		if _proxy_count > MAX_IMMUTABLE_PROXIES:
			return "shared_proxy_capacity"
		_actor_rids[rid] = slot
	return ""


func seed(owner: RefCounted) -> Dictionary:
	# No elapsed time, commands, effects, or drive credit on admission.
	# Populate the coordinator mask even if the pre-lease World already
	# carried an equivalent ordinary Workbench sample.
	_idle.resize(_actor_rids.size())
	_idle.fill(false)
	var packet: Dictionary = _bridge.pack_sample(_idle)
	if packet.is_empty() or not current(owner): return {}
	if not owner._native_world.prepare_workbench_coupling(packet.states, packet.geometry,
			packet.bodies, packet.session, packet.epoch, false):
		return {}
	return packet


func current(owner: RefCounted) -> bool:
	if not is_instance_valid(session) or not session.is_inside_tree() or session.is_queued_for_deletion() \
			or not session.active() or session.bridge != _bridge or session.epoch != _epoch \
			or not _bridge.is_initialized() or _bridge._session != _session_id or _bridge._epoch != _epoch:
		return false
	var loop: MainLoop = Engine.get_main_loop()
	return loop != null and owner._initialized and owner._space == _bridge._space and _bridge._shared_space \
		and owner._lease_space_id == owner._space.get_id() and _bridge._lease_space_id == 0 \
		and int(loop.get_meta(owner.LEASES_META, {}).get(owner._lease_space_id, 0)) == owner._generation \
		and _bridge.hard_surface_shape_count() == 0 and _bridge._terrain_unreleased.is_empty() \
		and _bridge._live_members()


func ready(owner: RefCounted, first: bool = true) -> String:
	if not current(owner) or session.tick != _actor_tick or _bridge.manual_step_count() != _actor_step \
			or not _pending.is_empty() or not owner._same_time(_bridge.fixed_delta(), DELTA):
		return "shared_actor_frontier"
	if not first:
		return "" if not session._suspended else "shared_actor_suspended_during_turn"
	var preflight: Dictionary = session.can_prepare_physics_turn(DELTA)
	return "" if preflight.get("accepted", false) else str(preflight.get("reason", "shared_actor_turn"))


func prepare(first: bool) -> void:
	_next_serial = (_bridge._serial + 1) % _bridge.SAMPLE_SERIAL_LIMIT
	if first: session.advance(DELTA)


func sample(owner: RefCounted) -> Dictionary:
	# A callback may have closed or replaced the session while Rapier
	# flushed queries. Never sample a successor with a consumed owner's IDs.
	var final: bool = owner._completed_segments == owner._segment_count
	if not current(owner) or not _pending.is_empty() or session.tick != _actor_tick \
			or _bridge.manual_step_count() != _actor_step or not _bridge.observe_shared_step(owner, final):
		return {}
	if not current(owner) or _bridge.manual_step_count() != _actor_step + int(final):
		return {}
	# Intermediate segments update immutable occupancy, never drain an
	# equipment request, command or emitter from the current 60 Hz turn.
	var packet: Dictionary = session.pack_workbench_sample(session.deckwalker) if final else _bridge.pack_sample(_idle)
	if not current(owner) or packet.get("session") != _session_id or packet.get("epoch") != _epoch \
			or _bridge._serial != _next_serial or packet.states.size() != _proxy_count * 17 \
			or packet.geometry.size() != _proxy_count * 4 or packet.bodies.size() != _actor_rids.size():
		return {}
	observe_bearing(owner)
	if final:
		# Native workbench_body_result() integrates hydromechanical impulses
		# once at the semantic boundary. Keep this 1/60 duration intact.
		# Preserve the final actor sample for the exclusive consumer. No
		# material request crosses into the asynchronous segment solver.
		if session.deckwalker:
			var uses: Array = packet.equipment_requests
			packet.equipment_requests = []
			if session.pressure_active and not packet.emitters.is_empty():
				preload("res://scripts/pressure_fleet_emitter.gd").capture(session,packet)
			_reject_unhandled(owner, packet)
			packet.equipment_requests = uses
		else:
			_reject_unhandled(owner, packet)
		_pending = packet
	else:
		var states: PackedFloat64Array = packet.states
		for offset: int in range(15, states.size(), 17):
			states[offset] = owner._segment_delta
		packet.states = states
	# The native interval accepts exactly five keys. Keep display poses,
	# actor effects and requests for Workbench only after native completion.
	return {"states":packet.states, "geometry":packet.geometry, "bodies":packet.bodies,
		"session":_session_id, "epoch":_epoch}


func _reject_unhandled(owner: RefCounted, packet: Dictionary) -> void:
	# pack_workbench_sample drained the actor's outgoing mailboxes. The
	# ordinary worker is joined and its equipment and emitter consumers
	# cannot acknowledge these commands. Never replay them on a later tick.
	if packet.equipment_requests.is_empty() and packet.physical_effects.is_empty() and packet.emitters.is_empty():
		return
	var reason := "unsupported_during_shared_structures"
	var counts := {}
	var requests := {}
	for key: String in ["equipment_requests", "physical_effects", "emitters"]:
		counts[key] = packet[key].size()
		requests[key] = packet[key]
		packet[key] = []
	owner.shared_refusal = {"accepted":false, "reason":reason, "session":_session_id,
		"epoch":_epoch, "interval":owner._interval_id, "source_tick":_actor_tick,
		"counts":counts, "requests":requests}
	if not requests.equipment_requests.is_empty():
		session.reject_equipment_requests(requests.equipment_requests, reason)


func complete(owner: RefCounted) -> Dictionary:
	if _pending.is_empty() or not current(owner) or _bridge.manual_step_count() != _actor_step + 1 \
			or session.tick != _actor_tick:
		return {}
	session.complete_step(true)
	if not current(owner) or session.tick != _actor_tick + 1 or _bridge.manual_step_count() != _actor_step + 1:
		return {}
	_actor_step += 1
	_actor_tick += 1
	if not _segment_contacts.is_empty():
		trace.append_array(_segment_contacts)
		_segment_contacts.clear()
	var result: Dictionary = _pending
	# Only complete_step refreshes every rig's mount after the last segment.
	# Copy it now so the muzzle and mask describe that same accepted pose.
	if session.deckwalker:
		result["equipment_frame"] = session.equipment_frame()
	_pending = {}
	return result


func observe_bearing(owner: RefCounted) -> void:
	session.observe_shared_bearing(_actor_step + 1, owner.solver_segment())


# Keep contact evidence provisional until all segments and the native tick
# have committed. A refused interval has no accepted actor motion to report.
func record_segment_contacts(owner: RefCounted) -> void:
	if trace.size() + _segment_contacts.size() >= TRACE_LIMIT or not current(owner): return
	for id: int in owner._logical_slots:
		var rid: RID = owner._body_rids[owner._logical_slots[id]]
		var direct := PhysicsServer2D.body_get_direct_state(rid)
		if direct == null: continue
		for i: int in direct.get_contact_count():
			var peer: RID = direct.get_contact_collider(i)
			if not _actor_rids.has(peer): continue
			var actor := PhysicsServer2D.body_get_direct_state(peer)
			if actor == null: continue
			var member: Dictionary = _bridge._members[_actor_rids[peer]]
			_segment_contacts.append({"interval":owner._interval_id, "solver_step":owner.manual_step_count(),
				"native_tick":owner._native_tick_before + 1, "actor_step":_actor_step + 1,
				"segment":owner.solver_segment(), "delta":owner.solver_segment_delta(),
				"material_id":id, "material_rid":rid.get_id(), "material_position":direct.transform.origin,
				"material_velocity":direct.linear_velocity, "actor_id":member.actor_instance_id,
				"part":member.part_index, "actor_rid":peer.get_id(), "actor_position":actor.transform.origin,
				"actor_velocity":actor.linear_velocity, "impulse":direct.get_contact_impulse(i),
				"point":direct.get_contact_local_position(i)})
			if trace.size() + _segment_contacts.size() == TRACE_LIMIT: return
