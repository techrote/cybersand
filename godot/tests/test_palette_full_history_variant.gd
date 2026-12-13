extends SceneTree
## Compilation boundary and resource custody; pixel populations run separately.
const Palette = preload("res://shaders/material_palette.gdshader")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Cache = preload("res://scripts/palette_presentation_cache.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func names(shader: Shader) -> Array[StringName]:
	var result: Array[StringName] = []
	for info: Dictionary in shader.get_shader_uniform_list():
		result.append(StringName(info.get("name", "")))
	return result

func _initialize() -> void:
	var ordinary: Shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var full: Shader = Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	check(ordinary != full, "experimental transport has a distinct program")
	check(Selector.palette_for_driver(Palette, "opengl3") == Palette
		and Selector.full_history_for_driver(Palette, "opengl3") == Palette,
		"native OpenGL keeps its original resource in both contracts")
	for name: StringName in names(ordinary):
		check(not str(name).begins_with("palette_side_"), "ordinary ANGLE must not compile side uniform: " + str(name))
	for name: StringName in names(Palette):
		check(not str(name).begins_with("palette_side_"), "native OpenGL must not compile side uniform: " + str(name))
	for name: StringName in [&"palette_side_write_enabled", &"palette_side_read_enabled",
		&"palette_side_current_texture", &"palette_side_previous_texture", &"palette_side_storage_size_px"]:
		check(names(full).has(name), "explicit transport ABI missing: " + str(name))
	check(Selector.full_history_for_driver(ordinary, Selector.ANGLE_DRIVER_NAME) == full
		and Selector.full_history_for_driver(full, Selector.ANGLE_DRIVER_NAME) == full,
		"explicit consumers share one program without stacked prefixes")
	check(Selector.palette_for_driver(full, Selector.ANGLE_DRIVER_NAME) == ordinary
		and Selector.palette_for_driver(full, "opengl3") == Palette,
		"ordinary/native reselection resolves the original source")
	var normal_cache := Cache.new()
	var experimental_cache := Cache.new()
	experimental_cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
	check(normal_cache.shader_for_contract(ordinary) == ordinary, "ordinary helper retains selected resource")
	check(experimental_cache.shader_for_contract(ordinary) == full, "only explicit helper contract selects transport")
	check(normal_cache.shader_for_contract(full) == ordinary, "opting out restores ordinary program")
	check(experimental_cache.shader_for_contract(Palette) == Palette, "helper preserves native OpenGL semantics")
	var identity: Dictionary = Selector.provenance(full)
	check(identity.variant == "angle_full_history_transport" and identity.full_history_transport
		and identity.source_bound and identity.source_file_bound,
		"experimental variant requires exact source/file custody")
	check(not Selector.provenance(ordinary).full_history_transport, "ordinary provenance cannot claim transport")
	var editable := Shader.new()
	editable.code = Palette.code
	var first: Shader = Selector.full_history_for_driver(editable, Selector.ANGLE_DRIVER_NAME)
	check(first != full and Selector.source_shader(first) == editable, "equal bytes cannot steal another source resource")
	var editable_ordinary: Shader = Selector.palette_for_driver(editable, Selector.ANGLE_DRIVER_NAME)
	check(experimental_cache.shader_for_contract(editable_ordinary) == first
		and normal_cache.shader_for_contract(first) == editable_ordinary,
		"helper contract changes preserve the caller's source-resource custody")
	editable.code += "\n// independently edited source\n"
	check(not Selector.provenance(first).source_bound, "source edits invalidate previous experimental variant")
	var helper_refreshed: Shader = experimental_cache.shader_for_contract(editable_ordinary)
	var helper_ordinary: Shader = normal_cache.shader_for_contract(first)
	check(Selector.source_shader(helper_refreshed) == editable
		and Selector.provenance(helper_refreshed).source_bound,
		"helper upgrade refreshes a stale selected variant without discarding edited source")
	check(Selector.source_shader(helper_ordinary) == editable
		and Selector.provenance(helper_ordinary).source_bound,
		"helper downgrade refreshes a stale transport without discarding edited source")
	var refreshed: Shader = Selector.full_history_for_driver(first, Selector.ANGLE_DRIVER_NAME)
	check(refreshed != first and Selector.provenance(refreshed).source_bound, "edited source gets a new bound variant")
	refreshed.code += "\n// caller-mutated experimental variant\n"
	check(not Selector.provenance(refreshed).source_bound, "variant edits invalidate custody")
	var repaired: Shader = Selector.full_history_for_driver(refreshed, Selector.ANGLE_DRIVER_NAME)
	check(repaired != refreshed and Selector.provenance(repaired).source_bound, "mutated variant is not reused")
	var stale_material := ShaderMaterial.new()
	stale_material.shader = repaired
	stale_material.set_shader_parameter("palette_side_read_enabled", true)
	stale_material.set_shader_parameter("palette_side_write_enabled", true)
	experimental_cache.source = stale_material
	experimental_cache.disable("edited_source_no_longer_admitted")
	check(stale_material.get_shader_parameter("palette_side_read_enabled") == false
		and stale_material.get_shader_parameter("palette_side_write_enabled") == false,
		"source edits cannot leave stale side sampling enabled after retirement")
	stale_material.set_shader_parameter("palette_side_read_enabled", true)
	stale_material.set_shader_parameter("palette_side_write_enabled", true)
	repaired.code += "\n// caller-mutated transport is no longer admitted\n"
	experimental_cache.disable("edited_variant_no_longer_admitted")
	check(stale_material.get_shader_parameter("palette_side_read_enabled") == false
		and stale_material.get_shader_parameter("palette_side_write_enabled") == false,
		"variant edits cannot leave stale side sampling enabled after retirement")
	repaired.code = repaired.code.replace("#define CYBER_BOUNDED_CROSSFADE\n", "#define CYBER_BOUNDED_CROSSFADE 1\n")
	stale_material.set_shader_parameter("palette_side_read_enabled", true)
	stale_material.set_shader_parameter("palette_side_write_enabled", true)
	experimental_cache.disable("edited_macro_header_no_longer_admitted")
	check(stale_material.get_shader_parameter("palette_side_read_enabled") == false
		and stale_material.get_shader_parameter("palette_side_write_enabled") == false,
		"equivalent macro-header edits retire the actual side ABI without exact-prefix admission")
	var ordinary_material := ShaderMaterial.new()
	ordinary_material.shader = ordinary
	normal_cache.source = ordinary_material
	normal_cache.disable("ordinary_has_no_side_abi")
	check(ordinary_material.get_shader_parameter("palette_side_read_enabled") == null
		and ordinary_material.get_shader_parameter("palette_side_write_enabled") == null,
		"ordinary retirement does not add unknown side parameters")
	var downgrade := Cache.new()
	var dummy_viewport := SubViewport.new()
	downgrade.viewport = dummy_viewport
	downgrade._destination_viewport = dummy_viewport
	var cell_image := Image.create(1, 1, false, Image.FORMAT_RG8)
	var cell_texture := ImageTexture.create_from_image(cell_image)
	var downgraded_material := ShaderMaterial.new()
	downgraded_material.shader = full
	downgraded_material.set_shader_parameter("palette_side_read_enabled", true)
	downgraded_material.set_shader_parameter("palette_side_write_enabled", true)
	downgraded_material.set_shader_parameter("snapshot_blend", 0.375)
	downgraded_material.set_shader_parameter("current_world_texture", cell_texture)
	downgrade.update(downgraded_material, cell_texture, Vector2(1, 1), Vector2.ZERO, Vector2(10, 10))
	check(downgraded_material.shader == ordinary
		and downgraded_material.get_shader_parameter("palette_side_read_enabled") == false
		and downgraded_material.get_shader_parameter("palette_side_write_enabled") == false,
		"actual helper downgrade retires old side ABI before replacing the shader")
	check(downgraded_material.get_shader_parameter("snapshot_blend") == 0.375
		and downgraded_material.get_shader_parameter("current_world_texture") == cell_texture,
		"contract shader replacement retains common scalar and texture parameters")
	dummy_viewport.free()
	for transport: bool in [false, true]:
		var owner_source := Shader.new()
		owner_source.code = Palette.code
		var other_source := Shader.new()
		other_source.code = Palette.code
		var owned: Shader = Selector.full_history_for_driver(owner_source, Selector.ANGLE_DRIVER_NAME) if transport else Selector.palette_for_driver(owner_source, Selector.ANGLE_DRIVER_NAME)
		for mutation: String in ["retarget", "remove", "wrong_type"]:
			if mutation == "retarget": owned.set_meta(Selector.SOURCE_META, other_source)
			elif mutation == "remove": owned.remove_meta(Selector.SOURCE_META)
			else: owned.set_meta(Selector.SOURCE_META, 123)
			var replacement: Shader = Selector.full_history_for_driver(owner_source, Selector.ANGLE_DRIVER_NAME) if transport else Selector.palette_for_driver(owner_source, Selector.ANGLE_DRIVER_NAME)
			check(replacement != owned and Selector.source_shader(replacement) == owner_source,
				"cache hit must reject mutated source metadata: " + str(transport) + "/" + mutation)
			owned = replacement
		var unbound := Shader.new()
		unbound.code = owned.code
		for malformed: Variant in [null, 123]:
			if malformed == null:
				if unbound.has_meta(Selector.SOURCE_META): unbound.remove_meta(Selector.SOURCE_META)
			else: unbound.set_meta(Selector.SOURCE_META, malformed)
			check(Selector.full_history_for_driver(unbound, Selector.ANGLE_DRIVER_NAME) == unbound
				and Selector.palette_for_driver(unbound, Selector.ANGLE_DRIVER_NAME) == unbound,
				"direct malformed selected request does not stack prefixes or steal source")
			check(normal_cache.shader_for_contract(unbound) == unbound
				and experimental_cache.shader_for_contract(unbound) == unbound
				and not Selector.provenance(unbound).source_bound,
				"helper preserves unbound selected caller for refusal without canonical substitution")
			var unbound_material := ShaderMaterial.new()
			unbound_material.shader = unbound
			experimental_cache.source = unbound_material
			check(not experimental_cache._bind_shader(), "unbound selected program cannot enter the experimental cache")
	print("PALETTE_FULL_HISTORY_VARIANT_TEST ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
