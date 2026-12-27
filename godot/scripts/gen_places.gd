extends RefCounted

## GEN Places in the Workbench. A recipe names a seed, a stretch of its endless strip and the character of what stands there;
## the native planner answers with four ordinary layers. What is installed is an authored start like any other: cells, not a
## formula. Opening a saved one never generates again, so nothing painted by hand can be drawn over.
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const SCHEMA := 5
const HEIGHT := 1024
const WIDTHS := [1024,2048,4096]
const FAMILIES := [["waterworks","Waterworks","A dam, basins that step down the bank, a pump hall and the river they lead to"],
	["hillside","Hillside works","Buildings on benches, each backed by the wall that holds up the next"],
	["buried","Buried district","A braced box under a street, and halls in the rock below"],
	["wild","Open country","A gorge with a viaduct, a quarry or an abandoned mine"]]
const ERAS := [["masonry","Masonry","Brick, dressed stone, slate, arched windows"],["civic","Civic","Pale walls, green copper, bronze"],["concrete","Concrete","Board-marked concrete, red steel, zinc"]]
const SLIDERS := [["relief","Relief",0.5,1.5,1.0,"Height between the high and the low ground"],["scale","District length",0.75,1.5,1.0,"Longer districts hold bigger works and fewer of them"],
	["cladding","Facades",0.0,1.0,0.5,"How much of each building keeps its outer wall. Behind it the rooms are always drawn"],
	["wear","Wear",0.0,1.0,0.5,"Stains, moss, bare plaster and broken panes"]]
# Name, what it shows, seed, first column, and what differs from the default recipe.
const EXAMPLES := [
	["dam-and-street","Dam, basins and a buried street","Water steps down to the river that the next district is dug beside.",77,0,{}],
	["ore-hill","Ore hill","Headframe, benches and belt galleries, running down to a braced street.",204,0,{}],
	["three-eras","Three eras on one slope","Hillside works only: ridge and valley, each side built by another generation.",11,0,{"families":{"hillside":1.0}}],
	["water-country","Water country","Waterworks only: a dam, pumped water towers and an aqueduct.",7,0,{"families":{"waterworks":1.0}}],
	["under-the-town","Under the town","Buried districts only, mostly open to view.",5,0,{"families":{"buried":1.0},"cladding":0.35}],
	["worked-country","Worked country","Gorge, quarry and mine, with little built.",42,0,{"families":{"wild":1.0,"hillside":0.3}}],
]
const VIEW := {"parallax":0.75,"fog":0.25,"scripted":0.0,"effects":0.2,"background":0.8}

static func available() -> bool:
	if not ClassDB.class_exists(&"CyberWorldGenerator"): return false
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	return generator != null and generator.has_method(&"generate_places")

static func recipe(seed_value: int, x: int = 0, width: int = 4096, changes: Dictionary = {}) -> Dictionary:
	var places := {"x":x,"width":width,"families":{"waterworks":1.0,"hillside":1.0,"buried":1.0,"wild":0.45},
		"eras":{"masonry":1.0,"civic":1.0,"concrete":1.0},"relief":1.0,"scale":1.0,"wear":0.5,"cladding":0.5,"water":1.0}
	places.merge(changes.duplicate(true),true)
	return {"schema":SCHEMA,"seed":seed_value,"candidate":"places","places":places}

static func example(id: String) -> Dictionary:
	for row: Array in EXAMPLES: if row[0] == id: return recipe(row[3],row[4],4096,row[5])
	return {}

## Shape only: the native planner is the authority on every range. Used for a start's own `gen_places` record too.
static func problem(value: Variant, extent := Vector2i.ZERO) -> String:
	if not value is Dictionary or JSON.stringify(value).length() > 65536: return "A site plan recipe must be a dictionary of at most 64 KiB."
	if not Setup._integer(value.get("schema"),SCHEMA,SCHEMA) or value.get("candidate") != "places": return "This is not a GEN Places recipe (schema 5, candidate places)."
	if not Setup._integer(value.get("seed"),0,9007199254740991): return "The seed must be a whole number from 0."
	var places: Variant = value.get("places")
	if not places is Dictionary or not Setup._integer(places.get("x"),-1000000,1000000) or not Setup._integer(places.get("width"),512,8192) or int(places.width)%64 != 0:
		return "The stretch must start at a whole cell and be 512–8192 cells wide, in multiples of 64."
	if extent != Vector2i.ZERO and Vector2i(int(places.width),HEIGHT) != extent: return "The site plan and the canvas differ in size."
	return ""

static func canonical(value: Dictionary) -> Dictionary:
	var result := value.duplicate(true)
	for key: String in ["schema","seed"]: result[key] = int(result[key])
	for key: String in ["x","width"]: result.places[key] = int(result.places[key])
	return result

## Two stretches belong to one land when everything but their position agrees.
static func label(value: Dictionary) -> String:
	var land := canonical(value)
	var x: int = land.places.x
	land.places.erase("x")
	var plain := recipe(int(land.seed),0,int(land.places.width))
	plain.places.erase("x")
	var mark := "" if JSON.stringify(land,"",true) == JSON.stringify(plain,"",true) else "-"+JSON.stringify(land,"",true).sha256_text().left(5)
	return "places-%d%s%s" % [int(land.seed),mark,"" if x == 0 else ("-e%d" % x if x > 0 else "-w%d" % -x)]

