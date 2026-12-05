extends RefCounted
## Conservative fixed-region controller for the ordinary Workbench owner.
## Native calls cross its existing worker mailbox. This object never holds a
## mutable native World and never advances physics. The homogeneous transferred
## population is separate from external brush liquid; all particles have equal
## calibrated volume, and indices are used only at a current mutation frontier.
var _worker: CyberSimulationWorker
var _fluid: RefCounted
var _world_generation := -1
var _native: Dictionary = {}
var _phase := "unbound"
var _fault := ""
var _ticket := 0
var _operation := ""
var _operation_fields: Dictionary = {}
var _deferred: Dictionary = {}
var _deferred_attempts := 0
var _transaction := 0
var _quantity := 0
var _source := Rect2i()
var _destination := Rect2i()
var _positions := PackedVector2Array()
var _velocity := Vector2.ZERO
var _particle_region := Rect2()
var _before_count := 0
var _retirement_ticket := 0
var _retirement_generation := -1
var _retirement_owner := -1
var _last: Dictionary = {}
var _last_particle_receipt: Dictionary = {}
var _transfer_usec := 0
var _completed_rounds := 0

func bind(worker: CyberSimulationWorker, fluid: RefCounted, world_generation: int) -> Dictionary:
	if _phase != "unbound" or worker == null or fluid == null or world_generation < 1:
		return {"accepted": false, "reason": "hybrid_binding_arguments"}
	var snapshot: Dictionary = fluid.call("snapshot")
	if str(snapshot.get("authority", "")) != "native_transfer" or int(snapshot.get("count", -1)) != 0:
		return {"accepted": false, "reason": "empty_transferred_population_required"}
	_worker = worker
	_fluid = fluid
	_world_generation = world_generation
	_phase = "binding"
	return _send("status", {})

func _send(operation: String, fields: Dictionary) -> Dictionary:
	if _ticket != 0: return {"accepted": false, "reason": "hybrid_command_pending"}
	var payload: Dictionary = fields.duplicate(true)
	payload["op"] = operation
	if operation != "status":
		payload["native_instance_id"] = int(_native.get("native_instance_id", -1))
		payload["generation"] = int(_native.get("generation", -1))
		payload["sequence"] = int(_native.get("sequence", 0)) + 1
	var queued: Dictionary = _worker.salva_hybrid_request(payload, _world_generation)
	if queued.get("accepted", false):
		_ticket = int(queued.ticket)
		_operation = operation
		_operation_fields = fields.duplicate(true)
	else:
		_last = queued.duplicate(true)
	return queued

func pump() -> void:
	if not _fault.is_empty() or _worker == null or _fluid == null: return
	if not _deferred.is_empty():
		var pending := _deferred.duplicate(true)
		_send_or_hold(str(pending.operation),pending.fields)
		return
	if _ticket != 0:
		var completed: Dictionary = _worker.salva_hybrid_poll(_ticket)
		if not completed.get("completed", false): return
		_ticket = 0
		if int(completed.get("world_generation", -1)) != _world_generation:
			_hold("native_generation_changed_with_transfer_in_flight")
			return
		var receipt: Dictionary = completed.get("receipt", {})
		_transfer_usec = int(completed.get("operation_usec", 0))
		_last = receipt.duplicate(true)
		if receipt.has("native_instance_id"): _native = receipt.duplicate(true)
		if not receipt.get("ok",false) and str(receipt.get("code","")) in [
			"exclusive_native_frontier_required","native_transition_in_progress"] and not _worker.has_failed():
			# Refusal precedes mutation. Retain completed backend proof and retry
			# the exact semantic operation at the next authoritative boundary.
			_deferred = {"operation":_operation,"fields":_operation_fields.duplicate(true)}
			_deferred_attempts += 1
			return
		_handle_native(receipt)
	elif _phase == "retirement_pending":
		var retired: Dictionary = _fluid.call("retirement_receipt", _retirement_ticket)
		if not retired.get("completed", false): return
		if not retired.get("accepted", false) or int(retired.get("generation", -1)) != _retirement_generation \
			or int(retired.get("owner_generation", -1)) != _retirement_owner \
			or str(retired.get("transfer_token", "")) != str(_transaction):
			_hold("completed_retirement_identity_mismatch")
			return
		_phase = "retirement_acknowledging"
		_send_or_hold("retire", {"token": _transaction, "quantity": _quantity,
			"backend_step": int(retired.completed_step), "count_before": _before_count,
			"count_after": int(retired.observed_remaining)})

