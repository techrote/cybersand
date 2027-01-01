extends RefCounted
## Goal-directed Cableworks policy. Only submits normal pilot input.
const MODELS := ["cw_pure", "cw_sidejet", "cw_hauler", "cw_winchbug", "cw_trihex"]
const PROBE_X := [0.0, 0.24, -0.24, 0.46, -0.46, 0.68, -0.68, 0.86, -0.86]
const GOAL_RADIUS := 9.0

# The existing high catch fallback already covers goal-marker gaps >82.
# This narrowly handles the missed physical-floor band: the marker can
# be <82 above a far lower measured deck. One separate air lane per goal.
static func hauler_side_drop_needed(view: Dictionary,goal: Vector2) -> bool:
	var landing: Dictionary=view.get("landing",{})
	if landing.is_empty() or landing.has("alternate") or bool(landing.get("walkable",false)) or bool(landing.get("drop_clear",false)): return false
	var p: Vector2=view.position
	var delta:=goal-p
	return bool(view.get("grounded",false)) and bool(view.get("rope_attached",false)) and float(view.get("cable",{}).get("payout",INF))<=12.0 and Vector2(view.velocity).length()<8.0 and int(view.get("reason_age",0))>=36 and delta.y>20.0 and delta.y<=82.0 and absf(delta.x)<=24.0 and float(landing.get("floor_y",0.0))-p.y>82.0


static func _hauler_side_drop(view: Dictionary,goal: Vector2) -> Dictionary:
	var stage: Dictionary=view.get("air_stage",{})
	var active: bool = stage.get("kind","")=="hauler_side_drop" and stage.get("phase","") in ["drop","approach"]
	if not active:
		if not stage.is_empty() or not hauler_side_drop_needed(view,goal): return {}
		stage=view.get("stage_opportunity",{}).duplicate()
		if stage.is_empty(): return {}
	else:
		stage=stage.duplicate()
		var landing: Dictionary=view.get("landing",{})
		# Live support and every remaining column must still be valid. Give
		# contact-dependent slow motion room, but never hold the lane forever.
		if landing.is_empty() or landing.has("alternate") or absf(float(landing.floor_y)-float(stage.floor_y))>1.0 or not bool(view.get("drop_stage_clear",false)) or (stage.phase=="drop" and int(view.get("reason_age",0))>=240) or (stage.phase=="approach" and view.get("previous_reason","")=="hauler approaches lower goal after side drop" and int(view.get("reason_age",0))>=120):
			stage.phase="spent"
			stage.outcome="invalidated"
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"hauler side drop invalidated","target":goal,"air_stage":stage}
	var position: Vector2=view.position
	var velocity: Vector2=view.velocity
	if stage.phase=="approach":
		var approach:=clampf((goal.x-position.x-0.40*velocity.x)/14.0,-0.8,0.8)
		return {"action":{"move":Vector2(approach,0),"primary":false},"reason":"hauler approaches lower goal after side drop","target":goal,"air_stage":stage}
	var drive:=clampf((Vector2(stage.waypoint).x-position.x-0.25*velocity.x)/10.0,-1.0,1.0)
	return {"action":{"move":Vector2(drive,0),"primary":false},"reason":"hauler stages observed side drop","target":goal,"air_stage":stage}

# Prefer an ordinary grounded approach to a distant, still-observed
# goal rather than spending the whole traversal on unnecessary casts.
# Session probes only in this bounded decision envelope; a local gap,
# moving shard, low overhead or absent observation falls through to rope.
static func pure_ground_approach_due(view: Dictionary,goal: Vector2) -> bool:
	var landing: Dictionary=view.get("landing",{})
	if landing.is_empty() or landing.has("alternate"): return false
	var delta:=goal-Vector2(view.position)
	# Contact slip or reverse travel is not progress toward this goal.
	# Keep a fresh trial generous, but let the ordinary anchor planner
	# recover once an aged walk lacks signed horizontal motion.
	if view.get("previous_reason","")=="pure walks on observed deck" and int(view.get("reason_age",0))>=48 and Vector2(view.velocity).x*signf(delta.x)<2.0:return false
	return bool(view.get("grounded",false)) and not bool(view.get("rope_attached",false)) and absf(delta.x)>32.0 and absf(delta.y)<=14.0


