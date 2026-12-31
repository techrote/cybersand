extends "res://tests/test_cableworks_npc_sidejet_shelf.gd"

# Actual authored Sidejet, same goal and original 302-cell native shelf cut.
# A partial player clearance must not be treated as a clear route merely
# because material changed. The matched delayed-final arm removes the
# remaining obstruction much later using ordinary Breakable actions.
var partial_only:bool="--partial-only" in OS.get_cmdline_user_args()
var partial_removed:=0
var later_removed:Array[int]=[]
var stable_wait_after_partial:=0
var no_premature_resume:=true
var resume_turn:=0
var resume_pos:=Vector2.INF
var recast_turn:=0
var recast_pos:=Vector2.INF
var recast_anchor:=Vector2.INF
var detached_goal_stable:=0
var remained_supported:=true

func exercise()->void:
	if not check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D" and rig.rig_id==&"cw_sidejet","actual native Sidejet with Rapier"):return
	rid=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"original external goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=(650 if partial_only else 900) or not controller.active(),"partial then delayed actual material clearance",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and kept_goal and same_body and rig.fault.is_empty(),"same live actor and original goal")
	check(damage and removed==302 and first_yield>60 and first_yield<90 and hooked and spent_jet,"matched real falling shelf and ordinary hook/jet")
	check(partial_removed>0 and stable_wait_after_partial>=48 and no_premature_resume,"real partial clearance leaves obstruction and guarded detached wait")
	if partial_only:
		check(later_removed.is_empty() and resume_turn==0 and recast_turn==0 and detached_goal_stable==0 and remained_supported,"partial-only negative never invents clearance or arrival")
	else:
		check(later_removed.size()==2 and later_removed[0]>0 and later_removed[1]>0,"two delayed ordinary edits reduce remaining shelf material")
		check(resume_turn>300 and resume_turn<420 and resume_pos.x>120.0,"resume only after later actual clearance observes static deck")
		check(recast_turn>resume_turn+24 and recast_pos.x<resume_pos.x-16.0 and recast_anchor.x<resume_pos.x-40.0,"meaningful released travel before different live catch")
		check(detached_goal_stable>=24 and float(rig.observation().cable.reserve)>2.95,"settled original goal and jet reserve")
	print("SIDEJET_DELAYED_RESULT ",JSON.stringify({"turn":turn,"partial_only":partial_only,"partial_removed":partial_removed,"later_removed":later_removed,"stable_wait_after_partial":stable_wait_after_partial,"no_premature_resume":no_premature_resume,"yield":first_yield,"resume":resume_turn,"resume_pos":str(resume_pos),"recast":recast_turn,"recast_pos":str(recast_pos),"anchor":str(recast_anchor),"final":str(rig.centre()),"stable_goal":detached_goal_stable}))
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake clears receipt and excludes external goal")
	check(session.submit_workbench_action(1,{"move":Vector2.ZERO,"aim":Vector2.UP,"primary":false},{"q":false,"e":false,"s":false,"boost":false},false) and session.get_cable_npc_decision(1).is_empty(),"ordinary manual lease accepts input after retake")

func sample()->void:
	super.sample()
	var v:Dictionary=rig.observation()
	var p:Vector2=v.position
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var reason:String=rec.get("reason","")
	if turn==180:
		bench.breakable.radius=11
		var accepted:bool=bench.breakable.blast(Vector2i(94,217))
		partial_removed=int(controller.last_action.get("removed_cells",0)) if accepted else 0
		print("SIDEJET_DELAYED_PARTIAL ",partial_removed)
	if turn>180 and (turn<300 or partial_only):
		if reason=="sidejet waits beside material shelf" and bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.velocity).length()<8.0:
			stable_wait_after_partial+=1
		no_premature_resume=no_premature_resume and reason!="sidejet resumes clear deck" and not bool(v.rope_attached) and p.distance_to(goal)>9.0
		remained_supported=remained_supported and bool(v.grounded)
	if not partial_only and turn in [300,310]:
		bench.breakable.radius=11
		var accepted:bool=bench.breakable.blast(Vector2i(84 if turn==300 else 74,217))
		later_removed.append(int(controller.last_action.get("removed_cells",0)) if accepted else 0)
		print("SIDEJET_DELAYED_FINAL ",turn," removed=",later_removed.back())
	if reason=="sidejet resumes clear deck" and resume_turn==0:
		resume_turn=turn
		resume_pos=p
	if resume_turn>0 and bool(v.rope_attached) and recast_turn==0:
		recast_turn=turn
		recast_pos=p
		recast_anchor=v.anchor
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9.0 and Vector2(v.velocity).length()<8.0:detached_goal_stable+=1
	else:detached_goal_stable=0
	if turn%60==0:print("SIDEJET_DELAYED t",turn," pose=",p," velocity=",v.velocity," ground=",v.grounded," rope=",v.rope_attached," reason=",reason," reserve=",v.cable.reserve)

