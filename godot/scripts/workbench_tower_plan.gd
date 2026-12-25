extends RefCounted

## Towers put together from a library of themed floors. A plan is a small table
## an artist can edit and a start can carry; compose() turns it into cells, room
## boxes, joints and what each joint has to bear. The same plan always gives the
## same tower. Nothing here touches a World, a body or a clock.
##
## plan: {"version":1, "name", "width", "stacks":[{"x","open":"right"|"left","low":bool,"floors":[ids, ground first],"crown":id}],
##         "bunkers":[ids, the upper first]} in each stack, "bridges":[{"from":stack,"to":stack,"floor":n, one past the last for roof to roof,"loads":[ids]}], "street":"dry"|"canal", "goal":{...}}
const FILE := "res://data/collapse/floors.json"
const PLANS := "res://data/collapse/towers.json"
static var STRUCTURAL: Array = Array(ClassDB.class_call_static("CyberNativeCellWorld","structural_materials"))
const LOOK := 256                    # paint value = material + look*LOOK
const JOINT := 63+31*LOOK            # signal orange: what is meant to give
const LEG := 58+4*LOOK
const STREET := 58+2*LOOK
const APRON := 58
const ROCK := 40+16*LOOK
const DEEP := 40+17*LOOK
const RAIL := 62+7*LOOK
const LAMP := 72+28*LOOK
const WATER := 3
const DEPTH := 96                    # rows from the street down
const SKY := 40                      # free rows over the tallest crown
const HALF := 17                     # a low stack sits half a room lower, so a leap across the shaft is half a floor
const SHAFT := 48
const LONGEST := 320                 # cells a bridge may span
const CROWN_LEG := 8
const SAFETY := 1.32
const MOST_STACKS := 6
const MOST_FLOORS := 12
const MOST_BUNKERS := 2
const MOST_LOADS := 5
const DROPS: Array[int] = [22,46,30,58,38] # how far down each load hangs
const LEDGE := 14
const MOST_MODULES := 40
const SIDE := 1024                   # Structures takes canvases up to this.
const GOALS: Array[String] = ["free","climb","fell","escape"]

static var _library: Dictionary = {}

static func library() -> Dictionary:
	if not _library.is_empty(): return _library
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not row is Dictionary or row.get("format") != "cybersand-tower-floors" or int(row.get("version",0)) != 1: return {}
	var raw := FileAccess.get_file_as_bytes(FILE.get_base_dir().path_join(str(row.play.file)+".play")).decompress(int(row.play.bytes),FileAccess.COMPRESSION_DEFLATE)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	if not raw.is_empty(): digest.update(raw)
	if raw.size() != int(row.play.bytes) or digest.finish().hex_encode() != str(row.play.sha256): return {}
	row["cells"] = raw
	row["at"] = {}
	for i: int in row.floors.size(): row.at[str(row.floors[i].id)] = i
	_library = row
	return row


static func floor_row(id: String) -> Dictionary:
	var lib := library()
	return lib.floors[lib.at[id]] if not lib.is_empty() and lib.at.has(id) else {}


static func kind(row: Dictionary) -> String:
	return str(row.get("kind",""))


static func presets() -> Array:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLANS))
	return row.plans if row is Dictionary and row.get("format") == "cybersand-towers" and int(row.get("version",0)) == 1 else []


static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and value == floorf(value))) and value >= low and value <= high


