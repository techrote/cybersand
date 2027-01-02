extends RefCounted

## What a try is asked to do, and what it then saw. It runs in the disposable copy and nowhere
## else. It cuts the ties and opens the places the author named, once, a moment after play
## begins; the rest is watching. Every line it writes is something the World did, with the tick it
## was first seen on. It says nothing about what would have happened otherwise.
const Setup = preload("res://scripts/workbench_setup.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const MOST_ACTS := 6
const MOST_WATCH := 4
const MOST_EVENTS := 24
const SAMPLES := 400
const START := 12
const MOST_BODIES := 8
const WHAT := ["asked","tie","fell","rest","wet","dry","broke","clear","blocked"]

var wb: Control
var plan := {}
var events: Array = []
var watch: Array = []
var done := false
var _from := -1
var _next := 0
var _cuts: Array = []
var _acted := 0
var _ties := {}
var _fell := {}
var _sheet := {}                    # watch area -> the cells looked at
var _said := {}


static func fresh() -> Dictionary: return {"acts":[],"watch":[],"after":360,"back":false}


static func plan_ok(value: Variant, extent: Vector2i) -> bool:
	if not value is Dictionary or not Setup._keys(value,["acts","watch","after","back"]+(["view"] if value.has("view") else [])): return false
	if not value.acts is Array or value.acts.size() > MOST_ACTS or not value.watch is Array or value.watch.size() > MOST_WATCH: return false
	if not Setup._integer(value.after,60,3600) or not value.back is bool: return false
	for act: Variant in value.acts:
		if not act is Dictionary: return false
		if act.get("kind") == "cut":
			if not Setup._keys(act,["kind","id"]) or not act.id is String or act.id.length() > 64: return false
		elif act.get("kind") == "open":
			if not Setup._keys(act,["kind","box"]) or not act.box is Array or act.box.size() != 4 or not Setup.valid_finish_region(act.box,extent) or int(act.box[2])*int(act.box[3]) > 4096: return false
		else: return false
	for row: Variant in value.watch:
		if not row is Dictionary or not Setup._keys(row,["label","box"]) or not row.label is String or row.label.length() > 32 or not row.box is Array or row.box.size() != 4 or not Setup.valid_finish_region(row.box,extent): return false
	return not value.has("view") or (value.view is Array and value.view.size() == 4 and Setup.valid_finish_region(value.view,extent))


static func report_ok(value: Variant) -> bool:
	if not value is Dictionary or not Setup._keys(value,["events","watch","asked","done","bodies"]): return false
	if not value.events is Array or value.events.size() > MOST_EVENTS or not value.watch is Array or value.watch.size() > MOST_WATCH or not Setup._integer(value.asked,0,MOST_ACTS) or not Setup._integer(value.done,0,MOST_ACTS): return false
	for row: Variant in value.events:
		if not row is Array or row.size() != 3 or not Setup._integer(row[0],0,2147483647) or row[1] not in WHAT or not row[2] is String or row[2].length() > 64: return false
	if not value.bodies is Array or value.bodies.size() > MOST_BODIES: return false
	for row: Variant in value.bodies: if not row is Dictionary or not Setup._keys(row,["name","fell","across","down","still"]) or not row.name is String or row.name.length() > 64 or not row.fell is bool or not row.still is bool or not Setup._integer(row.across,-8192,8192) or not Setup._integer(row.down,-8192,8192): return false
	for row: Variant in value.watch:
		if not row is Dictionary or not Setup._keys(row,["label","of","wet","solid"]) or not row.label is String or row.label.length() > 32 or not Setup._integer(row.of,1,SAMPLES*4): return false
		for key: String in ["wet","solid"]: if not row[key] is Array or row[key].size() != 2 or not row[key].all(func(n: Variant) -> bool: return Setup._integer(n,0,SAMPLES*4)): return false
	return true


func _init(bench: Control, wanted: Dictionary) -> void:
	wb = bench
	plan = wanted


func _say(turn: int, what: String, name_: String) -> void: if events.size() < MOST_EVENTS: events.append([turn,what,name_.left(64)])


func _name(table: String, id: String) -> String:
	for row: Dictionary in wb.applied.get("structures",{}).get(table,[]): if row.id == id: return str(row.get("name",str(id).get_slice("~",0)))
	return id


## Once a frame while the copy plays. True when it has seen what it was asked to.
func step() -> bool:
	var ctl: Node = wb.host.workbench_mechanics
	if done or not wb.breakable.awake or not is_instance_valid(ctl) or not ctl.active(): return done
	if _from < 0:
		_from = ctl.completed_intervals
		for row: Dictionary in wb.applied.structures.joins if wb.applied.has("structures") else []: _ties[row.id] = true
		for row: Dictionary in plan.watch:
			var box := Structures.rect(row)
			var pace := maxi(1,ceili(sqrt(float(box.get_area())/SAMPLES)))
			var cells: Array[Vector2i] = []
			for y: int in range(box.position.y,box.end.y,pace): for x: int in range(box.position.x,box.end.x,pace): cells.append(Vector2i(x,y))
			_sheet[row.label] = cells
			var now := _count(row.label)
			watch.append({"label":row.label,"of":cells.size(),"wet":[now[0],now[0]],"solid":[now[1],now[1]]})
		for act: Dictionary in plan.acts: if act.kind == "open":
			var box := Structures.rect(act)
			for y: int in range(box.position.y,box.end.y,3): for x: int in range(box.position.x,box.end.x,3): _cuts.append(Vector2i(x,y))
	if wb.host.paused: wb.toggle_pause(); return false
	var turn: int = ctl.completed_intervals-_from
	if turn >= START and _acted < plan.acts.size():
		var act: Dictionary = plan.acts[_acted]
		if act.kind == "cut":
			if ctl.structures.cut_join(act.id):
				_say(turn,"asked","cut "+_name("joins",act.id))
				_ties[act.id] = false
				_acted += 1
			elif turn > START+120 or not ctl.structures._attached.get(act.id,false): _acted += 1
		else:
			var box := Structures.rect(act)
			for n: int in 24:
				if _cuts.is_empty() or not box.has_point(_cuts[0]): break
				var c: Vector2i = _cuts.pop_front()
				var hit: Dictionary = ctl.material.inspect(c)
				if int(hit.get("material",0)) != 0 and int(hit.get("material",0)) not in LIQUIDS: ctl.cut(c)
			if _cuts.is_empty() or not box.has_point(_cuts[0]):
				_say(turn,"asked","opened %d × %d" % [box.size.x,box.size.y])
				_acted += 1
	for id: String in _ties:
		if _ties[id] and not ctl.structures._attached.get(id,false):
			_ties[id] = false
			_say(turn,"tie",_name("joins",id))
	for front: Dictionary in wb.applied.get("structures",{}).get("foreground",[]):
		if _fell.has(front.id) or wb.foreground.state(front.id).get("phase","attached") == "attached": continue
		_fell[front.id] = true
		_say(turn,"fell",_name("foreground",front.id))
	if turn >= _next:
		_next = turn+10
		for body: Dictionary in _bodies():
			if body.fell and body.still and not _said.has("rest"+body.name):
				_said["rest"+body.name] = true
				_say(turn,"rest",body.name)
		for row: Dictionary in watch:
			var now := _count(row.label)
			row.wet[1] = now[0]
			row.solid[1] = now[1]
			_mark(turn,row,"wet",now[0] > row.wet[0]+maxi(3,row.of/20))
			_mark(turn,row,"dry",row.wet[0] > 8 and now[0]*2 < row.wet[0])
			_mark(turn,row,"broke",row.solid[0] > 8 and now[1]*10 < row.solid[0]*9)
			_mark(turn,row,"clear",row.solid[0] > 0 and now[1] == 0)
			_mark(turn,row,"blocked",now[1] > row.solid[0]+maxi(3,row.of/20))
	if plan.back and turn >= int(plan.after): done = true
	return done


func _mark(turn: int, row: Dictionary, what: String, on: bool) -> void:
	if not on or _said.has(what+row.label): return
	_said[what+row.label] = true
	_say(turn,what,row.label)


# Wet and solid cells among those looked at, where they are now and not where they were drawn.
func _count(label: String) -> Array:
	var out := [0,0]
	var material: RefCounted = wb.host.workbench_mechanics.material
	for c: Vector2i in _sheet[label]:
		var id := int(material.inspect(c).get("material",0))
		if id == 0: continue
		out[0 if id in LIQUIDS else 1] += 1
	return out


# Every hung piece: whether it came down, how far it is from where it hung, and whether it lies still.
func _bodies() -> Array:
	var out := []
	var material: RefCounted = wb.host.workbench_mechanics.material
	for front: Dictionary in wb.applied.get("structures",{}).get("foreground",[]):
		if not front.physical or out.size() >= MOST_BODIES: continue
		var row := {"name":_name("foreground",front.id).left(64),"fell":_fell.has(front.id),"across":0,"down":0,"still":true}
		var body := int(wb.foreground.state(front.id).get("body_id",0))
		var now: Dictionary = material.body_summary(body) if body > 0 else {}
		if not now.is_empty():
			# The middle of it, so that turning over is not taken for going somewhere.
			var half := Vector2(front.box[2],front.box[3])*0.5
			var at := Vector2(now.position_x,now.position_y)+half.rotated(now.rotation)-half-Vector2(front.box[0],front.box[1])
			row.across = clampi(roundi(at.x),-8192,8192)
			row.down = clampi(roundi(at.y),-8192,8192)
			row.still = now.sleeping or Vector2(now.vx,now.vy).length() < 1.0
		elif row.fell: row.still = false
		out.append(row)
	return out


func report() -> Dictionary: return {"events":events,"watch":watch,"asked":plan.acts.size(),"done":_acted,"bodies":_bodies()}


static func line(event: Array) -> String:
	return "%d  %s" % [event[0],{"asked":"you %s","tie":"%s let go","fell":"%s came down","rest":"%s lies still","wet":"liquid reached %s","dry":"%s ran dry","broke":"%s broke up","clear":"%s is clear","blocked":"something came into %s"}[event[1]] % event[2]]
