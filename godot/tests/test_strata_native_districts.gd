extends SceneTree

const Districts = preload("res://scripts/depth/strata_native_districts.gd")
const Legacy = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const Recipes = preload("res://scripts/depth/strata_showcase_scenes.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Store = preload("res://scripts/workbench_generated_map.gd")
var checks := 0
var failures: Array[String] = []
var observations: Array = []

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)
	return ok

# Independent rectangle-to-cell raster oracle, not the coalescer's own output.
func _replay(rows: Array, extent: Vector2i, origin: Vector2i) -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(extent.x*extent.y)
	for row: Array in rows:
		var x0 := int(row[0])-origin.x
		var y0 := int(row[1])-origin.y
		for y: int in range(y0,y0+int(row[3])):
			for x: int in range(x0,x0+int(row[2])): cells[y*extent.x+x] = int(row[4])
	return cells

func _coalescer_control() -> void:
	var cells := PackedByteArray([0,58,58,0,0,58,58,0,62,62,0,0,62,62,0,0])
	var result := Districts._rectangles(cells,4,Vector2i(9,11),2)
	if check(not result.has("error") and result.rows.size()==2,"exact coalescer admits 2 rectangular runs"):
		check(_replay(result.rows,Vector2i(4,4),Vector2i(9,11))==cells,"independent raster equals native input bytes")
	check(Districts._rectangles(cells,4,Vector2i.ZERO,1).has("error"),"coalescer refuses overflow, no partial result")
	check(Districts._rectangles(PackedByteArray([58]),4,Vector2i.ZERO,8).has("error"),"coalescer rejects partial raster")

func _chunk_assembly_control() -> void:
	for side: int in [128,256,384,512]:
		var count: int = side/128
		var chunks: Array[PackedByteArray] = []
		for index: int in count*count:
			var chunk := PackedByteArray()
			chunk.resize(16384)
			for row: int in 128:
				for column: int in 128:
					chunk[row*128+column] = (index*97+row*11+column*3)%256
			chunks.append(chunk)
		var original := chunks.duplicate(true)
		# Independent whole-raster coordinate oracle: do not stitch reference rows.
		var expected := PackedByteArray()
		expected.resize(side*side)
		for y: int in side:
			for x: int in side:
				var index: int = (y/128)*count+x/128
				expected[y*side+x] = (index*97+(y%128)*11+(x%128)*3)%256
		var actual := Districts._stitch_chunks(chunks,side)
		check(actual==expected,"packed chunk assembly equals global-coordinate raster "+str(side))
		check(chunks==original,"packed chunk assembly preserves input buffers "+str(side))
		chunks.pop_back()
		check(Districts._stitch_chunks(chunks,side).is_empty(),"packed chunk assembly refuses missing chunk "+str(side))
		chunks.append(PackedByteArray([58]))
		check(Districts._stitch_chunks(chunks,side).is_empty(),"packed chunk assembly refuses short chunk "+str(side))
		var oversized := PackedByteArray()
		oversized.resize(16385)
		chunks[-1] = oversized
		check(Districts._stitch_chunks(chunks,side).is_empty(),"packed chunk assembly refuses oversized chunk "+str(side))
		chunks = original.duplicate(true)
		chunks.append(original[0])
		check(Districts._stitch_chunks(chunks,side).is_empty(),"packed chunk assembly refuses extra chunk "+str(side))
	var empty: Array[PackedByteArray] = []
	for side: int in [-128,0,127,129,513,640]:
		check(Districts._stitch_chunks(empty,side).is_empty(),"packed chunk assembly refuses unsupported side "+str(side))

