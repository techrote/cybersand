extends SceneTree

# Actual ordinary native worker Thread -> joined main-thread mechanical owner.
# The fixture configures only pre-start private state; all running-world reads
# use immutable publications until the tested custody transfer has completed.
const Worker = preload("res://scripts/simulation_worker.gd")
const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var live_workers: Array[CyberSimulationWorker] = []
var completed_cases: int = 0

class RefusingResume:
	extends "res://scripts/simulation_worker.gd"
	func _resume_native_after_mechanical_refusal() -> Error:
		return ERR_CANT_CREATE

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("CUMULATIVE_MECHANICAL_LEASE " + label)
	return value

func threaded_fixture(workers: int, supplied: CyberSimulationWorker = null,
		sampled_character: bool = false) -> CyberSimulationWorker:
	var worker: CyberSimulationWorker = Worker.new() if supplied == null else supplied
	live_workers.append(worker)
	check(worker._world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,
		"workers":workers}),"real native World configured before Thread start")
	worker._world.set_simulation_window_enabled(false)
	check(worker._world.diagnostic_fill_rect(Vector2i(0,110),Vector2i(128,4),1),"native terrain")
	check(worker._world.simulation_tick(),"initial native boundary")
	worker._workbench_extent = Vector2i(128,128)
	worker._workbench_sample = {"states":PackedFloat64Array(),"geometry":PackedFloat64Array(),
		"bodies":[],"session":1,"epoch":1}
	worker._sampled_character_enabled = sampled_character
	worker._simulation_window_enabled = false
	worker._view_size = Vector2i(128,128)
	worker._running = true
	worker._paused = true
	worker._frame_command_paused = true
	worker._workbench_pause_request_serial = 1
	check(worker._thread.start(Callable(worker,"_worker_loop")) == OK,"actual native owner Thread started")
	return worker

func wait_for_pause(worker: CyberSimulationWorker) -> bool:
	for attempt: int in range(200):
		var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
		if snapshot != null and snapshot.lab_context.get("workbench_pause_ack_serial",0) >= 1:
			return true
		await create_timer(0.005).timeout
	return false

func run_refused_handoff(resume_succeeds: bool) -> void:
	var supplied: CyberSimulationWorker = Worker.new() if resume_succeeds else RefusingResume.new()
	var worker: CyberSimulationWorker = threaded_fixture(1,supplied,true)
	check(await wait_for_pause(worker),"refusal control actual owner acknowledged Pause")
	var before: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	var refused: Dictionary = worker.workbench_mechanical_acquire(int(worker.paint_state().generation))
	check(not refused.get("accepted",true) and str(refused.get("reason","")).contains("sampled=true"),
		"live sampled owner refuses after actual join")
	check(bool(refused.get("native_owner_resumed",false)) == resume_succeeds,
		"refused handoff records actual native restart outcome")
	check(worker._thread.is_started() == resume_succeeds,"restart outcome matches live Thread ownership")
	check(worker.has_failed() != resume_succeeds,"restart refusal publishes a recoverable failed host owner")
	var after: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	check(after != null and after.tick_index == before.tick_index,"refused handoff advances no native time")
	if not resume_succeeds:
		check(after.last_tick_error.contains("restart failed"),"failed restart exposes its host error")
		check(not worker._world.has_failed(),"thread restart failure does not fabricate native corruption")
	worker.stop_worker()
	live_workers.erase(worker)

