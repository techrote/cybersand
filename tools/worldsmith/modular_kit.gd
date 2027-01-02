extends "kit.gd"
## Families that lay end to end. Each is drawn from one cross section carried along a line, an
## arc or a fork, and is exactly that section at every socket. That is why they meet.
## Needs no source maps.
const STEEL := 62
const MATTE := 62 | 5 << 16
const SCORED := 62 | 6 << 16
const PALE := 62 | 7 << 16
const ROLLED := 62 | 33 << 16
const TREAD := 62 | 44 << 16
const GREASE := 62 | 119 << 16
const STUDS := 62 | 114 << 16
const TEAL := 62 | 120 << 16
const OXIDE := 63 | 19 << 16
const RAIL := 63 | 21 << 16
const CHIPPED := 63 | 124 << 16
const SIGNAL := 63 | 31 << 16
const COPPER := 69 | 48 << 16
const SERVICE := 314 | 100 << 16
const ORANGE := 314 | 99 << 16
const TAR := 46 | 3 << 16
const BARK := 46 | 37 << 16
const SILVER := 46 | 11 << 16
const MOSS := 97 | 22 << 16
const CANOPY := 97 | 38 << 16
const CAP := 249 | 76 << 16
const WARM := 231 | 25 << 16
const CAGE := 231 | 112 << 16

var dice := RandomNumberGenerator.new()


class Sheet:
	var size: Vector2i
	var layers := {}

	func _init(w: int, h: int) -> void: size = Vector2i(w,h)
	func at(layer: String) -> PackedInt32Array:
		if not layers.has(layer):
			var fresh := PackedInt32Array()
			fresh.resize(size.x*size.y)
			layers[layer] = fresh
		return layers[layer]
	func put(layer: String, x: int, y: int, value: int) -> void:
		if x < 0 or y < 0 or x >= size.x or y >= size.y: return
		at(layer)
		layers[layer][y*size.x+x] = value
	func box(layer: String, x: int, y: int, w: int, h: int, value: int) -> void:
		for j: int in range(y,y+h): for i: int in range(x,x+w): put(layer,i,j,value)
	func line(layer: String, a: Vector2, b: Vector2, wide: float, value: int) -> void:
		for y: int in range(floori(minf(a.y,b.y)-wide),ceili(maxf(a.y,b.y)+wide)+1):
			for x: int in range(floori(minf(a.x,b.x)-wide),ceili(maxf(a.x,b.x)+wide)+1):
				var p := Vector2(x+0.5,y+0.5)
				if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) <= wide*0.5: put(layer,x,y,value)


## A centre line: {kind "line", a, b} or {kind "arc", o, r, from, to} in quarter turns.
## Gives [signed distance, how far along, whole length] of the nearest of them.
static func nearest(path: Array, p: Vector2) -> Array:
	var best := [1e9,0.0,1.0]
	for part: Dictionary in path:
		var got: Array
		if part.kind == "line":
			var q := Geometry2D.get_closest_point_to_segment(p,part.a,part.b)
			var way: Vector2 = (part.b-part.a).normalized()
			got = [p.distance_to(q)*(1.0 if way.cross(p-q) >= 0.0 else -1.0),q.distance_to(part.a),part.a.distance_to(part.b)]
		else:
			var v: Vector2 = p-part.o
			var turn := clampf(v.angle(),part.from,part.to)
			var q: Vector2 = part.o+Vector2.from_angle(turn)*part.r
			got = [v.length()-part.r if is_equal_approx(turn,v.angle()) else p.distance_to(q),absf(turn-part.from)*part.r,absf(part.to-part.from)*part.r]
		if absf(got[0]) < absf(best[0]): best = got
	return best


func socket(id: String, x: int, y: int, facing: String, kind: String, family: String, span: int, stock := "any") -> Dictionary:
	return {"id":id,"at":[x,y],"facing":facing,"kind":kind,"family":family,"span":span,"stock":stock}


