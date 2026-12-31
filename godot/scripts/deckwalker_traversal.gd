extends RefCounted

## Main-thread adapter for the articulated Acrobat. The solver bears the
## weight. Only an accepted motor command may request a drop, grip or mantle.
## No body, RID or owner reference crosses into the observation.
const Field = preload("res://scripts/deckwalker_traversal_field.gd")
const CONTACT_ROLES := ["foot","leg"]
const CLIMB_SPEED := 39.0
const CLIMB_ACCEL := 840.0
var field: RefCounted
var _ignored := {}
var _drop := ""
var _ladder := {}
var assisted_catch := false
var _grip := ""
var _ledge := 0
var _mantle := 0
var _edges := {}
var _crest_steps := 0
var _ledge_height := 0.0
var _recovery := ""
var _refusal := ""
var _feet := 0.0
var _candidate := {}
var _near: Array = []


func bind(rig, index: RefCounted) -> void:
	if index == field: return
	field = index
	# Detached equipment must never inherit the walker collision filter.
	for i: int in rig._parts.size():
		if i == 0 or rig._part_defs[i].get("role","") in CONTACT_ROLES:
			rig._parts[i].collision_mask |= Field.LAYER


func unbind(rig) -> void:
	# Undoing the final Contact edit in a legacy map must also remove the
	# extra filters and motor. A released piece keeps its role until removed
	# from the document, so it can still supply moving support in Play.
	for part: RigidBody2D in rig._parts:
		if (part.collision_mask & Field.LAYER) == 0: continue
		for body: Variant in _ignored.values():
			if is_instance_valid(body): part.remove_collision_exception_with(body)
		part.collision_mask &= ~Field.LAYER
	_ignored.clear()


func cancel() -> void:
	_grip = ""
	_mantle = 0
	_crest_steps = 0
	_recovery = ""
	_refusal = ""
	# A live drop filter belongs to contact, not to the revoked command.


func _bounds(rig) -> Rect2:
	var box := Rect2(rig.centre(),Vector2.ZERO)
	for i: int in rig._parts.size():
		if i != 0 and rig._part_defs[i].get("role","") not in CONTACT_ROLES: continue
		var size: Vector2 = rig._sizes[i]
		box = box.merge(rig._transforms[i]*Rect2(-size*0.5,size))
	return box


func _point_velocity(hit: Dictionary) -> void:
	hit.velocity = Vector2.ZERO
	hit.kind = "terrain"
	if not hit.has("rid") or not hit.rid.is_valid(): return
	var mode := PhysicsServer2D.body_get_mode(hit.rid)
	if mode == PhysicsServer2D.BODY_MODE_STATIC: return
	var state := PhysicsServer2D.body_get_direct_state(hit.rid)
	if state == null: return
	var r := Vector2(hit.position)-state.transform.origin-state.center_of_mass
	var velocity := state.linear_velocity + Vector2(-r.y,r.x)*state.angular_velocity
	if not velocity.is_finite(): return
	hit.velocity = velocity
	hit.kind = "moving" if velocity.length_squared() > 0.25 else "loose"


func sense(rig) -> void:
	# The existing rays own Play surfaces, including loose and split shards.
	# A one-way lip is sampled from the articulated footprint, never from a
	# ray going up through it or a stale manifold after a foreground release.
	if not rig._support.is_empty(): _point_velocity(rig._support)
	_candidate = {}
	_ladder = {}
	_ledge = 0
	_ledge_height = 0.0
	_edges.clear()
	var assisted: bool = rig._industry != null and rig._industry.config.assist
	var p: Vector2 = rig.centre()
	var box := _bounds(rig)
	_feet = box.end.y
	if field != null: _near = field.near(p.x)
	for entry: Dictionary in _near:
		var area: Rect2 = entry.box
		if entry.role == "ladder":
			if rig._cable != null: continue
			if p.x >= area.position.x-2.0 and p.x <= area.end.x+2.0 \
					and _feet > area.position.y-2.0 and box.position.y < area.end.y:
				if _ladder.is_empty() or entry.id == _grip: _ladder = entry
			continue
		if entry.id == _drop: continue
		var y := area.position.y
		var dx := p.x-clampf(p.x,area.position.x,area.end.x)
		if rig._cable == null and absf(dx) <= 9.0 and absf(dx) > 2.0 and y >= p.y-6.0 and y < _feet-1.0:
			_ledge = -signi(roundi(dx))
			if assisted: _edges[_ledge] = {"rise":_feet-y,"point":Vector2(p.x-dx,y),"velocity":Vector2.ZERO}
		if box.position.x >= area.end.x or box.end.x <= area.position.x: continue
		var gap := y-_feet
		if gap >= -1.0:
			rig._sensors.ground_distance = minf(rig._sensors.ground_distance,maxf(0.0,gap))
		if gap < 0.0 and _ignored.has(entry.id): continue
		if gap < -1.0 or gap > 1.1 or rig._velocities[0].y < -8.0 or not rig._support.is_empty():
			continue
		# Always prefer the highest reachable lip in a stack.
		if _candidate.is_empty() or y < _candidate.box.position.y: _candidate = entry
	if not _candidate.is_empty():
		rig._support = {"normal":Vector2.UP,"kind":"deck","surface":_candidate.id,
			"rid":_candidate.body.get_rid(),"velocity":Vector2.ZERO,"position":Vector2(p.x,_candidate.box.position.y)}
	if assisted:
		# Revalidate both nearby lips every turn. A cylinder, sloping
		# fragment or heap of rubble may change while the feet approach it.
		for side: int in [-1,1]:
			var end := Vector2(p.x+7.0*side,_feet)
			var hit: Dictionary = rig._ray(end-Vector2(0,19),end)
			if hit.is_empty() or hit.normal.y > -0.65: continue
			var rise := _feet-float(hit.position.y)
			if rise < 1.7 or rise>17.5 or rise < _edges.get(side,{}).get("rise",0.0): continue
			if not rig._support.is_empty() and rig._support.normal.y>-0.93 and hit.rid==rig._support.rid: continue
			_point_velocity(hit)
			_edges[side] = {"rise":rise,"point":hit.position,"velocity":hit.velocity}
		if not _edges.is_empty():
			_ledge = int(rig._facing) if _edges.has(int(rig._facing)) else int(_edges.keys()[0])
			_ledge_height = _edges[_ledge].rise
	elif rig._cable == null and _ledge == 0 and rig._sensors.ceiling_distance > 13.0:
		# At most two local ledge probes inside the existing ray budget.
		for side: int in [-1,1]:
			var edge: Vector2 = p+Vector2(8.0*side,-6.0)
			var hit: Dictionary = rig._ray(edge,edge+Vector2.DOWN*13.0)
			if not hit.is_empty() and hit.normal.y < -0.65 and hit.position.y < _feet-2.0:
				_ledge = side
				break


