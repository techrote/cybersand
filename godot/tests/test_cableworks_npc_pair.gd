extends "res://tests/test_cableworks_play.gd"

var hauler: Node
var tri_goal := Vector2(94,187)
var haul_goal := Vector2(160,219)
var tri_config: Dictionary
var haul_config: Dictionary
var manual := false
var manual_tick := -1
var manual_pos := Vector2.ZERO
var manual_command_accepted := false
var handback := false
var reassigned := false
var group_roundtrip := false
var group_tick := -1
var group_clean := true
var post_manual_haul_steps := 0
var last_haul_decision := -1
var haul_generation := -1
var haul_at_manual := Vector2.ZERO
var haul_distance := 0.0
var haul_stable := 0
var haul_retargeted := false
var haul_initial_stable := 0
var tri_stable := 0
var tri_reassigned_stable := 0
var haul_second_start := Vector2.ZERO
var haul_second_distance := 0.0
var group_before: Dictionary

func exercise() -> void:
	if not check(session._rigs.size()==2,"two admitted actors in the same Workbench"): return
	hauler=session._rigs[session.slot_for_instance(2)]
	check(rig.rig_id==&"cw_trihex" and hauler.rig_id==&"cw_hauler","different native motor families")
	var shared: RID=controller.material._owner._space
	check(PhysicsServer2D.body_get_space(rig.bodies()[0].get_rid())==shared and PhysicsServer2D.body_get_space(hauler.bodies()[0].get_rid())==shared,"both actual rigid rigs and Play pieces share Rapier space")
	tri_config=session.workbench_configuration(1)
	tri_config.source="policy"
	tri_config.policy="external"
	tri_config.decision_ticks=3
	haul_config=session.workbench_configuration(2)
	haul_config.source="policy"
	haul_config.policy="external"
	haul_config.decision_ticks=3
	check(bench.set_actor_control(1,tri_config) and bench.set_actor_control(2,haul_config),"both independent real controller grants")
	check(session.set_cable_npc_goal(1,tri_goal) and session.set_cable_npc_goal(2,haul_goal),"distinct goals assigned")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	await until(func()->bool:return turn>=600 or not controller.active(),"concurrent native goals and ownership transitions",120000)
	controller.turn_finished.disconnect(sample)
	host.command={}
	check(manual and manual_command_accepted and handback and reassigned,"actual staged retake, ordinary human action and new grant")
	check(post_manual_haul_steps>10 and haul_distance>4.0 and haul_initial_stable>=24,"other actor continued and settled after manual retake")
	check(tri_reassigned_stable>=24,"new Trihex supported goal reached after handback")
	check(group_roundtrip and group_clean,"group source roundtrip must not resurrect a revoked goal or receipt")
	check(haul_retargeted and haul_second_distance>10.0 and haul_stable>=24,"Hauler completes newly assigned separate supported goal after group transaction")
	check(haul_generation==int(session.observation(session.slot_for_instance(2)).control_generation),"Trihex ownership never revoked Hauler command generation")
	check(controller.active() and rig.fault.is_empty() and hauler.fault.is_empty(),"both native rigs remain finite")
	print("CABLE NPC PAIR manual=",manual_tick," manual_pos=",manual_pos," group=",group_tick," group_clean=",group_clean," tri_stable=",tri_reassigned_stable," haul_dist=",haul_distance," haul_steps=",post_manual_haul_steps," haul_first=",haul_initial_stable," haul_second_distance=",haul_second_distance," haul_stable=",haul_stable," haul_pose=",hauler.centre())