func finished(title: String, sheet: Sheet, sockets: Array, carve: Array = []) -> Dictionary:
	var asset := Assembly.fresh(title,sheet.size)
	for layer: String in sheet.layers:
		var rows: Array = Capture.Foundry.pack(sheet.layers[layer],sheet.size)
		if rows.is_empty(): continue
		if layer == "play": asset.play.cells = rows
		else: asset.rear[layer] = {"cells":rows,"carve":[],"depth":{"background":0.45,"scripted":0.0,"effects":0.05}[layer],"opacity":1.0}
	asset.play.carve = carve
	asset.sockets = sockets
	asset.origin = [sheet.size.x/2,sheet.size.y/2]
	asset.provenance = {"map":"Drawn for Worldsmith II"}
	return asset


func add(asset: Dictionary, category: String, tags: Array, note := "", more := {}) -> void:
	if category == "Deck": asset.fixed = ["turn"]          # a floor on its side is not one
	if not note.is_empty(): asset.note = note
	keep(asset,category,tags,more)


func run() -> void:
	await begin()
	deck()
	girder()
	main_()
	conduit()
	ladder()
	fittings()
	burrow()
	root_()
	growths()
	end()


# ---- steel -----------------------------------------------------------------------------------

# Six cells of plate carry on from piece to piece. The rail stands behind Play, so one walks past it.
func _plate(s: Sheet, x: int, w: int, seed_: int) -> void:
	s.box("play",x,30,w,2,TREAD)
	s.box("play",x,32,w,3,MATTE)
	s.box("play",x,35,w,1,SCORED)
	s.box("scripted",x,2,w,3,RAIL)
	s.box("scripted",x,5,w,1,GREASE)
	s.box("scripted",x,16,w,2,MATTE)
	s.box("scripted",x,25,w,5,OXIDE)
	s.box("scripted",x,36,w,2,GREASE)
	s.box("scripted",x,38,w,5,OXIDE)
	s.box("scripted",x,43,w,2,SCORED)
	dice.seed = seed_
	for n: int in w/20:
		var at := x+dice.randi_range(1,maxi(1,w-7))
		s.box("scripted",at,26,dice.randi_range(2,5),dice.randi_range(1,3),CHIPPED)


func _post(s: Sheet, x: int) -> void:
	s.box("scripted",x,1,4,29,MATTE)
	s.box("scripted",x,1,1,29,SCORED)
	s.box("scripted",x-1,23,6,2,GREASE)
	s.box("scripted",x-1,36,6,9,GREASE)
	s.put("scripted",x+1,38,PALE)
	s.put("scripted",x+1,42,PALE)


func deck() -> void:
	var plate := func(id: String, x: int, way: String) -> Dictionary: return socket(id,x,32,way,"edge","deck",6,"steel")
	for n: int in 2:
		var s := Sheet.new(48,46)
		_plate(s,0,48,11+n)
		_post(s,22)
		if n == 1:
			s.box("scripted",5,8,13,7,CHIPPED)
			s.box("scripted",6,9,11,5,SIGNAL)
			s.box("scripted",8,11,7,1,MATTE)
		add(finished(["Deck length","Deck length, signed"][n],s,[plate.call("left",0,"left"),plate.call("right",47,"right")]),"Deck",["deck","floor","rail"],"Six cells of plate to stand on. The rail is behind it.")
	var f := Sheet.new(8,46)
	_plate(f,0,8,5)
	f.box("play",3,30,2,6,SCORED)
	add(finished("Deck filler",f,[plate.call("left",0,"left"),plate.call("right",7,"right")]),"Deck",["deck","floor"],"Eight cells, to make up a length.")
	# Two raking braces down to a shoe, bolted to the wall behind: the plate between them is a zone fixed to the hull.
	var k := Sheet.new(48,92)
	_plate(k,0,48,14)
	_post(k,22)
	for side: int in [-1,1]:
		k.line("scripted",Vector2(24+side*21,44),Vector2(24+side*3,84),3.0,GREASE)
		k.line("scripted",Vector2(24+side*21,43),Vector2(24+side*3,83),1.0,SCORED)
	k.box("scripted",17,82,14,8,OXIDE)
	k.box("scripted",19,84,2,2,PALE)
	k.box("scripted",27,84,2,2,PALE)
	var braced := finished("Deck on braces",k,[plate.call("left",0,"left"),plate.call("right",47,"right")])
	braced.structures.regions = [{"id":"bolted plate","box":[16,30,16,6],"fixed":true}]
	add(braced,"Deck",["deck","floor","accent"],"Bolted to the wall behind, and holds the lengths on either side of it.")
	var e := Sheet.new(16,46)
	_plate(e,0,16,9)
	_post(e,9)
	e.box("play",13,28,3,9,STUDS)
	e.box("scripted",13,0,3,46,0)
	add(finished("Deck end",e,[plate.call("open side",0,"left")]),"Deck",["deck","end"])
	# A hatch: the plate goes on, a ladder leaves through it.
	var h := Sheet.new(56,46)
	_plate(h,0,56,21)
	_post(h,2)
	_post(h,50)
	for x: int in range(20,36): for y: int in range(30,36): h.put("play",x,y,0)
	h.box("play",18,30,2,6,PALE)
	h.box("play",36,30,2,6,PALE)
	h.box("scripted",20,25,16,21,0)
	_rungs(h,20,6,40)
	var hatch := finished("Deck hatch",h,[plate.call("left",0,"left"),plate.call("right",55,"right"),socket("ladder",28,45,"down","decor","ladder",16)],[[20,30,16,6]])
	hatch.structures.foreground = [{"id":"hatch ladder","box":[20,8,16,38],"material":STEEL,"physical":false,"joins":[],"traversal":"ladder"}]
	add(hatch,"Deck",["deck","ladder","by hand"],"The plate goes on, and a ladder leaves through it.")


