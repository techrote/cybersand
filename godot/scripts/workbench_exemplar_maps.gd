extends RefCounted

## Large authored maps, one for each way of moving. A map is an ordinary four-layer start: its Play
## cells, looks, actors and Course are all editable, and nothing here ticks, spawns or draws.
## See tools/exemplar_maps, tools/worlds, tools/salt_choir and tools/gen_places/flagships.py.
const Setup = preload("res://scripts/workbench_setup.gd")
const ActorCatalog = preload("res://scripts/workbench_actor_catalog.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const FOLDER := "res://data/exemplar_maps"
# These turn over as they travel, and a carried tool keeps pointing at the mouse: aimed at the floor it props them up and
# they stop dead. The maps hand them over with the existing "no tool" loadout. Pick another in Actor settings any time.
const ROLLERS := ["gyrocrate","gyrocube","monowheel"]
# Curated maps choose their own starting physics. Ordinary editable starts and
# Again still use the live Breakable choice. Never infer a mode from a title.
const Cableworks = preload("res://scripts/cableworks_map.gd")
const DISTRICTS := {
	"expedition":[preload("res://scripts/cableworks_expedition.gd"),"Cableworks · Expedition"],
	"cableworks":[preload("res://scripts/cableworks_yard.gd"),"Cableworks"],
	"flooded-foundry":[preload("res://scripts/cableworks_foundry.gd"),"Flooded Foundry"],
	"hanging-city":[preload("res://scripts/cableworks_city.gd"),"The Hanging City"],
}
const DEMOLITION := ["rainworks","lumen-hollow","light-bench","depth-lab","night-works","night-garden","pressure","industry","equipment-lab","deckwalker","glasshouse","cableworks","flooded-foundry","hanging-city","expedition","tidemill","lastlift","skyjack","stress1","stress2","stress3","stress4","stress5","acidfall","quenchbay","shutter","shelterlit",
	"arsenal","hydrofarm","smartlab","freight","chemworks","greenhouse","bunker","tower",
	"bunker-l","bunker-xl","tower-l","tower-xl","greenglass","growladder","instrumentwells","matterworks","livingmachine"]
const MAPS := [
	["rainworks","Rainworks · Pump Nine","A flooded pumping station on a wet night. Take the torch. Blast the amber pin at 706,372 with radius 5 and the lit room shows in the water."],
	["lumen-hollow","Lumen Hollow","A cave that lives: pools under crystals, caps the light comes through, and lamps that grew. Nothing here is out to get you."],
	["light-bench","Light Bench","Five lamps of different shape over the same bar and pillar, and forty surfaces between a warm and a cold lamp. L is the torch."],
	["night-works","Night Works","Almost nothing is lit, and what is not lit is black. Blast the amber pin at 434,370 with radius 5 and the corridor lamp reaches the hall."],
	["night-garden","Night Garden","The same building in flower: living light, a moon through the roof and coloured bounce. Same pin, same door."],
	["depth-lab","Depth Laboratory","Five bays of things that look alike and are not. The Lighting panel has the looks. Blast the orange hanger at 612,118 with radius 8."],
	["cableworks","Cableworks","Swing between the transfer gantries. Amber pins carry rust-red loads. P to play."],
	["flooded-foundry","Flooded Foundry","A ram above a wet cylinder. Drop a casting across the sluice or send a wave into the lower basin."],
	["hanging-city","The Hanging City","Glazed ateliers, freight trams and a signal box above the viaduct. Cut one strap or bring the whole chamber down."],
	["expedition","Cableworks · Expedition","All three districts in one world. Break the tram crossing, head back to the works and revisit the wreckage."],
	["livingmachine","Salt Choir · The Living Machine","Blast the orange hopper shoe at 1240,603 with radius 14. Alt+1–5 inspect switchyard, assay, pour, nursery and recovery. Cut the cyan link at 1440,858 first for the sump."],
	["matterworks","Matterworks · Domino Run","A dead smart-material factory with one machine still loaded. Blast the orange plate at 216,219 with radius 14 and follow it right. Cut the bright link at 416,474 first and the water goes down the sump instead."],
	["pressure","Pressure District · Transit lock","Intercept the ship’s salvage network, launch physical scouts and reopen transit."],
	["industry","Industry · Greenglass exchange","Live mills, reclaim belts, swing gear, suspended freight, wet service pits and a rising nursery."],
	["equipment-lab","Equipment Lab · maintenance deck","Edit the rack and test salvage, construction and machines in the western workshop."],
	["deckwalker","Deckwalker · Annex shift","A breakable service gallery, lift shaft and wet bypass. P to play · Deckwalker for start and tools."],
	["greenglass","Greenglass Annex · Containment Decks","Salt Choir. Blast the orange hanger at 1318,357 with radius 8 and one gallery falls with its lamp. The bay beside it stands on its own legs and stays lit."],
	["growladder","Grow Ladder · Terraces","Salt Choir. Blast the orange sluice at 266,274 with radius 8. The header runs down four planted trays, the pond rises, and the dark case under it wakes."],
	["instrumentwells","R&D Department · Instrument Wells","Salt Choir. Blast the orange rod at 1066,440 with radius 5. The shutter drops into its tray and a hard beam crosses the hung prototype."],
	["glasshouse","Glasshouse · Twin hoists","Open Lab to tune the catch floor. Cut the two amber ties above 01, or release the gantry above 02. A/D through the lower gallery."],
	["caldera","Caldera Works · Classic","Volcano lair · The reservoir above the crater feeds a shutter below the great girder. Quench the lava through the sluice."],
	["bunker","Last Shelter · Classic","Bunker and caves · The camp hangs by three straps beneath a cracked civil defence shell. A flooded gallery lies behind the eastern plug."],
	["tower","R&D Tower · Classic","Megacorp labs · A glass research stack sits on an older stone headquarters. The crown bridges the open waist above the labs."],
	["caldera-l","Caldera Works · L","Pump galleries above the melt floor. Put a Spark at 1279,833 and press P to discharge the header."],
	["caldera-xl","Caldera Works · XL","Lair and thermal district. Put a Spark at 1679,1113 and press P to flood the vent."],
	["bunker-l","Last Shelter · L","The wet ward hangs below the old shelter. Blast the three straps on row 666 with radius 8."],
	["bunker-xl","Last Shelter · XL","Three caverns. Blast the eastern header at 3285,1196 with radius 12 or sever the three ward straps on row 748."],
	["tower-l","R&D Tower · L","Meridian laboratories. Blast the orange hanger at 508,281 with radius 6 or the three saddles at row 598 with radius 18."],
	["tower-xl","R&D Tower · XL","Fab, optics and recovery towers. Blast the hanger at 1588,405 with radius 6 or the central saddles at row 606 with radius 18."],
	["foundry3","The Logic Foundry V2.56","V2.56 · P runs the mill. Follow the RAM, presses and wet return. Use Controls to edit with Oil."],
	["foundry2","The Logic Foundry II","Live Oil switches · P to start the order. A receipt selects the next press. Clear AUTO to stop after this delivery."],
	["foundry","The Logic Foundry","Reactions · Brine-powered byte arithmetic and a two-line factory. P to run, Restore start to reload."],
	["stockworks","Stockworks","Reactions · Press P to run the recovery lines. Restore resets the plant."],
	["kiln","Kiln Annex · thermal repair","Reactions · P to fire the bays. Restore and bridge the split in 02 with Kiln Shelf 303. Inspect the char and wet breaks below."],
	["district","Saltline · service district","D to the east pump, A to return. In Paint → GEN brush choose Deck 1, change its seed and compare the proposed span. The cyan sockets stay pinned."],
	["tidemill","Tide Mill · tidal foundry","Breakable, lighting on. Blast the drain under the water, then amber collars 1 and 2. Watch the sluice gallery fall into the wet mill. Again resets the dock."],
	["assay","Assay Hall · material comparisons","Reactions · Run the lower tests with supports intact. Enable Breakable for the upper panels and cut the amber pins at radius 14."],
	["lastlift","Last Lift · breakable bridge","A Scout and a raised crossing. Test with Breakable, blast the amber pin under the striped deck, then D to drive to the cyan dock. Try Gyrocrate or Wisp under Starting ride."],
	["skyjack","Skyjack · breakable hatch","Test with Breakable. Blast the left amber latch. Hold W + F to fly Wisp into the jam, then break the loose hatch above the cockpit with two blasts."],
	["stress1","The Last City 1 · ObjectShard stress test","2048 × 1024, four towers. Made to come down all at once: turn Breakable on and take the legs off everything."],
	["stress2","The Last City 2 · ObjectShard stress test","3072 × 1024, seven towers. Made to come down all at once: turn Breakable on and take the legs off everything."],
	["stress3","The Last City 3 · ObjectShard stress test","3072 × 1536, seven tall towers. Made to come down all at once: turn Breakable on and take the legs off everything."],
	["stress4","The Last City 4 · ObjectShard stress test","4096 × 1536, ten towers. Made to come down all at once: turn Breakable on and take the legs off everything."],
	["stress5","The Last City 5 · ObjectShard stress test","4096 × 2048, ten towers and the largest canvas there is. Made to come down all at once: turn Breakable on and take the legs off everything."],
	["acidfall","The Last City 5 · acid cascade","The two green rooftop domes hold 33,216 cells of Acid. Press P with Breakable on and watch it eat down through both towers."],
	["quenchbay","Caldera Works · quench bay","Two water tanks over the melt. Blast the orange plug at 1220,822 with radius 6 for a splash, or 1331,823 for a long pour. Then break the crust."],
	["shutter","Meridian XL · projector and shutter","A shutter hangs in a cyan beam. Blast its orange hanger at 1804,573 with radius 4. The warm lamp beyond it stays as it is."],
	["shelterlit","Last Shelter · night watch","The old shelter by its own lamps: daylight down the sinkhole, an emergency strip in the broken cells, water light on the cavern roof."],
	["arsenal","The Arsenal · breakable","A mountain with a weapons works inside it: foundry, assembly line, laboratory tower, a rail range on the ridge and three rockets in the rock. Best with Lighting on."],
	["hydrofarm","The Hydrofarm Bunkers · breakable","Four levels of glowing raceways under a dead hill, a lift shaft through the middle, and a reservoir behind one wall. Best with Lighting on."],
	["smartlab","The Smart-Material Lab · breakable","A white tower round a glass atrium with something hung in the middle of it. Test ranges, clean rooms and four sealed vaults. Best with Lighting on."],
	["freight","The Freight Terminal · breakable","A loaded ship, a quay crane, a yard, silos and a rope of ore buckets a mile long. Everything hangs from something. Best with Lighting on."],
	["chemworks","The Chemical Works · breakable","Spheres, columns, reactors and a laboratory, all full and all connected. Pick one bolt. Best with Lighting on."],
	["greenhouse","The Shattered Greenhouse · breakable","Climb the growing racks of a glass cathedral, cross to the nave that came down, and bring down the rest. Best with Lighting on."],
	["overhang","Overhang · four-machine relay","A city hung over a drowned turbine hall. Roll, sail, drive and fly it: light the circuit and a real pump drains the road. Best with Lighting on."],
	["tricks","Five Tricks · player rigs","Buggy, bike, runner, lander and barrel: one short signature trick each, handed over by the Course."],
	["updraft","Updraft · every flyer","Pads, hoops and open sky for the whole flying roster. Choose another craft under Ride."],
	["salvage","Salvage Yard · every ground machine","A flat road, then slopes, drops, sand and a jump. Choose another machine under Ride."],
	["kernel","Deep Kernel · Afterimage","Fall through seven biomes of a dead mine to the machine at the bottom. Best with Lighting on."],
	["gridlock","Gridlock Mine · Afterimage","Sixteen trapped rooms: market, haul road, hothouse, vault. Take the idol and run."],
	["viaduct","Warhead Viaduct · tanks","The road behind you is wired to blow, and so is the one below."],
	["reactor","Reactor Run · flyers","Down the coolant trench, round the core, out through the roof while it goes."],
	["blackout","Blackout · stunt wheels","Jump the rooftops and switch the city back on, one block at a time."],
	["blackwater","Blackwater Nine · boats","Run a flooded canal city by boat: open the dock, ride the lock surge, light the harbour."],
	["slagline","Slagline · tanks","Drive a dead motorway through a live foundry. Every gap is closed by a reaction you set off."],
	["stack","Stack Nine · flyers","Climb two kilometres of tower, storm drain and hive in a hover craft."],
	["nullgarden","Null Garden · Afterimage","Run, slide and bullet-jump through a flooded biology lab that comes apart behind you."],
]

## A variant is a stock map with some closed vessels filled, some rectangles stamped on it and lights and
## backdrops of its own, kept as those alone. The stock file is read and never written; the result is an
## ordinary editable start of its own name. See tools/exemplar_maps/variants.py.
static func _variant(row: Dictionary) -> Dictionary:
	var base := str(row.get("based_on",""))
	if not base.replace("-","_").is_valid_identifier() or int(row.get("version",0)) != 1 or not row.get("fills",[]) is Array or not row.get("stamps",[]) is Array: return {"error":"That map variant is missing or from another version."}
	var map := read(base)
	if map.has("error"): return map
	var extent := Vector2i(int(map.extent[0]),int(map.extent[1]))
	var cells: PackedByteArray = map.baseline.cells
	for stamp: Array in row.get("stamps",[]):
		if stamp.size() != 5 or not CyberMaterialFinish.valid_value(int(stamp[4])): return {"error":"That map variant has a damaged stamp."}
		var area := Rect2i(int(stamp[0]),int(stamp[1]),int(stamp[2]),int(stamp[3]))
		if not area.has_area() or not Rect2i(Vector2i.ZERO,extent).encloses(area): return {"error":"That map variant stamps outside the map."}
		var value := int(stamp[4])
		for y: int in range(area.position.y,area.end.y):
			for at: int in range((y*extent.x+area.position.x)*3,(y*extent.x+area.end.x)*3,3):
				cells[at] = value & 255
				cells[at+1] = (value >> 8) & 255
				cells[at+2] = (value >> 16) & 255
	for id: String in row.get("rear",{}):
		if not map.planes.has(id): return {"error":"That map variant names an unknown layer."}
		map.planes[id].append_array(row.rear[id])
	for fill: Dictionary in row.get("fills",[]):
		var material := int(fill.material)
		if not preload("res://scripts/art_batch_plan.gd").valid_material(material): return {"error":"That map variant names an unknown material."}
		var box := Rect2i(int(fill.bounds[0]),int(fill.bounds[1]),int(fill.bounds[2]),int(fill.bounds[3]))
		if not Rect2i(Vector2i.ZERO,extent).encloses(box): return {"error":"That map variant's fill is outside the map."}
		# The same four-way flood as the Fill tool, over empty cells. It must meet the vessel it was
		# recorded in: a leak or a redrawn vessel is refused, not poured over the map.
		var todo := PackedInt32Array([int(fill.at[1])*extent.x+int(fill.at[0])])
		if not box.has_point(Vector2i(int(fill.at[0]),int(fill.at[1]))): return {"error":"That map variant's fill starts outside its vessel."}
		var filled := 0
		while not todo.is_empty():
			var at := todo[-1]
			todo.resize(todo.size()-1)
			var byte := at*3
			if cells[byte] != 0 or cells[byte+1] != 0: continue
			if not box.has_point(Vector2i(at%extent.x,at/extent.x)): return {"error":"A vessel of that map variant no longer holds its fill."}
			cells[byte] = material & 255
			cells[byte+1] = material >> 8
			filled += 1
			for beside: int in [at-1,at+1,at-extent.x,at+extent.x]:
				if beside >= 0 and beside*3 < cells.size() and cells[beside*3] == 0 and cells[beside*3+1] == 0: todo.append(beside)
		if filled != int(fill.cells): return {"error":"A vessel of that map variant changed: %d cells, not the recorded %d." % [filled,int(fill.cells)]}
	map.baseline.cells = cells
	map.baseline.sha256 = preload("res://scripts/workbench_material_baseline.gd").GeneratedMaps.digest(cells)
	map.cells = cells
	for key: String in ["id","title","about","lights","backdrops","air","surfaces","lighting","view","keep_walls"]: if row.has(key): map[key] = row[key]
	return map


static func read(id: String) -> Dictionary:
	if id in ["night-works","night-garden"]: return preload("res://scripts/nocturne.gd").map(id == "night-garden")
	if id == "rainworks": return preload("res://scripts/showplaces.gd").rainworks()
	if id == "lumen-hollow": return preload("res://scripts/showplaces.gd").lumen_hollow()
	if id == "light-bench": return preload("res://scripts/light_bench.gd").map()
	if id == "depth-lab": return preload("res://scripts/depth_laboratory.gd").map()
	if id == "pressure":
		var district := preload("res://scripts/pressure_district.gd")
		var map := _variant(district.changes())
		if map.has("error"): return map
		district.dress(map)
		return map
	if id in ["industry","equipment-lab"]:
		var district := preload("res://scripts/industry_district.gd")
		var lab := id=="equipment-lab"
		var map := _variant(district.changes(lab))
		if map.has("error"): return map
		district.dress(map,lab)
		return map
	if id=="deckwalker":
		var map := _variant(preload("res://scripts/deckwalker_annex.gd").changes())
		if map.has("error"): return map
		preload("res://scripts/deckwalker_annex.gd").dress(map)
		return map
	if id in DISTRICTS:
		var yard: Script = DISTRICTS[id][0]
		var kit := Cableworks.new(yard.EXTENT)
		yard.build(kit)
		var row := kit.start(id, DISTRICTS[id][1], yard.SPAWN, "cw_pure")
		row.rides = []
		for key: String in ActorCatalog.Cableworks.NAMES:
			if key != row.actors[0].model: row.rides.append([key,ActorCatalog.Cableworks.NOTES[key]])
		row.rides.append(["swinger","Stock Swinger · Space casts, Shift or C releases."])
		return row
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(id+".json")))
	if row is Dictionary and row.get("format") == "cybersand-exemplar-map-variant": return _variant(row)
	if not row is Dictionary or row.get("format") != "cybersand-exemplar-map" or not Setup._integer(row.get("version"),1,2):
		return {"error":"That map file is missing or from another version."}
	if int(row.looks) > CyberMaterialFinish.VERSION: return {"error":"That map uses a newer material look catalogue."}
	# Map v1 stores ID8/finish8, v2 stores ID16/finish8. Check the declared
	# envelope before decompression and verify the original plane identity.
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	if row.has("structures"):
		var error := Setup.Structures.problem(row.structures,size,Setup._stamp_material)
		if not error.is_empty(): return {"error":error}
		Setup.Structures.canonical(row.structures)
	var version := int(row.version)
	var expected := size.x*size.y*(2 if version == 1 else 3)
	if not Setup.CanvasLimits.valid(size) or not Setup._integer(row.play.bytes,expected,expected):
		return {"error":"The map's Play size is invalid."}
	var cells := FileAccess.get_file_as_bytes(FOLDER.path_join(id+".play")).decompress(expected,FileAccess.COMPRESSION_DEFLATE)
	var plane := preload("res://scripts/workbench_material_baseline.gd").restore_plane(version,size,cells,row.play.sha256)
	if plane.has("error"): return {"error":"The map's Play cells are damaged."}
	if version == 1:
		for rects: Variant in row.planes.values():
			if not Setup.upgrade_stamps(rects): return {"error":"The map's decorative cells are damaged."}
		if not Setup.upgrade_regions(row.get("gen_regions",[])): return {"error":"The map's GEN region is damaged."}
	row["cells"] = plane.cells
	row["baseline"] = plane
	return row

