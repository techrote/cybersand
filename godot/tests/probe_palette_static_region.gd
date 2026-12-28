extends "res://tests/probe_foundation_palette_prepass.gd"
## The production certificate/helper owns every fill and refusal in this probe.
## Raw first-draw comparisons use the unchanged original HDR reader/tolerances.
const Region = preload("res://scripts/palette_static_region_cache.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const EXTENT := Vector2i(2048,1024)
const RASTER := Vector2i(1600,900)
var observations: Array[Dictionary] = []
var lifetime_checks := 0
var owner = Region.new()
var proof = Certificate.new()
var cache = Cache.new()
var direct: Dictionary
var cached: Dictionary


func require(ok: bool, message: String) -> void:
	lifetime_checks += 1
	check(ok, message)


func target() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = RASTER
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var background := ColorRect.new()
	background.size = Vector2(RASTER)
	background.color = Color(0.27,0.13,0.39,1)
	viewport.add_child(background)
	var drawable := TextureRect.new()
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.size = Vector2(RASTER)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette,Selector.ANGLE_DRIVER_NAME)
	drawable.material = material
	viewport.add_child(drawable)
	return {"viewport":viewport,"background":background,"drawable":drawable,"material":material}


func initial_plane(channels: int = 2) -> Image:
	var image := Image.create(EXTENT.x,EXTENT.y,false,Image.FORMAT_RG8 if channels == 2 else Image.FORMAT_R8)
	image.fill(Color(0,0,0,1))
	image.fill_rect(Rect2i(0,0,2048,1),Color(1.0/255,0,0,1))
	image.fill_rect(Rect2i(0,0,1,1024),Color(1.0/255,0,0,1))
	image.fill_rect(Rect2i(32,32,96,16),Color(1.0/255,0,0,1))
	image.fill_rect(Rect2i(1024,544,512,240),Color(14.0/255,0,0,1))
	image.fill_rect(Rect2i(1536,544,256,240),Color(33.0/255,0.5,0,1))
	return image


func configure_target(value: Dictionary, settings: Dictionary) -> void:
	var view := Vector2(EXTENT)
	var camera: Vector2 = settings.get("camera",Vector2.ZERO)
	var fitted: Vector4 = settings.get("fitted",Vector4(0,0,1,1))
	var origin := Vector2(fitted.x,fitted.y)*Vector2(RASTER)
	var pixels := Vector2(fitted.z,fitted.w)*Vector2(RASTER)
	var reciprocal := view/pixels
	var values := {"current_world_texture":current,"previous_world_texture":previous,
		"material_lut":lut,"material_program_lut":program,"world_size_px":Vector2(EXTENT),
		"view_size_px":view,"camera_origin_px":camera,"view_rect_uv":fitted,
		"native_pixel_mapping_enabled":true,"content_screen_origin":origin,"content_screen_size":pixels,
		"world_zero_screen":origin-camera/reciprocal,"world_units_per_screen_pixel":reciprocal,
		"condition_projection_enabled":1.0,"water_presentation_mode":0.0,
		"snapshot_blend":settings.get("blend",1.0),"presentation_time_override":settings.get("time",0.125),
		"vapour_trail_strength":0.0,"particle_sources_absent":true,
		"player_origin_px":settings.get("player",Vector2(-1000,-1000)),"player_size_px":Vector2(40,60),
		"player_colour":settings.get("player_colour",Color(0.12,1,0.88,1)),
		"rigid_body_data_0":Vector4(-1000,-1000,8,14),"rigid_body_data_1":Vector4(-1000,-1000,8,14),
		"rigid_body_data_2":Vector4(-1000,-1000,8,14)}
	for key: String in values: value.material.set_shader_parameter(key,values[key])
	value.drawable.texture=current
	value.background.visible=not settings.get("transparent",false)


func configure_pair(settings: Dictionary) -> void:
	configure_target(direct,settings)
	configure_target(cached,settings)


func request(settings: Dictionary = {}, expected: bool = true) -> bool:
	var fitted: Vector4 = settings.get("fitted",Vector4(0,0,1,1))
	var display := Vector2(fitted.z,fitted.w)*Vector2(RASTER)
	var active: bool = owner.update(cache,proof,cached.material,cached.drawable,current,previous,
		Vector2(EXTENT),settings.get("camera",Vector2.ZERO),display,true)
	require(active == expected,"production region admission/refusal")
	owner.guard(proof,cached.material,cached.drawable,current,previous,display)
	require(cache.active == expected,"first-draw production guard")
	return active


func sample(label: String) -> void:
	var was_active: bool = owner.status().active
	var metrics: Dictionary = await capture_first_pair(direct,cached,label)
	check(admissible(metrics),"production partial equivalence "+label)
	if was_active:
		require(owner.status().active and not owner.status().pending_draw \
			and cache.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"actual frozen target returned "+label)
	observations.append({"case":label,"comparison":metrics,"region":owner.status(),"cache":cache.status()})
	print("PALETTE_STATIC_REGION_ROW ",JSON.stringify(observations.back()))


