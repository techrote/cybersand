extends RefCounted

## Which joint of an authored building gives next. Plain numbers in, plain
## numbers out: it never touches a body, a cell or a clock of its own.
##
## A building is modules on joints. A joint either stands (the lower module
## carries the upper) or ties (a neighbour carries what the stands cannot). A
## tie that hangs works one way: the load needs its gantry, never the reverse.
## Every completed turn each held module passes its weight, and what it was just
## hit with, down to the joints it still has. A joint loaded past its rating
## yields a little every turn and lets go when nothing is left of it.
##
## This is an authored approximation of load, and it says so. What it decides is
## only WHEN a joint is cut. The cut is a real native cut, and from then on the
## pieces belong to the ordinary physics. With no first failure nothing is
## overloaded, and the building stands for ever.
const GROUND := "ground"
const YIELD := 0.045       # How much of an overloaded joint goes per turn, times its overload.
const IMPACT := 0.20       # Share of a blow that arrives as load. Floors flex; joints do not see all of it.
const IMPACT_FADE := 0.72  # What is left of a blow a turn later.
const FALL := 156.0/60.0   # Cells per second gained in one turn of free fall.

var modules := {}
var joints := {}
var order: Array = []      # Held modules, highest first.
var broken: Array = []     # {"joint","turn","why","stress"} in the order they went.
var turn := 0
var impact := IMPACT       # A show may say its floors are stiffer or softer.

static func build(data: Dictionary) -> RefCounted:
	var model: RefCounted = load("res://scripts/workbench_structure_model.gd").new()
	for row: Dictionary in data.modules:
		model.modules[str(row.id)] = {"id":str(row.id),"box":Rect2(row.box[0],row.box[1],row.box[2],row.box[3]),"mass":float(row.mass),
			"held":true,"load":0.0,"hit":0.0,"side":0.0,"rest":0.0}
	for row: Dictionary in data.joints:
		model.joints[str(row.id)] = {"id":str(row.id),"a":str(row.a),"b":str(row.b),"stand":str(row.get("kind","stand")) == "stand","hang":bool(row.get("hang",false)),
			"rating":float(row.rating),"whole":1.0,"left":1.0,"stress":0.0,"intact":true}
	model.order = model.modules.keys()
	model.order.sort_custom(func(p: String, q: String) -> bool:
		var a: Rect2 = model.modules[p].box
		var b: Rect2 = model.modules[q].box
		return a.position.y < b.position.y or (a.position.y == b.position.y and p < q))
	return model


## No two buildings are built alike. Another fall of the same tower has every
## joint a little stronger or weaker than drawn, never so weak that it falls by
## itself. Fall 0 is the drawing. The same number is the same building.
func vary(fall: int, spread: float = 0.09) -> void:
	if fall <= 0: return
	var chance := RandomNumberGenerator.new()
	chance.seed = hash("collapse %d" % fall)
	var names: Array = joints.keys()
	names.sort()
	for id: String in names: joints[id].rating *= 1.0+chance.randf_range(-spread,spread)


func _carrier(id: String) -> bool:
	return id == GROUND or (modules.has(id) and modules[id].held)


func supports(id: String, stand: bool) -> Array:
	return joints.values().filter(func(j: Dictionary) -> bool:
		return j.intact and j.stand == stand and ((j.a == id and _carrier(j.b)) or (not stand and not j.hang and j.b == id and _carrier(j.a))))


## A blow of momentum (cells of mass times cells per second lost in one turn)
## landing on a module. It arrives as extra load and fades over a few turns.
func strike(id: String, momentum: float) -> void:
	if modules.has(id) and modules[id].held: modules[id].hit += momentum/FALL*impact


## How much of a joint's own material is still there, 0 to 1. Acid and fire
## take cells; the rating goes with them.
func erode(id: String, whole: float) -> void:
	if joints.has(id): joints[id].whole = clampf(whole,0.0,1.0)


## One turn. Returns the joints that let go, worst first; the caller cuts them.
func advance() -> Array:
	turn += 1
	_carry()
	var gone: Array = []
	for id: String in joints:
		var joint: Dictionary = joints[id]
		if not joint.intact: continue
		if joint.whole <= 0.02: gone.append({"joint":id,"turn":turn,"why":"eaten through","stress":joint.stress})
		elif joint.stress > 1.0:
			joint.left -= YIELD*minf(joint.stress,8.0)
			if joint.left <= 0.0: gone.append({"joint":id,"turn":turn,"why":"struck" if _struck(joint) else "overloaded","stress":joint.stress})
	gone.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.stress > q.stress or (p.stress == q.stress and p.joint < q.joint))
	return gone


