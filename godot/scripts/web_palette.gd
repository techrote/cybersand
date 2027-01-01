extends RefCounted

## Preserve shared sampling, ID16, condition, LUTs, water coverage and camera.
## Bound the procedural finish call graph for GL drivers that inline all paths.
const SURFACE := """{
	float grain = cheap_hash(p + vec2(float(pattern), 0.0)) - 0.5;
	float band = max(size, 2.0);
	float stripe = mod(p.y + floor(p.x / (band * 2.0)), band);
	return grain * (0.38 + 0.52 * rough) + (pattern == 0 ? 0.0 :
		(stripe < 1.0 ? -0.42 : stripe < 2.0 ? 0.22 : 0.0));
}"""
const MATERIAL := """{
	int flair;
	vec4 base = material_base_colour(material_id, condition, world_pixel, flair);
	if (material_id == 0) return base;
	ivec4 near = ivec4(
		sampled_material_id(world_pixel + vec2(0.0,-1.0), previous_snapshot),
		sampled_material_id(world_pixel + vec2(0.0, 1.0), previous_snapshot),
		sampled_material_id(world_pixel + vec2(-1.0,0.0), previous_snapshot),
		sampled_material_id(world_pixel + vec2( 1.0,0.0), previous_snapshot));
	int look = look_row(world_pixel, material_id);
	if (look != 0) return look_colour(look, material_id, condition, world_pixel, near, previous_snapshot);
	if (material_id == 3) {
		float crest = triangle_wave(world_pixel.x / 21.0 + presentation_time() * 0.26);
		base.rgb += vec3(0.05, 0.13, 0.18) * crest * (near.x == 0 ? 1.0 : 0.15);
	}
	if (is_fuel(material_id)) base = apply_burn(base, material_id, world_pixel, condition);
	if (material_id == 13 || material_id == 29 || material_id == 134)
		base = rubble_tint(base, material_id, condition, world_pixel);
	base = apply_neighbour_relief(base, material_id, near);
	return apply_absorption_tint(base, material_id, condition);
}"""

const FAST_BURN := """vec4 apply_burn(vec4 colour, int id, vec2 pixel, float condition) {
	if (condition > 0.002) {
		float remaining = clamp(condition * 255.0 / fuel_burn_span(id), 0.0, 1.0);
		colour.rgb = mix(colour.rgb, vec3(1.0, 0.39, 0.07), remaining * 0.82);
	}
	return colour;
}
"""
const FAST_MATERIAL := """vec4 material_colour(int material_id, float condition, vec2 world_pixel, bool previous_snapshot) {
	if (material_id != 0) {
		int look = look_row(world_pixel, material_id);
		if (look != 0) return look_colour(look, material_id, condition, world_pixel, ivec4(0), previous_snapshot);
	}
	int flair;
	vec4 base = material_base_colour(material_id, condition, world_pixel, flair);
	if (is_fuel(material_id)) base = apply_burn(base, material_id, world_pixel, condition);
	if (material_id == 13 || material_id == 29 || material_id == 134)
		base = rubble_tint(base, material_id, condition, world_pixel);
	return apply_absorption_tint(base, material_id, condition);
}
"""
static var _cache: Dictionary = {}


static func _fast_program(source: String) -> String:
	# Retain the shared camera, ID decode, authored finish/state response,
	# actor composition and opacity seam. Omit unused functions at source so
	# WebGL drivers need not parse or inline the full finish graph. Water keeps
	# dither or its four-sample mask, without neighbour-based orientation.
	var result := ""
	var cursor := 0
	for edit: Array in [
			["float triangle_wave(", "vec2 unpack_material(", ""],
			["vec2 reference_current_cell(", "bool is_fuel(", ""],
			["vec4 apply_volume_and_contact(", "float fuel_burn_span(", ""],
			["vec4 apply_burn(", "bool inside_rigid_body(", FAST_BURN],
			["int water_add_ordered_sample(", "bool water_mask_contains(", ""],
			["if (water_presentation_mode >= 1.5)", "int subcell_x = cell_fraction.x", ""],
			["bool uses_structured_fill(", "uniform bool finish_enabled", ""],
			["float look_surface(", "vec4 rubble_tint(", ""],
			["vec4 dark = look_texel(row, 0)", "vec4 range = look_texel(row, 6);",
				"float tone = 0.0;\n\tvec4 colour = look_texel(row, 1);\n\t"],
			["vec4 material_colour(", "void fragment() {", FAST_MATERIAL],
			["inside_view\n#ifdef CYBER_BOUNDED_CROSSFADE", "vec2 previous_cell_sample =",
				"inside_view && snapshot_blend != 1.0) {\n\t\t"],
			["if (material_id == 0 && inside_view)", "vec2 player_max = player_origin_px", ""]]:
		var start := source.find(edit[0],cursor)
		var end := source.find(edit[1],cursor)
		if start < 0 or end <= start or source.count(edit[0]) != 1 or source.count(edit[1]) != 1:
			return ""
		result += source.substr(cursor,start-cursor) + str(edit[2])
		cursor = end
	return result + source.substr(cursor)


static func program(source: String, fast: bool = false) -> String:
	if fast: return _fast_program(source)
	var code := source
	for entry: Array in [["float look_surface(",SURFACE],["vec4 material_colour(",MATERIAL]]:
		var start := code.find(entry[0])
		var body := code.find("{",start)
		var end := code.find("\n}",body)
		if start < 0 or body < 0 or end < 0 or code.count(entry[0]) != 1: return ""
		code = code.left(body) + str(entry[1]) + code.substr(end+2)
	return code.replace("colour = apply_ambient_particles(colour, world_pixel);",
		"colour = apply_vapour_trail(colour, world_pixel);")


static func select(source: Shader, fast: bool = false) -> Shader:
	var entry: Dictionary = _cache.get(fast,{})
	var selected: Shader = entry.get("shader")
	var meta := &"cyber_web_fast" if fast else &"cyber_web_balanced"
	if selected != null and entry.source == source.code and selected.get_meta(&"cyber_palette_source",null) == source \
			and selected.code == entry.code and selected.get_meta(meta,"") == selected.code:
		return selected
	var code := program(source.code,fast)
	if code.is_empty():
		push_error("Web palette source changed. Selected finishes unavailable.")
		return source
	selected = Shader.new()
	selected.code = code
	selected.set_meta(&"cyber_palette_source",source)
	selected.set_meta(meta,code)
	_cache[fast] = {"shader":selected,"code":code,"source":source.code}
	return selected
