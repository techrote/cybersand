extends "res://tests/test_live_scenario_adoption.gd"

# Real inlet, retained Wisp placement, real competing native reset. Main's
# consumer alone is held between publications to force the coalescing race.
const Setup = preload("res://scripts/workbench_setup.gd")
var desktop: Control
var ui: Control


func run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	desktop = load("res://main.tscn").instantiate()
	root.add_child(desktop)
	if check(await wait_for(func() -> bool: return desktop.shared_workbench != null),"Workbench opens"):
		ui = desktop.shared_workbench
		if check(await wait_for(_ready_for_input),"Inlet Runner adopted with native terrain and visible receipt"):
			await _race()
	desktop.queue_free()
	await process_frame
	print("WORKBENCH_GENERATION_ADOPTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _ready_for_input() -> bool:
	return not ui.applied.is_empty() and not ui.busy() and not ui.pixelboats.pending() \
		and desktop.physical_actor_session != null and desktop._physical_terrain_ready \
		and desktop._workbench_world_generation == desktop.last_uploaded_world_generation \
		and desktop.last_uploaded_world_generation >= 0


func _race() -> void:
	if not desktop.paused and not check(ui.toggle_pause(),"pause before preparing"): return
	var worker: Object = desktop.simulation_worker
	var original: Dictionary = ui.applied.duplicate(true)
	var pilot: int = ui.pilot_id()
	var session: Node = desktop.physical_actor_session
	var pose: Vector2 = ui.body_state(1).position
	var original_packet: CyberSimulationSnapshot = desktop.latest_snapshot
	var original_generation: int = desktop.last_uploaded_world_generation
	var original_upload: int = desktop.last_uploaded_render_snapshot_serial
	desktop.set_process(false)
	if not check(ui.place("pxf_wisp",Vector2(405,120)),"prepare retained Wisp beside boat"): return
	var first: int = desktop._microscenario_request_serial
	if not check(await wait_for(func() -> bool:
		desktop._advance_prepared_physical_candidate()
		return worker.live_scenario_outcome(first).has("published_usec")
	),"retained Wisp committed before Main adoption"): return
	var withheld: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	var other := first + 1000
	if not check(worker.queue_lab({"scenario_reset":Pack.interaction_fixture(),"scenario_request_serial":other,
		"scenario_mode":"Inspect","sampled_character_enabled":false},true),"competing reset admitted"): return
	if not check(await wait_for(func() -> bool: return worker.live_scenario_outcome(other).has("published_usec")),
		"competing generation published"): return
	var foreign: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	print("WORKBENCH_GENERATIONS ",JSON.stringify({"installed":original_generation,
		"withheld":[withheld.serial,withheld.physics_world_generation,withheld.render_world_generation],
		"competing":[foreign.serial,foreign.physics_world_generation,foreign.render_world_generation],
		"observed":desktop.worker_publication_counter.last_serial,"consumed":desktop.consumed_snapshot_serial}))
	check(original_generation < withheld.physics_world_generation and withheld.physics_world_generation < foreign.physics_world_generation,
		"three real ordered generations")
	desktop._consume_worker_snapshot(withheld)
	check(not desktop.pending_microscenario_apply.is_empty() and desktop.latest_snapshot == original_packet,
		"even the exact prepared packet cannot adopt after its native World has been replaced")
	desktop.consume_worker_snapshot()
	desktop._consume_worker_snapshot(withheld)
	desktop.consume_worker_snapshot()
	check(desktop.pending_microscenario_apply.is_empty() and desktop._pending_physical_candidate == null \
		and worker.live_scenario_outcome(first).is_empty() and worker.live_scenario_outcome(other).status == "committed",
		"retire only the missed transaction")
	worker.acknowledge_live_scenario_outcome(other)
	check(desktop.paused and not ui.adoption_hold.is_empty() and not desktop._workbench_frame_error.is_empty(),
		"overtaken commit leaves durable hold")
	check(not ui.toggle_pause() and not ui.step_once() and not ui.step_pending,"Play and Step held")
	check(not ui.paint(Vector2i(470,240),Setup.WALL) and not ui.apply(original,true),"paint and retained apply held")
	check(desktop.latest_snapshot == original_packet and desktop.last_uploaded_world_generation == original_generation \
		and desktop.last_uploaded_render_snapshot_serial == original_upload and desktop.physical_actor_session == session \
		and ui.applied == original and ui.pilot_id() == pilot and ui.body_state(1).position == pose,
		"neither packet mutates the retained receipt, pose, roster or pilot")
	desktop.set_process(true)
	await process_frame
	await process_frame
	var restoring: bool = ui.restore_start()
	if not check(restoring,"fresh Restore start admitted from hold / "+str(ui.message)): return
	if not check(await wait_for(_ready_for_input),"Restore installs a new World and visible receipt"): return
	var restored: CyberSimulationSnapshot = desktop.latest_snapshot
	var restored_serial: int = desktop.worker_publication_counter.last_serial
	var restored_upload: int = desktop.last_uploaded_render_snapshot_serial
	check(restored.physics_world_generation > foreign.physics_world_generation and ui.adoption_hold.is_empty() \
		and desktop.physical_actor_session != session and ui.applied.actors == original.actors,"retained authored start recovered")
	# Inject a stale envelope, never mutate an immutable publication. A newer
	# serial cannot make the old generation (or only its texture) current.
	for mixed: bool in [false,true]:
		var late := CyberSimulationSnapshot.new()
		late.serial = restored_serial + 100000
		late.physics_world_generation = restored.physics_world_generation if mixed else original_generation
		late.render_world_generation = original_generation
		late.render_snapshot_serial = restored_upload + 100000
		late.lab_context = original_packet.lab_context
		desktop._consume_worker_snapshot(late)
		desktop.consume_render_snapshot(late)
		check(desktop.latest_snapshot == restored and desktop.worker_publication_counter.last_serial == restored_serial \
			and desktop.last_uploaded_render_snapshot_serial == restored_upload and ui.adoption_hold.is_empty(),
			"stale packet cannot poison either serial clock, mixed=%s" % mixed)
	if not check(ui.step_once(),"Step works after restore"): return
	check(await wait_for(func() -> bool: return not ui.step_pending and desktop.latest_snapshot.tick_index == restored.tick_index+1),
		"next real tick delivered after stale high serial")