func _struck(joint: Dictionary) -> bool:
	for id: String in [joint.a,joint.b]:
		if modules.has(id) and modules[id].hit > modules[id].mass*0.5: return true
	return false


# Loads go down through stands in one sweep. What they cannot take goes sideways
# through ties, and the neighbour feels it from the next turn on: load moves
# through a frame, it does not appear everywhere at once.
func _carry() -> void:
	for id: String in joints: joints[id].stress = 0.0
	var passed := {}
	var sideways := {}
	for id: String in order:
		var module: Dictionary = modules[id]
		if not module.held: continue
		module.load = module.mass+module.rest+module.hit+module.side+float(passed.get(id,0.0))
		module.hit *= IMPACT_FADE
		var stands := supports(id,true)
		var ties := supports(id,false)
		var stand_room := _room(stands)
		var tie_room := _room(ties)
		if stand_room+tie_room <= 0.0: continue
		# Ties stay slack until the stands are full.
		var on_stands: float = minf(module.load,stand_room)
		var spare: float = module.load-on_stands
		if tie_room > 0.0 and spare > tie_room and stand_room > 0.0:
			on_stands += spare-tie_room # Nobody else can take it, so the stands are over their rating.
			spare = tie_room
		if tie_room <= 0.0: on_stands = module.load
		for joint: Dictionary in stands: _load(joint,on_stands*_rating(joint)/stand_room,passed,joint.b)
		if spare > 0.0 and tie_room > 0.0:
			for joint: Dictionary in ties: _load(joint,spare*_rating(joint)/tie_room,sideways,joint.b if joint.a == id else joint.a)
	for id: String in modules: modules[id].side = float(sideways.get(id,0.0))


func _load(joint: Dictionary, amount: float, into: Dictionary, carrier: String) -> void:
	joint.stress += amount/maxf(1.0,_rating(joint))
	if carrier != GROUND: into[carrier] = float(into.get(carrier,0.0))+amount


func _rating(joint: Dictionary) -> float:
	return joint.rating*joint.whole


func _room(list: Array) -> float:
	return list.reduce(func(sum: float, joint: Dictionary) -> float: return sum+_rating(joint),0.0)


## This joint has let go. Returns {"loose": modules nothing carries any more,
## "feet": columns that stood on one of those and now hang from what is above}.
func release(row: Dictionary) -> Dictionary:
	var joint: Dictionary = joints[row.joint]
	if not joint.intact: return {"loose":[],"feet":[]}
	joint.intact = false
	joint.stress = 0.0
	broken.append(row)
	return fall()


## A module is held while something carries it: a column with its foot on a held
## module, or a tie to one. A column cannot pull, so nothing hangs from the
## columns of the floor above. Losing one floor can free the next in the same
## breath; the ties decide how far that runs.
func fall() -> Dictionary:
	var out := {"loose":[],"feet":[]}
	var again := true
	while again:
		again = false
		var reached := {}
		var open: Array = [GROUND]
		while not open.is_empty():
			var at: String = open.pop_back()
			for joint: Dictionary in joints.values():
				if not joint.intact: continue
				var next: String = joint.a if joint.b == at else joint.b if joint.a == at and not joint.stand and not joint.hang else ""
				if next.is_empty() or next == GROUND or reached.has(next) or not modules[next].held: continue
				reached[next] = true
				open.append(next)
		for id: String in order:
			if not modules[id].held or reached.has(id): continue
			modules[id].held = false
			out.loose.append(id)
			for joint: Dictionary in joints.values():
				if not joint.intact: continue
				if joint.stand and joint.b == id:
					joint.intact = false
					out.feet.append(joint.id)
					again = true
				elif not joint.stand and (joint.a == id or joint.b == id): joint.intact = false
	return out


func held() -> int:
	return modules.values().filter(func(m: Dictionary) -> bool: return m.held).size()


func worst() -> Dictionary:
	var top := {}
	for joint: Dictionary in joints.values():
		if joint.intact and (top.is_empty() or joint.stress > top.stress): top = joint
	return top
