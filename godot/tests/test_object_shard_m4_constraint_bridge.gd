extends SceneTree

# Actual Rapier guard/readback tests. The refusal value below is a labelled
# bridge-input fixture, not a native transaction or material-conservation proof;
# the independent ordinary-Workbench resilience suite owns that join.
const Bridge = preload("res://scripts/object_shard_physics_bridge.gd")
const RAPIER: StringName = &"RapierPhysicsServer2D"
const DELTA: float = 1.0/240.0
var checks: int = 0
var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var session: int = 8100

func _initialize() -> void:
	_run.call_deferred()

func expect(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		failures.append(reason)
		push_error("OBJECTSHARD_CONSTRAINT_BRIDGE "+reason)

func box(id: int, position: Vector2, velocity: Vector2, angle: float = 0.0, spin: float = 0.0) -> Dictionary:
	return {"session":session,"id":id,"generation":1,"body_generation":1,"transaction":id,
		"geometry_revision":1,"geometry_digest":"constraint-"+str(id),"rectangles":PackedInt32Array([0,0,1,1]),
		"width":1,"height":1,"origin_x":int(position.x),"origin_y":int(position.y),
		"position_x":position.x,"position_y":position.y,"rotation":angle,"mass":1.0,
		"com_x":.5,"com_y":.5,"inertia":1.0/6.0,"vx":velocity.x,"vy":velocity.y,"angular_velocity":spin}

func state(rid: RID) -> Dictionary:
	return {"transform":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM),
		"velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)}

func roster(space: RID, extra: Array = []) -> Dictionary:
	return {"ok":true,"space":space,"rids":extra,"manual_steps":1}

func refusal(before: Dictionary, attempted: Dictionary) -> Dictionary:
	return {"ok":false,"applied":false,"outcome":"DestinationUnavailable","semantic_tick":17,
		"motion_diagnostic":{"schema":"objectshard-motion-rejection-v1","stage":"displacement_plan",
		"predicate":"no_destination_within_radius","valid":true,"recoverable":true,"precommit_refusal":true,
		"contact_rolled_back":true,"poses_restored":true,"occupancy_unchanged":true,
		"contact_history_pending":true,"contact_history_blocked":false,"contact_history_exposures":0,
		"contact_history_fences":0,"contact_history_segments":1,"contact_history_origin_pose_serial":int(attempted.pose_serial),
		"material_committed":false,"occupancy_committed":false,"composition_attempted":false,
		"material_revision_before":8,"material_revision_after":8,"semantic_tick_before":17,"semantic_tick_after":17,
		"before":before.duplicate(true),"attempted":attempted.duplicate(true)}}

func _run() -> void:
	expect(ClassDB.class_exists(RAPIER),"actual pinned Rapier available")
	if not failures.is_empty(): _finish();return
	for rotation: float in [0.0,PI-.01,-PI+.01]:
		clear_projection(rotation)
	for obstacle: String in ["previous_pose","middle_of_reverse_path","rotating_arc","current_circle_actor","current_capsule_actor","current_polygon_actor","unsupported_collider"]:
		blocked_projection(obstacle)
	contact_boundary()
	for floor_case: String in ["existing","late_replacement","foreign","new_blocker"]:
		existing_floor_projection(floor_case)
	for repeated_case: String in ["existing","new_blocker","late_replacement"]:
		repeated_floor_projection(repeated_case)
	_finish()

func clear_projection(angle: float) -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	expect(bridge.initialize(session,space).get("ok",false),"borrowed space initialized")
	var one: Dictionary = box(1,Vector2(30,30),Vector2(120,0),angle,6.0 if angle>=0 else -6.0)
	var two: Dictionary = box(2,Vector2(90,40),Vector2(-12,0))
	for shard: Dictionary in [one,two]:
		expect(bridge.reserve_body(shard).get("ok",false) and bridge.activate(shard).get("ok",false),"real selected/independent body activated")
	var before: Array = bridge.sample_poses()
	one.pose_serial = before[0].pose_serial
	two.pose_serial = before[1].pose_serial
	var frame: Dictionary = {"session":session,"tick":17,"shards":[one,two]}
	ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	var sampled: Dictionary = bridge.capture_completed_main_step(1,DELTA)
	expect(sampled.get("ok",false),"actual completed physical interval captured")
	if not sampled.get("ok",false): bridge.shutdown();PhysicsServer2D.free_rid(space);return
	var attempted: Array = sampled.poses
	var proof: Dictionary = refusal(before[0],attempted[0])
	var rid: RID = bridge.bodies[1].rid
	var other: RID = bridge.bodies[2].rid
	var attempted_state: Dictionary = state(rid)
	var other_state: Dictionary = state(other)
	var original_serial: int = bridge.pose_serial
	var original_steps: int = bridge.steps
	for key: String in ["recoverable","poses_restored","contact_rolled_back","occupancy_unchanged"]:
		var broken: Dictionary = proof.duplicate(true)
		broken.motion_diagnostic[key] = false
		expect(not bridge.constrain_completed_main_motion(broken,frame,attempted,1,roster(space)).get("ok",true),"missing native proof refuses: "+key)
		expect(state(rid)==attempted_state and bridge.pose_serial==original_serial,"proof refusal mutates no physical state or serial")
	expect(not bridge.constrain_completed_main_motion(proof,frame,attempted,2,roster(space)).get("ok",true),"foreign completed-step serial refuses")
	var invalid_roster: Dictionary = roster(space)
	invalid_roster.erase("manual_steps")
	expect(not bridge.constrain_completed_main_motion(proof,frame,attempted,1,invalid_roster).get("ok",true),"missing Main completion namespace refuses")
	var oversized: Array = []
	oversized.resize(Bridge.MAX_CONSTRAINT_COLLIDERS+1)
	oversized.fill(other)
	var capacity: Dictionary = bridge.constrain_completed_main_motion(proof,frame,attempted,1,roster(space,oversized))
	expect(capacity.get("outcome")=="MaterialConstraintColliderCapacity","complete roster capacity fails explicitly without truncation")
	expect(state(rid)==attempted_state and state(other)==other_state and bridge.pose_serial==original_serial,"roster rejection leaves every real body and receipt serial untouched")
	var broken_frame: Dictionary = frame.duplicate(true)
	broken_frame.shards[0].geometry_revision += 1
	expect(not bridge.constrain_completed_main_motion(proof,broken_frame,attempted,1,roster(space)).get("ok",true),"changed native geometry refuses before mutation")
	var result: Dictionary = bridge.constrain_completed_main_motion(proof,frame,attempted,1,roster(space))
	expect(result.get("ok",false),"current-space bounded physical correction succeeds: "+str(result))
	if result.get("ok",false):
		expect(bridge.steps==original_steps and int(result.main_step_serial)==1,"constraint advances zero physical time")
		expect(bridge.pose_serial>original_serial and result.poses.size()==2,"fresh serial covers a real full RID readback")
		expect(state(other)==other_state,"independent actor-like body retains already completed motion and velocities")
		expect(PhysicsServer2D.body_get_mode(rid)==PhysicsServer2D.BODY_MODE_RIGID and not bool(state(rid).sleeping),"constrained body remains dynamic and awake")
		expect(state(rid).velocity==Vector2.ZERO and float(state(rid).angular)==0.0,"perfectly inelastic response dissipates selected motion only")
		expect(absf(float(result.poses[0].rotation)-angle)<.00001,"backend-observed continuous angle returns across wrap without inventing a revolution")
		var once: Dictionary = state(rid)
		expect(not bridge.constrain_completed_main_motion(proof,frame,attempted,1,roster(space)).get("ok",true),"same body cannot be constrained twice in one completed segment")
		expect(state(rid)==once and bridge.steps==original_steps,"duplicate constraint advances no time and applies no impulse")
		evidence.append({"case":"clear","initial_angle":angle,"constraint":result.constraint.duplicate(true)})
	bridge.shutdown()
	PhysicsServer2D.free_rid(space)

func blocker(space: RID, position: Vector2, extent: Vector2, kind: String = "rectangle") -> Dictionary:
	var shape: RID
	match kind:
		"current_circle_actor":
			shape = PhysicsServer2D.circle_shape_create()
			PhysicsServer2D.shape_set_data(shape,.12)
		"current_capsule_actor":
			shape = PhysicsServer2D.capsule_shape_create()
			PhysicsServer2D.shape_set_data(shape,Vector2(.12,.5))
		"current_polygon_actor":
			shape = PhysicsServer2D.convex_polygon_shape_create()
			PhysicsServer2D.shape_set_data(shape,PackedVector2Array([Vector2(-.12,-.12),Vector2(.15,-.09),Vector2(.1,.15),Vector2(-.12,.09)]))
		"unsupported_collider":
			shape = PhysicsServer2D.segment_shape_create()
			PhysicsServer2D.shape_set_data(shape,Rect2(Vector2(-.12,-.12),Vector2(.24,.24)))
		_:
			shape = PhysicsServer2D.rectangle_shape_create()
			PhysicsServer2D.shape_set_data(shape,extent)
	var body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID if kind.begins_with("current_") else PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	PhysicsServer2D.body_set_collision_layer(body,1)
	PhysicsServer2D.body_set_collision_mask(body,1)
	PhysicsServer2D.body_add_shape(body,shape)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0,position))
	PhysicsServer2D.body_set_space(body,space)
	if kind.begins_with("current_"):
		PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(3,4))
	return {"rid":body,"shape":shape}

