extends SceneTree
# Decision-only: actual stock policy, synthetic observed-floor state.
# No native Rapier contact, motor, movement or arrival claims.
const Policy=preload("res://scripts/cableworks_npc_policy.gd")
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	for side: float in [-1.0,1.0]:
		var origin:=Vector2(100,100)
		var goal:=origin+Vector2(46*side,0)
		var anchors:=PackedVector2Array([origin+Vector2(16*side,-30)])
		for arm: Array in [
			["new walk",1,Vector2.ZERO,true,true,false,true],
			["young backward",47,Vector2(-10*side,0),true,true,false,true],
			["aged forward",48,Vector2(5*side,0),true,true,false,true],
			["aged forward threshold",48,Vector2(2*side,0),true,true,false,true],
			["aged stationary",48,Vector2.ZERO,false,true,false,true],
			["aged backward",48,Vector2(-10*side,0),false,true,false,true],
			["aged vertical",48,Vector2(0,12),false,true,false,true],
			["aged slow diagonal",48,Vector2(0.5*side,12),false,true,false,true],
			["aged reverse diagonal",120,Vector2(-2*side,-12),false,true,false,true],
			["airborne",1,Vector2.ZERO,false,false,false,true],
			["attached",1,Vector2.ZERO,false,true,true,true],
			["lost clearance",1,Vector2.ZERO,false,true,false,false]
		]:
			var view:Dictionary={"position":origin,"velocity":arm[2],"grounded":arm[4],"rope_attached":arm[5],"anchor":anchors[0],"cable":{"profile":"cw_pure","payout":20.0},"landing":{"floor_y":111.0,"walkable":false},"local_advance":arm[6],"previous_reason":"pure walks on observed deck","reason_age":arm[1]}
			var result:Dictionary=Policy.decide(view,goal,anchors)
			var label:String=str(side)+" "+str(arm[0])
			check((result.reason=="pure walks on observed deck")==arm[3],label+" decision "+str(result.reason))
			check(bool(result.action.primary)!=arm[3],label+" retains ordinary cast/pump when not walking")
			if arm[3]:
				check(Vector2(result.action.move).x*side>0,label+" ordinary movement toward goal")
			else:
				check(not result.action.has("cw_jet"),label+" no new impulse")
			print("PURE_PROGRESS ",label," ",result.reason)
		# A distinct reason is a fresh approach, not an aged walking continuation.
		var next:Dictionary={"position":origin,"velocity":Vector2(-8*side,0),"grounded":true,"rope_attached":false,"cable":{"profile":"cw_pure"},"landing":{"floor_y":111.0,"walkable":false},"local_advance":true,"previous_reason":"cast at live support","reason_age":100}
		check(Policy.decide(next,goal,anchors).reason=="pure walks on observed deck","fresh reason can reattempt "+str(side))
	print("PURE_PROGRESS_RESULT ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
