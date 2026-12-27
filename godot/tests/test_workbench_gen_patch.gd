extends SceneTree

const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const EXTENT := Vector2i(768,512)


func _initialize() -> void:
	quit(0 if exercise() else 1)


func check(ok: bool, message: String) -> bool:
	if ok: print("PASS ",message)
	else: push_error(message)
	return ok


func same_mask(path: Array, radius: int) -> bool:
	var spec := Patch.draft(Patch.REPAIR,path,radius,1)
	var area := Patch.bounds(spec,EXTENT)
	var direct := PackedByteArray()
	direct.resize(area.get_area())
	var a: Vector2i = path.front()
	for b: Vector2i in path:
		var line := Patch.Shapes.line(a,b,radius,EXTENT,Patch.LIMIT)
		if not line.accepted: return false
		for i: int in range(0,line.cells.size(),2):
			direct[Patch._index(Vector2i(line.cells[i],line.cells[i+1]),area)] = 1
		a = b
	var raster := Patch._mask(spec,area,EXTENT)
	return raster.ok and direct == raster.mask


func check_protections(deck: Dictionary) -> bool:
	var art := {"plane":"play","locks":[[37,44,2,5]],"target":[40,90],
		"asset":{"brief":{"protect":[[1,3,2,2]],"sockets":[[7,6]]}}}
	var applied := {"extent":[EXTENT.x,EXTENT.y],"gen_regions":[deck],"art_receipts":[art]}
	var locks := Patch.protections(applied,"play")
	if not check(locks.has([37,44,2,5]) and locks.has([41,93,2,2]) and locks.has([47,96,1,1]) and locks.has([165,296,4,5]),"Share art locks, placed sockets, local guards and GEN locks"): return false
	if not check(Patch.protections(applied,"scripted").is_empty(),"Play openings do not lock rear art"): return false
	for pin: Array in deck.pins:
		if not check(locks.has([pin[0],pin[1],1,1]),"Protect the floor pin "+str(pin)): return false
		var centre := Vector2i(pin[0],pin[1]-Patch.CLEARANCE/2)
		for recipe: String in [Patch.REPAIR,Patch.PIPE]:
			var stroke := Patch.draft(recipe,[centre],2,17)
			var area := Patch.bounds(stroke,EXTENT)
			var blank := PackedInt32Array()
			blank.resize(area.get_area())
			var blocked := Patch.plan(stroke,EXTENT,blank,locks)
			if not check(not blocked.ok and area.has_point(blocked.conflict) and blank.count(0)==blank.size(),recipe+" refuses the protected opening"): return false
			stroke.radius = 4
			area = Patch.bounds(stroke,EXTENT)
			blank.resize(area.get_area())
			var nearby := Patch.plan(stroke,EXTENT,blank,locks)
			if not check(nearby.ok and nearby.clip.materials[Patch._index(centre,area)] == -1 and nearby.clip.materials[Patch._index(centre+Vector2i(4,0),area)] > 0,recipe+" works around the doorway"): return false
	return true


func exercise() -> bool:
	if not check(same_mask([Vector2i(767,511)],24),"Single disc clipped at bottom-right"): return false
	var retraced := [Vector2i(1,3),Vector2i(85,24),Vector2i(1,3),Vector2i(41,78)]
	if not check(same_mask(retraced,9),"Overlapping and reversed strokes match PAINT exactly"): return false
	var path := [Vector2i(120,300),Vector2i(185,291),Vector2i(238,298),Vector2i(280,297)]
	var spec := Patch.draft(Patch.DECK,path,9,37,[[165,296,4,5]])
	var area := Patch.bounds(spec,EXTENT)
	var source := PackedInt32Array()
	source.resize(area.get_area())
	for p: Vector2i in [path.front(),path.back()]: source[Patch._index(p,area)] = 58
	var first := Patch.plan(spec,EXTENT,source)
	if not check(first.ok,"Crooked deck · "+str(first.get("error",""))): return false
	if not check(first == Patch.plan(spec,EXTENT,source),"Same seed gives the same plan"): return false
	if not check(Setup._gen_regions_valid([first.spec],EXTENT),"Bounded footprint and provenance"): return false
	if not check_protections(first.spec): return false
	var bad: Dictionary = first.spec.duplicate(true)
	bad.path[-1][0] = -1
	if not check(not Setup._gen_regions_valid([bad],EXTENT),"Reject corrupt recipe"): return false
	var protected := Rect2i(165,296,4,5)
	for i: int in range(0,first.cells.size(),3):
		var p := Vector2i(first.cells[i],first.cells[i+1])
		if protected.has_point(p) or p.x <= 120 or p.x >= 280: return check(false,"Mask escaped protection")
		source[Patch._index(p,area)] = first.cells[i+2]
	var index: int = first.cells.size()/6*3
	var mark := Patch._index(Vector2i(first.cells[index],first.cells[index+1]),area)
	source[mark] = 57
	var again: Dictionary = first.spec.duplicate(true)
	again.seed += 1
	var doors := Patch.protections({"gen_regions":[first.spec]},"play")
	var next := Patch.plan(again,EXTENT,source,doors)
	if not check(next == Patch.plan(again,EXTENT,source),"The doorway guard preserves Deck regeneration exactly"): return false
	if not check(next.ok and next.clip.materials[mark] == -1 and next.overrides == 1,"Revision keeps manual edit"): return false
	source[Patch._index(Vector2i(252,276),area)] = 62
	var snapshot := source.duplicate()
	var blocked := Patch.plan(again,EXTENT,source)
	if not check(not blocked.ok and blocked.conflict == Vector2i(252,276) and source == snapshot,"Doorway obstruction refuses without writing"): return false
	source[Patch._index(Vector2i(252,276),area)] = 0
	source[Patch._index(Vector2i(120,301),area)] = 58
	source[Patch._index(Vector2i(120,300),area)] = 0
	if not check(not Patch.plan(again,EXTENT,source).ok,"Do not silently resnap a moved floor"): return false
	source[Patch._index(Vector2i(120,301),area)] = 0
	source[Patch._index(Vector2i(120,300),area)] = 3
	if not check(not Patch.plan(again,EXTENT,source).ok,"Water cannot stand in for a socket"): return false
	var repair := Patch.draft(Patch.REPAIR,[Vector2i(132,230),Vector2i(153,245),Vector2i(164,234)],6,4)
	area = Patch.bounds(repair,EXTENT)
	source.resize(area.get_area())
	source.fill(0)
	mark = Patch._index(Vector2i(153,243),area)
	source[mark] = 58
	var saved_guard := [[151,245,3,2]]
	var proposal := Patch.plan(repair,EXTENT,source,saved_guard)
	if not check(proposal.ok and proposal.clip.materials[Patch._index(Vector2i(152,245),area)] == -1,"Respect other authored locks"): return false
	return check(proposal.ok and proposal.clip.materials[mark] == -1 and proposal.clip.materials[0] == -1,"Bond fills a bent mask around existing matter")
