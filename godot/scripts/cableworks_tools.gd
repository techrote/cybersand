extends RefCounted

# Only the shared Structures owner services this equipment attachment. Its
# request uses the physical mount's ordinary identity, edges, lease and cost.
const Catalog = preload("res://scripts/usable_catalog.gd")
const TOOLS := ["Seed Pod", "Bounce Canister", "Split Charge", "Tunnel Drone", "Brace Beam", "Sunfall"]
enum { SEED, BOUNCE, SPLIT, DRONE, BEAM, SUNFALL }
const BRACES := ["Post 24","Stub 12","Span 36","Elbow −","Elbow +"]
const STEP := 1.0 / 60.0
const LIMIT := 8
const INK := [Color("abff6e"), Color("ffe883"), Color("ff845b"), Color("87efff"), Color("6dfdd3"), Color("fff3cb")]
var shots: Array[Dictionary] = []
var stock := [ -1, 8, 6, 3, 10, 1 ]
var selected := 0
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
	return count + message

func cue() -> Dictionary:
	return {"shots":shots.duplicate(true), "flash":flash.duplicate(), "drone":drone}

func pilot(command: Dictionary) -> void:
	var next: int = command.get("cw_tool",selected)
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

func _use(ctl,rig,request: Dictionary) -> String:
	var kind: int = request.kind
	if stock[kind] == 0: return "Empty · restore start to restock"
	var origin: Vector2 = request.origin
	var aim: Vector2 = request.direction
	if aim.is_zero_approx(): return "Aim first"
	if kind == BEAM: return _brace(ctl,rig,origin,aim)
	if shots.size() + (3 if kind == SPLIT else 1) > LIMIT: return "Wait for impact"
	var base: Dictionary = Catalog.entry(Catalog.index_for(&"seed_pod"))
	var speed := [12.0,116.0,113.0,44.0,0.0,142.0]
	for i in ([-1,0,1] if kind == SPLIT else [0]):
		var direction: Vector2 = Vector2.DOWN if kind == SEED else aim.rotated(i * 0.19)
		var motion: Vector2 = request.velocity + direction * speed[kind]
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

func _brace(ctl,rig,origin: Vector2,aim: Vector2) -> String:
	var hit := _sweep(rig,origin,origin + aim * 96.0)
	if hit.is_empty() or not rig._static_hit(hit): return "Aim at a fixed face within 96"
	var step := Vector2i(Vector2(hit.normal).round())
	if abs(step.x)+abs(step.y) != 1: return "Choose a flat face"
	var side := Vector2i(-step.y,step.x)
	var root := Vector2i((Vector2(hit.position) + hit.normal * 0.5).floor())
	var cells: Array[Vector2i] = []
	for i in 24:
		for j in range(-1,2):
			var point := root + step*i + side*j
			if not _empty(ctl.material,point): return "Need 24 × 3 clear cells"
			cells.append(point)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24,3) if step.x else Vector2(3,24)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0,Vector2(root) + Vector2(0.5,0.5) + Vector2(step)*11.5)
	query.margin = 0.0
	shape.size -= Vector2(0.1,0.1)
	if not rig.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty(): return "Occupied · move clear"
	return "" if _stamp(ctl,cells,62,"Brace") else "Owner refused the brace"

func _stamp(ctl,cells: Array[Vector2i],material: int,label: String) -> bool:
	if cells.is_empty():
		message = "No free cells"
		return false
	var result: Dictionary = ctl._live_edit(func() -> Dictionary:
		return ctl.material.place_salvage(cells,material),label)
	_record(cells[0],3,result,label,BEAM if label == "Brace" else SEED)
	return result.get("accepted",false)
