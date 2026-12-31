extends RefCounted

# Ordinary external-policy actors. This roster submits actions, never writes
# a pose, material, contact or Course result.
const Catalog = preload("res://scripts/usable_catalog.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const View = preload("res://scripts/pressure_threat_view.gd")
const LIMIT := 6
const MAX_JOBS := 3
const KINDS := ["warden","skipper","seeker"]
const WEAPONS := {"warden":"water_capsule","skipper":"cement_blob","seeker":"impact_slug"}
const PERIOD := {"warden":72,"skipper":93,"seeker":108}
const CADENCE := 3
signal craft_hit(instance_id: int, damage: float)

var _runner := 0
var _tick := -1
var _contact_tick := -1
var _receipt := ""
var _units := {}
var _overlay: Control
var _enabled := false
var _beam := {}


static func fresh() -> Dictionary:
	return {"enabled":true,"markers":true,"units":[]}


static func unit(id: int, kind: String) -> Dictionary:
	return {"id":id,"kind":kind,"health":48,"shots":9,"notice":132,"jobs":0}


static func district() -> Dictionary:
	var value := fresh()
	var sentry := unit(7,"warden")
	sentry.health = 40
	var skipper := unit(8,"skipper")
	skipper.notice = 160
	var seeker := unit(9,"seeker")
	seeker.notice = 286
	seeker.jobs = 1
	seeker.shots = 6
	value.units = [sentry,skipper,seeker]
	return value


static func prepare(actor: Dictionary, kind: String) -> void:
	if actor.get("model")!="acrobat" or kind not in KINDS: return
	# Older Workbench records may inherit control from the catalogue.
	if not actor.has("control"):
		actor.control = load("res://scripts/workbench_actor_catalog.gd").default_control(actor.model)
	var control: Dictionary = actor.control
	control.erase("ambient")
	control.source = "policy"
	control.policy = "external"
	control.enabled = true
	control.decision_ticks = CADENCE
	control.usable_index = Catalog.index_for(StringName(WEAPONS[kind]))


static func problem(value: Variant, actors: Array = [], runner: int = 0) -> String:
	if not value is Dictionary or value.size()!=3 or not value.has_all(["enabled","markers","units"]) \
			or not value.enabled is bool or not value.markers is bool or not value.units is Array or value.units.size()>LIMIT:
		return "Choose up to %d opponents." % LIMIT
	var seen := {}
	for row: Variant in value.units:
		if not row is Dictionary or row.size()!=6 or not row.has_all(["id","kind","health","shots","notice","jobs"]) \
				or not Stock.number(row.id,1,2147483646) or seen.has(int(row.id)) or row.id==runner \
				or not row.kind is String or row.kind not in KINDS:
			return "Assign one role per opponent, separate from the runner."
		if not Stock.number(row.health,1,200) or not Stock.number(row.shots,1,32) \
				or not Stock.number(row.notice,24,384) or not Stock.number(row.jobs,0,MAX_JOBS):
			return "Choose 1–200 health, 1–32 shots, 24–384 cells and 0–3 jobs."
		seen[int(row.id)] = true
		if actors.is_empty() and runner==0: continue
		var found := false
		for actor: Variant in actors:
			if not actor is Dictionary or actor.get("id")!=row.id: continue
			var ctl: Variant = actor.get("control")
			found = actor.get("model")=="acrobat" and ctl is Dictionary and ctl.get("source")=="policy" \
				and ctl.get("enabled")==true and ctl.get("policy")=="external" \
				and ctl.get("usable_index")==Catalog.index_for(StringName(WEAPONS[row.kind]))
			break
		if not found:
			return "Arm Afterimage #%d as %s or remove that role." % [row.id,row.kind.capitalize()]
	return ""


static func canonical(value: Dictionary) -> Dictionary:
	var result := value.duplicate(true)
	for row: Dictionary in result.units:
		for key: String in ["id","health","shots","notice","jobs"]: row[key] = int(row[key])
	return result


func mount(wb: Control) -> void:
	_overlay = View.new()
	_overlay.mount(wb)


func reset(config: Dictionary, runner: int) -> void:
	_runner = runner
	_tick = -1
	_contact_tick = -1
	_receipt = ""
	_units.clear()
	_beam.clear()
	_enabled = config.get("enabled",false)
	if _enabled:
		for row: Dictionary in config.units:
			var state := row.duplicate()
			state.merge({"max_health":row.health,"max_shots":row.shots,"state":"idle",
				"active":false,"aim":Vector2.ZERO,"position":Vector2.ZERO,"seen":false,
				"next_shot":0,"next_jump":0,"next_turn":0,"flash":-1,"accepted":0,
				"target":0,"origin":Vector2.ZERO,"last_result":"","sequence":-1,"roll_at":0,"trim":0.0})
			_units[row.id] = state
	if is_instance_valid(_overlay):
		_overlay.visible = not config.is_empty() and config.get("markers",true)
		_overlay.refresh(_units,_beam,_tick)


func snapshot() -> Dictionary:
	return {"tick":_tick,"enabled":_enabled,"units":_units.values().duplicate(true),"beam":_beam.duplicate()}


func summary() -> String:
	if _units.is_empty(): return ""
	var neutral := 0
	var alert := 0
	for u: Dictionary in _units.values():
		if u.health<=0 or u.shots<=0: neutral += 1
		elif u.active: alert += 1
	return "Alert %d · Out %d/%d" % [alert,neutral,_units.size()]


func _damage(session: Node, runner_slot: int) -> int:
	if session.industry_tick<=_contact_tick: return 0
	var previous := _contact_tick
	_contact_tick = session.industry_tick
	if not session.industry_contact: return 0
	var damage := 0
	for hit: Dictionary in session.industry_hits:
		if hit.tick<=previous or hit.tick>_contact_tick or hit.target==hit.owner: continue
		var power := clampi(hit.get("damage",10),0,100)
		if power==0: continue
		var current: Dictionary = session.observation(hit.target)
		var id: int = current.get("instance_id",0)
		if current.get("control_generation")!=hit.target_generation or id<=0: continue
		if hit.target==runner_slot:
			damage += ceili(power*0.1)
			continue
		if not _units.has(id):
			craft_hit.emit(id,float(power))
			continue
		var u: Dictionary = _units[id]
		if u.health<=0: continue
		u.flash = _tick+8
		u.health = maxi(0,u.health-power)
		if u.health==0:
			u.state = "down"
			u.active = false
			if current.producer=="policy" and current.policy_adapter=="external":
				session.cancel_input(hit.target,session.epoch,&"policy")
	return damage


func _feedback(session: Node, slot: int) -> void:
	var item: Dictionary = session.workbench_input_view(slot).get("equipment",{})
	var receipt: Dictionary = item.get("last_receipt",{})
	var token: String = receipt.get("request_id","")
	if token==_receipt: return
	_receipt = token
	if receipt.has("beam") and receipt.get("consumed",false) and receipt.body_id==item.body_id \
			and receipt.equipment_epoch==item.equipment_epoch:
		_beam = receipt.beam.duplicate()
		_beam["until"] = _tick+6
		_beam["changed"] = receipt.changed_cells


# The same observed player body remains a candidate while a vehicle is
# piloted. Only these two local candidates can attract a seeker.
func step(session: Node, pilot_id: int, progress: int = 0) -> int:
	if session.tick<=_tick or session._suspended: return 0
	var slot: int = session.slot_for_instance(_runner)
	if slot<0: return 0
	_tick = session.tick
	var damage := _damage(session,slot)
	_feedback(session,slot)
	if not _beam.is_empty() and _beam.until<_tick: _beam.clear()
	var targets: Array[Dictionary] = []
	for u: Dictionary in _units.values():
		if _tick<u.next_turn: continue
		u.next_turn = _tick+CADENCE
		var view: Dictionary = session.workbench_policy_observation(u.id)
		if view.is_empty() or view.get("suspended",true) or view.get("policy_adapter")!="external" or u.id==pilot_id:
			u.state = "released"
			u.seen = false
			u.active = false
			continue
		if not u.seen: u.origin = view.position
		u.seen = true
		u.position = view.position
		if u.health<=0:
			u.state = "down"
			continue
		var item: Dictionary = view.equipment
		if item.get("usable_id")!=WEAPONS[u.kind] or item.get("state")!="held" \
				or (view.lease_remaining>0 and view.last_sequence!=u.sequence):
			u.state = "released"
			u.active = false
			continue
		u.last_result = item.last_result
		# Only successful launches consume one of the finite attempts.
		if item.accepted_uses>u.accepted:
			u.shots = maxi(0,u.shots-(item.accepted_uses-u.accepted))
			u.accepted = item.accepted_uses
		if u.shots==0:
			u.state = "empty"
			u.active = false
			continue
		if targets.is_empty():
			var ids := [_runner]
			if pilot_id>0 and pilot_id!=_runner and not _units.has(pilot_id): ids.append(pilot_id)
			for id: int in ids:
				var index: int = session.slot_for_instance(id)
				if index<0: continue
				var observation: Dictionary = session.observation(index)
				if observation.has("position") and observation.get("fault","")=="":
					targets.append(observation)
		var action := _decide(u,view,targets,progress)
		if action.is_empty(): continue
		var command: Dictionary = session.make_command(view,view.last_sequence+1,action,CADENCE+2)
		if not session.submit_workbench_policy(u.id,command):
			u.state = "refused"
			continue
		u.sequence = command.sequence
		if action.primary: u.next_jump = _tick+76
		if action.secondary: u.roll_at = _tick+98
		if action.equipment.trigger: u.next_shot = _tick+PERIOD[u.kind]
	if is_instance_valid(_overlay) and _overlay.visible: _overlay.refresh(_units,_beam,_tick)
	return damage


func _decide(u: Dictionary, view: Dictionary, targets: Array[Dictionary], progress: int) -> Dictionary:
	var target := {}
	var reach := float(u.notice) * (1.2 if u.active else 1.0)
	if progress>=u.jobs:
		for other: Dictionary in targets:
			var distance := Vector2(u.position).distance_to(other.position)
			if distance>reach: continue
			reach = distance
			target = other
	if target.is_empty():
		u.active = false
		u.target = 0
		u.state = "waiting" if progress<u.jobs else "idle"
		return {}
	if not u.active or u.target!=target.instance_id:
		u.next_shot = _tick+36
		u.trim = 0.0
	u.active = true
	u.target = target.instance_id
	var item: Dictionary = view.equipment
	var delta := Vector2(target.position)-Vector2(u.position)
	var move := 0.0
	var jump := false
	var range_limit := 130.0
	match u.kind:
		"warden":
			# A sentry holds the platform and adjusts only its physical wrist.
			u.state = "guard"
		"skipper":
			# A heavy lobber keeps a small retreating run-up and hops for a
			# steeper shot. It can get knocked off the deck it is defending.
			range_limit = 104.0
			if absf(delta.x)>69: move = signf(delta.x)*0.48
			elif absf(delta.x)<31: move = -signf(delta.x)*0.6
			if absf(u.position.x-u.origin.x)>37: move = signf(u.origin.x-u.position.x)*0.44
			jump = _tick>=u.next_shot-18 or view.blocked
			u.state = "skip"
		"seeker":
			# Only a short approach during each pursuit cycle. No path
			# planner or respawn if the floor disappears.
			range_limit = 94.0
			if absf(delta.x)>16 and (_tick+u.id*11)%114<78: move = signf(delta.x)*0.79
			jump = (delta.y< -14 or view.blocked) and absf(delta.x)<80
			u.state = "seek"
	var payload := Catalog.entry(item.usable_index)
	var to_target := Vector2(target.position)-Vector2(item.muzzle)
	var travel := minf(1.1,to_target.length()/float(payload.speed))
	var lead := Vector2(target.velocity).limit_length(48.0)*travel*0.48
	var aim := (to_target+lead-Vector2.DOWN*float(payload.gravity)*travel*travel*0.5).normalized()
	# Lob a pod over the wrist when a flat backward shot would need to
	# pass through the torso. Request the velocity for a chosen flight time.
	# Joint error, ceiling obstructions and movement still matter.
	var power := 1.0
	var lob: bool = delta.x< -2 and payload.gravity>0
	if lob:
		var duration := 2.34 if u.kind=="warden" else 1.55
		var velocity := (to_target+lead)/duration-Vector2.DOWN*float(payload.gravity)*0.5*duration
		aim = velocity.normalized()
		power = clampf((velocity.length()/float(payload.speed)-0.55)/0.45,0.02,1.0)
	u.aim = item.aim_direction
	var alignment := aim.dot(u.aim)
	# Take up a little observed pin play before the next long, high lob.
	# Only the ordinary joint target changes. The current shot still leaves
	# from the real socket along its measured axis.
	if lob and alignment>0.97:
		u.trim = clampf(u.trim+Vector2(u.aim).angle_to(aim)*0.25,-0.14,0.14)
	else: u.trim = 0.0
	aim = aim.rotated(u.trim)
	var armed: bool = item.ready and item.clearance and _tick>=u.next_shot and reach<range_limit
	var trigger := armed and alignment>(0.995 if lob else 0.974)
	# A seeker carries no lobbed payload. Try a physical rolling turn.
	var roll: bool = u.kind=="seeker" and view.grounded and delta.x< -4 and alignment<0.97 and _tick>=u.roll_at
	if roll: move = -0.55
	jump = jump and not roll and view.grounded and _tick>=u.next_jump
	if trigger: u.state = "fire"
	elif reach<range_limit and _tick>=u.next_shot-18: u.state = "aim"
	return {"move":Vector2(move,0),"primary":jump,"secondary":roll,
		"aim":aim,"equipment":{"aim":aim,"power":power,"trigger":trigger}}
