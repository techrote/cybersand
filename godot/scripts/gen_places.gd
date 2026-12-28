extends RefCounted

## GEN Places in the Workbench. A recipe names a seed, a stretch of its endless strip and the character of what stands there;
## the native planner answers with four ordinary layers. What is installed is an authored start like any other: cells, not a
## formula. Opening a saved one never generates again, so nothing painted by hand can be drawn over.
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const SCHEMA := 5
## The planner of this build. A recipe is stamped with it when it is laid out, and only that planner continues it.
const PLANNER := 3
const HEIGHT := 1024
## Rows of sky a recipe may add above that, for what is built taller: `places.sky`, in steps of 64.
const SKY := 1024
const MOST_CELLS := 8388608
# Width of a canvas and its extra rows of sky.
const SIZES := [[1024,0],[2048,0],[4096,0],[2048,512],[4096,512],[2048,1024],[4096,1024]]
# Key, name, what it is, and the ways of building it: key, name.
# These are the shipped kinds of place. The native catalogue is the authority on them, on every module and setting, and on whatever
# a recipe adds under `catalogue`: see places_catalogue().
const FAMILIES := [["waterworks","Waterworks","Basins that step down a bank, a pump hall and the river they lead to",[["dam","Dam"],["aqueduct","Aqueduct"],["tower","Water tower"]]],
	["hillside","Hillside works","Frames, holds and rooms on benches, each backed by the wall that holds up the next, over the workings they were built for",[["sheds","Stepped frames"],["terraces","Lived-in terraces"],["mill","Great mill"],["old-mill","Old mill"],["garden-terraces","Garden terraces"]]],
	["buried","Buried district","Dug rather than stacked. Without a choice the ground decides how",[["box","Braced box"],["court","Sunken court"],["well","Round well"],["chambers","Rock chambers"]]],
	["power","Power station","A lake on a cliff, the fall below it, and a machine house that later plant was built on top of",[["pipes","Pipes down the face"],["mountain","Inside the mountain"],["two-stations","Old and new"],["cascade","Flood stair"],["old-hall","Turbine hall"]]],
	["crossing","Valley crossing","A bridge chosen by depth, width and period, and what stands on, under and beside it",[["arches","Arches"],["rib","Steel rib"],["cantilever","Cantilevers"],["stayed","Cable-stayed"]]],
	["harbour","Harbour","Deep water, the crane or platform that owns it, and a bulwark people moved into",[["dry-dock","Dry dock"],["pier","Offshore platform"],["slip","Breaking yard"],["old-port","Warehouses"]]],
	["colliery","Colliery","Sunk to whatever the rock holds: a seam followed to its fault, or a vein taken out from below",[["pit","Twin shafts"],["drift","Drift and silos"],["engine-house","Engine house"]]],
	["wild","Open country","A gorge with a fall, a quarry, or a crag with a ruin over caves",[["gorge","Gorge"],["quarry","Quarry"],["crag","Crag"]]]]
const ERAS := [["masonry","Masonry","Bearing walls, brick arches between iron joists, stepped footings, mended with ties"],["civic","Riveted","Riveted steel skeletons with plate, brick or concrete between them, deep beams"],["concrete","Concrete","Flat plates on flared columns, long bays, panels, bored piles"]]
const SLIDERS := [["skyline","Skyline",0.5,1.75,1.0,"How many storeys a building gets"],["cladding","Facades",0.0,1.0,0.5,"How much of each building keeps its outer wall. Behind it the rooms are always drawn"],
	["mixing","Mixed eras",0.0,1.0,0.5,"How much was added, raised or replaced by another period"],["wear","Wear",0.0,1.0,0.5,"Stains, moss, patches, ties and broken panes"],
	["rock","Rock",0.0,1.0,0.5,"0 deep soft ground, 1 hard rock near the surface. Decides foundations, chambers and what can be dug"],["depth","Dug below",0.0,1.0,0.5,"How much lies under the works, and how often districts are joined by a tunnel"],
	["relief","Relief",0.5,1.5,1.0,"Height between the high and the low ground"],["scale","District length",0.75,1.5,1.0,"Longer districts hold bigger works and fewer of them"]]