func _handle_native(receipt: Dictionary) -> void:
	var ok := bool(receipt.get("ok", false))
	match _operation:
		"status":
			if not ok:
				_hold(str(receipt.get("code", "native_status_unavailable")))
				return
			if receipt.get("bound", false):
				if int(receipt.get("escrow_quantity", 0)) != 0 or int(receipt.get("particle_quantity", 0)) != 0:
					_hold("existing_native_transfer_ownership_requires_its_original_population")
					return
			var snapshot: Dictionary = _fluid.call("snapshot")
			var quarter_radius := int(round(float(snapshot.get("radius", 0.0)) * 4.0))
			_send_or_hold("bind", {"radius_num": quarter_radius, "radius_den": 4,
				"cell_pitch_num": 1, "cell_pitch_den": 1})
		"bind":
			if ok: _phase = "ready"
			else:
				# A policy refusal before custody begins leaves ordinary authoring
				# available and permits a clean World replacement.
				_phase = "unavailable"
		"take":
			# Partial native debit is already owned escrow. Retain its token
			# before branching so recovery can only address this transaction.
			if int(receipt.get("escrow_quantity", 0)) > 0: _transaction = int(receipt.get("token", 0))
			if not ok:
				if int(receipt.get("escrow_quantity", 0)) > 0: _phase = "escrow"
				else: _phase = "ready"
				return
			_transaction = int(receipt.token)
			var before: Dictionary = _fluid.call("snapshot")
			_before_count = int(before.count)
			var admitted: Dictionary = _fluid.call("admit_transferred", _positions, _velocity, str(_transaction))
			_last_particle_receipt = admitted.duplicate(true)
			var after: Dictionary = _fluid.call("snapshot")
			if not admitted.get("accepted", false):
				if int(after.count) != _before_count or not str(after.get("fault", "")).is_empty():
					_hold("particle_admission_ambiguous_native_escrow_retained")
				else:
					_destination = _source
					_phase = "refunding"
					_send_or_hold("deposit", {"region": _source, "token": _transaction})
				return
			_phase = "admission_acknowledging"
			_send_or_hold("admit", {"token": _transaction, "quantity": _quantity,
				"backend_step": int(after.mechanical_step), "count_before": _before_count,
				"count_after": int(after.count)})
		"admit":
			if ok: _phase = "ready"
			else: _hold("native_admission_acknowledgement_refused")
		"reserve_return":
			if not ok:
				_phase = "ready"
				return
			_transaction = int(receipt.token)
			var snapshot: Dictionary = _fluid.call("snapshot")
			var indices := _indices_in(snapshot, _particle_region, _quantity / int(_native.particle_units))
			if indices.size() * int(_native.particle_units) != _quantity:
				_phase = "cancelling_unsubmitted"
				_send_or_hold("cancel_return", {"token": _transaction})
				return
			_before_count = int(snapshot.count)
			var requested: Dictionary = _fluid.call("request_retirement", indices,
				int(snapshot.population_revision), str(_transaction))
			_last_particle_receipt = requested.duplicate(true)
			if not requested.get("accepted", false):
				_phase = "cancelling_unsubmitted"
				_send_or_hold("cancel_return", {"token": _transaction})
				return
			var pending: Dictionary = requested.get("retirement", {})
			_retirement_ticket = int(pending.ticket)
			_retirement_generation = int(pending.generation)
			_retirement_owner = int(pending.owner_generation)
			_phase = "retirement_pending"
		"cancel_return":
			if ok: _phase = "ready"
			else: _hold("unsubmitted_return_cancellation_refused")
		"retire":
			if not ok:
				_hold("native_retirement_acknowledgement_refused")
				return
			_phase = "depositing"
			_send_or_hold("deposit", {"region": _destination, "token": _transaction})
		"deposit":
			if int(receipt.get("escrow_quantity", -1)) == 0 and ok:
				if _phase != "refunding": _completed_rounds += 1
				_phase = "ready"
			else:
				_phase = "escrow"