## What is wrong with a plan, in words, or nothing.
static func problem(plan: Variant) -> String:
	if not plan is Dictionary or not _whole(plan.get("version"),1,1): return "This tower plan is from another version."
	for key: Variant in plan: if not key is String or key not in ["version","name","width","stacks","bridges","street","goal"]: return "This tower plan has a field nobody knows."
	if not plan.get("name","") is String or str(plan.get("name","")).length() > 40: return "A tower's name is up to 40 letters."
	if library().is_empty(): return "The tower floor library is missing or damaged."
	if not _whole(plan.get("width"),512,SIDE) or int(plan.width)%64 != 0: return "The lot is 512 to 1024 cells wide, in steps of 64."
	if str(plan.get("street","dry")) not in ["dry","canal"]: return "The street is dry or a canal."
	var stacks: Variant = plan.get("stacks")
	if not stacks is Array or stacks.is_empty() or stacks.size() > MOST_STACKS: return "A lot holds 1 to %d stacks." % MOST_STACKS
	var modules := 0
	var spans: Array = []
	for stack: Variant in stacks:
		if not stack is Dictionary: return "A stack is damaged."
		for key: Variant in stack: if key not in ["x","open","low","floors","crown","bunkers"]: return "A stack has a field nobody knows."
		if not _whole(stack.get("x"),16,int(plan.width)-136): return "A stack has to stand on the lot, 16 cells from its edge."
		if str(stack.get("open","")) not in ["left","right"] or not stack.get("low",false) is bool: return "A stack opens to the left or the right."
		var floors: Variant = stack.get("floors")
		if not floors is Array or floors.is_empty() or floors.size() > MOST_FLOORS: return "A stack has 1 to %d floors." % MOST_FLOORS
		for id: Variant in floors: if not id is String or kind(floor_row(id)) != "floor": return "There is no such floor: "+str(id)
		var top: Variant = stack.get("crown","")
		if not top is String or (top != "" and kind(floor_row(top)) != "crown"): return "There is no such roof: "+str(top)
		var bunkers: Variant = stack.get("bunkers",[])
		if not bunkers is Array or bunkers.size() > MOST_BUNKERS: return "A stack has up to %d bunkers under it." % MOST_BUNKERS
		for id: Variant in bunkers: if not id is String or kind(floor_row(id)) != "bunker": return "There is no such bunker: "+str(id)
		modules += floors.size()+int(top != "")
		for span: Array in spans: if int(stack.x) < span[1] and int(stack.x)+120 > span[0]: return "Two stacks stand in the same place."
		spans.append([int(stack.x),int(stack.x)+120])
	var bridges: Variant = plan.get("bridges",[])
	if not bridges is Array or bridges.size() > MOST_STACKS: return "A lot has up to %d bridges." % MOST_STACKS
	for row: Variant in bridges:
		if not row is Dictionary or not _whole(row.get("from"),0,stacks.size()-1) or not _whole(row.get("to"),0,stacks.size()-1): return "A bridge joins two stacks."
		for key: Variant in row: if key not in ["from","to","floor","loads"]: return "A bridge has a field nobody knows."
		if not _whole(row.get("floor"),0,stacks[int(row.from)].floors.size()): return "A bridge starts from a floor that is there, or from the roof."
		if int(row.floor) == stacks[int(row.from)].floors.size() and (str(stacks[int(row.from)].get("crown","")) != "" or str(stacks[int(row.to)].get("crown","")) != ""): return "A gantry from roof to roof needs both roofs empty."
		var loads: Variant = row.get("loads",[])
		if not loads is Array or loads.size() > MOST_LOADS: return "A gantry carries up to %d loads." % MOST_LOADS
		for id: Variant in loads: if not id is String or kind(floor_row(id)) != "load": return "There is no such load: "+str(id)
		modules += loads.size()
		var a: Dictionary = stacks[int(row.from)]
		var b: Dictionary = stacks[int(row.to)]
		var gap := int(b.x)-int(a.x)-120
		if a.open != "left" or b.open != "right" or gap < 24 or gap > LONGEST: return "A bridge runs from the back of one stack to the back of the next, 24 to %d cells." % LONGEST
		if loads.size()*62 > gap: return "That gantry is too short for its loads: each needs 62 cells."
	modules += bridges.size()
	if modules > MOST_MODULES: return "That is %d rooms, roofs and bridges. A lot holds %d." % [modules,MOST_MODULES]
	if height(plan) > SIDE: return "That is too tall: the lot is 1024 cells high."
	for row: Dictionary in bridges:
		var y := _deck(0,stacks[int(row.from)],stacks[int(row.to)],int(row.floor))
		if _meets(0,stacks[int(row.from)],y) < 0 or _meets(0,stacks[int(row.to)],y) < 0: return "A bridge would miss the next stack: %s." % ("the two roofs have to be within half a floor" if int(row.floor) == stacks[int(row.from)].floors.size() else "it is not that tall")
	var goal: Variant = plan.get("goal",{"kind":"free"})
	if not goal is Dictionary or str(goal.get("kind","")) not in GOALS: return "Goals are "+", ".join(GOALS)+"."
	for key: Variant in goal: if key not in ["kind","charges","share","fuse","rider"]: return "The goal has a field nobody knows."
	if not _whole(goal.get("charges",4),0,24) or not _whole(goal.get("share",80),10,100) or not _whole(goal.get("fuse",6),0,120): return "Charges are 0 to 24, the share 10 to 100, the fuse 0 to 120 seconds."
	if not goal.get("rider","") is String: return "The rider is a machine's name."
	return ""


