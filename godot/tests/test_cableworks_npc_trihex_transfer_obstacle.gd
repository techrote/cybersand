extends "res://tests/test_cableworks_play.gd"
# Real ordinary Workbench Trihex, with an independent test-only collider
# introduced after the first committed burst. No direct actor pose writes.
var goal:=Vector2(98,192)
var post: StaticBody2D
var added:=false
var aborted:=false
var transfer:=false
var first_dose:=false
var same_body:=true
var goal_preserved:=true
var support_intact:=false
var retargeted:=false
var settled:=0
var abort_turn:=-1
var actor_rid:RID
func exercise() -> void:
	if not check(rig.rig_id==&"cw_trihex","actual Trihex"): return
	actor_rid=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"normal external owner and goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=350 or not controller.active(),"changed route obstacle and lower recovery",90000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and same_body and rig.fault.is_empty(),"same active native actor")
	check(first_dose and added,"real first dose with obstruction inserted afterward")
	check(support_intact and goal_preserved,"real destination survives while local lane blocked")
	check(aborted and not transfer,"live new blocker refuses staged second dose")
	check(retargeted and settled>=24,"ordinary lower goal recovery")
	print("TRIHEX BLOCKED WORKBENCH abort_turn=",abort_turn," settled=",settled," pose=",rig.centre())
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"human retake clears policy receipt")
	if is_instance_valid(post):post.queue_free()
func sample() -> void:
	turn+=1
	var v:Dictionary=rig.observation()
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var m:Dictionary=v.player_movement
	var stage:Dictionary=rec.get("air_stage",{})
	same_body=same_body and rig.bodies()[0].get_rid()==actor_rid
	if not retargeted:
		goal_preserved=goal_preserved and rec.get("target",goal)==goal
		if stage.get("phase","")=="lift" and m.phase=="burst" and float(m.reserve)<=2.1 and not added:
			first_dose=true
			added=true
			post=StaticBody2D.new()
			post.collision_layer=rig.TERRAIN_MASK
			post.collision_mask=0
			post.position=Vector2(86,195)
			var shape:=RectangleShape2D.new()
			shape.size=Vector2(4,16)
			var col:=CollisionShape2D.new()
			col.shape=shape
			post.add_child(col)
			rig.get_parent().call_deferred("add_child",post)
			print("TRIHEX BLOCKER introduced t",turn," actor=",v.position)
		if added and is_instance_valid(post) and post.is_inside_tree() and turn==36:
			print("TRIHEX POST spaces ",PhysicsServer2D.body_get_space(post.get_rid())," actor ",PhysicsServer2D.body_get_space(actor_rid)," position ",post.global_position)
		if stage.get("phase","")=="transfer":
			if not transfer:print("TRIHEX unexpected transfer t",turn," p= ",v.position," post= ",post.global_position)
			transfer=true
		if rec.get("reason","")=="trihex staged transfer obstruction":
			aborted=true
			abort_turn=turn
			var landing:Dictionary=rig.cable_npc_landing(goal)
			support_intact=not landing.is_empty() and not landing.has("alternate") and bool(landing.get("stage_static",false))
			if is_instance_valid(post):post.queue_free()
			goal=Vector2(64,219)
			retargeted=session.set_cable_npc_goal(1,goal)
			print("TRIHEX BLOCKER rejected t",turn," landing=",landing," reserve=",m.reserve)
	elif int(m.feet)>=2 and int(m.claw)<0 and not bool(v.rope_attached) and Vector2(v.position).distance_to(goal)<9 and Vector2(v.velocity).length()<5:
		settled+=1
	else:settled=0
