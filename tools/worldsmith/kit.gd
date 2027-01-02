extends SceneTree
## What the two kit builders share: the real Workbench, and the same capture, shelf and placement
## a hand uses. Nothing here writes cells of its own into a map.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Selection = preload("res://scripts/worldsmith/selection.gd")
const Capture = preload("res://scripts/worldsmith/capture.gd")
const Placement = preload("res://scripts/worldsmith/placement.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Lights = preload("res://scripts/light_fixtures.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Files = preload("res://scripts/workbench_file_transaction.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Runs = preload("res://scripts/worldsmith/runs.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")
const Pieces = preload("res://scripts/worldsmith/pieces.gd")
const Palettes = preload("res://scripts/worldsmith/palettes.gd")
const BrushPage = preload("res://scripts/worldsmith/brush_page.gd")
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
var host: Control
var wb: Control
var planes: Planes
var placement: Placement
var failed := 0
var placed := 0


func _initialize() -> void: run.call_deferred()
func run() -> void: pass
func frames(n: int) -> void: for i: int in n: await process_frame


func bad(why: String) -> bool:
	failed += 1
	push_error("KIT: "+why)
	return false


func begin() -> void:
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	while host.shared_workbench == null or host.latest_snapshot == null or host.shared_workbench.applied.is_empty() or host.shared_workbench.busy(true): await process_frame
	wb = host.shared_workbench
	while not host.paused:
		wb.toggle_pause()
		await process_frame


func open(record: Dictionary, name_: String) -> bool:
	if record.has("error"): return bad("%s: %s" % [name_,record.error])
	if not wb.ensure_strata().load_document(record): return bad("%s: %s" % [name_,wb.message])
	while wb.busy() or wb._pending_request_serial != 0: await process_frame
	wb._name.text = name_
	planes = Planes.new(wb)
	placement = Placement.new(wb,planes)
	return true


## area or lasso points, and what to leave behind.
func take(title: String, where: Array, skip: Array = [], drop: Array = []) -> Dictionary:
	var held := Selection.new()
	if where[0] is Array:
		var line := PackedVector2Array()
		for p: Array in where: line.append(Vector2(p[0],p[1]))
		held.lasso(line)
	else: held.box(Rect2i(where[0],where[1],where[2],where[3]))
	var gone := {}
	for key: String in drop: gone[key] = true
	var got := Capture.take(wb,planes,held.area,held.mask,skip,title,held.rear,gone)
	if got.has("error") or not got.blocked.is_empty():
		bad("%s: %s" % [title,got.get("error",got.get("blocked"))])
		return {}
	return trimmed(got.asset)


## The empty rim of a lasso is nobody's.
static func trimmed(asset: Dictionary) -> Dictionary:
	var seen := Rect2i()
	var see := func(box: Rect2i, all: Rect2i) -> Rect2i: return box if not all.has_area() else all.merge(box)
	for layer: Dictionary in [asset.play]+asset.rear.values(): for row: Array in layer.cells: seen = see.call(Assembly.rect(row),seen)
	for light: Dictionary in asset.lights: seen = see.call(Rect2i(light.at[0],light.at[1],1,1),seen)
	for table: String in ["regions","foreground"]: for row: Dictionary in asset.structures[table]: seen = see.call(Assembly.rect(row.box),seen)
	if not seen.has_area(): return asset
	var by := -seen.position
	for layer: Dictionary in [asset.play]+asset.rear.values():
		for row: Array in layer.cells:
			row[0] += by.x
			row[1] += by.y
	for row: Dictionary in asset.lights+asset.sockets:
		row.at[0] += by.x
		row.at[1] += by.y
	for table: String in ["regions","joins","foreground"]: asset.structures[table] = Placement._moved(asset.structures[table],by)
	asset.size = [seen.size.x,seen.size.y]
	asset.origin = [seen.size.x/2,seen.size.y/2]
	return asset


## Where a run along x repeats exactly, on every layer: [from, period], the shortest found.
static func seam(asset: Dictionary, least: int, most: int) -> Array:
	var size := Assembly.size_of(asset)
	var sheets := [Assembly.raster(asset.play,size)]
	for layer: Dictionary in asset.rear.values(): sheets.append(Assembly.raster(layer,size))
	var columns := []
	for x: int in size.x:
		var column := []
		for sheet: PackedInt32Array in sheets: for y: int in size.y: column.append(sheet[y*size.x+x])
		columns.append(hash(column))
	for period: int in range(least,most+1):
		for from: int in range(1,size.x-2*period):
			if range(from,from+period).all(func(x: int) -> bool: return columns[x] == columns[x+period]): return [from,period]
	return []


func keep(asset: Dictionary, category: String, tags: Array, more: Dictionary = {}) -> bool:
	if asset.is_empty(): return false
	asset.category = category
	asset.tags = tags
	for key: String in more:
		if key == "sockets": asset.sockets.append_array(more.sockets.map(func(s: Array) -> Dictionary: return {"id":s[0],"at":[s[1],s[2]],"facing":s[3],"kind":s[4]}))
		elif key == "lights": asset.lights = Lights.canonical(asset.lights+more.lights)
		else: asset[key] = more[key]
	var why := Assembly.problem(asset)
	if not why.is_empty(): return bad("%s: %s" % [asset.title,why])
	asset = Assembly.canonical(asset)
	var path := ProjectSettings.globalize_path(Library.BUNDLED).path_join(Library.slug(asset.title)+Library.EXTENSION)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var done := Files.write_text(path,Assembly.text(asset),Assembly.BYTES)
	print("KIT %s %dx%d %s %d kB" % [asset.title,asset.size[0],asset.size[1],", ".join(Assembly.owners(asset).map(func(o: String) -> String: return Assembly.part_line(asset,o))),FileAccess.get_file_as_bytes(path).size()/1024])
	return done.ok or bad(done.error)


func piece(title: String) -> Dictionary:
	for root_: String in [Library.FOLDER,Library.BUNDLED]:
		var got := Library.read(root_.path_join(Library.slug(title)+Library.EXTENSION))
		if got.has("asset"): return got.asset
	bad("no piece called "+title)
	return {}


## Puts a piece with its top left corner at `at`. `how`: turns, mirror, modules, skip, swaps, policy, and `change`, the author's own edit.
func put(title: String, at: Vector2i, how: Dictionary = {}) -> Dictionary:
	var asset := piece(title)
	if asset.is_empty(): return {}
	if how.has("change"): how.change.call(asset)
	var made := Assembly.modules(Assembly.without(Assembly.repainted(asset,how.get("swaps",{})),how.get("skip",[])),how.get("modules",1))
	if made.has("asset"): made = Assembly.turned(made.asset,how.get("turns",0),how.get("mirror",false))
	if made.has("error"):
		bad("%s: %s" % [title,made.error])
		return {}
	return await put_asset(made.asset,at,how)


## A copy that knows its piece, as "Linked" on the Place page makes one. `look`: a palette by name.
func linked(title: String, at: Vector2i, how: Dictionary = {}) -> Dictionary:
	var source := piece(title)
	if source.is_empty(): return {}
	var swaps: Dictionary = Palettes.swaps_for(source,Palettes.bundled()[how.look]) if how.has("look") else {}
	var made := Assembly.modules(Assembly.repainted(source,swaps),how.get("modules",1))
	if made.has("asset"): made = Assembly.turned(made.asset,how.get("turns",0),how.get("mirror",false))
	if made.has("error"):
		bad("%s: %s" % [title,made.error])
		return {}
	var link := Pieces.link_of({"title":title,"digest":Assembly.digest(source)},source,made.asset,{"turns":how.get("turns",0),"mirror":how.get("mirror",false),"modules":how.get("modules",1),"swaps":swaps,"left_out":[]})
	link["source"] = "bundled:"+Library.slug(title)
	return await put_asset(made.asset,at,how.merged({"policy":how.get("policy",{}).merged({"link":link})},true))


## A mechanism in another stock: what it is made of changes, and what its ties hold by.
static func grown(asset: Dictionary, look: String) -> Dictionary:
	var swaps := Palettes.swaps_for(asset,Palettes.bundled()[look])
	var out := Assembly.repainted(asset,swaps)
	if out.has("recipe"): Palettes.paint_recipe(out.recipe,swaps)
	return out


## Every shelf piece with a socket of this family.
func family(name_: String) -> Runs:
	var out := []
	for file: String in DirAccess.get_files_at(Library.BUNDLED):
		if not file.ends_with(Library.EXTENSION): continue
		var got := Library.read(Library.BUNDLED.path_join(file))
		if got.has("asset") and got.asset.sockets.any(func(s: Dictionary) -> bool: return s.get("family","") == name_): out.append(got.asset)
	return Runs.new(name_,out)


## Lays a run as the Place page does and puts it down in one step.
func lay(name_: String, points: Array, options: Dictionary = {}, how: Dictionary = {}) -> Dictionary:
	var made := family(name_).build(options.get("title",name_.capitalize()+" run"),points,options)
	if made.has("error"):
		bad("%s run: %s" % [name_,made.error])
		return {}
	for note: String in made.laid.notes: print("KIT note %s: %s" % [name_,note])
	return (await put_asset(made.asset,made.at,how)).merged({"laid":made.laid})


## One brush stroke, as the Brush page makes and places it. `kept`: a recipe by name, or a brush.
func stroke(kept: String, path: Array, params := {}, seed_ := 0, more := {}) -> Dictionary:
	var row: Dictionary = BrushPage.bundled().get(kept,{"brush":kept,"seed":1,"params":{}})
	var recipe := Brush.fresh(row.brush)
	recipe.params.merge(row.params,true)
	recipe.params.merge(params,true)
	recipe.seed = seed_ if seed_ > 0 else int(row.seed)
	recipe.merge(more,true)
	recipe.path = path.map(func(p: Variant) -> Array: return [p.x,p.y,1.0] if p is Vector2i else p)
	var made := Brush.make(recipe,placement._image,placement._locks)
	if made.has("error"):
		bad("%s at %s: %s" % [kept,path[0],made.error])
		return {}
	var tone: bool = Brush.KINDS[recipe.brush][2] in ["tone","open"]
	if not tone: BrushPage.lay(made.asset,made.at)
	var bore: bool = Brush.KINDS[recipe.brush][2] == "bore"
	return await put_asset(made.asset,made.at,{"policy":{"overlap":"replace" if tone or bore else "keep","rear":"replace","any_support":true,"group":not tone},"mark":tone})


## Where a stroke has to begin to carry on from an open socket, as the Brush page finds it.
static func tip(placed_: Dictionary, facing: String) -> Vector2:
	for s: Dictionary in placed_.asset.sockets:
		if s.facing != facing or s.kind != "pipe": continue
		var step := Assembly.step(facing)
		return Vector2(placed_.area.position)+Vector2(s.at[0],s.at[1])+Vector2(absi(step.y),absi(step.x))*0.5+Vector2(step)*0.5
	return Vector2.ZERO


## A layer on top of a stroke, for its recipe.
static func on_top(id: String, params := {}, seed_ := 1) -> Dictionary: return {"brush":id,"params":Brush.fresh(id).params.merged(params,true),"seed":seed_}


## A smooth line through a few points, for a stroke.
static func curve(points: Array, steps := 12) -> Array:
	var out := []
	for i: int in points.size()-1:
		var a: Vector2 = points[maxi(0,i-1)]
		var d: Vector2 = points[mini(points.size()-1,i+2)]
		for k: int in steps: out.append(Vector2i(Vector2(points[i]).cubic_interpolate(points[i+1],a,d,float(k)/steps).round()))
	out.append(Vector2i(points[-1]))
	return out


## A mechanism made to measure. `set_` are its settings by label.
func mech(id: String, at: Vector2i, params := {}, set_ := {}, how := {}) -> Dictionary:
	var recipe := Mechanisms.fresh(id)
	recipe.params.merge(params,true)
	var made := Mechanisms.make(recipe)
	if made.has("error"):
		bad("%s: %s" % [id,made.error])
		return {}
	var values := {}
	for i: int in made.asset.knobs.size(): if set_.has(made.asset.knobs[i].label): values[i] = set_[made.asset.knobs[i].label]
	var asset := Assembly.tuned(made.asset,values)
	if how.has("look"): asset = grown(asset,how.look)
	if how.has("change"): how.change.call(asset)
	return await put_asset(asset,at,how)


func put_asset(asset: Dictionary, at: Vector2i, how: Dictionary = {}) -> Dictionary:
	var made := {"asset":asset}
	var title: String = asset.title
	placement.use(asset)
	if how.get("drop",false): at.y += maxi(0,placement.fall(at))
	if how.get("seat",0) > 0: at = placement.seat(at,how.seat)
	var plan := placement.prepare(at,Placement.POLICY.merged(how.get("policy",{}),true))
	if not plan.ok:
		bad("%s at %s: %s" % [title,at,plan.conflicts.slice(0,3)])
		return {}
	var heard := [{}]
	var hear := func(token: int, receipt: Dictionary) -> void: if token == 9: heard[0] = receipt
	wb.paint_editor.cells_operation_finished.connect(hear)
	wb.paint_editor.commit_assembly(Transaction.marking(wb,plan,Marks.row_of(asset,at),"",placement.fence) if how.get("mark",false) else Transaction.from_plan(wb,plan,placement.fence),plan.play.cells,plan.play.expected,title,9)
	while heard[0].is_empty() or wb.paint_editor.busy(): await process_frame
	wb.paint_editor.cells_operation_finished.disconnect(hear)
	if heard[0].status != "completed":
		bad("%s at %s: %s" % [title,at,heard[0].get("reason","")])
		return {}
	placed += 1
	return {"asset":made.asset,"area":Rect2i(at,Assembly.size_of(made.asset))}


## Cells by hand, and only true when the map really took them.
func draw(cells: PackedInt32Array, tool: String) -> bool:
	var heard := [{}]
	var hear := func(token: int, receipt: Dictionary) -> void: if token == 9: heard[0] = receipt
	wb.paint_editor.cells_operation_finished.connect(hear)
	var asked: bool = wb.paint_editor.commit_cells(cells,tool,9)
	while asked and (heard[0].is_empty() or wb.paint_editor.busy()): await process_frame
	wb.paint_editor.cells_operation_finished.disconnect(hear)
	return (asked and heard[0].get("status") == "completed") or bad("%s: %s" % [tool,heard[0].get("reason",wb.paint_editor._message)])


## Flatten Play, as an author would when its rectangles run out. Undo does not reach back over it.
func flatten() -> bool:
	while not wb._save_block_reason().is_empty(): await process_frame
	var got: Dictionary = wb.request_flatten()
	if not got.get("accepted",false) and not wb.is_flatten_pending(): return bad("flatten: "+str(got.get("error",wb.message)))
	while wb.is_flatten_pending() or wb.busy(): await process_frame
	print("KIT flattened, %d edits left / %s" % [wb.applied.edits.size(),wb.message])
	planes = Planes.new(wb)
	placement = Placement.new(wb,planes)
	return true


## The ordinary Save, then the same map in the form the map shelf reads.
func finish(id: String, title: String, about: String, view: Array, lighting: Dictionary) -> bool:
	while not wb._save_block_reason().is_empty(): await process_frame
	wb._name.text = id
	if not wb.save_setup(): return bad("save: "+str(wb.message))
	var record := Document.read_named(id)
	if record.has("error"): return bad("reopen: "+record.error)
	var extent := Setup.extent_of(record.setup)
	var cells := planes.image("play").get_data()
	var doc: Dictionary = record.document
	var row := {"format":"cybersand-exemplar-map","version":2,"id":id,"title":title,"about":about,"extent":[extent.x,extent.y],"looks":CyberMaterialFinish.VERSION,"view":view,
		"play":{"bytes":cells.size(),"sha256":preload("res://scripts/workbench_material_baseline.gd").GeneratedMaps.digest(cells)},"actors":[],"route":[],"fog":doc.presentation.fog_strength,"parallax":doc.presentation.parallax_strength,
		"planes":{},"depths":{},"atmosphere":doc.atmosphere.effects,"lighting":lighting,"rides":[],"lights":doc.presentation.get("lights",[])}
	for key: String in ["air","backdrops"]: if doc.presentation.has(key): row[key] = doc.presentation[key]
	for plane: Dictionary in doc.planes:
		if plane.id == "play": continue
		# The same picture from fewer rectangles: what was drawn over is no longer listed.
		var flat: Array = Capture.Foundry.pack(Planes.values(planes.image(plane.id).get_data()),extent)
		row.planes[plane.id] = plane.rectangles if plane.rectangles.size() < flat.size() else flat
		row.depths[plane.id] = plane.depth
	for key: String in ["structures","assemblies","equipment"]: if record.setup.has(key): row[key] = record.setup[key]
	if not record.setup.actors.is_empty(): row["cast"] = {"actors":record.setup.actors,"next_id":record.setup.next_id,"selected":record.setup.selected}
	if doc.presentation.has("surfaces"): row["surfaces"] = doc.presentation.surfaces
	var base := ProjectSettings.globalize_path("res://data/exemplar_maps").path_join(id)
	var file := FileAccess.open(base+".play",FileAccess.WRITE)
	file.store_buffer(cells.compress(FileAccess.COMPRESSION_DEFLATE))
	file.close()
	var text := JSON.stringify(row)
	file = FileAccess.open(base+".json",FileAccess.WRITE)
	file.store_string(text+"\n")
	file.close()
	print("KIT map %s: %d pieces, %d lamps, %d ties, %d rear boxes, %d kB" % [id,placed,row.lights.size(),row.get("structures",{"joins":[]}).joins.size(),row.planes.values().map(func(r: Array) -> int: return r.size()).reduce(func(a: int, b: int) -> int: return a+b,0),text.length()/1024])
	return true


## A host with nothing but what is behind it.
func blank(extent: Vector2i, play: Array, background: Array, fog: float, parallax: float) -> Dictionary:
	var setup: Dictionary = Setup.fresh(wb._liquids.bridge.default_liquid_policy(),extent)
	setup.edits = play
	var doc := Document.default_document(extent)
	doc.presentation.merge({"enabled":true,"fog_strength":fog,"parallax_strength":parallax},true)
	for plane: Dictionary in doc.planes:
		if plane.id == "scripted": plane.depth = 0.0
		if plane.id == "effects": plane.depth = 0.05
		if plane.id == "background": plane.rectangles = background
	return {"setup":setup,"document":Document.canonical(doc)}


## Rectangles of another map's layer, mirrored and cut to an extent.
static func backdrop(record: Dictionary, extent: Vector2i, from: Vector2i, mirror: bool) -> Array:
	var out := []
	var width := Setup.extent_of(record.setup).x
	for row: Array in Document.plane(record.document,"background").rectangles:
		var box := Rect2i(width-int(row[0])-int(row[2]) if mirror else int(row[0]),int(row[1]),int(row[2]),int(row[3]))
		box.position -= from
		box = box.intersection(Rect2i(Vector2i.ZERO,extent))
		if box.has_area(): out.append([box.position.x,box.position.y,box.size.x,box.size.y,int(row[4])])
	return out


func end() -> void:
	print("KIT done, %d failed" % failed)
	quit(1 if failed else 0)
