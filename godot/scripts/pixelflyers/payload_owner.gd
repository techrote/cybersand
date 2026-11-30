extends RefCounted

# Worker-only compartment owner. Main publishes copied intents with the same
# session/epoch/pose sample as native body occupancy, and consumes copied receipts.
# RefCounted payload instances never cross the worker ownership boundary.
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const MAX_ACTORS := 64
const MAX_PER_ACTOR := 8
const MAX_PER_SAMPLE := 64
const SAMPLE_SERIAL_LIMIT := 1000000
const MAX_DEBRIS_HISTORY := 8192
var _session := 0
var _epoch := 0
var _actors := {}
var _last_samples := {}
var _latest := {}
var _debris_ids := {}
var _debris_accepted := {}
var _debris_refused := {}

func reset() -> void:
	_session = 0
	_epoch = 0
	_actors.clear()
	_last_samples.clear()
	_latest.clear()
	_debris_ids.clear()
	_debris_accepted.clear()
	_debris_refused.clear()

static func _serial(sample: Dictionary) -> int:
	var states: Variant = sample.get("states")
	if not states is PackedFloat64Array or states.size()<=10: return -1
	if not is_finite(states[10]) or floorf(states[10])!=states[10]: return -1
	return int(states[10])

func _fresh(id: int, serial: int) -> bool:
	if not _last_samples.has(id): return true
	var delta := posmod(serial-int(_last_samples[id]),SAMPLE_SERIAL_LIMIT)
	return delta>0 and delta<SAMPLE_SERIAL_LIMIT/2

# Read-only check used by the existing interstitial native-response path.
# A real pending transfer must receive a normal native turn and publication.
func pending(sample: Dictionary) -> bool:
	var entries: Variant = sample.get("pixelflyers",[])
	if not entries is Array: return true
	var serial := _serial(sample)
	if serial < 0: return not entries.is_empty()
	for entry: Variant in entries:
		if not entry is Dictionary: return true
		var id := int(entry.get("instance_id",-1))
		if not _actors.has(id) or not entry.get("debris",[]).is_empty() or (not str(entry.get("operation","")).is_empty() and _fresh(id,serial)):
			return true
	return false

func consume(world: Object, extent: Vector2i, sample: Dictionary, allow_operations: bool) -> Dictionary:
	var entries: Variant = sample.get("pixelflyers",[])
	if not entries is Array or entries.size()>MAX_ACTORS: return _refused("entry_capacity")
	if entries.is_empty(): return receipt()
	var session := int(sample.get("session",0))
	var epoch := int(sample.get("epoch",0))
	var serial := _serial(sample)
	if session<=0 or epoch<=0 or serial<0 or serial>=SAMPLE_SERIAL_LIMIT: return _refused("identity")
	if _session!=0 and (session<_session or (session==_session and epoch!=_epoch)): return _refused("retired_session")
	var membership := {}
	for body: Dictionary in sample.get("bodies",[]):
		membership[int(body.get("actor_instance_id",body.get("instance_id",-1)))] = true
	var seen := {}
	# Validate complete envelope before any compartment is created or transferred.
	for entry: Variant in entries:
		if not entry is Dictionary or not Payload._integer(entry.get("instance_id"),1,9007199254740991) \
				or not Payload._integer(entry.get("generation"),epoch,epoch): return _refused("actor_identity")
		var id := int(entry.instance_id)
		if seen.has(id) or not membership.has(id): return _refused("actor_membership")
		seen[id] = true
		if not entry.get("payload") is Dictionary: return _refused("payload_config")
		var debris: Variant = entry.get("debris",[])
		if not debris is Array or debris.size()>MAX_PER_ACTOR: return _refused("debris_capacity")
		for parcel: Variant in debris:
			if not parcel is Dictionary or not Payload._integer(parcel.get("serial"),1,9007199254740991) \
				or not Payload._integer(parcel.get("material"),1,255) or not parcel.get("point") is Vector2 \
				or not Vector2(parcel.point).is_finite(): return _refused("debris_value")
		var operation: Variant = entry.get("operation","")
		if not operation is String or not operation in ["","release","collect","provision"]: return _refused("operation")
		if not Payload._integer(entry.get("count",1),1,MAX_PER_ACTOR): return _refused("rate")
		if operation in ["release","collect"] and (not entry.get("outlet") is Vector2 or not Vector2(entry.outlet).is_finite()):
			return _refused("outlet")
	if session!=_session:
		# New physical graph: retained-world reconstruction must supply snapshots
		# instead of initial configurations. No stale worker owner survives it.
		reset()
		_session = session
		_epoch = epoch
	var remaining := MAX_PER_SAMPLE
	_debris_accepted.clear()
	_debris_refused.clear()
	var outcomes := []
	var halt := false
	for entry: Dictionary in entries:
		var id := int(entry.instance_id)
		if not _actors.has(id):
			var inventory = Payload.new()
			var error: String = inventory.restore(entry.payload) if entry.payload.has("supplied") else inventory.configure(entry.payload)
			if not error.is_empty():
				outcomes.append({"instance_id":id,"refusal":"configuration: "+error})
				continue
			_actors[id] = inventory
		var inventory: RefCounted = _actors[id]
		var debris_result := _transfer_debris(world,extent,id,entry.get("debris",[]),remaining,_fresh(id,serial))
		remaining -= int(debris_result.attempted)
		_debris_accepted[id] = debris_result.accepted
		_debris_refused[id] = debris_result.refused
		if debris_result.halt_required:
			halt = true
			outcomes.append({"instance_id":id,"refusal":"native_debris_failure"})
			break
		var operation: String = entry.get("operation","")
		if not _fresh(id,serial):
			outcomes.append({"instance_id":id,"refusal":"duplicate_or_stale_sample"})
			continue
		_last_samples[id] = serial
		if not allow_operations or operation.is_empty():
			outcomes.append({"instance_id":id,"refusal":"paused_or_cancelled" if not operation.is_empty() else ""})
			continue
		var count := mini(int(entry.get("count",1)),remaining)
		if count==0:
			outcomes.append({"instance_id":id,"refusal":"sample_budget"})
			continue
		var transfer := {}
		match operation:
			"release": transfer = inventory.dispense(world,extent,entry.outlet,count)
			"collect":
				var cells := []
				var centre := Vector2i(Vector2(entry.outlet).floor())
				for index: int in count:
					var offset := int((index+1)/2) * (-1 if index%2==1 else 1)
					cells.append(centre+Vector2i(offset,0))
				transfer = inventory.collect_cells(world,extent,cells)
			"provision": transfer = inventory.provision(count)
		remaining -= count
		transfer["instance_id"] = id
		outcomes.append(transfer)
		halt = halt or bool(transfer.get("halt_required",false))
		if halt: break
	_latest = {"session":_session,"epoch":_epoch,"sample":serial,"outcomes":outcomes,
		"halt_required":halt,"refusal":"native_transfer_failure" if halt else ""}
	return receipt()

