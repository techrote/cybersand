extends RefCounted

## Reads a part of the authored start and says what is there: bodies of joined solid, ties and
## what they hold, joints between pieces, fittings, room. It reads and nothing else.
##
## `sure` keeps two things apart. "drawn" is what the drawing itself shows: cells that touch or do
## not, a tie with steel at its end or without. "try" is what the drawing cannot show. Whether
## something stands, breaks or runs is the World's to say, and the page never says it is safe.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Placement = preload("res://scripts/worldsmith/placement.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const LOOSE := [2,13,14,19,23,25,26,27,29,134,138,139,140,156,203,207,211,213,233,235]
const AIR := [0,4,6,15,17,22,34,37,132,133,157,158,159,160,164,219]
const MOST := 786432
const NEAR := 16

var wb: Control
var planes: Planes


func _init(bench: Control, authored: Planes) -> void:
	wb = bench
	planes = authored


static func solid(value: int) -> bool:
	var id := value & 65535
	return id not in AIR and id not in LIQUIDS and id not in LOOSE


## Solid that hangs together by its sides, as runs: [{runs:[[x,y,w]…], cells, box, edge}], largest first.
func bodies(area: Rect2i) -> Array:
	var raw := planes.bytes("play",area)
	var w := area.size.x
	var kinds := {}
	var runs := []
	var up := []
	var boss := []
	var root := func(i: int) -> int:
		while boss[i] != i:
			boss[i] = boss[boss[i]]
			i = boss[i]
		return i
	for y: int in area.size.y:
		var line := []
		var x := 0
		while x < w:
			var i := (y*w+x)*3
			var id := raw[i] | raw[i+1] << 8
			if not kinds.has(id): kinds[id] = solid(id)
			if not kinds[id]: x += 1; continue
			var from := x
			while x < w:
				i = (y*w+x)*3
				id = raw[i] | raw[i+1] << 8
				if not kinds.has(id): kinds[id] = solid(id)
				if not kinds[id]: break
				x += 1
			line.append(runs.size())
			boss.append(runs.size())
			runs.append([from,y,x-from])
		var k := 0
		for n: int in line:
			while k < up.size() and runs[up[k]][0]+runs[up[k]][2] <= runs[n][0]: k += 1
			var j := k
			while j < up.size() and runs[up[j]][0] < runs[n][0]+runs[n][2]:
				var a: int = root.call(n)
				var b: int = root.call(up[j])
				if a != b: boss[a] = b
				j += 1
		up = line
	var out := {}
	for i: int in runs.size():
		var id: int = root.call(i)
		if not out.has(id): out[id] = {"runs":[],"cells":0,"box":Rect2i(area.position+Vector2i(runs[i][0],runs[i][1]),Vector2i(runs[i][2],1)),"edge":false}
		var body: Dictionary = out[id]
		body.runs.append([runs[i][0]+area.position.x,runs[i][1]+area.position.y,runs[i][2]])
		body.cells += runs[i][2]
		body.box = body.box.merge(Rect2i(area.position+Vector2i(runs[i][0],runs[i][1]),Vector2i(runs[i][2],1)))
		if runs[i][0] == 0 or runs[i][0]+runs[i][2] == w or runs[i][1] == 0 or runs[i][1] == area.size.y-1: body.edge = true
	var all := out.values()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cells > b.cells)
	return all


static func _has(body: Dictionary, c: Vector2i) -> bool:
	return body.box.has_point(c) and body.runs.any(func(r: Array) -> bool: return r[1] == c.y and c.x >= r[0] and c.x < r[0]+r[2])


func _stock(id: int) -> String: return "open space" if id == 0 else str(wb.host.material_name(id)).capitalize()
static func _named(row: Dictionary) -> String: return str(row.get("name",str(row.id).get_slice("~",0)))


## {findings, bodies, sums}. A finding: {rank 0 wrong|1 worth a look|2 as it is, sure, title, why, box, fixes}.
func look(area: Rect2i) -> Dictionary:
	area = area.intersection(Rect2i(Vector2i.ZERO,Vector2i(wb.applied.extent[0],wb.applied.extent[1])))
	var out := {"area":area,"findings":[],"bodies":[],"ties":[],"joints":[],"sums":{}}
	if not area.has_area(): return out
	if area.get_area() > MOST: out.error = "That is too much to look at in one go. Select a part, or move in."; return out
	var say := func(rank: int, sure: String, title: String, why: String, box: Rect2i, fixes: Array = []) -> void: out.findings.append({"rank":rank,"sure":sure,"title":title,"why":why,"box":box,"fixes":fixes})
	out.bodies = bodies(area)
	var doc: Dictionary = wb.applied.get("structures",Structures.fresh())
	_ties(out,doc,area,say)
	_bodies(out,doc,area,say)
	_hung(out,doc,area,say)
	_sockets(out,area,say)
	_lamps(area,say)
	_held(doc,area,say)
	_sum(out,area)
	out.findings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank if a.rank != b.rank else a.box.position.x < b.box.position.x)
	return out


