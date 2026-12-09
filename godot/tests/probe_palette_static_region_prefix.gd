extends "res://tests/probe_palette_static_region_domain.gd"
## Additive actual prefix and managed-mask7 first-draw HDR controls.
## The original fixed34 and joint12 populations retain their fixed geometry.
const PREFIX_CASES := ["prefix_full_static", "prefix_current_row493", "prefix_previous_row257",
	"prefix_both_row252", "prefix_live_time_reuse", "prefix_rg8_previous_condition200",
	"prefix_minimum_row16", "prefix_insufficient_row15", "prefix_zero_row",
	"prefix_fractional_alpha_restored", "prefix_foreign_same_bytes_fallback", "prefix_republish",
	"prefix_R8_reopen", "prefix_grow_after_republication", "prefix_pending_fill_shrink", "prefix_program_flair_fallback"]


func reset_pair(source: Image) -> void:
	owner.refuse("fixture_prefix_pair_replaced")
	proof.retire()
	require(proof.set_region_capture(Region.capture_for_extent(source.get_size()),true),"Main-selected exact prefix mode")
	current=proof.create_texture(source)
	previous=proof.create_texture(source)
	require(current!=null and previous!=null,"owned immutable complete prefix inputs")


func changed_plane(row: int, channels: int = 2) -> Image:
	var source := joint_plane(channels)
	# Include the complete right halo: the last captured x coordinate can stop
	# the prefix even when the visible1024-wide region contains no new ID.
	source.set_pixel(1031,row,Color(173.0/255,0,0,1))
	return source


func prefix_sample(label: String, expected_height: int = -1) -> void:
	var was_active: bool=owner.status().active
	if expected_height>=0:
		require(was_active and owner.status().logical_size==Vector2i(1024,expected_height),"actual exact-prefix geometry "+label)
	else:
		require(not was_active,"actual direct fallback "+label)
	var metrics: Dictionary=await capture_first_pair(direct,cached,label)
	check(admissible(metrics),"prefix original HDR oracle "+label)
	if was_active:
		require(owner.status().active and not owner.status().pending_draw \
			and cache.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"prefix fill or reuse naturally returned "+label)
	observations.append({"case":label,"comparison":metrics,"region":owner.status(),"cache":cache.status(),
		"candidate_palette":Selector.provenance(cached.material.shader),"reference_palette":Selector.provenance(direct.material.shader),
		"domain":proof.status()})
	print("PALETTE_STATIC_REGION_PREFIX_ROW ",JSON.stringify(observations.back()))


