extends SceneTree
const Policy = preload("res://scripts/cableworks_npc_policy.gd")
var checks:=0
var failed:=0

func check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(reason)

func _initialize() -> void:
	var goal:=Vector2(98,192)
	var stage:Dictionary={"kind":"airborne_waypoint","phase":"lift","side":1.0,"floor_y":202.0,"waypoint":Vector2(72,198)}
	var view:Dictionary={"position":Vector2(64,221),"velocity":Vector2.ZERO,"cable":{"profile":"cw_trihex"},"landing":{"floor_y":202.0,"walkable":false,"stage_static":true},"player_movement":{"feet":2,"phase":"brace","reserve":3.0},"stage_opportunity":stage}
	var anchors:=PackedVector2Array()
	var decision:=Policy.decide(view,goal,anchors)
	check(decision.reason=="trihex staged vertical lift" and decision.action.move.y<0 and decision.target==goal,"supported destination stays distinct from lift waypoint")
	check(is_equal_approx(decision.action.move.x,0.30),"open forward shoulder retains prior lift drive")
	stage.lift_drive=0.12
	decision=Policy.decide(view,goal,anchors)
	check(is_equal_approx(decision.action.move.x,0.12),"tight forward shoulder chooses more vertical lift")
	stage.waypoint=Vector2(56,198)
	decision=Policy.decide(view,goal,anchors)
	check(is_equal_approx(decision.action.move.x,-0.12),"signed narrow lift mirrors")
	stage.waypoint=Vector2(72,198)
	stage.erase("lift_drive")
	view.player_movement.reserve=1.0
	decision=Policy.decide(view,goal,anchors)
	check(not decision.has("air_stage"),"no staged launch without two available finite doses")
	view.erase("stage_opportunity")
	view["air_stage"]=stage.duplicate()
	view.player_movement={"feet":0,"phase":"reach","reserve":2.0}
	view.position=Vector2(72,197)
	view["transfer_clear"]=true
	decision=Policy.decide(view,goal,anchors)
	check(decision.reason=="trihex staged lateral burst" and decision.action.move.y<0 and decision.air_stage.phase=="transfer","observed clearance and fresh edge authorize transfer")
	view.previous_move=Vector2(0,-0.8)
	decision=Policy.decide(view,goal,anchors)
	check(decision.reason=="trihex staged lift toward observed lip" and decision.action.move.y==0,"release previous W edge rather than repeating it")
	view.previous_move=Vector2.ZERO
	view.position=Vector2(72,201)
	view.velocity=Vector2(0,12)
	decision=Policy.decide(view,goal,anchors)
	check(decision.air_stage.phase=="spent" and not decision.action.primary,"failed clearance releases stage on observed descent, no indefinite suspension")
	view.air_stage.phase="transfer"
	view.position=Vector2(120,211)
	decision=Policy.decide(view,goal,anchors)
	check(decision.air_stage.phase=="spent","transfer missing actual floor returns to ordinary recovery")
	view.landing.stage_static=false
	decision=Policy.decide(view,goal,anchors)
	check(decision.air_stage.phase=="spent" and decision.reason=="trihex staged support changed","moving support invalidates previously static staging floor")
	view.landing={}
	decision=Policy.decide(view,goal,anchors)
	check(decision.air_stage.phase=="spent" and decision.reason=="trihex staged support changed","missing support cancels staging")
	print("TRIHEX STAGING POLICY ",checks," checks, ",failed," failures")
	quit(0 if failed==0 else 1)
