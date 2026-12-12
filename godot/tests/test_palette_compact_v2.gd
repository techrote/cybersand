extends "res://tests/test_palette_baseline010_policy.gd"

# Additive candidate controls. The original 686 and baseline010 106 fixtures
# retain their original source and exact-policy assertions.
const CONSERVATIVE := "baseline010-compact-v2"
const CompactProgram = preload("res://scripts/palette_compact_program.gd")
const COMPACT_SHA256 := "7e38d19bea4180e7915ede19850813c7c83aa87b4ac05a0cc66382b251b86068"

func run() -> void:
	test_compact_construction()
	test_swirl_factoring()
	check(Domain.selection_policy(CONSERVATIVE) == CONSERVATIVE,"new policy requires its exact named opt-in")
	check(Domain.selection_policy("") == "measured" and Domain.selection_policy("baseline010") == "baseline010",
		"prior evaluator and source default remain distinct")
	for unknown: String in ["Baseline010-compact","baseline010-compact-v2 ","compact"]:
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
	print("PALETTE_COMPACT_V2_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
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
		and selected == Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2),"readback distinguishes exact31 from compact program30")
	check(Selector.provenance(selected).get("program_construction", "") == CompactProgram.CONSTRUCTION_V2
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
	check(original.code.sha256_text() == "c8b81a591200b708bd6ee8c1a2f4cdf5fe7df64185de8c190fab8c4ac799ef16",
		"original program30 bytes remain unchanged")
	var generated := CompactProgram.transform_v2(Palette.code,30)
	check(not generated.is_empty() and (Selector.BOUNDED_CROSSFADE_DEFINE+generated).sha256_text() == COMPACT_SHA256,
		"sealed original17 plus nine swirl rewrites match the reviewed compact-v2 source")
	check(CompactProgram.REWRITES.size() == 17,"closed exact rewrite population")
	check(generated.count("apply_burn(") == 2,"one unchanged burn definition and one shared call")
	check(generated.contains("bool local_finish_only = false;")
		and not generated.contains("vec3 leaf_cell = cell_field(pixel + sway, 2.7, 5.0);"),
		"proved impossible family dispatch and duplicate Plant expansion are removed")
	check(generated.contains("else if (ordinary_flair && flair == 47)")
		and generated.contains("bool ordinary_flair = !building && (flair != 0 || local_finish_only)"),
		"Plant search retains the complete original ordinary-flair dispatch guard")
	for mask: int in range(32):
		check(not CompactProgram.transform_v2(Palette.code,mask).is_empty() if mask == 30
			else CompactProgram.transform_v2(Palette.code,mask).is_empty(),"compact source refuses every unproved mask %d" % mask)
	check(CompactProgram.transform_v2(Palette.code+"\n",30).is_empty(),"unknown whole canonical source refuses")
	var selected: Shader = Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2)
	check(selected != original and selected.code.sha256_text() == COMPACT_SHA256,"old and compact constructors never alias")
	check(Selector.material_domain_for_driver(Palette,"opengl3_angle",30) == original,
		"selecting compact does not replace original cache entry")
	check(Selector.material_domain_for_driver(Palette,"opengl3",30,CompactProgram.CONSTRUCTION_V2) == Palette,
		"native OpenGL retains the exact original shader")
	for construction: String in ["compact", "compact-v2 ", "unknown"]:
		check(Selector.material_domain_identity(Selector.material_domain_for_driver(Palette,"opengl3_angle",30,construction)).is_empty(),
			"unregistered construction refuses")
	check(Selector.material_domain_identity(Selector.material_domain_for_driver(Palette,"opengl3_angle",7,CompactProgram.CONSTRUCTION_V2)).is_empty(),
		"compact constructor cannot claim botanical7")
	check(Domain.program_construction(CONSERVATIVE,7).is_empty(),"compact policy uses original exact botanical7")
	var independent := Shader.new()
	independent.code = Palette.code
	var owned: Shader = Selector.material_domain_for_driver(independent,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2)
	check(Selector.material_domain_identity(owned).get("construction", "") == CompactProgram.CONSTRUCTION_V2,
		"independent exact source retains its own compact custody")
	owned.set_meta(Selector.CONSTRUCTION_META,1)
	check(Selector.material_domain_identity(owned).is_empty(),"non-string construction metadata revokes identity")
	var repaired: Shader = Selector.material_domain_for_driver(independent,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2)
	check(repaired != owned and Selector.material_domain_identity(repaired).get("construction", "") == CompactProgram.CONSTRUCTION_V2,
		"corrupt construction metadata requires a new exact owned program")


