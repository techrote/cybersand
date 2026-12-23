extends RefCounted

## Sealed construction for the explicit 010 compact programme30.
## Canonical shader, original domain constructors and numerical expressions stay
## unchanged. Complete current/previous ownership proves132–197 absent. Only
## impossible dispatch arms and duplicate mutually exclusive pure expansions are
## removed. Literal rewrites fail closed if their expected source changes.
const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const CONSTRUCTION := "compact-v1"
const DOMAIN30_SHA256 := "145429c234c72ca1dc1b243a2e28fef6f56984719772a8e2b9ac1e060b4d7e92"
const REWRITES: Array = [
	["", "bool local_finish_only = material_id >= 132 && material_id <= 197;", "bool local_finish_only = false;"],
	["apply_material_flair", "\tif (material_id >= 167 && material_id <= 197) {\n\t\tcolour = apply_megaflora_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 161 && material_id <= 166) {\n\t\tcolour = apply_laboratory_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 132 && material_id <= 149) {\n\t\tcolour = apply_exotic_material_finish(colour, material_id, pixel, condition);\n\t} else\n\tif (material_id >= 150 && material_id <= 160) {\n\t\tcolour = apply_living_material_finish(colour, material_id, pixel, condition);\n\t} else\n", ""],
	["apply_building_finish", "#ifdef CYBER_BOUNDED_CROSSFADE\n\t// One search expansion with the exact selected branch's arguments.\n\tbool needs_building_cell = true;\n\tvec2 building_cell_pixel = pixel;\n\tfloat building_cell_size = 1.0;\n\tfloat building_cell_seed = 0.0;\n\tswitch (id) {\n\t\tcase 90:\n\t\t\tbuilding_cell_pixel = pixel * vec2(1.0, 1.6);\n\t\t\tbuilding_cell_size = 3.4;\n\t\t\tbuilding_cell_seed = 17.0;\n\t\t\tbreak;\n\t\tcase 101:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 6.0;\n\t\t\tbuilding_cell_seed = 29.0;\n\t\t\tbreak;\n\t\tcase 106:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 4.0;\n\t\t\tbuilding_cell_seed = 37.0;\n\t\t\tbreak;\n\t\tcase 108:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 5.0;\n\t\t\tbuilding_cell_seed = 43.0;\n\t\t\tbreak;\n\t\tcase 111:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 2.6;\n\t\t\tbuilding_cell_seed = 61.0;\n\t\t\tbreak;\n\t\tcase 112:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 3.2;\n\t\t\tbuilding_cell_seed = 71.0;\n\t\t\tbreak;\n\t\tcase 113:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 5.5;\n\t\t\tbuilding_cell_seed = 83.0;\n\t\t\tbreak;\n\t\tcase 122:\n\t\t\tbuilding_cell_pixel = pixel * vec2(0.6, 1.2);\n\t\t\tbuilding_cell_size = 3.5;\n\t\t\tbuilding_cell_seed = 97.0;\n\t\t\tbreak;\n\t\tcase 126:\n\t\t\tbuilding_cell_pixel = pixel;\n\t\t\tbuilding_cell_size = 4.0;\n\t\t\tbuilding_cell_seed = 113.0;\n\t\t\tbreak;\n\t\tdefault: needs_building_cell = false; break;\n\t}\n\tvec3 shared_building_cell = vec3(0.0);\n\tif (needs_building_cell) {\n\t\tshared_building_cell = cell_field(building_cell_pixel, building_cell_size, building_cell_seed);\n\t}\n\n#endif", "\tvec3 shared_building_cell = compact_cell;"],
	["", "vec4 apply_building_finish(vec4 colour, int id, vec2 pixel, BuildGeometry g, float condition) {", "vec4 apply_building_finish(vec4 colour, int id, vec2 pixel, BuildGeometry g, float condition, vec3 compact_cell, out bool burn_finish) {"],
	["apply_building_finish", "\tbool burn_finish = false;", "\tburn_finish = false;"],
	["apply_building_finish", "\tif (burn_finish) colour = apply_burn(colour, id, pixel, condition);\n", ""],
	["", "vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition\n) {", "vec4 apply_material_flair(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tfloat condition,\n\tvec3 compact_cell\n) {"],
	["apply_material_flair", "vec3 leaf_cell = cell_field(pixel + sway, 2.7, 5.0);", "vec3 leaf_cell = compact_cell;"],
	["", "vec4 apply_structured_fill(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tivec4 neighbours,\n\tvec4 extent,\n\tfloat condition\n) {", "vec4 apply_structured_fill(\n\tvec4 colour,\n\tint material_id,\n\tint flair,\n\tvec2 pixel,\n\tivec4 neighbours,\n\tvec4 extent,\n\tfloat condition,\n\tout bool burn_finish\n) {"],
	["apply_structured_fill", "\tbool burn_finish = false;", "\tburn_finish = false;"],
	["apply_structured_fill", "\tif (burn_finish) colour = apply_burn(colour, material_id, pixel, condition);\n", ""],
	["material_colour", "\t\t// These material families dispatch by ID before the legacy flair switch.", "\t\t// One unchanged search expansion, selected by the original dispatch guards.\n\t\tbool ordinary_flair = !building && (flair != 0 || local_finish_only)\n\t\t\t\t&& (!structured || structured_ordinary_flair(material_id, extent));\n\t\tbool compact_cell_needed = false;\n\t\tvec2 compact_cell_pixel = world_pixel;\n\t\tfloat compact_cell_size = 1.0;\n\t\tfloat compact_cell_seed = 0.0;\n\t\tif (building) {\n\t\t\tcompact_cell_needed = true;\n\t\tswitch (material_id) {\n\t\t\tcase 90:\n\t\t\t\tcompact_cell_pixel = world_pixel * vec2(1.0, 1.6);\n\t\t\t\tcompact_cell_size = 3.4;\n\t\t\t\tcompact_cell_seed = 17.0;\n\t\t\t\tbreak;\n\t\t\tcase 101:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 6.0;\n\t\t\t\tcompact_cell_seed = 29.0;\n\t\t\t\tbreak;\n\t\t\tcase 106:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 4.0;\n\t\t\t\tcompact_cell_seed = 37.0;\n\t\t\t\tbreak;\n\t\t\tcase 108:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 5.0;\n\t\t\t\tcompact_cell_seed = 43.0;\n\t\t\t\tbreak;\n\t\t\tcase 111:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 2.6;\n\t\t\t\tcompact_cell_seed = 61.0;\n\t\t\t\tbreak;\n\t\t\tcase 112:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 3.2;\n\t\t\t\tcompact_cell_seed = 71.0;\n\t\t\t\tbreak;\n\t\t\tcase 113:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 5.5;\n\t\t\t\tcompact_cell_seed = 83.0;\n\t\t\t\tbreak;\n\t\t\tcase 122:\n\t\t\t\tcompact_cell_pixel = world_pixel * vec2(0.6, 1.2);\n\t\t\t\tcompact_cell_size = 3.5;\n\t\t\t\tcompact_cell_seed = 97.0;\n\t\t\t\tbreak;\n\t\t\tcase 126:\n\t\t\t\tcompact_cell_pixel = world_pixel;\n\t\t\t\tcompact_cell_size = 4.0;\n\t\t\t\tcompact_cell_seed = 113.0;\n\t\t\t\tbreak;\n\t\t\tdefault: compact_cell_needed = false; break;\n\t\t}\n\t\t} else if (ordinary_flair && flair == 47) {\n\t\t\tfloat t = presentation_time();\n\t\t\tvec2 sway = vec2(sin(t * 0.9 + world_pixel.y * 0.35) * 0.35, 0.0);\n\t\t\tcompact_cell_pixel = world_pixel + sway;\n\t\t\tcompact_cell_size = 2.7;\n\t\t\tcompact_cell_seed = 5.0;\n\t\t\tcompact_cell_needed = true;\n\t\t}\n\t\tvec3 compact_cell = vec3(0.0);\n\t\tif (compact_cell_needed) {\n\t\t\tcompact_cell = cell_field(compact_cell_pixel, compact_cell_size, compact_cell_seed);\n\t\t}\n\t\tbool compact_burn = false;\n\t\t// These material families dispatch by ID before the legacy flair switch."],
	["material_colour", "if (!building && (flair != 0 || local_finish_only)\n\t\t\t\t&& (!structured || structured_ordinary_flair(material_id, extent))) {", "if (ordinary_flair) {"],
	["material_colour", "colour = apply_material_flair(colour, material_id, flair, world_pixel, condition);", "colour = apply_material_flair(colour, material_id, flair, world_pixel, condition, compact_cell);"],
	["material_colour", "colour = apply_building_finish(colour, material_id, world_pixel, geometry, condition);", "colour = apply_building_finish(colour, material_id, world_pixel, geometry, condition, compact_cell, compact_burn);"],
	["material_colour", "colour, material_id, flair, world_pixel, neighbours, extent, condition);", "colour, material_id, flair, world_pixel, neighbours, extent, condition, compact_burn);"],
	["material_colour", "\t\tif (material_id != 0 && !local_finish_only) {", "\t\tif (compact_burn) colour = apply_burn(colour, material_id, world_pixel, condition);\n\t\tif (material_id != 0 && !local_finish_only) {"],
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
