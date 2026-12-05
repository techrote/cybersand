extends SceneTree

const Gallery = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const Recipes = preload("res://scripts/depth/strata_showcase_scenes.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
var checks := 0
var failures: Array[String] = []
var observations: Array = []

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	var signatures: Dictionary = {}
	check(Gallery.ids().size() == 11, "eleven fixed gallery identities")
	for id: String in Gallery.ids():
		var meta := Gallery.metadata(id)
		check(not meta.has("error"), id + " metadata")
		var began := Time.get_ticks_usec()
		var raw := Gallery.source(id)
		var elapsed := Time.get_ticks_usec() - began
		check(not raw.has("error"), id + " generates: " + str(raw.get("error", "")))
		if raw.has("error"): continue
		var reason := Recipes.validate_source(raw, id, Gallery.ids(), Gallery.GENERATOR, 1)
		check(reason.is_empty(), id + " existing strict source admission: " + reason)
		var repeat := Gallery.source(id)
		check(repeat == raw, id + " same-seed exact reconstruction")
		var alternate := Gallery.source(id, int(meta.seed) + 17)
		check(not alternate.has("error"), id + " alternate seed produces bounded proposal")
		if not alternate.has("error"):
			check(alternate.provenance.plane_geometry_sha256 != raw.provenance.plane_geometry_sha256, id + " alternate seed changes material geometry")
			check(Recipes.validate_source(alternate,id,Gallery.ids(),Gallery.GENERATOR,1).is_empty(), id + " alternate seed validates")
		var fingerprint: String = JSON.stringify(raw.provenance.plane_geometry_sha256).sha256_text()
		check(not signatures.has(fingerprint), id + " distinct ordered geometry")
		signatures[fingerprint] = true
		var spawn := Vector2i(raw.spawn[0], raw.spawn[1])
		var clear := Rect2i(spawn - Vector2i(32,32), Vector2i(65,65))
		for row: Array in raw.play_rectangles:
			var box := Rect2i(row[0],row[1],row[2],row[3])
			if int(row[4]) != 0 and box.intersects(clear):
				check(false,id + " material overlaps clear spawn envelope")
		for plane: String in Gallery.PLANES:
			check(int(raw.provenance.ordered_rectangles[plane]) > 0, id + " nonempty " + plane)
			check(int(raw.provenance.ordered_rectangles[plane]) <= Document.MAX_RECTANGLES, id + " bounded " + plane)
		var built := Gallery.make(id, PackedInt32Array([1]))
		check(not built.has("error"), id + " existing Setup/document preparation: " + str(built.get("error", "")))
		if not built.has("error"):
			check(built.setup.actors.size() == 1 and built.document.planes.size() == 4, id + " one Play actor and four native planes")
			check(not built.document.has("optics"), id + " Classic default remains implicit")
			check(built.setup.edits == raw.play_rectangles, id + " Play receives only Play rows")
			check(Document.plane(built.document,"play").rectangles.is_empty(), id + " document cannot duplicate Play collision")
			for plane: String in ["scripted", "effects", "background"]:
				check(Document.plane(built.document,plane).clock.mode == "static", id + " " + plane + " static")
			observations.append({"id":id,"extent":raw.extent,"seed":raw.provenance.seed,
				"source_us":elapsed,"make":built.generation_metrics,"rectangles":raw.provenance.ordered_rectangles,
				"write_cells":raw.provenance.authored_write_cells,"hash":fingerprint})
		var corrupted := raw.duplicate(true)
		corrupted.play_rectangles[0][0] = 0
		check(not Recipes.validate_source(corrupted,id,Gallery.ids(),Gallery.GENERATOR,1).is_empty(), id + " rejects boundary mutation")
	for id: String in ["industrial-valley", "ancient-mountain-citadel", "deep-geological-cavern"]:
		for edge_seed: int in [0, Gallery.MAX_SEED]:
			var edge := Gallery.source(id,edge_seed)
			check(not edge.has("error") and Recipes.validate_source(edge,id,Gallery.ids(),Gallery.GENERATOR,1).is_empty(), id + " extreme seed remains admitted")
	check(Gallery.source("../escape").has("error"), "unknown scene refused")
	check(Gallery.source("industrial-valley", -2).has("error"), "negative seed refused")
	check(Gallery.source("industrial-valley", 2147483648).has("error"), "out-of-range seed refused")
	print("STRATA_WORLDGEN ", JSON.stringify({"checks":checks,"failures":failures,"observations":observations}))
	quit(0 if failures.is_empty() else 1)
