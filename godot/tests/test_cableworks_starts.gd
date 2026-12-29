extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Exercise named editable starts in ordinary Main. Run without --map.
# Save checks happen while editing. Again discards the later physical state.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const WAIT := 120000
var saved: Array[String] = []

func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var start := Setup.fresh(bridge.default_liquid_policy(), Vector2i(512,512))
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start,"workbench_water_options":{"workbench_worker_threads":1}})
	if not check(change_scene_to_file("res://main.tscn") == OK, "Workbench opens"):
		finish()
		return
	if await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,"Main ready",WAIT):
		host = current_scene
		bench = host.shared_workbench
		if await until(installed,"initial canvas",WAIT):
			await exercise()
	for path in saved:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	finish()

func exercise() -> void:
	var ids := Maps.DISTRICTS.keys()
	ids.erase("cableworks")
	ids.append("cableworks")
	for id: String in ids:
		var row := Maps.read(id)
		if not check(not row.has("error") and row.actors[0].model == "cw_pure" and row.route.is_empty(),id+" · intact start"): return
		check(id in Maps.DEMOLITION and Maps.MAPS.any(func(item: Array): return item[0] == id),id+" · named Breakable map")
		for candidate: String in Catalog.Cableworks.NAMES:
			var ride := Maps.with_ride(row.duplicate(true),candidate)
			var draft := Maps.make(ride,bench.session_policy())
			var error := Setup.validate(draft.setup) + Document.validate(draft.document)
			if not check(error.is_empty(),id+" · "+candidate+" · "+error): return
		var model := "cw_trihex" if id == "cableworks" else "cw_winchbug"
		if not await round_trip(id,model,row.baseline): return
	await again()

func ready_ride(model: String, previous: int) -> bool:
	if not installed() or not host.paused or bench.presenting or bench.step_pending: return false
	var session: Node = host.physical_actor_session
	return is_instance_valid(session) and session.get_instance_id() != previous and host._physical_terrain_ready \
		and session.active() and session._suspended and bench.pilot_id() == 1 and session._rigs[0].rig_id == StringName(model)

func round_trip(id: String, model: String, baseline: Dictionary) -> bool:
	print("CABLEWORKS START ",id," ",model," ",baseline.extent," ",baseline.sha256)
	if not check(Maps._install(bench,id,"",model,false),id+" · install · "+str(bench.message)): return false
	if not await until(func() -> bool: return ready_ride(model,0),id+" · "+model+" on the canvas",WAIT): return false
	var session: Node = host.physical_actor_session
	var layers: Dictionary = bench.strata.document()
	var rig: Node = session._rigs[0]
	check(rig.bodies().size() == Catalog.part_count(model) and rig.fault.is_empty(),id+" · actual articulated topology")
	if model == "cw_trihex": check(rig.bodies().size() == 7 and rig._player_controller != null,"Trihex links and controller")
	check(bench.strata.enabled() and bench.strata.play_edit_reason().is_empty(),id+" · editable Play")
	var name := "CW-%s-%s-%s" % [id,OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(name)
	if not check(not path.is_empty() and not FileAccess.file_exists(path),"unused temporary save"): return false
	bench._name.text = name
	if not check(bench.save_setup(),id+" · save · "+str(bench.message)): return false
	saved.append(path)
	var record := Document.read_named(name)
	if not check(record.get("layered",false),id+" · read · "+str(record.get("error",""))): return false
	check(record.baseline.cells == baseline.cells and record.baseline.sha256 == baseline.sha256,id+" · Play bytes and finishes")
	check(record.document == layers and record.setup.actors[0].model == model,id+" · lights, scenery and ride")
	var previous := session.get_instance_id()
	if not check(bench.load_setup(),id+" · reopen · "+str(bench.message)): return false
	if not await until(func() -> bool: return ready_ride(model,previous),id+" · reopened pilot",WAIT): return false
	check(bench._material_baseline.cells == baseline.cells and bench.strata.document() == layers,id+" · full start reinstalled")
	await process_frame
	var strip: Control = bench.cableworks
	print("CABLEWORKS HUD ",model," ",strip.get_global_rect()," ",strip._state.text)
	check(strip.is_visible_in_tree() and root.get_visible_rect().encloses(strip.get_global_rect()),id+" · pilot strip fits at 1280 × 720")
	return true

func again() -> void:
	if not check(bench.breakable.want(true),"enter Breakable"): return
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(),"shared owner",WAIT): return
	var old := host.get_instance_id()
	var previous: int = host.physical_actor_session.get_instance_id()
	var layers: Dictionary = bench.strata.document()
	var original: String = bench._material_baseline.sha256
	var world: Object = host.workbench_mechanics.material._world
	var pin := Vector2i(228,186)
	var steel: int = world.stored_material_at(pin.x,pin.y)
	bench.breakable.radius = 6
	if not check(steel != 0 and bench.breakable.blast(pin),"cut the actual hanger"): return
	check(world.stored_material_at(pin.x,pin.y) != steel,"pin is gone")
	if not check(bench.breakable.again(),"Again accepted"): return
	if not await until(func() -> bool:
		return is_instance_valid(current_scene) and current_scene.get_instance_id() != old \
			and current_scene.get("shared_workbench") != null and current_scene.shared_workbench.breakable.awake \
			and not current_scene.shared_workbench.busy(),"Again installed",WAIT): return
	host = current_scene
	bench = host.shared_workbench
	var session: Node = host.physical_actor_session
	var salvage: RefCounted = session._equipment[0].salvage
	check(session.get_instance_id() != previous and bench.pilot_id() == 1 and session._rigs[0].rig_id == &"cw_trihex","new owner and same pilot")
	check(bench._material_baseline.sha256 == original and bench.strata.document() == layers,"Again keeps authored layers")
	check(host.workbench_mechanics.material._world.stored_material_at(pin.x,pin.y) == steel,"Again restores hanger")
	check(not session._rigs[0].rope_attached and salvage.shots.is_empty() and salvage.history.is_empty(),"fresh attachments and toolkit")
