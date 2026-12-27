extends SceneTree

# File-boundary checks. No prebuilt maps, actors, simulation ticks or route inputs.
const Setup = preload("res://scripts/workbench_setup.gd")
const Flat = preload("res://scripts/workbench_material_baseline.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Stamps = preload("res://scripts/workbench_material_stamps.gd")
const Pattern = preload("res://scripts/depth/workbench_pattern_plan.gd")
const SIZE := Vector2i(512,512)
const OLD := 58 | (1 << 8)
const NEW := 58 | (1 << 16)
var label := "paint-migration-"+Crypto.new().generate_random_bytes(6).hex_encode()
var errors := 0
var checks := 0


func check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		push_error(detail)
	return ok


func binary(magic: Array, version: int, metadata: Dictionary, cells: PackedByteArray) -> void:
	var bytes := JSON.stringify(metadata).to_utf8_buffer()
	var header := PackedByteArray(magic)
	header.resize(52)
	header.encode_u32(8,version)
	header.encode_u32(12,bytes.size())
	header.encode_u32(16,cells.size())
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if not cells.is_empty(): hash.update(cells)
	var digest := hash.finish()
	for i: int in 32: header[20+i] = digest[i]
	var f := FileAccess.open(Setup._path(label),FileAccess.WRITE)
	f.store_buffer(header)
	f.store_buffer(bytes)
	f.store_buffer(cells)
	f.close()


func json(value: Dictionary) -> void:
	var f := FileAccess.open(Setup._path(label),FileAccess.WRITE)
	f.store_string(JSON.stringify(value))
	f.close()


func legacy() -> Dictionary:
	var setup := Setup.fresh(PackedInt32Array([1]),SIZE)
	setup.edits = [[10,11,4,OLD],[10,11,5,2,OLD]]
	setup.material_looks = 1
	setup.gen_regions = [{"version":1,"plane":"play","recipe":"Bond","path":[[10,11]],
		"radius":4,"seed":7,"locks":[],"owned":[[10,11,5,2,OLD]]}]
	return setup


func ordinary() -> void:
	json(legacy())
	var old := Setup.read_named(label)
	if not check(old.has("setup") and old.setup.edits == [[10,11,4,NEW],[10,11,5,2,NEW]]
			and old.setup.gen_regions[0].owned == [[10,11,5,2,NEW]],"Upgrade old discs, rectangles and GEN ownership"): return
	check(Setup.write_named(label,old.setup).is_empty() and Setup.read_named(label).setup == old.setup,
		"Ordinary Save then reopen does not upgrade twice")
	var bad := legacy()
	bad.paint_version = 3
	json(bad)
	check(Setup.read_named(label).has("error"),"Refuse unknown encoding")
	bad = legacy()
	bad.edits[0][3] = 58.1
	json(bad)
	check(Setup.read_named(label).has("error"),"Reject fractional values before widening")
	var wide := Setup.fresh(PackedInt32Array([1]),SIZE)
	wide.edits = [[50,51,5,2,256],[50,55,1,1,301]]
	Setup.stamp_looks(wide)
	check(not wide.has(Setup.LOOKS_KEY),"Wide ID does not imply a finish")
	check(Setup.write_named(label,wide).is_empty() and Setup.read_named(label).setup == wide,
		"IDs 256 and 301 survive ordinary Save")
	var painted := PackedInt32Array([301,NEW,256])
	var packed := Stamps.pack({"size":Vector2i(3,1),"materials":painted},"Wide")
	check(Stamps.validate(packed).is_empty() and Stamps.unpack(packed).materials == painted,"Keep stamp IDs and finishes")
	var plan := Pattern.plan({"size":Vector2i(3,1),"ids":painted},"stamp",Vector2i(12,80),Vector2i.ZERO,SIZE)
	check(plan.ok and plan.cells == PackedInt32Array([12,80,301,13,80,NEW,14,80,256]),"Pattern preserves full row-major values")
	json({"format":Stamps.FORMAT,"version":1,"looks":1,"name":"Old","use":"","tile":false,"size":[2,1],"rects":[[0,0,2,1,OLD]]})
	var stamp := Stamps.read(Setup._path(label))
	check(stamp.get("version") == 2 and Stamps.unpack(stamp).materials == PackedInt32Array([NEW,NEW]),"Upgrade legacy stamp")
	var recipe := {"seed":7}
	var generation := {"schema":1,"recipe":recipe,"origin":[0,0],"extent":[512,512],"sha256":"0".repeat(64),
		"recipe_sha256":Generated.recipe_hash(recipe),"generator_fingerprint":"1".repeat(16),
		"plane_revision":"","generator_revision":1,"receipt_hashes":[]}
	json({"format":Generated.FORMAT,"version":1,"generation":generation,"starting_setup":legacy()})
	check(Generated.read_named(label).get("setup") == old.setup,"Upgrade generated overlay without changing its source")


func layered() -> void:
	var scene := Layers.default_document(SIZE)
	Layers.plane(scene,"scripted").rectangles = [[11,12,3,2,OLD]]
	var metadata := {"format":Layers.FORMAT,"version":scene.version,"starting_setup":legacy(),"scene":scene,
		"play_source":{"kind":"setup","byte_count":0}}
	binary(Layers.MAGIC,scene.version,metadata,PackedByteArray())
	var loaded := Layers.read_named(label)
	if not check(loaded.has("document") and Layers.plane(loaded.document,"scripted").rectangles == [[11,12,3,2,NEW]]
			and loaded.setup.edits[0][-1] == NEW,"Legacy scene upgrades both Play and decorative paint "+str(loaded.get("error",""))): return
	check(Layers.write_named(label,loaded.setup,{},{},loaded.document).is_empty()
			and Layers.read_named(label).document == loaded.document,"Keep exact decorative look on resave")
	var cells := PackedByteArray()
	cells.resize(SIZE.x*SIZE.y*2)
	cells.encode_u16(0,OLD)
	cells.encode_u16(cells.size()-2,58)
	var digest := Generated.digest(cells)
	var plane := Flat.restore_plane(1,SIZE,cells,digest)
	if not check(plane.get("schema") == 2 and plane.cells.size() == SIZE.x*SIZE.y*3
			and plane.cells.slice(0,3) == PackedByteArray([58,0,1]) and plane.cells.decode_u16(plane.cells.size()-3) == 58
			and plane.sha256 == Generated.digest(plane.cells),"Upgrade both ends of authenticated legacy plane"): return
	check(Flat.restore_plane(1,SIZE,cells,plane.sha256).has("error"),"Reject wrong legacy hash even if upgraded hash matches")
	check(Flat.restore_plane(2,SIZE,cells,digest).has("error"),"Reject a two-byte plane tagged as new")
	var flat := {"format":Flat.LEGACY_FORMAT,"version":1,"encoding":Flat.LEGACY_ENCODING,"width":512,
		"height":512,"byte_count":cells.size(),"sha256":digest,"starting_setup":legacy()}
	binary(Flat.MAGIC,1,flat,cells)
	var upgraded := Flat.read_named(label)
	if not check(upgraded.get("baseline") == plane and upgraded.setup.edits[0][-1] == NEW,"Legacy flattened envelope"): return
	check(Flat.write_named(label,upgraded.setup,upgraded.baseline).is_empty() and Flat.read_named(label) == upgraded,"Resave flattened start without a second migration")
	metadata.play_source = {"kind":"material-baseline","byte_count":cells.size(),"sha256":digest}
	binary(Layers.MAGIC,scene.version,metadata,cells)
	var prior := Layers.read_named(label)
	if not check(prior.get("baseline") == plane and prior.setup == upgraded.setup,"Layered flattened Play and edits"): return
	check(Layers.write_named(label,prior.setup,{},prior.baseline,prior.document).is_empty()
			and Layers.read_named(label) == prior,"Layered baseline reopens with exact migrated data")


func strata() -> void:
	var scene := Layers.default_document(SIZE)
	scene.presentation.enabled = true
	Layers.plane(scene,"scripted").rectangles = [[0,0,1,1,NEW]]
	var owner := preload("res://scripts/depth/workbench_layer_owner.gd").new()
	var prepared := owner.prepare(scene)
	if not check(prepared.ok and owner.commit(prepared.token),"Build decorated Strata "+str(prepared.get("error",""))): return
	var first := owner.snapshot_layer("scripted")
	if not check(first.channels == 2 and first.cells[0] == 58 and first.get("finish",[]).size() > 0 and first.finish[0] == 1,
			"Narrow finished stock binds its own look"): return
	var receipt := owner.paint_cells("scripted",PackedInt32Array([0,0,256,1,0,301]))
	if not check(receipt.ok and receipt.before == PackedInt32Array([NEW,0]),"Paint 256 and 301 over a finished cell "+str(receipt.get("error",""))): return
	var occupied := owner.layer_materials("scripted")
	check(occupied.size() == SIZE.x*SIZE.y and occupied[0] and occupied[1] and not occupied[2],
		"Growth reads actual occupancy including ID 256")
	var wide := owner.snapshot_layer("scripted")
	check(wide.channels == 4 and wide.cells.slice(0,8) == PackedByteArray([0,0,1,255,45,0,1,255]),
		"RGBA8 publication retains both ID bytes "+str(wide.cells.slice(0,8)))
	var capture := owner.capture_region("scripted",Rect2i(0,0,2,1))
	check(capture.ok and capture.materials == PackedInt32Array([256,301]),"Native copy preserves IDs")
	var undo := owner.undo("scripted")
	var narrow := owner.snapshot_layer("scripted")
	check(undo.ok and narrow.channels == 2
			and owner.capture_region("scripted",Rect2i(0,0,2,1)).materials == PackedInt32Array([NEW,0]),
		"Undo restores narrow layout and finish")
	check(owner.redo("scripted").ok and owner.snapshot_layer("scripted").cells == wide.cells,"Redo restores wide picture")
	var surface := CyberDepthLayerSurface.new()
	if check(surface.configure("scripted",true,SIZE,SIZE),"Configure layer surface"):
		check(surface.apply_packet(first) and surface.apply_packet(wide)
				and surface.cell_image.get_pixel(1,0).b8 == 1 and surface.cell_image.get_pixel(1,0).r8 == 45,
			"Switch RG8 to RGBA8 and preserve both bytes")
		check(surface.apply_packet(narrow) and surface.cell_image.get_pixel(0,0).r8 == 58
				and surface.cell_image.get_format() == Image.FORMAT_RG8,"Undo a wide patch and switch back to RG8")
	surface.free()
	owner.retire()


func ambient() -> void:
	var sense := preload("res://scripts/ambient/ambient_perception.gd").new()
	var sample := CyberSimulationSnapshot.new()
	sample.backend_name = "native"
	sample.simulation_world_revision = 1
	sample.world_revision = 1
	sample.render_snapshot_serial = 1
	sample.render_channels = 4
	sample.render_tick_index = 0
	sample.render_full_refresh = true
	sample.render_patch_rectangles = PackedInt32Array([0,0,1,1,0,4])
	sample.render_patch_cells = PackedByteArray([45,11,1,255])
	if not check(sense.ingest_snapshot(sample,Vector2i.ONE,0),"Ambient accepts a wide material publication"): return
	var observation := sense._materials(Vector2(0.5,0.5),[{"material_id":301,"radius_cells":1},{"material_id":45,"radius_cells":1}])
	check(observation.available and observation.targets["301"].present and not observation.targets["45"].present,
		"Ambient sees ID 301 instead of aliasing 45")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(Setup.DIRECTORY)
	ordinary()
	layered()
	strata()
	ambient()
	DirAccess.remove_absolute(Setup._path(label))
	print("Paint migration checks=%d failures=%d" % [checks,errors])
	quit(int(errors != 0))
