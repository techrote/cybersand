extends SceneTree

const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const Context = preload("res://tests/palette_qualification_context.gd")
const Cache = preload("res://scripts/palette_presentation_cache.gd")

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
	expect(Domain.selection_policy("") == "measured", "default admits only measured Workbench and botanical masks")
	expect(Domain.selection_policy("0") == "off", "explicit0 preserves original complete rendering")
	expect(Domain.selection_policy("1") == "all", "explicit1 retains all-mask diagnostic")
	expect(Domain.selection_policy("true") == "off", "unknown environment cannot broaden selection")
	for absent: int in range(32):
		expect(Domain.policy_allows("measured", absent) == (absent in [31, 7]), "default measured mask policy %d" % absent)
		expect(Domain.policy_allows("startup", absent) == (absent == 31), "explicit startup-only mask policy %d" % absent)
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
	if native_available:
		test_certificate()
		test_wide_opening()
		test_repeated_binding()
		test_binding_transfer()
		test_measured_policy_transitions()
		test_same_domain_publication()
		test_inactive_cache_consumer_retirement()
	print("PALETTE_MATERIAL_DOMAIN_RESULT ", JSON.stringify({"checks":checks,"failures":failures,"native_domain":native_available,
		"source_sha256":Palette.code.sha256_text(),"scope":"source transform and owned publication controls; not rendered pixels or cold startup"}))
	quit(1 if failures else 0)


func test_measured_policy_transitions() -> void:
	for channels: int in [1, 2]:
		var legacy := plane([0, 33, 3, 58], channels)
		var botanical := plane([0, 161, 167, 58], channels)
		var proof := Certificate.new()
		var current := proof.create_texture(legacy)
		var previous := proof.create_texture(legacy)
		var material := ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		material.set_shader_parameter("current_world_texture", current)
		material.set_shader_parameter("previous_world_texture", previous)
		material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
		var drawable := TextureRect.new()
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drawable.texture = current
		drawable.material = material
		var policy := Domain.selection_policy("")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and proof.status().absent_families == 31, "measured default starts at exact31 R%d" % channels)
		expect(proof.publish(previous, botanical) and not proof.status().active,
			"previous botanical publication revokes old31 before upload")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and proof.status().absent_families == 7, "previous-only botanical and laboratory select exact7")
		var selected7: Shader = material.shader
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and material.shader == selected7, "measured7 repeated bind retains the admitted resource")
		expect(proof.publish(previous, legacy) and proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and proof.status().absent_families == 31, "complete removal of both families returns to31")
		expect(proof.publish(current, botanical) and proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and proof.status().absent_families == 7, "current botanical publication selects7 with prior legacy")
		expect(proof.publish(current, plane([81, 161, 167, 58], channels)), "building enters current complete domain")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and Selector.material_domain_identity(material.shader).is_empty(), "unmeasured6 restores full program")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", "all")
			and proof.status().absent_families == 6, "explicit all retains exact6 diagnostic coverage")
		expect(proof.publish(current, botanical) and proof.publish(previous, plane([150, 0, 33, 58], channels)),
			"unmeasured family can enter only previous history")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and Selector.material_domain_identity(material.shader).is_empty(), "previous-only family prevents false7 admission")
		expect(proof.publish(previous, legacy) and proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and proof.status().absent_families == 7, "complete owned previous refresh recertifies7")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", "startup")
			and not proof.status().active, "explicit startup-only comparison remains generic for7")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", policy)
			and not proof.bind(material, drawable, current, previous, "opengl3_angle", "off")
			and Selector.material_domain_identity(material.shader).is_empty(), "explicit0 retires measured7 immediately")
		proof.retire()
		drawable.free()


