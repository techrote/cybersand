extends SceneTree
## Small file-boundary fixture for external map and Places adapters.
const Setup = preload("res://scripts/workbench_setup.gd")
const Store = preload("res://scripts/workbench_material_baseline.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Maps = preload("res://scripts/workbench_generated_map.gd")
const SIZE := Vector2i(512,512)
const OFFSET := 3*(11*512+7)
const PAINT := 5374212 # 260 with Glacier glass (82)
var failures := []
var checked := 0


func verify(good: bool, label: String) -> bool:
	checked += 1
	if not good:
		failures.append(label)
		push_error(label)
	return good


func _initialize() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var setup := Setup.fresh(bridge.default_liquid_policy(),SIZE)
	setup.edits = [[18,4,3,1,PAINT],[19,4,1,1,0]]
	Setup.stamp_looks(setup,true)
	var plane := PackedByteArray()
	plane.resize(SIZE.x*SIZE.y*3)
	plane[OFFSET] = 4
	plane[OFFSET+1] = 1
	plane[OFFSET+2] = 82
	var sha := Maps.digest(plane)
	var baseline := Store.restore_plane(2,SIZE,plane,sha)
	verify(CyberMaterialFinish.value(260,82)==PAINT,"ID16 plus separate finish")
	verify(Store.validate_document(setup,baseline).is_empty(),"Native catalogue admits coated ID 260")
	verify(Store.restore_plane(1,SIZE,plane,sha).has("error"),"Refuse ambiguous stride")
	var legacy := PackedByteArray()
	legacy.resize(SIZE.x*SIZE.y*2)
	legacy[0] = 62
	legacy[1] = 6
	var migrated := Store.restore_plane(1,SIZE,legacy,Maps.digest(legacy))
	verify(migrated.cells.slice(0,3)==PackedByteArray([62,0,6]),"Original v1 hash checked before widening")
	for malformed: int in [0x1104,0x0104]:
		var bad := plane.duplicate()
		bad.encode_u16(OFFSET,malformed)
		bad[OFFSET+2] = 0 if malformed!=260 else 6
		var source := Store.restore_plane(2,SIZE,bad,Maps.digest(bad))
		verify(not Store.validate(source,SIZE).is_empty(),"Reject reserved ID or wrong coating")
	var doc := Layers.default_document(SIZE)
	Layers.plane(doc,"background").rectangles = [[7,11,1,1,PAINT]]
	var name := "places-test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(name)
	if verify(not FileAccess.file_exists(path),"Unused fixture destination"):
		for layered: bool in [false,true]:
			var error := Layers.write_named(name,setup,{},baseline,doc) if layered else Store.write_named(name,setup,baseline)
			if not verify(error.is_empty(),"Save payload · "+error): continue
			var encoded := FileAccess.get_file_as_bytes(path)
			var length := encoded.decode_u32(12)
			var body := encoded.slice(52+length)
			var manifest: Dictionary = JSON.parse_string(encoded.slice(52,52+length).get_string_from_utf8())
			verify(encoded.slice(0,8)==PackedByteArray(Layers.MAGIC if layered else Store.MAGIC),"Envelope identity")
			verify(encoded.decode_u32(8)==2 and encoded.decode_u32(16)==plane.size() and body==plane,"u32 sizes and exact plane")
			verify(encoded.slice(20,52).hex_encode()==Maps.digest(encoded.slice(52)),"Digest covers raw manifest and payload")
			verify(manifest.starting_setup.paint_version==2 and manifest.starting_setup.edits[0][4]==PAINT,"Paint word and marker")
			var read := Layers.read_named(name) if layered else Store.read_named(name)
			if not verify(read.has("baseline"),"Decode envelope · "+str(read.get("error",""))): continue
			verify(read.baseline.cells==plane and read.setup.edits==setup.edits,"Order, erase and coating round trip")
			if layered: verify(Layers.plane(read.document,"background").rectangles[0][4]==PAINT,"Decorative coating stays on its plane")
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PLACES_FORMAT ",JSON.stringify({"checks":checked,"failures":failures,"native":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll")}))
	quit(0 if failures.is_empty() else 1)
