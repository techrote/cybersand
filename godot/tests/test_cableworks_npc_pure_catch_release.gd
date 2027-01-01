extends "res://tests/test_cableworks_play.gd"
# Force an initial rope choice with a real temporary neck obstruction;
# later clear the current nearby deck while the original goal is retained.
var goal:=Vector2(58,219)
var body: RID
var release_ticks:=0
var stable:=0
var kept:=true
var start:=Vector2.INF
var walk_last:=Vector2.INF
var walked:=0
var blocked_ticks:=0
var released_while_blocked:=false
var post:StaticBody2D
var short_seen:=false
var clear_turn:=-1
var pre_turn:=0

func blocker_at(pos:Vector2)->StaticBody2D:
	var p:=StaticBody2D.new()
	p.collision_layer=rig.TERRAIN_MASK
	p.collision_mask=0
	p.position=pos+Vector2(-10,-5)
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(2,4)
	var col:=CollisionShape2D.new()
	col.shape=shape
	p.add_child(col)
	rig.get_parent().add_child(p)
	return p

func exercise()->void:
	if not check(rig.rig_id==&"cw_pure","actual Pure Rope"):return
	body=rig.bodies()[0].get_rid()
	if host.paused:bench.toggle_pause()
	if not await until(func()->bool:return bool(rig.observation().get("grounded",false)),"settle authored hoist deck",30000):return
	var initial:Vector2=rig.centre()
	post=blocker_at(initial)
	await physics_frame
	await physics_frame
	var landing:Dictionary=rig.cable_npc_landing(goal)
	check(not landing.is_empty() and not landing.has("alternate") and not rig.cable_npc_local_advance(goal,landing),"initial live headroom blocked, destination intact")
	var config: Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"ordinary NPC lease retains requested distant deck")
	if not await until(func()->bool:
		var v:Dictionary=rig.observation()
		return bool(v.rope_attached) and float(v.cable.payout)<=10.0,
		"NPC really caught a short line",30000):return
	var pre:Dictionary=rig.observation()
	start=rig.centre()
	print("PURE CATCH PRE ",pre.position," velocity=",pre.velocity," anchor=",pre.anchor," payout=",pre.cable.payout," local=",rig.cable_npc_local_advance(goal,rig.cable_npc_landing(goal)))
	post.queue_free()
	await process_frame
	post=blocker_at(start)
	post.position=start+Vector2(10,12)
	post.get_child(0).shape.size=Vector2(14,2)
	await physics_frame
	await physics_frame
	check(blocked_column(rig.observation()),"live drop column blocked at stalled catch")
	controller.turn_finished.connect(sample)
	await until(func()->bool:return turn>=540 or not controller.active(),"short catch recovery",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and kept and rig.bodies()[0].get_rid()==body,"same native actor and requested goal")
	check(blocked_ticks>=24 and not released_while_blocked,"while observed neck blocked no new release")
	check(clear_turn>0,"temporary neck removed after real short-line observation")
	check(release_ticks>0,"observed short-line recovery after reopening")
	check(walked>=12 and walk_last.is_finite() and start.x-walk_last.x>=16.0,"real contact advance after release")
	check(stable>=24,"physically settled at requested goal")
	print("PURE CATCH RESULT ",turn," blocked=",blocked_ticks," clear=",clear_turn," release=",release_ticks," walk=",walked," first=",start," last=",walk_last," final=",rig.centre()," stable=",stable)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake restores pilot")
	if is_instance_valid(post):post.queue_free()

func blocked_column(v:Dictionary)->bool:
	if not is_instance_valid(post):return false
	var landing:Dictionary=rig.cable_npc_landing(goal)
	if landing.is_empty() or landing.has("alternate"):return false
	var p:Vector2=v.position
	var outward:=signf(p.x-Vector2(v.anchor).x)
	if outward==0.0:return false
	var target:=Vector2(p.x+outward*12.0,float(landing.floor_y)-11.0)
	var exclude:Array[RID]=[]
	for b:RigidBody2D in rig.bodies():exclude.append(b.get_rid())
	for offset:float in [0.0,outward*4.0]:
		var q:=PhysicsRayQueryParameters2D.create(p+Vector2(offset,0),target+Vector2(offset,0),rig.TERRAIN_MASK,exclude)
		q.hit_from_inside=true
		if rig.get_world_2d().direct_space_state.intersect_ray(q).get("collider")==post:return true
	return false


func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var receipt:Dictionary=session.get_cable_npc_decision(1)
	kept=kept and receipt.get("target",goal)==goal
	if turn<=48:
		if bool(v.rope_attached) and blocked_column(v):blocked_ticks+=1
		if receipt.get("reason","")=="pure releases stalled catch on observed deck":released_while_blocked=true
		if turn==48:
			post.queue_free()
			clear_turn=turn
	if receipt.get("reason","")=="pure releases stalled catch on observed deck":release_ticks+=1
	if receipt.get("reason","") in ["pure releases stalled catch on observed deck","pure walks on observed deck"] and bool(v.grounded) and not bool(v.rope_attached):
		walked+=1
		walk_last=v.position
	if bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(goal)<9.0 and Vector2(v.velocity).length()<8:stable+=1
	else:stable=0
	if turn%30==0:print("CATCH STEP ",turn," ",v.position," ground=",v.grounded," hook=",v.rope_attached," payout=",v.cable.payout," local=",rig.cable_npc_local_advance(goal,rig.cable_npc_landing(goal))," receipt=",receipt)