func test_wide_opening() -> void:
	var blank := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
	expect(not Certificate.valid_plane(blank), "ordinary wide publications stay outside the byte-ID proof")
	var proof := Certificate.new()
	var current := proof.create_texture(blank, null, true)
	var previous := proof.create_texture(blank, null, true)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
	material.set_shader_parameter("current_world_texture", current)
	material.set_shader_parameter("previous_world_texture", previous)
	material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
	var drawable := TextureRect.new()
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.texture = current
	drawable.material = material
	expect(proof.pair_domain(current, previous) == mask([0]) and proof.pair_region(current, previous).is_empty(),
		"the opening proof covers both whole planes only")
	for target: ImageTexture in [previous, current]:
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", "measured")
			and proof.status().absent_families == 31, "owned blank pair admits measured ANGLE shader")
		var edited := blank.duplicate() as Image
		edited.set_pixel(3, 1, Color8(0, 0, 1, 0) if target == previous else Color8(81, 0, 0, 255))
		expect(proof.publish(target, edited, null, true) and proof.pair_domain(current, previous).is_empty()
			and Selector.material_domain_identity(material.shader).is_empty(), "either ID byte in either plane restores full shader")
		expect(proof.publish(target, blank, null, true), "blank opening recheck")
	current.set_block_signals(true)
	expect(not proof.publish(current, blank) and proof.pair_domain(current, previous).is_empty(),
		"post-opening fallback revokes before notification")
	current.set_block_signals(false)
	expect(proof.publish(current, blank, null, true), "fresh observation after refusal")
	proof.retire_opening(previous)
	expect(proof.pair_domain(current, previous).is_empty(), "direct fallback retires even without a changed signal")
	drawable.free()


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


func test_binding_transfer() -> void:
	for channels: int in [1, 2]:
		var proof := Certificate.new()
		var initial := plane([0, 2, 3, 58], channels)
		var current := proof.create_texture(initial)
		var previous := proof.create_texture(initial)
		var materials: Array[ShaderMaterial] = []
		var drawables: Array[TextureRect] = []
		for index: int in range(2):
			var material := ShaderMaterial.new()
			material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
			material.set_shader_parameter("current_world_texture", current)
			material.set_shader_parameter("previous_world_texture", previous)
			material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
			var drawable := TextureRect.new()
			drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			drawable.texture = current
			drawable.material = material
			materials.append(material)
			drawables.append(drawable)
		expect(proof.bind(materials[0], drawables[0], current, previous, "opengl3_angle"), "first consumer admits")
		expect(not proof.bind(materials[1], drawables[1], current, previous, "opengl3_angle")
			and not proof.status().active and Selector.material_domain_identity(materials[0].shader).is_empty()
			and Selector.material_domain_identity(materials[1].shader).is_empty(), "consumer transfer restores old binding and refuses new admission")
		expect(proof.bind(materials[1], drawables[1], current, previous, "opengl3_angle"), "explicit later complete admission can transfer consumer")
		expect(proof.publish(previous, plane([167, 168, 197, 58], channels))
			and Selector.material_domain_identity(materials[0].shader).is_empty()
			and Selector.material_domain_identity(materials[1].shader).is_empty(), "publication cannot leave either consumer on stale specialization")
		expect(proof.bind(materials[1], drawables[1], current, previous, "opengl3_angle"), "changed full pair readmits current consumer")
		var custom := Shader.new()
		custom.code = "shader_type canvas_item; void fragment() { COLOR = vec4(0.25); }"
		var reentered := [true]
		var on_revoked := func() -> void:
			reentered[0] = proof.bind(materials[0], drawables[0], current, previous, "opengl3_angle")
			materials[0].shader = custom
		proof.revoked.connect(on_revoked)
		expect(not proof.bind(materials[0], drawables[0], current, previous, "opengl3_angle")
			and not reentered[0] and materials[0].shader == custom
			and Selector.material_domain_identity(materials[1].shader).is_empty(), "transfer cannot continue through revoked listener mutations or reentry")
		expect(not proof.bind(materials[0], drawables[0], current, previous, "opengl3_angle")
			and materials[0].shader == custom, "transferred caller custom resource remains intact")
		proof.revoked.disconnect(on_revoked)
		proof.retire()
		for drawable: TextureRect in drawables: drawable.free()

