extends "res://tests/test_cableworks_play.gd"

# Run headless with -- --map=hanging-city --signal-box. The ordinary
# Workbench driver supplies aim, rope and tool actions to the pilot lease.
const Kit = preload("res://scripts/cableworks_tools.gd")
const NEAR_WALL := Vector2(365,569)
const FIRE := 7
var broken := 0
var caught := 0
var wall := Vector2.ZERO
var hook := Vector2.ZERO
var local_hook := Vector2.ZERO
var start := Vector2.ZERO
var drop := 0.0
var travel := 0.0
var room: RigidBody2D
var airborne := 0
var let_go := 0

func exercise() -> void:
	bench.cableworks.tool = Kit.SUNFALL
	controller.turn_finished.connect(chase)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 120 or not controller.active(),"signal box chase")
	check(controller.active(),controller.fault)
	check(cargo.stock[Kit.SUNFALL] == 0 and cargo.history.size() == 1 and cargo.history[0].ok,"one Sunfall cut")
	check(broken > FIRE and caught > broken,"lost a fixed anchor and caught the falling room")
	check(pulled and airborne > 0 and let_go > caught,"reel out over the gap on the same falling hook")
	check(released,"clean release above the missing span")
	print("CW_CHASE cut=",cargo.history," lost=",broken," caught=",caught," drop=",drop," travel=",travel," airborne=",airborne," release=",let_go)

func chase() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	var line: Dictionary = view.cable
	if turn == FIRE:
		wall = view.anchor
		check(view.rope_attached and not line.moving and wall.distance_to(NEAR_WALL) < 8.0,"hook the room before firing")
	if turn > FIRE and broken == 0 and not view.rope_attached:
		broken = turn
		check(line.event == "broken" and line.pull == Vector2.ZERO and line.reaction == Vector2.ZERO and view.tension == 0.0,"no stale tension on loss")
	if line.moving:
		if caught == 0:
			caught = turn
			room = rig.held_body()
			start = rig.centre()
			hook = view.anchor
			local_hook = line.local
			check(str(room.name).begins_with("CoherentMaterial_") and wall.distance_to(hook) < 8.0,"new hook on the severed wall")
			print("CW_REHOOK fixed=",wall," moving=",hook," mass=",room.mass)
		if rig.held_body() == room and line.local == local_hook:
			drop = maxf(drop,view.anchor.y-hook.y)
			travel = maxf(travel,rig.centre().x-start.x)
			if not view.grounded: airborne += 1
			if line.reaction.length() > 0.0 and line.pull.is_equal_approx(-line.reaction): pulled = true
			if let_go == 0 and drop > 40.0 and travel > 25.0 and not view.grounded:
				let_go = turn
	if let_go > 0 and turn == let_go + 1:
		released = line.event == "release" and not view.rope_attached and rig.held_body() == null and view.tension == 0.0
	# Hold through the cut. Let go for three turns, then aim at the same
	# window, take in slack and pump out over the missing span.
	var recast := broken > 0 and turn >= broken + 3
	host.command = {"cw_tool":Kit.SUNFALL,"tool":turn == FIRE,
		"aim":Vector2(72,-95).normalized() if turn >= FIRE and broken == 0 else rig.centre().direction_to(NEAR_WALL),
		"primary":turn >= 2 and (broken == 0 or recast) and let_go == 0,
		"move":Vector2.RIGHT if recast else Vector2.ZERO,
		"reel":1.0 if recast and turn < broken + 28 else 0.0}
