extends RefCounted

# Course-local evidence. The route supplies authenticated root positions
# and resets on stage, driver or World changes. Never inherit a load path's
# pre-stage history, even when the same two actors stay together.
const TrackedRig = preload("res://scripts/pixeltanks/workbench_tracked_rig.gd")
const BOARD_STEPS := 10
const MAX_SLIDE := 1.0
const WINDOW := 90
const MAX_GAP := 3
const CARRY_STEPS := 24
const CARRY_COVERAGE := 0.85
const CARRY_DISTANCE := 8.0
const TOW_DISTANCE := 6.0
const LIFT_HEIGHT := 5.0

var _last := -1
var _receipt := ""
var _device := ""
var _cycles := -1
var _runs := {}
var _bearing: Array[Dictionary] = []
var _tow := {}
var _pin := 0
var _hook_step := -1
var _hook_y := 0.0


func reset() -> void:
	_receipt = ""
	_device = ""
	_runs.clear()
	_cycles = -1
	_last = -1
	_bearing.clear()
	_tow.clear()
	_pin = 0


func sample(wb: Control, row: Dictionary, id: int, step: int, pos: Vector2,
		peer: Vector2, area: Rect2) -> Dictionary:
	var session: Node = wb.host.physical_actor_session
	var target := int(row.target)
	if not is_instance_valid(session) or session.tick != step or step <= 0 \
			or session._manipulated_actor >= 0 or not wb.actor_interaction.placement.is_empty() \
			or id <= 0 or target <= 0 or id == target or not pos.is_finite() or not peer.is_finite():
		reset()
		return _wait("Resume with both actors free")
	if step == _last: return _wait("Waiting for the next step")
	if step != _last + 1: reset()
	_last = step
	var inside := area.has_point(pos) and area.has_point(peer)
	match row.action:
		"board", "carry":
			if row.action == "carry":
				return _carry(session.workbench_bearing(target,id,step), pos, peer, inside, target)
			var slot: int = session.slot_for_instance(id)
			if slot < 0:
				reset()
				return _wait("Waiting for the pilot")
			var pilot: Node = session._rigs[slot]
			var latched: bool = not pilot is TrackedRig or pilot._vehicle.brake_latched
			var receipt := _board(session.workbench_bearing(id,target,step), pos, peer, inside, latched, target)
			if pilot is TrackedRig: receipt["brake_latched"] = latched
			return receipt
		"tow":
			return _pull(session, id, target, pos, peer, inside)
		"lift":
			var crane_slot: int = session.slot_for_instance(id)
			var cargo_slot: int = session.slot_for_instance(target)
			if crane_slot < 0 or cargo_slot < 0:
				reset()
				return _wait("Waiting for the crane and cargo")
			var crane: Node = session._rigs[crane_slot]
			var cargo: RigidBody2D = session._rigs[cargo_slot]._parts[0]
			return _lift(crane, cargo, target, peer, area.has_point(peer))
	return _wait("Unknown work order")


