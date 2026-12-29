extends RefCounted

# Pure copied-value geometry. The existing controller, History.prepare and
# worker are the only admission/mutation route. Every result is sorted unique
# x/y/material triples; no new material IDs, persistence or native authority.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const REGION_TOOLS := ["Gradient","Texture","Pattern","Contour"]
const PATH_TOOLS := ["Curve","Mirror Line"]
const STAMP_TOOLS := ["Flip H","Flip V","Rotate 90","Repeat Stamp","Tile","Gallery Stamp"]
const TOOLS := ["Curve","Mirror Line","Gradient","Texture","Pattern","Contour",
	"Flip H","Flip V","Rotate 90","Repeat Stamp","Tile","Gallery Stamp","Replace Material"]
const GALLERY := ["Geological strata","Symmetric arch","Industrial bays","Curved viaduct",
	"Gradient terraces","Branching canopy","Cellular mosaic","Terraced valley"]
const GALLERY_PALETTES := [[40,39],[43,38],[62,76],[58,43],[98,111],[46,97],[55,70],[56,38]]
const STAMP_SIZE := Vector2i(64,48)
const MAX_WORK := 16000000

static func defaults() -> Dictionary:
	return {"secondary":58,"scale":6,"seed":1,"bend":24,"specimen":0}

static func refuse(reason: String) -> Dictionary:
	return {"accepted":false,"error":reason,"cells":PackedInt32Array(),"count":0}

static func _valid_options(p: Dictionary) -> bool:
	return Shapes._valid_native_material_id(int(p.get("secondary",-1))) \
		and int(p.get("scale",0))>=1 and int(p.get("scale",0))<=64 \
		and int(p.get("seed",-1))>=0 and int(p.get("seed",-1))<=1000000 \
		and absi(int(p.get("bend",129)))<=128 \
		and int(p.get("specimen",-1))>=0 and int(p.get("specimen",-1))<GALLERY.size()

static func _noise(x: int,y: int,seed: int) -> int:
	# Stable bounded integer hash, independent of global RNG and draw order.
	var v: int = (x*73856093) ^ (y*19349663) ^ (seed*83492791)
	v = v ^ (v >> 13)
	return posmod(v*127,1024)

static func _triangle(x: int, period: int) -> int:
	var p: int = maxi(2,period)
	var k: int = posmod(x,p)
	return mini(k,p-k)

static func _control(a: Vector2i,b: Vector2i,bend: int) -> Vector2:
	var d := Vector2(b-a)
	var normal := Vector2(-d.y,d.x).normalized() if d.length_squared()>0.0 else Vector2.ZERO
	return (Vector2(a)+Vector2(b))*0.5+normal*float(bend)

static func bounds(tool: String,a: Vector2i,b: Vector2i,radius: int,extent: Vector2i,
		p: Dictionary,clip: Dictionary,selection: Rect2i) -> Rect2i:
	if tool in REGION_TOOLS or tool in ["Replace Material","Tile"]:
		return Rect2i(a.min(b),a.max(b)-a.min(b)+Vector2i.ONE)
	if tool=="Gallery Stamp": return Rect2i(b,STAMP_SIZE)
	if tool in STAMP_TOOLS:
		var size: Vector2i = clip.get("size",Vector2i.ZERO)
		if tool=="Rotate 90": size=Vector2i(size.y,size.x)
		if tool=="Repeat Stamp": size.x*=clampi(int(p.get("scale",1)),1,8)
		return Rect2i(b,size)
	var pad := Vector2i(radius,radius)
	var low := a.min(b)
	var high := a.max(b)
	if tool=="Curve":
		var c: Vector2 = _control(a,b,int(p.get("bend",0)))
		low=low.min(Vector2i(c.floor()))
		high=high.max(Vector2i(c.ceil()))
	if tool=="Mirror Line":
		var axis: int = 2*selection.position.x+selection.size.x-1 if selection.has_area() else extent.x-1
		var mirror_low: int = axis-high.x
		var mirror_high: int = axis-low.x
		low.x=mini(low.x,mirror_low)
		high.x=maxi(high.x,mirror_high)
	return Rect2i(low-pad,high-low+Vector2i.ONE+2*pad)

static func _result(cells: PackedInt32Array,region: Rect2i) -> Dictionary:
	if cells.is_empty(): return refuse("The tool selects no cells.")
	return {"accepted":true,"error":"","cells":cells,"count":int(cells.size()/3),"bounds":region}