func _rungs(s: Sheet, x: int, y: int, h: int) -> void:
	s.box("scripted",x,y,2,h,MATTE)
	s.box("scripted",x+14,y,2,h,MATTE)
	s.box("scripted",x,y,1,h,SCORED)
	for j: int in range(y+2,y+h,6): s.box("scripted",x+2,j,12,2,PALE if (j/6)%4 == 0 else SCORED)


func ladder() -> void:
	for part: Array in [["Ladder length",48],["Ladder filler",12]]:
		var s := Sheet.new(16,part[1])
		_rungs(s,0,0,part[1])
		var made := finished(part[0],s,[socket("top",7,0,"up","decor","ladder",16),socket("foot",7,part[1]-1,"down","decor","ladder",16)])
		made.structures.foreground = [{"id":"ladder","box":[0,0,16,part[1]],"material":STEEL,"physical":false,"joins":[],"traversal":"ladder"}]
		add(made,"Deck",["ladder"],"One climbs it. It hangs on nothing.")
	var foot := Sheet.new(24,14)
	_rungs(foot,4,0,10)
	foot.box("scripted",0,9,24,5,OXIDE)
	foot.box("scripted",0,9,24,1,SCORED)
	var made := finished("Ladder foot",foot,[socket("top",11,0,"up","decor","ladder",16)])
	made.structures.foreground = [{"id":"ladder","box":[4,0,16,14],"material":STEEL,"physical":false,"joins":[],"traversal":"ladder"}]
	add(made,"Deck",["ladder","end"])


