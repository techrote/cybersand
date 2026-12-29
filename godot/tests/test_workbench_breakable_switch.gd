extends "res://tests/test_workbench_worlds.gd"
## The Breakable switch as a hand uses it: the last word wins, whenever it is said. A World
## that never stepped first takes one ordinary step, and the switch can be let go of in
## that gap, or in the one between Structures taking the World and the World being ready.


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not await a_scene_that_cannot(): return false
	if not await an_ordinary_map(): return false
	for playing: bool in [false,true]:
		if not await let_go_before_the_handoff(playing): return false
		if not await let_go_before_it_is_ready(playing): return false
	if not await flicked(): return false
	if not await blasts_reach_the_wreck(): return false
	if not await a_layered_map(): return false
	if not await last_lift(): return false
	return await skyjack()


## Structures does not take a World with a wave driver. The switch says so, goes back, and
## the game goes on as it was.
func a_scene_that_cannot() -> bool:
	check(ui.toggle_pause(),"the inlet plays")
	ui.breakable.want(true)
	if not await until(func() -> bool: return not ui.breakable.wanted,"the switch goes back"): return false
	check(str(ui.message).contains("could not be made breakable"),"and says why / "+str(ui.message))
	for i: int in 20: await process_frame
	return check(not host.paused and not ui.breakable.awake and not host.workbench_mechanical_active(),"and the inlet plays on")


func an_ordinary_map() -> bool:
	if not host.paused: ui.toggle_pause()
	var setup: Dictionary = Setup_.fresh(ui._liquids.bridge.default_liquid_policy(),Vector2i(512,512))
	setup.edits.append([0,488,512,24,Setup_.WALL])
	setup.edits.append([200,328,12,160,31])
	setup.edits.append([160,318,120,10,31])
	if not check(ui.apply(setup),"a small map / "+str(ui.message)): return false
	return await until(func() -> bool: return settled() and Setup_.extent_of(current_scene.shared_workbench.applied) == Vector2i(512,512),"it opens")


func owned() -> bool: return ctl != null and ctl.owns_world()
func settled() -> bool:
	# A World that a restart is about to replace is still there until the end of the frame.
	return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null and not current_scene.shared_workbench.applied.is_empty() \
		and not current_scene._playable_recovery_queued and not current_scene.shared_workbench.busy() and current_scene.latest_snapshot != null


## The authored start again, not stepped yet.
func fresh(playing: bool) -> bool:
	var old: int = current_scene.get_instance_id()
	ctl = host.workbench_mechanics
	var held: bool = owned()
	if not host.paused: check(ui.toggle_pause(),"paused first, or it would play on / "+str(ui.message))
	if held or int(host.latest_snapshot.tick_index) > 0:
		check(ui.breakable.want(false) if held else ui.restore_structures_start(),"the start comes back / "+str(ui.message))
		if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and settled(),"a fresh World"): return false
		take(current_scene)
	if not await until(settled,"it settles"): return false
	ctl = host.workbench_mechanics
	return check(int(host.latest_snapshot.tick_index) == 0 and not ui.breakable.wanted,"nothing has stepped / tick %d" % int(host.latest_snapshot.tick_index)) \
		and (not playing or check(ui.toggle_pause(),"it plays"))


func stays_off(why: String, playing: bool) -> bool:
	for i: int in 90: await process_frame
	ctl = host.workbench_mechanics
	check(not ui.breakable.wanted and not ui.breakable.awake and not ui.breakable._waking,why+": Breakable is off")
	check(ctl == null or (not ctl.owns_world() and not ctl._enable_pending),why+": Structures does not hold the World")
	check(host.paused != playing,why+": it goes on as it was, %s / %s" % ["playing" if playing else "paused",ui.message])
	return true


func let_go_before_the_handoff(playing: bool) -> bool:
	if not await fresh(playing): return false
	ui.breakable.want(true)
	# A World that was playing may have made its first step already; then there is no gap to hit.
	if not await until(func() -> bool: return host.workbench_mechanics != null and (host.workbench_mechanics._enable_pending or host.workbench_mechanics.owns_world()),"the first step is asked for"): return false
	if host.workbench_mechanics.owns_world(): return check(playing,"only a World that was playing has no gap") and await until(func() -> bool: return ui.breakable.awake,"it wakes")
	ui.breakable.want(false)
	if not await stays_off("let go before the handoff",playing): return false
	return await on_again("after letting go before the handoff")