func _send_or_hold(operation: String, fields: Dictionary) -> void:
	var queued: Dictionary = _send(operation, fields)
	if queued.get("accepted",false):
		_deferred = {}
	elif str(queued.get("reason","")) in ["native_transition_or_failure","native_capture_in_progress","hybrid_command_pending"] \
			and not _worker.has_failed():
		# No command was admitted and no native mutation occurred. Explicit
		# value custody remains visible and blocks replacement and saving.
		_deferred = {"operation":operation,"fields":fields.duplicate(true)}
		_deferred_attempts += 1
	else:
		_hold("native_command_refused_while_owning_transfer: " + str(queued.get("reason", "")))

func _hold(reason: String) -> void:
	_fault = reason
	_phase = "held"

# Native journal is idle and particle observation is committed. Internal
# relocation changes neither journal quantity nor final particle count.
func relocation_ready() -> bool:
	if _phase != "ready" or _ticket != 0 or not _deferred.is_empty() or not _fault.is_empty() or _fluid == null: return false
	var observed: Dictionary = _fluid.call("telemetry")
	return bool(observed.get("mutation_ready",false)) and str(observed.get("fault","")).is_empty() and bool(_native.get("balanced",false)) and int(_native.get("escrow_quantity",-1)) == 0 and int(_native.get("particle_units",0)) > 0 and int(_native.get("particle_quantity",-1)) == int(observed.get("count",-2)) * int(_native.get("particle_units",0))

func convert_to_particles(source: Rect2i, points: PackedVector2Array, velocity: Vector2 = Vector2.ZERO) -> Dictionary:
	if not relocation_ready() or points.is_empty() or not velocity.is_finite():
		return {"accepted": false, "reason": "hybrid_transfer_boundary_unavailable"}
	var snapshot: Dictionary = _fluid.call("snapshot")
	if int(snapshot.count) + points.size() > int(snapshot.particle_limit):
		return {"accepted": false, "reason": "particle_capacity"}
	_source = source
	_positions = points.duplicate()
	_velocity = velocity
	_quantity = int(_native.particle_units) * points.size()
	_phase = "debiting"
	var queued := _send("take", {"region": source, "quantity": _quantity})
	if not queued.get("accepted", false): _phase = "ready"
	return queued

func return_particles(destination: Rect2i, particle_region: Rect2, maximum_count: int = 1) -> Dictionary:
	if not relocation_ready() or maximum_count < 1:
		return {"accepted": false, "reason": "hybrid_transfer_boundary_unavailable"}
	var snapshot: Dictionary = _fluid.call("snapshot")
	var indices := _indices_in(snapshot, particle_region, mini(maximum_count, 64))
	if indices.is_empty(): return {"accepted": false, "reason": "no_particles_in_return_region"}
	_destination = destination
	_particle_region = particle_region
	_quantity = indices.size() * int(_native.particle_units)
	_phase = "reserving_return"
	var queued := _send("reserve_return", {"region": destination, "quantity": _quantity,
		"backend_step": int(snapshot.mechanical_step)})
	if not queued.get("accepted", false): _phase = "ready"
	return queued

func retry_deposit(destination: Rect2i) -> Dictionary:
	if _phase != "escrow" or _ticket != 0 or not _fault.is_empty():
		return {"accepted": false, "reason": "no_recoverable_escrow"}
	_destination = destination
	_transaction = int(_native.token)
	_phase = "depositing"
	var queued := _send("deposit", {"region": destination, "token": _transaction})
	if not queued.get("accepted", false): _phase = "escrow"
	return queued

func _indices_in(snapshot: Dictionary, region: Rect2, maximum: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var positions: PackedVector2Array = snapshot.get("positions", PackedVector2Array())
	for i: int in range(positions.size()):
		if result.size() >= maximum: break
		if region.has_point(positions[i]): result.append(i)
	return result

func state() -> Dictionary:
	return {"phase": _phase, "fault": _fault, "native": _native.duplicate(true),
		"world_generation": _world_generation, "request_pending": _ticket != 0 or not _deferred.is_empty(),
		"deferred_operation":str(_deferred.get("operation","")),"deferred_admissions":_deferred_attempts,
		"last_receipt": _last.duplicate(true), "operation_usec": _transfer_usec,
		"last_particle_receipt":_last_particle_receipt.duplicate(true),
		"completed_returns": _completed_rounds,
		"save_refused": _ticket != 0 or not _deferred.is_empty() or bool(_native.get("save_refused", false)) or not _fault.is_empty(),
		"scope": "experimental live quantity exchange; exact nominal volume; native mass and momentum not calibrated"}
