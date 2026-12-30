extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Short, paced checks on the ordinary Annex. Pass -- --map=deckwalker
# --pilot-by-instance --desk --lighting. --guest also runs disposable Test.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Doc = preload("res://scripts/depth/workbench_layer_document.gd")
const WAIT := 120000
var times := PackedInt64Array()
var last := -1


class Pilot extends Main:
	func _actor_window_has_focus() -> bool: return true


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code,true)
	key(code,false)


func turns(count: int) -> bool:
	var target: int = host.physical_actor_session.tick+count
	if not await until(func() -> bool: return host.physical_actor_session.tick >= target,"turn %d" % target,8000): return false
	# The joint owner may already have begun work on the next interval.
	# Sample only after its payload and physical frame have been joined.
	return check(controller.settle_for_pause(),"join before inspecting turn %d" % target)


func record() -> void:
	var now := Time.get_ticks_usec()
	if last >= 0: times.append(now-last)
	last = now


func run() -> void:
	root.size = Vector2i(1440,900)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Node
	scene.set_script(Pilot)
	root.add_child(scene)
	current_scene = scene
	host = scene
	bench = host.shared_workbench
	if await until(func() -> bool: return bench.breakable.awake and not bench.busy(),"Annex shared owner",WAIT):
		controller = host.workbench_mechanics
		await exercise()
	finish()


func exercise() -> void:
	var session: Node = host.physical_actor_session
	var strip: Control = bench.deckwalker
	check(bench.pilot_id()==1 and session.deckwalker and bench.applied.deckwalker.handling.profile=="arcade","authored running rig")
	var start: Dictionary = bench.authored_start().duplicate(true)
	var layer: Dictionary = bench.strata.document()
	var cells: PackedByteArray = bench._material_baseline.cells
	var original: Dictionary = Maps.read("greenglass")
	check(original.actors.is_empty() and original.route.is_empty() and original.cells != cells,"district unchanged")
	check(root.get_visible_rect().encloses(strip.get_global_rect()),"strip fits")
	await capture("deckwalker-start")
	var old_id: int = session.get_instance_id()
	check(not bench.apply_actor_equipment(1,Setup.Deckwalker.Kit.first_index(start.deckwalker.kit)),"no live reload via old selector")
	strip._swap.pressed.emit()
	check(bench.applied.deckwalker.handling.profile=="physical","button selects Physical")
	tap(KEY_BACKSLASH)
	check(bench.applied.deckwalker.handling.profile=="arcade" and old_id==session.get_instance_id(),"key returns to Arcade without replacing body")
	var label := "DW-check-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var problem := Doc.write_named(label,start,{},bench._material_baseline,layer,false)
	if not check(problem.is_empty(),"save "+problem): return
	var restored := Doc.read_named(label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Setup._path(label)))
	if not check(restored.get("layered",false),"saved start decoded"): return
	check(restored.document==layer and restored.baseline.cells==cells,"every Play and layer byte")
	check(restored.setup==Setup.canonical_start(JSON.parse_string(JSON.stringify(start,"",true,true))),"all configuration round trip")
	if "--guest" in OS.get_cmdline_user_args():
		var guest: Node = bench.test_play
		if not await until(func() -> bool: return guest.reason().is_empty(),"Test ready"): return
		if not check(guest.request(),"Test opened"): return
		if DisplayServer.get_name()!="headless":
			if not await until(func() -> bool: return not guest.running() or not guest._receipt().is_empty(),"editor guest",WAIT): return
			guest._stop_guest()
		if not await until(func() -> bool: return not guest.running(),"Test returned",WAIT): return
		check(not guest.last_result.is_empty() and bench.authored_start()==start and host.paused,"return leaves editor intact · "+bench.message)
	if not check(bench.toggle_pause(),"play"): return
	controller.turn_finished.connect(record)
	if not await turns(8): return
	check(not strip.transfer(),"no remote takeover")
	key(KEY_D,true)
	await turns(9)
	key(KEY_D,false)
	await turns(8)
	var before: Variant = bench.goal.accepted_root(1)
	var other: Variant = bench.goal.accepted_root(2)
	if not check(before is Vector2 and other is Vector2,"accepted pilot roots"): return
	print("DECK_APPROACH ",before," ",other," ",strip._peer)
	strip._pass.pressed.emit()
	check(bench.pilot_id()==2 and before==bench.goal.accepted_root(1) and other==bench.goal.accepted_root(2),"transfer by button keeps both poses")
	await turns(6)
	tap(KEY_QUOTELEFT)
	check(bench.pilot_id()==1,"fresh transfer back")
	if bench.pilot_id()!=1: return
	await turns(4)
	var base: Vector2 = bench.goal.accepted_root(1)
	key(KEY_SPACE,true)
	await turns(17)
	key(KEY_SPACE,false)
	check(bench.goal.accepted_root(1).y<base.y-7,"jump under ordinary follow camera")
	await turns(56)
	check(strip.health==3 and bench.route.progress==0,"no normal jump injury or false device credit")
	tap(KEY_I)
	await turns(4)
	check(bench.route.progress==0,"out of reach cannot earn credit")
	check(bench.toggle_pause(),"pause")
	times.sort()
	if times.size()>0:
		records.append({"turns":times.size(),"median_us":times[times.size()/2],"p95_us":times[int(times.size()*0.95)],"max_us":times[-1]})
	var old: int = host.get_instance_id()
	var pin := Vector2i(1318,357)
	var world: Object = controller.material._world
	var saved: int = world.stored_material_at(pin.x,pin.y)
	bench.breakable.radius = 8
	check(saved!=0 and bench.breakable.blast(pin) and world.stored_material_at(pin.x,pin.y)!=saved,"hanger cut")
	# Author a one-second failure before rebuilding. No editing of live clocks.
	if not check(strip.open(),"author start"): return
	if not OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE").is_empty():
		for frame in 3: await process_frame
		await capture("deckwalker-author",strip.panel)
	strip.panel._fields.seconds.value = 1
	if not check(strip.panel.apply_start(),"apply limit · "+bench.message): return
	if not await replacement(old): return
	check(controller.material._world.stored_material_at(pin.x,pin.y)==saved,"start has original hanger")
	check(bench.applied.deckwalker.seconds==1,"authored timer")
	if host.paused: bench.toggle_pause()
	if not await until(func() -> bool: return host.paused and not bench.deckwalker.failed.is_empty(),"timer elapsed",8000): return
	check(not bench.toggle_pause() and bench.route.progress==0,"failed attempt locked")
	old = host.get_instance_id()
	if not check(bench.deckwalker.retry(),"retry"): return
	if not await replacement(old): return
	await capture("deckwalker-retry")
	check(bench._camera.selected==1 and host.current_view_size==Vector2i(320,180),"retry retains the follow camera")
	check(bench.deckwalker.failed.is_empty() and bench.deckwalker.health==3 and bench.route.progress==0 \
		and bench.pilot_id()==1 and bench._material_baseline.cells==cells and bench.strata.document()==layer,"retry restores the whole start")


func replacement(old: int) -> bool:
	if not await until(func() -> bool:
		return is_instance_valid(current_scene) and current_scene.get_instance_id()!=old and current_scene.get("shared_workbench")!=null \
			and current_scene.shared_workbench.breakable.awake and not current_scene.shared_workbench.busy(),"reinstalled",WAIT): return false
	host = current_scene
	bench = host.shared_workbench
	controller = host.workbench_mechanics
	return true
