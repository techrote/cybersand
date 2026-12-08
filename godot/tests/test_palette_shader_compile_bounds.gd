extends SceneTree

const Context = preload("res://tests/palette_qualification_context.gd")

# Source-level guards for the Windows ANGLE palette compile cost. FXC reports a
# potentially uninitialized return value for early-return dispatch functions and
# can then fail validation, so these stay single-exit. A second material_colour
# inline on the ANGLE path multiplies D3DCompile time several times over.
const PALETTE_PATH: String = "res://shaders/material_palette.gdshader"
const SINGLE_EXIT_FUNCTIONS: Array[String] = [
	"vec4 apply_building_finish(",
	"vec4 apply_exotic_material_finish(",
	"vec4 apply_living_material_finish(",
	"vec4 apply_material_flair(",
	"vec4 apply_neighbour_relief(",
	"vec4 apply_structured_fill(",
]

var _failures: int = 0
var _assertions: int = 0


func _init() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
		printerr("PALETTE_COMPILE_BOUNDS FAILED: ", message)


func _body(code: String, signature: String) -> String:
	var start: int = code.find(signature)
	if start < 0:
		return ""
	var open: int = code.find("{", code.find(")", start))
	var depth: int = 0
	for index: int in range(open, code.length()):
		var character: String = code[index]
		if character == "{":
			depth += 1
		elif character == "}":
			depth -= 1
			if depth == 0:
				return code.substr(open, index - open + 1)
	return ""


func _count_calls(code: String, name: String) -> int:
	var expression := RegEx.new()
	expression.compile("\\b" + name + "\\(")
	return expression.search_all(code).size()


func _conditional_pair(code: String, define: String) -> Dictionary:
	# Pair directives by nesting depth. An earlier independent #ifdef with no
	# else (for example fragment-local setup) is not the crossfade selection.
	# Ambiguous or malformed selections refuse rather than borrowing a later
	# branch's #else/#endif. The original assertions below remain unchanged.
	var stack: Array[Dictionary] = []
	var pairs: Array[Dictionary] = []
	var without_else: String = ""
	var offset: int = 0
	for line: String in code.split("\n"):
		var directive: String = line.strip_edges()
		if directive.begins_with("#if ") or directive.begins_with("#ifdef ") or directive.begins_with("#ifndef "):
			stack.append({"selected":directive == "#ifdef " + define,
				"start":offset, "else":-1, "elif":false})
		elif directive == "#else":
			if stack.is_empty() or int(stack[-1]["else"]) >= 0: return {}
			stack[-1]["else"] = offset
		elif directive.begins_with("#elif "):
			if stack.is_empty() or int(stack[-1]["else"]) >= 0: return {}
			stack[-1]["elif"] = true
		elif directive == "#endif":
			if stack.is_empty(): return {}
			var matched: Dictionary = stack.pop_back()
			if matched.selected:
				if bool(matched["elif"]): return {}
				if int(matched["else"]) >= 0:
					matched["end"] = offset
					pairs.append(matched)
				else:
					without_else += code.substr(int(matched.start), offset - int(matched.start))
		offset += line.length() + 1
	if not stack.is_empty() or pairs.size() != 1: return {}
	pairs[0]["without_else"] = without_else
	return pairs[0]


