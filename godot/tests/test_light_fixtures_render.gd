extends SceneTree
# Real Vulkan pixels, in the ordinary Workbench: a slab in a beam, its shadow while it falls, a second lamp that must not
# notice, and a blocker outside the picture. The Vulkan gate (tools/material_render/gate.py) runs it with --require-vulkan,
# where no RenderingDevice is a failure. The ordinary suite runs it on the Compatibility renderer, which has none: there it
# checks what a player without Vulkan gets, the same map, the same list of lights to edit and save, and an unlit picture.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
var failures: Array[String] = []
var seen := {}
var trace := {}

func check(ok: bool, what: String) -> void:
	if not ok: failures.append(what); push_error(what)

func _initialize() -> void: run.call_deferred()

func wait(n: int) -> void:
	for i: int in n: await process_frame

# Mean colour of a patch of the World, in cells.
func patch(cells: Rect2) -> Color:
	await wait(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var area: Rect2 = host.view_content_rect()
	var place: Transform2D = host._world_view_screen_transform()
	var sum := Color(0,0,0)
	var n := 0
	for y: int in 8: for x: int in 8:
		var cell := cells.position+cells.size*Vector2(x+0.5,y+0.5)/8.0
		var at: Vector2 = place*(area.position+(cell-Vector2(host.camera_origin))/Vector2(host.current_view_size)*area.size)
		if not Rect2(Vector2.ZERO,image.get_size()).has_point(at): continue
		sum += image.get_pixelv(Vector2i(at))
		n += 1
	return sum/maxi(n,1)

# Sample the beam's haze channel through a tiny viewport so the live compute
# images need no CPU readback usage or test-only shader switches.
func check_haze(relief: CyberMaterialRelief) -> void:
	var origin := Vector2i(relief.material.get_shader_parameter("window_origin"))
	var size_ := Vector2i(relief.material.get_shader_parameter("window_size"))
	var quality: float = relief.settings.quality
	var saved: Variant = relief.fixtures
	var key := CyberLightFixtures.fresh("key",Vector2.ZERO)
	key.shadows = false
	relief.fixtures = [key]
	var reader := SubViewport.new()
	reader.size = Vector2i(2,2)
	reader.transparent_bg = true
	reader.world_2d = World2D.new()
	reader.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(reader)
	var sample_ := Sprite2D.new()
	sample_.centered = false
	sample_.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sample_.texture = relief._views.beam
	reader.add_child(sample_)
	var preview := preload("res://scripts/workbench_true_preview.gd").new()
	var cells := PackedInt32Array()
	cells.resize(25*25)
	for edge: bool in [false,true]:
		# Tap 9 (zero-based) reaches two blocks left. At the partial final block
		# the last tap reaches outside the computed window, still in Play.
		var pixel := size_-Vector2i.ONE if edge else Vector2i(168,128)
		var tap := Vector2i(3,11) if edge else Vector2i(-9,4)
		sample_.position = -Vector2(pixel)
		relief.settings.quality = 0.0 if edge else 1.0
		for smoke: bool in [true,false]:
			cells[(12+tap.y)*25+12+tap.x] = 4 if smoke else 0
			check(preview.show(host.world_view,null,host.world_shader,{"size":Vector2i(25,25),"materials":cells},
				origin+pixel-Vector2i(12,12),false,int(smoke)),"install one haze sample")
			await wait(4)
			await RenderingServer.frame_post_draw
			var haze := reader.get_texture().get_image().get_pixel(0,0).a
			check(absf(haze-(1.0/12.0 if smoke else 0.0)) < 0.01,"haze at %s with smoke=%s measured %.3f" % [pixel,smoke,haze])
	preview.end()
	reader.queue_free()
	relief.fixtures = saved
	relief.settings.quality = quality

func run() -> void:
	var lit := RenderingServer.get_rendering_device() != null
	if not lit and "--require-vulkan" in OS.get_cmdline_user_args():
		check(false,"this run asked for Vulkan and has no RenderingDevice: "+RenderingServer.get_current_rendering_driver_name())
		finish()
		return
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	while host.shared_workbench == null or host.shared_workbench.applied.is_empty() or host.shared_workbench.busy(): await process_frame
	wb = host.shared_workbench
	check(Maps._install(wb,"shutter","","",lit),"the shutter start opens: "+str(wb.message))
	await wait(40)
	while current_scene == null or current_scene.get("shared_workbench") == null: await process_frame
	host = current_scene
	wb = host.shared_workbench
	while wb.busy() or wb.presenting or (lit and not wb.breakable.awake): await process_frame
	if not lit:
		await fallback()
		finish()
		return
	wb.lighting.change("on",true)
	wb.lighting.values.merge({"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"placed":1.0},true)
	wb.lighting.apply(false)
	wb._select_camera_mode(0)
	wb._set_view(Vector2(1640,540),Vector2i(450,195))
	await wait(30)
	host.material_relief.settings.still = 1.0
	var before_slab := Rect2(1740,596,20,20)
	var behind := Rect2(1840,600,30,14)
	var warm := Rect2(1975,600,24,16)
	seen.near_shut = await patch(before_slab)
	seen.behind_shut = await patch(behind)
	seen.warm_shut = await patch(warm)
	check(seen.near_shut.b > seen.near_shut.r+0.12,"the beam reaches the slab")
	check(seen.behind_shut.b < seen.near_shut.b*0.45,"the slab keeps the beam from what is behind it")
	check(seen.warm_shut.r > seen.warm_shut.b+0.06,"the warm lamp shines beyond it")
	var relief: CyberMaterialRelief = host.material_relief
	var total := relief.shadow_total
	check(relief.shadow_slots == 2 and total >= 2,"both original ray rows were submitted")
	var own: Array = wb.strata.placed_lights().duplicate(true)
	own[0].colour = "ff5533"
	relief.fixtures = own
	seen.red = await patch(before_slab)
	check(seen.red.r > seen.near_shut.r+0.08 and relief.shadow_total == total,"colour changes immediately with no new rays")
	own[0].colour = "4fe9ff"
	own[0].mounted = true
	own[0].shadows = false
	seen.unshadowed = await patch(behind)
	check(seen.unshadowed.b > seen.behind_shut.b+0.1 and relief.shadow_total == total,"a held lamp with no shadows shines through the shutter")
	var preview := preload("res://scripts/workbench_true_preview.gd").new()
	var empty := PackedInt32Array()
	empty.resize(49)
	check(preview.show(host.world_view,null,host.world_shader,{"size":Vector2i(7,7),"materials":empty},Vector2i(1663,603),false,0),"the mount eraser preview is installed")
	seen.unheld = await patch(before_slab)
	check(seen.unheld.b < seen.near_shut.b*0.5,"erasing the mount puts out even an unshadowed lamp")
	preview.end()
	seen.restored = await patch(before_slab)
	check(seen.restored.b > seen.unheld.b+0.12,"restoring the source relights it")
	await check_haze(relief)
	own[0].mounted = false
	own[0].shadows = true
	await wait(5)
	total = relief.shadow_total
	var level := int(relief.settings.quality)
	relief.settings.quality = (level+1)%3
	seen.quality = await patch(behind)
	check(relief.shadow_total == total+2 and seen.quality.b < seen.near_shut.b*0.45,"quality replacement fills both rows of the new atlas exactly once")
	relief.settings.quality = level
	await wait(5)
	total = relief.shadow_total
	# The slab and the projector both outside the picture: the shadow is still in it.
	wb._set_view(Vector2(1815,570),Vector2i(160,70))
	await wait(20)
	seen.behind_off = await patch(behind)
	check(absf(seen.behind_off.b-seen.behind_shut.b) < 0.04,"a blocker outside the picture still blocks")
	check(relief.shadow_total == total,"panning without changing a point projection reuses its rays")
	wb._set_view(Vector2(1640,540),Vector2i(450,195))
	# One lamp put out must leave the other exactly as it was.
	own[0].on = false
	host.material_relief.fixtures = own
	await wait(12)
	seen.warm_alone = await patch(warm)
	check(absf(seen.warm_alone.r-seen.warm_shut.r) < 0.02 and absf(seen.warm_alone.b-seen.warm_shut.b) < 0.02,"the warm lamp does not depend on the blocked beam")
	# Past the last ray map: eight strips off to one side, then a key, then the two lamps of the scene. Then one more
	# strip than a scene may hold. Neither may change what the others show.
	own[0].on = true
	var Lights: GDScript = load("res://scripts/light_fixtures.gd")
	var crowd: Array = []
	for i: int in 8:
		crowd.append(Lights.fresh("strip",Vector2(200+i*60,1500)))
		crowd[-1].reach = 60.0
	crowd.append(Lights.fresh("key",Vector2(100,100)))
	crowd[-1].strength = 0.0
	host.material_relief.fixtures = crowd+own
	await wait(12)
	seen.warm_crowd = await patch(warm)
	seen.near_crowd = await patch(before_slab)
	check(absf(seen.warm_crowd.r-seen.warm_shut.r) < 0.02 and absf(seen.near_crowd.b-seen.near_shut.b) < 0.02,"eight strips ahead of them take nothing from the scene's lamps")
	crowd[-1].merge({"strength":1.5,"shadows":false,"colour":"ffffff","soft":0.0},true)
	await wait(12)
	seen.key_crowd = await patch(behind)
	check(seen.key_crowd.g > seen.behind_shut.g+0.05,"a key after eight strips still shines")
	host.material_relief.fixtures = null
	var over: Array = wb.strata.placed_lights().duplicate(true)
	while over.size() <= Lights.MOST: over.append(Lights.fresh("strip",Vector2(300,1500)))
	check(not wb.strata.set_scenery({"lights":over}) and wb.strata.placed_lights().size() == 2,"one light too many is refused and the scene keeps its own")
	await wait(12)
	seen.warm_after = await patch(warm)
	check(absf(seen.warm_after.r-seen.warm_shut.r) < 0.02,"and still draws them")
	var ctl: Node = host.workbench_mechanics
	var cells: Array[Vector2i] = []
	for y: int in range(570,576): for x: int in range(1803,1806): cells.append(Vector2i(x,y))
	ctl.settle_for_pause()
	var initial := relief.shadow_counts.duplicate()
	var frame := relief.frames
	check(ctl.sever(cells,true).accepted,"the hanger is cut")
	wb.toggle_pause()
	var start: int = ctl.completed_intervals
	var t := Time.get_ticks_msec()
	while ctl.completed_intervals-start < 260 and Time.get_ticks_msec()-t < 600000:
		await process_frame
		if not trace.has("first_beam_frame") and relief.shadow_counts[0] > initial[0]:
			trace.first_beam_frame = relief.frames-frame
			trace.first_beam_turn = ctl.completed_intervals-start
		if not trace.has("first_fill_turn") and relief.shadow_counts[1] > initial[1]:
			trace.first_fill_turn = ctl.completed_intervals-start
	wb.toggle_pause()
	seen.behind_open = await patch(behind)
	seen.warm_open = await patch(warm)
	trace.beam_rows = relief.shadow_counts[0]-initial[0]
	trace.fill_rows = relief.shadow_counts[1]-initial[1]
	trace.frames = relief.frames-frame
	# The lower end of the rotating slab eventually swings into the warm
	# lamp's reach. Before that, the cut only disturbs the projector.
	check(trace.get("first_beam_frame",999) <= 4 and trace.get("first_fill_turn",260) > 20,"the cut promptly renews the beam alone")
	check(trace.beam_rows > 1 and trace.fill_rows < trace.beam_rows,"the moving shutter renews the projector independently of the fill")
	check(seen.behind_open.b > seen.behind_shut.b+0.10,"with the slab down the beam goes through")
	check(seen.warm_open.r > seen.warm_shut.r-0.03,"and the warm lamp is still there")
	# An edit while Structures owns the World.
	check(wb.strata.set_scenery({"lights":[]}) and wb.strata.placed_lights().is_empty(),"lights can be changed in the middle of play")
	await wait(12)
	seen.none = await patch(before_slab)
	check(seen.none.b < seen.near_shut.b*0.5,"and the picture follows")
	finish()

func finish() -> void:
	var said := {}
	for key: String in seen: said[key] = "%.3f %.3f %.3f" % [seen[key].r,seen[key].g,seen[key].b]
	print("LIGHT_FIXTURES_RENDER ",JSON.stringify({"method":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"seen":said,"trace":trace,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

# Compatibility: nothing is lit, nothing is lost.
func fallback() -> void:
	wb.lighting.change("on",true)
	await wait(10)
	check(host.material_relief == null and not CyberMaterialRelief.available().is_empty(),"no lit picture is claimed")
	wb._select_camera_mode(0)
	wb._set_view(Vector2(1640,540),Vector2i(450,195))
	await wait(20)
	var wall := Rect2(1740,596,20,20)
	seen.plain = await patch(wall)
	check(seen.plain.r+seen.plain.g+seen.plain.b > 0.05,"the map itself is drawn")
	check(wb.strata.placed_lights().size() == 2,"the map keeps its two lights")
	var own: Array = wb.strata.placed_lights().duplicate(true)
	own[0].strength = 0.5
	check(wb.strata.set_scenery({"lights":own}) and is_equal_approx(wb.strata.placed_lights()[0].strength,0.5),"they can still be edited")
	check(wb.light_rig.open(0) and wb.light_rig.dock.visible and not wb.light_rig._note.text.is_empty(),"the dock opens and says why nothing is lit")
	await wait(10)
	seen.after = await patch(wall)
	check(absf(seen.after.r-seen.plain.r) < 0.02 and absf(seen.after.b-seen.plain.b) < 0.02,"and the plain picture stays as it was")