func blocked_projection(kind: String) -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	bridge.initialize(session,space)
	var one: Dictionary = box(1,Vector2(30,30),Vector2(480,0))
	if kind=="rotating_arc":
		one.vx = 0.0;one.angular_velocity = 30.0
		one.rectangles = PackedInt32Array([0,0,12,1]);one.width = 12
		one.mass = 12.0;one.com_x = 6.0;one.inertia = 145.0
	expect(bridge.reserve_body(one).get("ok",false) and bridge.activate(one).get("ok",false),"guard's moving compound installed")
	var before: Array = bridge.sample_poses()
	one.pose_serial = before[0].pose_serial
	ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	var sampled: Dictionary = bridge.capture_completed_main_step(1,DELTA)
	expect(sampled.get("ok",false),"guard receives a real admitted-range completed pose")
	if not sampled.get("ok",false): bridge.shutdown();PhysicsServer2D.free_rid(space);return
	var point := Vector2(30.5,30.5) if kind=="previous_pose" else Vector2(31.5,30.5)
	var extent := Vector2(.12,.12)
	if kind=="rotating_arc":
		# The far upper corner's x maximum is attained strictly between the
		# endpoints. A thin obstacle there is clear at BOTH endpoint poses.
		var endpoint: Transform2D = PhysicsServer2D.body_get_state(bridge.bodies[1].rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var before_com: Vector2 = Transform2D(0,Vector2(30,30))*Vector2(6,.5)
		var after_com: Vector2 = endpoint*Vector2(6,.5)
		var peak: float = atan2(.5,6.0)
		point = before_com.lerp(after_com,peak/float(sampled.poses[0].rotation))+Vector2(sqrt(36.25),0)
		extent = Vector2(.0005,.002)
	var obstacle: Dictionary = blocker(space,Vector2(90,90) if kind.begins_with("current_") else point,extent,kind)
	if kind.begins_with("current_"):
		# Main may already have applied an actor effect after the real interval;
		# the guard observes this current transform without refreshing a BVH.
		PhysicsServer2D.body_set_state(obstacle.rid,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0,point))
		var clone: Shape2D = bridge._constraint_shape_copy(obstacle.shape)
		expect(clone!=null and PhysicsServer2D.shape_get_data(clone.get_rid())==PhysicsServer2D.shape_get_data(obstacle.shape),"installed "+kind+" geometry survives exact narrowphase copy")
	var obstacle_state: Dictionary = state(obstacle.rid)
	if kind=="rotating_arc":
		var real_shape: Shape2D = bridge._constraint_shape_copy(bridge.bodies[1].shapes[0])
		var other_shape: Shape2D = bridge._constraint_shape_copy(obstacle.shape)
		var local := Transform2D(0,Vector2(6,.5))
		var original := Transform2D(0,Vector2(30,30))*local
		var attempted: Transform2D = PhysicsServer2D.body_get_state(bridge.bodies[1].rid,PhysicsServer2D.BODY_STATE_TRANSFORM)*local
		expect(not real_shape.collide(original,other_shape,Transform2D(0,point)),"rotational obstacle is clear at last accepted pose")
		expect(not real_shape.collide(attempted,other_shape,Transform2D(0,point)),"rotational obstacle is clear at actual completed pose")
	# A deliberately changed current-space body after the capture must be seen
	# without another solver interval, including when both endpoints are clear.
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	var rid: RID = bridge.bodies[1].rid
	var current: Dictionary = state(rid)
	var serial: int = bridge.pose_serial
	var result: Dictionary = bridge.constrain_completed_main_motion(refusal(before[0],sampled.poses[0]),
		{"session":session,"tick":17,"shards":[one]},sampled.poses,1,roster(space,[obstacle.rid]))
	var expected_outcome: String = "MaterialConstraintUnsupportedCollider" if kind=="unsupported_collider" else "MaterialConstraintCollision"
	expect(not result.get("ok",true) and result.get("outcome")==expected_outcome,"current blocker rejects correction: "+kind+" "+str(result))
	expect(state(rid)==current and state(obstacle.rid)==obstacle_state and bridge.pose_serial==serial and bridge.steps==1,"blocked correction is entirely pre-mutation for structure and current actor")
	evidence.append({"case":kind,"result":result.duplicate(true)})
	PhysicsServer2D.free_rid(obstacle.rid);PhysicsServer2D.free_rid(obstacle.shape)
	bridge.shutdown()
	PhysicsServer2D.free_rid(space)