# A short static hanger can report side contact as grounding. For Pure
# Rope, offer a bounded release above an actually observed lower deck.
static func pure_hanger_due(view: Dictionary,goal: Vector2) -> bool:
	var landing:Dictionary=view.get("landing",{})
	if landing.is_empty() or landing.has("alternate"):return false
	var p:Vector2=view.position
	var gap:float=float(landing.floor_y)-p.y
	return bool(view.get("rope_attached",false)) and float(view.get("cable",{}).get("payout",INF))<=10.0 and Vector2(view.velocity).length()<8.0 and int(view.get("reason_age",0))>=36 and goal.y-p.y>12.0 and goal.y-p.y<=42.0 and absf(goal.x-p.x)>32.0 and gap>22.0 and gap<=52.0


static func _pure_hanger(view: Dictionary,goal: Vector2) -> Dictionary:
	var stage:Dictionary=view.get("air_stage",{}).duplicate()
	var active:bool=stage.get("kind","")=="pure_hanger" and stage.get("phase","")=="drop"
	if not active:
		if not stage.is_empty() or not pure_hanger_due(view,goal) or bool(view.get("moving_hook",false)):return {}
		stage=view.get("stage_opportunity",{}).duplicate()
		if stage.is_empty():return {}
	else:
		var landing:Dictionary=view.get("landing",{})
		var p:Vector2=view.position
		if not landing.is_empty() and not landing.has("alternate") and absf(float(landing.floor_y)-float(stage.floor_y))<=1.0 and bool(view.get("grounded",false)) and float(stage.floor_y)-p.y<=15.0:
			stage.phase="spent"
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"pure reaches observed lower deck","target":goal,"air_stage":stage}
		if not bool(view.get("pure_drop_clear",false)) or int(view.get("reason_age",0))>=60:
			stage.phase="spent"
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"pure hanger release invalidated","target":goal,"air_stage":stage}
	var drive:=clampf((Vector2(stage.waypoint).x-Vector2(view.position).x-0.25*Vector2(view.velocity).x)/10.0,-0.8,0.8)
	return {"action":{"move":Vector2(drive,0),"primary":false},"reason":"pure releases stalled catch on observed deck","target":goal,"air_stage":stage}


# Only a released, grounded heavy rig approaching a roughly level goal
# without an overhead catch needs this inexpensive observation. An actual
# lower destination, a hook, or a missing sensor is not an edge veto.
static func winchbug_gap_probe_due(view: Dictionary, goal: Vector2, anchors: PackedVector2Array) -> bool:
	var p: Vector2=view.position
	var delta:=goal-p
	if not bool(view.get("grounded",false)) or bool(view.get("rope_attached",false)) or absf(delta.y)>14.0 or absf(delta.x)<=12.0:return false
	for anchor:Vector2 in anchors:
		if anchor.y<p.y-4.0:return false
	return true


