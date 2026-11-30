extends SceneTree

const BrowserFiles = preload("res://scripts/workbench_browser_files.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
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
	var label := "web-transport-native-test"
	var path := Setup._path(label)
	var setup := Setup.fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	setup.edits = [[32,32,8,8,58]]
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
	check(BrowserFiles.read_bytes(JSON.stringify(invalid).to_utf8_buffer()).has("error"),"Fractional extent refuses instead of truncating")
	var cells := PackedByteArray()
	cells.resize(512*512*2)
	cells.encode_u16((32*512+32)*2,58)
	var baseline := {"schema":1,"extent":Vector2i(512,512),"cells":cells,"sha256":Generated.digest(cells)}
	check(Baseline.write_named(label,setup,baseline).is_empty(),"Actual native material-baseline control saves")
	bytes = FileAccess.get_file_as_bytes(path)
	result = BrowserFiles.read_bytes(bytes)
	check(result.get("flattened",false) and result.get("baseline",{}).get("cells",PackedByteArray()) == cells,"Portable baseline retains every original uint16 cell")
	check(result.get("setup",{}) == setup,"Portable baseline retains its authored overlay")
	var corrupt := bytes.duplicate()
	corrupt[corrupt.size()-1] ^= 1
	check(BrowserFiles.read_bytes(corrupt).has("error"),"Corrupt material-baseline checksum refuses")
	check(BrowserFiles.read_bytes(bytes.slice(0,bytes.size()-1)).has("error"),"Truncated material-baseline envelope refuses")
	var scene := Strata.default_document(Vector2i(512,512))
	Strata.plane(scene,"scripted").rectangles = [[4,4,8,8,58]]
	check(Strata.write_named(label,setup,{},baseline,scene).is_empty(),"Actual layered authored control saves")
	bytes = FileAccess.get_file_as_bytes(path)
	result = BrowserFiles.read_bytes(bytes)
	check(result.get("layered",false) and result.get("document",{}) == scene,"Portable layered scene retains decoration and presentation identity")
	check(result.get("baseline",{}).get("cells",PackedByteArray()) == cells,"Portable layered scene retains the exact native Play baseline")
	corrupt = bytes.duplicate()
	corrupt[20] ^= 1
	check(BrowserFiles.read_bytes(corrupt).has("error"),"Corrupt layered envelope refuses")
	DirAccess.remove_absolute(path)
	for filename: String in DirAccess.get_files_at(Setup.DIRECTORY):
		check(not filename.begins_with("setup-browser-import-"),"Imported temporary document is retired: " + filename)
	print("WEB_AUTHORED_TRANSPORT: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