static func plan(tool: String,a: Vector2i,b: Vector2i,radius: int,material: int,
		extent: Vector2i,p: Dictionary,clip: Dictionary = {},selection: Rect2i = Rect2i(),
		limit: int = Shapes.MAX_OPERATION_CELLS) -> Dictionary:
	if not Shapes._valid_extent(extent) or not Shapes._valid_cell_limit(limit) \
			or not Shapes._valid_native_material_id(material) or not _valid_options(p) \
			or radius<0 or radius>Shapes.MAX_RADIUS:
		return refuse("Invalid procedural brush parameters or native canvas.")
	var world := Rect2i(Vector2i.ZERO,extent)
	if not world.has_point(b) or (tool not in STAMP_TOOLS and not world.has_point(a)):
		return refuse("Both brush anchors must be inside the canvas.")
	var area: Rect2i = bounds(tool,a,b,radius,extent,p,clip,selection)
	if not area.has_area() or not world.encloses(area):
		return refuse("Procedural bounds cross the canvas; nothing queued.")
	if tool in REGION_TOOLS:
		if area.get_area()>limit: return refuse("Procedural region exceeds the cell budget.")
		return _region(tool,area,material,p)
	if tool in PATH_TOOLS:
		return _path(tool,a,b,radius,material,extent,p,selection,limit,area)
	if tool=="Gallery Stamp":
		return _gallery(area,material,p,limit)
	if tool in STAMP_TOOLS:
		return _stamp(tool,area,clip,p,limit)
	return refuse("Unknown procedural tool.")

static func _region(tool: String,area: Rect2i,material: int,p: Dictionary) -> Dictionary:
	var secondary: int = int(p.secondary)
	var scale: int = int(p.scale)
	var seed: int = int(p.seed)
	var cells := PackedInt32Array()
	# Region loops emit directly in canonical order. No per-cell Dictionary.
	for y: int in range(area.size.y):
		for x: int in range(area.size.x):
			var id: int = material
			var block_x: int = x/scale
			var block_y: int = y/scale
			match tool:
				"Gradient":
					var level: int = y*1024/maxi(1,area.size.y-1)
					if _noise(x,y,seed)<level: id=secondary
				"Texture":
					if _noise(block_x,block_y,seed)<512: id=secondary
				"Pattern":
					if posmod(block_x+block_y+seed,2)==1: id=secondary
				"Contour":
					var height: int = clampi(area.size.y/4 + _triangle(x+seed,scale*4)/2 \
						+ _triangle(x+seed/7,scale*9)/5,0,area.size.y-1)
					if y<height: continue
					if y<height+scale: id=secondary
			cells.append_array([area.position.x+x,area.position.y+y,id])
	return _result(cells,area)

static func _path(tool: String,a: Vector2i,b: Vector2i,radius: int,material: int,
		extent: Vector2i,p: Dictionary,selection: Rect2i,limit: int,area: Rect2i) -> Dictionary:
	var selected := {}
	var work: int = 0
	var points: Array[Vector2i] = [a,b]
	if tool=="Curve":
		points.clear()
		var c: Vector2 = _control(a,b,int(p.bend))
		var steps: int = clampi(ceili(Vector2(a).distance_to(c)+c.distance_to(Vector2(b))),1,4096)
		for i: int in range(steps+1):
			var t: float = float(i)/float(steps)
			var q: Vector2 = (1.0-t)*(1.0-t)*Vector2(a)+2.0*(1.0-t)*t*c+t*t*Vector2(b)
			points.append(Vector2i(q.round()))
	var axis: int = 2*selection.position.x+selection.size.x-1 if selection.has_area() else extent.x-1
	for i: int in range(points.size()-1):
		var r: int = radius
		if tool=="Curve": r=int(radius*(points.size()-2-i)/maxi(1,points.size()-2))
		work+=(maxi(absi(points[i+1].x-points[i].x),absi(points[i+1].y-points[i].y))+1)*(2*r+1)*(2*r+1)
		if work>MAX_WORK: return refuse("Curve planning budget exceeded.")
		var segment: Dictionary = Shapes.line(points[i],points[i+1],r,extent,limit)
		if not segment.get("accepted",false): return segment
		var pairs: PackedInt32Array = segment.cells
		for j: int in range(0,pairs.size(),2):
			selected[pairs[j+1]*extent.x+pairs[j]]=material
			if tool=="Mirror Line":
				selected[pairs[j+1]*extent.x+axis-pairs[j]]=int(p.secondary)
			if selected.size()>limit: return refuse("Stroke exceeds the cell budget.")
	var ordered: Array = selected.keys()
	ordered.sort()
	var cells := PackedInt32Array()
	cells.resize(ordered.size()*3)
	for i: int in range(ordered.size()):
		var key: int = int(ordered[i])
		cells[3*i]=key%extent.x
		cells[3*i+1]=key/extent.x
		cells[3*i+2]=int(selected[key])
	return _result(cells,area)

