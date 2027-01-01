extends "res://tests/test_cableworks_play.gd"

var damage := "--underside-floor-loss" in OS.get_cmdline_user_args()
var goal := Vector2(864,219)
var lower_goal := Vector2(796,270)
var stable := 0
var lower := false
var lower_at := -1
var first_eligible := -1
var release_at := -1
var airborne_at := -1
var lower_at_contact := -1
var damage_at := -1
var removed := 0
var alternate_at := -1
var release_after_damage := false
var observed_copy := false
var observed_position := Vector2.ZERO
var observed_contact_y := INF
var observed_floor_y := INF
var control_generation := -1
var body_rid: RID
var same_owner := true
var old_goal_retired := false
var release_count := 0
var maximum_release_cost := 0
var prior_eligible := false

func exercise() -> void:
	if not check(rig.rig_id==&"cw_hauler","actual Hauler"):return
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config),"external grant")
	check(session.set_cable_npc_goal(1,goal),"first supported goal")
	body_rid=rig.bodies()[0].get_rid()
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=970 or (damage and damage_at>0 and turn>=damage_at+120) or not controller.active(),"mirrored underside release and actual arrival",120000)
	controller.turn_finished.disconnect(sample)
	check(lower and same_owner and controller.active() and rig.fault.is_empty(),"same unmodified native actor and policy authority")
	check(first_eligible>0 and observed_copy and observed_contact_y<observed_position.y-2 and observed_floor_y-observed_position.y>20,"true above-hull contact and matching copied shaft observation")
	if damage:
		check(damage_at>0 and removed>0,"real nominal floor damage before aged release")
		check(release_at<0 and not release_after_damage and alternate_at>damage_at,"missing nominal support never authorizes underside release; alternate observed")
	else:
		check(release_at>=first_eligible and release_at-first_eligible<=60 and release_count>0 and release_count<=24,"one bounded release after stale short catch evidence")
		check(airborne_at>release_at and lower_at_contact>airborne_at,"real gravity descent and actual lower-floor contact")
		check(stable>=24,"actual supported lower goal remains settled through endpoint")
	config.source="human"
	old_goal_retired=session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty()
	check(old_goal_retired,"ordinary retake retires old policy goal")
	print("HAULER UNDERSIDE damage=",damage," lower_t=",lower_at," observed=",first_eligible," released=",release_at," airborne=",airborne_at," lower_contact=",lower_at_contact," release_samples=",release_count," damage_at=",damage_at," removed=",removed," alternate=",alternate_at," stable=",stable," pose=",rig.centre()," max_release_decision_us=",maximum_release_cost)

func sample() -> void:
	turn+=1
	var v:Dictionary=rig.observation()
	var p:Vector2=v.position
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var target:Vector2=rec.get("target",goal)
	var generation: int=int(session.observation(session.slot_for_instance(1)).control_generation)
	# Ordinary Play resume revokes paused authority. Measure ongoing
	# generation only from the first actual native turn after it.
	if control_generation<0: control_generation=generation
	same_owner=same_owner and rig.bodies()[0].get_rid()==body_rid and (damage or generation==control_generation) and session.workbench_configuration(1).source=="policy"
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(target)<9 and Vector2(v.velocity).length()<=8:stable+=1
	else:stable=0
	if not lower and stable>=64:
		lower=true
		lower_at=turn
		goal=lower_goal
		stable=0
		check(session.set_cable_npc_goal(1,goal),"retarget after observed first dwell")
	if lower:
		var landing:Dictionary=rig.cable_npc_landing(goal)
		var contact_y:float=float(landing.get("contact_y",INF))
		var actual_contact:float=float(Vector2(rig._support.get("position",Vector2.INF)).y)
		var eligible:bool=v.grounded and v.rope_attached and float(v.cable.payout)<=12 and Vector2(v.velocity).length()<8 and actual_contact<p.y-2 and not landing.is_empty() and not landing.has("alternate") and bool(landing.get("drop_clear",false)) and float(landing.get("floor_y",0.0))-p.y>20
		if first_eligible<0 and eligible:
			first_eligible=turn
			observed_position=p
			observed_contact_y=actual_contact
			observed_floor_y=float(landing.floor_y)
			observed_copy=absf(contact_y-actual_contact)<0.001
			print("HAULER UNDERSIDE OBSERVED t",turn," pose=",p," contact_y=",actual_contact," floor=",observed_floor_y," anchor=",v.anchor," payout=",v.cable.payout," record=",rec)
		if damage and damage_at<0 and eligible and rec.get("reason","")=="pump and reel" and turn>=370:
			damage_at=turn
			bench.breakable.radius=10
			check(bench.breakable.blast(Vector2i(int(goal.x),289)),"actual Breakable edit during nominal hanging contact")
			removed=int(controller.last_action.get("removed_cells",0))
			print("HAULER UNDERSIDE DAMAGE t",turn," pose=",p," removed=",removed)
		if rec.get("reason","")=="hauler releases grounded shaft catch":
			release_count+=1
			maximum_release_cost=maxi(maximum_release_cost,int(session._decision_cost_usec[session.slot_for_instance(1)]))
			if damage_at>0:release_after_damage=true
			if release_at<0:
				release_at=turn
				check(prior_eligible or eligible,"released action follows actual eligible contact")
				check(target==goal and not rec.has("air_stage"),"direct release has no fabricated intermediate target")
				print("HAULER UNDERSIDE RELEASE t",turn," pose=",p," velocity=",v.velocity," payout=",v.cable.payout)
		if release_at>0 and airborne_at<0 and not v.rope_attached and not v.grounded and Vector2(v.velocity).y>10:
			airborne_at=turn
			print("HAULER UNDERSIDE FALL t",turn," pose=",p," velocity=",v.velocity)
		if airborne_at>0 and lower_at_contact<0 and v.grounded and not v.rope_attached and actual_contact>p.y and absf(actual_contact-284.0)<1.0:
			lower_at_contact=turn
			print("HAULER UNDERSIDE LANDED t",turn," pose=",p," contact=",actual_contact)
		if damage_at>0 and target!=goal and target.is_finite() and alternate_at<0:alternate_at=turn
		prior_eligible=eligible
	if turn%60==0:print("HAULER UNDER t",turn," pose=",p," velocity=",v.velocity," stable=",stable," record=",rec)
