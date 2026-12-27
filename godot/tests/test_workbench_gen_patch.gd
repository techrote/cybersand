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


func exercise() -> bool:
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
	var next := Patch.plan(again,EXTENT,source)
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
