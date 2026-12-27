extends RefCounted
## An offline proposal generator. Each pass owns its own material plane.
## The only accepted representation is the same one the review drawer reads.
const Record = preload("res://scripts/workbench_art_record.gd")
const ROLES := ["Flywheel","Condenser","Rail portal"]
const STYLES := ["Brass & ink","Ice & zinc","Cinder & jade"]
const FINISHES := ["Replate","Relight","Edge trim"]
const METALS := [
	[50,52,119,114,77,79,72], # wrought iron, bronze, brass, plate, two lamps, glass
	[62,63,114,121,80,78,72],
	[50,65,53,54,79,77,55]]
const MODEL := "Workshop · local rules v1"
const PREFIX := "workshop-v1/"
const ORDER := ["housing","lines","mechanism","signal"]

var width: int
var height: int
var active_height: int
var plane := PackedInt32Array()
var facing := false
var metals: Array
var option: int
var bias: int


static func key(asset: Dictionary) -> String:
	return JSON.stringify([asset.run,asset.id]).sha256_text()


static func identifier(settings: Dictionary) -> String:
	return JSON.stringify(settings,"",true,true).sha256_text()


static func raster(rows: Array, size: Vector2i) -> PackedInt32Array:
	var values := PackedInt32Array()
	values.resize(size.x*size.y)
	for box: Array in rows:
		for y: int in range(box[1],box[1]+box[3]):
			for x: int in range(box[0],box[0]+box[2]):
				values[y*size.x+x] = box[4]
	return values


static func pack(values: PackedInt32Array, size: Vector2i) -> Array:
	var runs := []
	var open := {}
	for y: int in size.y:
		var x := 0
		while x < size.x:
			var v := values[y*size.x+x]
			var start := x
			x += 1
			while x < size.x and values[y*size.x+x] == v: x += 1
			if v == 0: continue
			var k := Vector3i(start,x-start,v)
			var index: int = open.get(k,-1)
			if index >= 0 and runs[index][1]+runs[index][3] == y:
				runs[index][3] += 1
			else:
				open[k] = runs.size()
				runs.append([start,y,x-start,1,v])
	return runs


func _box(x: int, y: int, w: int, h: int, material: int) -> void:
	if facing: x = width-x-w
	for j: int in range(maxi(y,0),mini(active_height,y+h)):
		for i: int in range(maxi(x,0),mini(width,x+w)):
			plane[j*width+i] = material


func _circle(x: int, y: int, radius: int, material: int) -> void:
	for dy: int in range(-radius,radius+1):
		var dx := floori(sqrt(radius*radius-dy*dy))
		_box(x-dx,y+dy,dx*2+1,1,material)


func _port(x: int, y: int, distance: int) -> void:
	var left := x-distance if x else 0
	_box(left,y-2,distance+1,5,metals[0])
	_box(left,y-1,distance+1,3,metals[1])
	_box(left,y-1,distance+1,1,metals[3])
	for a: int in [left+2,left+distance-3]:
		_box(a,y-3,2,7,metals[2])
		_box(a,y-2,1,5,metals[3])


func _part(parts: Dictionary, name: String) -> void:
	parts[name] = pack(plane,Vector2i(width,height))
	plane.fill(0)


func _flywheel(cx: int, cy: int, rad: int) -> void:
	for pair: Array in [[rad,0],[rad-1,2],[rad-2,3],[rad-3,1],[rad-4,0]]:
		_circle(cx,cy,pair[0],metals[pair[1]])
	var spokes := 4 + 2*((option+bias)%3)
	for j: int in spokes:
		var angle := TAU*j/spokes + float(bias%20)/20
		var direction := Vector2.from_angle(angle)
		for d: int in range(2,rad-3):
			var p := Vector2(cx,cy)+direction.rotated(0.65*d/rad)*d
			_box(roundi(p.x)-1,roundi(p.y)-1,2,2,metals[2 if option != 1 else 3])
			if d > 4: _box(roundi(p.x),roundi(p.y)-1,1,1,metals[3 if option != 1 else 2])
		var bolt := Vector2(cx,cy)+direction*(rad-2)
		_box(roundi(bolt.x),roundi(bolt.y),1,1,metals[0])
	_circle(cx,cy,maxi(2,rad/4),metals[1])
	_circle(cx,cy,maxi(1,rad/6),metals[3])
	_circle(cx,cy,1,metals[5])


func _coils(left: int, w: int, h: int) -> void:
	_box(left,5,w,h-10,metals[0])
	var spacing := 4+(bias+option)%3
	for y: int in range(7,h-7,spacing):
		_box(left+1,y,w-2,3,metals[1])
		_box(left+1,y,w-2,1,metals[3])
		if y+spacing < h-7:
			var x := left + (1 if (y-7)/spacing%2 else w-4)
			_box(x,y,3,spacing+1,metals[2])
			_box(x,y,1,spacing+1,metals[3])
	for x: int in range(left+6,w+left-5,9+option*3):
		_box(x,5,2,h-10,metals[2])