func contact_boundary() -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	bridge.initialize(session,space)
	var one: Dictionary = box(1,Vector2(30,30),Vector2.ZERO)
	bridge.reserve_body(one);bridge.activate(one)
	var obstacle: Dictionary = blocker(space,Vector2(30.5,32),Vector2(10,1))
	var touch: Dictionary = bridge._material_constraint_sweep(bridge.bodies[1],Transform2D(0,Vector2(30,30)),0.0,roster(space,[obstacle.rid]))
	var penetration: Dictionary = bridge._material_constraint_sweep(bridge.bodies[1],Transform2D(0,Vector2(30,30.2)),0.0,roster(space,[obstacle.rid]))
	expect(touch.get("ok",false),"exact floor tangency has no swept interior intersection, without tolerance widening")
	expect(not penetration.get("ok",true),"positive-depth floor penetration refuses with zero added margin")
	evidence.append({"case":"floor_boundary","exact_touch":touch,"positive_penetration":penetration})
	PhysicsServer2D.free_rid(obstacle.rid);PhysicsServer2D.free_rid(obstacle.shape)
	bridge.shutdown();PhysicsServer2D.free_rid(space)

func existing_floor_projection(kind: String) -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	bridge.initialize(session,space)
	var floor_data: Array = [
		{"session":session,"id":1,"revision":1,"digest":"left-floor","rectangles":PackedInt32Array([0,31,32,33])},
		{"session":session,"id":2,"revision":1,"digest":"right-floor","rectangles":PackedInt32Array([32,31,32,33])}]
	var external: Array = []
	var raw: Array[Dictionary] = []
	if kind=="foreign":
		var floor_body: Dictionary = blocker(space,Vector2(32,47.5),Vector2(32,16.5))
		external.append(floor_body.rid);raw.append(floor_body)
	else:
		expect(bridge.install_terrain(floor_data).get("ok",false),"unchanged native-owned floor installed before real interval")
	var one: Dictionary = box(1,Vector2(31.5,30.2),Vector2(0,230))
	bridge.reserve_body(one);bridge.activate(one)
	var before: Array = bridge.sample_poses()
	one.pose_serial = before[0].pose_serial
	ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	var sampled: Dictionary = bridge.capture_completed_main_step(1,DELTA)
	expect(sampled.get("ok",false),"real solver produces bounded floor-contact correction")
	if not sampled.get("ok",false): bridge.shutdown();PhysicsServer2D.free_rid(space);return
	if kind=="late_replacement":
		for chunk: Dictionary in floor_data: chunk.revision=2;chunk.digest += "-replaced"
		expect(bridge.install_terrain(floor_data).get("ok",false),"post-capture terrain replacement recorded")
	elif kind=="new_blocker":
		var ceiling: Dictionary = blocker(space,Vector2(31.6,30.01),Vector2(.04,.04))
		external.append(ceiling.rid);raw.append(ceiling)
	var current: Dictionary = state(bridge.bodies[1].rid)
	var serial: int = bridge.pose_serial
	var result: Dictionary = bridge.constrain_completed_main_motion(refusal(before[0],sampled.poses[0]),
		{"session":session,"tick":17,"shards":[one]},sampled.poses,1,roster(space,external))
	if kind=="existing":
		expect(result.get("ok",false),"pre-existing native floor admits bounded monotone physical escape: "+str(result))
		if result.get("ok",false):
			expect(result.constraint.get("target_policy")=="static_terrain_monotone_upward","explicit floor escape policy accompanies real readback")
			var proof: Dictionary = result.constraint.guard.monotone_escape
			expect(proof.actual_penetration>0.0 and proof.minimum_outward_point_travel>=0.0,"all material points move monotonically out of existing penetration")
			expect(proof.terrain.size()==2,"continuous same-height floor proof spans both native geometry chunks")
			expect(result.poses[0].y==30.0 and result.poses[0].x==before[0].x and result.poses[0].rotation==before[0].rotation,"actual target is the bounded floor-clear pose with native x/angle retained")
			expect(bridge.steps==1 and bridge.pose_serial==serial+1,"floor correction advances no solver time and publishes one actual fresh readback")
	else:
		expect(not result.get("ok",true),"floor escape refuses unqualified/new blocker case: "+kind)
		expect(state(bridge.bodies[1].rid)==current and bridge.pose_serial==serial,"blocked floor escape mutates no actual body")
	evidence.append({"case":"floor-"+kind,"result":result.duplicate(true),"attempted":sampled.poses})
	for obstacle: Dictionary in raw:
		PhysicsServer2D.free_rid(obstacle.rid);PhysicsServer2D.free_rid(obstacle.shape)
	bridge.shutdown();PhysicsServer2D.free_rid(space)