func test_swirl_factoring() -> void:
	var predecessor := CompactProgram.transform(Palette.code,30)
	var generated := CompactProgram.transform_v2(Palette.code,30)
	check((Selector.BOUNDED_CROSSFADE_DEFINE+predecessor).sha256_text() == "ecddc4614c6ab54c3690a437611e759c19788a4c218adfbfbc97e73768d34df3",
		"complete predecessor constructor bytes remain independently sealed")
	check(CompactProgram.SWIRL_REWRITES.size() == 9,"one selector and exactly eight original call replacements")
	check(generated.count("swirl_field(") == 3 and predecessor.count("swirl_field(") == 9,
		"one unchanged pure definition plus two call sites replace exactly eight")
	check(generated.contains("if (compact_swirl_count > 0)") and generated.contains("if (compact_swirl_count > 1)"),
		"each field executes only for the selected original call population")
	check(generated.count(str(CompactProgram.SWIRL_REWRITES[0][1])) == 1,
		"the complete closed selector occurs exactly once")
	var tuples: Array = [
		"compact_swirl_pixel_a = pixel / 9.0;", "compact_swirl_speed_a = OIL_WAVE_RATE * 2.2;",
		"compact_swirl_pixel_b = pixel / 4.0 + vec2(7.7, 2.9);", "compact_swirl_speed_b = OIL_WAVE_RATE * 3.6;",
		"compact_swirl_speed_a = 0.11;", "float speed = material_id == 12 ? 0.18 : 0.095;",
		"compact_swirl_pixel_a = pixel / 6.5;", "compact_swirl_speed_a = speed * 1.6;",
		"compact_swirl_pixel_a = pixel / 8.0;", "compact_swirl_speed_a = 0.16;",
		"compact_swirl_pixel_b = pixel / 3.5 + vec2(3.3, 8.1);", "compact_swirl_speed_b = 0.27;",
		"compact_swirl_pixel_a = pixel / 11.0;", "compact_swirl_speed_a = 0.045;",
		"compact_swirl_speed_a = 0.05;"
	]
	for value: String in tuples: check(generated.contains(value),"original argument expression retained: "+value)
	var old_program := Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION)
	var new_program := Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2)
	check(old_program != new_program and old_program.code.sha256_text() == "ecddc4614c6ab54c3690a437611e759c19788a4c218adfbfbc97e73768d34df3"
		and new_program.code.sha256_text() == COMPACT_SHA256,"v1 and v2 resources and hashes remain separate")
	check(Domain.selection_policy("baseline010-compact") == "baseline010-compact"
		and Domain.program_construction("baseline010-compact",30) == "compact-v1",
		"existing compact opt-in retains the original constructor")
	new_program.set_meta(Selector.CONSTRUCTION_META,CompactProgram.CONSTRUCTION)
	check(Selector.material_domain_identity(new_program).is_empty(),"v2 cannot relabel its resource as v1")
	var repaired := Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION_V2)
	check(repaired != new_program and repaired.code.sha256_text() == COMPACT_SHA256,
		"cross-constructor tampering recreates only the exact requested resource")
	check(Selector.material_domain_for_driver(Palette,"opengl3_angle",30,CompactProgram.CONSTRUCTION) == old_program,
		"repair never replaces the untouched predecessor cache entry")