func _ties(out: Dictionary, doc: Dictionary, area: Rect2i, say: Callable) -> void:
	for join: Dictionary in doc.joins:
		var a := Structures.point(join.a)
		var b := Structures.point(join.b)
		if not area.has_point(a) and not area.has_point(b): continue
		var box := Rect2i(a.min(b),(a-b).abs()+Vector2i.ONE)
		var row := {"id":join.id,"a":a,"b":b,"ok":true,"linked":doc.foreground.any(func(f: Dictionary) -> bool: return join.id in f.joins)}
		out.ties.append(row)
		for end: Array in [[a,int(join.ma),"support"],[b,int(join.mb),"load"]]:
			var has := CyberMaterialFinish.material_of(planes.at("play",end[0]))
			if has == end[1]: continue
			row.ok = false
			say.call(0,"drawn","Tie %s has no %s" % [_named(join),end[2]],"It was made for %s there. There is %s now." % [_stock(end[1]),_stock(has)],Rect2i(end[0]-Vector2i(3,3),Vector2i(7,7)))
		if row.ok and not Structures.effective(doc,a,int(join.ma)).fixed:
			say.call(1,"drawn","Tie %s hangs from something loose" % _named(join),"Its support is not in a zone fixed to the hull. What holds it can go too.",Rect2i(a-Vector2i(3,3),Vector2i(7,7)))


func _bodies(out: Dictionary, doc: Dictionary, area: Rect2i, say: Callable) -> void:
	var n := 0
	for body: Dictionary in out.bodies:
		var ties := doc.joins.filter(func(j: Dictionary) -> bool: return _has(body,Structures.point(j.b)) and not _has(body,Structures.point(j.a))) as Array
		var fixed := doc.regions.any(func(r: Dictionary) -> bool: return r.fixed and Structures.rect(r).intersects(body.box) and body.runs.any(func(run: Array) -> bool: return Structures.rect(r).intersects(Rect2i(run[0],run[1],run[2],1)))) as bool
		body.ties = ties.map(func(j: Dictionary) -> String: return j.id)
		body.fixed = fixed
		if body.edge: continue
		n += 1
		if n > 40: continue
		if not ties.is_empty() and not fixed:
			say.call(2,"try","%d cells hang on %d %s" % [body.cells,ties.size(),"tie" if ties.size() == 1 else "ties"],"Held by %s. What happens when one goes is for a try to show." % ", ".join(ties.map(func(j: Dictionary) -> String: return _named(j))),body.box)
		elif not fixed and body.cells >= 4:
			# Nothing beside it at all. A gap a hand did not mean is the usual reason.
			var gap := _gap(out.bodies,body)
			var fixes := []
			if not gap.is_empty():
				var row := _owner(body)
				if not row.is_empty(): fixes.append({"label":"Move “%s” %d cells to touch" % [row.title,absi(gap.by.x)+absi(gap.by.y)],"do":"move","id":row.id,"by":gap.by})
			say.call(1,"drawn","%d cells touch nothing" % body.cells,("There is a gap of %d cells to what is beside it. " % (absi(gap.by.x)+absi(gap.by.y)) if not gap.is_empty() else "")+"As drawn it stands until something beside it goes. In Breakable it is a body of its own.",body.box,fixes)


# The shortest straight way, up to four cells, from a body to another.
func _gap(all: Array, body: Dictionary) -> Dictionary:
	for far: int in range(1,5):
		for way: Vector2i in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
			for run: Array in body.runs:
				for x: int in [run[0],run[0]+run[2]-1]+(range(run[0]+3,run[0]+run[2]-1,3) if way.x == 0 else []):
					var c := Vector2i(x,run[1])+way*(far+1)
					if _has(body,c): continue
					if all.any(func(other: Dictionary) -> bool: return not is_same(other,body) and _has(other,c)): return {"by":way*far}
	return {}


## The whole piece most of a body belongs to. {} when it is nobody's.
func _owner(body: Dictionary) -> Dictionary:
	var rows: Array = Groups.of(wb.applied)
	var run: Array = body.runs[body.runs.size()/2]
	var row := Groups.at(rows,Vector2i(run[0]+run[2]/2,run[1]),"play")
	if row.is_empty(): return {}
	row = Groups.top(rows,row)
	return row if Groups.rect(row).encloses(body.box) else {}


