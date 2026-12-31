extends "res://scripts/industry_machine_layout.gd"

# Runs under the accepted physical-use owner. No scene references or direct
# physics state. All ports read the live, body-composed native canvas.
const REACH := 18.0
const MAX_WRITES := 192
const MAX_READS := 8192
const ACTIONS := ["machine_use","machine_place","machine_recover","machine_repair","machine_load","machine_unload"]
var _units := {}
var _consumers := {}
var _reserved := {}
var _extent := Vector2i.ZERO
var _next_id := 1
var _tick := 0
var _reads := 0
var _writes := 0
var _water := 0
var _absorption := false
var _held := false
var _mask_owners := {}
var _solids := PackedInt32Array()
var _last := {}


func configure(config: Dictionary, extent: Vector2i) -> String:
	var plan := fresh() if config.is_empty() else config
	var error := problem(plan,extent)
	if not error.is_empty(): return error
	_extent = extent
	_units.clear()
	_consumers.clear()
	_mask_owners.clear()
	_last = {}
	_tick = 0
	_reads = 0
	_writes = 0
	_held = false
	_water = 0
	_next_id = int(plan.next_id)
	for row: Dictionary in canonical(plan).units:
		_units[row.id] = _create(row)
		for source: int in row.links:
			if not _consumers.has(source): _consumers[source] = []
			_consumers[source].append(row.id)
	_reserve_frames()
	return ""


func _reserve_frames() -> void:
	# All interlocks sample before work. An earlier automatic intake must
	# not cut another unit's registered plate or support under that sample.
	# Only configuration and a successful pack or placement change addresses.
	_reserved.clear()
	for u: Dictionary in _units.values():
		if u.packed_by>=0: continue
		_reserved[point(u.cell)+Vector2i(0,2)] = "protected_support"
		for y: int in range(u.box.position.y,u.box.end.y):
			for x: int in range(u.box.position.x,u.box.end.x):
				_reserved[Vector2i(x,y)] = "protected_frame"


func _create(row: Dictionary) -> Dictionary:
	var recipe := Catalog.entry(row.kind)
	var scale := 4 if row.mode == "extended" else 1
	var limited: bool = row.mode != "persistent"
	var stock := int(recipe.get("stock",16))*scale if limited else -1
	var life := int(float(recipe.get("lifetime",45.0))*60.0)*scale if limited else -1
	var u := row.duplicate(true)
	u.merge({"generation":1,"state":"ready","stock":stock,"remaining":life,"cycles":0,"due":0,
		"signal":false,"active":false,"packed_by":-1,"built":bool(row.existing),"damage":0,"completed":-1,
		"catalysts":recipe.get("catalyst_any",[]) if row.catalyst==-1 else ([] if row.catalyst==0 else [row.catalyst])})
	_locate(u,point(row.cell))
	return u


func _locate(u: Dictionary, cell: Vector2i) -> void:
	u.cell = [cell.x,cell.y]
	u.box = box(u)
	u.feed = _ports(u,false)
	u.send = _ports(u,true)


func _inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < _extent.x and p.y < _extent.y


func _at(world: Object, p: Vector2i) -> int:
	if _reads+2 > MAX_READS or not _inside(p): return -1
	_reads += 2
	if world.rigid_body_id_at(p.x,p.y) != 0: return -1
	return int(world.material_at(p.x,p.y))


func _whole_cell(world: Object, p: Vector2i, material: int) -> bool:
	if material != WATER and not Bins.FRESH_A.has(material) and not (_absorption and material in [2,14,26]): return true
	if _reads >= MAX_READS: return false
	_reads += 1
	var info: Dictionary = world.inspect_pressure_cell(p)
	# Share the held head's guard on nutrient charges and severed stems.
	if Bins.FRESH_A.has(material): return info.get("state_a",-1) == Bins.FRESH_A[material]
	# Wet Sand, Dust and Gunpowder have an active absorption state. A
	# fresh external material edit would silently dry the transported cell.
	if material != WATER: return (int(info.get("state_a",0)) & 255) == 0
	return _water > 0 and int(info.get("state_a",0))+int(info.get("overfill",0)) == _water


func _feed_error(world: Object, p: Vector2i, material: int) -> String:
	if _reserved.has(p): return _reserved[p]
	if _whole_cell(world,p,material): return ""
	if _reads>=MAX_READS: return "budget"
	if Bins.FRESH_A.has(material): return "used_living_cell"
	return "partial_water" if material==WATER else "damp_powder"


