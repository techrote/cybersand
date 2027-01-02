extends RefCounted

## A whole network of pipe as one drawing: places joined by legs, with what sits at the places and
## along the legs. It is laid exactly along what was drawn, in one cross section, so nothing has to
## be matched by hand; each length, joint and fitting is still a part of its own, under a name that
## stays when the network is changed. What opens, drains and feeds are the map's real devices.
##
## recipe: {"kind":"net","version":1,"look","bore","wall","hold","seed","behind",
##   "nodes":{id: {"at":[x,y],"as",…}}, "legs":[{"id","a","b","bore"?,"fit":[{"id","as","t"}]}]}
## A `port` is a mouth in the wall of a tank: {"of","side","t"}; it goes where its tank goes.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const MOST_NODES := 64
const MOST_LEGS := 64
const MOST_FITS := 48
const AREA := 1048576
const ROOM := 14                    # around the centre lines, beyond bore and wall
const ENDS := {"joint":"Joint","cap":"Closed end","open":"Open end","spout":"Spout (nozzle)","sump":"Sump (drain)","tank":"Tank","port":"Mouth of a tank"}
const FITS := {"valve":"Valve","glass":"Sight glass","hatch":"Inspection hatch","plug":"Striped plug","flange":"Flange"}
const GLASS := 72 | 13 << 16
const HAZARD := 63 | 122 << 16
const STEEL := 62
const WATER := 3
const LOOKS := {
	"Teal main":{"inner":62 | 33 << 16,"body":62 | 120 << 16,"patch":69 | 48 << 16,"lit":62 | 7 << 16,"dark":62 | 119 << 16,"collar":62 | 114 << 16,"edge":62 | 6 << 16,"back":62 | 119 << 16},
	"Rusted iron":{"inner":62 | 121 << 16,"body":63 | 19 << 16,"patch":64 | 106 << 16,"lit":63 | 124 << 16,"dark":62 | 119 << 16,"collar":63 | 21 << 16,"edge":62 | 6 << 16,"back":62 | 119 << 16},
	"Copper line":{"inner":62 | 33 << 16,"body":69 | 48 << 16,"patch":62 | 120 << 16,"lit":62 | 7 << 16,"dark":62 | 121 << 16,"collar":62 | 114 << 16,"edge":62 | 6 << 16,"back":62 | 119 << 16},
	"Plain steel":{"inner":62 | 33 << 16,"body":62 | 5 << 16,"patch":62 | 121 << 16,"lit":62 | 7 << 16,"dark":62 | 119 << 16,"collar":62 | 114 << 16,"edge":62 | 6 << 16,"back":62 | 119 << 16},
	"Brick culvert":{"inner":43 | 51 << 16,"body":43 | 50 << 16,"patch":43 | 51 << 16,"lit":43 | 50 << 16,"dark":57 | 125 << 16,"collar":40 | 18 << 16,"edge":40 | 16 << 16,"back":57 | 125 << 16},
	"Timber flume":{"inner":46 | 3 << 16,"body":46 | 3 << 16,"patch":46 | 37 << 16,"lit":46 | 11 << 16,"dark":46 | 37 << 16,"collar":63 | 19 << 16,"edge":62 | 6 << 16,"back":46 | 37 << 16}}

enum Cell { NONE, SHELL, OPEN }

var recipe := {}
var at := Vector2i.ZERO             # where the piece's corner is, in the recipe's own places
var size := Vector2i.ZERO
var look := {}
var _kind := PackedByteArray()
var _play := PackedInt32Array()
var _rear := PackedInt32Array()
var _who := PackedInt32Array()      # which part a cell belongs to
var _low := PackedInt32Array()
var _high := PackedInt32Array()
var parts: Array = []               # [{"key","title","zones","sockets","gear"}]
var zones: Array = []
var sockets: Array = []
var gear := Gear.Equipment.empty_config()
var notes := PackedStringArray()
var dice := RandomNumberGenerator.new()


static func fresh() -> Dictionary: return {"kind":"net","version":1,"look":"Teal main","bore":12,"wall":4,"hold":96,"seed":1,"behind":"","nodes":{},"legs":[]}
static func point(p: Array) -> Vector2i: return Vector2i(int(p[0]),int(p[1]))


static func problem(r: Variant) -> String:
	if not r is Dictionary or r.get("kind") != "net" or int(r.get("version",0)) != 1: return "This network was laid by another build."
	if not LOOKS.has(r.get("look")) or not Setup._integer(r.get("bore"),4,48) or not Setup._integer(r.get("wall"),2,8) or not Setup._integer(r.get("hold"),0,512) or not Setup._integer(r.get("seed"),0,2147483647) or r.get("behind") not in ["","scripted","background"]: return "Check the numbers of this network."
	if not r.get("nodes") is Dictionary or not r.get("legs") is Array or r.nodes.size() > MOST_NODES or r.legs.size() > MOST_LEGS: return "A network has up to %d places and %d legs." % [MOST_NODES,MOST_LEGS]
	for id: Variant in r.nodes:
		var n: Variant = r.nodes[id]
		if not id is String or id.length() > 12 or not n is Dictionary or not ENDS.has(n.get("as")) or not n.get("at") is Array or n.at.size() != 2 or not Setup._integer(n.at[0],-8192,8192) or not Setup._integer(n.at[1],-8192,8192): return "A place of this network cannot be read."
		if n.as == "port" and (not r.nodes.get(n.get("of")) is Dictionary or r.nodes[n.of].get("as") != "tank" or n.get("side") not in Assembly.FACINGS or not Setup._number(n.get("t"),0.0,1.0)): return "A mouth of this network has no tank."
		if n.as == "tank" and (not Setup._integer(n.get("w"),24,512) or not Setup._integer(n.get("h"),16,384) or not Setup._number(n.get("fill"),0.0,1.0) or not n.get("lid") is bool): return "A tank of this network cannot be read."
	var seen := {}
	var fits := 0
	for leg: Variant in r.legs:
		if not leg is Dictionary or not leg.get("id") is String or seen.has(leg.id) or not r.nodes.has(leg.get("a")) or not r.nodes.has(leg.get("b")) or leg.a == leg.b or not leg.get("fit") is Array or not Setup._integer(leg.get("bore",12),4,48): return "A leg of this network leads nowhere."
		seen[leg.id] = true
		for f: Variant in leg.fit:
			fits += 1
			if not f is Dictionary or not f.get("id") is String or seen.has(f.id) or not FITS.has(f.get("as")) or not Setup._number(f.get("t"),0.0,1.0): return "A fitting of this network cannot be read."
			seen[f.id] = true
	return "" if fits <= MOST_FITS else "A network has up to %d fittings." % MOST_FITS


