extends "res://tests/test_cableworks_play.gd"
# Real static-deck loss under a settled Pure Rope goal; original destination is retained.
var goal:=Vector2(128,219)
var intact:bool="--intact-goal" in OS.get_cmdline_user_args()
var previous_alt:=Vector2.INF
var stable_observation:=0
var generic_witness:=0
var misleading_receipts:=0
var exact_goal_stable:=0
var previous_receipt:=-1
var goal_receipt_count:=0
var requested_unchanged:=true
var body:RID
var initially_stable:=0
var cut_tick:=-1
var removed:=0
var first_alternate:=-1
var alternate:Vector2=Vector2.INF
var alt_stable:=0
var stale_settle:=0
var hook_ticks:=0
var min_y:=INF
var max_y:=-INF
var same:=true

func exercise()->void:
	if not check(rig.rig_id==&"cw_pure" and PhysicsServer2D.get_class()=="RapierPhysicsServer2D","actual native Pure Rope"):return
	body=rig.bodies()[0].get_rid()
	if host.paused:bench.toggle_pause()
	if not await until(func()->bool:return bool(rig.observation().get("grounded",false)),"settle on authored deck",30000):return
	var cfg:Dictionary=session.workbench_configuration(1)
	cfg.source="policy"
	cfg.policy="external"
	cfg.decision_ticks=3
	check(session.set_workbench_control(1,cfg) and session.set_cable_npc_goal(1,goal),"ordinary external goal")
	controller.turn_finished.connect(sample)
	await until(func()->bool:return turn>=1100 or not controller.active(),"live destination floor damage",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and same and rig.fault.is_empty(),"same live finite body")
	if intact:
		check(cut_tick<0 and removed==0 and first_alternate<0,"intact control never reports lost goal")
		check(exact_goal_stable>=24,"intact control stays at original goal")
	else:
		check(cut_tick>0 and removed>0,"actual original floor removed after physical arrival")
		check(first_alternate>cut_tick and first_alternate<=cut_tick+12,"lost exact floor observed promptly")
		check(stale_settle<=6,"no stale exact-goal settled receipt after support loss")
		check(alt_stable>=24,"stable actual alternate support reached")
		check(generic_witness>0 and misleading_receipts==0,"generic cast/reel receipt names the live alternate, not obsolete original")
	check(goal_receipt_count>0 and requested_unchanged,"every live decision retains separately identified requested goal")
	var panel:Variant=load("res://scripts/workbench_actor_panel.gd").new()
	panel.hide()
	bench.add_child(panel)
	panel.mount(bench)
	panel.refresh(true)
	var note:String=panel._cable_goal_note.text
	check(note.contains("target:") and (not intact and note.contains("goal: "+str(goal)) or intact and not note.contains("goal:")),"actual inspector note distinguishes a fallback from the original goal")
	print("DECK LOSS INSPECTOR ",note)
	panel.queue_free()
	print("DECK LOSS RESULT ",JSON.stringify({"turn":turn,"cut_tick":cut_tick,"removed":removed,"first_alternate":first_alternate,"alt":str(alternate),"alt_stable":alt_stable,"stale_settle":stale_settle,"hook_ticks":hook_ticks,"intact":intact,"exact_stable":exact_goal_stable,"generic_witness":generic_witness,"misleading_receipts":misleading_receipts,"y":null if intact else [min_y,max_y],"final":str(rig.centre())}))
	cfg.source="human"
	check(session.set_workbench_control(1,cfg) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake cannot retain old NPC producer")

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var r:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	var speed:=Vector2(v.velocity).length()
	same=same and rig.bodies()[0].get_rid()==body
	if not r.is_empty():
		goal_receipt_count+=1
		requested_unchanged=requested_unchanged and r.get("requested_goal",Vector2.INF)==goal
		if intact and r.get("target",goal)!=goal and first_alternate<0:
			first_alternate=turn
	if cut_tick<0:
		if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9.0 and speed<4.0:
			initially_stable+=1
		else:initially_stable=0
		exact_goal_stable=initially_stable
		if not intact and initially_stable>=72:
			var landing:Dictionary=rig.cable_npc_landing(goal)
			if check(not landing.is_empty() and not landing.has("alternate"),"exact goal initially has real floor"):
				bench.breakable.radius=9
				if bench.breakable.blast(Vector2i(int(goal.x),int(roundf(float(landing.floor_y)))+1)):
					removed=int(controller.last_action.get("removed_cells",0))
					cut_tick=turn
					print("DECK LOSS CUT ",turn," removed ",removed," floor ",landing," pose ",p)
	else:
		var landing:Dictionary=rig.cable_npc_landing(goal)
		var t:Vector2=r.get("target",goal)
		var observed:Vector2=landing.get("alternate",Vector2.INF)
		if observed.is_finite() and observed==previous_alt:
			stable_observation+=1
		else:stable_observation=0
		previous_alt=observed
		var receipt_tick:int=r.get("tick",-1)
		if observed.is_finite() and stable_observation>=3 and receipt_tick!=previous_receipt and r.get("reason","") in ["cast at live support","pump and reel","release on forward momentum","reset cast after loss","approach / recover","goal nearby"]:
			generic_witness+=1
			if t!=observed:
				misleading_receipts+=1
				print("DECK LOSS MISLEADING ",turn," observed ",observed," receipt ",r)
		previous_receipt=receipt_tick
		if t!=goal and first_alternate<0:
			first_alternate=turn
			alternate=t
		if t!=goal and bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(t)<9 and speed<4.0:
			alt_stable+=1
		else:alt_stable=0
		if landing.has("alternate") and r.get("reason","")=="settled on goal support" and t==goal:stale_settle+=1
		if bool(v.rope_attached):hook_ticks+=1
		min_y=minf(min_y,p.y)
		max_y=maxf(max_y,p.y)
	if turn%60==0:print("DECK LOSS STEP ",turn," ",p," g=",v.grounded," hook=",v.rope_attached," receipt=",r)
