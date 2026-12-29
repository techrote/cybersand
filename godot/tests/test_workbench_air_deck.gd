extends "res://tests/test_workbench_session_lifetime.gd"

# The test is a pilot only. It never supplies poses, thrust, gravity, contact
# or Water data. The contact observer records actual completed body pairs.
const Deck = preload("res://scripts/workbench_air_deck.gd")
const CARRY_TICKS := 100
var _watch := false
var _motion: Array[Dictionary] = []
var _last := -1
var _braking := false
var _ship_rid := 0
var _wisp_rid := 0
var _deck_top := INF
var _deck_left := INF
var _deck_right := -INF
var _skids: Array[Vector2] = []


func _read_masks() -> void:
	# Find the actual common top face of the stepped keel and the lowest
	# points of the Wisp's material rectangles in the hull's moving frame.
	var deck: Array = Catalog.definition(Deck.SHIP).parts[0].collision_rects
	for rect: Dictionary in deck:
		_deck_top = minf(_deck_top,rect.center.y-0.5*rect.size.y)
	for rect: Dictionary in deck:
		if is_equal_approx(_deck_top,rect.center.y-0.5*rect.size.y):
			_deck_left = minf(_deck_left,rect.center.x-0.5*rect.size.x)
			_deck_right = maxf(_deck_right,rect.center.x+0.5*rect.size.x)
	var plane := Catalog.definition(WISP,ui.applied.actors[1].pixelflyers)
	for rect: Dictionary in plane.parts[0].collision_rects:
		for side: float in [-1.0,1.0]:
			_skids.append(Vector2(rect.center)+Vector2(rect.size)*Vector2(side,1.0)*0.5)


func _measure() -> Dictionary:
	var boat: Dictionary = ui.body_state(1)
	var air: Dictionary = ui.body_state(2)
	var inverse := Transform2D(boat.rotation,boat.position).affine_inverse()
	var local: Transform2D = inverse * Transform2D(air.rotation,air.position)
	var floor_gap := INF
	for corner: Vector2 in _skids:
		floor_gap = minf(floor_gap,_deck_top - (local*corner).y)
	var lever: Vector2 = air.position-boat.position-Vector2(boat.center_of_mass).rotated(boat.rotation)
	var relative: Vector2 = air.linear_velocity-boat.linear_velocity-Vector2(-lever.y,lever.x)*boat.angular_velocity
	var observed: Dictionary = ui.actor_observation(1)
	var propeller: Dictionary = observed.get("boat",{})
	var hydro: Dictionary = observed.get("hydromechanics",{})
	var forces: Dictionary = ui.actor_observation(2).get("pixelflyers",{}).get("forces",{})
	return {"tick":physical_tick(),"native":native_tick(),"pilot":ui.pilot_id(),
		"ship":boat.position,"air":air.position,"velocity":boat.linear_velocity,"air_velocity":air.linear_velocity,
		"angle":boat.rotation,"relative_angle":local.get_rotation(),"local":local.origin,"gap":floor_gap,
		"relative_velocity":relative.rotated(-boat.rotation),"wet_area":hydro.get("wet_area",0.0),
		"buoyancy":hydro.get("buoyancy_impulse",Vector2.ZERO),"wetness":propeller.get("wetness",0.0),
		"propulsion":propeller.get("force",Vector2.ZERO),"thrust":forces.get("thrust",Vector2.ZERO)}


func _process(delta: float) -> bool:
	if _watch and physical_tick() >= 0 and physical_tick() != _last:
		_last = physical_tick()
		_motion.append(_measure())
	return super._process(delta)


func _approach_finished() -> bool:
	var row := _measure()
	# Pulse the normal W key to brake the descent. The target is computed
	# from the observed closing speed and distance, never a simulation edit.
	var target := sqrt(16.0*16.0 + 2.0*105.0*maxf(0.0,row.gap-5.0))
	var brake: bool = row.gap > 2.0 and row.relative_velocity.y > target
	if brake != _braking:
		key(KEY_W,brake)
		_braking = brake
	return row.gap <= 0.6 or physical_tick() > 140