# A map lists other machines that can make the trip. The chosen one stands where the first would have stood.
static func with_ride(row: Dictionary, model: String) -> Dictionary:
	if model.is_empty() or row.actors.is_empty() or model == str(row.actors[0].model): return row
	var first: Dictionary = row.actors[0]
	first.y = float(first.y)+ActorCatalog.bounds(str(first.model)).end.y-ActorCatalog.bounds(model).end.y
	first.model = model
	if ActorCatalog.PixelFlyers.has_model(model): first["assist"] = "attitude"
	else: first.erase("assist")
	return row

static func make(row: Dictionary, policy: PackedInt32Array) -> Dictionary:
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	var setup: Dictionary = Setup.fresh(policy,size)
	setup.brush = 2 if row.get("id","") in ["foundry","foundry2","foundry3"] else 4
	if row.get("id","")=="foundry3": setup.material = 16
	if row.has("structures"): setup.structures = row.structures.duplicate(true)
	if row.has("gen_regions"): setup.gen_regions = row.gen_regions.duplicate(true)
	if row.has("art_receipts"): setup.art_receipts = row.art_receipts.duplicate(true)
	if row.has("gen_places"): setup[Setup.GEN_PLACES] = preload("res://scripts/gen_places.gd").canonical(row.gen_places)      # which recipe it began as
	for a: Dictionary in row.actors:
		var actor: Dictionary = Setup.instance(str(a.model),setup.actors.size()+1,Vector2(a.x,a.y))
		hand_over(actor)
		if str(a.model) in ROLLERS: actor.control["usable_index"] = -1
		if a.has("angle"): actor["spawn_rotation_degrees"] = float(a.angle)
		if a.has("assist"): actor.pixelflyers.merge({"assistance":str(a.assist),"unlimited_energy":true,"impact_damage":false,"environment_damage":false},true) # a long climb, not a fuel or repair puzzle
		setup.actors.append(actor)
	if row.has("deckwalker"):
		setup.deckwalker = row.deckwalker.duplicate(true)
		var runner: Dictionary = setup.actors[0]
		runner.control = ActorCatalog.control_for(runner)
		runner.control.usable_index = Setup.Deckwalker.Kit.first_index(setup.deckwalker.kit)
		setup.start_pilot = runner.id
	setup.next_id = setup.actors.size()+1
	setup.selected = 1 if not setup.actors.is_empty() else 0
	Setup.stamp_looks(setup,true)
	if row.has("equipment"): setup[Setup.EQUIPMENT_KEY] = Setup.Equipment.canonical(row.equipment)
	if row.get("id","")=="pressure": preload("res://scripts/pressure_campaign.gd").build(setup)
	if not row.route.is_empty(): setup[Setup.ROUTE_EVENTS] = row.route.duplicate(true)
	var document: Dictionary = Document.default_document(size)
	document.presentation.enabled = true
	if row.has("keep_walls"): document.presentation.keep_walls = row.keep_walls.duplicate(true)
	document.presentation.parallax_strength = float(row.parallax)
	for key: String in ["lights","backdrops","air","surfaces"]: if row.has(key): document.presentation[key] = row[key].duplicate(true)
	document.presentation.fog_strength = float(row.fog)
	Document.FarBitmap.for_site(document,row.get("gen_places",{}))
	# Dressing sits exactly on the Play grid, so rails and ladders stay with their floors.
	for look: Array in [["scripted",0.0],["effects",0.08],["background",0.8]]:
		var plane: Dictionary = Document.plane(document,look[0])
		plane.depth = float(row.get("depths",{}).get(look[0],look[1]))
		plane.rectangles = row.planes[look[0]]
	if not row.atmosphere.is_empty():
		document.atmosphere.enabled = true
		document.atmosphere.effects = row.atmosphere
	return {"layered":true,"setup":Setup.canonical_start(setup),"generated":{},"document":Document.canonical(document),
		"baseline":row.baseline}

