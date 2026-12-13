extends "res://tests/test_pixelboats_marine_operations.gd"

const WorkbenchBridge=preload("res://scripts/workbench_physics_bridge.gd")
var pose_metrics: Dictionary={}

func basis_witness() -> void:
	var rigid:=Transform2D(-0.717458784580231,Vector2(108.045867919922,157.622756958008))
	check(WorkbenchBridge.admissible_rigid_basis(rigid),"ordinary rigid sample admitted")
	var drift:=Transform2D(rigid.x*1.000008,rigid.y*1.000008,rigid.origin)
	check(WorkbenchBridge.admissible_rigid_basis(drift),"observed float rotation drift lies inside existing rigid-basis contract")
	check(not WorkbenchBridge.admissible_rigid_basis(Transform2D(rigid.x*1.001,rigid.y,rigid.origin)),"genuine nonuniform scale rejected")
	check(not WorkbenchBridge.admissible_rigid_basis(Transform2D(rigid.x*1.001,rigid.y*1.001,rigid.origin)),"genuine uniform scale rejected")
	check(not WorkbenchBridge.admissible_rigid_basis(Transform2D(rigid.x,rigid.y+rigid.x*0.001,rigid.origin)),"nonrigid shear rejected")
	check(not WorkbenchBridge.admissible_rigid_basis(Transform2D(-rigid.x,rigid.y,rigid.origin)),"reflection rejected")
	check(not WorkbenchBridge.admissible_rigid_basis(Transform2D(rigid.x,rigid.y,Vector2(INF,0))),"nonfinite transform rejected")

func publication_witness() -> void:
	chosen_model=&"pixelboat_survey"
	if not start_boat(1.0,Vector2(128,86)): return
	var rig: Node2D=session._rigs[0]
	var body: RigidBody2D=rig._parts[0]
	check(rig.set_pixelboat_parameters({"ballast":2.0,"trim":-0.953783729998891,"tank_fill":0.0,"tank_rate":64.0}),"install original refused voyage loading")
	var sample:=session.pack_workbench_sample()
	var raw:=sample.duplicate(true)
	var pose: Transform2D=sample.display_poses[0]
	var drift:=Transform2D(pose.x*1.000008,pose.y*1.000008,pose.origin)
	var local_com: Vector2=sample.bodies[0].hydromechanical_com_offset
	var raw_com: Vector2=drift*local_com
	for proxy: int in int(sample.bodies[0].count):
		var offset: int=17*proxy
		var local: Vector2=Vector2(raw.geometry[4*proxy],raw.geometry[4*proxy+1])+local_com
		var center: Vector2=drift*local
		raw.states[offset+1]=center.x
		raw.states[offset+2]=center.y
		raw.states[offset+12]=raw_com.x
		raw.states[offset+13]=raw_com.y
	check(not world.prepare_workbench_coupling(raw.states,raw.geometry,raw.bodies,raw.session,raw.epoch,true),"original angle-versus-drifted-basis mismatch is still refused by unchanged native tolerance")
	check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true),"canonical angle COM and proxies satisfy original native contract")
	var before: Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	sample=session.pack_workbench_sample()
	check(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)==before,"sample canonicalization never changes authoritative physical transform")
	check(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)==velocity and PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)==angular,"sample canonicalization never changes actual momentum")
	conserved_quantity=total_water()
	if not marine_steps(180): return
	check(rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":155.0}),"resume original submerged operating demand")
	var maximum_basis_error: float=0.0
	var maximum_old_proxy_error: float=0.0
	var old_refusal_frames: int=0
	for tick: int in 3600:
		if not marine_step(): return
		var actual: Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		maximum_basis_error=maxf(maximum_basis_error,maxf(absf(actual.x.length_squared()-1.0),absf(actual.y.length_squared()-1.0)))
		var com: Vector2=actual*body.center_of_mass
		var tolerance: float=4.0*pow(2.0,-23.0)*maxf(128.0,maxf(absf(com.x),absf(com.y)))
		var would_refuse: bool=false
		for rectangle: Dictionary in rig.collision_rects(0):
			var old_center: Vector2=actual*Vector2(rectangle.center)
			var reconstructed: Vector2=com+(Vector2(rectangle.center)-body.center_of_mass).rotated(actual.get_rotation())
			var error: Vector2=(old_center-reconstructed).abs()
			maximum_old_proxy_error=maxf(maximum_old_proxy_error,maxf(error.x,error.y))
			would_refuse=would_refuse or error.x>tolerance or error.y>tolerance
		old_refusal_frames+=int(would_refuse)
	check(session.tick>3600,"complete actual-engine continuation beyond original long-run refusal")
	check(maximum_basis_error<WorkbenchBridge.RIGID_BASIS_TOLERANCE,"all actual rotated bodies stay inside the bounded rigid-pose admission")
	pose_metrics={"completed_steps":session.tick,"maximum_basis_error":maximum_basis_error,
		"maximum_old_proxy_error":maximum_old_proxy_error,"old_refusal_frames":old_refusal_frames,
		"water_quantity":conserved_quantity,"final_position":session.observation(0).position}

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"native World and pinned Rapier available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new()
	root.add_child(host)
	basis_witness()
	publication_witness()
	if session!=null:
		session.close()
		session.free()
	host.free()
	print("PIXELBOATS_POSE_PUBLICATION_METRICS ",JSON.stringify(plain(pose_metrics)))
	print("PIXELBOATS_POSE_PUBLICATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