# ---- places ----------------------------------------------------------------------------------

static func tank_box(n: Dictionary) -> Rect2i: return Rect2i(point(n.at)-Vector2i(int(n.w),int(n.h))/2,Vector2i(int(n.w),int(n.h)))


## Where a place really is. A mouth is on the outside of the wall of its tank.
static func place_of(r: Dictionary, id: String) -> Vector2i:
	var n: Dictionary = r.nodes[id]
	if n.as != "port": return point(n.at)
	var box := tank_box(r.nodes[n.of])
	var wall := int(r.wall)
	var half := int(r.bore)/2+wall+1
	match n.side:
		"left","right":
			var y := roundi(lerpf(box.position.y+half,box.end.y-half,float(n.t))) if box.size.y > half*2 else box.get_center().y
			return Vector2i(box.position.x-wall if n.side == "left" else box.end.x+wall-1,y)
	var x := roundi(lerpf(box.position.x+half,box.end.x-half,float(n.t))) if box.size.x > half*2 else box.get_center().x
	return Vector2i(x,box.position.y-wall if n.side == "up" else box.end.y+wall-1)


static func bore_of(r: Dictionary, leg: Dictionary) -> int: return int(leg.get("bore",r.bore))
static func legs_at(r: Dictionary, id: String) -> Array: return r.legs.filter(func(l: Dictionary) -> bool: return l.a == id or l.b == id)


static func way(a: Vector2i, b: Vector2i) -> String:
	if a.y == b.y: return "right" if b.x > a.x else "left"
	return "down" if b.y > a.y else "up"


## A name no part of this network has had. Names are never used again while it is the same network.
static func name_for(r: Dictionary, letter: String) -> String:
	var used := {}
	for id: String in r.nodes: used[id] = true
	for leg: Dictionary in r.legs:
		used[leg.id] = true
		for f: Dictionary in leg.fit: used[f.id] = true
	var n := 1
	while used.has(letter+str(n)): n += 1
	return letter+str(n)


# ---- laying it -------------------------------------------------------------------------------

## {"asset","at","notes"} or {"error"}. The same recipe gives the same cells.
static func make(r: Dictionary) -> Dictionary:
	var why := problem(r)
	if not why.is_empty(): return {"error":why}
	return load("res://scripts/worldsmith/net.gd").new()._make(r)


func _make(r: Dictionary) -> Dictionary:
	recipe = r
	look = LOOKS[r.look]
	dice.seed = int(r.seed)
	if r.legs.is_empty() and not r.nodes.values().any(func(n: Dictionary) -> bool: return n.as == "tank"): return {"error":"Draw a leg first."}
	var wide := int(r.bore)
	for leg: Dictionary in r.legs: wide = maxi(wide,bore_of(r,leg))
	var half := wide/2+int(r.wall)+ROOM
	var area := Rect2i()
	for id: String in r.nodes:
		var n: Dictionary = r.nodes[id]
		var box := tank_box(n).grow(int(r.wall)+4) if n.as == "tank" else Rect2i(place_of(r,id),Vector2i.ONE).grow(half if n.as != "sump" else maxi(half,40))
		area = box if not area.has_area() else area.merge(box)
	for leg: Dictionary in r.legs:
		var a := place_of(r,leg.a)
		var b := place_of(r,leg.b)
		if a.x != b.x and a.y != b.y: return {"error":"A leg has to run level or upright."}
		if (a-b).length() < bore_of(r,leg)/2+2: return {"error":"Two places stand too close to each other."}
	at = area.position
	size = area.size
	if size.x > Assembly.SIDE or size.y > Assembly.SIDE or area.get_area() > AREA: return {"error":"This network spans %d × %d cells. Lay it as two that join." % [size.x,size.y]}
	for sheet: PackedInt32Array in [_play,_rear,_who]: sheet.resize(0)
	_play.resize(area.get_area())
	_rear.resize(area.get_area())
	_who.resize(area.get_area())
	_who.fill(-1)
	_kind.resize(area.get_area())
	_low.resize(size.y)
	_low.fill(size.x)
	_high.resize(size.y)
	_high.fill(-1)
	for id: String in r.nodes: if r.nodes[id].as == "tank": _tank(id,r.nodes[id])
	for leg: Dictionary in r.legs: _leg(leg)
	for id: String in r.nodes: _place(id,r.nodes[id])
	for leg: Dictionary in r.legs: for f: Dictionary in leg.fit: _fitting(leg,f)
	return _piece()


func _part(key: String, title: String) -> int:
	parts.append({"key":key,"title":title,"zones":[],"sockets":[],"gear":[]})
	return parts.size()-1


func _put(c: Vector2i, kind: int, value: int, who: int) -> void:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return
	var i := c.y*size.x+c.x
	if kind == Cell.SHELL and _kind[i] == Cell.OPEN: return
	_kind[i] = kind
	if kind == Cell.OPEN:
		_play[i] = 0
		_rear[i] = value
	else: _play[i] = value
	_who[i] = who
	_low[c.y] = mini(_low[c.y],c.x)
	_high[c.y] = maxi(_high[c.y],c.x)