# The older machines arrive running their own demonstration. In a map they are something to drive.
static func hand_over(actor: Dictionary) -> void:
	var control: Dictionary = ActorCatalog.control_for(actor)
	if str(control.source) != "scripted" or not ActorCatalog.supports(str(actor.model),"human"): return
	control.source = "human"
	actor["control"] = control

# A Web package contains a selection of stock pairs. All four Deckwalker
# starts reuse Greenglass. Cableworks districts are recipes, not static files.
const WEB_BASES := {"deckwalker":"greenglass","industry":"greenglass",
	"equipment-lab":"greenglass","pressure":"greenglass"}
const WEB_CELLULAR := ["kiln","stockworks","foundry"]
const WEB_PHYSICAL := ["glasshouse","skyjack","lastlift","greenglass","matterworks"]


static func available() -> Array:
	if not OS.has_feature("web"): return MAPS
	return browser_maps(CyberWebCapabilities.physics().ok,FileAccess.file_exists)


static func browser_maps(physics: bool, exists: Callable) -> Array:
	var rows := []
	for row: Array in MAPS:
		var id: String = row[0]
		if id in DISTRICTS:
			if physics and Setup.CanvasLimits.fits(DISTRICTS[id][0].EXTENT,true): rows.append(row)
			continue
		if id not in WEB_CELLULAR and (not physics or (id not in WEB_BASES and id not in WEB_PHYSICAL)): continue
		var base := FOLDER.path_join(str(WEB_BASES.get(id,id)))
		if exists.call(base+".json") and exists.call(base+".play"): rows.append(row)
	return rows