# Two chords and a lattice between, sixteen deep. Real steel with real holes.
func girder() -> void:
	var web := func(s: Sheet, x: int, y: int, w: int, h: int) -> void:
		s.box("play",x,y,w,h,STUDS)
		s.box("play",x+1,y+1,w-2,h-2,OXIDE)
		for p: Vector2i in [Vector2i(3,3),Vector2i(w-5,3),Vector2i(3,h-5),Vector2i(w-5,h-5)]: s.box("play",x+p.x,y+p.y,2,2,PALE)
	var chords := func(s: Sheet, x: int, w: int, y: int) -> void:
		for top: int in [y,y+13]:
			s.box("play",x,top,w,3,OXIDE)
			s.box("play",x,top,w,1,SCORED if top == y else GREASE)
	var s := Sheet.new(48,16)
	chords.call(s,0,48,0)
	for n: int in 2:
		s.line("play",Vector2(n*24,14),Vector2(n*24+12,2),2.6,MATTE)
		s.line("play",Vector2(n*24+12,2),Vector2(n*24+24,14),2.6,MATTE)
	for x: int in [10,34]: s.box("play",x,0,5,5,STUDS)
	chords.call(s,0,2,0)
	var two := func(w: int) -> Array: return [socket("left",0,7,"left","edge","girder",16,"steel"),socket("right",w-1,7,"right","edge","girder",16,"steel")]
	add(finished("Girder length",s,two.call(48)),"Girder",["girder","frame"],"Steel with real holes. What is fine falls through it.")
	var p := Sheet.new(16,16)
	web.call(p,0,0,16,16)
	add(finished("Girder splice",p,two.call(16)),"Girder",["girder","frame"])
	var f := Sheet.new(8,16)
	f.box("play",0,0,8,16,OXIDE)
	f.box("play",0,0,8,1,SCORED)
	f.box("play",3,2,2,12,MATTE)
	add(finished("Girder filler",f,two.call(8)),"Girder",["girder","frame"])
	var c := Sheet.new(32,32)
	web.call(c,8,0,24,24)
	chords.call(c,0,9,0)
	c.box("play",16,23,3,9,OXIDE)
	c.box("play",29,23,3,9,OXIDE)
	c.box("play",16,23,1,9,SCORED)
	c.box("play",31,23,1,9,GREASE)
	add(finished("Girder corner",c,[socket("left",0,7,"left","edge","girder",16,"steel"),socket("down",23,31,"down","edge","girder",16,"steel")]),"Girder",["girder","frame","corner"])
	var t := Sheet.new(48,32)
	web.call(t,8,0,32,24)
	chords.call(t,0,9,0)
	chords.call(t,39,9,0)
	t.box("play",16,23,3,9,OXIDE)
	t.box("play",29,23,3,9,OXIDE)
	t.box("play",16,23,1,9,SCORED)
	t.box("play",31,23,1,9,GREASE)
	add(finished("Girder tee",t,two.call(48)+[socket("down",23,31,"down","edge","girder",16,"steel")]),"Girder",["girder","frame","junction"])
	var e := Sheet.new(8,24)
	e.box("play",0,4,5,16,OXIDE)
	e.box("play",0,4,5,1,SCORED)
	e.box("play",4,0,4,24,STUDS)
	add(finished("Girder shoe",e,[socket("open side",0,11,"left","edge","girder",16,"steel")]),"Girder",["girder","frame","end"],"Bolts flat against a wall.",{"sockets":[["wall",7,11,"right","mount"]]})


# ---- carried along a line --------------------------------------------------------------------

## The same section, `half` cells either side of a centre line, for a length, a bend, a fork, a
## crossing and an end. `ink` gets (layer sheet, x, y, signed distance, along, length).
func carried(half: int, role: String, long: int) -> Dictionary:
	var h := float(half)
	match role:
		"run": return {"size":Vector2i(long,half*2),"path":[{"kind":"line","a":Vector2(0,h),"b":Vector2(long,h)}],"ends":[["left",0,half-1,"left"],["right",long-1,half-1,"right"]]}
		"corner":
			var r := float(long)
			return {"size":Vector2i(long+half,long+half),"path":[{"kind":"arc","o":Vector2(0,r+h),"r":r,"from":-PI/2.0,"to":0.0}],"ends":[["left",0,half-1,"left"],["down",long-1,long+half-1,"down"]]}
		"tee": return {"size":Vector2i(long,half*2+long/2-half),"path":[{"kind":"line","a":Vector2(0,h),"b":Vector2(long,h)},{"kind":"line","a":Vector2(long/2.0,h),"b":Vector2(long/2.0,half+long/2.0)}],
			"ends":[["left",0,half-1,"left"],["right",long-1,half-1,"right"],["down",long/2-1,half+long/2-1,"down"]]}
		"cross": return {"size":Vector2i(long,long),"path":[{"kind":"line","a":Vector2(0,long/2.0),"b":Vector2(long,long/2.0)},{"kind":"line","a":Vector2(long/2.0,0),"b":Vector2(long/2.0,long)}],
			"ends":[["left",0,long/2-1,"left"],["right",long-1,long/2-1,"right"],["down",long/2-1,long-1,"down"],["up",long/2-1,0,"up"]]}
	return {"size":Vector2i(long,half*2),"path":[{"kind":"line","a":Vector2(0,h),"b":Vector2(long-half,h)}],"ends":[["open side",0,half-1,"left"]]}


