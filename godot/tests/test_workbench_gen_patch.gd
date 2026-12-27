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
	if not raster.ok or direct != raster.mask: return false
	var sparse := Patch.Mask.raster(spec,EXTENT)
	if not sparse.ok: return false
	var exact := PackedByteArray()
	exact.resize(area.get_area())
	for run: Vector3i in sparse.runs:
		for x: int in run.z: exact[Patch._index(Vector2i(run.x+x,run.y),area)] = 1
	return direct == exact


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


func compare_strokes() -> bool:
	var volume := Vector2i(8192,512)
	var spec := Patch.draft("Glass",[Vector2i(64,71),Vector2i(596,105)],6,35)
	spec.passes = [{"path":[[7960,403],[8090,411]],"radius":11}]
	var stroke := Patch.draft("Bond",[Vector2i(98,73),Vector2i(104,79),Vector2i(130,70)],2,12)
	var guards := Patch.Mask.protect(stroke,volume)
	if not check(guards.ok and guards.count>0,"Compress a bent exclusion"): return false
	spec.locks = guards.boxes
	var job := Patch.prepare(spec,volume)
	if not check(job.ok and job.parts.size()==3 and not Patch.finish(job).ok,"Far-apart islands only read touched tiles. Partial reads refuse"): return false
	var read_count := 0
	for part: Dictionary in job.parts:
		var bytes := PackedInt32Array()
		bytes.resize(part.area.get_area())
		read_count += bytes.size()
		if not Patch.read(job,part.area,bytes): return check(false,"Ordered reads")
	var result := Patch.finish(job)
	if not check(result.ok and read_count < Patch.LIMIT and result.clip.has("cells"),"Wide mask uses changed triples for the preview"): return false
	var previous := -1
	var colours := {}
	for i: int in range(0,result.cells.size(),3):
		var p := Vector2i(result.cells[i],result.cells[i+1])
		var key := p.y*volume.x+p.x
		if key <= previous or (p.x>620 and p.x<7900) or p==Vector2i(98,73): return check(false,"Joined gaps, lock or duplicate cell")
		previous = key
		colours[result.cells[i+2]&65535] = true
	if not check(colours.has_all([72,62,114]) and result.masked>0,"Glass, steel and aluminium wrap an unpainted hole"): return false
	var saved := Setup.fresh(PackedInt32Array(),volume)
	saved.gen_regions = [result.spec]
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(saved))
	if not check(Setup._gen_regions_valid(loaded.gen_regions,volume) and Setup.canonical_start(loaded).gen_regions==saved.gen_regions,"Restore independent paths and radii exactly"): return false
	loaded.gen_regions[0].passes[0].radius = 0
	if not check(not Setup._gen_regions_valid(loaded.gen_regions,volume),"Reject invalid pass before reconstruction"): return false
	var wire := Patch.draft("Pipe",[Vector2i(11,75),Vector2i(59,75)],0,1)
	var empty := PackedInt32Array()
	empty.resize(49)
	var precise := Patch.plan(wire,volume,empty)
	if not check(precise.ok and precise.spec.version==2 and precise.cells.size()==49*3 and Setup._gen_regions_valid([precise.spec],volume),"Keep a one-cell wire without changing the v1 contract"): return false
	var small := Patch.draft("Glass",[Vector2i(42,140),Vector2i(600,134)],12,28)
	var direct := Patch.prepare(small,EXTENT)
	var tiled := Patch.prepare(small,EXTENT,16384)
	if not check(direct.ok and tiled.ok,"Both capture sizes admit the same mask"): return false
	for view: Dictionary in [direct,tiled]:
		for part: Dictionary in view.parts:
			var blank := PackedInt32Array()
			blank.resize(part.area.get_area())
			if not Patch.read(view,part.area,blank): return false
	var a := Patch.finish(direct)
	var b := Patch.finish(tiled)
	return check(tiled.parts.size()>1 and a.cells==b.cells and a.spec==b.spec,"Identical texture and provenance across tile seams")


func surface_materials() -> bool:
	var centre := Vector2i(180,245)
	var spec := Patch.draft("Bank",[Vector2i(116,245),centre,Vector2i(238,245)],11,5)
	var area := Patch.bounds(spec,EXTENT)
	var source := PackedInt32Array()
	source.resize(area.get_area())
	var roof := Patch._index(Vector2i(180,233),area)
	var compound := Patch._index(Vector2i(185,244),area)
	source[roof] = 58
	source[compound] = 301
	var bank := Patch.plan(spec,EXTENT,source)
	if not check(bank.ok and (bank.clip.materials[roof+area.size.x]&65535)==109 and (bank.clip.materials[roof+area.size.x+1]&65535)==97,"Soil stays covered under the roof. Exposed edge carries moss"): return false
	if not check(bank.clip.materials[compound]==-1 and bank.clip.materials[roof]==-1,"Ignore occupied stock and never write the read halo"): return false
	var liner := Patch.draft("Liner",[Vector2i(116,245),centre,Vector2i(238,245)],11,5)
	area = Patch.bounds(liner,EXTENT)
	source.resize(area.get_area())
	source.fill(0)
	var channel := Patch.plan(liner,EXTENT,source)
	var rim := Patch._index(Vector2i(180,234),area)
	if not check(channel.ok and (channel.clip.materials[rim]&65535)==62 and channel.clip.materials[rim+area.size.x]==210 and channel.clip.materials[Patch._index(centre,area)]==-1,"Steel outside, glazed inside, open core"): return false
	var preview = preload("res://scripts/workbench_true_preview.gd")
	for format: int in [Image.FORMAT_RG8,Image.FORMAT_RGBA8]:
		var picture := Image.create(1,1,false,format)
		var dress := Image.create(1,1,false,Image.FORMAT_R8)
		preview.stamp(picture,dress,Vector2i.ZERO,(35<<16)|72)
		if not check(picture.get_pixel(0,0).g8==0 and dress.get_pixel(0,0).r8==35,"Ordinary finishes stay on the finish texture"): return false
		preview.stamp(picture,dress,Vector2i.ZERO,301)
		if not check(picture.get_pixel(0,0).r8==45 and picture.get_pixel(0,0).b8==1 and picture.get_pixel(0,0).g8==0 and dress.get_pixel(0,0).r8==0,"ID 301 previews in both material bytes"): return false
	return true


func exercise() -> bool:
	if not compare_strokes() or not surface_materials(): return false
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
