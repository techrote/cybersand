extends "res://tests/test_palette_baseline010_policy.gd"

# Additive candidate controls. The original 686 and baseline010 106 fixtures
# retain their original source and exact-policy assertions.
const CONSERVATIVE := "baseline010-compact"
const CompactProgram = preload("res://scripts/palette_compact_program.gd")
const COMPACT_SHA256 := "75142bf938c29315169fa4a82488b137b82cd5ec8d164f55f48471ad12289ce7"

func run() -> void:
	test_compact_construction()
	check(Domain.selection_policy(CONSERVATIVE) == CONSERVATIVE,"new policy requires its exact named opt-in")
	check(Domain.selection_policy("") == "measured" and Domain.selection_policy("baseline010") == "baseline010",
		"prior evaluator and source default remain distinct")
	for unknown: String in ["Baseline010-compact","baseline010-compact ","compact"]:
		check(Domain.selection_policy(unknown) == "off","unknown new-policy spelling refuses")
	for exact: int in range(-1,34):
		var expected := 30 if exact in [31,30] else (7 if exact == 7 else 0)
		var selected: int = Domain.program_absent_families(CONSERVATIVE,exact)
		check(selected == expected,"closed conservative mapping %d" % exact)
		check(selected == 0 or (selected & exact) == selected,"removed families remain proved absent %d" % exact)
		for policy: String in ["measured","baseline010","startup","all","off","unknown"]:
			check(Domain.program_absent_families(policy,exact) == (exact if Domain.policy_allows(policy,exact) else 0),
				"existing policy projection unchanged %s/%d" % [policy,exact])
	check(ClassDB.class_exists("CyberNativeCellWorld"),"genuine native domain classifier available")
	for channels: int in [1,2]: test_conservative_pair(channels)
	print("PALETTE_COMPACT_PROGRAM_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"policy":CONSERVATIVE,"exact_domains":[31,30,7],"selected_programs":[30,7],
		"source_sha256":Palette.code.sha256_text(),
		"scope":"complete native-classified planes and unchanged resource/refusal controls; no timing or rendered-pixel claim"}))
	quit(0 if failures.is_empty() else 1)

