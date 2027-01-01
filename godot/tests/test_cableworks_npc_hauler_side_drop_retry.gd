extends "res://tests/test_cableworks_play.gd"

# A real temporary collision floor interrupts the previously verified
# Hauler side-drop affordance before its first attempt. No synthetic input.
var goal:=Vector2(160,219)
var lower_goal:=Vector2(228,270)
var stable:=0
var lower:=false
var lower_at:=-1
var keep_blocker:bool=OS.get_cmdline_user_args().has("--keep-blocker")
var blocker:StaticBody2D
var blocked_at:=-1
var opened_at:=-1
var rejected_at:=-1
var staged_at:=-1
var approach_at:=-1
var released_while_blocked:=false
var goal_retained:=true
var body:RID
var peak_y:=-INF

func exercise()->void:
	if not check(rig.rig_id==&"cw_hauler","actual Hauler"):return
	body=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"initial actual goal lease")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=1100 or not controller.active(),"side column reopening",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and rig.fault.is_empty() and rig.bodies()[0].get_rid()==body,"same native actor remains active")
	check(lower and goal_retained and blocked_at>0 and rejected_at>blocked_at,"real lower request and rejected blocked column")
	check(not released_while_blocked,"no side-drop commitment while lane blocked")
	if keep_blocker:
		check(staged_at<0 and approach_at<0,"persistent obstruction never admits staged side drop")
	else:
		check(opened_at>rejected_at and staged_at>opened_at and staged_at<=opened_at+96,"freshly cleared corridor admits bounded retry")
		check(approach_at>staged_at and peak_y>=260.0,"ordinary released shaft movement visibly descends")
		check(stable>=24,"settled at original lower goal")
	print("HAULER RETRY keep=",keep_blocker," block=",blocked_at," reject=",rejected_at," open=",opened_at," stage=",staged_at," approach=",approach_at," max_y=",peak_y," stable=",stable," final=",rig.centre())
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"manual retake clears lease")
	if is_instance_valid(blocker):blocker.queue_free()

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	var target:Vector2=rec.get("target",goal)
	var stage:Dictionary=rec.get("air_stage",{})
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(target)<9 and Vector2(v.velocity).length()<=8:stable+=1
	else:stable=0
	if not lower and stable>=64:
		lower=true
		lower_at=turn
		goal=lower_goal
		stable=0
		check(session.set_cable_npc_goal(1,goal),"retarget after actual initial dwell")
	if not lower or turn<=lower_at+3:return
	goal_retained=goal_retained and target==goal
	if turn==448:
		blocker=StaticBody2D.new()
		blocker.collision_layer=rig.TERRAIN_MASK
		blocker.collision_mask=0
		blocker.position=Vector2(236,207)
		var shape:=RectangleShape2D.new()
		shape.size=Vector2(64,2)
		var col:=CollisionShape2D.new()
		col.shape=shape
		blocker.add_child(col)
		rig.get_parent().add_child(blocker)
		blocked_at=turn
	if stage.get("kind","")=="hauler_side_drop":
		if stage.get("outcome","")=="no_clear_column" and rejected_at<0:rejected_at=turn
		if stage.get("phase","") in ["drop","approach"]:
			if staged_at<0:staged_at=turn
			if is_instance_valid(blocker):released_while_blocked=true
			if stage.phase=="approach" and approach_at<0:approach_at=turn
	if not keep_blocker and rejected_at>0 and turn==rejected_at+48:
		blocker.queue_free()
		opened_at=turn
	if opened_at>0:peak_y=maxf(peak_y,p.y)
	if turn%30==0 or turn in [blocked_at,rejected_at,opened_at,staged_at,approach_at]:print("HAULER RETRY t",turn," pose=",p," velocity=",v.velocity," grounded=",v.grounded," hook=",v.rope_attached," record=",rec)
