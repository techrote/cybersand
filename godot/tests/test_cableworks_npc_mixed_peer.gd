extends "res://tests/test_cableworks_play.gd"

var other:Node
var simultaneous:bool="--mixed-active" in OS.get_cmdline_user_args()
var unexpected_mixed_wait:=false
var parked_origin:=Vector2.ZERO
var parked_shift:=0.0
var parked_receipt_clean:=true
var goal:=Vector2(150,219)
var departure:=Vector2(228,270)
var retarget:=false
var first_stable:=0
var second_stable:=0
var waiting:=0
var longest_wait:=0
var min_gap:=INF
var vacated:=-1
var resumed:=-1
var same_rids:=true
var first_rid:RID
var second_rid:RID
var peer_candidate_samples:=0
var peer_hold_samples:=0
var peer_hold_max:=0
var peer_hold_run:=0
var genuine_nonpeer_hook:=false

func exercise()->void:
	if not check(session._rigs.size()==2,"two peers in same scene"):return
	other=session._rigs[session.slot_for_instance(2)]
	check(rig.rig_id==&"cw_winchbug" and other.rig_id==&"cw_hauler","actual peer motors")
	first_rid=rig.bodies()[0].get_rid()
	second_rid=other.bodies()[0].get_rid()
	check(PhysicsServer2D.body_get_space(first_rid)==PhysicsServer2D.body_get_space(second_rid),"actual shared space")
	if simultaneous:
		for id in [1,2]:
			var cfg:Dictionary=session.workbench_configuration(id)
			cfg.source="policy"
			cfg.policy="external"
			cfg.decision_ticks=3
			check(session.set_workbench_control(id,cfg) and session.set_cable_npc_goal(id,goal),"two simultaneous distinct policy grants")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=1100 or not controller.active(),"real parked mixed-rig goal and release",120000)
	controller.turn_finished.disconnect(sample)
	if simultaneous:
		check(not unexpected_mixed_wait and longest_wait==0,"no parked-peer claim over an already active Hauler")
	else:
		check(longest_wait>=120 and min_gap>14.0,"occupied goal waits physically on local support without repeated peer impacts")
		check(parked_shift<0.5 and parked_receipt_clean,"parked peer remains undisturbed and uncommanded before its own grant")
		check(not session.get_cable_npc_decision(1).has("peer_wait_instance"),"mixed wait receipt retires when physical occupancy clears")
	if simultaneous:
		# The active Hauler need not occupy the nominal shared goal at the
		# reassignment turn. Require its independent new destination instead.
		check(retarget and session.get_cable_npc_decision(2).get("target",Vector2.INF)==departure,"active Hauler receives and retains independent departure")
	else:
		check(retarget and vacated>300 and resumed>=vacated and resumed<=vacated+9,"normal reassignment frees original goal and waiter resumes promptly")
	check(first_stable>=24 and second_stable>=24,"both physically settled on separate original and departure goals")
	if simultaneous:
		check(peer_candidate_samples>0,"actual moving peer obscures a previously eligible cast ray")
		check(peer_hold_max<=6 and genuine_nonpeer_hook,"ordinary support still used and peer long rope cannot persist")
	check(same_rids and controller.active() and rig.fault.is_empty() and other.fault.is_empty(),"same native bodies remain finite")
	for id in [1,2]:
		var cfg:Dictionary=session.workbench_configuration(id)
		cfg.source="human"
		check(session.set_workbench_control(id,cfg) and session.get_cable_npc_decision(id).is_empty(),"manual retake retires each goal")
	print("PEER ANCHORS blocked_samples=",peer_candidate_samples," peer_hold_samples=",peer_hold_samples," max=",peer_hold_max," nonpeer_hook=",genuine_nonpeer_hook)
	print("PEER END min_gap=",min_gap," wait=",longest_wait," parked_shift=",parked_shift," vacated=",vacated," resumed=",resumed," first_stable=",first_stable," second_stable=",second_stable," body1=",rig.centre()," body2=",other.centre())

func settled(v:Dictionary,destination:Vector2)->bool:
	return bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(destination)<9 and Vector2(v.velocity).length()<4

func sample()->void:
	turn+=1
	var a:Dictionary=rig.observation()
	var b:Dictionary=other.observation()
	var ra:Dictionary=session.get_cable_npc_decision(1)
	var rb:Dictionary=session.get_cable_npc_decision(2)
	var gap:=Vector2(a.position).distance_to(b.position)
	if simultaneous:
		var held_peer:=false
		for pair: Array in [[rig,other],[other,rig]]:
			var actor:Node=pair[0]
			var peer:Node=pair[1]
			var peer_rids:Array[RID]=[]
			for body:RigidBody2D in peer.bodies(): peer_rids.append(body.get_rid())
			if actor.cable_npc_anchors().size()>actor.cable_npc_anchors(peer_rids).size(): peer_candidate_samples+=1
			var held:RigidBody2D=actor.held_body()
			if actor.observation().rope_attached:
				if is_instance_valid(held) and held.get_rid() in peer_rids: held_peer=true
				else: genuine_nonpeer_hook=true
		if held_peer:
			peer_hold_samples+=1
			peer_hold_run+=1
			peer_hold_max=maxi(peer_hold_max,peer_hold_run)
		else:peer_hold_run=0
	min_gap=minf(min_gap,gap)
	same_rids=same_rids and rig.bodies()[0].get_rid()==first_rid and other.bodies()[0].get_rid()==second_rid
	if simultaneous and ra.has("peer_wait_instance"):unexpected_mixed_wait=true
	if not simultaneous and turn>=60 and turn<=300:
		if turn==60:parked_origin=b.position
		parked_shift=maxf(parked_shift,Vector2(b.position).distance_to(parked_origin))
		parked_receipt_clean=parked_receipt_clean and rb.is_empty()
	if not simultaneous and turn==60:
		var cfg:Dictionary=session.workbench_configuration(1)
		cfg.source="policy"
		cfg.policy="external"
		cfg.decision_ticks=3
		check(session.set_workbench_control(1,cfg) and session.set_cable_npc_goal(1,goal),"Winchbug assigned while Hauler physically parked")
	if not retarget and bool(b.grounded) and Vector2(b.position).distance_to(goal)<13.0 and Vector2(b.velocity).length()<4.0 and int(ra.get("peer_wait_instance",-1))==2 and ra.get("reason","")=="winchbug waits for occupied goal" and settled(a,Vector2(ra.target)) and gap>14.0:
		waiting+=1
		longest_wait=maxi(longest_wait,waiting)
	else:waiting=0
	if turn==300:
		var cfg:Dictionary=session.workbench_configuration(2)
		cfg.source="policy"
		cfg.policy="external"
		cfg.decision_ticks=3
		retarget=session.set_workbench_control(2,cfg) and session.set_cable_npc_goal(2,departure)
		check(retarget,"Hauler receives independent departure grant")
		print("PEER RETARGET ",retarget)
	if retarget and vacated<0 and (not bool(b.grounded) or Vector2(b.position).distance_to(goal)>13):vacated=turn
	if vacated>0 and resumed<0 and ra.get("target",Vector2.INF)==goal:resumed=turn
	if retarget and settled(b,departure):first_stable+=1
	else:first_stable=0
	if retarget and settled(a,goal):second_stable+=1
	else:second_stable=0
	if turn%60==0:print("PEER t",turn," a=",a.position," b=",b.position," gap=",gap," wait=",waiting," receipt1=",ra," receipt2=",rb)
