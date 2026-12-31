extends RefCounted

# Physical hand for one enrolled Acrobat. The existing session issues the
# command and owns the physics step. Neither a hit nor an anchor is a lease.
const Catalog = preload("res://scripts/usable_catalog.gd")
const FIELDS := {
	"reach":["Reach",9,22,16,"Maximum distance to catch a visible surface, in cells."],
	"force":["Arm force",300,9600,4200,"Free arm force. Braced hauling can use up to seven times this force horizontally through the supporting body."],
	"lift":["Lift mass",1,96,18,"Heavier pieces can be pushed and dragged without lifting."],
	"haul":["Haul mass",8,768,320,"Upper mass limit to grab a loose body. Larger objects keep ordinary collision."],
	"wet":["Wet grip %",15,100,68,"Ground traction while standing in Water. 100 keeps dry acceleration."],
	"shock":["Shock",40,240,128,"Hard contact threshold in cells/s, before any brace cushioning."],
}
const SWITCHES := {"enabled":"Grip","assist":"Ledge assist","damage":"Tool shock"}
const COMMANDS := {KEY_R:"refill",KEY_0:"deposit",KEY_J:"machine_place",KEY_K:"machine_recover",
	KEY_H:"machine_repair",KEY_7:"machine_load",KEY_8:"machine_unload"}
const SHARD := "CoherentMaterial_"
const LIMIT_BELTS := 32

static func stock() -> Dictionary:
	var result := {"key":KEY_G,"enabled":true,"assist":true,"damage":true}
	for name: String in FIELDS: result[name] = FIELDS[name][3]
	return result


static func problem(value: Variant) -> String:
	if not value is Dictionary or value.size()!=stock().size() or not value.has_all(stock().keys()):
		return "Incomplete handling settings."
	for key: String in SWITCHES:
		if not value[key] is bool: return "Check "+SWITCHES[key]+"."
	if not (value.key is int or value.key is float) or not is_finite(value.key) \
			or floorf(value.key)!=value.key or not int(value.key) in [KEY_G,KEY_L]:
		return "Choose G or L to grip."
	for key: String in FIELDS:
		var v: Variant = value[key]
		if not (v is int or v is float) or not is_finite(float(v)) or floorf(v)!=v \
				or v < FIELDS[key][1] or v > FIELDS[key][2]:
			return "Check "+FIELDS[key][0]+"."
	if value.lift > value.haul: return "Haul mass must cover lift mass."
	return ""


static func canonical(value: Dictionary) -> Dictionary:
	for name: String in FIELDS: value[name] = int(value[name])
	value.key = int(value.key)
	return value


static func install(wb: Control, value: Dictionary) -> bool:
	var session: Node = wb.host.physical_actor_session
	if not is_instance_valid(session): return false
	if session.industry_actor >= 0 and session.industry_actor < session._rigs.size():
		session._rigs[session.industry_actor]._industry = null
	session.industry_actor = -1
	session.industry_tick = -1
	session.industry_hits = []
	if value.is_empty(): return true
	if not problem(value).is_empty() or not wb.applied.has("deckwalker"): return false
	var slot: int = session.slot_for_instance(wb.applied.deckwalker.actor)
	if slot < 0 or str(session._rigs[slot].rig_id) != "acrobat": return false
	var hand := new()
	hand.config = canonical(value.duplicate())
	hand._bench = weakref(wb)
	session.industry_actor = slot
	session._rigs[slot]._industry = hand
	return true


static func inputs(value: Dictionary) -> Dictionary:
	var keys := {}
	for code: int in COMMANDS:
		if Input.is_key_pressed(code) or Input.is_physical_key_pressed(code):
			keys[COMMANDS[code]] = true
	var pads := Input.get_connected_joypads()
	if not pads.is_empty() and Input.is_joy_button_pressed(pads[0],JOY_BUTTON_LEFT_STICK): keys.refill = true
	if value.enabled and (Input.is_key_pressed(value.key) or Input.is_physical_key_pressed(value.key) \
			or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0],JOY_BUTTON_RIGHT_STICK))):
		keys.grip = true
	return keys