func _zone(box: Rect2i, who: int) -> void:
	box = box.intersection(Rect2i(Vector2i.ZERO,size))
	if zones.size() >= 200: return
	var id := "%s hold %d" % [str(parts[who].key).get_slice(":",1),parts[who].zones.size()+1]
	zones.append({"id":id,"box":[box.position.x,box.position.y,box.size.x,box.size.y],"fixed":true})
	parts[who].zones.append(id)


# One length: two walls with a bore between them, a collar where it begins and ends and every so often.
func _leg(leg: Dictionary) -> void:
	var a := place_of(recipe,leg.a)-at
	var b := place_of(recipe,leg.b)-at
	var to := way(a,b)
	var step := Assembly.step(to)
	var side := Vector2i(absi(step.y),absi(step.x))
	var bore := bore_of(recipe,leg)
	var wall := int(recipe.wall)
	var long := absi((b-a).x)+absi((b-a).y)+1
	var who := _part("leg:"+leg.id,"Length "+str(leg.id).trim_prefix("l"))
	var near := -(bore-1)/2
	var off := dice.randi_range(0,23)
	var every := int(recipe.hold)
	for s: int in long:
		var mid := a+step*s
		# A strap every so often, never on a joint.
		var held: bool = every > 0 and s > 14 and s < long-14 and (s+every/2)%every < 8
		var collar: bool = (s < 3 and recipe.nodes[leg.a].as != "port") or s >= long-3 and recipe.nodes[leg.b].as != "port"
		for k: int in bore: _put(mid+side*(near+k),Cell.OPEN,look.back,who)
		for k: int in range(1,wall+1 if not (held or collar) else wall+3):
			for first: bool in [true,false]:
				# The upper wall of a level pipe and the left one of an upright pipe take the light.
				var v: int = look.inner if k == 1 else look.body
				if k > 1 and (s+off)%24 < 9 and first: v = look.patch
				if k == wall: v = look.lit if first else look.dark
				if held: v = look.collar if (s+every/2)%every in range(1,7) else look.lit
				elif collar: v = look.collar if k <= wall else look.edge
				_put(mid+side*(near-k if first else near+bore-1+k),Cell.SHELL,v,who)
		if held and (s+every/2)%every == 0:
			for first: bool in [true,false]:
				var c := mid+side*(near-wall-1 if first else near+bore)
				_zone(Rect2i(c,step.abs()*8+side*(wall+1)) if step.x+step.y > 0 else Rect2i(c-step.abs()*7,step.abs()*8+side*(wall+1)),who)


func _tank(id: String, n: Dictionary) -> void:
	var box := tank_box(n)
	box.position -= at
	var wall := int(recipe.wall)
	var who := _part("node:"+id,str(n.get("name","Tank "+id.trim_prefix("n"))))
	var outer := box.grow(wall)
	var level := box.end.y-roundi(box.size.y*float(n.fill))
	for y: int in range(outer.position.y-2,outer.end.y):
		for x: int in range(outer.position.x-1,outer.end.x+1):
			var c := Vector2i(x,y)
			if box.has_point(c) or (not n.lid and x >= box.position.x and x < box.end.x and y < box.position.y):
				if y < outer.position.y: continue
				_put(c,Cell.OPEN,look.back,who)
				if y >= level: _play[y*size.x+x] = WATER
				continue
			var rim: bool = y < outer.position.y+2
			if not rim and (x < outer.position.x or x >= outer.end.x): continue
			if n.lid and y < outer.position.y: continue
			var v: int = look.body
			if rim: v = look.collar if y > outer.position.y-1 else look.lit
			elif x == box.position.x-1 or x == box.end.x or y == box.end.y: v = look.inner
			elif x == outer.position.x: v = look.lit
			elif x == outer.end.x-1 or y == outer.end.y-1: v = look.dark
			elif (x-outer.position.x)%26 < 3 or (y-outer.position.y)%34 < 2: v = look.edge
			_put(c,Cell.SHELL,v,who)
	# It stands by itself: both feet are fixed to what is behind.
	for x: int in [outer.position.x,outer.end.x-wall-2]: _zone(Rect2i(x,outer.end.y-wall-6,wall+2,wall+6),who)


