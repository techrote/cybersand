extends "res://tests/test_cableworks_play.gd"

# -- --map=cableworks --ride=cw_trihex --desk --lighting
# A distinct single excursion through the Workbench lease. Try a short
# pilot-selected burn, trim the hull while rising, hook the same rail and
# twist back the other way. No pose, contact or equipment edits.
const Keys = preload("res://scripts/player_playground_input.gd")
var metered := 0.0
var launch := Vector2.ZERO
var height := 0.0
var left_spin := 0.0
var right_spin := 0.0
var dual := false
var seeking := false
var steering := false
var in_tension := false
var toes_valid := true
var launched := false

func exercise() -> void:
	if not check(rig.rig_id == &"cw_trihex","Trihex start"): return
	controller.turn_finished.connect(pivot)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 110 or not controller.active(),"trim and catch",60000)
	controller.turn_finished.disconnect(pivot)
	print("TRIHEX PIVOT height=",height," burn=",metered," spin=",left_spin,"/",right_spin," seeking=",seeking," dual=",dual)
	check(controller.active() and rig.fault.is_empty(),"admitted Workbench turns")
	check(launched and height > 20.0,"leap from two contacts")
	check(is_equal_approx(metered,0.071),"one committed burn retains its impulse budget through a live edit")
	check(toes_valid and steering,"contact and thrust cues")
	check(left_spin < -0.25 and right_spin > 0.25,"trim and counter-rotation")
	check(in_tension and released,"loaded long rope, then normal release")
	check(seeking,"deliberate purchase search")
	check(dual,"second twist with the long rope still attached")

func pivot() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	var motion: Dictionary = view.player_movement
	var input := {}
	if turn == 23:
		input[KEY_W] = true
		launch = view.centre
	if motion.phase == "coil" and motion.feet >= 2: launched = true
	if turn > 23: height = maxf(height,launch.y - view.centre.y)
	if motion.phase == "burst":
		metered += motion.thrust / 60.0
		steering = steering or (motion.thrust_dir.is_normalized() and motion.thrust_dir.y < -0.9)
	if turn >= 41 and turn < 55: input[KEY_Q] = true
	if turn >= 53 and turn < 94:
		input[KEY_SPACE] = true
		if turn < 81: input[KEY_X] = true
	if turn >= 56 and turn < 64: input[KEY_S] = true
	if turn >= 64 and turn < 88:
		input[KEY_D] = true
		input[KEY_E] = true
		if turn == 64: input[KEY_W] = true
	if turn < 57 and turn > 42: left_spin = minf(left_spin, view.angular_velocity)
	if turn >= 64:
		right_spin = maxf(right_spin, view.angular_velocity)
		dual = dual or (motion.phase == "twist" and view.rope_attached)
	in_tension = in_tension or (view.rope_attached and view.tension > 0)
	seeking = seeking or motion.seeking >= 0
	if turn > 94 and not view.rope_attached: released = true
	var count := 0
	for part in [2,4,6]:
		if motion.planted & (1 << part): count += 1
	toes_valid = toes_valid and motion.toes.size() == 3 and count == motion.feet
	if turn % 10 == 0 or motion.phase == "burst":
		print("PIVOT ",turn," ",view.centre," ",motion.phase," feet=",motion.feet," rate=",view.angular_velocity," hold=",motion.hold," tension=",view.tension)
	if turn in [40,58,68,86]: capture("trihex-pivot-%03d" % turn)
	host.command = Keys.from_state(input)
	host.command.reel = float(input.has(KEY_X)) # Main adds the reel port after walk/trim sampling.
	# An overhead hook stays slack while the pilot rises. Taking up a
	# diagonal line to the right brings it under load during the twist.
	host.command.aim = view.centre.direction_to(Vector2(181,158))
	host.command.cw_tuning = {"burn":0.071 if metered == 0.0 else 0.14, "seek":0.18, "twist":1.3}
	bench.cableworks.tuning.cw_trihex = host.command.cw_tuning
