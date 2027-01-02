extends RefCounted

## Lays pieces of one family end to end, socket to socket: along a route with its corners, in a
## row, or as a mirrored pair. What comes out is an ordinary piece made of pieces, so it is
## previewed, refused, placed and undone like any other. Nothing is drawn that no piece has:
## where a family has no corner, a route that turns is refused and says so.
##
## Same kit, route and seed: same result.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const MOST := 256
const SLACK := 20
const ROLES := ["run","corner","tee","cross","end"]

var family := ""
var pieces := {}               # role -> [asset, …]
var _turned := {}              # "role:n:turns:mirror" -> {asset, ways} or {}


func _init(name: String, assets: Array) -> void:
	family = name
	for role: String in ROLES: pieces[role] = []
	for asset: Dictionary in assets:
		var role: String = Assembly.roles(asset).get(name,"")
		if pieces.has(role): pieces[role].append(asset)


func has(role: String) -> bool: return not pieces[role].is_empty()


## "3 lengths · corner · tee · end", or what is missing.
func line() -> String:
	var told := PackedStringArray()
	for role: String in ROLES: if has(role): told.append(role if pieces[role].size() == 1 else "%d %ss" % [pieces[role].size(),role])
	var gone := ROLES.filter(func(r: String) -> bool: return not has(r))
	return " · ".join(told)+("" if gone.is_empty() else "\nNo "+", ".join(gone))


# One piece one way round, and its sockets of this family by where they face.
func _way(role: String, n: int, turns: int, mirror: bool) -> Dictionary:
	var key := "%s:%d:%d:%s" % [role,n,turns,mirror]
	if not _turned.has(key):
		var made := Assembly.turned(pieces[role][n],turns,mirror)
		if made.has("error"): _turned[key] = {}
		else:
			var ways := {}
			for socket: Dictionary in made.asset.sockets: if socket.get("family","") == family and not socket.has("join"): ways[socket.facing] = socket
			_turned[key] = {"asset":made.asset,"ways":ways}
	return _turned[key]


## Every piece of a role that faces exactly these ways, the least turned of each.
func facing(role: String, want: Array) -> Array:
	var out := []
	for n: int in pieces[role].size():
		for how: Array in [[0,false],[0,true],[1,false],[3,false],[2,false],[1,true],[3,true],[2,true]]:
			var got := _way(role,n,how[0],how[1])
			if got.is_empty() or got.ways.size() != want.size() or not want.all(func(w: String) -> bool: return got.ways.has(w)): continue
			out.append(got.merged({"n":n}))
			break
	return out


static func back(way: String) -> String: return Assembly.FACINGS[(Assembly.FACINGS.find(way)+2)%4]


## Straight legs only. A slanting leg becomes two, the longer first unless `bend`.
static func squared(points: Array, bend := false) -> Array:
	var out: Array[Vector2i] = []
	for p: Vector2i in points:
		if out.is_empty(): out.append(p); continue
		var was: Vector2i = out[-1]
		var by := p-was
		if by == Vector2i.ZERO: continue
		# A hand is never quite level. Less than this across is not meant as a turn.
		if mini(absi(by.x),absi(by.y)) <= SLACK:
			if absi(by.x) >= absi(by.y): p.y = was.y
			else: p.x = was.x
			by = p-was
			if by == Vector2i.ZERO: continue
		if by.x != 0 and by.y != 0: out.append(Vector2i(p.x,was.y) if (absi(by.x) >= absi(by.y)) != bend else Vector2i(was.x,p.y))
		out.append(p)
	# A point halfway along a straight leg is no corner.
	var i := 1
	while i < out.size()-1:
		if (out[i]-out[i-1]).sign() == (out[i+1]-out[i]).sign(): out.remove_at(i)
		else: i += 1
	return out


static func way_of(by: Vector2i) -> String:
	if absi(by.x) >= absi(by.y): return "right" if by.x >= 0 else "left"
	return "down" if by.y > 0 else "up"