# What sits where legs end or meet.
func _place(id: String, n: Dictionary) -> void:
	if n.as == "tank": return
	var here := place_of(recipe,id)-at
	var legs := legs_at(recipe,id)
	if legs.is_empty(): return
	var bore := 0
	var ways := {}
	for leg: Dictionary in legs:
		var w := bore_of(recipe,leg)
		ways[way(here+at,place_of(recipe,leg.b if leg.a == id else leg.a))] = w
		bore = maxi(bore,w)
	var wall := int(recipe.wall)
	var near := -(bore-1)/2
	if n.as == "port":
		# Through the wall of the tank, into it.
		var who := _part("node:"+id,"Mouth "+id.trim_prefix("n"))
		var inward := -Assembly.step(n.side)
		var side := Vector2i(absi(inward.y),absi(inward.x))
		for s: int in wall+1:
			for k: int in range(-wall-2,bore+wall+2):
				var c := here+inward*s+side*(near+k)
				if k >= 0 and k < bore: _put(c,Cell.OPEN,look.back,who)
				elif s < 2: _put(c,Cell.SHELL,look.collar,who)
		return
	if legs.size() > 1:
		var who := _part("node:"+id,{2:"Joint ",3:"Branch "}.get(legs.size(),"Crossing ")+id.trim_prefix("n"))
		var reach := bore/2+wall+2
		# An even bore has its middle between two cells, and so has the body round it.
		var even := 1-bore%2
		for y: int in range(-reach,reach+1+even):
			for x: int in range(-reach,reach+1+even):
				# A body round the corner; the ways through it are open.
				var open := false
				for to: String in ways:
					var w: int = ways[to]
					var low := -(w-1)/2
					var v := Vector2i(x,y)
					var step := Assembly.step(to)
					var along := v.x*step.x+v.y*step.y
					var across := v.y if step.x != 0 else v.x
					if across >= low and across < low+w and along >= low: open = true
				if open: _put(here+Vector2i(x,y),Cell.OPEN,look.back,who); continue
				var d := Vector2(x-0.5*even,y-0.5*even).length()
				if d > reach*1.2 or (d > reach+0.4 and maxf(absf(x-0.5*even),absf(y-0.5*even)) > reach-2): continue
				var v2: int = look.collar if d > reach-1.6 else look.inner if d < bore/2+2 else look.body
				_put(here+Vector2i(x,y),Cell.SHELL,v2,who)
		return
	var to: String = ways.keys()[0]
	var out := Assembly.FACINGS[(Assembly.FACINGS.find(to)+2)%4] as String
	var step := Assembly.step(out)
	var side := Vector2i(absi(step.y),absi(step.x))
	match n.as:
		"cap","joint":
			var who := _part("node:"+id,"End "+id.trim_prefix("n"))
			for s: int in range(1,wall+3):
				for k: int in range(-wall,bore+wall):
					if s > wall and (k < 0 or k >= bore): continue
					_put(here+step*s+side*(near+k),Cell.SHELL,look.collar if s < 3 else look.body if s <= wall else look.lit,who)
		"open","spout":
			var who := _part("node:"+id,("Spout " if n.as == "spout" else "Mouth ")+id.trim_prefix("n"))
			for s: int in 4: for k: int in [-wall-2,-wall-1,bore+wall,bore+wall+1]: _put(here-step*s+side*(near+k),Cell.SHELL,look.collar if s in [1,2] else look.edge,who)
			if n.as == "open":
				# The middle of the face, or the first of two middles, as every socket counts it.
				var face := here+side*(near+(bore-1)/2)
				var socket := {"id":"end "+id,"at":[face.x,face.y],"facing":out,"kind":"pipe","family":"main" if bore == 12 else "pipe %d" % bore,"span":bore,"stock":"any"}
				sockets.append(socket)
				parts[who].sockets.append(socket.duplicate(true))
			elif recipe.behind == "":
				if not gear.nozzle.is_empty(): notes.append("A map has one spout that feeds. The others are open ends.")
				else:
					var c := here-step*4
					gear.nozzle = [c.x,c.y,snappedf(rad_to_deg(Vector2(step).angle()),0.01),float(n.get("speed",3.0)),int(n.get("rate",2))]
					gear.supply = int(n.get("supply",2000))
					gear.pump = bool(n.get("pump",true))
					gear.pipe_capacity = maxi(int(gear.pipe_capacity),gear.supply)
					parts[who].gear.append({"kind":"nozzle","box":[c.x,c.y,1,1],"name":"Spout"})
		"sump":
			var who := _part("node:"+id,"Sump "+id.trim_prefix("n"))
			var w := 44
			var h := maxi(22,bore+4)
			# The box hangs from the pipe: water falls into it whichever way it comes.
			var inner := Rect2i(here+Vector2i(near-(w-bore)/2,0),Vector2i(w,h)) if step.y != 0 else Rect2i(here+Vector2i(0 if step.x > 0 else -w+1,near-1),Vector2i(w,h))
			if step.y != 0 and step.y < 0: inner.position.y -= h
			for y: int in range(inner.position.y-wall,inner.end.y+wall):
				for x: int in range(inner.position.x-wall,inner.end.x+wall):
					var c := Vector2i(x,y)
					var v: int = look.inner if inner.grow(1).has_point(c) else look.edge if (x-inner.position.x+y)%9 == 0 else look.body
					_put(c,Cell.OPEN if inner.has_point(c) else Cell.SHELL,look.back if inner.has_point(c) else v,who)
			_zone(Rect2i(inner.position.x-wall,inner.end.y,w+wall*2,wall),who)
			for k: int in bore: _put(here+side*(near+k),Cell.OPEN,look.back,who)
			if recipe.behind != "": return
			if not gear.drain.is_empty(): notes.append("A map has one drain. The other sumps only collect.")
			else:
				var box := [inner.get_center().x-8,inner.end.y-6,16,6]
				gear.drain = box+[int(n.get("rate",12))]
				parts[who].gear.append({"kind":"drain","box":box,"name":"Drain"})