func _portal(w: int, h: int) -> void:
	# Lintel and piers leave a real open passage, including the bottom strip.
	for x: int in [5,w-10]:
		_box(x,5,5,h-7,metals[0])
		_box(x+1,7,2,h-10,metals[2])
		for y: int in range(11,h-4,5+option):
			_box(x,y,4,2,metals[3])
	var peak := mini(w/4,h/3)
	for i: int in peak:
		var dy := peak-roundi(sqrt(peak*peak-(peak-i)*(peak-i)))
		for x: int in [10+i,w-11-i]:
			_box(x,5,1,dy+2,metals[1])
			_box(x,6+dy,1,2,metals[3])
	_box(10+peak,5,w-20-2*peak,3,metals[2])


static func _socket(source: PackedInt32Array, capture: Rect2i, area: Rect2i, side: int, h: int) -> int:
	var x := area.end.x if side == 1 else area.position.x-1
	for d: int in h/2:
		for y: int in [h/2-d,h/2+d]:
			var at := Vector2i(x,area.position.y+y)
			if y<3 or y>=h-3 or not capture.has_point(at): continue
			var id := CyberMaterialFinish.material_of(source[(at.y-capture.position.y)*capture.size.x+at.x-capture.position.x])
			if id in [53,62,63,68,69,119]: return y
	return h/2

func design(request: Dictionary, slot: int, source: PackedInt32Array, capture: Rect2i, area: Rect2i) -> Dictionary:
	width = area.size.x
	height = area.size.y
	active_height = height-int(request.clearance)
	if width < 40 or active_height < 28 or width > 128 or height > 128: return {}
	plane.resize(width*height)
	plane.fill(0)
	facing = request.reverse
	option = slot
	bias = int(request.seed)
	metals = METALS[request.palette]
	var parts := {}
	var h := active_height
	var w := width
	var role: int = request.role
	var left := _socket(source,capture,area,0,h)
	var right := _socket(source,capture,area,1,h)
	var portal := role == 2
	var margin := 4 + ((bias+slot)%3 if not portal else 0)
	var middle := mini(w*2/3,w-13)
	var cy := h/2
	# A common footprint keeps any three components interchangeable.
	if portal:
		_box(4,1,w-8,5,metals[0])
		for x: int in [4,w-11]: _box(x,4,7,h-4,metals[1])
	else:
		_box(margin,3,w-2*margin,h-6,metals[0])
		_box(margin+1,4,w-2*margin-2,h-8,metals[6])
		_box(middle,5,w-middle-7,h-10,metals[0])
		_box(middle+1,6,w-middle-9,h-12,metals[1])
		_box(middle+3,7,w-middle-13,h-14,metals[6])
		_box(3,h-4,w-6,3,metals[1])
		_box(4,h-4,w-8,1,metals[3])
	_box(4,2,w-8,2,metals[2])
	_box(5,2,w-10,1,metals[3])
	for x: int in range(8,w-6,8+option*3):
		_box(x,3,2,1,metals[0])
	_part(parts,"housing")
	_port(0,right if facing else left,8 if portal else margin+4)
	_port(w-1,left if facing else right,8 if portal else margin+4)
	if not portal:
		for k: int in range(2+option):
			_box(middle-4+k*2,h-10,1,8,metals[2 if k%2 else 3])
	_part(parts,"lines")
	match role:
		0: _flywheel((middle+6)/2,cy,mini((middle-5)/2,h/2-3))
		1: _coils(7,middle-8,h)
		2: _portal(w,h)
	_part(parts,"mechanism")
	if portal:
		_box(w/2-6,0,12,6,metals[0])
		for i: int in 3:
			_box(w/2-5+i*4,1,3,3,metals[4 if i != option else 5])
		for x: int in [6,w-9]: _box(x,8,3,4,metals[4])
	else:
		var cx := (middle+w-6)/2
		_circle(cx,cy-3,mini(6,(w-middle-7)/2),metals[2])
		_circle(cx,cy-3,mini(5,(w-middle-9)/2),metals[6])
		for i: int in 3:
			_box(cx+i-1,cy-2-i+option,1,1,metals[4])
		for i: int in range(cy+5,h-5,3):
			_box(middle+3,i,w-middle-13,2,metals[4 if (i+bias+option)%4 else 5])
		_box(cx-1,cy-4,2,2,metals[5])
	_part(parts,"signal")
	var shields := []
	if request.clearance: shields.append([0,h,w,height-h])
	if portal: shields.append([11,8+mini(w/4,h/3),w-22,h-8-mini(w/4,h/3)])
	var brief := {"role":ROLES[role],"size":[w,height],"plane":request.get("plane","play"),
		"orientation":"west" if facing else "east","sockets":[[0,left],[w-1,right]],
		"clearance":"Keep %d bottom rows open. Respect the protected rectangles." % request.clearance,
		"protect":shields,"vary":"Wear, fittings and signal pattern. Keep both couplings fixed."}
	var settings := request.duplicate(true)
	settings.origin = [area.position.x,area.position.y]
	settings.brief = brief
	settings.palette_name = STYLES[request.palette]
	var run := PREFIX+identifier(settings)
	settings.variant = slot
	return {"model":MODEL,"run":run,"id":"%s %s · %s" % [brief.role,"ABC"[slot],run.right(6)],"parent":"",
		"brief":brief,"parts":parts,"order":ORDER.duplicate(),"settings":JSON.stringify(settings)}