static func offered(id: String) -> bool:
	return available().any(func(row: Array) -> bool: return row[0] == id)


## The map a launcher named with --map=ID, once: a World made anew later is the player's own choice.
static func asked(tree: SceneTree) -> String:
	if tree.has_meta(&"cybersand_web_map"):
		var selection := str(tree.get_meta(&"cybersand_web_map"))
		tree.remove_meta(&"cybersand_web_map")
		tree.set_meta(&"cybersand_map_opened",true)
		return selection if offered(selection) else ""
	if tree.has_meta(&"cybersand_map_opened"): return ""
	tree.set_meta(&"cybersand_map_opened",true)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--map="):
			var id := argument.trim_prefix("--map=")
			if offered(id) or (not OS.has_feature("web") and id.begins_with("sheet-") and id.is_valid_filename() and FileAccess.file_exists(FOLDER.path_join(id+".json"))): return id      # a sample sheet put there by hand
	return ""

static func open(wb: Control, id: String) -> bool:
	if OS.has_feature("web") and not offered(id): return wb.refuse("This start is unavailable in the current browser package.")
	if wb.applied.is_empty():
		var ride := ""
		if id in DISTRICTS:
			for arg in OS.get_cmdline_user_args():
				if not arg.begins_with("--ride="): continue
				var model := arg.trim_prefix("--ride=")
				if model in ActorCatalog.Cableworks.NAMES or model == "swinger": ride = model
		return _install(wb,id,"",ride,id in DEMOLITION or "--breakable" in OS.get_cmdline_user_args())
	if not wb.host.paused or wb.busy() or wb._camera_gesture_active():
		return wb.refuse("Pause and finish edits before opening a map.")
	var layers: Node = wb.ensure_strata()
	var dialog := ConfirmationDialog.new()
	dialog.transient = true
	dialog.exclusive = true
	dialog.title = "Open this map?"
	dialog.ok_button_text = "Open map"
	var box := VBoxContainer.new()
	var warning := Label.new()
	warning.text = "Replace the current map and its layers?\nUnsaved changes will be lost.\nScene adds more actors. Pilot takes one by number."
	box.add_child(warning)
	var mode := OptionButton.new()
	mode.name = "StartingPhysics"
	var intended := id in DEMOLITION
	var previous: bool = wb.breakable.wanted
	var choices := [intended,not intended] if not OS.has_feature("web") or CyberWebCapabilities.physics().ok else [false]
	for active: bool in choices:
		var caption := "Breakable · structural collapse" if active else "Reactions · fixed supports"
		mode.add_item(caption + ("  (map default)" if active == intended else "  (keep current)" if active == previous else ""),int(active))
	mode.tooltip_text = "Choose the starting mode for this map. Change it later with Breakable."
	box.add_child(mode)
	var ride := OptionButton.new()
	var how := Label.new()
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size = Vector2(470,86)
	how.modulate = Color(0.72,0.79,0.85)
	var row := read(id)
	var models: Array[String] = []
	if not row.has("error") and not row.actors.is_empty():
		models.append(str(row.actors[0].model))
		for option: Array in row.get("rides",[]): if ActorCatalog.supports(str(option[0]),"human"): models.append(str(option[0]))
		for model: String in models: ride.add_item(str(ActorCatalog.definition(model).get("name",model)))
		var notes := {}
		for option: Array in row.get("rides",[]): notes[str(option[0])] = str(option[1])
		var explain := func(i: int) -> void: how.text = str(notes.get(models[i],"The machine this map was built around."))+"\n"+(str(ActorCatalog.definition(models[i]).controls) if models[i] in ActorCatalog.Cableworks.NAMES else ActorCatalog.Physical.controls_text(StringName(models[i])))
		ride.item_selected.connect(explain)
		explain.call(0)
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = "Starting ride  #1"
		line.add_child(label)
		ride.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(ride)
		box.add_child(line)
		box.add_child(how)
	dialog.add_child(box)
	var fence: String = layers.replacement_fence()
	dialog.confirmed.connect(func() -> void:
		# Copy the choice before the dialog and its controls leave the tree.
		_install.call_deferred(wb,id,fence,models[ride.selected] if not models.is_empty() else "",mode.get_selected_id() == 1))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible: dialog.queue_free())
	wb.add_child(dialog)
	dialog.popup_centered()
	return true

