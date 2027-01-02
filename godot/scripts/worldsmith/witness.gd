extends RefCounted

## What a try is asked to do, and what it then saw. It runs in the disposable copy and nowhere
## else. It cuts the ties and opens the places the author named, once, a moment after play
## begins; the rest is watching. Every line it writes is something the World did, with the tick it
## was first seen on. It says nothing about what would have happened otherwise.
const Setup = preload("res://scripts/workbench_setup.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const MOST_ACTS := 12
const MOST_WATCH := 4
const MOST_EVENTS := 48
const SAMPLES := 400
const START := 12
const MOST_BODIES := 8
const DEVICES := ["valve","drain","nozzle"]
const MOST_WAIT := 3600
const LINE := 64                    # how many times along the way each place is noted
const MAP := 12288                  # cells looked at all over the map, before and after
const COUNTED := 256                # the largest side of a place whose water the World counts itself
const SUNK := 4.0                   # cells a machine may settle before it is said to have gone down
## What became of one thing asked for.
const CAME := ["done","partly","refused","missing","gone","waiting"]
const WHAT := ["asked","tie","fell","rest","wet","dry","broke","clear","blocked"]

var wb: Control
var plan := {}
var events: Array = []
var watch: Array = []
var acts: Array = []                # what became of each thing asked for, in the order of the plan
var lost := 0                       # things seen that the list had no room for
var turns := 0
var done := false
var _from := -1
var _next := 0
var _cuts: Array = []
var _had := -1                      # solid cells in the place being opened, before it was
var _acted := 0
var _ties := {}
var _fell := {}
var _sheet := {}                    # watch area -> the cells looked at
var _said := {}
var _due := START                   # the step the next thing is asked for on
var _told_ := 0                     # a device that was told, and has not answered yet
var _let := []                      # ties still to go of the piece that is being let go
var flow := {"drained":0,"fed":0,"trimmed":0}
var map := {}                       # {"pace","w","h","was","now"}: what each looked-at cell held
var _asked_for := -1                # the count of water that was asked for last
var _counted := {}


static func fresh() -> Dictionary: return {"acts":[],"watch":[],"after":360,"back":false}


static func plan_ok(value: Variant, extent: Vector2i) -> bool:
	if not value is Dictionary or not Setup._keys(value,["acts","watch","after","back"]+(["view"] if value.has("view") else [])): return false
	if not value.acts is Array or value.acts.size() > MOST_ACTS or not value.watch is Array or value.watch.size() > MOST_WATCH: return false
	if not Setup._integer(value.after,60,3600) or not value.back is bool: return false
	for act: Variant in value.acts:
		if not act is Dictionary or (act.has("wait") and not Setup._integer(act.wait,0,MOST_WAIT)): return false
		var keys: Array = {"cut":["id"],"piece":["id"],"open":["box"],"valve":["id" if act.has("id") else "box","open"],"drain":["open"],"nozzle":["open"]}.get(act.get("kind"),[])
		if keys.is_empty() or not Setup._keys(act,["kind"]+keys+(["wait"] if act.has("wait") else [])): return false
		if "id" in keys and (not act.id is String or act.id.is_empty() or act.id.length() > 64): return false
		if "open" in keys and not act.open is bool: return false
		if "box" in keys and (not act.box is Array or act.box.size() != 4 or not Setup.valid_finish_region(act.box,extent) or int(act.box[2])*int(act.box[3]) > 4096): return false
	for row: Variant in value.watch:
		if not row is Dictionary or not Setup._keys(row,["label","box"]) or not row.label is String or row.label.length() > 32 or not row.box is Array or row.box.size() != 4 or not Setup.valid_finish_region(row.box,extent): return false
	return not value.has("view") or (value.view is Array and value.view.size() == 4 and Setup.valid_finish_region(value.view,extent))


## A plan in the one form both versions are told apart by. Where the copy comes back to, and what
## it shows meanwhile, are no part of the experiment.
static func plan_id(value: Dictionary) -> String:
	var whole := func(box: Array) -> Array: return box.map(func(n: Variant) -> int: return int(n))
	var said := func(a: Dictionary) -> Array:
		var out := [a.kind]
		if a.has("id"): out.append(a.id)
		if a.has("box"): out.append(whole.call(a.box))
		if a.has("open"): out.append(bool(a.open))
		if int(a.get("wait",0)) > 0: out.append(int(a.wait))
		return out
	return JSON.stringify([value.acts.map(said),
		value.watch.map(func(w: Dictionary) -> Array: return [w.label,whole.call(w.box)]),int(value.after)]).sha256_text().left(32)


## Everything in a report goes by the name it has in the map's document, or by its place in the
## plan. What a reader calls it is worked out from the version it belongs to.
static func report_ok(value: Variant) -> bool:
	if not value is Dictionary or not Setup._keys(value,["plan","turns","ended","acts","events","lost","watch","hung","bodies","flow","map"]): return false
	if not value.plan is String or value.plan.length() != 32 or not value.plan.is_valid_hex_number() or not value.ended is bool: return false
	for key: String in ["turns","lost","hung"]: if not Setup._integer(value[key],0,2147483647): return false
	for part: Array in [["acts",MOST_ACTS],["events",MOST_EVENTS],["watch",MOST_WATCH],["bodies",MOST_BODIES]]:
		if not value[part[0]] is Array or value[part[0]].size() > part[1]: return false
	for row: Variant in value.acts: if not row is Dictionary or not Setup._keys(row,["what","turn","left"]) or row.what not in CAME or not Setup._integer(row.turn,0,2147483647) or not Setup._integer(row.left,0,4096): return false
	for row: Variant in value.events:
		if not row is Array or row.size() != 3 or not Setup._integer(row[0],0,2147483647) or row[1] not in WHAT or not row[2] is String or row[2].is_empty() or row[2].length() > 64: return false
	var ids := {}
	for row: Variant in value.bodies:
		if not row is Dictionary or not Setup._keys(row,["id","fell","across","down","still","seen"]) or not row.id is String or row.id.is_empty() or row.id.length() > 64 or ids.has(row.id): return false
		ids[row.id] = true
		if not [row.fell,row.still,row.seen].all(func(v: Variant) -> bool: return v is bool) or not Setup._integer(row.across,-8192,8192) or not Setup._integer(row.down,-8192,8192): return false
	if value.bodies.size() > int(value.hung): return false
	for row: Variant in value.watch:
		if not row is Dictionary or not Setup._keys(row,["of","wet","solid","water","line"]) or not Setup._integer(row.of,1,SAMPLES*4): return false
		if not row.water is Array or row.water.size() != 2 or not row.water.all(func(n: Variant) -> bool: return Setup._integer(n,-1,COUNTED*COUNTED)): return false
		if not row.line is Array or row.line.size() > LINE or not row.line.all(func(p: Variant) -> bool: return p is Array and p.size() == 3 and p.all(func(n: Variant) -> bool: return Setup._integer(n,0,2147483647))): return false
		for key: String in ["wet","solid"]: if not row[key] is Array or row[key].size() != 2 or not row[key].all(func(n: Variant) -> bool: return Setup._integer(n,0,SAMPLES*4)): return false
	if not Setup._keys(value.flow,["drained","fed","trimmed"]) or not value.flow.values().all(func(n: Variant) -> bool: return Setup._integer(n,0,2147483647)): return false
	if not value.map is Dictionary or (not value.map.is_empty() and (not Setup._keys(value.map,["pace","w","h","was","now"]) or not Setup._integer(value.map.pace,1,256) or not Setup._integer(value.map.w,1,MAP) or not Setup._integer(value.map.h,1,MAP) or int(value.map.w)*int(value.map.h) > MAP \
			or sheet(value.map,"was").is_empty() or sheet(value.map,"now").is_empty())): return false
	return true


## One of the two pictures of the whole map, a byte a looked-at cell: 0 open, 1 liquid, 2 solid.
static func sheet(m: Dictionary, key: String) -> PackedByteArray:
	if not m.get(key) is String or m[key].length() > MAP*2: return PackedByteArray()
	var raw := Marshalls.base64_to_raw(m[key])
	return raw.decompress(int(m.w)*int(m.h),FileAccess.COMPRESSION_DEFLATE) if not raw.is_empty() else PackedByteArray()


func _init(bench: Control, wanted: Dictionary) -> void:
	wb = bench
	plan = wanted
	acts = plan.acts.map(func(_a: Dictionary) -> Dictionary: return {"what":"waiting","turn":0,"left":0})


func _say(turn: int, what: String, which: String) -> void:
	if events.size() < MOST_EVENTS: events.append([turn,what,which])
	else: lost += 1


func _came(turn: int, what: String, left := 0) -> void:
	acts[_acted] = {"what":what,"turn":turn,"left":mini(left,4096)}
	if what in ["done","partly"]: _say(turn,"asked",str(_acted))
	_acted += 1
	_told_ = 0
	if _acted < plan.acts.size(): _due = turn+int(plan.acts[_acted].get("wait",0))


func _solid(box: Rect2i) -> int:
	var n := 0
	for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x):
		var id := int(wb.host.workbench_mechanics.material.inspect(Vector2i(x,y)).get("material",0))
		if id != 0 and id not in LIQUIDS: n += 1
	return n