static func _stamp(tool: String,area: Rect2i,clip: Dictionary,p: Dictionary,limit: int) -> Dictionary:
	var size: Vector2i = clip.get("size",Vector2i.ZERO)
	var ids: PackedInt32Array = clip.get("materials",PackedInt32Array())
	if size.x<=0 or size.y<=0 or size.x*size.y!=ids.size() or area.get_area()>limit:
		return refuse("Copy a complete bounded native selection before transforming.")
	var cells := PackedInt32Array()
	cells.resize(area.get_area()*3)
	var i: int = 0
	for y: int in range(area.size.y):
		for x: int in range(area.size.x):
			var sx: int = x
			var sy: int = y
			match tool:
				"Flip H": sx=size.x-1-x
				"Flip V": sy=size.y-1-y
				"Rotate 90":
					sx=y
					sy=size.y-1-x
				"Repeat Stamp": sx=x%size.x
				"Tile":
					# Locked to the canvas, so neighbouring drags join without a seam.
					sx=(area.position.x+x)%size.x
					sy=(area.position.y+y)%size.y
			var id: int = ids[sy*size.x+sx]
			if not Shapes._valid_native_material_id(id): return refuse("Copied material is unavailable.")
			cells[3*i]=area.position.x+x
			cells[3*i+1]=area.position.y+y
			cells[3*i+2]=id
			i+=1
	return _result(cells,area)

static func _gallery(area: Rect2i,material: int,p: Dictionary,limit: int) -> Dictionary:
	if area.get_area()>limit: return refuse("Gallery stamp exceeds preview budget.")
	var specimen: int = int(p.specimen)
	var secondary: int = int(p.secondary)
	var seed: int = int(p.seed)
	var cells := PackedInt32Array()
	for y: int in range(STAMP_SIZE.y):
		for x: int in range(STAMP_SIZE.x):
			var id: int = material
			var present: bool = false
			var dx: int = absi(2*x-63)
			match specimen:
				0: # geology: folded strata with deterministic veins
					var top: int = 5+_triangle(x+seed,27)/3
					present=y>=top
					if posmod(y+_triangle(x,31)/3,11)<3 or _noise(x/3,y/3,seed)<80: id=secondary
				1: # symmetric arch with open centre
					var inner: int = 23
					present=y>=37 or (y>=12 and dx>=inner and dx<=49) \
						or (y<25 and dx*dx+4*(y-25)*(y-25)>=inner*inner and dx*dx+4*(y-25)*(y-25)<=49*49)
					if y%8==0 or dx>=45: id=secondary
				2: # repeated industrial frame modules
					present=y>=42 or (y>=5 and (x%16<=2 or y%12<=2))
					if (x+y)%9<3: id=secondary
				3: # curved aqueduct deck and repeated pier/arch supports
					var deck: int = 8+dx*dx/280
					present=(y>=deck and y<deck+5) or y>=44 \
						or (y>=deck+5 and (x%16<=3 or (y-deck<12 and absi(x%16-8)>=5)))
					if y==deck or y>=44: id=secondary
				4: # layered gradient terrace staircase
					present=y>=5+(x/12)*6
					if _noise(x,y,seed)<y*1024/47: id=secondary
				5: # branching tree silhouette with clustered leaf canopy
					var branch: int = (47-y)/3
					present=(y>=20 and dx<=5) or (y>=9 and y<=39 and absi(dx-branch*2)<=3)
					var leaf: bool = y>=3 and y<=23 and dx*dx+4*(y-13)*(y-13)<2200 and _noise(x/2,y/2,seed)>170
					if leaf: present=true; id=secondary
				6: # geometric mosaic
					present=x>=2 and x<62 and y>=2 and y<46
					if posmod(absi(x-32)+absi(y-24),12)<6: id=secondary
				7: # valley landform / retaining terraces
					var top: int = 7+(63-dx)/3
					present=y>=top
					if y<top+3 or y%9==0: id=secondary
			if present: cells.append_array([area.position.x+x,area.position.y+y,id])
	return _result(cells,area)

# Replacement consumes immutable native capture, not display pixels. The
# returned expected-before array is aligned to the exact sparse edit packet.
static func replace_material(region: Rect2i,ids: PackedInt32Array,source: int,destination: int) -> Dictionary:
	if not region.has_area() or region.get_area()>Shapes.MAX_OPERATION_CELLS \
			or ids.size()!=region.get_area() or source==destination \
			or not Shapes._valid_native_material_id(source) or not Shapes._valid_native_material_id(destination):
		return refuse("Replacement requires a bounded captured region and two distinct materials.")
	var cells := PackedInt32Array()
	var expected := PackedInt32Array()
	for i: int in range(ids.size()):
		# A plain B targets the whole material. Pick a finish in B to narrow
		# the change to that finish. The exact source always guards writes.
		if CyberMaterialFinish.finish_of(source) != 0:
			if ids[i] != source: continue
		elif CyberMaterialFinish.material_of(ids[i]) != source: continue
		cells.append_array([region.position.x+i%region.size.x,region.position.y+i/region.size.x,destination])
		expected.append(ids[i])
	var result: Dictionary = _result(cells,region)
	if result.get("accepted",false): result.expected_before=expected
	return result
