extends "res://tests/test_workbench_session_lifetime.gd"

# A closed recovery bay gives an ordinary pointer aim and the keyboard-only
# fallback a static surface within the 192-cell winch range. No aim override.
const CARRIER := "pixeltank_recovery_crawler_virtual"
const BAY := Rect2i(76,208,228,96)
var reading_tension := false
var peak_tension := 0.0
var tension_tick := -1

func _process(delta: float) -> bool:
	super._process(delta)
	if reading_tension:
		var rig: Dictionary = ui.actor_observation(1).get("pixeltanks",{})
		var cable: Dictionary = rig.get("equipment",{}).get("tether",{})
		if cable.get("active",false) and cable.tension > peak_tension:
			peak_tension = cable.tension
			tension_tick = physical_tick()
	return false

func press(codes: Array, ticks: int, label: String) -> bool:
	var session: Node = host.physical_actor_session
	var before := int(session.workbench_control(1).accepted)
	for code: Key in codes: key(code,true)
	var success := await advance(label,ticks)
	for code: Key in codes: key(code,false)
	if not success: return false
	var lease: Dictionary = session.workbench_control(1)
	if not check(lease.accepted > before and lease.lease_remaining > 0,"pilot lease / "+label): return false
	return await advance(label+" neutral",4)

func record(label: String) -> Dictionary:
	var rig: Dictionary = ui.actor_observation(1).pixeltanks
	var gear: Dictionary = rig.equipment
	var row := {"label":label,"tick":physical_tick(),"position":rig.position,"brake":rig.brake_latched,
		"deployed":gear.outriggers_deployed,"feet":gear.outriggers,"cable":gear.tether}
	check(gear.configured and gear.fault.is_empty() and rig.fault.is_empty(),"healthy carrier / "+label)
	evidence.append(row)
	print("RECOVERY ",JSON.stringify(row))
	return row

func on_bay(point: Vector2) -> bool:
	var inner := Rect2(BAY)
	return point.is_finite() and inner.grow(1.0).has_point(point) and not inner.grow(-1.0).has_point(point)

func exercise() -> bool:
	var doc := Setup.fresh(ui.applied.liquid_policy,Vector2i(512,512))
	doc.edits = [[64,196,252,12,Setup.WALL],[64,304,252,12,Setup.WALL],
		[64,208,12,96,Setup.WALL],[304,208,12,96,Setup.WALL]]
	doc.actors.append(Setup.instance(CARRIER,1,Vector2(188,247)))
	doc.next_id = 2
	doc.selected = 1
	if not check(ui.apply(doc),"author recovery bay / "+str(ui.message)): return false
	if not await until(paused_publication,"bay ready"): return false
	if not check(ui.applied.actors[0].model == CARRIER and ui.applied.edits == doc.edits and ui.pilot_instance(1),
			"pilot the ordinary recovery crawler"): return false
	var cast := identity()
	if not check(ui.toggle_pause(),"play") or not await advance("settle",90): return false
	var idle := record("parked")
	if not check(not idle.cable.active and not idle.deployed and idle.feet.size() == 2 and not idle.brake,
			"two retracted supports and no live tether"): return false
	if not await press([KEY_H,KEY_G],70,"brake and deploy"): return false
	var supported := record("supported")
	check(supported.brake and supported.deployed,"held switches latched once")
	for i: int in 2:
		check(supported.feet[i].target > 0 and supported.feet[i].extension > idle.feet[i].extension + 1.0,
			"foot "+str(i)+" physically extends")
	if not await press([KEY_V],6,"winch"): return false
	var tether: Dictionary = record("attached").cable
	if not check(tether.active and tether.mode == "winch" and on_bay(tether.point),
			"winch hits authored static bay / "+str(tether.reason)): return false
	reading_tension = true
	var wound := await press([KEY_X],16,"wind in")
	reading_tension = false
	if not wound: return false
	var tight: Dictionary = record("reeled").cable
	evidence.append({"peak_tension":peak_tension,"tension_tick":tension_tick})
	if not check(tight.active and tight.point == tether.point and tight.length < tether.length - 1.0 and peak_tension > 0,
			"same support, shorter live line under real tension"): return false
	await capture("recovery-winch")
	if not await press([KEY_Z],16,"pay out"): return false
	var slack: Dictionary = record("paid out").cable
	check(slack.active and slack.point == tether.point and slack.length > tight.length + 1.0,"same line pays out")
	if not await press([KEY_V],6,"release winch"): return false
	var released: Dictionary = record("winch released").cable
	if not check(not released.active and released.reason == "operator","intentional winch release"): return false
	if not await press([KEY_B],6,"anchor"): return false
	var fixed: Dictionary = record("anchor").cable
	if not check(fixed.active and fixed.mode == "anchor" and on_bay(fixed.point),"static anchor attaches"): return false
	if not await press([KEY_X],10,"attempt anchor reel"): return false
	var unchanged: Dictionary = record("fixed length").cable
	check(unchanged.active and unchanged.length == fixed.length and unchanged.point == fixed.point,"anchor cannot be reeled")
	if not await press([KEY_B],6,"release anchor"): return false
	var detached: Dictionary = record("anchor released").cable
	check(not detached.active and detached.reason == "operator","intentional anchor release")
	if not await press([KEY_G,KEY_H],76,"retract and release brake"): return false
	var stowed := record("stowed")
	check(not stowed.deployed and not stowed.brake and not stowed.cable.active,"supports and brake disengaged")
	for i: int in 2:
		check(is_zero_approx(stowed.feet[i].target) and stowed.feet[i].extension < supported.feet[i].extension - 1.0,
			"foot "+str(i)+" physically retracts")
	if not check(ui.toggle_pause(),"pause") or not await until(paused_publication,"paused"): return false
	check(identity() == cast and host.physical_actor_session.workbench_control(1).lease_remaining == 0,
		"same assembly and no pending lease")
	return true