func _supported(world: Object, center: Vector2i) -> bool:
	var m := _at(world,center+Vector2i(0,2))
	return m == 1 or m == 58 or m in _solids


func _integrity(world: Object, u: Dictionary) -> String:
	if u.packed_by >= 0: return "packed"
	if _reads + 2*(u.box.get_area()+1) > MAX_READS: return "budget"
	var p := point(u.cell)
	if not _supported(world,p): return "unsupported"
	if not u.built:
		var changes := _frame_changes(world,u,0,FRAME)
		if changes.size() != u.box.get_area(): return "occupied"
		if not _commit(world,changes): return "budget" if not _held else "held"
		u.built = true
	u.damage = 0
	for y: int in range(u.box.position.y,u.box.end.y):
		for x: int in range(u.box.position.x,u.box.end.x):
			# An actor overlapping a frame can block its ports but cannot
			# count as damage. The stored layer owns this material witness.
			_reads += 1
			if world.stored_material_at(x,y) != FRAME: u.damage += 1
	return "damaged" if u.damage > 0 else ""


func _frame_changes(world: Object, u: Dictionary, before: int, after: int) -> Array:
	var changes := []
	for y: int in range(u.box.position.y,u.box.end.y):
		for x: int in range(u.box.position.x,u.box.end.x):
			var p := Vector2i(x,y)
			if _at(world,p) == before: changes.append([p,before,after])
	return changes


func _write(world: Object, p: Vector2i, next: int) -> bool:
	_writes += 1
	world.emit_disc(p.x,p.y,0,next)
	return not world.has_failed() and _at(world,p) == next


func _commit(world: Object, changes: Array) -> bool:
	# One exclusive boundary. Reserve a full compensation pass. Products
	# precede feeds, so a blocked product cannot consume even the first item.
	if changes.is_empty() or _held or world.has_failed() or _writes+2*changes.size()>MAX_WRITES or _reads+7*changes.size()>MAX_READS:
		return false
	for change: Array in changes:
		if _at(world,change[0]) != change[1] or not _whole_cell(world,change[0],change[1]): return false
	for i: int in changes.size():
		var change: Array = changes[i]
		if _write(world,change[0],change[2]): continue
		if world.has_failed():
			_held = true
			return false
		for prior: int in range(i-1,-1,-1):
			if world.has_failed() or not _write(world,changes[prior][0],changes[prior][1]):
				_held = true
				break
		return false
	return true


func _catalyst(world: Object, center: Vector2i, ids: Array) -> bool:
	if ids.is_empty(): return true
	for y: int in range(center.y-3,center.y+4):
		for x: int in range(center.x-3,center.x+4):
			if _at(world,Vector2i(x,y)) in ids: return true
	return false


func _sensor(world: Object, u: Dictionary, actors: Array) -> bool:
	var at: Vector2i = u.feed[0]
	match u.sensor:
		"near":
			for actor: Dictionary in actors:
				var position: Vector2 = actor.get("owner_origin",actor.position)
				if position.distance_squared_to(Vector2(at)) <= REACH*REACH: return true
			return false
		"lamp":
			if _at(world,at)!=LAMP or _reads >= MAX_READS: return false
			_reads += 1
			return int(world.inspect_pressure_cell(at).get("state_a",0)) >= 48
	return _at(world,at) == u.material


func _disconnect(signals: Dictionary, missing: Array[int]) -> void:
	# A physically missing device is not a low electrical level. Propagate
	# loss even through cascaded inverters, visiting each affected unit once.
	while not missing.is_empty():
		var id: int = missing.pop_back()
		if not _consumers.has(id): continue
		for next: int in _consumers[id]:
			if not signals.erase(next): continue
			var u: Dictionary = _units[next]
			u.state = "disconnected"
			u.active = false
			u.signal = false
			missing.append(next)


func _interlock(u: Dictionary, signals: Dictionary) -> String:
	if u.links.is_empty(): return ""
	var count := 0
	for id: int in u.links:
		if not signals.has(id): return "disconnected"
		count += int(signals[id])
	match u.when:
		"any": return "" if count > 0 else "interlocked"
		"none": return "" if count == 0 else "interlocked"
	return "" if count == u.links.size() else "interlocked"