func exercise() -> bool:
	var setup := Deck.build(ui.applied.liquid_policy)
	if not check(not setup.is_empty() and Setup.validate(setup).is_empty(),"two legal authored spawns"): return false
	if not check(ui.apply(setup,false,0,false,false,{},{},false),"install ordinary air deck"): return false
	if not await until(paused_publication,"deck, aircraft and native Water ready"): return false
	var session: Node = host.physical_actor_session
	var cast := identity()
	evidence.append(cast)
	if not check(ui.applied.actors.size()==2 and cast.bodies.size()==6 and session.watch_contacts(),
			"one five-part boat and one Wisp, no supporting actor"): return false
	for row: Array in cast.bodies:
		check(row[4]==cast.space,"deck and aircraft share the actual Rapier space")
	_ship_rid = cast.bodies.front()[3]
	_wisp_rid = cast.bodies.back()[3]
	_read_masks()
	var start := _measure()
	var law := Config.applied_solver(host.tower_context,Setup.WATER,host.last_uploaded_world_generation)
	evidence.append({"start":start,"water":law,"deck":[_deck_left,_deck_right,_deck_top]})
	if not check(start.gap>48.0 and law=="wave","clear airborne start over acknowledged native Wave Flow"): return false
	# Frame both spawns, then close in as the Wisp takes over the approach.
	ui.set_camera(2)
	ui.zoom_by(-1)
	ui.set_camera(1)
	await process_frame
	await capture("deck-01-approach")
	if not check(ui.pilot_instance(1) and ui.toggle_pause(),"take the platform helm"): return false
	_watch = true
	if not await advance("rearm",6): return false
	key(KEY_W,true)
	if not await advance("approach under propeller drive",26): return false
	key(KEY_W,false)
	var powered := _measure()
	evidence.append({"powered":powered})
	if not await advance("coast",3): return false
	if not check(ui.pilot_instance(2),"take Wisp controls while still airborne"): return false
	ui.zoom_by(-1)
	ui.set_camera(1)
	if not await advance("airborne rearm",3): return false
	if not await until(_approach_finished,"manual Wisp approach"): return false
	key(KEY_W,false)
	_braking = false
	if not await advance("contact",4): return false
	await capture("deck-02-touchdown")
	if not await advance("settle",24): return false
	if not check(ui.pilot_instance(1),"return to the helm with aircraft aboard"): return false
	if not await advance("helm rearm",5): return false
	var seated := _measure()
	key(KEY_W,true)
	if not await advance("loaded sailing",CARRY_TICKS): return false
	key(KEY_W,false)
	var finish := _measure()
	_watch = false
	var contacts: Array[Dictionary] = session.contact_receipts()
	check(not session.contacts_truncated(),"contact trace fits the observation budget")
	check(identity()==cast,"original bodies and session retained throughout")
	_judge(contacts,seated,finish)
	await capture("deck-03-ferry")
	if not host.paused: ui.toggle_pause()
	evidence.append({"seated":seated,"finish":finish,"contacts":contacts,"motion":_motion,"screenshots":screenshots})
	return true


func _judge(contacts: Array[Dictionary], seated: Dictionary, finish: Dictionary) -> void:
	var first := {}
	var supported := {}
	var peak_impulse := 0.0
	for row: Dictionary in contacts:
		if row.a!=1 or row.b!=2 or row.a_rid!=_ship_rid or row.b_rid!=_wisp_rid: continue
		if absf(row.normal.y)<0.85 or row.b_position.y>=row.a_position.y: continue
		# Rapier reports predictive contact points before real support.
		if absf(row.impulse.y)<=0.00001: continue
		if first.is_empty(): first = row
		peak_impulse = maxf(peak_impulse,Vector2(row.impulse).length())
		if row.tick>=seated.tick and row.tick<=finish.tick: supported[row.tick] = true
	var wet_drive := false
	var powered_ferry := false
	var braking := false
	var approach_speed := 0.0
	var at_contact := {}
	var carried := 0
	var recorded := 0
	for row: Dictionary in _motion:
		var powered: bool = row.wet_area>0.0 and row.wetness>0.0 and row.propulsion.x>0.0 and row.buoyancy.y<0.0
		if row.tick<int(first.get("tick",-1)):
			wet_drive = wet_drive or powered
			braking = braking or (row.pilot==2 and row.thrust.y<0.0)
			approach_speed = maxf(approach_speed,row.relative_velocity.y)
			at_contact = row
		if row.tick<seated.tick or row.tick>finish.tick: continue
		recorded += 1
		powered_ferry = powered_ferry or powered
		if row.local.x>_deck_left and row.local.x<_deck_right and absf(row.gap)<1.0 \
				and absf(row.relative_angle)<0.14 and row.relative_velocity.length()<5.0 and row.wet_area>0:
			carried += 1
	var hull_dx: float = finish.ship.x-seated.ship.x
	var wisp_dx: float = finish.air.x-seated.air.x
	var summary := {"first":first,"before_touch":at_contact,"peak_impulse":peak_impulse,
		"support_ticks":supported.size(),"recorded":recorded,"carried":carried,
		"hull_dx":hull_dx,"wisp_dx":wisp_dx,"powered_approach":wet_drive,"braking":braking,"powered_ferry":powered_ferry}
	evidence.append(summary)
	print("AIR_DECK ",JSON.stringify(summary))
	check(wet_drive and powered_ferry,"native Water supports a working propeller before and after touchdown")
	check(braking and not at_contact.is_empty() and approach_speed > at_contact.relative_velocity.y+5.0,
		"Wisp pilot arrests some of the descent before contact")
	check(not first.is_empty() and first.a_velocity.x>1.0 and peak_impulse>0.0,
		"upward support contact on moving hull with real impulse and matching body RIDs")
	check(supported.size()>=int(0.75*CARRY_TICKS) and recorded>=20 and carried>=recorded*0.9,
		"sustained support, low relative speed and deck clearance during loaded passage")
	check(hull_dx>10.0 and wisp_dx>10.0 and absf(hull_dx-wisp_dx)<4.0,
		"both bodies travel together on the same run")
