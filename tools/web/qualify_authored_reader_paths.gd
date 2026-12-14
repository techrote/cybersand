extends SceneTree

# External harness copied into the exact #1012 checkout, never committed there.
const Setup = preload("res://scripts/workbench_setup.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
const SELECTED = "user://reader-path-witness-selected/document.cybersand"
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failed += 1
	print("READER_PATH_CHECK ", JSON.stringify({"name":label,"ok":ok}))
	return ok

func named(kind: String, label: String) -> Dictionary:
	match kind:
		"setup": return Setup.read_named(label)
		"generated": return Generated.read_named(label)
		"baseline": return Baseline.read_named(label)
		"strata": return Strata.read_named(label)
	return {"error":"Unknown harness reader"}

func selected(kind: String, path: String) -> Dictionary:
	match kind:
		"setup": return Setup.read_path(path)
		"generated": return Generated.read_path(path)
		"baseline": return Baseline.read_path(path)
		"strata": return Strata.read_path(path)
	return {"error":"Unknown harness reader"}

func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	return ok

func pair(kind: String, variant: String, bytes: PackedByteArray, expectation: String) -> Dictionary:
	var label := "reader003-" + kind + "-" + variant
	var path := Setup._path(label)
	if not check(write_bytes(path,bytes) and write_bytes(SELECTED,bytes),kind+"/"+variant+"/fixture-written"):
		return {}
	var digest := Generated.digest(bytes)
	var a := named(kind,label)
	var b := selected(kind,SELECTED)
	check(a == b,kind+"/"+variant+"/named-selected-exact-value")
	match expectation:
		"error": check(a.has("error") and b.has("error"),kind+"/"+variant+"/error")
		"legacy": check(a == {"legacy":true} and b == {"legacy":true},kind+"/"+variant+"/legacy")
		"valid": check(a.has("setup") and not a.has("error") and not a.has("legacy"),kind+"/"+variant+"/accepted")
	check(FileAccess.get_sha256(path)==digest and FileAccess.get_sha256(SELECTED)==digest,kind+"/"+variant+"/input-unchanged")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(SELECTED)
	return a

func retag_extent(bytes: PackedByteArray) -> PackedByteArray:
	var manifest_length := int(bytes.decode_u32(12))
	var metadata: Dictionary = JSON.parse_string(bytes.slice(52,52+manifest_length).get_string_from_utf8())
	metadata.starting_setup.extent = [513,512]
	var manifest := JSON.stringify(metadata).to_utf8_buffer()
	var payload := bytes.slice(52+manifest_length)
	var header := bytes.slice(0,52)
	header.encode_u32(12,manifest.size())
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(manifest)
	hash.update(payload)
	var digest := hash.finish()
	for i: int in 32: header[20+i] = digest[i]
	header.append_array(manifest)
	header.append_array(payload)
	return header

func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(bridge != null,"real-retained-desktop-native-runtime"):
		quit(1)
		return
	if not check(DirAccess.make_dir_recursive_absolute(Setup.DIRECTORY)==OK and DirAccess.make_dir_recursive_absolute(SELECTED.get_base_dir())==OK,"isolated-fixture-directories"):
		quit(1)
		return
	var extent := Vector2i(512,512)
	var setup := Setup.fresh(bridge.default_liquid_policy(),extent)
	setup.edits = [[32,32,8,8,58]]
	var raw := PackedByteArray()
	raw.resize(extent.x*extent.y)
	raw[7] = 58
	var recipe := {"seed":19337}
	# Synthetic well-formed generated manifest for reader semantics only; no
	# claim that this packet represents a native generator execution.
	var packet := {"recipe":recipe,"origin":Vector2i.ZERO,"extent":extent,
		"sha256":Generated.digest(raw),"recipe_sha256":Generated.recipe_hash(recipe),
		"generator_fingerprint":"1234567890abcdef","plane_revision":"",
		"generator_revision":1,"receipt_hashes":[],"cells":raw}
	var cells := PackedByteArray()
	cells.resize(extent.x*extent.y*2)
	cells.encode_u16(14,58)
	var baseline := {"schema":1,"extent":extent,"cells":cells,"sha256":Generated.digest(cells)}
	var scene := Strata.default_document(extent)
	Strata.plane(scene,"scripted").rectangles = [[4,4,8,8,58]]
	for kind: String in ["setup","generated","baseline","strata"]:
		var label := "reader003-writer-" + kind
		var reason := ""
		match kind:
			"setup": reason = Setup.write_named(label,setup)
			"generated": reason = Generated.write_named(label,setup,packet)
			"baseline": reason = Baseline.write_named(label,setup,baseline)
			"strata": reason = Strata.write_named(label,setup,{},baseline,scene)
		if not check(reason.is_empty(),kind+"/ordinary-writer/"+reason): continue
		var path := Setup._path(label)
		var bytes := FileAccess.get_file_as_bytes(path)
		DirAccess.remove_absolute(path)
		if not check(not bytes.is_empty(),kind+"/original-writer-bytes"): continue
		var result := pair(kind,"valid",bytes,"valid")
		check(result.get("setup",{}) == setup,kind+"/valid-setup-identity")
		match kind:
			"generated":
				check(result.get("generated",false) and result.get("generation",{}).get("sha256","")==packet.sha256,kind+"/generated-provenance-identity")
			"baseline":
				check(result.get("flattened",false) and result.get("baseline",{}).get("cells",PackedByteArray())==cells,kind+"/exact-native-uint16-cells")
			"strata":
				check(result.get("layered",false) and result.get("document",{})==scene and result.get("baseline",{}).get("cells",PackedByteArray())==cells,kind+"/exact-layer-and-play-source")
		var binary := kind in ["baseline","strata"]
		var malformed := bytes.duplicate() if binary else "{invalid JSON".to_utf8_buffer()
		if binary: malformed[malformed.size()-1] ^= 1
		pair(kind,"malformed",malformed,"error")
		var incompatible := bytes.duplicate()
		if binary:
			incompatible.encode_u32(8,999)
		else:
			var invalid: Dictionary = JSON.parse_string(bytes.get_string_from_utf8())
			invalid.version = -1
			incompatible = JSON.stringify(invalid).to_utf8_buffer()
		pair(kind,"version",incompatible,"error")
		if binary:
			pair(kind,"truncated",bytes.slice(0,bytes.size()-1),"error")
			pair(kind,"incompatible-source",retag_extent(bytes),"error")
		elif kind == "generated":
			var invalid: Dictionary = JSON.parse_string(bytes.get_string_from_utf8())
			invalid.generation.recipe_sha256 = "0".repeat(64)
			pair(kind,"recipe-integrity",JSON.stringify(invalid).to_utf8_buffer(),"error")
		else:
			var invalid: Dictionary = JSON.parse_string(bytes.get_string_from_utf8())
			invalid.extent = [513,512]
			pair(kind,"incompatible-extent",JSON.stringify(invalid).to_utf8_buffer(),"error")
		var limit := Setup.BYTE_LIMIT
		match kind:
			"generated": limit = Generated.LIMIT
			"baseline": limit = Baseline.FILE_LIMIT
			"strata": limit = Strata.FILE_LIMIT
		var oversized := bytes.duplicate()
		if check(oversized.resize(limit+1)==OK,kind+"/oversize-allocation"):
			pair(kind,"oversize",oversized,"error")
		pair(kind,"foreign",'{"format":"foreign"}'.to_utf8_buffer(),"error" if kind=="setup" else "legacy")
		check(named(kind,"bad/name").has("error"),kind+"/invalid-named-label")
		var missing_named := named(kind,"reader003-missing-"+kind)
		var missing_selected := selected(kind,SELECTED)
		check(missing_named==missing_selected and (missing_named.has("error") if kind=="setup" else missing_named=={"legacy":true}),kind+"/missing-original-semantics")
		if failed > 0: print("READER_PATH_PROGRESS failures=",failed)
	check(not FileAccess.file_exists(SELECTED),"selected-scratch-retired")
	print("READER_PATH_WITNESS_%s %d" % ["PASS" if failed==0 else "FAIL",checks])
	quit(0 if failed==0 else 1)
