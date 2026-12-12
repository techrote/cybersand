extends RefCounted

## Sealed construction for the explicit 010 compact programme30.
## Canonical shader, original domain constructors and numerical expressions stay
## unchanged. Complete current/previous ownership proves132–197 absent. Only
## impossible dispatch arms and duplicate mutually exclusive pure expansions are
## removed. Literal rewrites fail closed if their expected source changes.
const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const CONSTRUCTION := "compact-v1"
const DOMAIN30_SHA256 := "e2028514b143bc9477f7919a5474615ea29b4a59af3539dd2d9fe5e40f4ce7ce"
const REWRITES: Array = [
	["", "bool local_finish_only = material_id >= 132 && material_id <= 197;", "bool local_finish_only = false;"],
	["apply_material_flair", "\tif (material_id >= 167 && material_id <= 197) {\n\t\tcolour = apply_megaflora_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 161 && material_id <= 166) {\n\t\tcolour = apply_laboratory_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 132 && material_id <= 149) {\n\t\tcolour = apply_exotic_material_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 150 && material_id <= 160) {\n\t\tcolour = apply_living_material_finish(colour, material_id, pixel, condition);\n\t} else\n", ""],
	["apply_building_finish", "#ifdef CYBER_BOUNDED_CROSSFADE\n\t// One search expansion with the exact selected branch's arguments.\n\tbool needs_building_cell = true;\n\tvec2 building_cell_pixel = pixel;\n\tfloat building_cell_size = 1.0;\n\tfloat building_cell_seed = 0.0;\n\tswitch (id) {\n\t\tcase 90:\n\t\t\tbuilding_cell_pixel = pixel * vec2(1.0, 1.6);\n\t\t\tbuilding_cell_size = 3.4;\n\t\t\tbuilding_cell_seed = 17.0;\n\t\t\tbreak;\n\t\tcase 101:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 6.0;\n\t\t\tbuilding_cell_seed = 29.0;\n\t\t\tbreak;\n\t\tcase 106:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 4.0;\n\t\t\tbuilding_cell_seed = 37.0;\n\t\t\tbreak;\n\t\tcase 108:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 5.0;\n\t\t\tbuilding_cell_seed = 43.0;\n\t\t\tbreak;\n\t\tcase 111:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 2.6;\n\t\t\tbuilding_cell_seed = 61.0;\n\t\t\tbreak;\n\t\tcase 112:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 3.2;\n\t\t\tbuilding_cell_seed = 71.0;\n\t\t\tbreak;\n\t\tcase 113:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 5.5;\n\t\t\tbuilding_cell_seed = 83.0;\n\t\t\tbreak;\n\t\tcase 122:\n\t\t\tbuilding_cell_pixel = pixel * vec2(0.6, 1.2);\n\t\t\tbuilding_cell_size = 3.5;\n\t\t\tbuilding_cell_seed = 97.0;\n\t\t\tbreak;\n\t\tcase 126:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 4.0;\n\t\t\tbuilding_cell_seed = 113.0;\n\t\t\tbreak;\n\t\tdefault: needs_building_cell = false; break;\n\t}\n\tvec3 shared_building_cell = vec3(0.0);\n\tif (needs_building_cell) {\n\t\tshared_building_cell = cell_field(building_cell_pixel, building_cell_size, building_cell_seed);\n\t}\n\n#endif", "\tvec3 shared_building_cell = compact_cell;"],
	["", "vec4 apply_building_finish(vec4 colour, int id, vec2 pixel, BuildGeometry g, float condition) {", "vec4 apply_building_finish(vec4 colour, int id, vec2 pixel, BuildGeometry g, float condition, vec3 compact_cell, out bool burn_finish) {"],
	["apply_building_finish", "\tbool burn_finish = false;", "\tburn_finish = false;"],
	["apply_building_finish", "\tif (burn_finish) colour = apply_burn(colour, pixel, condition);\n", ""],
	["", "vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition\n) {", "vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition,\n\tvec3 compact_cell\n) {"],
	["apply_material_flair", "vec3 leaf_cell = cell_field(pixel + sway, 2.7, 5.0);", "vec3 leaf_cell = compact_cell;"],
	["", "vec4 apply_structured_fill(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tivec4 neighbours,\n\tvec4 extent,\n\tfloat condition\n) {", "vec4 apply_structured_fill(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tivec4 neighbours,\n\tvec4 extent,\n\tfloat condition,\n\tout bool burn_finish\n) {"],
	["apply_structured_fill", "\tbool burn_finish = false;", "\tburn_finish = false;"],
	["apply_structured_fill", "\tif (burn_finish) colour = apply_burn(colour, pixel, condition);\n", ""],
	["material_colour", "\t\t// These material families dispatch by ID before the legacy flair switch.", "\t\t// One unchanged search expansion, selected by the original dispatch guards.\n\t\tbool ordinary_flair = !building && (flair != 0 || local_finish_only)\n\t\t\t\t&& (!structured || structured_ordinary_flair(material_id, extent));\n\t\tbool compact_cell_needed = false;\n\t\tvec2 compact_cell_pixel = world_pixel;\n\t\tfloat compact_cell_size = 1.0;\n\t\tfloat compact_cell_seed = 0.0;\n\t\tif (building) {\n\t\t\tcompact_cell_needed = true;\n\t\tswitch (material_id) {\n\t\t\tcase 90:\n\t\t\t\tcompact_cell_pixel = world_pixel * vec2(1.0, 1.6);\n\t\t\t\tcompact_cell_size = 3.4;\n\t\t\t\tcompact_cell_seed = 17.0;\n\t\t\t\tbreak;\n\t\t\tcase 101:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 6.0;\n\t\t\t\tcompact_cell_seed = 29.0;\n\t\t\t\tbreak;\n\t\t\tcase 106:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 4.0;\n\t\t\t\tcompact_cell_seed = 37.0;\n\t\t\t\tbreak;\n\t\t\tcase 108:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 5.0;\n\t\t\t\tcompact_cell_seed = 43.0;\n\t\t\t\tbreak;\n\t\t\tcase 111:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 2.6;\n\t\t\t\tcompact_cell_seed = 61.0;\n\t\t\t\tbreak;\n\t\t\tcase 112:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 3.2;\n\t\t\t\tcompact_cell_seed = 71.0;\n\t\t\t\tbreak;\n\t\t\tcase 113:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 5.5;\n\t\t\t\tcompact_cell_seed = 83.0;\n\t\t\t\tbreak;\n\t\t\tcase 122:\n\t\t\t\tcompact_cell_pixel = world_pixel * vec2(0.6, 1.2);\n\t\t\t\tcompact_cell_size = 3.5;\n\t\t\t\tcompact_cell_seed = 97.0;\n\t\t\t\tbreak;\n\t\t\tcase 126:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 4.0;\n\t\t\t\tcompact_cell_seed = 113.0;\n\t\t\t\tbreak;\n\t\t\tdefault: compact_cell_needed = false; break;\n\t\t}\n\t\t} else if (ordinary_flair && flair == 47) {\n\t\t\tfloat t = presentation_time();\n\t\t\tvec2 sway = vec2(sin(t * 0.9 + world_pixel.y * 0.35) * 0.35, 0.0);\n\t\t\tcompact_cell_pixel = world_pixel + sway;\n\t\t\tcompact_cell_size = 2.7;\n\t\t\tcompact_cell_seed = 5.0;\n\t\t\tcompact_cell_needed = true;\n\t\t}\n\t\tvec3 compact_cell = vec3(0.0);\n\t\tif (compact_cell_needed) {\n\t\t\tcompact_cell = cell_field(compact_cell_pixel, compact_cell_size, compact_cell_seed);\n\t\t}\n\t\tbool compact_burn = false;\n\t\t// These material families dispatch by ID before the legacy flair switch."],
	["material_colour", "if (!building && (flair != 0 || local_finish_only)\n\t\t\t\t&& (!structured || structured_ordinary_flair(material_id, extent))) {", "if (ordinary_flair) {"],
	["material_colour", "colour = apply_material_flair(colour, material_id, flair, world_pixel, condition);", "colour = apply_material_flair(colour, material_id, flair, world_pixel, condition, compact_cell);"],
	["material_colour", "colour = apply_building_finish(colour, material_id, world_pixel, geometry, condition);", "colour = apply_building_finish(colour, material_id, world_pixel, geometry, condition, compact_cell, compact_burn);"],
	["material_colour", "colour, material_id, flair, world_pixel, neighbours, extent, condition);", "colour, material_id, flair, world_pixel, neighbours, extent, condition, compact_burn);"],
	["material_colour", "\t\tif (material_id != 0 && !local_finish_only) {", "\t\tif (compact_burn) colour = apply_burn(colour, world_pixel, condition);\n\t\tif (material_id != 0 && !local_finish_only) {"],
]


