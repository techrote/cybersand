extends SceneTree

# Real worker-loop qualification of the diagnostic-only prepared-admission
# observations: request latch, host selection, token association, commit and
# first-snapshot publication, retirement on refusal/supersession/cancellation,
# recording on/off and boundedness. Diagnostics must never decide anything.

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Candidate = preload("res://scripts/prepared_physical_session.gd")
const Catalogue = preload("res://scripts/microscenario_catalogue.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const MicroHost = preload("res://scripts/microscenario_host.gd")
const DAM: String = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const DECOY_AT_USEC: int = 7
var assertions: int = 0
var failures: int = 0
var desktop: Control
var coverage_phases: Array[Dictionary] = []
var coverage_native_checks: Array[Dictionary] = []
var coverage_terrain_samples: Array[Dictionary] = []
var _coverage_phase: Dictionary = {}
var _coverage_start_assertions: int = 0
var _coverage_current_native: int = 0
var _coverage_current_terrain: int = 0

# Refuses one ready commit in the worker's commit callback before it calls
# commit_liquid_world: refusal lifecycle, not native guard execution.
class RefusingWorker extends "res://scripts/simulation_worker.gd":
	var refuse_commit_token: int = 0
	func _commit_controlled_liquid_candidate(bridge: Variant, token: int, request_revision: int,
			settings_revision: int, command: Dictionary, definition: Dictionary, profile: Dictionary,
			owner_execution: Dictionary) -> Variant:
		if bool(command.get("_prepared_physical_commit",false)) and token == refuse_commit_token:
			return false
		return super(bridge,token,request_revision,settings_revision,command,definition,profile,owner_execution)

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("PREPARED_ADMISSION_DIAGNOSTICS: " + message)

func begin_coverage_phase(id: String) -> void:
	finish_coverage_phase()
	_coverage_phase = {"id":id}
	_coverage_start_assertions = assertions
	_coverage_current_native = 0
	_coverage_current_terrain = 0

func finish_coverage_phase() -> void:
	if _coverage_phase.is_empty(): return
	var observed: int = assertions - _coverage_start_assertions
	_coverage_phase["assertions"] = observed
	_coverage_phase["native_phase_checks"] = _coverage_current_native
	_coverage_phase["terrain_samples"] = _coverage_current_terrain
	_coverage_phase["fixed_assertions"] = observed - _coverage_current_native - _coverage_current_terrain
	coverage_phases.append(_coverage_phase)
	_coverage_phase = {}

func wait_for(predicate: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if predicate.call(): return true
	return false

func physical_command(definition: Dictionary, policy: PackedInt32Array, serial: int, candidate: RefCounted) -> Dictionary:
	return {"scenario_reset":definition,"scenario_request_serial":serial,"scenario_mode":"Play",
		"sampled_character_enabled":false,"liquid_policy":policy,
		"controlled_liquid_setup":{"intent":"exploratory","normalization":"",
		"physical_owner":{"epoch":candidate.session.epoch,"instance_id":candidate.get_instance_id(),
			"initial_bodies":candidate.initial_body_states()}}}

func new_candidate(host: Node, epoch: int, observed: Array) -> RefCounted:
	var candidate = Candidate.new()
	if observed != null and observed.size() >= 0 and epoch % 2 == 0:
		candidate.diagnostic_observer = func(phase: String, _started: int, details: Dictionary) -> void:
			observed.append({"phase":phase,"details":details.duplicate()})
	expect(candidate.prepare(host,[{"model":&"runner","producer":&"human","position":Vector2(64,64)}],epoch),
		"provisional physical owner %d prepares" % epoch)
	return candidate

func typed(marks: Dictionary) -> bool:
	for key: Variant in marks:
		var ok := key is String and marks[key] is int
		var suffixed := false
		for suffix: String in Candidate.DIAGNOSTIC_SUFFIXES: suffixed = suffixed or str(key).ends_with(suffix)
		if not ok or not suffixed: return false
	return true

func admission_ok(publication: Dictionary, label: String, after_usec: int) -> void:
	var marks: Dictionary = publication.get("worker_admission_diagnostics",{})
	expect(int(marks.get("preparation_token_id",0)) == int(publication.token),label + ": admission diagnostics bound to their token")
	expect(typed(marks) and marks.size() <= Candidate.MAX_DIAGNOSTIC_FIELDS,label + ": admission diagnostics typed and bounded")
	expect(int(marks.get("host_install_started_at_usec",0)) > after_usec and int(marks.get("host_validated_at_usec",0)) != DECOY_AT_USEC,
		label + ": host marks come from this transaction's own install, never a stale host")
	expect(int(marks.get("worker_latched_at_usec",0)) >= int(marks.get("worker_requested_at_usec",1))
		and int(marks.get("worker_apply_started_at_usec",0)) >= int(marks.get("worker_latched_at_usec",1))
		and int(marks.get("host_install_started_at_usec",0)) >= int(marks.get("worker_apply_started_at_usec",1))
		and int(marks.get("worker_values_at_usec",0)) >= int(marks.get("host_observed_at_usec",1)),
		label + ": real-loop request, latch, apply, install and publication marks are ordered")
	# Native laps are disjoint; builder sub-phases are nested inside its lap.
	var top := 0
	for name: String in ["retained_preconditions","validation","input","builder","candidate_owner",
			"pressure_capacity_and_exchange","candidate_capture","receipt","retained_hash"]:
		top += int(marks.get("native_%s_duration_usec" % name,0))
	var nested := 0
	for name: String in ["setup","install","capture","ledger"]:
		nested += int(marks.get("native_builder_%s_duration_usec" % name,0))
	coverage_native_checks.append({"phase":_coverage_phase.id,"present":marks.has("native_total_duration_usec")})
	if marks.has("native_total_duration_usec"):
		_coverage_current_native += 1
		expect(top <= int(marks.native_total_duration_usec) and nested <= int(marks.get("native_builder_duration_usec",0))
			and int(marks.get("native_instrumentation_overhead_duration_nsec",-1)) >= 0,
			label + ": native phases are disjoint, nested builder parts fit their lap, overhead is reported")

func commit_ok(marks: Dictionary, token: int, label: String) -> void:
	expect(int(marks.get("preparation_token_id",0)) == token and int(marks.get("committed_flag",0)) == 1,
		label + ": published commit observations belong to the committed token")
	var order: Array[String] = ["main_ready_at_usec","worker_ready_seen_at_usec","commit_host_install_started_at_usec",
		"commit_host_observation_started_at_usec","commit_host_observed_at_usec","worker_commit_started_at_usec",
		"worker_commit_ended_at_usec","worker_apply_finished_at_usec","worker_snapshot_started_at_usec",
		"worker_snapshot_published_at_usec"]
	var previous := 0
	var ordered := true
	for key: String in order:
		ordered = ordered and marks.has(key) and int(marks[key]) >= previous
		previous = int(marks.get(key,previous))
	expect(ordered,label + ": commit, apply-finished and first-snapshot marks are present and ordered")
	var window: int = int(marks.get("worker_commit_ended_at_usec",0)) - int(marks.get("worker_commit_started_at_usec",0))
	var parts: int = 0
	for key: String in ["native_commit_preconditions_duration_usec","native_commit_retained_guard_duration_usec",
			"native_commit_resident_staging_duration_usec","native_commit_swap_duration_usec","native_commit_retired_release_duration_usec"]:
		parts += int(marks.get(key,0))
	expect(marks.has("native_commit_retained_guard_duration_usec") and parts <= int(marks.get("native_commit_total_duration_usec",-1))
		and int(marks.get("native_commit_total_duration_usec",1 << 40)) <= window and typed(marks),
		label + ": direct native commit phases are disjoint, inside their total and inside the worker window")
	var release_parts: int = 0
	var release_present := true
	for key: String in ["native_commit_retired_release_candidate_storage_duration_usec",
			"native_commit_retired_release_render_exchange_duration_usec",
			"native_commit_retired_release_world_duration_usec",
			"native_commit_retired_release_workbench_duration_usec"]:
		release_present = release_present and marks.get(key) is int and int(marks[key]) >= 0
		release_parts += int(marks.get(key,0))
	expect(release_present and release_parts <= int(marks.get("native_commit_retired_release_duration_usec",-1)),
		label + ": retired-release sub-laps are present and nested inside the release interval")
	print("PREPARED_ADMISSION_RELEASE %s total=%d storage=%d exchange=%d world=%d workbench=%d" % [label,
		int(marks.get("native_commit_retired_release_duration_usec",-1)),
		int(marks.get("native_commit_retired_release_candidate_storage_duration_usec",-1)),
		int(marks.get("native_commit_retired_release_render_exchange_duration_usec",-1)),
		int(marks.get("native_commit_retired_release_world_duration_usec",-1)),
		int(marks.get("native_commit_retired_release_workbench_duration_usec",-1))])

func run() -> void:
	await worker_loop()
	await desktop_hosts()
	finish_coverage_phase()
	print("PREPARED_ADMISSION_DIAGNOSTICS: %d assertions; %d failures" % [assertions,failures])
	# Original assertions remain intact. Terrain readiness samples a variable
	# number of physics frames; its count cannot be replaced by one earlier run.
	# The independent reader verifies each fixed phase and the exact bounded
	# sample/native-check equation against this actual execution's legacy footer.
	print("PREPARED_ADMISSION_COVERAGE ", JSON.stringify({
		"schema":"cybersand.prepared-admission-coverage.v1", "assertions":assertions, "failures":failures,
		"phases":coverage_phases, "native_phase_checks":coverage_native_checks,
		"terrain_samples":coverage_terrain_samples}))
	quit(1 if failures > 0 else 0)

func worker_loop() -> void:
	begin_coverage_phase("worker-start")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var initial: Dictionary = Contract.parse(FileAccess.get_file_as_string(DAM))
	var definition: Dictionary = Catalogue.definition(CyberShowcaseTiles.scenario_ids()[0])
	definition.body_enabled = true;definition.player_enabled = false
	var host := Node2D.new();root.add_child(host);await process_frame
	var worker := RefusingWorker.new()
	worker._running = true;worker._paused = true
	# A different host's earlier marks, as a resident-host or tower install leaves them.
	var decoy = MicroHost.new()
	decoy.admission_marks = {"host_install_started_at_usec":DECOY_AT_USEC,"host_validated_at_usec":DECOY_AT_USEC}
	worker._admission_host = decoy
	worker.queue_lab({"scenario_reset":initial.definition,"scenario_request_serial":1,"scenario_mode":"Inspect",
		"sampled_character_enabled":false,"liquid_policy":policy,"controlled_liquid_setup":{"normalization":""}})
	expect(worker.start_worker(Vector2(24,24)) == OK,"real worker loop starts")
	expect(await wait_for(func() -> bool:
		var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
		return snapshot != null and int(snapshot.lab_context.get("scenario_request_serial",0)) == 1),"retained World installs in the loop")
	var rows: Array = []
	var serial := 10
	var epoch := 30
	var previous_publication_usec := 0
	var last_committed_token := 0
	var receipts: Array = []
	# dispositions: accepted (observer on), main_refusal, superseded, accepted (observer off),
	# commit_refused, accepted (observer on), accepted (observer off), cancelled (stop).
	for disposition: String in ["accepted","main_refusal","superseded","accepted","commit_refused","accepted","accepted"]:
		serial += 1;epoch += 1
		begin_coverage_phase("worker-%d-%s" % [serial,disposition])
		var candidate = new_candidate(host,epoch,rows)
		var rows_before: int = rows.size()
		worker.queue_lab(physical_command(definition,policy,serial,candidate))
		expect(await wait_for(func() -> bool: return not worker.prepared_physical_liquid_values().is_empty()),
			"serial %d publishes a pending preparation" % serial)
		var publication: Dictionary = worker.prepared_physical_liquid_values()
		if publication.is_empty():
			candidate.close();break
		var token: int = int(publication.token)
		admission_ok(publication,"serial %d %s" % [serial,disposition],previous_publication_usec)
		previous_publication_usec = int(publication.worker_admission_diagnostics.get("worker_values_at_usec",0))
		if disposition == "main_refusal":
			expect(worker.complete_prepared_physical_liquid(publication,false,"fixture refusal"),"main refusal accepted")
		elif disposition == "superseded":
			worker.queue_lab({"floor":0})
		else:
			candidate.observe_worker_admission(publication.worker_admission_diagnostics)
			expect(candidate.install_terrain(publication.terrain),"serial %d terrain stages" % serial)
			var sampled_frames: int = 0
			for _frame: int in range(60):
				await physics_frame
				sampled_frames += 1
				_coverage_current_terrain += 1
				expect(candidate.verify_physics_frame() and candidate.prepare_terrain_budget(128,4000),
					"serial %d frozen owner stays exact" % serial)
				if candidate.ready(): break
			coverage_terrain_samples.append({"phase":_coverage_phase.id,"serial":serial,"frames":sampled_frames})
			if disposition == "commit_refused": worker.refuse_commit_token = token
			# Readiness accepts the identity without its diagnostics.
			var identity: Dictionary = publication.duplicate(true)
			identity.erase("worker_admission_diagnostics")
			expect(candidate.ready() and worker.complete_prepared_physical_liquid(identity,true),"serial %d readiness ignores diagnostics" % serial)
		var settled: bool = await wait_for(func() -> bool:
			return worker.prepared_physical_liquid_values().is_empty() \
				and (disposition != "accepted" or int(worker.prepared_physical_commit_marks().get("preparation_token_id",0)) == token))
		expect(settled,"serial %d %s settles in the real loop" % [serial,disposition])
		for _frame: int in range(6): await process_frame
		var published: Dictionary = worker.prepared_physical_commit_marks()
		if disposition == "accepted":
			commit_ok(published,token,"serial %d" % serial)
			last_committed_token = token
			candidate.observe_worker_commit(published,token)
			candidate.adopt()
			worker.acknowledge_prepared_liquid_configuration(serial)
			var receipt: Dictionary = worker._world.get_applied_liquid_construction_receipt()
			receipts.append(receipt)
			expect(receipt.physical_state_hash == publication.candidate_physical_state_hash,
				"serial %d committed World equals the prepared candidate" % serial)
			var mine: Array = rows.slice(rows_before)
			var packet: Array = mine.filter(func(row: Dictionary) -> bool: return row.phase == "terrain_packet")
			var adopted: Array = mine.filter(func(row: Dictionary) -> bool: return row.phase == "physical_adopted")
			if candidate.diagnostic_observer.is_valid():
				expect(packet.size() == 1 and int(packet[0].details.get("preparation_token_id",0)) == token
					and adopted.size() == 1 and int(adopted[0].details.get("preparation_token_id",0)) == token
					and int(adopted[0].details.get("committed_flag",0)) == 1 and adopted[0].details.size() <= 49,
					"serial %d recording on: rows carry this token's bounded observations" % serial)
			else:
				expect(mine.is_empty() and candidate._worker_marks.is_empty() and candidate._commit_marks.is_empty(),
					"serial %d recording off: Main copies nothing" % serial)
		else:
			expect(int(published.get("preparation_token_id",0)) == last_committed_token,
				"serial %d %s: unpublished observations retire; published marks still name the last commit" % [serial,disposition])
			candidate.close()
		var bounded: bool = worker._admission_marks.size() <= 12 and published.size() <= 40
		expect(bounded,"serial %d: observation state stays bounded across repeated admissions" % serial)
	begin_coverage_phase("worker-receipts")
	for receipt: Dictionary in receipts:
		var clean := true
		for key: Variant in receipt:
			clean = clean and not str(key).ends_with("_at_usec") and not str(key).ends_with("_duration_usec") and not str(key).ends_with("_id")
		expect(clean,"authoritative receipts never contain diagnostic observations")
	# Cancellation: stop while a preparation is pending.
	begin_coverage_phase("worker-stop")
	serial += 1;epoch += 1
	var cancelled = new_candidate(host,epoch,rows)
	worker.queue_lab(physical_command(definition,policy,serial,cancelled))
	expect(await wait_for(func() -> bool: return not worker.prepared_physical_liquid_values().is_empty()),"cancel fixture publishes")
	var before_stop: Dictionary = worker.prepared_physical_commit_marks()
	worker.stop_worker()
	expect(worker.prepared_physical_liquid_values().is_empty()
		and worker.prepared_physical_commit_marks() == before_stop,"stop retires the pending transaction without publishing its observations")
	cancelled.close();host.free();await process_frame

func desktop_hosts() -> void:
	# Real Main/worker alternation across water (reference body), tower and
	# ordinary articulated hosts, recording disabled (no gameplay recorder).
	root.size = Vector2i(1600,1000)
	desktop = load("res://main.tscn").instantiate();root.add_child(desktop);await process_frame
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var pressure := PackedInt32Array()
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(bridge.default_liquid_policy(),3):
		if choice.accepted and choice.family == "pressure_flow_v1" and choice.variant == "reference": pressure = choice.request
	var water := CyberWaterExperimentProfiles.resolve({},{},{"scenario_id":"supported-body-water","seed":31})
	var seen_tokens: Array[int] = []
	var latest := {}
	var previous_usec := 0
	var step_index: int = 0
	for step: String in ["water","tower","water","ordinary","water"]:
		step_index += 1
		begin_coverage_phase("desktop-%d-%s" % [step_index,step])
		if step == "tower":
			desktop.tower_reset()
			expect(await wait_for(func() -> bool: return desktop.pending_water_exit.is_empty() and not desktop._liquid_water_active),
				"tower host installs between prepared admissions")
			continue
		if step == "water":
			desktop.water_lab_apply_result(water)
			expect(await wait_for(func() -> bool: return desktop.pending_water_apply.is_empty() and desktop.rigid_bodies.size() == 3),
				"water host installs its ordinary reference bodies")
			expect(desktop.liquid_comparison_apply_active(pressure,false,true,"Inspect",2),"water prepared reference body queues")
		else:
			var ordinary: Dictionary = Catalogue.definition(CyberShowcaseTiles.scenario_ids()[0])
			ordinary.body_enabled = false;ordinary.player_enabled = true
			expect(desktop.microscenario_apply_definition(ordinary,"Play"),"ordinary microscenario host installs")
			expect(await wait_for(func() -> bool: return desktop.pending_microscenario_apply.is_empty()),"ordinary map acknowledges")
			expect(desktop.apply_actor_prototype_configuration(&"rapier/runner",&"human",false),"articulated owner applies")
			expect(await wait_for(func() -> bool: return desktop.pending_microscenario_apply.is_empty()),"articulated owner acknowledges")
			var panel: CyberLiquidComparisonPanel = desktop.microscenario_panel.liquid_panel
			panel.session_picker.select(1);panel.requested_policy = pressure.duplicate();panel._dirty = true
			panel.refresh(desktop.tower_context)
			expect(not panel.apply_button.disabled and panel.apply_active(),"ordinary prepared articulated owner queues")
		latest = {}
		var done: bool = await wait_for(func() -> bool:
			# Lambdas capture locals by value; mutate the shared Dictionary in place.
			var value: Dictionary = desktop.simulation_worker.prepared_physical_liquid_values()
			if not value.is_empty():
				latest.clear();latest.merge(value)
			return desktop.pending_microscenario_apply.is_empty())
		expect(done and not latest.is_empty(),"%s prepared admission completes through Main and the real loop" % step)
		if latest.is_empty(): continue
		var token: int = int(latest.token)
		expect(not token in seen_tokens,"%s admission has a fresh preparation token" % step)
		seen_tokens.append(token)
		admission_ok(latest,"desktop %s" % step,previous_usec)
		previous_usec = int(latest.worker_admission_diagnostics.get("worker_values_at_usec",0))
		expect(await wait_for(func() -> bool:
			return int(desktop.simulation_worker.prepared_physical_commit_marks().get("preparation_token_id",0)) == token),
			"%s commit observations publish" % step)
		commit_ok(desktop.simulation_worker.prepared_physical_commit_marks(),token,"desktop %s" % step)
		var receipt: Dictionary = desktop.tower_context.liquid_construction_receipt
		expect(not receipt.has("worker_admission_diagnostics") and receipt.physical_state_hash == latest.candidate_physical_state_hash,
			"%s accepted receipt equals the prepared candidate and carries no diagnostics" % step)
	desktop.queue_free();desktop = null;await process_frame