func _liquids() -> Dictionary: return wb.host.tower_context.get("workbench_equipment",{})


# A device is told once and watched until it has done it. Only its own receipt says that it has.
func _work(act: Dictionary, turn: int) -> void:
	var now := _liquids()
	var config: Dictionary = wb.applied.get("equipment",{})
	var index := -1
	if act.kind == "valve":
		# By the piece it is a part of, which is the same one in every version, or by its place.
		var box: Array = act.get("box",[])
		for g: Dictionary in wb.applied.get("assemblies",[]): if g.id == act.get("id",""): for d: Dictionary in g.get("gear",[]): if d.kind == "valve": box = d.box
		for i: int in config.get("valves",[]).size(): if not box.is_empty() and Structures.rect({"box":config.valves[i]}) == Structures.rect({"box":box}): index = i
		if index < 0: _came(turn,"missing"); return
	elif config.get(act.kind,[]).is_empty(): _came(turn,"missing"); return
	if not now.get("configured",false) or int(now.get("serial",-1)) != wb.equipment.serial:
		if turn > _due+120: _came(turn,"refused")
		return
	var state: bool = now.valves[index].state == ("open" if act.open else "closed") if act.kind == "valve" else now[act.kind]["open" if act.kind == "drain" else "on"] == act.open
	if _told_ > 0 and state: _came(turn,"done"); return
	if _told_ == 0:
		var request := {"command":act.kind,"serial":wb.equipment.serial}
		if act.kind == "valve": request.merge({"index":index,"open":act.open})
		else: request["open" if act.kind == "drain" else "on"] = act.open
		if wb.host.workbench_equipment(request): _told_ = turn
	elif turn > _told_+180: _came(turn,"refused",int(now.valves[index].waiting) if index >= 0 else 0)