## How far a cell is from every socket face, so that what is free in a piece is still at its ends.
static func calm(ends: Array, p: Vector2, over: float) -> float:
	var least := 1e9
	for e: Array in ends: least = minf(least,absf(p.x-(e[1]+0.5)) if e[3] in ["left","right"] else absf(p.y-(e[2]+0.5)))
	return smoothstep(0.0,over,least)


func sockets_of(shape: Dictionary, kind: String, family: String, span: int, stock: String) -> Array:
	return shape.ends.map(func(e: Array) -> Dictionary: return socket(e[0],e[1],e[2],e[3],kind,family,span,stock))


# A bore of twelve, a wall of four, and a collar where two lengths meet. Water really goes through.
func main_() -> void:
	for part: Array in [["Water main","run",48,""],["Water main, sighted","run",48,""],["Water main, strapped","run",48,"accent"],["Water main, short","run",24,""],["Main coupling","run",8,""],["Main bend","corner",26,"corner"],["Main tee","tee",52,"junction"],["Main cross","cross",52,"junction"],["Main cap","end",22,"end"]]:
		var shape := carried(12,part[1],part[2])
		var s := Sheet.new(shape.size.x,shape.size.y)
		var bore := PackedInt32Array()
		bore.resize(shape.size.x*shape.size.y)
		for y: int in shape.size.y:
			for x: int in shape.size.x:
				var p := Vector2(x+0.5,y+0.5)
				var got := nearest(shape.path,p)
				var d := absf(got[0])
				if part[1] == "end" and got[1] >= got[2]-0.01 and d < 10.0: d = maxf(d,6.1 if p.x > part[2]-12 else d)
				if d < 6.0: bore[y*shape.size.x+x] = 1; continue
				var collar: bool = part[1] == "run" and part[2] == 8
				for e: Array in shape.ends: if (absf(p.x-e[1]-0.5) if e[3] in ["left","right"] else absf(p.y-e[2]-0.5)) < 3.0 and d < 12.0: collar = true
				if d >= (12.0 if collar else 10.0): continue
				var lit: bool = got[0] < 0.0 if part[1] != "corner" else got[0] > 0.0
				var value := ROLLED if d < 7.5 else (COPPER if int(got[1])%24 < 9 and d < 9.0 and lit else TEAL)
				if d >= 9.0: value = PALE if lit else GREASE
				if collar: value = STUDS if d < 11.0 else SCORED
				if "sighted" in part[0] and absf(p.x-24.0) < 9.0 and d < 10.0: value = 72 | 13 << 16
				if "sighted" in part[0] and absf(absf(p.x-24.0)-10.0) < 1.1: value = SCORED
				if part[3] == "accent" and absf(p.x-24.0) < 5.0: value = STUDS if absf(p.x-24.0) < 4.0 else PALE
				s.put("play",x,y,value)
				# The water shows against something.
		for y: int in shape.size.y: for x: int in shape.size.x: if bore[y*shape.size.x+x]: s.put("scripted",x,y,GREASE)
		var carve := Capture.Foundry.pack(bore,shape.size).map(func(row: Array) -> Array: return row.slice(0,4))
		var made := finished(part[0],s,sockets_of(shape,"pipe","main",12,"any"),carve)
		# The strap is bolted to the wall behind. In the owner's terms: steel in a zone fixed to the hull.
		if part[3] == "accent": made.structures.regions = [{"id":"strap over","box":[19,2,10,4],"fixed":true},{"id":"strap under","box":[19,18,10,4],"fixed":true}]
		add(made,"Water main",["pipe","water"]+([part[3]] if not part[3].is_empty() else []),"Strapped to the wall behind, and holds the lengths on either side of it." if part[3] == "accent" else "Open inside: what goes in at one end comes out at the other." if part[1] == "run" else "")


