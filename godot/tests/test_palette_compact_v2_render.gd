extends "res://tests/test_palette_material_domain_render.gd"

# Supplemental exact compact construction: all legacy/unknown/building IDs,
# current/previous planes, R8/RG8, three blends and explicit live flair47/swirl cases.
# Existing686/59/batch2 and conservative338/18 stay separate and unchanged.
const CONSERVATIVE_POLICY := "baseline010-compact-v2"
const COMPACT_SHA256 := "7e38d19bea4180e7915ede19850813c7c83aa87b4ac05a0cc66382b251b86068"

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
		for kind: String in ["legacy","current_building","previous_building", "custom47_empty_unknown", "custom47_building", "custom47_suppressed", "custom_swirl", "custom_swirl_suppressed"]:
			for blend: float in [0.0,0.375,1.0]:
				var custom: bool = kind.begins_with("custom")
				var before := compact_plane(kind,1) if custom else domain_plane("building" if kind == "previous_building" else "legacy",1)
				var after := compact_plane(kind,0) if custom else domain_plane("building" if kind == "current_building" else "legacy",0)
				var live_program := program_image.duplicate()
				if custom:
					for id: int in range(256):
						var emission: Color = live_program.get_pixel(3,id)
						emission.a = float([13,29,39,40,43,44][id % 6]) if kind.begins_with("custom_swirl") else 47.0
						if kind.begins_with("custom_swirl") and id in [12,32,50]: emission.a = 39.0
						live_program.set_pixel(3,id,emission)
				program.update(live_program)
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
				var exact_absent := 30 if kind in ["current_building", "previous_building", "custom47_building", "custom_swirl"] else 31
				check(proof.status().active and proof.status().exact_absent_families == exact_absent
					and proof.status().absent_families == 30
					and proof.status().get("program_construction", "") == "compact-v2"
					and proof.status().get("program_sha256", "") == COMPACT_SHA256
					and targets.Candidate.material.shader.code.sha256_text() == COMPACT_SHA256,
					"actual domain and independently sealed compact program are reported")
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
				print("PALETTE_COMPACT_V2_RENDER_ROW ",JSON.stringify(comparison))
				proof.retire()
	for arm: String in targets: targets[arm].viewport.queue_free()
	await process_frame
	check(rows == 48,"complete supplemental population")
	print("PALETTE_COMPACT_V2_RENDER_RESULT ",JSON.stringify({"rows":rows,"exact_rows":exact_rows,
		"adverse_rows":adverse_rows,"failures":failures,"driver":RenderingServer.get_current_rendering_driver_name(),
		"policy":CONSERVATIVE_POLICY,"forced_angle_source":true,"source_sha256":Palette.code.sha256_text(),
		"readback":"unchanged lossless_rgba16f_via_packed_rgba8",
		"scope":"supplemental48 R8/RG8 all legacy/unknown/building IDs, current/previous, three blends and live flair47 plus six swirl flairs on Empty/unknown/building/suppressed structured; original populations retained"}))
	quit(1 if failures else 0)


func compact_plane(kind: String, phase: int) -> Image:
	if kind == "custom_swirl": return domain_plane("mask_30",phase)
	if kind == "custom47_building": return domain_plane("building",phase)
	var result := Image.create(WORLD.x,WORLD.y,false,Image.FORMAT_RG8)
	var ids: Array[int] = [0]
	if kind == "custom47_empty_unknown":
		for id: int in range(198,256): ids.append(id)
	else:
		ids = [5,7,46,50,55,64,68,69,73,74,75,76,80]
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			var id := ids[((x / 8) + (y / 8) * 22 + phase) % ids.size()]
			if kind in ["custom47_suppressed", "custom_swirl_suppressed"]:
				# Thin1/3 and wider4-cell vertical strips exercise the original
				# across-span threshold, plus IDs that always suppress ordinary flair.
				var width: int = [1,3,4][(x/8 + phase) % 3]
				if x % 8 >= width: id = 0
			result.set_pixel(x,y,Color(float(id)/255.0,float((x*11+y*23+phase*71)%256)/255.0,0,1))
	return result