# Name, what it shows, seed, first column, and what differs from the default recipe. "districts" settles single districts by number.
const EXAMPLES := [
	["breaking-yard","Breaking yard","Harbours only: a platform out at sea, a dry dock under its crane, and a yard where hulls come apart.",8,0,{"families":{"harbour":1.0},"districts":{"0":{"family":"harbour","form":"pier","era":"civic"},"1":{"family":"harbour","form":"dry-dock","era":"masonry"},"2":{"family":"harbour","form":"slip","era":"concrete"}}}],
	["falling-water","Falling water","Two stations share a plateau. Each stands on an old machine house and carries later plant. Beside them a district in a well.",1,0,{"districts":{"0":{"family":"power","form":"cascade","era":"masonry"},"1":{"family":"power","form":"two-stations","era":"concrete"},"2":{"family":"buried","form":"well","era":"civic"}}}],
	["inside-the-mountain","Inside the mountain","Hard rock near the surface: chambers, a cavern power house and a cable-stayed bridge.",1,0,{"rock":1.0,"depth":1.0,"skyline":1.5,"districts":{"0":{"family":"buried","form":"chambers","era":"concrete"},"1":{"family":"power","form":"mountain","era":"civic"},"2":{"family":"crossing","form":"stayed","era":"concrete"}}}],
	["soft-ground","Soft ground","The same seed over deep soil: a gorge, a dry dock on piles and a court dug open to the sky.",1,0,{"rock":0.0,"mixing":1.0,"districts":{"0":{"family":"wild","form":"gorge"},"1":{"family":"harbour","form":"dry-dock","era":"masonry"},"2":{"family":"buried","form":"court","era":"concrete"}}}],
	["ore-hill","Ore hill","Hillside works only: a great mill, stepped frames and terraces people live in, over their own mine.",12,0,{"families":{"hillside":1.0},"districts":{"0":{"family":"hillside","form":"mill","era":"concrete"},"1":{"family":"hillside","form":"sheds","era":"civic"},"2":{"family":"hillside","form":"terraces","era":"masonry"}}}],
	["town-on-a-bridge","Town on a bridge","Valley crossings only: an inhabited viaduct, cantilevers and a steel rib.",9,0,{"families":{"crossing":1.0},"eras":{"masonry":1.0,"civic":1.0}}],
	["older-works","Older works","The earlier houses, kept as variants beside the new ones: warehouses, a turbine hall, garden terraces and an old mill.",12,0,{"districts":{"0":{"family":"harbour","form":"old-port","era":"civic"},"1":{"family":"power","form":"old-hall","era":"civic"},"2":{"family":"hillside","form":"garden-terraces","era":"civic"},"3":{"family":"hillside","form":"old-mill","era":"masonry"}}}],
	["dam-and-street","Waterworks, power and a pit","Four trades in a row: basins, a cliff station, a colliery and the sea.",77,0,{}],
]
# Recipes with a catalogue of their own, available by name and in the form.
const OWN_EXAMPLES := [
	["salt-coast","Salt coast","A kind of place that exists only in this recipe: its own landform settings, style, service, module and rules.",3,0,{"catalogue":CATALOGUE,"districts":{"0":{"family":"salt-coast","form":"main","era":"concrete"},"1":{"family":"harbour","form":"twin-arms","era":"civic"},"2":{"family":"salt-coast","form":"main","era":"masonry"}}}],
]
# An author's own document, as a recipe carries it.
const CATALOGUE := {"styles":{"tar":{"base":"concrete","wall":"oak-tarred","frame":"paint-banded","roof":"rusted-steel","trim":"steel-scored"}},"services":{"brine":{"body":"verdigris","thick":4}},"modules":{"stilt-street":{"what":"A street of rooms on a long frame","on":["water","ground"],"width":[260,420],"parts":[{"id":"legs","module":"jacket","on":"water","take":"fill","set":{"height":[96,120],"bay":76}},{"id":"floors","module":"cage","on":"pier","of":"legs","style":"tar","set":{"storeys":[2,3],"plant":0.2}},{"id":"homes","module":"lodging","on":"deck","take":"fill"}]}},"kinds":{"salt-coast":{"title":"Salt coast","landform":"quay","variants":{"main":{"shape":"open","ground":{"edge":0.36,"quay":[40,60],"deep":[60,80]},"rules":[{"id":"street","module":"stilt-street","on":"water","of":"sea","take":"one","align":"start","width":[320,420]},{"id":"pans","module":"tank","on":"ground","take":"pack","width":[70,110],"set":{"height":[60,90]},"needs":["brine"],"dense":0.9},{"id":"source","module":"vessel","on":"ground","of":"quayside","gives":["brine"],"set":{"kind":"boiler","height":[130,170]}},{"id":"way","module":"gangway","on":"ground","of":"quayside","to":"deck","to_of":"street"},{"id":"eaves","module":"pod","on":"face","take":"pack","dense":0.7,"style":"tar"}]}}},"harbour":{"variants":{"twin-arms":{"title":"Twin arms","extends":"harbour/slip","tune":{"arm":{"set":{"reach":[230,300],"height":[250,300]}}},"rules":[{"id":"second-arm","before":"bulwark","module":"tower-crane","on":"ground","of":"land","set":{"reach":[-220,-160],"height":[180,220]}}]}}}}}
const VIEW := {"parallax":0.75,"fog":0.25,"scripted":0.0,"effects":0.2,"background":0.8}

