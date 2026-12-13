extends "res://tests/probe_foundation_palette_sampling.gd"
## Supplemental raw-HDR differential controls for the owned material-domain
## variant. Original 34/12/139/32, sampling4/24 and strict106/212 remain separate.
## Same direct pipeline means exact raw equality, not a newly widened tolerance.

const DomainCertificate = preload("res://scripts/palette_material_domain_certificate.gd")
const DomainSource = preload("res://scripts/palette_material_domain_variant.gd")
const QualificationContext = preload("res://tests/palette_qualification_context.gd")
## These are independent admission units, each retaining the literal 1200-second
## graphical deadline. The former single26 case exceeded that deadline on ANGLE;
## its CLI is retained for reproducing the failure, never reclassified as passed.
const MASK_BATCHES: Array = [
	[0, 1, 2, 3, 4, 5],
	[6, 7, 8, 9, 10],
	[11, 12, 13, 14, 16],
	[17, 18, 19, 20, 21],
	[22, 24, 25, 26, 28],
]


func domain_plane(kind: String, phase: int) -> Image:
	var ids: Array[int] = [0, 2, 3, 58]
	if kind.begins_with("mask_"):
		var absent := int(kind.trim_prefix("mask_"))
		ids.clear()
		# Every combined-family compiler variant retains all legacy IDs, Mercury
		# and unknown IDs. No family may disappear merely through small fixtures.
		for id: int in range(256):
			var family := 0
			for index: int in range(DomainSource.FAMILIES.size()):
				var span: Array = DomainSource.FAMILIES[index]
				if id >= span[0] and id <= span[1]: family = 1 << index
			if family == 0 or (absent & family) == 0: ids.append(id)
	match kind:
		"legacy":
			for id: int in range(81): ids.append(id)
			for id: int in range(198, 256): ids.append(id)
		"building":
			for id: int in range(81, 132): ids.append(id)
		"exotic":
			for id: int in range(132, 150): ids.append(id)
		"living":
			for id: int in range(150, 161): ids.append(id)
		"laboratory":
			for id: int in range(161, 167): ids.append(id)
		"megaflora":
			for id: int in range(167, 198): ids.append(id)
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			var id := ids[((x / 8) + (y / 8) * 22 + phase) % ids.size()]
			result.set_pixel(x, y, Color(float(id)/255.0, float((x*11+y*23+phase*71)%256)/255.0, 0, 1))
	return result


func retained_publication_controls(targets: Dictionary, baseline: Shader) -> void:
	# Additive controls for Main's actual upload order: replace the former
	# previous slot, then swap both sampler aliases and the drawable. The original
	# 59 rows remain their own complete unchanged numerical population.
	var rows := 0
	var exact_rows := 0
	var adverse_rows := 0
	var retained_rows := 0
	for channels: int in [1, 2]:
		var before := domain_plane("mask_7", 0)
		var after := domain_plane("mask_7", 1)
		if channels == 1:
			before.convert(Image.FORMAT_R8)
			after.convert(Image.FORMAT_R8)
		var proof := DomainCertificate.new()
		current = proof.create_texture(before)
		previous = proof.create_texture(before)
		var row := {"time":1.625,"camera":Vector2(-0.375,0.625),"native_mapping":true,
			"fitted":Vector4(0.035,0.055,0.905,0.88),"transparent":false,"water":2.0,"blend":0.375}
		for arm: String in targets:
			targets[arm].material.shader = baseline
			configure(targets[arm], row)
		check(proof.bind(targets.Candidate.material, targets.Candidate.drawable, current, previous,
			Selector.ANGLE_DRIVER_NAME, "measured") and proof.status().absent_families == 7,
			"retained R%d initial complete-history mask7" % channels)
		var selected: Shader = targets.Candidate.material.shader
		check(proof.publish(previous, after), "retained R%d immutable previous publication" % channels)
		var retained: bool = targets.Candidate.material.shader == selected and proof.status().active \
			and proof.status().retained_publications == 1
		if retained: retained_rows += 1
		check(retained, "retained R%d uses same selected program without fallback" % channels)
		var old_current := current
		current = previous
		previous = old_current
		for arm: String in targets: configure(targets[arm], row)
		check(proof.bind(targets.Candidate.material, targets.Candidate.drawable, current, previous,
			Selector.ANGLE_DRIVER_NAME, "measured") and targets.Candidate.material.shader == selected,
			"retained R%d actual post-swap aliases are revalidated" % channels)
		targets.Adverse.material.set_shader_parameter("player_colour", Color(0.13,2.5,0.07,1.0))
		var first: Dictionary = await first_frames(targets)
		var comparison := difference(first.images.Reference, first.images.Candidate)
		var adverse: bool = digest(first.images.Reference) != digest(first.images.Adverse)
		if comparison.get("exact", false): exact_rows += 1
		if adverse: adverse_rows += 1
		check(comparison.get("exact", false), "retained R%d strict raw HDR equality" % channels)
		check(adverse, "retained R%d changed-player negative control" % channels)
		if not comparison.get("exact", false):
			retain_failure("material-domain-retained-r%d" % channels, first.images.Reference, first.images.Candidate, comparison)
		comparison.merge({"channels":channels,"retained":retained,"domain":proof.status(),
			"adverse_control_differs":adverse,"variant":Selector.provenance(targets.Candidate.material.shader)})
		print("PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_ROW ", JSON.stringify(comparison))
		proof.retire()
		rows += 1
	print("PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ", JSON.stringify({"rows":rows,
		"exact_rows":exact_rows,"adverse_rows":adverse_rows,"retained_rows":retained_rows,"failures":failures,
		"scope":"additive actual ping-pong R8/RG8 controls; original59 population retained"}))


