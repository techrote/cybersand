extends RefCounted
## Additional authored source parts. The original forty catalogue recipes stay
## unchanged. These documents are projections, never current native observations.
const Catalogue = preload("res://scripts/batch_lab/native_module_catalogue.gd")
const Module = preload("res://scripts/batch_lab/native_module.gd")
const Library = preload("res://scripts/batch_lab/native_module_library.gd")
const CATALOGUE_ID := "cybersand-workflow-connected-parts-2026-12-v1"
const IDS := ["bearing-cable-gallery","twin-bearing-truss"]

static func recipes() -> Array:
	var gallery := Catalogue.part("bearing-cable-gallery","Pier-bearing cable gallery","service_gallery",[96,36],
		[Catalogue.box(0,28,96,4),Catalogue.box(36,32,24,4),
			Catalogue.box(0,0,96,3,28),Catalogue.box(8,3,2,25,28),Catalogue.box(78,3,2,25,28),
			Catalogue.box(80,12,16,3,28),Catalogue.box(94,3,2,9,28)],
		[Catalogue.line("pier-bearing",[36,35],[59,35],[0,1],"bearing-24","support","full",24,1,true),
			Catalogue.line("west-deck",[0,28],[0,31],[-1,0],"deck-4","floor"),
			Catalogue.line("east-deck",[95,28],[95,31],[1,0],"deck-4","floor"),
			Catalogue.line("roof-rail",[0,0],[95,0],[0,-1],"mount-rail","mount","overlap",4,4)],
		"A gallery with a visible central bearing pad. Its complete underside face requires an inspected 24-cell partner.",
		["gallery","bearing-24","connected-assembly"],[[10,3,68,25],[80,15,16,13]])
	var truss: Array = [Catalogue.box(0,0,120,4),Catalogue.box(0,32,120,4),
		Catalogue.box(0,36,24,4),Catalogue.box(96,36,24,4)]
	for bay: int in 4:
		truss.append(Catalogue.box(bay*30,4,3,28,28))
		for step: int in 30:
			var rise := int(round(float(step)*27.0/29.0))
			truss.append(Catalogue.box(bay*30+step,4+rise if bay%2==0 else 31-rise,mini(2,120-(bay*30+step)),2,28))
	truss.append(Catalogue.box(117,4,3,28,28))
	var span := Catalogue.part("twin-bearing-truss","Twin-bearing lattice span","beam_truss",[120,40],truss,
		[Catalogue.line("west-bearing",[0,39],[23,39],[0,1],"bearing-24","support","full",24,1,true),
			Catalogue.line("east-bearing",[96,39],[119,39],[0,1],"bearing-24","support","full",24,1,true),
			Catalogue.line("west-deck",[0,32],[0,35],[-1,0],"deck-4","floor"),
			Catalogue.line("east-deck",[119,32],[119,35],[1,0],"deck-4","floor")],
		"A lattice span with two separate required bearing faces. One present pier cannot satisfy both bearings.",
		["bridge","bearing-24","two-required-bearings","connected-assembly"])
	var result: Array = [gallery,span]
	for recipe: Dictionary in result:
		recipe.catalogue_id=CATALOGUE_ID
		recipe.metadata.tags.append("workflow-003")
		recipe.metadata.provenance.catalogue_id=CATALOGUE_ID
	return result

static func template_library() -> Dictionary:
	# Match the existing catalogue's bounded source-projection bootstrap. It
	# produces module documents only; native admission still owns every placement.
	var library := Library.new()
	var definitions := recipes()
	for recipe: Dictionary in definitions:
		var extent := Vector2i(int(recipe.extent[0]),int(recipe.extent[1]))
		var cells := PackedByteArray()
		cells.resize(extent.x*extent.y*2)
		for operation: Dictionary in recipe.operations:
			if operation.shape!="rectangle" or int(operation.x0)<0 or int(operation.y0)<0 \
				or int(operation.x1)>=extent.x or int(operation.y1)>=extent.y:
				return Module.failure("Connected source part has an invalid bounded rectangle.")
			for y: int in range(int(operation.y0),int(operation.y1)+1):
				for x: int in range(int(operation.x0),int(operation.x1)+1):
					var at := (y*extent.x+x)*2
					var old := cells.decode_u16(at)
					if old not in [0,58] and old!=int(operation.material):
						return Module.failure("Connected source ordering violates material replacement permission.")
					cells.encode_u16(at,int(operation.material))
		var metadata: Dictionary=recipe.metadata.duplicate(true)
		metadata.provenance={"kind":"unexecuted-typed-recipe-projection","catalogue_id":CATALOGUE_ID,
			"native_construction_status":"not-executed","scope":"Declared static grid contacts, not native execution, physical support or actor traversal."}
		metadata.recipe={"kind":"curated-source-program","catalogue_id":CATALOGUE_ID,"extent":recipe.extent.duplicate(),
			"operations":recipe.operations.duplicate(true),"recipe_sha256":Module.digest(Module.json_bytes(recipe))}
		var harvested := Module.harvest(cells,extent,Module.rect(recipe.harvest_region),metadata)
		if not harvested.get("ok",false): return harvested
		var admitted: Dictionary=library.add(harvested.module)
		if not admitted.get("ok",false): return admitted
	return {"ok":true,"library":library,"count":library.count(),"catalogue_id":CATALOGUE_ID,
		"recipe_sha256":Module.digest(Module.json_bytes(definitions)),"native_readback_verified":false,"zero_writes":true}
