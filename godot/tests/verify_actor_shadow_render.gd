extends "res://tests/verify_depth_air_render.gd"
# A runner in a beam, on a real Vulkan device: -- --map=night-works --desk --pilot-by-instance --lighting --require-vulkan.
# The light beyond the body goes, the light before it stays, the body is not darkened by itself, and nothing that the solver,
# the terrain rays or the picture of solid ground know has changed. Each with the same picture without casting beside it.

func look_now(change: Dictionary) -> Image:
	relief().take(change,true)
	return await shoot()

func run() -> void:
	_speck.size = Vector2(0.4,0.4)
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
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting and wb.breakable.awake and is_instance_valid(relief())),"the building opens lit"): finish(); return
	await turns(60)
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	wb._set_view(Vector2(16,302),Vector2i(288,162))
	var bare := {"follow":false,"ambient":0.0,"actor":0.0,"sky":0.0,"bloom":0.0,"haze":0.0,"shafts":0.0,"exposure":1.0,"still":1.0,"motes":0.0}
	relief().take(bare.merged(CyberAirPresets.values("night"),false),true)
	await frames(10)
	var casters: Array = relief()._casters(Rect2(0,300,400,200))
	if not check(casters.size() == 1 and casters[0].painted and casters[0].count >= 5,"the runner casts as the sprites it is drawn with: %s" % str(casters.map(func(c: Dictionary) -> int: return c.count))): finish(); return
	var body: Rect2 = casters[0].box
	var beyond := Rect2(body.end.x+50.0,body.get_center().y-3.0,40,5)
	var before := Rect2(32,431,maxf(body.position.x-36.0,4.0),3)
	var chest := Rect2(body.get_center()-Vector2(1.5,2.0),Vector2(3,3))
	var without := await look_now({"cast":0.0})
	var traced: int = relief().shadow_total
	var ground: int = relief().depth.serial
	var with := await look_now({"cast":1.0})
	check(mean(without,beyond) > 0.15,"the beam passes when nobody casts: %.3f" % mean(without,beyond))
	check(mean(with,beyond) < mean(without,beyond)*0.45,"and is stopped by the runner: %.3f of %.3f" % [mean(with,beyond),mean(without,beyond)])
	check(absf(mean(with,before)-mean(without,before)) < 0.05,"the light before the body stays: %.3f, %.3f" % [mean(with,before),mean(without,before)])
	check(mean(with,chest) > mean(without,chest)*0.80,"the body does not darken itself: %.3f of %.3f" % [mean(with,chest),mean(without,chest)])
	check(relief().shadow_total == traced and relief().depth.serial == ground,"no terrain ray was traced again and solid ground is as it was")
	check(not relief().depth.blocks(Vector2i(body.get_center())),"a shadow makes nothing solid")
	# With every placed lamp out only the glowing tube is left, and the runner stands in its light as well.
	var lamps: Variant = relief().fixtures
	relief().fixtures = []
	var lee := Rect2(body.end.x+4.0,body.get_center().y-2.0,12,5)
	var glow_free := mean(await look_now({"cast":0.0}),lee)
	var glow_cast := mean(await look_now({"cast":1.0}),lee)
	print("GLOW behind the runner ",glow_free," without casting, ",glow_cast," with")
	check(glow_free > 0.02 and glow_cast < glow_free*0.85,"a glowing surface casts too: %.3f of %.3f" % [glow_cast,glow_free])
	relief().fixtures = lamps
	await shoot()
	# The shape follows the pose: the same runner moved and crouched casts another outline.
	var rows: PackedFloat32Array = casters[0].rows
	await turns(1)
	wb.set_camera(1)
	if host.paused: wb.toggle_pause()
	var from: int = host.workbench_mechanics.completed_intervals
	await until(func() -> bool: return host.workbench_mechanics.completed_intervals >= from+8)
	press(KEY_D,true)
	await until(func() -> bool: return host.workbench_mechanics.completed_intervals >= from+40)
	press(KEY_D,false)
	if not host.paused: wb.toggle_pause()
	host.workbench_mechanics.settle_for_pause()
	wb.set_camera(0)
	wb._set_view(Vector2(16,302),Vector2i(288,162))
	await frames(10)
	casters = relief()._casters(Rect2(0,300,400,200))
	var now: Rect2 = casters[0].box
	check(now.position.x > body.position.x+12.0 and casters[0].rows != rows,"the runner ran: %s from %s" % [now,body])
	var moved := await shoot()
	check(mean(moved,Rect2(body.position.x,body.get_center().y-2.0,body.size.x,4)) > mean(with,beyond)*2.0,"and left no shadow behind: %.3f" % mean(moved,Rect2(body.position.x,body.get_center().y-2.0,body.size.x,4)))
	# The atmosphere switch takes haze away and nothing else.
	relief().settings.show = 1.0
	var lit := await shoot()
	relief().take({"atmosphere":false},true)
	relief().settings.show = 1.0
	var clear_ := await shoot()
	check(relief().settings.air == 0.0 and relief().settings.area > 0.0 and relief().settings.bounce > 0.0,"no haze, every light")
	check(mean(clear_,Rect2(220,380,60,30)) > mean(lit,Rect2(220,380,60,30))*0.55,"what arrives on the walls is still there: %.3f, %.3f" % [mean(clear_,Rect2(220,380,60,30)),mean(lit,Rect2(220,380,60,30))])
	# Nothing casts in the legacy picture.
	relief().take(CyberAirPresets.values("before").merged({"atmosphere":true}),true)
	relief().settings.show = 0.0
	await shoot()
	check(relief().actors.casting == 0,"the legacy picture has no actor shadows")
	finish()

func press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