static func decide(view: Dictionary, goal: Vector2, anchors: PackedVector2Array) -> Dictionary:
	var position: Vector2 = view.position
	var velocity: Vector2 = view.velocity
	var cable: Dictionary = view.get("cable", {})
	var attached: bool = view.get("rope_attached", false)
	var grounded: bool = view.get("grounded", false)
	var landing: Dictionary = view.get("landing",{})
	var target: Vector2 = landing.get("alternate",goal)
	var delta := target - position
	var side := signf(delta.x)
	var profile: String = cable.get("profile", view.get("model",""))
	# A cast may meet a moving peer between the observation and motor step.
	# Release through the normal primary edge; don't tow another actor.
	if bool(view.get("peer_hook",false)):
		return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"release peer long rope","target":target}
	# A physically occupied destination with no admissible nearby wait
	# pocket is not permission to drive through the parked actor. Use
	# only the ordinary grounded brake and reconsider on the next decision.
	if profile=="cw_winchbug" and grounded and bool(view.get("peer_wait_blocked",false)):
		return {"action":{"move":Vector2(0,1),"primary":false},"reason":"winchbug holds before occupied goal","target":goal}
	if profile == "cw_trihex":
		return decide_trihex(view,goal,target,anchors)
	if profile=="cw_pure":
		var staged:=_pure_hanger(view,goal)
		if not staged.is_empty():return staged
	var sidejet := profile == "cw_sidejet"
	if sidejet:
		var shelf: Dictionary=view.get("sidejet_shelf",{})
		var wait_stage: Dictionary=view.get("air_stage",{}).duplicate()
		var waiting: bool=wait_stage.get("kind","")=="sidejet_shelf"
		if not waiting and bool(shelf.get("falling",false)) and bool(shelf.get("supported",false)):
			wait_stage={"kind":"sidejet_shelf","origin":position,"retreat":shelf.retreat}
			waiting=true
		if waiting:
			if shelf.is_empty() or not bool(shelf.get("supported",false)):
				# Missing observations alone do not imply clearance. Actual
				# unsupported descent, however, means this retreat pose is
				# no longer a refuge. Clear it on a released input edge;
				# the ordinary live catch planner owns the next decision.
				if not grounded and velocity.y>8.0:
					return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"sidejet abandons lost retreat support","target":goal,"air_stage":{}}
				return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"sidejet holds for shelf observation","target":goal,"air_stage":wait_stage}
			if not bool(shelf.get("occupied",false)):
				# The obstacle has cleared; only leave the stable waiting
				# pose on a currently observed compatible static deck.
				if grounded and velocity.length()<8.0 and bool(view.get("local_advance",false)):
					var resume:=clampf((goal.x-position.x-0.30*velocity.x)/14.0,-1.0,1.0)
					return {"action":{"move":Vector2(resume,0),"primary":false},"reason":"sidejet resumes clear deck","target":goal,"air_stage":{}}
				return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"sidejet holds for clear deck","target":goal,"air_stage":wait_stage}
			var retreat: Vector2=wait_stage.retreat
			var drive:=clampf((retreat.x-position.x-0.35*velocity.x)/10.0,-0.85,0.85)
			return {"action":{"move":Vector2(drive,0),"primary":false},"reason":"sidejet yields to falling shelf" if bool(shelf.falling) else "sidejet waits beside material shelf","target":goal,"air_stage":wait_stage}
	var hauler := profile == "cw_hauler"
	if hauler:
		var staged:=_hauler_side_drop(view,goal)
		if not staged.is_empty(): return staged
	var winchbug := profile == "cw_winchbug"
	if winchbug and winchbug_gap_probe_due(view,target,anchors):
		var edge:Dictionary=view.get("winchbug_ledge",{}).get("left" if delta.x<0.0 else "right",{})
		if bool(edge.get("available",false)) and not bool(edge.get("support_found",true)) and float(edge.get("drop_cells",0.0))>12.0:
			return {"action":{"move":Vector2(0,1),"primary":false},"reason":"winchbug waits at observed unsupported edge","target":target}
	if winchbug:
		var debris_stage: Dictionary = view.get("air_stage",{}).duplicate()
		var active_debris: bool = debris_stage.get("kind","")=="winchbug_debris" and debris_stage.get("phase","")!="spent"
		var stall_debris: bool = bool(view.get("debris_stall",false)) and not landing.is_empty() and not landing.has("alternate") and float(landing.floor_y)-position.y>=3.0 and float(landing.floor_y)-position.y<=30.0
		var overhead := false
		for a: Vector2 in anchors:
			if a.y<position.y-12.0: overhead=true; break
		if stall_debris and debris_stage.is_empty() and overhead and absf(delta.x)>24.0:
			debris_stage={"kind":"winchbug_debris","phase":"recast","origin":position,"side":side,"started":int(view.get("cable_policy_tick",0))}
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"winchbug releases fallen debris","target":goal,"air_stage":debris_stage}
		if active_debris:
			if landing.is_empty() or landing.has("alternate") or absf(delta.x)<12.0 or (position.x-Vector2(debris_stage.origin).x)*float(debris_stage.side)>26.0 or int(view.get("cable_policy_tick",0))-int(debris_stage.started)>=180:
				debris_stage.phase="spent"
				return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"winchbug exits debris recovery","target":goal,"air_stage":debris_stage}
			if attached and bool(view.get("moving_hook",false)):
				return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"winchbug rejects debris recatch","target":goal,"air_stage":debris_stage}
			var catch_point := Vector2.INF
			var catch_score := -INF
			for point: Vector2 in anchors:
				var off := point-position
				if off.y>-12.0: continue
				var weight:=off.x*side*1.3-off.length()*0.18
				if weight>catch_score: catch_score=weight; catch_point=point
			if attached: catch_point=view.get("anchor",Vector2.INF)
			if catch_point.is_finite():
				return {"action":{"move":Vector2(side,0),"primary":true,"aim":position.direction_to(catch_point),"reel":0.9},"reason":"winchbug climbs on static catch over debris","target":goal,"anchor":catch_point,"air_stage":debris_stage}
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"winchbug observes static clearance","target":goal,"air_stage":debris_stage}
	var movement := clampf((delta.x - 0.20 * velocity.x) / 18.0, -1.0, 1.0)
	var action := {"move":Vector2(movement,0.0), "primary":false}
	if not landing.is_empty():
		# On a real local deck, walking is safer than immediately throwing
		# another hook. Countersteer through the ordinary contact motor.
		var landing_height := float(landing.get("floor_y",INF))-position.y
		var settled_alternate := hauler and target != goal and bool(landing.walkable) and absf(delta.x) <= 3.0 and absf(delta.y) <= 16.0 and landing_height >= 3.0 and landing_height <= 12.0
		# A quiet Pure Rope contact can creep sideways along the authored deck.
		# Recenter only a grounded, released actor at the rim of its original,
		# still-observed goal; ordinary steering avoids passive edge chatter.
		if profile=="cw_pure" and grounded and not attached and target==goal and bool(landing.walkable) and velocity.length()<=4.0 and delta.length()>=7.5 and delta.length()<=GOAL_RADIUS and absf(delta.x)>3.0:
			action.move=Vector2(clampf((delta.x-0.30*velocity.x)/14.0,-0.4,0.4),0)
			return {"action":action,"reason":"pure recenters on observed goal support","target":goal}
		if grounded and velocity.length() <= 4.0 and (settled_alternate or (delta.length() <= GOAL_RADIUS and (not hauler or target == goal or absf(delta.x) <= 3.0))):
			action.move = Vector2(0,1) if hauler or winchbug else Vector2.ZERO
			return {"action":action,"reason":"winchbug waits for occupied goal" if bool(landing.get("peer_wait",false)) else ("settled on alternate support" if target != goal else "settled on goal support"),"target":target}
		if grounded and (bool(landing.walkable) or delta.length() <= GOAL_RADIUS):
			if winchbug:
				# The wide heavy shoes are more effective than the air pump. Drive
				# toward the support slowly; stop driving while braking momentum.
				# A floor can sit below its goal marker: horizontal proximity alone
				# cannot authorize a permanent brace outside the arrival radius.
				var brake := (absf(delta.x) < 7.0 and delta.length() <= GOAL_RADIUS) or velocity.x * side > 16.0
				action.move = Vector2(0.0 if brake else clampf((delta.x - 0.45 * velocity.x) / 15.0,-0.85,0.85),1.0 if brake else 0.0)
				return {"action":action,"reason":"winchbug braces on approach" if brake else "winchbug drives on supported deck","target":target}
			action.move = Vector2(clampf((delta.x - 0.30 * velocity.x) / 14.0,-1.0,1.0), 1.0 if hauler and (absf(delta.x)<(3.0 if target != goal else 6.0) or velocity.x*side>24.0) else 0.0)
			return {"action":action,"reason":"walk / brake on alternate deck" if target != goal else "walk / brake on goal deck","target":target}
		# A high hanger can register side contact as grounded. Treat this
		# as a stale short catch only with a genuinely observed lower deck.
		# Use ordinary movement, release and gravity; no special force.
		if hauler and not bool(landing.walkable) and delta.y > 20.0 and absf(delta.x) <= 36.0:
			var high_age: int = view.get("reason_age",0)
			var high_clearing: bool = view.get("previous_reason","") == "hauler clears high catch" and high_age < 54
			var high_stall: bool = delta.y > 82.0 and attached and float(cable.get("payout",INF)) <= 12.0 and velocity.length() < 8.0 and high_age >= 36
			if high_stall or high_clearing:
				var outward := signf(position.x-target.x)
				if attached: outward = signf(position.x-Vector2(view.get("anchor",target)).x)
				if outward == 0.0: outward = -side
				var drive := outward*0.85 if not high_clearing or high_age < 15 else clampf((delta.x-0.40*velocity.x)/14.0,-0.8,0.8)
				action.move = Vector2(drive,0)
				return {"action":action,"reason":"hauler clears high catch","target":target}
		# A destroyed landing can leave a hooked Hauler braced on the
		# side of a hanger. Its contacts count as grounded even though
		# the actual destination is far below. Release the short line
		# and move briefly away from the obstruction before descending.
		if hauler and target != goal and not bool(landing.walkable) and delta.y > 30.0 and absf(delta.x) <= 24.0:
			var clearing: bool = view.get("previous_reason","") == "hauler clears obstructed alternate" and int(view.get("reason_age",0)) < 24
			var braced: bool = grounded and attached and float(cable.get("payout",INF)) <= 12.0 and velocity.length() < 8.0 and int(view.get("reason_age",0)) >= 36
			if braced or clearing:
				var away := signf(position.x-target.x)
				if attached: away = signf(position.x-Vector2(view.get("anchor",target)).x)
				var clearing_move := away*0.8 if not clearing or int(view.get("reason_age",0)) < 12 else clampf((delta.x-0.40*velocity.x)/14.0,-0.8,0.8)
				action.move = Vector2(clearing_move,0)
				return {"action":action,"reason":"hauler clears obstructed alternate","target":target}
		# An underside-held foot can report grounded while its physical contact
		# lies above the hull. Do not keep pumping the short rope when the
		# nominal lower shaft is actually open and floor far below. Permit
		# a bounded released edge until normal ungrounded lowering owns it.
		if hauler and target==goal and grounded and landing_height>20.0 and delta.y>10.0 and bool(landing.get("drop_clear",false)) and float(landing.get("contact_y",INF))<position.y-2.0:
			var age: int=view.get("reason_age",0)
			var stale_contact: bool=attached and float(cable.get("payout",INF))<=12.0 and velocity.length()<8.0 and age>=36
			var releasing: bool=view.get("previous_reason","")=="hauler releases grounded shaft catch" and age<24
			if stale_contact or releasing:
				action.move=Vector2(clampf((delta.x-0.40*velocity.x)/14.0,-0.8,0.8),0)
				return {"action":action,"reason":"hauler releases grounded shaft catch","target":target}
		# Stop pumping against an observed short catch when the requested
		# support is safely below. Keep the release long enough for the body
		# to move away before considering another hook. This is deliberately
		# bounded: a falling or changed target outside the local pocket
		# immediately returns to the normal catch policy.
		if hauler and not grounded and delta.y > 20.0 and absf(delta.x) <= 24.0:
			var prior_release: bool = view.get("previous_reason","") == "hauler releases stale short catch" and int(view.get("reason_age",0)) < 36
			var short_stall: bool = attached and float(cable.get("payout",INF)) <= 12.0 and velocity.length() < 12.0 and int(view.get("reason_age",0)) >= 24
			if short_stall or prior_release:
				action.move = Vector2(clampf((delta.x-0.40*velocity.x)/14.0,-0.8,0.8),0)
				return {"action":action,"reason":"hauler releases stale short catch","target":target}
		# A Hauler with a short line under a hanger can let gravity do the
		# work. Suppress the next catch while the live shaft remains open.
		# Brake only with normal air steering, not a hidden vertical force.
		if hauler and not grounded and bool(landing.get("drop_clear",false)) and delta.y > 10.0 and absf(velocity.x) < 45.0:
			action.move = Vector2(clampf((delta.x-0.40*velocity.x)/14.0,-0.8,0.8),0)
			return {"action":action,"reason":"hauler lowers through observed shaft","target":target}
		# Once Pure Rope has actually released into an observed lower pocket,
		# do not immediately re-catch merely because lateral drift exceeds
		# the initial narrow release envelope. Keep the same live goal and
		# brake via the ordinary air motor for this bounded descent window.
		if profile=="cw_pure" and target==goal and not attached and not grounded and not landing.has("alternate") and delta.y>=-4.0 and landing_height>3.0 and landing_height<=76.0 and absf(delta.x)<=22.0:
			var prior:String=view.get("previous_reason","")
			if prior=="release into observed landing" or (prior=="pure commits to observed descent" and int(view.get("reason_age",0))<72):
				action.move=Vector2(clampf((delta.x-0.55*velocity.x)/12.0,-1.0,1.0),0)
				return {"action":action,"reason":"pure commits to observed descent","target":goal}
		# Descend into the observed pocket instead of immediately recasting.
		# Require slow lateral motion; if the estimate misses, the normal
		# live-support recovery resumes outside this small capture envelope.
		if not grounded and delta.y >= -4.0 and absf(delta.x - 0.18 * velocity.x) < 7.0 and absf(velocity.x) < 24.0:
			return {"action":action,"reason":"release into alternate landing" if target != goal else "release into observed landing","target":target}
	if profile=="cw_pure" and pure_ground_approach_due(view,goal) and bool(view.get("local_advance",false)):
		action.move=Vector2(clampf((delta.x-0.30*velocity.x)/14.0,-1.0,1.0),0)
		return {"action":action,"reason":"pure walks on observed deck","target":goal}
	if sidejet and (attached or not grounded) and absf(delta.x) > 20.0 and velocity.x * side < 18.0 and float(cable.get("reserve",0.0)) >= 1.0 and int(cable.get("jet",0)) == 0:
		action.cw_jet = int(side)
	if grounded and delta.length_squared() < GOAL_RADIUS * GOAL_RADIUS and not landing.is_empty():
		action.move = Vector2.ZERO
		action.erase("cw_jet")
		return {"action":action,"reason":"goal nearby","target":target}
	# A short line can pin the heavy shoes high under a lip: the ordinary
	# goal corridor is too long to classify walkable, but a local static
	# floor is independently observed. Release instead of winching forever;
	# recheck the small corridor on every decision, never teleport/force.
	# A light Sidejet can likewise get hung beneath an intact overhang.
	# Let go and follow only a locally measured, continuous static deck.
	# This uses the shared ground motor; the existing jet reserve is retained.
	if sidejet and bool(view.get("local_advance",false)) and absf(delta.x)>24.0:
		var age: int=view.get("reason_age",0)
		var clearing: bool=view.get("previous_reason","") in ["sidejet resumes clear deck","sidejet follows observed deck"]
		var stale: bool=attached and float(cable.get("payout",INF))<=10.0 and velocity.length()<8.0 and age>=36
		# Local floor is permission to attempt walking, not proof that it
		# works. Yield to fresh live catches after sustained lack of forward
		# progress, while a moving rig keeps its ordinary release/approach.
		if (clearing and age<180 and (age<48 or velocity.x*side>3.0)) or (not clearing and stale):
			action.erase("cw_jet")
			action.move=Vector2(clampf((delta.x-0.30*velocity.x)/14.0,-1.0,1.0),0)
			return {"action":action,"reason":"sidejet follows observed deck","target":target}
	if winchbug and bool(view.get("local_advance",false)) and absf(delta.x)>24.0:
		var clearing: bool = view.get("previous_reason","")=="winchbug clears stalled catch on observed deck"
		if (clearing and int(view.get("reason_age",0))<180 and (int(view.get("reason_age",0))<48 or velocity.x*side>3.0)) or (not clearing and attached and float(cable.get("payout",INF))<=10.0 and velocity.length()<5.0 and int(view.get("reason_age",0))>=36):
			action.move=Vector2(clampf((delta.x-0.45*velocity.x)/15.0,-0.85,0.85),0)
			return {"action":action,"reason":"winchbug clears stalled catch on observed deck","target":target}
	var best := Vector2.INF
	var score := -INF
	for anchor: Vector2 in anchors:
		var trace := anchor - position
		if trace.y > -4.0: continue
		# Prefer a forward catch, but penalize wasting motion to reach it.
		var value := minf(absf(delta.x), trace.x * side) * 1.8 - trace.length() * 0.27
		value -= absf((position + velocity * 0.18).x - anchor.x) * 0.12
		if value > score:
			best = anchor
			score = value
	if attached:
		var hook: Vector2 = view.get("anchor", position)
		var near_bottom := absf(hook.x - position.x) < 14.0
		var enough_speed := velocity.x * side > 52.0 and velocity.y < 22.0
		var transfer := best.is_finite() and (best.x - hook.x) * side > 18.0
		var clear_runout := absf(delta.x) < maxf(18.0, absf(velocity.x) * 0.46) and delta.y >= -4.0
		if near_bottom and enough_speed and (transfer or clear_runout):
			action.erase("cw_jet")
			return {"action":action,"reason":"release on forward momentum","anchor":hook,"target":target}
		# A short live Pure Rope catch may have been appropriate before a
		# retarget, but can pin the actor above a distant lower deck. Feed
		# line through its existing motor; no invented release trajectory.
		# The ordinary forward-momentum release above retains precedence.
		if profile=="cw_pure" and not bool(view.get("moving_hook",false)) and not grounded and not landing.is_empty() and not landing.has("alternate"):
			var age:int=view.get("reason_age",0)
			var lowering:bool=view.get("previous_reason","")=="pure pays out toward lower deck"
			var caught_short:bool=not lowering and delta.y>42.0 and absf(delta.x)>20.0 and float(cable.get("payout",INF))<=10.0 and velocity.length()<8.0 and age>=36
			var stay_lowering:bool=lowering and age<150 and delta.y>12.0 and absf(delta.x)>9.0 and float(landing.get("floor_y",0.0))-position.y>20.0
			if caught_short or stay_lowering:
				action.primary=true
				action.aim=position.direction_to(hook)
				action.reel=-1.0
				return {"action":action,"reason":"pure pays out toward lower deck","anchor":hook,"target":target}

		action.primary = true
		action.aim = position.direction_to(hook)
		action.reel = 0.85 if delta.y < -6.0 or velocity.y > 24.0 else 0.18
		if winchbug:
			# Let gravity draw the heavy chassis down instead of winching
			# into the first obstruction. Keep ascent conservative.
			action.reel = -0.32 if delta.y > 16.0 and velocity.y < 12.0 else (0.55 if delta.y < -6.0 else 0.08)
			return {"action":action,"reason":"winchbug meters line","anchor":hook,"target":target}
		return {"action":action,"reason":"pump and reel" ,"anchor":hook,"target":target}
	# A new press must follow any rejected/broken hold. The normal motor
	# owns the actual catch, cooldown, force, and release.
	if str(cable.get("event","")) in ["miss","broken"] and view.get("primary_held", false):
		return {"action":action,"reason":"reset cast after loss","target":target}
	if best.is_finite():
		action.aim = position.direction_to(best)
		action.primary = true
		action.reel = 0.45 if winchbug else 0.70
	return {"action":action,"reason":"cast at live support" if best.is_finite() else "approach / recover", "anchor":best,"target":target}