func _refused(reason: String) -> Dictionary:
	_latest = {"session":_session,"epoch":_epoch,"sample":-1,"outcomes":[],"halt_required":false,"refusal":reason}
	return receipt()

func receipt() -> Dictionary:
	var result := _latest.duplicate(true)
	result["session"] = _session
	result["epoch"] = _epoch
	result["actors"] = []
	for id: int in _actors:
		var inventory: RefCounted = _actors[id]
		result.actors.append({"instance_id":id,"generation":_epoch,"telemetry":inventory.telemetry(),
			"state":inventory.snapshot(),"receipt":inventory.last_receipt.duplicate(true),
			"debris_accepted":_debris_accepted.get(id,PackedInt64Array()).duplicate(),
			"debris_refused":_debris_refused.get(id,[]).duplicate(true)})
	return result

# Immutable material parcels are settlement, not a held action: a paused owner
# may finish them before graph reconstruction/save. Main must acknowledge these
# serials in the native structure outbox before permitting a replacement session.
func _transfer_debris(world: Object, extent: Vector2i, id: int, parcels: Array, budget: int, allow_new: bool) -> Dictionary:
	var result := {"accepted":PackedInt64Array(),"attempted":0,"refused":[],"halt_required":false}
	if parcels.is_empty(): return result
	if world==null or not world.has_method(&"has_failed") or world.has_failed():
		result.halt_required = true
		return result
	var accepted_ids: Dictionary = _debris_ids.get(id,{})
	for parcel: Dictionary in parcels:
		var serial := int(parcel.serial)
		var material := int(parcel.material)
		if accepted_ids.has(serial):
			if int(accepted_ids[serial])!=material:
				result.refused.append({"serial":serial,"reason":"parcel_identity"})
			elif not result.accepted.has(serial):
				result.accepted.append(serial)
			continue
		if not allow_new:
			result.refused.append({"serial":serial,"reason":"duplicate_or_stale_sample"})
			continue
		if int(result.attempted)>=budget:
			result.refused.append({"serial":serial,"reason":"sample_budget"})
			continue
		if accepted_ids.size()>=MAX_DEBRIS_HISTORY:
			result.refused.append({"serial":serial,"reason":"acknowledgement_capacity"})
			continue
		result.attempted += 1
		var cell := Vector2i(Vector2(parcel.point).floor())
		if not Rect2i(Vector2i.ZERO,extent).has_point(cell):
			result.refused.append({"serial":serial,"reason":"bounds"})
			continue
		if int(world.rigid_body_id_at(cell.x,cell.y))!=0 or int(world.material_at(cell.x,cell.y))!=0:
			result.refused.append({"serial":serial,"reason":"occupied"})
			continue
		world.emit_disc(cell.x,cell.y,0,material)
		if world.has_failed():
			result.halt_required = true
			break
		if int(world.material_at(cell.x,cell.y))!=material:
			result.refused.append({"serial":serial,"reason":"write_refused"})
			continue
		accepted_ids[serial] = material
		result.accepted.append(serial)
	_debris_ids[id] = accepted_ids
	return result