static func _along(by: Vector2i, way: String) -> int:
	var step := Assembly.step(way)
	return by.x*step.x+by.y*step.y


## options: {seed, ends, every, from, tees}.
##  from: a socket {at, facing} the route starts at, instead of a closed end.
##  close: false leaves the far end open for the next piece.
##  tees: cells beside the route where it should branch. every: a marked length each so many.
## {"parts", "route", "open", "notes"} or {"error"}.
func lay(points: Array, options := {}) -> Dictionary:
	if not has("run"): return {"error":"Nothing on the shelf continues a run of “%s”. A length has two sockets that face apart." % family}
	var route := squared(points,options.get("bend",false))
	if route.size() < 2: return {"error":"Drag further."}
	var out := {"parts":[],"route":route,"open":[],"notes":[],"roles":[]}
	var dice := RandomNumberGenerator.new()
	dice.seed = int(options.get("seed",1))
	var way := way_of(route[1]-route[0])
	var at: Vector2i = route[0]
	var ends: bool = options.get("ends",true)
	if options.has("from"):
		if options.from.facing != way: return {"error":"It leaves that socket to the %s." % options.from.facing}
		at = Structures.point(options.from.at)+Assembly.step(way)
		# The route runs through the socket, wherever in it the hand began.
		if way in ["left","right"]:
			if route.size() > 2: route[1] = Vector2i(route[1].x,at.y)
			else: route[1].y = at.y
		else:
			if route.size() > 2: route[1] = Vector2i(at.x,route[1].y)
			else: route[1].x = at.x
		route[0] = at
	elif ends and has("end"):
		var caps := facing("end",[way])
		if caps.is_empty(): out.notes.append("The end piece cannot face %s, so it stays open." % way)
		else:
			# The closed end is part of what was drawn, so it starts where the hand did.
			var cap: Dictionary = caps[dice.randi()%caps.size()]
			at = _lay_one(out,cap,"end",at+Assembly.step(way)*(_deep(cap,way)-1)-Structures.point(cap.ways[way].at),way)
	var tees: Array = options.get("tees",[]).duplicate()
	var laid := 0
	for leg: int in range(1,route.size()):
		way = way_of(route[leg]-route[leg-1])
		var left := _along(route[leg]-at,way)
		var turn := {}
		var next := ""
		if leg < route.size()-1:
			next = way_of(route[leg+1]-route[leg])
			if not has("corner"): return {"error":"“%s” has no corner piece. It can only run straight." % family}
			var bends := facing("corner",[back(way),next])
			if bends.is_empty(): return {"error":"No corner of “%s” goes from %s to %s." % [family,way,next]}
			turn = bends[dice.randi()%bends.size()]
			var inward := Structures.point(turn.ways[back(way)].at)
			var outward := Structures.point(turn.ways[next].at)
			left -= _along(outward-inward,way)
		var lengths := _lengths(way)
		if lengths.is_empty(): return {"error":"No length of “%s” runs %s. Its author fixed it." % [family,way]}
		# Branches on this leg, nearest first.
		var here := []
		for tee: Vector2i in tees:
			var far := _along(tee-at,way)
			var side := tee-(at+Assembly.step(way)*far)
			if far > 0 and far < left and side != Vector2i.ZERO and absi(side.x)+absi(side.y) <= 96: here.append([far,way_of(side),tee])
		here.sort()
		for branch: Array in here:
			var joints := facing("tee",[way,back(way),branch[1]])
			tees.erase(branch[2])
			if joints.is_empty(): out.notes.append("No branch of “%s” opens %s here." % [family,branch[1]]); continue
			var tee: Dictionary = joints[dice.randi()%joints.size()]
			var middle := _along(Structures.point(tee.ways[branch[1]].at)-Structures.point(tee.ways[back(way)].at),way)
			var gone := _fill(out,lengths,at,way,branch[0]-middle,dice,options,laid)
			if gone.has("error"): return gone
			laid = gone.laid
			left -= _along(gone.at-at,way)
			at = _lay_one(out,tee,"tee",gone.at-Structures.point(tee.ways[back(way)].at),way)
			left -= _along(at-gone.at,way)
		var tail := {}
		if leg == route.size()-1 and ends and options.get("close",true) and has("end"):
			var caps := facing("end",[back(way)])
			if caps.is_empty(): out.notes.append("The end piece cannot face %s, so it stays open." % back(way))
			else:
				tail = caps[dice.randi()%caps.size()]
				left -= _deep(tail,back(way))
		var filled := _fill(out,lengths,at,way,left,dice,options,laid)
		if filled.has("error"): return filled
		laid = filled.laid
		at = filled.at
		if not turn.is_empty():
			at = _lay_one(out,turn,"corner",at-Structures.point(turn.ways[back(way)].at),next)
			# What the lengths could not make up moves the rest of the route along with it.
			route[leg] = _cross(out.parts[-1],turn,back(way),next)
			if leg+1 < route.size(): route[leg+1] = Vector2i(route[leg+1].x,route[leg].y) if next in ["left","right"] else Vector2i(route[leg].x,route[leg+1].y)
		elif not tail.is_empty(): at = _lay_one(out,tail,"end",at-Structures.point(tail.ways[back(way)].at),"")
		else: out.open.append({"at":at-Assembly.step(way),"facing":way})
	out.end = at
	for tee: Vector2i in tees: out.notes.append("A branch was asked for where the route does not pass.")
	if out.parts.is_empty(): return {"error":"Drag further. One length is %d cells." % _lengths(way).back().long}
	return out


