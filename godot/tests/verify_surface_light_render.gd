extends "res://tests/verify_depth_air_render.gd"
# Lamps of different shape, surfaces of different kinds, a torch, wet and dry, and a pool, on a real Vulkan device:
# -- --map=light-bench --desk --pilot-by-instance --lighting --require-vulkan. Every claim is measured beside its opposite.
const Bench = preload("res://scripts/light_bench.gd")
const BARE := {"follow":false,"ambient":0.0,"actor":0.0,"sky":0.0,"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"still":1.0,"motes":0.0,"air":0.0,"depth":0.0,"ground":0.0,"touch":0.0,"bounce":0.0,"rim":0.0,"reflect":0.0,"lamps":0.0,"cues":0.0,"area":0.0,"damp":0.0}
var lamps: Array = []


# Placed lamps are worked out afresh every frame, and nothing that is eased over time is on in these pictures. A software
# renderer takes seconds for each frame, so no more of them than it takes to change one setting.
func shoot() -> Image:
	await frames(9)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func with(change: Dictionary, some: Variant = null) -> Image:
	relief().take(change,true)
	if some != null: relief().fixtures = some
	return await shoot()


func lamp(name_: String, change: Dictionary = {}) -> Dictionary:
	for row: Dictionary in lamps: if row.name == name_: return row.merged(change,true)
	return {}


func pixel_of(cell: Vector2) -> Vector2i:
	var area: Rect2 = host.view_content_rect()
	return Vector2i((host._world_view_screen_transform()*(area.position+(cell-Vector2(host.camera_origin))/Vector2(host.current_view_size)*area.size)).clamp(Vector2.ZERO,Vector2(root.size)-Vector2.ONE))


func spot(image: Image, x: float, y: float, size: Vector2 = Vector2(5,3)) -> float: return mean(image,Rect2(Vector2(x,y)-size*0.5,size))


# One texel of a picture the light pass keeps, read through a tiny viewport.
func texel(name_: String, cell: Vector2i) -> Color:
	var reader := SubViewport.new()
	reader.size = Vector2i(2,2)
	reader.transparent_bg = true
	reader.use_hdr_2d = true
	reader.world_2d = World2D.new()
	reader.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(reader)
	var sample_ := Sprite2D.new()
	sample_.centered = false
	sample_.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sample_.texture = relief()._views[name_]
	sample_.position = -Vector2(cell-Vector2i(relief().material.get_shader_parameter("window_origin")))
	# Its fourth channel is a number like the others, and not how solid the picture is.
	var plain := ShaderMaterial.new()
	plain.shader = Shader.new()
	plain.shader.code = "shader_type canvas_item; render_mode unshaded, blend_disabled; void fragment() { COLOR = vec4(texture(TEXTURE, UV).rgb, 1.0); }"
	sample_.material = plain
	reader.add_child(sample_)
	await frames(3)
	await RenderingServer.frame_post_draw
	var found := reader.get_texture().get_image().get_pixel(0,0)
	reader.queue_free()
	return found


func run() -> void:
	if RenderingServer.get_rendering_device() == null:
		check(not OS.get_cmdline_user_args().has("--require-vulkan"),"a RenderingDevice is required here")
		finish(); return
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not check(await until(func() -> bool:
		wb = host.shared_workbench
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting and wb.breakable.awake and is_instance_valid(relief())),"the bench opens lit"): finish(); return
	lamps = wb.strata.placed_lights().duplicate(true)
	await turns(220)
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	await shapes()
	await surfaces()
	await water()
	await torch()
	finish()


# ---- a tube and a panel shine from all of their length, and a bar hides only a part of them.
func shapes() -> void:
	wb._set_view(Vector2(20,28),Vector2i(546,307))
	relief().take(CyberAirPresets.values("clear").merged(BARE,true),true)
	relief().settings.show = 1.0                  # arriving light alone, on plain grey
	await frames(8)
	var at := {"Point":74.0,"Cone":182.0,"Tube":290.0,"Panel":398.0}
	var now := await with({"shape":1.0},[lamp("Panel")])
	var old := await with({"shape":0.0})
	var flat_now := PackedFloat32Array()
	var flat_old := PackedFloat32Array()
	for u: int in range(-28,29,4):
		flat_now.append(spot(now,at.Panel+u,60.0))
		flat_old.append(spot(old,at.Panel+u,60.0))
	var low := func(row: PackedFloat32Array) -> float: return Array(row).min()/maxf(Array(row).max(),0.001)
	print("PANEL 14 cells below it, darkest over brightest along its length: now %.2f, three points %.2f" % [low.call(flat_now),low.call(flat_old)])
	check(low.call(flat_now) > 0.70 and low.call(flat_old) < 0.45,"a panel lights evenly below itself where three points left fans: %.2f, %.2f" % [low.call(flat_now),low.call(flat_old)])
	check(spot(now,at.Panel+47.0,56.0) < spot(now,at.Panel,56.0)*0.25,"and hardly beside its end")
	var tube := await with({"shape":1.0},[lamp("Tube",{"strength":2.4})])
	# The cells on the lamp's own line are all before it or all behind it, and not by turns.
	var level: float = float(relief()._placed_lights()[0].at[1])+0.5
	var along := PackedFloat32Array()
	for u: int in range(-30,31,3): along.append(spot(tube,at.Tube+u,level,Vector2(1,1)))
	check(low.call(along) > 0.6,"the edge of light at a tube is a line: %s" % along)
	check(spot(tube,at.Tube-32.0,58.0) > spot(tube,at.Tube,58.0)*0.72 and spot(tube,at.Tube+32.0,58.0) > spot(tube,at.Tube,58.0)*0.72,"a tube lights evenly close by")
	check(spot(tube,at.Tube+44.0,320.0) > spot(tube,at.Tube+12.0,320.0)*0.6 and spot(tube,at.Tube+12.0,320.0) > 0.01,"and spreads with distance: %.3f, %.3f" % [spot(tube,at.Tube+44.0,320.0),spot(tube,at.Tube+12.0,320.0)])
	# The same bar under a point and under a tube. The bar hangs from 274 to 300 under the tube and from 58 to 84 under the point.
	var point := await with({},[lamp("Point",{"strength":2.4})])
	var shade := func(image: Image, middle: float, y: float) -> float: return spot(image,middle-3.0,y)/maxf(spot(image,middle-44.0,y),0.001)
	var rows := [shade.call(point,at.Point,166.0),shade.call(point,at.Point,318.0),shade.call(tube,at.Tube,166.0),shade.call(tube,at.Tube,318.0)]
	print("SHADE under the bar, 11 and 163 cells below: point %.2f %.2f, tube %.2f %.2f" % rows)
	check(rows[0] < 0.25 and rows[1] < 0.25,"a point leaves a hard shade however far")
	check(rows[2] < 0.40 and rows[3] > rows[2]+0.30,"behind a tube it is deep close to the bar and fills in with distance")
	var across := PackedFloat32Array()
	for x: int in range(-46,42,4): across.append((spot(tube,at.Tube+x,214.0)+spot(tube,at.Tube+x,218.0)+spot(tube,at.Tube+x,210.0))/3.0)
	var dips := 0
	for i: int in range(1,across.size()-1):
		var left := 0.0
		var right := 0.0
		for k: int in across.size():
			if k < i: left = maxf(left,across[k])
			elif k > i: right = maxf(right,across[k])
		if across[i] <= across[i-1] and across[i] < across[i+1] and minf(left,right) > across[i]*1.12+0.012: dips += 1
	check(dips == 1,"and it is one soft shade, not a row of bands: %d dips in %s" % [dips,across])
	# Points are what they were, number for number.
	relief().settings.show = 0.0
	var plain := {"gloss":0.0,"wet":0.0}
	var a := await with(plain.merged({"shape":0.0}),[lamp("Point"),lamp("Cone")])
	var b := await with(plain.merged({"shape":1.0}))
	check(most(a,b) < 0.012,"a point and a cone draw the same picture either way: %.4f" % most(a,b))


func most(a: Image, b: Image) -> float:
	var top := 0.0
	for y: int in range(0,a.get_height(),5): for x: int in range(0,a.get_width(),5):
		var d := a.get_pixel(x,y)-b.get_pixel(x,y)
		top = maxf(top,maxf(absf(d.r),maxf(absf(d.g),absf(d.b))))
	return top


# ---- two lamps of two colours, one on either side; and gloss against brick.
func surfaces() -> void:
	wb._set_view(Vector2(566,28),Vector2i(438,246))
	relief().take(CyberAirPresets.values("clear").merged(BARE,true).merged({"shape":1.0,"gloss":1.0,"wet":1.0},true),true)
	await frames(8)
	var warm := await with({},[lamp("Warm tube")])
	var cold := await with({},[lamp("Cold tube")])
	var both := await with({},[lamp("Warm tube"),lamp("Cold tube")])
	var tile: Rect2 = Bench.swatch(2,3).grow(-2.0)
	var found := {"warm":[-1.0,Vector2i.ZERO],"cold":[-1.0,Vector2i.ZERO],"false":0.0}
	var box := Rect2i(pixel_of(tile.position),Vector2i.ZERO).expand(pixel_of(tile.end))
	for y: int in range(box.position.y,box.end.y,2): for x: int in range(box.position.x,box.end.x,2):
		var w := warm.get_pixel(x,y)
		var c := cold.get_pixel(x,y)
		var t := both.get_pixel(x,y)
		if w.r-w.b > found.warm[0]: found.warm = [w.r-w.b,Vector2i(x,y)]
		if c.b-c.r > found.cold[0]: found.cold = [c.b-c.r,Vector2i(x,y)]
		found["false"] = maxf(found["false"],t.get_luminance()-w.get_luminance()-c.get_luminance())
	var at_warm := both.get_pixelv(found.warm[1])
	var at_cold := both.get_pixelv(found.cold[1])
	print("TWO LAMPS on ceramic: where the warm one shines %s, where the cold one does %s, brightest beyond their sum %.3f" % [at_warm,at_cold,found["false"]])
	check(at_warm.r > at_warm.b and at_cold.b > at_cold.r,"each lamp keeps its own side of the tile")
	check(found["false"] < 0.05,"and nothing shines where neither of them does: %.3f" % found["false"])
	var peak := func(image: Image, area: Rect2) -> float:
		var top := 0.0
		var sum := 0.0
		var n := 0
		for y: int in 22: for x: int in 22:
			var l := image.get_pixelv(pixel_of(area.position+area.size*Vector2(x+0.5,y+0.5)/22.0)).get_luminance()
			top = maxf(top,l)
			sum += l
			n += 1
		return top/maxf(sum/n,0.001)
	var gloss: float = peak.call(warm,Bench.swatch(2,0).grow(-3.0))
	var rough: float = peak.call(warm,Bench.swatch(1,0).grow(-3.0))
	check(gloss > 2.5 and gloss > rough*1.5,"enamel gathers a lamp into a highlight and concrete does not: peak over mean %.1f against %.1f" % [gloss,rough])
	var dull := await with({"gloss":0.0},[lamp("Warm tube")])
	check(peak.call(dull,Bench.swatch(2,0).grow(-3.0)) < gloss*0.7,"without highlights there is none")
	# The highlight goes with the lamp.
	var place := func(image: Image) -> float:
		var best := 0.0
		var x_ := 0.0
		for x: int in range(584,624):
			var l := mean(image,Rect2(x,160,1,30))
			if l > best: best = l; x_ = x
		return x_
	relief().take({"gloss":1.0},true)
	var left: float = place.call(await with({},[lamp("Warm tube",{"at":[590,180],"aim":90.0,"length":8.0,"spread":360.0,"kind":"spot"})]))
	var right: float = place.call(await with({},[lamp("Warm tube",{"at":[618,180],"aim":90.0,"length":8.0,"spread":360.0,"kind":"spot"})]))
	check(right > left+12.0,"and follows a lamp that is moved: from %d to %d" % [left,right])


# ---- wet beside dry, and lamps in the pool.
func water() -> void:
	wb._set_view(Vector2(566,262),Vector2i(372,209))
	relief().take(CyberAirPresets.values("clear").merged(BARE,true).merged({"shape":1.0,"gloss":1.0,"wet":1.0},true),true)
	# A surface is remembered while it is in sight, so let the water run where it can be seen.
	relief().settings.still = 0.0
	await turns(200)
	wb.set_camera(0)
	wb._set_view(Vector2(566,262),Vector2i(372,209))
	relief().settings.still = 1.0
	await frames(8)
	var wet := await texel("sheen",Vector2i(604,372))
	var dry := await texel("sheen",Vector2i(650,372))
	check(wet.r > 0.5 and dry.r < 0.05,"water that ran down the wall is remembered there and nowhere else: %.2f, %.2f" % [wet.r,dry.r])
	var over := [lamp("Under the shelf",{"at":[628,326],"length":80.0})]      # the same light on both halves
	var seen := await with({},over)
	var ratio := mean(seen,Rect2(598,350,12,40))/mean(seen,Rect2(646,350,12,40))
	seen = await with({"wet":0.0})
	var same := mean(seen,Rect2(598,350,12,40))/mean(seen,Rect2(646,350,12,40))
	print("WET over DRY concrete in the same light %.2f, with wet surfaces off %.2f" % [ratio,same])
	check(ratio < 0.80 and ratio < same-0.12,"wet concrete is darker than dry: %.2f against %.2f" % [ratio,same])
	relief().take({"wet":1.0},true)
	# One small red lamp over the pool, moved. Then the same lamp above the shelf, which stands between.
	var red := func(x: int, y: int) -> Array: return [lamp("Point",{"at":[x,y],"reach":260.0,"colour":"ff3020","strength":2.0})]
	var west := await with({},red.call(752,418))
	var east := await with({},red.call(824,418))
	var column := func(image: Image, x: float) -> float: return mean(image,Rect2(x-5.0,447,10,14))
	print("POOL under a red lamp at 752 and at 824: %.3f %.3f and %.3f %.3f" % [column.call(west,752.0),column.call(west,824.0),column.call(east,752.0),column.call(east,824.0)])
	check(column.call(west,752.0) > column.call(west,824.0)*1.6 and column.call(east,824.0) > column.call(east,752.0)*1.6,"the pool shows the lamp under the lamp")
	var hidden := await with({},red.call(752,300))
	check(column.call(hidden,752.0) < column.call(west,752.0)*0.15,"and not through the shelf: %.3f" % column.call(hidden,752.0))
	# What water shows of the lit picture is the picture, and only on water.
	var without := await with({"reflect":0.0},[lamp("Under the shelf",{"length":300.0,"strength":1.6})])
	var mirrored := await with({"reflect":1.2})
	check(most_in(without,mirrored,Rect2(720,445,120,16)) > 0.03 and most_in(without,mirrored,Rect2(660,340,60,40)) < 0.01,"reflections change the water and leave the wall alone: %.3f, %.3f" % [most_in(without,mirrored,Rect2(720,445,120,16)),most_in(without,mirrored,Rect2(660,340,60,40))])
	relief().take({"reflect":0.0},true)


func most_in(a: Image, b: Image, cells: Rect2) -> float:
	var top := 0.0
	for y: int in 16: for x: int in 24:
		var at := pixel_of(cells.position+cells.size*Vector2((x+0.5)/24.0,(y+0.5)/16.0))
		top = maxf(top,absf(a.get_pixelv(at).get_luminance()-b.get_pixelv(at).get_luminance()))
	return top


# ---- the torch, by the key a player presses, in the dark.
func torch() -> void:
	relief().fixtures = []
	relief().take(CyberAirPresets.values("clear").merged(BARE,true).merged({"shape":1.0,"gloss":1.0,"wet":1.0,"flash":false},true),true)
	wb._set_view(Vector2(440,290),Vector2i(320,180))
	var body: Rect2 = host.physical_actor_overlay.presentation_bounds(1)[0]
	var eye := body.get_center()
	var target := Vector2(620,392)
	var point := func(cell: Vector2) -> void:
		var area: Rect2 = host.view_content_rect()
		var at: Vector2 = area.position+(cell-Vector2(host.camera_origin))/Vector2(host.current_view_size)*area.size
		relief().pilot_light.pointer = func() -> Vector2: return at
	var dark := await shoot()
	point.call(target)
	press(KEY_L,true)
	press(KEY_L,false)
	await frames(4)
	check(not relief().pilot_light.lit,"paused, the key is the editor's")
	wb.toggle_pause()
	await frames(12)
	press(KEY_L,true)
	press(KEY_L,false)
	await frames(4)
	wb.toggle_pause()
	host.workbench_mechanics.settle_for_pause()
	wb._set_view(Vector2(440,290),Vector2i(320,180))
	check(relief().pilot_light.lit and wb.lighting.values.flash,"playing, it lights the torch, and the panel knows")
	point.call(target)
	var lit := await shoot()
	check(mean(dark,Rect2(target-Vector2(8,6),Vector2(16,12))) < 0.02 and mean(lit,Rect2(target-Vector2(8,6),Vector2(16,12))) > 0.06,"it shows what it points at: %.3f from %.3f" % [mean(lit,Rect2(target-Vector2(8,6),Vector2(16,12))),mean(dark,Rect2(target-Vector2(8,6),Vector2(16,12)))])
	check(mean(lit,Rect2(450,300,40,24)) < mean(dark,Rect2(450,300,40,24))+0.01,"and lifts nothing it does not point at")
	# Past the pillar of the last bay, which stands from 522 to 531 and is 64 high.
	var traced: PackedInt64Array = relief().shadow_counts.duplicate()
	relief().fixtures = [lamp("Cone")]
	await shoot()
	traced = relief().shadow_counts.duplicate()
	point.call(Vector2(470,eye.y-2.0))
	var west := await shoot()
	check(mean(west,Rect2(536,eye.y-6.0,6,6)) > 0.05 and mean(west,Rect2(490,410,24,16)) < mean(west,Rect2(536,eye.y-6.0,6,6))*0.15,"a pillar stops it: %.3f before, %.3f behind" % [mean(west,Rect2(536,eye.y-6.0,6,6)),mean(west,Rect2(490,410,24,16))])
	check(relief().shadow_counts[0] == traced[0] and relief().shadow_counts[1] > traced[1],"turning it traces its own rays again and no other lamp's")
	check(mean(west,Rect2(eye.x-15.0,eye.y-4.0,6,4)) > 0.10,"its bearer does not stand in its way: %.3f" % mean(west,Rect2(eye.x-15.0,eye.y-4.0,6,4)))
	# It is still the same lamp for everybody else's shadow: the bearer is left out, nobody more.
	var rows: Array = relief()._worn(relief()._casters(Rect2(400,250,400,260)),Vector2(600,380))
	check(rows.size() == 1 and rows[0].owner == 1,"only the bearer is left out of its rays")
	relief().take({"flash":false},true)
	relief().fixtures = []
	# No copies of an earlier pose, unless somebody asks for the style; and never in the outline that casts.
	var art: CyberActorArt = host.physical_actor_overlay.art
	var count := 0
	for style: float in [0.0,1.0]:
		relief().take({"trails":style},true)
		wb.set_camera(1)
		if host.paused: wb.toggle_pause()
		var from: int = host.workbench_mechanics.completed_intervals
		await until(func() -> bool: return host.workbench_mechanics.completed_intervals >= from+8)
		press(KEY_A if style == 0.0 else KEY_D,true)
		await until(func() -> bool: return host.workbench_mechanics.completed_intervals >= from+34)
		var rows_: int = relief()._casters(Rect2(0,0,1024,512))[0].count
		if style == 0.0:
			count = rows_
			check(art._trail.is_empty(),"a fast runner leaves no copies behind")
		else: check(not art._trail.is_empty() and absi(rows_-count) <= 2,"with the style on it does, and its shadow is still of one runner: %d rows, %d" % [rows_,count])
		press(KEY_A if style == 0.0 else KEY_D,false)
		if not host.paused: wb.toggle_pause()
		host.workbench_mechanics.settle_for_pause()
	relief().take({"trails":0.0},true)
	await frames(3)
	check(art._trail.is_empty(),"and turning it off clears what was kept")
