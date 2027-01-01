extends SceneTree
# Matched native goal pocket observations. Static collision geometry is real;
# input policy decision is sampled, not a completed traversal.
const Rig=preload("res://scripts/physical_actor_rig.gd")
const Catalog=preload("res://scripts/physical_actor_catalog.gd")
const CableCatalog=preload("res://scripts/cableworks_catalog.gd")
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
const ORIGIN:=Vector2(98,100)
const GOAL:=Vector2(116,100)
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize()->void:
	call_deferred("run")
func block(pos:Vector2,size:Vector2)->StaticBody2D:
	var b:=StaticBody2D.new()
	b.position=pos
	b.collision_layer=Rig.TERRAIN_MASK
	b.collision_mask=0
	var s:=RectangleShape2D.new()
	s.size=size
	var c:=CollisionShape2D.new()
	c.shape=s
	b.add_child(c)
	root.add_child(b)
	return b
func observe(rig:Node,arm:String,blocked:bool)->void:
	var landing:Dictionary=rig.cable_npc_landing(GOAL)
	var nominal:bool=not landing.is_empty() and not landing.has("alternate")
	check(nominal!=blocked,arm+" nominal goal "+str(landing))
	if blocked:
		check(landing.get("alternate",Vector2.INF)==Vector2(102,100),arm+" actual nearby alternate "+str(landing))
	else:
		check(absf(float(landing.get("floor_y",INF))-111.0)<0.2,arm+" same floor")
	var view:Dictionary={"position":rig.centre(),"velocity":Vector2.ZERO,"rope_attached":false,"grounded":true,"cable":{"profile":str(rig.rig_id)},"landing":landing}
	var decision:Dictionary=Policy.decide(view,GOAL,PackedVector2Array())
	check((decision.get("target",Vector2.INF)!=GOAL)==blocked,arm+" policy target follows observed pocket")
	print("POCKET ",rig.rig_id," ",arm," landing ",landing," decision ",decision)
func run()->void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","native Rapier")
	var floor:=block(Vector2(116,113),Vector2(98,4))
	for model:String in ["cw_pure","cw_sidejet","cw_hauler","cw_winchbug","cw_trihex"]:
		var rig:=Rig.new()
		root.add_child(rig)
		check(rig.configure(CableCatalog.definition(model,Catalog),ORIGIN)==OK,"configured "+model)
		await physics_frame
		await physics_frame
		observe(rig,"open",false)
		var side:=block(Vector2(120,100),Vector2(2,3))
		await physics_frame
		await physics_frame
		observe(rig,"occupied shoulder",true)
		side.queue_free()
		await process_frame
		await physics_frame
		await physics_frame
		observe(rig,"reopened",false)
		rig.queue_free()
		await process_frame
		await physics_frame
	floor.queue_free()
	print("POCKET_RESULT ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)