func run() -> void:
	var user_args := OS.get_cmdline_user_args()
	var smoke: bool = "--material-domain-smoke" in user_args
	var mask_coverage: bool = "--material-domain-mask-coverage" in user_args
	var mask_batch := 0
	var batch_arguments := 0
	for argument: String in user_args:
		if not argument.begins_with("--material-domain-mask-batch="): continue
		batch_arguments += 1
		var value := argument.trim_prefix("--material-domain-mask-batch=")
		check(value.is_valid_int() and str(int(value)) == value, "canonical integer mask batch")
		mask_batch = int(value)
		check(mask_batch >= 1 and mask_batch <= MASK_BATCHES.size(), "registered mask batch range")
	check(batch_arguments <= 1 and (batch_arguments == 0 or mask_coverage), "batch selects only additional mask coverage once")
	check(not (smoke and mask_coverage), "smoke and additional mask coverage are separate populations")
	if failures:
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		check(false, "actual renderer required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "unchanged lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var baseline := Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	QualificationContext.emit(get_script().resource_path, baseline)
	var targets := {"Reference":make_target(), "Candidate":make_target(), "Adverse":make_target()}
	for arm: String in targets: targets[arm].material.shader = baseline
	var proof := DomainCertificate.new()
	current = proof.create_texture(domain_plane("legacy", 0))
	previous = proof.create_texture(domain_plane("legacy", 1))
	check(current != null and previous != null and not proof.pair_domain(current,previous).is_empty(), "owned full-plane native certificate")
	if failures:
		quit(1)
		return
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var cases: Array[Dictionary] = []
	if mask_coverage:
		# The unchanged default59 covers these six masks. This separate population
		# exercises the other25 compiled variants plus actual full-program fallback.
		var population_index := 0
		for absent: int in range(32):
			if absent in [31,30,29,27,23,15]: continue
			var kind := "mask_%d" % absent
			if mask_batch == 0 or absent in MASK_BATCHES[mask_batch - 1]:
				cases.append({"name":kind,"kind":kind,"absent":absent,"edit":true,
					"population_index":population_index,
					"mercury_flair40":true,"water":float(absent%3),"blend":0.375})
			population_index += 1
	else:
		for kind: String in ["legacy", "building", "exotic", "living", "laboratory", "megaflora"]:
			if smoke and kind != "legacy": continue
			for water: int in range(3):
				for blend: float in [0.0, 0.375, 1.0]:
					if smoke and (water != 2 or blend != 0.375): continue
					cases.append({"name":"%s_%d_%s"%[kind,water,str(blend)], "kind":kind,"water":float(water),"blend":blend})
		cases.append({"name":"arbitrary_hdr_flairs", "kind":"legacy", "edit":true,"water":2.0,"blend":0.375})
		if not smoke:
			cases.append({"name":"previous_only_building", "kind":"legacy", "previous_kind":"building", "water":2.0,"blend":0.375})
			cases.append({"name":"previous_only_megaflora", "kind":"legacy", "previous_kind":"megaflora", "water":2.0,"blend":0.375})
			cases.append({"name":"negative_extrapolation", "kind":"legacy", "water":2.0,"blend":-0.25})
			cases.append({"name":"positive_extrapolation", "kind":"legacy", "water":2.0,"blend":1.25})
	var index := 0
	var adverse_rows := 0
	var exact_rows := 0
	var mask_population_indices: Array[int] = []
	for row: Dictionary in cases:
		# Batching must not alter any population input: phase, history, shader time
		# and transparency retain the original26 row's global ordinal.
		var population_index: int = row.get("population_index", index)
		if mask_coverage: mask_population_indices.append(population_index)
		check(proof.publish(current,domain_plane(row.kind,population_index)), "current owned publication")
		check(proof.publish(previous,domain_plane(row.get("previous_kind",row.kind),population_index+1)), "previous owned publication")
		var edited := program_image.duplicate()
		if row.get("edit",false):
			# Arbitrary live custom LUT flair/colour/alpha/emission is deliberately
			# outside the specialization proof. Every one of these arms must stay.
			for id: int in range(256):
				edited.set_pixel(2,id,Color(0.125,0.875,0.75,2.5))
				var flair := 40.0 if id == 33 and row.get("mercury_flair40",false) else float(id % 51)
				edited.set_pixel(3,id,Color(1.75,0.65,0.25,flair))
		program.update(edited)
		row["time"] = 1.25 + population_index * 0.375
		row["camera"] = Vector2(-0.375,0.625)
		row["native_mapping"] = true
		row["fitted"] = Vector4(0.035,0.055,0.905,0.88)
		row["transparent"] = population_index % 2 != 0
		for arm: String in targets: configure(targets[arm],row)
		var admitted := proof.bind(targets.Candidate.material,targets.Candidate.drawable,current,previous,Selector.ANGLE_DRIVER_NAME)
		check(admitted == (row.get("absent",1) != 0), "exact variant admission or complete fallback: "+row.name)
		if row.has("absent"):
			check(proof.status().absent_families == row.absent, "actual complete domain equals requested mask: "+row.name)
		targets.Adverse.material.set_shader_parameter("player_colour",Color(0.13,2.5,0.07,1.0))
		var first: Dictionary = await first_frames(targets)
		var comparison := difference(first.images.Reference,first.images.Candidate)
		var adverse: bool = digest(first.images.Reference) != digest(first.images.Adverse)
		if adverse: adverse_rows += 1
		if comparison.get("exact",false): exact_rows += 1
		check(comparison.get("exact",false),"strict raw HDR equality: "+row.name)
		check(adverse,"changed-player negative control: "+row.name)
		if not comparison.get("exact",false): retain_failure("material-domain-"+row.name,first.images.Reference,first.images.Candidate,comparison)
		comparison.merge({"name":row.name,"domain":proof.status(),"adverse_control_differs":adverse,
			"variant":Selector.provenance(targets.Candidate.material.shader),
			"all_arms_first_draw_usec":first.all_arms_first_draw_usec})
		print("PALETTE_MATERIAL_DOMAIN_RENDER_ROW ",JSON.stringify(comparison))
		index += 1
	proof.retire()
	var expected_rows: int = MASK_BATCHES[mask_batch - 1].size() if mask_batch else (26 if mask_coverage else (2 if smoke else 59))
	check(index == expected_rows,"complete supplemental population")
	print("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ",JSON.stringify({"failures":failures,"rows":index,
		"exact_rows":exact_rows,"adverse_rows":adverse_rows,"smoke_only":smoke,"additional_mask_coverage":mask_coverage,
		"additional_mask_batch":mask_batch,"additional_mask_population":26 if mask_coverage else 0,
		"mask_population_indices":mask_population_indices,
		"source_sha256":Palette.code.sha256_text(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"forced_angle_source":true,
		"readback":"unchanged lossless_rgba16f_via_packed_rgba8", "timing_scope":"diagnostic draw/readback; no startup or performance credit"}))
	if not smoke and not mask_coverage: await retained_publication_controls(targets, baseline)
	quit(0 if failures == 0 else 1)
