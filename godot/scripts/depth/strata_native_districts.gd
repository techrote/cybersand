extends RefCounted

## Finite hierarchical composition of the existing schema-4 GEN-007 samplers.
## Each macro district is a detached native recipe, never another live World.
## Original eleven worldgen recipes remain untouched. Native hierarchy is an
## explicit capability choice; ordinary GEN-007 module pairs remain the default.
const Base = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const Recipes = preload("res://scripts/depth/strata_showcase_scenes.gd")
const Project = preload("res://scripts/architectural_generator_project.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Profiles = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const Palette = preload("res://scripts/material_appearance_lut.gd")
const Store = preload("res://scripts/workbench_generated_map.gd")
const GENERATOR := "godot/scripts/depth/strata_native_districts.gd"
const MAX_NATIVE_CELLS := 1048576
const MAX_REGIONS := 6
const MAX_RECTANGLES := 32768
const MAX_CHUNKS := 64
const PLANES := ["play", "scripted", "effects", "background"]
const PALETTES := ["family", "steel", "stone", "basalt"]
const EXTENTS := [[1536,1024], [2048,1536], [2048,2048]]
# Three complementary, admitted native style pairs per family. Native style
# project compiler retains all native validation and immutable module versions.
const FAMILIES := [
	["industrial-canyon-metropolis", "Industrial Canyon Metropolis", 42001,
		"Terraced valley infrastructure, interlocked towers, suspended workshops and native transfer halls.",
		[["interlock-brutalism","metabolist-spine"],["megatruss-station","space-frame"],["suspended-arcology","seeded-typology-megablock"]]],
	["subterranean-megastructure", "Deep Subterranean Megastructure", 42002,
		"Basalt roof and quarry strata, stacked native service networks, vaults and cavern galleries.",
		[["basalt-archive","rib-vault"],["industrial-service","cathedral-megaframe"],["metabolist-spine","interlock-brutalism"]]],
	["mountainside-transit-arcology", "Mountainside Transit Arcology", 42003,
		"Native terraced dwellings, train viaducts, elevated station and connected physical high route.",
		[["skyline-terraces","cascade-terrace"],["megatruss-station","interlaced-viaduct"],["suspended-arcology","metabolist-spine"]]],
	["flooded-industrial-underworks", "Flooded Industrial Underworks", 42004,
		"Retained Play Water cells beneath a connected maintenance deck and layered native industrial halls.",
		[["industrial-service","portal-frame"],["interlock-brutalism","seeded-typology-megablock"],["cable-gallery","megatruss-station"]]],
	["terraced-coastal-settlement", "Terraced Coastal Settlement", 42005,
		"Stepped civic districts, a stone-lined tidal basin and monumental native rear terraces.",
		[["skyline-terraces","colonnade"],["civic-atrium","stepped-aqueduct"],["cascade-terrace","basilica"]]],
	["suspension-bridge-complex", "Vast Suspension Bridge Complex", 42006,
		"Long physical causeway, native suspension and viaduct districts, massive piers and distant gorge.",
		[["suspension-pylon","cable-gallery"],["interlaced-viaduct","bowstring-truss"],["suspended-arcology","harp-bridge"]]]
]

static func ids() -> Array[String]:
	var result: Array[String] = []
	for spec: Array in FAMILIES: result.append(str(spec[0]))
	return result

static func _spec(id: String) -> Array:
	for spec: Array in FAMILIES:
		if spec[0] == id: return spec
	return []

static func defaults(id: String) -> Dictionary:
	var spec := _spec(id)
	if spec.is_empty(): return {}
	return {"seed":spec[2], "extent":1, "density":2, "spacing":1,
		"variation":true, "palette":"family", "depth_detail":true, "native_sampler":false}

static func metadata(id: String) -> Dictionary:
	var spec := _spec(id)
	if spec.is_empty(): return {"error":"Unknown native district composition."}
	return {"id":id,"title":spec[1],"description":spec[3],"seed":spec[2],
		"extent":EXTENTS[1].duplicate(),"native_district":true}

static func _integer(value: Variant, lo: int, hi: int) -> bool:
	return Setup._integer(value,lo,hi)

static func validate_options(options: Variant) -> String:
	if not options is Dictionary or not options.has_all(["seed","extent","density","spacing","variation","palette","depth_detail"]) or options.size() not in [7,8] or (options.size()==8 and not options.has("native_sampler")):
		return "District controls require seven base fields and optional explicit native sampler."
	if not options.get("native_sampler",false) is bool: return "Native sampler selection must be boolean."
	if not _integer(options.seed,0,2147483647): return "Seed must be an exact integer from 0 to 2147483647."
	if not _integer(options.extent,0,2): return "Only 1536 × 1024, 2048 × 1536 and 2048 × 2048 are admitted. Larger layered extents require a separate memory/ownership contract."
	if not _integer(options.density,1,3) or not _integer(options.spacing,0,2):
		return "Density must be 1–3 and structural spacing 0–2."
	if not options.variation is bool or not options.depth_detail is bool or options.palette not in PALETTES:
		return "Invalid variation, layer-detail or structural palette control."
	return ""

static func _normal(options: Dictionary) -> Dictionary:
	var result := options.duplicate(true)
	result.native_sampler = options.get("native_sampler",false)
	for key: String in ["seed","extent","density","spacing"]: result[key] = int(result[key])
	return result

static func _region(slot: int, plane: String, x: int, y: int, side: int, styles: Array, seed: int) -> Dictionary:
	return {"slot":slot,"plane":plane,"origin":[x,y],"side":side,
		"styles":styles.duplicate(),"seed":seed}

# No native work until the whole finite placement plan passes. Spacing is a
# sampler control, not a resampling factor. Regions on the same plane never overlap.
static func plan(id: String, raw_options: Dictionary) -> Dictionary:
	var spec := _spec(id)
	if spec.is_empty(): return {"error":"Unknown native district composition."}
	var reason := validate_options(raw_options)
	if not reason.is_empty(): return {"error":reason}
	var options := _normal(raw_options)
	var extent: Array = EXTENTS[options.extent].duplicate()
	var w: int = extent[0]
	var h: int = extent[1]
	var ground := h-160
	var side := 256 if options.extent == 0 else 512
	var left := 192
	var right := w-side-192
	var center := (w-side)/2
	var xs: Array[int] = [left,center,right]
	var slots: Array[int] = [0,2]
	if options.density != 1: slots.insert(1,1)
	var regions: Array = []
	for slot: int in slots:
		var pair: Array = spec[4][slot]
		var plane := "scripted"
		# Deliberate one-region native Play architecture in the two inhabited
		# families, with its own foundation and no decorative collision inference.
		if slot == 2 and id in ["industrial-canyon-metropolis","terraced-coastal-settlement"]:
			plane = "play"
		var jitter := Base._lane(options.seed,slot,82,33)-16 if options.variation else 0
		var yy := ground-side-96+jitter
		regions.append(_region(slot,plane,xs[slot],yy,side,pair,
			Base._lane(options.seed,slot,83,2147483647)))
	if options.density == 3 or (options.native_sampler and options.density == 2):
		# Native hierarchy adds complementary upper structures within the spare
		# preparation budget. The legacy module-pair placement stays unchanged.
		var upper_slots: Array[int] = [0,2]
		if options.density == 3: upper_slots.insert(1,1)
		for slot: int in upper_slots:
			var yy := ground-side-96-256-32
			if yy < 24: continue
			var pair: Array = spec[4][(slot+1)%3]
			regions.append(_region(slot+3,"scripted",xs[slot]+(side-256)/2,yy,256,pair,
				Base._lane(options.seed,slot+3,84,2147483647)))
	var total := 0
	var chunks := 0
	var prior: Array = []
	for region: Dictionary in regions:
		if options.native_sampler:
			var family_index := ids().find(id)
			region.native_family = [0,3,2,1,4,5][family_index]
			if int(region.slot) >= 3:
				region.native_family = [1,0,4,3,1,2][family_index]
		var box := Rect2i(region.origin[0],region.origin[1],region.side,region.side)
		if not Rect2i(1,1,w-2,h-2).encloses(box):
			return {"error":"Native district exceeds its protected canvas."}
		for other: Dictionary in prior:
			if other.plane == region.plane and box.intersects(other.box):
				return {"error":"Same-plane native macro districts overlap."}
		prior.append({"plane":region.plane,"box":box})
		total += region.side*region.side
		chunks += (region.side/128)*(region.side/128)
	if regions.is_empty() or regions.size() > MAX_REGIONS or total > MAX_NATIVE_CELLS or chunks > MAX_CHUNKS:
		return {"error":"Native district composition exceeds its finite region, chunk or cell budget."}
	return {"id":id,"options":options,"extent":extent,"ground":ground,
		"regions":regions,"native_cells":total,"native_chunks":chunks}

static func native_sampler_available() -> bool:
	if not ClassDB.class_exists(&"CyberWorldGenerator"): return false
	var generator: Variant = ClassDB.instantiate(&"CyberWorldGenerator")
	var catalogue: Dictionary = generator.get_catalogue()
	for module: Dictionary in catalogue.get("modules",[]):
		if module.get("id")=="strata_district" and module.get("version")==1 and module.get("minimum_recipe_schema")==4: return true
	return false

# Family proportions are independent of the native v1 role sampler. Exact
# powers of two retain whole bays and at least two levels in 256-cell lots.
# Tall machinery, stacked habitation, broad stations, low service galleries,
# long terraces and suspension spans must not all share a square grid.
static func native_proportions(family: int, spacing: int, side: int = 512) -> Vector2i:
	if family < 0 or family > 5 or spacing < 0 or spacing > 2 or side not in [256,512]: return Vector2i.ZERO
	var widths := [1,1,2,1,2,2]
	var heights := [2,1,1,0,0,2]
	var sizes := [32,64,128]
	var shift := spacing-1
	var bay: int = sizes[clampi(widths[family]+shift,0,2)]
	var floor_height: int = sizes[clampi(heights[family]+shift,0,2)]
	# Arcology, transit and suspension have four-level transfer programmes.
	# Compact upper lots must retain their complete decks, trusses and pods.
	if family in [1,2,5]: floor_height = mini(floor_height,side/4)
	return Vector2i(bay,floor_height)

static func _compile_region(region: Dictionary, options: Dictionary) -> Dictionary:
	if options.get("native_sampler",false):
		if not native_sampler_available(): return {"error":"Native hierarchy is unavailable in this runtime. Install the source-matched evaluator or select legacy module pairs."}
		var side: int = region.side
		var family: int = region.native_family
		var proportions := native_proportions(family,int(options.spacing),side)
		var palette: String = options.palette
		if palette=="family": palette=["steel","stone","steel","basalt","stone","steel"][family]
		var colours: Array = {"steel":[62,66,121],"stone":[98,111,120],"basalt":[100,101,123]}[palette]
		var parameters := {"family":family,"bay_width":proportions.x,"floor_height":proportions.y,"wall":3,
			"density":options.density,"variation":1 if options.variation else 0,
			"wall_material":colours[0],"floor_material":colours[1],"window_material":colours[2]}
		return {"recipe":{"schema":4,"seed":region.seed,"chunk_size":128,"candidate":"strata",
			"architecture":{"version":1,"automatic_tunnels":false,"automatic_doors":false,"door_width":0},
			"parameters":{"surface_y":-100},"modules":[{"id":"native-hierarchy","module":"strata_district",
				"version":1,"bounds":[0,0,side,side],"parameters":parameters}]}}
	var project := Project.default_project()
	project.seed = int(region.seed)
	project.extent = [int(region.side),int(region.side)]
	project.zone_scale = 64
	var catalog: Dictionary = {}
	for preset: Dictionary in Project.builtin_presets(): catalog[preset.id] = preset
	var styles: Array = []
	for identity: String in region.styles:
		if not catalog.has(identity): return {"error":"Accepted native style is unavailable: "+identity}
		var preset: Dictionary = catalog[identity].duplicate(true)
		# Explicit bounded changes only, not silent clamping of rejected user
		# values. Vault divisibility is kept exactly; the existing compiler
		# rejects any native parameter combination that is not admissible.
		var g: Dictionary = preset.geometry
		if preset.module != "vault":
			var scale: int = [80,100,125][int(options.spacing)]
			g.room_size = clampi(int(g.room_size)*scale/100,40,192)
			g.floor_height = clampi(int(g.floor_height)*scale/100,48,192)
			# Advanced geometry can demand larger floors than generic forms.
			if preset.module == "megatruss_station":
				g.room_size = maxi(int(g.room_size),4*int(g.wall_thickness)+24)
				g.floor_height = maxi(int(g.floor_height),8*int(g.wall_thickness)+32)
			if preset.module == "metabolist_spine":
				g.room_size = maxi(int(g.room_size),6*int(g.wall_thickness)+24)
				g.floor_height = maxi(int(g.floor_height),6*int(g.wall_thickness)+28)
		if options.palette != "family":
			var colours: Array = {"steel":[62,66,121],"stone":[98,111,120],"basalt":[100,101,123]}[options.palette]
			preset.materials = {"wall":colours[0],"floor":colours[1],"window":colours[2]}
		styles.append({"enabled":true,"share":50.0,"preset":preset})
	project.styles = styles
	var compiled := Project.compile(project)
	if not compiled.get("ok",false):
		var reason := str(compiled.get("error",""))
		return {"error":reason if not reason.is_empty() else "Native project compilation refused."}
	# Project.compile includes error:"" on success. Normalize the boundary to
	# this compositor's disjoint recipe/error result contract.
	if not compiled.has("recipe"): return {"error":"GEN-007 compiler returned no recipe."}
	return {"recipe":compiled.recipe}

# Row runs with exact vertical coalescing. No raster resampling and no Empty
# overwrite of existing authored foundations. Per-region receipt retains the
# native material digest, recipe fingerprint and every chunk receipt.
static func _rectangles(cells: PackedByteArray, side: int, origin: Vector2i, budget: int) -> Dictionary:
	if cells.size() != side*side or budget <= 0: return {"error":"Invalid native region payload/budget."}
	var rows: Array = []
	var open: Dictionary = {}
	var material_ok: Dictionary = {}
	for y: int in side:
		var current: Dictionary = {}
		var x := 0
		while x < side:
			var mat: int = cells[y*side+x]
			var end := x+1
			while end < side and cells[y*side+end] == mat: end += 1
			if mat != 0:
				if not material_ok.has(mat): material_ok[mat] = Setup._stamp_material(mat)
				if not material_ok[mat]: return {"error":"Native region includes an unadmitted material."}
				var key := Vector3i(x,end-x,mat)
				if open.has(key):
					var idx: int = open[key]
					rows[idx][3] += 1
					current[key] = idx
				else:
					if rows.size() >= budget: return {"error":"Native rectangle allocation exhausted; no partial proposal installed."}
					current[key] = rows.size()
					rows.append([origin.x+x,origin.y+y,end-x,1,mat])
			x = end
		open = current
	if rows.is_empty(): return {"error":"Native district returned no visible material."}
	return {"rows":rows}

# Bounded row-major assembly; native chunk ordering and bytes are unchanged.
static func _stitch_chunks(chunks: Array[PackedByteArray], side: int) -> PackedByteArray:
	if side < 128 or side > 512 or side % 128 != 0: return PackedByteArray()
	var count := side / 128
	if chunks.size() != count * count: return PackedByteArray()
	for chunk: PackedByteArray in chunks:
		if chunk.size() != 16384: return PackedByteArray()
	var cells := PackedByteArray()
	for cy: int in count:
		for yy: int in 128:
			var offset := yy * 128
			for cx: int in count:
				cells.append_array(chunks[cy * count + cx].slice(offset,offset+128))
	return cells

static func _native_region(region: Dictionary, options: Dictionary, budget: int) -> Dictionary:
	var compiled := _compile_region(region,options)
	if compiled.has("error"): return compiled
	if not ClassDB.class_exists(&"CyberWorldGenerator"): return {"error":"Accepted native GEN-007 runtime is unavailable."}
	var generator: Variant = ClassDB.instantiate(&"CyberWorldGenerator")
	var began := Time.get_ticks_usec()
	var configured: Dictionary = generator.configure(compiled.recipe)
	if not configured.get("ok",false): return {"error":"GEN-007 configuration refused: "+str(configured.get("error",""))}
	var configure_us := Time.get_ticks_usec()-began
	var side: int = int(region.side)
	var count: int = side/128
	var chunks: Array[PackedByteArray] = []
	var chunk_receipts: Array = []
	var operations := 0
	var native_us := 0
	began = Time.get_ticks_usec()
	for cy: int in count:
		for cx: int in count:
			var call_start := Time.get_ticks_usec()
			var packet: Dictionary = generator.generate_chunk(Vector2i(cx,cy))
			native_us += Time.get_ticks_usec()-call_start
			if not packet.get("ok",false) or packet.get("state","") != "ready":
				return {"error":"GEN-007 chunk generation refused: "+str(packet.get("error",""))}
			var chunk: PackedByteArray = packet.get("cells",PackedByteArray())
			if chunk.size() != 16384 or str(packet.get("receipt_hash","")).is_empty():
				return {"error":"Incomplete native GEN-007 chunk or receipt."}
			chunk_receipts.append(str(packet.receipt_hash))
			operations += int(packet.get("operations",0))
			chunks.append(chunk)
	var copy_start := Time.get_ticks_usec()
	var cells := _stitch_chunks(chunks,side)
	var chunk_copy_us := Time.get_ticks_usec()-copy_start
	if cells.size() != side*side: return {"error":"Native chunk assembly refused incomplete rectangle."}
	var raster_us := Time.get_ticks_usec()-began
	began = Time.get_ticks_usec()
	var origin := Vector2i(int(region.origin[0]),int(region.origin[1]))
	var packed := _rectangles(cells,side,origin,budget)
	var coalesce_us := Time.get_ticks_usec()-began
	if packed.has("error"): return packed
	var manifest := {"slot":region.slot,"plane":region.plane,"origin":region.origin.duplicate(),
		"side":side,"styles":region.styles.duplicate(),"seed":region.seed,"recipe_hash":Store.recipe_hash(compiled.recipe),
		"sampler":"strata_district-v1" if options.get("native_sampler",false) else "accepted-gen007-pairs",
		"native_fingerprint":str(configured.get("fingerprint","")),"material_sha256":Store.digest(cells),
		"chunk_receipts":chunk_receipts,"operations":operations,
		"rectangles":packed.rows.size(),"ordered_rectangle_sha256":JSON.stringify(packed.rows).sha256_text()}
	if options.get("native_sampler",false):
		manifest.native_family = int(region.native_family)
		var proportions := native_proportions(int(region.native_family),int(options.spacing),side)
		manifest.bay_width = proportions.x
		manifest.floor_height = proportions.y
	return {"rows":packed.rows,"manifest":manifest,"timing":{"configure_us":configure_us,
		"native_execution_us":native_us,"chunk_copy_us":chunk_copy_us,"raster_and_copy_us":raster_us,"rectangle_planning_us":coalesce_us}}

static func _build_play(id: String, planned: Dictionary, layers: Dictionary) -> void:
	var o: Dictionary = planned.options
	var seed: int = o.seed
	var w: int = planned.extent[0]
	var h: int = planned.extent[1]
	var g: int = planned.ground
	var p: Array = layers.play
	var s: Array = layers.scripted
	var e: Array = layers.effects
	var b: Array = layers.background
	var rock := 13
	var face := 58
	var mountain := 260
	if id in ["subterranean-megastructure","flooded-industrial-underworks"]:
		rock = 100
		Base._roof(p,w,seed,48,70,100)
		Base._roof(b,w,seed+3,88,65,101)
	if id in ["mountainside-transit-arcology","suspension-bridge-complex"]:
		mountain = 440
	if id == "terraced-coastal-settlement":
		face = 98
		mountain = 220
	Base._terrain(p,w,h,g,seed,rock,101,24)
	Base._horizon(b,w,g-65,seed,mountain,130 if rock == 13 else 101,72)
	# Distinct physical construction, never inferred from rear geometry.
	match id:
		"industrial-canyon-metropolis":
			for x: int in range(200,w-160,200):
				var tier := g-120-Base._lane(seed,x,91,90)
				Base._deck(p,x,tier,156,58)
				Base._r(p,x+18,tier+14,22,g+22-tier-14,58)
			Base._deck(p,180,g-284,w-360,62)
		"subterranean-megastructure":
			for x: int in range(200,w-198-16,240):
				var tier := g-140-Base._lane(seed,x,92,96)
				Base._deck(p,x,tier,198,58)
				Base._r(p,x+80,tier+14,30,g+22-tier-14,100)
			Base._deck(p,196,g-360,w-392,62)
		"mountainside-transit-arcology":
			Base._deck(p,180,g-292,w-360,58)
			for x: int in range(220,w-180,288):
				Base._r(p,x,g-278,30,312,58)
				Base._arch(s,x-20,g-274,240,88,180,12,98)
			for x: int in range(220,w-210,184):
				Base._r(e,x,g-312,34,5,80)
		"flooded-industrial-underworks":
			Base._basin(p,280,g-218,w-560,222,3,58)
			Base._deck(p,196,g-256,w-392,62)
			for x: int in range(320,w-300,288): Base._r(p,x,g-242,24,250,58)
		"terraced-coastal-settlement":
			Base._basin(p,220,g-150,w/2-180,154,3,58)
			for tier: int in 4:
				var inset := 70*tier
				var x := w/2+inset
				var y := g-68-64*tier
				Base._r(p,x,y,w-x-32,20,98)
				Base._r(p,x+20,y+20,26,g+22-y-20,98)
				for detail: int in range(x+45,w-75,72): Base._r(e,detail,y-12,8,12,97)
		"suspension-bridge-complex":
			Base._deck(p,190,g-330,w-380,62)
			for x: int in [240,w/2,w-280]:
				Base._r(p,x,g-316,38,358,58)
				Base._r(p,x-12,g-452,62,122,62)
				Base._r(e,x+18,g-456,14,4,79)
			Base._basin(p,300,g-108,w-600,112,3,58)
	# Physical foundations for regions explicitly assigned to Play. Rear
	# districts use separate static sills, seams and linked service corridors.
	for region: Dictionary in planned.regions:
		var x: int = region.origin[0]
		var y: int = region.origin[1]
		var side: int = region.side
		var target: Array = layers[region.plane]
		Base._r(target,x,y+side,side,12,face)
		if region.plane == "play":
			Base._r(p,x+20,y+side+12,24,g+22-y-side-12,face)
			Base._r(p,x+side-44,y+side+12,24,g+22-y-side-12,face)
		else:
			Base._r(s,x+side/2-6,y+side+12,12,maxi(8,g-y-side-12),62)
		if o.depth_detail:
			for dx: int in range(20,side-20,64):
				Base._r(e,x+dx,y+side-12,14,3,77 if rock==100 else 79)
	# Complementary upper districts share a rear gallery. It is decorative
	# native geometry and never silently becomes Play collision.
	if o.native_sampler:
		var upper: Array = []
		for region: Dictionary in planned.regions:
			if int(region.slot) >= 3: upper.append(region)
		if upper.size() >= 2:
			var first: Dictionary = upper.front()
			var last: Dictionary = upper.back()
			var gallery_x: int = int(first.origin[0])
			var gallery_y: int = int(first.origin[1])+256+12
			var gallery_w: int = int(last.origin[0])+256-gallery_x
			Base._deck(s,gallery_x,gallery_y,gallery_w,face)
			var post_spacing := 64 if id in ["subterranean-megastructure","flooded-industrial-underworks"] else 128
			for x: int in range(gallery_x+24,gallery_x+gallery_w-24,post_spacing):
				Base._r(s,x,gallery_y-28,5,28,62)
				if o.depth_detail: Base._r(e,x,gallery_y-32,14,3,77)
			if id in ["mountainside-transit-arcology","terraced-coastal-settlement"]:
				for x: int in range(gallery_x+16,gallery_x+gallery_w-144,160):
					Base._arch(s,x,gallery_y-64,128,48,92,4,face)
			elif id == "suspension-bridge-complex":
				Base._r(s,gallery_x,gallery_y-56,gallery_w,4,62)
				for x: int in range(gallery_x+32,gallery_x+gallery_w-24,64):
					Base._r(s,x,gallery_y-52,3,52,62)
	if o.depth_detail:
		for x: int in range(48,w-120,160):
			var tall := 100+Base._lane(seed,x,95,180)
			Base._r(b,x,g-tall,90,tall,130)
			Base._windows(b,x,g-tall,90,tall,seed+x,72)
	# A common rear transfer datum, never collision on Play.
	Base._r(s,176,g-64,w-352,9,69)
	Base._r(s,176,g-50,w-352,4,68)
	for x: int in [32,w-64]:
		Base._r(e,x,g-180,20,238,130)
		Base._r(e,x-6,g-184,32,5,114)

static func generate(id: String, options: Dictionary) -> Dictionary:
	var began := Time.get_ticks_usec()
	var planned := plan(id,options)
	if planned.has("error"): return planned
	if planned.options.native_sampler and not native_sampler_available():
		return {"error":"Native hierarchy is unavailable in this runtime. Install the source-matched evaluator or select legacy module pairs."}
	var spec := _spec(id)
	var layers := {"play":[],"scripted":[],"effects":[],"background":[]}
	_build_play(id,planned,layers)
	var plan_us := Time.get_ticks_usec()-began
	var region_receipts: Array = []
	var region_times: Array = []
	for region: Dictionary in planned.regions:
		var rows: Array = layers[region.plane]
		var native := _native_region(region,planned.options,MAX_RECTANGLES-rows.size())
		if native.has("error"): return native
		rows.append_array(native.rows)
		region_receipts.append(native.manifest)
		region_times.append(native.timing)
	var w: int = planned.extent[0]
	var h: int = planned.extent[1]
	var ground: int = planned.ground
	var seed: int = planned.options.seed
	var raw := {"format":"cybersand-strata-showcase","version":1,"id":id,"title":spec[1],
		"description":spec[3],"extent":planned.extent.duplicate(),"spawn":[112,ground-105],
		"presentation":{"fog_strength":0.16,"parallax_strength":0.40},
		"play_rectangles":layers.play,"planes":{},
		"atmosphere":Base._atmosphere(seed,w,h,"drifting_haze","local_light_pools"),
		"route_probes":[],"detail_views":[{"id":"district-overview","center":[w/2,ground-360],"zoom":0.65},
			{"id":"play-staging","center":[112,ground-105],"zoom":1.25}],
		"provenance":{"kind":"original-native-material-construction","generator":GENERATOR,"generator_version":1,
			"seed":seed,"source_art":"none","geometry_semantics":"Hierarchical GEN-007 schema-4 native material chunks, exact coalesced rectangles and authored foundations.",
			"physical_claim":"Only explicit Play geometry is authoritative for collision; no traversal or engineering load rating.",
			"plane_roles":{"play":"Physical terrain and explicit native district placements","scripted":"Native static architecture and service networks",
				"effects":"Sparse nonphysical details","background":"Distant layered geological silhouettes"},
			"plane_geometry_sha256":{},"ordered_rectangles":{},"authored_write_cells":{}}}
	if planned.options.native_sampler:
		raw.provenance.geometry_semantics = "strata_district v1 schema-4 native hierarchy, whole-bay family proportions, exact material rectangles, authored foundations and complementary rear upper districts."
	var depths := [0.32,0.12,0.84]
	var opacities := [0.91,0.80,0.63]
	for i: int in range(1,4):
		var plane: String = PLANES[i]
		raw.planes[plane] = {"depth":depths[i-1],"opacity":opacities[i-1],"rectangles":layers[plane]}
	for plane: String in PLANES:
		var rows: Array = layers[plane]
		var writes := 0
		for row: Array in rows: writes += int(row[2])*int(row[3])
		raw.provenance.plane_geometry_sha256[plane] = JSON.stringify(rows).sha256_text()
		raw.provenance.ordered_rectangles[plane] = rows.size()
		raw.provenance.authored_write_cells[plane] = writes
	return {"raw":raw,"manifest":{"options":planned.options,"native_cells":planned.native_cells,
		"native_chunks":planned.native_chunks,"regions":region_receipts},
		"timing":{"recipe_us":Time.get_ticks_usec()-began,"composition_plan_us":plan_us,
			"regions":region_times}}

static func make(id: String, policy: PackedInt32Array, options: Dictionary) -> Dictionary:
	var generated := generate(id,options)
	if generated.has("error"): return generated
	var began := Time.get_ticks_usec()
	var result := Recipes.make_source(generated.raw,id,policy,ids(),GENERATOR,1)
	if not result.has("error"):
		result.composition = generated.manifest
		result.generation_metrics = generated.timing
		result.generation_metrics.validation_and_setup_us = Time.get_ticks_usec()-began
	return result

# Small, explicitly labelled material-ID schematic; not the actual compositor
# or a native texture packet. Never constructs or edits an authoritative World.
static func preview_image(record: Dictionary) -> Image:
	var extent := Vector2i(int(record.setup.extent[0]),int(record.setup.extent[1]))
	var width := 384
	var height := maxi(1,width*extent.y/extent.x)
	var image := Image.create_empty(width,height,false,Image.FORMAT_RGBA8)
	image.fill(Color("#111820"))
	for plane: String in ["background","scripted","effects","play"]:
		var rows: Array = record.setup.edits if plane=="play" else Document.plane(record.document,plane).rectangles
		for row: Array in rows:
			var mat: int = int(row[4])
			if mat <= 0 or mat >= Palette.BASE_RGBA8.size(): continue
			var rgba: int = int(Palette.BASE_RGBA8[mat])
			var colour := Color8((rgba>>24)&255,(rgba>>16)&255,(rgba>>8)&255,255)
			if plane=="background": colour = colour.lerp(Color("#111820"),0.60)
			elif plane=="scripted": colour = colour.lerp(Color("#111820"),0.24)
			var x0 := int(row[0])*width/extent.x
			var y0 := int(row[1])*height/extent.y
			var x1 := ceili(float(int(row[0])+int(row[2]))*width/extent.x)
			var y1 := ceili(float(int(row[1])+int(row[3]))*height/extent.y)
			image.fill_rect(Rect2i(x0,y0,maxi(1,x1-x0),maxi(1,y1-y0)),colour)
	return image
