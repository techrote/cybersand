extends "res://tests/test_cableworks_npc_sidejet_shelf.gd"

var first_resume:=0
var resume_pos:=Vector2.ZERO
var wait_before_clear:=0
var clear_results:Array[int]=[]
var resume_hook:=0
var hook_anchor:=Vector2.INF
var recast_pos:=Vector2.ZERO
var detached_goal_stable:=0

func exercise()->void:
	if not check(rig.rig_id==&"cw_sidejet","actual Sidejet"):return
	rid=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"external goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=650 or not controller.active(),"real shelf clearance and resumed Sidejet traversal",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and kept_goal and same_body,"same live actor and original goal")
	check(damage and removed==302 and first_yield>60 and wait_before_clear>=24,"matched real shelf cut and stable wait before external clearance")
	check(clear_results.size()==3 and clear_results[0]>0 and clear_results[1]>0 and clear_results[2]>0,"ordinary Workbench actions genuinely reduce physical shelf material")
	check(first_resume>180 and first_resume<240 and resume_pos.x>120.0,"release stage only from retreat with live clear static deck")
	check(resume_hook>first_resume+24 and recast_pos.x<resume_pos.x-16.0 and hook_anchor.x<resume_pos.x-40.0,"meaningful released travel before a different forward physical catch")
	check(detached_goal_stable>=24 and float(rig.observation().cable.reserve)>2.95,"physically settled at original goal with reserve retained")
	print("SIDEJET CLEARANCE ",turn," cleared=",clear_results," wait=",wait_before_clear," resumed=",first_resume," resume_pose=",resume_pos," recast=",resume_hook," recast_pose=",recast_pos," anchor=",hook_anchor," final=",rig.centre()," stable=",detached_goal_stable)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake excludes autonomous goal")

func sample()->void:
	super.sample()
	var v:Dictionary=rig.observation()
	var p:Vector2=v.position
	var rec:Dictionary=session.get_cable_npc_decision(1)
	if turn<180 and rec.get("reason","")=="sidejet waits beside material shelf" and bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.velocity).length()<8.0:wait_before_clear+=1
	# A separate player's normal Workbench blast changes the game geometry;
	# the controller is never told about this fixture's timing or coordinates.
	# Radius 11 stays above the y230 deck. No direct body/pose mutation.
	if turn in [180,190,200]:
		bench.breakable.radius=11
		var accepted:bool=bench.breakable.blast(Vector2i({180:94,190:84,200:74}[turn],217))
		clear_results.append(int(controller.last_action.get("removed_cells",0)) if accepted else 0)
	if rec.get("reason","")=="sidejet resumes clear deck" and first_resume==0:
		first_resume=turn
		resume_pos=p
	if first_resume>0 and bool(v.rope_attached) and resume_hook==0:
		resume_hook=turn
		recast_pos=p
		hook_anchor=v.anchor
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9 and Vector2(v.velocity).length()<8:detached_goal_stable+=1
	else:detached_goal_stable=0