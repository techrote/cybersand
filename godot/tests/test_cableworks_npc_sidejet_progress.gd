extends SceneTree
# CPU decision fixture. Native geometry / motion remain a separate qualification.
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
var checks:=0
var failed:=0

func check(ok:bool, reason:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(reason)

func run_direction(side:float)->void:
	var p:=Vector2(100,100)
	var goal:=p+Vector2(side*55,0)
	var hook:=p+Vector2(side*28,-28)
	var anchors:=PackedVector2Array([hook])
	var view:Dictionary={"position":p,"velocity":Vector2.ZERO,"grounded":true,"rope_attached":false,"anchor":hook,"cable":{"profile":"cw_sidejet","reserve":3.0,"payout":6.0},"landing":{"walkable":false,"floor_y":111.0},"local_advance":true,"previous_reason":"sidejet follows observed deck","reason_age":47}
	var d:=Policy.decide(view,goal,anchors)
	check(d.reason=="sidejet follows observed deck" and not d.action.primary and d.action.move.x*side>0,"brief slow contact approach continues")
	view.reason_age=48
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="cast at live support" and d.action.primary and d.anchor==hook,"stalled local approach yields to fresh observed support")
	view.velocity=Vector2(side*4,0)
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="sidejet follows observed deck" and not d.action.primary,"positive contact progress retains approach")
	view.velocity=Vector2(-side*4,0)
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="cast at live support" and d.action.primary,"reverse movement is not progress")
	view.velocity=Vector2.ZERO
	view.reason_age=48
	view.previous_reason="sidejet resumes clear deck"
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="cast at live support" and d.action.primary,"stalled post-shelf approach likewise replans")
	view.previous_reason="pump and reel"
	view.rope_attached=true
	view.reason_age=36
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="sidejet follows observed deck" and not d.action.primary and not d.action.has("cw_jet"),"fresh stale short catch can still release without jet")
	view.reason_age=3
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="pump and reel" and d.action.primary,"new healthy catch remains controlled")
	view.reason_age=36
	view.local_advance=false
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="pump and reel" and d.action.primary,"missing local floor falls through to normal planner")
	view.local_advance=true
	view.rope_attached=false
	view.previous_reason="sidejet follows observed deck"
	view.reason_age=48
	view.air_stage={"kind":"sidejet_shelf","retreat":p}
	view.sidejet_shelf={"supported":true,"occupied":true,"falling":false}
	d=Policy.decide(view,goal,anchors)
	check(d.reason=="sidejet waits beside material shelf" and not d.action.primary,"live shelf stage takes precedence over ordinary stall recovery")
	view.erase("air_stage")
	view.erase("sidejet_shelf")
	d=Policy.decide(view,goal,PackedVector2Array())
	check(d.reason=="approach / recover" and not d.action.primary,"no fictitious anchor on a stalled approach")

func _initialize()->void:
	run_direction(1.0)
	run_direction(-1.0)
	print("SIDEJET_PROGRESS ",checks," checks ",failed," failed")
	quit(0 if failed==0 else 1)