## Whole numbers again after JSON, in a fixed order, so that equal plans save alike.
static func canonical(plan: Dictionary) -> Dictionary:
	var out := {"version":1,"name":str(plan.get("name","")),"width":int(plan.width),"street":str(plan.get("street","dry")),"stacks":[],"bridges":[],"goal":{}}
	for stack: Dictionary in plan.stacks:
		out.stacks.append({"x":int(stack.x),"open":str(stack.open),"low":bool(stack.get("low",false)),"floors":stack.floors.map(func(id: Variant) -> String: return str(id)),"crown":str(stack.get("crown","")),"bunkers":stack.get("bunkers",[]).map(func(id: Variant) -> String: return str(id))})
	for row: Dictionary in plan.get("bridges",[]): out.bridges.append({"from":int(row.from),"to":int(row.to),"floor":int(row.floor),"loads":row.get("loads",[]).map(func(id: Variant) -> String: return str(id))})
	var goal: Dictionary = plan.get("goal",{"kind":"free"})
	out.goal = {"kind":str(goal.kind),"charges":int(goal.get("charges",4)),"share":int(goal.get("share",80)),"fuse":int(goal.get("fuse",6)),"rider":str(goal.get("rider",""))}
	return out


static func pitch() -> int:
	return int(library().box)+int(library().open)


static func height(plan: Dictionary) -> int:
	var most := 0
	for stack: Dictionary in plan.stacks:
		var tall: int = stack.floors.size()*pitch()
		if str(stack.get("crown","")) != "": tall += CROWN_LEG-int(floor_row(stack.crown).box[1])
		most = maxi(most,tall)
	return maxi(512,ceili((most+SKY+DEPTH)/64.0)*64)


## Row of the top slab of floor k.
static func slab(ground: int, stack: Dictionary, k: int) -> int:
	return ground-pitch()*(k+1)+(HALF if stack.get("low",false) else 0)


static func compose(plan: Dictionary) -> Dictionary:
	var lib := library()
	var extent := Vector2i(int(plan.width),height(plan))
	var ground: int = extent.y-DEPTH
	var sheet := PackedInt32Array()
	sheet.resize(extent.x*extent.y)
	_street(sheet,extent,ground,plan)
	for stack: Dictionary in plan.stacks: _bunkers(sheet,extent,ground,stack)
	for stack: Dictionary in plan.stacks: _pit(sheet,extent,ground,plan,stack)
	var modules: Array = []
	var joints: Array = []
	var tops: Array = []
	for i: int in plan.stacks.size():
		var stack: Dictionary = plan.stacks[i]
		var mirrored: bool = stack.open == "left"
		var x0 := int(stack.x)
		for k: int in stack.floors.size():
			var row := floor_row(stack.floors[k])
			var y := slab(ground,stack,k)
			var id := "s%df%d" % [i,k]
			_stamp(sheet,extent,int(lib.at[row.id]),x0,y-int(lib.tall),mirrored)
			modules.append(_module(id,row,x0,y,mirrored,k))
			var foot: int = y+int(lib.box)
			var end: int = ground if k == 0 else slab(ground,stack,k-1)
			for n: int in lib.legs.size():
				var at := int(lib.legs[n])
				var x := x0+(120-at-int(lib.leg) if mirrored else at)
				_rect(sheet,extent,Rect2i(x,foot,int(lib.leg),end-foot),LEG)
				_rect(sheet,extent,Rect2i(x,foot,int(lib.leg),2),JOINT)
				_rect(sheet,extent,Rect2i(x,end-2,int(lib.leg),2),JOINT)
				joints.append({"id":"%s.%d" % [id,n],"a":id,"b":"ground" if k == 0 else "s%df%d" % [i,k-1],"kind":"stand","cells":[[x,foot,int(lib.leg),end-foot]]})
		tops.append(slab(ground,stack,stack.floors.size()-1))
		if str(stack.get("crown","")) != "":
			var row := floor_row(stack.crown)
			var id := "s%dtop" % i
			var y: int = tops[i]-CROWN_LEG
			_stamp(sheet,extent,int(lib.at[row.id]),x0,y-int(lib.tall),mirrored)
			modules.append(_module(id,row,x0,y,mirrored,-1))
			for n: int in 2:
				var wide := int(row.feet[n][1])
				var x := x0+(120-int(row.feet[n][0])-wide if mirrored else int(row.feet[n][0]))
				_rect(sheet,extent,Rect2i(x,y,wide,CROWN_LEG),JOINT)
				joints.append({"id":"%s.%d" % [id,n],"a":id,"b":"s%df%d" % [i,stack.floors.size()-1],"kind":"stand","cells":[[x,y,wide,CROWN_LEG]]})
	for i: int in plan.get("bridges",[]).size(): _bridge(sheet,extent,ground,plan,plan.bridges[i],i,modules,joints)
	_rate(modules,joints)
	var raw := PackedByteArray()
	raw.resize(sheet.size()*2)
	for i: int in sheet.size(): if sheet[i] != 0: raw.encode_u16(i*2,sheet[i])
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(raw)
	return {"title":str(plan.get("name","")),"extent":[extent.x,extent.y],"ground":ground,"modules":modules,"joints":joints,"tops":tops,
		"sheet":{"schema":1,"extent":extent,"cells":raw,"sha256":digest.finish().hex_encode()}}