static func transform(source: String, absent: int) -> String:
	if absent != 30 or source.sha256_text() != Domain.SOURCE_SHA256: return ""
	var result: String = Domain.transform(source, absent)
	if result.sha256_text() != DOMAIN30_SHA256: return ""
	for rewrite: Array in REWRITES:
		var function: String = rewrite[0]
		var before: String = rewrite[1]
		var after: String = rewrite[2]
		if function.is_empty():
			if result.count(before) != 1: return ""
			result = result.replace(before, after)
		else:
			var span: Vector2i = Domain.body_range(result, function)
			if span.x < 0 or span.y <= span.x: return ""
			var body: String = result.substr(span.x, span.y - span.x)
			if body.count(before) != 1: return ""
			result = result.substr(0, span.x) + body.replace(before, after) + result.substr(span.y)
	return result


## Separate sealed successor: factor only eight pure swirl calls, never colour
## arithmetic or the enclosing ordinary-flair dispatch. The original constructor
## above remains byte-identical and keeps its own cache identity.
const CONSTRUCTION_V2 := "compact-v2"
const COMPACT_V1_SHA256 := "6804cdc18d628362363a09d04aa71177528e9783dc6e57aeaa59d1c21f573e17"
const COMPACT_V2_SHA256 := "107baf8ecb9f366fd8e5132352f469c496d6e1a468ec10db7547b12f9af37a63"
const SWIRL_REWRITES: Array = [
	["vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition,\n\tvec3 compact_cell\n) {\n", "vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition,\n\tvec3 compact_cell\n) {\n\t// Two unchanged pure flow-field calls cover the original six exclusive\n\t// flair arms. Their colour expressions and ordinary-flair entry guard stay\n\t// in place; unused fields are never evaluated.\n\tint compact_swirl_count = 0;\n\tvec2 compact_swirl_pixel_a = pixel;\n\tvec2 compact_swirl_pixel_b = pixel;\n\tfloat compact_swirl_speed_a = 0.0;\n\tfloat compact_swirl_speed_b = 0.0;\n\tswitch (flair) {\n\t\tcase 13:\n\t\t\tcompact_swirl_pixel_a = pixel / 9.0;\n\t\t\tcompact_swirl_speed_a = OIL_WAVE_RATE * 2.2;\n\t\t\tcompact_swirl_pixel_b = pixel / 4.0 + vec2(7.7, 2.9);\n\t\t\tcompact_swirl_speed_b = OIL_WAVE_RATE * 3.6;\n\t\t\tcompact_swirl_count = 2;\n\t\t\tbreak;\n\t\tcase 29:\n\t\t\tcompact_swirl_pixel_a = pixel / 9.0;\n\t\t\tcompact_swirl_speed_a = 0.11;\n\t\t\tcompact_swirl_count = 1;\n\t\t\tbreak;\n\t\tcase 39: {\n\t\t\tfloat speed = material_id == 12 ? 0.18 : 0.095;\n\t\t\tcompact_swirl_pixel_a = pixel / 6.5;\n\t\t\tcompact_swirl_speed_a = speed * 1.6;\n\t\t\tcompact_swirl_count = 1;\n\t\t\tbreak;\n\t\t}\n\t\tcase 40:\n\t\t\tcompact_swirl_pixel_a = pixel / 8.0;\n\t\t\tcompact_swirl_speed_a = 0.16;\n\t\t\tcompact_swirl_pixel_b = pixel / 3.5 + vec2(3.3, 8.1);\n\t\t\tcompact_swirl_speed_b = 0.27;\n\t\t\tcompact_swirl_count = 2;\n\t\t\tbreak;\n\t\tcase 43:\n\t\t\tcompact_swirl_pixel_a = pixel / 11.0;\n\t\t\tcompact_swirl_speed_a = 0.045;\n\t\t\tcompact_swirl_count = 1;\n\t\t\tbreak;\n\t\tcase 44:\n\t\t\tcompact_swirl_pixel_a = pixel / 8.0;\n\t\t\tcompact_swirl_speed_a = 0.05;\n\t\t\tcompact_swirl_count = 1;\n\t\t\tbreak;\n\t}\n\tfloat compact_swirl_a = 0.0;\n\tfloat compact_swirl_b = 0.0;\n\tif (compact_swirl_count > 0) {\n\t\tfloat compact_swirl_time = presentation_time();\n\t\tcompact_swirl_a = swirl_field(compact_swirl_pixel_a, compact_swirl_time, compact_swirl_speed_a);\n\t\tif (compact_swirl_count > 1) {\n\t\t\tcompact_swirl_b = swirl_field(compact_swirl_pixel_b, compact_swirl_time, compact_swirl_speed_b);\n\t\t}\n\t}\n"],
	["swirl_field(pixel / 9.0, t, OIL_WAVE_RATE * 2.2)", "compact_swirl_a"],
	["swirl_field(pixel / 4.0 + vec2(7.7, 2.9), t, OIL_WAVE_RATE * 3.6)", "compact_swirl_b"],
	["swirl_field(pixel / 9.0, presentation_time(), 0.11)", "compact_swirl_a"],
	["swirl_field(pixel / 6.5, presentation_time(), speed * 1.6)", "compact_swirl_a"],
	["swirl_field(pixel / 8.0, t, 0.16)", "compact_swirl_a"],
	["swirl_field(pixel / 3.5 + vec2(3.3, 8.1), t, 0.27)", "compact_swirl_b"],
	["swirl_field(pixel / 11.0, presentation_time(), 0.045)", "compact_swirl_a"],
	["swirl_field(pixel / 8.0, presentation_time(), 0.05)", "compact_swirl_a"],
]


static func transform_v2(source: String, absent: int) -> String:
	var result: String = transform(source, absent)
	if result.sha256_text() != COMPACT_V1_SHA256: return ""
	for rewrite: Array in SWIRL_REWRITES:
		var before: String = rewrite[0]
		var after: String = rewrite[1]
		if result.count(before) != 1: return ""
		result = result.replace(before, after)
	return result if result.sha256_text() == COMPACT_V2_SHA256 else ""