static func available() -> bool:
	if not ClassDB.class_exists(&"CyberWorldGenerator"): return false
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	return generator != null and generator.has_method(&"generate_places")

static func recipe(seed_value: int, x: int = 0, width: int = 4096, changes: Dictionary = {}) -> Dictionary:
	var places := {"x":x,"width":width,"families":{"waterworks":1.0,"hillside":1.0,"buried":1.0,"wild":0.4,"power":1.0,"crossing":0.8,"harbour":0.8,"colliery":0.8},
		"eras":{"masonry":1.0,"civic":1.0,"concrete":1.0},"relief":1.0,"scale":1.0,"wear":0.5,"cladding":0.5,"water":1.0,"skyline":1.0,"depth":0.5,"mixing":0.5,"rock":0.5}
	places.merge(changes.duplicate(true),true)
	return {"schema":SCHEMA,"seed":seed_value,"candidate":"places","places":places}

static func example(id: String) -> Dictionary:
	for row: Array in EXAMPLES+OWN_EXAMPLES: if row[0] == id: return recipe(row[3],row[4],4096,row[5])
	return {}

## Shape only: the native planner is the authority on every range. Used for a start's own `gen_places` record too.
static func problem(value: Variant, extent := Vector2i.ZERO) -> String:
	if not value is Dictionary or JSON.stringify(value).length() > 65536: return "A site plan recipe must be a dictionary of at most 64 KiB."
	if not Setup._integer(value.get("schema"),SCHEMA,SCHEMA) or value.get("candidate") != "places": return "This is not a GEN Places recipe (schema 5, candidate places)."
	if not Setup._integer(value.get("seed"),0,9007199254740991): return "The seed must be a whole number from 0."
	var places: Variant = value.get("places")
	if not places is Dictionary or not Setup._integer(places.get("x"),-1000000,1000000) or not Setup._integer(places.get("width"),512,8192) or int(places.width)%64 != 0:
		return "The stretch must start at a whole cell and be 512–8192 cells wide, in multiples of 64."
	if places.has("planner") and not Setup._integer(places.planner,1,1000000): return "The planner is a whole number."
	if places.has("districts") and not places.districts is Dictionary: return "Settled districts are a dictionary by district number."
	if not Setup._integer(places.get("sky",0),0,SKY) or int(places.get("sky",0))%64 != 0 or int(places.width)*(HEIGHT+int(places.get("sky",0))) > MOST_CELLS:
		return "The sky above is 0–1024 rows in steps of 64, and the whole map holds at most 8,388,608 cells."
	if extent != Vector2i.ZERO and Vector2i(int(places.width),HEIGHT+int(places.get("sky",0))) != extent: return "The site plan and the canvas differ in size."
	return ""

