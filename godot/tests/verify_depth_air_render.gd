extends "res://tests/test_depth_field.gd"
# The pictures of the same facts, on a real Vulkan device: -- --map=night-works --desk --pilot-by-instance --lighting.
# A dark room is black, a lamp reaches the hall only once the door is gone, a window with no light left is black outright, the
# marking agrees with the colliders, and light does not flicker while nothing moves. Skips where there is no RenderingDevice.
const Night = preload("res://scripts/nocturne.gd")

func relief() -> Control: return host.material_relief

func frames(n: int) -> void:
	for i: int in n: await process_frame

func shoot() -> Image:
	await frames(40)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func at(image: Image, cell: Vector2) -> Color:
	var area: Rect2 = host.view_content_rect()
	var place: Transform2D = host._world_view_screen_transform()
	var pixel: Vector2 = place*(area.position+(cell+Vector2(0.5,0.5)-host.presentation_camera_origin())/Vector2(host.current_view_size)*area.size)
	return image.get_pixelv(Vector2i(pixel)) if Rect2(Vector2.ZERO,image.get_size()).has_point(pixel) else Color(-1,-1,-1)

func mean(image: Image, area: Rect2) -> float:
	var sum := 0.0
	for y: int in 9: for x: int in 9:
		var c := at(image,area.position+area.size*Vector2(x,y)/8.0)
		sum += maxf(c.r,maxf(c.g,c.b))
	return sum/81.0

func run() -> void:
	_speck.size = Vector2(0.4,0.4)
	if RenderingServer.get_rendering_device() == null:
		check(not OS.get_cmdline_user_args().has("--require-vulkan"),"a RenderingDevice is required here")
		print("DEPTH_AIR_RENDER skipped, no RenderingDevice")
		finish(); return
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not check(await until(func() -> bool:
		wb = host.shared_workbench
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting and wb.breakable.awake and is_instance_valid(relief())),"the building opens lit"): finish(); return
	await turns(4)
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	wb._set_view(Vector2(200,182),Vector2i(480,270))
	var bare := {"follow":false,"ambient":0.0,"actor":0.0,"sky":0.0,"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"still":1.0}
	relief().take(bare.merged(CyberAirPresets.values("night")),true)
	var store := Rect2(220,200,180,50)
	var corridor := Rect2(240,390,160,30)
	var hall := Rect2(462,384,60,22)
	var shut := await shoot()
	check(mean(shut,store) < 0.006,"a room with no lamp is black: %.4f" % mean(shut,store))
	check(mean(shut,corridor) > 0.25,"the corridor is lit: %.3f" % mean(shut,corridor))
	var dark := mean(shut,hall)
	# Nothing moves and nothing flickers by itself, so two pictures are one.
	var again := await shoot()
	var worst := 0.0
	var where := Vector2i.ZERO
	for y: int in range(226,446,3): for x: int in range(206,674,3):
		if Rect2i(426,360,16,20).has_point(Vector2i(x,y)): continue       # the amber pin glints by itself, with or without any of this
		if Rect2i(558,416,144,26).has_point(Vector2i(x,y)): continue       # so does the water, see below
		var d := at(shut,Vector2(x,y))-at(again,Vector2(x,y))
		var by := maxf(absf(d.r),maxf(absf(d.g),absf(d.b)))
		if by > worst:
			worst = by
			where = Vector2i(x,y)
	print("STEADY ",worst," at ",where)
	check(worst < 0.012,"still light holds still: %.4f at %s" % [worst,where])
	# The palette moves the surface of water even in a held World. It does so in the legacy picture too, by as much.
	var moves := []
	for arm: Dictionary in [CyberAirPresets.values("night"),CyberAirPresets.values("before").merged({"ambient":0.6})]:
		relief().take(arm,true)
		var first := await shoot()
		var second := await shoot()
		var most := 0.0
		for y: int in range(421,438,2): for x: int in range(562,672,2): most = maxf(most,absf(at(first,Vector2(x,y)).b-at(second,Vector2(x,y)).b))
		moves.append(most)
	print("WATER moves ",moves[0]," now, ",moves[1]," in the legacy picture")
	check(moves[0] <= moves[1]+0.03,"water moves no more than it did: %.3f, %.3f" % moves)
	relief().take(bare.merged(CyberAirPresets.values("night"),false),true)
	await shoot()
	relief().settings.show = 4.0
	check(mean(await shoot(),Rect2(210,226,455,210)) < 0.004,"nothing is left without light")
	relief().settings.show = 0.0
	# Marking agrees with what the solver published, cell for cell, wherever the picture can be asked.
	relief().take({"mode":4.0,"select":1.0,"ambient":1.0},true)
	var facts := await shoot()
	var wrong := 0
	var asked := 0
	for y: int in range(226,446,5): for x: int in range(206,674,5):
		var cell := Vector2i(x,y)
		var near := 0
		for o: Vector2i in [Vector2i(2,0),Vector2i(-2,0),Vector2i(0,2),Vector2i(0,-2)]: near += int(relief().depth.blocks(cell+o) != relief().depth.blocks(cell))
		if near > 0: continue
		var c := at(facts,Vector2(cell))
		asked += 1
		if (c.r > c.g*1.7) != relief().depth.blocks(cell):
			wrong += 1
			if wrong < 5: print("DIFFERS ",cell," ",c," ",relief().depth.blocks(cell))
	check(asked > 3000 and wrong <= asked/200,"the picture says what blocks: %d of %d differ" % [wrong,asked])
	relief().take({"mode":0.0,"ambient":0.0},true)
	# Open the door. The same lamp, unmoved, now reaches the hall.
	wb.breakable.radius = 5
	check(wb.breakable.blast(Vector2i(434,370)),"blast the pin")
	await turns(110)
	var open := await shoot()
	check(mean(open,hall) > dark+0.08,"light comes through the door: %.3f from %.3f" % [mean(open,hall),dark])
	check(mean(open,store) < 0.006,"and the store above stays black: %.4f" % mean(open,store))
	# A lamp put out takes all its light and everything it bounced with it.
	relief().fixtures = []
	var out := await shoot()
	check(mean(out,corridor) < mean(open,corridor)*0.35,"without the lamp only the small tube is left: %.3f" % mean(out,corridor))
	print("LIGHT shut ",dark," open ",mean(open,hall)," corridor ",mean(open,corridor)," store ",mean(open,store)," field runs ",relief()._field.runs)
	finish()
