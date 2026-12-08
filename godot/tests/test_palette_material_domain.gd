extends SceneTree

const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const Context = preload("res://tests/palette_qualification_context.gd")

var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("run")


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("PALETTE_MATERIAL_DOMAIN FAILED: ", message)


func mask(ids: Array) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(32)
	for id: int in ids: result[id >> 3] |= 1 << (id & 7)
	return result


func plane(ids: Array, channels: int = 2) -> Image:
	var data := PackedByteArray()
	for id: int in ids:
		data.append(id)
		if channels == 2: data.append(255 - id)
	return Image.create_from_data(ids.size(), 1, false, Image.FORMAT_RG8 if channels == 2 else Image.FORMAT_R8, data)


func run() -> void:
	Context.emit(get_script().resource_path, Palette)
	expect(Palette.code.sha256_text() == Domain.SOURCE_SHA256, "registered source changed")
	expect(Domain.absent_families(mask([0, 2, 3, 58])) == 31, "ordinary Workbench families")
	expect(Domain.absent_families(Domain.union(mask([0, 2]), mask([197]))) == 15, "previous-only family retained")
	expect(Domain.union(mask([2]), mask([3])) == mask([0, 2, 3]), "projected/outside Empty retained")
	expect(Domain.union(PackedByteArray(), mask([3])).is_empty(), "missing history cannot certify")
	expect(Domain.absent_families(PackedByteArray()) == 0, "invalid mask refuses")
	expect(Domain.transform(Palette.code + "\n", 31).is_empty(), "edited source refuses")
	expect(Domain.transform(Palette.code, 32).is_empty() and Domain.transform(Palette.code, -1).is_empty(), "invalid family bits refuse")
	expect(Domain.selection_policy("") == "startup", "default is measured startup population only")
	expect(Domain.selection_policy("0") == "off", "explicit0 preserves original complete rendering")
	expect(Domain.selection_policy("1") == "all", "explicit1 retains all-mask diagnostic")
	expect(Domain.selection_policy("true") == "off", "unknown environment cannot broaden selection")
	for absent: int in range(32):
		expect(Domain.policy_allows("startup", absent) == (absent == 31), "default mask policy %d" % absent)
		expect(Domain.policy_allows("all", absent) == (absent > 0), "diagnostic mask policy %d" % absent)
		expect(not Domain.policy_allows("off", absent), "explicit complete fallback %d" % absent)
	var semantic_variant := Selector.material_domain_for_driver(Palette, "opengl3_angle", 31)
	var semantic := Selector.provenance(semantic_variant)
	expect(semantic.variant == "angle_bounded_crossfade" and semantic.program_specialization == "material_domain"
		and semantic.absent_material_families == 31 and semantic.variant_sha256 == semantic_variant.code.sha256_text(),
		"original rendering contract and actual specialized program have separate truthful provenance")
	var generic := Selector.provenance(Selector.palette_for_driver(Palette, "opengl3_angle"))
	expect(generic.variant == "angle_bounded_crossfade" and generic.program_specialization == "none"
		and generic.absent_material_families == 0, "complete fallback provenance")
	for absent: int in range(1, 32):
		var transformed := Domain.transform(Palette.code, absent)
		expect(not transformed.is_empty(), "registered transform %d" % absent)
		for family: int in range(5):
			var original_range := Domain.body_range(Palette.code, Domain.FAMILIES[family][2])
			var target_range := Domain.body_range(transformed, Domain.FAMILIES[family][2])
			var expected_body: String = Domain.BODY_REPLACEMENT if absent & (1 << family) else Palette.code.substr(original_range.x, original_range.y-original_range.x)
			expect(transformed.substr(target_range.x, target_range.y-target_range.x) == expected_body, "whole family body %d/%d" % [absent, family])
		var restored := transformed
		# Reconstruct every changed body with its exact original bytes. Equality
		# proves no arithmetic, callsite, flair arm or external effect was edited.
		for family: int in range(4, -1, -1):
			if absent & (1 << family):
				var original_range := Domain.body_range(Palette.code, Domain.FAMILIES[family][2])
				var target_range := Domain.body_range(restored, Domain.FAMILIES[family][2])
				restored = restored.substr(0,target_range.x) + Palette.code.substr(original_range.x,original_range.y-original_range.x) + restored.substr(target_range.y)
		expect(restored == Palette.code, "all other bytes unchanged %d" % absent)
		var selected := Selector.material_domain_for_driver(Palette, "opengl3_angle", absent)
		expect(Selector.material_domain_identity(selected).get("absent_families", 0) == absent, "source custody %d" % absent)
		expect(Selector.material_domain_for_driver(selected, "opengl3_angle", absent) == selected, "resource sharing %d" % absent)
		expect(Selector.palette_for_driver(selected, "opengl3") == Palette, "native fallback %d" % absent)
	var edited := Shader.new()
	edited.code = Palette.code + "\n// edited resource\n"
	var ordinary := Selector.palette_for_driver(edited, "opengl3_angle")
	expect(Selector.material_domain_for_driver(edited, "opengl3_angle", 31) == ordinary, "custom source generic fallback")
	var independent := Shader.new()
	independent.code = Palette.code
	var independent_variant := Selector.material_domain_for_driver(independent, "opengl3_angle", 31)
	expect(Selector.source_shader(independent_variant) == independent, "same code does not steal resource custody")
	independent_variant.code += "\n// selected edit\n"
	expect(Selector.material_domain_identity(independent_variant).is_empty(), "selected mutation invalidates custody")
	var refreshed := Selector.material_domain_for_driver(independent_variant, "opengl3_angle", 31)
	expect(refreshed != independent_variant and not Selector.material_domain_identity(refreshed).is_empty(), "selected mutation reconstructs owned variant")
	independent.code += "\n// live source edit\n"
	expect(Selector.material_domain_identity(refreshed).is_empty(), "source mutation invalidates custody")
	var capped_sources: Array[Shader] = []
	for index: int in range(Selector.MAX_MATERIAL_DOMAIN_SOURCES):
		var extra_source := Shader.new()
		extra_source.code = Palette.code
		capped_sources.append(extra_source)
		var extra_variant := Selector.material_domain_for_driver(extra_source, "opengl3_angle", 31)
		if index == Selector.MAX_MATERIAL_DOMAIN_SOURCES - 1:
			expect(Selector.material_domain_identity(extra_variant).is_empty() and Selector.source_shader(extra_variant) == extra_source,
				"global source capacity falls back without stealing custody")
	expect(Selector._domain_by_source.size() == Selector.MAX_MATERIAL_DOMAIN_SOURCES, "source cache is bounded")

	var native_available := ClassDB.class_exists("CyberNativeCellWorld") and ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain")
	expect(native_available, "current native domain helper required for lifecycle controls")
	if native_available: test_certificate()
	print("PALETTE_MATERIAL_DOMAIN_RESULT ", JSON.stringify({"checks":checks,"failures":failures,"native_domain":native_available,
		"source_sha256":Palette.code.sha256_text(),"scope":"source transform and owned publication controls; not rendered pixels or cold startup"}))
	quit(1 if failures else 0)