static func repair(parent: Dictionary, keys: Array, style: int, variant: int, seed: int) -> Dictionary:
	var size := Vector2i(parent.brief.size[0],parent.brief.size[1])
	var target := parent.duplicate(true)
	var palette: Array = METALS[style]
	for key_name: String in keys:
		var original := raster(parent.parts[key_name],size)
		var next := original.duplicate()
		for i: int in original.size():
			if not original[i]: continue
			var id := CyberMaterialFinish.material_of(original[i])
			var x := i%size.x
			var y := i/size.x
			var top := y == 0 or original[i-size.x] == 0
			var low := y == size.y-1 or original[i+size.x] == 0
			var side := x == 0 or x == size.x-1 or original[i+1] == 0 or original[i-1] == 0
			match variant:
				0:
					var tone := Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id]).get_luminance()
					var shade := 0 if tone < .19 else 1 if tone < .39 else 2 if tone < .64 else 3
					next[i] = palette[3 if top else 0 if low else shade]
				1:
					if top or id in [77,78,79,80] or (x+y+seed)%9 < 2:
						next[i] = palette[4 if (x+seed)%7<5 else 5]
				2:
					if top or side or low: next[i] = palette[3 if top else 2 if side else 0]
		target.parts[key_name] = pack(next,size)
	var settings := {"operation":FINISHES[variant],"scope":keys,"palette":STYLES[style],"seed":seed,
		"parent":key(parent),"source_sha256":identifier(parent)}
	target.id = FINISHES[variant]+" · "+identifier(settings).left(9)
	target.parent = parent.id
	target.run = PREFIX+identifier(settings)
	target.model = MODEL
	target.settings = JSON.stringify(settings)
	return target


# Recompare a saved take as a NEW revision of the latest placement.
# It can supply material only where both versions contain the same part.
# PAINT still checks visible ownership, locks and actual current cells.
static func refit(parent: Dictionary, take: Dictionary, scope: Array) -> Dictionary:
	var target := parent.duplicate(true)
	var size := Vector2i(parent.brief.size[0],parent.brief.size[1])
	for key_name: String in scope:
		if parent.parts[key_name]==take.parts[key_name]: continue
		var owned := raster(parent.parts[key_name],size)
		var incoming := raster(take.parts[key_name],size)
		for i: int in owned.size():
			if owned[i] and incoming[i]: owned[i] = incoming[i]
		target.parts[key_name] = pack(owned,size)
	var spec := {"operation":"refit","scope":scope,"parent":key(parent),"source_sha256":identifier(parent),
		"take":key(take),"take_sha256":identifier(take),"take_id":take.id}
	var digest := identifier(spec)
	target.id = "Fit · "+digest.left(9)
	target.run = PREFIX+digest
	target.settings = JSON.stringify(spec)
	target.model = "Saved take · "+take.id
	target.parent = parent.id
	return target


static func repair_mask(parent: Dictionary, selected: Array, child: Dictionary) -> PackedByteArray:
	var size := Vector2i(parent.asset.brief.size[0],parent.asset.brief.size[1])
	var mask := PackedByteArray()
	mask.resize(size.x*size.y)
	var options: Variant = JSON.parse_string(child.settings)
	if not options is Dictionary or not options.get("scope") is Array: return mask
	var scope: Array = options.scope
	for key_name: String in parent.asset.order:
		if key_name not in parent.parts: continue
		var active := int(key_name in selected and key_name in scope)
		for box: Array in parent.asset.parts[key_name]:
			for y: int in range(box[1],box[1]+box[3]):
				for x: int in range(box[0],box[0]+box[2]):
					mask[y*size.x+x] = active
	return mask