# Opt-in qualification start: mirror every actual authored Play/STRATA cell,
# actor and light, without adding a new shipped map or mirrored motor law.
static func cable_npc_mirror(row: Dictionary) -> void:
	var size := Vector2i(row.extent[0],row.extent[1])
	var stride := 3
	var source: PackedByteArray = row.cells
	var mirrored := PackedByteArray()
	mirrored.resize(source.size())
	for y: int in size.y:
		for x: int in size.x:
			var a := (y * size.x + x) * stride
			var b := (y * size.x + size.x - 1 - x) * stride
			for k: int in stride: mirrored[b+k] = source[a+k]
	var baseline = preload("res://scripts/workbench_material_baseline.gd")
	row.cells = mirrored
	row.baseline = baseline.restore_plane(2,size,mirrored,baseline.GeneratedMaps.digest(mirrored))
	for rects: Array in row.planes.values():
		for r: Array in rects: r[0] = size.x - int(r[0]) - int(r[2])
	for a: Dictionary in row.actors: a.x = size.x - float(a.x)
	for lamp: Dictionary in row.lights:
		lamp.at[0] = size.x - float(lamp.at[0])
		lamp.aim = fposmod(180.0-float(lamp.aim),360.0)
	row.view[0] = size.x - int(row.view[0]) - int(row.view[2])