func let_go_before_it_is_ready(playing: bool) -> bool:
	if not await fresh(playing): return false
	ui.breakable.want(true)
	ui.breakable.set_process(false) # As if the frame that would have made it ready had not come.
	ui.breakable._wake()
	for i: int in 240:
		if owned(): break
		ctl = host.workbench_mechanics
		if ctl == null or not ctl._enable_pending: ui.breakable._next = 0; ui.breakable._wake()
		await process_frame
	if not check(owned() and not ui.breakable.awake,"Structures has it and Breakable is not ready"): return false
	var old: int = current_scene.get_instance_id()
	ui.breakable.want(false)
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and settled(),"the start comes back"): return false
	take(current_scene)
	if not await stays_off("let go before it was ready",playing): return false
	return await on_again("after letting go before it was ready")


func on_again(why: String) -> bool:
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,why+": it wakes again / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	return check(ctl.active() and ctl.strength and ctl.fault.is_empty(),why+": and works / "+ctl.fault)


## Many words in a row, ending on.
func flicked() -> bool:
	if not await fresh(false): return false
	for i: int in 9:
		# A word may have replaced the World and its switch: the hand finds the new one.
		if not await until(func() -> bool: return is_instance_valid(current_scene) and is_instance_valid(current_scene.get("shared_workbench")) and current_scene.shared_workbench.breakable != null,"the switch is there"): return false
		current_scene.shared_workbench.breakable.want(i%2 == 0)
		for k: int in [0,1,3,0,2,5,1,0,0][i]: await process_frame
	if not await until(func() -> bool: return settled() and current_scene.shared_workbench.breakable.awake,"nine words, and the last was on"): return false
	take(current_scene)
	return check(ui.breakable.wanted and host.workbench_mechanics.active(),"so it is on")


## A blast breaks what already came loose as well as what stands, and one that finds
## nothing says so.
func blasts_reach_the_wreck() -> bool:
	ui.breakable.radius = 10
	if not check(ui.breakable.blast(Vector2i(206,440)),"the post goes / "+str(ui.message)): return false
	if host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return not _loose().is_empty(),"the roof comes loose"): return false
	if not check(ui.toggle_pause() and host.paused,"held for a look / "+str(ui.message)): return false
	var piece: Dictionary = _loose()[0]
	var before: int = _loose().reduce(func(n: int, s: Dictionary) -> int: return n+int(s.structural),0)
	# The library's own answer to what stands and what is loose is the script's.
	var all: Array[Vector2i] = []
	for y: int in range(300,500): for x: int in range(150,350): all.append(Vector2i(x,y))
	var poses: Array = ctl.material._poses()
	var standing: Array = all.filter(func(cell: Vector2i) -> bool:
		var member: Vector2i = ctl.material._member_at(cell,poses)
		return member.x == 0 and member.y != 0)
	var said: Array = ctl.material._world.object_shard_fixed_cells(all)
	check(not standing.is_empty() and said == standing,"what stands is counted alike, %d and %d" % [said.size(),standing.size()])
	var middle: Vector2 = Transform2D(float(piece.rotation),Vector2(float(piece.position_x),float(piece.position_y)))*Vector2(float(piece.com_x),float(piece.com_y))
	check(ui.breakable.blast(Vector2i(middle)),"it can be hit again / "+str(ui.message))
	var after: int = _loose().reduce(func(n: int, s: Dictionary) -> int: return n+int(s.structural),0)
	check(after < before and ctl.fault.is_empty(),"and is broken by it, %d cells to %d / %s" % [before,after,ctl.fault])
	check(not ui.breakable.blast(Vector2i(30,30)) and str(ui.message).contains("Nothing solid"),"empty air is said to be empty / "+str(ui.message))
	return true


func _loose() -> Array:
	return ctl.material._frame.get("shards",[]).filter(func(s: Dictionary) -> bool: return s.get("has_body",false) and int(s.structural) > 0)


