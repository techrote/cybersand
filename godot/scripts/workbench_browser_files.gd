extends RefCounted

# Browser transport preserves the exact accepted desktop file formats. Scratch
# input stays outside IDBFS so an unrelated user:// flush cannot enumerate a
# temporary file immediately before validation deletes it.
const Setup = preload("res://scripts/workbench_setup.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
const Transfer = preload("res://scripts/web_file_transfer.gd")
const LIMIT := 32 * 1024 * 1024


static func read_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > LIMIT:
		return {"error":"Authored start is empty or exceeds the 32 MiB import capacity."}
	var staged := Transfer.stage_bytes(bytes, ".cybersand")
	if staged.has("error"): return staged
	var result := _read_path(staged.path)
	DirAccess.remove_absolute(staged.path)
	return result


static func _read_path(path: String) -> Dictionary:
	var result := Strata.read_path(path)
	if result.has("error") or result.get("layered", false): return result
	result = Baseline.read_path(path)
	if result.has("error") or result.get("flattened", false): return result
	result = Generated.read_path(path)
	if result.has("error") or result.get("generated", false): return result
	return Setup.read_path(path)
