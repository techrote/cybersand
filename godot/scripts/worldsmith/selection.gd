extends RefCounted

## A part of the map in the author's hand: an area, and inside it the cells that are meant.
## Boxes and lassos can be added and taken away. Touch follows what is joined together in Play.
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const MOST := 1048576
const TOUCH := 262144

var area := Rect2i()
var mask := PackedByteArray()          # empty: all of `area`
var rear := PackedByteArray()          # the same for what is not Play; empty: all of `area`
var layers := {}                       # one layer alone, where that is known better
var named := {}                        # parts that belong, by name: "tie:id", "zone:id", "lamp:x,y". {} goes by place
var edition := 0


func clear() -> void: _hold(Rect2i(),PackedByteArray(),PackedByteArray())
func _hold(a: Rect2i, m: PackedByteArray, r: PackedByteArray) -> void:
	area = a
	mask = m
	rear = r
	layers = {}
	named = {}
	edition += 1


func box(next: Rect2i, how := 0) -> String:
	if how == 0 or not area.has_area():
		if how < 0: return ""
		if next.get_area() > MOST: return "Select up to %d cells in all." % MOST
		_hold(next,PackedByteArray(),PackedByteArray())
		return ""
	return _merge(next,PackedByteArray(),how)


## Exactly these cells of each layer, and these parts, as remembered pieces have them.
func whole(a: Rect2i, masks: Dictionary, parts := {}) -> void:
	var none := PackedByteArray()
	none.resize(a.get_area())
	var any := none.duplicate()
	for layer: String in masks:
		if layer == "play" or masks[layer].count(0) == masks[layer].size(): continue
		if any.count(0) == any.size(): any = masks[layer].duplicate(); continue
		var at: int = masks[layer].find(1)
		while at >= 0:
			any[at] = 1
			at = masks[layer].find(1,at+1)
	_hold(a,masks.get("play",none),any)
	layers = masks
	named = parts


## Somewhere else with the same outline. It then goes by place again.
func shift(by: Vector2i) -> void:
	area.position += by
	named = {}
	edition += 1


## A dab of the mask brush.
func dab(from: Vector2i, to: Vector2i, radius: int, how: int) -> String:
	var line := Rect2i(from.min(to)-Vector2i.ONE*radius,(from-to).abs()+Vector2i.ONE*(2*radius+1))
	var inside := PackedByteArray()
	inside.resize(line.get_area())
	for y: int in line.size.y:
		for x: int in line.size.x:
			var p := Vector2(line.position+Vector2i(x,y))
			if Geometry2D.get_closest_point_to_segment(p,from,to).distance_to(p) <= radius+0.35: inside[y*line.size.x+x] = 1
	if not area.has_area():
		if how > 0: _hold(line,inside,inside)
		return ""
	return _merge(line,inside,how)


## Everything of one stock that is joined together, on any layer. `exact` tells finishes apart.
func flood(planes: Planes, layer: String, cell: Vector2i, exact: bool, how := 0) -> String:
	var image := planes.image(layer)
	var extent := image.get_size()
	if not Rect2i(Vector2i.ZERO,extent).has_point(cell): return ""
	var raw := image.get_data()
	var start := cell.y*extent.x+cell.x
	var lo := raw[start*3]
	var hi := raw[start*3+1]
	var fin := raw[start*3+2]
	if lo == 0 and hi == 0: return "Nothing is drawn there on this layer."
	# A row at a time: whole runs are taken at once.
	var same := func(i: int) -> bool: return raw[i*3] == lo and raw[i*3+1] == hi and (not exact or raw[i*3+2] == fin)
	var taken := {}
	var runs := []
	var todo := [start]
	var total := 0
	while not todo.is_empty():
		var at: int = todo.pop_back()
		if taken.has(at): continue
		var y := at/extent.x
		var left := at
		while left > y*extent.x and same.call(left-1): left -= 1
		var right := at
		while right < (y+1)*extent.x-1 and same.call(right+1): right += 1
		for i: int in range(left,right+1): taken[i] = true
		total += right-left+1
		if total > TOUCH: return "This runs through most of the map. Use a box, a lasso or the mask brush."
		runs.append([left%extent.x,y,right-left+1])
		for next: int in [y-1,y+1]:
			if next < 0 or next >= extent.y: continue
			var i := next*extent.x+left%extent.x
			var end := next*extent.x+right%extent.x
			while i <= end:
				if same.call(i) and not taken.has(i):
					todo.append(i)
					while i <= end and same.call(i): i += 1
				i += 1
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for run: Array in runs:
		low = low.min(Vector2i(run[0],run[1]))
		high = high.max(Vector2i(run[0]+run[2]-1,run[1]))
	var next := Rect2i(low,high-low+Vector2i.ONE)
	if next.get_area() > MOST: return "This runs through most of the map. Use a box, a lasso or the mask brush."
	var inside := PackedByteArray()
	inside.resize(next.get_area())
	for run: Array in runs: for x: int in run[2]: inside[(run[1]-low.y)*next.size.x+run[0]-low.x+x] = 1
	if how == 0 or not area.has_area():
		if how >= 0:
			_hold(next,inside,inside)
			var none := PackedByteArray()
			none.resize(next.get_area())
			for id: String in ["play","background","scripted","effects"]: layers[id] = inside if id == layer else none
		return ""
	return _merge(next,inside,how)


