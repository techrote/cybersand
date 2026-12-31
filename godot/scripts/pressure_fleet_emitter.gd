extends RefCounted

# The shared Structures solver only transports actor occupancy. Keep the same
# Workbench dispenser intents on the joined owner until that interval commits.
const Emitter = preload("res://scripts/workbench_emitter.gd")
const PORTS := {"q-left":"q","e-right":"e","s-rear":"s"}


static func _live(session: Node, packet: Dictionary, row: Dictionary, completed: bool) -> bool:
	if not session.pressure_active or session._suspended or not session.active() \
			or packet.session!=session.bridge._session or packet.epoch!=session.epoch \
			or session.pressure_fleet_pilot!=row.get("instance_id",0) \
			or row.get("epoch",-1)!=packet.epoch or row.get("session",-1)!=packet.session \
			or row.get("tick",-1)!=session.tick-int(completed) or row.tick%Emitter.CADENCE_TICKS!=0:
		return false
	var pad: Dictionary = session.pressure_fleet_ports.get(row.instance_id,{})
	if pad.is_empty() or pad.slot!=row.get("actor_slot",-1): return false
	var slot: int = pad.slot
	var binding: Dictionary = session._workbench_ports.get(slot,{})
	if binding.is_empty() or session._definitions[slot].producer!=&"human" or session._manipulated_actor==slot \
			or session._definitions[slot].model!=pad.model or session._definitions[slot].instance_id!=row.instance_id \
			or session._commands[slot].is_empty() or session._deadlines[slot]<=session.tick \
			or session._generations[slot]!=row.get("generation",-1) or session._sequences[slot]!=row.get("sequence",-1) \
			or binding.generation!=row.generation or binding.sequence!=row.sequence:
		return false
	var port: String = PORTS.get(row.get("nozzle",""),"")
	if port.is_empty() or not binding.ports[port] or row.get("material",0)==0 or row.material!=pad.caps["dispenser_"+port]:
		return false
	var body: Dictionary = packet.bodies[pad.body]
	return body.actor_instance_id==row.instance_id and body.actor_slot==slot and body.part_index==0 \
		and body.first_proxy==row.first_proxy and body.count==row.count and body.generation==packet.epoch


static func capture(session: Node, packet: Dictionary) -> void:
	if session.pressure_fleet_pilot<=0 or packet.emitters.size()>Emitter.MAX_NOZZLES: return
	var held := []
	var other := []
	for row: Dictionary in packet.emitters:
		if _live(session,packet,row,false):
			held.append(row)
		else:
			other.append(row)
	# Keep unsupported effects, non-piloted ports and unregistered actors on
	# the original explicit refusal path. The segment worker sees neither.
	packet.emitters = other
	if not held.is_empty(): packet.pressure_emitters = held


static func approve(session: Node, packet: Dictionary, pilot: int, running: bool) -> void:
	# A focus change, pilot transfer or pause may retire a queued edge while
	# the cellular owner is busy. Check that exact sampled lease again.
	var rows: Array = packet.pressure_emitters
	packet.erase("pressure_emitters")
	if not running or pilot<=0 or session.pressure_fleet_pilot!=pilot or rows.size()>Emitter.MAX_NOZZLES: return
	for row: Dictionary in rows:
		if not _live(session,packet,row,true): return
	if rows.is_empty(): return
	# Reconstruct the available ports at the sampled pose, never at a new
	# input pointer. Neither a changed target nor a duplicate port can pass.
	var pad: Dictionary = session.pressure_fleet_ports[pilot]
	var expected := Emitter.intents(session._rigs[pad.slot],packet.display_poses[pad.body],
		session._workbench_ports[pad.slot],{})
	var seen := {}
	for row: Dictionary in rows:
		if seen.has(row.nozzle): return
		for port: Dictionary in expected:
			if port.nozzle==row.nozzle and port.target==row.target and port.source==row.source and port.material==row.material:
				seen[row.nozzle] = true
				break
		if not seen.has(row.nozzle): return
	packet.pressure_emitters = rows


static func consume(world: Object, packet: Dictionary, extent: Vector2i) -> Array:
	# Only the joined native owner can inspect or change cells. Align the
	# emitter source with the same submitted hull proxy as the new mask.
	var frame: Dictionary = packet.equipment_frame
	var rows: Array = packet.pressure_emitters.duplicate(true)
	if rows.is_empty() or rows.size()>Emitter.MAX_NOZZLES or frame.suspended: return []
	var first: Dictionary = rows[0]
	var matched := false
	for actor: Dictionary in frame.get("targets",[]):
		if actor.actor_id==first.actor_slot and actor.generation==first.generation \
				and actor.first_proxy==first.first_proxy and actor.count==first.count:
			matched = true
			break
	if not matched: return []
	var states: PackedFloat64Array = packet.states
	var index: int = (first.first_proxy-1)*17
	if index<0 or index+16>=states.size() or int(states[index])!=first.first_proxy: return []
	var origin := Vector2(states[index+1],states[index+2])
	var seen := {}
	for row: Dictionary in rows:
		if row.actor_slot!=first.actor_slot or row.instance_id!=first.instance_id or row.generation!=first.generation \
				or row.first_proxy!=first.first_proxy or row.count!=first.count or row.sequence!=first.sequence \
				or row.epoch!=frame.epoch or row.session!=packet.session or row.tick+1!=frame.tick \
				or not PORTS.has(row.nozzle) or seen.has(row.nozzle) or not row.source.is_equal_approx(origin):
			return []
		row.sample = int(states[10])
		seen[row.nozzle] = true
	return Emitter.apply(world,rows,extent)