func _fitting(leg: Dictionary, f: Dictionary) -> void:
	var a := place_of(recipe,leg.a)-at
	var b := place_of(recipe,leg.b)-at
	var to := way(a,b)
	var step := Assembly.step(to)
	var side := Vector2i(absi(step.y),absi(step.x))
	var bore := bore_of(recipe,leg)
	var wall := int(recipe.wall)
	var near := -(bore-1)/2
	var long := absi((b-a).x)+absi((b-a).y)
	var room := bore/2+wall+14
	if long < room*2: notes.append("%s has no room on its leg." % FITS[f.as]); return
	var mid := a+step*roundi(lerpf(room,long-room,float(f.t)))
	var title: String = str(f.get("name",FITS[f.as]+" "+str(f.id).trim_prefix("f")))
	var who := _part("fit:"+f.id,title)
	var shell := func(s: int, k: int, v: int) -> void: _put(mid+step*s+side*(near+k),Cell.SHELL,v,who)
	match f.as:
		"valve":
			for s: int in range(-6,7):
				for k: int in range(1,wall+4):
					var v: int = look.edge if k == wall+3 or absi(s) == 6 else look.collar
					shell.call(s,-k,v)
					shell.call(s,bore-1+k,v)
			# A bonnet and a wheel on the side one can reach.
			for s: int in range(-2,3): for k: int in range(wall+4,wall+8): shell.call(s,-k,look.inner)
			for s: int in range(-7,8): for k: int in [wall+8,wall+9]: shell.call(s,-k,HAZARD if absi(s)%5 < 3 else look.edge)
			if recipe.behind != "": return
			var thick := clampi(64/bore,1,4)
			if gear.valves.size() >= Gear.MOST: notes.append("A map has up to %d valves. %s is only a picture of one." % [Gear.MOST,title]); return
			for s: int in thick: for k: int in bore:
				var c := mid+step*s+side*(near+k)
				var i := c.y*size.x+c.x
				_play[i] = Gear.Equipment.GATE
				_who[i] = who
			var p := mid+side*near
			var q := mid+step*(thick-1)+side*(near+bore-1)
			var box := [mini(p.x,q.x),mini(p.y,q.y),absi(p.x-q.x)+1,absi(p.y-q.y)+1]
			gear.valves.append(box)
			parts[who].gear.append({"kind":"valve","box":box,"name":title})
		"glass":
			for s: int in range(-12,13):
				for k: int in range(1,wall+1):
					var v: int = look.edge if absi(s) > 10 else GLASS
					shell.call(s,-k,v)
					shell.call(s,bore-1+k,v)
		"hatch":
			for s: int in range(-9,10):
				for k: int in range(1,wall+3):
					var v: int = look.edge if absi(s) == 9 or k == wall+2 else look.collar if (s+9)%4 == 0 else look.lit
					shell.call(s,-k,v)
				for k: int in range(1,wall+1): shell.call(s,bore-1+k,look.body)
			for s: int in range(-3,4): shell.call(s,-wall-3,HAZARD)
		"plug":
			for s: int in range(-3,4): for k: int in range(-1,bore+1):
				var c := mid+step*s+side*(near+k)
				var i := c.y*size.x+c.x
				_kind[i] = Cell.SHELL
				_play[i] = HAZARD
				_who[i] = who
		"flange":
			for s: int in range(-4,5): for k: int in range(1,wall+4):
				shell.call(s,-k,look.collar if absi(s) < 4 else look.edge)
				shell.call(s,bore-1+k,look.collar if absi(s) < 4 else look.edge)
			_zone(Rect2i((mid-step.abs()*4+side*(near-wall-3)),step.abs()*9+side*(wall+3)),who)
			_zone(Rect2i((mid-step.abs()*4+side*(near+bore)),step.abs()*9+side*(wall+3)),who)


func _rows(sheet: PackedInt32Array, want: Callable) -> Array:
	var out := []
	var open := {}
	for y: int in size.y:
		var x := _low[y]
		var end := _high[y]+1
		while x < end:
			var v: int = want.call(y*size.x+x) if not want.is_null() else sheet[y*size.x+x]
			var from := x
			x += 1
			if v == 0: continue
			if want.is_null(): while x < end and sheet[y*size.x+x] == v: x += 1
			else: while x < end and want.call(y*size.x+x) == v: x += 1
			var k := Vector3i(from,x-from,v)
			var i: int = open.get(k,-1)
			if i >= 0 and out[i][1]+out[i][3] == y: out[i][3] += 1
			else:
				open[k] = out.size()
				out.append([from,y,x-from,1,v])
	return out


func _piece() -> Dictionary:
	var asset := Assembly.fresh("Network",size)
	asset.note = "Laid as one. Take it up again to move a joint, add a leg or put in a valve."
	asset.category = "Networks"
	asset.tags = ["network","pipe","water"]
	asset.origin = [size.x/2,size.y/2]
	var nothing := Callable()
	if recipe.behind == "":
		asset.play.cells = _rows(_play,nothing)
		asset.play.carve = _rows(_play,func(i: int) -> int: return 1 if _kind[i] == Cell.OPEN and _play[i] == 0 else 0).map(func(row: Array) -> Array: return row.slice(0,4))
		asset.rear["scripted"] = {"cells":_rows(_rear,nothing),"carve":[],"depth":0.0,"opacity":1.0}
		asset.structures.regions = zones
		asset.sockets = sockets
		if not Gear.empty(gear): asset["gear"] = gear
	else:
		# Behind Play it is a picture: nothing runs in it, and nothing holds.
		var flat := _play.duplicate()
		for i: int in flat.size(): if _kind[i] == Cell.OPEN: flat[i] = WATER if _play[i] == WATER else _rear[i]
		asset.rear[recipe.behind] = {"cells":_rows(flat,nothing),"carve":[],"depth":{"scripted":0.0,"background":0.45}[recipe.behind],"opacity":1.0}
	Assembly.stamp(asset)
	# A tank holds what it holds because of which way is up.
	if recipe.nodes.values().any(func(n: Dictionary) -> bool: return n.as in ["tank","sump"]): asset["fixed"] = ["turn"]
	asset.groups = _groups()
	asset.recipe = recipe.duplicate(true)
	for id: String in asset.recipe.nodes: asset.recipe.nodes[id].at = [int(recipe.nodes[id].at[0])-at.x,int(recipe.nodes[id].at[1])-at.y]
	if asset.has("gear"):
		asset.knobs = []
		if not gear.nozzle.is_empty():
			asset.knobs.append({"label":"Spout, cells a tick","part":"gear","ids":["nozzle"],"field":"rate","least":1.0,"most":8.0,"value":float(gear.nozzle[4])})
			asset.knobs.append({"label":"Spout speed","part":"gear","ids":["nozzle"],"field":"speed","least":0.5,"most":6.0,"value":float(gear.nozzle[3])})
			asset.knobs.append({"label":"Supply","part":"gear","ids":["nozzle"],"field":"supply","least":0.0,"most":20000.0,"value":float(gear.supply)})
		if not gear.drain.is_empty(): asset.knobs.append({"label":"Drain, cells a tick","part":"gear","ids":["drain"],"field":"rate","least":1.0,"most":32.0,"value":float(gear.drain[4])})
		if asset.knobs.is_empty(): asset.erase("knobs")
	Hands.lay(asset)
	var why := Assembly.problem(asset)
	return {"error":why} if not why.is_empty() else {"asset":Assembly.canonical(asset),"at":at,"notes":notes}