static func handles(value: Dictionary, event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		return COMMANDS.has(key) or (value.enabled and key == value.key)
	if event is InputEventJoypadButton:
		var pads := Input.get_connected_joypads()
		return not pads.is_empty() and pads[0]==event.device and (event.button_index==JOY_BUTTON_LEFT_STICK \
			or (value.enabled and event.button_index==JOY_BUTTON_RIGHT_STICK))
	return false


var config := {}
var _bench: WeakRef
var belts: Array = []
var wet := false
var _wet_steps := 0
var _before := Vector2.ZERO
var _armed := false
var _cool := 0
var impact := {}
var _piece: RigidBody2D
var _kind := ""
var _id := 0
var _angle := 0.0
var _local := Vector2.ZERO
var _anchor := Vector2.ZERO
var _side := 1.0
var _y := 0.0
var _mass := 0.0
var _edge := false
var _intent := 0
var _status := ""
var _age := 0
var _impulse := Vector2.ZERO
var _bearing := Vector2.ZERO
var braced := false
var _guard := false
var _block_slide := false
var _mounted := false
var _tool_load := 0.0
var _preview := {}
var _mode := "free"


func feedback(machines: Dictionary, water: bool) -> void:
	wet = water
	_wet_steps = 12
	belts = machines.get("belts",[]).slice(0,LIMIT_BELTS).duplicate(true)


func support(rig) -> void:
	if rig._support.get("kind","") != "terrain" or _wet_steps <= 0: return
	var p: Vector2 = rig._support.position
	for row: Dictionary in belts:
		var box := Rect2(row.box)
		if p.x < box.position.x or p.x >= box.end.x or absf(p.y-box.position.y)>1.25: continue
		rig._support.velocity = Vector2(row.velocity).limit_length(60.0)
		rig._support.kind = "belt"
		rig._support.surface = "belt-%d" % row.id
		break


func _release(reason: String) -> void:
	_piece = null
	_kind = ""
	_id = 0
	_mass = 0.0
	_impulse = Vector2.ZERO
	_bearing = Vector2.ZERO
	_mode = "free"
	_preview = {}
	_status = reason


func cancel() -> void:
	_release("")
	_intent = 0
	_edge = false
	_armed = false
	braced = false
	_guard = false
	_block_slide = false
	impact = {}
	_preview = {}
	_wet_steps = 0
	wet = false
	belts = []


func _shard(id: int, body: RigidBody2D) -> bool:
	var wb: Control = _bench.get_ref()
	if not is_instance_valid(wb) or not wb.host.workbench_mechanical_active(): return false
	var owner = wb.host.workbench_mechanics.material._owner
	if owner == null: return false
	var row: Dictionary = owner._material_bodies.get(id,{})
	return row.get("active",false) and row.get("node") == body


func _target(rig, body: RigidBody2D) -> Dictionary:
	if not is_instance_valid(body) or body.freeze or body.is_queued_for_deletion() or not body.is_inside_tree(): return {}
	if PhysicsServer2D.body_get_space(body.get_rid()) != PhysicsServer2D.body_get_space(rig._parts[0].get_rid()): return {}
	if body.get_rid() == rig._support.get("rid",RID()): return {}
	# A dropped chassis is still a registered part of its original rig.
	# A frozen mount or a different actor can never become hand cargo.
	for i: int in rig._detached:
		if rig._parts[i] == body and not rig._fixed_equipment.has(i):
			return {"kind":"tool","id":i}
	var name := str(body.name)
	if name.begins_with(SHARD):
		var id := name.trim_prefix(SHARD).to_int()
		if id>0 and _shard(id,body): return {"kind":"shard","id":id}
	return {}


func _ray(rig, to: Vector2) -> Dictionary:
	if rig._ray_count >= rig.MAX_RAYS or not to.is_finite(): return {}
	rig._ray_count += 1
	var exclude: Array[RID] = rig._exclusions.duplicate()
	for i: int in rig._detached: exclude.erase(rig._parts[i].get_rid())
	var query := PhysicsRayQueryParameters2D.create(rig.centre(),to,rig.TERRAIN_MASK,exclude)
	query.hit_from_inside = true
	return rig.get_world_2d().direct_space_state.intersect_ray(query)


func _seek(rig, direction: Vector2) -> Dictionary:
	var start: Vector2 = rig.centre()
	var sign_x := signf(direction.x) if absf(direction.x)>0.12 else float(rig._facing)
	var aimed := direction.normalized() if direction.length_squared()>0.01 else Vector2(sign_x,0)
	var best := {}
	var distance := INF
	# A direct aim wins. Otherwise seek a nearby handhold, including a
	# dropped head at the feet. Each probe stops at the first solid surface.
	for v: Vector2 in [aimed,Vector2(sign_x,0),Vector2(sign_x,0.52),Vector2(sign_x,1.12),
			Vector2(sign_x,2.4),Vector2(sign_x,-0.48),Vector2.DOWN]:
		var hit := _ray(rig,start+v.normalized()*float(config.reach))
		var body: Variant = hit.get("collider")
		if not body is RigidBody2D: continue
		var row := _target(rig,body)
		if row.is_empty(): continue
		var d := start.distance_to(hit.position)
		if d < distance:
			distance = d
			best = {"kind":row.kind,"id":row.id,"point":hit.position,"body":body,"mass":body.mass}
			if v == aimed: break
	return best


func _begin(rig, hit: Dictionary) -> void:
	if hit.mass > config.haul:
		_status = "Too heavy"
		_intent = 0
		return
	_intent = 0
	_preview = {}
	_piece = hit.body
	_kind = hit.kind
	_id = hit.id
	_mass = hit.mass
	var pose: Transform2D = PhysicsServer2D.body_get_state(_piece.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	_anchor = hit.point
	_angle = pose.get_rotation()
	_local = pose.affine_inverse()*_anchor
	_side = signf(_anchor.x-rig.centre().x) if absf(_anchor.x-rig.centre().x)>0.5 else rig._facing
	_y = clampf(_anchor.y-rig.centre().y,-6.0,7.0)
	if _kind=="tool" and config.assist: _y = clampf(_y,-3.0,2.0)
	_status = ""


func _carry(rig, move: Vector2, dt: float) -> void:
	if _kind=="tool" and not rig._detached.has(_id):
		_release("Mounted")
		return
	if not is_instance_valid(_piece) or _target(rig,_piece).get("kind","") != _kind:
		_release("Grip lost")
		return
	var rid := _piece.get_rid()
	var state := PhysicsServer2D.body_get_direct_state(rid)
	if state == null:
		_release("Grip lost")
		return
	_mass = _piece.mass
	var pose := state.transform
	_anchor = pose*_local
	var start: Vector2 = rig.centre()
	var span := _anchor-start
	if span.length() > config.reach+5.0 or _mass > config.haul:
		_release("Out of reach")
		return
	# Recheck the same local contact, not a nearby replacement after a cut.
	var hit := _ray(rig,_anchor+span.normalized()*1.5)
	if hit.get("collider") != _piece or _anchor.distance_to(hit.position) > 3.0:
		_release("Grip obstructed")
		return
	var bearing: bool = not rig._support.is_empty()
	var light: bool = _mass <= config.lift
	var lifting := move.y < -0.35
	if lifting and not light: _status = "Drag only"
	else: _status = ""
	if light: _y = clampf(_y+move.y*dt*34.0,-9.0,6.0)
	var x := minf(config.reach,11.0 if light else 8.5)
	if _kind=="tool": x = 4.75 if config.assist else 6.0
	if braced: x += 1.75
	var target := start+Vector2(_side*x,_y)
	_mode = "brace" if braced else ("carry" if light else "haul")
	if absf(move.x)>0.2: _mode = "push" if move.x*_side>0.0 else "pull"
	# Implicit spring at the touched point. Include moment arm and moving
	# centre of mass. The floor can take a share only under actual bearing.
	var arm := _anchor-pose.origin-state.center_of_mass
	var speed := state.linear_velocity+Vector2(-arm.y,arm.x)*state.angular_velocity
	var k := 1450.0 if light else 680.0
	var damping := 2.0*sqrt(k)
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))*_piece.gravity_scale
	var correction := ((target-_anchor)*k+(Vector2(rig._velocities[0])-speed)*damping)*dt/(1.0+dt*damping+dt*dt*k)
	var support_share := (0.93 if braced else 0.76) if bearing else 0.0
	if braced and not light: support_share = 0.97
	var inv: float = state.inverse_mass+(1.0-support_share)/rig._total_mass
	var acceleration := correction/inv if light else Vector2(correction.x/(inv+arm.y*arm.y*state.inverse_inertia),
		correction.y/(inv+arm.x*arm.x*state.inverse_inertia))
	if light: acceleration.y -= _mass*gravity*dt
	else: acceleration.y = clampf(acceleration.y,-_mass*gravity*dt*0.36,_mass*gravity*dt*0.1)
	var limit := minf(float(config.force)*dt,rig._total_mass*rig.MAX_IMPULSE_PER_MASS)
	if not bearing: limit *= 0.42
	elif not braced: limit *= 0.78
	if wet: limit *= _traction(rig)
	_impulse = acceleration.limit_length(minf(limit,_mass*32.0))
	if not light and braced and absf(move.x)>0.2:
		# A planted haul trades speed for leverage. Horizontal traction
		# must first overcome load friction. Keep lift at the arm limit.
		var relative := speed.x-float(rig._support.get("velocity",Vector2.ZERO).x)
		var effort := clampf((move.x*10.0-relative)/7.0,-1.0,1.0)
		var available := minf(7.0*limit,_mass*12.0)
		if rig._support.get("kind") in ["loose","moving"]:
			var floor_mass: float = PhysicsServer2D.body_get_param(rig._support.rid,PhysicsServer2D.BODY_PARAM_MASS)
			available = minf(available,floor_mass*12.0)
		_impulse.x = clampf(_impulse.x+_mass*gravity*dt*effort,-available,available)
	# Keep the carrier's reaction and the load's impulse reciprocal.
	# A moving support receives its share at the accepted contact point.
	_bearing = -_impulse*support_share
	_bearing.y = maxf(0.0,_bearing.y) # The floor cannot pull the actor down.
	rig._apply_rig_impulse(-_impulse-_bearing)
	rig._react_support(_bearing)
	if light:
		# A two-handed lift balances the weight through its centre. A haul
		# keeps the original moment arm, so a long plank can turn over.
		PhysicsServer2D.body_apply_central_impulse(rid,_impulse)
		var align := wrapf(_angle-pose.get_rotation(),-PI,PI)
		var torque := clampf((align*14.0-state.angular_velocity)*dt*9.0,-1.3,1.3)
		var counter := torque/maxf(state.inverse_inertia,0.0001)
		var cap: float = rig._inertias[0]*1.5
		var applied := clampf(counter,-cap,cap)
		PhysicsServer2D.body_apply_torque_impulse(rid,applied)
		rig._apply_angular_impulse(0,-applied)
	else:
		PhysicsServer2D.body_apply_impulse(rid,_impulse,_anchor-pose.origin)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,false)


