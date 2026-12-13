extends SceneTree

# Real native owner with a deterministic monotonic callback clock. The control
# independently advances its fixed tick count: this is semantic rate admission,
# not elapsed browser gameplay performance or a batched benchmark.
const Worker = preload("res://scripts/simulation_worker.gd")
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WEB_SYNCHRONOUS_PACING: " + label)

func _initialize() -> void:
	_run.call_deferred()

func frame(worker: RefCounted, paused: bool) -> void:
	worker.set_frame_state(0.0,false,paused,Vector2i(64,64),Vector2i.ZERO,
		Vector2i(128,128),0,0,true,false,true)

func tick_control(control: Object, count: int) -> void:
	for index: int in range(count):
		control.prepare_rigid_body_coupling(PackedFloat32Array(),true)
		check(control.simulation_tick(),"independent control fixed tick completes")

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		check(false,"source-matched native adapter is required")
		finish()
		return
	var worker := Worker.new(false,true)
	var control: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var config := {"extent":Vector2i(128,128),"workers":1}
	check(worker._world.diagnostic_reset(config),"bounded native owner fixture constructs")
	check(control.diagnostic_reset(config),"independent native control fixture constructs")
	frame(worker,true)
	check(worker.start_worker(Vector2(48,20)) == OK,"synchronous owner starts")
	worker._sampled_character_enabled = false
	worker.set_engine_lab_pixel_pacing(20,false)
	check(worker._advance_synchronous_at_usec(0),"paused startup services without timer admission")
	var initial: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	check(initial != null and not initial.simulation_failed,"native owner remains healthy")
	if initial == null or initial.simulation_failed:
		worker.stop_worker()
		finish()
		return
	check(worker.queue_emit_disc(40,20,3,2),"ordinary paused brush is admitted")
	control.emit_disc(40,20,3,2,0)
	check(worker._advance_synchronous_at_usec(1),"paused brush is promptly serviced")
	check(int(worker._world.tick_index) == 0,"paused setup has no native tick")
	Worker.apply_world_execution_settings(control,false,true,false,true,Vector2i(64,64),
		Vector2i.ZERO,Vector2i(128,128),0,0)
	var initial_hash: String = worker._world.get_physical_state_hash()
	frame(worker,false)
	var initial_turns: int = worker.execution_owner_status().synchronous_turns
	var admitted := 0
	for index: int in range(100):
		var before: int = int(worker._world.tick_index)
		var served: bool = worker._advance_synchronous_at_usec(1000000 + index*10000)
		if served: admitted += 1
		var after: int = int(worker._world.tick_index)
		check(after-before == (1 if served else 0),"each callback admits at most one ordinary native tick")
	check(admitted == 20,"20 Hz admits exactly 20 turns across 100 callbacks in one second")
	check(int(worker._world.tick_index) == 20,"native tick progression follows the selected target rate")
	check(worker.execution_owner_status().synchronous_turns-initial_turns == 20,
		"held callbacks do not invent owner turns")
	check(worker.execution_owner_status().synchronous_rate_holds == 80,
		"rate holds remain separate from native progression")
	check(worker._world.get_physical_state_hash() != initial_hash,
		"Sand physically evolves across the paced ticks")
	tick_control(control,20)
	check(worker._world.get_physical_state_hash() == control.get_physical_state_hash(),
		"paced native state exactly matches twenty independent fixed ticks")

	frame(worker,true)
	check(worker.queue_emit_disc(55,20,3,2),"paused edit after running is admitted")
	control.emit_disc(55,20,3,2,0)
	check(worker._advance_synchronous_at_usec(1995000),"pause and edit bypass an unexpired running deadline")
	check(int(worker._world.tick_index) == 20,"pause does not create a hidden tick")
	check(worker._world.get_physical_state_hash() == control.get_physical_state_hash(),
		"prompt paused edit retains exact native state")
	check(worker.execution_owner_status().synchronous_next_tick_usec == -1,"paused service clears timer debt")

	frame(worker,false)
	check(worker._advance_synchronous_at_usec(2001000),"resume admits one current turn without inherited debt")
	check(int(worker._world.tick_index) == 21,"resume admits one native tick")
	check(worker._advance_synchronous_at_usec(5000000),"a long tab gap admits a single bounded turn")
	check(int(worker._world.tick_index) == 22,"a long tab gap does not batch simulation catch-up")
	check(not worker._advance_synchronous_at_usec(5000000),"excess stale debt is rebased before another turn")
	check(int(worker._world.tick_index) == 22,"same-time callback after rebase has no hidden tick")

	worker.set_engine_lab_pixel_pacing(10,false)
	check(worker._advance_synchronous_at_usec(5100000),"rate change resets the prior deadline")
	check(not worker._advance_synchronous_at_usec(5199999),"10 Hz refuses an early callback")
	check(worker._advance_synchronous_at_usec(5200000),"10 Hz admits the next due turn")
	check(int(worker._world.tick_index) == 24,"changed native rate produces only its due ticks")
	worker.set_engine_lab_pixel_pacing(40,false)
	check(worker._advance_synchronous_at_usec(5300000),"higher target rate starts with one bounded turn")
	check(not worker._advance_synchronous_at_usec(5324999),"40 Hz refuses an early callback")
	check(worker._advance_synchronous_at_usec(5325000),"40 Hz admits its due turn")
	check(int(worker._world.tick_index) == 26,"rate changes retain exact execution count")
	tick_control(control,6)
	check(worker._world.get_physical_state_hash() == control.get_physical_state_hash(),
		"pause, tab gap and rate changes retain the exact native state sequence")
	var turns: int = worker.execution_owner_status().synchronous_turns
	check(not worker._advance_synchronous_at_usec(-1),"invalid monotonic clock refuses service")
	check(worker.execution_owner_status().synchronous_turns == turns,"clock refusal adds no owner work")
	worker.stop_worker()
	check(not worker._advance_synchronous_at_usec(6000000),"retired owner refuses a due callback")
	check(worker.execution_owner_status().synchronous_turns == turns,"retirement preserves turn accounting")
	worker = null
	control = null
	check_paused_step()
	finish()