# Four lines side by side behind Play. Nothing flows in them and nothing hangs from them.
func conduit() -> void:
	var lanes := [SERVICE,COPPER,ORANGE,SERVICE]
	for part: Array in [["Conduit run","run",48,""],["Conduit strap","run",16,"accent"],["Conduit, short","run",24,""],["Conduit filler","run",8,""],["Conduit bend","corner",26,"corner"],["Conduit box","tee",48,"junction"],["Conduit crossing","cross",48,"junction"],["Conduit cabinet","end",26,"end"]]:
		var shape := carried(12,part[1],part[2])
		var s := Sheet.new(shape.size.x,shape.size.y)
		for y: int in shape.size.y:
			for x: int in shape.size.x:
				var p := Vector2(x+0.5,y+0.5)
				var got := nearest(shape.path,p)
				var across: float = got[0]
				if part[1] == "corner" or p.x < 0.0: across = -across
				elif part[1] in ["tee","cross"] and absf(p.y-(12.0 if part[1] == "tee" else 24.0)) > 12.0: across = -across
				if absf(across) >= 11.0: continue
				var lane := floorf((across+11.0)/5.5)
				var inside := across+11.0-lane*5.5
				if inside < 4.4: s.put("scripted",x,y,lanes[clampi(int(lane),0,3)] if inside > 0.9 else ROLLED)
		var middle := Vector2i.ZERO
		if part[1] == "tee": middle = Vector2i(24,12)
		if part[1] == "cross": middle = Vector2i(24,24)
		if part[1] == "end": middle = Vector2i(14,12)
		if middle != Vector2i.ZERO:
			s.box("scripted",middle.x-12,middle.y-12,24,24,GREASE)
			s.box("scripted",middle.x-11,middle.y-11,22,22,TEAL)
			s.box("scripted",middle.x-11,middle.y-11,22,1,PALE)
			s.box("scripted",middle.x-7,middle.y-6,14,1,GREASE)
			s.box("scripted",middle.x-7,middle.y-3,14,1,GREASE)
			s.box("scripted",middle.x+4,middle.y+3,3,3,CAGE)
			for q: Vector2i in [Vector2i(-9,-9),Vector2i(8,-9),Vector2i(-9,8),Vector2i(8,8)]: s.put("scripted",middle.x+q.x,middle.y+q.y,PALE)
		if part[3] == "accent":
			s.box("scripted",5,0,6,24,SCORED)
			s.box("scripted",5,0,1,24,PALE)
			s.box("scripted",7,1,2,2,GREASE)
			s.box("scripted",7,21,2,2,GREASE)
		add(finished(part[0],s,sockets_of(shape,"decor","conduit",22,"any")),"Conduit",["conduit","service"]+([part[3]] if not part[3].is_empty() else []),"Behind Play. It only looks joined." if part[1] == "run" else "")


# ---- fittings --------------------------------------------------------------------------------

func fittings() -> void:
	var lamp := Sheet.new(18,20)
	lamp.box("scripted",6,0,6,3,STUDS)
	lamp.box("scripted",8,3,2,4,GREASE)
	lamp.box("scripted",3,7,12,3,MATTE)
	lamp.box("scripted",4,10,10,7,CAGE)
	lamp.box("scripted",5,17,8,1,CAGE)
	lamp.box("scripted",3,10,1,6,GREASE)
	lamp.box("scripted",14,10,1,6,GREASE)
	var made := finished("Cage lamp",lamp,[socket("bracket",8,0,"up","mount","",4)])
	made.lights = [Lights.fresh("spot",Vector2(9,15)).merged({"name":"Cage lamp","aim":90.0,"spread":128.0,"reach":270.0,"strength":3.0,"soft":0.4,"falloff":0.5,"colour":"ffb060"},true)]
	add(made,"Fittings",["lamp","light","mount"],"Hangs under something solid.")
	var wall := Sheet.new(20,16)
	wall.box("scripted",0,4,3,9,STUDS)
	wall.box("scripted",3,7,5,2,GREASE)
	wall.box("scripted",8,3,10,10,MATTE)
	wall.box("scripted",9,5,9,7,CAGE)
	made = finished("Bulkhead lamp",wall,[socket("plate",0,8,"left","mount","",5)])
	made.lights = [Lights.fresh("spot",Vector2(14,8)).merged({"name":"Bulkhead lamp","aim":28.0,"spread":150.0,"reach":230.0,"strength":2.8,"soft":0.45,"falloff":0.5,"colour":"ffc080"},true)]
	add(made,"Fittings",["lamp","light","mount"],"Sits against a wall.")