# Every part with the cells it drew last, under its own lasting name.
func _groups() -> Array:
	var boxes: Array = parts.map(func(_p: Dictionary) -> Array: return [size.x,size.y,-1,-1])
	for y: int in size.y:
		for x: int in range(_low[y],_high[y]+1):
			var who := _who[y*size.x+x]
			if who < 0: continue
			var b: Array = boxes[who]
			if x < b[0]: b[0] = x
			if y < b[1]: b[1] = y
			if x > b[2]: b[2] = x
			if y > b[3]: b[3] = y
	var out := []
	for n: int in parts.size():
		var b: Array = boxes[n]
		if b[2] < 0: continue
		var box := Rect2i(b[0],b[1],b[2]-b[0]+1,b[3]-b[1]+1)
		var masks := {"play":PackedByteArray(),"rear":PackedByteArray()}
		for key: String in masks: masks[key].resize(box.get_area())
		var any := {"play":false,"rear":false}
		for y: int in box.size.y:
			for x: int in box.size.x:
				var i := (box.position.y+y)*size.x+box.position.x+x
				if _who[i] != n: continue
				var layer := "play" if _play[i] != 0 and recipe.behind == "" else "rear"
				masks[layer][y*box.size.x+x] = 1
				any[layer] = true
				if layer == "play" and _kind[i] == Cell.OPEN and recipe.behind == "":
					masks.rear[y*box.size.x+x] = 1
					any.rear = true
		var row := {"id":parts[n].key,"title":parts[n].title,"parent":"","area":[box.position.x,box.position.y,box.size.x,box.size.y],"masks":{},"ties":[],"hung":[],"zones":parts[n].zones,"lamps":[],"sockets":[],"piece":"net/"+parts[n].key}
		if any.play: row.masks.play = Groups.pack(masks.play)
		if any.rear: row.masks[recipe.behind if recipe.behind != "" else "scripted"] = Groups.pack(masks.rear)
		if not parts[n].gear.is_empty(): row["gear"] = parts[n].gear
		out.append(row)
	return out


# ---- changing it -----------------------------------------------------------------------------

## A place somewhere else. What hangs on to it by straight legs comes along as far as it must, and
## no further. {"recipe","moved"} or {"error"}: what may not move says so, and nothing has changed.
static func dragged(r: Dictionary, id: String, to: Vector2i) -> Dictionary:
	var out := r.duplicate(true)
	var level := {}
	for leg: Dictionary in r.legs:
		var a := place_of(r,leg.a)
		var b := place_of(r,leg.b)
		level[leg.id] = a.y == b.y
	var moved := {}
	var todo := [[id,to]]
	var steps := 0
	while not todo.is_empty():
		var job: Array = todo.pop_front()
		steps += 1
		if steps > MOST_NODES*4: return {"error":"This cannot be moved and keep every leg straight."}
		var n: Dictionary = out.nodes[job[0]]
		var was := place_of(out,job[0])
		if was == job[1]: continue
		if n.get("held",false) and job[0] != id: return {"error":"It is joined to something at place %s, and that stays." % str(job[0]).trim_prefix("n")}
		if moved.has(job[0]) and steps > MOST_NODES*2: return {"error":"This cannot be moved and keep every leg straight."}
		moved[job[0]] = true
		var also := [job[0]]
		if n.as == "port":
			var tank: Dictionary = out.nodes[n.of]
			var box := tank_box(tank)
			var upright: bool = n.side in ["left","right"]
			var half := int(r.bore)/2+int(r.wall)+1
			var span := (box.size.y if upright else box.size.x)-half*2
			var want: int = (job[1].y-box.position.y if upright else job[1].x-box.position.x)-half
			if span > 0: n.t = clampf(float(want)/span,0.0,1.0)
			var left: Vector2i = job[1]-place_of(out,job[0])
			if left != Vector2i.ZERO:
				tank.at = [int(tank.at[0])+left.x,int(tank.at[1])+left.y]
				also = out.nodes.keys().filter(func(k: String) -> bool: return out.nodes[k].as == "port" and out.nodes[k].of == n.of)
		elif n.as == "tank":
			n.at = [job[1].x,job[1].y]
			also = out.nodes.keys().filter(func(k: String) -> bool: return out.nodes[k].as == "port" and out.nodes[k].of == job[0])
		else:
			n.at = [job[1].x,job[1].y]
			n.erase("held")
		for k: String in also:
			moved[k] = true
			var here := place_of(out,k)
			for leg: Dictionary in legs_at(out,k):
				var other: String = leg.b if leg.a == k else leg.a
				var there := place_of(out,other)
				if level[leg.id] and there.y != here.y: todo.append([other,Vector2i(there.x,here.y)])
				elif not level[leg.id] and there.x != here.x: todo.append([other,Vector2i(here.x,there.y)])
	for leg: Dictionary in out.legs:
		var a := place_of(out,leg.a)
		var b := place_of(out,leg.b)
		if (level[leg.id] and a.y != b.y) or (not level[leg.id] and a.x != b.x): return {"error":"This cannot be moved and keep every leg straight."}
		if way(a,b) != way(place_of(r,leg.a),place_of(r,leg.b)) or (a-b).length() < bore_of(r,leg)+4: return {"error":"Leg %s would be turned inside out." % str(leg.id).trim_prefix("l")}
	return {"recipe":out,"moved":moved.keys()}


