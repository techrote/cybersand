extends SceneTree
# Native static-bar fixture for a physically falling game Trihex. No pose
# writes after configure; all actuation goes through the ordinary rig.advance.
const Rig=preload("res://scripts/physical_actor_rig.gd")
const Catalog=preload("res://scripts/physical_actor_catalog.gd")
const Cable=preload("res://scripts/cableworks_catalog.gd")
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	else:print("TRIHEX FALL PASS ",label)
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
func observe(rig:Node,goal:Vector2,prior:Dictionary,action:Dictionary)->Dictionary:
	rig.refresh_observation()
	var v:Dictionary=rig.observation()
	v["primary_held"]=bool(action.get("primary",false))
	v["previous_move"]=action.get("move",Vector2.ZERO)
	v["previous_reason"]=prior.get("reason","")
	v["landing"]=rig.cable_npc_landing(goal)
	return v
func run_case(has_anchor:bool)->Dictionary:
	var room:=Node2D.new()
	root.add_child(room)
	var bar:StaticBody2D
	if has_anchor:bar=block(Vector2(100,42),Vector2(56,6),room)
	block(Vector2(100,220),Vector2(220,8),room)
	var rig:=Rig.new()
	room.add_child(rig)
	check(rig.configure(Cable.definition("cw_trihex",Catalog),Vector2(100,100))==OK,"actual articulated Trihex configured")
	var identity:RID=rig.bodies()[0].get_rid()
	var goal:=Vector2(100,55)
	var action:Dictionary={"move":Vector2.ZERO,"primary":false}
	var prior:Dictionary={}
	var chosen:=0
	var qualified:=0
	var attached:=0
	var first_hook:=-1
	var first_fall:=-1
	var y_at_hook:=0.0
	var first_anchor:=Vector2.INF
	var max_y:=0.0
	var min_y_after_hook:=INF
	var min_v_after_hook:=INF
	var seen_pull:=false
	var reversed:=false
	var reserve_min:=INF
	var bad:=false
	var supported:=0
	var first_reversed:=-1
	var initial_fall_velocity:=0.0
	var continuous_hook:=0
	var longest_hook:=0
	var last_position:=Vector2.ZERO
	for t in 180:
		await physics_frame
		var v:=observe(rig,goal,prior,action)
		var m:Dictionary=v.player_movement
		var p:Vector2=v.position
		var vel:Vector2=v.velocity
		var anchors:=rig.cable_npc_anchors()
		var can_fall:bool=int(m.feet)==0 and vel.y>10.0 and float(m.reserve)>=1.0 and not bool(m.struck) and p.y-goal.y>16.0 and str(m.phase)=="reach"
		if can_fall:
			qualified+=1
			if first_fall<0:
				first_fall=t
				initial_fall_velocity=vel.y
		if t%3==0:
			prior=Policy.decide(v,goal,anchors)
			action=prior.action
			if prior.reason=="trihex rope recovery":
				chosen+=1
		if bool(v.rope_attached):
			attached+=1
			if first_hook<0:
				first_hook=t
				y_at_hook=p.y
				first_anchor=v.anchor
			continuous_hook+=1
			longest_hook=maxi(longest_hook,continuous_hook)
			min_y_after_hook=minf(min_y_after_hook,p.y)
			min_v_after_hook=minf(min_v_after_hook,vel.y)
			reversed=reversed or vel.y< -2.0
			if reversed and first_reversed<0:first_reversed=t
			seen_pull=seen_pull or float(v.get("tension",0.0))>0.0
		else:continuous_hook=0
		reserve_min=minf(reserve_min,float(m.reserve))
		max_y=maxf(max_y,p.y)
		if int(m.feet)>=2:supported+=1
		bad=bad or not p.is_finite() or not vel.is_finite() or rig.bodies()[0].get_rid()!=identity or not rig.fault.is_empty()
		last_position=p
		rig.advance(action,1.0/60.0)
		if t%15==0: print("TRIHEX FALL SAMPLE ",has_anchor," t=",t," p=",p," vel=",vel," feet=",m.feet," reserve=",m.reserve," hook=",v.rope_attached," tension=",v.get("tension",-1.0)," reason=",prior.get("reason","")," anchors=",anchors)
	var result:Dictionary={"qualified":qualified,"first_fall":first_fall,"initial_fall_velocity":initial_fall_velocity,"first_reverse":first_reversed,"longest_hook":longest_hook,"chosen":chosen,"attached":attached,"first_hook":first_hook,"y_at_hook":y_at_hook,"first_anchor":first_anchor,"max_y":max_y,"min_y_after_hook":min_y_after_hook,"min_v":min_v_after_hook,"reversed":reversed,"seen_pull":seen_pull,"reserve_min":reserve_min,"supported":supported,"bad":bad,"final":last_position}
	print("TRIHEX FALL OBS ",has_anchor," ",result)
	if has_anchor:
		var lower_goal:=Vector2(84,205)
		var released:=false
		var settled:=0
		var peak_settle:=0
		var lower_at_start:Vector2=rig.centre()
		var started_attached:=bool(rig.observation().rope_attached)
		var lower_finite:=true
		for t in 420:
			await physics_frame
			var v:=observe(rig,lower_goal,prior,action)
			var m:Dictionary=v.player_movement
			if t%3==0:
				prior=Policy.decide(v,lower_goal,rig.cable_npc_anchors())
				action=prior.action
			if t<12 and not bool(v.rope_attached): released=true
			var pos:Vector2=v.position
			var vel:Vector2=v.velocity
			if int(m.feet)>=2 and pos.distance_to(lower_goal)<9 and vel.length()<5 and not bool(v.rope_attached):
				settled+=1
				peak_settle=maxi(settled,peak_settle)
			else:settled=0
			lower_finite=lower_finite and pos.is_finite() and vel.is_finite() and rig.bodies()[0].get_rid()==identity and rig.fault.is_empty()
			rig.advance(action,1.0/60.0)
			if t%20==0:print("TRIHEX LOWER SAMPLE ",t," p=",pos," v=",vel," feet=",m.feet," rope=",v.rope_attached," reason=",prior.get("reason","")," landing=",v.landing)
		result["lower_released"]=released
		result["lower_started_attached"]=started_attached
		result["lower_stable"]=settled
		result["lower_peak_stable"]=peak_settle
		result["lower_finite"]=lower_finite
		print("TRIHEX LOWER ",lower_at_start," -> ",rig.centre()," released=",released," stable=",settled," peak=",peak_settle)
	room.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	return result
