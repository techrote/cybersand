extends SceneTree
# Pure decision checks for the bounded stale-catch fallback; physical
# descent and actual deck support are exercised by the Workbench fixture.
const Policy = preload("res://scripts/cableworks_npc_policy.gd")

var checks := 0
var failed := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(reason)

func _initialize() -> void:
	var goal := Vector2(230,270)
	var view := {"position":Vector2(246,209),"velocity":Vector2(0,1),
		"rope_attached":true,"grounded":false,"anchor":Vector2(243,204),
		"cable":{"profile":"cw_hauler","payout":6.0},
		"landing":{"walkable":false,"floor_y":284.0},
		"previous_reason":"pump and reel","reason_age":30}
	var anchors := PackedVector2Array([Vector2(243,204)])
	var decision: Dictionary = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler releases stale short catch" and not decision.action.primary,"aged short catch releases with valid lower support")
	view.rope_attached = false
	view.previous_reason = decision.reason
	view.reason_age = 24
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler releases stale short catch" and not decision.action.primary,"release prevents immediate recast")
	view.reason_age = 36
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler releases stale short catch" and decision.action.primary,"bounded fallback allows fresh catch")
	view.reason_age = 24
	view.landing = {}
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler releases stale short catch","missing observed support ends special lowering")
	view.landing = {"walkable":false,"floor_y":284.0}
	view.rope_attached = true
	view.previous_reason = "pump and reel"
	view.reason_age = 3
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler releases stale short catch" and decision.action.primary,"new catch remains owned")
	view.reason_age = 30
	view.cable.payout = 24.0
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler releases stale short catch" and decision.action.primary,"healthy line remains owned")
	# A grounded contact on the hanger differs from a supported landing.
	view.position = Vector2(246,205)
	view.velocity = Vector2(0,1)
	view.anchor = Vector2(230,189)
	view.grounded = true
	view.cable.payout = 6.0
	view.reason_age = 40
	view.landing = {"walkable":false,"floor_y":284.0,"alternate":Vector2(242,270)}
	goal = Vector2(228,270)
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler clears obstructed alternate" and decision.action.move.x > 0 and not decision.action.primary,"braced short hook releases away from obstruction")
	view.rope_attached = false
	view.previous_reason = decision.reason
	view.reason_age = 6
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler clears obstructed alternate" and decision.action.move.x > 0,"continues initial outward movement after release")
	view.reason_age = 15
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler clears obstructed alternate" and decision.action.move.x < 0,"returns to ordinary approach in bounded clear phase")
	view.reason_age = 24
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears obstructed alternate","clear phase expires")
	view.rope_attached = true
	view.previous_reason = "pump and reel"
	view.reason_age = 40
	view.cable.payout = 24.0
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears obstructed alternate","long healthy line stays owned")
	view.cable.payout = 6.0
	view.landing.erase("alternate")
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears obstructed alternate","intact requested landing does not trigger alternate recovery")
	view.landing = {}
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears obstructed alternate","no observed support prevents alternate recovery")
	goal = Vector2(228,270)
	view.position = Vector2(235,174)
	view.anchor = Vector2(230,171)
	view.grounded = true
	view.landing = {"walkable":false,"floor_y":284.0}
	view.rope_attached = true
	view.reason_age = 40
	view.previous_reason = "pump and reel"
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler clears high catch" and decision.action.move.x > 0 and not decision.action.primary,"high side contact releases nominal valid lower support")
	view.rope_attached = false
	view.grounded = false
	view.previous_reason = decision.reason
	view.reason_age = 18
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "hauler clears high catch" and decision.action.move.x < 0,"high clear returns toward observed deck with ordinary steering")
	view.reason_age = 54
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears high catch","high clearing expires")
	view.landing = {}
	view.reason_age = 18
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears high catch","lost support stops high clearing")
	view.landing = {"walkable":false,"floor_y":284.0}
	view.rope_attached = true
	view.previous_reason = "pump and reel"
	view.reason_age = 2
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "hauler clears high catch" and decision.action.primary,"fresh high catch remains owned")
	view.position = Vector2(186.25,279.87)
	view.velocity = Vector2.ZERO
	view.grounded = true
	view.rope_attached = false
	view.landing = {"walkable":true,"floor_y":287.0,"alternate":Vector2(186,270)}
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason == "settled on alternate support" and not decision.action.primary,"low alternate uses measured floor clearance instead of nominal goal radius")
	view.position = Vector2(186,260)
	decision = Policy.decide(view,goal,anchors)
	check(decision.reason != "settled on alternate support","side contact far above floor does not settle")
	print("HAULER POLICY checks=",checks," failed=",failed)
	quit(0 if failed == 0 else 1)