func _device(drive: String, devices: Dictionary) -> Dictionary:
	if devices.is_empty(): return {}
	if drive.begins_with("valve:"):
		var index := int(drive.get_slice(":",1))
		return devices.valves[index] if index < devices.valves.size() else {}
	return devices[drive] if devices[drive].installed else {}


func _drive(world: Object, u: Dictionary, liquid, device: Dictionary) -> void:
	if device.is_empty(): return
	var desired := bool(u.signal)
	if device.get("open",device.get("on",false)) == desired: return
	var request := {"serial":liquid.serial,"command":u.drive,"open":desired,"on":desired}
	if u.drive.begins_with("valve:"):
		request.command = "valve"
		request.index = int(str(u.drive).get_slice(":",1))
	liquid.command(world,request,_extent)


func _process_recipe(world: Object, u: Dictionary) -> String:
	var pulse: bool = u.kind == "firewarden"
	if pulse and not _catalyst(world,point(u.cell),[6]): return "no_fire"
	if pulse and u.mode == "persistent" and u.stored <= 0: return "empty"
	if not _catalyst(world,point(u.cell),u.catalysts): return "no_catalyst"
	var changes := []
	for i: int in u.outputs.size():
		if _at(world,u.send[i])!=0: return "blocked_output"
		changes.append([u.send[i],0,u.outputs[i]])
	for i: int in u.inputs.size():
		if _at(world,u.feed[i])!=u.inputs[i]: return "missing_feed"
		var reason := _feed_error(world,u.feed[i],u.inputs[i])
		if not reason.is_empty(): return reason
		changes.append([u.feed[i],u.inputs[i],0])
	if not _commit(world,changes): return "write_refused"
	if pulse and u.mode == "persistent": u.stored -= 1
	return "processed"


func _transfer(world: Object, u: Dictionary) -> String:
	var inlet: Vector2i = u.feed[0]
	var outlet: Vector2i = u.send[0]
	var offer := _at(world,inlet)
	if u.kind == "hopper":
		if u.flow != "in" and u.stored > 0:
			if _at(world,outlet)!=0: return "blocked_output"
			if not _commit(world,[[outlet,0,u.material]]): return "write_refused"
			u.stored -= 1
			return "dispensed"
		if u.flow == "out": return "empty"
		if u.stored >= u.capacity: return "full"
		if offer != u.material: return "missing_feed"
		var reason := _feed_error(world,inlet,offer)
		if not reason.is_empty(): return reason
		if not _commit(world,[[inlet,offer,0]]): return "write_refused"
		u.stored += 1
		return "stored"
	if u.kind == "conveyor":
		# Move the leading contiguous packet one cell. Never reach through
		# an obstruction or overlap the next line's inlet.
		var step := Vector2i(signi(inlet.x-outlet.x),0)
		var end := outlet
		var blocked := false
		for i: int in 9:
			var prior := end+step
			var material := _at(world,prior)
			if material == u.material:
				blocked = true
				if _at(world,end)==0:
					var reason := _feed_error(world,prior,material)
					if not reason.is_empty(): return reason
					var first := prior
					for j: int in range(i+1,9):
						if _at(world,first+step) != material or not _feed_error(world,first+step,material).is_empty(): break
						first += step
					return "transferred" if _commit(world,[[end,0,material],[first,material,0]]) else "write_refused"
			end = prior
		return "blocked_output" if blocked else "missing_feed"
	if offer != u.material: return "missing_feed"
	if _at(world,outlet)!=0: return "blocked_output"
	var refusal := _feed_error(world,inlet,offer)
	if not refusal.is_empty(): return refusal
	return "transferred" if _commit(world,[[outlet,0,offer],[inlet,offer,0]]) else "write_refused"


func _work(world: Object, u: Dictionary) -> void:
	if _tick < u.due: return
	u.due = _tick+u.period
	u.state = _transfer(world,u) if u.kind in ["hopper","conveyor","transfer"] else _process_recipe(world,u)
	u.signal = u.state in ["stored","dispensed","transferred","processed"]
	if u.signal:
		u.cycles += 1
		u.completed = _tick
		if u.stock > 0: u.stock -= 1
		_last = {"id":u.id,"generation":u.generation,"kind":u.kind,"cycles":u.cycles,"state":u.state,"step":_tick}


