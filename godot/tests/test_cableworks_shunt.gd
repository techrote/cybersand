extends "res://tests/test_cableworks_play.gd"

# --map=cableworks --shunt --ride=cw_winchbug (or cw_hauler).
# This is an ordinary Play casting with a breakable riser. Track the actual
# detached body's mass centre, not the rising edge of a tipping collider.
var load_body: RigidBody2D
var lifted := 0.0
var carried := 0.0
var centre0 := Vector2.ZERO
var lowest := -INF
var max_ratio := 1.0
var held := 0
var ground := 0
var max_drift := 0.0
var lost_at := 0
var freed_at := 0
var nameplate := ""

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",6)
	run.call_deferred()

func exercise() -> void:
	nameplate = str(rig.rig_id)
	if not check(nameplate in ["cw_winchbug","cw_hauler"] and rig.centre().distance_to(Vector2(465,436)) < 3,"drawbench shunt"): return
	bench._select_camera_mode(0)
	bench._set_view(Vector2(353,380),Vector2i(238,184))
	controller.turn_finished.connect(hoist)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 235 or not controller.active(),"lift and release",50000)
	controller.turn_finished.disconnect(hoist)
	check(controller.active(),controller.fault)
	print("SHUNT SUMMARY ",nameplate," picked=",freed_at," held=",held," ratio=",max_ratio," deck=",ground," drift=",max_drift," lift=",lifted," lost=",lost_at)
	check(freed_at>0 and held>0,"a genuine coherent catch")
	if nameplate == "cw_winchbug":
		check(lifted > 9.0 and carried > 24.0,"hoist and swing a load across the pit")
		check(max_ratio > 3.0 and ground >= 64 and max_drift < 2.0,"traction holds in low gear")
		check(lost_at == 103,"deliberate release")
		# The two physical seats define the crossing, not a single horizontal
		# resting coordinate. The same casting can settle a few cells sideways
		# after a different Rapier contact order while spanning both supports.
		var seated := false
		if is_instance_valid(load_body):
			var centre := com()
			var rid := load_body.get_rid()
			var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var spin: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
			seated = centre.x > 445.8 and centre.x < 464.0 and absf(centre.y - 542.0) < 2.0 \
				and absf(sin(load_body.rotation)) < 0.02 and velocity.length() < 0.5 and absf(spin) < 0.05
			print("SHUNT SETTLED ", centre, " rotation=", load_body.rotation, " velocity=", velocity, " spin=", spin)
		check(seated,"same piece seated and at rest")
		for x in [445.8,464.0]:
			var hit: Dictionary = rig._ray(Vector2(x,530),Vector2(x,548))
			check(hit.get("collider") == load_body and hit.position.y < 542,"recovered crossing at seat "+str(x))
	else:
		check(max_ratio == 1.0,"light chassis has no reduction gear")

func com() -> Vector2:
	var pose: Transform2D = PhysicsServer2D.body_get_state(load_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	return pose * load_body.center_of_mass

func hoist() -> void:
	turn += 1
	var v: Dictionary = rig.observation()
	var line: Dictionary = v.cable
	var p: Vector2 = v.centre
	if turn == 24:
		bench.breakable.radius = 7
		check(bench.breakable.blast(Vector2i(486,492)),"cut the foot")
	if line.get("moving",false):
		if not is_instance_valid(load_body):
			load_body = rig.held_body()
			freed_at = turn
			centre0 = com()
			print("SHUNT grab ",turn," ",load_body.name," ",load_body.mass," ",centre0)
		max_ratio = maxf(max_ratio,line.get("gear",1.0))
		if v.grounded: ground += 1
		if line.pull.length()>0: held += 1
		if turn>=36:
			max_drift = maxf(max_drift,absf(p.x-465))
			lowest = maxf(lowest,com().y)
			lifted = maxf(lifted,lowest-com().y)
			carried = maxf(carried,centre0.x-com().x)
	elif freed_at>0 and lost_at==0: lost_at=turn
	if turn in [26,34,52,90,102,130,165,201,232]:
		print("SHUNT ",turn," ",p," ",v.grounded," ",line.event," ",line.get("gear",0)," ",v.tension," ",line.length," ",v.rope_length," ",com() if is_instance_valid(load_body) else v.anchor," θ ",load_body.rotation if is_instance_valid(load_body) else 0.0)
	if turn in [21,52,96,142,232]: capture(nameplate+"-"+str(turn))
	host.command={"primary":turn>=33 and turn<102,"aim":p.direction_to(Vector2(486,482)),"move":Vector2.DOWN,"reel":1.0 if turn>=39 and turn<73 else 0.0}
