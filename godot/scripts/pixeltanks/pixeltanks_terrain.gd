class_name CyberPixelTanksTerrain
extends RefCounted

# Exclusive native World adapter. A future worker host may carry the same
# request/receipt values; this class never owns a second material plane.
const MAX_HISTORY := 240
var native_world: Variant
var extent := Vector2i.ZERO
var _sequence := 0
var _history: Array[Dictionary] = []
var _totals := {"moved":0,"collected":0,"released":0,"blocked":0,"unsupported":0}
var _rut_phase := 0
var _terramechanics_receipt: Dictionary = {}
var _track_relocated: int = 0
# One monotonic local sequence per admitted custody owner generation. Reusing an
# empty slot cannot authorize an old owner's delayed material request.
var _equipment_sequences: Dictionary = {}
var _equipment_generations: Dictionary = {}
var _equipment_active: Dictionary = {}

func configure(world: Object, world_extent: Vector2i) -> void:
	native_world = world
	extent = world_extent
	_history.clear()
	_totals = {"moved":0,"collected":0,"released":0,"blocked":0,"unsupported":0}
	_rut_phase = 0
	_terramechanics_receipt.clear()
	_track_relocated = 0
	_equipment_sequences.clear()
	_equipment_generations.clear()
	_equipment_active.clear()
	_sequence = 0
	if is_instance_valid(native_world) and native_world.has_method("mechanical_cargo_state"):
		var state: Dictionary = native_world.mechanical_cargo_state()
		_sequence = int(state.get("last_request_id",0))

func admit_equipment_owner(bucket: int, generation: int) -> bool:
	if bucket<1 or bucket>4 or generation<1 or generation>2147483647: return false
	var previous: int = int(_equipment_generations.get(bucket,0))
	if bool(_equipment_active.get(bucket,false)): return previous==generation
	if generation<=previous: return false
	_equipment_generations[bucket] = generation
	_equipment_active[bucket] = true
	_equipment_sequences[bucket] = 0
	return true

func equipment_owner_is_current(bucket: int, generation: int) -> bool:
	return bool(_equipment_active.get(bucket,false)) and int(_equipment_generations.get(bucket,0))==generation

func withdraw_equipment_owner(bucket: int, generation: int) -> bool:
	if not equipment_owner_is_current(bucket,generation): return false
	_equipment_active[bucket] = false
	return true

func probe(from: Vector2, to: Vector2) -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_terrain_probe"):
		return {"hit":false,"support":0.0,"reason":"native_mechanical_api_unavailable"}
	return native_world.mechanical_terrain_probe(from,to)

func command(request: Dictionary) -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_terrain_command"):
		return {"ok":false,"reason":"native_mechanical_api_unavailable"}
	var candidate := request.duplicate(true)
	_sequence += 1
	candidate["request_id"] = _sequence
	var receipt: Dictionary = native_world.mechanical_terrain_command(candidate)
	for key: String in _totals:
		_totals[key] = int(_totals[key])+int(receipt.get(key,0))
	_history.append(receipt.duplicate(true))
	if _history.size() > MAX_HISTORY: _history.pop_front()
	return receipt

func apply_requests(requests: Array) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	# A caller cannot convert an unbounded queue into one native-frame workload.
	for index: int in range(mini(requests.size(),8)):
		if requests[index] is Dictionary:
			var request: Dictionary = requests[index]
			# The native command uses a global sequence shared with track ruts.
			# Check the equipment-local identity before allocating that sequence;
			# rejecting a duplicate receipt after mutation is too late.
			if request.has("request_id"):
				var local_id: Variant = request["request_id"]
				var bucket: Variant = request.get("bucket_id",0)
				var generation: Variant = request.get("assembly_generation",1)
				var reason := ""
				if not local_id is int or int(local_id) <= 0 or not bucket is int or int(bucket) < 0 or int(bucket) >= 8 \
					or not generation is int or int(generation)<1 or int(generation)>2147483647:
					reason = "invalid_equipment_identity"
				elif _equipment_generations.has(int(bucket)) and not equipment_owner_is_current(int(bucket),int(generation)):
					reason = "stale_equipment_generation"
				elif not _equipment_generations.has(int(bucket)) and (not _equipment_generations.is_empty() or int(generation)!=1):
					reason = "unadmitted_equipment_generation"
				elif int(local_id) <= int(_equipment_sequences.get(int(bucket),0)):
					reason = "stale_equipment_request"
				if not reason.is_empty():
					receipts.append({"ok":false,"reason":reason,"equipment_request_id":local_id,
						"bucket_id":bucket,"assembly_generation":generation,"moved":0,"collected":0,"released":0})
					continue
				_equipment_sequences[int(bucket)] = int(local_id)
			var receipt := command(request)
			if request.has("request_id"):
				receipt["equipment_request_id"] = request["request_id"]
				receipt["assembly_generation"] = request.get("assembly_generation",1)
			receipts.append(receipt)
	return receipts

