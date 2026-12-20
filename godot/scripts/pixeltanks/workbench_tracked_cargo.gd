extends RefCounted

# Exclusive worker, between ticks and after the current body mask was accepted.
# Only MechanicalTerrain owns parcels. The counts here fence session changes
# and attest each receipt, never reconstruct or release a second inventory.
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const MAX_OWNERS := 4
const SAMPLE_LIMIT := 1000000
const KEYS := ["slot","instance_id","body_index","bucket_id","assembly_generation"]

var _terrain: Terrain
var _session := 0
var _epoch := 0
var _serial := -1
var _last_rows: Array = []
var _last_result := {}
var _stock := {}
var _owners := {}
var _requests := {}
var _halt := ""


func has_cargo() -> bool:
	return not _stock.is_empty() or not _halt.is_empty()


func reset() -> bool:
	if has_cargo(): return false
	_terrain = null
	_session = 0
	_epoch = 0
	_serial = -1
	_last_rows = []
	_last_result = {}
	_owners.clear()
	_requests.clear()
	return true


static func pending(sample: Dictionary) -> bool:
	for row: Variant in sample.get("track_tools",[]):
		if not row is Dictionary or not row.get("requests") is Array or not row.requests.is_empty(): return true
	return false


static func _sample_id(sample: Dictionary) -> int:
	var states: Variant = sample.get("states")
	if not states is PackedFloat64Array or states.size() <= 10 or not is_finite(states[10]) \
			or states[10] != floorf(states[10]) or states[10] < 0 or states[10] >= SAMPLE_LIMIT: return -1
	return int(states[10])


static func _identity(row: Dictionary) -> Dictionary:
	var copy := {}
	for key: String in KEYS: copy[key] = row.get(key,-1)
	return copy


static func _reply(row: Dictionary, request: Dictionary, reason: String) -> Dictionary:
	var receipt := _identity(row)
	var local_id: int = request.request_id if request.get("request_id") is int else -1
	receipt.merge({"request_id":local_id,"equipment_request_id":local_id,
		"kind":request.get("kind",""),"ok":false,"accepted":false,"reason":reason,
		"moved":0,"collected":0,"released":0})
	return receipt


# A preflight refusal has made no native change. Acknowledge every
# emitted request so an immediate Pause/Play cannot orphan the tool.
static func refused_before_dispatch(sample: Dictionary, reason: String) -> Dictionary:
	var replies: Array[Dictionary] = []
	for row: Dictionary in sample.get("track_tools",[]):
		for request: Dictionary in row.requests:
			replies.append(_reply(row,request,reason))
	return {"session":sample.session,"epoch":sample.epoch,"sample":_sample_id(sample),
		"halt_required":false,"refusal":reason,"receipts":replies}


func _refuse(result: Dictionary, rows: Array, reason: String, halt: bool = false) -> Dictionary:
	result.refusal = reason
	if halt: _halt = reason
	result.halt_required = halt
	for index: int in mini(rows.size(),MAX_OWNERS):
		var row: Variant = rows[index]
		if row is Dictionary and row.get("requests") is Array and not row.requests.is_empty() \
				and row.requests[0] is Dictionary:
			result.receipts.append(_reply(row,row.requests[0],reason))
	return result


static func _member_matches(row: Dictionary, sample: Dictionary) -> bool:
	for key: String in KEYS:
		if not row.get(key) is int: return false
	if row.slot < 0 or row.slot >= MAX_OWNERS or row.bucket_id != row.slot+1 \
			or row.assembly_generation != sample.epoch or row.instance_id < 1 \
			or not row.get("requests") is Array or row.requests.size() > 1 \
			or not sample.get("bodies") is Array or row.body_index < 0 or row.body_index >= sample.bodies.size():
		return false
	var member: Variant = sample.bodies[row.body_index]
	if not member is Dictionary or member.get("id") != row.body_index+1 \
			or member.get("actor_slot") != row.slot or member.get("actor_instance_id") != row.instance_id \
			or member.get("generation") != row.assembly_generation or member.get("count") != 1 \
			or not member.get("first_proxy") is int or member.first_proxy < 1: return false
	var blade: bool = member.get("tracked_blade",false) == true
	var bucket: bool = member.get("tracked_bucket",false) == true
	if blade == bucket or member.get("part_index") != (1 if blade else 3): return false
	var first: int = (member.first_proxy-1)*CyberRigidBodyCoupling.GCR_INPUT_STRIDE
	var states: PackedFloat64Array = sample.states
	return first >= 0 and first+16 < states.size() and states[first] == member.first_proxy \
		and states[first+10] == states[10] and states[first+16] == sample.session