## A leg cut in two at a place, so that something can branch there. {"recipe","node"}.
static func split(r: Dictionary, leg_id: String, p: Vector2i) -> Dictionary:
	var out := r.duplicate(true)
	for leg: Dictionary in out.legs:
		if leg.id != leg_id: continue
		var a := place_of(out,leg.a)
		var b := place_of(out,leg.b)
		var on := Vector2i(clampi(p.x,mini(a.x,b.x),maxi(a.x,b.x)),clampi(p.y,mini(a.y,b.y),maxi(a.y,b.y)))
		var least := bore_of(out,leg)+4
		if (on-a).length() < least or (on-b).length() < least: return {"error":"Too near the end of this leg."}
		var id := name_for(out,"n")
		out.nodes[id] = {"at":[on.x,on.y],"as":"joint"}
		var share := (on-a).length()/(b-a).length()
		var two := leg.duplicate(true)
		two.id = name_for(out,"l")
		two.a = id
		two.fit = []
		for f: Dictionary in leg.fit.duplicate():
			if float(f.t) <= share: f.t = clampf(float(f.t)/share,0.0,1.0)
			else:
				leg.fit.erase(f)
				f.t = clampf((float(f.t)-share)/(1.0-share),0.0,1.0)
				two.fit.append(f)
		leg.b = id
		out.legs.append(two)
		return {"recipe":out,"node":id}
	return {"error":"There is no such leg."}


## From one place to a point, squared. New corners are places too. `to` may be a place that is
## there. {"recipe","end"}.
static func extended(r: Dictionary, from: String, to: Vector2i, onto := "", last := "") -> Dictionary:
	var out := r.duplicate(true)
	var a := place_of(out,from)
	var b := place_of(out,onto) if not onto.is_empty() else to
	var least := int(out.bore)+4
	if onto.is_empty():
		if absi(b.x-a.x) < least: b.x = a.x
		if absi(b.y-a.y) < least: b.y = a.y
	if a == b: return {"error":"Drag further."}
	var first := ""
	var n: Dictionary = out.nodes[from]
	if n.as == "port": first = n.side
	elif n.as == "tank": return {"error":"Start at the wall of the tank."}
	else:
		var used := legs_at(out,from).map(func(l: Dictionary) -> String: return way(a,place_of(out,l.b if l.a == from else l.a)))
		var wants := [way(a,Vector2i(b.x,a.y)) if b.x != a.x else "",way(a,Vector2i(a.x,b.y)) if b.y != a.y else ""]
		if absi(b.y-a.y) > absi(b.x-a.x): wants.reverse()
		for w: String in wants: if not w.is_empty() and w not in used: first = w; break
		if first.is_empty(): return {"error":"A leg leaves that way already."}
		if not used.is_empty() and n.as in ["cap","open","spout","sump"]: n.as = "joint"
	var turn := Vector2i(b.x,a.y) if first in ["left","right"] else Vector2i(a.x,b.y)
	if not onto.is_empty() and out.nodes[onto].as == "port": last = out.nodes[onto].side
	var stops := [a]
	if turn != a and turn != b: stops.append(turn)
	elif turn == a and a != b: return {"error":"It leaves this place the other way."}
	stops.append(b)
	# A mouth is entered straight: once more round when the last leg would come along the wall.
	if not last.is_empty() and way(stops[-1],stops[-2]) != last:
		var out_ := b+Assembly.step(last)*(least+8)
		stops = [a,Vector2i(out_.x,a.y) if first in ["left","right"] else Vector2i(a.x,out_.y),out_,b]
		if stops[1] == stops[2]: stops.remove_at(2)
	for i: int in range(1,stops.size()):
		if (stops[i]-stops[i-1]).length() < least: return {"error":"There is no room to turn here."}
		if stops[i].x != stops[i-1].x and stops[i].y != stops[i-1].y: return {"error":"There is no way round to that place."}
	if way(stops[0],stops[1]) != first: return {"error":"It leaves this place to the %s." % first}
	var was := from
	for i: int in range(1,stops.size()):
		var id := onto if i == stops.size()-1 and not onto.is_empty() else name_for(out,"n")
		if id != onto: out.nodes[id] = {"at":[stops[i].x,stops[i].y],"as":"joint" if i < stops.size()-1 else "open"}
		elif out.nodes[id].as in ["cap","open","spout","sump"]: out.nodes[id].as = "joint"
		out.legs.append({"id":name_for(out,"l"),"a":was,"b":id,"fit":[]})
		was = id
	if out.nodes.size() > MOST_NODES or out.legs.size() > MOST_LEGS: return {"error":"A network has up to %d places and %d legs." % [MOST_NODES,MOST_LEGS]}
	return {"recipe":out,"end":was}


## Legs that cross each other meet there: a place both are cut at, so that it is one way and not two
## that happen to lie over each other. {"recipe","met"}.
static func crossed(r: Dictionary) -> Dictionary:
	var out := r
	var met := 0
	for again: int in MOST_LEGS:
		var found := []
		for i: int in out.legs.size():
			for k: int in range(i+1,out.legs.size()):
				var a := place_of(out,out.legs[i].a)
				var b := place_of(out,out.legs[i].b)
				var c := place_of(out,out.legs[k].a)
				var d := place_of(out,out.legs[k].b)
				if (a.y == b.y) == (c.y == d.y): continue
				if a.y != b.y:
					var t := a
					a = c
					c = t
					t = b
					b = d
					d = t
				# a–b is level, c–d upright.
				var p := Vector2i(c.x,a.y)
				var room := int(out.bore)+4
				if p.x-mini(a.x,b.x) < room or maxi(a.x,b.x)-p.x < room or p.y-mini(c.y,d.y) < room or maxi(c.y,d.y)-p.y < room: continue
				found = [out.legs[i].id,out.legs[k].id,p]
				break
			if not found.is_empty(): break
		if found.is_empty(): break
		var one := split(out,found[0],found[2])
		if one.has("error"): break
		var two := split(one.recipe,found[1],found[2])
		if two.has("error"): break
		out = two.recipe
		for leg: Dictionary in out.legs: for end: String in ["a","b"]: if leg[end] == two.node: leg[end] = one.node
		out.nodes.erase(two.node)
		met += 1
	return {"recipe":out,"met":met}


