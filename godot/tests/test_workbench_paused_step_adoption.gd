extends SceneTree

# Controlled immutable publications through the real Main consumer and physics
# callback. No World is started, no Rapier/native Step or rendered frame is
# manufactured, and this unit fixture supplies no timing/graphical acceptance.
const Workbench = preload("res://scripts/shared_workbench.gd")

class ControlledWorker extends "res://scripts/simulation_worker.gd":
	var packet: CyberSimulationSnapshot
	var state: Dictionary = {"generation":7,"tick":100,"paused":true}
	var failed: bool = false
	var commands: Array[Dictionary] = []
	func take_latest_snapshot(after_serial: int) -> CyberSimulationSnapshot:
		return packet if packet != null and packet.serial > after_serial else null
	func paint_state() -> Dictionary:
		return state.duplicate()
	func has_failed() -> bool:
		return failed
	func queue_lab(command: Dictionary, _require_running: bool = false, _track_live_receipt: bool = true) -> bool:
		commands.append(command.duplicate(true))
		return true

class Mechanics extends Node:
	var calls: int = 0
	func physics_tick() -> void: calls += 1

class Host extends "res://scripts/main.gd":
	var offers: Array[CyberSimulationSnapshot] = []
	var mechanical: bool = false
	var replacement: bool = false
	var reenter: bool = false
	var reentrant_attempts: int = 0
	var quarantine_on_offer: bool = false
	func workbench_mechanical_active() -> bool: return mechanical
	func workbench_mechanical_replacement_required() -> bool: return replacement
	func persistent_operation_allowed(_operation: String, _identity: Dictionary = {}) -> String: return ""
	func publish_actor_keyboard_input() -> void: pass
	func publish_actor_usable_input() -> void: pass
	func _publish_physical_body_state() -> void: pass
	func cancel_playable_course_input() -> void: pass
	func _offer_material_snapshot(snapshot: CyberSimulationSnapshot, _now_usec: int = -1) -> void:
		# Retain the exact object that reached the full normal consumer. This
		# replaces only GPU upload in this headless, unmounted unit host.
		offers.append(snapshot)
		if quarantine_on_offer: (simulation_worker as ControlledWorker).failed = true
		if reenter:
			reenter = false
			reentrant_attempts += 1
			call("_adopt_completed_paused_workbench_step")
			consume_worker_snapshot()

var checks: int = 0
var failures: int = 0
var baseline: bool = false

func _initialize() -> void:
	baseline = OS.get_cmdline_user_args().has("--baseline-control")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PAUSED_STEP_ADOPTION: "+label)

func packet(serial: int, tick: int, step: int, generation: int = 7) -> CyberSimulationSnapshot:
	var result := CyberSimulationSnapshot.new()
	result.serial = serial
	result.tick_index = tick
	result.physics_world_generation = generation
	result.render_world_generation = generation
	result.backend_name = "native-phased"
	result.lab_context = {"workbench_step_serial":step}
	result.lab_context.make_read_only()
	result.render_patch_cells = PackedByteArray([1,2,3,4])
	return result

func rig(backend: String = "native-phased") -> Host:
	var host := Host.new()
	var worker := ControlledWorker.new(false)
	host.simulation_worker = worker
	host.paused = true
	host._flight_pacing = false
	host._pubpres_trace_enabled = false
	host._workbench_same_frame_enabled = false
	host._workbench_native_rendezvous_enabled = false
	host.latest_snapshot = packet(10,100,0)
	host.latest_snapshot.backend_name = backend
	host.tower_context = host.latest_snapshot.lab_context
	host.consumed_snapshot_serial = 10
	host.worker_publication_counter.observe(10)
	worker.packet = host.latest_snapshot
	var bench := Workbench.new()
	bench.host = host
	bench.applied = {"extent":[32,32],"actors":[]}
	host.shared_workbench = bench
	check(bench.step_once(),"unchanged ordinary Step admission")
	check(bench.step_requested and bench.step_pending,"admission is not completion")
	host._physics_process(0.0)
	check(not bench.step_requested and bench.step_pending,"ordinary callback queues Step without acknowledging")
	check(worker.commands.size() == 1 and worker.commands[0].step \
		and worker.commands[0].workbench_step_serial == bench.step_serial,"one original serialized native request")
	worker.state.tick = 101
	worker.packet = packet(11,101,bench.step_serial)
	worker.packet.backend_name = backend
	return host