# ---- wood ------------------------------------------------------------------------------------

## Strands that swell and cross between the ends of a piece and lie in the same lanes at them.
func strand(v: float, along: float, free: float, seed_: float) -> int:
	var lane := v*4.0+free*(sin(along*0.085+seed_)*0.9+sin(along*0.19+seed_*2.3+v*3.0)*0.45)
	var inside := fposmod(lane,1.0)
	if inside < 0.20: return TAR
	if inside > 0.80 and free > 0.25 and sin(along*0.16+floorf(lane)*2.4+seed_) > 0.45: return SILVER
	return BARK


# Two woven walls and a way between them, forty-four wide.
func burrow() -> void:
	for part: Array in [["Root passage","run",64,1.0,""],["Root passage, knotted","run",64,4.2,""],["Root passage, sagging","run",72,7.7,""],["Root passage, short","run",16,2.0,""],["Root passage bend","corner",54,3.1,"corner"],["Root passage fork","tee",108,5.3,"junction"],["Root passage crossing","cross",108,6.4,"junction"],["Root passage end","end",70,8.8,"end"]]:
		var shape := carried(34,part[1],part[2])
		var s := Sheet.new(shape.size.x,shape.size.y)
		var bore := PackedInt32Array()
		bore.resize(shape.size.x*shape.size.y)
		dice.seed = int(part[3]*10)
		for y: int in shape.size.y:
			for x: int in shape.size.x:
				var p := Vector2(x+0.5,y+0.5)
				var got := nearest(shape.path,p)
				var d := absf(got[0])
				var free := calm(shape.ends,p,15.0)
				var turn: float = p.angle_to_point(Vector2(shape.size)*0.5)
				var inner: float = 22.0+free*(sin(got[1]*0.11+part[3]+signf(got[0])*2.0)*2.6+sin(got[1]*0.27+part[3]*3.0+turn)*1.5)
				var outer: float = 33.9-free*(1.0+absf(sin(got[1]*0.07+part[3]*1.7+signf(got[0])))*3.4)
				if d < inner: bore[y*shape.size.x+x] = 1; continue
				if d >= outer: continue
				var value := strand((d-inner)/maxf(4.0,outer-inner),got[1],free,part[3])
				# Moss lies where something can lie, and not everywhere.
				var floor_: bool = nearest(shape.path,p-Vector2(0,1))[0] != got[0] and absf(nearest(shape.path,p-Vector2(0,3))[0]) < inner
				if floor_ and free > 0.3 and sin(x*0.13+part[3]*5.0)+0.5*sin(x*0.41+part[3]) > 0.15: value = MOSS
				s.put("play",x,y,value)
		# Behind the way: a few thin roots crossing, and mostly nothing.
		for n: int in (0 if part[2] < 20 else 3 if part[1] in ["run","end"] else 5):
			var a := Vector2(dice.randf_range(10,shape.size.x-10),dice.randf_range(0.1,0.5)*shape.size.y)
			var lean := dice.randf_range(-0.5,0.5)
			var long := dice.randf_range(18,46)
			for j: int in int(long):
				var q := Vector2i((a+Vector2(lean*j+sin(j*0.16+n)*2.0,j)).floor())
				var wide := 3 if j < long*0.35 else 2 if j < long*0.7 else 1
				for i: int in wide:
					if Rect2i(Vector2i.ZERO,shape.size).has_point(q+Vector2i(i,0)) and bore[q.y*shape.size.x+q.x+i]: s.put("scripted",q.x+i,q.y,TAR if i else BARK)
		var carve := Capture.Foundry.pack(bore,shape.size).map(func(row: Array) -> Array: return row.slice(0,4))
		add(finished(part[0],s,sockets_of(shape,"pipe","root passage",44,"any"),carve),"Root passage",["root","passage","organic"]+([part[4]] if not part[4].is_empty() else []),"Real wood round an open way. It clears what it goes through." if part[1] == "run" else "")


