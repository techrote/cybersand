extends "res://tests/test_palette_static_region_cache.gd"
## Additive complete-byte prefix controls. Original fixed54 stay unchanged.

func prefix_plane(channels: int) -> Image:
	var source := Image.create(2048,1024,false,Image.FORMAT_RG8 if channels == 2 else Image.FORMAT_R8)
	source.fill(Color(0,0,0,1))
	source.fill_rect(Rect2i(0,0,2048,1),Color(1.0/255,0,0,1))
	source.fill_rect(Rect2i(0,0,1,1024),Color(1.0/255,0,0,1))
	return source


func prefix_ownership(channels: int) -> void:
	var proof := Certificate.new()
	var region := Region.new()
	var notified := [0]
	proof.region_invalidated.connect(func() -> void: notified[0] += 1)
	var source := prefix_plane(channels)
	expect(proof.set_region_capture(Region.capture_for_extent(source.get_size()),true),"Main opts into bounded exact prefix")
	var current := proof.create_texture(source)
	var previous := proof.create_texture(source)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette,Selector.ANGLE_DRIVER_NAME)
	material.set_shader_parameter("world_size_px",Vector2(source.get_size()))
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	material.set_shader_parameter("particle_sources_absent",true)
	material.set_shader_parameter("material_program_lut",region.create_program_texture(Appearance.create_program_image()))
	material.set_shader_parameter("material_lut",Appearance.create_texture())
	var drawable := TextureRect.new()
	drawable.material = material
	drawable.texture = current
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var initial: Dictionary = proof.pair_region(current,previous)
	expect(initial.region == Rect2i(0,0,1032,520) and initial.exact_prefix,"full static pair keeps complete captured bytes")
	expect(region._state(proof,material,drawable,current,previous,Vector2(1600,900)).size == Vector2i(1024,512),"original1M GPU cap retained")
	expect(not proof.set_region_capture(Rect2i(0,0,1032,340),true),"no live capture geometry change")
	for first: int in [493,257,252,16,15,0]:
		var changed := source.duplicate()
		changed.set_pixel(1031,first,Color(173.0/255,0.375,0,1))
		var before: int = notified[0]
		expect(proof.publish(current,changed) and notified[0]>before,"changed x-halo publication invalidates before new proof")
		var pair: Dictionary = proof.pair_region(current,previous)
		if first == 0:
			expect(pair.is_empty(),"empty mathematical prefix is not admitted")
		else:
			expect(pair.region == Rect2i(0,0,1032,first) and pair.byte_count == first*1032*channels \
				and Region.static_domain(pair.domain),"first complete nonstatic row bounds exact prefix")
		expect(proof.region_prefix_predicates<=10,"native prefix predicate budget is bounded")
		var state: Dictionary = region._state(proof,material,drawable,current,previous,Vector2(1600,900))
		expect(state.is_empty() if first<16 else state.size == Vector2i(1024,first-8),"eight complete halo rows and minimum geometry retained")
	proof.publish(current,source)
	var other := source.duplicate()
	other.set_pixel(64,200,Color(0,0.75,0,1) if channels == 2 else Color(1.0/255,0,0,1))
	expect(proof.publish(previous,other),"previous-only exact bytes publish")
	var pair: Dictionary = proof.pair_region(current,previous)
	expect(pair.region.size.y==200 and pair.byte_count==200*1032*channels,"same static IDs with different complete bytes shorten prefix")
	expect(region._state(proof,material,drawable,current,previous,Vector2(1600,900)).size==Vector2i(1024,192),"previous condition/history difference retains halo")
	var reverse: Dictionary = proof.pair_region(previous,current)
	expect(reverse==pair,"pair proof is invariant under current/previous slot swap")
	var revision: int = pair.revision
	pair.region = Rect2i()
	pair.domain[0] = 255
	var retained: Dictionary = proof.pair_region(current,previous)
	expect(retained.region.size.y==200 and retained.revision==revision and Region.static_domain(retained.domain),"exported metadata cannot poison cached proof")
	proof.publish(previous,source)
	var beyond := source.duplicate()
	beyond.set_pixel(1032,8,Color(173.0/255,0.375,0,1))
	var before: int = notified[0]
	expect(proof.publish(current,beyond) and notified[0]==before,"exact first pixel beyond x halo preserves publication proof")
	expect(proof.pair_region(current,previous).region.size.y==520,"outside captured dependency does not shorten prefix")
	current.update(beyond.duplicate())
	expect(proof.pair_region(current,previous).is_empty(),"foreign same-byte write invalidates cached prefix")
	proof.publish(current,beyond)
	var record: Dictionary = proof._records[current.get_instance_id()]
	current.changed.disconnect(record.callback)
	expect(proof.pair_region(current,previous).is_empty(),"cached prefix rechecks actual observer ownership")
	current.changed.connect(record.callback)
	expect(proof.pair_region(current,previous).is_empty(),"observer reconnection cannot certify an unknown epoch")
	proof.publish(current,beyond)
	expect(not proof.pair_region(current,previous).is_empty(),"fresh complete publication restores exact prefix")
	var entered := [false]
	var inside := [true]
	var callback := func() -> void:
		if entered[0]: return
		entered[0]=true
		inside[0]=not proof.pair_region(current,previous).is_empty()
	proof.region_invalidated.connect(callback)
	var changed := source.duplicate()
	changed.set_pixel(64,252,Color(173.0/255,0,0,1))
	proof.publish(current,changed)
	expect(entered[0] and not inside[0],"invalidated callback cannot reuse a changing pair")
	proof.region_invalidated.disconnect(callback)
	proof.retire()
	expect(proof.pair_region(current,previous).is_empty(),"retirement clears cached prefix and actual records")
	var small := plane(channels)
	expect(proof.set_region_capture(Region.capture_for_extent(small.get_size()),true),"fresh smaller-world capture configured")
	current=proof.create_texture(small)
	previous=proof.create_texture(small)
	material.set_shader_parameter("world_size_px",Vector2(small.get_size()))
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	drawable.texture=current
	expect(region._state(proof,material,drawable,current,previous,Vector2(1600,900)).size==Vector2i(64,32),"world boundary retains clamped neighbours without shrinking valid full world")
	region.retire()
	proof.retire()
	drawable.free()


func run() -> void:
	Context.emit(get_script().resource_path,Palette)
	for channels: int in [1,2]: prefix_ownership(channels)
	if checks != 86:
		failures += 1
		printerr("PALETTE_STATIC_REGION_PREFIX incomplete additive controls: ",checks)
	print("PALETTE_STATIC_REGION_PREFIX_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"additive actual two-history R8/RG8 prefix geometry, complete bytes and ownership; original fixed54 unchanged",
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"helper_sha256":FileAccess.get_sha256("res://scripts/palette_static_region_cache.gd")}))
	quit(1 if failures else 0)