func test_repeated_binding() -> void:
	# Exercise live adverse changes after a binding has already been reused.
	# Each refusal must restore the complete programme before a subsequent draw.
	for channels: int in [1, 2]:
		var proof := Certificate.new()
		var initial := plane([0, 2, 3, 58], channels)
		var current := proof.create_texture(initial)
		var previous := proof.create_texture(initial)
		var material := ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		material.set_shader_parameter("current_world_texture", current)
		material.set_shader_parameter("previous_world_texture", previous)
		material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
		var drawable := TextureRect.new()
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drawable.texture = current
		drawable.material = material
		var repeated := true
		for index: int in range(32):
			repeated = proof.bind(material, drawable, current, previous, "opengl3_angle", "startup") and repeated
		expect(repeated and proof.status().absent_families == 31, "repeated owned binding R%d" % channels)
		material.set_shader_parameter("world_size_px", Vector2(9, 1))
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
			"reused binding still checks world extent")
		material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "restored extent readmits")
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
			"reused binding still checks nearest sampling")
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "nearest sampling readmits")
		for parameter: String in ["current_world_texture", "previous_world_texture"]:
			material.set_shader_parameter(parameter, previous if parameter == "current_world_texture" else current)
			expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
				"reused binding still checks " + parameter)
			material.set_shader_parameter(parameter, current if parameter == "current_world_texture" else previous)
			expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "restored sampler readmits")
		drawable.texture = previous
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
			"reused binding still checks drawable texture")
		drawable.texture = current
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "restored drawable readmits")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", "off") and not proof.status().active,
			"reused binding cannot retain specialization after off")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", "startup"), "startup readmits complete eligible pair")
		expect(not proof.bind(material, drawable, current, previous, "opengl3") and not proof.status().active,
			"reused binding cannot cross renderer contract")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "ANGLE contract readmits")
		var listener := func() -> void: pass
		material.changed.connect(listener)
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
			"reused binding rejects new material callbacks")
		material.changed.disconnect(listener)
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "removed material callback readmits")
		var selected: Shader = material.shader
		selected.changed.disconnect(proof._selected_shader_changed)
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle")
			and selected.changed.is_connected(proof._selected_shader_changed), "missing selected observer is readmitted and restored")
		selected.code += "\n// changed after repeated binding\n"
		expect(not proof.status().active and not proof.bind(material, drawable, current, previous, "opengl3_angle")
			and material.shader == selected and selected.code.ends_with("// changed after repeated binding\n"),
			"reconnected selected observer preserves caller code and revokes immediately")
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "explicit canonical replacement readmits")
		selected = material.shader
		selected.set_meta(Selector.MATERIAL_DOMAIN_META, 15)
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle") and not proof.status().active,
			"metadata mutation cannot inherit an earlier identity")
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "canonical identity can be reconstructed")
		Palette.changed.disconnect(proof._source_shader_changed)
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle")
			and Palette.changed.is_connected(proof._source_shader_changed), "missing source observer is readmitted and restored")
		var live_source: Shader = Palette
		var canonical_code: String = live_source.code
		live_source.code += "\n// live source edit after reuse\n"
		expect(not proof.status().active and not proof.bind(material, drawable, current, previous, "opengl3_angle")
			and Selector.source_shader(material.shader) == Palette, "reconnected source observer preserves live source and revokes")
		live_source.code = canonical_code
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle"), "canonical source restoration readmits")
		expect(proof.publish(previous, plane([167, 168, 197, 58], channels)) and not proof.status().active,
			"owned previous publication revokes reused binding before upload")
		expect(not proof.bind(material, drawable, current, previous, "opengl3_angle", "startup") and not proof.status().active,
			"previous-only family cannot reuse startup binding")
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle")
			and proof.bind(material, drawable, current, previous, "opengl3_angle")
			and proof.status().absent_families == 15, "diagnostic reuse tracks new complete pair mask")
		previous.update(initial)
		expect(not proof.status().active and proof.pair_domain(current, previous).is_empty(),
			"foreign previous update still revokes synchronously")
		expect(proof.publish(previous, initial) and proof.bind(material, drawable, current, previous, "opengl3_angle", "startup"),
			"full previous recertification restores eligible binding")
		proof.retire()
		expect(not proof.status().active and Selector.material_domain_identity(material.shader).is_empty(),
			"retirement restores complete program after repeated binds")
		drawable.free()


