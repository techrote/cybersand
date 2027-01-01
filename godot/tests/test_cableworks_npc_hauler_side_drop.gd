extends "res://tests/test_cableworks_play.gd"

## The two admitted cases are the exact three-tick stock-side snag and
## live support loss. Mirror and six-tick switches are diagnostic only;
## both took different motion histories and did not enter this stage.
var mirror := "--cable-npc-mirror" in OS.get_cmdline_user_args()
var damage := "--side-drop-damage" in OS.get_cmdline_user_args()
var six_ticks := "--six-ticks" in OS.get_cmdline_user_args()
var goal := Vector2(864 if mirror else 160,219)
var lower_goal := Vector2(796 if mirror else 228,270)
var stable := 0
var lower := false
var lower_at := -1
var stage_start := -1
var approach_at := -1
var cleared_at := -1
var stage_point := Vector2.INF
var target_separate := true
var removed := 0
var damage_at := -1
var invalidated_at := -1
var approach_after_damage := false
var alternative_seen := false
var maximum_stage_cost := 0
var maximum_other_cost := 0
var stage_restarted := false

func exercise() -> void:
	if not check(rig.rig_id==&"cw_hauler","actual Hauler"): return
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=6 if six_ticks else 3
	check(session.set_workbench_control(1,config),"external grant")
	check(session.set_cable_npc_goal(1,goal),"first supported goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=970 or not controller.active(),"side drop and actual lower arrival",120000)
	controller.turn_finished.disconnect(sample)
	check(lower and controller.active() and rig.fault.is_empty(),"first settled goal then real finite motion")
	if damage:
		check(stage_start>0 and damage_at>stage_start and removed>0,"real lower support damage during the side lane")
		check(invalidated_at>damage_at and invalidated_at<=damage_at+12 and not approach_after_damage,"old lane promptly invalidated before any lower approach")
		check(alternative_seen and not stage_restarted,"ordinary alternate policy replaces invalid stage, without reusing old lane")
	else:
		check(stage_start>0 and stage_point.is_finite() and target_separate,"typed side lane distinct from public destination")
		check(approach_at>stage_start and cleared_at>approach_at and not stage_restarted,"native clearance, untethered lower approach and one-shot retirement")
		check(stable>=24,"actual lower deck settlement through endpoint")
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"manual reacquisition retires stage and goal")
	print("HAULER SIDE DROP mirror=",mirror," six=",six_ticks," damage=",damage," lower_t=",lower_at," start=",stage_start," approach=",approach_at," clear=",cleared_at," waypoint=",stage_point," invalidated=",invalidated_at," removed=",removed," alternate=",alternative_seen," stable=",stable," pose=",rig.centre()," max_stage_decision_us=",maximum_stage_cost," other_max_us=",maximum_other_cost)

func sample() -> void:
	turn+=1
	var v:Dictionary=rig.observation()
	var p:Vector2=v.position
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var target:Vector2=rec.get("target",goal)
	var stage:Dictionary=rec.get("air_stage",{})
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(target)<9 and Vector2(v.velocity).length()<=8: stable+=1
	else:stable=0
	if not lower and stable>=64:
		lower=true
		lower_at=turn
		goal=lower_goal
		stable=0
		check(session.set_cable_npc_goal(1,goal),"retarget after observed first dwell")
	if lower:
		var elapsed:int=int(session._decision_cost_usec[session.slot_for_instance(1)])
		if stage.get("kind","")=="hauler_side_drop" and stage.get("phase","") in ["drop","approach"]:
			maximum_stage_cost=maxi(maximum_stage_cost,elapsed)
			if stage_start<0:
				stage_start=turn
				stage_point=stage.waypoint
				print("HAULER SIDE STAGE t",turn," pose=",p," velocity=",v.velocity," waypoint=",stage_point)
			if cleared_at>0 or invalidated_at>0:stage_restarted=true
			target_separate=target_separate and target==goal and Vector2(stage.waypoint)==stage_point and stage_point!=goal
			if stage.phase=="approach" and approach_at<0:
				approach_at=turn
				if damage_at>0:approach_after_damage=true
				check(not v.rope_attached,"arrived physically through side lane without a hook")
				print("HAULER SIDE APPROACH t",turn," pose=",p," velocity=",v.velocity)
			if damage and damage_at<0 and stage.phase=="drop" and turn>=stage_start+6:
				damage_at=turn
				bench.breakable.radius=10
				check(bench.breakable.blast(Vector2i(int(goal.x),289)),"real Breakable blast while side drop is live")
				removed=int(controller.last_action.get("removed_cells",0))
				print("HAULER SIDE DAMAGE t",turn," pose=",p," removed=",removed)
		else:
			maximum_other_cost=maxi(maximum_other_cost,elapsed)
			if stage.get("outcome","")=="cleared" and cleared_at<0:
				cleared_at=turn
				print("HAULER SIDE CLEARED t",turn," pose=",p," velocity=",v.velocity)
			if stage.get("outcome","")=="invalidated" and invalidated_at<0:
				invalidated_at=turn
				print("HAULER SIDE INVALIDATED t",turn," pose=",p)
			if damage_at>0 and target!=goal and target.is_finite():alternative_seen=true
	if turn%60==0:print("HAULER SIDE t",turn," pose=",p," velocity=",v.velocity," stable=",stable," record=",rec)
