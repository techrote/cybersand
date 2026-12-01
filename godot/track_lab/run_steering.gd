extends SceneTree
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const Planar = preload("res://track_lab/planar_steering.gd")
const Fixture = preload("res://track_lab/fixture.gd")
const Portable = preload("res://track_lab/portable.gd")
var failures: Array[String]=[]
var results: Array[Dictionary]=[]
var checks: int=0
func _initialize() -> void: call_deferred("_run")
func check(test: bool, message: String) -> void:
	checks+=1
	if not test: failures.append(message)
func _run() -> void:
	var cases: Dictionary={"straight":{"left":0.7,"right":0.7},"gentle_turn":{"left":0.6,"right":0.8},"one_track_brake":{"left":0.8,"right":0.0,"right_brake":1.0},"pivot":{"left":0.8,"right":0.0},"neutral_steer":{"left":0.6,"right":-0.6},"reverse_steering":{"left":-0.6,"right":-0.8},"high_speed_turn":{"left":-1.0,"right":1.0},"zero_grip":{"left":1.0,"right":0.5}}
	for id: String in cases:
		results.append(_experiment(id,cases[id]))
		await process_frame
	var output: String="user://track-steering.json"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.substr(9)
	var report: Dictionary={"schema":"cybersand-track-planar-v1","godot":Engine.get_version_info(),"platform":OS.get_name(),"source_sha":OS.get_environment("TRACK_LAB_SOURCE_SHA"),"dt":Fixture.DT,"scope":"Actual top-down Rapier body, authored flat normal loads; not combined side-profile yaw","checks":checks,"results":results,"failures":failures,"physical_owner_accepted":false}
	if Portable.write_json(output,report)!=OK: failures.append("report write failed")
	print("TRACK_STEERING "+JSON.stringify({"cases":results.size(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func _experiment(id: String, command: Dictionary) -> Dictionary:
	var host:=Node2D.new()
	root.add_child(host)
	var body:=RigidBody2D.new()
	body.mass=6
	body.inertia=850
	body.gravity_scale=0
	body.linear_damp=0.05
	body.angular_damp=0.05
	body.collision_layer=2
	body.collision_mask=0
	var collider:=CollisionShape2D.new()
	var rectangle:=RectangleShape2D.new()
	rectangle.size=Vector2(40,14)
	collider.shape=rectangle
	body.add_child(collider)
	host.add_child(body)
	var model:=Planar.new()
	var config: Dictionary=Fixture.default_config()
	if id=="zero_grip": config.terrain_mu=0.0
	model.configure(body,config)
	var bridge:=Bridge.new()
	var bodies: Array[RigidBody2D]=[body]
	check(bridge.initialize(host.get_world_2d().space,bodies,PackedVector2Array([rectangle.size]))==OK,id+": owner admission")
	var yaw: float=0
	var old_angle: float=0
	var max_speed: float=0
	var max_spin: float=0
	var max_slip: float=0
	var max_force_ratio: float=0
	var trace: Array[Dictionary]=[]
	var input_schedule: Array[Dictionary]=[{"tick":0,"command":command.duplicate(true)}]
	if id=="high_speed_turn": input_schedule=[{"tick":0,"command":{"left":0.9,"right":0.9}},{"tick":180,"command":command.duplicate(true)}]
	var pose:=Transform2D.IDENTITY
	for tick: int in range(720):
		var input: Dictionary={"left":0.9,"right":0.9} if id=="high_speed_turn" and tick<180 else command
		var rows: Array[Dictionary]=model.step(Fixture.DT,input)
		for row: Dictionary in rows:
			max_force_ratio=maxf(max_force_ratio,float(row.force_magnitude)/maxf(0.000001,float(row.friction_limit)))
			max_slip=maxf(max_slip,absf(float(row.slip)))
		bridge.step()
		pose=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var speed: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var spin: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		yaw+=wrapf(pose.get_rotation()-old_angle,-PI,PI)
		old_angle=pose.get_rotation()
		max_speed=maxf(max_speed,speed.length())
		max_spin=maxf(max_spin,absf(spin))
		if tick%6==0: trace.append({"tick":tick,"position":Portable.value(pose.origin),"yaw":yaw,"speed":speed.length(),"spin":spin,"left":input.left,"right":input.right,"brake":input.get("brake",0),"left_brake":input.get("left_brake",0),"right_brake":input.get("right_brake",0)})
	check(pose.origin.is_finite() and is_finite(yaw) and max_speed<100 and max_spin<20,id+": finite bounded state")
	check(max_force_ratio<=1.00001,id+": finite friction circle")
	match id:
		"straight": check(pose.origin.x>200 and absf(pose.origin.y)<0.1 and absf(yaw)<0.001,id+": symmetric drive")
		"neutral_steer": check(pose.origin.length()<0.1 and yaw>0.5,id+": pivot without translation")
		"zero_grip": check(pose.origin.length()<0.0001 and absf(yaw)<0.0001,id+": zero adhesion")
		"gentle_turn","high_speed_turn": check(yaw < -0.05,id+": turn direction")
		"reverse_steering","pivot","one_track_brake": check(yaw>0.05,id+": turn direction")
	var outcome: Dictionary={"id":id,"command":command,"input_schedule":input_schedule,"ticks":720,"config":Portable.value(config),"final_position":Portable.value(pose.origin),"yaw_radians":yaw,"max_speed":max_speed,"max_angular_speed":max_spin,"max_slip":max_slip,"max_force_over_friction_limit":max_force_ratio,"footprint_sample":Portable.value(model.rows),"trace":trace,"trace_sha256":JSON.stringify(trace).sha256_text()}
	bridge.shutdown()
	host.free()
	return outcome