# Everything that holds a piece goes, one tie after another.
func _release(act: Dictionary, ctl: Node, turn: int) -> void:
	var row := {}
	for g: Dictionary in wb.applied.get("assemblies",[]): if g.id == act.id: row = g
	if row.is_empty() or row.ties.is_empty(): _came(turn,"missing"); return
	if _told_ == 0:
		_told_ = turn
		_let = row.ties.filter(func(id: String) -> bool: return ctl.structures._attached.get(id,false))
		if _let.is_empty(): _came(turn,"gone"); return
	for id: String in _let.duplicate():
		if ctl.structures.cut_join(id):
			_ties[id] = false
			_let.erase(id)
	if _let.is_empty(): _came(turn,"done")
	elif turn > _told_+120: _came(turn,"partly" if _let.size() < row.ties.size() else "refused",_let.size())


# The water in each place, as the World counts it itself. It answers with its next step.
func _count_water() -> void:
	var asked := {}
	for i: int in plan.watch.size():
		var box := Structures.rect(plan.watch[i])
		if box.size.x <= COUNTED and box.size.y <= COUNTED: asked[str(i)] = [box.position.x,box.position.y,box.size.x,box.size.y]
	if asked.is_empty() or not _liquids().get("configured",false): return
	if wb.host.workbench_equipment({"command":"observe","regions":asked,"observation":_asked_for+1}): _asked_for += 1