static func _install(wb: Control, id: String, fence: String, model: String = "", start_breakable: Variant = null) -> bool:
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return false
	var layers: Node = wb.ensure_strata()
	if not fence.is_empty() and (not wb.host.paused or wb.busy() or wb.modal_input_blocked() or fence != layers.replacement_fence()):
		return wb.refuse("The map changed. Open it again to confirm.")
	var row := read(id)
	if row.has("error"): return wb.refuse(row.error)
	row["start_breakable"] = id in DEMOLITION if start_breakable == null else bool(start_breakable)
	with_ride(row,model)
	if id == "cableworks" and model == "cw_trihex" and "--throat" in OS.get_cmdline_user_args():
		row.actors[0].x = 98
		row.actors[0].y = 216
	if id == "cableworks" and "--shunt" in OS.get_cmdline_user_args() and model in ["cw_winchbug","cw_hauler"]:
		row.actors[0].x = 465
		row.actors[0].y = 436
		row.view[0] = 306
		row.view[1] = 347
	if id == "cableworks" and model == "cw_trihex" and "--trihex-original-stage" in OS.get_cmdline_user_args():
		row.actors[0].x = 56
		row.actors[0].y = 216
	if id == "cableworks" and model == "cw_winchbug" and "--cable-npc-peer" in OS.get_cmdline_user_args():
		row.actors.append({"model":"cw_winchbug","x":130,"y":216})
	if id == "cableworks" and model == "cw_winchbug" and "--cable-npc-mixed-peer" in OS.get_cmdline_user_args():
		row.actors[0].x = 130
		row.actors[0].y = 216
		row.actors.append({"model":"cw_hauler","x":150,"y":216})
	if id == "cableworks" and model == "cw_trihex" and "--cable-npc-pair" in OS.get_cmdline_user_args():
		row.actors[0].x = 56
		row.actors[0].y = 216
		row.actors.append({"model":"cw_hauler","x":150,"y":216})
	if id == "cableworks" and model == "cw_trihex" and "--trihex-stage-step" in OS.get_cmdline_user_args():
		row.actors[0].x = 64
		row.actors[0].y = 216
		var cells: PackedByteArray = row.cells
		for y in range(197,209):
			for x in range(72,108):
				var at: int = (y * int(row.extent[0])+x)*3
				cells.encode_u16(at,62 if x>=88 and y>=202 and y<207 else 0)
				cells[at+2] = 0
		var baseline = preload("res://scripts/workbench_material_baseline.gd")
		row.cells = cells
		row.baseline = baseline.restore_plane(2,Vector2i(row.extent[0],row.extent[1]),cells,baseline.GeneratedMaps.digest(cells))
	if id == "cableworks" and "--cable-npc-mirror" in OS.get_cmdline_user_args():
		cable_npc_mirror(row)
	if id == "cableworks" and "--missing-landing" in OS.get_cmdline_user_args():
		var cells: PackedByteArray = row.cells
		for y in range(284,294):
			for x in range(219,237):
				var at: int = (y * int(row.extent[0])+x)*3
				cells[at] = 0
				cells[at+1] = 0
				cells[at+2] = 0
		var baseline = preload("res://scripts/workbench_material_baseline.gd")
		row.cells = cells
		row.baseline = baseline.restore_plane(2,Vector2i(row.extent[0],row.extent[1]),cells,baseline.GeneratedMaps.digest(cells))
	if id == "hanging-city" and "--signal-box" in OS.get_cmdline_user_args():
		row.actors[0].x = 322
		row.view[0] = 201
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	if not wb.applied.is_empty(): policy = wb.session_policy()
	var start := make(row,policy)
	var card := row.duplicate()
	for key: String in ["cells","baseline","planes","play","gen_regions","art_receipts","gen_places"]: card.erase(key)
	start["map"] = card
	var restarting: bool = wb.host.workbench_mechanical_active()
	if not layers.load_document(start,false): return wb.refuse("Map refused: "+str(wb.message))
	if restarting: return true # The replacement Main owns presentation of the carried map.
	wb._pending_pilot_id = 1
	_present.call_deferred(wb,row,wb._pending_request_serial)
	return true

