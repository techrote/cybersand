extends RefCounted

# Only the shared Structures owner services this equipment attachment. Its
# request uses the physical mount's ordinary identity, edges, lease and cost.
const Catalog = preload("res://scripts/usable_catalog.gd")
const TOOLS := ["Seed Pod", "Bounce Canister", "Split Charge", "Tunnel Drone", "Brace Beam", "Sunfall"]
enum { SEED, BOUNCE, SPLIT, DRONE, BEAM, SUNFALL }
const BRACES := ["Post 24","Stub 12","Span 36","Elbow −","Elbow +"]
const SPEED := [12.0,116.0,113.0,44.0,0.0,142.0]
const STEP := 1.0 / 60.0
const LIMIT := 8
const INK := [Color("abff6e"), Color("ffe883"), Color("ff845b"), Color("87efff"), Color("6dfdd3"), Color("fff3cb")]
var shots: Array[Dictionary] = []
var stock := [ -1, 8, 6, 3, 10, 1 ]
var selected := 0
var brace := 0
var guide_on := true
var preview := {}
var message := ""
var steering := Vector2.ZERO
var drone := false
var _vertical_rearm := false
var pending := {}
var flash := {}
var history: Array[Dictionary] = []
var _turn := 0
var _teeth := 0

func cancel() -> void:
	pending.clear()
	preview.clear()
	if drone:
		shots = shots.filter(func(s): return s.kind != DRONE)
		drone = false
		message = "Drone recalled"

# This spends the payload already in flight, even if the mount has
# since run out of charge, entered cooldown or moved against a wall.
func bore() -> void:
	for shot in shots:
		if shot.kind == DRONE: shot.life = 0

func status() -> String:
	if drone: return "Drone · WASD · %d cuts · M finish" % _teeth
	var count := "%d left · " % stock[selected] if stock[selected] >= 0 else ""
	if selected == BEAM and preview.has("reason"):
		return count + (preview.reason if not preview.reason.is_empty() else "Clear footprint")
	return count + message

func cue() -> Dictionary:
	return {"shots":shots.duplicate(true), "flash":flash.duplicate(), "drone":drone,"preview":preview.duplicate(true)}

func pilot(command: Dictionary) -> void:
	var next: int = command.get("cw_tool",selected)
	brace = command.get("cw_brace",brace)
	guide_on = command.get("cw_guide",true)
	if not drone and selected != next:
		selected = next
		message = ""
	steering = Vector2(command.get("move",Vector2.ZERO)).limit_length(1.0)
	if drone:
		_vertical_rearm = true
		command.move = Vector2.ZERO
	elif _vertical_rearm:
		_vertical_rearm = absf(steering.y) > 0.3
		command.move = Vector2(steering.x,0.0)

func consume(gear, request: Dictionary) -> void:
	pending = request.duplicate()
	pending["kind"] = selected
	pending["brace"] = brace
	pending["direction"] = gear._requested_aim.normalized()
	pending["origin"] = gear._rig.centre()
	pending["velocity"] = gear._rig._velocities[0]

func finish_turn(ctl, gear) -> void:
	var rig = gear._rig
	_turn = gear._tick
	if not flash.is_empty():
		flash.ticks -= 1
		if flash.ticks <= 0: flash.clear()
	if not pending.is_empty():
		var request := pending
		pending = {}
		if gear._pending.get("request_id") == request.request_id and gear._tick < gear._deadline:
			var kind: int = request.kind
			var refused := _use(ctl,rig,request)
			var ok := refused.is_empty()
			if ok and stock[kind] > 0: stock[kind] -= 1
			message = (TOOLS[kind] + " away" if kind != BEAM else "Brace seated") if ok else refused
			var base: Dictionary = Catalog.entry(gear.usable_index)
			request.merge({"accepted":ok,"consumed":ok,"reason":message,
				"charge":gear.charge - (float(base.cost) if ok else 0.0),
				"cooldown":float(base.cooldown) if ok else 0.0})
			gear.accept_receipt(request,gear._generation,gear._tick,gear._deadline)
	if not ctl.active(): return
	for index in range(shots.size()-1,-1,-1):
		var spent := _fly(ctl,rig,shots[index])
		if not ctl.active(): return # A failed edit can revoke this pilot and recall its drone.
		if spent:
			if shots[index].kind == DRONE: drone = false
			shots.remove_at(index)
	_guide(ctl,gear)

