extends "res://tests/test_cableworks_npc_trihex_staged.gd"
# A live owner may refresh the exact same goal each observation; the finite
# movement stage must not silently become a new journey on each refresh.
var refreshed := 0
var preserved := true
var same_body: RID

func exercise() -> void:
	same_body=rig.bodies()[0].get_rid()
	await super.exercise()
	check(refreshed>=3,"repeated same-goal submissions during native staged motion")
	check(preserved and same_body==rig.bodies()[0].get_rid(),"same goal retains stage/decision and same native hull")
	print("TRIHEX GOAL REFRESH count=",refreshed," preserved=",preserved," initial=",initial_stable," retarget=",retargeted)

func sample() -> void:
	super.sample()
	if retargeted:return
	var before:Dictionary=session.get_cable_npc_decision(1)
	if before.get("air_stage",{}).get("phase","") not in ["lift","transfer"]:return
	refreshed+=1
	if not session.set_cable_npc_goal(1,goal) or session.get_cable_npc_decision(1)!=before:
		preserved=false
