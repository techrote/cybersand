extends "res://tests/test_cableworks_play.gd"

# These use the same Main, lease, tool requests and live World as Play.
# --map=cableworks [--swing] or --map=hanging-city --signal-box.
var mode := ""
var peaks := 0
var wrap := false
var spent := false
var clean_unwrap := false
var frames := 0
var elapsed: Array[int] = []
var old_time := 0
var dest := ""
var pilot_generation := 0

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",6 if "--six" in OS.get_cmdline_user_args() else 1)
	run.call_deferred()

func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	mode = "city" if "--signal-box" in args else "swing" if "--swing" in args else "tools"
	dest = OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE")
	if not dest.is_empty(): RenderingServer.frame_post_draw.connect(photo)
	if "--six" in args:
		print("CW_WORKERS ",host.latest_snapshot.native_worker_request)
	if mode == "city":
		bench.cableworks.tool = 5
		bench._select_camera_mode(0)
	if mode == "city": bench._set_view(Vector2(207,465),Vector2i(320,208))
	pilot_generation = session._generations[0]
	controller.turn_finished.connect(pilot)
	if host.paused: bench.toggle_pause()
	var end := 147 if mode == "tools" else 115
	await until(func() -> bool: return turn >= end or not controller.active(),"complete "+mode,60000)
	check(controller.active(), controller.fault)
	print("CW_ENCOUNTER ",mode," stock=",cargo.stock," history=",cargo.history," loose=",peaks," turns=",turn," kit=",cargo.message)
	elapsed.sort()
	if not elapsed.is_empty(): print("CW_TIMING ms median ",elapsed[elapsed.size()/2]," p95 ",elapsed[floori(elapsed.size()*0.95)]," max ",elapsed.back())
	match mode:
		"city":
			check(peaks > 0 and cargo.stock[5] == 0,"one Sunfall, released material")
			check(cargo.history.size() == 1 and cargo.history[0].ok,"local change only")
		"swing":
			check(wrap and clean_unwrap,"first lip turns a real swing and clears on return")
		"tools":
			check(cargo.stock == [-1,7,5,2,9,1],"one legal use per tool with free refusal")
			check(cargo.history.filter(func(r): return r.ok and r.label == "Brace").size() == 1,"one native brace")
			check(not cargo.drone and spent,"guided payload returned control")
			check(cargo.history.any(func(r): return r.radius == 4 and r.count > 0),"sustained steering cut the pocket")
			bench.cableworks.open_tuning()
			var panel: Window = bench.cableworks.panel
			check("Tunnel Drone" in panel._log.text and "Brace Beam" in panel._log.text,"tool edit table")
			panel.hide()
			check(cargo.history.filter(func(r): return r.label == "Impact" and r.ok).size() >= 3,"bank and spread impacts")
	if not dest.is_empty(): RenderingServer.frame_post_draw.disconnect(photo)

func photo() -> void:
	if turn == 0 or frames >= 180: return
	frames += 1
	var image := root.get_texture().get_image()
	image.save_png(dest.path_join("%s-%04d.png" % [mode,frames]))

func pilot() -> void:
	turn += 1
	if session._generations[0] != pilot_generation:
		pilot_generation = session._generations[0]
		print("CW_LEASE ",turn," generation ",pilot_generation," focused ",host._actor_window_has_focus()," kit ",cargo.message)
	if old_time > 0: elapsed.append(Time.get_ticks_msec()-old_time)
	old_time = Time.get_ticks_msec()
	peaks = maxi(peaks,controller.material.presentation_bodies().size())
	var action := {"aim":Vector2.UP}
	match mode:
		"city":
			action.cw_tool = 5
			action.tool = turn in [7,84]
			action.aim = Vector2(72,-95).normalized()
		"swing":
			action.primary = turn >= 2 and turn < 96
			action.aim = rig.centre().direction_to(Vector2(185,158))
			action.move = Vector2.RIGHT if turn < 52 else Vector2.LEFT
			action.reel = 0.7 if turn < 19 else 0.0
			var line: Dictionary = rig.observation().cable
			if not line.pivots.is_empty() and not wrap:
				wrap = true
				print("CW_WRAP_REAL ",turn," ",line)
			if wrap and line.event == "unwrap" and line.pivots.is_empty() and rig.rope_attached:
				clean_unwrap = true
			if turn % 12 == 0:
				print("CW_SWING ",turn," ",rig.centre()," ",rig._velocities[0]," ",line.event," ",line.tension)
		"tools":
			action.cw_tool = 4 if turn < 29 else 1 if turn < 55 else 2 if turn < 80 else 3
			action.tool = turn in [3,9,32,58,84,136]
			if turn < 8: action.aim = Vector2.DOWN
			elif turn < 29: action.aim = Vector2(-0.32,-1).normalized()
			elif turn < 55: action.aim = Vector2(0.36,1).normalized()
			elif turn < 80: action.aim = Vector2(1,-0.73).normalized()
			else:
				action.aim = Vector2.LEFT
				action.move = Vector2(-0.5,-1).normalized() if turn < 101 else Vector2(-1,0)
			if cargo.drone: spent = true
			if turn == 135:
				session._equipment[0].charge = 0.0 # A return must never require a second launch.
			if turn == 138: check(not cargo.drone,"empty mount can still bore and return")
			if turn in [6,13,36,61,90,138]:
				print("CW_TOOL ",turn," ",cargo.message," ",session._equipment[0].last_result," shots ",cargo.shots.size())
	if action.has("cw_tool"): bench.cableworks.tool = action.cw_tool
	host.command = action
