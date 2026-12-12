extends "res://tests/test_palette_baseline010_policy.gd"

# Additive candidate controls. The original 686 and baseline010 106 fixtures
# retain their original source and exact-policy assertions.
const CONSERVATIVE := "baseline010-conservative"

func run() -> void:
	check(Domain.selection_policy(CONSERVATIVE) == CONSERVATIVE,"new policy requires its exact named opt-in")
	check(Domain.selection_policy("") == "measured" and Domain.selection_policy("baseline010") == "baseline010",
		"prior evaluator and source default remain distinct")
	for unknown: String in ["Baseline010-conservative","baseline010-conservative ","conservative"]:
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
	print("PALETTE_CONSERVATIVE_PROGRAM_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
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
		and selected == Selector.material_domain_for_driver(Palette,"opengl3_angle",30),"readback distinguishes exact31 from existing program30")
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
	check(proof.publish(previous,exotic) and not proof.status().active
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