func run_case(workers: int, segments: int) -> void:
	var label: String = "workers%d/segments%d" % [workers,segments]
	var worker: CyberSimulationWorker = threaded_fixture(workers)
	if not check(await wait_for_pause(worker),label + ":actual owner acknowledged Pause"):
		worker.stop_worker()
		return
	var before: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	var before_generation: int = int(worker.paint_state().generation)
	var obsolete_body_packet := PackedFloat32Array()
	obsolete_body_packet.resize(33)
	var retired_producer: Dictionary = worker.set_rigid_body_states(obsolete_body_packet)
	check(retired_producer.get("reason","") == "workbench_body_sample_required",
		label + ":old generic body packet cannot refill the admitted Workbench mailbox")
	check(worker.set_physical_usable_state({},[],obsolete_body_packet).get("reason","") == "workbench_body_sample_required",
		label + ":old generic equipment producer cannot refill the admitted Workbench mailbox")
	check(not worker.workbench_mechanical_acquire(before_generation + 1).get("accepted",false),
		label + ":stale World generation refused without stopping original owner")
	check(worker._thread.is_started(),label + ":refused transfer keeps original Thread")
	var acquired: Dictionary = worker.workbench_mechanical_acquire(before_generation)
	if not check(acquired.get("accepted",false),label + ":joined custody transfer accepted " + str(acquired.get("reason",""))):
		records.append({"case":label,"acquire":acquired})
		worker.stop_worker()
		return
	var lease: int = acquired.lease_id
	var world: Object = acquired.world
	check(not worker._thread.is_started(),label + ":old native owner joined")
	check(world.get_tick_index() == before.tick_index,label + ":transfer did not advance paused native time")
	check(int(world.get_worker_threads()) == workers,label + ":native pool preserved")
	check(worker.start_worker(Vector2.ZERO) != OK,label + ":second native owner start refused")
	check(not worker.workbench_mechanical_pump(lease+1,true).get("accepted",false),label + ":stale lease refused")
	check(not worker.material_capture_request(acquired.generation).get("ok",false),label + ":native-only capture explicitly refuses")
	check(not worker.persistent_request({"kind":"capture","operation_id":"cmr-lease"}).get("ok",false),label + ":persistent-only capture explicitly refuses")
	check(not worker.set_rigid_body_states(PackedFloat32Array()).get("accepted",false),label + ":legacy physical publication refused")
	check(not worker.set_workbench_sample({}).get("accepted",false),label + ":old Workbench sample refused")
	check(not worker.queue_workbench_equipment({"command":"stop"}),label + ":ordinary lease refuses liquid commands")
	check(worker.set_physical_usable_state({}).get("reason","") == "mechanical_owner_active",
		label + ":old generic equipment frame refused during mechanical custody")

	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var owner: RefCounted = MaterialOwner.new()
	var admitted: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,128,128))
	if not check(admitted.get("accepted",false),label + ":actual Rapier/native material owner admitted"):
		records.append({"case":label,"material_admission":admitted})
		owner.shutdown()
		worker.workbench_mechanical_release(lease)
		worker.stop_worker()
		view.free()
		return
	check(worker.queue_emit_cells(PackedInt32Array([30,30,31,30,32,30]),7),label + ":ordinary queued Wood authoring admitted")
	var pumped: Dictionary = worker.workbench_mechanical_pump(lease,true)
	check(pumped.get("accepted",false) and pumped.get("changed",false),label + ":leased ordinary edit consumed")
	check(world.get_tick_index() == before.tick_index,label + ":paint pump advances no semantic time")
	check(owner.synchronize_population().get("accepted",false),label + ":authored material enters physical roster")
	check(owner.roster_status().body_ids.size() == 1,label + ":one physical coherent body")
	check(worker.workbench_mechanical_publish(lease).get("accepted",false),label + ":ordinary native snapshot after authoring")
	var rendered: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	check(rendered != null and rendered.lab_context.get("mechanical_lease",{}).get("active",false),label + ":ordinary publication carries lease identity")
	check(worker.take_latest_physics_snapshot() == null,label + ":obsolete physical mailbox stays retired")
	var play_status: Dictionary = worker.workbench_mechanical_pump(lease,false)
	check(play_status.get("publication_required",false) and not play_status.get("changed",true),label + ":Play status needs publication without material edits")
	check(worker.workbench_mechanical_publish(lease).get("accepted",false),label + ":Play status published")
	check(not worker.take_latest_snapshot(0).paused,label + ":immutable Play status current")
	var pause_status: Dictionary = worker.workbench_mechanical_pump(lease,true)
	check(pause_status.get("publication_required",false) and not pause_status.get("changed",true),label + ":Pause acknowledgement needs publication without material edits")
	check(worker.workbench_mechanical_publish(lease).get("accepted",false),label + ":Pause status published")
	check(worker.take_latest_snapshot(0).paused,label + ":immutable Pause status current")
	check(not worker.workbench_mechanical_publish(lease,1).get("accepted",false),label + ":uncompleted single-step is not acknowledged")
	var tick_before: int = world.get_tick_index()
	var completed: int = 0
	for interval: int in range(5):
		check(worker.workbench_mechanical_pump(lease,true).get("accepted",false),label + ":owner pre-interval pump")
		var stepped: Dictionary = owner.run_material_interval(segments)
		if not check(stepped.get("accepted",false),label + ":actual coupled interval"):
			records.append({"case":label,"interval":interval,"failure":stepped})
			break
		completed += 1
		check(world.get_tick_index() == tick_before + completed,label + ":one native tick independent of segments")
		var published: Dictionary = worker.workbench_mechanical_publish(lease,completed)
		check(published.get("accepted",false) and published.get("native_advanced",false),label + ":real single-step acknowledged")
		check(int(worker.take_latest_snapshot(0).lab_context.get("workbench_step_serial",-1)) == completed,label + ":ordinary single-step serial current")
	check(owner.observe().step == completed * segments,label + ":mechanical segment count distinct")
	check(owner.begin_interval(segments).get("accepted",false),label + ":next native interval reserved")
	check(owner.prepare_segment().get("accepted",false),label + ":native prepared frontier")
	check(not worker.workbench_mechanical_pump(lease,true).get("accepted",false),label + ":prepared native mutation refused")
	check(not worker.workbench_mechanical_publish(lease).get("accepted",false),label + ":incomplete native publication refused")
	check(owner.cancel_interval().get("accepted",false),label + ":unused preparation cancellable")
	check(worker.workbench_mechanical_pump(lease,true).get("accepted",false),label + ":cancelled clean boundary usable")
	records.append({"case":label,"native_tick_before":tick_before,"native_ticks":completed,
		"mechanical_segments":completed * segments,"native_worker_count":workers,
		"native_instance_id":world.get_instance_id(),"lease_id":lease,"actual_thread_join":true})
	owner.shutdown()
	check(not world.simulation_tick(),label + ":retired native owner cannot continue")
	check(worker.workbench_mechanical_release(lease).get("replacement_required",false),label + ":explicit replacement recovery required")
	check(not worker.workbench_mechanical_pump(lease,true).get("accepted",false),label + ":retired lease stale")
	check(not worker.queue_workbench_equipment({"command":"stop"}),label + ":retired owner refuses liquid commands")
	check(worker.start_worker(Vector2.ZERO) != OK,label + ":retired World cannot restart original Thread")
	worker.stop_worker()
	view.free()
	# Keep only unfinished fixtures in the emergency-cleanup roster. Retaining
	# every already-retired World made the 32-case sweep grow with case count.
	live_workers.erase(worker)
	completed_cases += 1

func run() -> void:
	var unstarted: CyberSimulationWorker = Worker.new()
	check(not unstarted.workbench_mechanical_acquire().get("accepted",false),"unstarted owner cannot acquire desktop lease")
	check(not unstarted._thread.is_started(),"refused unstarted owner did not create a worker")
	unstarted.stop_worker()
	await run_refused_handoff(true)
	await run_refused_handoff(false)
	var segment_counts: Array[int] = [1,4,16]
	if "--all-segments" in OS.get_cmdline_user_args():
		segment_counts.assign(range(1,17))
	for workers: int in [1,4]:
		for segments: int in segment_counts:
			await run_case(workers,segments)
	for worker: CyberSimulationWorker in live_workers:
		worker.stop_worker()
	live_workers.clear()
	check(completed_cases == 2 * segment_counts.size(),"all requested actual-engine cases reached natural cleanup")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all physical leases retired")
	print("CUMULATIVE_MECHANICAL_WORKER_LEASE ",JSON.stringify({"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,
		"scope":"actual worker Thread, cumulative native World and selected Rapier owner; ordinary UI qualification is separate"}))
	quit(0 if failures.is_empty() else 1)