func reset_pair(source: Image) -> void:
	owner.refuse("fixture_pair_replaced")
	proof.retire()
	require(proof.set_region_capture(Region.capture_for_extent(source.get_size())),"fixed bounded region before both uploads")
	current=proof.create_texture(source)
	previous=proof.create_texture(source)
	require(current!=null and previous!=null,"owned immutable full textures")


func refresh(settings: Dictionary = {}) -> void:
	configure_pair(settings)
	request(settings)


func bind_program() -> bool:
	program=owner.create_program_texture(program_image)
	if program!=null: return true
	check(false,"canonical program texture refused at "+str(program_image.get_size()))
	owner.retire()
	proof.retire()
	quit(1)
	return false


func run() -> void:
	if DisplayServer.get_name()=="headless":quit(2);return
	hdr_readback.initialize(root)
	var control: Dictionary=await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ",JSON.stringify(control))
	check(control.ok,"lossless original HDR reader")
	if not control.ok:quit(3);return
	var initial:=initial_plane()
	reset_pair(initial)
	lut=Appearance.create_texture()
	lut_image=lut.get_image()
	program_image=Appearance.create_program_image()
	if not bind_program():return
	direct=target()
	cached=target()
	cache.initialize(cached.viewport)
	refresh()
	await sample("first_owned_fill")
	var stable_cases: Array[Dictionary]=[{"name":"live_time","time":7.5},
		{"name":"fractional_camera","time":20.0,"camera":Vector2(-0.375,0.625)},
		{"name":"fitted_history","time":21.25,"blend":0.375,"camera":Vector2(0.375,-0.625),"fitted":Vector4(0.035,0.055,0.905,0.88)}]
	for settings: Dictionary in stable_cases:
		refresh(settings)
		await sample(settings.name)
	for alpha: float in [0.125,0.501,0.875,1.0]:
		var edited:=lut_image.duplicate()
		for x: int in range(64):
			edited.set_pixel(x,0,Color(0.8,0.25,0.65,alpha))
			edited.set_pixel(x,1,Color(0.17,0.93,0.51,1.0-alpha/2.0))
		lut.update(edited)
		require(not cache.active,"live fractional-alpha LUT disables old target immediately")
		var settings: Dictionary={"time":4.75,"player":Vector2(128,96),"player_colour":Color(4.5,1.25,2.75,alpha),"transparent":true}
		refresh(settings)
		await sample("fractional_alpha_hdr_"+str(alpha))
	lut.update(lut_image.duplicate())
	if "--static-region-alpha-smoke" not in OS.get_cmdline_user_args():
		refresh()
		await sample("canonical_lut_restored")
		var outside:=initial.duplicate()
		outside.fill_rect(Rect2i(1200,600,40,20),Color(3.0/255,0.7,0,1))
		var fills: int=owner.fills
		proof.publish(current,outside)
		require(cache.active,"owned outside-region change retains immutable cached samples")
		refresh({"time":8.0,"blend":0.375})
		require(owner.fills==fills,"outside change needs no new regional draw")
		await sample("outside_region_publication")
		for adversary: String in ["previous_history","halo","foreign_same_bytes","pending_disabled","pending_clone_uniform","missing_return_observer","returned_reactivated","clone_uniform","player_overlay","program_flair"]:
			proof.publish(current,initial)
			proof.publish(previous,initial)
			refresh()
			await sample(adversary+"_baseline")
			if adversary=="previous_history":
				var changed:=initial.duplicate()
				changed.fill_rect(Rect2i(128,96,128,64),Color(3.0/255,1,0,1))
				proof.publish(previous,changed)
				configure_pair({"blend":0.375})
			elif adversary=="halo":
				var changed:=initial.duplicate()
				changed.fill_rect(Rect2i(1,512,1022,1),Color(1.0/255,0,0,1))
				proof.publish(current,changed)
			elif adversary=="foreign_same_bytes": current.update(initial.duplicate())
			elif adversary=="pending_disabled":
				owner.refuse("new_fill")
				request()
				cache.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
			elif adversary=="pending_clone_uniform":
				owner.refuse("new_fill")
				request()
				cache.material.set_shader_parameter("player_origin_px",Vector2(128,96))
			elif adversary=="missing_return_observer":
				owner.refuse("new_fill")
				request()
				RenderingServer.frame_post_draw.disconnect(owner._returned)
			elif adversary=="returned_reactivated": cache.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
			elif adversary=="clone_uniform": cache.material.set_shader_parameter("player_origin_px",Vector2(128,96))
			elif adversary=="player_overlay": configure_pair({"player":Vector2(128,96)})
			else:
				var edited:=program_image.duplicate()
				edited.set_pixel(3,0,Color(0.2,0.6,0.8,40))
				program.update(edited)
			owner.guard(proof,cached.material,cached.drawable,current,previous,Vector2(RASTER))
			require(not cache.active and not owner.status().active,"first-draw refusal "+adversary)
			await sample(adversary+"_direct_fallback")
			if adversary=="program_flair" and not bind_program():return
		reset_pair(initial_plane(1))
		refresh()
		await sample("R8_reset_reopen")
		var changed_extent:=Image.create(1024,768,false,Image.FORMAT_R8)
		changed_extent.fill(Color(0,0,0,1))
		changed_extent.fill_rect(Rect2i(32,32,128,32),Color(1.0/255,0,0,1))
		reset_pair(changed_extent)
		configure_pair({}) # old world_size must refuse until Main updates its full view.
		request({},false)
		await sample("resize_before_alias_update_direct_fallback")
		for value: Dictionary in [direct,cached]:
			value.material.set_shader_parameter("world_size_px",Vector2(changed_extent.get_size()))
			value.material.set_shader_parameter("view_size_px",Vector2(changed_extent.get_size()))
			value.material.set_shader_parameter("world_units_per_screen_pixel",Vector2(changed_extent.get_size())/Vector2(RASTER))
		require(owner.update(cache,proof,cached.material,cached.drawable,current,previous,Vector2(changed_extent.get_size()),Vector2.ZERO,Vector2(RASTER),true),"resized complete proof readmits")
		owner.guard(proof,cached.material,cached.drawable,current,previous,Vector2(RASTER))
		await sample("resize_after_full_alias_update")
		var small:=Image.create(64,32,false,Image.FORMAT_R8)
		small.fill(Color(0,0,0,1))
		small.fill_rect(Rect2i(4,4,32,8),Color(1.0/255,0,0,1))
		reset_pair(small)
		configure_pair({})
		for value: Dictionary in [direct,cached]:
			value.material.set_shader_parameter("world_size_px",Vector2(small.get_size()))
			value.material.set_shader_parameter("view_size_px",Vector2(small.get_size()))
			value.material.set_shader_parameter("world_units_per_screen_pixel",Vector2(small.get_size())/Vector2(RASTER))
		require(proof.bind(cached.material,cached.drawable,current,previous,Selector.ANGLE_DRIVER_NAME,"startup"),"startup31 binds with regional resource listeners")
		require(not owner.update(cache,proof,cached.material,cached.drawable,current,previous,Vector2(small.get_size()),Vector2.ZERO,Vector2(RASTER),true) \
			and owner.reason=="ordinary_grid_eligible","ordinary startup grid remains first choice")
		cache.update(cached.material,current,Vector2(small.get_size()),Vector2.ZERO,Vector2(RASTER),true)
		require(cache.active and not owner.status().active \
			and Selector.provenance(cached.material.shader).absent_material_families==31,"ordinary cache and startup31 remain active together")
		await sample("ordinary_grid_startup31")
	var expected_rows:=34 if "--static-region-alpha-smoke" not in OS.get_cmdline_user_args() else 8
	check(observations.size()==expected_rows,"complete registered regional population")
	require(owner.guarded_fill_returns>0 and owner.guarded_reuse_returns>0,"actual guarded fills and reused returned frames observed")
	var return_counts: Dictionary={"fills":owner.guarded_fill_returns,"reuse":owner.guarded_reuse_returns}
	owner.retire()
	proof.retire()
	cache.disable("complete")
	var result: Dictionary={"schema":"cybersand.palette-static-region.render.v1",
		"smoke_only":"--static-region-alpha-smoke" in OS.get_cmdline_user_args(),"expected_rows":expected_rows,
		"scope":"production bounded regional lifetime/first-draw HDR controls; no Main/performance/cold/admission credit",
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"shader_sha256":Palette.code.sha256_text(),
		"helper_sha256":FileAccess.get_sha256("res://scripts/palette_static_region_cache.gd"),
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"oracle_sha256":FileAccess.get_sha256("res://tests/probe_foundation_palette_prepass.gd"),
		"hdr_reader_sha256":FileAccess.get_sha256("res://tests/hdr_framebuffer_readback.gd"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"renderer":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"checks":lifetime_checks,"failures":failures,
		"guarded_return_counts":return_counts,"rows":observations}
	var output:=OS.get_environment("PRESENTATION_PARTIAL_OUTPUT")
	if not output.is_empty():
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify(result,"\t")+"\n");file.close()
	var terminal: Dictionary=result.duplicate()
	terminal.rows=observations.size()
	print("PALETTE_STATIC_REGION_RENDER_RESULT ",JSON.stringify(terminal))
	quit(1 if failures else 0)
