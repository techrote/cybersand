extends "res://tests/test_cableworks_play.gd"

var other:Node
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

func exercise()->void:
	if not check(session._rigs.size()==2,"two peers in same scene"):return
	other=session._rigs[session.slot_for_instance(2)]
	check(rig.rig_id==&"cw_winchbug" and other.rig_id==&"cw_winchbug","actual peer motors")
	first_rid=rig.bodies()[0].get_rid()
	second_rid=other.bodies()[0].get_rid()
	check(PhysicsServer2D.body_get_space(first_rid)==PhysicsServer2D.body_get_space(second_rid),"actual shared space")
	for id in [1,2]:
		var cfg:Dictionary=session.workbench_configuration(id)
		cfg.source="policy"
		cfg.policy="external"
		cfg.decision_ticks=3
		check(session.set_workbench_control(id,cfg) and session.set_cable_npc_goal(id,goal),"actual peer goal grant")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=900 or not controller.active(),"real shared goal, wait and departure",120000)
	controller.turn_finished.disconnect(sample)
	check(longest_wait>=120 and min_gap>14.0,"occupied goal waits physically on local support without repeated peer impacts")
	check(retarget and vacated>300 and resumed>=vacated and resumed<=vacated+9,"normal reassignment frees original goal and waiter resumes promptly")
	check(first_stable>=24 and second_stable>=24,"both physically settled on separate original and departure goals")
	check(same_rids and controller.active() and rig.fault.is_empty() and other.fault.is_empty(),"same native bodies remain finite")
	for id in [1,2]:
		var cfg:Dictionary=session.workbench_configuration(id)
		cfg.source="human"
		check(session.set_workbench_control(id,cfg) and session.get_cable_npc_decision(id).is_empty(),"manual retake retires each goal")
	print("PEER END min_gap=",min_gap," wait=",longest_wait," vacated=",vacated," resumed=",resumed," first_stable=",first_stable," second_stable=",second_stable," body1=",rig.centre()," body2=",other.centre())

func settled(v:Dictionary,destination:Vector2)->bool:
	return bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(destination)<9 and Vector2(v.velocity).length()<4

func sample()->void:
	turn+=1
	var a:Dictionary=rig.observation()
	var b:Dictionary=other.observation()
	var ra:Dictionary=session.get_cable_npc_decision(1)
	var rb:Dictionary=session.get_cable_npc_decision(2)
	var gap:=Vector2(a.position).distance_to(b.position)
	min_gap=minf(min_gap,gap)
	same_rids=same_rids and rig.bodies()[0].get_rid()==first_rid and other.bodies()[0].get_rid()==second_rid
	if not retarget and settled(a,goal) and rb.get("reason","")=="winchbug waits for occupied goal" and settled(b,Vector2(rb.target)) and gap>14.0:
		waiting+=1
		longest_wait=maxi(longest_wait,waiting)
	else:waiting=0
	if turn==300:
		retarget=session.set_cable_npc_goal(1,departure)
		print("PEER RETARGET ",retarget)
	if retarget and vacated<0 and (not bool(a.grounded) or Vector2(a.position).distance_to(goal)>13):vacated=turn
	if vacated>0 and resumed<0 and rb.get("target",Vector2.INF)==goal:resumed=turn
	if retarget and settled(a,departure):first_stable+=1
	else:first_stable=0
	if retarget and settled(b,goal):second_stable+=1
	else:second_stable=0
	if turn%60==0:print("PEER t",turn," a=",a.position," b=",b.position," gap=",gap," wait=",waiting," receipt1=",ra," receipt2=",rb)