func _hear_water() -> void:
	var now := _liquids()
	if _asked_for < 0 or int(now.get("observation_serial",-1)) != _asked_for: return
	var got: Dictionary = now.get("observations",{})
	for i: int in watch.size():
		if not got.has(str(i)): continue
		var n := int(got[str(i)].water_cells)
		if watch[i].water[0] < 0: watch[i].water[0] = n
		watch[i].water[1] = n


func _look_all(key: String) -> void:
	var extent: Vector2i = Setup.extent_of(wb.applied)
	if map.is_empty():
		var pace := 1
		while ceili(extent.x/float(pace))*ceili(extent.y/float(pace)) > MAP: pace += 1
		map = {"pace":pace,"w":ceili(extent.x/float(pace)),"h":ceili(extent.y/float(pace)),"was":"","now":""}
	var raw := PackedByteArray()
	raw.resize(map.w*map.h)
	var material: RefCounted = wb.host.workbench_mechanics.material
	for y: int in map.h:
		for x: int in map.w:
			var id := int(material.inspect(Vector2i(mini(extent.x-1,x*map.pace+map.pace/2),mini(extent.y-1,y*map.pace+map.pace/2))).get("material",0))
			if id != 0: raw[y*map.w+x] = 1 if id in LIQUIDS else 2
	map[key] = Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))


## With a display the next step is already being worked out while this one is shown, and until it is
## in, no cell can be read or cut: every one would look empty. So it is taken in first.
func _at_rest(ctl: Node) -> bool: return ctl.settle_for_pause() and ctl.material._boundary()


