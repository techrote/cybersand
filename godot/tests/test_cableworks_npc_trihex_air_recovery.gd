extends SceneTree
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
const GOAL=Vector2(120,65)
const UP=Vector2(114,75)
const BELOW=Vector2(130,115)
var checks:=0
var failures:=0
func check(ok:bool,lab:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(lab)
func view(reserve:float=1.0)->Dictionary:
	return {"position":Vector2(100,100),"velocity":Vector2(0,18),"cable":{"profile":"cw_trihex"},"rope_attached":false,"grounded":false,"player_movement":{"phase":"reach","feet":0,"claw":-1,"struck":false,"reserve":reserve}}
func run()->void:
	var v:=view()
	var a:=PackedVector2Array([BELOW,UP])
	var d:=Policy.decide(v,GOAL,a)
	check(d.reason=="trihex rope recovery" and d.action.primary and d.anchor==UP and absf(d.action.reel-0.35)<0.001,"fall with unused reserve chooses measured overhead catch, not lower support")
	d=Policy.decide(v,GOAL,PackedVector2Array([BELOW]))
	check(not d.action.primary,"no observed upper anchor: no invented hook")
	v.velocity=Vector2(0,-14)
	d=Policy.decide(v,GOAL,a)
	check(not d.action.primary,"ascent with unspent reserve does not cast")
	v=view()
	v.player_movement.struck=true
	d=Policy.decide(v,GOAL,a)
	check(d.reason=="trihex twists toward higher goal" and d.action.move.y<0 and not d.action.primary,"real lip strike retains native burst")
	v=view()
	v.player_movement.phase="burst"
	d=Policy.decide(v,GOAL,a)
	check(not d.action.primary and d.reason=="trihex committed movement","committed burn unchanged")
	v=view(0.0)
	d=Policy.decide(v,GOAL,a)
	check(d.reason=="trihex rope recovery" and d.action.primary,"exhausted fallback preserved")
	v=view()
	v.rope_attached=true
	v.anchor=UP
	v.previous_reason="trihex rope recovery"
	v.velocity=Vector2(0,-8)
	d=Policy.decide(v,GOAL,PackedVector2Array())
	check(d.reason=="trihex rope recovery" and d.action.primary and d.anchor==UP,"live rope remains available after descent reversal")
	v.player_movement.struck=true
	v.velocity=Vector2(0,18)
	d=Policy.decide(v,GOAL,a)
	check(d.reason=="trihex rope recovery" and d.action.primary and d.action.move.y==0,"live rope recovery retained at momentary wall contact")
	v.peer_hook=true
	d=Policy.decide(v,GOAL,a)
	check(not d.action.primary and d.reason=="release peer long rope","peer release remains first")
	v.peer_hook=false
	d=Policy.decide(v,Vector2(120,120),a)
	check(not d.action.primary,"lower goal ceases high recovery")
	v=view()
	v.primary_held=true
	d=Policy.decide(v,GOAL,a)
	check(not d.action.primary,"failed previous cast receives release edge")
	v=view()
	v.player_movement.feet=2
	v.landing={"walkable":true}
	d=Policy.decide(v,GOAL,a)
	check(not d.action.primary and d.reason=="trihex strides on observed deck","grounded locomotion preserved")
	print("TRIHEX RECOVERY: ",checks-failures,"/",checks)
	quit(failures)
func _initialize()->void:
	call_deferred("run")
