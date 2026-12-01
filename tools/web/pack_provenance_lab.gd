extends SceneTree

## Exact raw-source package of the isolated provenance apparatus only.
func _initialize() -> void:
	var output: String = "res://web/index.pck"
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://source-manifest.json"))
	if FileAccess.file_exists(output) or not manifest is Dictionary or not manifest.get("inputs") is Dictionary:
		push_error("Provenance package requires a fresh destination and source manifest")
		quit(1)
		return
	for path: String in manifest.inputs:
		if FileAccess.get_sha256("res://"+path) != str(manifest.inputs[path].sha256):
			push_error("Provenance staged input changed: "+path)
			quit(1)
			return
	var packer := PCKPacker.new()
	var error: Error = packer.pck_start(output)
	for path: String in manifest.inputs:
		if error != OK: break
		error = packer.add_file("res://"+path,"res://"+path)
	if error == OK: error = packer.add_file("res://source-manifest.json","res://source-manifest.json")
	if error == OK: error = packer.flush()
	if error != OK:
		push_error("Provenance packing failed: "+str(error))
		quit(1)
		return
	print("WEB_PROVENANCE_PACK "+JSON.stringify({"pck_sha256":FileAccess.get_sha256(output),
		"source_manifest_sha256":FileAccess.get_sha256("res://source-manifest.json")}))
	quit(0)