static func _request_matches(row: Dictionary, request: Variant, sample: Dictionary) -> bool:
	if not request is Dictionary or not request.get("request_id") is int or request.request_id < 1 \
			or request.request_id > 2147483647 or not request.get("bucket_id") is int or request.bucket_id != row.bucket_id \
			or not request.get("assembly_generation") is int or request.assembly_generation != row.assembly_generation \
			or not request.get("origin") is Vector2i or not request.get("direction") is Vector2i \
			or not request.get("radius") is int or request.radius < 1 or request.radius > 6 \
			or not request.get("max_cells") is int or request.max_cells < 1 or request.max_cells > 24: return false
	if sample.bodies[row.body_index].get("tracked_blade",false):
		return request.get("kind") == "push" and request.direction in [Vector2i(-1,-1),Vector2i(1,-1)]
	return request.get("kind") in ["collect","release"] and request.direction == Vector2i.RIGHT


static func _command(row: Dictionary, request: Dictionary, sample: Dictionary) -> Dictionary:
	# Gear sampled the control before the rigid step. Bind the actual cut or
	# deposit to the matching consumed implement rectangle after that step.
	var member: Dictionary = sample.bodies[row.body_index]
	var offset: int = (member.first_proxy-1)*CyberRigidBodyCoupling.GCR_INPUT_STRIDE
	var states: PackedFloat64Array = sample.states
	var pose := Transform2D(states[offset+3],Vector2(states[offset+1],states[offset+2]))
	var half := Vector2(states[offset+4],states[offset+5])*0.5
	var tip := Vector2(half.x-1.5,half.y+1.5)
	if request.kind == "push": tip = Vector2(request.direction.x*(half.x+1.0),half.y-2.0)
	return {"kind":request.kind,"origin":Vector2i((pose*tip).floor()),"direction":request.direction,
		"radius":request.radius,"max_cells":request.max_cells,"request_id":request.request_id,
		"assembly_generation":row.assembly_generation,"bucket_id":row.bucket_id}


func _open(world: Object, extent: Vector2i) -> String:
	if not is_instance_valid(world) or not world.has_method("prepare_workbench_tracked_terrain") \
			or not world.prepare_workbench_tracked_terrain(): return "tracked_terrain_unavailable"
	if _terrain != null:
		if _terrain.native_world != world or _terrain.extent != extent: return "tracked_world_changed"
		return ""
	var state: Dictionary = world.mechanical_cargo_state()
	if not state.get("ok",false) or not state.get("buckets") is Array: return "tracked_inventory_unavailable"
	for bucket: Dictionary in state.buckets:
		if bucket.get("remaining",-1) != 0: return "tracked_inventory_unclaimed"
	_terrain = Terrain.new()
	_terrain.configure(world,extent)
	for id: int in _owners:
		if not _terrain.admit_equipment_owner(id,_epoch): return "tracked_owner_not_admitted"
	return ""


func _execute(row: Dictionary, sample: Dictionary, extent: Vector2i) -> Dictionary:
	var command := _command(row,row.requests[0],sample)
	var receipt := _reply(row,command,"")
	receipt.origin = command.origin
	if not Rect2i(Vector2i.ZERO,extent).has_point(command.origin):
		receipt.reason = "implement_outside_canvas"
		return receipt
	var replies := _terrain.apply_requests([command])
	if replies.size() != 1:
		_halt = "missing_tracked_receipt"
		receipt.reason = _halt
		return receipt
	var native: Dictionary = replies.front()
	receipt.merge(native,true)
	receipt.native_request_id = native.get("request_id",0)
	receipt.request_id = command.request_id
	var before := int(_stock.get(row.bucket_id,0))
	var after: int = before + int(receipt.collected) - int(receipt.released)
	if not native.get("ok") is bool or native.get("equipment_request_id") != command.request_id \
			or native.get("assembly_generation") != _epoch or native.get("bucket_id",row.bucket_id) != row.bucket_id \
			or int(receipt.collected) + int(receipt.released) + int(receipt.moved) > command.max_cells \
			or (not receipt.ok and (after != before or receipt.moved != 0)) \
			or (receipt.ok and (after < 0 or after > 512 or receipt.get("remaining") != after \
				or not is_finite(float(receipt.get("carried_mass",NAN))) or (after > 0) != (receipt.carried_mass > 0.0))):
		_halt = "tracked_custody_mismatch"
	elif after == 0: _stock.erase(row.bucket_id)
	else: _stock[row.bucket_id] = after
	return receipt


