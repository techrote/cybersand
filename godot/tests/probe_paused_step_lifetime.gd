extends "res://tests/test_workbench_step_material_completion.gd"

# Supplemental real-owner adversary; the registered original33 fixture remains
# byte-for-byte unchanged. Only retained delivery and a bounded preclaim gate
# are test seams. Main never reads or mutates the live native World.
const Delivery = preload("res://tests/play_life010_live_delivery_worker.gd")
var live_worker: RefCounted
var lifetime_rows: Array[Dictionary] = []
var output_directory: String
var actual_admissions: Array[Dictionary] = []

class StepWorker:
	extends "res://tests/play_life010_live_delivery_worker.gd"
	var capture_step: Dictionary = {}

	func capture_completed_step(serial: int, generation: int, tick: int) -> bool:
		if not capture_step.is_empty() or packets.size() >= MAX_PACKETS: return false
		capture_step = {"serial":serial, "generation":generation, "tick":tick}
		return true

	func take_latest_snapshot(after_serial: int) -> CyberSimulationSnapshot:
		var packet: CyberSimulationSnapshot = super.take_latest_snapshot(after_serial)
		if packet != null and not capture_step.is_empty() \
			and packet.physics_world_generation == capture_step.generation \
			and packet.tick_index == int(capture_step.tick) + 1 \
			and packet.lab_context.get("workbench_step_serial", -1) == capture_step.serial \
			and packet.world_revision == packet.simulation_world_revision \
			and packet.render_tick_index == packet.tick_index:
			var bytes: PackedByteArray = packet_bytes(packet)
			packets.append({"name":"actual_changed_step_completion", "packet":packet,
				"completion_disposition":packet.lab_context.get("paused_step_disposition",{}).duplicate(true),
				"sha256":digest(bytes), "json_sha256":digest(JSON.stringify(packet_values(packet)).to_utf8_buffer()),
				"size":bytes.size(), "serial":packet.serial, "native_tick":packet.tick_index,
				"epoch":packet.rigid_body_epoch, "world_generation":packet.render_world_generation,
				"captured_usec":Time.get_ticks_usec(), "published_usec":packet.published_usec,
				"owner":get_instance_id(), "owner_running":_thread.is_started() and _thread.is_alive()})
			capture_step = {}
		return packet

	func retire_unclaimed_gate() -> bool:
		_gate_mutex.lock()
		var unused: bool = bool(_gate.get("armed",false)) and not bool(_gate.get("extracted",false))
		if unused:
			_gate.armed = false
			_gate.returned = true
			_gate["unused_reason"] = "ordinary_Physics_Step_route"
			_gate_history.append(_gate.duplicate(true))
		_gate_mutex.unlock()
		return unused

	func release_gate(from_stop: bool = false) -> void:
		if not from_stop:
			super.release_gate(false)
			return
		# The inherited delivery seam requests release before production stop
		# cancels the intent. Wait for that real authority change so this seam
		# cannot create a scheduling race that claims a tick before shutdown.
		_gate_mutex.lock()
		_gate["stop_release_requested"] = true
		_gate["stop_release_requested_usec"] = Time.get_ticks_usec()
		_gate_mutex.unlock()

	func _check_paused_step_owner(command: Dictionary, conflicting_turn: bool, claim: bool = false) -> bool:
		var held: bool = false
		_gate_mutex.lock()
		if claim and bool(_gate.get("armed", false)):
			held = true
			_gate.armed = false
			_gate.extracted = true
			_gate["command"] = command.duplicate(true)
			_gate["generation_before"] = _world_generation
			_gate["tick_before"] = int(_world.tick_index)
			_gate["extracted_usec"] = Time.get_ticks_usec()
		_gate_mutex.unlock()
		if held:
			var deadline: int = Time.get_ticks_usec() + GATE_TIMEOUT_USEC
			while true:
				_mutex.lock()
				var stopped: bool = not _running
				_mutex.unlock()
				_gate_mutex.lock()
				if bool(_gate.get("stop_release_requested", false)) and stopped:
					_gate.released = true
					_gate.release_from_stop = true
					_gate["released_usec"] = Time.get_ticks_usec()
				var released: bool = bool(_gate.released)
				if not released and Time.get_ticks_usec() >= deadline:
					_gate.timed_out = true
					_gate.released = true
					released = true
				_gate_mutex.unlock()
				if released: break
				OS.delay_usec(1000)
		var admitted: bool = super._check_paused_step_owner(command, conflicting_turn, claim)
		if held:
			_gate_mutex.lock()
			_gate.returned = true
			_gate["admitted"] = admitted
			_gate["generation_after"] = _world_generation
			_gate["tick_after"] = int(_world.tick_index)
			_gate["returned_usec"] = Time.get_ticks_usec()
			_gate_history.append(_gate.duplicate(true))
			_gate_mutex.unlock()
		return admitted