func test_certificate() -> void:
	for channels: int in [1, 2]:
		var source := plane([0, 2, 3, 58], channels)
		expect(Certificate.classify(source) == mask([0, 2, 3, 58]), "actual native classifier R%d" % channels)
		var proof := Certificate.new()
		var current := proof.create_texture(source)
		var previous := proof.create_texture(source)
		expect(current != null and previous != null and current != previous, "two owned texture lifetimes")
		var material := ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		material.set_shader_parameter("current_world_texture", current)
		material.set_shader_parameter("previous_world_texture", previous)
		material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
		var drawable := TextureRect.new()
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drawable.texture = current
		drawable.material = material
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "complete pair admits")
		expect(proof.status().absent_families == 31, "initial absent families")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", "startup"), "default Workbench domain admits")
		# Caller mutation after queued upload cannot change the immutable payload.
		source.set_pixel(0, 0, Color(197.0/255.0, 0, 0))
		expect(proof.pair_domain(current, previous) == mask([0, 2, 3, 58]), "mutable CPU plane has no queued alias")
		expect(proof.publish(previous, plane([167, 168, 197, 58], channels)), "previous full update")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", "startup")
			and Selector.material_domain_identity(material.shader).is_empty(),
			"default previous-only family restores complete program before drawing")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle") and proof.status().absent_families == 15,
			"previous-only new family is retained before binding")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", "off")
			and Selector.material_domain_identity(material.shader).is_empty(), "runtime explicit off retires existing selected program")
		var foreign := ImageTexture.create_from_image(plane([0, 2, 3, 58], channels))
		material.set_shader_parameter("current_world_texture", foreign)
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle"), "foreign sampler alias refuses")
		expect(Selector.material_domain_identity(material.shader).is_empty(), "foreign alias restores generic")
		material.set_shader_parameter("current_world_texture", current)
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "valid pair rebinds")
		current.update(plane([81, 82, 83, 84], channels))
		expect(proof.pair_domain(current, previous).is_empty() and not proof.status().active,
			"external same-resource update revokes immediately")
		expect(Selector.material_domain_identity(material.shader).is_empty(), "external update restores generic immediately")
		expect(proof.publish(current, plane([0, 2, 3, 58], channels)), "owned full refresh recertifies")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "refresh admissible")
		current.set_size_override(Vector2i(9, 1))
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle"), "silent size override refuses")
		current.set_size_override(Vector2i(4, 1))
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "shape restoration retains actual proof")
		var custom_selected: Shader = material.shader
		custom_selected.code += "\n// caller's live selected-resource edit\n"
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") \
			and material.shader == custom_selected and material.shader.code.ends_with("// caller's live selected-resource edit\n"),
			"live selected shader edit is preserved as custom fallback")
		proof.retire()
		expect(material.shader == custom_selected, "retirement cannot overwrite a custom selected edit")
		drawable.free()

	# Nested update in a changed listener invalidates the held upload regardless
	# of listener order. The later write must never inherit the outer payload mask.
	var proof := Certificate.new()
	var current := proof.create_texture(plane([0, 2, 3, 58]))
	var nested := [false]
	current.changed.connect(func() -> void:
		if nested[0]: return
		nested[0] = true
		current.update(plane([81, 82, 83, 84]))
	)
	expect(proof.publish(current, plane([0, 2, 3, 58])), "nested actual upload still occurs")
	expect(proof.pair_domain(current, current).is_empty(), "nested resource write cannot certify")
	proof.retire()