func test_same_domain_publication() -> void:
	for channels: int in [1, 2]:
		var proof := Certificate.new()
		var old := plane([0, 161, 167, 58], channels)
		var changed := plane([2, 166, 173, 58], channels)
		var companion := Certificate.CompanionScript.new()
		companion.classify_full(old, old.get_size(), true)
		var current := proof.create_texture(old, companion)
		var previous := proof.create_texture(old)
		companion.register_created(previous)
		var material := ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		material.set_shader_parameter("current_world_texture", current)
		material.set_shader_parameter("previous_world_texture", previous)
		material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
		var drawable := TextureRect.new()
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drawable.texture = current
		drawable.material = material
		expect(proof.bind(material, drawable, current, previous, "opengl3_angle", "measured"),
			"same-domain publication begins with measured mask7")
		var selected: Shader = material.shader
		var revocations := [0]
		proof.revoked.connect(func() -> void: revocations[0] += 1)
		companion.classify_full(changed, changed.get_size(), true)
		expect(proof.publish(previous, changed, companion) and material.shader == selected and proof.status().active,
			"compatible previous publication retains the existing shader without transient fallback")
		expect(revocations[0] == 0 and proof.status().retained_publications == 1,
			"compatible immutable publication never revokes the selected resource")
		expect(companion.certified_for(previous, changed), "retained publication also completes independent zero-vapour custody")
		expect(proof.publish(previous, changed, companion) and material.shader == selected
			and proof.status().retained_publications == 2 and companion.certified_for(previous, changed),
			"existing owned synchronous companion observer permits another retained publication")
		# Main recycles the former previous slot, then swaps the actual aliases.
		material.set_shader_parameter("current_world_texture", previous)
		material.set_shader_parameter("previous_world_texture", current)
		drawable.texture = previous
		expect(proof.bind(material, drawable, previous, current, "opengl3_angle", "measured")
			and material.shader == selected, "post-publication ping-pong revalidates both complete histories")
		changed.set_pixel(0, 0, Color(81.0/255.0, 0, 0, 1))
		expect(proof.pair_domain(current, previous) == mask([0, 2, 58, 161, 166, 167, 173]),
			"caller CPU mutation cannot change retained immutable publication")
		# A family entering only the old-current/new-previous slot is unsafe too.
		expect(proof.publish(current, changed) and not proof.status().active
			and Selector.material_domain_identity(material.shader).is_empty() and revocations[0] == 1,
			"previous-only new family revokes before publishing unsafe bytes")
		expect(proof.publish(current, old) and proof.bind(material, drawable, previous, current, "opengl3_angle", "measured"),
			"complete owned refresh re-admits original mask7")
		var nested := [false]
		var safe_in_nested := [false]
		var nested_write := func() -> void:
			if nested[0]: return
			nested[0] = true
			safe_in_nested[0] = Selector.material_domain_identity(material.shader).is_empty()
			current.update(changed)
		current.changed.connect(nested_write)
		expect(proof.publish(current, old) and not proof.status().active
			and proof.pair_domain(current, previous).is_empty()
			and Selector.material_domain_identity(material.shader).is_empty() and safe_in_nested[0],
			"nested foreign write revokes a formerly compatible bound publication")
		current.changed.disconnect(nested_write)
		expect(proof.publish(current, old) and proof.bind(material, drawable, previous, current, "opengl3_angle", "measured"),
			"nested refusal recovers only after a fresh complete publication")
		var foreign := ImageTexture.create_from_image(changed)
		var safe_in_callback := [false]
		var replace_alias := func() -> void:
			safe_in_callback[0] = Selector.material_domain_identity(material.shader).is_empty()
			material.set_shader_parameter("previous_world_texture", foreign)
		current.changed.connect(replace_alias)
		expect(proof.publish(current, old) and not proof.status().active
			and Selector.material_domain_identity(material.shader).is_empty() and safe_in_callback[0],
			"complete shader is already bound inside an unknown callback before it can replace samplers or draw")
		current.changed.disconnect(replace_alias)
		material.set_shader_parameter("previous_world_texture", current)
		expect(proof.bind(material, drawable, previous, current, "opengl3_angle", "measured"),
			"restored live aliases require a fresh bind")
		var held: Shader = material.shader
		safe_in_callback[0] = false
		var edit_source := func() -> void:
			safe_in_callback[0] = Selector.material_domain_identity(material.shader).is_empty()
			held.code += "\n// caller changed selected bytes during publication\n"
		current.changed.connect(edit_source)
		expect(proof.publish(current, old) and not proof.status().active and material.shader != held
			and held.code.ends_with("// caller changed selected bytes during publication\n") and safe_in_callback[0],
			"unknown callback receives complete binding before its selected-resource edit, whose bytes remain intact")
		current.changed.disconnect(edit_source)
		expect(proof.bind(material, drawable, previous, current, "opengl3_angle", "measured"),
			"fresh canonical program can be admitted after prior selected resource was edited")
		var deferred_listener := func() -> void: pass
		current.changed.connect(deferred_listener, Object.CONNECT_DEFERRED)
		expect(proof.publish(current, old) and not proof.status().active
			and Selector.material_domain_identity(material.shader).is_empty(), "deferred observer cannot retain publication binding")
		current.changed.disconnect(deferred_listener)
		companion.retire()
		proof.retire()
		expect(not proof.status().active and proof._bound_drawable == null,
			"retirement releases consumer observation and admission")
		drawable.free()
		# Changed region notifications are arbitrary consumer callbacks too. They
		# must observe the complete program before any modified texture can queue.
		var region_proof := Certificate.new()
		expect(region_proof.set_region_capture(Rect2i(0, 0, 2, 1)), "bounded regional capture configured")
		var region_current := region_proof.create_texture(old)
		var region_previous := region_proof.create_texture(old)
		material = ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, "opengl3_angle")
		material.set_shader_parameter("current_world_texture", region_current)
		material.set_shader_parameter("previous_world_texture", region_previous)
		material.set_shader_parameter("world_size_px", Vector2(region_current.get_size()))
		drawable = TextureRect.new()
		drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drawable.texture = region_current
		drawable.material = material
		expect(region_proof.bind(material, drawable, region_current, region_previous, "opengl3_angle", "measured"),
			"regional consumer admits complete initial histories")
		selected = material.shader
		var region_safe := [false]
		var region_notifications := [0]
		region_proof.region_invalidated.connect(func() -> void:
			region_notifications[0] += 1
			region_safe[0] = Selector.material_domain_identity(material.shader).is_empty()
		)
		expect(region_proof.publish(region_previous, plane([0, 161, 173, 58], channels))
			and material.shader == selected and region_notifications[0] == 0,
			"exactly unchanged bounded region permits retained program without notification")
		expect(region_proof.publish(region_previous, plane([2, 166, 173, 58], channels))
			and not region_proof.status().active and region_notifications[0] == 1 and region_safe[0],
			"changed region observer receives complete program before any unsafe draw or alias replacement")
		region_proof.retire()
		drawable.free()


