extends "res://tests/test_workbench_salva_session.gd"

# Component characterization of native terrain, genuine fluid reaction and
# matched Rapier bodies. Does not imply PixelBoats or native mass calibration.
func specimen(mass_value: float, wet: bool) -> Dictionary:
	fresh()
	check(native.diagnostic_fill_rect(Vector2i.ZERO,Vector2i(512,512),0),"blank native basin")
	for rect: Rect2i in [Rect2i(60,420,392,16),Rect2i(60,100,16,320),Rect2i(436,100,16,320)]:
		check(native.diagnostic_fill_rect(rect.position,rect.size,58),"authored native basin boundary")
	install_terrain()
	if wet:
		var points := PackedVector2Array()
		for y: int in range(292,413,8):
			for x: int in range(84,429,8): points.append(Vector2(x,y))
		check(fluid.admit(points).get("admitted",0)==points.size(),"finite particle reservoir")
	check(advance(120),"reservoir settles before body insertion")
	var actor := RigidBody2D.new()
	actor.position=Vector2(256,280)
	actor.mass=mass_value
	actor.inertia=mass_value*512.0/12.0
	actor.gravity_scale=156.0/float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	actor.linear_damp_mode=RigidBody2D.DAMP_MODE_REPLACE
	actor.angular_damp_mode=RigidBody2D.DAMP_MODE_REPLACE
	actor.linear_damp=0.0
	actor.angular_damp=0.02
	var collision:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(16,16)
	collision.shape=shape
	actor.add_child(collision)
	board.add_child(actor)
	var members: Array[Dictionary]=[{"logical_id":1,"node":actor,"size":Vector2(16,16),"geometry_revision":0}]
	check(owner.reconcile_members(owner.generation(),owner.roster_status().roster_revision,members).accepted,
		"new dynamic body enters the existing fluid cohort")
	var last_mean:=0.0
	var last_min:=INF
	var last_max:=-INF
	for interval: int in range(300):
		if not advance(1): break
		if interval>=240:
			var pose: Transform2D=PhysicsServer2D.body_get_state(actor.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			last_mean+=pose.origin.y/60.0
			last_min=minf(last_min,pose.origin.y)
			last_max=maxf(last_max,pose.origin.y)
	var result: Dictionary={"mass":mass_value,"wet":wet,"body_gravity":156.0,"size":Vector2(16,16),
		"last_second_mean_y":last_mean,"last_second_min_y":last_min,"last_second_max_y":last_max,
		"fluid":fluid.telemetry(),"global_rayon_threads":OS.get_environment("RAYON_NUM_THREADS")}
	close_fixture()
	return result

func run() -> void:
	var dry: Dictionary=specimen(2.0,false)
	var light: Dictionary=specimen(2.0,true)
	var heavy: Dictionary=specimen(20.0,true)
	check(float(dry.last_second_mean_y)>395.0,"dry control falls to native floor")
	check(float(light.last_second_mean_y)<355.0,"light body supported by actual particle liquid")
	check(float(heavy.last_second_mean_y)>395.0,"same geometry with heavy mass sinks")
	check(float(light.last_second_mean_y)+40.0<float(heavy.last_second_mean_y),"matched mass changes actual submersion outcome")
	print("WORKBENCH_SALVA_BUOYANCY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"dry":dry,"light":light,"heavy":heavy,
		"scope":"selected force coefficient and pixel units; no SI or native-material mass equivalence"}))
	quit(0 if failures.is_empty() else 1)