func advance(dt: float, world: Object, stock, frame: Dictionary, liquid = null) -> void:
	if not is_finite(dt) or dt <= 0 or world == null or world.has_failed() or frame.get("suspended",false) or _held: return
	_tick += 1
	_reads = 0
	_writes = 0
	_mask_owners.clear()
	if _solids.is_empty(): _solids = CyberNativeCellWorld.structural_materials()
	_absorption = world.get_sand_wetting_enabled()
	if _water <= 0: _water = int(stock.water_unit) if stock != null else int(world.get_water_experiment_policy().maximum)
	for actor: Dictionary in frame.get("actors",[]):
		if actor.get("body_id",0)>0: _mask_owners[actor.body_id] = actor.actor_id
		for part: Dictionary in actor.get("parts",[]): _mask_owners[part.body_id] = actor.actor_id
	var signals := {}
	var missing: Array[int] = []
	var devices := {}
	var units := _units.values()
	for u: Dictionary in units:
		if _held or world.has_failed(): return
		u.active = false
		var reason := _integrity(world,u)
		# Detect a removed valve before publishing an interlock source.
		# Each target has a single driver and the owner snapshot is sampled once.
		if u.drive != "":
			if devices.is_empty() and liquid != null and liquid.configured: devices = liquid.receipt()
			if reason.is_empty() and _device(u.drive,devices).is_empty(): reason = "disconnected"
		if u.built and u.remaining > 0 and u.packed_by < 0: u.remaining -= 1
		if reason.is_empty() and u.remaining==0: reason = "expired"
		if reason.is_empty() and u.stock==0: reason = "exhausted"
		if not reason.is_empty():
			# Deliver a successful final batch to the next sample before
			# retiring the source. Damage, packing or a lost link still win.
			if reason in ["expired","exhausted"] and u.signal and u.completed==_tick-1:
				signals[u.id] = true
			else: missing.append(u.id)
			u.state = reason
			u.signal = false
			continue
		signals[u.id] = u.signal
		if not u.enabled:
			u.state = "off"
			u.signal = false
			signals[u.id] = false
			continue
		u.active = true
		# The source level is sampled before the consumers. A cascaded
		# interlock or processor completion reaches peers on the next turn.
		if u.kind == "sensor": u.signal = _sensor(world,u,frame.get("actors",[]))
		elif u.kind == "switch": u.signal = true
		if u.links.is_empty(): signals[u.id] = u.signal
	_disconnect(signals,missing)
	for u: Dictionary in units:
		if _held or world.has_failed(): return
		if u.active:
			var reason := _interlock(u,signals)
			if not reason.is_empty():
				u.state = reason
				u.signal = false
				u.active = false
			elif u.kind in ["switch","sensor"]: u.state = "on" if u.signal else "waiting"
			else: _work(world,u)
		if u.drive != "": _drive(world,u,liquid,_device(u.drive,devices))


func _clear(world: Object, owner: int, origin: Vector2, u: Dictionary) -> bool:
	var center := Vector2(point(u.cell))+Vector2(0.5,0.5)
	var distance := origin.distance_to(center)
	if not origin.is_finite() or distance > REACH: return false
	var steps := maxi(1,ceili(distance*2.0))
	for i: int in range(1,steps):
		var p := Vector2i(origin.lerp(center,float(i)/steps).floor())
		if u.box.has_point(p): return true
		if not _inside(p) or _reads + 2 > MAX_READS: return false
		_reads += 2
		var mask: int = world.rigid_body_id_at(p.x,p.y)
		if mask > 0:
			if _mask_owners.get(mask,-1) != owner: return false
		elif world.material_at(p.x,p.y) not in [0,3,4,16,22,24]: return false
	return true


func _nearest(pose: Dictionary, world: Object) -> Dictionary:
	var origin: Vector2 = pose.get("owner_origin",pose.position)
	var aim: Vector2 = pose.get("aim",pose.get("direction",Vector2.RIGHT))
	var best := INF
	var selected := {}
	for u: Dictionary in _units.values():
		if u.packed_by >= 0 or not u.built: continue
		var offset := Vector2(point(u.cell))+Vector2(0.5,0.5)-origin
		var score := offset.length()-aim.dot(offset.normalized())*6.0
		if score<best and _clear(world,pose.actor_id,origin,u):
			best = score
			selected = u
	return selected