# How far an end piece reaches behind its socket.
static func _deep(cap: Dictionary, way: String) -> int:
	var size := Assembly.size_of(cap.asset)
	var p := Structures.point(cap.ways[way].at)
	return {"right":p.x+1,"left":size.x-p.x,"down":p.y+1,"up":size.y-p.y}[way]


static func _cross(part: Dictionary, turn: Dictionary, a: String, b: String) -> Vector2i:
	var p := Structures.point(turn.ways[a].at)
	var q := Structures.point(turn.ways[b].at)
	return part.at+(Vector2i(q.x,p.y) if a in ["left","right"] else Vector2i(p.x,q.y))


# Puts one piece and says where the next one's socket goes.
func _lay_one(out: Dictionary, got: Dictionary, role: String, corner: Vector2i, way: String) -> Vector2i:
	out.parts.append({"asset":got.asset,"at":corner})
	out.roles.append(role)
	return corner+Structures.point(got.ways[way].at)+Assembly.step(way) if not way.is_empty() else corner


# Every length that runs this way, longest first. One that repeats counts once for each length.
func _lengths(way: String) -> Array:
	var out := []
	for got: Dictionary in facing("run",[way,back(way)]):
		var one := func(asset: Dictionary, n: int) -> void:
			var a := {}
			var b := {}
			for socket: Dictionary in asset.sockets:
				if socket.get("family","") != family: continue
				if socket.facing == way: a = socket
				elif socket.facing == back(way): b = socket
			if a.is_empty() or b.is_empty(): return
			var across := Structures.point(a.at)-Structures.point(b.at)
			out.append({"asset":asset,"ways":{way:a,back(way):b},"n":n,"long":_along(across,way)+1,"accent":"accent" in asset.tags})
		one.call(got.asset,got.n)
		if got.asset.has("fit"):
			for count: int in range(2,int(got.asset.fit.most)+1):
				var made := Assembly.modules(got.asset,count)
				if made.has("error"): break
				one.call(made.asset,got.n)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.long > b.long)
	return out