class ObservedMain:
	extends "res://scripts/main.gd"
	var delivery_observations: Array[Dictionary] = []
	var actual_step_admissions: Array[Dictionary] = []

	func try_enqueue_paused_workbench_step(bench: Control, fence: Dictionary) -> Dictionary:
		var admission: Dictionary = super.try_enqueue_paused_workbench_step(bench,fence)
		actual_step_admissions.append({"fence":fence.duplicate(true),"admission":admission.duplicate(true)})
		return admission

	func _ready() -> void:
		# Replace the unstarted allocation exactly as the original LIFE010 seam.
		simulation_worker = StepWorker.new()
		super._ready()

	func publication_values() -> Dictionary:
		if latest_snapshot == null: return {}
		return {"generation":latest_snapshot.render_world_generation,
			"tick":latest_snapshot.tick_index, "serial":latest_snapshot.serial,
			"consumed_serial":consumed_snapshot_serial,
			"revision":latest_snapshot.simulation_world_revision,
			"render_revision":latest_snapshot.world_revision,
			"uploaded_generation":last_uploaded_world_generation,
			"uploaded_revision":last_uploaded_revision,
			"uploaded_serial":last_uploaded_render_snapshot_serial,
			"image_sha256":Delivery.digest(image.get_data()),
			"current_sha256":Delivery.digest(_presentation_current_bytes),
			"previous_sha256":Delivery.digest(_presentation_previous_bytes),
			"pending":shared_workbench.step_pending, "step_serial":shared_workbench.step_serial,
			"rejected":worker_publication_counter.rejected}

	func consume_worker_snapshot() -> void:
		var worker: StepWorker = simulation_worker as StepWorker
		var previous_count: int = worker.deliveries.size()
		var before: Dictionary = publication_values() if worker.delivery_slot >= 0 else {}
		super.consume_worker_snapshot()
		if worker.deliveries.size() > previous_count:
			delivery_observations.append({"before":before, "after":publication_values(),
				"delivery":worker.deliveries[-1].duplicate(true)})

func deliver_completion(label: String) -> bool:
	var count: int = host.delivery_observations.size()
	if not require(live_worker.deliver(0, label), label + " delivery seam armed"): return false
	if not await until(func() -> bool: return host.delivery_observations.size() == count + 1,
		label + " automatic Main observes retained completion"): return false
	var observation: Dictionary = host.delivery_observations[-1]
	var before: Dictionary = observation.before.duplicate(true)
	var after: Dictionary = observation.after.duplicate(true)
	var rejected_before: int = int(before.rejected)
	var rejected_after: int = int(after.rejected)
	before.erase("rejected")
	after.erase("rejected")
	require(rejected_after == rejected_before + 1, label + " authoritative counter refuses old serial")
	require(before == after, label + " refuses before every material/Step/publication mutation")
	require(observation.delivery.captured_sha256 == observation.delivery.delivery_sha256,
		label + " exact retained immutable bytes unchanged")
	lifetime_rows.append({"label":label, "observation":observation})
	return true

func cell_only_pause_current(expected_generation: int) -> bool:
	if not idle() or not image_current(): return false
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var paint: Dictionary = live_worker.paint_state()
	return generation() == expected_generation and snapshot.physics_world_generation == expected_generation \
		and host.physical_actor_session == null and snapshot.paused \
		and bool(snapshot.lab_context.get("paused_step_cell_only", false)) \
		and bool(paint.get("paused", false)) and paint.get("generation", -1) == expected_generation \
		and paint.get("tick", -1) == snapshot.tick_index \
		and paint.get("revision", -1) == snapshot.simulation_world_revision