func _hung(out: Dictionary, doc: Dictionary, area: Rect2i, say: Callable) -> void:
	for front: Dictionary in doc.foreground:
		var box := Structures.rect(front)
		if not box.intersects(area) or not front.physical: continue
		var raw := planes.bytes("play",box)
		if raw.count(0) != raw.size():
			say.call(0,"drawn","%s hangs inside something solid" % _named(front),"Play has cells where it hangs. It would start pressed into them.",box)
			continue
		if front.joins.is_empty(): say.call(1,"drawn","%s is not tied to anything" % _named(front),"No tie is linked to it, so nothing decides when it falls.",box)
		var links: Array = doc.joins.filter(func(j: Dictionary) -> bool: return j.id in front.joins)
		var free := 0
		while box.end.y+free < wb.applied.extent[1]:
			var under := planes.bytes("play",Rect2i(box.position.x,box.end.y+free,box.size.x,1))
			if under.count(0) != under.size(): break
			free += 1
		# A tie close above that holds nothing yet.
		var spare: Array = doc.joins.filter(func(j: Dictionary) -> bool: return not doc.foreground.any(func(f: Dictionary) -> bool: return j.id in f.joins) and box.grow_individual(0,NEAR*2,0,0).has_point(Structures.point(j.b)))
		var fixes := spare.slice(0,2).map(func(j: Dictionary) -> Dictionary: return {"label":"Link tie %s to it too" % _named(j),"do":"link","id":front.id,"tie":j.id})
		say.call(1 if links.size() == 1 else 2,"try","%s hangs on %d %s" % [_named(front),links.size(),"tie" if links.size() == 1 else "ties"],"%d cells of open way below it. %s" % [free,"When that tie goes, it goes." if links.size() == 1 else "It stays until the last one goes."],box,fixes+([{"label":"Try it: cut %s" % _named(links[0]),"do":"try","acts":[{"kind":"cut","id":links[0].id}],"watch":{"label":"under "+_named(front).left(24),"box":Rect2i(box.position.x,box.end.y,box.size.x,maxi(1,mini(free,200)))}}] if not links.is_empty() else []))


func _sockets(out: Dictionary, area: Rect2i, say: Callable) -> void:
	var rows: Array = Groups.of(wb.applied).filter(func(r: Dictionary) -> bool: return r.parent.is_empty())
	var all := []
	for row: Dictionary in rows: for socket: Dictionary in row.sockets: if not socket.has("join"): all.append(socket.merged({"piece":row.title,"group":row.id}))
	var after := func(c: Vector2i) -> int: return planes.at("play",c)
	for i: int in all.size():
		var a: Dictionary = all[i]
		var face := Assembly.face(a)
		if not area.intersects(face): continue
		if a.kind == "mount":
			var held := 0
			for y: int in range(face.position.y,face.end.y): for x: int in range(face.position.x,face.end.x): if solid(after.call(Vector2i(x,y)+Assembly.step(a.facing))): held += 1
			if held == 0: say.call(0,"drawn","%s sits on nothing" % a.piece,"It is made to be fixed to something solid on that side.",face.grow(3),_seat(a))
			continue
		var mate := {}
		var near := {}
		for b: Dictionary in all:
			if b.group == a.group or b.kind == "mount" or b.facing != Assembly.FACINGS[(Assembly.FACINGS.find(a.facing)+2)%4]: continue
			var off: Vector2i = Structures.point(a.at)+Assembly.step(a.facing)-Structures.point(b.at)
			if off == Vector2i.ZERO: mate = b; break
			if maxi(absi(off.x),absi(off.y)) <= NEAR and (near.is_empty() or off.length_squared() < near.off.length_squared()): near = {"b":b,"off":off}
		if not mate.is_empty():
			if a.group > mate.group: continue          # each joint once
			var why := Assembly.misfit(a,mate)
			var box := face.merge(Assembly.face(mate))
			if not why.is_empty(): say.call(1,"drawn","%s and %s face each other, and do not join" % [a.piece,mate.piece],why.capitalize()+".",box.grow(2)); continue
			var met := Placement.contact(a,mate,after)
			met.with = mate.piece
			out.joints.append({"box":box,"touch":met.touch,"of":met.of,"kind":a.kind})
			var bad: bool = a.kind != "decor" and met.touch == 0
			say.call(0 if bad else 2,"drawn","%s and %s %s" % [a.piece,mate.piece,"meet, and do not touch" if bad else "only look joined" if a.kind == "decor" else "are joined"],Placement.joint_line(met),box.grow(2))
		elif not near.is_empty() and Assembly.misfit(a,near.b).is_empty():
			if a.group > near.b.group: continue
			var mine := Groups.find(rows,a.group)
			var theirs := Groups.find(rows,near.b.group)
			# The smaller of the two is the one to move.
			var fix := {"label":"Move “%s” to meet it" % mine.title,"do":"move","id":mine.id,"by":-near.off}
			if Groups.rect(theirs).get_area() < Groups.rect(mine).get_area(): fix = {"label":"Move “%s” to meet it" % theirs.title,"do":"move","id":theirs.id,"by":near.off}
			say.call(1,"drawn","%s misses %s" % [a.piece,near.b.piece],"Off by %d across and %d down. Close, and not joined." % [absi(near.off.x),absi(near.off.y)],face.merge(Assembly.face(near.b)).grow(2),[fix])