## Once a frame while the copy plays. True when it has seen what it was asked to.
func step() -> bool:
	var ctl: Node = wb.host.workbench_mechanics
	if done or not wb.breakable.awake or not is_instance_valid(ctl) or not ctl.active(): return done
	if _from < 0:
		if not _at_rest(ctl): return false
		_from = ctl.completed_intervals
		for row: Dictionary in wb.applied.structures.joins if wb.applied.has("structures") else []: _ties[row.id] = true
		for i: int in plan.watch.size():
			var row: Dictionary = plan.watch[i]
			var box := Structures.rect(row)
			var pace := maxi(1,ceili(sqrt(float(box.get_area())/SAMPLES)))
			var cells: Array[Vector2i] = []
			for y: int in range(box.position.y,box.end.y,pace): for x: int in range(box.position.x,box.end.x,pace): cells.append(Vector2i(x,y))
			_sheet[i] = cells
			var now := _count(i)
			watch.append({"of":cells.size(),"wet":[now[0],now[0]],"solid":[now[1],now[1]],"water":[-1,-1],"line":[[0,now[0],now[1]]]})
		_look_all("was")
		_count_water()
		if not plan.acts.is_empty(): _due = START+int(plan.acts[0].get("wait",0))
		for act: Dictionary in plan.acts: if act.kind == "open":
			var box := Structures.rect(act)
			for y: int in range(box.position.y,box.end.y,3): for x: int in range(box.position.x,box.end.x,3): _cuts.append(Vector2i(x,y))
	if wb.host.paused: wb.toggle_pause(); return false
	var turn: int = ctl.completed_intervals-_from
	if turn >= _next or turn >= _due and _acted < plan.acts.size() or (plan.back and turn >= int(plan.after)):
		if not _at_rest(ctl): return false
		turn = ctl.completed_intervals-_from
	turns = turn
	if turn >= _due and _acted < plan.acts.size():
		var act: Dictionary = plan.acts[_acted]
		if act.kind == "cut":
			if ctl.structures.cut_join(act.id):
				_ties[act.id] = false
				_came(turn,"done")
			elif not _ties.has(act.id): _came(turn,"missing")
			elif not ctl.structures._attached.get(act.id,false): _came(turn,"gone")
			elif turn > _due+120: _came(turn,"refused")
		elif act.kind in DEVICES: _work(act,turn)
		elif act.kind == "piece": _release(act,ctl,turn)
		else:
			var box := Structures.rect(act)
			if _had < 0: _had = _solid(box)
			for n: int in 24:
				if _cuts.is_empty() or not box.has_point(_cuts[0]): break
				var c: Vector2i = _cuts.pop_front()
				var hit: Dictionary = ctl.material.inspect(c)
				if int(hit.get("material",0)) != 0 and int(hit.get("material",0)) not in LIQUIDS: ctl.cut(c)
			if _cuts.is_empty() or not box.has_point(_cuts[0]):
				var left := _solid(box)
				_came(turn,"missing" if _had == 0 else "done" if left == 0 else "partly" if left < _had else "refused",left)
				_had = -1
	for id: String in _ties:
		if _ties[id] and not ctl.structures._attached.get(id,false):
			_ties[id] = false
			_say(turn,"tie",id)
	for front: Dictionary in wb.applied.get("structures",{}).get("foreground",[]):
		if _fell.has(front.id) or wb.foreground.state(front.id).get("phase","attached") == "attached": continue
		_fell[front.id] = true
		_say(turn,"fell",front.id)
	if turn >= _next:
		_next = turn+10
		_hear_water()
		_count_water()
		var liquids := _liquids()
		var unit := maxi(1,int(liquids.get("water_unit",1)))
		if liquids.has("drain"): flow = {"drained":int(liquids.drain.drained_water)/unit,"fed":int(liquids.nozzle.injected_water)/unit,"trimmed":liquids.valves.reduce(func(a: int, v: Dictionary) -> int: return a+int(v.trimmed_water),0)/unit}
		var step_ := maxi(10,int(plan.after)/LINE)
		for actor: Dictionary in wb.applied.get("actors",[]):
			var id := "crew:%d" % int(actor.id)
			if _fell.has(id) or _gone(actor).y <= SUNK: continue
			_fell[id] = true
			_say(turn,"fell",id)
		for body: Dictionary in _bodies():
			if body.fell and body.still and not _said.has(["rest",body.id]):
				_said[["rest",body.id]] = true
				_say(turn,"rest",body.id)
		for i: int in watch.size():
			var row: Dictionary = watch[i]
			var now := _count(i)
			row.wet[1] = now[0]
			row.solid[1] = now[1]
			if turn >= row.line[-1][0]+step_ and row.line.size() < LINE: row.line.append([turn,now[0],now[1]])
			_mark(turn,i,"wet",now[0] > row.wet[0]+maxi(3,row.of/20))
			_mark(turn,i,"dry",row.wet[0] > 8 and now[0]*2 < row.wet[0])
			_mark(turn,i,"broke",row.solid[0] > 8 and now[1]*10 < row.solid[0]*9)
			_mark(turn,i,"clear",row.solid[0] > 0 and now[1] == 0)
			_mark(turn,i,"blocked",now[1] > row.solid[0]+maxi(3,row.of/20))
	if plan.back and turn >= int(plan.after):
		if map.get("now","") == "": _look_all("now")
		done = true
	return done


