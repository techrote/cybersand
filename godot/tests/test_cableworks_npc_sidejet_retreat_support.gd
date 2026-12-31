extends "res://tests/test_cableworks_npc_sidejet_shelf.gd"

# The initial shelf is identical to the known local avoidance fixture.
# In this arm the retreat deck itself changes; no observation injection.
var intact:bool="--intact-retreat" in OS.get_cmdline_user_args()
var retreat_removed:=0
var retreat_cut:=false
var falling_after:=0
var abandoned:=0
var later_hook:=0
var lost_observation:=0
var grounded_wait:=0
var post_cut_min_y:=INF
var post_cut_max_y:=-INF

func exercise()->void:
	if not check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D" and rig.rig_id==&"cw_sidejet","native Sidejet"):return
	rid=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"external original goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=420 or not controller.active(),"retreat support changes",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and same_body and kept_goal and rig.fault.is_empty(),"same native actor and original goal")
	check(damage and removed==302 and first_yield>60 and first_yield<90 and hooked and spent_jet,"same actual falling shelf")
	check(grounded_wait>=20,"initial supported wait precedes second edit")
	if intact:
		check(retreat_removed==0 and abandoned==0 and falling_after==0 and later_hook==0,"intact retreat remains waiting without inventing support loss")
	else:
		check(retreat_cut and retreat_removed>0 and falling_after>0 and lost_observation>0,"real terrain loss and unsupported falling observed")
		check(abandoned>180,"unsupported descending actor abandons obsolete retreat")
		check(later_hook>abandoned,"ordinary live catch after abandoned retreat")
	print("SIDEJET_RETREAT_RESULT ",JSON.stringify({"turn":turn,"intact":intact,"removed":retreat_removed,"falling":falling_after,"lost_observation":lost_observation,"abandoned":abandoned,"later_hook":later_hook,"grounded_wait":grounded_wait,"range_y":[post_cut_min_y,post_cut_max_y],"final":str(rig.centre())}))
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake excludes NPC goal")

func sample()->void:
	super.sample()
	var v:Dictionary=rig.observation()
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	var reason:String=rec.get("reason","")
	if turn>100 and turn<180 and reason=="sidejet waits beside material shelf" and bool(v.grounded) and not bool(v.rope_attached):
		grounded_wait+=1
	if turn==180 and not intact:
		bench.breakable.radius=12
		retreat_cut=bench.breakable.blast(Vector2i(128,234))
		retreat_removed=int(controller.last_action.get("removed_cells",0)) if retreat_cut else 0
		print("SIDEJET_RETREAT_CUT ",retreat_removed," pre-cut pose ",p)
	if turn>180:
		post_cut_min_y=minf(post_cut_min_y,p.y)
		post_cut_max_y=maxf(post_cut_max_y,p.y)
		if not bool(v.grounded) and Vector2(v.velocity).y>8.0:falling_after+=1
		if reason=="sidejet holds for shelf observation":lost_observation+=1
		if reason=="sidejet abandons lost retreat support" and abandoned==0:abandoned=turn
		if bool(v.rope_attached) and later_hook==0:later_hook=turn
	if turn%12==0 or turn in [180,181]:print("SIDEJET_RETREAT_STEP ",turn," ",p," ground=",v.grounded," velocity=",v.velocity," hook=",v.rope_attached," reason=",reason," stage=",rec.get("air_stage",{}))