func nearby(pose: Dictionary, world: Object) -> Dictionary:
	if world == null or world.has_failed() or _held: return {}
	var u := _nearest(pose,world)
	if u.is_empty(): return {}
	var target := _view(u)
	target.cell = point(u.cell)
	target.label = "%s #%d / %s" % [name_for(u.kind),u.id,str(u.state).replace("_"," ")]
	return target


func _placement(pose: Dictionary, world: Object, u: Dictionary) -> Vector2i:
	var origin: Vector2 = pose.get("owner_origin",pose.position)
	var aim: Vector2 = pose.get("aim",pose.get("direction",Vector2.RIGHT))
	if not origin.is_finite() or not aim.is_finite(): return Vector2i(-1,-1)
	var side := -1 if aim.x < 0.0 else 1
	var base := Vector2i(origin.floor())
	var bounds := Rect2i(Vector2i.ZERO,_extent)
	for distance: int in [11,14,8]:
		for delta: int in range(11,-4,-1):
			var cell := base+Vector2i(distance*side,delta)
			if not _supported(world,cell): continue
			_locate(u,cell)
			if not bounds.encloses(u.box) or not _clear(world,pose.actor_id,origin,u): continue
			var blocked := false
			for other: Dictionary in _units.values():
				if other.packed_by < 0 and u.box.intersects(other.box):
					blocked = true
					break
			for output: bool in [false,true]:
				if not uses_port(u,output): continue
				for p: Vector2i in (u.send if output else u.feed):
					if not _inside(p) or _at(world,p)<0: blocked = true
			if not blocked and _frame_changes(world,u,0,FRAME).size()==u.box.get_area(): return cell
	return Vector2i(-1,-1)


func _answer(reason: String, u: Dictionary = {}, count := 0) -> Dictionary:
	return {"accepted":reason in ["placed","packed","enabled","disabled","repaired","loaded","unloaded"],
		"reason":reason,"changed_cells":count,"id":u.get("id",0),"kind":u.get("kind",""),
		"generation":u.get("generation",0),"cell":point(u.cell) if not u.is_empty() else Vector2i(-1,-1)}


func _construct(pose: Dictionary, world: Object, stock) -> Dictionary:
	var owner: int = pose.actor_id
	var kind: String = pose.get("machine_kind","")
	if kind not in KINDS: return _answer("select_machine")
	var u := {}
	for packed: Dictionary in _units.values():
		if packed.kind==kind and packed.packed_by==owner:
			u = packed.duplicate(true)
			break
	if u.is_empty():
		if _units.size() >= MAX_UNITS or _next_id > MAX_ID: return _answer("machine_capacity")
		u = _create(unit(_next_id,kind,Vector2i.ZERO))
		if not stock.limited(owner,"devices"):
			u.mode = "persistent"
			u.stock = -1
			u.remaining = -1
	var fresh_build: bool = u.packed_by < 0
	var cost: int = u.box.get_area() if fresh_build and not stock.creative(owner) else 0
	if stock.get_amount(owner,FRAME)<cost: return _answer("need_metal",u)
	if _placement(pose,world,u).x<0: return _answer("no_clear_support")
	var changes := _frame_changes(world,u,0,FRAME)
	if changes.size()!=u.box.get_area() or not _commit(world,changes): return _answer("placement_refused",u)
	if cost>0: stock.withdraw(owner,FRAME,cost)
	if fresh_build: _next_id += 1
	else: u.generation += 1
	u.packed_by = -1
	u.built = true
	u.state = "placed"
	_units[u.id] = u
	_reserve_frames()
	return _answer("placed",u,changes.size())