## Wider or narrower by whole cells.
func grow(by: int) -> String:
	if not area.has_area(): return ""
	var limit := area.grow(maxi(by,0))
	if limit.get_area() > MOST: return "Select up to %d cells in all." % MOST
	var sheets := []
	for held: PackedByteArray in [mask,rear]:
		var image := Image.create_empty(limit.size.x,limit.size.y,false,Image.FORMAT_L8)
		if held.is_empty(): image.fill_rect(Rect2i(area.position-limit.position,area.size),Color8(1,1,1))
		else: image.blit_rect(Image.create_from_data(area.size.x,area.size.y,false,Image.FORMAT_L8,held),Rect2i(Vector2i.ZERO,area.size),area.position-limit.position)
		for i: int in absi(by):
			var raw := image.get_data()
			var out := raw.duplicate()
			var w := limit.size.x
			for y: int in limit.size.y:
				for x: int in w:
					var at := y*w+x
					var near := (x > 0 and raw[at-1]) or (x < w-1 and raw[at+1]) or (y > 0 and raw[at-w]) or (y < limit.size.y-1 and raw[at+w])
					var far := x == 0 or x == w-1 or y == 0 or y == limit.size.y-1 or not raw[at-1] or not raw[at+1] or not raw[at-w] or not raw[at+w]
					if by > 0 and near: out[at] = 1
					elif by < 0 and far: out[at] = 0
			image = Image.create_from_data(w,limit.size.y,false,Image.FORMAT_L8,out)
		sheets.append(image.get_data())
	_hold(limit,sheets[0],sheets[1])
	return ""


## Only as large as what is drawn in it.
func crop(planes: Planes) -> void:
	if not area.has_area(): return
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for id: String in ["play","background","scripted","effects"]:
		var held: PackedByteArray = layers.get(id,mask if id == "play" else rear)
		var raw := planes.bytes(id,area)
		if raw.count(0) == raw.size(): continue
		for y: int in area.size.y:
			var line := raw.slice(y*area.size.x*3,(y+1)*area.size.x*3)
			if line.count(0) == line.size(): continue
			for x: int in area.size.x:
				if (line[x*3] or line[x*3+1]) and (held.is_empty() or held[y*area.size.x+x]):
					low = low.min(Vector2i(x,y))
					high = high.max(Vector2i(x,y))
	if high.x < 0: return
	var cut := Rect2i(low,high-low+Vector2i.ONE)
	var trim := func(held: PackedByteArray) -> PackedByteArray: return held if held.is_empty() else Image.create_from_data(area.size.x,area.size.y,false,Image.FORMAT_L8,held).get_region(cut).get_data()
	var kept := {}
	for id: String in layers: kept[id] = trim.call(layers[id])
	_hold(Rect2i(area.position+low,cut.size),trim.call(mask),trim.call(rear))
	layers = kept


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


# how: 1 adds, -1 takes away, 2 keeps only what both have.
func _merge(next: Rect2i, inside: PackedByteArray, how: int) -> String:
	if how == 2:
		var both := area.intersection(next)
		if not both.has_area(): clear(); return ""
		var kept := []
		for held: PackedByteArray in [mask,rear]:
			var out := PackedByteArray()
			out.resize(both.get_area())
			for y: int in both.size.y:
				for x: int in both.size.x:
					var p := both.position+Vector2i(x,y)
					var a := held.is_empty() or held[(p.y-area.position.y)*area.size.x+p.x-area.position.x] != 0
					var b := inside.is_empty() or inside[(p.y-next.position.y)*next.size.x+p.x-next.position.x] != 0
					if a and b: out[y*both.size.x+x] = 1
			kept.append(out)
		if kept[0].count(1) == 0 and kept[1].count(1) == 0: clear()
		else: _hold(both,kept[0],kept[1])
		return ""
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