func await_cell_only_pause(label: String) -> bool:
	var expected_generation: int = generation()
	return await until(func() -> bool: return cell_only_pause_current(expected_generation),
		label + " actual immutable paused cell-only publication")

func queue_at_actual_claim(label: String) -> bool:
	# Ordinary UI Step may conservatively retain its original physics route.
	# Such a genuine completed Step is recorded and settles before one further
	# attempt; it is never labelled a reserved claim. Two attempts per case keep
	# the inherited four-gate bound across cancellation and shutdown.
	for attempt: int in range(2):
		if not await await_cell_only_pause(label + " attempt " + str(attempt)): return false
		var before: int = host.latest_snapshot.tick_index
		if not require(live_worker.arm_gate(label),label + " bounded preclaim gate armed"): return false
		if not require(panel.step_once(),label + " ordinary Step requested"): return false
		if panel.early_native_step_pending():
			return await until(func() -> bool: return bool(live_worker.gate_state().get("extracted",false)),
				label + " actual owner reaches reserved preclaim gate")
		if not require(live_worker.retire_unclaimed_gate(),label + " unused seam retired without touching native owner"): return false
		if not await until(func() -> bool: return idle() and image_current() and host.latest_snapshot.tick_index == before + 1,
			label + " actual ordinary fallback Step settles"): return false
	return require(false,label + " no reserved owner claim observed in two genuine UI attempts")

func gate_cancel_with_real_reset() -> bool:
	if not await install_material_fixture(true): return false
	if not await await_cell_only_pause("reset gate baseline"): return false
	var before := state_row("before_preclaim_reset")
	if not await queue_at_actual_claim("reset_before_native_claim"): return false
	# Existing ordinary Main F5/MicroScenario reset route, preserving the
	# complete source and publication transaction. No direct World access.
	host.microscenario_reset()
	var cancelled: Dictionary = live_worker.paint_state().get("paused_step_disposition", {})
	require(cancelled.get("state", "") == "cancelled" and cancelled.get("reason", "") == "superseded_by_control",
		"ordinary Main reset cancels the genuine unclaimed Step")
	live_worker.release_gate()
	if not await until(func() -> bool: return bool(live_worker.gate_state().get("returned", false)),
		"actual owner rechecks cancelled claim"): return false
	var gate: Dictionary = live_worker.gate_state()
	require(not gate.timed_out and not gate.admitted and gate.tick_before == gate.tick_after \
		and gate.generation_before == gate.generation_after,
		"cancelled claim executes no native Step and no substitute completion")
	if not await until(func() -> bool: return generation() > int(before.generation) and image_current(),
		"actual reset replacement publishes a new World"): return false
	require(host.latest_snapshot.tick_index == 0, "replacement starts at its own native tick zero")
	lifetime_rows.append({"label":"cancel_and_replace", "before":before,
		"cancelled":cancelled, "gate":gate, "after":state_row("after_real_reset")})
	return await deliver_completion("late_completion_after_replacement")

func close_at_real_claim() -> void:
	if await install_material_fixture(true) and await await_cell_only_pause("stop gate baseline"):
		await queue_at_actual_claim("stop_before_native_claim")
	var held: RefCounted = live_worker
	actual_admissions = host.actual_step_admissions.duplicate(true)
	host.queue_free()
	await process_frame
	await process_frame
	require(not is_instance_valid(host) and not held._thread.is_started(), "normal Main exit frees host and joins native owner")
	var gate: Dictionary = held.gate_state()
	require(gate.get("returned", false) and gate.get("release_from_stop", false) \
		and not gate.get("timed_out", true) and not gate.get("admitted", true) \
		and gate.get("tick_before", -1) == gate.get("tick_after", -2),
		"normal stop releases bounded seam and rejects claim without ticking")
	var disposition: Dictionary = held.paint_state().get("paused_step_disposition", {})
	require(disposition.get("state", "") == "cancelled", "stopped real Step has a cancelled terminal disposition")
	var packets: Array = held.save_packets(output_directory, "real-step-lifetime")
	for packet: Dictionary in packets:
		require(packet.artifact_written and packet.sha256 == packet.retired_sha256 \
			and packet.json_sha256 == packet.retired_json_sha256,
			"complete native packet remains immutable after replacement and worker join")
	lifetime_rows.append({"label":"stop_join", "gate":gate, "disposition":disposition,
		"packets":packets, "worker_joined":not held._thread.is_started(), "host_freed":not is_instance_valid(host)})
	host = null
	panel = null


