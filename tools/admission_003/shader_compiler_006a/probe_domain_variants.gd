extends SceneTree

## Supplemental parser/source-transform diagnostic. This does not render, run
## original qualification, or claim anything about ANGLE's emitted call graph.
const ORIGINAL_SOURCE := "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
const ORIGINAL_HELPER := "fc8fa8b3b3a85904bedf17aec7052c8697382c68dd3fa8c52474f3c49b57c863"
const PREFIX := "#define CYBER_BOUNDED_CROSSFADE\n"


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() < 2:
		push_error("Expected original helper path then one or more shader paths")
		quit(2)
		return
	var original_helper := FileAccess.get_file_as_string(arguments[0])
	if original_helper.sha256_text() != ORIGINAL_HELPER:
		push_error("Original B helper identity differs")
		quit(2)
		return
	var failed := false
	for source in arguments.slice(1):
		var code := FileAccess.get_file_as_string(source)
		var selected_helper := GDScript.new()
		# The only diagnostic helper change is its exact source hash; retain its
		# original scanner, family order, replacement, policy and refusals.
		selected_helper.source_code = original_helper.replace(ORIGINAL_SOURCE, code.sha256_text())
		if selected_helper.reload() != OK:
			failed = true
			continue
		var instance = selected_helper.new()
		for mask: int in [7, 31]:
			var transformed: String = instance.transform(code, mask)
			var stale_refused: bool = instance.transform(code + "// stale source\n", mask).is_empty()
			var shader := Shader.new()
			shader.code = PREFIX + transformed
			var names: Array[String] = []
			for item in shader.get_shader_uniform_list():
				names.append(str(item.name))
			var valid: bool = not transformed.is_empty() and stale_refused \
				and names.has("world_size_px") and names.has("material_lut") \
				and instance.selection_policy("") == "measured" \
				and instance.policy_allows("measured", mask)
			failed = failed or not valid
			print("006A_SUPPLEMENTARY_DOMAIN ", JSON.stringify({
				"source": source, "source_sha256": code.sha256_text(), "mask": mask,
				"helper_sha256": selected_helper.source_code.sha256_text(),
				"program_sha256": shader.code.sha256_text(), "uniforms": names.size(),
				"valid": valid, "stale_source_refused": stale_refused,
				"engine": Engine.get_version_info().string,
				"qualification": "Parser/source-transform diagnostic only; no rendering or actual ANGLE emission",
			}))
	quit(1 if failed else 0)
