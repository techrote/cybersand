extends RefCounted
# Optional evaluator custody. Retained production provenance is never rewritten.
static func read() -> Dictionary:
	const PATH := "res://addons/cybersand_native/workbench-candidate.json"
	if not FileAccess.file_exists(PATH): return {}
	var candidate: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var platform_id := "windows" if OS.get_name()=="Windows" else "linux"
	var binary := "cybersand_native.windows.x86_64.dll" if platform_id=="windows" else "libcybersand_native.linux.x86_64.so"
	var artifact := "res://addons/cybersand_native/bin/"+binary
	var file := FileAccess.open(artifact,FileAccess.READ)
	var bytes: int = file.get_length() if file!=null else -1
	if file!=null: file.close()
	var digest := FileAccess.get_sha256(artifact)
	if candidate is Dictionary and candidate.get("schema")=="cybersand.rapier-production.native-candidate.v1" and candidate.get("platform")==platform_id and candidate.get("artifact")==binary and int(candidate.get("size",-1))==bytes and candidate.get("sha256")==digest:
		return {"platform":OS.get_name(),"godot":Engine.get_version_info().get("string","unknown"),
			"status":"source-built-candidate-verified","artifact":artifact,"sha256":digest,"size":bytes,
			"source_commit":candidate.get("source_commit"),"source_tree":candidate.get("source_tree"),
			"manifest":PATH,"manifest_sha256":FileAccess.get_sha256(PATH),"accepted_runtime_publication":false}
	return {"platform":OS.get_name(),"status":"candidate-runtime-mismatch","manifest":PATH,
		"observed_sha256":digest,"observed_bytes":bytes,"accepted_runtime_publication":false}
