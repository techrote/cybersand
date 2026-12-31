extends SceneTree
# Actual Rapier observations for the committed second-dose corridor.
const Rig = preload("res://scripts/physical_actor_rig.gd")
const Catalog = preload("res://scripts/physical_actor_catalog.gd")
const CableCatalog = preload("res://scripts/cableworks_catalog.gd")
const Policy = preload("res://scripts/cableworks_npc_policy.gd")
var checks := 0
var failed := 0
func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(name)
func _initialize() -> void:
	call_deferred("run")
func block(pos: Vector2,size:Vector2,moving:bool=false) -> PhysicsBody2D:
	var body: PhysicsBody2D
	if moving:
		var rigid := RigidBody2D.new()
		rigid.gravity_scale=0.0
		rigid.linear_velocity=Vector2(0,0.1)
		rigid.can_sleep=false
		body=rigid
	else: body=StaticBody2D.new()
	body.position=pos
	body.collision_layer=Rig.TERRAIN_MASK
	body.collision_mask=0
	var shape:=RectangleShape2D.new()
	shape.size=size
	var col:=CollisionShape2D.new()
	col.shape=shape
	body.add_child(col)
	root.add_child(body)
	return body
func inspect(rig:Node,goal:Vector2,stage:Dictionary,label:String,expected:bool) -> void:
	var landing:Dictionary=rig.cable_npc_landing(goal)
	check(not landing.is_empty() and not landing.has("alternate") and bool(landing.get("stage_static",false)) and absf(float(landing.floor_y)-102.0)<0.2,"same usable landing "+label)
	var view:Dictionary={"position":rig.centre(),"velocity":Vector2.ZERO,"landing":landing,
		"cable":{"profile":"cw_trihex"},"player_movement":{"feet":0,"phase":"reach","reserve":2.0},
		"air_stage":stage,"previous_move":Vector2.ZERO}
	if rig.has_method("cable_npc_trihex_transfer_clear"):
		view["transfer_clear"]=rig.cable_npc_trihex_transfer_clear(goal,stage)
	var result:Dictionary=Policy.decide(view,goal,PackedVector2Array())
	var burst: bool=result.reason=="trihex staged lateral burst" and Vector2(result.action.move).y<0
	check(burst==expected,"second dose only with observed clearance "+label)
	check(expected or (result.reason=="trihex staged transfer obstruction" and result.air_stage.phase=="spent"),"invalid staged lane retires "+label)
	print("TRIHEX LIVE TRANSFER ",label," clearance=",view.get("transfer_clear","stock unchecked")," result=",result.reason)
func run() -> void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier backend")
	var floor:=block(Vector2(98,104),Vector2(22,4))
	var rig:=Rig.new()
	root.add_child(rig)
	check(rig.configure(CableCatalog.definition("cw_trihex",Catalog),Vector2(72,97))==OK,"actual configured Trihex")
	await physics_frame
	await physics_frame
	var goal:=Vector2(98,92)
	var stage:Dictionary={"kind":"airborne_waypoint","phase":"lift","side":1.0,"floor_y":102.0,"waypoint":Vector2(72,98)}
	inspect(rig,goal,stage,"clear",true)
	var post:=block(Vector2(85,95),Vector2(4,12))
	await physics_frame
	await physics_frame
	inspect(rig,goal,stage,"new static blocker",false)
	post.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	var loose:=block(Vector2(85,95),Vector2(4,12),true)
	await physics_frame
	await physics_frame
	inspect(rig,goal,stage,"new moving blocker",false)
	loose.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	inspect(rig,goal,stage,"clear again",true)
	var view:Dictionary={"position":rig.centre(),"velocity":Vector2.ZERO,"landing":rig.cable_npc_landing(goal),
		"cable":{"profile":"cw_trihex"},"player_movement":{"feet":0,"phase":"reach","reserve":2.0},
		"air_stage":stage,"previous_move":Vector2.ZERO}
	var result:Dictionary=Policy.decide(view,goal,PackedVector2Array())
	check(result.reason=="trihex staged transfer obstruction","missing observation refuses second dose")
	print("TRIHEX LIVE TRANSFER RESULT ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)