# The driver has already passed Course's session, physical tick and root
# checks. Never award a receipt retained across stage entry, reset or takeover.
func device(action: String, item: Dictionary, step: int, area: Rect2) -> Dictionary:
	var consecutive := _last >= 0 and step == _last+1
	_last = step
	if action == "produce":
		var snapshot: Dictionary = item.get("machines",{})
		var next := {}
		var result := _wait("Run a processor in the zone")
		for u: Dictionary in snapshot.get("units",[]):
			if u.kind not in preload("res://scripts/usable_catalog.gd").OBJECT_IDS or u.packed_by>=0 or not u.built: continue
			var cell := Vector2(u.cell[0],u.cell[1])
			if not area.has_point(cell): continue
			var token := "%s/%s/%s/%s/%s" % [item.instance_id,item.equipment_epoch,item.body_id,u.id,u.generation]
			next[token] = [snapshot.tick,u.cycles]
			if consecutive and not snapshot.held and _runs.has(token) and snapshot.tick>_runs[token][0] and u.cycles>_runs[token][1]:
				result = {"accepted":true,"hint":"Batch complete","device":token,"cycles":u.cycles,"position":cell}
		_runs = next
		return result
	if action in ["operate","supply","service"]:
		var receipt: Dictionary = item.get("last_receipt",{})
		var prior := _receipt
		_receipt = receipt.get("request_id","")
		if consecutive and not _receipt.is_empty() and prior != _receipt \
				and receipt.get("accepted",false) and receipt.get("consumed",false) \
				and receipt.get("equipment_epoch")==item.get("equipment_epoch") and receipt.get("body_id")==item.get("body_id"):
			var target: Dictionary = receipt.get("target",{})
			var op: String = receipt.get("operation","")
			var match_action: bool = (action=="operate" and op in ["interact","machine_use"]) \
				or (action=="supply" and op=="machine_load" and target.get("reason")=="loaded") \
				or (action=="service" and op in ["machine_place","machine_repair"] and target.get("reason") in ["placed","repaired"])
			if match_action and target.get("cell") is Vector2i and area.has_point(Vector2(target.cell)):
				return {"accepted":true,"hint":"Operated","request":_receipt,"target":target.duplicate(true)}
		return _wait({"operate":"Operate a control in the zone","supply":"Load storage in the zone","service":"Repair or place a machine here"}[action])
	var machine: Dictionary = item.get("processor_state",{})
	var at: Variant = machine.get("position")
	var key := "%s/%s/%s" % [item.get("instance_id",""),item.get("equipment_epoch",-1),item.get("body_id",-1)]
	var before := _cycles
	var same := _device == key
	_device = key
	_cycles = int(machine.get("cycles",-1)) if item.get("state")=="deployed" else -1
	if consecutive and same and before >= 0 and _cycles > before and at is Vector2 and area.has_point(at):
		return {"accepted":true,"hint":"Processed","device":key,"cycles":_cycles,"position":at}
	return _wait("Process material in the zone")


static func _wait(hint: String) -> Dictionary:
	return {"accepted":false, "hint":hint}


func _board(pair: Dictionary, pos: Vector2, peer: Vector2, inside: bool,
		latched: bool, target: int) -> Dictionary:
	if pair.is_empty() or not inside or not latched:
		_bearing.clear()
		if pair.is_empty(): return _wait("Board #%d" % target)
		if not inside: return _wait("Bring both actors into the zone")
		return _wait("H to latch the brake")
	if _bearing.size() == BOARD_STEPS: _bearing.pop_front()
	_bearing.append({"offset":pos.x - peer.x})
	var low := INF
	var high := -INF
	for sample_row: Dictionary in _bearing:
		low = minf(low, sample_row.offset)
		high = maxf(high, sample_row.offset)
	var slide := high - low
	var hint := "Hold steady · %d/%d" % [_bearing.size(), BOARD_STEPS]
	if slide > MAX_SLIDE: hint = "Slow down · %.1f cells of slide" % slide
	return {"accepted":_bearing.size() == BOARD_STEPS and slide <= MAX_SLIDE, "hint":hint,
		"first_step":_last - _bearing.size() + 1, "bearing_steps":_bearing.size(),
		"slide":slide, "upward":pair.upward,
		"stations":pair.stations, "contacts":pair.contacts}


static func _shared(dx: float, peer_dx: float) -> float:
	return minf(absf(dx), absf(peer_dx)) if dx * peer_dx > 0.0 else 0.0


