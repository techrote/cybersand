extends RefCounted

## A part of the map in the author's hand: an area, and inside it the cells that are meant.
## Boxes and lassos can be added and taken away. Touch follows what is joined together in Play.
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const MOST := 1048576
const TOUCH := 262144

var area := Rect2i()
var mask := PackedByteArray()          # empty: all of `area`
var rear := PackedByteArray()          # the same for what is not Play; empty: all of `area`
var edition := 0


func clear() -> void: _hold(Rect2i(),PackedByteArray(),PackedByteArray())
func _hold(a: Rect2i, m: PackedByteArray, r: PackedByteArray) -> void:
	area = a
	mask = m
	rear = r
	edition += 1


func box(next: Rect2i, how := 0) -> String:
	if how == 0 or not area.has_area():
		if how < 0: return ""
		if next.get_area() > MOST: return "Select up to %d cells in all." % MOST
		_hold(next,PackedByteArray(),PackedByteArray())
		return ""
	return _merge(next,PackedByteArray(),how)


## A closed line of cells. `how`: 0 a new selection, 1 add, -1 take away.
func lasso(points: PackedVector2Array, how := 0) -> String:
	if points.size() < 3: return "Draw all the way round."
	var low := points[0]
	var high := points[0]
	for p: Vector2 in points:
		low = low.min(p)
		high = high.max(p)
	var next := Rect2i(Vector2i(low),Vector2i(high-low)+Vector2i.ONE)
	if next.get_area() > MOST: return "Select up to %d cells in all." % MOST
	var inside := PackedByteArray()
	inside.resize(next.get_area())
	# Where each row crosses the outline, in order.
	for y: int in next.size.y:
		var at := next.position.y+y+0.5
		var cuts := PackedFloat32Array()
		for i: int in points.size():
			var a := points[i]+Vector2(0.5,0.5)
			var b := points[(i+1)%points.size()]+Vector2(0.5,0.5)
			if (a.y <= at) != (b.y <= at): cuts.append(a.x+(at-a.y)/(b.y-a.y)*(b.x-a.x))
		cuts.sort()
		for i: int in range(0,cuts.size()-1,2):
			for x: int in range(maxi(0,roundi(cuts[i])-next.position.x),mini(next.size.x,roundi(cuts[i+1])-next.position.x+1)): inside[y*next.size.x+x] = 1
	if inside.count(1) == 0: return "That line encloses nothing."
	if how == 0 or not area.has_area():
		if how >= 0: _hold(next,inside,inside)
		return ""
	return _merge(next,inside,how)


## The solid thing under the pointer with everything joined to it. Ties carry on to what they hold.
func touch(planes: Planes, cell: Vector2i, structures: Dictionary, how := 0) -> String:
	var image := planes.image("play")
	var extent := image.get_size()
	var raw := image.get_data()
	var full := func(at: int) -> bool: return raw[at*3] != 0 or raw[at*3+1] != 0
	if not Rect2i(Vector2i.ZERO,extent).has_point(cell) or not full.call(cell.y*extent.x+cell.x): return "Touch something solid on Play."
	var seen := {}
	var todo := PackedInt32Array([cell.y*extent.x+cell.x])
	seen[todo[0]] = true
	var low := cell
	var high := cell
	var ties: Array = structures.get("joins",[]).duplicate()
	while not todo.is_empty():
		var at := todo[-1]
		todo.resize(todo.size()-1)
		var p := Vector2i(at%extent.x,at/extent.x)
		low = low.min(p)
		high = high.max(p)
		if seen.size() > TOUCH: return "This is joined to most of the map. Use a box or a lasso."
		for next: int in [at-1 if p.x > 0 else -1,at+1 if p.x < extent.x-1 else -1,at-extent.x,at+extent.x if p.y < extent.y-1 else -1]:
			if next < 0 or seen.has(next) or (raw[next*3] == 0 and raw[next*3+1] == 0): continue
			seen[next] = true
			todo.append(next)
		if not todo.is_empty(): continue
		for i: int in range(ties.size()-1,-1,-1):
			var ends: Array[int] = [int(ties[i].a[1])*extent.x+int(ties[i].a[0]),int(ties[i].b[1])*extent.x+int(ties[i].b[0])]
			if not seen.has(ends[0]) and not seen.has(ends[1]): continue
			ties.remove_at(i)
			for end: int in ends:
				if not seen.has(end) and full.call(end):
					seen[end] = true
					todo.append(end)
	var next := Rect2i(low,high-low+Vector2i.ONE)
	for front: Dictionary in structures.get("foreground",[]):
		for id: String in front.joins:
			if not ties.any(func(j: Dictionary) -> bool: return j.id == id): next = next.merge(Rect2i(int(front.box[0]),int(front.box[1]),int(front.box[2]),int(front.box[3])))
	if next.get_area() > MOST: return "This is joined to most of the map. Use a box or a lasso."
	var inside := PackedByteArray()
	inside.resize(next.get_area())
	for at: int in seen: inside[(at/extent.x-next.position.y)*next.size.x+at%extent.x-next.position.x] = 1
	if how == 0 or not area.has_area():
		if how >= 0: _hold(next,inside,PackedByteArray())
		return ""
	return _merge(next,inside,how)