func run()->void:
	check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier backend")
	var catch_case:=await run_case(true)
	var no_bar:=await run_case(false)
	check(catch_case.qualified>0 and no_bar.qualified>0,"both genuinely falling with unused reserve")
	check(not catch_case.bad and not no_bar.bad,"same finite live actor in both cases")
	check(catch_case.chosen>0 and catch_case.attached>0 and absf(Vector2(catch_case.first_anchor).y-45.0)<0.25 and absf(Vector2(catch_case.first_anchor).x-100.0)<28.1,"ordinary recovery actually hooks static bar")
	check(catch_case.reversed and catch_case.seen_pull and catch_case.longest_hook>=60 and catch_case.first_reverse>catch_case.first_hook,"real sustained rope pull changes physical descent")
	check(catch_case.reserve_min>=2.99 and catch_case.lower_started_attached and catch_case.lower_released and catch_case.lower_finite,"preserves initial reserve and lower retarget releases ordinary rope")
	check(catch_case.lower_stable>=24,"same native actor settles on lower physical floor after retarget")
	check(no_bar.chosen==0 and no_bar.attached==0,"absent bar no invented hook")
	check(catch_case.max_y<no_bar.max_y-10.0,"matched no-anchor case falls further")
	print("TRIHEX FALL RESULT ",checks-failures,"/",checks)
	quit(failures)