func test_conservative_pair(channels: int) -> void:
	var legacy := plane([0,33,3,58],channels)
	var building := plane([81,0,3,58],channels)
	var botanical := plane([161,167,0,58],channels)
	var exotic := plane([132,0,3,58],channels)
	var proof := Certificate.new()
	var current := proof.create_texture(legacy)
	var previous := proof.create_texture(legacy)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette,"opengl3_angle")
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	material.set_shader_parameter("world_size_px",Vector2(4,1))
	var drawable := TextureRect.new()
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.texture = current
	drawable.material = material
	check(proof.bind(material,drawable,current,previous,"opengl3_angle",CONSERVATIVE),"legacy complete pair admitted R%d" % channels)
	var selected: Shader = material.shader
	check(proof.status().exact_absent_families == 31 and proof.status().absent_families == 30
		and selected == Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION),"readback distinguishes exact31 from compact program30")
	check(Selector.provenance(selected).get("program_construction", "") == CompactProgram.CONSTRUCTION
		and selected.code.sha256_text() == COMPACT_SHA256 and proof.status().get("program_sha256", "") == COMPACT_SHA256,
		"compact constructor has independent source-bound identity")
	check(proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010-conservative")
		and material.shader != selected and not proof.status().has("program_construction"),"original conservative policy reselects its exact existing program")
	check(proof.bind(material,drawable,current,previous,"opengl3_angle",CONSERVATIVE)
		and material.shader == selected,"compact policy reacquires its own exact cached construction")
	var revoked := [0]
	proof.revoked.connect(func() -> void: revoked[0] += 1)
	check(proof.publish(previous,building) and material.shader == selected and proof.status().active
		and proof.status().exact_absent_families == 30 and proof.status().retained_publications == 1,
		"previous-only building retains the same safe program and updates exact-domain readback")
	material.set_shader_parameter("current_world_texture",previous)
	material.set_shader_parameter("previous_world_texture",current)
	drawable.texture = previous
	check(proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE)
		and material.shader == selected,"actual Main ping-pong aliases revalidate")
	check(proof.publish(current,legacy) and material.shader == selected
		and proof.status().exact_absent_families == 30 and proof.status().retained_publications == 2,
		"next inactive-slot publication preserves the building in complete history")
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	drawable.texture = current
	check(proof.bind(material,drawable,current,previous,"opengl3_angle",CONSERVATIVE)
		and material.shader == selected,"second actual ping-pong makes the old building slot inactive")
	check(proof.publish(previous,legacy) and material.shader == selected and proof.status().exact_absent_families == 31
		and proof.status().retained_publications == 3 and revoked[0] == 0,
		"removing the last building preserves program30 and truthfully returns exact31")
	check(proof.publish(previous,building) and material.shader == selected and proof.status().exact_absent_families == 30,
		"next building publication is covered without a new program")
	material.set_shader_parameter("current_world_texture",previous)
	material.set_shader_parameter("previous_world_texture",current)
	drawable.texture = previous
	check(proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE)
		and material.shader == selected and proof.status().exact_absent_families == 30,
		"current-only building is covered after the actual sampler swap")
	check(not proof.bind(material,drawable,previous,current,"opengl3_angle","measured")
		and not proof.status().active,"retained measured policy still refuses actual30")
	check(proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"explicit conservative policy reacquires")
	check(proof.publish(current,exotic) and not proof.status().active
		and Selector.material_domain_identity(material.shader).is_empty(),"unselected previous-only exotic restores complete program synchronously")
	check(not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"unselected combined mask cannot bind")
	check(proof.publish(current,botanical) and proof.publish(previous,legacy)
		and proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE)
		and proof.status().exact_absent_families == 7 and proof.status().absent_families == 7,"original botanical7 remains exact")
	check(proof.publish(previous,building) and not proof.status().active
		and not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"mixed6 refuses before any new binding")
	check(proof.publish(current,legacy) and proof.publish(previous,legacy)
		and proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"fresh complete legacy pair restores admission")
	var safe_before_callback := [false]
	var reentry_refused := [false]
	var nested := [false]
	var foreign_update := func() -> void:
		if nested[0]: return
		nested[0] = true
		safe_before_callback[0] = Selector.material_domain_identity(material.shader).is_empty()
		reentry_refused[0] = not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE)
		current.update(exotic)
	current.changed.connect(foreign_update)
	check(proof.publish(current,legacy) and safe_before_callback[0] and reentry_refused[0]
		and not proof.status().active and proof.pair_domain(current,previous).is_empty(),
		"unknown nested callback sees complete shader before reentry or unsafe bytes")
	current.changed.disconnect(foreign_update)
	check(proof.publish(current,legacy) and proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),
		"nested refusal requires a fresh full publication")
	var observer := func() -> void: pass
	previous.changed.connect(observer,Object.CONNECT_DEFERRED)
	check(proof.publish(previous,legacy) and not proof.status().active,"deferred callback cannot retain the conservative program")
	previous.changed.disconnect(observer)
	check(proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"removing foreign callback permits fresh bind")
	material.set_shader_parameter("world_size_px",Vector2(5,1))
	check(not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"wrong extent refuses")
	material.set_shader_parameter("world_size_px",Vector2(4,1))
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	check(not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE),"changed filter refuses")
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for policy: String in ["off","unknown"]:
		check(not proof.bind(material,drawable,previous,current,"opengl3_angle",policy),"explicit or unknown fallback retained")
	check(not proof.bind(material,drawable,previous,current,"opengl3",CONSERVATIVE),"native OpenGL remains ordinary")
	var foreign_shader := Shader.new()
	foreign_shader.code = Palette.code + "\n// unreviewed source\n"
	material.shader = foreign_shader
	check(not proof.bind(material,drawable,previous,current,"opengl3_angle",CONSERVATIVE)
		and material.shader == foreign_shader,"unknown source remains caller-owned and refuses")
	proof.retire()
	drawable.free()


