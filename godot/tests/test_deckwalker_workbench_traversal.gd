extends "res://tests/test_workbench_worlds.gd"

## One unmodified bay of the real Annex, viewed from a saved spawn at the
## bottom of its west ladder. No live pose edits or private stepping.
func wait_turns(count: int, label: String) -> bool:
	var first := physical_tick()
	var began := Time.get_ticks_usec()
	if not await until(func() -> bool:
		return physical_tick() >= first+count or (ctl != null and not ctl.active()) or host.paused,label): return false
	var actor: Dictionary = ui.actor_observation(1)
	var row := {"phase":label,"turns":physical_tick()-first,"elapsed_us":Time.get_ticks_usec()-began,
		"position":actor.get("position"),"traversal":actor.get("traversal"),"move":actor.get("action",{}).get("move")}
	print("ANNEX ",row)
	evidence.append(row)
	return check((ctl == null or ctl.active()) and not host.paused,label+" · "+str(ui.message))


func exercise() -> bool:
	current_scene = host
	take(host)
	var row := Maps.read("deckwalker")
	if not check(not row.has("error"),"Annex installed"): return false
	row.actors[0].x = 1271
	row.actors[0].y = 548
	var start := Maps.make(row,ui._liquids.bridge.default_liquid_policy())
	if not check(ui.ensure_strata().load_document(start),"Annex opens · "+str(ui.message)): return false
	if not await until(func() -> bool: return installed() and ui.applied.has("deckwalker"),"Annex settles"): return false
	ui._set_view(Vector2(1170,407),Vector2i(320,180))
	ui._select_camera_mode(1)
	ui.workspace_layout.set_collapsed(true)
	if "--fixed" not in OS.get_cmdline_user_args():
		ui.breakable.want(true)
		if not await until(func() -> bool: return ui.breakable.awake,"Breakable ready"): return false
		ctl = host.workbench_mechanics
	else: ctl = null
	var field: RefCounted = ui.foreground.traversal
	if not check(field.surfaces.has("west-shelf"),"shelf installed"): return false
	var session: Node = host.physical_actor_session
	var lip: StaticBody2D = field.surfaces["west-shelf"].body
	check(PhysicsServer2D.body_get_space(lip.get_rid()) == session.bridge._space,"same Rapier space")
	check(not field.surfaces.has("bridge-stanchion"),"railings do not block Play")
	if host.paused: ui.toggle_pause()
	if not await wait_turns(35,"lower floor"): return false
	check(ui.actor_observation(1).traversal.can_climb,"ladder reachable")
	await capture("west-foot")
	key(KEY_W,true)
	if not await wait_turns(80,"ascending"): return false
	check(ui.actor_observation(1).traversal.climbing,"climbing over real Play")
	await capture("west-climb")
	if not await wait_turns(124,"crest"): return false
	key(KEY_W,false)
	if not await wait_turns(24,"on shelf"): return false
	await capture("west-shelf")
	check(ui.actor_observation(1).traversal.surface == "west-shelf","reaches the attached deck")
	key(KEY_S,true)
	key(KEY_SPACE,true)
	if not await wait_turns(14,"through shelf"): return false
	key(KEY_S,false)
	key(KEY_SPACE,false)
	if not await wait_turns(75,"below shelf"): return false
	check(ui.actor_observation(1).position.y > 542,"drop reaches lower floor")
	if ctl == null: return true
	ctl.settle_for_pause()
	if not check(ctl.structures.cut_join("west-pin"),"one real support cut"): return false
	if not await wait_turns(8,"broken deck"): return false
	var state: Dictionary = ui.foreground.state("west-shelf")
	check(not field.surfaces.has("west-shelf") and field.surfaces.has("gantry"),"local retirement")
	check(state.phase == "physical","physical fallout admitted · "+str(state))
	check(ui.applied.structures == start.setup.structures,"live damage does not overwrite start")
	return true
