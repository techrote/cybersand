extends RefCounted
## Standalone diagnostic adapter. No Main, publication or reuse ownership.
## The original cache helper retains its B control materials. Only drawables
## receive these two components, after every original binding update.

var records: Array[Dictionary] = []
var components: Array[Shader] = []
var error := ""

func initialize(programs: Array[Shader]) -> bool:
	if programs.size() != 2 or programs[0] == null or programs[1] == null:
		error = "exactly two complete-pair components required"
		return false
	components = programs
	return true

func attach(label: String, viewport: SubViewport, drawable: TextureRect,
		control: ShaderMaterial) -> bool:
	if components.size() != 2 or drawable.get_parent() != viewport or control == null:
		error = "invalid pair target: " + label
		return false
	for record: Dictionary in records:
		if record.drawable == drawable or record.label == label:
			error = "duplicate pair target: " + label
			return false
	var companion := TextureRect.new()
	companion.name = "CompletePaletteComplement"
	companion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var first := ShaderMaterial.new()
	first.shader = components[0]
	var second := ShaderMaterial.new()
	second.shader = components[1]
	drawable.material = first
	companion.material = second
	viewport.add_child(companion)
	viewport.move_child(companion, drawable.get_index() + 1)
	records.append({"label": label, "viewport": viewport, "drawable": drawable,
		"companion": companion, "control": control, "materials": [first, second]})
	return true

func synchronize() -> bool:
	error = ""
	for record: Dictionary in records:
		var original: TextureRect = record.drawable
		var companion: TextureRect = record.companion
		var control: ShaderMaterial = record.control
		if not is_instance_valid(original) or not is_instance_valid(companion) \
				or control.shader == null or original.get_parent() != companion.get_parent() \
				or companion.get_index() != original.get_index() + 1:
			error = "pair topology changed: " + str(record.label)
			return false
		# This probe owns plain, axis-aligned TextureRects. Reject unsupported
		# transforms rather than claiming a generic CanvasItem mirror contract.
		if original.rotation != 0.0 or original.scale != Vector2.ONE \
				or original.pivot_offset != Vector2.ZERO or original.use_parent_material:
			error = "unsupported diagnostic geometry: " + str(record.label)
			return false
		companion.position = original.position
		companion.size = original.size
		companion.expand_mode = original.expand_mode
		companion.stretch_mode = original.stretch_mode
		companion.flip_h = original.flip_h
		companion.flip_v = original.flip_v
		companion.texture_filter = original.texture_filter
		companion.texture_repeat = original.texture_repeat
		companion.modulate = original.modulate
		companion.self_modulate = original.self_modulate
		companion.clip_contents = original.clip_contents
		companion.visible = original.visible
		companion.z_index = original.z_index
		companion.z_as_relative = original.z_as_relative
		companion.texture = original.texture
		for index: int in range(2):
			var material: ShaderMaterial = record.materials[index]
			if material.shader != components[index]:
				error = "component replaced: " + str(record.label)
				return false
			for info: Dictionary in control.shader.get_shader_uniform_list():
				var uniform := StringName(info.get("name", ""))
				if not str(uniform).is_empty():
					material.set_shader_parameter(uniform, control.get_shader_parameter(uniform))
		if original.material != record.materials[0] or companion.material != record.materials[1]:
			error = "drawable material replaced: " + str(record.label)
			return false
	return true

func inventory() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for record: Dictionary in records:
		var original: TextureRect = record.drawable
		var companion: TextureRect = record.companion
		var control: ShaderMaterial = record.control
		var values_equal := true
		for info: Dictionary in control.shader.get_shader_uniform_list():
			var uniform := StringName(info.get("name", ""))
			if str(uniform).is_empty(): continue
			for material: ShaderMaterial in record.materials:
				if material.get_shader_parameter(uniform) != control.get_shader_parameter(uniform):
					values_equal = false
		result.append({"target": record.label,
			"viewport_size": [record.viewport.size.x, record.viewport.size.y],
			"update_mode": record.viewport.render_target_update_mode,
			"drawable_count": 2, "adjacent": companion.get_index() == original.get_index() + 1,
			"same_texture": companion.texture == original.texture,
			"texture_bound": original.texture != null,
			"same_geometry": companion.size == original.size and companion.position == original.position,
			"same_uniform_values": values_equal,
			"component_sha256": [components[0].code.sha256_text(), components[1].code.sha256_text()],
			"control_shader_sha256": control.shader.code.sha256_text(),
			"control_material_attached": original.material == control or companion.material == control})
	return result