func _use(ctl,rig,request: Dictionary) -> String:
	var kind: int = request.kind
	if stock[kind] == 0: return "Empty · restore start to restock"
	var origin: Vector2 = request.origin
	var aim: Vector2 = request.direction
	if aim.is_zero_approx(): return "Aim first"
	if kind == BEAM: return _brace(ctl,rig,origin,aim,request.brace)
	if shots.size() + (3 if kind == SPLIT else 1) > LIMIT: return "Wait for impact"
	var base: Dictionary = Catalog.entry(Catalog.index_for(&"seed_pod"))
	for i in ([-1,0,1] if kind == SPLIT else [0]):
		var motion := _launch_velocity(kind,i,aim,request.velocity)
		shots.append({"kind":kind,"at":origin,"from":origin,"velocity":motion,"banks":0,
			"pressure":0, "life":240 if kind == DRONE else roundi(float(base.ttl)*60)})
	drone = kind == DRONE
	if drone: _teeth = 3
	return ""

# A separate bounded sweep per active payload. Never spend a locomotion ray
# on a projectile or allow the pilot's own equipment to be its first hit.
func _sweep(rig,a: Vector2,b: Vector2) -> Dictionary:
	if a.is_equal_approx(b): return {}
	var query := PhysicsRayQueryParameters2D.create(a,b,rig.TERRAIN_MASK,rig._exclusions)
	return rig.get_world_2d().direct_space_state.intersect_ray(query)

func _fly(ctl,rig,s: Dictionary) -> bool:
	s.life -= 1
	if s.kind == DRONE:
		s.velocity = Vector2(s.velocity).move_toward(steering * 66.0,5.0)
	else:
		s.velocity.y += 65.0 * STEP
	var next: Vector2 = s.at + s.velocity * STEP
	var hit := _sweep(rig,s.at,next)
	# Sliding clears the hull by 0.65 cell. Keep sensing that face across
	# low-speed steering steps until the nose actually loses contact.
	if hit.is_empty() and s.kind == DRONE and s.pressure > 0 and s.life > 0:
		hit = _sweep(rig,s.at,s.at + steering * 0.9)
	s.from = s.at
	if not hit.is_empty():
		s.at = hit.position + hit.normal * 0.65
		if s.kind == BOUNCE and s.banks == 0:
			s.velocity = Vector2(s.velocity).bounce(hit.normal)*0.91
			s.banks += 1
			message = "Banked"
			return false
		if s.kind == DRONE and s.life > 0:
			# A glancing approach slides. Sustained drive into a face
			# spends a tooth. Each notch is an ordinary small World cut.
			if _teeth > 0 and steering.dot(hit.normal) < -0.55 and rig._static_hit(hit):
				s.pressure += 1
				if s.pressure >= 7:
					s.pressure = 0
					_teeth -= 1
					_blast(ctl, Vector2i(Vector2(hit.position).floor()), 4, DRONE)
			else:
				s.pressure = 0
			s.velocity = Vector2(s.velocity).slide(hit.normal)
			return false
	else:
		s.pressure = 0
		s.at = next
		if s.life > 0 and ctl.material._bounds.has_point(Vector2i(next.floor())): return false
	var at := Vector2i(Vector2(s.at).floor())
	if s.kind == SEED:
		var base: Dictionary = Catalog.entry(Catalog.index_for(&"seed_pod"))
		var cells: Array[Vector2i] = []
		for x in range(-int(base.radius),int(base.radius)+1):
			for height in 5:
				var spot := at + Vector2i(x,-height)
				if _empty(ctl.material,spot):
					cells.append(spot)
					break
		_stamp(ctl,cells,int(base.material),"Seed")
	else:
		_blast(ctl,at,[0,9,5,10,0,22][s.kind],s.kind)
	return true

func _blast(ctl,at: Vector2i,radius: int,kind: int) -> void:
	var cells: Array[Vector2i] = []
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var point := at + Vector2i(x,y)
			if x*x+y*y <= radius*radius and ctl.material._bounds.has_point(point): cells.append(point)
	if cells.is_empty(): return
	var result: Dictionary = ctl.blast(at,radius,cells)
	if result.get("accepted",false): ctl.hit_walls(Vector2(at),radius*0.85)
	_record(at,radius,result,"Impact",kind)

func _record(at: Vector2i,radius: int,result: Dictionary,label: String,kind: int) -> void:
	var ok: bool = result.get("accepted",false)
	var count := int(result.get("placed",result.get("removed_cells",0)))
	message = "%s · %d cells" % [label,count] if ok else str(result.get("reason","No purchase")).replace("_"," ")
	flash = {"at":Vector2(at),"ticks":12,"radius":radius,"ok":ok}
	history.append({"turn":_turn,"tool":TOOLS[kind],"at":at,"radius":radius,"ok":ok,"count":count,"label":label})
	if history.size() > 12: history.pop_front()

func _empty(material,cell: Vector2i) -> bool:
	if not material._bounds.has_point(cell): return false
	var target: Dictionary = material.inspect(cell)
	return target.get("domain") == "native" and target.material == 0

