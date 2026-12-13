extends RefCounted
## Diagnostic-only reference: evaluate frozen P3 sides separately, preserving
## float32 bits before interpolation and the one original final canvas blend.

const SOURCE_SHA256 := "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b"
const LOD_SOURCE_SHA256 := "03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f"
const SIDE_UNIFORMS := """
uniform bool oracle_previous_side = false;
uniform vec2 oracle_output_size;
"""
const SIDE_BODY := """
	vec2 world_uv = (world_pixel + vec2(0.5)) / world_size_px;
	vec2 side_cell = oracle_previous_side
		? texture(previous_world_texture, world_uv).rg : texture(TEXTURE, world_uv).rg;
	int stored_id = int(floor(side_cell.r * 255.0 + 0.5));
	int side_id = displayed_material_id(stored_id, side_cell.g,
		world_pixel, cell_fraction, oracle_previous_side);
	vec4 colour = material_colour(inside_view ? side_id : 0,
		inside_view ? side_cell.g : 0.0, world_pixel, oracle_previous_side);
	int component = oracle_transport_pixel.x % 4;
	float scalar = component == 0 ? colour.r : component == 1 ? colour.g
		: component == 2 ? colour.b : colour.a;
	uint bits = floatBitsToUint(scalar);
	COLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)),
		float((bits >> uint(16)) & uint(255)), float((bits >> uint(24)) & uint(255))) / 255.0;
}
"""
const RESOLVE_PREFIX := """
uniform sampler2D oracle_current_side : filter_nearest, repeat_disable;
uniform sampler2D oracle_previous_side : filter_nearest, repeat_disable;
uniform vec2 oracle_output_size;
float oracle_scalar(vec4 encoded) {
	uvec4 bytes = uvec4(round(encoded * 255.0));
	uint bits = bytes.r | (bytes.g << uint(8)) | (bytes.b << uint(16)) | (bytes.a << uint(24));
	return uintBitsToFloat(bits);
}
vec4 oracle_colour(sampler2D side, ivec2 pixel) {
	ivec2 first = ivec2(pixel.x * 4, pixel.y);
	return vec4(oracle_scalar(texelFetch(side, first, 0)),
		oracle_scalar(texelFetch(side, first + ivec2(1, 0), 0)),
		oracle_scalar(texelFetch(side, first + ivec2(2, 0), 0)),
		oracle_scalar(texelFetch(side, first + ivec2(3, 0), 0)));
}
"""

static func generate(source: String) -> Dictionary:
	if source.sha256_text() != SOURCE_SHA256:
		return {"error": "reference source must be frozen P3"}
	var fragment_at := source.find("void fragment() {")
	var header := source.substr(0, fragment_at)
	var fragment := source.substr(fragment_at)
	var cache_at := fragment.find("\tbool cached =")
	if fragment_at < 0 or cache_at < 0:
		return {"error": "frozen fragment structure unavailable"}
	var side_mapping := fragment.substr(0, cache_at).replace("UV", "oracle_uv")
	var transport_mapping := """void fragment() {
	ivec2 oracle_transport_pixel = ivec2(floor(UV * oracle_output_size * vec2(4.0, 1.0)));
	vec2 oracle_uv = vec2((float(oracle_transport_pixel.x / 4) + 0.5) / oracle_output_size.x, UV.y);
"""
	side_mapping = side_mapping.replace("void fragment() {\n", transport_mapping)
	var side := header.replace("render_mode unshaded;", "render_mode unshaded, blend_disabled;")
	side += SIDE_UNIFORMS + side_mapping + SIDE_BODY
	var current_call := "\tvec4 colour = material_colour(inside_view ? material_id : 0,\n\t\tinside_view ? condition : 0.0, world_pixel, false);"
	if fragment.count(current_call) != 1:
		return {"error": "frozen current-side call differs"}
	var resolve := fragment.replace(current_call,
		"\tivec2 oracle_pixel = ivec2(floor(UV * oracle_output_size));\n\tvec4 colour = oracle_colour(oracle_current_side, oracle_pixel);")
	var previous_at := resolve.find("#ifdef CYBER_BOUNDED_CROSSFADE")
	var previous_end := resolve.find("#endif", previous_at)
	if previous_at < 0 or previous_end < 0:
		return {"error": "frozen previous-side branch differs"}
	resolve = resolve.substr(0, previous_at) + "\t\t\tvec4 previous_colour = oracle_colour(oracle_previous_side, oracle_pixel);\n" + resolve.substr(previous_end + 6)
	resolve = header + RESOLVE_PREFIX + resolve
	if side.count("material_colour(") != 2 or resolve.count("material_colour(") != 1:
		return {"error": "reference must contain one side call and no resolve call"}
	return {"error": "", "side": side, "resolve": resolve}

static func interleaved_candidate(source: String) -> Dictionary:
	# This experiment uses the qualified P4 function body, not the rejected loop.
	if source.sha256_text() != LOD_SOURCE_SHA256:
		return {"error": "side candidate must derive from frozen P4 LOD source"}
	var fragment_at := source.find("void fragment() {")
	var header := source.substr(0, fragment_at)
	var fragment := source.substr(fragment_at)
	var mapping_end := fragment.find("\t// Keep the built-in CanvasItem sample")
	if fragment_at < 0 or mapping_end < 0:
		return {"error": "P4 mapping structure differs"}
	var mapping := fragment.substr(0, mapping_end).replace("UV", "oracle_uv")
	var transport := """void fragment() {
	ivec2 oracle_transport_pixel = ivec2(floor(UV * oracle_output_size * vec2(8.0, 1.0)));
	bool oracle_previous_texel = (oracle_transport_pixel.x % 8) >= 4;
	vec2 oracle_uv = vec2((float(oracle_transport_pixel.x / 8) + 0.5) / oracle_output_size.x, UV.y);
"""
	mapping = mapping.replace("void fragment() {\n", transport)
	var body := SIDE_BODY.replace("oracle_previous_side", "oracle_previous_texel")
	body = body.replace("texture(previous_world_texture, world_uv)", "textureLod(previous_world_texture, world_uv, 0.0)")
	var side := header.replace("render_mode unshaded;", "render_mode unshaded, blend_disabled;")
	side += "\nuniform vec2 oracle_output_size;\n" + mapping + body
	if side.count("material_colour(") != 2:
		return {"error": "interleaved side requires one material finish call"}
	return {"error": "", "side": side}