## Runs on any thread: it owns its generator and returns plain values.
static func generate(value: Dictionary) -> Dictionary:
	var error := problem(value)
	if not error.is_empty(): return {"error":error}
	if not available(): return {"error":"GEN Places needs the current native library."}
	var started := Time.get_ticks_usec()
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	var ready: Dictionary = generator.configure(canonical(value))
	if not ready.get("ok",false): return {"error":str(ready.get("error","GEN refused the recipe."))}
	var result: Dictionary = generator.generate_places()
	if not result.get("ok",false): return {"error":str(result.get("error","GEN refused the recipe."))}
	result["recipe"] = canonical(value)
	result["usec"] = Time.get_ticks_usec()-started
	return result

static func start(result: Dictionary, policy: PackedInt32Array) -> Dictionary:
	var size: Vector2i = result.extent
	var setup: Dictionary = Setup.fresh(policy,size)
	Setup.stamp_looks(setup,true)
	setup[Setup.GEN_PLACES] = result.recipe.duplicate(true)
	var document: Dictionary = Document.default_document(size)
	document.presentation.enabled = true
	document.presentation.parallax_strength = VIEW.parallax
	document.presentation.fog_strength = VIEW.fog
	for id: String in ["scripted","effects","background"]:
		var plane: Dictionary = Document.plane(document,id)
		plane.depth = VIEW[id]
		var flat: PackedInt32Array = result[id]
		var rows: Array = []
		rows.resize(flat.size()/5)
		for i: int in rows.size(): rows[i] = [flat[i*5],flat[i*5+1],flat[i*5+2],flat[i*5+3],flat[i*5+4]]
		plane.rectangles = rows
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(result.play)
	return {"layered":true,"setup":Setup.canonical_start(setup),"generated":{},"document":Document.canonical(document),
		"baseline":{"schema":1,"extent":size,"cells":result.play,"sha256":hash.finish().hex_encode()}}

static func install(wb: Control, result: Dictionary) -> bool:
	if result.has("error"): return wb.refuse(str(result.error))
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy() if wb.applied.is_empty() else wb.session_policy()
	var fresh: bool = wb.applied.is_empty()
	if not wb.ensure_strata().load_document(start(result,policy)): return wb.refuse("Places refused: "+str(wb.message))
	_present.call_deferred(wb,result,wb._pending_request_serial,fresh)
	return true

static func _present(wb: Control, result: Dictionary, serial: int, _fresh: bool) -> void:
	wb.presenting = true
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial: await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return
	wb.presenting = false
	if wb.host._microscenario_request_serial != serial: return
	_seen = {"recipe":result.recipe.duplicate(true),"rows":views(result.districts,result.x,result.extent),"at":-1}
	wb._name.text = label(result.recipe)
	wb._set_view(Vector2(0,40),Vector2i(mini(1280,result.extent.x),720))
	wb.message = "%s · %s. Every layer is ordinary terrain: paint, move, save." % [wb._name.text,summary(result)]

## The same framing on every map, so seeds can be compared: the whole stretch, then each district wide and close.
## The close one looks at what the district is about: its water, its crest or its shaft.
static func views(districts: Array, x: int, extent: Vector2i) -> Array:
	var rows: Array = [["Whole stretch",Rect2i(Vector2i.ZERO,extent)]]
	var frame := func(at: Vector2i, size: Vector2i) -> Rect2i:
		size = size.min(extent)
		return Rect2i((at-size/2).clamp(Vector2i.ZERO,extent-size),size)
	var names := {}
	for row: Array in FAMILIES: names[row[0]] = row[1]
	for d: Dictionary in districts:
		var middle := (int(d.x0)+int(d.x1))/2-x
		if middle < 0 or middle >= extent.x: continue
		var ground := (int(d.y0)+int(d.y1))/2
		rows.append([names[d.family]+" · wide",frame.call(Vector2i(middle,ground+60),Vector2i(1280,720))])
		var at := Vector2i(middle,ground)
		for a: Dictionary in d.anchors:
			if a.kind in ["water","crest","shaft"] and a.x-x >= 0 and a.x-x < extent.x: at = Vector2i(a.x-x,a.y); break
		rows.append([names[d.family]+" · close",frame.call(at,Vector2i(512,288))])
	return rows

static var _seen := {}       # districts of the recipe last asked for, and which view is up

static func next_view(wb: Control) -> bool:
	if not wb.applied.has(Setup.GEN_PLACES): return wb.refuse("Open a GEN Places map first.")
	var value: Dictionary = wb.applied[Setup.GEN_PLACES]
	if _seen.get("recipe") != value:
		var made := generate(value)
		if made.has("error"): return wb.refuse(str(made.error))
		_seen = {"recipe":value.duplicate(true),"rows":views(made.districts,made.x,made.extent),"at":-1}
	_seen.at = (int(_seen.at)+1)%_seen.rows.size()
	var row: Array = _seen.rows[_seen.at]
	wb._set_view(Vector2(row[1].position),row[1].size)
	wb.message = "View %d of %d · %s" % [_seen.at+1,_seen.rows.size(),row[0]]
	return true

static func summary(result: Dictionary) -> String:
	var names := {}
	for row: Array in FAMILIES + ERAS: names[row[0]] = row[1]
	var parts: Array[String] = []
	for d: Dictionary in result.districts:
		if mini(d.x1,result.x+result.extent.x)-maxi(d.x0,result.x) > 200: parts.append("%s, %s" % [names[d.family],str(names[d.era]).to_lower()])
	return " · ".join(parts)

## The recipe a launcher named with --places=SEED or --places=EXAMPLE, once.
static func asked(tree: SceneTree) -> Dictionary:
	if tree.has_meta(&"cybersand_places_opened"): return {}
	tree.set_meta(&"cybersand_places_opened",true)
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--places="): continue
		var named := argument.trim_prefix("--places=")
		return recipe(int(named)) if named.is_valid_int() and int(named) >= 0 else example(named)
	return {}

static func open_asked(wb: Control, value: Dictionary) -> void:
	install(wb,generate(value))
