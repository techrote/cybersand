extends "res://tests/verify_surface_light_render.gd"
# A shutter between a lit room and a dark hall, on a real Vulkan device: -- --map=rainworks --desk --pilot-by-instance --lighting
# --require-vulkan. Shut, and for as long as nobody touches it, the hall is dark. When its pin is gone the panel behind it
# lights the hall and the water, a runner stands in that light, and the wall beside the opening still stops all of it.
const Show = preload("res://scripts/showplaces.gd")
const HALL := Rect2(600,398,36,20)
const ABOVE := Rect2(520,262,30,14)          # past the wall, over the line from the panel's foot through the top of the opening
const SUMP := Rect2(520,447,80,7)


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
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting and wb.breakable.awake and is_instance_valid(relief())),"the station opens lit"): finish(); return
	lamps = wb.strata.placed_lights().duplicate(true)
	check(wb.lighting.values.flash and relief().pilot_light.lit,"its pilot starts with the torch lit")
	await turns(40)
	wb.workspace_layout.set_collapsed(true)
	var see := func() -> void:
		wb.set_camera(0)
		wb._set_view(Vector2(400,232),Vector2i(400,225))
	see.call()
	relief().take(CyberAirPresets.values("night").merged(BARE,true).merged({"shape":1.0,"gloss":1.0,"wet":1.0,"reflect":1.0,"flash":false,"cast":1.0,"area":0.001},true),true)      # next to none from glowing things, and none of the older lamps that stand in for them
	await waterline(see)
	var panel := [lamp("Substation")]
	var shut := await with({},panel)
	await turns(90)
	see.call()
	var still := await shoot()
	print("SHUT hall %.3f and %.3f ninety turns later, water %.3f" % [mean(shut,HALL),mean(still,HALL),mean(shut,SUMP)])
	check(mean(shut,HALL) < 0.02 and mean(still,HALL) < 0.02 and mean(still,SUMP) < 0.03,"an intact shutter lets nothing by, then or later")
	check(mean(shut,Rect2(736,400,20,12)) > 0.2,"while the room behind it is bright: %.3f" % mean(shut,Rect2(736,400,20,12)))
	relief().fixtures = panel+[lamp("Gantry strip")]
	await frames(6)
	var before: PackedInt64Array = relief().shadow_counts.duplicate()
	var sections: int = relief().emitters.lamps[19]
	wb.breakable.radius = 5
	check(wb.breakable.blast(Vector2i(Show.PIN[0]+2,Show.PIN[1]+6)),"the pin is gone: "+str(wb.message))
	await turns(8)
	var after: PackedInt64Array = relief().shadow_counts.duplicate()
	var renewed := 0
	for i: int in sections: renewed += int(after[i] > before[i])
	check(renewed == sections,"the falling shutter renews all %d sections of the panel behind it" % sections)
	await turns(140)
	see.call()
	var open_ := await with({},panel)
	print("OPEN hall %.3f, water %.3f, above the opening %.3f" % [mean(open_,HALL),mean(open_,SUMP),mean(open_,ABOVE)])
	check(mean(open_,HALL) > 0.12,"with it down the panel lights the hall: %.3f" % mean(open_,HALL))
	check(mean(open_,SUMP) > mean(still,SUMP)+0.03,"and the water shows it: %.3f" % mean(open_,SUMP))
	check(mean(open_,ABOVE) < 0.02,"the wall over the opening still stops it: %.3f" % mean(open_,ABOVE))
	# The pilot walks into it with the ordinary keys.
	await walk_to(426.0)
	see.call()
	await frames(8)
	var body := Rect2()
	for row: Dictionary in relief()._casters(Rect2(380,300,400,200)): if row.id == wb.pilot_slot: body = row.box
	check(body.get_center().x > 404.0 and body.end.y > 420.0,"the pilot walked to the edge of the sump: %s" % body)
	var lee := Rect2(maxf(body.position.x-24.0,401.0),body.get_center().y-2.0,14,5)
	var cast := await with({},[lamp("Substation",{"strength":4.0})])
	var free := await with({"cast":0.0})
	print("LEE of the pilot %.3f, without casting %.3f" % [mean(cast,lee),mean(free,lee)])
	check(mean(free,lee) > 0.05 and mean(cast,lee) < mean(free,lee)*0.6,"and throws a shadow on the wall behind: %.3f of %.3f" % [mean(cast,lee),mean(free,lee)])
	await held_light(panel)
	finish()


