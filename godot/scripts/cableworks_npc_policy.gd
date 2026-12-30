extends RefCounted
## Goal-directed Cableworks policy. Only submits normal pilot input.
const MODELS := ["cw_pure", "cw_sidejet", "cw_hauler", "cw_winchbug"]
const PROBE_X := [0.0, 0.24, -0.24, 0.46, -0.46, 0.68, -0.68, 0.86, -0.86]
const GOAL_RADIUS := 9.0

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
	var sidejet := profile == "cw_sidejet"
	var hauler := profile == "cw_hauler"
	var winchbug := profile == "cw_winchbug"
	var movement := clampf((delta.x - 0.20 * velocity.x) / 18.0, -1.0, 1.0)
	var action := {"move":Vector2(movement,0.0), "primary":false}
	if not landing.is_empty():
		# On a real local deck, walking is safer than immediately throwing
		# another hook. Countersteer through the ordinary contact motor.
		if grounded and delta.length() <= GOAL_RADIUS and velocity.length() <= 4.0:
			action.move = Vector2(0,1) if hauler or winchbug else Vector2.ZERO
			return {"action":action,"reason":"settled on alternate support" if target != goal else "settled on goal support","target":target}
		if grounded and (bool(landing.walkable) or delta.length() <= GOAL_RADIUS):
			if winchbug:
				# The wide heavy shoes are more effective than the air pump. Drive
				# toward the support slowly; stop driving while braking momentum.
				var brake := absf(delta.x) < 7.0 or velocity.x * side > 16.0
				action.move = Vector2(0.0 if brake else clampf((delta.x - 0.45 * velocity.x) / 15.0,-0.85,0.85),1.0 if brake else 0.0)
				return {"action":action,"reason":"winchbug braces on approach" if brake else "winchbug drives on supported deck","target":target}
			action.move = Vector2(clampf((delta.x - 0.30 * velocity.x) / 14.0,-1.0,1.0), 1.0 if hauler and (absf(delta.x)<6.0 or velocity.x*side>24.0) else 0.0)
			return {"action":action,"reason":"walk / brake on alternate deck" if target != goal else "walk / brake on goal deck","target":target}
		# Descend into the observed pocket instead of immediately recasting.
		# Require slow lateral motion; if the estimate misses, the normal
		# live-support recovery resumes outside this small capture envelope.
		if not grounded and delta.y >= -4.0 and absf(delta.x - 0.18 * velocity.x) < 7.0 and absf(velocity.x) < 24.0:
			return {"action":action,"reason":"release into alternate landing" if target != goal else "release into observed landing","target":target}
	if sidejet and (attached or not grounded) and absf(delta.x) > 20.0 and velocity.x * side < 18.0 and float(cable.get("reserve",0.0)) >= 1.0 and int(cable.get("jet",0)) == 0:
		action.cw_jet = int(side)
	if grounded and delta.length_squared() < GOAL_RADIUS * GOAL_RADIUS and not landing.is_empty():
		action.move = Vector2.ZERO
		action.erase("cw_jet")
		return {"action":action,"reason":"goal nearby"}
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
			return {"action":action,"reason":"release on forward momentum","anchor":hook}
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
		return {"action":action,"reason":"reset cast after loss"}
	if best.is_finite():
		action.aim = position.direction_to(best)
		action.primary = true
		action.reel = 0.45 if winchbug else 0.70
	return {"action":action,"reason":"cast at live support" if best.is_finite() else "approach / recover", "anchor":best}