# Local coordinates follow the struck normal and its tangent. Rectangles
# are disjoint so an elbow gets one lease and one all-or-nothing preflight.
static func _strip(root: Vector2i, step: Vector2i, u0: int, u1: int, v0: int, v1: int) -> Rect2i:
	var side := Vector2i(-step.y,step.x)
	var a := root + step*u0 + side*v0
	var b := root + step*u1 + side*v1
	return Rect2i(a.min(b),a.max(b)-a.min(b)+Vector2i.ONE)

static func footprint(root: Vector2i,step: Vector2i,style: int) -> Array:
	match style:
		1: return [_strip(root,step,0,11,-1,1)]
		2: return [_strip(root,step,0,35,-1,0)]
		3,4:
			var sign_i := -1 if style == 3 else 1
			return [_strip(root,step,0,5,-1,1),_strip(root,step,3,5,sign_i*2,sign_i*19)]
		_: return [_strip(root,step,0,23,-1,1)]

# Always rerun on M. The last preview is only a snapshot of that turn.
func _plan(ctl,rig,origin: Vector2,aim: Vector2,style: int) -> Dictionary:
	var hit := _sweep(rig,origin,origin+aim*96.0)
	var result := {"rects":[],"reason":"Aim at a fixed face within 96"}
	if hit.is_empty() or not rig._static_hit(hit): return result
	var step := Vector2i(Vector2(hit.normal).round())
	if abs(step.x)+abs(step.y) != 1:
		result.reason = "Choose a flat face"
		return result
	var root := Vector2i((Vector2(hit.position)+hit.normal*0.5).floor())
	result.rects = footprint(root,step,style)
	var shape := RectangleShape2D.new()
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.margin = 0.0
	for rect: Rect2i in result.rects:
		shape.size = Vector2(rect.size)-Vector2(0.1,0.1)
		query.transform = Transform2D(0.0,Rect2(rect).get_center())
		if not rig.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty():
			result.reason = "Occupied · move clear or change shape"
			return result
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				if not ctl.material._bounds.has_point(Vector2i(x,y)) or ctl.material._world.stored_material_at(x,y) != 0:
					result.reason = "Need clear cells"
					return result
	result.reason = ""
	return result

func _brace(ctl,rig,origin: Vector2,aim: Vector2,style: int) -> String:
	var plan := _plan(ctl,rig,origin,aim,style)
	if not plan.reason.is_empty(): return plan.reason
	var cells: Array[Vector2i] = []
	for rect: Rect2i in plan.rects:
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y): cells.append(Vector2i(x,y))
	return "" if _stamp(ctl,cells,62,"Brace",2 if style == 2 else 3) else "Owner refused the brace"

# Ballistic guide samples the same discrete gravity updates in groups of
# six. Swept chords are estimates, particularly on ricochet or moving terrain.
func _forecast(rig,at: Vector2,velocity: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([at])
	var bank := false
	for i in 11:
		var next := at + velocity*(6.0*STEP) + Vector2.DOWN*(65.0*21.0*STEP*STEP)
		var hit := _sweep(rig,at,next)
		velocity.y += 65.0*6.0*STEP
		if hit.is_empty():
			at = next
		else:
			at = hit.position + hit.normal*0.65
			if selected != BOUNCE or bank:
				points.append(at)
				break
			bank = true
			velocity = velocity.bounce(hit.normal)*0.91
		points.append(at)
	return points

func _guide(ctl,gear) -> void:
	preview = {}
	if not guide_on or drone or gear.state != "held" or not gear._pending.is_empty() or stock[selected]==0: return
	if gear.usable_index != Catalog.index_for(&"seed_pod") or gear._deadline <= gear._tick: return
	var rig = gear._rig
	var aim: Vector2 = gear._requested_aim.normalized()
	if aim.is_zero_approx(): return
	if selected == BEAM:
		preview = _plan(ctl,rig,rig.centre(),aim,brace)
	elif selected != DRONE:
		if selected == SEED and not rig._support.is_empty(): return
		preview = {"paths":[],"kind":selected}
		for i in ([-1,0,1] if selected == SPLIT else [0]):
			var v := _launch_velocity(selected,i,aim,rig._velocities[0])
			preview.paths.append(_forecast(rig,rig.centre(),v))

static func _launch_velocity(kind: int,i: int,aim: Vector2,pilot_velocity: Vector2) -> Vector2:
	var direction := Vector2.DOWN if kind == SEED else aim.rotated(i * 0.19)
	return pilot_velocity + direction * SPEED[kind]

func _stamp(ctl,cells: Array[Vector2i],material: int,label: String,width: int = 3) -> bool:
	if cells.is_empty():
		message = "No free cells"
		return false
	var result: Dictionary = ctl._live_edit(func() -> Dictionary:
		return ctl.material.place_salvage(cells,material),label)
	_record(cells[0],width,result,label,BEAM if label == "Brace" else SEED)
	return result.get("accepted",false)
