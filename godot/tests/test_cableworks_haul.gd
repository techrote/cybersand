extends "res://tests/test_cableworks_play.gd"

# Run once with -- --map=cableworks --ride=cw_winchbug and once with
# -- --map=cableworks --ride=cw_hauler. Scripted owner input, not OS keys.
const CUT_TURN := 27
const HAUL_TURNS := 16
var cast_turn := 0
var blast_turn := 0
var broken_turn := 0
var supported := 0
var rig_mass := 0.0
var billet_mass := 0.0
var start_deck := Vector2.ZERO
var start_load := Vector2.ZERO
var shift := Vector2.ZERO
var drift := Vector2.ZERO
var left_impulse := 0.0
var body: RigidBody2D


func exercise() -> void:
	if not check(str(rig.rig_id) in ["cw_winchbug", "cw_hauler"] and "--ride=" + str(rig.rig_id) in OS.get_cmdline_user_args(), "selected hauler at spawn"):
		return
	for part: RigidBody2D in rig.bodies():
		rig_mass += part.mass
	bench.cableworks.swap_banks() # Preserve the original 16-turn Physical comparison.
	controller.turn_finished.connect(haul)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 62 or not controller.active(), "haul trial", 35000)
	check(controller.active(), controller.fault)
	check(cast_turn > 0 and pulled, "opposing impulses on an actual freed billet")
	check(supported > 0 and drift.x < 0 and shift.x > 0, "deck brake and load move under tension")
	check(blast_turn > 0 and broken_turn == blast_turn + 1, "blast removed hook and cleared tension on the next turn")
	check(supported == HAUL_TURNS, "same supported hauling interval")
	print("CW_HAUL ", rig.rig_id, " mass=", rig_mass, " billet=", billet_mass, " deck=", start_deck, " shift=", shift, " drift=", drift, " impulse=", left_impulse, " grounded=", supported, " cast=", cast_turn, " blast=", blast_turn, " broken=", broken_turn)


func haul() -> void:
	turn += 1
	if turn > 62: return
	var view: Dictionary = rig.observation()
	var line: Dictionary = view.cable
	if turn == CUT_TURN:
		bench.breakable.radius = 6
		check(bench.breakable.blast(Vector2i(228,186)), "sever the billet hanger")
	var target := Vector2(228, 206)
	if turn > CUT_TURN and cast_turn == 0:
		var hit: Dictionary = rig._ray(rig.centre(), target)
		if hit.get("collider") is RigidBody2D and str(hit.collider.name).begins_with("CoherentMaterial_"):
			body = hit.collider
			cast_turn = turn
			start_deck = rig.centre()
			billet_mass = body.mass
			start_load = centre_of_mass()
			check(view.grounded, "pilot on first deck")
	if cast_turn > 0 and blast_turn == 0 and turn > cast_turn:
		if not is_instance_valid(body):
			check(false, "billet retired before the test blast")
			blast_turn = turn
			return
		if view.grounded: supported += 1
		shift = rig.centre() - start_deck
		drift = centre_of_mass() - start_load
		if line.moving and line.reaction.x < 0.0:
			left_impulse -= line.reaction.x
			if not pulled:
				pulled = true
				check(rig.held_body() == body and line.pull.is_equal_approx(-line.reaction), "same body and reciprocal impulse")
		if turn == cast_turn + HAUL_TURNS:
			blast_turn = turn
			check(line.moving, "billet still attached at blast")
			bench.breakable.radius = 9
			check(bench.breakable.blast(Vector2i(view.anchor)), "remove hook surface")
	if blast_turn > 0 and turn > blast_turn:
		if broken_turn == 0 and line.event == "broken":
			broken_turn = turn
		if broken_turn > 0 and turn < broken_turn + 5:
			check(not view.rope_attached and rig.held_body() == null and line.pull == Vector2.ZERO and line.reaction == Vector2.ZERO and view.tension == 0.0, "no stale force")
	host.command = {"cw_tuning":bench.cableworks.tuning[str(rig.rig_id)],"aim":rig.centre().direction_to(target), "move":Vector2.DOWN, "primary":cast_turn > 0, "reel":1.0}


func centre_of_mass() -> Vector2:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return pose * body.center_of_mass