static func canonical(value: Dictionary) -> Dictionary:
	var result := value.duplicate(true)
	for key: String in ["schema","seed"]: result[key] = int(result[key])
	for key: String in ["x","width","planner","sky"]: if result.places.has(key): result.places[key] = int(result.places[key])
	return result

# Compare full recipe identity, not the short, planner-independent filename.
static func saved_recipe_matches(record: Dictionary, requested: Dictionary) -> bool:
	if not record.get("layered",false) or not problem(requested).is_empty(): return false
	var saved: Variant = record.setup.get(Setup.GEN_PLACES)
	if not problem(saved).is_empty() or not saved.places.has("planner"): return false
	var expected := requested.duplicate(true)
	expected.places["planner"] = int(expected.places.get("planner",PLANNER))
	return _recipe_identity(saved) == _recipe_identity(expected)

static func _recipe_identity(value: Dictionary) -> String:
	var normalized: Dictionary = JSON.parse_string(JSON.stringify(value,"",false,true))
	# Preserve declaration order for custom catalogues, exactly as the planner sees it.
	if normalized.places.has("catalogue"):
		normalized.places.catalogue = JSON.stringify(normalized.places.catalogue,"",false,true)
	return JSON.stringify(normalized,"",true,true)

## Recipes from before the planner chose by ground and period say nothing about them. Their maps open as saved; the land beside
## them would no longer meet them.
## A start saved before recipes were stamped says nothing about its planner: it came from version 2 or 1, or from an unstamped 3.
static func earlier(value: Dictionary) -> bool: return value.has("places") and int(value.places.get("planner",0)) != PLANNER

static func title(rows: Array, key: String) -> String:
	for row: Array in rows: if row[0] == key: return row[1]
	return key

# Preserve the familiar order of the shipped families, but take titles, variants and author additions from the native catalogue.
static func families(places: Dictionary) -> Array:
	var own: Variant = places.get("catalogue",{})
	if not own is Dictionary: return []
	var catalogue := places_catalogue(own)
	if not catalogue.get("ok",false): return [] # generation reports the native error without rewriting this document
	var order := {}
	for row: Array in FAMILIES: order[row[0]] = row[2]
	for key: String in catalogue.kinds:
		if not order.has(key): order[key] = key
	var rows := []
	for key: String in order:
		if not catalogue.kinds.has(key): continue
		var kind: Dictionary = catalogue.kinds[key]
		var variants := []
		for id: String in kind.variants: variants.append([id,kind.variants[id].title])
		rows.append([key,kind.title,kind.get("what",order[key]),variants])
	return rows

static func forms(family: String, rows: Array = FAMILIES) -> Array:
	for row: Array in rows: if row[0] == family: return row[3]
	return []

## Everything that can be built, with an author's own document in it: modules with their settings and sockets, landforms, kinds of
## place with their rules, styles and services. `ok` is false and `error` names the entry when the document is wrong.
static func places_catalogue(own: Dictionary = {}) -> Dictionary:
	if not available(): return {"ok":false,"error":"GEN Places needs the current native library."}
	return ClassDB.instantiate(&"CyberWorldGenerator").get_places_catalogue(own)