func push(origin: Vector2i, direction: Vector2i, radius: int = 4, maximum: int = 16) -> Dictionary:
	return command({"kind":"push","origin":origin,"direction":direction,
		"radius":clampi(radius,0,12),"max_cells":clampi(maximum,1,64),"reach":8})

func collect(origin: Vector2i, bucket_id: int = 0, radius: int = 4, maximum: int = 16) -> Dictionary:
	return command({"kind":"collect","origin":origin,"bucket_id":bucket_id,
		"radius":clampi(radius,0,12),"max_cells":clampi(maximum,1,64)})

func release(origin: Vector2i, bucket_id: int = 0, radius: int = 4, maximum: int = 16) -> Dictionary:
	return command({"kind":"release","origin":origin,"bucket_id":bucket_id,
		"radius":clampi(radius,0,12),"max_cells":clampi(maximum,1,64)})

func apply_track_contacts(contacts: Array, drive: float, effective_weight: float = 1.0) -> Array[Dictionary]:
	# Six native steps per deformation opportunity. This is a declared bounded
	# bulk-displacement model, not calibrated soil pressure or compaction.
	_rut_phase = (_rut_phase+1)%6
	var receipts: Array[Dictionary] = []
	if _rut_phase != 0 or absf(drive) < 0.08: return receipts
	for entry: Variant in contacts:
		if not entry is Dictionary: continue
		var contact: Dictionary = entry
		if not bool(contact.get("displaceable",false)): continue
		var load := float(contact.get("normal_load",contact.get("load",0.0)))
		var slip := absf(float(contact.get("slip",contact.get("slip_ratio",0.0))))
		if load <= 0.0 or slip < 0.15: continue
		var point: Vector2 = contact.get("position",contact.get("point",Vector2.ZERO))
		var origin := Vector2i(floori(point.x),floori(point.y)+1)
		if origin.x < 0 or origin.y < 0 or origin.x >= extent.x or origin.y >= extent.y: continue
		var count := clampi(ceili(slip*clampf(effective_weight,0.1,3.0)),1,3)
		receipts.append(push(origin,Vector2i(-1 if drive>0 else 1,-1),2,count))
		if receipts.size() >= 4: break
	return receipts

# A finite pressure pad can overhang the bounded World while its real support
# witness remains inside. Use its smaller centered in-World pressure footprint;
# never move the witness, synthesize terrain or suppress a native refusal for an
# outside primary contact. Rigid reactions and native capacity limits are intact.
func _bounded_pressure_footprint(row: Dictionary) -> Vector2:
	var footprint: Vector2 = row.footprint
	if not bool(row.get("native_support",false)): return footprint
	var point: Vector2 = row.position
	var projected: float = absf(Vector2(row.tangent).x)
	if not point.is_finite() or projected < 0.25 or point.x < 0.0 or point.x >= extent.x: return footprint
	var inside_width: int = floori(2.0 * minf(point.x,float(extent.x)-point.x))
	if inside_width >= 1 and ceili(footprint.x * projected) > inside_width:
		# Native projection rounds the horizontal extent up to a whole cell.
		footprint.x = minf(footprint.x,(float(inside_width)-0.0001)/projected)
	return footprint