func run() -> void:
	if DisplayServer.get_name()=="headless":quit(2);return
	hdr_readback.initialize(root)
	var control: Dictionary=await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ",JSON.stringify(control))
	check(control.ok,"lossless original HDR reader")
	if not control.ok:quit(3);return
	var initial:=joint_plane()
	reset_pair(initial)
	lut=Appearance.create_texture()
	lut_image=lut.get_image()
	program_image=Appearance.create_program_image()
	program=owner.create_program_texture(program_image)
	direct=target()
	cached=target()
	cache.initialize(cached.viewport)
	refresh_mask7()
	await prefix_sample("prefix_full_static",512)
	proof.publish(current,changed_plane(493))
	require(not cache.active,"new current boundary retires preceding frozen fill")
	refresh_mask7({"blend":0.375})
	await prefix_sample("prefix_current_row493",485)
	proof.publish(previous,changed_plane(257))
	require(not cache.active,"new previous boundary retires preceding frozen fill")
	refresh_mask7({"time":7.5,"blend":0.375,"camera":Vector2(-0.375,0.625)})
	await prefix_sample("prefix_previous_row257",249)
	var mature:=changed_plane(252)
	proof.publish(current,mature)
	proof.publish(previous,mature)
	refresh_mask7()
	await prefix_sample("prefix_both_row252",244)
	var before_fills: int=owner.fills
	refresh_mask7({"time":30.0,"blend":0.375,"camera":Vector2(0.375,-0.625)})
	require(owner.fills==before_fills,"unchanged two-history prefix reuses frozen target across live time/camera/history blend")
	await prefix_sample("prefix_live_time_reuse",244)
	var condition:=mature.duplicate()
	condition.set_pixel(64,200,Color(0,0.75,0,1))
	proof.publish(previous,condition)
	refresh_mask7({"time":30.0,"blend":0.375})
	await prefix_sample("prefix_rg8_previous_condition200",192)
	proof.publish(current,changed_plane(16))
	refresh_mask7()
	await prefix_sample("prefix_minimum_row16",8)
	proof.publish(current,changed_plane(15))
	refresh_mask7({},false)
	await prefix_sample("prefix_insufficient_row15")
	proof.publish(current,changed_plane(0))
	refresh_mask7({},false)
	await prefix_sample("prefix_zero_row")
	proof.publish(current,mature)
	proof.publish(previous,mature)
	var edited:=lut_image.duplicate()
	for x: int in range(64):
		edited.set_pixel(x,0,Color(0.8,0.25,0.65,0.501))
		edited.set_pixel(x,1,Color(0.17,0.93,0.51,0.7495))
	lut.update(edited)
	refresh_mask7({"time":4.75,"player":Vector2(128,96),"player_colour":Color(4.5,1.25,2.75,0.501),"transparent":true})
	await prefix_sample("prefix_fractional_alpha_restored",244)
	current.update(mature.duplicate())
	configure_pair({})
	require(not proof.bind(cached.material,cached.drawable,current,previous,Selector.ANGLE_DRIVER_NAME,"all"),"foreign upload cannot reuse cached prefix or domain proof")
	request({},false)
	await prefix_sample("prefix_foreign_same_bytes_fallback")
	proof.publish(current,mature)
	refresh_mask7()
	await prefix_sample("prefix_republish",244)
	reset_pair(changed_plane(252,1))
	refresh_mask7()
	await prefix_sample("prefix_R8_reopen",244)
	var full_again:=joint_plane(1)
	proof.publish(current,full_again)
	proof.publish(previous,full_again)
	refresh_mask7()
	await prefix_sample("prefix_grow_after_republication",512)
	proof.publish(current,changed_plane(493,1))
	refresh_mask7()
	require(owner.status().pending_draw and cache.active,"larger replacement fill is pending before any returned draw")
	var smaller:=changed_plane(252,1)
	proof.publish(previous,smaller)
	proof.publish(current,smaller)
	require(not owner.status().pending_draw and not cache.active,"same-frame smaller history invalidates the pending fill before draw")
	refresh_mask7()
	await prefix_sample("prefix_pending_fill_shrink",244)
	var changed_program:=program_image.duplicate()
	changed_program.set_pixel(3,0,Color(0.2,0.6,0.8,40))
	program.update(changed_program)
	refresh_mask7({"time":7.5},false)
	await prefix_sample("prefix_program_flair_fallback")
	var labels: Array[String]=[]
	for row: Dictionary in observations:labels.append(String(row.case))
	check(labels==Array(PREFIX_CASES),"complete additive prefix case identities and order")
	require(owner.guarded_fill_returns>0 and owner.guarded_reuse_returns>0,"prefix actual fill and reuse returns observed")
	var return_counts: Dictionary={"fills":owner.guarded_fill_returns,"reuse":owner.guarded_reuse_returns}
	owner.retire()
	proof.retire()
	cache.disable("complete")
	var result: Dictionary={"schema":"cybersand.palette-static-region.render-prefix.v1","smoke_only":false,
		"expected_rows":PREFIX_CASES.size(),"expected_cases":PREFIX_CASES,
		"scope":"additive exact actual-history prefix/mask7 first-draw HDR controls; original34+12 unchanged; no Main/performance/cold admission",
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"shader_sha256":Palette.code.sha256_text(),
		"helper_sha256":FileAccess.get_sha256("res://scripts/palette_static_region_cache.gd"),
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"selector_sha256":FileAccess.get_sha256("res://scripts/palette_shader_selector.gd"),
		"oracle_sha256":FileAccess.get_sha256("res://tests/probe_foundation_palette_prepass.gd"),
		"hdr_reader_sha256":FileAccess.get_sha256("res://tests/hdr_framebuffer_readback.gd"),
		"base_fixture_sha256":FileAccess.get_sha256("res://tests/probe_palette_static_region.gd"),
		"domain_fixture_sha256":FileAccess.get_sha256("res://tests/probe_palette_static_region_domain.gd"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"renderer":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"checks":lifetime_checks,"failures":failures,
		"guarded_return_counts":return_counts,"rows":observations}
	var output:=OS.get_environment("PRESENTATION_PARTIAL_OUTPUT")
	if not output.is_empty():
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify(result,"\t")+"\n");file.close()
	var terminal: Dictionary=result.duplicate()
	terminal.rows=observations.size()
	print("PALETTE_STATIC_REGION_PREFIX_RENDER_RESULT ",JSON.stringify(terminal))
	quit(1 if failures else 0)
