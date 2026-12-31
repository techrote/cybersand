extends SceneTree
# Real collider observations and ordinary policy actions; a local fixture,
# not an independently shipped Workbench map or completed traversal.
const Rig = preload("res://scripts/physical_actor_rig.gd")
const Catalog = preload("res://scripts/physical_actor_catalog.gd")
const CableCatalog = preload("res://scripts/cableworks_catalog.gd")
const Policy = preload("res://scripts/cableworks_npc_policy.gd")
const ORIGIN := Vector2(100,100)
const GOAL := Vector2(142,100)
var checks := 0
var failed := 0

func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(desc)

func _initialize() -> void:
	call_deferred("run")

func deck(lo: float, hi: float, dynamic: bool = false) -> PhysicsBody2D:
	var body: PhysicsBody2D
	if dynamic:
		var loose := RigidBody2D.new()
		loose.gravity_scale = 0
		loose.linear_velocity = Vector2(0,0.1)
		loose.can_sleep = false
		body = loose
	else:
		body = StaticBody2D.new()
	body.position = Vector2((lo+hi)*0.5,113.0)
	body.collision_layer = Rig.TERRAIN_MASK
	body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(hi-lo,4)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	root.add_child(body)
	return body

func measure(rig: Node, arm: String, expected: bool) -> void:
	var landing: Dictionary = rig.cable_npc_landing(GOAL)
	check(not landing.is_empty() and not landing.has("alternate") and absf(float(landing.get("floor_y",INF))-111.0)<0.2,"same distant real static goal support in "+arm)
	var advance: bool = rig.cable_npc_local_advance(GOAL,landing)
	check(advance==expected,"static corridor "+arm+" expected "+str(expected)+", got "+str(advance))
	# Feed the actual terrain observations to a matched aged short-hook
	# policy snapshot. This is a decision check, not an executed rope cast.
	var view := {"position":rig.centre(),"velocity":Vector2.ZERO,"rope_attached":true,
		"grounded":false,"anchor":Vector2(100,92),"reason_age":48,"previous_reason":"pump and reel",
		"cable":{"profile":str(rig.rig_id),"payout":8.0},"landing":landing,"local_advance":advance}
	var result: Dictionary = Policy.decide(view,GOAL,PackedVector2Array([Vector2(100,92)]))
	check(bool(result.action.primary)!=expected,"release only for measured static route "+arm)
	check(not expected or Vector2(result.action.move).x>0,"released route uses ordinary forward movement "+arm)
	if rig.rig_id==&"cw_sidejet":
		# Same stable waiting pose after a disappearing shelf: the middle
		# floor's actual body class now determines permission to resume.
		view.rope_attached = false
		view.grounded = true
		view.air_stage = {"kind":"sidejet_shelf","retreat":ORIGIN}
		view.sidejet_shelf = {"occupied":false,"supported":true}
		result = Policy.decide(view,GOAL,PackedVector2Array())
		check((result.reason=="sidejet resumes clear deck")==expected,"sidejet resumes only on measured static floor "+arm)
		check(not bool(result.action.primary) and (Vector2(result.action.move).x>0 if expected else Vector2(result.action.move)==Vector2.ZERO),"sidejet normal resume or stable hold "+arm)
	print("CABLE_STATIC_CORRIDOR ",rig.rig_id," arm=",arm," advance=",advance," decision=",result.reason)

func run() -> void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier physics backend")
	if failed:
		quit(1); return
	for model: String in ["cw_sidejet","cw_winchbug"]:
		var left := deck(72,104)
		var right := deck(108,160)
		var loose := deck(104,108,true)
		await physics_frame
		await physics_frame
		var rig := Rig.new()
		root.add_child(rig)
		var error: Error = rig.configure(CableCatalog.definition(model,Catalog),ORIGIN)
		check(error==OK and rig.centre().distance_to(ORIGIN)<0.1,"actual cable rig configuration "+model)
		if error!=OK:
			quit(1); return
		# The three endpoint footprint rays all see a real static floor,
		# while its approach contains an equal-height loose moving shard.
		measure(rig,"moving slab",false)
		loose.queue_free()
		await process_frame
		await physics_frame
		await physics_frame
		measure(rig,"empty gap",false)
		var bridge := deck(104,108)
		await physics_frame
		await physics_frame
		measure(rig,"static replacement",true)
		bridge.queue_free()
		await process_frame
		await physics_frame
		await physics_frame
		measure(rig,"removed again",false)
		rig.queue_free()
		left.queue_free()
		right.queue_free()
		await process_frame
		await physics_frame
	print("CABLE_STATIC_CORRIDOR_RESULT ",checks," checks ",failed," failures ",PhysicsServer2D.get_class())
	quit(0 if failed==0 else 1)
