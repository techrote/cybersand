extends SceneTree

## Bounded packaging for the isolated renderer apparatus. This intentionally
## keeps the source GDScript/text intact and needs no editor/import pass.
const FILES: Array[String] = ["project.godot","main.tscn","baseline.gdshader.txt",
	"candidate.gdshader.txt","tests/web_render_lab.gd","scripts/material_appearance_lut.gd",
	"source-manifest.json",".godot/global_script_class_cache.cfg"]


func _initialize() -> void:
	var output: String = "res://web/index.pck"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
	if FileAccess.file_exists(output):
		push_error("Refusing to overwrite an existing renderer PCK")
		quit(1)
		return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://source-manifest.json"))
	if not manifest is Dictionary or not manifest.get("inputs") is Dictionary:
		push_error("Missing renderer source manifest")
		quit(1)
		return
	for path: String in manifest.inputs:
		if FileAccess.get_sha256("res://"+path) != str(manifest.inputs[path].sha256):
			push_error("Staged input changed before packing: "+path)
			quit(1)
			return
	var packer := PCKPacker.new()
	var error: Error = packer.pck_start(output)
	var packed_files: Array[String] = FILES.duplicate()
	if manifest.get("apparatus","render") == "upload": packed_files.append("tests/web_upload_lab.gd")
	for path: String in packed_files:
		if error != OK: break
		error = packer.add_file("res://"+path,"res://"+path)
	if error == OK: error = packer.flush()
	if error != OK:
		push_error("Renderer PCK packaging refused with error "+str(error))
		quit(1)
		return
	print("WEB_RENDER_LAB_PACK "+JSON.stringify({"engine":Engine.get_version_info(),
		"pck_sha256":FileAccess.get_sha256(output),"manifest_sha256":FileAccess.get_sha256("res://source-manifest.json"),
		"files":packed_files,"scope":"Raw-source isolated rendering/upload apparatus; not a product export or native runtime qualification"}))
	quit(0)
