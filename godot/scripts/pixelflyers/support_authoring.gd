extends RefCounted

## Material-free authored support descriptors for the retained catalogue.
## Native aircraft Structure remains the only mutable material owner.
const EMPTY := 0
const SKIN := 1
const SPAR := 2
const RIB := 3
const LINKAGE := 4
const CORE := 5
const ENGINE := 6

static func catalogue(size: Vector2i, cells: PackedByteArray, regions: Array) -> Dictionary:
	if size != Vector2i(48,24) or cells.size() != size.x*size.y: return {}
	var wing := Rect2i()
	var has_tail := false
	var floating := false
	for region: Dictionary in regions:
		if str(region.get("id","")) == "main_wing": wing = _rect(region.get("rect"))
		if str(region.get("id","")) == "tail": has_tail = _rect(region.get("rect")) == Rect2i(2,5,4,10)
		if str(region.get("id","")) == "float": floating = _rect(region.get("rect")) == Rect2i(2,16,44,8)
	var hover := wing == Rect2i(5,6,38,11)
	if not hover and not (wing == Rect2i(10,7,28,4) and has_tail): return {}
	var anchor := Vector2i(24,11) if hover else Vector2i(24,12)
	if cells[anchor.y*size.x+anchor.x] == 0: return {}
	var roles: Array = []
	var bindings: Array = []
	roles.resize(cells.size())
	bindings.resize(cells.size())
	bindings.fill(-1)
	for index: int in cells.size(): roles[index] = SKIN if cells[index] else EMPTY
	if hover:
		_line(roles,cells,size,Vector2i(5,11),Vector2i(42,11),SPAR)
		for x: int in [8,39]: _line(roles,cells,size,Vector2i(x,6),Vector2i(x,15),RIB)
		for x: int in [15,24,32]: _line(roles,cells,size,Vector2i(x,7),Vector2i(x,16),RIB)
		for y: int in [8,15]: _line(roles,cells,size,Vector2i(14,y),Vector2i(33,y),SPAR)
	else:
		_line(roles,cells,size,Vector2i(3,12),Vector2i(43,12),SPAR)
		_line(roles,cells,size,Vector2i(3,5),Vector2i(3,12),SPAR)
		_line(roles,cells,size,Vector2i(14,9),Vector2i(35,9),SPAR)
		for x: int in [16,24,32]: _line(roles,cells,size,Vector2i(x,9),Vector2i(x,12),RIB)
		if floating:
			_line(roles,cells,size,Vector2i(2,19),Vector2i(45,19),SPAR)
			for x: int in [12,32]: _line(roles,cells,size,Vector2i(x,12),Vector2i(x,19),RIB)
		# This cell chain is separate from the spar; surrounding skin cannot
		# restore control after a cell in the linkage has been removed.
		for y: int in range(6,13): _link(roles,bindings,cells,size,Vector2i(2,y),Vector2i(2,y+1))
		for x: int in range(2,23): _link(roles,bindings,cells,size,Vector2i(x,13),Vector2i(x+1,13))
		_link(roles,bindings,cells,size,Vector2i(23,13),anchor)
	for region: Dictionary in regions:
		if str(region.get("kind","")) != "propulsion": continue
		var rect := _rect(region.get("rect"))
		for y: int in range(rect.position.y,rect.end.y):
			for x: int in range(rect.position.x,rect.end.x):
				var index: int = y*size.x+x
				if index>=0 and index<cells.size() and cells[index]: roles[index] = ENGINE
	roles[anchor.y*size.x+anchor.x] = CORE
	var bearing: Array[int] = []
	for index: int in roles.size():
		if _bearing(int(roles[index])): bearing.append(index)
	# Bind once at construction. Damage never searches for replacement support.
	for index: int in roles.size():
		if int(roles[index]) == SKIN: bindings[index] = _nearest(index,bearing,size.x)
	var definitions: Array = []
	for region: Dictionary in regions:
		var rect := _rect(region.get("rect"))
		var center := Vector2i(rect.position.x+rect.size.x/2,rect.position.y+rect.size.y/2)
		var root := _nearest(center.y*size.x+center.x,bearing,size.x)
		var linkage := -1
		if str(region.get("id","")) == "tail":
			root = 12*size.x+3
			linkage = 6*size.x+2
		definitions.append({"id":str(region.id),"root":root,"linkage":linkage})
	return {"roles":roles,"bindings":bindings,"anchors":[anchor.y*size.x+anchor.x],"regions":definitions}

static func _rect(value: Variant) -> Rect2i:
	if value is Rect2i: return value
	if value is Array and value.size()==4: return Rect2i(int(value[0]),int(value[1]),int(value[2]),int(value[3]))
	return Rect2i()

static func _line(roles: Array, cells: PackedByteArray, size: Vector2i, begin: Vector2i, end: Vector2i, role: int) -> void:
	var direction := Vector2i(signi(end.x-begin.x),signi(end.y-begin.y))
	var count := maxi(absi(end.x-begin.x),absi(end.y-begin.y))+1
	for step: int in count:
		var point := begin+direction*step
		var index := point.y*size.x+point.x
		if point.x>=0 and point.x<size.x and point.y>=0 and point.y<size.y and cells[index]: roles[index] = role

static func _link(roles: Array, bindings: Array, cells: PackedByteArray, size: Vector2i, from: Vector2i, to: Vector2i) -> void:
	var index := from.y*size.x+from.x
	var target := to.y*size.x+to.x
	if cells[index] and cells[target]:
		roles[index] = LINKAGE
		bindings[index] = target

static func _bearing(role: int) -> bool:
	return role in [SPAR,RIB,CORE,ENGINE]

static func _nearest(index: int, candidates: Array[int], width: int) -> int:
	var point := Vector2i(index%width,index/width)
	var best := -1
	var distance := 2147483647
	for candidate: int in candidates:
		var target := Vector2i(candidate%width,candidate/width)
		var next := absi(point.x-target.x)+absi(point.y-target.y)
		if next<distance:
			best = candidate
			distance = next
	return best