func _run() -> void:
	var palette: Shader = load(PALETTE_PATH) as Shader
	Context.emit(get_script().resource_path, palette)
	var code: String = palette.code
	for signature: String in SINGLE_EXIT_FUNCTIONS:
		var body: String = _body(code, signature)
		_expect(not body.is_empty(), "missing " + signature)
		_expect(_count_calls(body.replace("return ", "return("), "return") == 1, signature + " is not single-exit")
	_expect(_count_calls(_body(code, "vec4 apply_building_finish("), "apply_burn") == 1,
		"building burn tail is not shared")
	_expect(_count_calls(_body(code, "vec4 apply_structured_fill("), "apply_burn") == 1,
		"structured burn tail is not shared")

	var fragment: String = _body(code, "void fragment(")
	var pair: Dictionary = _conditional_pair(fragment, "CYBER_BOUNDED_CROSSFADE")
	var bounded_start: int = int(pair.get("start", -1))
	var bounded_else: int = int(pair.get("else", -1))
	var bounded_end: int = int(pair.get("end", -1))
	_expect(bounded_start >= 0 and bounded_else > bounded_start and bounded_end > bounded_else,
		"fragment has no bounded crossfade selection")
	var bounded_side: String = fragment.substr(bounded_start, bounded_else - bounded_start) if not pair.is_empty() else ""
	# Preserve the original zero-call guard over earlier bounded setup too.
	bounded_side += str(pair.get("without_else", ""))
	var exact_side: String = fragment.substr(bounded_else, bounded_end - bounded_else) if not pair.is_empty() else ""
	_expect(_count_calls(bounded_side, "material_colour") == 0, "bounded path inlines a second material_colour")
	_expect(_count_calls(exact_side, "material_colour") == 1, "exact path lost the previous material_colour")
	_expect(_count_calls(fragment, "material_colour") == 2, "unexpected material_colour call count")

	_expect(CyberPaletteShader.palette_for_driver(palette, "opengl3") == palette,
		"native OpenGL must keep the unmodified palette")
	var bounded: Shader = CyberPaletteShader.palette_for_driver(palette, "opengl3_angle")
	_expect(bounded != palette and bounded.code.begins_with(CyberPaletteShader.BOUNDED_CROSSFADE_DEFINE),
		"ANGLE must select the bounded palette")
	_expect(CyberPaletteShader.palette_for_driver(palette, "opengl3_angle") == bounded,
		"ANGLE consumers must share one compiled palette")
	_expect(CyberPaletteShader.palette_for_driver(bounded, "opengl3_angle") == bounded,
		"reselecting the ANGLE palette must not stack a second define")
	_expect(CyberPaletteShader.palette_for_driver(bounded, "opengl3") == palette,
		"native OpenGL must resolve a selected palette back to its source")
	# Preserve the original three noise samples and expression. A shared dynamic
	# loop changed strict HDR pixels, so neither a mutable count nor a dead vertex
	# bound may disguise an omitted octave or a reordered approximation.
	var uniform_names: Array[StringName] = []
	for info: Dictionary in bounded.get_shader_uniform_list():
		uniform_names.append(StringName(info.get("name", "")))
	_expect(uniform_names.has(&"world_size_px") and not uniform_names.has(&"palette_fbm_octaves"),
		"ANGLE octave work must not become a mutable shader uniform")
	var fbm_body: String = _body(code, "float fbm3(")
	_expect(not code.contains("palette_fbm_octaves") and _count_calls(fbm_body, "value_noise") == 3,
		"all three original noise samples must remain explicit without an unused vertex bound")
	var compact_fbm: String = fbm_body.replace(" ", "").replace("\t", "").replace("\n", "").replace("\r", "")
	_expect(compact_fbm == "{returnvalue_noise(p)*0.55+value_noise(p*2.03+vec2(17.1,3.7))*0.30+value_noise(p*4.11+vec2(5.3,29.9))*0.15;}",
		"ANGLE octave work must preserve the original coordinates, weights and expression order")


	var identity: Dictionary = CyberPaletteShader.provenance(bounded)
	_expect(identity.source_path == PALETTE_PATH and identity.source_bound
		and identity.source_sha256 == code.sha256_text()
		and identity.source_file_bound and identity.source_file_sha256 == FileAccess.get_sha256(PALETTE_PATH)
		and identity.variant_sha256 == bounded.code.sha256_text()
		and identity.variant == "angle_bounded_crossfade", "variant custody is not source-bound")
	_expect(CyberPaletteShader.provenance(palette).variant == "full_crossfade",
		"native shader provenance is incorrectly labelled")
	var editable := Shader.new()
	editable.code = "shader_type canvas_item; void fragment() { COLOR = vec4(1.0); }"
	var first: Shader = CyberPaletteShader.palette_for_driver(editable, "opengl3_angle")
	var first_hash: String = first.code.sha256_text()
	editable.code += "\n// changed source revision\n"
	_expect(not CyberPaletteShader.provenance(first).source_bound,
		"source mutation must invalidate the old variant custody")
	var refreshed: Shader = CyberPaletteShader.palette_for_driver(first, "opengl3_angle")
	_expect(refreshed != first and refreshed.code.sha256_text() != first_hash
		and CyberPaletteShader.provenance(refreshed).source_bound,
		"source edits must select a freshly bound variant")
	refreshed.code += "\n// independently mutated selected variant\n"
	_expect(not CyberPaletteShader.provenance(refreshed).source_bound,
		"selected-byte mutation must invalidate provenance")
	var repaired: Shader = CyberPaletteShader.palette_for_driver(refreshed, "opengl3_angle")
	_expect(repaired != refreshed and repaired.code == CyberPaletteShader.BOUNDED_CROSSFADE_DEFINE + editable.code,
		"a mutated cache entry must not be reused")
	var independent := Shader.new()
	independent.code = editable.code
	var independent_variant: Shader = CyberPaletteShader.palette_for_driver(independent, "opengl3_angle")
	_expect(CyberPaletteShader.source_shader(independent_variant) == independent,
		"equal shader bytes must not steal a different source resource's custody")
	_expect(CyberPaletteShader.palette_for_driver(repaired, "opengl3") == editable,
		"native reselection after source edit must retain its actual source")
	print("PALETTE_COMPILE_BOUNDS_RESULT ", JSON.stringify({"assertions":_assertions,
		"failures":_failures, "production_variant":CyberPaletteShader.provenance(bounded)}))

	if _failures == 0:
		print("PALETTE_COMPILE_BOUNDS: PASS")
	quit(1 if _failures > 0 else 0)