# A block keeps its light while nothing in it or in its lamps moves. What is kept the very next frame after a torch was swung, a pilot
# ran and a lamp went out must be what would be worked out afresh. Three frames later every block has had its turn anyway.
func held_light(panel: Array) -> void:
	relief().take({"flash":true,"area":0.001},true)
	relief().fixtures = [lamp("Substation",{"strength":4.0}),lamp("Gantry strip")]
	await frames(8)
	var eye := pilot_box().get_center()
	var at := [0.0]
	relief().pilot_light.pointer = func() -> Vector2:
		var spot := eye+Vector2.from_angle(at[0])*60.0
		var area: Rect2 = host.view_content_rect()
		return area.position+(spot-Vector2(host.camera_origin))/Vector2(host.current_view_size)*area.size
	for swing: Array in [[0.35,9],[1.3,3],[-2.2,1]]:
		for i: int in int(swing[1]):
			at[0] += float(swing[0])
			await frames(1)
		await same_afresh("a torch swung by %.1f a frame" % swing[0],0.004)
	wb.set_camera(1)
	if host.paused: wb.toggle_pause()
	var from := turn()
	await until(func() -> bool: return turn() >= from+8)
	press(KEY_A,true)
	from = turn()
	await until(func() -> bool: return turn() >= from+24)
	relief().settings.still = 1.0
	wb.toggle_pause()
	press(KEY_A,false)
	await same_afresh("a pilot on the run",0.02)
	relief().fixtures = panel
	relief().take({"flash":false},true)
	await frames(1)
	await same_afresh("a lamp that went out",0.002)


func same_afresh(why: String, most_: float) -> void:
	var held := await now_()
	relief()._standing = []                  # as if the window had moved
	await frames(2)
	var off := apart(held,await now_())
	print("HELD after %s: share of the picture over 12 levels from what is worked out afresh %.4f" % [why,off])
	check(off < most_,"blocks at rest keep the right light after %s: %.4f" % [why,off])


func turn() -> int: return host.workbench_mechanics.completed_intervals


func now_() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


# Share of the World view where the two are more than 12 of 255 apart.
func apart(a: Image, b: Image) -> float:
	var view: Rect2 = host._world_view_screen_transform()*host.view_content_rect()
	var n := 0
	var over := 0
	for y: int in range(int(view.position.y)+90,int(view.end.y)-4,5): for x: int in range(int(view.position.x)+4,int(view.end.x)-4,5):
		var p := a.get_pixel(x,y)
		var q := b.get_pixel(x,y)
		n += 1
		over += int(maxf(absf(p.r-q.r),maxf(absf(p.g-q.g),absf(p.b-q.b))) > 12.0/255.0)
	return float(over)/n


# The pilot stands in a puddle. Where the water climbs the body it is water: black without light, and lit by a lamp above it.
func waterline(see: Callable) -> void:
	await walk_to(94.0)
	wb.set_camera(0)
	wb._set_view(Vector2(40,392),Vector2i(112,63))
	await frames(10)
	var body := pilot_box()
	var line := Rect2(body.get_center().x-5.0,440.0,10.0,2.0)
	check(line.get_center().x > 76.0 and line.get_center().x < 112.0 and body.end.y > 441.0,"the pilot stands in the first puddle: %s" % body)
	var dark := await with({},[])
	relief().settings.show = 2.0
	var own := await shoot()
	relief().settings.show = 0.0
	var lit := await with({},[lamp("Gantry strip",{"at":[int(line.get_center().x),404],"length":20.0,"strength":2.0,"colour":"ffffff"})])
	print("WATERLINE in the dark %.3f, by itself %.3f, under a lamp %.3f" % [mean(dark,line),mean(own,line),mean(lit,line)])
	check(mean(dark,line) < 0.03 and mean(own,line) < 0.03,"the waterline has no light of its own: %.3f, %.3f" % [mean(dark,line),mean(own,line)])
	check(mean(lit,line) > mean(dark,line)+0.06,"and takes a lamp's: %.3f" % mean(lit,line))
	see.call()


func pilot_box() -> Rect2:
	var out := Rect2()
	for part: Dictionary in host.physical_actor_overlay._parts:
		if int(part.actor_id) != wb.pilot_slot: continue
		var box := Rect2(part.transform.origin-part.size*0.5,part.size)
		out = box if not out.has_area() else out.merge(box)
	return out


# With the walking keys, counted in turns of the World and not in seconds, so that a slow renderer walks as far as a fast one.
func walk_to(x: float) -> void:
	var turn := func() -> int: return host.workbench_mechanics.completed_intervals
	for attempt: int in 6:
		wb.set_camera(1)
		if host.paused: wb.toggle_pause()
		var from: int = turn.call()
		await until(func() -> bool: return turn.call() >= from+10)
		var side := KEY_D if pilot_box().get_center().x < x else KEY_A
		press(side,true)
		if attempt > 0: press(KEY_SPACE,true)           # over whatever is in the way
		await until(func() -> bool: return turn.call() >= from+420 or (pilot_box().get_center().x > x-6.0) == (side == KEY_D))
		press(side,false)
		press(KEY_SPACE,false)
		await turns(40)
		if absf(pilot_box().get_center().x-x) < 26.0: return