func _ignore(rig, entry: Dictionary) -> void:
	if _ignored.get(entry.id) == entry.body: return
	for part: RigidBody2D in rig._parts:
		if part.collision_mask & Field.LAYER: part.add_collision_exception_with(entry.body)
	_ignored[entry.id] = entry.body


func prepare_contact(rig) -> void:
	# A separate constraint per leg could otherwise catch the torso on a
	# barely missed jump. Admit the assembly only after its feet crest the
	# lip. A drop exempts exactly that lip, never another deck below.
	if field == null: return
	var p: Vector2 = rig.centre()
	for id: String in _ignored.keys():
		var body: Variant = _ignored[id]
		var entry: Dictionary = field.surfaces.get(id,{})
		if is_instance_valid(body):
			if entry.get("body") == body:
				var area: Rect2 = entry.box
				if p.x >= area.position.x-12.0 and p.x <= area.end.x+12.0 \
						and p.y < area.position.y+12.0 and _feet > area.position.y:
					continue
			for part: RigidBody2D in rig._parts:
				if part.collision_mask & Field.LAYER: part.remove_collision_exception_with(body)
		if _drop == id: _drop = ""
		_ignored.erase(id)
	for entry: Dictionary in _near:
		if entry.role == "ladder": continue
		var area: Rect2 = entry.box
		if p.x >= area.position.x-12.0 and p.x <= area.end.x+12.0 \
				and p.y < area.position.y+12 and _feet > area.position.y+1.0:
			_ignore(rig,entry)


func _push(rig, velocity: Vector2, maximum: float) -> void:
	var impulse := (velocity-Vector2(rig._velocities[0])).limit_length(maximum)
	rig._apply_rig_impulse(impulse*rig._total_mass)


func _recover(rig, move: Vector2, jump: bool, dt: float) -> bool:
	# A low step gets a short toe lift while striding. Higher lips require
	# deliberate Up + toward, including a catch during a short fall.
	if _crest_steps>0:
		_crest_steps -= 1
		if _crest_steps==0 or jump or move.x*_mantle <= 0.0:
			_crest_steps = 0
			_recovery = ""
	if _crest_steps==0 and not rig._support.is_empty() and rig._velocities[0].y>=-4.0:
		_mantle = 0
	var side := signi(roundi(move.x))
	if jump or _mantle!=0 or not _edges.has(side) or move.y>0.4: return false
	var edge: Dictionary = _edges[side]
	_ledge_height = edge.rise
	_ledge = side
	var step: bool = _ledge_height<=4.25 and not rig._support.is_empty()
	if not step and move.y>=-0.4: return false
	var relative := Vector2(rig._velocities[0])-Vector2(edge.velocity)
	if relative.y < -4.0: return false
	if relative.y > 60.0:
		_refusal = "Too fast to catch"
		return false
	var headroom := _ledge_height+8.0
	var head: Vector2 = rig.centre()-Vector2(0,headroom)
	if rig._sensors.ceiling_distance < headroom or rig._ray_count>=rig.MAX_RAYS \
			or not rig._ray(head,Vector2(edge.point.x,head.y)).is_empty():
		_refusal = "Low overhead"
		return false
	var lift := sqrt(2.0*maxf(20.0,rig._gravity)*(_ledge_height+(2.0 if step else 4.0)))
	var velocity := Vector2(side*clampf(relative.x*side,23.0,44.0),-lift)+Vector2(edge.velocity)
	var impulse := (velocity-Vector2(rig._velocities[0])).limit_length(96.0)*float(rig._total_mass)
	rig._apply_rig_impulse(impulse)
	rig._react_support(-impulse)
	rig._gyro(-side*0.10,dt,1.6)
	rig._player_joint_targets = {"hip_-1":-side*0.65,"hip_1":side*0.65}
	if not step: rig._player_controller.depart_support()
	_mantle = side
	_crest_steps = 10 if step else 16
	_recovery = "step" if step else "mantle"
	return true