func sample() -> void:
	turn+=1
	var t: Dictionary=rig.observation()
	var h: Dictionary=hauler.observation()
	var tr: Dictionary=session.get_cable_npc_decision(1)
	var hr: Dictionary=session.get_cable_npc_decision(2)
	var tv: Dictionary=session.observation(session.slot_for_instance(1))
	var hv: Dictionary=session.observation(session.slot_for_instance(2))
	var movement: Dictionary=t.player_movement
	if not manual and tr.get("air_stage",{}).get("phase","")=="lift" and movement.phase=="burst":
		manual=true
		manual_tick=turn
		manual_pos=t.position
		haul_at_manual=h.position
		haul_generation=int(hv.control_generation)
		var old_view: Dictionary=session.workbench_policy_observation(1)
		var stale_command: Dictionary=session.make_command(old_view,int(tv.last_sequence)+1,{"move":Vector2(0,-0.8)},9)
		var tr_rid: RID=rig.bodies()[0].get_rid()
		var hr_rid: RID=hauler.bodies()[0].get_rid()
		check(bench.pilot_instance(1),"ordinary Workbench Pilot inspected takes Trihex back mid-flight")
		check(session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,tri_goal),"manual source immediately excludes stale policy")
		check(not session.submit_workbench_policy(1,stale_command),"old issued policy command cannot drive manual actor")
		check(session.get_cable_npc_decision(2)==hr and int(session.observation(session.slot_for_instance(2)).control_generation)==haul_generation,"other actor retains exact receipt and generation")
		check(tr_rid==rig.bodies()[0].get_rid() and hr_rid==hauler.bodies()[0].get_rid() and rig.centre()==Vector2(t.position) and hauler.centre()==Vector2(h.position),"ownership change did not rebuild or teleport either rig")
		var ports: Dictionary={"q":false,"e":false,"s":false,"boost":false}
		manual_command_accepted=session.submit_workbench_action(1,{"move":Vector2(-0.4,0)},ports,false)
		host.command={"move":Vector2(-0.4,0)}
		print("CABLE PAIR RETAKE t",turn," tri=",t.position," hauler=",h.position," hseq=",hv.last_sequence)
	if manual:
		haul_distance=maxf(haul_distance,Vector2(h.position).distance_to(haul_at_manual))
		if not hr.is_empty() and int(hr.tick)>manual_tick and int(hr.tick)!=last_haul_decision:
			post_manual_haul_steps+=1
			last_haul_decision=int(hr.tick)
	if manual and not handback and turn>=manual_tick+16:
		host.command={}
		handback=bench.hand_back_pilot()
		check(handback and session.workbench_configuration(1).source=="policy" and session.get_cable_npc_decision(1).is_empty(),"ordinary hand-back restores producer but not retired destination")
		tri_goal=Vector2(48,219)
		reassigned=session.set_cable_npc_goal(1,tri_goal)
		check(reassigned,"explicit new local goal assigned after retake")
	if reassigned and not group_roundtrip:
		if int(movement.feet)>=2 and int(movement.claw)<0 and not t.rope_attached and Vector2(t.position).distance_to(tri_goal)<9 and Vector2(t.velocity).length()<5:
			tri_stable+=1
		else:tri_stable=0
		if tri_stable>=64:
			tri_reassigned_stable=tri_stable
			var prior: Dictionary=session.workbench_configuration(1)
			var exact_prior: Dictionary=session.get_cable_npc_decision(1)
			var refused: Dictionary=prior.duplicate(true)
			refused.enabled=false
			var stale: Array=[{"instance_id":1,"configuration":prior,"expected_configuration":refused}]
			check(not session.set_workbench_controls(stale,session.run_id,session.epoch) and session.get_cable_npc_decision(1)==exact_prior,"refused group does not retire goal")
			var cadence: Dictionary=prior.duplicate(true)
			cadence.decision_ticks=6
			check(session.set_workbench_controls([{"instance_id":1,"configuration":cadence,"expected_configuration":prior}],session.run_id,session.epoch) and session.get_cable_npc_decision(1)==exact_prior,"same-source group edit retains live goal")
			prior=cadence
			var human: Dictionary=prior.duplicate(true)
			human.source="human"
			group_before=session.get_cable_npc_decision(2)
			var taken: bool=session.set_workbench_controls([{"instance_id":1,"configuration":human,"expected_configuration":prior}],session.run_id,session.epoch)
			var restored: bool=session.set_workbench_controls([{"instance_id":1,"configuration":prior,"expected_configuration":human}],session.run_id,session.epoch)
			group_roundtrip=taken and restored
			group_tick=turn
			group_clean=session.get_cable_npc_decision(1).is_empty()
			check(group_roundtrip and session.get_cable_npc_decision(2)==group_before,"group API changes only selected actor")
			print("CABLE PAIR GROUP t",turn," clean=",group_clean," receipt=",session.get_cable_npc_decision(1))
	if group_roundtrip and turn>group_tick:
		group_clean=group_clean and session.get_cable_npc_decision(1).is_empty() and int(tv.lease_remaining)==0
	if bool(h.grounded) and not bool(h.rope_attached) and Vector2(h.position).distance_to(haul_goal)<9 and Vector2(h.velocity).length()<=8:
		haul_stable+=1
	else:haul_stable=0
	if not haul_retargeted and haul_stable>=64:
		haul_initial_stable=maxi(haul_initial_stable,haul_stable)
		if group_roundtrip:
			haul_second_start=h.position
			haul_goal=Vector2(140,219)
			haul_stable=0
			haul_retargeted=session.set_cable_npc_goal(2,haul_goal)
			check(haul_retargeted,"independent Hauler second supported goal")
	if haul_retargeted: haul_second_distance=maxf(haul_second_distance,Vector2(h.position).distance_to(haul_second_start))
	if turn%60==0:print("CABLE PAIR t",turn," T=",t.position," tri_receipt=",tr," H=",h.position," vel=",h.velocity," grounded=",h.grounded," haul_receipt=",hr)