func release_detached(value: Variant, seen: Dictionary) -> void:
	# Unmounted production panels also retain parentless controls through
	# RefCounted helpers and arrays. Traverse fixture-owned script fields only;
	# Node.free retires actual children and no RefCounted is manually freed.
	if value is Array:
		for item: Variant in value: release_detached(item,seen)
		return
	if value is Dictionary:
		for item: Variant in value.values(): release_detached(item,seen)
		return
	if not value is Object or not is_instance_valid(value) \
		or seen.has(value.get_instance_id()): return
	seen[value.get_instance_id()] = true
	if value.get_script() != null:
		for property: Dictionary in value.get_property_list():
			if (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				release_detached(value.get(property.name),seen)
	if value is Node and value.get_parent() == null: value.free()

func close(host: Host) -> void:
	release_detached(host,{})

func positive() -> void:
	var host := rig()
	var worker: ControlledWorker = host.simulation_worker
	var bench: Control = host.shared_workbench
	var retained: CyberSimulationSnapshot = worker.packet
	var before: PackedByteArray = var_to_bytes(retained.lab_context)
	var payload: PackedByteArray = retained.render_patch_cells.duplicate()
	var physical_steps: int = host.rapier_bridge.manual_step_count()
	host._physics_process(0.0)
	if baseline:
		check(bench.step_pending and host.latest_snapshot.tick_index == 100,
			"original F callback leaves completed native Step for ordinary process adoption")
		check(host.offers.is_empty(),"original F control has not consumed publication before process")
	else:
		check(not bench.step_pending,"valid native completion adopted before ordinary process")
		check(host.latest_snapshot == retained and host.consumed_snapshot_serial == 11,"full consumer owns exact immutable publication")
		check(host.offers.size() == 1 and host.offers[0] == retained,"full material consumer receives exact payload once")
		host.consume_worker_snapshot()
		host._physics_process(0.0)
		check(host.offers.size() == 1,"ordinary process/later physics cannot consume same publication twice")
		check(not host.call("_adopt_completed_paused_workbench_step"),"completed request grants no repeated adoption")
	check(worker.commands.size() == 1,"adoption queues no additional Step")
	check(host.rapier_bridge.manual_step_count() == physical_steps,"adoption executes no Rapier step")
	check(var_to_bytes(retained.lab_context) == before and retained.render_patch_cells == payload,
		"publication and packed payload remain immutable through consumption")
	check(retained.lab_context.is_read_only(),"caller retains immutable publication after adoption")
	close(host)
	check(retained.render_patch_cells == payload and retained.lab_context.is_read_only(),
		"caller-owned publication outlives controller retirement")

func fallback() -> void:
	var host := rig("gdscript-serial-fallback")
	check(not host.call("_adopt_completed_paused_workbench_step"),"script fallback keeps ordinary adoption")
	host.consume_worker_snapshot()
	host.shared_workbench.call("reconcile_step_completion")
	check(not host.shared_workbench.step_pending and host.offers.size() == 1,
		"ordinary fallback completion retains its original serial authority")
	close(host)

func refusals() -> void:
	for kind: String in ["snapshot_generation","live_generation","malformed_state","wrong_serial","old_tick","extra_tick", \
		"render_generation","fallback","running","pending_apply","worker_start","actor_reset","frame_error","snapshot_failed"]:
		var host := rig()
		var worker: ControlledWorker = host.simulation_worker
		var bench: Control = host.shared_workbench
		match kind:
			"snapshot_generation": worker.packet.physics_world_generation = 6
			"live_generation": worker.state.generation = 8
			"malformed_state": worker.state.generation = "7"
			"wrong_serial": worker.packet = packet(11,101,bench.step_serial+1)
			"old_tick": worker.packet.tick_index = 100
			"extra_tick": worker.packet.tick_index = 102
			"render_generation": worker.packet.render_world_generation = 6
			"fallback": worker.packet.backend_name = "gdscript-serial-fallback"
			"running": host.paused = false
			"pending_apply": host.pending_microscenario_apply = {"serial":99}
			"worker_start": host.worker_start_error = ERR_UNAVAILABLE
			"actor_reset": host._actor_reset_receipt = 9
			"frame_error": host._workbench_frame_error = "controlled refusal"
			"snapshot_failed": worker.packet.simulation_failed = true
		check(not host.call("_adopt_completed_paused_workbench_step"),kind+" refuses early adoption")
		check(bench.step_pending and host.consumed_snapshot_serial == 10 and host.offers.is_empty(),
			kind+" cannot acknowledge or consume a completion")
		check(worker.commands.size() == 1,kind+" grants no execution credit")
		close(host)

func failure_and_guards() -> void:
	var host := rig()
	var worker: ControlledWorker = host.simulation_worker
	worker.failed = true
	check(not host.call("_adopt_completed_paused_workbench_step"),"failed World cannot early-complete")
	check(not host.shared_workbench.step_pending and not host.shared_workbench.step_requested \
		and host.shared_workbench.message.begins_with("Refused"),"original failure reconciliation cancels request")
	check(host.offers.is_empty(),"failed owner cannot upload retained healthy completion")
	close(host)
	host = rig()
	host.quarantine_on_offer = true
	check(not host.call("_adopt_completed_paused_workbench_step"),"failure during full consumption is not successful adoption")
	check(not host.shared_workbench.step_pending and host.shared_workbench.message.begins_with("Refused"),
		"late quarantine remains failure reconciliation rather than acknowledgement")
	close(host)
	for kind: String in ["physical_owner","mechanical","replacement"]:
		host = rig()
		if kind == "physical_owner": host.physical_actor_session = CyberPhysicalActorSession.new()
		elif kind == "mechanical":
			host.mechanical = true
			host.workbench_mechanics = Mechanics.new()
		else: host.replacement = true
		check(not host.call("_adopt_completed_paused_workbench_step"),kind+" retains its existing owner path")
		check(host.shared_workbench.step_pending and host.offers.is_empty(),kind+" receives no native-only completion")
		if kind != "physical_owner":
			host._physics_process(0.0)
			check(host.offers.is_empty() and host.shared_workbench.step_pending,kind+" callback guard precedes adoption")
		close(host)
	host = rig()
	host.reenter = true
	host._physics_process(0.0)
	check(host.reentrant_attempts == 1 and host.offers.size() == 1,"reentrant pump/consumer cannot consume twice")
	check(not host.get("_consuming_worker_snapshot") and not host.get("_adopting_paused_workbench_step"),"consumer/adoption guards retire after completion")
	close(host)

func run() -> void:
	positive()
	if not baseline:
		fallback()
		refusals()
		failure_and_guards()
	print("PAUSED_STEP_ADOPTION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"baseline_control":baseline,"scope":"Controlled immutable packets and real owner callbacks; no native/render/performance acceptance"}))
	quit(failures)