func _initialize() -> void:
	_coalescer_control()
	_chunk_assembly_control()
	if OS.get_environment("STRATA_EXPECT_NATIVE_UNAVAILABLE")=="1":
		check(not Districts.native_sampler_available(),"retained native module does not falsely advertise hierarchy")
		for unavailable_id: String in Districts.ids():
			var refused_options := Districts.defaults(unavailable_id)
			refused_options.native_sampler=true
			var refused := Districts.make(unavailable_id,PackedInt32Array([1]),refused_options)
			check(refused.has("error") and not refused.has("setup") and not refused.has("document"),unavailable_id+" unavailable native sampler refuses before authored proposal")
		print("STRATA_NATIVE_UNAVAILABLE ",JSON.stringify({"checks":checks,"failures":failures}))
		quit(0 if failures.is_empty() else 1)
		return
	var native_hierarchy := OS.get_environment("STRATA_NATIVE_HIERARCHY")=="1"
	if native_hierarchy and not check(Districts.native_sampler_available(),"source-built hierarchy is registered"): quit(1); return
	check(Legacy.ids().size()==11 and Districts.ids().size()==6,"original eleven plus six distinct native families")
	for id: String in Districts.ids():
		var options := Districts.defaults(id)
		check(not bool(options.get("native_sampler",false)),id+" legacy GEN007 remains default")
		var legacy_options := options.duplicate(true)
		legacy_options.erase("native_sampler")
		check(Districts.validate_options(legacy_options).is_empty(),id+" original seven-field contract retained")
		options.native_sampler = native_hierarchy
		var planned := Districts.plan(id,options)
		if not check(not planned.has("error") and planned.has_all(["regions","native_cells","native_chunks"]),id+" default placement plan"): continue
		var invalid := options.duplicate(true)
		invalid.extent = 3
		check(Districts.plan(id,invalid).has("error"),id+" larger than admitted canvas rejected")
		invalid = options.duplicate(true)
		invalid.density = 4
		check(Districts.plan(id,invalid).has("error"),id+" unbounded density refused")
		for spacing: int in 3:
			for extent: int in 3:
				for density: int in range(1,4):
					var changed := options.duplicate(true)
					changed.extent=extent
					changed.spacing=spacing
					changed.density=density
					var candidate := Districts.plan(id,changed)
					if check(not candidate.has("error") and candidate.has_all(["native_cells","native_chunks"]),id+" bounded placement extent/density "+str([spacing,extent,density])):
						check(candidate.native_cells<=Districts.MAX_NATIVE_CELLS and candidate.native_chunks<=Districts.MAX_CHUNKS,
							id+" finite native preparation budget")
						var layers := {"play":[],"scripted":[],"effects":[],"background":[]}
						Districts._build_play(id,candidate,layers)
						var canvas := Vector2i(int(candidate.extent[0]),int(candidate.extent[1]))
						for plane: String in layers:
							var reason := Recipes._rectangles(layers[plane],canvas)
							check(reason.is_empty(),id+" "+plane+" bounds at "+str([spacing,extent,density])+": "+reason)
		if native_hierarchy:
			for region: Dictionary in planned.regions:
				for spacing: int in 3:
					var dimensions := Districts.native_proportions(int(region.native_family),spacing,int(region.side))
					check(dimensions.x>0 and dimensions.y>0 and int(region.side)%dimensions.x==0 and int(region.side)%dimensions.y==0,id+" whole-bay native proportions "+str(spacing))

		var built := Districts.make(id,PackedInt32Array([1]),options)
		if not check(not built.has("error"),id+" native generation and strict admission: "+str(built.get("error",""))): continue
		var repeat := Districts.make(id,PackedInt32Array([1]),options)
		check(not repeat.has("error") and repeat.composition==built.composition and repeat.setup==built.setup and repeat.document==built.document,
			id+" same-seed exact native receipts, Play and decoration")
		var expected_regions := 5 if native_hierarchy else 3
		check(built.composition.regions.size()==expected_regions,id+" bounded default native region population")
		if native_hierarchy and built.composition.regions.size()==5:
			check(built.composition.regions[3].native_family != built.composition.regions[0].native_family,id+" complementary upper-tier native family")
		var source_manifest: Dictionary = built.composition
		for region: Dictionary in source_manifest.regions:
			check(region.sampler == ("strata_district-v1" if native_hierarchy else "accepted-gen007-pairs"),id+" explicit sampler identity")
			check(region.material_sha256.length()==64 and region.recipe_hash.length()==64 and
				region.chunk_receipts.size()==(int(region.side)/128)*(int(region.side)/128) and region.rectangles>0,
				id+" complete native region source receipt")
		var spawn := Vector2i(int(built.setup.actors[0].position[0]),int(built.setup.actors[0].position[1])) if built.setup.actors[0].has("position") and built.setup.actors[0].position is Array else Vector2i(112,int(built.setup.extent[1])-265)
		var envelope := Rect2i(spawn-Vector2i(32,32),Vector2i(65,65))
		for row: Array in built.setup.edits:
			check(not Rect2i(row[0],row[1],row[2],row[3]).intersects(envelope),id+" clear spawn")
		check(not built.document.has("optics") and built.document.planes.size()==4 and Document.plane(built.document,"play").rectangles.is_empty(),
			id+" retains Classic and one authoritative Play")
		var image := Districts.preview_image(built)
		check(not image.is_empty() and image.get_width()==384,id+" bounded material schematic")
		var other := options.duplicate(true)
		other.seed+=17
		other.extent=0
		other.density=1
		other.spacing=0
		other.palette="steel"
		other.depth_detail=false
		var alt := Districts.make(id,PackedInt32Array([1]),other)
		check(not alt.has("error"),id+" alternate seed and controls admitted: "+str(alt.get("error","")))
		if not alt.has("error"): check(alt.composition != built.composition and alt.setup.extent==[1536,1024],id+" alternate options change geometry and extent")
		observations.append({"id":id,"composition":built.composition,"timing":built.generation_metrics,
			"hashes":built.source_metadata.provenance.plane_geometry_sha256})
	check(Districts.plan("../escape",{}).has("error"),"unknown identity refused")
	var max_options := Districts.defaults("industrial-canyon-metropolis")
	max_options.native_sampler=native_hierarchy
	max_options.extent=2
	max_options.density=3
	max_options.spacing=2
	max_options.palette="basalt"
	var maximum := Districts.make("industrial-canyon-metropolis",PackedInt32Array([1]),max_options)
	check(not maximum.has("error"),"maximum admitted layered extent and six native regions: "+str(maximum.get("error","")))
	print("STRATA_NATIVE_DISTRICTS ", JSON.stringify({"checks":checks,"failures":failures,"observations":observations}))
	quit(0 if failures.is_empty() else 1)