# One limb, twenty thick, that bends and forks and runs out.
func root_() -> void:
	for part: Array in [["Limb","run",56,1.3,""],["Limb, gnarled","run",56,5.1,""],["Limb, short","run",12,2.2,""],["Limb bend","corner",36,3.3,"corner"],["Limb fork","tee",72,4.4,"junction"],["Limb tip","end",74,6.1,"end"]]:
		var shape := carried(10,part[1],part[2])
		if part[1] == "end": shape.path = [{"kind":"line","a":Vector2(0,10),"b":Vector2(part[2],10)}]
		var s := Sheet.new(shape.size.x,shape.size.y)
		for y: int in shape.size.y:
			for x: int in shape.size.x:
				var p := Vector2(x+0.5,y+0.5)
				var free := calm(shape.ends,p,14.0)
				if part[1] == "end": p.y += sin(x*0.07)*3.0*free
				var got := nearest(shape.path,p)
				var thick: float = 10.0-free*(0.6+absf(sin(got[1]*0.13+part[3]))*1.9)
				if part[1] == "end": thick *= 1.0-pow(got[1]/got[2],1.5)*0.94
				if absf(got[0]) >= thick: continue
				s.put("play",x,y,strand((got[0]/maxf(thick,1.0)+1.0)*0.5,got[1],free,part[3]))
		add(finished(part[0],s,sockets_of(shape,"edge","limb",20,"wood")),"Limb",["root","branch","organic"]+([part[4]] if not part[4].is_empty() else []),"Solid wood from socket to socket." if part[1] == "run" else "")


# What sits on wood and stone: caps that carry their own small light.
func growths() -> void:
	dice.seed = 77
	var s := Sheet.new(44,26)
	for cap: Array in [[13,8,11,4],[27,13,13,5],[10,18,8,3],[21,22,6,2]]:
		for y: int in range(-cap[3],2):
			var half: float = sqrt(maxf(0.0,1.0-pow(float(y)/(cap[3]+0.5),2)))*cap[2]
			for x: int in range(0,ceili(half)):
				s.put("scripted",cap[0]-10+x,cap[1]+y,CAP if y > -2 else BARK if y > -cap[3]+1 else SILVER)
	var made := finished("Shelf fungus",s,[socket("foot",0,13,"left","mount","",7)])
	made.lights = [Lights.fresh("panel",Vector2(14,16)).merged({"name":"Fungus","aim":60.0,"spread":300.0,"reach":170.0,"length":34.0,"width":26.0,"strength":1.0,"soft":1.0,"falloff":1.1,"colour":"ffcf7a"},true)]
	add(made,"Growths",["fungus","light","mount","organic"],"Grows out of a wall.")
	s = Sheet.new(34,30)
	for stalk: Array in [[9,13,6,2.0],[18,22,9,2.6],[27,10,5,1.6]]:
		for j: int in stalk[1]:
			var x: float = stalk[0]+sin(j*0.2+stalk[0])*1.2
			for i: int in maxi(1,int(stalk[3])): s.put("scripted",int(x)+i,29-j,SILVER if i == 0 else BARK)
		var top: int = 29-stalk[1]
		for y: int in range(-4,2):
			var half: float = sqrt(maxf(0.0,1.0-pow(y/5.0,2)))*stalk[2]
			for x: int in range(-floori(half),ceili(half)): s.put("scripted",stalk[0]+1+x,top+y,CAP if y >= -1 else 249)
	made = finished("Lantern caps",s,[socket("foot",16,29,"down","mount","",8)])
	made.lights = [Lights.fresh("panel",Vector2(18,12)).merged({"name":"Caps","aim":270.0,"spread":360.0,"reach":180.0,"length":30.0,"width":24.0,"strength":1.05,"soft":1.0,"falloff":1.1,"colour":"ffd488"},true)]
	add(made,"Growths",["fungus","light","mount","organic"],"Stands on something solid.")