static func _module(id: String, row: Dictionary, x0: int, y: int, mirrored: bool, k: int) -> Dictionary:
	var box: Array = row.box
	var x: int = x0+(120-int(box[0])-int(box[2]) if mirrored else int(box[0]))
	var out := {"id":id,"floor":row.id,"name":str(row.name)+(" · floor %d" % (k+1) if k >= 0 else ""),"box":[x,y+int(box[1]),int(box[2]),int(box[3])],"mass":int(row.mass)}
	var top: int = y+int(box[1])
	var tall: int = int(box[3])
	out["cracks"] = [[[x0+59,top,2,tall]],[[x0+30,top,2,tall],[x0+90,top,2,tall]]]
	if k >= 0: out["crush"] = [[x0,y+int(library().slab),120,2]]
	return out


## The floor of a stack that a beam at row y would run into, or -1.
static func _meets(ground: int, stack: Dictionary, y: int) -> int:
	for k: int in stack.floors.size(): if slab(ground,stack,k) <= y and slab(ground,stack,k)+int(library().box) >= y+5: return k
	return -1


## Row a bridge lies on. From roof to roof that is the lower one, half a floor below the other.
static func _deck(ground: int, a: Dictionary, b: Dictionary, k: int) -> int:
	if k == a.floors.size(): return maxi(slab(ground,a,k-1),slab(ground,b,b.floors.size()-1))
	return slab(ground,a,k)+int(library().box)-int(library().slab)