func copied_probe_status() -> Dictionary:
	if not is_instance_valid(host): return {"host_freed":true}
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	return {"generation":generation(), "tick":snapshot.tick_index if snapshot != null else -1,
		"snapshot_serial":snapshot.serial if snapshot != null else -1,
		"snapshot_paused":snapshot.paused if snapshot != null else false,
		"cell_only":snapshot.lab_context.get("paused_step_cell_only",false) if snapshot != null else false,
		"idle":idle(), "image_current":image_current(), "main_paused":host.paused,
		"pending_step":panel.step_pending, "main_error":host.microscenario_error,
		"pending_replacement":not host.pending_microscenario_apply.is_empty(),
		"paint":live_worker.paint_state(), "gate":live_worker.gate_state()}

func until(predicate: Callable, label: String, allow_failure := false) -> bool:
	print("REAL_STEP_PROBE_PHASE ", JSON.stringify({"label":label,"phase":"begin","at_usec":Time.get_ticks_usec()}))
	var passed: bool = await super.until(predicate,label,allow_failure)
	print("REAL_STEP_PROBE_PHASE ", JSON.stringify({"label":label,"phase":"end","passed":passed,
		"at_usec":Time.get_ticks_usec(),"copied_status":copied_probe_status()}))
	return passed

func run() -> void:
	output_directory = OS.get_environment("CYBERSAND_STEP_LIFETIME_OUTPUT")
	if not require(not output_directory.is_empty() and DirAccess.dir_exists_absolute(output_directory),
		"isolated raw packet output directory supplied"):
		quit(1)
		return
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600, 900)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(ObservedMain)
	root.add_child(host)
	await process_frame
	panel = host.shared_workbench
	live_worker = host.simulation_worker
	if await until(idle, "ordinary Workbench installed through inherited Main"):
		require(live_worker is StepWorker and live_worker._thread.is_started() \
			and host.physical_actor_session == null, "one actual cell-only native owner runs")
		host.workbench_water_options.workbench_wave_flow = true
		host.workbench_water_options.workbench_worker_threads = 1
		for key: String in TUNING: host.workbench_water_options["workbench_wave_" + key] = TUNING[key]
		host.render_snapshot_hz = 1
		live_worker.set_render_snapshot_hz(1)
		if await install_material_fixture(true) and await await_cell_only_pause("retained Step baseline"):
			require(live_worker.capture_completed_step(panel.step_serial + 1, generation(), host.latest_snapshot.tick_index),
				"only the genuine changed native completion is selected for retention")
			if await one_step("actual_changed_retained", true):
				if require(live_worker.packets.size() == 1, "one authentic completed Step packet retained"):
					await deliver_completion("duplicate_completion_same_world")
					await gate_cancel_with_real_reset()
	if is_instance_valid(host): await close_at_real_claim()
	var result := {"schema":"cybersand.real-step-lifetime.v1", "checks":checks, "failures":failures,
		"material_observations":material_observations, "lifetime_observations":lifetime_rows,
		"actual_step_admissions":actual_admissions,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),
		"original33_sha256":FileAccess.get_sha256("res://tests/test_workbench_step_material_completion.gd"),
		"original_delivery_worker_sha256":FileAccess.get_sha256("res://tests/play_life010_live_delivery_worker.gd"),
		"platform":OS.get_name(), "engine":Engine.get_version_info().string,
		"scope":"Supplemental actual native changing Step, immutable late/duplicate delivery, real preclaim reset and shutdown; no graphical or performance acceptance"}
	print("REAL_STEP_LIFETIME_RESULT ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