static func _present(wb: Control, row: Dictionary, serial: int) -> void:
	# Whoever takes the World next (Breakable does, at once) waits for the map to be named and framed.
	wb.presenting = true
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial: await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return
	wb.presenting = false
	if wb.host._microscenario_request_serial != serial: return
	# Wait for the admitted replacement, including a new Main when Structures owned
	# the old World. Refusal and cancellation leave the old choice untouched.
	if row.has("start_breakable"): wb.breakable.want(row.start_breakable)
	wb._name.text = str(row.id)
	wb._set_view(Vector2(row.view[0],row.view[1]),Vector2i(int(row.view[2]),int(row.view[3])))
	if row.get("inspection_views") is Array: wb.camera_navigation.offer_views(row.inspection_views)
	# A torch left burning in the last map is out in the next, unless that one starts with it lit.
	if row.has("lighting") or wb.lighting.values.flash: wb.lighting.suggest({"flash":false}.merged(row.get("lighting",{}),true))
	# Brine is a paused Paint choice outside the live Setup material list.
	# Only set the brush when opening this exemplar, never during restore.
	if row.id in ["foundry","foundry2","foundry3"] and wb.paint_editor != null:
		var material := 24 if row.id=="foundry" else 16
		var choice: int = wb._material.get_item_index(material)
		if choice >= 0:
			wb._material.select(choice)
			wb.paint_editor.select_material(material)
	if row.has("deckwalker"):
		wb._select_camera_mode(1)
		wb.workspace_layout.set_collapsed(true)
		if wb.workspace_layout.group_visible("performance"): wb.workspace_layout.toggle_group("performance")
	if row.id in DISTRICTS and str(row.actors[0].model) in ActorCatalog.Cableworks.NAMES:
		wb._select_camera_mode(1)
	if row.id in DISTRICTS and (OS.has_feature("web") or "--cable-desk" in OS.get_cmdline_user_args()):
		wb.workspace_layout.set_collapsed(true)
		if wb.workspace_layout.group_visible("performance"): wb.workspace_layout.toggle_group("performance")
	wb.message = str(row.title)+" · "+str(row.about)
