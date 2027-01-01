extends "res://tests/test_cableworks_play.gd"
# Test-only shoulder collider at an actual authored deck destination.
# No pose writes or changes to player inputs. Same requested goal across
# obstruction removal, ordinary policy controls all movement.
var goal:=Vector2(128,219)
var alternate:=Vector2(142,219)
var post:StaticBody2D
var same:=true
var stable_wait:=0
var longest_wait:=0
var stable_goal:=0
var actual_alt_decisions:=0
var blocked_clearance:=false
var reopened:=false
var retained:=true
var actor:RID
func exercise()->void:
	if not check(rig.rig_id==&"cw_pure" and PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual native Pure Rope"):return
	actor=rig.bodies()[0].get_rid()
	if host.paused:bench.toggle_pause()
	if not await until(func()->bool:return bool(rig.observation().get("grounded",false)),"ordinary deck support",30000):return
	post=StaticBody2D.new()
	post.collision_layer=rig.TERRAIN_MASK
	post.collision_mask=0
	post.position=goal+Vector2(4,0)
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(2,3)
	var col:=CollisionShape2D.new()
	col.shape=shape
	post.add_child(col)
	rig.get_parent().add_child(post)
	await physics_frame
	await physics_frame
	check(PhysicsServer2D.body_get_space(post.get_rid())==PhysicsServer2D.body_get_space(actor),"goal shoulder blocker in actor's live native world")
	var cfg:Dictionary=session.workbench_configuration(1)
	cfg.source="policy"
	cfg.policy="external"
	cfg.decision_ticks=3
	check(session.set_workbench_control(1,cfg) and session.set_cable_npc_goal(1,goal),"ordinary requested goal")
	controller.turn_finished.connect(sample)
	await until(func()->bool:return turn>=500 or not controller.active(),"blocked pocket and ordinary reopen",90000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and same and retained and rig.fault.is_empty(),"same body and unchanged requested goal")
	check(blocked_clearance and actual_alt_decisions>=24 and longest_wait>=24,"actual alternate target with sustained physical arrival during shoulder obstruction")
	check(reopened and stable_goal>=24,"removed shoulder naturally returns to original physical goal")
	cfg.source="human"
	check(session.set_workbench_control(1,cfg) and session.get_cable_npc_decision(1).is_empty(),"manual retake clears receipt")
	print("GOAL SHOULDER result alternate_decisions=",actual_alt_decisions," alternate_stable=",longest_wait," final_stable=",stable_goal," final=",rig.centre()," blocked=",blocked_clearance," reopened=",reopened)
func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var r:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	same=same and rig.bodies()[0].get_rid()==actor
	if not r.is_empty():retained=retained and r.get("requested_goal",Vector2.INF)==goal
	var grounded:bool=bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.velocity).length()<4.0
	if turn<180:
		var landing:Dictionary=rig.cable_npc_landing(goal)
		blocked_clearance=blocked_clearance or landing.get("alternate",Vector2.INF)==alternate
		if r.get("target",Vector2.INF)==alternate:
			actual_alt_decisions+=1
			if grounded and p.distance_to(alternate)<9.0:stable_wait+=1
			else:stable_wait=0
		else:stable_wait=0
		longest_wait=maxi(longest_wait,stable_wait)
	elif turn==180:
		post.queue_free()
	else:
		if r.get("target",Vector2.INF)==goal:reopened=true
		if grounded and p.distance_to(goal)<9.0:stable_goal+=1
		else:stable_goal=0
	if turn%45==0:print("GOAL SHOULDER t",turn," pos=",p," target=",r.get("target",Vector2.INF)," ground=",v.grounded," wait=",stable_wait," goalstable=",stable_goal)