# As near `far` as the lengths allow. Seeded: which of several lengths comes next.
func _fill(out: Dictionary, lengths: Array, at: Vector2i, way: String, far: int, dice: RandomNumberGenerator, options: Dictionary, laid: int) -> Dictionary:
	var plain := lengths.filter(func(l: Dictionary) -> bool: return not l.accent)
	var marked := lengths.filter(func(l: Dictionary) -> bool: return l.accent)
	if plain.is_empty(): plain = lengths
	var every := int(options.get("every",4))
	var least: int = plain.back().long
	while far >= (least+1)/2:
		var next := {}
		if not marked.is_empty() and every > 0 and laid%every == every-1:
			var fits := marked.filter(func(l: Dictionary) -> bool: return l.long <= far)
			if not fits.is_empty(): next = fits[dice.randi()%fits.size()]
		if next.is_empty():
			var fits := plain.filter(func(l: Dictionary) -> bool: return l.long <= far)
			if fits.is_empty(): next = plain.back()
			else:
				# Of the kinds that fit, one by the seed; of that kind, the longest.
				var kinds := {}
				for l: Dictionary in fits: if not kinds.has(l.n): kinds[l.n] = l
				var most: int = fits[0].long
				var wide := kinds.values().filter(func(l: Dictionary) -> bool: return l.long*2 >= most)
				next = wide[dice.randi()%wide.size()]
		at = _lay_one(out,next,"run",at-Structures.point(next.ways[back(way)].at),way)
		far -= next.long
		laid += 1
		if out.parts.size() > MOST: return {"error":"That is more than %d pieces. Lay it in parts." % MOST}
	return {"at":at,"laid":laid}


## The laid pieces as one. {"asset", "at"} or {"error"}.
func build(title: String, points: Array, options := {}) -> Dictionary:
	var laid := lay(points,options)
	if laid.has("error"): return laid
	return joined(title,laid)


static func joined(title: String, laid: Dictionary) -> Dictionary:
	var made := Assembly.compose(title,laid.parts)
	if made.has("error"): return made
	return {"asset":made.asset,"at":corner_of(laid.parts),"laid":laid}


static func corner_of(parts: Array) -> Vector2i:
	var low: Vector2i = parts[0].at
	for part: Dictionary in parts: low = low.min(part.at)
	return low


## The same piece several times from one point to another, evenly apart. `gap` is the least room
## between two; `flip` mirrors every other one. The last one ends where the hand does.
static func row(asset: Dictionary, from: Vector2i, to: Vector2i, gap: int, flip := false) -> Dictionary:
	var size := Assembly.size_of(asset)
	var by := to-from
	var across := absi(by.x) >= absi(by.y)
	var one := size.x if across else size.y
	var far := (absi(by.x) if across else absi(by.y))
	if one+gap < 1: return {"error":"They would all stand in one place."}
	var count := clampi((far+gap)/(one+gap),1,MOST)
	var other := Assembly.turned(asset,0,true) if flip else {"asset":asset}
	if other.has("error"): return other
	var room := far-count*one
	var step := Vector2i(signi(by.x),0) if across else Vector2i(0,signi(by.y))
	var start := from
	if step.x < 0: start.x -= size.x-1
	if step.y < 0: start.y -= size.y-1
	var out := {"parts":[],"notes":[],"roles":[]}
	for i: int in count:
		var along := i*one+(roundi(float(room)*i/(count-1)) if count > 1 and gap >= 0 else i*gap)
		out.parts.append({"asset":other.asset if i%2 else asset,"at":start+step*along})
		out.roles.append("row")
	return out


## A piece and its mirror image, `gap` cells apart.
static func pair(asset: Dictionary, at: Vector2i, gap: int) -> Dictionary:
	var other := Assembly.turned(asset,0,true)
	if other.has("error"): return other
	return {"parts":[{"asset":asset,"at":at},{"asset":other.asset,"at":at+Vector2i(Assembly.size_of(asset).x+gap,0)}],"notes":[],"roles":["pair","pair"]}