func _mark(turn: int, i: int, what: String, on: bool) -> void:
	if not on or _said.has([what,i]): return
	_said[[what,i]] = true
	_say(turn,what,str(i))


# Wet and solid cells among those looked at, where they are now and not where they were drawn.
func _count(i: int) -> Array:
	var out := [0,0]
	var material: RefCounted = wb.host.workbench_mechanics.material
	for c: Vector2i in _sheet[i]:
		var id := int(material.inspect(c).get("material",0))
		if id == 0: continue
		out[0 if id in LIQUIDS else 1] += 1
	return out


# Every hung piece that has a body: whether it came down, how far it is from where it hung, and
# whether it lies still. Those that came down are written first when there is no room for all.
func _bodies() -> Array:
	var out := []
	var material: RefCounted = wb.host.workbench_mechanics.material
	var hung := _hung()
	for front: Dictionary in hung.filter(func(f: Dictionary) -> bool: return _fell.has(f.id))+hung.filter(func(f: Dictionary) -> bool: return not _fell.has(f.id)):
		if out.size() >= MOST_BODIES: break
		var row := {"id":front.id,"fell":_fell.has(front.id),"across":0,"down":0,"still":true,"seen":true}
		var body := int(wb.foreground.state(front.id).get("body_id",0))
		var now: Dictionary = material.body_summary(body) if body > 0 else {}
		if not now.is_empty():
			# The middle of it, so that turning over is not taken for going somewhere.
			var half := Vector2(front.box[2],front.box[3])*0.5
			var at := Vector2(now.position_x,now.position_y)+half.rotated(now.rotation)-half-Vector2(front.box[0],front.box[1])
			row.across = clampi(roundi(at.x),-8192,8192)
			row.down = clampi(roundi(at.y),-8192,8192)
			row.still = now.sleeping or Vector2(now.vx,now.vy).length() < 1.0
		elif row.fell:
			row.still = false
			row.seen = false
		out.append(row)
	var all := _machines()
	for row: Dictionary in all.filter(func(r: Dictionary) -> bool: return r.fell)+all.filter(func(r: Dictionary) -> bool: return not r.fell): if out.size() < MOST_BODIES: out.append(row)
	return out


# How far a machine is from where the map has it start, and whether it is moving.
func _gone(actor: Dictionary) -> Vector2:
	var state: Dictionary = wb.body_state(int(actor.id))
	return Vector2(state.position)-Vector2(actor.spawn[0],actor.spawn[1]) if not state.is_empty() else Vector2.ZERO


func _machines() -> Array:
	return wb.applied.get("actors",[]).map(func(actor: Dictionary) -> Dictionary:
		var id := "crew:%d" % int(actor.id)
		var state: Dictionary = wb.body_state(int(actor.id))
		var at := _gone(actor)
		return {"id":id,"fell":_fell.has(id),"across":clampi(roundi(at.x),-8192,8192),"down":clampi(roundi(at.y),-8192,8192),"still":Vector2(state.get("linear_velocity",Vector2.ZERO)).length() < 1.5,"seen":not state.is_empty()})


func _hung() -> Array: return wb.applied.get("structures",{}).get("foreground",[]).filter(func(f: Dictionary) -> bool: return f.physical)


func report() -> Dictionary:
	_hear_water()
	# Closed by hand before its time, it still says what there was when it last could.
	if not map.is_empty() and map.now == "":
		var ctl: Node = wb.host.workbench_mechanics
		if is_instance_valid(ctl) and ctl.active() and _at_rest(ctl): _look_all("now")
		else: map = {}
	return {"plan":plan_id(plan),"turns":turns,"ended":done or turns >= int(plan.after),"acts":acts,"events":events,"lost":lost,"watch":watch,"hung":_hung().size()+wb.applied.get("actors",[]).size(),"bodies":_bodies(),"flow":flow,"map":map}
