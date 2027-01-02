extends RefCounted

## What is open to what, read from the drawing. It follows the open cells from the places it is
## asked about, stops at anything solid and at a shut gate, and says what it reached, where the way
## gets narrow, and where it leaves the pipe by a hole nobody drew. It is a reading of a drawing.
## That something is open to something else does not say that water gets there: only play can.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Net = preload("res://scripts/worldsmith/net.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const GATE := 58
const MOST := 400000


## `raw`: three bytes a cell of `area`, Play as it is or would be. `inside`: one byte a cell, where
## the pipe means to be open. `shut`: gates as they stand now; `gates` are all of them.
## {"rooms":[{"cells","wet","has":[…]}], "of":{name: room}, "leaks":[cell], "narrow":[{"leg","open","of","at"}],
##  "blocked":[{"leg","at"}], "gates":[name], "ends":[{"id","open","of","to"}]}
static func read(r: Dictionary, raw: PackedByteArray, area: Rect2i, inside: PackedByteArray, others: Array = []) -> Dictionary:
	var out := {"rooms":[],"of":{},"leaks":[],"narrow":[],"blocked":[],"ends":[],"valves":0}
	var w := area.size.x
	var room := PackedInt32Array()
	room.resize(w*area.size.y)
	var value := func(c: Vector2i) -> int:
		if not area.has_point(c): return -1
		var i := ((c.y-area.position.y)*w+c.x-area.position.x)*3
		return raw[i] | raw[i+1] << 8
	var solid := func(v: int) -> bool: return v != 0 and v not in LIQUIDS
	# Along every leg: how much of its bore is open, cell by cell.
	var starts := {}
	for leg: Dictionary in r.legs:
		var a := Net.place_of(r,leg.a)
		var b := Net.place_of(r,leg.b)
		var step := Assembly.step(Net.way(a,b))
		var side := Vector2i(absi(step.y),absi(step.x))
		var bore := Net.bore_of(r,leg)
		var near := -(bore-1)/2
		var least := [bore,a]
		var shut := Vector2i(1 << 20,0)
		for s: int in absi((b-a).x)+absi((b-a).y)+1:
			var open := 0
			var gate := 0
			for k: int in bore:
				var v: int = value.call(a+step*s+side*(near+k))
				if v == GATE: gate += 1
				elif not solid.call(v): open += 1
			if gate > 0:
				if gate+open < bore: least = [mini(least[0],gate+open),a+step*s]
				continue
			if open < least[0]: least = [open,a+step*s]
			if open == 0 and shut.x == 1 << 20: shut = a+step*s
		if least[0] == 0: out.blocked.append({"leg":leg.id,"at":shut if shut.x != 1 << 20 else least[1]})
		elif least[0] < bore: out.narrow.append({"leg":leg.id,"open":least[0],"of":bore,"at":least[1]})
		for f: Dictionary in leg.fit: if f.as == "valve": out.valves += 1
		starts[leg.id] = [a,b,step,side,near,bore]
	# What hangs together, from the middle of each leg's ends and from each tank.
	var seeds := []
	for leg: Dictionary in r.legs:
		for end: String in ["a","b"]: seeds.append([leg[end],Net.place_of(r,leg[end])+starts[leg.id][2]*(1 if end == "a" else -1)*2])
	for id: String in r.nodes: if r.nodes[id].as == "tank": seeds.append([id,Net.tank_box(r.nodes[id]).end-Vector2i(r.nodes[id].w/2,2)])
	var left := MOST
	for seed_: Array in seeds:
		var c: Vector2i = seed_[1]
		if not area.has_point(c) or solid.call(value.call(c)): continue
		var i := (c.y-area.position.y)*w+c.x-area.position.x
		if room[i] > 0:
			var had: Dictionary = out.rooms[room[i]-1]
			if seed_[0] not in had.has: had.has.append(seed_[0])
			out.of[seed_[0]] = room[i]-1
			continue
		var n: int = out.rooms.size()+1
		var found := {"cells":0,"wet":0,"has":[seed_[0]]}
		out.rooms.append(found)
		out.of[seed_[0]] = n-1
		room[i] = n
		var todo := PackedInt32Array([i])
		while not todo.is_empty() and left > 0:
			var k := todo[-1]
			todo.resize(todo.size()-1)
			left -= 1
			found.cells += 1
			if raw[k*3] != 0 or raw[k*3+1] != 0: found.wet += 1
			var x := k%w
			for to: int in [k-1 if x > 0 else -1,k+1 if x < w-1 else -1,k-w,k+w]:
				if to < 0 or to >= room.size() or room[to] != 0: continue
				var v := raw[to*3] | raw[to*3+1] << 8
				if v != 0 and v not in LIQUIDS: continue
				if inside[to] == 0:
					if out.leaks.size() < 64 and not _meant(r,area.position+Vector2i(to%w,to/w)): out.leaks.append(area.position+Vector2i(to%w,to/w))
					continue
				room[to] = n
				todo.append(to)
	# Mouths: what stands right before them.
	for id: String in r.nodes:
		if r.nodes[id].as not in ["open","spout"]: continue
		var legs := Net.legs_at(r,id)
		if legs.is_empty(): continue
		var from := Net.place_of(r,id)
		var leg: Dictionary = legs[0]
		var step := -Assembly.step(Net.way(from,Net.place_of(r,leg.b if leg.a == id else leg.a)))
		var side := Vector2i(absi(step.y),absi(step.x))
		var bore := Net.bore_of(r,leg)
		var open := 0
		for k: int in bore:
			var v: int = value.call(from+step+side*(-(bore-1)/2+k))
			if v >= 0 and not solid.call(v): open += 1
		var to := ""
		for other: Dictionary in others:
			var p := Vector2i(int(other.at[0]),int(other.at[1]))
			if (p-from-step).length() <= 2.0 and other.facing == Assembly.FACINGS[(Assembly.FACINGS.find(Net.way(from,from+step))+2)%4]: to = str(other.get("piece",other.id))
		out.ends.append({"id":id,"open":open,"of":bore,"to":to})
	return out


