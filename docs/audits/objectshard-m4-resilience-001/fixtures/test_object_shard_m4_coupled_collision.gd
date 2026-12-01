extends "res://tests/test_object_shard_m4_constraint_bridge.gd"

# Identical external driver for the old and corrected bridges. Two genuine
# Rapier intervals produce a moving partner that blocks single-body return.
# The native refusal is a labelled bridge-input fixture, not a native ACK.
func _run() -> void:
	coupled("clear")
	_finish()

func completed(bridge: RefCounted, space: RID, serial: int) -> Dictionary:
	ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	return bridge.capture_completed_main_step(serial,DELTA)

func merge_pose(shard: Dictionary, pose: Dictionary) -> void:
	for key: String in ["pose_serial","rotation","vx","vy","angular_velocity","sleeping"]: shard[key]=pose[key]
	shard.position_x=pose.x;shard.position_y=pose.y

func coupled(kind: String) -> void:
	session+=1
	var space: RID=PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge=Bridge.new()
	bridge.initialize(session,space)
	var shards: Array=[box(1,Vector2(30,32),Vector2(0,120)),box(2,Vector2(30,30.98),Vector2(0,120)),box(3,Vector2(80,80),Vector2(12,0))]
	for shard: Dictionary in shards:
		shard.geometry_pending=false
		expect(bridge.reserve_body(shard).get("ok",false) and bridge.activate(shard).get("ok",false),"coupled actual body installed")
	var first: Dictionary=completed(bridge,space,1)
	expect(first.get("ok",false),"first real completed interval establishes prior observation")
	for i: int in range(shards.size()):merge_pose(shards[i],first.poses[i])
	var second: Dictionary=completed(bridge,space,2)
	expect(second.get("ok",false),"second real interval supplies moving partner blocker")
	var states: Array=[]
	for shard: Dictionary in shards:states.append(state(bridge.bodies[int(shard.id)].rid))
	var extra: Array=[]
	var obstacle: Dictionary={}
	if kind=="foreign_blocker":
		obstacle=blocker(space,Vector2(shards[1].position_x+.5,shards[1].position_y+.5),Vector2(.1,.1),"current_circle_actor")
		extra.append(obstacle.rid)
	elif kind=="stale_previous":
		shards[1].pose_serial-=1
	elif kind=="changed_geometry":
		bridge.bodies[2].last_geometry_step=1
	var serial: int=bridge.pose_serial
	var result: Dictionary=bridge.constrain_completed_main_motion(refusal(first.poses[0],second.poses[0]),
		{"session":session,"tick":17,"shards":shards,"quarantined":false},second.poses,2,roster(space,extra))
	if kind=="clear":
		expect(result.get("ok",false),"coupled previous-pose projection succeeds: "+str(result))
		if result.get("ok",false):
			expect(result.constraint.target_policy=="previous_native_pose_group" and result.constraint.owner_ids==[1,2],"only blocking connected pair is constrained")
			expect(bridge.steps==2 and bridge.pose_serial>serial,"group advances zero solver steps and creates one genuine serial")
			expect(state(bridge.bodies[3].rid)==states[2],"independent body retains completed motion")
			for i: int in range(2):
				expect(state(bridge.bodies[i+1].rid).velocity==Vector2.ZERO and float(state(bridge.bodies[i+1].rid).angular)==0.0,"group member receives finite inelastic constraint")
	else:
		expect(not result.get("ok",true),"group negative refuses before mutation: "+kind)
		for i: int in range(3):expect(state(bridge.bodies[i+1].rid)==states[i],"negative preserves every actual RID: "+kind)
		expect(bridge.pose_serial==serial and bridge.steps==2,"negative preserves both clocks")
	evidence.append({"case":"coupled_"+kind,"result":result})
	if not obstacle.is_empty():PhysicsServer2D.free_rid(obstacle.rid);PhysicsServer2D.free_rid(obstacle.shape)
	bridge.shutdown();PhysicsServer2D.free_rid(space)

