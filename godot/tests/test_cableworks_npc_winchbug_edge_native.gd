extends SceneTree
# Local actual Rapier fixture: finite Winchbug brake at a missing deck.
# No forced actor pose, velocity, route commands or force after configure.
const Rig=preload("res://scripts/physical_actor_rig.gd")
const Catalog=preload("res://scripts/physical_actor_catalog.gd")
const Cable=preload("res://scripts/cableworks_catalog.gd")
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("EDGE PASS ",label)
	else:
		failures+=1
		push_error("EDGE FAIL "+label)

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

func arm(restore:bool)->Dictionary:
	var room:=Node2D.new()
	root.add_child(room)
	block(Vector2(70,224),Vector2(140,8),room)
	block(Vector2(230,224),Vector2(100,8),room)
	block(Vector2(140,320),Vector2(300,8),room)
	var rig:=Rig.new()
	room.add_child(rig)
	check(rig.configure(Cable.definition("cw_winchbug",Catalog),Vector2(100,205))==OK,"stock Winchbug configured")
	var identity:RID=rig.bodies()[0].get_rid()
	var goal:=Vector2(226,208)
	var action:Dictionary={"move":Vector2.ZERO,"primary":false}
	var decision:Dictionary={}
	var age:=0
	var brake_ticks:=0
	var brake_best:=0
	var hold_start:=-1
	var resumed:=-1
	var first_gap:=-1
	var fall:=-1
	var stable:=0
	var max_before_x:=0.0
	var max_before_y:=0.0
	var finite:=true
	var anchor_seen:=false
	var grounded_before:=false
	var bridge_turn:=300
	for t in 1050:
		await physics_frame
		rig.refresh_observation()
		var v:Dictionary=rig.observation()
		var p:Vector2=v.position
		var vel:Vector2=v.velocity
		if t==bridge_turn and restore:
			block(Vector2(160,224),Vector2(40,8),room)
			print("EDGE RESTORED ",t," ",p)
		if t%3==0 and t>=21:
			v["primary_held"]=bool(action.get("primary",false))
			v["previous_move"]=action.get("move",Vector2.ZERO)
			v["previous_reason"]=decision.get("reason","")
			v["reason_age"]=age
			v["landing"]=rig.cable_npc_landing(goal)
			var anchors:=rig.cable_npc_anchors()
			# The game session uses the equivalent shared bounded admission
			# helper; this real plant supplies the same native two-ray sensor.
			var overhead:=false
			for a:Vector2 in anchors:
				if a.y<p.y-4.0:overhead=true
			if bool(v.grounded) and not bool(v.rope_attached) and absf(goal.y-p.y)<=14.0 and absf(goal.x-p.x)>12.0 and not overhead:
				v["winchbug_ledge"]=rig.ambient_ledge_observation(12.0,20.0)
				var forward:Dictionary=v.winchbug_ledge.get("right",{})
				if first_gap<0 and bool(forward.get("available",false)) and not bool(forward.get("support_found",true)):first_gap=t
			anchor_seen=anchor_seen or not anchors.is_empty()
			var next:=Policy.decide(v,goal,anchors)
			age=age+3 if next.reason==decision.get("reason","") else 0
			decision=next
			action=decision.action
		if t<bridge_turn:
			max_before_x=maxf(max_before_x,p.x)
			max_before_y=maxf(max_before_y,p.y)
			grounded_before=grounded_before or bool(v.grounded)
		if fall<0 and p.y>240.0:fall=t
		if bool(v.grounded) and bool(v.cable.braced) and not bool(v.rope_attached) and decision.get("reason","")=="winchbug waits at observed unsupported edge":
			if hold_start<0:hold_start=t
			brake_ticks+=1
			brake_best=maxi(brake_best,brake_ticks)
		else:brake_ticks=0
		if restore and t>bridge_turn and resumed<0 and decision.get("reason","")!="winchbug waits at observed unsupported edge" and Vector2(action.get("move",Vector2.ZERO)).x>0.05:
			resumed=t
		if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9 and vel.length()<4:stable+=1
		else:stable=0
		finite=finite and p.is_finite() and vel.is_finite() and rig.fault.is_empty() and rig.bodies()[0].get_rid()==identity
		rig.advance(action,1.0/60.0)
		if t%60==0:print("EDGE STEP ",restore," ",t," ",p," ",vel," ground=",v.grounded," brace=",v.cable.braced," reason=",decision.get("reason","")," gap=",first_gap)
	var out:Dictionary={"first_gap":first_gap,"hold_start":hold_start,"brake_best":brake_best,"resumed":resumed,"fall":fall,"max_before_x":max_before_x,"max_before_y":max_before_y,"stable":stable,"finite":finite,"grounded":grounded_before,"final":rig.centre(),"anchor_seen":anchor_seen}
	print("EDGE RESULT ",restore," ",out)
	room.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	return out

func run()->void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier backend")
	var closed:=await arm(false)
	var opened:=await arm(true)
	check(closed.finite and opened.finite and closed.grounded and opened.grounded,"finite unchanged bodies and actual contacts")
	check(closed.first_gap>0 and opened.first_gap>0,"native forward probe observes unsupported edge")
	check(closed.brake_best>=120 and opened.brake_best>=120,"ordinary heavy brake physically holds at live gap")
	check(closed.fall<0 and closed.max_before_x<140 and closed.max_before_y<240,"never steps off unchanged unsupported edge")
	check(opened.resumed>=301 and opened.resumed<=309,"same requested goal resumes after physical support restored")
	check(opened.fall<0 and opened.stable>=24,"bridge arm settles on original destination")
	print("EDGE CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 4)