# Out of a mouth, and over the rim of a tank without a lid: meant to be open.
static func _meant(r: Dictionary, c: Vector2i) -> bool:
	for id: String in r.nodes:
		var n: Dictionary = r.nodes[id]
		if n.as == "tank" and not n.lid:
			var box := Net.tank_box(n)
			if c.x >= box.position.x and c.x < box.end.x and c.y < box.position.y: return true
		elif n.as in ["open","spout"] and (c-Net.place_of(r,id)).length() <= int(r.bore)+2: return true
	return false


## What a network would be open to, as it is drawn or as it stands. `sheet`: Play over the area.
static func of_piece(r: Dictionary, asset: Dictionary, at: Vector2i, sheet: Image, others: Array = []) -> Dictionary:
	var size := Assembly.size_of(asset)
	var laid := Assembly.raster(asset.play,size)
	var inside := PackedByteArray()
	inside.resize(laid.size())
	for i: int in laid.size():
		var v := laid[i]
		if v == 0 or v == GATE or v & 65535 in LIQUIDS: inside[i] = 1
	return read(r,sheet.get_data(),Rect2i(at,size),inside,others)


## In words an author can act on. The worst first.
static func lines(r: Dictionary, got: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var name_ := func(id: String) -> String: return str(r.nodes[id].get("name",{"tank":"tank","port":"mouth","open":"mouth","spout":"spout","sump":"sump","cap":"end"}.get(r.nodes[id].as,"joint")+" "+id.trim_prefix("n")))
	for row: Dictionary in got.blocked: out.append("✕ Leg %s is stopped at %d, %d." % [str(row.leg).trim_prefix("l"),row.at.x,row.at.y])
	if not got.leaks.is_empty(): out.append("✕ Open to the outside at %d, %d%s. Water would run out there." % [got.leaks[0].x,got.leaks[0].y," and %d cells more" % (got.leaks.size()-1) if got.leaks.size() > 1 else ""])
	for row: Dictionary in got.narrow: out.append("! Leg %s narrows to %d of %d at %d, %d." % [str(row.leg).trim_prefix("l"),row.open,row.of,row.at.x,row.at.y])
	for row: Dictionary in got.ends:
		if row.open == 0: out.append("! %s opens against something solid." % name_.call(row.id).capitalize())
		elif not row.to.is_empty(): out.append("· %s opens into %s, %d of %d cells." % [name_.call(row.id).capitalize(),row.to,row.open,row.of])
	# Parts that gates or walls keep apart.
	var rooms: Array = got.rooms.filter(func(m: Dictionary) -> bool: return m.cells > 8)
	if rooms.size() > 1: out.append("· %d parts, kept apart%s." % [rooms.size()," by its valves while they are shut" if got.valves > 0 and got.blocked.is_empty() else ""])
	elif rooms.size() == 1: out.append("· Open from end to end.")
	for id: String in r.nodes:
		if r.nodes[id].as != "tank" or not got.of.has(id): continue
		var to: Array = got.rooms[got.of[id]].has.filter(func(k: String) -> bool: return r.nodes[k].as in ["open","spout","sump"])
		out.append("· %s, %d of liquid, is open to %s." % [name_.call(id).capitalize(),got.rooms[got.of[id]].wet,", ".join(to.map(name_)) if not to.is_empty() else "nothing yet"])
	if got.rooms.size() > 0: out.append("Read from the drawing. Try it to see what really runs.")
	return out