func operate(action: String, pose: Dictionary, world: Object, stock) -> Dictionary:
	if _held or world==null or world.has_failed() or stock==null or not pose.has("actor_id"): return _answer("unavailable")
	if action not in ACTIONS: return _answer("unknown_action")
	if action == "machine_place": return _construct(pose,world,stock)
	var u := _nearest(pose,world)
	if u.is_empty(): return _answer("no_machine_in_reach")
	var owner: int = pose.actor_id
	var reason := _integrity(world,u)
	if action == "machine_recover":
		var changes := _frame_changes(world,u,FRAME,0)
		if changes.size()!=u.box.get_area(): return _answer("repair_first",u)
		if not _commit(world,changes): return _answer("pickup_refused",u)
		u.packed_by = owner
		u.generation += 1
		u.signal = false
		u.active = false
		u.state = "packed"
		_reserve_frames()
		return _answer("packed",u,changes.size())
	if action == "machine_repair" and reason=="damaged":
		var changes := _frame_changes(world,u,0,FRAME)
		if changes.size()!=u.damage: return _answer("clear_damage",u)
		if not stock.creative(owner) and stock.get_amount(owner,FRAME)<changes.size(): return _answer("need_metal",u)
		if not _commit(world,changes): return _answer("repair_refused",u)
		if not stock.creative(owner): stock.withdraw(owner,FRAME,changes.size())
		u.damage = 0
		u.state = "repaired"
		return _answer("repaired",u,changes.size())
	if not reason.is_empty(): return _answer(reason,u)
	if action == "machine_repair": return _answer("intact",u)
	if action == "machine_use":
		if u.state=="disconnected": return _answer("disconnected",u)
		if u.remaining==0 or u.stock==0: return _answer("exhausted",u)
		u.enabled = not u.enabled
		u.state = "enabled" if u.enabled else "disabled"
		if not u.enabled:
			u.signal = false
			u.active = false
		return _answer(u.state,u)
	if not storage(u): return _answer("no_storage",u)
	if not Bins.MATERIALS.has(u.material): return _answer("no_matching_bin",u)
	var amount: int = _water if u.material==WATER else 1
	if action == "machine_load":
		if u.stored >= u.capacity: return _answer("full",u)
		if not stock.creative(owner) and not stock.withdraw(owner,u.material,amount): return _answer("no_stock",u)
		u.stored += 1
		return _answer("loaded",u)
	if action == "machine_unload":
		if u.stored<=0: return _answer("empty",u)
		if not stock.deposit(owner,u.material,amount): return _answer("no_room",u)
		u.stored -= 1
		return _answer("unloaded",u)
	return _answer("unknown_action",u)


func _view(u: Dictionary) -> Dictionary:
	return {"id":u.id,"generation":u.generation,"kind":u.kind,"cell":u.cell.duplicate(),"box":u.box,
		"state":u.state,"active":u.active,"enabled":u.enabled,"signal":u.signal,"built":u.built,
		"stock":u.stock,"remaining":u.remaining,"stored":u.stored,"capacity":u.capacity,
		"cycles":u.cycles,"damage":u.damage,"packed_by":u.packed_by,"links":u.links.duplicate(),
		"material":u.material,"inlet":u.feed[0],"outlet":u.send[0],"mode":u.mode,"flow":u.flow}


func snapshot() -> Dictionary:
	var units := []
	var belts := []
	for u: Dictionary in _units.values():
		units.append(_view(u))
		if u.kind == "conveyor" and u.active and not _held:
			var speed := signf(float(u.outlet[0])) * minf(48.0,60.0/u.period)
			belts.append({"id":u.id,"box":u.box,"velocity":Vector2(speed,0)})
	return {"tick":_tick,"units":units,"belts":belts,"reads":_reads,"writes":_writes,
		"held":_held,"last":_last.duplicate(true)}


static func draw(canvas: CanvasItem, snapshot_data: Dictionary, world_to_local: Transform2D) -> void:
	# Native metal remains visible. The small status lights and port marks
	# are a view of the latest accepted receipt, never collision geometry.
	var unit_size := world_to_local.x.length()
	var pixel := maxf(1.0,unit_size*0.65)
	for u: Dictionary in snapshot_data.get("units",[]):
		if u.packed_by>=0: continue
		var box_local := world_to_local*Rect2(u.box)
		var fault: bool = u.state in ["disconnected","damaged","unsupported","expired","exhausted","held"]
		var color := Color("f27455") if fault else Color("70e3af") if u.signal else Color("ebb467") if u.active else Color("8ba2b2")
		canvas.draw_rect(box_local,color,false,pixel*0.5)
		if not u.built or fault: continue
		var center := box_local.get_center()
		canvas.draw_rect(Rect2(center-Vector2.ONE*pixel*0.65,Vector2.ONE*pixel*1.3),color)
		for output: bool in [false,true]:
			if not uses_port(u,output): continue
			var p := world_to_local*(Vector2(u.outlet if output else u.inlet)+Vector2(0.5,0.5))
			canvas.draw_circle(p,pixel*0.45,Color("70e3af") if output else Color("9fceff"))
