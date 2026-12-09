extends RefCounted

# Palette particles only. Emission LUTs and persistent vapour keep their own
# independent proofs. Old native runtimes or unknown image formats fall back.
var valid := false
var sources := Rect2i()
var extent := Vector2i()
var requested := OS.get_environment("CYBERSAND_PARTICLE_BOUNDS") != "0"

func _classify(plane: Image) -> PackedInt32Array:
	if not requested or plane == null or plane.is_empty() or plane.has_mipmaps() \
			or plane.get_format() not in [Image.FORMAT_R8, Image.FORMAT_RG8] \
			or not ClassDB.class_exists("CyberNativeCellWorld") \
			or not ClassDB.class_has_method("CyberNativeCellWorld", "presentation_particle_bounds"):
		return PackedInt32Array()
	var channels := 2 if plane.get_format() == Image.FORMAT_RG8 else 1
	var result: Variant = ClassDB.class_call_static("CyberNativeCellWorld", \
		"presentation_particle_bounds", plane.get_data(), plane.get_size(), channels)
	if not result is PackedInt32Array or result.size() != 4:
		return PackedInt32Array()
	if result[0] < 0 or result[1] < 0 or result[2] < result[0] or result[3] < result[1] \
			or result[2] > plane.get_width() or result[3] > plane.get_height():
		return PackedInt32Array()
	return result

func reset(plane: Image) -> void:
	valid = false
	sources = Rect2i()
	extent = Vector2i()
	var bounds := _classify(plane)
	if bounds.is_empty(): return
	extent = plane.get_size()
	sources = Rect2i(bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1])
	valid = true

func patch(plane: Image, area: Rect2i) -> void:
	if not valid: return
	if not requested or plane == null or not area.has_area() or plane.has_mipmaps() \
			or plane.get_format() not in [Image.FORMAT_R8, Image.FORMAT_RG8] \
			or plane.get_size() != area.size or not Rect2i(Vector2i(), extent).encloses(area):
		valid = false
		return
	# Existing bounds already include all possible replacement sources here.
	if sources.has_area() and sources.encloses(area): return
	var bounds := _classify(plane)
	if bounds.is_empty():
		valid = false
		return
	var found := Rect2i(area.position + Vector2i(bounds[0], bounds[1]),
		Vector2i(bounds[2] - bounds[0], bounds[3] - bounds[1]))
	if found.has_area(): sources = sources.merge(found) if sources.has_area() else found

func bind(material: ShaderMaterial) -> void:
	material.set_shader_parameter("particle_sources_absent", valid and not sources.has_area())
	material.set_shader_parameter("particle_bounds_valid", valid and sources.has_area())
	material.set_shader_parameter("particle_source_bounds", Vector4(
		sources.position.x, sources.position.y, sources.end.x, sources.end.y))