## What a map is made of comes back whole, however often it is broken, and the next map
## opens from the middle of a collapse.
func a_layered_map() -> bool:
	if not host.paused: ui.toggle_pause()
	if not await opens("chemworks"): return false
	var strata: Node = ui.strata
	var drawn: Dictionary = strata.layer_owner.document()
	var pilot: int = ui.pilot_id()
	var light: Dictionary = ui.lighting.values.duplicate()
	ui._set_view(Vector2(400,300),Vector2i(780,440))
	var view := [host.camera_origin,host.current_view_size]
	ui.breakable.radius = 23
	ui.breakable.tool = 1
	check(pilot > 0 and strata.enabled(),"a map with layers and someone flying")
	for playing: bool in [false,true]:
		if playing != not host.paused: ui.toggle_pause()
		var old: int = current_scene.get_instance_id()
		if not check(ui.breakable.again(),"again / "+str(ui.message)): return false
		if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and settled() and current_scene.shared_workbench.breakable.awake,"it is back"): return false
		take(current_scene)
		var why := "again, %s: " % ("playing" if playing else "paused")
		check(is_instance_valid(ui.strata) and ui.strata.enabled() and ui.strata.layer_owner.document().planes == drawn.planes,why+"every layer is there")
		check(ui.pilot_id() == pilot and ui.lighting.values == light,why+"the start's own pilot, the same light")
		check(playing or [host.camera_origin,host.current_view_size] == view,why+"the same view / %s" % str([host.camera_origin,host.current_view_size]))
		check(ui.breakable.radius == 23 and ui.breakable.tool == 1,why+"the same tool")
		check(host.paused != playing,why+"and it goes on as it was")
	if not host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return host.paused and not ui.busy(),"held to choose a map"): return false
	if not await opens("hydrofarm"): return false
	check(ui.strata.enabled() and ui.pilot_id() == 1 and str(ui._name.text) == "hydrofarm","the next map is all there")
	return check(ui.breakable.awake and host.workbench_mechanics.active(),"and breakable, as it says")


func opens(id: String) -> bool:
	var maps: Script = load("res://scripts/workbench_exemplar_maps.gd")
	if not check(maps.open(ui,id),"open "+id+" / "+str(ui.message)): return false
	for box: Node in ui.get_children():
		if box is ConfirmationDialog and box.title == "Open this map?" and not box.is_queued_for_deletion(): box.confirmed.emit(); box.hide()
	if not await until(func() -> bool: return settled() and str(current_scene.shared_workbench._name.text) == id and current_scene.shared_workbench.breakable.awake,id+" opens and is breakable / "+str(ui.message if is_instance_valid(ui) else "")): return false
	take(current_scene)
	return true


func last_lift() -> bool:
	if not host.paused: ui.toggle_pause()
	if not await opens("lastlift"): return false
	if not await until(func() -> bool: return is_instance_valid(ui.breakable._inspect),"Supports button"): return false
	ui.breakable._inspect.button_pressed = true
	var samples: Control = ui.breakable._supports
	if not check(not samples.fixed.is_empty() and samples.lost.is_empty(),"Start samples standing deck"): return false
	ui.breakable.radius = 14
	if not check(ui.breakable.blast(Vector2i(384,380)),"Release the deck"): return false
	if host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return not _loose().is_empty(),"loose bridge"): return false
	if not await until(func() -> bool: return not samples.lost.is_empty(),"fixed samples lost to cut"): return false
	ui.breakable._inspect.button_pressed = false
	key(KEY_D,true)
	var crossed := await until(func() -> bool: return ui.route.progress == 1 or ctl.completed_intervals > 940,"Drive across to east dock")
	key(KEY_D,false)
	print("LAST_LIFT ",ui.body_state(1).get("position")," turns ",ctl.completed_intervals," loose ",loose()," progress ",ui.route.progress)
	return check(crossed and ui.route.progress == 1 and ctl.fault.is_empty(),"Scout reaches east dock after the cut")


func skyjack() -> bool:
	if not host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return host.paused and not ui.busy(),"ready to fly"): return false
	if not await opens("skyjack"): return false
	ui.breakable.radius = 14
	if not check(ui.breakable.blast(Vector2i(220,252)),"release hatch"): return false
	if host.paused: ui.toggle_pause()
	await spend(55)
	if not check(_loose().size()==1,"hatch on stop"): return false
	key(KEY_W,true)
	key(KEY_F,true)
	await spend(84)
	if not check(ui.route.progress==1 and ui.body_state(1).position.y>250,"Wisp against the loose hatch"): return false
	for x: int in [242,260]:
		if not check(ui.breakable.blast(Vector2i(x,258)),"break jammed lip"): return false
		await spend(12)
	var clear := await until(func() -> bool: return ui.route.progress==2 or ctl.completed_intervals>320,"clear shaft")
	key(KEY_F,false)
	key(KEY_W,false)
	return check(clear and ui.route.progress==2 and ctl.fault.is_empty(),"Wisp flies through the opening")