func consume(world: Object, extent: Vector2i, sample: Dictionary, can_mutate: bool) -> Dictionary:
	var serial := _sample_id(sample)
	var result := {"session":sample.get("session",0),"epoch":sample.get("epoch",0),"sample":serial,
		"refusal":"","halt_required":false,"receipts":[]}
	if not sample.get("track_tools",[]) is Array: return _refuse(result,[],"invalid_tracked_roster",has_cargo())
	var rows: Array = sample.get("track_tools",[])
	if not _halt.is_empty(): return _refuse(result,rows,_halt,true)
	if rows.is_empty() and not has_cargo(): return result
	if rows.size() > MAX_OWNERS or serial < 0 or not result.session is int or result.session < 1 \
			or not result.epoch is int or result.epoch < 1 or result.epoch > 2147483647:
		return _refuse(result,rows,"invalid_tracked_sample",has_cargo())
	if result.session < _session or (result.session == _session and result.epoch != _epoch):
		return _refuse(result,rows,"retired_tracked_session")
	var changed: bool = result.session != _session
	if changed and has_cargo(): return _refuse(result,rows,"tracked_cargo_requires_deposit",true)
	# Preflight the entire batch before issuing any native command.
	var owners := {}
	for row: Variant in rows:
		if not row is Dictionary or not _member_matches(row,sample) or owners.has(row.bucket_id):
			return _refuse(result,rows,"invalid_tracked_owner",has_cargo())
		owners[row.bucket_id] = _identity(row)
		if not row.requests.is_empty() and not _request_matches(row,row.requests[0],sample):
			return _refuse(result,rows,"invalid_tracked_tool")
	if changed:
		reset()
		_session = result.session
		_epoch = result.epoch
		_owners = owners
	elif owners != _owners: return _refuse(result,rows,"tracked_owner_changed",has_cargo())
	if serial == _serial:
		if rows == _last_rows: return _last_result.duplicate(true)
		return _refuse(result,rows,"conflicting_tracked_sample")
	if _serial >= 0 and posmod(serial-_serial,SAMPLE_LIMIT) >= SAMPLE_LIMIT/2:
		return _refuse(result,rows,"stale_tracked_sample")
	for row: Dictionary in rows:
		if row.requests.is_empty(): continue
		var request: Dictionary = row.requests[0]
		var last: Dictionary = _requests.get(row.bucket_id,{})
		if not last.is_empty() and request.request_id <= last.request.request_id:
			if request == last.request: result.receipts.append(last.receipt.duplicate(true))
			else: result.receipts.append(_reply(row,request,"stale_equipment_request"))
			continue
		var reason := _halt
		if reason.is_empty() and not can_mutate: reason = "tracked_operation_paused"
		if reason.is_empty() and (extent.x > 8192 or extent.y > 2048): reason = "tracked_extent_unsupported"
		if reason.is_empty():
			reason = _open(world,extent)
			if not reason.is_empty() and (has_cargo() or reason != "tracked_terrain_unavailable"): _halt = reason
		var receipt := _execute(row,sample,extent) if reason.is_empty() else _reply(row,request,reason)
		_requests[row.bucket_id] = {"request":request.duplicate(),"receipt":receipt.duplicate(true)}
		result.receipts.append(receipt)
	result.halt_required = not _halt.is_empty()
	result.refusal = _halt
	_serial = serial
	_last_rows = rows.duplicate(true)
	_last_result = result.duplicate(true)
	return result