func repeated_floor_projection(kind: String) -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	bridge.initialize(session,space)
	var floor_data: Array = [
		{"session":session,"id":1,"revision":1,"digest":"frame-left-floor","rectangles":PackedInt32Array([128,464,64,48])},
		{"session":session,"id":2,"revision":1,"digest":"frame-right-floor","rectangles":PackedInt32Array([192,464,64,48])}]
	expect(bridge.install_terrain(floor_data).get("ok",false),"repeated real contact uses unchanged pre-step native floor")
	var one: Dictionary = box(1,Vector2(173,419.616638183594),Vector2(0,230.062271118164))
	one.merge({"rectangles":PackedInt32Array([1,1,48,12,1,13,12,20,37,13,12,20,1,33,48,12]),
		"width":50,"height":46,"mass":1632.0,"com_x":25.0,"com_y":23.0,"inertia":707200.0},true)
	expect(bridge.reserve_body(one).get("ok",false) and bridge.activate(one).get("ok",false),"actual dense-Water frame geometry activated without native material fixture")
	var before: Array = bridge.sample_poses()
	var completed: int = 0
	var examples: Array = []
	var raw: Array[Dictionary] = []
	var external: Array = []
	for step: int in range(1,97):
		one.pose_serial = before[0].pose_serial
		one.position_x = before[0].x;one.position_y = before[0].y;one.rotation = before[0].rotation
		ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
		ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
		var sampled: Dictionary = bridge.capture_completed_main_step(step,DELTA)
		if not expect_result(sampled,"repeated actual floor interval captured "+str(step)): break
		if step==2 and kind=="new_blocker":
			var ceiling: Dictionary = blocker(space,Vector2(180,419.5),Vector2(.1,.1))
			external.append(ceiling.rid);raw.append(ceiling)
		elif step==2 and kind=="late_replacement":
			for chunk: Dictionary in floor_data: chunk.revision=2;chunk.digest += "-replaced"
			expect(bridge.install_terrain(floor_data).get("ok",false),"new terrain revision after jitter remains unqualified")
		var serial: int = bridge.pose_serial
		var previous: Dictionary = state(bridge.bodies[1].rid)
		var result: Dictionary = bridge.constrain_completed_main_motion(refusal(before[0],sampled.poses[0]),
			{"session":session,"tick":17,"shards":[one]},sampled.poses,step,roster(space,external))
		if examples.size()<4 or not result.get("ok",false):
			examples.append({"step":step,"attempted":sampled.poses,"result":result.duplicate(true)})
		if step==2 and kind!="existing":
			expect(not result.get("ok",true),"tiny resting jitter retains strict blocker/provenance negative: "+kind)
			expect(state(bridge.bodies[1].rid)==previous and bridge.pose_serial==serial,"jitter refusal leaves actual state and receipt serial unchanged")
			break
		if not expect_result(result,"repeated actual floor constraint remains usable "+str(step)): break
		expect(bridge.steps==step and bridge.pose_serial==serial+1,"repeated constraint has no additional solver step and one fresh readback")
		expect(result.poses[0].x==173.0 and result.poses[0].y==(419.0 if step==1 else 418.0) and absf(result.poses[0].rotation)<1e-12,
		"resting frame needs one additional clear grid cell for radial proof, with no subsequent drift")
		if step==2:
			var proof: Dictionary = result.constraint.guard.monotone_escape
			expect(proof.native_before_penetration==0.0 and proof.actual_penetration>0.0,
				"actual second interval recreates tiny penetration from exactly tangent native pose")
			expect(proof.minimum_outward_point_travel>=0.0 and result.constraint.target_policy=="static_terrain_monotone_upward",
				"extra bounded grid clearance preserves conservative radial monotonicity proof")
		before = result.poses
		completed += 1
	expect(completed==(96 if kind=="existing" else 1),"repeated real contact reaches expected bounded outcome: "+kind)
	evidence.append({"case":"repeated-floor-frame-"+kind,"completed":completed,"examples":examples})
	for obstacle: Dictionary in raw:
		PhysicsServer2D.free_rid(obstacle.rid);PhysicsServer2D.free_rid(obstacle.shape)
	bridge.shutdown();PhysicsServer2D.free_rid(space)

func expect_result(result: Dictionary, reason: String) -> bool:
	expect(result.get("ok",false),reason+": "+str(result) if not result.get("ok",false) else reason)
	return result.get("ok",false)

func _finish() -> void:
	print(JSON.stringify({"schema":"objectshard-m4-constraint-bridge-v1","checks":checks,"failures":failures,
		"evidence":evidence,"platform":OS.get_name(),"engine":Engine.get_version_info(),
		"scope":"actual Rapier sweep guard and physical readback with explicit supplied native-proof values; no native material recovery or ordinary Workbench acceptance claim"}))
	quit(0 if failures.is_empty() else 1)
