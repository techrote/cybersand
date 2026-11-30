extends RefCounted

# Browser transport preserves the exact accepted desktop file formats. The
# temporary label is private and never overwrites a named authored start.
const Setup = preload("res://scripts/workbench_setup.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
const LIMIT := 32 * 1024 * 1024


static func read_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > LIMIT:
		return {"error":"Authored start is empty or exceeds the 32 MiB import capacity."}
	var label := "browser-import-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var path := Setup._path(label)
	if DirAccess.make_dir_recursive_absolute(Setup.DIRECTORY) != OK:
		return {"error":"Cannot prepare the selected authored start."}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return {"error":"Cannot copy the selected authored start for validation."}
	file.store_buffer(bytes)
	file.flush()
	var complete := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	if not complete:
		DirAccess.remove_absolute(path)
		return {"error":"Selected authored start was not copied completely."}
	var result := _read_named(label)
	DirAccess.remove_absolute(path)
	return result


static func _read_named(label: String) -> Dictionary:
	var result := Strata.read_named(label)
	if result.has("error") or result.get("layered", false): return result
	result = Baseline.read_named(label)
	if result.has("error") or result.get("flattened", false): return result
	result = Generated.read_named(label)
	if result.has("error") or result.get("generated", false): return result
	return Setup.read_named(label)