## Two stretches belong to one land when everything but their position agrees.
static func label(value: Dictionary) -> String:
	# JSON reloads numbers as floats. Use that same representation on the initial save, including inside catalogue rules.
	var land := canonical(JSON.parse_string(JSON.stringify(value,"",false,true)))
	var x: int = land.places.x
	for key: String in ["x","planner"]: land.places.erase(key)
	# Different widths must not point at the same saved start. The default keeps its historic short label.
	var plain := recipe(int(land.seed))
	# The native catalogue permits ordered declarations (a variant can extend an earlier one).
	if land.places.has("catalogue"): land.places.catalogue = JSON.stringify(land.places.catalogue,"",false,true)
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
	if int(result.get("planner",0)) != PLANNER: return {"error":"The native library plans places with version %s, this Workbench expects %d." % [result.get("planner","?"),PLANNER]}
	result["recipe"] = canonical(value)
	result.recipe.places["planner"] = PLANNER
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
	Document.FarBitmap.for_site(document,result.recipe)
	for id: String in ["scripted","effects","background"]:
		var plane: Dictionary = Document.plane(document,id)
		plane.depth = 0.0 if id == "effects" and result.recipe.places.has("edition") else VIEW[id]
		var flat: PackedInt32Array = result[id]
		var rows: Array = []
		rows.resize(flat.size()/5)
		for i: int in rows.size(): rows[i] = [flat[i*5],flat[i*5+1],flat[i*5+2],flat[i*5+3],flat[i*5+4]]
		plane.rectangles = rows
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(result.play)
	return {"layered":true,"setup":Setup.canonical_start(setup),"generated":{},"document":Document.canonical(document),
		"baseline":{"schema":Baseline.VERSION,"extent":size,"cells":result.play,"sha256":hash.finish().hex_encode()}}

static func install(wb: Control, result: Dictionary) -> bool:
	if result.has("error"): return wb.refuse(str(result.error))
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy() if wb.applied.is_empty() else wb.session_policy()
	# Going on along the strip from a map another planner laid out gives other land. Say so; never pass it off as the next stretch.
	var here: Variant = wb.applied.get(Setup.GEN_PLACES)
	if here is Dictionary and earlier(here) and int(here.seed) == int(result.recipe.seed):
		result = result.merged({"beside":"Planner %d laid this out; the map you came from is older and does not meet it." % PLANNER})
	var suggested: String = wb.unused_start_name(label(result.recipe))
	if not wb.ensure_strata().load_document(start(result,policy),true,"",suggested): return wb.refuse("Places refused: "+str(wb.message))
	_present.call_deferred(wb,result,wb._pending_request_serial,suggested)
	return true

static func _present(wb: Control, result: Dictionary, serial: int, suggested: String) -> void:
	wb.presenting = true
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial: await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return
	wb.presenting = false
	if wb.host._microscenario_request_serial != serial: return
	_seen = {"recipe":result.recipe.duplicate(true),"rows":views(result.districts,result.x,result.extent),"at":-1}
	wb._name.text = suggested
	wb._set_view(Vector2(0,40+int(result.get("sky",0))),Vector2i(mini(1280,result.extent.x),720))
	wb.message = "%s · %s. Every layer is ordinary terrain: paint, move, save.%s" % [wb._name.text,summary(result)," "+str(result.beside) if result.has("beside") else ""]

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
		rows.append([names.get(d.family,str(d.family).capitalize())+" · wide",frame.call(Vector2i(middle,ground+60),Vector2i(1280,720))])
		var at := Vector2i(middle,ground)
		for a: Dictionary in d.anchors:
			if a.kind in ["water","crest","shaft"] and a.x-x >= 0 and a.x-x < extent.x: at = Vector2i(a.x-x,a.y); break
		rows.append([names.get(d.family,str(d.family).capitalize())+" · close",frame.call(at,Vector2i(512,288))])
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

static func summary(result: Dictionary, rows: Array = []) -> String:
	if result.recipe.places.has("edition"): return str(result.recipe.places.edition).capitalize()+" · surveyed site"
	if rows.is_empty(): rows = families(result.recipe.places)
	var parts: Array[String] = []
	for d: Dictionary in result.districts:
		if mini(d.x1,result.x+result.extent.x)-maxi(d.x0,result.x) > 200: parts.append("%s: %s, %s" % [title(rows,d.family),title(forms(d.family,rows),d.form).to_lower(),title(ERAS,d.era).to_lower()])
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