func _merge(next: Rect2i, inside: PackedByteArray, how: int) -> String:
	var whole := area.merge(next) if how > 0 else area
	if whole.get_area() > MOST: return "Select up to %d cells in all." % MOST
	var sheets := []
	for held: PackedByteArray in [mask,rear]:
		var out := PackedByteArray()
		out.resize(whole.get_area())
		for y: int in area.size.y:
			var from := (area.position.y-whole.position.y+y)*whole.size.x+area.position.x-whole.position.x
			for x: int in area.size.x: out[from+x] = 1 if held.is_empty() else held[y*area.size.x+x]
		var cut := next.intersection(whole)
		for y: int in range(cut.position.y,cut.end.y):
			for x: int in range(cut.position.x,cut.end.x):
				if inside.is_empty() or inside[(y-next.position.y)*next.size.x+x-next.position.x]: out[(y-whole.position.y)*whole.size.x+x-whole.position.x] = 1 if how > 0 else 0
		sheets.append(out)
	if sheets[0].count(1) == 0 and sheets[1].count(1) == 0: clear()
	else: _hold(whole,sheets[0],sheets[1])
	return ""


func cells() -> int: return area.get_area() if mask.is_empty() else mask.count(1)


## The edge of the selected cells, as line segments in cell coordinates.
func outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var shown := mask if not rear.is_empty() or mask.is_empty() else mask
	if shown.is_empty():
		var a := Vector2(area.position)
		var b := Vector2(area.end)
		return PackedVector2Array([a,Vector2(b.x,a.y),Vector2(b.x,a.y),b,b,Vector2(a.x,b.y),Vector2(a.x,b.y),a])
	var w := area.size.x
	var h := area.size.y
	var from := Vector2(area.position)
	for y: int in h+1:
		var x := 0
		while x < w:
			var above := y > 0 and shown[(y-1)*w+x] != 0
			var below := y < h and shown[y*w+x] != 0
			var start := x
			x += 1
			if above == below: continue
			while x < w and (y > 0 and shown[(y-1)*w+x] != 0) == above and (y < h and shown[y*w+x] != 0) == below: x += 1
			out.append_array([from+Vector2(start,y),from+Vector2(x,y)])
	for x: int in w+1:
		var y := 0
		while y < h:
			var left := x > 0 and shown[y*w+x-1] != 0
			var right := x < w and shown[y*w+x] != 0
			var start := y
			y += 1
			if left == right: continue
			while y < h and (x > 0 and shown[y*w+x-1] != 0) == left and (x < w and shown[y*w+x] != 0) == right: y += 1
			out.append_array([from+Vector2(x,start),from+Vector2(x,y)])
	return out
