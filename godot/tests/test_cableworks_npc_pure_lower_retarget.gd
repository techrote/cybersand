extends SceneTree
const Rig=preload("res://scripts/physical_actor_rig.gd")
const Catalog=preload("res://scripts/physical_actor_catalog.gd")
const Cable=preload("res://scripts/cableworks_catalog.gd")
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
func _initialize()->void:
	call_deferred("run")
func block(pos:Vector2,size:Vector2,room:Node2D)->StaticBody2D:
	var body:=StaticBody2D.new()
	body.position=pos
	body.collision_layer=Rig.TERRAIN_MASK
	body.collision_mask=0
	var shape:=RectangleShape2D.new()
	shape.size=size
	var coll:=CollisionShape2D.new()
	coll.shape=shape
	body.add_child(coll)
	room.add_child(body)
	return body
var checks:=0
var failures:=0
func check(value:bool,label:String)->void:
	checks+=1
	if value:print("RETARGET PASS ",label)
	else:
		failures+=1
		push_error("RETARGET FAIL "+label)
func arm(mirror:float,with_deck:bool)->Dictionary:
	var room:=Node2D.new()
	root.add_child(room)
	var center:=160.0
	block(Vector2(center,270),Vector2(320,20),room)
	block(Vector2(center-40*mirror,135),Vector2(48,10),room)
	block(Vector2(center+43*mirror,121),Vector2(30,10),room)
	if with_deck:block(Vector2(center+90*mirror,205),Vector2(70,8),room)
	var rig:=Rig.new()
	room.add_child(rig)
	if rig.configure(Cable.definition("cw_pure",Catalog),Vector2(center,230))!=OK:
		check(false,"configuration")
		return {}
	var goal:=Vector2(center-37*mirror,115)
	var new_goal:=Vector2(center+90*mirror,190)
	var act:Dictionary={"move":Vector2.ZERO,"primary":false}
	var decision:Dictionary={}
	var age:=0
	var change:=-1
	var stable:=0
	var best_stable:=0
	var transfer_tick:=-1
	var first_feed:=-1
	var payout_peak:=0.0
	var feed_ticks:=0
	var missing_landing_at_feed:=false
	var caught_static:=false
	var original_anchor:=Vector2.INF
	var switched_anchor:=false
	var native_id:=rig.bodies()[0].get_rid()
	var finite:=true
	for t in 1200:
		await physics_frame
		rig.refresh_observation()
		var v:Dictionary=rig.observation()
		var p:Vector2=v.position
		var vel:Vector2=v.velocity
		if change<0 and bool(v.rope_attached) and float(v.cable.payout)<=20.0:
			change=t
			original_anchor=v.anchor
			goal=new_goal
			age=0
			decision={}
			print("TRANSFER SWITCH ",mirror," ",t," ",p," anchor=",v.anchor)
		if t%3==0 and t>=21:
			v["primary_held"]=bool(act.get("primary",false))
			v["previous_move"]=act.get("move",Vector2.ZERO)
			v["previous_reason"]=decision.get("reason","")
			v["reason_age"]=age
			v["landing"]=rig.cable_npc_landing(goal)
			v["moving_hook"]=bool(v.rope_attached) and is_instance_valid(rig.held_body())
			v["air_stage"]=decision.get("air_stage",{})
			v["local_advance"]=rig.cable_npc_local_advance(goal,v.landing)
			var anchors:=rig.cable_npc_anchors()
			var next:=Policy.decide(v,goal,anchors)
			age=age+3 if next.reason==decision.get("reason","") else 0
			decision=next
			act=decision.action
			if t%60==0:
				print("TRANSFER STEP ",mirror," ",t," p=",p," v=",vel," a=",v.get("anchor")," attached=",v.rope_attached," paid=",v.cable.payout," static=",v.grounded," anchors=",anchors," reason=",decision.reason," land=",v.landing)
		if change>=0 and bool(v.rope_attached) and Vector2(v.anchor).distance_to(original_anchor)>45 and (Vector2(v.anchor).x-original_anchor.x)*mirror>45:
			if not switched_anchor:transfer_tick=t
			switched_anchor=true
		if decision.get("reason","")=="pure pays out toward lower deck":
			if first_feed<0:first_feed=t
			feed_ticks+=1
			payout_peak=maxf(payout_peak,float(v.cable.payout))
			missing_landing_at_feed=missing_landing_at_feed or rig.cable_npc_landing(goal).is_empty()
			caught_static=caught_static or (bool(v.rope_attached) and not is_instance_valid(rig.held_body()))
		if change>=0 and bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9 and vel.length()<4:stable+=1
		else:stable=0
		best_stable=maxi(best_stable,stable)
		finite=finite and p.is_finite() and vel.is_finite() and rig.fault.is_empty() and rig.bodies()[0].get_rid()==native_id
		rig.advance(act,1.0/60.0)
	var out:Dictionary={"mirror":mirror,"deck":with_deck,"switch":change,"new_anchor":switched_anchor,"transfer_tick":transfer_tick,"first_feed":first_feed,"feed_ticks":feed_ticks,"payout_peak":payout_peak,"stable":stable,"best_stable":best_stable,"finite":finite,"final":rig.centre(),"missing_landing_at_feed":missing_landing_at_feed,"caught_static":caught_static}
	print("TRANSFER RESULT ",out)
	room.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	return out
func run()->void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual native Rapier backend")
	var east:=await arm(1.0,true)
	var west:=await arm(-1.0,true)
	var absent:=await arm(1.0,false)
	for result in [east,west,absent]:
		check(result.finite and result.switch>0,"same finite native actor and retarget")
	for result in [east,west]:
		check(result.first_feed>result.switch and result.caught_static and not result.missing_landing_at_feed and result.payout_peak>15.0,"ordinary metered lowering with live anchor and observed deck")
		check(result.new_anchor and result.transfer_tick>result.first_feed,"new directionally forward real anchor")
	check(east.best_stable>=24,"east reaches and holds requested deck")
	check(absent.first_feed<0,"no lowering response to absent destination support")
	print("RETARGET CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 4)