func _carry(pair: Dictionary, pos: Vector2, peer: Vector2, inside: bool, target: int) -> Dictionary:
	# Store only real bearing samples. Missing steps reduce coverage and
	# cannot advance a checkpoint. The fourth consecutive miss breaks the trip.
	if not _bearing.is_empty():
		var missing := _last - int(_bearing.back().step) - int(not pair.is_empty())
		if missing > MAX_GAP: _bearing.clear()
	if pair.is_empty():
		return _wait("Pick up #%d on deck" % target if _bearing.is_empty() else "Waiting for deck contact")
	while not _bearing.is_empty() and _bearing.front().step <= _last - WINDOW:
		_bearing.pop_front()
	_bearing.append({"step":_last, "x":pos.x, "peer_x":peer.x})
	var start := _bearing[0]
	var ticks := _last - int(start.step) + 1
	var coverage := float(_bearing.size()) / ticks
	var dx := pos.x - float(start.x)
	var peer_dx := peer.x - float(start.peer_x)
	var travel := _shared(dx, peer_dx)
	var steady := _bearing.size() >= CARRY_STEPS and coverage >= CARRY_COVERAGE
	var hint := "Carry #%d · %.1f/8 cells" % [target, travel]
	if _bearing.size() < CARRY_STEPS: hint = "Keep #%d aboard · %d/%d steps" % [target, _bearing.size(), CARRY_STEPS]
	elif coverage < CARRY_COVERAGE: hint = "Deck contact · %.0f%% of 85%%" % (coverage * 100.0)
	elif travel >= CARRY_DISTANCE and not inside: hint = "Bring both actors into the zone"
	return {"accepted":inside and steady and travel >= CARRY_DISTANCE, "hint":hint,
		"first_step":start.step, "window_steps":ticks, "bearing_steps":_bearing.size(),
		"coverage":coverage, "dx":dx, "peer_dx":peer_dx, "travel":travel, "upward":pair.upward}


func _pull(session: Node, id: int, target: int, pos: Vector2, peer: Vector2, inside: bool) -> Dictionary:
	var line: Dictionary = session.pixelboat_tow_state(id)
	# Tow forces run before integration. Only read the matching completed
	# turn and the named root fitting, never a released part of that hull.
	if line.get("state") != "attached" or line.target_instance != target or line.target_part != 0 \
			or session._boat_towing.last_tick != _last - 1:
		_tow.clear()
		return _wait("Attach a tow line to #%d" % target)
	var loaded: bool = line.load > 0.0 and Vector2(line.force).length_squared() > 0.000001
	if _tow.is_empty():
		if not loaded: return _wait("Z to take up slack")
		_tow = {"step":_last, "x":pos.x, "peer_x":peer.x, "peak":0.0, "loaded":0}
	# Slack between waves preserves the joined trip. Require real tension
	# at both ends so neither passive drift nor a one-tick tug suffices.
	if loaded:
		_tow.loaded += 1
		_tow.peak = maxf(_tow.peak, line.load)
	var dx := pos.x - float(_tow.x)
	var peer_dx := peer.x - float(_tow.peer_x)
	var travel := _shared(dx, peer_dx)
	var hint := "Tow #%d · %.1f/6 cells" % [target, travel]
	if not loaded: hint = "Z to take up slack · %.1f/6 cells" % travel
	elif travel >= TOW_DISTANCE and not inside: hint = "Bring both actors into the zone"
	return {"accepted":inside and loaded and _tow.loaded >= 2 and travel >= TOW_DISTANCE,
		"hint":hint, "first_step":_tow.step, "loaded_steps":_tow.loaded, "peak_load":_tow.peak,
		"load":line.load, "dx":dx, "peer_dx":peer_dx, "travel":travel}


func _lift(crane: Node, cargo: RigidBody2D, target: int, peer: Vector2, inside: bool) -> Dictionary:
	var pin := 0
	if crane is TrackedRig and is_instance_valid(crane._equipment):
		pin = crane._equipment.grapple_pin_for(cargo)
	if pin != _pin:
		_pin = pin
		_hook_y = peer.y
		_hook_step = _last
	if pin == 0: return _wait("M to hook #%d" % target)
	var raised := _hook_y - peer.y
	var hint := "K to lift #%d · %.1f/5 cells" % [target, maxf(0.0, raised)]
	if raised >= LIFT_HEIGHT and not inside: hint = "Move #%d into the zone" % target
	return {"accepted":inside and raised >= LIFT_HEIGHT, "hint":hint, "first_step":_hook_step,
		"pin_id":pin, "target_rid":cargo.get_rid().get_id(), "raised":raised}