func _traction(rig) -> float:
	if not wet: return 1.0
	var retained := float(config.wet)/100.0
	if rig._player_controller.profile=="arcade": retained = lerpf(retained,1.0,0.55)
	return retained


func before(rig, item, tick: int) -> void:
	_before = rig._velocities[0]
	_armed = true
	_mounted = item.state == "held" and item.usable_index >= 0
	_tool_load = 0.0
	if _mounted:
		var category := Catalog.category_for(item.usable_index)
		_tool_load = 0.13 if category==Catalog.CATEGORY_OBJECT else (0.07 if category==Catalog.CATEGORY_PROJECTILE else 0.03)
	if not impact.is_empty():
		_age = tick-impact.tick
		if _age>=14: impact = {}
	if _wet_steps>0: _wet_steps -= 1
	if _wet_steps<=0:
		wet = false
		belts = []


func drive(rig, action: Dictionary, dt: float) -> Dictionary:
	var move: Vector2 = action.get("move",Vector2.ZERO)
	var aiming: Vector2 = action.get("equipment",{}).get("aim",rig._aim)
	if aiming.length_squared()<0.01: aiming = rig._aim
	var held: bool = config.enabled and action.get("grip",false)
	var fresh := held and not _edge
	_edge = held
	if not held:
		_intent = 0
		if _kind!="": _release("Released")
		elif _status!="": _status = ""
	if fresh: _intent = 8 if config.assist else 1
	if _kind=="" and (_intent>0 or (config.enabled and rig._tick%5==0)):
		var hit := _seek(rig,aiming)
		_preview = hit.duplicate()
		_preview.erase("body")
		if not _preview.is_empty(): _preview.available = _preview.mass<=config.haul
		if _intent>0:
			_intent -= 1
			if not hit.is_empty(): _begin(rig,hit)
			elif _intent==0: _status = "No grip"
	_guard = held and bool(action.get("secondary",false))
	_block_slide = _guard or (_block_slide and action.get("secondary",false))
	braced = _guard and not rig._support.is_empty()
	var carrying := _kind!=""
	if carrying:
		if action.get("primary",false) and rig._previous_buttons.x==0 and (_mass>config.lift or move.y>0.35):
			_release("Released for jump")
		else: _carry(rig,move,dt)
	if _kind=="": _mode = "brace" if braced else "free"
	if not held and not _block_slide: return action
	# While the hand is in use, vertical movement controls the load.
	# Never spend a roll, drop or bullet jump for a brace.
	var motor := action.duplicate()
	motor.secondary = false
	if carrying or _guard: motor.move = Vector2(move.x,0)
	return motor


