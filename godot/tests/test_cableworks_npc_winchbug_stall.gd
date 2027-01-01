extends "res://tests/test_cableworks_play.gd"

# Same destination and real terrain cut in candidate and prior policy.
# The controller alone decides every release, walk, rehook and brace.
var goal := Vector2(48,219)
var stable := 0
var min_dist := INF
var hook := Vector2.INF
var cut := false
var removed := 0
var rep := 0
var first_recovery := -1
var stale_anchor := Vector2.INF
var recast := Vector2.INF
var former_anchor := Vector2.INF
var had_release := false
var retained_goal := true
var same_body := true
var airborne_brace := false
var rid: RID

func exercise() -> void:
	if not check(rig.rig_id==&"cw_winchbug","actual Winchbug"): return
	rid=rig.bodies()[0].get_rid()

	var config: Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"external original goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=1100 or not controller.active(),"real Winchbug long traversal",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and rig.fault.is_empty() and same_body,"same native actor stays active")
	check(cut and removed>0 and hook.is_finite(),"actual initial catch and real material removal")
	check(retained_goal and not airborne_brace,"original goal retained; never braces unsupported")
	check(first_recovery>90 and had_release and stale_anchor.is_finite() and recast.is_finite() and recast.x<stale_anchor.x-7,"normal release then different forward live anchor after short snag")
	check(stable>=24,"original target physically settled throughout endpoint")
	print("STALL END ",turn," p=",rig.centre()," min=",min_dist," stable=",stable," damage=",removed," recover=",rep," first=",first_recovery," stale=",stale_anchor," recast=",recast)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"human retake retires receipt")

func sample() -> void:
	turn+=1
	var view: Dictionary=rig.observation()
	var rec: Dictionary=session.get_cable_npc_decision(1)
	var p: Vector2=view.position
	min_dist=minf(min_dist,p.distance_to(goal))
	# Native collision cover has published by the first dozen turns.
	# A distant valid lower/right deck is not proof of the local corridor.
	if turn==12:
		var lower:=Vector2(228,270)
		var across:=Vector2(280,210)
		var near:=Vector2(p.x,219)
		var low:Dictionary=rig.cable_npc_landing(lower)
		var right:Dictionary=rig.cable_npc_landing(across)
		var same:Dictionary=rig.cable_npc_landing(near)
		var forward:Dictionary=rig.cable_npc_landing(goal)
		print("STALL LIVE CONTROL ",low," ",right," ",same," ",forward)
		check(not low.is_empty() and float(low.floor_y)-p.y>40 and not rig.cable_npc_winchbug_advance(lower,low),"real lower deck cannot authorize unsupported local advance")
		check(not right.is_empty() and not rig.cable_npc_winchbug_advance(across,right),"real farther deck across unsupported edge cannot authorize advance")
		check(not same.is_empty() and not rig.cable_npc_winchbug_advance(near,same),"stationary supported target never acquires local advance")
		check(not forward.is_empty() and rig.cable_npc_winchbug_advance(goal,forward),"actual same-floor corridor admits local advance")
	retained_goal=retained_goal and rec.get("target",goal)==goal
	same_body=same_body and rig.bodies()[0].get_rid()==rid
	airborne_brace=airborne_brace or (bool(view.cable.braced) and not bool(view.grounded))
	if bool(view.grounded) and not bool(view.rope_attached) and p.distance_to(goal)<=9 and Vector2(view.velocity).length()<8:stable+=1
	else:stable=0
	if str(rec.get("reason","")).contains("stall"):
		rep+=1
		if first_recovery<0:
			first_recovery=turn
			stale_anchor=former_anchor
		if not bool(view.rope_attached):had_release=true
	if had_release and not recast.is_finite() and bool(view.rope_attached):recast=view.anchor
	if bool(view.rope_attached):
		former_anchor=view.anchor
		if not hook.is_finite():hook=view.anchor
	if turn==90 and hook.is_finite():
		bench.breakable.radius=12
		cut=bench.breakable.blast(Vector2i(hook.round()))
		removed=int(controller.last_action.get("removed_cells",0))
		print("STALL CUT ",hook," removed=",removed)
	if turn%60==0:print("STALL t",turn," p=",p," velocity=",view.velocity," grounded=",view.grounded," hook=",view.anchor," payout=",view.cable.payout," record=",rec)
