extends SceneTree
# Real native geometry at a distant requested goal; aged policy snapshot
# complements the ordinary Workbench traversal, not a flight simulation.
const Rig = preload("res://scripts/physical_actor_rig.gd")
const Catalog = preload("res://scripts/physical_actor_catalog.gd")
const CableCatalog = preload("res://scripts/cableworks_catalog.gd")
const Policy = preload("res://scripts/cableworks_npc_policy.gd")
const ORIGIN := Vector2(100,100)
const GOAL := Vector2(146,100)
var checks:=0
var failed:=0
var rig: Node

func check(ok: bool, desc: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(desc)

func _initialize() -> void:
	call_deferred("run")

func fixture(p: Vector2, size: Vector2, loose: bool=false) -> PhysicsBody2D:
	var body: PhysicsBody2D
	if loose:
		var moving := RigidBody2D.new()
		moving.gravity_scale=0
		moving.linear_velocity=Vector2(0,0.1)
		moving.can_sleep=false
		body=moving
	else: body=StaticBody2D.new()
	body.position=p
	body.collision_layer=Rig.TERRAIN_MASK
	body.collision_mask=0
	var shape:=RectangleShape2D.new()
	shape.size=size
	var collider:=CollisionShape2D.new()
	collider.shape=shape
	body.add_child(collider)
	root.add_child(body)
	return body

func measure(arm: String, expected: bool, grounded: bool=true, attached: bool=false) -> void:
	var landing: Dictionary=rig.cable_npc_landing(GOAL)
	check(not landing.is_empty() and not landing.has("alternate") and absf(float(landing.get("floor_y",INF))-111.0)<0.2,"retained actual goal support "+arm)
	var advance: bool=rig.cable_npc_local_advance(GOAL,landing)
	var view: Dictionary={"position":rig.centre(),"velocity":Vector2.ZERO,"grounded":grounded,"rope_attached":attached,"anchor":Vector2(100,80),"cable":{"profile":"cw_pure","payout":20.0},"landing":landing,"local_advance":advance}
	var result: Dictionary=Policy.decide(view,GOAL,PackedVector2Array([Vector2(100,80)]))
	check((result.reason=="pure walks on observed deck")==expected,"ordinary Pure approach authorization "+arm+" observed="+str(advance)+" reason="+str(result.reason))
	check(bool(result.action.primary)!=expected,"retains ordinary rope planner when not walking "+arm)
	check(result.get("target",GOAL)==GOAL,"goal unchanged "+arm)
	if expected: check(Vector2(result.action.move).x>0,"ordinary forward contact drive "+arm)
	print("PURE_LOCAL ",arm," clearance=",advance," ground=",grounded," hook=",attached," result=",result.reason)

func run() -> void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier physics backend")
	if failed:
		quit(1); return
	fixture(Vector2(88,113),Vector2(32,4))
	fixture(Vector2(134,113),Vector2(52,4))
	var bridge:=fixture(Vector2(106,113),Vector2(4,4))
	await physics_frame
	await physics_frame
	rig=Rig.new()
	root.add_child(rig)
	check(rig.configure(CableCatalog.definition("cw_pure",Catalog),ORIGIN)==OK,"configured actual Pure Rope")
	measure("intact deck",true)
	measure("airborne",false,false)
	measure("attached",false,true,true)
	var ceiling:=fixture(Vector2(106,95),Vector2(4,2))
	await physics_frame
	await physics_frame
	measure("obstructed headroom",false)
	ceiling.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	measure("headroom restored",true)
	bridge.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	measure("open gap",false)
	var loose:=fixture(Vector2(106,113),Vector2(4,4),true)
	await physics_frame
	await physics_frame
	measure("moving bridge",false)
	loose.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	fixture(Vector2(106,113),Vector2(4,4))
	await physics_frame
	await physics_frame
	measure("static replacement",true)
	print("PURE_LOCAL_RESULT ",checks," checks ",failed," failures ",PhysicsServer2D.get_class())
	quit(1 if failed else 0)