static func _bridge(sheet: PackedInt32Array, extent: Vector2i, ground: int, plan: Dictionary, row: Dictionary, index: int, modules: Array, joints: Array) -> void:
	var a: Dictionary = plan.stacks[int(row.from)]
	var b: Dictionary = plan.stacks[int(row.to)]
	var roof: bool = int(row.floor) == a.floors.size()
	var y := _deck(ground,a,b,int(row.floor))
	var from := _meets(ground,a,y)
	var to := _meets(ground,b,y)
	var x := int(a.x)+120
	var wide := int(b.x)-x
	var id := "b%d" % index
	_rect(sheet,extent,Rect2i(x,y,4,5),JOINT)
	_rect(sheet,extent,Rect2i(x+wide-4,y,4,5),JOINT)
	_rect(sheet,extent,Rect2i(x+4,y,wide-8,5),STREET)
	var top := y
	if roof: # A walkway with a girder under it.
		_rect(sheet,extent,Rect2i(x+4,y+5,wide-8,2),JOINT)
		_rect(sheet,extent,Rect2i(x+4,y+13,wide-8,2),JOINT)
		for q: int in range(x+4,x+wide-5,12): _rect(sheet,extent,Rect2i(q,y+7,2,6),JOINT)
	else:
		top = y-24
		_rect(sheet,extent,Rect2i(x+4,top,wide-8,3),RAIL)
		for q: int in range(x+4,x+wide-5,16): _rect(sheet,extent,Rect2i(q,y-21,2,21),RAIL)
		_rect(sheet,extent,Rect2i(x+wide-6,y-21,2,21),RAIL)
		for q: int in range(x+11,x+wide-14,32): _rect(sheet,extent,Rect2i(q,y-21,7,2),LAMP)
	var end: int = y+(15 if roof else 5)
	var mass := 0
	for yy: int in range(top,end): for xx: int in range(x+4,x+wide-4): if sheet[yy*extent.x+xx]%LOOK in STRUCTURAL: mass += 1
	var tall := end-top
	modules.append({"id":id,"floor":"","name":"Gantry" if roof else "Skybridge","box":[x+4,top,wide-8,tall],"mass":mass,"cracks":[[[x+wide/2,top,2,tall]],[[x+wide/4,top,2,tall],[x+wide*3/4,top,2,tall]]]})
	joints.append({"id":id+".a","a":id,"b":"s%df%d" % [int(row.from),from],"kind":"tie","cells":[[x,y,4,5]]})
	joints.append({"id":id+".b","a":id,"b":"s%df%d" % [int(row.to),to],"kind":"tie","cells":[[x+wide-4,y,4,5]]})
	var loads: Array = row.get("loads",[])
	for n: int in loads.size():
		var load := floor_row(loads[n])
		var box: Array = load.box
		var middle: int = x+wide*(2*n+1)/(2*loads.size())
		var x0: int = middle-60
		var hung: int = mini(end+DROPS[n],ground-int(box[3])-8)
		var name_ := "%sl%d" % [id,n]
		_stamp(sheet,extent,int(library().at[load.id]),x0,hung-int(library().tall),false)
		modules.append({"id":name_,"floor":load.id,"name":str(load.name),"box":[x0+int(box[0]),hung,int(box[2]),int(box[3])],"mass":int(load.mass),"cracks":[[[middle-1,hung,2,int(box[3])]]]})
		for side: int in 2:
			var q: int = x0+int(box[0])+(6 if side == 0 else int(box[2])-9)
			_rect(sheet,extent,Rect2i(q,end,3,hung-end),RAIL)
			_rect(sheet,extent,Rect2i(q,end,3,2),JOINT)
			_rect(sheet,extent,Rect2i(q,hung-2,3,2),JOINT)
			joints.append({"id":"%s.%d" % [name_,side],"a":name_,"b":id,"kind":"tie","hang":true,"cells":[[q,end,3,hung-end]]})


## Row of the ceiling slab of bunker j. Its floor is 34 rows further down.
static func bunker(ground: int, stack: Dictionary, j: int) -> int:
	return ground+34*j+(HALF if stack.get("low",false) else 0)


static func _bunkers(sheet: PackedInt32Array, extent: Vector2i, ground: int, stack: Dictionary) -> void:
	var lib := library()
	for j: int in stack.get("bunkers",[]).size():
		var y := bunker(ground,stack,j)
		_rect(sheet,extent,Rect2i(int(stack.x),y+int(lib.slab),120,int(lib.box)-2*int(lib.slab)),0)
		_stamp(sheet,extent,int(lib.at[stack.bunkers[j]]),int(stack.x),y-int(lib.tall),stack.open == "left")


# The shaft goes on down past the bunkers. Where a leap of half a floor would
# find only rock, a ledge is let into it.
static func _pit(sheet: PackedInt32Array, extent: Vector2i, ground: int, plan: Dictionary, stack: Dictionary) -> void:
	var count: int = stack.get("bunkers",[]).size()
	if count == 0: return
	var right: bool = stack.open == "right"
	var x: int = int(stack.x)+120 if right else int(stack.x)-SHAFT
	var deep := bunker(ground,stack,count-1)+34
	var across: Array = plan.stacks.filter(func(s: Dictionary) -> bool: return s.open != stack.open and (int(s.x) == int(stack.x)+120+SHAFT if right else int(s.x)+120+SHAFT == int(stack.x)))
	var floors := {}
	for own: bool in [true,false]:
		var side: Dictionary = stack if own else across[0] if not across.is_empty() else {}
		for j: int in side.get("bunkers",[]).size():
			floors[bunker(ground,side,j)+34-ground] = true
			deep = maxi(deep,bunker(ground,side,j)+34)
	_rect(sheet,extent,Rect2i(x,ground,SHAFT,deep-ground),0)
	_rect(sheet,extent,Rect2i(x,deep,SHAFT,3),STREET)
	# Rows at odd halves belong to the low side of the shaft, even ones to the other.
	var low_right: bool = right != bool(stack.get("low",false))
	for step: int in range(HALF,deep-ground,HALF):
		if floors.has(step): continue
		var on_right: bool = low_right if (step/HALF)%2 == 1 else not low_right
		_rect(sheet,extent,Rect2i(x+SHAFT-LEDGE if on_right else x,ground+step,LEDGE,4),STREET)


