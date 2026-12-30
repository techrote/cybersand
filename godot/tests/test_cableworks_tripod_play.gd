extends "res://tests/test_cableworks_play.gd"

# -- --map=cableworks --ride=cw_trihex [--throat]
# Script the normal pilot lease, once per completed Breakable turn. Each run
# starts from its own editable bay. Captures use CYBERSAND_CUMULATIVE_CAPTURE.
const Tripod = preload("res://scripts/cableworks_trihex.gd")
const InputSample = preload("res://scripts/player_playground_input.gd")
var throat := "--throat" in OS.get_cmdline_user_args()
var phases: Array[String] = []
var height := 0.0
var rest := Vector2.ZERO
var planted := 0
var struck := false
var snagged := false
var gripped := false
var dual := false
var unlatched := false
var spin := 0.0
var film := {}

func run() -> void:
	root.size = Vector2i(1440,900)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Node
	scene.set_script(Driver)
	root.add_child(scene)
	current_scene = scene
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null, "open Workbench",120000):
		finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(), "Breakable ready",120000):
		print("TRIPOD refusal ",bench.message)
		finish(); return
	session = host.physical_actor_session
	controller = host.workbench_mechanics
	if not check(session != null and bench.pilot_id() == 1 and session.slot_for_instance(1) == 0,"pilot owns actor 1"):
		finish(); return
	rig = session._rigs[0]
	if not check(rig.rig_id == &"cw_trihex" and rig._player_controller is Tripod,"Trihex pilot"):
		finish(); return
	check(rig.bodies().size() == 7 and rig.physical_joint_count() == 6,"hull and six leg links")
	check(PhysicsServer2D.body_get_space(rig.bodies()[0].get_rid()) == controller.material._owner._space,"shared Breakable space")
	check(absf(rig.centre().x-(98.0 if throat else 150.0)) < 1.0,"correct district start")
	print("TRIPOD open ",rig.rig_id," ",rig.centre()," throat=",throat)
	controller.turn_finished.connect(play)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 103 or not controller.active(), "completed play",60000)
	check(controller.active() and controller.fault.is_empty() and rig.fault.is_empty(),"active owner and finite movement")
	check(planted >= 2,"two feet had real purchase before takeoff")
	print("TRIPOD result ",phases," height=",height," struck=",struck," snagged=",snagged," grip=",gripped," dual=",dual," released=",unlatched," spin=",spin," end=",rig.centre())
	if throat:
		check(struck and snagged and "scrabble" in phases,"contact with the low lip changes stance")
		check(gripped and dual and unlatched,"short grip and long line coexist then release")
		check("twist" in phases and spin > 0.2,"second burst rotates the tripod")
	else:
		check(phases.slice(0,5) == ["coil","kick","burst","tuck","reach"],"open leap sequence")
		check(not struck,"clear air above the pad")
		check(height > 19.0,"committed open leap")
	finish()

func frame(label: String) -> void:
	if film.has(label): return
	film[label] = turn
	capture("trihex-%s-%03d-%s" % ["throat" if throat else "open",turn,label])

func play() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	var state: Dictionary = view.player_movement
	var input := {}
	if turn == 33:
		input[KEY_W] = true
		if throat: input[KEY_A] = true
	if throat:
		if turn >= 18 and turn < 28 or turn >= 55 and turn < 70: input[KEY_S] = true
		if turn >= 20 and turn < 28 or turn >= 57 and turn < 68: input[KEY_SPACE] = true
		if turn >= 70 and turn < 100: input[KEY_D] = true
		if turn == 70: input[KEY_W] = true
	host.command = InputSample.from_state(input)
	host.command.aim = Vector2(-0.4,-0.91) if turn in [55,56] else Vector2.UP
	if turn < 33: planted = maxi(planted,state.feet)
	if turn == 33: rest = view.position
	if turn > 33: height = maxf(height,rest.y-view.position.y)
	if turn > 33 and (phases.is_empty() or state.phase != phases.back()): phases.append(state.phase)
	struck = struck or state.struck
	snagged = snagged or (turn > 33 and state.lip >= 0)
	if turn > 55 and state.claw == 2 and state.hold.y <= 209.5 and state.grip_impulse.length() > 0.001:
		gripped = true
		dual = dual or view.rope_attached
	unlatched = unlatched or (dual and turn > 70 and state.claw < 0 and not view.rope_attached)
	if state.phase == "twist": spin = maxf(spin,absf(view.angular_velocity))
	if turn in [20,25,32,40,45,49,52,55,58,62,69,74,82,96] or state.lip >= 0:
		print("TRIPOD ",turn," ",view.position," ",state.phase," feet=",state.feet," lip=",state.lip," claw=",state.claw," hold=",state.hold," rope=",view.rope_attached," boost=",state.reserve)
	if not throat:
		if state.phase in ["coil","burst","tuck"]: frame(state.phase)
		if turn == 78: frame("reach")
	else:
		if turn > 33 and state.lip >= 0: frame("snag")
		if turn > 55 and state.claw >= 0 and view.rope_attached: frame("hold")
		if state.phase == "twist": frame("twist")
		if turn == 91: frame("recovery")
