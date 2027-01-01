extends "res://tests/test_cableworks_play.gd"

# Real parked Winchbug occupies the Winchbug's offset goal and its nominal
# wait pocket. A local brake must not command the peer; when it receives
# its own departure grant, ordinary navigation toward the original goal
# resumes. This is not a scripted motor route or a pose-write fixture.
var goal:=Vector2(121,219)
var departure:=Vector2(58,219)
var other:Node
var hold_ticks:=0
var hold_best:=0
var min_gap:=INF
var parked_shift:=0.0
var parked_origin:=Vector2.INF
var clean_peer:=true
var same_bodies:=true
var first_rid:RID
var second_rid:RID
var vacated:=-1
var resumed:=-1
var a_stable:=0
var b_stable:=0
var retarget:=false

func exercise()->void:
	if not check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual Rapier physics"):
		return
	if not check(session._rigs.size()==2,"two actual authored rigs"):
		return
	other=session._rigs[session.slot_for_instance(2)]
	check(rig.rig_id==&"cw_winchbug" and other.rig_id==&"cw_winchbug","same native model roster")
	first_rid=rig.bodies()[0].get_rid()
	second_rid=other.bodies()[0].get_rid()
	check(PhysicsServer2D.body_get_space(first_rid)==PhysicsServer2D.body_get_space(second_rid),"shared collision space")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=1100 or not controller.active(),"real occupied pocket then departure",120000)
	controller.turn_finished.disconnect(sample)
	check(hold_best>=120 and min_gap>14.0,"remains in bounded physical hold rather than pushing into the peer")
	check(parked_shift<0.5 and clean_peer,"parked actor remains undisturbed and uncommanded")
	check(retarget and vacated>300 and resumed>=vacated and resumed<=vacated+9,"observed departure retires blocked wait promptly")
	check(a_stable>=24 and b_stable>=24,"both settle at independently requested destinations")
	check(same_bodies and controller.active() and rig.fault.is_empty() and other.fault.is_empty(),"same native bodies remain finite")
	for id:int in [1,2]:
		var cfg:Dictionary=session.workbench_configuration(id)
		cfg.source="human"
		check(session.set_workbench_control(id,cfg) and session.get_cable_npc_decision(id).is_empty(),"manual retake clears ordinary goal")
	print("PEER BLOCK RESULT hold=",hold_best," gap=",min_gap," parked_shift=",parked_shift," vacate=",vacated," resume=",resumed," a_stable=",a_stable," b_stable=",b_stable," final=",rig.centre(),";",other.centre())

func settled(view:Dictionary,destination:Vector2)->bool:
	return bool(view.grounded) and not bool(view.rope_attached) and Vector2(view.position).distance_to(destination)<9.0 and Vector2(view.velocity).length()<4.0

func grant(id:int,destination:Vector2)->bool:
	var cfg:Dictionary=session.workbench_configuration(id)
	cfg.source="policy"
	cfg.policy="external"
	cfg.decision_ticks=3
	return session.set_workbench_control(id,cfg) and session.set_cable_npc_goal(id,destination)

func sample()->void:
	turn+=1
	var a:Dictionary=rig.observation()
	var b:Dictionary=other.observation()
	var ra:Dictionary=session.get_cable_npc_decision(1)
	var rb:Dictionary=session.get_cable_npc_decision(2)
	var gap:=Vector2(a.position).distance_to(b.position)
	same_bodies=same_bodies and rig.bodies()[0].get_rid()==first_rid and other.bodies()[0].get_rid()==second_rid
	if turn==60:
		parked_origin=b.position
		var pocket:=goal+Vector2(signf(Vector2(a.position).x-goal.x)*20,0)
		check(bool(a.grounded) and bool(b.grounded) and Vector2(b.position).distance_to(goal)<=13.0 and Vector2(b.position).distance_to(pocket)<16.0 and Vector2(a.position).distance_to(goal)<=32.0,"actual parked peer occupies offset goal AND nominal wait pocket")
		check(grant(1,goal),"ordinary external goal grant")
	if turn>=60 and turn<=300:
		min_gap=minf(min_gap,gap)
		parked_shift=maxf(parked_shift,Vector2(b.position).distance_to(parked_origin))
		clean_peer=clean_peer and rb.is_empty()
		if ra.get("reason","")=="winchbug holds before occupied goal" and ra.get("target",Vector2.INF)==goal and int(ra.get("peer_wait_instance",-1))==2 and bool(a.grounded) and not bool(a.rope_attached) and Vector2(a.velocity).length()<4:
			hold_ticks+=1
			hold_best=maxi(hold_best,hold_ticks)
		else:hold_ticks=0
	if turn==300:
		retarget=grant(2,departure)
		check(retarget,"parked Winchbug receives independent departure")
	if retarget and vacated<0 and (not bool(b.grounded) or Vector2(b.position).distance_to(goal)>13.0):vacated=turn
	if vacated>0 and resumed<0 and ra.get("target",Vector2.INF)==goal and not ra.has("peer_wait_instance"):resumed=turn
	if retarget and settled(a,goal):a_stable+=1
	else:a_stable=0
	if retarget and settled(b,departure):b_stable+=1
	else:b_stable=0
	if turn%60==0:print("PEER BLOCK STEP ",turn," ",a.position," ",b.position," gap=",gap," hold=",hold_best," ",ra)
