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

static var _selected: Shader
static var _source_code: String


static func program(source: String) -> String:
	var code := source
	for entry: Array in [["float look_surface(",SURFACE],["vec4 material_colour(",MATERIAL]]:
		var start := code.find(entry[0])
		var body := code.find("{",start)
		var end := code.find("\n}",body)
		if start < 0 or body < 0 or end < 0 or code.count(entry[0]) != 1: return ""
		code = code.left(body) + str(entry[1]) + code.substr(end+2)
	return code.replace("colour = apply_ambient_particles(colour, world_pixel);",
		"colour = apply_vapour_trail(colour, world_pixel);")


static func select(source: Shader) -> Shader:
	if _selected != null and _source_code == source.code and _selected.get_meta(&"cyber_palette_source") == source:
		return _selected
	var code := program(source.code)
	if code.is_empty():
		push_error("Web palette source changed. Balanced finishes unavailable.")
		return source
	_selected = Shader.new()
	_selected.code = code
	_selected.set_meta(&"cyber_palette_source",source)
	_selected.set_meta(&"cyber_web_balanced",code)
	_source_code = source.code
	return _selected