# The packed value seam preserves signed belt and relative speed. Native
# projection admits paired stations and owns the soil/history transaction.
func apply_raycast_contacts(rows: Array[Dictionary], expected_tick: int, tools_idle: bool) -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_terramechanics_step"):
		return {"ok":false,"reason":"native_terramechanics_api_unavailable"}
	if rows.size() < 4 or rows.size() > 12 or rows.size() % 2 != 0:
		return {"ok":false,"reason":"incomplete_raycast_station_rows"}
	var values := PackedFloat64Array()
	var unloaded: bool = tools_idle
	for row: Dictionary in rows:
		var native_support: bool = bool(row.get("native_support",false))
		# A geometric contact, including a hull-bearing-suppressed witness,
		# cannot prove that the soil is unloaded.
		if bool(row.get("geometric_contact",false)): unloaded = false
		var soil: bool = native_support
		var point: Vector2 = row.position
		var tangent: Vector2 = row.tangent
		var footprint: Vector2 = _bounded_pressure_footprint(row)
		var load: float = float(row.normal_load)
		var loaded: bool = bool(row.contact) and load >= 0.0625
		values.append_array(PackedFloat64Array([float(row.station),
			0.0 if str(row.track_side) == "left" else 1.0,
			1.0 if loaded else 0.0,1.0 if soil else 0.0,
			1.0 if bool(row.dynamic_support) else 0.0,
			point.x,point.y,clampf(tangent.x,-1.0,1.0),footprint.x,footprint.y,
			load,float(row.relative_speed),float(row.belt_speed)]))
	_terramechanics_receipt = native_world.mechanical_terramechanics_step(values,expected_tick,unloaded)
	if bool(_terramechanics_receipt.get("ok",false)):
		_track_relocated += int(_terramechanics_receipt.get("removed_cells",0))
	return _terramechanics_receipt.duplicate(true)

# One bounded transaction for every retained assembly, independent of selection.
func apply_raycast_fleet(members: Array[Dictionary], expected_tick: int, tools_idle: bool) -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_terramechanics_fleet_step"):
		return {"ok":false,"reason":"native_terrain_fleet_api_unavailable"}
	if members.is_empty() or members.size()>4:
		return {"ok":false,"reason":"terrain_fleet_capacity"}
	var values := PackedFloat64Array()
	var recovery_safe: bool = tools_idle
	for member: Dictionary in members:
		var rows: Array = member.get("rows",[])
		if rows.size()<4 or rows.size()>12 or rows.size()%2!=0:
			return {"ok":false,"reason":"incomplete_raycast_station_rows"}
		for row: Dictionary in rows:
			# Native tuple classification owns bearing/history admission. Cargo
			# eligibility is not a soil gate: rock/Ice stay rigid; admitted hard
			# snow/clay retain their qualified native response and dirty updates.
			var soil: bool = bool(row.get("native_support",false))
			var point: Vector2 = row.position
			var tangent: Vector2 = row.tangent
			var footprint: Vector2 = _bounded_pressure_footprint(row)
			var load: float = float(row.normal_load)
			var loaded: bool = bool(row.contact) and load>=0.0625
			# Suppressed hull-bearing rays cannot prove unloaded ground.
			if bool(row.get("geometric_contact",false)) and soil and not loaded:
				recovery_safe = false
			values.append_array(PackedFloat64Array([float(member.id),float(member.get("generation",1)),
				float(row.station),0.0 if str(row.track_side)=="left" else 1.0,
				1.0 if loaded else 0.0,1.0 if soil else 0.0,1.0 if bool(row.dynamic_support) else 0.0,
				point.x,point.y,clampf(tangent.x,-1.0,1.0),footprint.x,footprint.y,
				load,float(row.relative_speed),float(row.belt_speed)]))
	_terramechanics_receipt = native_world.mechanical_terramechanics_fleet_step(values,expected_tick,recovery_safe)
	if bool(_terramechanics_receipt.get("ok",false)):
		_track_relocated += int(_terramechanics_receipt.get("removed_cells",0))
	return _terramechanics_receipt.duplicate(true)

func crop(origin: Vector2i, size: Vector2i) -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_terrain_snapshot"):
		return {"ok":false}
	return native_world.mechanical_terrain_snapshot(origin,size)

func cargo_state() -> Dictionary:
	if not is_instance_valid(native_world) or not native_world.has_method("mechanical_cargo_state"):
		return {"ok":false}
	return native_world.mechanical_cargo_state()

func telemetry() -> Dictionary:
	return {"totals":_totals.duplicate(),"last_request_id":_sequence,
		"history_count":_history.size(),"cargo":cargo_state(),
		"pressure_semantics":"simulation approximation; no SI pressure calibration",
		"terramechanics":_terramechanics_receipt.duplicate(true),"track_relocated":_track_relocated,
		"compaction":"bounded native model; incomplete metrics explicit" if not _terramechanics_receipt.is_empty() else "legacy bulk displacement; compaction not implemented"}

func history() -> Array[Dictionary]:
	return _history.duplicate(true)