# A second dose is only considered at the actual freshly observed airborne
# lip height. Share the predicate with the session so live corridor probes
# run on eligible decisions, not every motor tick.
static func trihex_transfer_due(view: Dictionary, stage: Dictionary) -> bool:
	if stage.get("phase","")!="lift" or not stage.has("waypoint"): return false
	var state: Dictionary=view.get("player_movement",{})
	var busy: bool=state.get("phase","reach") in ["coil","kick","burst","twist","tuck"]
	return not busy and int(state.get("feet",0))==0 and Vector2(view.position).y<=Vector2(stage.waypoint).y and float(state.get("reserve",0.0))>=1.0 and Vector2(view.get("previous_move",Vector2.ZERO)).y>=-0.3


# Trihex uses the actual tripod controller: W is an edge-triggered coil or
# finite burst; S is a short foot catch, not Hauler's brake. No direct wrench.
static func decide_trihex(view: Dictionary, goal: Vector2, target: Vector2, anchors: PackedVector2Array) -> Dictionary:
	var position: Vector2 = view.position
	var velocity: Vector2 = view.velocity
	var state: Dictionary = view.get("player_movement",{})
	var landing: Dictionary = view.get("landing",{})
	var delta := target - position
	var drive := clampf((delta.x - 0.32 * velocity.x) / 17.0,-1.0,1.0)
	var action := {"move":Vector2(drive,0), "primary":false}
	var phase: String = state.get("phase","reach")
	var feet: int = state.get("feet",0)
	var claw: int = state.get("claw",-1)
	var old_y: float = Vector2(view.get("previous_move",Vector2.ZERO)).y
	var reserve: float = state.get("reserve",0.0)
	var busy := phase in ["coil","kick","burst","twist","tuck"]
	# The staging record carries an airborne waypoint, never a substitute
	# supported destination. A two-dose lift/transfer is attempted once,
	# from real footholds and only toward an independently verified floor.
	var stage:Dictionary = view.get("air_stage",{})
	if stage.is_empty() and not busy and feet>=2 and reserve>=2.0 and old_y>=-0.3:
		stage=view.get("stage_opportunity",{}).duplicate()
		if not stage.is_empty():
			return {"action":{"move":Vector2(signf(Vector2(stage.waypoint).x-position.x)*clampf(float(stage.get("lift_drive",0.30)),0.12,0.30),-0.8),"primary":false},"reason":"trihex staged vertical lift","target":target,"air_stage":stage}
	elif stage.get("phase","") in ["lift","transfer"]:
		stage=stage.duplicate()
		if landing.is_empty() or landing.has("alternate") or not bool(landing.get("stage_static",false)) or absf(float(landing.floor_y)-float(stage.floor_y))>1.0:
			stage.phase="spent"
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"trihex staged support changed","target":target,"air_stage":stage}
		if stage.phase=="lift":
			if trihex_transfer_due(view,stage):
				if not bool(view.get("transfer_clear",false)):
					stage.phase="spent"
					return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"trihex staged transfer obstruction","target":target,"air_stage":stage}
				stage.phase="transfer"
				return {"action":{"move":Vector2(float(stage.side),-0.8),"primary":false},"reason":"trihex staged lateral burst","target":target,"air_stage":stage}
			if not busy and (feet>=2 or (velocity.y>0 and position.y>Vector2(stage.waypoint).y and old_y>=-0.3)):
				stage.phase="spent"
				return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"trihex staging did not clear lip","target":target,"air_stage":stage}
			return {"action":{"move":Vector2.ZERO,"primary":false},"reason":"trihex staged lift toward observed lip","target":target,"air_stage":stage}
		if not busy and (feet>=2 or (velocity.y>0 and position.y>float(stage.floor_y)+8.0)):
			stage.phase="spent"
			return {"action":{"move":Vector2(drive,0),"primary":false},"reason":"trihex staged transfer returns to footholds" if feet>=2 else "trihex staged transfer missed floor","target":target,"air_stage":stage}
		return {"action":{"move":Vector2(drive,0),"primary":false},"reason":"trihex staged flight transfer","target":target,"air_stage":stage}
	var settled := feet >= 2 and delta.length() < GOAL_RADIUS and velocity.length() < 5.0 and not landing.is_empty()
	if settled:
		action.move = Vector2.ZERO
		return {"action":action,"reason":"trihex settled on planted feet","target":target}
	if feet >= 2 and bool(landing.get("walkable",false)):
		return {"action":action,"reason":"trihex strides on observed deck","target":target}
	# A real loaded stance is an opportunity to leap toward an elevated
	# request or cross a gap. Never interpret unsupported feet as traction.
	if not busy and old_y >= -0.3 and feet >= 2 and (delta.y < -12.0 or (absf(delta.x)>22.0 and not bool(landing.get("walkable",false)))):
		action.move = Vector2(drive,-0.8)
		return {"action":action,"reason":"trihex coils from contacting feet","target":target}
	# Do not discard a committed long-line recovery simply because the
	# fall has slowed/reversed or the actor touches a lip. The live line
	# is already carrying the actor; stop when the goal is no longer above.
	if not busy and feet == 0 and delta.y < -8.0 and bool(view.get("rope_attached",false)) and view.get("previous_reason","") == "trihex rope recovery":
		var live_anchor: Vector2 = view.get("anchor",Vector2.INF)
		if live_anchor.is_finite():
			action.primary = true
			action.aim = position.direction_to(live_anchor)
			action.reel = 0.35
			return {"action":action,"reason":"trihex rope recovery","target":target,"anchor":live_anchor}
	# Short grip after actual lip collision is separate from the long line.
	# On an already held claw, move toward the goal only while it remains
	# above or nearby; release when falling toward the destination.
	if claw >= 0 and delta.y < 8.0 and not busy:
		if view.get("previous_reason", "") == "trihex pivots on live claw" and int(view.get("reason_age",0)) >= 36:
			return {"action":action,"reason":"trihex releases stale claw to replan","target":target}
		action.move = Vector2(drive,1.0)
		action.aim = position.direction_to(state.hold)
		action.trim = drive * 0.45
		return {"action":action,"reason":"trihex pivots on live claw","target":target}
	if (bool(state.get("struck",false)) or phase == "scrabble") and (int(state.get("lip",-1)) >= 0 or int(state.get("snag",-1)) >= 0) and not busy and old_y < 0.3:
		action.move = Vector2(drive,1.0)
		action.aim = Vector2(drive*0.6,-1).normalized()
		return {"action":action,"reason":"trihex seeks physical lip","target":target}
	# Air correction is a metered native rocket, reserved for ascent when
	# falling away from a higher target. The motor owns the cooldown/dose.
	if feet == 0 and delta.y < -16.0 and velocity.y > 10.0 and reserve >= 1.0 and old_y >= -0.3 and not busy and bool(state.get("struck",false)):
		action.move = Vector2(drive,-0.8)
		return {"action":action,"reason":"trihex twists toward higher goal","target":target}
	# A reserve is not an available launch without a real lip strike.
	# On an unobstructed but uncontrolled descent toward a higher goal,
	# use a measured overhead rope anchor rather than waiting for impact.
	# Exhausted-reserve recovery remains unchanged.
	var falling_without_launch := delta.y < -16.0 and velocity.y > 10.0 and not bool(state.get("struck",false)) and phase != "scrabble"
	if not busy and feet == 0 and (reserve < 1.0 or falling_without_launch) and delta.y < -8.0:
		var anchor: Vector2 = view.get("anchor",Vector2.INF) if view.get("rope_attached",false) else Vector2.INF
		if not anchor.is_finite():
			var score := -INF
			for candidate: Vector2 in anchors:
				var offset := candidate-position
				if offset.y >= -4.0: continue
				var value := offset.x * signf(delta.x) - offset.length()*0.35
				if value > score: score=value; anchor=candidate
		if anchor.is_finite() and (not view.get("primary_held",false) or view.get("rope_attached",false)):
			action.primary = true
			action.aim = position.direction_to(anchor)
			action.reel = 0.35
			return {"action":action,"reason":"trihex rope recovery","target":target,"anchor":anchor}
	return {"action":action,"reason":"trihex committed movement" if busy else "trihex observes / strides","target":target}