func test_compact_construction() -> void:
	var original: Shader = Selector.material_domain_for_driver(Palette,"opengl3_angle",30)
	check(original.code.sha256_text() == "a248d5c999216764427f7c6bc4ccf09443452899b73fcab95d47e28e1575a2d3",
		"original program30 bytes remain unchanged")
	var generated := CompactProgram.transform(Palette.code,30)
	check(not generated.is_empty() and (Selector.BOUNDED_CROSSFADE_DEFINE+generated).sha256_text() == COMPACT_SHA256,
		"all17 sealed literal rewrites match the reviewed compact source")
	check(CompactProgram.REWRITES.size() == 17,"closed exact rewrite population")
	# Timber, thatch and authored looks burn inside their own branch; the building and structured
	# finishes still share the single deferred call.
	check(generated.count("apply_burn(") == 5 and generated.count("if (compact_burn) colour = apply_burn(") == 1,
		"one burn definition, one shared deferred call and three branch-local calls")
	check(generated.contains("bool local_finish_only = false;")
		and not generated.contains("vec3 leaf_cell = cell_field(pixel + sway, 2.7, 5.0);"),
		"proved impossible family dispatch and duplicate Plant expansion are removed")
	check(generated.contains("else if (ordinary_flair && flair == 47)")
		and generated.contains("bool ordinary_flair = !building && (flair != 0 || local_finish_only)"),
		"Plant search retains the complete original ordinary-flair dispatch guard")
	for mask: int in range(32):
		check(not CompactProgram.transform(Palette.code,mask).is_empty() if mask == 30
			else CompactProgram.transform(Palette.code,mask).is_empty(),"compact source refuses every unproved mask %d" % mask)
	check(CompactProgram.transform(Palette.code+"\n",30).is_empty(),"unknown whole canonical source refuses")
	var selected: Shader = Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION)
	check(selected != original and selected.code.sha256_text() == COMPACT_SHA256,"old and compact constructors never alias")
	check(Selector.material_domain_for_driver(Palette,"opengl3_angle",30) == original,
		"selecting compact does not replace original cache entry")
	check(Selector.material_domain_for_driver(Palette,"opengl3",30,CompactProgram.CONSTRUCTION) == Palette,
		"native OpenGL retains the exact original shader")
	for construction: String in ["compact", "compact-v1 ", "unknown"]:
		check(Selector.material_domain_identity(Selector.material_domain_for_driver(Palette,"opengl3_angle",30,construction)).is_empty(),
			"unregistered construction refuses")
	check(Selector.material_domain_identity(Selector.material_domain_for_driver(Palette,"opengl3_angle",7,CompactProgram.CONSTRUCTION)).is_empty(),
		"compact constructor cannot claim botanical7")
	check(Domain.program_construction(CONSERVATIVE,7).is_empty(),"compact policy uses original exact botanical7")
	var independent := Shader.new()
	independent.code = Palette.code
	var owned: Shader = Selector.material_domain_for_driver(independent,"opengl3_angle",30,CompactProgram.CONSTRUCTION)
	check(Selector.material_domain_identity(owned).get("construction", "") == CompactProgram.CONSTRUCTION,
		"independent exact source retains its own compact custody")
	owned.set_meta(Selector.CONSTRUCTION_META,1)
	check(Selector.material_domain_identity(owned).is_empty(),"non-string construction metadata revokes identity")
	var repaired: Shader = Selector.material_domain_for_driver(independent,"opengl3_angle",30,CompactProgram.CONSTRUCTION)
	check(repaired != owned and Selector.material_domain_identity(repaired).get("construction", "") == CompactProgram.CONSTRUCTION,
		"corrupt construction metadata requires a new exact owned program")
