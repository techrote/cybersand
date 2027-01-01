extends SceneTree

const BrowserFiles = preload("res://scripts/workbench_browser_files.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
const Transfer = preload("res://scripts/web_file_transfer.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)
	return value

func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null:
		push_error("Authored transport requires the real source-matched native runtime.")
		quit(1)
		return
	var staging_directory: String = Transfer.WEB_IMPORT_DIRECTORY if OS.has_feature("web") else "user://browser-import"
	var staging_before := DirAccess.get_files_at(staging_directory) if DirAccess.dir_exists_absolute(staging_directory) else PackedStringArray()
	staging_before.sort()
	check(BrowserFiles.import_base("../owner.cybersand")=="import-owner","Input name cannot select an existing path")
	check(BrowserFiles.import_base("bad name.json")=="import-start","Unsafe import label gets a safe fallback")
	var label := "web-transport-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var path := Setup._path(label)
	var setup := Setup.fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	setup.edits = [[32,32,8,8,58],[40,40,3,3,256],[58,64,1,1,CyberMaterialFinish.value(58,1)]]
	var reason := Setup.write_named(label,setup)
	if not check(reason.is_empty(),"Ordinary native authored control saves / " + reason):
		quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var original_hash := FileAccess.get_sha256(path)
	var result := BrowserFiles.read_bytes(bytes)
	check(not result.has("error") and result.get("setup",{}) == setup,"Portable bytes retain the complete ordinary authored start")
	check(FileAccess.get_sha256(path) == original_hash,"Import validation leaves the original named start unchanged")
	check(BrowserFiles.read_bytes(PackedByteArray()).has("error"),"Empty import refuses")
	check(BrowserFiles.read_bytes("{not valid JSON}".to_utf8_buffer()).has("error"),"Invalid JSON import refuses")
	var invalid := setup.duplicate(true)
	invalid.extent = [512.5,512]
	check(BrowserFiles.read_bytes(JSON.stringify(Setup.for_save(invalid)).to_utf8_buffer()).has("error"),"Fractional extent refuses instead of truncating")
	var cells := PackedByteArray()
	cells.resize(512*512*Baseline.STRIDE)
	cells.encode_u16((32*512+32)*Baseline.STRIDE,58)
	cells[(32*512+32)*Baseline.STRIDE+2] = 1
	cells.encode_u16((32*512+33)*Baseline.STRIDE,301)
	var baseline := {"schema":Baseline.VERSION,"extent":Vector2i(512,512),"cells":cells,"sha256":Generated.digest(cells)}
	check(Baseline.write_named(label,setup,baseline).is_empty(),"Actual native material-baseline control saves")
	bytes = FileAccess.get_file_as_bytes(path)
	result = BrowserFiles.read_bytes(bytes)
	check(result.get("flattened",false) and result.get("baseline",{}).get("cells",PackedByteArray()) == cells,"Portable baseline retains every original uint16 cell and finish")
	check(result.get("setup",{}) == setup,"Portable baseline retains its authored overlay")
	var corrupt := bytes.duplicate()
	corrupt[corrupt.size()-1] ^= 1
	check(BrowserFiles.read_bytes(corrupt).has("error"),"Corrupt material-baseline checksum refuses")
	check(BrowserFiles.read_bytes(bytes.slice(0,bytes.size()-1)).has("error"),"Truncated material-baseline envelope refuses")
	var scene := Strata.default_document(Vector2i(512,512))
	Strata.plane(scene,"scripted").rectangles = [[4,4,8,8,301],[18,20,8,8,CyberMaterialFinish.value(58,1)]]
	check(Strata.write_named(label,setup,{},baseline,scene).is_empty(),"Actual layered authored control saves")
	bytes = FileAccess.get_file_as_bytes(path)
	result = BrowserFiles.read_bytes(bytes)
	check(result.get("layered",false) and result.get("document",{}) == scene,"Portable layered scene retains decoration and presentation identity")
	check(result.get("baseline",{}).get("cells",PackedByteArray()) == cells,"Portable layered scene retains the exact native Play baseline")
	corrupt = bytes.duplicate()
	corrupt[20] ^= 1
	check(BrowserFiles.read_bytes(corrupt).has("error"),"Corrupt layered envelope refuses")
	var temporary := Transfer.temporary_path()
	var directory: String = temporary.path.trim_suffix(".json") + "-transport-test"
	DirAccess.make_dir_recursive_absolute(directory)
	var first := FileAccess.open(directory.path_join("scene.cybersand"),FileAccess.WRITE)
	first.store_buffer(bytes)
	first.close()
	var second := FileAccess.open(directory.path_join("manifest.json"),FileAccess.WRITE)
	var manifest := "{\"format\":\"portable-native-result\"}\n".to_utf8_buffer()
	second.store_buffer(manifest)
	second.close()
	var zipped := Transfer.archive_flat_directory(directory)
	if check(not zipped.has("error"),"Original native result collection packs into ZIP"):
		var reader := ZIPReader.new()
		if check(reader.open(zipped.path) == OK,"ZIP opens independently"):
			check(reader.read_file("scene.cybersand") == bytes,"ZIP preserves every layered native scene byte")
			check(reader.read_file("manifest.json") == manifest,"ZIP preserves exact original JSON bytes")
			reader.close()
		DirAccess.remove_absolute(zipped.path)
	DirAccess.make_dir_recursive_absolute(directory.path_join("unexpected-child"))
	check(Transfer.archive_flat_directory(directory).has("error"),"Unexpected nested export tree refuses")
	DirAccess.remove_absolute(directory.path_join("unexpected-child"))
	Transfer.remove_flat_directory(directory)
	check(not DirAccess.dir_exists_absolute(directory),"Temporary result collection retires")
	check(Transfer.temporary_path(".exe").has("error"),"Unsupported browser transport suffix refuses")
	DirAccess.remove_absolute(path)
	var leaked: Array[String] = []
	for filename: String in DirAccess.get_files_at(Setup.DIRECTORY):
		if filename.begins_with("setup-browser-import-"): leaked.append(filename)
	check(leaked.is_empty(),"Imported temporary documents retire: " + str(leaked))
	var staging_after := DirAccess.get_files_at(staging_directory) if DirAccess.dir_exists_absolute(staging_directory) else PackedStringArray()
	staging_after.sort()
	check(staging_after == staging_before,"Successful and refused imports retire actual scratch files: " + staging_directory)
	print("WEB_AUTHORED_TRANSPORT: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