func drive(rig, action: Dictionary, dt: float) -> bool:
	var move := Vector2(action.get("move",Vector2.ZERO)).limit_length(1.0)
	var jump := bool(action.get("primary",false))
	var press: bool = jump and rig._previous_buttons.x == 0
	_refusal = ""
	if press and move.y > 0.4 and _candidate.get("role") == "drop":
		_drop = _candidate.id
		_crest_steps = 0
		_recovery = ""
		_ignore(rig,_candidate)
		_candidate = {}
		rig._support = {}
		_grip = ""
		# Consume the down chord through landing. A held drop must not
		# fold the legs into a crouch on the next intact platform.
		rig._player_controller.depart_support(true)
		_push(rig,Vector2(rig._velocities[0].x,18.0),20.0)
		return true
	if rig._industry != null and action.get("grip",false):
		_grip = ""
		_crest_steps = 0
		_recovery = ""
		return false
	if _ladder.get("id","") != _grip: _grip = ""
	if _grip != "" and press:
		_grip = ""
		rig._player_controller.depart_support()
		_push(rig,Vector2(move.x*53.0,-58.0),87.0)
		return true
	if absf(move.x) > 0.45 and absf(move.y) < 0.35: _grip = ""
	var catching := _grip == ""
	if catching and not jump and not _ladder.is_empty() and absf(move.y) > 0.4:
		if move.y < 0.0 or rig._support.is_empty():
			_grip = _ladder.id
			_crest_steps = 0
			_recovery = ""
			rig._player_controller.cancel()
			_mantle = 0
		elif _candidate.get("role") == "drop": _refusal = "Down + Jump to descend"
		else: _refusal = "Solid footing"
	if _grip != "":
		var center: float = _ladder.box.get_center().x
		var target := Vector2(clampf((center-rig.centre().x)*8.0,-26.0,26.0),move.y*CLIMB_SPEED)
		target.y -= rig._gravity*dt
		var velocity := Vector2(rig._velocities[0])
		var delta := (target-velocity).limit_length(CLIMB_ACCEL*dt)
		# One horizontal brake when a sprint meets a narrow ladder. Keep
		# vertical acceleration limited and let a strong hit break the grip.
		if catching and assisted_catch and rig._player_controller.profile!="original" and absf(velocity.x)>36.0:
			delta.x = clampf(target.x-velocity.x,-76.0,76.0)
		rig._apply_rig_impulse(delta*rig._total_mass)
		rig._gyro(0.0,dt,1.2)
		rig.gait_phase = fmod(rig.gait_phase+absf(move.y)*dt*9.0,TAU)
		var reach := sin(float(rig.gait_phase))*0.48
		rig._player_joint_targets = {"hip_-1":reach,"hip_1":-reach}
		return true
	if rig._industry != null and rig._industry.config.assist: return _recover(rig,move,jump,dt)
	if not rig._support.is_empty() and move.y >= -0.4: _mantle = 0
	if _ledge != 0 and move.x*_ledge > 0.25 and move.y < -0.4 and not jump \
			and _mantle == 0 and rig._velocities[0].y >= -4.0:
		if rig._sensors.ceiling_distance < 16.0:
			_refusal = "Low overhead"
		else:
			_mantle = _ledge
			rig._player_controller.depart_support()
			var lift := sqrt(2.0*maxf(20.0,rig._gravity)*16.0)
			_push(rig,Vector2(_ledge*26.0,-lift),87.0)
			return true
	return false


func observation(rig) -> Dictionary:
	var support: Dictionary = rig._support
	var velocity := Vector2(support.get("velocity",Vector2.ZERO))
	var view := {"support":support.get("kind","air"),"surface":support.get("surface",""),
		"normal":support.get("normal",Vector2.ZERO),"velocity":velocity,
		"relative_velocity":Vector2(rig._velocities[0])-velocity,
		"drop":rig._cable == null and _candidate.get("role") == "drop","dropping":_drop,"ledge":_ledge,"mantle":_mantle,
		"can_climb":not _ladder.is_empty(),"climbing":_grip != "","ladder":_ladder.get("id",""),
		"refusal":_refusal}
	if rig._industry != null:
		view.recovery = _recovery
		view.ledge_height = _ledge_height
	return view
