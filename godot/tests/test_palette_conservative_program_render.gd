extends "res://tests/test_palette_material_domain_render.gd"

# Supplemental equality of the existing program30 on exact31 and exact30.
# The inherited default59/batch2 populations are not replaced or relabelled.
const CONSERVATIVE_POLICY := "baseline010-conservative"

func run() -> void:
	if DisplayServer.get_name() == "headless":
		check(false,"actual renderer required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ",JSON.stringify(control))
	check(control.ok,"unchanged lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var baseline := Selector.palette_for_driver(Palette,Selector.ANGLE_DRIVER_NAME)
	QualificationContext.emit(get_script().resource_path,baseline)
	var targets := {"Reference":make_target(),"Candidate":make_target(),"Adverse":make_target()}
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x,WORLD.y,false,Image.FORMAT_RGH)
	trail_image.fill(Color(0.05,0.03,0,1))
	trail = ImageTexture.create_from_image(trail_image)
	var rows := 0
	var exact_rows := 0
	var adverse_rows := 0
	for channels: int in [1,2]:
		for kind: String in ["legacy","current_building","previous_building"]:
			for blend: float in [0.0,0.375,1.0]:
				var before := domain_plane("building" if kind == "previous_building" else "legacy",1)
				var after := domain_plane("building" if kind == "current_building" else "legacy",0)
				if channels == 1:
					before.convert(Image.FORMAT_R8)
					after.convert(Image.FORMAT_R8)
				var proof := DomainCertificate.new()
				current = proof.create_texture(after)
				previous = proof.create_texture(before)
				var row := {"time":1.625,"camera":Vector2(-0.375,0.625),"native_mapping":true,
					"fitted":Vector4(0.035,0.055,0.905,0.88),"transparent":false,"water":2.0,"blend":blend}
				for arm: String in targets:
					targets[arm].material.shader = baseline
					configure(targets[arm],row)
				check(proof.bind(targets.Candidate.material,targets.Candidate.drawable,current,previous,
					Selector.ANGLE_DRIVER_NAME,CONSERVATIVE_POLICY),"conservative complete pair admits")
				var exact_absent := 31 if kind == "legacy" else 30
				check(proof.status().active and proof.status().exact_absent_families == exact_absent
					and proof.status().absent_families == 30,"actual domain and selected program are independently reported")
				targets.Adverse.material.set_shader_parameter("player_colour",Color(0.13,2.5,0.07,1.0))
				var first: Dictionary = await first_frames(targets)
				var comparison := difference(first.images.Reference,first.images.Candidate)
				var adverse: bool = digest(first.images.Reference) != digest(first.images.Adverse)
				var name := "r%d_%s_%s" % [channels,kind,str(blend)]
				check(comparison.get("exact",false),name+" exact raw HDR")
				check(adverse,name+" changed-player adverse differs")
				if comparison.get("exact",false): exact_rows += 1
				else: retain_failure(name,first.images.Reference,first.images.Candidate,comparison)
				if adverse: adverse_rows += 1
				rows += 1
				comparison.merge({"name":name,"channels":channels,"kind":kind,"blend":blend,
					"adverse_control_differs":adverse,"domain":proof.status(),
					"variant":Selector.provenance(targets.Candidate.material.shader),
					"all_arms_first_draw_usec":first.all_arms_first_draw_usec})
				print("PALETTE_CONSERVATIVE_PROGRAM_RENDER_ROW ",JSON.stringify(comparison))
				proof.retire()
	for arm: String in targets: targets[arm].viewport.queue_free()
	await process_frame
	check(rows == 18,"complete supplemental population")
	print("PALETTE_CONSERVATIVE_PROGRAM_RENDER_RESULT ",JSON.stringify({"rows":rows,"exact_rows":exact_rows,
		"adverse_rows":adverse_rows,"failures":failures,"driver":RenderingServer.get_current_rendering_driver_name(),
		"policy":CONSERVATIVE_POLICY,"forced_angle_source":true,"source_sha256":Palette.code.sha256_text(),
		"readback":"unchanged lossless_rgba16f_via_packed_rgba8",
		"scope":"supplemental18 R8/RG8 legacy/current-building/previous-building at three blends; original populations retained"}))
	quit(1 if failures else 0)