# Ground that never breaks: rock out to the edge of the World, with a street on it.
static func _street(sheet: PackedInt32Array, extent: Vector2i, ground: int, plan: Dictionary) -> void:
	for y: int in range(ground,extent.y):
		var paint := STREET if y < ground+2 else APRON if y < ground+8 else ROCK
		for x: int in extent.x: sheet[y*extent.x+x] = DEEP if paint == ROCK and (hash(Vector2i(x/11,(y+x/23)/9))&7) < 3 else paint
	var free: Array = [] # stretches of street no stack stands on
	var from := 12
	var spans: Array = plan.stacks.map(func(s: Dictionary) -> int: return int(s.x))
	spans.sort()
	for x: int in spans:
		if x-from >= 70: free.append([from,x])
		from = x+120
	if extent.x-12-from >= 70: free.append([from,extent.x-12])
	for span: Array in free:
		if str(plan.get("street","dry")) == "canal":
			_rect(sheet,extent,Rect2i(span[0]+10,ground,span[1]-span[0]-20,44),0)
			_rect(sheet,extent,Rect2i(span[0]+10,ground+6,span[1]-span[0]-20,38),WATER)


static func _rect(sheet: PackedInt32Array, extent: Vector2i, area: Rect2i, paint: int) -> void:
	area = area.intersection(Rect2i(Vector2i.ZERO,extent))
	for y: int in range(area.position.y,area.end.y): for x: int in range(area.position.x,area.end.x): sheet[y*extent.x+x] = paint


static func _stamp(sheet: PackedInt32Array, extent: Vector2i, index: int, x0: int, y0: int, mirrored: bool) -> void:
	var lib := library()
	var wide := int(lib.cell[0])
	var tall := int(lib.cell[1])
	var raw: PackedByteArray = lib.cells
	var at := index*wide*tall*2
	for y: int in tall:
		if y0+y < 0 or y0+y >= extent.y:
			at += wide*2
			continue
		var row := (y0+y)*extent.x+x0
		for x: int in wide:
			var paint := raw.decode_u16(at)
			at += 2
			if paint != 0: sheet[row+(wide-1-x if mirrored else x)] = paint


# Each joint carries its share of the weight above it, with SAFETY to spare. So
# the tower stands until something is taken away.
static func _rate(modules: Array, joints: Array) -> void:
	var load := {}
	for module: Dictionary in modules: load[module.id] = float(module.mass)
	var down: Array = modules.duplicate()
	down.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.box[1] < q.box[1] or (p.box[1] == q.box[1] and p.id < q.id))
	# What hangs weighs on its gantry, and a gantry on the floors at its ends.
	for hung: bool in [true,false]:
		for joint: Dictionary in joints:
			if joint.kind != "tie" or bool(joint.get("hang",false)) != hung: continue
			joint["rating"] = roundi(float(load[joint.a])*SAFETY*0.8)
			load[joint.b] += load[joint.a]*0.5
	for module: Dictionary in down:
		var legs: Array = joints.filter(func(j: Dictionary) -> bool: return j.a == module.id and j.kind == "stand")
		var wide := 0
		for joint: Dictionary in legs: wide += int(joint.cells[0][2])
		for joint: Dictionary in legs:
			var share: float = load[module.id]*float(joint.cells[0][2])/wide
			joint["rating"] = roundi(share*SAFETY)
			if joint.b != "ground": load[joint.b] += share


## Structural cells in each module's box, for a World or a sheet: `get_cell(x, y)` gives the material.
static func masses(modules: Array, get_cell: Callable) -> Dictionary:
	var out := {}
	for module: Dictionary in modules:
		var count := 0
		for y: int in range(int(module.box[1]),int(module.box[1])+int(module.box[3])):
			for x: int in range(int(module.box[0]),int(module.box[0])+int(module.box[2])): if int(get_cell.call(x,y)) in STRUCTURAL: count += 1
		out[module.id] = count
	return out