## Without a place and the legs that end there. A straight joint closes up into one leg again.
static func without(r: Dictionary, id: String) -> Dictionary:
	var out := r.duplicate(true)
	var legs := legs_at(out,id)
	if out.nodes[id].as == "joint" and legs.size() == 2:
		var far := legs.map(func(l: Dictionary) -> String: return l.b if l.a == id else l.a)
		var a := place_of(out,far[0])
		var b := place_of(out,far[1])
		if a.x == b.x or a.y == b.y:
			var one: Dictionary = legs[0]
			var long := (b-a).length()
			var fits := []
			for k: int in 2: for f: Dictionary in legs[k].fit:
				var from := place_of(out,legs[k].a)
				var on := Vector2(from).lerp(Vector2(place_of(out,legs[k].b)),float(f.t))
				fits.append(f.merged({"t":clampf((on-Vector2(a)).length()/long,0.0,1.0)},true))
			one.a = far[0]
			one.b = far[1]
			one.fit = fits
			out.legs.erase(legs[1])
			out.nodes.erase(id)
			return out
	var gone := [id]
	if out.nodes[id].as == "tank": gone.append_array(out.nodes.keys().filter(func(k: String) -> bool: return out.nodes[k].as == "port" and out.nodes[k].of == id))
	out.legs = out.legs.filter(func(l: Dictionary) -> bool: return l.a not in gone and l.b not in gone)
	for k: String in gone: out.nodes.erase(k)
	# Places nothing leads to any more go too.
	for k: String in out.nodes.keys(): if out.nodes[k].as != "tank" and legs_at(out,k).is_empty(): out.nodes.erase(k)
	for k: String in out.nodes: if out.nodes[k].as == "joint" and legs_at(out,k).size() == 1: out.nodes[k].as = "open"
	return out


## A row of branches out of one leg, all the same way and the same length.
static func manifold(r: Dictionary, leg_id: String, side: String, count: int, long: int) -> Dictionary:
	var out := r.duplicate(true)
	var leg := {}
	for l: Dictionary in out.legs: if l.id == leg_id: leg = l
	if leg.is_empty(): return {"error":"Pick a leg first."}
	var a := place_of(out,leg.a)
	var b := place_of(out,leg.b)
	if (side in ["left","right"]) == (a.y == b.y): return {"error":"Branches leave a leg sideways."}
	var least := int(out.bore)+int(out.wall)*2+6
	if (b-a).length() < least*(count+1): return {"error":"This leg has room for %d branches." % maxi(0,int((b-a).length())/least-1)}
	var now := leg_id
	for i: int in count:
		var p := Vector2i(Vector2(a).lerp(Vector2(b),float(i+1)/(count+1)).round())
		var cut := split(out,now,p)
		if cut.has("error"): return cut
		out = cut.recipe
		now = out.legs[-1].id
		var got := extended(out,cut.node,p+Assembly.step(side)*long)
		if got.has("error"): return got
		out = got.recipe
	return {"recipe":out}


## Turned with its piece. Places, mouths and tanks turn; the recipe then says how it stands now.
static func turned(r: Dictionary, size_: Vector2i, turns: int, mirror: bool) -> void:
	var off := Hands.off_of(r)
	var was := {}
	# The middle of an even bore is the first of two cells. Running the other way it is the other one,
	# save along the pipe itself, where an end is an end.
	var s := Assembly.swing(Vector2i.ONE,turns,mirror)
	var even := int(r.bore)%2 == 0
	for id: String in r.nodes:
		was[id] = Assembly.map_point(place_of(r,id)+off,size_,turns,mirror)
		if not even or r.nodes[id].as == "tank": continue
		var by := Vector2i(-1 if s.x < 0 else 0,-1 if s.y < 0 else 0)
		var legs := legs_at(r,id)
		if legs.size() == 1:
			var to_ := Assembly.step(Assembly.map_facing(way(place_of(r,legs[0].a),place_of(r,legs[0].b)),turns,mirror))
			if to_.x != 0: by.x = 0
			else: by.y = 0
		was[id] += by
	var boxes := {}
	for id: String in r.nodes:
		if r.nodes[id].as != "tank": continue
		var box := tank_box(r.nodes[id])
		boxes[id] = Assembly.map_box([box.position.x+off.x,box.position.y+off.y,box.size.x,box.size.y],size_,turns,mirror)
	Hands.turned(r,size_,turns,mirror)
	var to := Hands.off_of(r)
	for id: String in r.nodes:
		var n: Dictionary = r.nodes[id]
		if n.as == "tank":
			var box: Array = boxes[id]
			n.w = box[2]
			n.h = box[3]
			n.at = [int(box[0])+int(box[2])/2-to.x,int(box[1])+int(box[3])/2-to.y]
		elif n.as == "port": n.side = Assembly.map_facing(n.side,turns,mirror)
		else: n.at = [was[id].x-to.x,was[id].y-to.y]
	# A mouth stays just where it was on its wall, whatever way that is counted now.
	for id: String in r.nodes:
		var n: Dictionary = r.nodes[id]
		if n.as != "port": continue
		var box := tank_box(r.nodes[n.of])
		var half := int(r.bore)/2+int(r.wall)+1
		var upright: bool = n.side in ["left","right"]
		var span := (box.size.y if upright else box.size.x)-half*2
		var want: int = (was[id].y-to.y-box.position.y if upright else was[id].x-to.x-box.position.x)-half
		if span > 0: n.t = clampf(float(want)/span,0.0,1.0)