func _seat(socket: Dictionary) -> Array:
	var step := Assembly.step(socket.facing)
	for far: int in range(1,33):
		for way: int in [1,-1]:
			var c: Vector2i = Structures.point(socket.at)+step*far*way
			if planes.at("play",c) == 0 and solid(planes.at("play",c+step)): return [{"label":"Move it %d cells, to what is there" % far,"do":"move","id":socket.group,"by":step*far*way}]
	return []


# What keeps a liquid in and is not fixed: a plug, a pane, a gate of soft stock.
func _held(doc: Dictionary, area: Rect2i, say: Callable) -> void:
	for region: Dictionary in doc.regions:
		var box := Structures.rect(region)
		if region.fixed or not box.intersects(area): continue
		var raw := planes.bytes("play",box.grow(1).intersection(Rect2i(Vector2i.ZERO,Vector2i(wb.applied.extent[0],wb.applied.extent[1]))))
		var wet := 0
		var held := 0
		for i: int in range(0,raw.size(),3):
			var id := raw[i] | raw[i+1] << 8
			if id in LIQUIDS: wet += 1
			elif solid(id): held += 1
		if wet < 3 or held == 0: continue
		# How much there is above it, as far up as it goes on.
		var over := Rect2i(box.position.x-60,maxi(0,box.position.y-200),box.size.x+120,mini(200,box.position.y)).intersection(Rect2i(Vector2i.ZERO,Vector2i(wb.applied.extent[0],wb.applied.extent[1])))
		say.call(2,"try","%s holds back a liquid" % _named(region),"%d cells of it lie against it. It is not fixed to the hull, so a cut or a blow can open it." % wet,box,
			[{"label":"Try it: open %s" % _named(region),"do":"try","acts":[{"kind":"open","box":[box.position.x,box.position.y,mini(box.size.x,64),mini(box.size.y,64)]}],"watch":{"label":"over "+_named(region).left(24),"box":over}}])


func _lamps(area: Rect2i, say: Callable) -> void:
	if not is_instance_valid(wb.strata) or not wb.strata.has_document(): return
	for lamp: Dictionary in wb.strata.placed_lights():
		var at := Vector2i(int(lamp.at[0]),int(lamp.at[1]))
		if area.has_point(at) and lamp.on and lamp.kind != "key" and lamp.get("shadows",true) and solid(planes.at("play",at)):
			say.call(1,"drawn","%s stands inside something solid" % lamp.name,"With shadows on, little of its light gets out.",Rect2i(at-Vector2i(4,4),Vector2i(9,9)))


func _sum(out: Dictionary, area: Rect2i) -> void:
	var raw := planes.bytes("play",area)
	var stocks := {}
	for i: int in range(0,raw.size(),3):
		var id := raw[i] | raw[i+1] << 8
		stocks[id] = stocks.get(id,0)+1
	var sums := {"open":stocks.get(0,0),"solid":0,"loose":0,"liquid":0,"of":area.get_area(),"stocks":[]}
	for id: int in stocks:
		if id == 0: continue
		sums["liquid" if id in LIQUIDS else "loose" if id in LOOSE else "open" if id in AIR else "solid"] += stocks[id]
		sums.stocks.append([id,stocks[id]])
	sums.stocks.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	out.sums = sums


## The same as text, for a note or an issue.
static func report(seen: Dictionary, name_: Callable) -> String:
	var s: Dictionary = seen.sums
	var out := PackedStringArray(["Construction, %d × %d at %d, %d" % [seen.area.size.x,seen.area.size.y,seen.area.position.x,seen.area.position.y],
		"%d%% open · %d solid · %d loose · %d liquid cells" % [s.open*100/maxi(1,s.of),s.solid,s.loose,s.liquid],
		"Made of: "+", ".join(s.stocks.slice(0,6).map(func(r: Array) -> String: return "%s %d" % [name_.call(r[0]),r[1]])),""])
	for row: Dictionary in seen.findings: out.append("%s %s — %s%s" % [["✕","!","·"][row.rank],row.title,row.why," (only a try can tell)" if row.sure == "try" else ""])
	if seen.findings.is_empty(): out.append("Nothing to remark on. That says what is drawn, not what it will do.")
	return "\n".join(out)