func check_paused_step() -> void:
	# Install an actual current Workbench through its ordinary owner command;
	# do not synthesize paused-step eligibility, publications or native ticks.
	var fixture: Dictionary = Fixture.create(1)
	check(not fixture.has("error"),"real Workbench step fixture constructs")
	if fixture.has("error"): return
	var worker := Worker.new(false,true)
	worker.set_physical_actor_epoch(31)
	worker.set_frame_state(0,false,true,Vector2i(256,256),Vector2i.ZERO,
		Vector2i(512,512),0,0,true,false,true)
	check(worker.start_worker(Vector2(24,222)) == OK,"step owner starts")
	worker.set_engine_lab_pixel_pacing(1,false)
	var policy: PackedInt32Array = fixture.bridge.default_liquid_policy()
	check(worker.queue_lab({"scenario_reset":fixture.checked.definition,"scenario_request_serial":1,
		"scenario_mode":"Inspect","sampled_character_enabled":false,
		"runtime_enclosure_recovery_enabled":false,"exploratory_actor_definitions":[],
		"liquid_policy":policy,"controlled_liquid_setup":fixture.options}),"ordinary Workbench install admits")
	var installed: CyberSimulationSnapshot
	for index: int in range(8):
		worker._advance_synchronous_at_usec(index*10000)
		installed = worker.take_latest_snapshot(-1)
		if installed != null and installed.lab_context.get("scenario_request_serial",-1) == 1 \
				and installed.lab_context.get("scenario_request_applied",false): break
	var ready: bool = installed != null and not installed.simulation_failed \
		and installed.lab_context.get("scenario_request_applied",false)
	check(ready,"ordinary native Workbench install publishes")
	if not ready:
		worker.stop_worker()
		return
	worker.set_frame_state(0,false,false,Vector2i(256,256),Vector2i.ZERO,
		Vector2i(512,512),0,0,true,false,true)
	check(worker._advance_synchronous_at_usec(1000000),"one running Workbench turn establishes a future deadline")
	check(int(worker._world.tick_index) == 1,"running Workbench advances exactly once")
	var former_deadline: int = worker.execution_owner_status().synchronous_next_tick_usec
	check(former_deadline == 2000000,"1 Hz establishes the expected monotonic deadline")
	worker.set_frame_state(0,false,true,Vector2i(256,256),Vector2i.ZERO,
		Vector2i(512,512),0,0,true,false,true)
	check(worker._advance_synchronous_at_usec(1100000),"pause acknowledgement bypasses the running deadline")
	var paused: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	check(paused.paused and paused.tick_index == 1,"pause publishes without another native tick")
	var serial: int = int(paused.lab_context.get("workbench_step_serial",0))+1
	var fence := {"generation":paused.physics_world_generation,"tick":paused.tick_index,
		"serial":serial,"pause_ack":int(paused.lab_context.get("workbench_pause_ack_serial",-1))}
	var admitted: Dictionary = worker.try_queue_paused_step(
		{"step":true,"workbench_step_serial":serial,"scenario_mode":"Inspect"},fence)
	check(admitted.get("accepted",false),"actual fenced paused Step is admitted")
	check(1100001 < former_deadline and worker._advance_synchronous_at_usec(1100001),
		"explicit Step is serviced before the former running deadline")
	var completed: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
	check(completed.tick_index == 2 and not completed.simulation_failed,"explicit Step advances exactly one healthy native tick")
	var disposition: Dictionary = completed.lab_context.get("paused_step_disposition",{})
	check(disposition.get("state","") == "completed" and disposition.get("serial",-1) == serial \
		and disposition.get("token",-1) == admitted.get("token",-2),
		"healthy owner publication acknowledges the exact accepted Step token and serial")
	check(completed.lab_context.get("workbench_step_serial",-1) == serial,
		"immutable completion publishes the same Step serial")
	check(worker.execution_owner_status().synchronous_next_tick_usec == -1,
		"explicit paused Step leaves no future resume deadline")
	tick_control(fixture.world,2)
	check(worker._world.get_physical_state_hash() == fixture.world.get_physical_state_hash(),
		"running tick and explicit Step match the independent native state")
	check(worker._advance_synchronous_at_usec(1100002),"next paused callback remains serviceable")
	check(int(worker._world.tick_index) == 2,"next paused callback cannot repeat the completed Step")
	worker.stop_worker()
	worker = null
	fixture = {}

func finish() -> void:
	print("WEB_SYNCHRONOUS_PACING ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"real native target-rate admission and exact state; browser timing qualified separately"}))
	quit(0 if failures.is_empty() else 1)