func test_inactive_cache_consumer_retirement() -> void:
	for channels: int in [1, 2]:
		var proof := Certificate.new()
		var image := plane([0, 161, 167, 58], channels)
		var current := proof.create_texture(image)
		var previous := proof.create_texture(image)
		var material := ShaderMaterial.new()
		material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
		material.set_shader_parameter("current_world_texture", current)
		material.set_shader_parameter("previous_world_texture", previous)
		material.set_shader_parameter("world_size_px", Vector2(image.get_size()))
		var final_drawable := TextureRect.new()
		final_drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		final_drawable.texture = current
		final_drawable.material = material
		var cache := Cache.new()
		cache.source = material
		cache.viewport = SubViewport.new()
		cache.viewport.use_hdr_2d = true
		cache._destination_viewport = cache.viewport
		cache.material = ShaderMaterial.new()
		cache.material.shader = material.shader
		cache.drawable = TextureRect.new()
		cache.drawable.texture = current
		for texture: ImageTexture in [current, previous]:
			var side := TextureRect.new()
			side.texture = texture
			cache._side_drawables.append(side)
			var target := SubViewport.new()
			target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			cache._side_viewports.append(target)
			cache._side_materials.append(ShaderMaterial.new())
		expect(proof.bind(material, final_drawable, current, previous, Selector.ANGLE_DRIVER_NAME, "measured"),
			"cache retirement begins with exact measured mask7")
		expect(not proof._publication_callbacks_are_owned(previous, null),
			"active side TextureRect remains an untrusted publication callback")
		cache.disable("bounded_consumer_retirement")
		expect(cache.drawable.texture == null and cache._side_drawables[0].texture == null
			and cache._side_drawables[1].texture == null,
			"disabled cache and sides release native TextureRect observers")
		expect(cache.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
			and cache._side_viewports[0].render_target_update_mode == SubViewport.UPDATE_DISABLED
			and cache._side_viewports[1].render_target_update_mode == SubViewport.UPDATE_DISABLED
			and material.get_shader_parameter("palette_cache_enabled") == false,
			"sampling and target updates retire before texture detachment")
		expect(final_drawable.texture == current and material.get_shader_parameter("previous_world_texture") == previous
			and not proof.pair_domain(current, previous).is_empty(),
			"consumer retirement preserves both authoritative published histories")
		var selected: Shader = material.shader
		for publication: int in range(2):
			expect(proof._publication_callbacks_are_owned(previous, null),
				"inactive consumers leave the recycled slot's exact observer set")
			expect(proof.publish(previous, plane([2, 166, 173, 58], channels))
				and material.shader == selected and proof.retained_publications == publication + 1,
				"each eligible ping-pong publication retains the same proved program")
			var old_current := current
			current = previous
			previous = old_current
			final_drawable.texture = current
			material.set_shader_parameter("current_world_texture", current)
			material.set_shader_parameter("previous_world_texture", previous)
			expect(proof.bind(material, final_drawable, current, previous, Selector.ANGLE_DRIVER_NAME, "measured"),
				"post-swap binding still revalidates both exact histories")
		cache.update(material, current, Vector2(image.get_size()), Vector2.ZERO, Vector2(1280, 900), true)
		expect(cache.active and cache.drawable.texture == current
			and cache.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"ordinary reactivation rebinds the current plane before drawing")
		expect(cache._side_drawables[0].texture == null and cache._side_drawables[1].texture == null,
			"ordinary cache reactivation does not revive retired side consumers")
		proof.retire()
		cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
		material.set_shader_parameter("snapshot_blend", 0.375)
		cache.update(material, current, Vector2(image.get_size()), Vector2.ZERO, Vector2(1280, 900), true)
		expect(cache.drawable.texture == null and cache._sides_active
			and cache._side_drawables[0].texture == current and cache._side_drawables[1].texture == previous,
			"full-history activation retires combined texture and binds both live sides")
		cache.disable("full_history_retirement")
		expect(cache._side_drawables[0].texture == null and cache._side_drawables[1].texture == null
			and material.get_shader_parameter("palette_side_read_enabled") == false,
			"full-history retirement releases both side observers and sampling")
		cache.update(material, current, Vector2(image.get_size()), Vector2.ZERO, Vector2(1280, 900), true)
		expect(cache._sides_active and cache._side_drawables[0].texture == current
			and cache._side_drawables[1].texture == previous,
			"full-history reactivation rebinds both exact histories")
		cache.rendering_contract = Cache.RenderingContract.SELECTED_SHADER
		cache.update(material, current, Vector2(image.get_size()), Vector2.ZERO, Vector2(1280, 900), false)
		expect(not cache.active and not cache._sides_active and cache.drawable.texture == null
			and cache._side_drawables[0].texture == null and cache._side_drawables[1].texture == null,
			"direct fallback retires all obsolete cache drawable consumers")
		cache.update(material, current, Vector2(image.get_size()), Vector2.ZERO, Vector2(1280, 900), true)
		expect(cache.active and cache.drawable.texture == current and not cache._sides_active,
			"direct-to-cache reactivation restores only the requested consumer")
		cache.disable("completed")
		cache.drawable.free()
		cache.viewport.free()
		for side: TextureRect in cache._side_drawables: side.free()
		for target: SubViewport in cache._side_viewports: target.free()
		final_drawable.free()
