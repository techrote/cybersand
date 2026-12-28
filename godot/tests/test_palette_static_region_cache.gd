extends SceneTree
## Pure ownership/dependency controls. Rendered equivalence is a separate probe.
const Region = preload("res://scripts/palette_static_region_cache.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const Context = preload("res://tests/palette_qualification_context.gd")
var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PALETTE_STATIC_REGION FAILED: ", message)


func plane(channels: int) -> Image:
	var value := Image.create(64, 32, false, Image.FORMAT_R8 if channels == 1 else Image.FORMAT_RG8)
	value.fill(Color(0, 0, 0, 1))
	value.fill_rect(Rect2i(1, 1, 7, 6), Color(1.0/255, 0.25, 0, 1))
	return value


func ownership(channels: int) -> void:
	var proof := Certificate.new()
	var signal_count := [0]
	var domain_revocations := [0]
	var notified := func() -> void: signal_count[0] += 1
	var revoked := func() -> void: domain_revocations[0] += 1
	proof.region_invalidated.connect(notified)
	proof.revoked.connect(revoked)
	expect(not proof.set_region_capture(Rect2i()) and not proof.set_region_capture(Rect2i(-1, 0, 8, 8)), "empty/negative capture refuses")
	expect(not proof.set_region_capture(Rect2i(0, 0, 1041, 8)) and not proof.set_region_capture(Rect2i(0, 0, 1040, 529)), "bounded dimensions")
	expect(not proof.set_region_capture(Rect2i(2147483640, 0, 16, 16)), "overflowing rectangle end refuses")
	var capture := Rect2i(0, 0, 16, 16)
	expect(proof.set_region_capture(capture), "capture configured before publication")
	var source := plane(channels)
	var current := proof.create_texture(source)
	var previous := proof.create_texture(source)
	var before: Dictionary = proof.pair_region(current, previous)
	expect(not before.is_empty() and before.region == capture and Region.static_domain(before.domain), "both immutable slots certify")
	expect(before.byte_count == capture.get_area() * channels and not before.has("bytes"), "exact R8/RG8 extent without exported payload alias")
	expect(not proof.set_region_capture(Rect2i(0, 0, 8, 8)), "live capture cannot change geometry")
	var immutable_revision: int = before.revision
	before.domain[0] = 197
	source.set_pixel(0, 0, Color(197.0/255, 1, 0, 1))
	var after_mutation: Dictionary = proof.pair_region(current, previous)
	expect(not after_mutation.is_empty() and after_mutation.revision == immutable_revision \
		and Region.static_domain(after_mutation.domain), "consumer/caller mutations cannot alias queued bytes or mask")
	var changed := plane(channels)
	changed.set_pixel(40, 20, Color(33.0/255, 1, 0, 1))
	var count: int = signal_count[0]
	expect(proof.publish(current, changed) and not proof.pair_region(current, previous).is_empty(), "outside change retains complete regional proof")
	expect(signal_count[0] == count and domain_revocations[0] == 0, "unchanged region preserves generic consumer without unrelated cache revocation")
	changed.set_pixel(4, 4, Color(0, 0, 0, 1))
	expect(proof.publish(current, changed) and proof.pair_region(current, previous).is_empty(), "one changed history refuses")
	expect(signal_count[0] > count and domain_revocations[0] == 0, "changed region notifies generic consumer immediately")
	expect(proof.publish(previous, changed) and not proof.pair_region(current, previous).is_empty(), "complete matching history readmits")
	if channels == 2:
		var condition := changed.duplicate()
		condition.set_pixel(3, 3, Color(1.0/255, 0.75, 0, 1))
		expect(proof.publish(previous, condition) and proof.pair_region(current, previous).is_empty(), "same IDs with changed conditions cannot reuse")
		proof.publish(previous, changed)
	count = signal_count[0]
	current.update(changed.duplicate())
	expect(signal_count[0] > count and proof.pair_region(current, previous).is_empty(), "foreign same bytes still revoke publication custody")
	proof.publish(current, changed)
	var record: Dictionary = proof._records[current.get_instance_id()]
	current.changed.disconnect(record.callback)
	expect(proof.pair_region(current, previous).is_empty() and proof.pair_domain(current, previous).is_empty(), "missing texture observer fails closed")
	current.changed.connect(record.callback)
	expect(proof.pair_region(current, previous).is_empty(), "reconnection cannot resurrect unobserved epoch")
	expect(proof.publish(current, changed) and not proof.pair_region(current, previous).is_empty(), "fresh full publication can recertify observed resource")
	var nested := [false]
	var reentered := [true]
	var nested_listener := func() -> void:
		if nested[0]: return
		nested[0] = true
		reentered[0] = proof.publish(current, changed)
	proof.region_invalidated.connect(nested_listener)
	var different := changed.duplicate()
	different.set_pixel(2, 2, Color(0, 0, 0, 1))
	proof.publish(current, different)
	expect(nested[0] and not reentered[0] and proof.pair_region(current, previous).is_empty(), "notification reentry cannot certify or recurse")
	proof.region_invalidated.disconnect(nested_listener)
	proof.retire()
	expect(proof.pair_region(current, previous).is_empty() and proof.status().captured_region == Rect2i(), "retire clears both proofs")
	proof.region_invalidated.disconnect(notified)
	proof.revoked.disconnect(revoked)


func dependencies() -> void:
	var region := Region.new()
	var proof := Certificate.new()
	var source := plane(2)
	proof.set_region_capture(Region.capture_for_extent(source.get_size()))
	var current := proof.create_texture(source)
	var previous := proof.create_texture(source)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	material.set_shader_parameter("world_size_px", Vector2(source.get_size()))
	material.set_shader_parameter("current_world_texture", current)
	material.set_shader_parameter("previous_world_texture", previous)
	material.set_shader_parameter("particle_sources_absent", true)
	var program := region.create_program_texture(Appearance.create_program_image())
	if program == null:
		expect(false, "canonical instruction image was refused")
		region.retire()
		proof.retire()
		return
	material.set_shader_parameter("material_program_lut", program)
	var lut := Appearance.create_texture()
	material.set_shader_parameter("material_lut", lut)
	var drawable := TextureRect.new()
	drawable.material = material
	drawable.texture = current
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var baseline: Dictionary = region._state(proof, material, drawable, current, previous, Vector2(1600, 900))
	expect(not baseline.is_empty(), "complete narrow static dependency state")
	var bound: bool = proof.bind(material,drawable,current,previous,Selector.ANGLE_DRIVER_NAME,"startup")
	var provenance: Dictionary = Selector.provenance(material.shader)
	expect(bound and provenance.variant=="angle_bounded_crossfade" and provenance.program_specialization=="material_domain" \
		and provenance.absent_material_families==31,"regional listeners preserve actual startup31 binding and original rendering contract")
	baseline=region._state(proof,material,drawable,current,previous,Vector2(1600,900))
	expect(not baseline.is_empty(),"regional proof observes generated startup shader without callback conflict")
	for name: String in ["presentation_time_override", "snapshot_blend"]:
		material.set_shader_parameter(name, 0.375)
		expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)) == baseline, "proved independence of " + name)
	for setting: Array in [["vapour_trail_strength", 0.5], ["water_presentation_mode", 1.0], ["particle_sources_absent", false]]:
		material.set_shader_parameter(setting[0], setting[1])
		expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)).is_empty(), "live effect refuses " + str(setting[0]))
		material.set_shader_parameter(setting[0], true if setting[0] == "particle_sources_absent" else null)
	material.set_shader_parameter("player_origin_px", Vector2(5, 5))
	expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)) != baseline, "player overlay invalidates stable fill")
	material.set_shader_parameter("player_origin_px", null)
	proof.region_invalidated.disconnect(region._region_invalidated)
	expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)).is_empty(), "missing regional observer refuses")
	proof.region_invalidated.connect(region._region_invalidated)
	var edited := Appearance.create_program_image()
	edited.set_pixel(3, 0, Color(0.2, 0.6, 0.8, 40))
	program.update(edited)
	expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)).is_empty(), "arbitrary live flair remains direct")
	program.update(Appearance.create_program_image())
	expect(region._state(proof, material, drawable, current, previous, Vector2(1600, 900)).is_empty(), "unknown update cannot reconstruct canonical floating proof")
	region.retire()
	proof.retire()
	drawable.free()


func run() -> void:
	Context.emit(get_script().resource_path, Palette)
	expect(Region.logical_size(Vector2i(2048,1024), Vector2(1600,900)) == Vector2i(1024,512), "original 1M storage cap")
	expect(Region.logical_size(Vector2i(2048,1024), Vector2(1600,800)) == Vector2i(1024,468), "original display-cost bound")
	expect(Region.logical_size(Vector2i(2048,1024), Vector2(INF,900)) == Vector2i.ZERO, "nonfinite display refuses")
	for channels: int in [1, 2]: ownership(channels)
	dependencies()
	if checks != 54:
		failures += 1
		printerr("PALETTE_STATIC_REGION incomplete registered control population: ",checks)
	print("PALETTE_STATIC_REGION_RESULT ", JSON.stringify({"checks":checks,"failures":failures,
		"scope":"bounded immutable region ownership and live dependency controls; no rendered/performance/admission credit"}))
	quit(1 if failures else 0)