func handling(rig) -> Dictionary:
	var assisted: bool = rig._player_controller.profile == "arcade"
	var load := clampf(_mass/maxf(config.lift,1.0),0.0,1.8)
	var gear := _tool_load*(0.3 if assisted else 1.0)
	var factor := clampf(1.0-gear-load*(0.36 if assisted else 0.44),0.21,1.0)
	# Leave enough room to decelerate the real load before reaching the
	# leash limit. A light head can follow a sprint, a crate cannot.
	if _mass>0.0:
		factor = minf(factor,clampf(0.019*sqrt(float(config.force)/_mass),0.10,1.0))
	if braced: factor = minf(factor,0.18)
	return {"travel":factor, "traction":_traction(rig),"jump":maxf(0.48,1.0-gear-load*0.38),
		"braced":braced,"loaded":_kind!=""}


func complete(rig, tick: int, item) -> void:
	if not _armed: return
	_armed = false
	if tick<_cool: return
	# Inspect contacts only after a real completed step. A held direction,
	# brush gesture or sudden velocity from a jump is never an impact.
	var strongest := 0.0
	var hit := {}
	for i: int in rig._parts.size():
		if rig._detached.has(i): continue
		var state := PhysicsServer2D.body_get_direct_state(rig._parts[i].get_rid())
		if state == null: continue
		for c: int in mini(state.get_contact_count(),rig.MAX_CONTACTS_PER_PART):
			if state.get_contact_collider(c) in rig._exclusions: continue
			var normal := state.get_contact_local_normal(c).rotated(state.transform.get_rotation())
			if normal.length_squared()<0.5: continue
			var relative := _before-state.get_contact_collider_velocity_at_position(c)
			var speed := -relative.dot(normal)
			if speed<=strongest or speed < config.shock*0.64: continue
			var absorbed := (state.linear_velocity-_before).dot(normal)
			if absorbed < maxf(8.0,speed*0.20): continue
			strongest = speed
			var level := clampf(speed/config.shock-0.9,0.0,1.0) if speed>=config.shock else 0.0
			if _guard: level *= 0.33
			hit = {"tick":tick,"normal":normal,"point":state.get_contact_collider_position(c),
				"speed":speed,"severity":level,"braced":_guard,
				"kind":"landing" if normal.y < -0.6 else ("crush" if normal.y>0.6 else "collision")}
	if hit.is_empty(): return
	impact = hit
	_age = 0
	_cool = tick+(24 if impact.severity>0.0 else 4)
	if config.damage and _mounted and item.state=="held" and impact.severity>0.0:
		item.damage(impact.severity*25.0)


func observation() -> Dictionary:
	return {"held":_kind!="","kind":_kind,"id":_id,"point":_anchor if _kind!="" else Vector2.ZERO,
		"mode":_mode,"mass":_mass,"tool_load":_tool_load,"wet":wet,"braced":braced,
		"candidate":_preview.duplicate(),"refusal":_status,"impulse":_impulse,"bearing":_bearing,
		"reaction":-_impulse-_bearing,"impact":impact.duplicate()}


func cue() -> Dictionary:
	var result := {"braced":braced,"mode":_mode}
	if _kind!="":
		result.point = _anchor
		result.loaded = _mass > config.lift
	elif _preview.has("point") and config.enabled:
		result.nearby = _preview.point
		result.available = _preview.available
	if not impact.is_empty():
		result.hit = impact.point
		result.normal = impact.normal
		result.age = _age
	return result
