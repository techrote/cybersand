class_name CyberSimulationWorker
extends RefCounted

# Observers connect deferred. Only the immutable mailbox carries physical authority.
signal workbench_sample_completed
var _notify_sample_completion := OS.get_environment("CYBERSAND_WORKBENCH_FLIGHT_PACING") == "1"
var _independent_coupling := OS.get_environment("CYBERSAND_WORKBENCH_COUPLING_CLOCK") == "1"
var _coupling_only_count: int = 0
var _last_material_tick_revision := -1
var _last_material_tick_index := -1
var _coupling_rounds_remaining: int = 0
var _last_notified_sample: int = -1
var _last_notified_epoch: int = -1

# This worker owns every mutable simulation object. The main thread sends only
# small commands and receives immutable snapshots, so rendering never reads a
# PackedByteArray while the cellular solver is modifying it.
const MicroCatalogue = preload("res://scripts/microscenario_catalogue.gd")
const MicroHost = preload("res://scripts/microscenario_host.gd")
const PlayerEnvironmentProfiles = preload("res://scripts/player_environment_profiles.gd")
const ActorSession = preload("res://scripts/actor_prototype_session.gd")
const UsableSession = preload("res://scripts/usable_session.gd")
const PreparedSampled = preload("res://scripts/prepared_sampled_session.gd")
const PreparedTrialBody = preload("res://scripts/prepared_trial_body_session.gd")
const LiquidHostEvidence = preload("res://scripts/liquid_host_evidence.gd")
const PhysicalEffects = preload("res://scripts/physical_actor_effects.gd")
const PhysicalUsables = preload("res://scripts/physical_usable_runtime.gd")
const PaintEditorExecutor = preload("res://scripts/workbench_paint_editor_executor.gd")
const PersistentWorkerProtocol = preload("res://scripts/persistent_area_worker_protocol.gd")
const MaterialAuditionMailbox = preload("res://scripts/material_audition_mailbox.gd")
const SIMULATION_HZ: float = 60.0
const FIXED_TIMESTEP: float = 1.0 / SIMULATION_HZ
const TICK_INTERVAL_USEC: int = 16667
const MAX_BACKLOG_TICKS: int = 3
const LOCKSTEP_POLL_USEC: int = 100
const WORKBENCH_SAMPLE_POLL_USEC: int = 250
const WORKBENCH_IDLE_HEARTBEAT_USEC: int = 250000
const EMISSION_MATERIAL_MASK: int = 255
const EMISSION_FLAGS_SHIFT: int = 8
const DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC: int = 16667
const HARD_SURFACE_SNAPSHOT_INTERVAL_USEC: int = 250000
const RENDER_PATCH_METADATA_STRIDE: int = 6
const MAX_PENDING_RENDER_PATCHES: int = 256
const MAX_BRUSH_FOOTPRINT_CELLS: int = 4096
const MAX_PENDING_BRUSH_COMMANDS: int = 8
const PARTICIPATION_SAMPLE_INTERVAL_USEC: int = 250000
const RENDER_CADENCE_TRACE_CAPACITY: int = 16384

var _thread: Thread = Thread.new()
var _mutex: Mutex = Mutex.new()
var _material_audition := MaterialAuditionMailbox.new() # All access under _mutex.
var _native_worker_request: int = int(ProjectSettings.get_setting("cybersand/native_worker_threads", 0))
# The Linux test build uses the compiled native phased backend. Unsupported
# platforms retain the script world as a functional compatibility fallback.
var _world: Variant
var _gameplay_water: bool

func _init(gameplay_water: bool = false) -> void:
	# Bounded identity generations must cover the same hard range as admission.
	# These two packed arrays cost 64 KiB together, independent of live actors.
	_physical_effect_generations.resize(PhysicalEffects.MAX_ACTORS)
	_physical_effect_generations.fill(0)
	_physical_usable_cancelled_generations.resize(PhysicalUsables.MAX_ACTORS)
	_physical_usable_cancelled_generations.fill(-1)
	_gameplay_water = gameplay_water
	_world = _create_world()
var _character: CyberSampledCharacter = CyberSampledCharacter.new()
var _actor_session: CyberActorPrototypeSession = ActorSession.new()
var _usable_session: CyberUsableSession = UsableSession.new()
# Worker-exclusive representation state. Only one player owner is active at a
# time; PCHAR representation changes are applied through fresh reset.
var _sampled_character_enabled: bool = true
var _player_environment_profile: Dictionary = PlayerEnvironmentProfiles.preset(
	PlayerEnvironmentProfiles.PRESET_CURRENT
)
var _pending_player_environment_profile: Dictionary = {}

var _running: bool = false
var _paused: bool = false
# The main-thread pause intent is distinct from an incidental paused native
# snapshot (sample de-duplication, reset or temporary coupling hold).
# Only the exclusive worker can acknowledge a specific main-thread intent.
var _frame_command_paused: bool = false # Mutex-owned; last submitted frame intent.
var _workbench_pause_request_serial: int = 0 # Mutex-owned, monotonic.
var _workbench_pause_ack_serial: int = 0 # Worker-exclusive, monotonic.
var _simulation_failed: bool = false # Exclusive worker state; main reads status under mutex.
var _horizontal_input: float = 0.0
var _jetpack_active: bool = false
var _interest_center: Vector2i = Vector2i.ZERO
var _view_origin: Vector2i = Vector2i.ZERO
var _view_size: Vector2i = Vector2i(320, 180)
var _horizontal_buffer: int = 32
var _vertical_buffer: int = 36
var _simulation_window_enabled: bool = true
var _cadence_lod_enabled: bool = true
var _liquid_surface_adhesion_enabled: bool = true
var _render_snapshot_interval_usec: int = DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
# ENGINE-LAB-001: live request guarded by worker mutex, no alternate World owner.
var _engine_lab_pixel_target_hz: int = 60
var _engine_lab_pixel_interval_usec: int = TICK_INTERVAL_USEC
var _engine_lab_sample_wake: bool = true
# RENDER-CADENCE-001: diagnostic publication policy, never a native tick gate.
var _engine_lab_ack_gated_publication: bool = false
# Trace state is exchanged only under _mutex. Each capture has a generation so
# an owner turn begun before finish/restart cannot append to the new capture.
var _render_cadence_trace_active: bool = false
var _render_cadence_trace_generation: int = 0
var _render_cadence_trace_events: Array[Dictionary] = []
var _render_cadence_trace_dropped: int = 0
var _render_cadence_trace_started_usec: int = 0
var _render_cadence_trace_last_ack: int = -1
# These completion values are exclusively written by the native owner. A
# paused/status-only publication retains them instead of inventing a new tick.
var _last_native_tick_started_usec: int = -1
var _last_native_tick_completed_usec: int = -1
var _last_native_tick_world_generation: int = -1
var _last_native_tick_body_sample: int = -1
var _last_native_tick_body_publication: int = -1
var _last_native_tick_lateness_usec: int = 0
var _record_owner_first_handoff := not OS.get_environment("CYBERSAND_PLAYABILITY_OWNER_RECEIPT").is_empty()
var _render_publication_gate_holds: int = 0
var _rigid_body_states: PackedFloat32Array = PackedFloat32Array()
var _rigid_body_epoch: int = 0
# COUPLING-LOCKSTEP-001 opt-in fence (default off; see set_lockstep_coupling).
# Every main-thread body publication increments this mutex-owned counter.
var _rigid_body_publication: int = 0
var _lockstep_enabled: bool = false
var _lockstep_hold_timeout_usec: int = 250000
var _lockstep_consumed_publication: int = 0 # Worker-exclusive; fence comparison.
# Worker-exclusive publication consumed by the last successfully completed
# native tick (-1 before one). Paused, reset-only, failed and refused turns do
# not advance it; snapshots copy it as consumed_rigid_body_publication.
var _lockstep_completed_publication: int = -1
var _lockstep_holds: int = 0 # Mutex-owned counters below.
var _lockstep_superseded_publications: int = 0
var _lockstep_hold_usec_total: int = 0
var _lockstep_hold_usec_max: int = 0
var _lockstep_timeouts: int = 0
var _lockstep_ticks: int = 0
var _physical_effect_epoch: int = 0
var _physical_effect_generations := PackedInt64Array()
var _pending_physical_effects: Array = []
var _physical_effects = PhysicalEffects.new() # Worker-exclusive consumer.
var _physical_effect_receipts: Array = []
# Mutex-owned admission telemetry is fixed-size; native application receipts
# remain worker-exclusive and describe actual cell changes separately.
var _physical_effect_accepted_batches: int = 0
var _physical_effect_accepted_requests: int = 0
var _physical_effect_refused_batches: int = 0
var _physical_effect_refused_requests: int = 0
var _physical_effect_overflow_batches: int = 0
var _physical_effect_last_admission: Dictionary = {}
var _physical_usables := PhysicalUsables.new() # Worker-exclusive material/projectile/device owner.
var _physical_usable_frame: Dictionary = {} # Mutex-owned copied publication.
var _pending_physical_usables: Array = []
var _physical_usable_inflight: Dictionary = {} # One unconsumed request per actor, including extracted work.
var _physical_usable_admission: Dictionary = {}
var _physical_usable_cancelled_generations := PackedInt64Array()

var _pending_emissions: Array[Vector4i] = []
var _pending_cell_emissions: Array[Dictionary] = []
# PAINT-001: one bounded operation, one immutable receipt, existing native owner.
var _paint_epoch: int = 1
var _paint_sequence: int = 0
var _paint_pending: Dictionary = {}
var _paint_result: Dictionary = {}
var _paint_busy: bool = false
var _paint_inflight: bool = false
var _paint_progress: Dictionary = {"status":"idle"}
var _paint_context: Dictionary = {"generation":-1,"revision":-1,"tick":-1,"paused":false,"extent":Vector2i.ZERO}
var _paint_materials: PackedInt32Array = PaintEditorExecutor.native_materials()
var _paint_owner: RefCounted

# WB-ART-002: one bounded chunk/result, ordinary owner loop; no authorizing session.
var _art_epoch := 1
var _art_pending := {}
var _art_result := {}
var _art_inflight := false
# Pending legacy commands are extracted before execution. These mutex-owned
# flags keep their mutation ordering visible until the owner publishes context.
var _legacy_edit_inflight := false
var _world_change_inflight := false
# GEN-008-FLAT-001: a single owned immutable material readback, retained until
# the main authoring owner adopts or cancels it. Simulation continues normally;
# only construction/edit admission is fenced. Never expose the mutable World.
const MATERIAL_CAPTURE_MAX_BYTES := 2048*2048*2
const MATERIAL_CAPTURE_TIMEOUT_USEC := 15000000
var _material_capture_sequence := 0
var _material_capture_request: Dictionary = {}
var _material_capture_result: Dictionary = {}
var _material_capture_inflight := false
# GEN-006: one copied request and one result, serviced only by the native owner.
# The lease freezes the live World from capture through durable publication and
# optional candidate adoption. A prepared candidate never advances the live one.
var _persistent_sequence := 0
var _persistent_request: Dictionary = {}
var _persistent_result: Dictionary = {}
var _persistent_operation_id := ""
var _persistent_lease := false
var _persistent_mode := false
var _persistent_candidate: Dictionary = {} # Exclusive worker owner, not UI.
var _persistent_prepared_info: Dictionary = {} # Mutex-owned copied publication.
var _persistent_commit_token := 0
var _persistent_refusal := ""
# Worker-exclusive host companions for native unique-owned resident bundles.
# No UI/controller receives a World, host object or renderer reference.
var _persistent_resident_hosts: Dictionary = {}
var _persistent_hot_activations := 0
var _persistent_handoff_sequence := 0
var _persistent_hot_handoff: Dictionary = {}
var _resident_prefetch_thread: Thread
var _resident_prefetch_sequence := 0
var _resident_prefetch_request: Dictionary = {}
var _resident_prefetch_result: Dictionary = {}
var _resident_prefetch_cancelled := false
var _resident_prefetch_committing := false
var _resident_private_preparations_started := 0

func persistent_stage_resident_handoff(value: Dictionary) -> Dictionary:
	var protocol_error := PersistentWorkerProtocol.handoff_error(value)
	if not protocol_error.is_empty(): return {"ok":false,"error":protocol_error}
	if not value.get("serial") is int or not value.get("expected_generation") is int \
			or not value.get("operation_id") is String or not value.get("target_receipt") is Dictionary:
		return {"ok":false,"error":"Resident handoff requires an explicit Main serial, generation and target receipt."}
	var target: Dictionary = value.target_receipt
	if not target.get("handle") is int or not target.get("resident_generation") is int \
			or not target.get("identity") is Dictionary or bool(target.get("active",true)):
		return {"ok":false,"error":"Resident handoff target has no inactive native identity."}
	_mutex.lock()
	var reason := ""
	if not _running or not _persistent_lease or str(value.operation_id)!=_persistent_operation_id:
		reason = "Resident handoff has no matching frozen owner."
	elif not _persistent_hot_handoff.is_empty() or not _persistent_request.is_empty():
		reason = "A resident handoff or native request is already outstanding."
	elif int(value.expected_generation)!=_world_generation or int(value.serial)<=_scenario_request_serial:
		reason = "Main resident handoff serial or active generation is stale."
	if reason.is_empty():
		_persistent_handoff_sequence += 1
		_persistent_hot_handoff = value.duplicate(true)
		_persistent_hot_handoff["ticket"] = _persistent_handoff_sequence
	var ticket := _persistent_handoff_sequence
	_mutex.unlock()
	return {"ok":true,"ticket":ticket} if reason.is_empty() else {"ok":false,"error":reason}

func persistent_cancel_resident_handoff(ticket: int) -> bool:
	_mutex.lock()
	var accepted := not _persistent_hot_handoff.is_empty() and int(_persistent_hot_handoff.ticket)==ticket \
		and _persistent_request.is_empty()
	if accepted: _persistent_hot_handoff = {}
	_mutex.unlock()
	return accepted

# A separate private preparation owner receives only copied values. It never
# receives this worker's active adapter, host, renderer or scene objects.
# Completed candidate objects move only from the joined thread to this worker.
func persistent_prefetch_request(value: Dictionary) -> Dictionary:
	var value_error := PersistentWorkerProtocol.prefetch_error(value)
	if not value_error.is_empty(): return {"ok":false,"error":value_error}
	_mutex.lock()
	if not _running or not _resident_prefetch_request.is_empty():
		_mutex.unlock()
		return {"ok":false,"error":"One private prefetch is already outstanding or the owner stopped."}
	_resident_prefetch_sequence += 1
	_resident_prefetch_request = value.duplicate(true)
	_resident_prefetch_request["token"] = _resident_prefetch_sequence
	_resident_prefetch_result = {}
	_resident_prefetch_cancelled = false
	_resident_prefetch_committing = false
	var token := _resident_prefetch_sequence
	_mutex.unlock()
	return {"ok":true,"token":token}

func persistent_prefetch_poll(token: int) -> Dictionary:
	_mutex.lock()
	var result := {"ok":false,"status":"failed","error":"Stale prefetch token."}
	if token>0 and token==_resident_prefetch_sequence:
		result = _resident_prefetch_result.duplicate(true) if not _resident_prefetch_result.is_empty() \
			else {"ok":true,"status":"pending","token":token}
	result["private_preparations_started"] = _resident_private_preparations_started
	_mutex.unlock()
	return result

func persistent_prefetch_cancel(token: int) -> bool:
	_mutex.lock()
	var accepted := token>0 and token==_resident_prefetch_sequence and _resident_prefetch_result.is_empty() \
		and not _resident_prefetch_committing
	if accepted: _resident_prefetch_cancelled = true
	_mutex.unlock()
	return accepted

static func _persistent_build_prefetch(request: Dictionary) -> Dictionary:
	var start := Time.get_ticks_usec()
	var authoring: Dictionary = request.authoring
	var identity: Dictionary = request.identity
	var candidate: Dictionary = authoring.get("setup",{})
	const Store = preload("res://scripts/persistent_area_store.gd")
	var error: String = Store._capture_error(request.capture)
	if error.is_empty(): error = Store._authoring_error(authoring)
	if error.is_empty(): error = preload("res://scripts/workbench_setup.gd").validate(candidate)
	if not error.is_empty(): return {"ok":false,"error":error}
	var private_world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var private_host: CyberMicroScenarioHost = MicroHost.new()
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var continuation := {"session_id":str(identity.get("session_id","")),"area_id":str(identity.get("area_id","")),
		"generation":int(request.get("generation",1)),"operation_id":"prefetch-"+str(request.token)}
	var settings := {"intent":"exploratory","normalization":"","maximum_rule_radius":int(candidate.rule_radius),
		"workbench_response":str(candidate.response),"workbench_retain_cells":false,
		"workbench_worker_threads":int(request.capture.get("execution",{}).get("worker_threads",1)),
		"workbench_continuation":request.capture,
		"workbench_continuation_identity":continuation,
		"workbench_sample":{"session":int(request.token),"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[],"emitters":[]},
		"owner_execution":{"region":[0,0,512,512],"simulation_window_enabled":true,"cadence_lod_enabled":false,
			"liquid_surface_adhesion_enabled":bool(authoring.definition.execution.liquid_surface_adhesion_enabled)}}
	var commit := func(prepared_bridge: Variant, token: int) -> bool:
		return prepared_bridge.commit_liquid_world(private_world,token)
	if not private_host.install(private_world,authoring.definition,"Inspect",false,
			PackedInt32Array(candidate.liquid_policy),settings,commit):
		return {"ok":false,"error":"Private destination preparation refused: "+private_host.last_error}
	var bound: Dictionary = bridge.resident_admit(private_world,identity)
	if not bound.get("ok",false): return bound
	var maximum_ticks := int(request.get("max_ticks",0))
	var maximum_us := int(request.get("max_us",5000))
	if maximum_ticks<0 or maximum_ticks>32 or maximum_us<1 or maximum_us>100000:
		return {"ok":false,"error":"Prefetch catch-up slice exceeds its bounded native work."}
	var tick_started := Time.get_ticks_usec()
	var completed := 0
	while completed<maximum_ticks and (completed==0 or Time.get_ticks_usec()-tick_started<maximum_us):
		if not private_host.advance(): return {"ok":false,"error":private_host.last_error}
		completed += 1
	var step_us := Time.get_ticks_usec()-tick_started
	var current: Dictionary = bridge.resident_status(private_world)
	if not current.get("ok",false): return current
	bound.receipt = current.active
	var reserved := int(request.get("max_native_bytes",request.get("reservation_bytes",0)))
	if reserved<1 or int(bound.receipt.native_bytes)>reserved:
		return {"ok":false,"error":"Private native preparation exceeded its explicit memory reservation."}
	var finished := Time.get_ticks_usec()
	return {"ok":true,"world":private_world,"host":private_host,"receipt":bound.receipt,
		"authoring":authoring,"prepare_us":finished-start,
		"prepare_started_usec":start,"prepare_completed_usec":finished,
		"workbench_sample":settings.workbench_sample.duplicate(true),
		"completed_ticks":completed,"current_tick":int(private_world.tick_index),"elapsed_us":step_us}

func _consume_persistent_prefetch() -> void:
	_mutex.lock()
	var running := _running
	var held := _persistent_lease or _world_change_inflight or not _lab_request.is_empty()
	var cancelled := _resident_prefetch_cancelled
	var request := _resident_prefetch_request.duplicate(true)
	_mutex.unlock()
	if request.is_empty(): return
	if _resident_prefetch_thread == null:
		if cancelled or not running:
			_mutex.lock()
			_resident_prefetch_result = {"ok":true,"status":"cancelled","token":int(request.token),"result":{}}
			_resident_prefetch_request = {}
			_mutex.unlock()
			return
		if held: return
		if bool(request.get("advance_only",false)):
			_mutex.lock()
			var may_advance := not _resident_prefetch_cancelled and _running \
				and not _paint_holds_slot_locked() and not _art_holds_slot_locked() and not _legacy_edits_pending_locked()
			_resident_prefetch_committing = may_advance
			_mutex.unlock()
			if not may_advance: return
			var work_started := Time.get_ticks_usec()
			var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
			var advanced: Dictionary = bridge.resident_advance(_world,request.receipt,
				mini(2,int(request.get("max_ticks",1))),mini(5000,int(request.get("max_us",5000))))
			if advanced.get("ok",false): advanced["current_tick"] = int(advanced.completed_tick)
			advanced["work_started_usec"] = work_started
			advanced["work_completed_usec"] = Time.get_ticks_usec()
			_mutex.lock()
			_resident_prefetch_result = {"ok":bool(advanced.get("ok",false)),"token":int(request.token),
				"status":"ready" if advanced.get("ok",false) else "failed","result":advanced,
				"error":str(advanced.get("error",""))}
			_resident_prefetch_request = {}
			_resident_prefetch_committing = false
			_mutex.unlock()
			return
		# Check the owner bound before bootstrap + source + restore allocation.
		var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
		var residents: Dictionary = bridge.resident_status(_world)
		var active: Dictionary = residents.get("active",{})
		var native_bound := int(active.get("native_reservation_bytes",0))
		if native_bound<1 or int(request.max_native_bytes)<native_bound \
				or int(request.reservation_bytes)<3*native_bound+64*1024*1024:
			_mutex.lock()
			_resident_prefetch_request = {}
			_resident_prefetch_result = {"ok":false,"status":"failed","token":int(request.token),
				"error":"Prefetch reservation is smaller than the trusted native preparation bound."}
			_mutex.unlock()
			return
		_resident_prefetch_thread = Thread.new()
		var launch_error := _resident_prefetch_thread.start(_persistent_build_prefetch.bind(request),Thread.PRIORITY_LOW)
		if launch_error != OK:
			_resident_prefetch_thread = null
			_mutex.lock()
			_resident_prefetch_request = {}
			_resident_prefetch_result = {"ok":false,"status":"failed","error":"Private prefetch thread could not start."}
			_mutex.unlock()
		else:
			_mutex.lock()
			_resident_private_preparations_started += 1
			_mutex.unlock()
		return
	# An obsolete candidate owns only private state. Retire it even while an
	# explicit transition holds the active lease, so cancellation never waits
	# for activation authority or transfers the old speculative result.
	if _resident_prefetch_thread.is_alive() or (held and not cancelled and running): return
	var prepared: Dictionary = _resident_prefetch_thread.wait_to_finish()
	_resident_prefetch_thread = null
	_mutex.lock()
	cancelled = _resident_prefetch_cancelled
	running = _running
	_resident_prefetch_committing = not cancelled and running
	_mutex.unlock()
	var result := {"ok":false,"status":"failed","token":int(request.token),"error":str(prepared.get("error","Preparation refused."))}
	if cancelled or not running:
		result = {"ok":true,"status":"cancelled","token":int(request.token),"result":{}}
	elif prepared.get("ok",false):
		var started := Time.get_ticks_usec()
		var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
		var imported: Dictionary = bridge.resident_import(_world,prepared.world,prepared.receipt)
		if imported.get("ok",false):
			var definition: Dictionary = prepared.authoring.definition
			var transport: Dictionary = CyberTransportProfiles.resolve(definition.transport_profile)
			_persistent_resident_hosts[int(imported.receipt.handle)] = {"identity":imported.receipt.identity.duplicate(true),
				"host":prepared.host,"lab_profile":transport.profile.duplicate(true),"lab_profile_hash":str(transport.hash),
				"workbench_sample":prepared.workbench_sample.duplicate(true),
				"rigid_body_epoch":int(prepared.workbench_sample.epoch),
				"workbench_extent":Vector2i(512,512),"native_worker_request":int(imported.receipt.worker_threads),
				"view_origin":Vector2i.ZERO,"view_size":Vector2i(512,512),"horizontal_buffer":0,"vertical_buffer":0,
				"simulation_window_enabled":true,"cadence_lod_enabled":false,
				"liquid_surface_adhesion_enabled":bool(definition.execution.liquid_surface_adhesion_enabled)}
			result = {"ok":true,"status":"ready","token":int(request.token),
				"result":{"receipt":imported.receipt,"prepare_us":int(prepared.prepare_us),
					"import_us":Time.get_ticks_usec()-started,"prepared_before_activation":true,
					"prepare_started_usec":int(prepared.prepare_started_usec),"prepare_completed_usec":int(prepared.prepare_completed_usec),
					"import_started_usec":started,"import_completed_usec":Time.get_ticks_usec(),
					"completed_ticks":int(prepared.completed_ticks),"current_tick":int(prepared.current_tick),
					"elapsed_us":int(prepared.elapsed_us)}}
		else: result.error = str(imported.get("error","Prefetch import refused."))
	_mutex.lock()
	_resident_prefetch_request = {}
	_resident_prefetch_result = result
	_resident_prefetch_committing = false
	_mutex.unlock()
var _authoring_generation := 1
var _reset_requested: bool = false
var _reset_spawn: Vector2 = Vector2(150.0, 145.0)
var _reset_sampled_character_enabled: bool = true
var _reset_runtime_enclosure_recovery_enabled: bool = true
var _reset_actor_definitions: Array = []
var _reset_actor_prototype_request: bool = false
var _actor_prototype_status: String = ""
var _actor_prototype_request_serial: int = 0
var _reset_actor_prototype_serial: int = 0
var _actor_prototype_result_serial: int = 0
var _actor_prototype_reset_applied: bool = false
var _lab_request: Dictionary = {} # One bounded pending control command; newest wins.
var _lab_request_revision: int = 0
var _construction_settings_revision: int = 0
var _prepared_frame_hold: Dictionary = {}
var _prepared_frame_serial: int = 0
# The continuation itself belongs exclusively to the simulation owner. Only
# copied value publications/readiness cross the mutex to the main-thread owner.
var _pending_physical_liquid: Dictionary = {}
var _prepared_physical_publication: Dictionary = {}
var _prepared_physical_ready: Dictionary = {}
var _prepared_physical_frame_hold: Dictionary = {}
var _prepared_liquid_owner_error: String = ""
var _default_liquid_identity: Dictionary = {}
var _default_liquid_published_record: Dictionary = {} # Mutex-owned immutable slot.
# Private dependency seams exercise declared precommit actor/equipment failures.
var _prepared_actor_factory: Callable = Callable()
var _prepared_usable_factory: Callable = Callable()
# Optional deterministic test barrier, called by the exclusive owner after
# native preparation and before the queue-mutex commit fence. No scene objects.
var _controlled_liquid_prepare_barrier: Callable = Callable()
var _lab_active: bool = false
var _lab_floor: int = 0
var _lab_status: String = ""
var _lab_schedule: Array = [] # At most two floor-local release deadlines.
var _lab_inputs: Array = [] # Bounded observation input history.
var _lab_profile: Dictionary = CyberTransportProfiles.preset(0)
var _lab_profile_hash: String = ""
var _scenario_host: CyberMicroScenarioHost = MicroHost.new()
var _micro_active: bool = false
# Immutable physical values enter the exclusive cellular owner through one
# replaceable sample slot. Transient emitter requests have a separate bounded
# queue and are revoked synchronously on pause, selection and graph retirement.
var _workbench_sample: Dictionary = {}
var _workbench_extent := Vector2i.ZERO
var _workbench_emitters: Array = []
var _workbench_last_emitter_sample := -1
var _workbench_emitter_receipts: Array = []
var _workbench_source_commands: Array = []
var _workbench_source := preload("res://scripts/workbench_powder_source.gd").new()
# IN-TOOLS #361 valve / drain / nozzle devices. Commands are copied and bounded;
# the device owner itself runs only on this worker against its native World.
var _workbench_equipment_commands: Array = []
var _workbench_equipment := preload("res://scripts/workbench_liquid_equipment.gd").new()
# WCX/BW-001 experimental Water spray: requested settings are applied by the
# exclusive owner at the next tick boundary; the native receipt is published.
var _water_spray_requests: Array = []
var _water_spray_receipt: Dictionary = {}
var _workbench_step_serial: int = 0
var _workbench_completed_sample: int = -1
var _workbench_result: Dictionary = {}
var _workbench_consumed_sample: Dictionary = {}
var _workbench_display: Dictionary = {}
var _workbench_refusal: String = ""
var _workbench_prepared_sample: int = -1
# OBJECTSHARD-M4: exclusively the EXISTING Worker; no additional World, tick
# or independent worker. Mutex holds copied transport values, never native refs.
const M4_OWNER_QUEUE_LIMIT: int = 16
const M4MotionRecovery = preload("res://scripts/object_shard_motion_recovery.gd")
const M4_INVENTORY_INSPECTION_USEC: int = 15000000
const M4_INVENTORY_MAX_PARCELS: int = 65536
const M4_INVENTORY_MAX_RESIDENT_CELLS: int = 4194304
var _m4_attach_requested: bool = false
var _m4_live: bool = false # worker-owned
var _m4_world_generation: int = -1 # worker-owned
var _m4_capabilities: Dictionary = {} # mutex owned
var _m4_last_frame: Dictionary = {} # mutex owned, immutable deep copy
var _m4_control_queue: Array[Dictionary] = [] # mutex owned
var _m4_control_results: Array[Dictionary] = [] # mutex owned
var _m4_serial: int = 0
var _m4_transport_generation: int = 1
var _m4_epoch: int = 1
var _m4_physics_ready: bool = false
var _m4_motion_barrier: bool = false
var _m4_held: String = ""
var _m4_action_queue: Array[Dictionary] = [] # mutex owned
var _m4_action_results: Array[Dictionary] = [] # mutex owned
var _m4_publication_sequence: int = 0 # worker exclusive
var _m4_frame_identity: Array = [] # worker exclusive
var _m4_last_action_id: int = 0 # mutex-owned admission fence
var _m4_last_port_generation: int = 0 # mutex-owned admission fence
var _m4_owner_busy: bool = false # mutex-owned; excludes a physics permit during native work
var _m4_motion_lease: int = 0 # mutex-owned exact-frame permit; zero means no Main interval
var _m4_motion_lease_serial: int = 0
# A native-authenticated reversible displacement refusal keeps its physical
# lease. Only a separately read, constrained pose may resolve that one control;
# no second ordinary/GCR sample or actor effects are applied by this path.
var _m4_constraint_rejection: Dictionary = {} # mutex owned
var _m4_constrained_bodies: Dictionary = {} # mutex owned, at most sixteen per segment
var _m4_constraint_controls: int = 0
var _m4_interval_tick_due: bool = false # a completed physical interval still awaits its owner tick
var _m4_interval_step_serial: int = 0
var _m4_interval_sample: Dictionary = {} # exact ordinary publication pinned by a completed lease
var _m4_interval_usables: Array = [] # bounded copied set admitted with that final publication
var _m4_interval_effects: Array = []
var _m4_reused_prepared_samples: int = 0
var _m4_emissions_inflight: int = 0 # mutex-owned; included in bounded brush admission
var _m4_cells_inflight: int = 0
var _m4_snapshot_calls: int = 0
var _m4_snapshot_usec: int = 0
var _m4_snapshot_max_usec: int = 0
var _m4_frame_copy_calls: int = 0
var _m4_frame_copy_usec: int = 0
var _m4_frame_copy_max_usec: int = 0
var _m4_inventory_serial: int = 0
var _m4_inventory_request: Dictionary = {} # one mutex-owned on-demand read request
var _m4_inventory_result: Dictionary = {} # one immutable copied result, consumed once
var _m4_inventory_inflight: bool = false
var _m4_segment_service_turns: int = 0
var _m4_segment_idle_polls: int = 0
var _m4_compact_motion_receipts: int = 0
var _m4_full_motion_publications: int = 0

var _scenario_request_serial: int = 0
var _scenario_request_applied: bool = false
var _water_exit_request_serial: int = 0
var _water_exit_request_applied: bool = false
var _micro_capture: Dictionary = {}
var _micro_capture_serial: int = 0
var _water_lab_active: bool = false
var _water_policy: Dictionary = {}
var _liquid_policy_receipt: Dictionary = {}
var _liquid_policy_receipt_generation: int = -1
var _water_policy_hash: String = ""
var _water_policy_provenance: Dictionary = {}
var _water_recipe: Dictionary = {}
var _water_recipe_hash: String = ""
var _water_blind_label: String = ""
var _water_action_index: int = 0
var _water_action_history: Array = []
var _water_observations: Array = []
var _water_initial_integer: int = 0
var _water_initial_requested_numerator_255: int = 0
var _water_initial_quantization_error_numerator_255: int = 0
var _water_current_integer: int = 0
var _water_explicit_source: int = 0
var _water_explicit_sink: int = 0

func queue_lab(command: Dictionary) -> void:
	_mutex.lock()
	if _persistent_lease and (not command.has("scenario_reset") or \
			str(command.get("controlled_liquid_setup",{}).get("persistent_operation_id","")) != _persistent_operation_id \
			or not _persistent_prepared_info.is_empty() or not _lab_request.is_empty() or _world_change_inflight):
		_persistent_refusal = "The area continuation owner is frozen; retry after the operation."
		_mutex.unlock()
		return
	if _persistent_lease: _persistent_refusal = ""
	_material_audition.refuse_pending("A scene control command superseded the pending configuration.","scene_command")
	_lab_request_revision += 1
	_paint_epoch += 1
	_invalidate_art_locked("Canvas command changed")
	_lab_request = command.duplicate(true)
	_lab_request["_owner_request_revision"] = _lab_request_revision
	_pending_physical_effects.clear()
	_cancel_physical_usables_locked()
	if command.has("step") or command.has("reset") or command.has("water_reset") or command.has("scenario_reset") or command.has("default_liquid_reset") or command.has("floor"): _paused = true
	_mutex.unlock()

# Per-step owner execution settings, applied before the scenario's own
# apply_interest(). A fixed-interest MicroScenario owns the window flag and
# simulation region: writing the camera window first and the scenario region
# second changed the native region twice per step, and every selected-core
# change discards the derived pressure cache (#201). The final region is the
# scenario region either way; only the transient camera write is skipped.
static func apply_world_execution_settings(world: Object, scenario_owns_interest: bool,
		window_enabled: bool, cadence_enabled: bool, adhesion_enabled: bool,
		interest_center: Vector2i, view_origin: Vector2i, view_size: Vector2i,
		horizontal_buffer: int, vertical_buffer: int) -> void:
	if not scenario_owns_interest:
		world.simulation_window_enabled = window_enabled
	world.cadence_lod_enabled = cadence_enabled
	world.set_liquid_surface_adhesion_enabled(adhesion_enabled)
	world.set_interest_center(interest_center)
	if not scenario_owns_interest:
		world.set_simulation_window(view_origin, view_size, horizontal_buffer, vertical_buffer)


static func prepared_owner_execution(definition: Dictionary, settings: Dictionary) -> Dictionary:
	var origin := Vector2i(int(definition.camera_origin[0]), int(definition.camera_origin[1]))
	var size := Vector2i(480,270)
	var horizontal: int = int(settings.horizontal_buffer)
	var vertical: int = int(settings.vertical_buffer)
	var first := Vector2i(clampi(origin.x-horizontal,0,1023), clampi(origin.y-vertical,0,1023))
	var last := Vector2i(clampi(origin.x+size.x+horizontal,first.x+1,1024),
		clampi(origin.y+size.y+vertical,first.y+1,1024))
	var region: Array = [first.x,first.y,last.x-first.x,last.y-first.y] \
		if settings.simulation_window_enabled else [0,0,1024,1024]
	return {"region":region, "simulation_window_enabled":settings.simulation_window_enabled,
		"cadence_lod_enabled":settings.cadence_lod_enabled,
		"liquid_surface_adhesion_enabled":settings.liquid_surface_adhesion_enabled,
		"view_origin":origin, "view_size":size, "horizontal_buffer":horizontal,"vertical_buffer":vertical}

func acknowledge_prepared_liquid_configuration(serial: int) -> void:
	# Main has installed the accepted camera/configuration before releasing the
	# initial owner frame hold. Old presentation frames cannot rewrite tick zero.
	_mutex.lock()
	if serial == _prepared_frame_serial:
		_prepared_frame_hold = {}
		_prepared_frame_serial = 0
	if serial == int(_prepared_physical_frame_hold.get("serial",-1)):
		_prepared_physical_frame_hold = {}
	_mutex.unlock()

func prepared_physical_liquid_values() -> Dictionary:
	_mutex.lock()
	var copied: Dictionary = _prepared_physical_publication.duplicate(true)
	_mutex.unlock()
	return copied

func complete_prepared_physical_liquid(identity: Dictionary, ready: bool, reason: String = "") -> bool:
	_mutex.lock()
	var current: bool = not _prepared_physical_publication.is_empty() and _prepared_physical_ready.is_empty()
	for key: String in ["token","serial","epoch","instance_id","initial_body_state_sha256"]:
		current = current and identity.get(key) == _prepared_physical_publication.get(key)
	if current: _prepared_physical_ready = {"ready":ready,"reason":reason}
	_mutex.unlock()
	return current

func _retire_prepared_physical_liquid(reason: String = "") -> void:
	if _pending_physical_liquid.is_empty(): return
	_pending_physical_liquid.bridge.discard_liquid_world(_world,int(_pending_physical_liquid.token))
	_pending_physical_liquid = {}
	_mutex.lock()
	_prepared_physical_publication = {};_prepared_physical_ready = {}
	_mutex.unlock()
	if not reason.is_empty(): _lab_status = "Prepared physical replacement refused; " + reason

func _advance_prepared_physical_liquid() -> Dictionary:
	if _pending_physical_liquid.is_empty(): return {}
	_mutex.lock()
	var current: bool = _running and not _reset_requested \
		and int(_pending_physical_liquid.request_revision) == _lab_request_revision \
		and int(_pending_physical_liquid.settings_revision) == _construction_settings_revision
	var readiness: Dictionary = _prepared_physical_ready.duplicate(true)
	_mutex.unlock()
	if not current:
		_retire_prepared_physical_liquid("request, settings or owner lifetime changed")
		return {}
	if readiness.is_empty(): return {}
	if not readiness.ready:
		_retire_prepared_physical_liquid(str(readiness.reason))
		return {}
	var command: Dictionary = _pending_physical_liquid.command.duplicate(true)
	command["_prepared_physical_commit"] = true
	return command

func _prepared_liquid_continuation_token(command: Dictionary) -> int:
	if command.get("_prepared_persistent_commit",false):
		var original: Dictionary = command.duplicate(true)
		original.erase("_prepared_persistent_commit")
		if _persistent_candidate.is_empty() or original != _persistent_candidate.get("command",{}):
			_prepared_liquid_owner_error = "Persistent continuation command binding changed"
			return -1
		return int(_persistent_candidate.token)
	if not command.get("_prepared_physical_commit",false): return 0
	var original: Dictionary = command.duplicate(true)
	original.erase("_prepared_physical_commit")
	if _pending_physical_liquid.is_empty() or original != _pending_physical_liquid.get("command",{}):
		_lab_status = "Prepared physical continuation binding changed; retained session preserved"
		_retire_prepared_physical_liquid()
		return -1
	return int(_pending_physical_liquid.token)

func _commit_controlled_liquid_candidate(bridge: Variant, token: int, request_revision: int,
		settings_revision: int, command: Dictionary, definition: Dictionary, profile: Dictionary,
		owner_execution: Dictionary) -> Variant:
	var physical: Dictionary = command.get("controlled_liquid_setup",{}).get("physical_owner",{})
	var completing: bool = bool(command.get("_prepared_physical_commit",false))
	var persistent_completing: bool = bool(command.get("_prepared_persistent_commit",false))
	var persistent_setup: Dictionary = command.get("controlled_liquid_setup",{})
	var persistent_staging: bool = bool(persistent_setup.get("persistent_stage",false))
	var staged: Dictionary = (_persistent_candidate.get("staged",{}) if persistent_completing else \
		_pending_physical_liquid.get("staged",{})) if completing or persistent_completing else PreparedSampled.prepare(bridge, _world, token,
		Vector2(definition.player_start[0],definition.player_start[1]),
		bool(command.get("sampled_character_enabled",false)),
		bool(command.get("runtime_enclosure_recovery_enabled",true)), profile,
		command.get("exploratory_actor_definitions",[]), _actor_session.identity_epoch(),
		_prepared_actor_factory, _prepared_usable_factory)
	if not staged.get("ok",false):
		_prepared_liquid_owner_error = str(staged.get("error","Prepared owner was retired"))
		return false
	if persistent_staging and not persistent_completing:
		_mutex.lock()
		var persistent_current := _running and _persistent_lease and not _reset_requested \
			and _persistent_operation_id == str(persistent_setup.get("persistent_operation_id","")) \
			and request_revision == _lab_request_revision and settings_revision == _construction_settings_revision \
			and _persistent_candidate.is_empty() and physical.is_empty()
		if persistent_current:
			_persistent_candidate = {"bridge":bridge,"token":token,"command":command.duplicate(true),
				"request_revision":request_revision,"settings_revision":settings_revision,"staged":staged}
			_persistent_prepared_info = {"prepared":true,"operation_id":_persistent_operation_id,"error":""}
		_mutex.unlock()
		return {"deferred":true} if persistent_current else false
	if not physical.is_empty() and not completing:
		var values: Dictionary = bridge.prepared_liquid_world_values(_world,token)
		if values.is_empty():
			_prepared_liquid_owner_error = bridge.get_last_error()
			return false
		values.serial = int(command.get("scenario_request_serial",0))
		values.epoch = int(physical.epoch)
		values.instance_id = int(physical.instance_id)
		_mutex.lock()
		var current: bool = _running and not _reset_requested and request_revision == _lab_request_revision \
			and settings_revision == _construction_settings_revision
		if current:
			_pending_physical_liquid = {"bridge":bridge,"token":token,"command":command.duplicate(true),
				"request_revision":request_revision,"settings_revision":settings_revision,"staged":staged}
			_prepared_physical_publication = values
			_prepared_physical_ready = {}
		_mutex.unlock()
		return {"deferred":true} if current else false
	if _controlled_liquid_prepare_barrier.is_valid(): _controlled_liquid_prepare_barrier.call()
	# Retain the previous sessions through the no-fail swap; refusal never calls
	# clear/configure on them or changes their epochs, equipment or actor state.
	# The native desktop constructor supplies owner policies and a player start without a MicroScenario ID.
	var retire_generic_body_packet: bool = physical.is_empty() and definition.get("id", "") == CyberMicroScenarioContract.WORKBENCH_ID
	var retained_actors: CyberActorPrototypeSession = _actor_session
	var retained_usables: CyberUsableSession = _usable_session
	_mutex.lock()
	var current: bool = _running and not _reset_requested and request_revision == _lab_request_revision \
		and settings_revision == _construction_settings_revision
	if completing:
		current = current and not _pending_physical_liquid.is_empty() \
			and token == int(_pending_physical_liquid.get("token",0)) and bool(_prepared_physical_ready.get("ready",false))
	if persistent_completing:
		current = current and _persistent_lease and not _persistent_candidate.is_empty() \
			and token == int(_persistent_candidate.get("token",0)) \
			and _persistent_operation_id == str(persistent_setup.get("persistent_operation_id",""))
	var committed: bool = bridge.commit_liquid_world(_world, token) if current else false
	if committed:
		_persistent_mode = not str(persistent_setup.get("persistent_operation_id","")).is_empty()
		_scheduler_thread_capacity_hint = int(_world.get_worker_threads())
		var accepted_setup: Dictionary = command.get("controlled_liquid_setup",{})
		if accepted_setup.has("workbench_worker_threads"):
			_native_worker_request = int(accepted_setup.workbench_worker_threads)
		_pending_emissions.clear()
		_pending_cell_emissions.clear()
		_paint_epoch += 1
		_invalidate_art_locked("Canvas replaced")
		_workbench_emitters.clear()
		_workbench_last_emitter_sample = -1
		_workbench_source_commands.clear()
		_workbench_emitter_receipts.clear()
		_workbench_source.reset()
		# A replaced World starts with every device closed and unconfigured;
		# commands queued for the previous World are discarded here.
		_workbench_equipment_commands.clear()
		_workbench_equipment.reset()
		_published_physics_snapshot = null
		_workbench_result = {}
		_workbench_consumed_sample = {}
		_workbench_display = {}
		_workbench_completed_sample = -1
		_workbench_refusal = ""
		_workbench_prepared_sample = -1
		_workbench_sample = command.get("controlled_liquid_setup",{}).get("workbench_sample",{}).duplicate(true)
		_workbench_extent = Vector2i(definition.extent[0],definition.extent[1]) if definition.has("extent") else Vector2i.ZERO
		if retire_generic_body_packet:
			# An accepted actor-free Workbench owns no generic Main body packet.
			# Retiring that old copied input is part of the same no-fail swap.
			_rigid_body_states = PackedFloat32Array()
		if not _workbench_sample.is_empty(): _rigid_body_epoch = _workbench_sample.epoch
		_actor_session = staged.actors
		_usable_session = staged.usables
		_character = staged.character
		_sampled_character_enabled = staged.enabled
		if completing:
			_rigid_body_states = physical.initial_bodies.duplicate()
			_rigid_body_epoch = int(physical.epoch)
			_prepared_physical_frame_hold = {"serial":int(command.get("scenario_request_serial",0)),
				"epoch":int(physical.epoch)}
			_player_environment_profile = profile.duplicate(true)
			_set_physical_actor_epoch_locked(int(physical.epoch))
		if definition.interest.policy == "owner" or definition.execution.policy == "owner":
			_prepared_frame_hold = owner_execution
			_prepared_frame_serial = int(command.get("scenario_request_serial",0))
			_view_origin = owner_execution.view_origin
			_view_size = owner_execution.view_size
			_horizontal_buffer = owner_execution.horizontal_buffer
			_vertical_buffer = owner_execution.vertical_buffer
			_simulation_window_enabled = owner_execution.simulation_window_enabled
			_cadence_lod_enabled = owner_execution.cadence_lod_enabled
			_liquid_surface_adhesion_enabled = owner_execution.liquid_surface_adhesion_enabled
	_mutex.unlock()
	# These references intentionally remain alive until after the mutex fence.
	retained_actors = null
	retained_usables = null
	return committed

func _lab_release(index: int) -> void:
	if _water_lab_active or _micro_active: return
	var plugs: Array[Rect2i] = CyberExperimentTower.plugs(_lab_floor)
	if index < 0 or index >= plugs.size(): return
	var plug: Rect2i = plugs[index]
	for y: int in range(plug.position.y,plug.end.y):
		for x: int in range(plug.position.x,plug.end.x): _world.paint_disc(x,y,0,0,0)

# Applied LCB-001 liquid solver policy receipt, forwarded unchanged. It is
# re-read only after native commits a World replacement (a new generation).
func _liquid_policy_receipt_snapshot() -> Dictionary:
	if _world == null or not _world.has_method(&"get_liquid_policy_session_generation"):
		return {}
	var generation: int = int(_world.get_liquid_policy_session_generation())
	if generation != _liquid_policy_receipt_generation:
		_liquid_policy_receipt = _world.get_liquid_solver_policy()
		_liquid_policy_receipt_generation = generation
	return _liquid_policy_receipt.duplicate(true)

func _water_observe(action: Dictionary = {}) -> Dictionary:
	if not _world.has_method(&"water_experiment_observation"):
		return {}
	var origin: Vector2i=Vector2i.ZERO
	var size: Vector2i=Vector2i(CyberCellWorld.WORLD_WIDTH,CyberCellWorld.WORLD_HEIGHT)
	if not action.is_empty():
		origin=Vector2i(int(action.x),int(action.y))
		size=Vector2i(int(action.width),int(action.height))
	return _world.water_experiment_observation(origin,size)

func _sync_micro_water_state() -> void:
	var state: Dictionary = _scenario_host.legacy_water_state()
	_water_action_index = int(state.action_index)
	_water_action_history = state.actions
	_water_observations = state.observations
	_water_explicit_source = int(state.explicit_source)
	_water_explicit_sink = int(state.explicit_sink)
	_water_current_integer = int(state.current)

func _apply_due_water_actions() -> bool:
	var ok: bool = _scenario_host.before_tick()
	if _water_lab_active: _sync_micro_water_state()
	if not ok: _lab_status = _scenario_host.last_error
	return ok

func _prepared_liquid_install_options(command: Dictionary, definition: Dictionary,
		setup: Dictionary) -> Dictionary:
	_prepared_liquid_owner_error = ""
	var validated: Dictionary = CyberMicroScenarioContract.validate(definition)
	if not validated.ok:
		_lab_status = "Prepared setup rejected; " + str(validated.error)
		return {"ok":false}
	_mutex.lock()
	var settings_revision: int = _construction_settings_revision
	var profile: Dictionary = command.get("_prepared_player_environment_profile",_player_environment_profile).duplicate(true)
	var pending_profile: bool = not _pending_player_environment_profile.is_empty()
	var owner: Dictionary = prepared_owner_execution(validated.definition, {
		"simulation_window_enabled":_simulation_window_enabled,"cadence_lod_enabled":_cadence_lod_enabled,
		"liquid_surface_adhesion_enabled":_liquid_surface_adhesion_enabled,
		"horizontal_buffer":_horizontal_buffer,"vertical_buffer":_vertical_buffer})
	_mutex.unlock()
	if pending_profile:
		_lab_status = "Prepared liquid request retired by a pending player environment profile"
		return {"ok":false}
	if validated.definition.id == CyberMicroScenarioContract.WORKBENCH_ID:
		owner.region = validated.definition.interest.region
		owner.simulation_window_enabled = true
		owner.cadence_lod_enabled = false
	var final_setup: Dictionary = setup.duplicate(true)
	final_setup.owner_execution = owner
	var guard: Callable = _commit_controlled_liquid_candidate.bind(
		int(command.get("_owner_request_revision",-1)),settings_revision,command,validated.definition,profile,owner)
	return {"ok":true,"definition":validated.definition,"transport":validated.transport,"setup":final_setup,"guard":guard}

func _default_liquid_origin() -> Dictionary:
	return _world.get_default_demo_identity() if _world.has_method(&"get_default_demo_identity") else {}

func liquid_default_host_observation_record() -> Dictionary:
	# Main reads only the immutable accepted slot and published generation. It
	# never calls the live World, or copies the full record on every render frame.
	_mutex.lock()
	var generation: int = int(_published_snapshot.lab_context.get("native_default_demo",{}).get("session_generation",-1)) \
		if _published_snapshot != null else -1
	var result: Dictionary = _default_liquid_published_record.duplicate(true) \
		if generation == int(_default_liquid_published_record.get("identity",{}).get("session_generation",-2)) else {}
	_mutex.unlock()
	return result

func _apply_prepared_default_liquid(command: Dictionary) -> bool:
	_scenario_request_serial = int(command.get("scenario_request_serial",0))
	_scenario_request_applied = false
	var origin: Dictionary = _default_liquid_origin()
	var setup: Dictionary = command.get("controlled_liquid_setup",{})
	var physical: Dictionary = setup.get("physical_owner",{})
	var player_configuration: Dictionary=command.get("default_player_configuration",{})
	var trial: bool=physical.get("kind","")=="trial_body"
	var sampled: bool=bool(command.get("sampled_character_enabled",false))
	var valid_reference: bool=(not trial and physical.get("kind","")=="reference_body" and physical.get("epoch",-1)==0 \
		and physical.get("initial_bodies") is PackedFloat32Array \
		and physical.initial_bodies.size()==3*CyberRigidBodyCoupling.INPUT_STRIDE and sampled \
		and str(player_configuration.get("physical_trial","" )).is_empty() and player_configuration.get("representation","")=="sampled")
	var valid_trial: bool=(_prepared_trial_values_valid(physical) and not sampled \
		and player_configuration.get("representation","")=="barrel-rapier" \
		and player_configuration.get("physical_trial","")==physical.get("trial_arm","") \
		and not player_configuration.get("runtime_recovery_enabled",true))
	if origin.get("native_recipe_id","") != "cybersand-desktop-default-demo-v1" \
		or not origin.get("healthy",false) or origin.get("session_generation",-1) != command.get("expected_default_generation",-2) \
		or _lab_active or _micro_active or _water_lab_active or _actor_session.active() \
		or command.get("source_sampled_character_enabled")!=_sampled_character_enabled \
		or command.get("expected_rigid_body_epoch",-1)!=_rigid_body_epoch \
		or setup.get("intent","") != "exploratory" or not command.get("exploratory_actor_definitions",[]).is_empty() \
		or not player_configuration.get("physical_rig","").is_empty() or not player_configuration.get("actor_model","").is_empty() \
		or player_configuration.get("actor_producer","")!="human" or player_configuration.get("actor_demo_npcs",true) \
		or not player_configuration.get("actor_definitions",[]).is_empty() or not (valid_reference or valid_trial) \
		or not physical.get("instance_id") is int or physical.instance_id == 0 \
		or not physical.get("initial_bodies") is PackedFloat32Array:
		_lab_status = "Prepared native default demo refused; original healthy constructor and staged reference or single trial owner required"
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		return false
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null or not bridge.has_method(&"prepare_liquid_default_demo"):
		_lab_status = "Native default demo preparation requires the rebuilt native adapter"
		return false
	_mutex.lock()
	var settings_revision: int = _construction_settings_revision
	var profile: Dictionary = command.get("_prepared_player_environment_profile",_player_environment_profile).duplicate(true)
	var pending_profile: bool = not _pending_player_environment_profile.is_empty()
	var owner: Dictionary = command.get("default_owner_execution",{}).duplicate(true)
	var settings_match: bool = (owner.get("view_size") == _view_size
		and owner.get("horizontal_buffer") == _horizontal_buffer and owner.get("vertical_buffer") == _vertical_buffer
		and owner.get("simulation_window_enabled") == _simulation_window_enabled
		and owner.get("cadence_lod_enabled") == _cadence_lod_enabled
		and owner.get("liquid_surface_adhesion_enabled") == _liquid_surface_adhesion_enabled)
	_mutex.unlock()
	if pending_profile or not settings_match or not owner.get("view_origin") is Vector2i:
		_lab_status = "Prepared native default demo retired by owner settings or player profile"
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		return false
	var first := Vector2i(clampi(owner.view_origin.x-owner.horizontal_buffer,0,1023),clampi(owner.view_origin.y-owner.vertical_buffer,0,1023))
	var last := Vector2i(clampi(owner.view_origin.x+owner.view_size.x+owner.horizontal_buffer,first.x+1,1024),
		clampi(owner.view_origin.y+owner.view_size.y+owner.vertical_buffer,first.y+1,1024))
	owner.region = [first.x,first.y,last.x-first.x,last.y-first.y] if owner.simulation_window_enabled else [0,0,1024,1024]
	var options: Dictionary = {"region":PackedInt32Array(owner.region),"intent":"exploratory","pacing":"host_paced",
		"simulation_window_enabled":owner.simulation_window_enabled,"cadence_lod_enabled":owner.cadence_lod_enabled,
		"liquid_surface_adhesion_enabled":owner.liquid_surface_adhesion_enabled,
		"normalization":setup.get("normalization",""),"maximum_rule_radius":setup.get("maximum_rule_radius",2),
		"pressure_gas_compartment_capacity":setup.get("pressure_gas_compartment_capacity",1024),
		"initial_bodies":physical.initial_bodies}
	var token: int = _prepared_liquid_continuation_token(command)
	if token < 0: return false
	if token == 0: token = bridge.prepare_liquid_default_demo(_world,command.get("liquid_policy",PackedInt32Array()),options)
	if token == 0:
		_lab_status = "Prepared native default demo refused; " + str(bridge.get_last_error())
		return false
	var captured: Dictionary = bridge.prepared_liquid_run_capture(_world,token)
	if captured.get("lifecycle","") != "prepared" or captured.get("token",0) != token:
		bridge.discard_liquid_world(_world,token)
		_lab_status = "Prepared native default demo capture retired"
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		return false
	var receipt: Dictionary = captured.native_run_encoding
	# Profile finalization adds its hash through GDScript member syntax, whose
	# key is a StringName. Copy keys explicitly into the frozen pure-value claim
	# vocabulary while retaining every actual profile value and its hash.
	var claim_profile: Dictionary = {}
	for key: Variant in profile: claim_profile[str(key)] = profile[key]
	var owner_inputs: Dictionary = {"scope":"native_default_recipe_and_owner_inputs_v1",
		"input_owner":"exclusive_desktop_simulation_owner","native_recipe_id":origin.native_recipe_id,
		"player_start":[150,145],"player_environment_profile":claim_profile,
		"sampled_runtime_recovery_enabled":command.get("runtime_enclosure_recovery_enabled",true),
		"player_representation":player_configuration.get("representation",""),"physical_trial":player_configuration.get("physical_trial",""),
		"physical_owner_epoch":physical.epoch,
		"native_initial_execution":{"intent":receipt.run_intent,"pacing":receipt.pacing,"region":Array(receipt.region),
			"simulation_window_enabled":receipt.simulation_window_enabled,"cadence_lod_enabled":receipt.cadence_lod_enabled,
			"liquid_surface_adhesion_enabled":receipt.liquid_surface_adhesion_enabled,
			"worker_threads":receipt.worker_threads,"maximum_rule_radius":receipt.maximum_rule_radius},
		"native_initial_body_input":{"values":Array(physical.initial_bodies),"sha256":receipt.initial_body_state_sha256,
			"body_count":receipt.initial_body_count}}
	var observed: Dictionary = LiquidHostEvidence.collect(bridge,receipt,owner_inputs)
	if not observed.get("ok",false):
		bridge.discard_liquid_world(_world,token)
		_lab_status = "Prepared native default observation refused; " + str(observed.get("error","unknown"))
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		return false
	var staged_identity: Dictionary = {"schema_version":1,"kind":"qualified_liquid_host_observation_identity",
		"digest":observed.evidence.digest(),"native_receipt_hash":receipt.receipt_hash,
		"session_generation":receipt.session_generation,"native_recipe_id":origin.native_recipe_id,
		"run_intent":receipt.run_intent,"host_eligible_for_full_matched_evidence":false,
		"publication_matches_current_path_file":observed.evidence.snapshot().runtime.publication_manifest.artifact_matches_current_path_file,
		"mapped_module_binding":"unverified","complete_host_binding":"unverified"}
	staged_identity.make_read_only()
	var record: Dictionary = {"identity":staged_identity,"values":observed.evidence.snapshot(),
		"canonical_bytes_hex":observed.evidence.canonical_bytes().hex_encode()}
	_freeze_capture(record)
	# Owner adapter data supplies no MicroScenario or caller-authored geometry.
	var sampled_owner: Dictionary = {"player_start":[150,145],"interest":{"policy":"owner"},"execution":{"policy":"owner"}}
	var result: Variant = _commit_controlled_liquid_candidate(bridge,token,int(command.get("_owner_request_revision",-1)),
		settings_revision,command,sampled_owner,profile,owner)
	if result is Dictionary and result.get("deferred",false): return false
	if not result is bool or not result:
		bridge.discard_liquid_world(_world,token)
		_lab_status = "Prepared native default replacement retired; " + _prepared_liquid_owner_error
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		return false
	if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
	_default_liquid_identity = staged_identity
	_mutex.lock();_default_liquid_published_record = record;_mutex.unlock()
	_world_generation += 1
	_scenario_host.clear();_lab_active = false;_micro_active = false;_water_lab_active = false
	_micro_capture = {};_lab_schedule.clear();_lab_inputs.clear()
	_simulation_failed = false;_scenario_request_applied = true
	_lab_status = "Native default demo installed with selected liquids and " + ("single trial body" if trial else "original reference bodies")
	return true

func _prepared_trial_values_valid(physical: Dictionary) -> bool:
	return physical.get("kind","")=="trial_body" and physical.get("epoch") is int and physical.epoch>=1 \
		and physical.get("instance_id") is int and physical.instance_id!=0 \
		and physical.get("initial_bodies") is PackedFloat32Array \
		and PreparedTrialBody.valid_input(physical.initial_bodies,str(physical.get("trial_arm","")))

func _apply_lab(command: Dictionary) -> bool:
	if command.is_empty(): return false
	if command.has("default_liquid_reset"): return _apply_prepared_default_liquid(command)
	if command.has("reset"):
		_water_exit_request_serial = int(command.get("water_exit_request_serial",0))
		_water_exit_request_applied = false
		if not ClassDB.class_exists(&"CyberDemoBridge") or not _world.has_method(&"has_failed"):
			_lab_status = "Experiment Tower requires the native backend"
			return false
		var resolved: Dictionary = command.profile if command.has("profile") else CyberTransportProfiles.resolve(_lab_profile)
		if not resolved.get("ok",false):
			_lab_status = "Profile rejected; running world preserved"
			return false
		var tower_definition: Dictionary = MicroCatalogue.tower(resolved.profile)
		var tower_setup: Dictionary = command.get("controlled_liquid_setup",{})
		var tower_guard: Callable = Callable()
		if not tower_setup.is_empty():
			_scenario_request_serial = int(command.get("scenario_request_serial",0))
			_scenario_request_applied = false
			if tower_setup.get("intent","") != "exploratory" or not command.get("sampled_character_enabled",false) \
				or not tower_setup.get("physical_owner",{}).is_empty():
				_lab_status = "Prepared Tower requires its sampled exploratory owner"
				return false
			tower_definition = MicroCatalogue.prepared_tower(resolved.profile,int(command.get("floor",_lab_floor)))
			var prepared: Dictionary = _prepared_liquid_install_options(command,tower_definition,tower_setup)
			if not prepared.ok: return false
			tower_definition = prepared.definition;tower_setup = prepared.setup;tower_guard = prepared.guard
			resolved = prepared.transport
		if not _scenario_host.install(
			_world,
			tower_definition,
			str(command.get("scenario_mode", "Inspect")),true,command.get("liquid_policy",null),tower_setup,tower_guard
		):
			_lab_status = _scenario_host.last_error
			return false
		_world_generation += 1
		if tower_setup.is_empty():
			_activate_sampled_character(Vector2(tower_definition.player_start[0],tower_definition.player_start[1]),true)
		else:
			_scenario_request_applied = true
		_lab_profile = resolved.profile.duplicate(true)
		_lab_profile_hash = str(resolved.hash)
		_lab_active = true
		_lab_schedule.clear();_lab_inputs.clear()
		_simulation_failed = false
		_lab_status = "%s / profile v1 %s / recipe v%d / seed 0" % [str(_lab_profile.name),_lab_profile_hash.left(12),CyberExperimentTower.VERSION]
		if not tower_setup.is_empty() and _scenario_host.summary().get("failed",false):
			_lab_status = "Experiment Tower installed; apparatus failed: " + _scenario_host.last_error
		_water_lab_active=false
		_micro_active=false
		_micro_capture={}
		_water_exit_request_applied = true
	if command.has("water_reset"):
		var water_setup: Dictionary = command.get("controlled_liquid_setup",{})
		if not water_setup.is_empty():
			_scenario_request_serial = int(command.get("scenario_request_serial",0))
			_scenario_request_applied = false
		if not ClassDB.class_exists(&"CyberDemoBridge") or not _world.has_method(&"get_water_experiment_policy"):
			_lab_status="Water Feel Lab requires the current native backend"
			return false
		var resolved: Dictionary=CyberWaterExperimentProfiles.resolve(
			{},{},command.get("water_policy",{}))
		if not resolved.get("ok",false) or (
			command.has("water_policy_hash") and str(command.water_policy_hash)!=str(resolved.hash)
		):
			_lab_status="Water policy rejected; running world preserved"
			return false
		var recipe: Dictionary=CyberWaterFeelScenarios.recipe(
			str(resolved.policy.scenario_id),int(resolved.policy.seed))
		if recipe.is_empty():
			_lab_status="Water scenario rejected; running world preserved"
			return false
		var profile_result: Dictionary=CyberTransportProfiles.resolve(
			CyberTransportProfiles.preset(0))
		var water_definition: Dictionary = MicroCatalogue.water(resolved)
		var water_guard: Callable = Callable()
		var continuation_token: int = _prepared_liquid_continuation_token(command)
		if continuation_token < 0: return false
		if not water_setup.is_empty():
			var physical: Dictionary = water_setup.get("physical_owner",{})
			var reference_body: bool = not physical.is_empty()
			if water_setup.get("intent","") != "exploratory" \
				or not str(command.get("blind_label","")).is_empty() or not _water_blind_label.is_empty() \
				or not command.get("sampled_character_enabled",false) or bool(recipe.body_enabled) != reference_body:
				_lab_status = "Prepared Water Feel rejected; requires an unblinded sampled Exploratory owner and staged reference bodies"
				return false
			if reference_body and (physical.get("kind","") != "reference_body" \
				or not physical.get("epoch") is int or physical.epoch != 0 \
				or not physical.get("instance_id") is int or physical.instance_id == 0 \
				or not physical.get("initial_bodies") is PackedFloat32Array \
				or physical.initial_bodies.size() != 3*CyberRigidBodyCoupling.INPUT_STRIDE):
				_lab_status = "Prepared Water Feel reference body values rejected; retained owner preserved"
				return false
			var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
			var admitted: Dictionary = bridge.validate_liquid_policy(command.get("liquid_policy",bridge.default_liquid_policy()))
			var source_refusal: String = MicroCatalogue.prepared_water_source_refusal(admitted.get("receipt",{}),recipe)
			if not source_refusal.is_empty():
				_lab_status = source_refusal
				return false
			water_definition = MicroCatalogue.prepared_water(resolved)
			var prepared: Dictionary = _prepared_liquid_install_options(command,water_definition,water_setup)
			if not prepared.ok: return false
			water_definition = prepared.definition;water_setup = prepared.setup;water_guard = prepared.guard
		var retained_host_error: String = _scenario_host.last_error
		var retained_host_refusal: Dictionary = _scenario_host.last_liquid_policy_refusal
		if not _scenario_host.install(_world,water_definition,str(command.get("scenario_mode","Inspect")),true,
			command.get("liquid_policy",null),water_setup,water_guard,continuation_token):
			if not _pending_physical_liquid.is_empty() and not command.get("_prepared_physical_commit",false):
				_scenario_host.last_error = retained_host_error
				_scenario_host.last_liquid_policy_refusal = retained_host_refusal
				return false
			_lab_status="Water Apply + Reset rejected; "+_scenario_host.last_error
			if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
			return false
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		_world_generation += 1
		_lab_profile=profile_result.profile.duplicate(true)
		_lab_profile_hash=str(profile_result.hash)
		_lab_active=true
		_water_lab_active=true
		_micro_active=false
		_micro_capture={}
		_water_policy=resolved.policy.duplicate(true)
		_water_policy_hash=str(resolved.hash)
		_water_policy_provenance=command.get("water_policy_provenance",{}).duplicate(true)
		_water_recipe=recipe.duplicate(true)
		_water_recipe_hash=CyberWaterFeelScenarios.recipe_hash(recipe)
		_water_blind_label=str(command.get("blind_label",""))
		_water_action_index=0
		_water_action_history.clear()
		_water_observations.clear()
		_water_explicit_source=0
		_water_explicit_sink=0
		_water_initial_integer=int(_water_observe().get("water_integer",0))
		_water_current_integer=_water_initial_integer
		_water_initial_requested_numerator_255=0
		for offset: int in range(0,recipe.partial_water_fills.size(),6):
			_water_initial_requested_numerator_255+=(
				int(recipe.partial_water_fills[offset+2])
				*int(recipe.partial_water_fills[offset+3])
				*int(recipe.partial_water_fills[offset+4])
				*int(resolved.derived.maximum))
		_water_initial_quantization_error_numerator_255=(
			_water_initial_integer*255-_water_initial_requested_numerator_255)
		_lab_schedule.clear();_lab_inputs.clear()
		_simulation_failed=false
		if water_setup.is_empty(): _activate_sampled_character(Vector2(recipe.player_start), true)
		else: _scenario_request_applied = true
		if _water_blind_label!="":
			_lab_status="Water Feel candidate %s / scenario %s / seed %d" % [
				_water_blind_label,str(_water_policy.scenario_id),int(_water_policy.seed)]
		else:
			_lab_status="Water Feel unblinded / policy %s / recipe %s / seed %d" % [
				_water_policy_hash.left(12),_water_recipe_hash.left(12),
				int(_water_policy.seed)]
		if not water_setup.is_empty() and _scenario_host.summary().get("failed",false):
			_lab_status = "Water Feel installed; apparatus failed: " + _scenario_host.last_error
	if command.has("scenario_reset"):
		_scenario_request_serial = int(command.get("scenario_request_serial", 0))
		_scenario_request_applied = false
		var actor_definitions: Array = command.get("exploratory_actor_definitions", [])
		var controlled_setup: Dictionary = command.get("controlled_liquid_setup", {})
		var exploratory_liquid: bool = controlled_setup.get("intent", "controlled") == "exploratory"
		var physical: Dictionary = controlled_setup.get("physical_owner",{})
		var continuation_token: int = _prepared_liquid_continuation_token(command)
		if continuation_token < 0: return false
		if not physical.is_empty() and (not exploratory_liquid
			or not MicroCatalogue.exploratory_actor_map(command.scenario_reset)
			or str(command.get("scenario_mode","Inspect")) == "Benchmark"
			or not bool(command.scenario_reset.body_enabled) or bool(command.scenario_reset.player_enabled)
			or bool(command.get("sampled_character_enabled",true)) or not actor_definitions.is_empty()
			or not physical.get("epoch") is int or int(physical.epoch) < 1
			or not physical.get("instance_id") is int or int(physical.instance_id) == 0
			or not physical.get("initial_bodies") is PackedFloat32Array or physical.initial_bodies.is_empty()):
			_lab_status = "Prepared physical ownership requires a bounded exploratory body request"
			return false
		if physical.get("kind","")=="trial_body" and not _prepared_trial_values_valid(physical):
			_lab_status="Prepared trial body geometry or identity refused";return false
		if not controlled_setup.is_empty() and not exploratory_liquid and (not actor_definitions.is_empty() \
			or bool(command.get("sampled_character_enabled", true))):
			_lab_status = "Controlled liquid preparation requires an actor-free request"
			return false
		if not actor_definitions.is_empty() and (
			not MicroCatalogue.exploratory_actor_map(command.scenario_reset)
			or str(command.get("scenario_mode", "Inspect")) == "Benchmark"
			or not bool(command.scenario_reset.player_enabled)
			or not bool(command.get("sampled_character_enabled", true))
			or not ActorSession.valid_definitions(actor_definitions)):
			_lab_status = "Refused actor configuration for controlled scenario"
			return false
		var guard: Callable = Callable()
		_prepared_liquid_owner_error = ""
		if not controlled_setup.is_empty():
			var prepared: Dictionary = _prepared_liquid_install_options(command,command.scenario_reset,controlled_setup)
			if not prepared.ok: return false
			controlled_setup = prepared.setup;guard = prepared.guard
		var retained_host_error: String = _scenario_host.last_error
		var retained_host_refusal: Dictionary = _scenario_host.last_liquid_policy_refusal
		# The host validates the raw definition below, including missing identity.
		# A registered hot source keeps its actual host object. Cold staging and
		# commit use a different host, assigned only after native success.
		var install_host: CyberMicroScenarioHost = MicroHost.new() if not _persistent_resident_hosts.is_empty() \
			and not str(controlled_setup.get("persistent_operation_id","")).is_empty() else _scenario_host
		if not install_host.install(_world, command.scenario_reset, str(command.get("scenario_mode", "Inspect")),
			command.scenario_reset.get("id", "") != CyberMicroScenarioContract.WORKBENCH_ID,
			command.get("liquid_policy", null), controlled_setup, guard, continuation_token):
			if not _persistent_candidate.is_empty() and not command.get("_prepared_persistent_commit",false):
				_scenario_host.last_error = retained_host_error
				_scenario_host.last_liquid_policy_refusal = retained_host_refusal
				return false
			if not _pending_physical_liquid.is_empty() and not command.get("_prepared_physical_commit",false):
				_scenario_host.last_error = retained_host_error
				_scenario_host.last_liquid_policy_refusal = retained_host_refusal
				return false
			_lab_status = "MicroScenario rejected; " + (_prepared_liquid_owner_error \
				if not _prepared_liquid_owner_error.is_empty() else install_host.last_error)
			if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
			return false
		_scenario_host = install_host
		if command.get("_prepared_physical_commit",false): _retire_prepared_physical_liquid()
		if command.get("_prepared_persistent_commit",false):
			_persistent_candidate = {}
			_mutex.lock()
			_persistent_prepared_info = {}
			_mutex.unlock()
		_world_generation += 1
		var definition: Dictionary = _scenario_host.definition()
		var transport: Dictionary = CyberTransportProfiles.resolve(definition.transport_profile)
		_lab_profile = transport.profile.duplicate(true)
		_lab_profile_hash = str(transport.hash)
		_lab_active = true
		_micro_active = true
		_water_lab_active = false
		_water_recipe.clear()
		_lab_schedule.clear()
		_lab_inputs.clear()
		_micro_capture = {}
		_simulation_failed = false
		if controlled_setup.is_empty():
			_configure_sampled_character(
				Vector2(definition.player_start[0], definition.player_start[1]),
				bool(command.get("sampled_character_enabled", true)),
				bool(command.get("runtime_enclosure_recovery_enabled", true))
			)
			if not actor_definitions.is_empty():
				if not _actor_session.configure(actor_definitions, _world):
					_lab_status = "Refused exploratory actor configuration"
					return false
				if not _usable_session.configure(_actor_session.snapshot()):
					_actor_session.clear()
					_lab_status = "Refused exploratory equipment session"
					return false
				_character = _actor_session.player()
				_sampled_character_enabled = true
		_scenario_request_applied = true
		_lab_status = ("MicroScenario installed; apparatus failed: " + _scenario_host.last_error \
			if _scenario_host.summary().get("failed", false) else "MicroScenario " + str(definition.id))
	if not _lab_active: return false
	if command.has("scenario_capture") and _scenario_host.active():
		_micro_capture = _scenario_host.capture(command.get("identity", {}))
		_freeze_capture(_micro_capture)
		_micro_capture_serial += 1
	if (_water_lab_active or _micro_active) and (command.has("release") or command.has("schedule") or command.has("floor")):
		_lab_status="Water Feel uses only registered scenario actions; Tower releases are disabled"
		return false
	if command.has("floor"):
		_lab_schedule.clear() # Navigation abandons scheduled inputs; no catch-up.
		_lab_floor = clampi(int(command.floor),0,4)
		# Prepared Tower already staged this exact floor landing before capture.
		if not command.has("reset") or command.get("controlled_liquid_setup",{}).is_empty():
			_activate_sampled_character(CyberExperimentTower.landing(_lab_floor), true)
	if command.has("release"):
		_lab_release(int(command.release))
		if command.get("adjacent",false): _lab_release(int(command.release)+1)
	if command.has("schedule"):
		var tick: int = int(_world.get_tick_index())
		_lab_schedule = [[tick+30,int(command.schedule),_lab_floor],[tick+90,int(command.schedule)+1,_lab_floor]]
	if _lab_inputs.size() < 256:
		var recorded: Dictionary = command.duplicate(true)
		recorded.erase("profile")
		recorded.erase("scenario_reset")
		recorded.erase("identity")
		recorded.erase("water_policy")
		recorded.erase("water_policy_hash")
		recorded.erase("water_policy_provenance")
		_lab_inputs.append({"tick":int(_world.get_tick_index()),"command":recorded,"profile_hash":_lab_profile_hash})
	return command.has("reset") or command.has("water_reset") or command.has("scenario_reset")

static func _freeze_capture(value: Variant) -> void:
	# One retained record may appear in several snapshots. Freeze nested values
	# once instead of copying a potentially large definition every frame.
	if value is Dictionary:
		for nested: Variant in value.values(): _freeze_capture(nested)
		value.make_read_only()
	elif value is Array:
		for nested: Variant in value: _freeze_capture(nested)
		value.make_read_only()

var _published_snapshot: CyberSimulationSnapshot
# One immutable native/terrain completion, independent of material extraction.
# The matching graphical publication uses the same globally reserved serial.
# Native ownership stays here; the mailbox contains no World, RID or Node.
var _published_physics_snapshot: CyberSimulationSnapshot
var _combined_physics_publication: bool = OS.get_environment("CYBERSAND_DIAG_PHYSICS_PUBLICATION") != "early"
var _publication_detail_trace: bool = OS.get_environment("CYBERSAND_DIAG_COMMON_OBSERVER") != "1"
var _physics_causal_trace: bool = OS.get_environment("CYBERSAND_DIAG_PHYSICS_CAUSAL_TRACE") == "1"
# Default-off PUBPRES recovery treatment. This parks only an owner whose actual
# body sample has already completed; the ordinary native-sample fence therefore
# forbids another material tick. Commands, fresh samples and due render capture
# still wake it. A bounded heartbeat retains ordinary status/diagnostic service.
var _workbench_sample_idle_enabled: bool = OS.get_environment("CYBERSAND_DIAG_WORKBENCH_SAMPLE_IDLE") == "1"
var _workbench_sample_idle_waits: int = 0 # Mutex-owned readback, never physical credit.
var _workbench_sample_idle_usec: int = 0
var _workbench_sample_idle_last_wake: String = ""
var _workbench_sample_idle_active: bool = false
var _snapshot_serial: int = 0
var _snapshot_cells: PackedByteArray = PackedByteArray()
var _snapshot_world_revision: int = -1
# World incarnation is independent of native revisions, actor epochs and
# transport/full-refresh serials. Only the exclusive owner advances it after
# an accepted reset/replacement; publication retains it with the render bytes.
var _world_generation: int = 1
var _pending_render_world_generation: int = 0
var _last_render_snapshot_usec: int = -DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
var _pending_render_snapshot_serial: int = 0
var _pending_render_channels: int = 1
var _pending_render_full_refresh: bool = false
var _pending_render_patch_rectangles: PackedInt32Array = PackedInt32Array()
var _pending_render_patch_cells: PackedByteArray = PackedByteArray()
var _pending_render_tick_index: int = 0
var _pending_render_generated_usec: int = 0
var _pending_render_character_position: Vector2 = Vector2.ZERO
var _pending_render_character_velocity: Vector2 = Vector2.ZERO
var _pending_render_character_grounded: bool = false
var _pending_render_rigid_body_states: PackedFloat32Array = PackedFloat32Array()
var _pending_render_simulation_time_ms: float = 0.0
var _pending_render_worker_step_time_ms: float = 0.0
var _pending_render_worker_overruns: int = 0
var _pending_render_context: Dictionary = {}
var _pending_render_payload_generation: int = 0
# One validated complete frame has its own budget. Appended dirty data still
# shares the original byte and rectangle limits until an accepted ACK.
var _pending_render_baseline_bytes: int = 0
var _pending_render_recovery_required: bool = false
var _last_attempted_render_revision: int = -1
var _published_render_payload_generation: int = -1
var _published_render_patch_rectangles: PackedInt32Array = PackedInt32Array()
var _published_render_patch_cells: PackedByteArray = PackedByteArray()
var _acknowledged_render_snapshot_serial: int = 0
var _render_full_refresh_requested: bool = false
var _fallback_render_snapshot_serial: int = 0
var _snapshot_hard_surface_revision: int = -1
var _snapshot_hard_surface_epoch: int = -1
var _snapshot_hard_surface_world_generation: int = -1
var _snapshot_hard_surface_rectangles: PackedInt32Array = PackedInt32Array()
var _snapshot_hard_surface_rectangles_valid: bool = false
var _snapshot_hard_surface_chunk_rectangles: PackedInt32Array = PackedInt32Array()
var _snapshot_hard_surface_chunk_rectangles_valid: bool = false
var _last_hard_surface_snapshot_usec: int = -HARD_SURFACE_SNAPSHOT_INTERVAL_USEC
var _worker_overruns: int = 0
var _scheduler_thread_capacity_hint: int = 1
var _backend_name: String = "gdscript-serial-fallback"
var _participation_sampling_enabled: bool = false # Mutex-owned request; default off.
var _participation_bridge: Variant
var _participation_sample: Dictionary = {} # Worker-exclusive immutable value.
var _participation_sample_sequence: int = 0
var _participation_sample_usec: int = -PARTICIPATION_SAMPLE_INTERVAL_USEC


func set_worker_participation_sampling(enabled: bool) -> void:
	_mutex.lock()
	_participation_sampling_enabled = enabled
	_mutex.unlock()


func _empty_worker_participation() -> Dictionary:
	# An unobserved value is published too. Retain one immutable empty value
	# instead of allocating a mutable Dictionary on every default-off frame.
	# Replacing the owner slot must not mutate any previously published sample.
	if not _participation_sample.is_empty() or not _participation_sample.is_read_only():
		_participation_sample = {}
		_participation_sample.make_read_only()
	return _participation_sample


func _sample_worker_participation(now_usec: int) -> Dictionary:
	_mutex.lock()
	var enabled: bool = _participation_sampling_enabled
	_mutex.unlock()
	if not enabled:
		return _empty_worker_participation()
	if int(_participation_sample.get("world_generation", -1)) != _world_generation:
		_empty_worker_participation()
	var completed_tick: int = int(_world.tick_index)
	if completed_tick <= 0 or completed_tick == int(_participation_sample.get("completed_tick", -1)) \
		or now_usec - _participation_sample_usec < PARTICIPATION_SAMPLE_INTERVAL_USEC:
		return _participation_sample
	# Only the exclusive owner queries copied adapter statistics. This is an
	# opt-in, at-most-4Hz bounded count query; no cells, textures, or live World
	# reference crosses to Main. No native kernel or worker-pool API changes.
	_participation_sample_usec = now_usec
	if _backend_name != "native-phased" or not ClassDB.class_exists(&"CyberDemoBridge"):
		return _empty_worker_participation()
	if _participation_bridge == null:
		_participation_bridge = ClassDB.instantiate(&"CyberDemoBridge")
	if _participation_bridge == null or not _participation_bridge.has_method(&"inspect_statistics"):
		return _empty_worker_participation()
	var started: int = Time.get_ticks_usec()
	_participation_sample_usec = started
	var values: Dictionary = _participation_bridge.inspect_statistics(_world)
	if not values.get("ok", false) or int(values.get("completed_tick", -1)) != completed_tick:
		return _empty_worker_participation()
	_participation_sample_sequence += 1
	_participation_sample = {"world_generation":_world_generation, "completed_tick":completed_tick,
		"sampled_usec":started, "sequence":_participation_sample_sequence,
		"native_tick_ms":float(_world.simulation_time_ms),
		"workers_observed":int(values.get("values", {}).get("worker_threads_observed", -1)),
		"worker_capacity":int(_world.get_worker_threads()),
		"phase_jobs":values.get("phase_jobs_last_tick", []).duplicate(),
		"collection_usec":Time.get_ticks_usec()-started,
		"scope":"maximum distinct task-claiming participants in one phase dispatch of this completed tick; an inline nonempty phase counts the owner as one; not utilization or simultaneous execution"}
	_freeze_capture(_participation_sample)
	return _participation_sample


func _create_world():
	if ClassDB.class_exists(&"CyberNativeCellWorld"):
		var native_world: Object = ClassDB.class_call_static(&"CyberNativeCellWorld",&"create_gameplay_world") if _gameplay_water else ClassDB.instantiate(&"CyberNativeCellWorld")
		if native_world != null:
			return native_world
	return CyberCellWorld.new()


func _configure_sampled_character(
	spawn_position: Vector2,
	enabled: bool,
	runtime_recovery_enabled: bool
) -> void:
	_mutex.lock()
	_prepared_frame_hold = {}
	_prepared_frame_serial = 0
	_prepared_physical_frame_hold = {}
	_mutex.unlock()
	_actor_session.clear()
	_usable_session.clear()
	if _character is CyberActorPrototype:
		_character = CyberSampledCharacter.new()
		_character.configure_profile(_player_environment_profile)
	_sampled_character_enabled = enabled
	_character.configure_runtime_enclosure_recovery(runtime_recovery_enabled)
	_character.reset(spawn_position)
	if enabled:
		_character.recover_invalid_spawn(_world)


func _activate_sampled_character(
	spawn_position: Vector2,
	runtime_recovery_enabled: bool
) -> void:
	_configure_sampled_character(
		spawn_position,
		true,
		runtime_recovery_enabled
	)


func object_shard_request_same_world() -> Dictionary:
	# Main requests attachment once the ordinary Workbench has been prepared.
	_mutex.lock()
	var ok: bool = _running and not _m4_attach_requested and not bool(_m4_capabilities.get("native_attached",false))
	if ok:
		_m4_attach_requested = true
		_m4_transport_generation += 1
	var ticket: Dictionary = {"ok":ok,"outcome":"AttachQueued" if ok else "AlreadyAttachedOrClosed",
		"transport_generation":_m4_transport_generation}
	_mutex.unlock()
	return ticket

func object_shard_same_world_capabilities() -> Dictionary:
	_mutex.lock()
	var value: Dictionary = _m4_capabilities.duplicate(true)
	value["held_reason"] = _m4_held
	_mutex.unlock()
	return value

static func _m4_target_payload_valid(target: Dictionary) -> bool:
	if target.size()>24 or not target.get("expected") is Dictionary or target.expected.size()!=4: return false
	for key: Variant in target:
		if not key is String: return false
		if key=="expected": continue
		if not target[key] is int and not target[key] is Vector2i: return false
	for key: Variant in target.expected:
		if key not in ["material","state_a","state_b","temperature"] or not target.expected[key] is int: return false
	return true

static func _m4_action_payload_valid(request: Dictionary) -> bool:
	if request.size()>28 or request.get("operation","") not in ["erase","ignite","inspect","reabsorb"] \
		or not request.get("position") is Vector2i or not request.get("target") is Dictionary \
		or not request.get("observation") is Dictionary: return false
	for key: Variant in request:
		if not key is String: return false
		if key in ["target","targets","terrain_cells","observation"]: continue
		if not request[key] is int and not request[key] is String and not request[key] is Vector2i: return false
	var terrain: bool = request.get("domain","")=="terrain"
	if request.get("domain","") not in ["","terrain"] or request.has("terrain_cells")!=terrain: return false
	if terrain:
		if request.get("operation") not in ["erase","ignite"] or request.has("targets") \
				or not request.target.is_empty() or not request.get("terrain_cells") is Array \
				or request.terrain_cells.is_empty() or request.terrain_cells.size()>4096: return false
		for cell: Variant in request.terrain_cells:
			if not cell is Vector2i: return false
		if request.terrain_cells[0]!=request.position: return false
	elif not _m4_target_payload_valid(request.target): return false
	if request.has("targets"):
		if not request.targets is Array or request.targets.is_empty() or request.targets.size()>4096 \
				or request.get("operation") not in ["erase","ignite"]: return false
		if request.targets[0]!=request.target or request.target.get("position")!=request.position: return false
		for target: Variant in request.targets:
			if not target is Dictionary or not _m4_target_payload_valid(target): return false
			for key: String in ["owner","generation","body_generation","geometry_revision","applied_physics_revision","pose_serial","material_revision"]:
				if not target.get(key) is int or target.get(key)!=request.target.get(key): return false
			for key: String in ["session","owner_epoch","shard_session","world_incarnation","transport_generation"]:
				if target.get(key)!=request.get(key): return false
			if target.get("publication_sequence")!=request.observation.get("publication_sequence"): return false
	if request.observation.size()>16: return false
	for key: Variant in request.observation:
		if not key is String or not request.observation[key] is int: return false
	for key: String in ["probability_ppm","seed","material_filter","captured_usec","admitted_usec"]:
		if request.has(key) and not request[key] is int: return false
	return int(request.get("probability_ppm",1000000))>=0 and int(request.get("probability_ppm",1000000))<=1000000 \
		and int(request.get("seed",0))>=0 and int(request.get("material_filter",-1))>=-1

func object_shard_queue_workbench_action(request: Dictionary) -> Dictionary:
	_mutex.lock()
	var reason: String = ""
	if not _running or not _m4_physics_ready or not _m4_held.is_empty() or not bool(_m4_capabilities.get("attached",false)):
		reason = "MainPhysicsNotBound"
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty():
		reason = "WorldReplacementPending"
	elif _m4_action_queue.size()+_m4_action_results.size() >= M4_OWNER_QUEUE_LIMIT:
		reason = "ActionCapacity"
	elif not _m4_action_payload_valid(request):
		reason = "InvalidMovingAction"
	elif request.get("operation") not in ["erase","ignite","inspect"]:
		reason = "TransactionalReabsorptionControlRequired"
	else:
		for key: String in ["native_instance_id","world_generation","session","owner_epoch","shard_session","world_incarnation","transport_generation"]:
			if request.get(key) != _m4_capabilities.get(key): reason = "WorldIdentityChanged"
	var action: int = int(request.get("action_id",0))
	var generation: int = int(request.get("port_generation",0))
	if reason.is_empty() and (action <= 0 or generation <= 0 or generation < _m4_last_port_generation \
		or (generation == _m4_last_port_generation and action <= _m4_last_action_id)):
		reason = "RepeatedOrRetiredAction"
	if reason.is_empty():
		_m4_action_queue.append(request.duplicate(true))
		_m4_last_action_id = action
		_m4_last_port_generation = generation
	var result: Dictionary = {"ok":reason.is_empty(),"outcome":"QueuedOnOrdinaryWorker" if reason.is_empty() else reason,
		"action_id":action,"port_generation":generation}
	_mutex.unlock()
	return result

func object_shard_take_workbench_results(maximum: int = 16) -> Array:
	if maximum < 1 or maximum > M4_OWNER_QUEUE_LIMIT: return []
	_mutex.lock()
	var count: int = mini(maximum,_m4_action_results.size())
	var result: Array = _m4_action_results.slice(0,count).duplicate(true)
	_m4_action_results = _m4_action_results.slice(count)
	_mutex.unlock()
	return result

func _m4_drain_actions() -> void:
	if not _m4_live or _m4_motion_lease != 0: return
	_mutex.lock()
	var pending: Array[Dictionary] = _m4_action_queue.duplicate(true)
	_m4_action_queue.clear()
	_mutex.unlock()
	for request: Dictionary in pending:
		var service_started_usec: int = Time.get_ticks_usec()
		var raw: Dictionary = {"ok":false,"outcome":"TargetChanged"}
		if request.get("world_generation") == _world_generation and _m4_held.is_empty():
			raw = _world.object_shard_workbench_action(request)
		var service_completed_usec: int = Time.get_ticks_usec()
		var accepted: bool = bool(raw.get("ok",false)) and bool(raw.get("accepted",false)) and bool(raw.get("same_world",false))
		var terminal: Dictionary = {"outcome":"Applied" if accepted else \
			("Capacity" if str(raw.get("outcome","")) == "Capacity" else "TargetChanged" if str(raw.get("outcome","")) in ["Stale","TargetChanged"] else "Refused")}
		for key: String in ["action_id","port_generation","native_instance_id","world_generation","session","owner_epoch","shard_session","world_incarnation","transport_generation"]:
			terminal[key] = request.get(key)
		terminal["transport_timing"] = {"captured_usec":request.get("captured_usec",0),
			"admitted_usec":request.get("admitted_usec",0),"worker_started_usec":service_started_usec,
			"worker_completed_usec":service_completed_usec}
		if bool(raw.get("partial",false)) or str(raw.get("outcome",""))=="Quarantined":
			# A failed native call can have crossed its write boundary. Preserve
			# the bounded receipt and enter an uncertain terminal transport state;
			# never classify that as a proven no-write refusal.
			terminal["outcome"] = "Uncertain"
			terminal["may_have_executed"] = true
			terminal["native_receipt"] = raw.duplicate(true)
		elif accepted:
			var receipt: Dictionary = raw.duplicate(true)
			# Native minted the mutation and exact source/result witnesses. Only
			# worker-owned transport domains are added here, after validation.
			for key: String in ["action_id","port_generation","world_generation","owner_epoch","transport_generation"]:
				receipt[key] = request.get(key)
			terminal["native_receipt"] = receipt
		else:
			terminal["refusal"] = raw
		_m4_publish_owner()
		if accepted and request.operation != "inspect": _m4_motion_barrier = true
		_mutex.lock()
		_m4_action_results.append(terminal)
		_mutex.unlock()

func object_shard_owner_frame(after_sequence: int = -1) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	_mutex.lock()
	if int(_m4_last_frame.get("publication_sequence",-1))<=after_sequence:
		_mutex.unlock()
		return {}
	var value: Dictionary = _m4_last_frame.duplicate(true)
	var elapsed: int = Time.get_ticks_usec()-started
	_m4_frame_copy_calls += 1
	_m4_frame_copy_usec += elapsed
	_m4_frame_copy_max_usec = maxi(_m4_frame_copy_max_usec,elapsed)
	_mutex.unlock()
	return value

func object_shard_owner_profile() -> Dictionary:
	_mutex.lock()
	var current_states: PackedFloat64Array = _workbench_sample.get("states",PackedFloat64Array())
	var due_states: PackedFloat64Array = _m4_interval_sample.get("states",PackedFloat64Array())
	var result := {"snapshot_calls":_m4_snapshot_calls,"snapshot_usec":_m4_snapshot_usec,
		"snapshot_max_usec":_m4_snapshot_max_usec,"frame_copy_calls":_m4_frame_copy_calls,
		"frame_copy_usec":_m4_frame_copy_usec,"frame_copy_max_usec":_m4_frame_copy_max_usec,
		"segment_service_turns":_m4_segment_service_turns,"segment_idle_polls":_m4_segment_idle_polls,
		"compact_motion_receipts":_m4_compact_motion_receipts,"full_motion_publications":_m4_full_motion_publications,
		"constraint_controls":_m4_constraint_controls,
		"constraint_rejection_serial":_m4_constraint_rejection.get("serial",0),
		"snapshot_scope":"native coordinator snapshot plus Godot dictionary and packed-array marshalling",
		"frame_copy_scope":"Main copied publication including mutex wait; excludes control receipt copy",
		"counter_scope":"cumulative ordinary worker lifetime",
		"motion_fence":{"lease":_m4_motion_lease,"tick_due":_m4_interval_tick_due,
			"current_sample":int(current_states[10]) if current_states.size()>10 else -1,
			"due_sample":int(due_states[10]) if due_states.size()>10 else -1,
			"prepared_sample":_workbench_prepared_sample,"completed_sample":_workbench_completed_sample,
			"reused_prepared_samples":_m4_reused_prepared_samples,"owner_busy":_m4_owner_busy,
			"ordinary_refusal":_workbench_refusal},
		"actor_work":{"pending_usables":_pending_physical_usables.size(),
			"pending_effects":_pending_physical_effects.size(),
			"due_usables":_m4_interval_usables.size(),"due_effects":_m4_interval_effects.size()}}
	_mutex.unlock()
	return result

func _m4_inventory_error_locked(source: Dictionary, consuming: bool = false) -> String:
	# Exactly the eleven integer identity fields below, never caller payloads.
	if source.size()!=11: return "InvalidInventorySource"
	if not _running or _simulation_failed or not _m4_capabilities.get("attached",false): return "InventoryOwnerUnavailable"
	if not _paused: return "PauseOwnerBeforeInventoryInspection"
	if not consuming and _m4_owner_busy: return "OwnerBusy"
	if _m4_motion_lease!=0 or _m4_interval_tick_due or not _m4_physics_ready: return "InventoryMotionPending"
	if not _m4_held.is_empty() or _m4_last_frame.get("quarantined",true): return "InventoryOwnerHeld"
	if _m4_last_frame.get("paused",true) or _m4_last_frame.get("promotion",{}).get("present",false) \
		or _m4_last_frame.get("reabsorption",{}).get("present",false): return "InventoryOwnershipPending"
	for shard: Dictionary in _m4_last_frame.get("shards",[]):
		if shard.get("geometry_pending",false): return "InventoryGeometryPending"
	if not _m4_control_queue.is_empty() or not _m4_control_results.is_empty() \
		or not _m4_action_queue.is_empty() or not _m4_action_results.is_empty() \
		or _legacy_edits_pending_locked() or _paint_holds_slot_locked() or _art_holds_slot_locked() \
		or _material_capture_holds_slot_locked(): return "InventoryEditsPending"
	if _world_change_inflight or _reset_requested or not _lab_request.is_empty() \
		or not _prepared_physical_publication.is_empty(): return "InventoryWorldReplacementPending"
	for key: String in ["world_generation","session","world_incarnation","publication_sequence","tick","world_revision","next_transaction"]:
		if typeof(source.get(key))!=TYPE_INT or source[key]!=_m4_last_frame.get(key): return "InventorySourceChanged"
	for key: String in ["native_instance_id","transport_generation","owner_epoch","shard_session"]:
		if typeof(source.get(key))!=TYPE_INT or source[key]!=_m4_capabilities.get(key): return "InventoryOwnerChanged"
	return ""

func object_shard_request_inventory_inspection(source: Dictionary) -> Dictionary:
	_mutex.lock()
	var error: String = _m4_inventory_error_locked(source)
	if error.is_empty() and (not _m4_inventory_request.is_empty() or not _m4_inventory_result.is_empty() or _m4_inventory_inflight):
		error = "InventoryInspectionSlotOccupied"
	if error.is_empty():
		_m4_inventory_serial += 1
		_m4_inventory_request = {"token":_m4_inventory_serial,"source":source.duplicate(true),
			"deadline":Time.get_ticks_usec()+M4_INVENTORY_INSPECTION_USEC}
	var result: Dictionary = {"ok":error.is_empty(),"outcome":"InventoryInspectionQueued" if error.is_empty() else error,
		"token":_m4_inventory_serial if error.is_empty() else 0}
	_mutex.unlock()
	return result

func object_shard_take_inventory_inspection(token: int) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = {}
	if token<=0:
		result = {"ok":false,"outcome":"InvalidInventoryInspectionToken","token":token}
	elif not _m4_inventory_result.is_empty() and int(_m4_inventory_result.get("token",0))==token:
		result = _m4_inventory_result.duplicate(true)
		_m4_inventory_result.clear()
	elif int(_m4_inventory_request.get("token",0))!=token:
		result = {"ok":false,"outcome":"InventoryInspectionRetired","token":token}
	_mutex.unlock()
	return result

func _m4_native_inventory_identity() -> Dictionary:
	var status: Dictionary = _world.object_shard_status()
	return {"native_instance_id":_world.get_instance_id(),"session":status.get("session",-1),
		"world_incarnation":status.get("world_incarnation",-1),"tick":int(_world.get_tick_index()),
		"world_revision":int(_world.revision)}

func _m4_consume_inventory_inspection() -> void:
	# Exclusive worker only, after ordinary writes/publication in this turn.
	# No full-grid rasterization occurs unless this bounded read was requested.
	_mutex.lock()
	if _m4_inventory_request.is_empty() or _m4_inventory_inflight:
		_mutex.unlock()
		return
	var request: Dictionary = _m4_inventory_request.duplicate(true)
	_m4_inventory_inflight = true
	var error: String = _m4_inventory_error_locked(request.source,true)
	if Time.get_ticks_usec()>int(request.deadline): error = "InventoryInspectionDeadline"
	_mutex.unlock()
	var result: Dictionary = {"schema":"objectshard-m4-inventory-inspection-v1","token":request.token,
		"ok":false,"source":request.source,"extent":_workbench_extent,
		"bounded_maximum_parcels":M4_INVENTORY_MAX_PARCELS,
		"scope":"one paused exclusive-owner raw-grid and parcel inspection; no tick, edit, or per-frame raster"}
	if error.is_empty():
		var before: Dictionary = _m4_native_inventory_identity()
		for key: String in before:
			if before[key]!=request.source.get(key): error = "InventoryNativeSourceChanged"
		if error.is_empty():
			var captured: Dictionary = _world.object_shard_snapshot(true)
			var census: Dictionary = _world.inspect_material_census(M4_INVENTORY_MAX_RESIDENT_CELLS)
			var water: Dictionary = _world.water_experiment_observation(Vector2i.ZERO,_workbench_extent)
			var parcels: PackedFloat64Array = _world.inspect_ballistic_parcels(M4_INVENTORY_MAX_PARCELS)
			var spray: Dictionary = _world.get_water_spray()
			var after: Dictionary = _m4_native_inventory_identity()
			result["native_before"] = before
			result["native_after"] = after
			if before!=after: error = "InventoryNativeSourceChanged"
			elif not captured.get("ok",false) or not spray.get("healthy",false) or _world.has_failed(): error = "InventoryNativeReadRefused"
			elif census.get("ok") != true or census.get("schema") != "resident-material-census-v1" \
				or int(census.get("tick",-1)) != int(request.source.tick): error = "InventoryResidentCensusIncomplete"
			elif int(captured.get("tick",-1))!=int(request.source.tick) or int(water.get("tick",-1))!=int(request.source.tick): error = "InventoryNativeTickChanged"
			elif int(captured.get("session",-1))!=int(request.source.session) \
				or int(captured.get("world_incarnation",-1))!=int(request.source.world_incarnation): error = "InventoryNativeOwnerChanged"
			elif int(captured.get("width",0))!=_workbench_extent.x or int(captured.get("height",0))!=_workbench_extent.y \
				or captured.get("world_materials",PackedByteArray()).size()!=_workbench_extent.x*_workbench_extent.y: error = "InventoryGridIncomplete"
			elif parcels.size()%5!=0 or parcels.size()/5!=int(spray.get("live",-1)): error = "InventoryParcelsIncomplete"
			if error.is_empty():
				captured.erase("world_rgba") # Raw material bytes are the independent witness; do not transfer redundant display pixels.
				result["raw_snapshot"] = captured
				result["resident_material_census"] = census
				result["water_observation"] = water
				result["ballistic_parcels"] = parcels
				result["water_spray"] = spray
	_mutex.lock()
	var final_error: String = _m4_inventory_error_locked(request.source,true)
	if not final_error.is_empty(): error = final_error
	if Time.get_ticks_usec()>int(request.deadline): error = "InventoryInspectionDeadline"
	result["ok"] = error.is_empty()
	result["outcome"] = "InventoryInspected" if error.is_empty() else error
	if not error.is_empty():
		for key: String in ["raw_snapshot","resident_material_census","water_observation","ballistic_parcels","water_spray"]: result.erase(key)
	_m4_inventory_result = result
	_m4_inventory_request.clear()
	_m4_inventory_inflight = false
	_mutex.unlock()

func object_shard_acquire_motion(expected: Dictionary) -> Dictionary:
	# This is transport admission only. The exclusive native owner publishes
	# immutable proof before becoming idle; Main never calls or borrows World.
	_mutex.lock()
	var reason: String = ""
	if not _running or _m4_owner_busy: reason = "OwnerBusy"
	elif _m4_motion_lease != 0 or not _m4_physics_ready or not _m4_held.is_empty(): reason = "MotionAlreadyHeld"
	elif _m4_interval_tick_due: reason = "CompletedMotionAwaitingNativeTick"
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty(): reason = "WorldReplacementPending"
	elif not _m4_control_queue.is_empty() or not _m4_action_queue.is_empty(): reason = "OwnerCommandPending"
	elif not _m4_inventory_request.is_empty() or _m4_inventory_inflight: reason = "InventoryInspectionPending"
	else:
		for key: String in ["world_generation","session","world_incarnation","publication_sequence","tick","next_transaction"]:
			if expected.get(key) != _m4_last_frame.get(key): reason = "InstalledFrameChanged"
		if _m4_last_frame.get("paused",true) or _m4_last_frame.get("quarantined",true) \
			or _m4_last_frame.get("promotion",{}).get("present",false) \
			or _m4_last_frame.get("reabsorption",{}).get("present",false): reason = "NativeBarrierPending"
		for shard: Dictionary in _m4_last_frame.get("shards",[]):
			if shard.get("geometry_pending",false): reason = "NativeGeometryPending"
	if reason.is_empty():
		_m4_motion_lease_serial += 1
		_m4_motion_lease = _m4_motion_lease_serial
	var result := {"ok":reason.is_empty(),"outcome":"MotionReserved" if reason.is_empty() else reason,
		"lease":_m4_motion_lease if reason.is_empty() else 0}
	_mutex.unlock()
	return result

func object_shard_submit_owner_control(command: String, values: Dictionary) -> Dictionary:
	if command not in ["prepare","acknowledge","accept_motion","constrain_motion","retire","complete_motion","prepare_reabsorb"]:
		return {"ok":false,"outcome":"UnsupportedM4Control"}
	_mutex.lock()
	var valid: bool = bool(_m4_capabilities.get("native_attached",false)) and _m4_held.is_empty() and _m4_control_queue.size() < M4_OWNER_QUEUE_LIMIT and _m4_control_results.size() < M4_OWNER_QUEUE_LIMIT and values.get("world_generation") == _m4_capabilities.get("world_generation") and values.get("shard_session") == _m4_capabilities.get("shard_session") and values.get("world_incarnation") == _m4_capabilities.get("world_incarnation")
	if valid and _m4_motion_lease > 0:
		valid = command in ["accept_motion","constrain_motion","complete_motion"] and int(values.get("motion_lease",0))==_m4_motion_lease
	if valid and not _m4_constraint_rejection.is_empty():
		valid = command == "constrain_motion"
	if valid and command == "constrain_motion":
		valid = _m4_constraint_request_valid(values)
	var completion_sample: Dictionary = {}
	var completion_usables: Array = []
	var completion_effects: Array = []
	if valid and command == "complete_motion" and _m4_motion_lease > 0:
		# Main publishes its real final actor/equipment sample before completing
		# a material interval. Bind that exact copied packet under the same
		# mutex; the worker may already have captured an older turn's sample.
		var states: PackedFloat64Array = _workbench_sample.get("states",PackedFloat64Array())
		var serial: int = int(states[10]) if states.size()>10 else -1
		valid = not _m4_interval_tick_due and values.get("workbench_sample_serial") == serial \
			and not _workbench_sample.is_empty() \
			and (serial>=0 or _workbench_sample.get("bodies",[]).is_empty())
		if valid:
			completion_sample = _workbench_sample.duplicate(true)
			# This private envelope owns the cutoff, without adding fields to
			# the existing strict equipment/effect request schemas. Later Main
			# observations cannot contribute work to this completed interval.
			completion_usables = _pending_physical_usables.duplicate(true)
			completion_effects = _pending_physical_effects.duplicate(true)
	if valid and command == "prepare_reabsorb":
		var request: Dictionary = values.get("request",{})
		valid = _m4_motion_lease == 0 and _m4_action_payload_valid(request) and request.get("operation")=="reabsorb"
		for key: String in ["native_instance_id","world_generation","session","owner_epoch","shard_session","world_incarnation","transport_generation"]:
			if request.get(key) != _m4_capabilities.get(key): valid = false
	if valid:
		_m4_serial += 1
		_m4_control_queue.append({"serial":_m4_serial,"command":command,"values":values.duplicate(true),
			"world_generation":_m4_capabilities.world_generation,"shard_session":_m4_capabilities.shard_session,
			"completion_sample":completion_sample,"completion_usables":completion_usables,
			"completion_effects":completion_effects,"admitted_usec":Time.get_ticks_usec()})
	var ticket: Dictionary = {"ok":valid,"outcome":"M4ControlQueued" if valid else "M4OwnerOrCapacityRefused",
		"serial":_m4_serial if valid else 0}
	if not valid:
		var state: PackedFloat64Array = _workbench_sample.get("states",PackedFloat64Array())
		ticket["command"] = command
		ticket["requested_lease"] = values.get("motion_lease",-1)
		ticket["owner_lease"] = _m4_motion_lease
		ticket["requested_sample"] = values.get("workbench_sample_serial",-1)
		ticket["installed_sample"] = int(state[10]) if state.size()>10 else -1
		ticket["tick_due"] = _m4_interval_tick_due
		ticket["owner_hold"] = _m4_held
		ticket["queued_or_unread"] = [_m4_control_queue.size(),_m4_control_results.size()]
	_mutex.unlock()
	return ticket

func object_shard_take_owner_results(maximum: int = 8) -> Array:
	if maximum < 1 or maximum > M4_OWNER_QUEUE_LIMIT:
		return []
	_mutex.lock()
	var n: int = mini(maximum,_m4_control_results.size())
	# Each queued frame and result is already a private deep copy. Transfer
	# the removed rows while the mutex still excludes the producer.
	var value: Array = _m4_control_results.slice(0,n)
	_m4_control_results = _m4_control_results.slice(n)
	_mutex.unlock()
	return value

func _m4_retire_owner(reason: String) -> void:
	# Worker-only. C++ also retires BEFORE any authoritative World swap.
	if _m4_live and _world.has_method(&"object_shard_retire"):
		var retired: bool = _world.object_shard_retire()
		if not retired and reason == "ExplicitM4Retirement":
			_mutex.lock()
			_m4_held = "LiveInventoryRetirementRefused"
			_mutex.unlock()
			return
	_m4_live = false
	_m4_world_generation = -1
	_mutex.lock()
	_m4_attach_requested = false
	_m4_capabilities = {"attached":false,"outcome":reason}
	_m4_last_frame.clear()
	_m4_control_queue.clear()
	_m4_control_results.clear()
	_m4_action_queue.clear()
	_m4_action_results.clear()
	_m4_inventory_request.clear()
	_m4_inventory_result.clear()
	_m4_inventory_inflight = false
	_m4_frame_identity.clear()
	_m4_last_action_id = 0
	_m4_last_port_generation = 0
	_m4_held = ""
	_m4_physics_ready = false
	_m4_motion_barrier = false
	_m4_motion_lease = 0
	_m4_constraint_rejection.clear()
	_m4_constrained_bodies.clear()
	_m4_interval_tick_due = false
	_m4_interval_step_serial = 0
	_m4_interval_sample.clear()
	_m4_interval_usables.clear()
	_m4_interval_effects.clear()
	_m4_emissions_inflight = 0
	_m4_cells_inflight = 0
	_m4_transport_generation += 1
	_m4_epoch += 1
	_mutex.unlock()

func _m4_attach_on_owner() -> void:
	_mutex.lock()
	var requested: bool = _m4_attach_requested
	_mutex.unlock()
	if not requested or _m4_live or _workbench_extent == Vector2i.ZERO or _simulation_failed or not _workbench_refusal.is_empty():
		return
	if not _world.has_method(&"object_shard_attach") or _world.get_tick_index() < 1:
		return
	var dimensions: Vector2i = _workbench_extent
	if dimensions.x < 64 or dimensions.y < 64 or dimensions.x > 1024 or dimensions.y > 1024:
		_mutex.lock()
		_m4_held = "M4BoundedCanvasRequired"
		_m4_attach_requested = false
		_mutex.unlock()
		return
	var receipt: Dictionary = _world.object_shard_attach(Rect2i(Vector2i.ZERO, dimensions))
	var proof: Dictionary = _world.object_shard_status()
	if not receipt.get("ok",false) or not proof.get("attached",false) or int(proof.get("native_instance_id",-1)) != _world.get_instance_id():
		_mutex.lock()
		_m4_held = "M4NativeAttachmentRefused"
		_m4_attach_requested = false
		_mutex.unlock()
		return
	_m4_live = true
	_m4_motion_barrier = true
	_m4_world_generation = _world_generation
	_mutex.lock()
	_m4_epoch += 1
	_m4_capabilities = {"host":"ordinary-workbench","owner":"simulation-worker","mode":"same-world",
		"attached":false,"native_attached":true,"worker_exclusive":true,
		"worker_instance_id":get_instance_id(),"native_instance_id":_world.get_instance_id(),
		"world_generation":_world_generation,"session":int(proof.session),
		"owner_epoch":_m4_epoch,"shard_session":int(proof.shard_session),
		"world_incarnation":int(proof.world_incarnation),
		"transport_generation":_m4_transport_generation,
		"operations":["erase","ignite","inspect"],"outcome":"NativeBoundPhysicsHeld"}
	for key: String in ["max_bodies","max_body_area","max_total_area","physical_fragmentation","settled_reabsorption",
		"relocation_radius","relocation_probe_budget"]:
		if proof.has(key): _m4_capabilities[key] = proof[key]
	_m4_attach_requested = false
	_mutex.unlock()
	_m4_publish_owner()

func _m4_publish_owner() -> void:
	if not _m4_live: return
	var snapshot_started: int = Time.get_ticks_usec()
	var frame: Dictionary = _world.object_shard_snapshot(false)
	var snapshot_elapsed: int = Time.get_ticks_usec()-snapshot_started
	if not frame.get("ok",false):
		_mutex.lock()
		_m4_held = "NativeSnapshotRefused"
		_mutex.unlock()
		return
	var identity: Array = [int(_world.revision),frame.get("tick",0),frame.get("next_transaction",0),
		frame.get("paused",true),frame.get("promotion",{}).duplicate(true),frame.get("reabsorption",{}).duplicate(true)]
	for shard: Dictionary in frame.get("shards",[]):
		identity.append([shard.id,shard.generation,shard.body_generation,shard.material_revision,
			shard.geometry_revision,shard.applied_physics_revision,shard.pose_serial,
			shard.get("lifecycle",""),shard.get("owns_inventory",false)])
	if identity != _m4_frame_identity:
		_m4_publication_sequence += 1
		_m4_frame_identity = identity
	frame["publication_sequence"] = _m4_publication_sequence
	frame["m4_world_generation"] = _world_generation
	frame["world_generation"] = _world_generation
	frame["world_revision"] = int(_world.revision)
	_mutex.lock()
	_m4_snapshot_calls += 1
	_m4_snapshot_usec += snapshot_elapsed
	_m4_snapshot_max_usec = maxi(_m4_snapshot_max_usec,snapshot_elapsed)
	_m4_last_frame = frame
	_mutex.unlock()

func _m4_constraint_request_valid(values: Dictionary) -> bool:
	# Called while the mutex is held, or exclusively by the native owner after
	# it has taken the queued command. The captured rejection is authoritative.
	if _m4_motion_lease <= 0 or _m4_constraint_rejection.is_empty() \
		or values.get("rejected_control_serial") != _m4_constraint_rejection.get("serial") \
		or values.get("motion_lease") != _m4_motion_lease \
		or values.get("final_segment") != _m4_constraint_rejection.get("final_segment") \
		or not values.get("workbench_sample", {}) is Dictionary \
		or not values.get("workbench_sample", {}).is_empty():
		return false
	var receipt: Dictionary = _m4_constraint_rejection.get("result", {})
	if not M4MotionRecovery.reversible_displacement(receipt): return false
	var proof: Dictionary = receipt.motion_diagnostic
	var policy: String = str(values.get("constraint_policy","previous_native_pose"))
	var owner_ids: Variant = values.get("constraint_owner_ids",[])
	var members: Array[int] = M4MotionRecovery.constraint_owner_ids(proof,policy,owner_ids)
	if members.is_empty() or _m4_constrained_bodies.size()+members.size()>M4MotionRecovery.MAX_CONSTRAINTS_PER_SEGMENT: return false
	for id: int in members:
		if _m4_constrained_bodies.has(id): return false
	var previous_members: Array = _m4_constrained_bodies.keys()
	previous_members.sort()
	if proof.get("contact_history_constrained_owners",[])!=previous_members: return false
	return values.get("poses") is Array and M4MotionRecovery.constrained_poses(
		_m4_constraint_rejection.get("poses", []), values.poses, proof,policy,owner_ids,_m4_last_frame)

func _m4_drain_controls(segment_only: bool = false) -> void:
	if not _m4_live:
		return
	if _m4_world_generation != _world_generation:
		_m4_retire_owner("WorldGenerationChanged")
		return
	_mutex.lock()
	var pending: Array[Dictionary] = []
	if segment_only:
		# Transfer just the ordered segment prefix. Completion remains on the
		# full ordinary worker path that consumes its pinned actor work/tick.
		while not _m4_control_queue.is_empty() and _m4_control_queue[0].command in ["accept_motion","constrain_motion"]:
			pending.append(_m4_control_queue.pop_front())
	else:
		pending = _m4_control_queue.duplicate(true)
		_m4_control_queue.clear()
	var current_workbench_session: int = int(_workbench_sample.get("session",-1))
	var current_workbench_epoch: int = int(_workbench_sample.get("epoch",-1))
	_mutex.unlock()
	for row: Dictionary in pending:
		var execution_started_usec: int = Time.get_ticks_usec()
		var command: String = str(row.command)
		var values: Dictionary = row.values
		var result: Dictionary = {"ok":false,"outcome":"M4ControlRefused"}
		if _m4_motion_lease > 0 and (command not in ["accept_motion","constrain_motion","complete_motion"] \
			or int(values.get("motion_lease",0))!=_m4_motion_lease):
			result = {"ok":false,"outcome":"MotionLeaseOwnsNativeFrame"}
		elif not _m4_constraint_rejection.is_empty() and command != "constrain_motion":
			result = {"ok":false,"outcome":"UnresolvedPhysicalConstraint"}
		elif command == "prepare":
			result = _world.object_shard_prepare_next()
		elif command == "prepare_reabsorb":
			if _m4_motion_lease == 0:
				result = _world.object_shard_workbench_action(values.get("request",{}))
				if result.get("ok",false): _m4_motion_barrier = true
		elif command == "acknowledge":
			result = _world.object_shard_acknowledge(values.get("receipt",{}))
		elif command == "accept_motion":
			if _m4_motion_lease > 0 and int(values.get("motion_lease",0)) == _m4_motion_lease:
				_mutex.lock()
				_m4_constrained_bodies.clear()
				_mutex.unlock()
				var sample: Dictionary = values.get("workbench_sample",{})
				if sample.is_empty() and _workbench_sample.get("bodies",[]).is_empty():
					sample = _workbench_sample
				if sample.get("session") == _workbench_sample.get("session") and sample.get("epoch") == _workbench_sample.get("epoch") \
					and sample.has("states") and sample.has("geometry") and sample.has("bodies") \
					and _world.has_method(&"object_shard_accept_workbench_motion"):
					result = _world.object_shard_accept_workbench_motion(values.get("poses",[]),
						sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch)
		elif command == "constrain_motion":
			_mutex.lock()
			var constraint_valid: bool = _m4_constraint_request_valid(values)
			var responsible: int = 0
			var constraint_members: Array[int] = []
			if constraint_valid:
				responsible = int(_m4_constraint_rejection.result.motion_diagnostic.before.id)
				constraint_members = M4MotionRecovery.constraint_owner_ids(
					_m4_constraint_rejection.result.motion_diagnostic,
					str(values.get("constraint_policy","previous_native_pose")),values.get("constraint_owner_ids",[]))
				for id: int in constraint_members: _m4_constrained_bodies[id] = true
				_m4_constraint_controls += 1
			_mutex.unlock()
			if constraint_valid and _world.has_method(&"object_shard_constrain_motion"):
				# The failed segment already installed its actual immutable actor
				# occupancy. Keep that state and every previous effect exactly once.
				# The dedicated native continuation also preserves the original
				# actual contact excursion and samples the real correction once.
				result = _world.object_shard_constrain_motion(values.poses,
					str(values.get("constraint_policy","previous_native_pose")),values.get("constraint_owner_ids",[]))
				result["workbench_sample_preserved"] = true
				result["resolved_control_serial"] = values.rejected_control_serial
				result["constraint_body_id"] = responsible
				result["constraint_owner_ids"] = constraint_members
		elif command == "retire":
			_m4_retire_owner("ExplicitM4Retirement")
			result = {"ok":not _m4_live,"outcome":"M4OwnerRetired" if not _m4_live else "LiveInventoryRetirementRefused"}
		elif command == "complete_motion":
			# Do not unfreeze a promotion or geometry installation solely on
			# Main's assertion. The native snapshot must prove no barrier.
			var proof: Dictionary = _world.object_shard_status()
			if proof.get("attached",false) and not proof.get("paused",true) and not proof.get("quarantined",true) \
				and int(values.get("main_space_id",0)) > 0 and int(values.get("motion_lease",0)) == _m4_motion_lease \
				and (_m4_motion_lease==0 or (not row.completion_sample.is_empty() \
					and row.completion_sample.get("session")==current_workbench_session \
					and row.completion_sample.get("epoch")==current_workbench_epoch)):
				# Geometry/attachment acknowledgement is not physical time. An
				# actorless canvas has no GCR sample serial to provide this fence.
				# Only finishing a real leased interval releases one owner tick.
				var completed_interval: bool = _m4_motion_lease > 0
				var prepared: bool = true
				var tick_before: int = int(_world.get_tick_index())
				var final_serial: int = -1
				if completed_interval:
					# This is the one ordinary final coupling preparation. Perform
					# it under the still-live interval lease, after every real
					# segment ACK. Native requires a newer serial than its last
					# segment, so a repeated or older packet refuses safely.
					_mutex.lock()
					_m4_interval_sample = row.completion_sample
					_m4_interval_usables = row.completion_usables
					_m4_interval_effects = row.completion_effects
					_mutex.unlock()
					var sample: Dictionary = row.completion_sample
					final_serial = int(sample.states[10]) if not sample.states.is_empty() else -1
					prepared = _workbench_sample_inside(sample.states,_workbench_extent) \
						and _world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,
							sample.session,sample.epoch,true)
					if prepared:
						_workbench_prepared_sample = final_serial
						_workbench_consumed_sample = sample
				if prepared:
					_mutex.lock()
					_m4_motion_lease = 0
					if completed_interval:
						_m4_motion_barrier = false
						_m4_interval_tick_due = true
						_m4_interval_step_serial = int(values.get("workbench_step_serial",0))
					_m4_physics_ready = true
					_m4_capabilities.attached = true
					_m4_capabilities.outcome = "AttachedToOrdinaryMainPhysics"
					_mutex.unlock()
				result = {"ok":prepared,"outcome":"NativeBarrierReleased" if prepared else "FinalWorkbenchPreparationRefused",
					"completed_interval":completed_interval,"workbench_sample_serial":final_serial,
					"native_tick_before_prepare":tick_before,"native_tick_after_prepare":int(_world.get_tick_index()),
					"captured_equipment_request_ids":row.completion_usables.map(func(request: Dictionary) -> String: return str(request.request_id)),
					"captured_effect_count":row.completion_effects.size()}
		var execution_finished_usec: int = Time.get_ticks_usec()
		var compact_motion: bool = _m4_compact_motion_eligible(command,values,result)
		if _m4_live and not compact_motion:
			_m4_publish_owner()
		_mutex.lock()
		if command in ["accept_motion","constrain_motion"]:
			if M4MotionRecovery.reversible_displacement(result):
				_m4_constraint_rejection = {"serial":row.serial,"result":result.duplicate(true),
					"poses":values.get("poses",[]).duplicate(true),"final_segment":values.get("final_segment")}
			elif result.get("ok", false):
				_m4_constraint_rejection.clear()
			if compact_motion: _m4_compact_motion_receipts += 1
			else: _m4_full_motion_publications += 1
		if _m4_control_results.size() == M4_OWNER_QUEUE_LIMIT:
			_m4_held = "UnconsumedNativeControlResults"
		else:
			_m4_control_results.append({"serial":row.serial,"command":command,"result":result.duplicate(true),
				"frame":{} if compact_motion else _m4_last_frame.duplicate(true),
				"compact_motion":compact_motion,"world_generation":row.world_generation,
				"shard_session":row.shard_session,"timing":{"admitted_usec":row.admitted_usec,
					"execution_started_usec":execution_started_usec,"execution_finished_usec":execution_finished_usec,
					"receipt_ready_usec":Time.get_ticks_usec()}})
		_mutex.unlock()

static func _m4_compact_motion_eligible(command: String, values: Dictionary, result: Dictionary) -> bool:
	# Final segments, failed/unapplied receipts, legacy packets and incomplete
	# native readbacks always retain their full presentation/diagnostic frame.
	return command in ["accept_motion","constrain_motion"] and values.get("final_segment") is bool \
		and values.final_segment == false and result.get("ok") == true and result.get("applied") == true \
		and result.get("pose_echo_contract") == "bounded-owner-readback-v1" \
		and result.get("pose_echo_complete") == true and result.get("applied_pose_echoes") is Array

func _m4_service_leased_segments() -> bool:
	# The active physical lease already forbids cellular ticks, edits and
	# geometry changes. Service only its exact pose acknowledgements while
	# that fence holds, without rebuilding an ordinary render/actor snapshot
	# for each intermediate segment. Final completion, Pause acknowledgement,
	# replacement and failure still enter the unchanged full owner turn.
	if not _m4_live: return false
	_mutex.lock()
	var eligible: bool = _running and not _simulation_failed and _m4_held.is_empty() \
		and _m4_motion_lease > 0 and not _m4_interval_tick_due \
		and not _world_change_inflight and not _reset_requested and _lab_request.is_empty() \
		and not _persistent_lease and _pending_physical_liquid.is_empty()
	var has_segments: bool = eligible and not _m4_control_queue.is_empty() \
		and _m4_control_queue[0].command in ["accept_motion","constrain_motion"]
	if eligible and not _m4_control_queue.is_empty() and not has_segments: eligible = false
	if eligible and has_segments: _m4_owner_busy = true
	if eligible and not has_segments: _m4_segment_idle_polls += 1
	_mutex.unlock()
	if not eligible: return false
	if not has_segments:
		OS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
		return true
	_m4_drain_controls(true)
	_mutex.lock()
	_m4_segment_service_turns += 1
	_m4_owner_busy = false
	_mutex.unlock()
	return true

func _m4_take_interval_actor_work() -> Dictionary:
	# Exclusive worker, only after successful final preparation. Remove exactly
	# the pinned set; a newer publication's queued work stays for its own lease.
	# Actual Pause/cancellation still wins in the existing inflight/generation
	# checks immediately before native application, even after this extraction.
	_mutex.lock()
	var result := {"usables":_m4_interval_usables,"effects":_m4_interval_effects}
	for request: Dictionary in _m4_interval_usables:
		_pending_physical_usables.erase(request)
	for packet: Dictionary in _m4_interval_effects:
		_pending_physical_effects.erase(packet)
	_m4_interval_usables = []
	_m4_interval_effects = []
	_mutex.unlock()
	return result

func start_worker(spawn_position: Vector2) -> Error:
	if _thread.is_started():
		return OK
	if _world.has_method(&"get_worker_threads"):
		_scheduler_thread_capacity_hint = int(_world.get_worker_threads())
		_backend_name = str(_world.get_backend_name())
	else:
		_scheduler_thread_capacity_hint = 1
		_backend_name = "gdscript-serial-fallback"
	_character.configure_profile(_player_environment_profile)
	_activate_sampled_character(spawn_position, true)
	_publish_snapshot(0.0, false, _render_snapshot_interval_usec, true)
	_mutex.lock()
	_running = true
	_mutex.unlock()
	var start_error: Error = _thread.start(Callable(self, "_worker_loop"))
	if start_error != OK:
		_mutex.lock()
		_running = false
		_mutex.unlock()
	return start_error


func stop_worker() -> void:
	_mutex.lock()
	_running = false
	_published_physics_snapshot = null
	_material_audition.refuse_pending("The native owner stopped before activation.","stopped")
	_lab_request_revision += 1
	_paint_epoch += 1
	_invalidate_art_locked("Simulation worker stopped")
	_persistent_stop_locked()
	_resident_prefetch_cancelled = true
	_mutex.unlock()
	if not _thread.is_started():
		_persistent_retire_candidate()
		_retire_prepared_physical_liquid()
		_persistent_finish_stopped_prefetch()
		return
	_thread.wait_to_finish()
	_mutex.lock()
	_published_physics_snapshot = null
	_mutex.unlock()

	# A preparation owns no active World. Join before releasing its private
	# candidate so normal exit never destroys a World another thread is using.
	if _resident_prefetch_thread != null:
		_resident_prefetch_thread.wait_to_finish()
		_resident_prefetch_thread = null
	_persistent_finish_stopped_prefetch()
	_actor_session.set_suspended(true)


func _persistent_finish_stopped_prefetch() -> void:
	# A terminal cancellation is published only after all owners have joined.
	_mutex.lock()
	_resident_prefetch_request = {}
	_resident_prefetch_committing = false
	if _resident_prefetch_sequence>0 and _resident_prefetch_result.is_empty():
		_resident_prefetch_result = {"ok":true,"status":"cancelled","token":_resident_prefetch_sequence,
			"reason":"Simulation worker stopped","result":{}}
	_mutex.unlock()


func submit_actor_action(
	actor_id: int, epoch: int, sequence: int, observed_tick: int,
	movement: Vector2, primary: bool, secondary: bool,
	lease_ticks: int = ActorSession.DEFAULT_LEASE_TICKS,
	producer: StringName = &"policy"
) -> bool:
	# Thread-safe value admission only. World and motors stay worker-exclusive.
	_mutex.lock()
	var session: CyberActorPrototypeSession = _actor_session
	_mutex.unlock()
	return session.submit_action(actor_id, epoch, sequence, observed_tick,
		movement, primary, secondary, lease_ticks, producer)


func cancel_actor_input(actor_id: int, epoch: int, producer: StringName) -> bool:
	_mutex.lock()
	var session: CyberActorPrototypeSession = _actor_session
	_mutex.unlock()
	return session.cancel_input(actor_id, epoch, producer)


func submit_actor_usable_action(
	actor_id: int, epoch: int, sequence: int, observed_tick: int,
	usable_index: int, aim: Vector2, power: float, trigger: bool, alternate: bool,
	lease_ticks: int = UsableSession.DEFAULT_LEASE_TICKS, producer: StringName = &"policy"
) -> bool:
	# Equipment is an independent copied-input domain. Policies never receive a
	# World reference or permission to submit cell-edit footprints directly.
	_mutex.lock()
	var session: CyberUsableSession = _usable_session
	_mutex.unlock()
	return session.submit_action(actor_id, epoch, sequence, observed_tick,
		usable_index, aim, power, trigger, alternate, lease_ticks, producer)


func cancel_actor_usable_input(actor_id: int, epoch: int, producer: StringName) -> bool:
	_mutex.lock()
	var session: CyberUsableSession = _usable_session
	_mutex.unlock()
	return session.cancel_input(actor_id, epoch, producer)


func submit_actor_rig_action(
	actor_id: int, epoch: int, sequence: int, observed_tick: int,
	movement: Vector2, aim: Vector2, effort: float, trim: float, reel: float,
	primary: bool, secondary: bool, auxiliary: bool,
	lease_ticks: int = ActorSession.DEFAULT_LEASE_TICKS,
	producer: StringName = &"policy"
) -> bool:
	# ACT-002: the extended envelope admits values, never caller-supplied World
	# commands, effect footprints or mutable motor references.
	_mutex.lock()
	var session: CyberActorPrototypeSession = _actor_session
	_mutex.unlock()
	return session.submit_rig_action(actor_id, epoch, sequence, observed_tick,
		movement, aim, effort, trim, reel, primary, secondary, auxiliary, lease_ticks, producer)


func submit_actor_actuator_action(
	actor_id: int, epoch: int, sequence: int, observed_tick: int,
	actuators: Vector4, lease_ticks: int = ActorSession.DEFAULT_LEASE_TICKS,
	producer: StringName = &"policy"
) -> bool:
	# The configuration-fixed direct lane admits copied actuator values only.
	_mutex.lock()
	var session: CyberActorPrototypeSession = _actor_session
	_mutex.unlock()
	return session.submit_actuator_action(actor_id, epoch, sequence,
		observed_tick, actuators, lease_ticks, producer)


func queue_actor_prototype_reset(definitions: Array, spawn_position: Vector2, sampled_enabled: bool = true) -> int:
	# A positive receipt acknowledges admission; the owner publishes disposition.
	if not ActorSession.valid_definitions(definitions) or not spawn_position.is_finite() or (not sampled_enabled and not definitions.is_empty()):
		return 0
	_mutex.lock()
	# The experimental sandbox cannot rewrite a registered apparatus identity.
	if (
		_persistent_lease or not _lab_request.is_empty()
		or (_published_snapshot != null and _published_snapshot.lab_context.get("active", false))
	):
		_mutex.unlock()
		return 0
	_lab_request_revision += 1
	_material_audition.refuse_pending("Actor reset retired the pending material configuration.","scene_command")
	_paint_epoch += 1
	_invalidate_art_locked("Actors reset")
	_reset_requested = true
	_reset_spawn = spawn_position
	_reset_sampled_character_enabled = sampled_enabled
	_reset_runtime_enclosure_recovery_enabled = sampled_enabled and definitions.is_empty()
	_reset_actor_definitions = definitions.duplicate(true)
	_reset_actor_prototype_request = true
	_actor_prototype_request_serial += 1
	_reset_actor_prototype_serial = _actor_prototype_request_serial
	var receipt: int = _actor_prototype_request_serial
	_pending_emissions.clear()
	_pending_cell_emissions.clear()
	_pending_physical_effects.clear()
	_cancel_physical_usables_locked()
	_physical_usable_frame.clear()
	_mutex.unlock()
	return receipt


func set_frame_state(
		horizontal_input: float,
		jetpack_active: bool,
		paused: bool,
		interest_center: Vector2i,
		view_origin: Vector2i,
		view_size: Vector2i,
		horizontal_buffer: int,
		vertical_buffer: int,
		simulation_window_enabled: bool,
		cadence_lod_enabled: bool,
		liquid_surface_adhesion_enabled: bool
) -> void:
	_mutex.lock()
	if _persistent_lease:
		# Camera/pause publications cannot rewrite a captured execution envelope.
		_mutex.unlock()
		return
	_horizontal_input = horizontal_input
	_jetpack_active = jetpack_active
	if paused and not _frame_command_paused:
		_workbench_pause_request_serial += 1
	_frame_command_paused = paused
	if paused and not _paused:
		_cancel_workbench_emission_locked()
		_pending_physical_effects.clear()
		_cancel_physical_usables_locked()
		for actor: int in range(PhysicalEffects.MAX_ACTORS):
			_physical_effect_generations[actor] += 1
	_paused = paused
	if _prepared_frame_hold.is_empty():
		if _view_size != view_size or _simulation_window_enabled != simulation_window_enabled or _cadence_lod_enabled != cadence_lod_enabled \
			or _liquid_surface_adhesion_enabled != liquid_surface_adhesion_enabled \
			or _horizontal_buffer != horizontal_buffer or _vertical_buffer != vertical_buffer:
			_construction_settings_revision += 1
		_interest_center = interest_center
		_view_origin = view_origin
		_view_size = view_size
		_horizontal_buffer = horizontal_buffer
		_vertical_buffer = vertical_buffer
		_simulation_window_enabled = simulation_window_enabled
		_cadence_lod_enabled = cadence_lod_enabled
		_liquid_surface_adhesion_enabled = liquid_surface_adhesion_enabled
	_mutex.unlock()


func workbench_pause_request_serial() -> int:
	# Main-thread readback of a requested transition, never an acknowledgement.
	_mutex.lock()
	var serial: int = _workbench_pause_request_serial
	_mutex.unlock()
	return serial


func _workbench_sample_pending() -> bool:
	_mutex.lock()
	var states: Variant = _workbench_sample.get("states",null)
	var pending: bool = states != null and states.size() > 10 and int(states[10]) >= 0 		and int(states[10]) != _workbench_prepared_sample
	# Main's exact-pose receipts have no reason to wait for the next cellular
	# timer deadline. Servicing one still creates no additional native tick.
	pending = pending or not _m4_control_queue.is_empty() or not _m4_action_queue.is_empty()
	pending = pending or not _m4_inventory_request.is_empty()
	_mutex.unlock()
	return pending


func _workbench_owner_work_pending(pause_request: bool, settings_revision: int,
		paint_epoch: int, art_epoch: int, pixel_interval_usec: int,
		render_interval_usec: int, rebased_wait: bool) -> bool:
	# Wait only on copied owner state. Retirement and already admitted commands
	# interrupt the same bounded poll as a fresh body sample; no World getter,
	# main-thread object or second simulation owner participates in this wait.
	_mutex.lock()
	var states: Variant = _workbench_sample.get("states",null)
	var pending: bool = (
		not _running
		or (states != null and states.size() > 10 and int(states[10]) >= 0
			and int(states[10]) != _workbench_prepared_sample))
	# Structural controls acknowledge the same Main-owned Rapier interval.
	# They must wake the accepted sample-idle wait without manufacturing a
	# fresh actor sample or permission for an additional native tick.
	pending = pending or _m4_attach_requested or not _m4_control_queue.is_empty() \
		or not _m4_action_queue.is_empty() or not _m4_inventory_request.is_empty()
	# Other Workbench waits retain their original fresh-sample cadence. In
	# particular, an ACK must not authorize an early ordinary native tick in a
	# World without bodies. Expanded wakeups only preserve prompt control
	# service where rebasing otherwise added a new idle interval.
	if rebased_wait:
		pending = pending or (
			_paused != pause_request or _reset_requested or not _lab_request.is_empty()
			or _construction_settings_revision != settings_revision
			or _paint_epoch != paint_epoch or _art_epoch != art_epoch
			or not _pending_player_environment_profile.is_empty()
			or not _pending_emissions.is_empty() or not _pending_cell_emissions.is_empty()
			or not _pending_physical_effects.is_empty() or not _pending_physical_usables.is_empty()
			or not _workbench_source_commands.is_empty() or not _workbench_equipment_commands.is_empty()
			or not _water_spray_requests.is_empty() or not _paint_pending.is_empty() or not _art_pending.is_empty()
			or (not _material_capture_request.is_empty() and _material_capture_result.is_empty())
			or _render_full_refresh_requested or not _engine_lab_sample_wake
			or _engine_lab_pixel_interval_usec != pixel_interval_usec
			or _render_snapshot_interval_usec != render_interval_usec
			or (_published_snapshot != null and (
				_acknowledged_render_snapshot_serial > _published_snapshot.render_acknowledged_serial
				or _engine_lab_ack_gated_publication != _published_snapshot.render_publication_ack_gated)))
	_mutex.unlock()
	return pending


func workbench_sample_idle_status() -> Dictionary:
	_mutex.lock()
	var result := {"enabled":_workbench_sample_idle_enabled,
		"heartbeat_usec":WORKBENCH_IDLE_HEARTBEAT_USEC,
		"waits":_workbench_sample_idle_waits,"wait_usec":_workbench_sample_idle_usec,
		"last_wake":_workbench_sample_idle_last_wake,
		"active":_workbench_sample_idle_active,
		"physical_credit":0}
	_mutex.unlock()
	return result


func _wait_for_completed_workbench_sample(pause_request: bool, settings_revision: int,
		paint_epoch: int, art_epoch: int, pixel_interval_usec: int, render_interval_usec: int,
		interest_center: Vector2i, view_origin: Vector2i, body_epoch: int,
		trace_generation: int, trace_active: bool) -> bool:
	# Only the exclusive owner calls this after publishing its actual completion.
	# Do not affect paused authoring, no-body worlds, failed/refused worlds, initial
	# preparation, or a deliberately timer-paced Workbench. The retained sample
	# is not permission to execute additional physics or material evolution.
	if (not _workbench_sample_idle_enabled or pause_request or _simulation_failed
			or _workbench_extent == Vector2i.ZERO or _workbench_completed_sample < 0
			or _workbench_prepared_sample != _workbench_completed_sample
			or _workbench_consumed_sample.is_empty() or not _workbench_refusal.is_empty()
			or not bool(_workbench_result.get("valid",false))):
		return false
	var started_usec: int = Time.get_ticks_usec()
	var deadline_usec: int = started_usec + WORKBENCH_IDLE_HEARTBEAT_USEC
	# A completed material turn may precede its next render deadline. Never delay
	# that required capture merely because the matching body sample is complete.
	if _world.revision != _last_attempted_render_revision:
		deadline_usec = mini(deadline_usec, _last_render_snapshot_usec + render_interval_usec)
	if deadline_usec <= started_usec: return false
	var waited: bool = false
	var wake_reason: String = "heartbeat_or_render_deadline"
	_mutex.lock()
	_workbench_sample_idle_active = true
	_mutex.unlock()
	while Time.get_ticks_usec() < deadline_usec:
		if _workbench_owner_work_pending(pause_request, settings_revision,
				paint_epoch, art_epoch, pixel_interval_usec, render_interval_usec, true):
			wake_reason = "owner_work"
			break
		_mutex.lock()
		# Origins and tracing are not construction-setting revisions. Epoch and
		# publication retirement must also interrupt without waiting for heartbeat.
		var changed: bool = (_interest_center != interest_center or _view_origin != view_origin
			or _physical_effect_epoch != body_epoch or _rigid_body_epoch != body_epoch
			or _render_cadence_trace_generation != trace_generation
			or _render_cadence_trace_active != trace_active
			or not _prepared_physical_publication.is_empty()
			or not _prepared_physical_frame_hold.is_empty())
		_mutex.unlock()
		if changed:
			wake_reason = "identity_view_or_trace"
			break
		waited = true
		OS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
	var completed_usec: int = Time.get_ticks_usec()
	_mutex.lock()
	_workbench_sample_idle_active = false
	if waited:
		_workbench_sample_idle_waits += 1
		_workbench_sample_idle_usec += completed_usec - started_usec
		_workbench_sample_idle_last_wake = wake_reason
		if trace_active and trace_generation == _render_cadence_trace_generation:
			_append_render_cadence_event_locked({"kind":"completed_sample_idle_wait",
				"start_usec":started_usec,"completed_usec":completed_usec,
				"world_generation":_world_generation,"body_sample":_workbench_completed_sample,
				"tick_index":int(_world.tick_index),"heartbeat_usec":WORKBENCH_IDLE_HEARTBEAT_USEC,
				"wake_reason":wake_reason},
				trace_generation)
	_mutex.unlock()
	return true

func set_workbench_sample(value: Dictionary) -> Dictionary:
	# Body masks and ACT-005 geometry are one copied publication. The worker
	# captures both under this same mutex; it must never use a newer body mask
	# with a request issued against an older equipment frame.
	var requested_usec: int = Time.get_ticks_usec() if _physics_causal_trace else 0
	_mutex.lock()
	var result := {"accepted":false,"status":"refused","reason":"workbench_identity"}
	if _persistent_lease:
		result.reason = "persistent_area_frozen"
		_mutex.unlock()
		return result
	if value.is_empty() or _workbench_sample.is_empty() or not _prepared_physical_frame_hold.is_empty() \
			or value.get("session") != _workbench_sample.session or value.get("epoch") != _workbench_sample.epoch:
		if requested_usec > 0: _trace_workbench_admission_locked(requested_usec,value,result)
		_mutex.unlock()
		return result
	var frame: Dictionary = value.get("equipment_frame",{})
	if not frame.is_empty():
		result = _set_physical_usable_state_locked(frame,value.get("equipment_requests",[]))
		if not result.get("frame_admitted",false):
			result["accepted"] = false
			if requested_usec > 0: _trace_workbench_admission_locked(requested_usec,value,result)
			_mutex.unlock()
			return result
	elif not _physical_usable_frame.is_empty():
		result.reason = "equipment_frame_missing"
		if requested_usec > 0: _trace_workbench_admission_locked(requested_usec,value,result)
		_mutex.unlock()
		return result
	else:
		result = {"status":"no_requests","reason":""}
	_workbench_sample = value.duplicate(true)
	# Requests belong to their bounded queues, never to repeatedly reused body
	# samples. Their generation is checked again at the native consume boundary.
	_workbench_sample.erase("equipment_requests")
	_workbench_sample.erase("physical_effects")
	_rigid_body_epoch = int(value.epoch)
	result["effects"] = _queue_physical_effects_locked(int(value.epoch),value.get("physical_effects",[]))
	result["accepted"] = true
	if not _paused and not _reset_requested and _lab_request.is_empty() and _prepared_physical_publication.is_empty():
		var emitters: Array = _workbench_sample.get("emitters",[])
		if not emitters.is_empty() and not value.states.is_empty():
			var serial := int(value.states[10])
			if serial == _workbench_last_emitter_sample:
				_workbench_emitter_receipts = [{"status":"duplicate_sample","sample":serial}]
			elif emitters.size() + _workbench_emitters.size() > CyberRigidBodyCoupling.MAX_BODIES * 3:
				_workbench_emitter_receipts = [{"status":"capacity_refused","count":emitters.size()}]
			else:
				_workbench_last_emitter_sample = serial
				for intent: Dictionary in emitters:
					intent["sample"] = serial
					_workbench_emitters.append(intent)
	if requested_usec > 0: _trace_workbench_admission_locked(requested_usec,value,result)
	_mutex.unlock()
	return result

func cancel_workbench_emission() -> void:
	_mutex.lock()
	_cancel_workbench_emission_locked()
	_mutex.unlock()

func _cancel_workbench_emission_locked() -> void:
	if _persistent_lease: return
	_workbench_emitters.clear()
	_workbench_source_commands = _workbench_source_commands.filter(func(v: Dictionary) -> bool: return v.command == "configure")
	if _workbench_extent != Vector2i.ZERO:
		_workbench_source_commands.append({"command":"stop","origin":Vector2i.ZERO,"material":0})

func queue_water_spray(settings: Dictionary) -> bool:
	_mutex.lock()
	var ok := not _persistent_lease and _water_spray_requests.size() < 8
	if ok: _water_spray_requests.append(settings.duplicate(true))
	_mutex.unlock()
	return ok

func queue_workbench_source(origin: Vector2i, material: int, command: String) -> bool:
	_mutex.lock()
	var ok := not _persistent_lease and _workbench_extent != Vector2i.ZERO and _prepared_physical_publication.is_empty() and _lab_request.is_empty() and _workbench_source_commands.size() < 8
	if ok:
		ok = command in ["configure","burst","stream","stop"] and (command != "configure" or _workbench_source.valid(origin,material,_workbench_extent))
	if ok: _workbench_source_commands.append({"command":command,"origin":origin,"material":material})
	_mutex.unlock()
	return ok

# Liquid equipment commands: configure (authored geometry), valve/drain/nozzle
# open-close, tune and stop. Bounded queue; the device owner checks the
# configuration serial so a command for an older World/configuration refuses.
func queue_workbench_equipment(request: Dictionary) -> bool:
	_mutex.lock()
	# An extracted replacement is still in flight after _lab_request is cleared.
	# Do not admit an old-World command that its commit would silently discard.
	var ok := not _persistent_lease and _workbench_extent != Vector2i.ZERO and not _world_change_inflight and not _reset_requested \
		and _prepared_physical_publication.is_empty() \
		and _lab_request.is_empty() and _workbench_equipment_commands.size() < 16 \
		and str(request.get("command","")) in ["configure","valve","drain","nozzle","tune","stop","observe"]
	if ok: _workbench_equipment_commands.append(request.duplicate(true))
	_mutex.unlock()
	return ok

# A body entering unsimulated space stops the session. The arriving pose is
# retained for inspection and a prepared reposition/reset starts a new epoch.
static func _workbench_sample_inside(states: PackedFloat64Array, extent: Vector2i) -> bool:
	for offset: int in range(0,states.size(),CyberRigidBodyCoupling.GCR_INPUT_STRIDE):
		if offset + CyberRigidBodyCoupling.GCR_INPUT_STRIDE > states.size(): return false
		var center := Vector2(states[offset+1],states[offset+2])
		var angle := states[offset+3]
		var half := Vector2(states[offset+4],states[offset+5])*0.5
		var projected := Vector2(absf(cos(angle))*half.x+absf(sin(angle))*half.y,
			absf(sin(angle))*half.x+absf(cos(angle))*half.y)
		if not Rect2(Vector2.ZERO,Vector2(extent)).encloses(Rect2(center-projected,2.0*projected)): return false
	return true

# Private owner builds immutable display poses from the *consumed* mask
# sample and the native receipt. A newer pending main-thread sample may
# already exist. Rendering never reads it or grants it application authority.
func _capture_workbench_result() -> void:
	_workbench_result = _world.workbench_coupling_results()
	_workbench_display = {}
	var packet := _workbench_result
	var sample := _workbench_consumed_sample
	if not packet.get("valid",false) or packet.get("session") != sample.get("session") or packet.get("epoch") != sample.get("epoch"): return
	var states: PackedFloat64Array = sample.states
	var poses := {}
	for row: Dictionary in packet.rows:
		var member: Dictionary = sample.bodies[int(row.id)-1]
		var offset: int = (int(member.first_proxy)-1)*CyberRigidBodyCoupling.GCR_INPUT_STRIDE
		if row.instance_id != member.instance_id or row.generation != member.generation or int(states[offset+10]) != row.sample: return
		var pose := Transform2D(states[offset+3],row.com)
		if sample.has("display_poses"):
			# Native receives the angle, collider centres and force COM; the
			# sampled basis cannot in general survive an atan2/sin/cos round trip.
			# Recover the exact transform from this consumed sample and verify it
			# projects to the native inputs before granting display authority.
			var actual: Array = sample.display_poses
			if actual.size() != sample.bodies.size() or not actual[int(row.id)-1] is Transform2D: return
			pose = actual[int(row.id)-1]
			var g: int = (int(member.first_proxy)-1)*4
			if not pose.is_finite() or pose.get_rotation() != states[offset+3] \
					or pose*Vector2(sample.geometry[g],sample.geometry[g+1]) != Vector2(states[offset+1],states[offset+2]) \
					or row.com != Vector2(states[offset+12],states[offset+13]): return
		poses[int(row.instance_id)] = {"pose":pose,"sample":int(row.sample),"generation":int(row.generation)}
	_workbench_display = {"session":int(packet.session),"epoch":int(packet.epoch),"sample_tick":int(packet.sample_tick),
		"tick":int(_world.tick_index),"revision":int(_world.revision),"world_generation":_world_generation,"instances":poses,
		"native_completed_usec":_last_native_tick_completed_usec
			if _last_native_tick_world_generation == _world_generation else -1}


func _interstitial_workbench_response(sample: int) -> bool:
	if not _workbench_result.get("valid",false) or _workbench_display.is_empty(): return false
	var rows: Array = _workbench_result.get("rows",[])
	if rows.is_empty(): return false
	for row: Dictionary in rows:
		# The normal native prep freshly computes pressure and support for
		# this pose. A movement/arrival event, overlap repair or unresolved
		# penetration needs the full material turn before the step is issued.
		if row.sample != sample or row.displaced != 0 or row.unresolved != 0 \
				or row.correction != Vector2.ZERO or row.arrival_count != 0 \
				or row.event_accepted != Vector2.ZERO or row.event_torque != 0.0:
			return false
	_mutex.lock()
	var clear: bool = _workbench_emitters.is_empty() and _workbench_source_commands.is_empty() \
		and _workbench_equipment_commands.is_empty() and _water_spray_requests.is_empty()
	_mutex.unlock()
	return clear


func _consume_workbench_emissions(paused: bool, sample: Dictionary) -> void:
	# Linearize short source edits and nozzle requests with input cancellation.
	# The maximum burst is 96 cells, the stream is 4 cells per tick for <=600
	# ticks, and the per-owner nozzle queue admits at most 24 requests.
	_mutex.lock()
	for request: Dictionary in _workbench_source_commands:
		_workbench_source.command(request)
	_workbench_source_commands.clear()
	for request: Dictionary in _workbench_equipment_commands:
		_workbench_equipment.command(_world,request,_workbench_extent)
	_workbench_equipment_commands.clear()
	if _world.has_method(&"set_water_spray"):
		for request: Dictionary in _water_spray_requests:
			_water_spray_receipt = _world.set_water_spray(request)
		_water_spray_requests.clear()
	if not paused:
		_workbench_source.before_tick(_world,sample)
		_workbench_equipment.before_tick(_world)
		if _world.has_method(&"water_spray_before_tick"): _world.water_spray_before_tick()
		if not _paused and not _workbench_emitters.is_empty():
			var serial := int(sample.states[10]) if not sample.states.is_empty() else -1
			var matched: Array = []
			var pending: Array = []
			var retired: Array = []
			for intent: Dictionary in _workbench_emitters:
				if int(intent.sample) == serial:
					matched.append(intent)
				elif not _workbench_sample.states.is_empty() and int(_workbench_sample.states[10]) == int(intent.sample):
					pending.append(intent)
				else:
					retired.append({"status":"retired_sample","sample":intent.sample,"instance_id":intent.instance_id})
			_workbench_emitters = pending
			if not matched.is_empty() or not retired.is_empty():
				_workbench_emitter_receipts = retired + preload("res://scripts/workbench_emitter.gd").apply(_world,matched,_workbench_extent)
	_mutex.unlock()

func set_lockstep_coupling(enabled: bool, hold_timeout_usec: int = 250000) -> bool:
	# COUPLING-LOCKSTEP-001 prototype, default off. When enabled, the ordinary
	# coupling path ticks only after a body publication newer than the one its
	# previous tick consumed; it never blocks main and never ticks on a stale
	# sample. Labs, MicroScenarios and the workbench keep their own pacing.
	# Refused after start: the fence changes pacing semantics of a live owner.
	if _thread.is_started() or hold_timeout_usec < 1000 or hold_timeout_usec > 10000000:
		return false
	_lockstep_enabled = enabled
	_lockstep_hold_timeout_usec = hold_timeout_usec
	return true


func rigid_body_publication() -> int:
	_mutex.lock()
	var value: int = _rigid_body_publication
	_mutex.unlock()
	return value


func lockstep_metrics() -> Dictionary:
	_mutex.lock()
	var values: Dictionary = {"enabled":_lockstep_enabled,"ticks":_lockstep_ticks,
		"holds":_lockstep_holds,"hold_usec_total":_lockstep_hold_usec_total,
		"hold_usec_max":_lockstep_hold_usec_max,"timeouts":_lockstep_timeouts,
		"superseded_publications":_lockstep_superseded_publications,
		"completed_publication":_lockstep_completed_publication,
		"hold_timeout_usec":_lockstep_hold_timeout_usec}
	_mutex.unlock()
	return values


func _lockstep_fence_applies() -> bool:
	# Worker-exclusive state; the fence covers only the ordinary coupling path.
	return _lockstep_enabled and not _lab_active and _workbench_extent == Vector2i.ZERO \
		and _pending_physical_liquid.is_empty()


func _lockstep_record_tick(publication: int, succeeded: bool) -> bool:
	# Owner-exclusive bookkeeping after a native tick attempt. Only a successful
	# tick records its latched publication; a fenced tick that skipped newer
	# publications (several main publications before one tick) counts them.
	if not succeeded:
		return false
	var fenced: bool = _lockstep_fence_applies()
	var superseded: int = maxi(0, publication - _lockstep_consumed_publication - 1)
	_lockstep_consumed_publication = publication
	_lockstep_completed_publication = publication
	if fenced:
		_mutex.lock()
		_lockstep_ticks += 1
		_lockstep_superseded_publications += superseded
		_mutex.unlock()
	return fenced


func _lockstep_waiting() -> bool:
	if not _lockstep_fence_applies():
		return false
	_mutex.lock()
	var waiting: bool = (_running and not _paused and not _reset_requested
		and _lab_request.is_empty() and _rigid_body_publication <= _lockstep_consumed_publication)
	_mutex.unlock()
	return waiting


func set_rigid_body_states(states: PackedFloat32Array, body_epoch: int = 0, effects: Array = []) -> Dictionary:
	# Packed value data is copied at the bridge; scene-tree nodes and Physics RIDs
	# remain exclusively on the main/physics thread. Body publication is independent
	# of effect admission. A nonempty effects batch is queued wholly or refused;
	# previously queued work is never replaced to make room for a newer batch.
	_mutex.lock()
	if _persistent_lease or _persistent_mode or not _prepared_physical_frame_hold.is_empty():
		var held: Dictionary = {"epoch":body_epoch,"status":"refused","reason":"prepared_owner_adoption_pending",
			"requested":effects.size(),"queued":0,"refused":effects.size()}
		_mutex.unlock()
		return held
	_rigid_body_states = states.duplicate()
	_rigid_body_epoch = body_epoch
	_rigid_body_publication += 1
	var result := _queue_physical_effects_locked(body_epoch,effects)
	_mutex.unlock()
	return result


# Caller owns _mutex. Both ordinary and Workbench body publication use the
# existing bounded actor-effect authority, cancellation generations and ledger.
func _queue_physical_effects_locked(body_epoch: int, effects: Array) -> Dictionary:
	var requested: int = effects.size()
	var result: Dictionary = {"epoch": body_epoch, "status": "no_effects", "reason": "",
		"requested": requested, "queued": 0, "refused": 0}
	if requested == 0:
		# Routine body-only frames must not erase the latest admission outcome.
		return result
	var reason: String = ""
	if body_epoch <= 0 or body_epoch != _physical_effect_epoch:
		reason = "epoch"
	elif _published_snapshot != null and _published_snapshot.simulation_failed:
		reason = "simulation_failed"
	elif _paused:
		reason = "paused"
	elif _reset_requested:
		reason = "reset_pending"
	elif not _lab_request.is_empty():
		reason = "lab_pending"
	elif requested > PhysicalEffects.MAX_REQUESTS:
		reason = "batch_capacity"
	elif requested > PhysicalEffects.MAX_REQUESTS - _pending_physical_effects.size():
		reason = "pending_capacity"
	else:
		# Full effect schema/geometry validation belongs to the native-owner
		# consumer. This bounded pass verifies only generation-index safety.
		for effect: Variant in effects:
			if not effect is Dictionary or not effect.get("actor_slot") is int \
				or int(effect.actor_slot) < 0 or int(effect.actor_slot) >= PhysicalEffects.MAX_ACTORS:
				reason = "actor_slot"
				break
	if reason.is_empty():
		for effect: Dictionary in effects:
			_pending_physical_effects.append({"request": effect.duplicate(true),
				"generation": _physical_effect_generations[int(effect.actor_slot)]})
		result.status = "queued"
		result.queued = requested
		_physical_effect_accepted_batches += 1
		_physical_effect_accepted_requests += requested
	else:
		result.status = "refused"
		result.reason = reason
		result.refused = requested
		_physical_effect_refused_batches += 1
		_physical_effect_refused_requests += requested
		if reason in ["batch_capacity", "pending_capacity"]:
			_physical_effect_overflow_batches += 1
	_physical_effect_last_admission = result
	var copied_result: Dictionary = result.duplicate(true)
	return copied_result


func physical_actor_effect_admission() -> Dictionary:
	# Counts/last batch cover calls since the latest set_physical_actor_epoch,
	# including stale-epoch refusals. Cancellation drains work but retains history.
	_mutex.lock()
	var result: Dictionary = {"epoch": _physical_effect_epoch,
		"capacity": PhysicalEffects.MAX_REQUESTS, "pending_requests": _pending_physical_effects.size(),
		"accepted_batches": _physical_effect_accepted_batches,
		"accepted_requests": _physical_effect_accepted_requests,
		"refused_batches": _physical_effect_refused_batches,
		"refused_requests": _physical_effect_refused_requests,
		"overflow_batches": _physical_effect_overflow_batches,
		"last_batch": _physical_effect_last_admission.duplicate(true)}
	_mutex.unlock()
	return result


func set_physical_usable_state(frame: Dictionary, requests: Array = [], states: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	# This publication and its batch have one admission point. Identity changes
	# retire older queued work; capacity never replaces another actor's request.
	_mutex.lock()
	var result := _set_physical_usable_state_locked(frame,requests,states)
	_mutex.unlock()
	return result


func _set_physical_usable_state_locked(frame: Dictionary, requests: Array = [], states: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	if _persistent_lease or _persistent_mode:
		return {"frame_admitted":false,"status":"refused","reason":"persistent_actor_free_owner",
			"requested":requests.size(),"queued":0,"refused":requests.size(),"pending":_physical_usable_inflight.size()}
	var reason: String = PhysicalUsables.frame_error(frame)
	if reason.is_empty() and (states.size() > CyberRigidBodyCoupling.MAX_BODIES * CyberRigidBodyCoupling.INPUT_STRIDE \
		or states.size() % CyberRigidBodyCoupling.INPUT_STRIDE != 0):
		reason = "body_state_capacity"
	if reason.is_empty():
		for value: float in states:
			if not is_finite(value):
				reason = "body_state_nonfinite"
				break
	var result: Dictionary = {"epoch": frame.get("epoch", -1), "run_id": frame.get("run_id", ""),
		"status": "no_requests", "reason": "", "requested": requests.size(), "queued": 0,
		"refused": 0, "capacity": PhysicalUsables.MAX_REQUESTS, "frame_admitted":false}
	if reason.is_empty() and int(frame.epoch) != _physical_effect_epoch:
		reason = "epoch"
	if reason.is_empty() and not _physical_usable_frame.is_empty():
		reason = PhysicalUsables.frame_transition_error(_physical_usable_frame, frame)
	if reason.is_empty():
		for row: Dictionary in frame.actors:
			if bool(row.active) and int(row.generation) <= _physical_usable_cancelled_generations[int(row.actor_id)]:
				reason = "cancelled_generation"
				break
	if reason.is_empty():
		_physical_usable_frame = frame.duplicate(true)
		result.frame_admitted = true
		if not states.is_empty():
			# Coherent with the admitted frame, but not a body publication: main
			# follows with set_rigid_body_states in the same physics callback, the
			# single publication point per Rapier step. Counting both let a fenced
			# owner tick twice for one step (PR #474 review).
			_rigid_body_states = states.duplicate()
			_rigid_body_epoch = int(frame.epoch)
		# A changed generation/selection or cancelled lease invalidates packets
		# even if the worker already extracted them from the pending array.
		for actor: Variant in _physical_usable_inflight.keys():
			if not PhysicalUsables.request_error(_physical_usable_inflight[actor], frame).is_empty():
				_physical_usable_inflight.erase(actor)
		_pending_physical_usables = _pending_physical_usables.filter(func(request: Dictionary) -> bool:
			return PhysicalUsables.request_error(request, frame).is_empty())
		if not requests.is_empty():
			if _paused or bool(frame.suspended):
				reason = "paused"
			elif _reset_requested:
				reason = "reset_pending"
			elif not _lab_request.is_empty():
				reason = "lab_pending"
			elif _published_snapshot != null and _published_snapshot.simulation_failed:
				reason = "simulation_failed"
			elif requests.size() > PhysicalUsables.MAX_REQUESTS:
				reason = "batch_capacity"
			else:
				var owners: Dictionary = {}
				for request: Variant in requests:
					if not request is Dictionary:
						reason = "request_type"
						break
					reason = PhysicalUsables.request_error(request, frame)
					if not reason.is_empty():
						break
					if owners.has(request.actor_id) or _physical_usable_inflight.has(request.actor_id):
						reason = "actor_inflight"
						break
					owners[request.actor_id] = true
	if not reason.is_empty():
		result.status = "refused"
		result.reason = reason
		result.refused = requests.size()
	elif not requests.is_empty():
		for request: Dictionary in requests:
			var copied: Dictionary = request.duplicate(true)
			_pending_physical_usables.append(copied)
			_physical_usable_inflight[int(request.actor_id)] = copied
		result.status = "queued"
		result.queued = requests.size()
	result["pending"] = _physical_usable_inflight.size()
	if not requests.is_empty() or not reason.is_empty():
		_physical_usable_admission = result.duplicate(true)
	return result


func cancel_physical_usable_requests(epoch: int, actor_id: int = -1) -> bool:
	if actor_id < -1 or actor_id >= PhysicalUsables.MAX_ACTORS:
		return false
	_mutex.lock()
	if epoch <= 0 or epoch != _physical_effect_epoch:
		_mutex.unlock()
		return false
	_cancel_physical_usables_locked(actor_id)
	_mutex.unlock()
	return true


func _cancel_physical_usables_locked(actor_id: int = -1) -> void:
	for owner: Variant in _physical_usable_inflight.keys():
		if actor_id == -1 or int(owner) == actor_id:
			_physical_usable_inflight.erase(owner)
	_pending_physical_usables = _pending_physical_usables.filter(func(request: Dictionary) -> bool:
		return actor_id != -1 and int(request.actor_id) != actor_id)
	for row: Dictionary in _physical_usable_frame.get("actors", []):
		if actor_id == -1 or int(row.actor_id) == actor_id:
			_physical_usable_cancelled_generations[int(row.actor_id)] = maxi(
				_physical_usable_cancelled_generations[int(row.actor_id)], int(row.generation))
			row.active = false
			row.lease_deadline = -1


func _consume_physical_usables(requests: Array, body_epoch: int, allowed: bool, captured_frame: Dictionary = {}) -> void:
	# Cancellation and the finite cell-edit transaction are linearized under the
	# same mutex. Once cancellation returns, earlier pending work cannot commit.
	# The material adapter still runs only on this exclusive worker thread.
	_mutex.lock()
	var frame: Dictionary = captured_frame.duplicate(true) if not captured_frame.is_empty() else _physical_usable_frame.duplicate(true)
	if _physical_usable_frame.is_empty():
		_physical_usables.reset(_physical_effect_epoch)
		_mutex.unlock()
		return
	if not frame.is_empty() and body_epoch == _physical_effect_epoch and int(frame.epoch) == body_epoch:
		var admitted: Array = []
		for request: Dictionary in requests:
			var owner: int = int(request.actor_id)
			var current: Dictionary = _physical_usable_inflight.get(owner, {})
			if current.get("request_id") == request.request_id \
				and PhysicalUsables.request_error(request, _physical_usable_frame).is_empty():
				admitted.append(request)
				_physical_usable_inflight.erase(owner)
		# Geometry remains matched to the native mask captured at the start of
		# this tick. A newer pickup publication may nevertheless retire a device
		# before this finite transaction starts; it must then produce no recipe.
		frame.devices = frame.devices.filter(func(device: Dictionary) -> bool:
			for current: Dictionary in _physical_usable_frame.get("devices", []):
				if current.instance_id == device.instance_id and current.equipment_epoch == device.equipment_epoch \
					and current.body_id == device.body_id and current.state in ["fixed", "settled", "deployed"]:
					return true
			return false)
		if allowed and not _paused and not _reset_requested and _lab_request.is_empty():
			_physical_usables.step(FIXED_TIMESTEP, _world, frame, admitted,_physical_world_extent())
		else:
			frame.suspended = true
			_physical_usables.step(FIXED_TIMESTEP, _world, frame, admitted,_physical_world_extent())
	_mutex.unlock()


func set_physical_actor_epoch(epoch: int) -> void:
	# Switching owners retires pending effects; no node/RID enters this boundary.
	_mutex.lock()
	if not _prepared_physical_frame_hold.is_empty() and epoch != int(_prepared_physical_frame_hold.epoch):
		_mutex.unlock()
		return
	_set_physical_actor_epoch_locked(epoch)
	_mutex.unlock()

func _set_physical_actor_epoch_locked(epoch: int) -> void:
	_published_physics_snapshot = null
	_physical_effect_epoch = maxi(0, epoch)
	_pending_physical_effects.clear()
	_pending_physical_usables.clear()
	_physical_usable_inflight.clear()
	_physical_usable_frame.clear()
	_physical_usable_admission.clear()
	_physical_usable_cancelled_generations.fill(-1)
	_physical_effect_accepted_batches = 0
	_physical_effect_accepted_requests = 0
	_physical_effect_refused_batches = 0
	_physical_effect_refused_requests = 0
	_physical_effect_overflow_batches = 0
	_physical_effect_last_admission.clear()
	for actor: int in range(PhysicalEffects.MAX_ACTORS):
		_physical_effect_generations[actor] += 1


func cancel_physical_actor_effects(epoch: int, actor_id: int = -1) -> bool:
	if actor_id < -1 or actor_id >= PhysicalEffects.MAX_ACTORS:
		return false
	_mutex.lock()
	if epoch <= 0 or epoch != _physical_effect_epoch:
		_mutex.unlock()
		return false
	for actor: int in range(PhysicalEffects.MAX_ACTORS):
		if actor_id == -1 or actor_id == actor:
			_physical_effect_generations[actor] += 1
	_workbench_emitters = _workbench_emitters.filter(func(intent: Dictionary) -> bool:
		return actor_id != -1 and int(intent.actor_slot) != actor_id)
	_pending_physical_effects = _pending_physical_effects.filter(func(packet: Dictionary) -> bool:
		return actor_id != -1 and int(packet.request.actor_slot) != actor_id)
	_cancel_physical_usables_locked(actor_id)
	_mutex.unlock()
	return true


func _admit_physical_effects(packets: Array, epoch: int) -> Array:
	# Read-only admission probe used by qualification. Applying these returned
	# values later would lose the cancellation fence; production uses consume.
	_mutex.lock()
	var admitted := _admit_physical_effects_locked(packets,epoch)
	_mutex.unlock()
	return admitted


func _admit_physical_effects_locked(packets: Array, epoch: int) -> Array:
	var admitted: Array = []
	if not _paused and not _reset_requested and _lab_request.is_empty() \
		and epoch > 0 and epoch == _physical_effect_epoch:
		for packet: Dictionary in packets:
			var actor: int = packet.request.actor_slot
			if packet.generation == _physical_effect_generations[actor]:
				admitted.append(packet.request)
	return admitted


func _consume_physical_effects(packets: Array, epoch: int) -> void:
	# As with ACT-005, cancellation and the finite material transaction must
	# share one critical section. After cancellation returns, no earlier copied
	# request may begin a cell write. This contains only the existing bounded
	# effect consumer (at most eight requests); decisions never execute here.
	_mutex.lock()
	var admitted := _admit_physical_effects_locked(packets,epoch)
	_physical_effect_receipts = _physical_effects.apply(_world,admitted,epoch,_physical_world_extent())
	_mutex.unlock()


func _physical_world_extent() -> Vector2i:
	# Worker-owned committed construction metadata, not producer-supplied data.
	return _workbench_extent if _workbench_extent != Vector2i.ZERO else Vector2i(1024,1024)


func set_engine_lab_pixel_pacing(hz: int, sample_wake: bool) -> void:
	_mutex.lock()
	_engine_lab_pixel_target_hz = clampi(hz,1,1000)
	_engine_lab_pixel_interval_usec = maxi(1,roundi(1000000.0/float(_engine_lab_pixel_target_hz)))
	_engine_lab_sample_wake = sample_wake
	_mutex.unlock()


func set_engine_lab_ack_gated_publication(enabled: bool) -> void:
	_mutex.lock()
	_engine_lab_ack_gated_publication = enabled
	_mutex.unlock()


func begin_render_cadence_trace() -> bool:
	_mutex.lock()
	if _render_cadence_trace_active:
		_mutex.unlock()
		return false
	_render_cadence_trace_generation += 1
	_render_cadence_trace_active = true
	_render_cadence_trace_events = []
	_render_cadence_trace_dropped = 0
	_render_cadence_trace_started_usec = Time.get_ticks_usec()
	_render_cadence_trace_last_ack = -1
	_mutex.unlock()
	return true


# Swap the bounded value buffer; no disk I/O and no World access on Main.
# `dropped` is cumulative for the current capture, not reset by a drain.
func take_render_cadence_events() -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _take_render_cadence_events_locked(false)
	_mutex.unlock()
	return result


func finish_render_cadence_trace() -> Dictionary:
	_mutex.lock()
	_render_cadence_trace_active = false
	var result: Dictionary = _take_render_cadence_events_locked(true)
	_mutex.unlock()
	return result


func _take_render_cadence_events_locked(finished: bool) -> Dictionary:
	var result: Dictionary = {"events":_render_cadence_trace_events,
		"dropped":_render_cadence_trace_dropped,"capacity":RENDER_CADENCE_TRACE_CAPACITY,
		"generation":_render_cadence_trace_generation,
		"started_usec":_render_cadence_trace_started_usec,
		"ended_usec":Time.get_ticks_usec() if finished else 0}
	_render_cadence_trace_events = []
	return result


# The dictionaries contain scalar/value fields only. The worker never mutates
# a recorded dictionary after append, including after Main drains the buffer.
func _append_render_cadence_event_locked(event: Dictionary, generation: int) -> void:
	if not _render_cadence_trace_active or generation != _render_cadence_trace_generation:
		return
	if _render_cadence_trace_events.size() >= RENDER_CADENCE_TRACE_CAPACITY:
		_render_cadence_trace_dropped += 1
		return
	_render_cadence_trace_events.append(event)


func _append_render_cadence_event(event: Dictionary, generation: int) -> void:
	if generation <= 0: return
	_mutex.lock()
	_append_render_cadence_event_locked(event,generation)
	_mutex.unlock()


# Only copied owner identifiers cross the mutex. Unknown World, tick and
# terrain stay -1 until the exclusive native owner observes them.
func _workbench_phase_event(kind: String, started_usec: int, completed_usec: int,
		sample: Dictionary, status: String, generation: int = -1,
		tick: int = -1, required_revision: int = -1) -> Dictionary:
	var states: Variant = sample.get("states")
	var session: Variant = sample.get("session")
	var epoch: Variant = sample.get("epoch")
	var has_sample: bool = states is PackedFloat64Array and states.size() > 10 and is_finite(states[10])
	return {"kind":kind,"start_usec":started_usec,"completed_usec":completed_usec,
		"session":session if session is int else -1,"rigid_body_epoch":epoch if epoch is int else -1,
		"body_sample":int(states[10]) if has_sample else -1,
		"world_generation":generation,"tick_index":tick,
		"required_hard_revision":required_revision,"status":status}


func _trace_workbench_admission_locked(requested_usec: int, sample: Dictionary, result: Dictionary) -> void:
	if not _render_cadence_trace_active: return
	var accepted: bool = result.get("accepted",false)
	var event: Dictionary = _workbench_phase_event("sample_admitted",requested_usec,
		Time.get_ticks_usec(),sample,"accepted" if accepted else "refused")
	event["reason"] = str(result.get("reason",""))
	_append_render_cadence_event_locked(event,_render_cadence_trace_generation)


func engine_lab_pixel_pacing() -> Dictionary:
	_mutex.lock()
	var result: Dictionary = {"target_hz":_engine_lab_pixel_target_hz,
		"interval_usec":_engine_lab_pixel_interval_usec,
		"sample_wake":_engine_lab_sample_wake}
	_mutex.unlock()
	return result


func set_render_snapshot_hz(render_hz: int) -> void:
	_mutex.lock()
	_render_snapshot_interval_usec = maxi(1, roundi(1000000.0 / maxf(float(render_hz), 1.0)))
	_mutex.unlock()


# Call these only while holding _mutex. A native result keeps the mutation slot
# until its owning interface consumes it and records the authored-history change.
func _paint_holds_slot_locked() -> bool:
	return _paint_busy or _paint_inflight or not _paint_pending.is_empty() or not _paint_result.is_empty()

func _art_holds_slot_locked() -> bool:
	return _art_inflight or not _art_pending.is_empty() or not _art_result.is_empty()

func _legacy_edits_pending_locked() -> bool:
	return _legacy_edit_inflight or not _pending_emissions.is_empty() or not _pending_cell_emissions.is_empty()

func _material_capture_holds_slot_locked() -> bool:
	return _material_capture_inflight or not _material_capture_request.is_empty() or not _material_capture_result.is_empty()

# Thread-safe value interface. Neither this API nor the controller exposes the
# live World or opaque native preparation token. One operation owns the lease.
func persistent_request(request: Dictionary) -> Dictionary:
	var kind := str(request.get("kind",""))
	var operation := str(request.get("operation_id",""))
	if kind not in ["begin","capture","freeze","status","advance","capture_prepared","commit","discard","release",
			"resident_bind","resident_status","activate_resident","resident_capture","resident_advance",
			"resident_release","resident_clear_active","advance_active"] \
			or operation.is_empty() or operation.length() > 128:
		return {"ok":false,"error":"Invalid persistent owner request."}
	_mutex.lock()
	var reason := ""
	var retryable := false
	if not _running: reason = "Native owner stopped."
	elif not _persistent_request.is_empty(): reason = "A persistent owner request is outstanding."
	elif _persistent_lease and operation != _persistent_operation_id: reason = "Stale persistent operation identity."
	elif kind not in ["begin","capture","freeze","resident_status","resident_advance","resident_capture","resident_release"] \
			and not _persistent_lease: reason = "No persistent owner lease."
	elif kind == "begin" and (_persistent_lease or _workbench_extent != Vector2i.ZERO \
			or _world_change_inflight or _reset_requested or not _lab_request.is_empty()):
		reason = "Bootstrap lease requires an unused owner with no authored Workbench."
	elif kind in ["capture","freeze"]:
		if _persistent_lease: reason = "The live World is already captured by this operation."
		elif int(request.get("expected_generation",_world_generation)) != _world_generation:
			reason = "Stale World generation at persistent capture admission."
		elif _simulation_failed or _workbench_extent == Vector2i.ZERO: reason = "A healthy native Workbench is required."
		elif _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked() \
				or _material_capture_holds_slot_locked():
			reason = "Wait for authoring completion before persistent capture."
			retryable = true
		elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() \
				or not _prepared_physical_publication.is_empty():
			reason = "Wait for the native canvas transaction."
			retryable = true
		elif not _pending_physical_effects.is_empty() or not _pending_physical_usables.is_empty() \
				or not _workbench_emitters.is_empty() or not _workbench_source_commands.is_empty() \
				or not _workbench_equipment_commands.is_empty() or not _water_spray_requests.is_empty() \
				or not _pending_player_environment_profile.is_empty():
			reason = "Wait for admitted host commands to reach their native boundary."
			retryable = true
	elif not _persistent_lease and kind.begins_with("resident_"):
		if _world_change_inflight or _reset_requested or not _lab_request.is_empty() \
				or _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked() \
				or _material_capture_holds_slot_locked():
			reason = "Speculative residency work yields to active authoring or canvas ownership."
			retryable = true
	if reason.is_empty():
		_persistent_sequence += 1
		_persistent_request = request.duplicate(true)
		_persistent_request["token"] = _persistent_sequence
		_persistent_result = {}
		if kind in ["begin","capture","freeze"]:
			_persistent_lease = true
			_persistent_operation_id = operation
			_persistent_refusal = ""
	var token := _persistent_sequence
	_mutex.unlock()
	return {"ok":true,"token":token} if reason.is_empty() else {"ok":false,"error":reason,"retryable":retryable}

func persistent_poll(token: int) -> Dictionary:
	_mutex.lock()
	var result := {"ok":false,"status":"failed","error":"Persistent request token is stale."}
	if token == _persistent_sequence and token > 0:
		result = _persistent_result.duplicate(true) if not _persistent_result.is_empty() \
			else {"ok":true,"status":"pending","result":{},"error":""}
		# A timed-out caller must retain this token until its actual owner
		# completion is known. These copied fields allow same-operation cleanup
		# without guessing whether a failed capture still holds the lease.
		result["lease_held"] = _persistent_lease
		result["operation_id"] = _persistent_operation_id
	_mutex.unlock()
	return result

func _persistent_finish(token: int, result: Dictionary, error: String = "") -> void:
	_mutex.lock()
	if token == _persistent_sequence:
		if not _running:
			error = "Native owner stopped; persistent completion was retired."
			result = {}
		_persistent_result = {"ok":error.is_empty(),"status":"complete" if error.is_empty() else "failed",
			"result":result.duplicate(true),"error":error}
		_persistent_request = {}
		if not error.is_empty(): _persistent_refusal = error
	_mutex.unlock()

func _persistent_stop_locked() -> void:
	if not _persistent_request.is_empty():
		_persistent_result = {"ok":false,"status":"failed","result":{},
			"error":"Native owner stopped; persistent request was retired."}
	_persistent_request = {}
	_persistent_commit_token = 0
	_persistent_lease = false
	_persistent_operation_id = ""
	_persistent_prepared_info = {}
	_persistent_hot_handoff = {}

func _persistent_capture_refusal() -> String:
	if _simulation_failed or _world.has_failed(): return "Native World is quarantined."
	var host_refusal: String = _scenario_host.persistent_continuation_refusal()
	if not host_refusal.is_empty(): return host_refusal
	if _actor_session.active() or _sampled_character_enabled or not _rigid_body_states.is_empty() \
			or not _workbench_sample.get("states",PackedFloat64Array()).is_empty() \
			or not _workbench_sample.get("bodies",[]).is_empty():
		return "Live actors, controllers and Rapier bodies pin this area; remove them before travel (actors=%s, sampled=%s, generic bodies=%d, Workbench bodies=%d)." % [
			_actor_session.active(),_sampled_character_enabled,_rigid_body_states.size(),_workbench_sample.get("bodies",[]).size()]
	if bool(_workbench_source.receipt().get("armed",false)) or _workbench_equipment.configured:
		return "Host emitters and liquid equipment pin this area; their continuation is unsupported."
	_mutex.lock()
	var queued := not _pending_physical_effects.is_empty() or not _pending_physical_usables.is_empty() \
		or not _workbench_emitters.is_empty() or not _workbench_source_commands.is_empty() \
		or not _workbench_equipment_commands.is_empty() or not _water_spray_requests.is_empty() \
		or not _pending_player_environment_profile.is_empty() or _legacy_edits_pending_locked() \
		or _paint_holds_slot_locked() or _art_holds_slot_locked() or _material_capture_holds_slot_locked()
	_mutex.unlock()
	return "Pending host edits, equipment or controller requests pin this area." if queued else ""

func _persistent_owner_fence(include_physical_hash: bool = true) -> Dictionary:
	return {"operation_id":_persistent_operation_id,"world_generation":_world_generation,
		"mutation_generation":int(_world.revision),"completed_tick":int(_world.tick_index),
		"physical_hash":str(_world.get_physical_state_hash()) if include_physical_hash else ""}

func _persistent_remember_host(receipt: Dictionary) -> void:
	_persistent_resident_hosts[int(receipt.handle)] = {"identity":receipt.identity.duplicate(true),
		"host":_scenario_host,"lab_profile":_lab_profile.duplicate(true),"lab_profile_hash":_lab_profile_hash,
		"workbench_sample":_workbench_sample.duplicate(true),"rigid_body_epoch":_rigid_body_epoch,
		"workbench_extent":_workbench_extent,"native_worker_request":_native_worker_request,
		"view_origin":_view_origin,"view_size":_view_size,"horizontal_buffer":_horizontal_buffer,
		"vertical_buffer":_vertical_buffer,"simulation_window_enabled":_simulation_window_enabled,
		"cadence_lod_enabled":_cadence_lod_enabled,"liquid_surface_adhesion_enabled":_liquid_surface_adhesion_enabled}

func _persistent_activate_resident(bridge: Variant, request: Dictionary) -> Dictionary:
	var target: Dictionary = request.get("target_receipt",{})
	var source: Dictionary = request.get("active_receipt",{})
	_mutex.lock()
	var admission := _persistent_hot_handoff.duplicate(true)
	_mutex.unlock()
	if admission.is_empty() or not request.get("worker_ticket") is int \
			or not request.get("expected_generation") is int or not request.get("serial") is int \
			or int(request.worker_ticket)!=int(admission.ticket) or int(request.serial)!=int(admission.serial) \
			or int(request.serial)<=_scenario_request_serial or int(request.expected_generation)!=_world_generation \
			or int(request.expected_generation)!=int(admission.expected_generation) \
			or str(request.operation_id)!=str(admission.operation_id) or target!=admission.target_receipt:
		return {"ok":false,"error":"Resident activation has no fresh matching one-use Main handoff admission."}
	var saved: Dictionary = _persistent_resident_hosts.get(int(target.get("handle",0)),{})
	var reason := _persistent_capture_refusal()
	if not reason.is_empty(): return {"ok":false,"error":reason}
	if saved.is_empty() or saved.identity != target.get("identity",{}) \
			or int(request.get("serial",0)) < 1 or not _persistent_candidate.is_empty() \
			or int(request.expected_generation) != _world_generation:
		return {"ok":false,"error":"Resident host, serial or active generation is stale."}
	var retained: CyberMicroScenarioHost = saved.host
	reason = retained.persistent_resident_refusal(str(target.identity.get("authored_source_sha256","")))
	if not reason.is_empty(): return {"ok":false,"error":reason}
	var switched: Dictionary = bridge.resident_activate(_world,target,source,str(request.operation_id))
	if not switched.get("ok",false): return switched
	# All fallible admission precedes the native no-fail swap. The remaining
	# host publication uses only already retained, validated actor-free values.
	_persistent_remember_host(switched.source_receipt)
	_scenario_host = retained
	_scenario_host.persistent_resume_resident(_world,switched.target_receipt)
	_lab_profile = saved.lab_profile
	_lab_profile_hash = saved.lab_profile_hash
	_workbench_extent = saved.workbench_extent
	_native_worker_request = int(saved.native_worker_request)
	_scheduler_thread_capacity_hint = int(_world.get_worker_threads())
	_mutex.lock()
	_persistent_hot_handoff = {}
	_world_generation += 1
	_persistent_mode = true
	_micro_active = true
	_lab_active = true
	_water_lab_active = false
	_simulation_failed = false
	_scenario_request_serial = int(request.serial)
	_scenario_request_applied = true
	_view_origin = saved.view_origin; _view_size = saved.view_size
	_horizontal_buffer = saved.horizontal_buffer; _vertical_buffer = saved.vertical_buffer
	_simulation_window_enabled = saved.simulation_window_enabled
	_cadence_lod_enabled = saved.cadence_lod_enabled
	_liquid_surface_adhesion_enabled = saved.liquid_surface_adhesion_enabled
	_pending_emissions.clear(); _pending_cell_emissions.clear()
	_paint_epoch += 1
	_invalidate_art_locked("Persistent resident World activated")
	_workbench_result = {}; _workbench_consumed_sample = {}; _workbench_display = {}
	_workbench_completed_sample = -1; _workbench_prepared_sample = -1
	_workbench_refusal = ""; _world_change_inflight = false
	# The native coupling bundle retains its original actor-free session/epoch.
	# Main's new install serial acknowledges ownership; it is not a new body
	# session. Restore the matching copied sample before the next owner turn.
	_workbench_sample = saved.workbench_sample.duplicate(true)
	_rigid_body_epoch = int(saved.rigid_body_epoch)
	_rigid_body_states = PackedFloat32Array()
	_prepared_frame_hold = {}; _prepared_frame_serial = 0
	_mutex.unlock()
	_lab_schedule.clear(); _lab_inputs.clear(); _micro_capture = {}
	_water_recipe.clear()
	_snapshot_world_revision = -1
	_snapshot_hard_surface_revision = -1
	_snapshot_hard_surface_epoch = -1
	_snapshot_hard_surface_rectangles_valid = false
	_snapshot_hard_surface_chunk_rectangles_valid = false
	_last_render_snapshot_usec = -DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
	_liquid_policy_receipt_generation = -1
	_lab_status = "Persistent area activated from resident native World"
	_persistent_hot_activations += 1
	_publish_snapshot(0.0,true,_render_snapshot_interval_usec,false,_rigid_body_states,_rigid_body_epoch)
	switched.merge({"committed":true,"world_generation":_world_generation,
		"mutation_generation":int(_world.revision),"tick":int(_world.tick_index),"serial":int(request.serial),
		"hot_activations":_persistent_hot_activations})
	return switched

func _persistent_retire_candidate() -> void:
	if not _persistent_candidate.is_empty():
		_persistent_candidate.bridge.discard_liquid_world(_world,int(_persistent_candidate.token))
		_persistent_candidate = {}
	_mutex.lock()
	_persistent_prepared_info = {}
	_mutex.unlock()

# Called at the start of an exclusive owner turn, before any native mutation.
# A commit returns its frozen ordinary install command to the normal ACK path.
func _consume_persistent_request() -> Dictionary:
	_mutex.lock()
	var request := _persistent_request.duplicate(true)
	_mutex.unlock()
	if request.is_empty() or _persistent_commit_token != 0: return {}
	var token := int(request.token)
	var kind := str(request.kind)
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var result := {}
	var error := ""
	match kind:
		"begin":
			if _scenario_host.active() or _workbench_extent != Vector2i.ZERO:
				error = "Bootstrap cannot retire an installed authored area."
				_mutex.lock()
				_persistent_lease = false
				_persistent_operation_id = ""
				_mutex.unlock()
			else: result = {"owner_fence":_persistent_owner_fence(),"bootstrap":true}
		"capture", "freeze":
			error = _persistent_capture_refusal()
			if error.is_empty():
				var start := Time.get_ticks_usec()
				if kind == "freeze":
					result = {"world_generation":_world_generation,"mutation_generation":int(_world.revision),
						"authoring_generation":_authoring_generation,"tick":int(_world.tick_index),
						"freeze_us":Time.get_ticks_usec()-start,"owner_fence":_persistent_owner_fence(false)}
				else:
					var capsule: Dictionary = bridge.capture_workbench_continuation(_world)
					if capsule.is_empty(): error = bridge.get_last_error()
					else:
						result = {"capsule":capsule,"world_generation":_world_generation,
							"mutation_generation":int(_world.revision),"authoring_generation":_authoring_generation,
							"tick":int(capsule.completed_tick),"physical_hash":capsule.physical_hash,
							"capture_us":Time.get_ticks_usec()-start,"owner_fence":_persistent_owner_fence()}
			if not error.is_empty():
				_mutex.lock()
				_persistent_lease = false
				_persistent_operation_id = ""
				_mutex.unlock()
		"resident_bind":
			error = _persistent_capture_refusal()
			if error.is_empty():
				result = bridge.resident_admit(_world,request.get("identity",{}))
				if result.get("ok",false): _persistent_remember_host(result.receipt)
				else: error = str(result.get("error",bridge.get_last_error()))
		"resident_status":
			result = bridge.resident_status(_world)
			if not result.get("ok",false): error = str(result.get("error",bridge.get_last_error()))
			result["owner_fence"] = _persistent_owner_fence(false)
		"activate_resident":
			result = _persistent_activate_resident(bridge,request)
			if not result.get("ok",false): error = str(result.get("error","Resident activation refused."))
		"resident_capture", "resident_advance", "resident_release":
			var receipt: Dictionary = request.get("receipt",{})
			if not _persistent_lease and bool(receipt.get("active",false)):
				error = "Active resident capture requires an exclusive owner lease."
			elif kind == "resident_capture":
				var capture_started := Time.get_ticks_usec()
				result = bridge.resident_capture(_world,receipt)
				result["capture_us"] = Time.get_ticks_usec()-capture_started
			elif kind == "resident_advance":
				result = bridge.resident_advance(_world,receipt,int(request.get("max_ticks",1)),int(request.get("max_us",8000)))
				if result.get("ok",false): result["current_tick"] = int(result.completed_tick)
			else:
				result = bridge.resident_release(_world,receipt)
				if result.get("ok",false): _persistent_resident_hosts.erase(int(receipt.get("handle",0)))
			if error.is_empty() and not result.get("ok",false): error = str(result.get("error",bridge.get_last_error()))
		"resident_clear_active":
			var before: Dictionary = bridge.resident_status(_world)
			result = bridge.resident_clear_active(_world,request.get("receipt",before.get("active",{})))
			if result.get("ok",false): _persistent_resident_hosts.erase(int(before.get("active",{}).get("handle",0)))
			else: error = str(result.get("error",bridge.get_last_error()))
		"advance_active":
			error = _persistent_capture_refusal()
			var requested_ticks := int(request.get("max_ticks",1))
			var requested_us := int(request.get("max_us",8000))
			if requested_ticks<1 or requested_ticks>32 or requested_us<1 or requested_us>100000:
				error = "Active continuation slice exceeds the native tick/time budget."
			if error.is_empty():
				var first_tick := int(_world.tick_index)
				var started := Time.get_ticks_usec()
				var completed := 0
				while completed<requested_ticks and (completed==0 or Time.get_ticks_usec()-started<requested_us):
					if not _scenario_host.advance():
						error = _scenario_host.last_error
						break
					completed += 1
				result = {"ok":error.is_empty(),"completed_ticks":completed,"start_tick":first_tick,
					"end_tick":int(_world.tick_index),"current_tick":int(_world.tick_index),"tick":int(_world.tick_index),
					"mutation_generation":int(_world.revision),"native_step_us":Time.get_ticks_usec()-started,
					"world_generation":_world_generation}
				var residents: Dictionary = bridge.resident_status(_world)
				result["receipt"] = residents.get("active",{})
				if not error.is_empty(): _simulation_failed = true
				_snapshot_world_revision = -1
				_publish_snapshot(0.0,true,_render_snapshot_interval_usec,false,_rigid_body_states,_rigid_body_epoch)
		"status":
			_mutex.lock()
			result = _persistent_prepared_info.duplicate(true)
			if result.is_empty(): result = {"prepared":false,"operation_id":_persistent_operation_id,
				"error":_persistent_refusal}
			_mutex.unlock()
			result["owner_fence"] = _persistent_owner_fence()
		"advance", "capture_prepared", "commit":
			if _persistent_candidate.is_empty(): error = "No prepared area continuation."
			elif kind == "advance":
				result = _persistent_candidate.bridge.advance_workbench_continuation(_world,
					int(_persistent_candidate.token),int(request.get("max_ticks",32)),int(request.get("max_us",100000)))
				if not result.get("ok",false):
					error = str(result.get("error","Native catch-up refused."))
					_persistent_retire_candidate()
					_persistent_publish_refusal(error)
			elif kind == "capture_prepared":
				var capsule: Dictionary = _persistent_candidate.bridge.capture_prepared_workbench_continuation(
					_world,int(_persistent_candidate.token))
				if capsule.is_empty(): error = _persistent_candidate.bridge.get_last_error()
				else: result = {"capsule":capsule,"world_generation":_world_generation+1,
					"mutation_generation":int(capsule.completed_tick),"tick":int(capsule.completed_tick),
					"physical_hash":capsule.physical_hash}
			else:
				var command: Dictionary = _persistent_candidate.command.duplicate(true)
				command["_prepared_persistent_commit"] = true
				_persistent_commit_token = token
				return command
		"discard":
			_persistent_retire_candidate()
			_persistent_publish_refusal("Persistent continuation cancelled; the previous area is retained.")
			result = {"discarded":true}
		"release":
			if not _persistent_candidate.is_empty(): error = "Discard or commit the prepared area before releasing its lease."
			else:
				_mutex.lock()
				_persistent_lease = false
				_persistent_operation_id = ""
				_persistent_hot_handoff = {}
				_mutex.unlock()
				result = {"released":true}
	_persistent_finish(token,result,error)
	return {}

func _persistent_publish_refusal(reason: String) -> void:
	_scenario_request_applied = false
	_lab_status = reason
	_mutex.lock()
	_world_change_inflight = false
	_mutex.unlock()
	_publish_snapshot(0.0,true,_render_snapshot_interval_usec,false,_rigid_body_states,_rigid_body_epoch)

# These checks deliberately do not compare tick/revision: ordinary simulation
# after the capture boundary is not part of this authored material baseline.
func _material_capture_error_locked(request: Dictionary) -> String:
	if not _running: return "Native owner stopped during material capture."
	if _simulation_failed: return "Native owner failed during material capture."
	if Time.get_ticks_usec() > int(request.deadline): return "Material capture timed out; previous authoring history is retained."
	if int(request.generation) != _world_generation or int(request.owner_revision) != _lab_request_revision \
			or int(request.authoring_generation) != _authoring_generation:
		return "The session or World changed during material capture."
	if _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty():
		return "The native canvas is changing."
	if _workbench_extent != request.extent: return "The native canvas extent changed."
	return ""

func material_capture_request(expected_generation: int, capacity_bytes: int = MATERIAL_CAPTURE_MAX_BYTES) -> Dictionary:
	_mutex.lock()
	var reason := ""
	if _persistent_lease: reason = "The area continuation owner is frozen."
	elif not _running or _workbench_extent == Vector2i.ZERO: reason = "The native Workbench is not ready."
	elif _simulation_failed: reason = "The native owner failed."
	elif expected_generation != _world_generation: reason = "Stale session/World generation; retry with the current canvas."
	elif _material_capture_holds_slot_locked(): reason = "A material capture is already pending."
	elif _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked():
		reason = "Wait for pending paint/agent edits and their native completion receipts."
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty():
		reason = "Wait for the native canvas transaction."
	elif not _workbench_refusal.is_empty(): reason = _workbench_refusal
	elif capacity_bytes < _workbench_extent.x*_workbench_extent.y*2 or capacity_bytes > MATERIAL_CAPTURE_MAX_BYTES:
		reason = "Insufficient or unsupported material staging capacity (maximum 8 MiB)."
	if reason.is_empty():
		_material_capture_sequence += 1
		_material_capture_request = {"token":_material_capture_sequence,"generation":_world_generation,
			"owner_revision":_lab_request_revision,"authoring_generation":_authoring_generation,
			"extent":_workbench_extent,"deadline":Time.get_ticks_usec()+MATERIAL_CAPTURE_TIMEOUT_USEC}
	var token := _material_capture_sequence
	_mutex.unlock()
	return {"ok":true,"token":token} if reason.is_empty() else {"ok":false,"reason":reason}

func material_capture_poll(token: int) -> Dictionary:
	_mutex.lock()
	var result := {}
	if _material_capture_request.is_empty() or token != int(_material_capture_request.token):
		result = {"ok":false,"error":"Material capture was cancelled or superseded."}
	else:
		var error := _material_capture_error_locked(_material_capture_request)
		if not error.is_empty(): result = {"ok":false,"error":error}
		elif not _material_capture_result.is_empty(): result = _material_capture_result.duplicate(false)
	_mutex.unlock()
	return result

# The caller performs its already-staged authoring dictionary swap immediately
# after this acknowledgement, in the same main-thread turn (no await/yield).
# No failure-prone work or native mutation belongs after the acknowledgement.
func material_capture_finish(token: int, commit: bool = false) -> Dictionary:
	_mutex.lock()
	var reason := ""
	if _material_capture_request.is_empty() or token != int(_material_capture_request.token):
		reason = "Material capture token is stale."
	else:
		if commit:
			reason = _material_capture_error_locked(_material_capture_request)
			if reason.is_empty() and not bool(_material_capture_result.get("ok",false)):
				reason = "No complete validated native capture is available."
			if reason.is_empty():
				_authoring_generation += 1
				_paint_epoch += 1
				_invalidate_art_locked("Authoring history flattened")
		_material_capture_request = {}
		_material_capture_result = {}
	var generation := _authoring_generation
	_mutex.unlock()
	return {"ok":reason.is_empty(),"reason":reason,"authoring_generation":generation}

func material_capture_cancel(token: int) -> void:
	material_capture_finish(token,false)

func _consume_material_capture() -> void:
	_mutex.lock()
	if _material_capture_request.is_empty() or not _material_capture_result.is_empty():
		_mutex.unlock()
		return
	var request := _material_capture_request.duplicate(false)
	_material_capture_inflight = true
	var error := _material_capture_error_locked(request)
	_mutex.unlock()
	var result := {"ok":false,"error":error}
	if error.is_empty():
		var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge") if ClassDB.class_exists(&"CyberDemoBridge") else null
		if bridge == null or not bridge.has_method(&"capture_material_baseline"):
			result.error = "Native runtime lacks material baseline capture; rebuild the source-matched extension."
		else:
			var boundary_usec := Time.get_ticks_usec()
			result = bridge.capture_material_baseline(_world)
			result.native_boundary_usec = Time.get_ticks_usec()-boundary_usec
			result.request_token = int(request.token)
			result.generation = int(request.generation)
			result.authoring_generation = int(request.authoring_generation)
	_mutex.lock()
	_material_capture_inflight = false
	# A timeout/cancel/replacement may arrive while the bounded copy runs. Its
	# late completion cannot revive a retired token or publish into a new start.
	if not _material_capture_request.is_empty() and int(_material_capture_request.token) == int(request.token):
		error = _material_capture_error_locked(request)
		_material_capture_result = result if error.is_empty() else {"ok":false,"error":error}
	_mutex.unlock()

func _invalidate_art_locked(reason: String) -> void:
	_art_epoch += 1
	if not _art_pending.is_empty():
		# A completed executing prefix must never be replaced by cancellation.
		if _art_result.is_empty():
			_art_result = {"status":"cancelled","reason":reason,"readback":[],
				"requested":_art_pending.points.size()/2,"changed":0,"unchanged":0,
				"checked":0,"excluded":0,"refused":0,"confirmed":0}
		_art_pending.clear()


func queue_emit_disc(
	world_x: int,
	world_y: int,
	radius: int,
	material_id: int,
	emission_flags: int = CyberCellWorld.EMISSION_FLAG_NONE
) -> bool:
	# Material and emission flags share the fourth integer so the command stays a
	# compact value type. UI/tool slots never enter this simulation-facing command.
	var packed_flags: int = emission_flags << EMISSION_FLAGS_SHIFT
	var packed_material: int = (material_id & EMISSION_MATERIAL_MASK) | packed_flags
	var emission_command: Vector4i = Vector4i(world_x, world_y, radius, packed_material)
	_mutex.lock()
	if _persistent_lease or _paint_holds_slot_locked() or _art_holds_slot_locked() or _material_capture_holds_slot_locked():
		_mutex.unlock()
		return false
	if _workbench_extent != Vector2i.ZERO and (_world_change_inflight or _reset_requested or not _lab_request.is_empty()):
		_mutex.unlock()
		return false
	if not _prepared_physical_publication.is_empty() \
		or not _lab_request.get("controlled_liquid_setup",{}).get("physical_owner",{}).is_empty():
		_mutex.unlock()
		return false
	if _published_snapshot != null and _published_snapshot.simulation_failed:
		_mutex.unlock()
		return false
	if (_published_snapshot != null
		and _published_snapshot.lab_context.get("water_active",false)):
		_mutex.unlock()
		return false
	if _pending_emissions.is_empty() or _pending_emissions.back() != emission_command:
		if _pending_emissions.size()+_m4_emissions_inflight >= MAX_PENDING_BRUSH_COMMANDS:
			_mutex.unlock()
			return false
		_pending_emissions.append(emission_command)
	_mutex.unlock()
	return true


func art_state() -> Dictionary:
	_mutex.lock()
	var result := {"epoch":_art_epoch,"executing":_art_inflight,"queued":not _art_pending.is_empty(),"receipt_ready":not _art_result.is_empty(),
		"paint_busy":_paint_holds_slot_locked(),"legacy_busy":_legacy_edits_pending_locked(),"transition_busy":_world_change_inflight,
		"flatten_busy":_material_capture_holds_slot_locked()}
	_mutex.unlock()
	return result

func art_stop() -> Dictionary:
	_mutex.lock()
	_invalidate_art_locked("Human Stop")
	var result := {"epoch":_art_epoch,"acknowledged":not _art_inflight}
	_mutex.unlock()
	return result

func art_take_result() -> Dictionary:
	_mutex.lock()
	var result := _art_result
	_art_result = {}
	_mutex.unlock()
	return result

const ART_PALETTE = preload("res://scripts/workbench_setup.gd").MATERIALS

func art_queue(points: PackedInt32Array, material: int, scope: Rect2i, protected: Array, epoch: int, allowed: Array = [0,58], approval: Dictionary = {}) -> Dictionary:
	if points.is_empty() or points.size()%2 != 0 or points.size()/2 > MAX_BRUSH_FOOTPRINT_CELLS or material not in ART_PALETTE or material not in allowed:
		return {"status":"refused","reason":"Invalid native chunk","requested":points.size()/2,
			"changed":0,"unchanged":0,"checked":0,"excluded":0,"refused":points.size()/2,"confirmed":0}
	_mutex.lock()
	var reason := ""
	var retryable := false
	if _persistent_lease: reason = "The area continuation owner is frozen."
	elif epoch != _art_epoch: reason = "Batch stopped or canvas replaced"
	elif _material_capture_holds_slot_locked(): reason = "Wait for material capture and baseline adoption."
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty() or _workbench_extent == Vector2i.ZERO: reason = "Canvas changing"
	elif _simulation_failed: reason = "Native simulation failed"
	elif not _workbench_refusal.is_empty(): reason = _workbench_refusal
	elif _art_holds_slot_locked(): reason = "Native chunk busy"
	elif _paint_holds_slot_locked():
		reason = "Wait for the human paint acknowledgement."
		retryable = true
	elif _legacy_edits_pending_locked():
		reason = "Wait for the previous brush command."
		retryable = true
	if reason.is_empty() and not approval.is_empty():
		if not approval.get("source") is Dictionary or not approval.get("allow_destructive") is bool:
			reason = "Invalid approved construction fence."
		elif not _paused: reason = "Approved construction requires a paused World."
		else:
			var source: Dictionary = approval.source
			for key: String in ["generation","revision","tick","authoring_generation"]:
				var actual := _authoring_generation if key == "authoring_generation" else int(_paint_context.get(key,-1))
				if not source.get(key) is int or int(source[key]) != actual:
					reason = "Approved native source changed; inspect and approve a fresh preview."
					break
	if reason.is_empty():
		_art_pending = {"points":points.duplicate(),"material":material,"scope":scope,"protected":protected.duplicate(),"epoch":epoch,
			"generation":_world_generation,"settings_revision":_construction_settings_revision,"approval":approval.duplicate(true)}
	_mutex.unlock()
	return {"status":"queued"} if reason.is_empty() else {"status":"refused","reason":reason,
		"requested":points.size()/2,"changed":0,"unchanged":0,"checked":0,"excluded":0,
		"refused":points.size()/2,"confirmed":0,"retryable":retryable}

func _consume_art() -> void:
	if _m4_edits_fenced() and not _simulation_failed: return
	_mutex.lock()
	var command: Dictionary = _art_pending
	_art_pending = {}
	if command.is_empty():
		_mutex.unlock()
		return
	_art_inflight = true
	var failure := ""
	if int(command.epoch) != _art_epoch: failure = "Batch stopped or canvas replaced"
	elif int(command.generation) != _world_generation: failure = "Native World was replaced"
	elif int(command.settings_revision) != _construction_settings_revision: failure = "Construction settings changed"
	elif _simulation_failed: failure = "Native simulation failed"
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty(): failure = "Canvas changing"
	elif _workbench_extent == Vector2i.ZERO: failure = "Workbench World was replaced"
	elif not _workbench_refusal.is_empty(): failure = _workbench_refusal
	_mutex.unlock()
	var rows: Array = []
	var changed := 0
	var unchanged := 0
	var checked := 0
	var excluded := 0
	var refused := 0
	var confirmed := 0
	var points: PackedInt32Array = command.points
	var world_bounds := Rect2i(Vector2i.ZERO,_workbench_extent)
	# The exclusive owner captures the actual source before this chunk writes.
	# History must not infer a previous revision from the changed-cell count.
	var before_source := {"generation":_world_generation,"revision":int(_world.revision),
		"tick":int(_world.tick_index),"authoring_generation":_authoring_generation}
	var approval: Dictionary = command.get("approval",{})
	if failure.is_empty() and not approval.is_empty():
		if not _paused: failure = "Approved construction requires a paused World."
		elif approval.get("source",{}) != before_source:
			failure = "Approved source changed before native execution; no stale chunk applied."
	if failure.is_empty() and _water_lab_active: failure = "Controlled Water experiments do not admit drawing edits"
	if failure.is_empty() and _micro_active and not _scenario_host.allows_tool("erase" if int(command.material)==0 else "paint"):
		failure = "The installed scenario does not allow this drawing tool"
	# Read only on this exclusive World owner. A stale GDExtension must refuse
	# before mutation; material_at includes transient bodies and is not a fallback.
	if failure.is_empty() and (not _world.has_method("stored_material_at") or not _world.has_method("rigid_body_id_at")):
		failure = "Native runtime lacks stored-material readback. Install the source-matched Workbench native library and restart."
	if not failure.is_empty(): refused = points.size()/2
	for i: int in range(0,points.size(),2):
		if not failure.is_empty(): break
		checked += 1
		var x: int = points[i]
		var y: int = points[i+1]
		var point := Vector2i(x,y)
		var blocked: bool = not world_bounds.has_point(point) or not command.scope.has_point(point)
		for guard: Rect2i in command.protected: blocked = blocked or guard.has_point(point)
		if blocked:
			excluded += 1
			continue
		# Empty under a body is still protected; never erase through its mask.
		if int(_world.rigid_body_id_at(x,y)) != 0:
			excluded += 1
			continue
		var before: int = _world.stored_material_at(x,y)
		if not approval.is_empty() and not bool(approval.get("allow_destructive",false)) and before != 0 and before != int(command.material):
			refused += 1
			failure = "Approved construction does not permit replacing occupied material."
			break
		if before not in [0,58]:
			excluded += 1
			continue
		if before != int(command.material): _world.emit_disc(x,y,0,int(command.material))
		var actual: int = _world.stored_material_at(x,y)
		rows.append([x,y,before,actual])
		if actual != before: changed += 1
		if actual != int(command.material):
			refused += 1
			failure = "Native write did not produce requested material"
			break
		confirmed += 1
		if actual == before: unchanged += 1
	_mutex.lock()
	_art_inflight = false
	# Publish the next caller's source fence atomically with the art receipt.
	# A human operation may be admitted immediately when that receipt is consumed.
	_paint_context.generation = _world_generation
	_paint_context.revision = int(_world.revision)
	_paint_context.tick = int(_world.tick_index)
	_paint_context.extent = _workbench_extent
	_art_result = {"status":"completed" if failure.is_empty() else ("partial" if confirmed>0 or changed>0 else "refused"),
		"reason":failure,"requested":points.size()/2,"checked":checked,"backend":_world.get_class(),
		"changed":changed,"unchanged":unchanged,"excluded":excluded,"refused":refused,"confirmed":confirmed,
		"readback":rows,"before_source":before_source,
		"generation":_world_generation,"revision":int(_world.revision),"tick":int(_world.tick_index),
		"authoring_generation":_authoring_generation}
	_mutex.unlock()

func queue_emit_cells(
	points: PackedInt32Array,
	material_id: int,
	emission_flags: int = CyberCellWorld.EMISSION_FLAG_NONE
) -> bool:
	if points.is_empty() or (points.size() & 1) != 0:
		return false
	if points.size() / 2 > MAX_BRUSH_FOOTPRINT_CELLS:
		return false
	var packed_flags: int = emission_flags << EMISSION_FLAGS_SHIFT
	var packed_material: int = (material_id & EMISSION_MATERIAL_MASK) | packed_flags
	var command: Dictionary = {
		"points": points.duplicate(),
		"packed_material": packed_material,
	}
	_mutex.lock()
	if _persistent_lease or _paint_holds_slot_locked() or _art_holds_slot_locked() or _material_capture_holds_slot_locked():
		_mutex.unlock()
		return false
	if _workbench_extent != Vector2i.ZERO and (_world_change_inflight or _reset_requested or not _lab_request.is_empty()):
		_mutex.unlock()
		return false
	if not _prepared_physical_publication.is_empty() \
		or not _lab_request.get("controlled_liquid_setup",{}).get("physical_owner",{}).is_empty():
		_mutex.unlock()
		return false
	if _published_snapshot != null and _published_snapshot.simulation_failed:
		_mutex.unlock()
		return false
	if (_published_snapshot != null
		and _published_snapshot.lab_context.get("water_active",false)):
		_mutex.unlock()
		return false
	if not _pending_cell_emissions.is_empty():
		var last_command: Dictionary = _pending_cell_emissions.back()
		if (
			int(last_command.get("packed_material", -1)) == packed_material
			and last_command.get("points", PackedInt32Array()) == points
		):
			_mutex.unlock()
			return true
	if _pending_cell_emissions.size()+_m4_cells_inflight >= MAX_PENDING_BRUSH_COMMANDS:
		_mutex.unlock()
		return false
	_pending_cell_emissions.append(command)
	_mutex.unlock()
	return true


func paint_materials() -> PackedInt32Array:
	return _paint_materials.duplicate()


func paint_state() -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _paint_context.duplicate()
	result.merge(_paint_progress, true)
	result.epoch = _paint_epoch
	result.busy = _paint_holds_slot_locked()
	result.executing = _paint_inflight or (_paint_busy and _paint_pending.is_empty())
	result.queued = not _paint_pending.is_empty()
	result.receipt_ready = not _paint_result.is_empty()
	result.result_operation_id = int(_paint_result.get("operation_id",0))
	result.art_busy = _art_holds_slot_locked()
	result.legacy_busy = _legacy_edits_pending_locked()
	result.transition_busy = _world_change_inflight
	result.flatten_busy = _material_capture_holds_slot_locked()
	result.authoring_generation = _authoring_generation
	_mutex.unlock()
	return result


func paint_queue(request: Dictionary) -> Dictionary:
	var candidate: Dictionary = request.duplicate(false)
	if candidate.has("rect") and not candidate.has("region"):
		candidate.region = candidate.rect
	var reason: String = PaintEditorExecutor.request_error(candidate)
	if not reason.is_empty(): return {"status":"refused","reason":reason}
	_mutex.lock()
	if _persistent_lease: reason = "The area continuation owner is frozen."
	elif not _running or _workbench_extent == Vector2i.ZERO: reason = "The native Workbench is not ready."
	elif _simulation_failed: reason = "The native simulation failed."
	elif _material_capture_holds_slot_locked(): reason = "Wait for material capture and baseline adoption."
	elif not _paused: reason = "Pause the simulation before authoring."
	elif _paint_holds_slot_locked(): reason = "Wait for the current paint acknowledgement."
	elif _art_holds_slot_locked(): reason = "Wait for the agent drawing acknowledgement."
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty(): reason = "The canvas is changing."
	elif not _workbench_refusal.is_empty(): reason = _workbench_refusal
	elif _legacy_edits_pending_locked(): reason = "Wait for the previous brush command."
	elif int(candidate.get("expected_authoring_generation",1)) != _authoring_generation:
		reason = "The authored baseline changed; discard this old paint request."
	elif int(candidate.expected_generation) != int(_paint_context.generation) \
		or int(candidate.expected_revision) != int(_paint_context.revision) \
		or int(candidate.expected_tick) != int(_paint_context.tick): reason = "The native source changed; retry with the current canvas."
	if reason.is_empty():
		_paint_sequence += 1
		candidate = candidate.duplicate(true)
		candidate.operation_id = _paint_sequence
		candidate._epoch = _paint_epoch
		candidate._settings_revision = _construction_settings_revision
		_paint_pending = candidate
		_paint_busy = true
		_paint_progress = {"status":"queued","operation_id":_paint_sequence,"checked":0,"applied":0}
	var operation_id: int = _paint_sequence
	_mutex.unlock()
	return {"status":"queued","operation_id":operation_id} if reason.is_empty() else {"status":"refused","reason":reason}


func paint_take_result() -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _paint_result
	_paint_result = {}
	_mutex.unlock()
	return result


func paint_stop() -> Dictionary:
	_mutex.lock()
	_paint_epoch += 1
	# The worker retires both pending and active work, preserving a truthful
	# receipt. An executing finite slice finishes before Stop is acknowledged.
	var result := {"epoch":_paint_epoch,"acknowledged":not _paint_busy}
	_mutex.unlock()
	return result


func _consume_paint(local_paused: bool) -> void:
	# This method runs only on the existing exclusive simulation thread, after
	# ordinary emissions/ticks. No caller can read or own the mutable World.
	if _m4_edits_fenced() and not _simulation_failed: return
	_mutex.lock()
	var context := {"epoch":_paint_epoch,"generation":_world_generation,
		"revision":int(_world.revision),"tick":int(_world.tick_index),
		"authoring_generation":_authoring_generation,
		"paused":local_paused and _paused,"extent":_workbench_extent,
		"settings_revision":_construction_settings_revision,"error":"",
		"paint_allowed":not _micro_active or _scenario_host.allows_tool("paint"),
		"erase_allowed":not _micro_active or _scenario_host.allows_tool("erase")}
	if _simulation_failed: context.error = "The native simulation failed."
	elif _water_lab_active: context.error = "Controlled Water experiments do not admit construction edits."
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty(): context.error = "The canvas is changing."
	elif _workbench_extent == Vector2i.ZERO: context.error = "The Workbench World was replaced."
	elif not _workbench_refusal.is_empty(): context.error = _workbench_refusal
	_paint_context = context.duplicate()
	var candidate: Dictionary = _paint_pending
	_paint_pending = {}
	var active: bool = _paint_busy
	_paint_inflight = active
	_mutex.unlock()
	if not active: return
	if not candidate.is_empty():
		_paint_owner = PaintEditorExecutor.new()
		_paint_owner.begin(candidate, _workbench_extent, _paint_materials)
	var receipt: Dictionary = _paint_owner.step(_world, context)
	var progress: Dictionary = _paint_owner.progress()
	_mutex.lock()
	_paint_inflight = false
	_paint_progress = progress
	_paint_context.revision = int(_world.revision)
	_paint_context.tick = int(_world.tick_index)
	if not receipt.is_empty():
		_paint_result = receipt
		_paint_busy = false
		_paint_owner = null
	_mutex.unlock()


func queue_paint(
	world_x: int,
	world_y: int,
	radius: int,
	material_id: int,
	emission_flags: int = CyberCellWorld.EMISSION_FLAG_NONE
) -> void:
	# Retain the prototype paint interface while equipment, enemies, and world
	# spawners can target the generic emission command directly.
	queue_emit_disc(world_x, world_y, radius, material_id, emission_flags)


func queue_reset(
	spawn_position: Vector2,
	sampled_character_enabled: bool = true,
	runtime_enclosure_recovery_enabled: bool = true
) -> void:
	_mutex.lock()
	if _persistent_lease:
		_mutex.unlock()
		return
	_material_audition.refuse_pending("Canvas reset retired the pending material configuration.","scene_command")
	_lab_request_revision += 1
	_paint_epoch += 1
	_invalidate_art_locked("Canvas reset")
	_reset_requested = true
	_reset_spawn = spawn_position
	_reset_sampled_character_enabled = sampled_character_enabled
	_reset_runtime_enclosure_recovery_enabled = runtime_enclosure_recovery_enabled
	_reset_actor_definitions = []
	_reset_actor_prototype_request = false
	# Preserve any overwritten actor receipt for owner-side cancellation. Ordinary
	# resets still replace the single pending reset, without orphaning its caller.
	_pending_emissions.clear()
	_pending_cell_emissions.clear()
	_pending_physical_effects.clear()
	_cancel_physical_usables_locked()
	_physical_usable_frame.clear()
	_mutex.unlock()


func _material_audition_error_locked() -> String:
	if _persistent_mode or _persistent_lease:
		return "Persistent areas retain the default material laws. Open the ordinary Workbench to audition a profile."
	if not _running: return "The native owner is stopped."
	if _simulation_failed: return "The native World has failed; restart the session."
	if _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty():
		return "The current scene is changing; wait for its native acknowledgement."
	if _workbench_extent == Vector2i.ZERO: return "Current-scene audition requires an ordinary Workbench canvas."
	return ""

func material_audition_state() -> Dictionary:
	_mutex.lock()
	_material_audition.enabled = true
	var result: Dictionary = _material_audition.state(_material_audition_error_locked())
	_mutex.unlock()
	return result

func material_audition_request(request: Dictionary) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _material_audition.request(request,_material_audition_error_locked())
	_mutex.unlock()
	return result

func material_audition_poll(request_id: String) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _material_audition.poll(request_id)
	_mutex.unlock()
	return result

func material_audition_cancel(request_id: String) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _material_audition.cancel(request_id)
	_mutex.unlock()
	return result

func _consume_material_audition() -> void:
	# No independent scheduling or World ownership. The optional mailbox is
	# serviced at an existing between-tick boundary, including paused turns.
	_mutex.lock()
	_material_audition.consume(_world,_world_generation,_material_audition_error_locked())
	_mutex.unlock()


func queue_player_environment_profile(profile: Dictionary) -> bool:
	var resolved: Dictionary = PlayerEnvironmentProfiles.resolve(profile)
	if not resolved.get("ok", false):
		return false
	_mutex.lock()
	if _persistent_lease:
		_mutex.unlock()
		return false
	_construction_settings_revision += 1
	_pending_player_environment_profile = resolved.profile.duplicate(true)
	# PENV tuning remains fresh-reset only. The presentation owner follows this
	# with the current TEST-UX/PCHAR-aware reset path so tool state and player
	# representation/recovery selection remain separate.
	_paused = true
	_mutex.unlock()
	return true


func take_latest_snapshot(after_serial: int) -> CyberSimulationSnapshot:
	_mutex.lock()
	var result: CyberSimulationSnapshot = _published_snapshot
	if result != null and result.serial <= after_serial:
		result = null
	_mutex.unlock()
	return result


func physics_publication_mode() -> String:
	_mutex.lock()
	var result: String = "combined" if _combined_physics_publication else "early"
	_mutex.unlock()
	return result


func take_latest_physics_snapshot() -> CyberSimulationSnapshot:
	_mutex.lock()
	# Null is a real retirement/missing-publication fence. Never recover a
	# retired physical owner by falling back to its old graphical snapshot.
	var result: CyberSimulationSnapshot = _published_physics_snapshot
	if _combined_physics_publication and result != null:
		result = _published_snapshot
	_mutex.unlock()
	return result


func try_read_physics_mailbox() -> Dictionary:
	# Bounded native-rendezvous experiment. No live World reads, payload copies,
	# blocking mutex acquisition or retirement fallback are allowed here.
	if not _mutex.try_lock(): return {"status":"contended"}
	var result: Dictionary = {"status":"retired"}
	if _running and _published_physics_snapshot != null:
		if _paused or _reset_requested or _world_change_inflight or not _lab_request.is_empty() \
				or not _prepared_physical_publication.is_empty() \
				or not _prepared_physical_frame_hold.is_empty():
			result = {"status":"transition"}
		else:
			result = {"status":"active", "epoch":_workbench_sample.get("epoch", -1),
				"session":_workbench_sample.get("session", -1),
				"snapshot":_published_snapshot if _combined_physics_publication else _published_physics_snapshot}
	_mutex.unlock()
	return result


func acknowledge_render_snapshot(render_snapshot_serial: int) -> void:
	if render_snapshot_serial <= 0:
		return
	_mutex.lock()
	if _published_snapshot != null and render_snapshot_serial <= _published_snapshot.render_snapshot_serial:
		_acknowledged_render_snapshot_serial = maxi(_acknowledged_render_snapshot_serial, render_snapshot_serial)
	_mutex.unlock()


func request_render_full_refresh() -> void:
	_mutex.lock()
	_render_full_refresh_requested = true
	_mutex.unlock()


func _m4_edits_fenced() -> bool:
	return _m4_live and (_m4_motion_lease != 0 or bool(_m4_last_frame.get("paused",true)) or not _m4_held.is_empty())

func _apply_emissions(local_emissions: Array, local_cell_emissions: Array) -> void:
	if _m4_edits_fenced():
		# Ownership barriers are normal while bodies are moving. Keep already
		# admitted brush work in order; native void setters cannot report Fence.
		# In-flight counts made admission include these entries, so this cannot
		# grow either ordinary queue past its existing capacity.
		_mutex.lock()
		local_emissions.append_array(_pending_emissions)
		_pending_emissions.assign(local_emissions)
		local_cell_emissions.append_array(_pending_cell_emissions)
		_pending_cell_emissions.assign(local_cell_emissions)
		_m4_emissions_inflight = 0
		_m4_cells_inflight = 0
		_mutex.unlock()
		return
	for emission_command: Vector4i in local_emissions:
		_world.emit_disc(
			emission_command.x,
			emission_command.y,
			emission_command.z,
			emission_command.w & EMISSION_MATERIAL_MASK,
			emission_command.w >> EMISSION_FLAGS_SHIFT
		)
	for emission_batch: Dictionary in local_cell_emissions:
		var points: PackedInt32Array = emission_batch.get("points", PackedInt32Array())
		var packed_material: int = int(emission_batch.get("packed_material", 0))
		for point_index: int in range(0, points.size(), 2):
			_world.emit_disc(
				points[point_index],
				points[point_index + 1],
				0,
				packed_material & EMISSION_MATERIAL_MASK,
				packed_material >> EMISSION_FLAGS_SHIFT
			)

	_consume_art()
	if _m4_live and (not local_emissions.is_empty() or not local_cell_emissions.is_empty()):
		_m4_publish_owner()

func _worker_loop() -> void:
	var next_tick_usec: int = Time.get_ticks_usec()
	var lockstep_hold_start_usec: int = -1
	var lockstep_hold_timed_out: bool = false
	while true:
		_consume_persistent_prefetch()
		var persistent_command := _consume_persistent_request()
		_mutex.lock()
		var persistent_running := _running
		var persistent_holding := _persistent_lease and _lab_request.is_empty() and persistent_command.is_empty()
		_mutex.unlock()
		if not persistent_running:
			_persistent_retire_candidate()
			_retire_prepared_physical_liquid()
			return
		if persistent_holding:
			OS.delay_usec(1000)
			next_tick_usec = Time.get_ticks_usec()
			continue
		if _lockstep_waiting():
			# Bounded non-blocking hold: no latch, no extraction, no tick.
			var hold_now_usec: int = Time.get_ticks_usec()
			if lockstep_hold_start_usec < 0:
				lockstep_hold_start_usec = hold_now_usec
			elif not lockstep_hold_timed_out and hold_now_usec - lockstep_hold_start_usec > _lockstep_hold_timeout_usec:
				lockstep_hold_timed_out = true
				_mutex.lock()
				_lockstep_timeouts += 1
				_mutex.unlock()
			OS.delay_usec(LOCKSTEP_POLL_USEC)
			continue
		if lockstep_hold_start_usec >= 0:
			var held_usec: int = Time.get_ticks_usec() - lockstep_hold_start_usec
			_mutex.lock()
			_lockstep_holds += 1
			_lockstep_hold_usec_total += held_usec
			_lockstep_hold_usec_max = maxi(_lockstep_hold_usec_max, held_usec)
			_mutex.unlock()
			lockstep_hold_start_usec = -1
			lockstep_hold_timed_out = false
		if _m4_service_leased_segments(): continue
		var local_body_publication: int = 0
		var lockstep_ticked: bool = false
		var local_running: bool = false
		var local_paused: bool = false
		var pause_requested_at_entry: bool = false
		var pause_request_serial_at_entry: int = 0
		var native_ticked_this_turn: bool = false
		var coupling_only: bool = false
		var coupling_prepared_usec := -1
		var local_horizontal_input: float = 0.0
		var local_jetpack_active: bool = false
		var local_interest_center: Vector2i = Vector2i.ZERO
		var local_view_origin: Vector2i = Vector2i.ZERO
		var local_view_size: Vector2i = Vector2i.ZERO
		var local_horizontal_buffer: int = 0
		var local_vertical_buffer: int = 0
		var local_window_enabled: bool = true
		var local_cadence_enabled: bool = true
		var local_liquid_adhesion_enabled: bool = true
		var local_render_snapshot_interval_usec: int = DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
		var local_pixel_interval_usec: int = TICK_INTERVAL_USEC
		var local_pixel_target_hz: int = 60
		var local_sample_wake: bool = true
		var local_pause_request: bool = false
		var local_settings_revision: int = 0
		var local_paint_epoch: int = 0
		var local_art_epoch: int = 0
		var local_trace_generation: int = 0
		var local_idle_trace_generation: int = 0
		var local_idle_trace_active: bool = false
		var local_rigid_body_states: PackedFloat32Array = PackedFloat32Array()
		var local_rigid_body_epoch: int = 0
		var local_physical_effects: Array = []
		var local_physical_usables: Array = []
		var local_physical_usable_frame: Dictionary = {}
		var local_m4_completed_interval: bool = false
		var local_workbench_sample: Dictionary = {}
		var local_emissions: Array[Vector4i] = []
		var local_cell_emissions: Array[Dictionary] = []
		var local_reset_requested: bool = false
		var local_reset_spawn: Vector2 = Vector2.ZERO
		var local_reset_sampled_character_enabled: bool = true
		var local_reset_runtime_recovery_enabled: bool = true
		var local_actor_definitions: Array = []
		var local_actor_prototype_request: bool = false
		var local_actor_prototype_serial: int = 0
		var local_player_environment_profile: Dictionary = {}
		var local_lab: Dictionary = {}
		var workbench_serial: int = -1

		_mutex.lock()
		_m4_owner_busy = true
		local_running = _running
		local_paused = _paused
		pause_requested_at_entry = _frame_command_paused and _paused
		pause_request_serial_at_entry = _workbench_pause_request_serial
		local_pause_request = _paused
		local_settings_revision = _construction_settings_revision
		local_paint_epoch = _paint_epoch
		local_art_epoch = _art_epoch
		local_horizontal_input = _horizontal_input
		local_jetpack_active = _jetpack_active
		local_interest_center = _interest_center
		local_view_origin = _view_origin
		local_view_size = _view_size
		local_horizontal_buffer = _horizontal_buffer
		local_vertical_buffer = _vertical_buffer
		local_window_enabled = _simulation_window_enabled
		local_cadence_enabled = _cadence_lod_enabled
		local_liquid_adhesion_enabled = _liquid_surface_adhesion_enabled
		local_render_snapshot_interval_usec = _render_snapshot_interval_usec
		local_pixel_interval_usec = _engine_lab_pixel_interval_usec
		local_pixel_target_hz = _engine_lab_pixel_target_hz
		local_sample_wake = _engine_lab_sample_wake
		local_trace_generation = _render_cadence_trace_generation if _render_cadence_trace_active else 0
		local_idle_trace_generation = _render_cadence_trace_generation
		local_idle_trace_active = _render_cadence_trace_active
		var physical_wait: bool = not _prepared_physical_publication.is_empty() \
			or not _lab_request.get("controlled_liquid_setup",{}).get("physical_owner",{}).is_empty()
		# An internal M4 segment/geometry wait is not the user's Pause. Actor
		# requests remain in their existing bounded queues until the exact
		# completed interval selects them, including attachment in this turn.
		var m4_actor_wait: bool = _m4_live or _m4_attach_requested
		local_rigid_body_states = _rigid_body_states
		local_rigid_body_epoch = _rigid_body_epoch
		local_body_publication = _rigid_body_publication
		if not physical_wait and not m4_actor_wait:
			local_physical_effects = _pending_physical_effects
			_pending_physical_effects = []
		local_physical_usable_frame = _physical_usable_frame.duplicate(true)
		local_workbench_sample = _workbench_sample
		if not physical_wait and not m4_actor_wait:
			local_physical_usables = _pending_physical_usables
			_pending_physical_usables = []
		var retain_cells: bool = _workbench_extent != Vector2i.ZERO and _lab_request.get("controlled_liquid_setup",{}).get("workbench_retain_cells",false)
		if (not physical_wait or retain_cells) and not _m4_edits_fenced():
			local_emissions = _pending_emissions
			_pending_emissions = []
			local_cell_emissions = _pending_cell_emissions
			_pending_cell_emissions = []
			_m4_emissions_inflight = local_emissions.size() if _m4_live or _m4_attach_requested else 0
			_m4_cells_inflight = local_cell_emissions.size() if _m4_live or _m4_attach_requested else 0
		local_reset_requested = _reset_requested
		local_reset_spawn = _reset_spawn
		local_reset_sampled_character_enabled = _reset_sampled_character_enabled
		local_reset_runtime_recovery_enabled = _reset_runtime_enclosure_recovery_enabled
		local_actor_definitions = _reset_actor_definitions
		_reset_actor_definitions = []
		local_actor_prototype_request = _reset_actor_prototype_request
		_reset_actor_prototype_request = false
		local_actor_prototype_serial = _reset_actor_prototype_serial
		_reset_actor_prototype_serial = 0
		_reset_requested = false
		if not physical_wait:
			local_player_environment_profile = _pending_player_environment_profile
			_pending_player_environment_profile = {}
		local_lab = _lab_request
		_lab_request = {}
		if not persistent_command.is_empty(): local_lab = persistent_command
		_legacy_edit_inflight = not local_emissions.is_empty() or not local_cell_emissions.is_empty()
		_world_change_inflight = local_reset_requested or not local_lab.is_empty() or not _pending_physical_liquid.is_empty()
		var trace_physics: bool = _physics_causal_trace and local_trace_generation > 0
		if trace_physics and not local_workbench_sample.is_empty():
			var latched_usec: int = Time.get_ticks_usec()
			var event: Dictionary = _workbench_phase_event("worker_latch",latched_usec,
				latched_usec,local_workbench_sample,
				"owner_transition" if _world_change_inflight or physical_wait else "latched",_world_generation)
			if int(event.body_sample) != _workbench_prepared_sample or _world_change_inflight or physical_wait:
				_append_render_cadence_event_locked(event,local_trace_generation)
		_mutex.unlock()

		if not local_running:
			if _m4_live: _m4_retire_owner("WorkerStopped")
			_retire_prepared_physical_liquid()
			return

		var step_start_usec: int = Time.get_ticks_usec()
		if (
			not local_actor_prototype_request
			and local_actor_prototype_serial > _actor_prototype_result_serial
		):
			_actor_prototype_result_serial = local_actor_prototype_serial
			_actor_prototype_reset_applied = false
			_actor_prototype_status = "Refused actor reset: superseded by ordinary reset"
		if not local_lab.get("controlled_liquid_setup",{}).is_empty() and not local_player_environment_profile.is_empty():
			# A profile extracted in this same owner turn is part of the final
			# staged character configuration, before native replacement commits.
			local_lab["_prepared_player_environment_profile"] = local_player_environment_profile
		if local_reset_requested and not local_lab.get("controlled_liquid_setup",{}).get("physical_owner",{}).is_empty():
			# An already admitted reset/prototype request keeps its ordinary
			# disposition. Do not begin a continuation that could swallow it.
			_scenario_request_serial = int(local_lab.get("scenario_request_serial",0))
			_scenario_request_applied = false
			_lab_status = "Prepared physical replacement refused by an admitted reset"
			local_lab = {}
		if retain_cells and not _simulation_failed:
			# All accepted edits ordered before this rebuild participate in its
			# captured starting cells, including paint followed immediately by Place.
			_apply_emissions(local_emissions,local_cell_emissions)
			local_emissions.clear()
			local_cell_emissions.clear()
		var continuation: Dictionary = _advance_prepared_physical_liquid()
		if not continuation.is_empty(): local_lab = continuation
		if not _pending_physical_liquid.is_empty() and continuation.is_empty():
			# Main owns the live Rapier graph. Never block waiting for it, call
			# its APIs, or advance/edit the retained native World while it stages.
			OS.delay_usec(1000)
			next_tick_usec = Time.get_ticks_usec()
			continue
		var lab_applied := _apply_lab(local_lab)
		if not persistent_command.is_empty():
			var commit_token := _persistent_commit_token
			_persistent_commit_token = 0
			if not lab_applied: _persistent_retire_candidate()
			_persistent_finish(commit_token,{"committed":lab_applied,"world_generation":_world_generation,
				"mutation_generation":int(_world.revision),"tick":int(_world.tick_index)},
				"" if lab_applied else _lab_status)
		if lab_applied:
			art_stop()
			local_emissions.clear()
			local_cell_emissions.clear()
			# Candidate Worlds may reuse a hard-surface revision number. Their
			# initial terrain must replace the previous World's retained packet.
			_snapshot_hard_surface_revision = -1
			local_physical_effects.clear()
			_physical_effect_receipts.clear()
			local_physical_usables.clear()
			_physical_usables.reset()
			_mutex.lock()
			_physical_usable_frame.clear()
			local_physical_usable_frame.clear()
			local_workbench_sample = _workbench_sample
			_mutex.unlock()
			if local_actor_prototype_request:
				_actor_prototype_result_serial = local_actor_prototype_serial
				_actor_prototype_reset_applied = false
				_actor_prototype_status = "Refused actor reset: scenario transition took priority"
			local_reset_requested = false
			if not local_lab.get("controlled_liquid_setup",{}).is_empty():
				_mutex.lock()
				local_view_origin = _view_origin; local_view_size = _view_size
				local_horizontal_buffer = _horizontal_buffer; local_vertical_buffer = _vertical_buffer
				local_window_enabled = _simulation_window_enabled; local_cadence_enabled = _cadence_lod_enabled
				local_liquid_adhesion_enabled = _liquid_surface_adhesion_enabled
				if not _prepared_physical_frame_hold.is_empty() or not _workbench_sample.is_empty():
					local_rigid_body_states = _rigid_body_states
					local_rigid_body_epoch = _rigid_body_epoch
				_mutex.unlock()
			local_paused = true
			_last_render_snapshot_usec = -DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
		if not _pending_physical_liquid.is_empty() or not _persistent_candidate.is_empty():
			OS.delay_usec(1000)
			next_tick_usec = Time.get_ticks_usec()
			continue
		_mutex.lock()
		var persistent_frozen := _persistent_lease
		if persistent_frozen:
			_world_change_inflight = false
			if not lab_applied and not local_lab.is_empty(): _persistent_refusal = _lab_status
		_mutex.unlock()
		if persistent_frozen:
			# Publish only the ordinary installation ACK; no execution-setting,
			# body-mask, event, paint or simulation write may follow its fence.
			_publish_snapshot(0.0,true,local_render_snapshot_interval_usec,false,
				local_rigid_body_states,local_rigid_body_epoch)
			OS.delay_usec(1000)
			continue
		if not local_player_environment_profile.is_empty():
			_player_environment_profile = local_player_environment_profile.duplicate(true)
			if not _actor_session.active():
				_character.configure_profile(_player_environment_profile)
			_last_render_snapshot_usec = -DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
		if _water_lab_active:
			local_emissions.clear()
			local_cell_emissions.clear()
		if _micro_active:
			for i: int in range(local_emissions.size() - 1, -1, -1):
				var tool: String = "erase" if (local_emissions[i].w & EMISSION_MATERIAL_MASK) == 0 else "paint"
				if not _scenario_host.allows_tool(tool): local_emissions.remove_at(i)
			for i: int in range(local_cell_emissions.size() - 1, -1, -1):
				var packed_material: int = int(local_cell_emissions[i].get("packed_material", 0))
				var tool: String = "erase" if (packed_material & EMISSION_MATERIAL_MASK) == 0 else "paint"
				if not _scenario_host.allows_tool(tool): local_cell_emissions.remove_at(i)
		if _lab_active:
			if not ((_water_lab_active and bool(_water_recipe.get("body_enabled",false))) or (_micro_active and _scenario_host.body_enabled())):
				local_rigid_body_states = PackedFloat32Array()
			if local_lab.get("step",false): local_paused = false
			if not local_paused:
				if _scenario_host.active() and not _apply_due_water_actions():
					local_paused=true
					_mutex.lock()
					_paused=true
					_mutex.unlock()
				for release: Array in _lab_schedule.duplicate():
					if int(release[2]) == _lab_floor and int(_world.get_tick_index())+1 >= int(release[0]):
						_lab_release(int(release[1]))
						_lab_schedule.erase(release)
		if _micro_active and _scenario_host.fixed_execution():
			local_cadence_enabled = _scenario_host.cadence_enabled()
			local_liquid_adhesion_enabled = _scenario_host.adhesion_enabled()
		apply_world_execution_settings(_world, _micro_active and _scenario_host.fixed_interest(),
			local_window_enabled, local_cadence_enabled, local_liquid_adhesion_enabled,
			local_interest_center, local_view_origin, local_view_size,
			local_horizontal_buffer, local_vertical_buffer)

		if _micro_active: _scenario_host.apply_interest()

		if (
			local_reset_requested and local_actor_prototype_request
			and (_lab_active or _micro_active or _water_lab_active)
		):
			# Main-thread publication can lag a lab command already extracted by
			# this owner. Revalidate here before replacing a registered World.
			local_reset_requested = false
			_actor_prototype_result_serial = local_actor_prototype_serial
			_actor_prototype_reset_applied = false
			_actor_prototype_status = "Refused actor reset: a registered scenario is active"
		if local_reset_requested:
			local_physical_effects.clear()
			_physical_effect_receipts.clear()
			local_physical_usables.clear()
			_physical_usables.reset()
			var recovered: bool = true
			if _world.has_method(&"has_failed"):
				recovered = bool(_world.reset_demo_world(true)) if _gameplay_water else bool(_world.reset_demo_world())
			else:
				_world.reset_demo_world()
			if recovered:
				_world_generation += 1
				_scenario_host.clear()
				_lab_active = false
				_micro_active = false
				_water_lab_active = false
				_micro_capture = {}
				_simulation_failed = false
				_configure_sampled_character(local_reset_spawn,
					local_reset_sampled_character_enabled, local_reset_runtime_recovery_enabled)
				var actors_configured: bool = local_actor_definitions.is_empty()
				if not local_actor_definitions.is_empty():
					actors_configured = _actor_session.configure(local_actor_definitions, _world)
					if actors_configured:
						actors_configured = _usable_session.configure(_actor_session.snapshot())
					if actors_configured:
						_character = _actor_session.player()
						_sampled_character_enabled = true
				if local_actor_prototype_request:
					_actor_prototype_status = "Actor reset applied" if actors_configured else "Refused actor configuration after World reset"
					_actor_prototype_result_serial = local_actor_prototype_serial
					_actor_prototype_reset_applied = actors_configured
				# Publish the replacement before any attempted continuation.
				local_paused = true
			elif local_actor_prototype_request:
				_actor_prototype_result_serial = local_actor_prototype_serial
				_actor_prototype_reset_applied = false
				_actor_prototype_status = "Refused actor reset: World replacement failed"
		_actor_session.set_suspended(local_paused or _simulation_failed)
		if _actor_session.active():
			_usable_session.sync_actor_context(_actor_session.snapshot())
		else:
			_usable_session.clear()
		if not _simulation_failed:
			if _workbench_extent != Vector2i.ZERO:
				# This worker is the only writer to native World. Serial and body
				# identity are checked again by the native adapter and Rapier bridge.
				_m4_attach_on_owner()
				_m4_drain_actions()
				_m4_drain_controls()
				# Finish only the native tick already admitted with Main's real
				# interval, including a pause that arrived during its substeps.
				if _m4_live and _m4_interval_tick_due and not _m4_motion_barrier and _m4_held.is_empty(): local_paused = false
				if _m4_live and (_m4_motion_barrier or _m4_motion_lease != 0 or not _m4_held.is_empty()): local_paused = true
				var completed_m4_interval: bool = _m4_live and _m4_interval_tick_due \
					and not _m4_motion_barrier and _m4_held.is_empty() and not _m4_interval_sample.is_empty()
				local_m4_completed_interval = completed_m4_interval
				# A real completed interval owns one native tick. Its ordinary
				# final sample was prepared before releasing the physical lease.
				# Use the pinned final packet, never this turn's possibly older
				# capture or a later unrelated Main publication. Ordinary duplicate
				# samples and zero-lease binding retain their existing fence.
				var sample: Dictionary = _m4_interval_sample if completed_m4_interval else local_workbench_sample
				workbench_serial = int(sample.states[10]) if not sample.states.is_empty() else -1
				if completed_m4_interval:
					_m4_reused_prepared_samples += 1
					local_physical_usable_frame = sample.get("equipment_frame",{}).duplicate(true)
					local_rigid_body_epoch = int(sample.epoch)
				elif workbench_serial >= 0 and workbench_serial == _workbench_prepared_sample:
					local_paused = true
				# Combined native motion owns GCR poses during the lease. Never
				# overwrite its newer actual segment with a turn-local old sample,
				# and never submit the already prepared final packet a second time.
				if not completed_m4_interval and not (_m4_live and _m4_motion_lease!=0) \
					and _workbench_refusal.is_empty() and (_workbench_result.is_empty() or not local_paused):
					var prepare_started_usec: int = Time.get_ticks_usec() if trace_physics else 0
					var pre_coupling_revision: int = int(_world.revision) if _independent_coupling else -1
					if not _workbench_sample_inside(sample.states,_workbench_extent):
						_workbench_refusal = "A body reached the finite canvas edge. Move, reset or remove it while paused."
					elif not _world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,
						sample.session,sample.epoch,not local_paused):
						_workbench_refusal = "The workbench body sample was refused. Rebuild or reset the selected setup."
						# A coupling exception quarantines the World: publish it as a
						# native failure (with its error), never as a healthy snapshot.
						if _world.has_failed(): _simulation_failed = true
					else:
						_workbench_prepared_sample = workbench_serial
						_workbench_consumed_sample = sample
						if _independent_coupling and not _m4_live and not local_paused and not local_pause_request \
								and local_lab.is_empty() and not _simulation_failed and not _actor_session.active() \
								and pre_coupling_revision == int(_world.revision) and pre_coupling_revision == _last_material_tick_revision \
								and int(_world.tick_index) == _last_material_tick_index \
								and _last_native_tick_body_sample >= 0 and workbench_serial > _last_native_tick_body_sample \
								and local_physical_effects.is_empty() and local_physical_usables.is_empty() \
								and local_emissions.is_empty() and local_cell_emissions.is_empty() \
								and _last_native_tick_world_generation == _world_generation \
								and not _combined_physics_publication and _coupling_rounds_remaining > 0 \
								and sample.get("held_physics_callback",false) \
								and Time.get_ticks_usec() - _last_native_tick_completed_usec < 2 * local_pixel_interval_usec \
								and _snapshot_hard_surface_revision == int(_world.hard_surface_revision):
							# Before the next material tick is due, an additional physical
							# sample can have an exact native response of its own. Preparing
							# its swept mask cleared all prior per-body contact accumulators.
							_capture_workbench_result()
							coupling_only = _interstitial_workbench_response(workbench_serial)
							if coupling_only: coupling_prepared_usec = Time.get_ticks_usec()
						elif _workbench_result.is_empty(): _capture_workbench_result()
					if prepare_started_usec > 0:
						_append_render_cadence_event(_workbench_phase_event("coupling_prepare",
							prepare_started_usec,Time.get_ticks_usec(),sample,
							"native_failed" if _simulation_failed else "prepared" if _workbench_refusal.is_empty() else "refused",
							_world_generation),local_trace_generation)
				if not _workbench_refusal.is_empty():
					local_paused = true
					_lab_status = _workbench_refusal
					_mutex.lock()
					_paused = true
					_mutex.unlock()
				_consume_workbench_emissions(local_paused or coupling_only,sample)
			else:
				_world.prepare_rigid_body_coupling(local_rigid_body_states, not local_paused)
			# Admission is rechecked at the exclusive owner's consume boundary.
			var physical_effects_allowed: bool = (not local_paused
				and not _sampled_character_enabled and not _water_lab_active
				and (not _lab_active or (_micro_active
					and CyberMicroScenarioCatalogue.exploratory_actor_map(_scenario_host.definition())
					and not _scenario_host.fixed_execution())))
			if local_m4_completed_interval and not local_paused:
				var actor_work: Dictionary = _m4_take_interval_actor_work()
				local_physical_usables = actor_work.usables
				local_physical_effects = actor_work.effects
			if physical_effects_allowed and not local_physical_effects.is_empty():
				_consume_physical_effects(local_physical_effects, local_rigid_body_epoch)
			# Skip even an empty suspended adapter step during an internal wait:
			# its frame, cooldowns and autonomous devices belong to the due tick.
			# A genuine user Pause keeps the ordinary suspended-frame behavior.
			if not (_m4_live or _m4_attach_requested) or local_m4_completed_interval or pause_requested_at_entry:
				_consume_physical_usables(local_physical_usables, local_rigid_body_epoch, physical_effects_allowed, local_physical_usable_frame)
			_apply_emissions(local_emissions,local_cell_emissions)
			if _world.has_method(&"has_failed") and _world.has_failed():
				_simulation_failed = true

			if coupling_only:
				# A command can arrive between preparation and the exclusive owner
				# consuming emissions/equipment. A changed source needs its normal
				# full tick; never issue the old response against that new revision.
				if _simulation_failed or int(_world.revision) != _workbench_display.revision \
						or int(_world.tick_index) != _workbench_display.tick:
					coupling_only = false
					if not _simulation_failed: _consume_workbench_emissions(false,local_workbench_sample)
				else:
					_workbench_completed_sample = workbench_serial
					_coupling_only_count += 1
					_coupling_rounds_remaining -= 1
					_workbench_display["coupling_only"] = true
					_workbench_display["coupling_response_usec"] = coupling_prepared_usec
					_workbench_display["coupling_body_sample"] = workbench_serial
					_workbench_display["material_tick_body_sample"] = _last_native_tick_body_sample
					_workbench_display["material_tick_completed_usec"] = _last_native_tick_completed_usec
					# An interstitial mask is not a material-tick completion.
					_workbench_display["native_completed_usec"] = -1

			if not local_paused and not _simulation_failed and not coupling_only:
				native_ticked_this_turn = true
				if (
					_sampled_character_enabled
					and (not _micro_active or _scenario_host.player_enabled())
				):
					if _actor_session.active():
						_actor_session.step(FIXED_TIMESTEP, _world)
						_usable_session.step(FIXED_TIMESTEP, _world, _actor_session.snapshot())
					else:
						_character.simulate(
							FIXED_TIMESTEP,
							local_horizontal_input,
							local_jetpack_active,
							_world
						)
				var native_tick_started_usec: int = Time.get_ticks_usec()
				if _world.has_method(&"has_failed"):
					_simulation_failed = not bool(_world.simulation_tick())
				else:
					_world.simulation_tick()
				var native_tick_completed_usec: int = Time.get_ticks_usec()
				if not _simulation_failed:
					if _independent_coupling:
						# A real recent sample hold can request up to three fresh native
						# responses. Two pixel intervals bound delay to the next material turn.
						_coupling_rounds_remaining = 3 if local_workbench_sample.get("held_physics_callback",false) else 0
						_last_material_tick_revision = int(_world.revision)
						_last_material_tick_index = int(_world.tick_index)
					_last_native_tick_started_usec = native_tick_started_usec
					_last_native_tick_completed_usec = native_tick_completed_usec
					_last_native_tick_world_generation = _world_generation
					_last_native_tick_body_sample = workbench_serial
					_last_native_tick_body_publication = local_body_publication
					_last_native_tick_lateness_usec = maxi(0,native_tick_started_usec-next_tick_usec)
				if local_trace_generation > 0:
					_mutex.lock()
					var offered_body_sample: int = int(_workbench_sample.states[10]) \
						if not _workbench_sample.is_empty() and not _workbench_sample.states.is_empty() else -1
					var event := {
						"kind":"native_tick" if not _simulation_failed else "native_tick_failed",
						"start_usec":native_tick_started_usec,"completed_usec":native_tick_completed_usec,
						"worker_turn_started_usec":step_start_usec,"tick_index":int(_world.tick_index),
						"world_generation":_world_generation,"revision":int(_world.revision),
						"body_sample":workbench_serial,"offered_body_sample":offered_body_sample,
						"body_publication":local_body_publication,"offered_body_publication":_rigid_body_publication,
						"requested_hz":local_pixel_target_hz,"requested_interval_usec":local_pixel_interval_usec,
						"sample_wake":local_sample_wake,"deadline_usec":next_tick_usec,
						"lateness_usec":maxi(0,native_tick_started_usec-next_tick_usec),
						"scheduler_overruns":_worker_overruns}
					if trace_physics and workbench_serial >= 0:
						event["session"] = local_workbench_sample.get("session",-1)
						event["rigid_body_epoch"] = local_rigid_body_epoch
					_append_render_cadence_event_locked(event,local_trace_generation)
					_mutex.unlock()
				if not _simulation_failed and _m4_live:
					# Exactly one native owner tick happened in simulation_tick.
					# Neither this worker nor the main-thread port may tick again.
					if _m4_interval_step_serial > 0:
						_workbench_step_serial = _m4_interval_step_serial
						_m4_interval_step_serial = 0
					var preparation: Dictionary = _world.object_shard_prepare_next()
					_m4_publish_owner()
					# Even before the first detached body, discovery and native
					# chemistry must not race Main's next ownership installation.
					_mutex.lock()
					_m4_motion_barrier = true
					_mutex.unlock()
					if str(preparation.get("outcome","")) not in ["Accepted","Busy","Anchored","Capacity","UnknownBoundary","Unsupported","PendingEvent","Stale"]:
						_mutex.lock()
						_m4_held = "M4DiscoveryRefused"
						_mutex.unlock()
				if not _simulation_failed and _workbench_extent != Vector2i.ZERO:
					var results_started_usec: int = Time.get_ticks_usec() if trace_physics else 0
					_capture_workbench_result()
					if _world.has_failed():
						_simulation_failed = true
					else:
						_workbench_completed_sample = workbench_serial
					if results_started_usec > 0:
						_append_render_cadence_event(_workbench_phase_event("coupling_results",
							results_started_usec,Time.get_ticks_usec(),local_workbench_sample,
							"native_failed" if _simulation_failed else "healthy" if _workbench_result.get("valid",false) else "refused",
							_world_generation,int(_world.tick_index)),local_trace_generation)
				if not _simulation_failed and local_lab.has("workbench_step_serial"):
					_workbench_step_serial = int(local_lab.workbench_step_serial)
				if _lab_active and _scenario_host.active() and not _scenario_host.after_tick():
					_lab_status = _scenario_host.last_error
					local_paused = true
					_mutex.lock()
					_paused = true
					_mutex.unlock()
				if _world.has_method(&"has_failed") and _world.has_failed():
					_simulation_failed = true
				lockstep_ticked = _lockstep_record_tick(local_body_publication, not _simulation_failed)

		# Failure must still retire a queued author operation with a receipt.
		if _simulation_failed: _consume_art()
		_consume_paint(local_paused)
		if _m4_live and int(_world.revision) != int(_m4_last_frame.get("world_revision",-1)):
			_m4_publish_owner()
		if _world.has_method(&"has_failed") and _world.has_failed():
			_simulation_failed = true
		_mutex.lock()
		_legacy_edit_inflight = false
		_m4_emissions_inflight = 0
		_m4_cells_inflight = 0
		_world_change_inflight = false
		if _material_audition.enabled:
			_material_audition.consume(_world,_world_generation,_material_audition_error_locked())
		_mutex.unlock()
		_consume_material_capture()
		# A paused snapshot can arise from a stale body sample even during Play.
		# Acknowledge the UI pause only after this worker turn actually consumed
		# the corresponding command and did not execute a Step/native tick.
		# A lab Step may set local_paused back to true after simulation; that
		# cannot falsely acknowledge a non-stepping pause boundary.
		if pause_requested_at_entry and local_paused and not native_ticked_this_turn:
			_workbench_pause_ack_serial = pause_request_serial_at_entry
		var worker_step_time_ms: float = float(Time.get_ticks_usec() - step_start_usec) / 1000.0
		if not coupling_only or not _publish_coupling_completion(local_rigid_body_epoch):
			_publish_snapshot(
				worker_step_time_ms,
				local_paused,
				local_render_snapshot_interval_usec,
				local_reset_requested,
				local_rigid_body_states,
				local_rigid_body_epoch
			)
		_m4_consume_inventory_inspection()
		_mutex.lock()
		if native_ticked_this_turn and not _simulation_failed and _m4_live:
			_m4_interval_tick_due = false
			_m4_interval_sample.clear()
		_m4_owner_busy = false
		_mutex.unlock()

		if lockstep_ticked:
			# Main's publications pace a fenced owner; no wall-clock deadline.
			next_tick_usec = Time.get_ticks_usec()
			continue
		if local_sample_wake and _wait_for_completed_workbench_sample(local_pause_request,
				local_settings_revision, local_paint_epoch, local_art_epoch,
				local_pixel_interval_usec, local_render_snapshot_interval_usec,
				local_interest_center, local_view_origin, local_rigid_body_epoch,
				local_idle_trace_generation, local_idle_trace_active):
			# The completed sample already forbids another tick. When a new sample
			# or command wakes this wait, immediately run the unchanged owner path.
			next_tick_usec = Time.get_ticks_usec()
			continue
		next_tick_usec += local_pixel_interval_usec
		var now_usec: int = Time.get_ticks_usec()
		if _workbench_extent != Vector2i.ZERO and not _simulation_failed and local_sample_wake:
			# Workbench lock-step: Rapier steps only after this worker completes
			# the published body sample. A free-running timer drifts in phase
			# against the physics frame and misses alternate frames (exact 30 Hz
			# plateaus) even for short ticks, so wake as soon as the next sample
			# arrives. Still one tick per sample; never earlier than the sample.
			# A completed body sample cannot authorize another native tick.
			# Only retire overdue timer debt in that unpaused, sample-fenced
			# case. Worlds without bodies and paused authoring retain their
			# original timer cadence; a pending sample, ACK or command still
			# interrupts this same poll without waiting for the new deadline.
			var rebased_wait: bool = false
			if (next_tick_usec < now_usec and not local_pause_request
					and workbench_serial >= 0
					and workbench_serial == _workbench_prepared_sample
					and workbench_serial == _workbench_completed_sample
					and not _workbench_consumed_sample.is_empty()
					and bool(_workbench_result.get("valid",false))):
				next_tick_usec = now_usec + local_pixel_interval_usec
				rebased_wait = true
			while now_usec < next_tick_usec and not _workbench_owner_work_pending(
					local_pause_request, local_settings_revision, local_paint_epoch,
					local_art_epoch, local_pixel_interval_usec, local_render_snapshot_interval_usec,
					rebased_wait):
				OS.delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
				now_usec = Time.get_ticks_usec()
			next_tick_usec = mini(next_tick_usec, now_usec)
		var wait_usec: int = next_tick_usec - now_usec
		if wait_usec > 0:
			OS.delay_usec(wait_usec)
		elif -wait_usec > local_pixel_interval_usec * MAX_BACKLOG_TICKS:
			_worker_overruns += 1
			next_tick_usec = now_usec


func _refresh_hard_surface_snapshot(force_refresh: bool, rigid_body_epoch: int, now_usec: int) -> float:
	var current_hard_surface_revision: int = int(_world.hard_surface_revision)
	# The workbench lock-step steps Rapier only against the current revision,
	# so a throttled packet would cap the whole session at the throttle rate
	# whenever reactions edit hard terrain every tick (about 4 ticks/s). Its
	# native packet is cached per revision; other modes keep the throttle.
	var workbench_lockstep: bool = _workbench_extent != Vector2i.ZERO
	if (
		force_refresh
		or rigid_body_epoch != _snapshot_hard_surface_epoch
		or _world_generation != _snapshot_hard_surface_world_generation
		or _snapshot_hard_surface_revision < 0
		or (current_hard_surface_revision != _snapshot_hard_surface_revision
			and (workbench_lockstep
				or now_usec - _last_hard_surface_snapshot_usec >= HARD_SURFACE_SNAPSHOT_INTERVAL_USEC))
	):
		var hard_surface_start_usec: int = Time.get_ticks_usec()
		# A new physical owner/reset cannot acknowledge a retained terrain
		# packet from its predecessor, even inside the ordinary edit throttle.
		if _world.has_method(&"get_hard_surface_chunk_rectangles"):
			_snapshot_hard_surface_chunk_rectangles = PackedInt32Array(
				_world.get_hard_surface_chunk_rectangles()
			)
			_snapshot_hard_surface_chunk_rectangles_valid = true
		elif _world.has_method(&"get_hard_surface_rectangles"):
			_snapshot_hard_surface_rectangles = PackedInt32Array(
				_world.get_hard_surface_rectangles()
			)
			_snapshot_hard_surface_rectangles_valid = true
		_snapshot_hard_surface_revision = current_hard_surface_revision
		_snapshot_hard_surface_epoch = rigid_body_epoch
		_snapshot_hard_surface_world_generation = _world_generation
		_last_hard_surface_snapshot_usec = now_usec
		return float(Time.get_ticks_usec() - hard_surface_start_usec) / 1000.0
	return 0.0


# An interstitial response has its own native occupancy authority. If any
# authoring or terrain revision moved on during this turn, take the normal
# full publication path. This packet never claims a material step or upload.
func _publish_coupling_completion(epoch: int) -> bool:
	if _simulation_failed or _world.has_failed() or not _snapshot_hard_surface_chunk_rectangles_valid:
		return false
	var source := CyberSimulationSnapshot.new()
	source.rigid_body_epoch = epoch
	source.physics_world_generation = _world_generation
	source.backend_name = _backend_name
	source.simulation_world_revision = int(_world.revision)
	source.tick_index = int(_world.tick_index)
	var required := int(_world.hard_surface_revision)
	if required != _snapshot_hard_surface_revision or _world.has_failed(): return false
	_mutex.lock()
	var previous := _published_snapshot
	var eligible := previous != null and previous.rigid_body_epoch == epoch \
		and previous.physics_world_generation == _world_generation \
		and previous.simulation_world_revision == source.simulation_world_revision \
		and not _render_full_refresh_requested and not _paused and _lab_request.is_empty()
	_mutex.unlock()
	if not eligible: return false
	source.lab_context = {"workbench_hard_surface_revision":required}
	_snapshot_serial += 1
	if _publish_workbench_physics_snapshot(source,0) == null: return false
	_notify_workbench_completion(epoch)
	return true


# A status-only packet may repeat an earlier native result. The time belongs
# to the immutable response's original World, material turn and body sample.
func _coupling_response_time(snapshot: CyberSimulationSnapshot) -> int:
	var proof := _workbench_display
	if not proof.get("coupling_only",false): return -1
	if proof.world_generation != snapshot.physics_world_generation or proof.revision != snapshot.simulation_world_revision \
			or proof.tick != snapshot.tick_index or proof.epoch != snapshot.rigid_body_epoch \
			or proof.session != _workbench_result.get("session",-1) or proof.epoch != _workbench_result.get("epoch",-1) \
			or proof.sample_tick != _workbench_result.get("sample_tick",-1) or not _workbench_result.get("valid",false) \
			or proof.coupling_body_sample != _workbench_completed_sample or proof.material_tick_body_sample < 0 \
			or proof.coupling_body_sample <= proof.material_tick_body_sample \
			or proof.coupling_response_usec < proof.material_tick_completed_usec or proof.material_tick_completed_usec <= 0 \
			or snapshot.last_native_tick_world_generation != proof.world_generation \
			or snapshot.last_native_tick_body_sample != proof.material_tick_body_sample \
			or snapshot.last_native_tick_completed_usec != proof.material_tick_completed_usec: return -1
	return proof.coupling_response_usec


func _publish_workbench_physics_snapshot(source: CyberSimulationSnapshot,
		trace_generation: int) -> CyberSimulationSnapshot:
	var snapshot: CyberSimulationSnapshot = CyberSimulationSnapshot.new()
	snapshot.serial = _snapshot_serial
	snapshot.published_usec = Time.get_ticks_usec()
	var rigid_body_epoch: int = source.rigid_body_epoch
	snapshot.rigid_body_epoch = rigid_body_epoch
	snapshot.physics_world_generation = source.physics_world_generation
	# An early completion owns native freshness, never a material identity.
	snapshot.render_world_generation = -1
	snapshot.render_snapshot_serial = 0
	snapshot.backend_name = source.backend_name
	snapshot.simulation_failed = source.simulation_failed
	snapshot.simulation_world_revision = source.simulation_world_revision
	snapshot.tick_index = source.tick_index
	snapshot.paused = source.paused
	snapshot.hard_surface_revision = _snapshot_hard_surface_revision
	snapshot.hard_surface_rectangles = _snapshot_hard_surface_rectangles
	snapshot.hard_surface_rectangles_valid = _snapshot_hard_surface_rectangles_valid
	snapshot.hard_surface_chunk_rectangles = _snapshot_hard_surface_chunk_rectangles
	snapshot.hard_surface_chunk_rectangles_valid = _snapshot_hard_surface_chunk_rectangles_valid
	if _last_native_tick_world_generation == _world_generation:
		snapshot.last_native_tick_started_usec = _last_native_tick_started_usec
		snapshot.last_native_tick_completed_usec = _last_native_tick_completed_usec
		snapshot.last_native_tick_world_generation = _last_native_tick_world_generation
		snapshot.last_native_tick_body_sample = _last_native_tick_body_sample
		snapshot.last_native_tick_body_publication = _last_native_tick_body_publication
		snapshot.last_native_tick_lateness_usec = _last_native_tick_lateness_usec
	snapshot.lab_context = {
		"workbench_gcr":_workbench_result.duplicate(true),
		"coupling_only_completions":_coupling_only_count,
		"coupling_response_usec":_coupling_response_time(snapshot),
		"workbench_hard_surface_revision":source.lab_context.workbench_hard_surface_revision,
		"workbench_completed_sample":_workbench_completed_sample,
		"workbench_refusal":_workbench_refusal,
		"workbench_step_serial":_workbench_step_serial,
	}
	_mutex.lock()
	snapshot.lab_context["workbench_emitters"] = _workbench_emitter_receipts.duplicate(true)
	_mutex.unlock()
	_freeze_capture(snapshot.lab_context)
	_mutex.lock()
	# Main can retire an owner or stop while copied values are assembled. A
	# late old-owner completion cannot repopulate its cleared mailbox.
	if not _running or rigid_body_epoch != _physical_effect_epoch \
		or _workbench_sample.get("epoch",-1) != rigid_body_epoch:
		_mutex.unlock()
		return null
	snapshot.physics_handoff_usec = Time.get_ticks_usec()
	snapshot.worker_handoff_usec = snapshot.physics_handoff_usec
	if _record_owner_first_handoff: _record_first_handoff_locked(snapshot)
	_published_physics_snapshot = snapshot
	if trace_generation > 0 and (_publication_detail_trace or _physics_causal_trace):
		_trace_workbench_handoff_locked(snapshot,trace_generation,"early")
	_mutex.unlock()
	return snapshot


# Caller holds the mailbox mutex. A retired/null predecessor cannot transfer
# a timestamp to a new owner. No mailbox publication is delayed or suppressed.
func _record_first_handoff_locked(snapshot: CyberSimulationSnapshot) -> void:
	var context: Dictionary = snapshot.lab_context
	var result: Dictionary = context.get("workbench_gcr",{})
	var sample := int(context.get("workbench_completed_sample",-1))
	var required := int(context.get("workbench_hard_surface_revision",-1))
	if sample < 0 or required < 0 or required != snapshot.hard_surface_revision \
			or snapshot.simulation_failed or not str(context.get("workbench_refusal","")).is_empty() \
			or not result.get("valid",false) or int(result.get("session",-1)) <= 0 \
			or int(result.get("epoch",-1)) != snapshot.rigid_body_epoch: return
	var previous := _published_physics_snapshot
	if previous != null and previous.first_physics_handoff_usec > 0 \
			and previous.physics_world_generation == snapshot.physics_world_generation \
			and previous.rigid_body_epoch == snapshot.rigid_body_epoch \
			and previous.simulation_world_revision == snapshot.simulation_world_revision \
			and previous.hard_surface_revision == required and previous.tick_index == snapshot.tick_index \
			and previous.last_native_tick_completed_usec == snapshot.last_native_tick_completed_usec \
			and previous.lab_context.get("workbench_completed_sample",-1) == sample \
			and previous.lab_context.workbench_gcr.session == result.session:
		snapshot.first_physics_handoff_usec = previous.first_physics_handoff_usec
	else:
		snapshot.first_physics_handoff_usec = snapshot.worker_handoff_usec


func _trace_workbench_handoff_locked(snapshot: CyberSimulationSnapshot, generation: int, mode: String) -> void:
	var event := {"kind":"physics_publication",
		"start_usec":snapshot.published_usec,"completed_usec":snapshot.physics_handoff_usec,
		"snapshot_serial":snapshot.serial,"world_generation":snapshot.physics_world_generation,
		"tick_index":snapshot.tick_index,"revision":snapshot.simulation_world_revision,
		"body_sample":snapshot.lab_context.workbench_completed_sample,
		"required_hard_revision":snapshot.lab_context.workbench_hard_surface_revision,
		"packet_hard_revision":snapshot.hard_surface_revision,
		"native_completed_usec":snapshot.last_native_tick_completed_usec}
	if _physics_causal_trace:
		event["session"] = snapshot.lab_context.workbench_gcr.get("session",-1)
		event["rigid_body_epoch"] = snapshot.rigid_body_epoch
		event["packet_valid"] = snapshot.lab_context.workbench_gcr.get("valid",false)
		event["workbench_refusal"] = snapshot.lab_context.workbench_refusal
		event["publication_mode"] = mode
	_append_render_cadence_event_locked(event,generation)


func _publish_snapshot(
	worker_step_time_ms: float,
	paused: bool,
	render_snapshot_interval_usec: int,
	force_render_full_refresh: bool = false,
	rigid_body_states: PackedFloat32Array = PackedFloat32Array(),
	rigid_body_epoch: int = 0
) -> void:
	# A binding may quarantine between ticks (an edit, coupling or observation).
	# Native health, not only simulation_tick's return, owns publication admission.
	if _world.has_method(&"has_failed") and _world.has_failed():
		_simulation_failed = true
	if _simulation_failed:
		_publish_failure_snapshot()
		return
	# Reserve exactly one identity for both publications from this owner turn.
	# The physical bridge's duplicate fence must never see competing sequences.
	_snapshot_serial += 1
	var copy_start_usec: int = Time.get_ticks_usec()
	var now_usec: int = Time.get_ticks_usec()
	var render_exchange_time_ms: float = 0.0
	var hard_surface_packet_time_ms: float = 0.0
	var render_serial_before: int = _pending_render_snapshot_serial
	var render_generation_advanced: bool = false
	var acknowledged_render_serial: int = 0
	var ack_observed_usec: int = 0
	var ack_gated_publication: bool = false
	var trace_generation: int = 0
	var offered_body_sample: int = -1
	var offered_body_publication: int = 0
	var render_exchange_started_usec: int = 0
	var render_exchange_completed_usec: int = 0
	var native_render_capture_usec: int = 0
	var native_render_status: int = -1
	var native_render_recovery_status: int = -1
	var render_full_refresh_requested: bool = false
	_mutex.lock()
	acknowledged_render_serial = _acknowledged_render_snapshot_serial
	ack_observed_usec = Time.get_ticks_usec()
	ack_gated_publication = _engine_lab_ack_gated_publication
	trace_generation = _render_cadence_trace_generation if _render_cadence_trace_active else 0
	offered_body_sample = int(_workbench_sample.states[10]) \
		if not _workbench_sample.is_empty() and not _workbench_sample.states.is_empty() else -1
	offered_body_publication = _rigid_body_publication
	if trace_generation > 0 and acknowledged_render_serial > _render_cadence_trace_last_ack:
		_append_render_cadence_event_locked({"kind":"worker_ack",
			"start_usec":ack_observed_usec,"completed_usec":ack_observed_usec,
			"render_serial":acknowledged_render_serial,"previous_serial":_render_cadence_trace_last_ack,
			"initial_observation":_render_cadence_trace_last_ack < 0,
			"world_generation":_world_generation,"tick_index":int(_world.tick_index),
			"pending_render_serial":_pending_render_snapshot_serial,
			"pending_patch_count":_pending_render_patch_rectangles.size()/RENDER_PATCH_METADATA_STRIDE,
			"pending_patch_bytes":_pending_render_patch_cells.size()},trace_generation)
		_render_cadence_trace_last_ack = acknowledged_render_serial
	render_full_refresh_requested = _render_full_refresh_requested
	_render_full_refresh_requested = false
	_mutex.unlock()
	_observe_render_acknowledgement(acknowledged_render_serial)
	var force_terrain_refresh: bool = force_render_full_refresh
	force_render_full_refresh = (force_render_full_refresh or render_full_refresh_requested
		or _world_generation != _pending_render_world_generation or _pending_render_recovery_required)
	if (
		_pending_render_snapshot_serial > 0
		and acknowledged_render_serial >= _pending_render_snapshot_serial
	):
		_clear_pending_render_patches()
	var workbench_physics: bool = _workbench_extent != Vector2i.ZERO
	if not workbench_physics:
		_mutex.lock()
		_published_physics_snapshot = null
		_mutex.unlock()
	var render_due: bool = (
		force_render_full_refresh
		or (
			_world.revision != _last_attempted_render_revision
			and now_usec - _last_render_snapshot_usec >= render_snapshot_interval_usec
		)
	)
	var render_gate_holding: bool = render_due and ack_gated_publication \
		and _pending_render_snapshot_serial > acknowledged_render_serial and not force_render_full_refresh
	# A rejected upload cannot be ACKed. Explicit resync and accepted World
	# replacement must therefore bypass this diagnostic-only publication gate;
	# otherwise a missing/corrupt payload would prevent its own repair forever.
	if render_gate_holding:
		_render_publication_gate_holds += 1
		if trace_generation > 0:
			_append_render_cadence_event({"kind":"render_gate_hold",
				"start_usec":now_usec,"completed_usec":Time.get_ticks_usec(),
				"world_generation":_world_generation,"tick_index":int(_world.tick_index),
				"revision":int(_world.revision),"pending_render_serial":_pending_render_snapshot_serial,
				"acknowledged_render_serial":acknowledged_render_serial},trace_generation)
	if render_due and not render_gate_holding:
		var render_exchange_start_usec: int = Time.get_ticks_usec()
		render_exchange_started_usec = render_exchange_start_usec
		if _world.has_method(&"take_render_snapshot"):
			_pending_render_recovery_required = force_render_full_refresh
			var packet: Dictionary = _take_native_render_snapshot(force_render_full_refresh)
			native_render_capture_usec = Time.get_ticks_usec() - render_exchange_start_usec
			native_render_status = int(packet.get("status", -1))
			_append_native_render_packet(packet)
			if _pending_render_recovery_required and not force_render_full_refresh:
				var recovery_started_usec: int = Time.get_ticks_usec()
				var recovery_packet: Dictionary = _take_native_render_snapshot(true)
				native_render_capture_usec += Time.get_ticks_usec() - recovery_started_usec
				native_render_recovery_status = int(recovery_packet.get("status", -1))
				_append_native_render_packet(recovery_packet)
		else:
			_snapshot_cells = PackedByteArray(_world.get_cells())
			_fallback_render_snapshot_serial += 1
			_pending_render_snapshot_serial = _fallback_render_snapshot_serial
			_pending_render_channels = 1
			_pending_render_full_refresh = true
			_pending_render_patch_rectangles = PackedInt32Array([
				0,
				0,
				CyberCellWorld.WORLD_WIDTH,
				CyberCellWorld.WORLD_HEIGHT,
				0,
				CyberCellWorld.WORLD_WIDTH,
			])
			_pending_render_patch_cells = _snapshot_cells
			_pending_render_payload_generation += 1
		_last_attempted_render_revision = _world.revision
		_last_render_snapshot_usec = now_usec
		if _pending_render_snapshot_serial > render_serial_before:
			_snapshot_world_revision = _world.revision
			_pending_render_world_generation = _world_generation
			_pending_render_tick_index = int(_world.tick_index)
			_pending_render_generated_usec = now_usec
			_pending_render_character_position = _character.position
			_pending_render_character_velocity = _character.velocity
			_pending_render_character_grounded = _character.grounded
			_pending_render_rigid_body_states = rigid_body_states.duplicate()
			_pending_render_simulation_time_ms = _world.simulation_time_ms
			_pending_render_worker_step_time_ms = worker_step_time_ms
			_pending_render_worker_overruns = _worker_overruns
			render_generation_advanced = true
		render_exchange_completed_usec = Time.get_ticks_usec()
		render_exchange_time_ms = float(render_exchange_completed_usec-render_exchange_start_usec)/1000.0
	hard_surface_packet_time_ms = _refresh_hard_surface_snapshot(force_terrain_refresh, rigid_body_epoch, now_usec)
	var current_hard_surface_revision: int = int(_world.hard_surface_revision)
	var copy_time_ms: float = float(Time.get_ticks_usec() - copy_start_usec) / 1000.0
	var publication_start_usec: int = Time.get_ticks_usec()

	var snapshot: CyberSimulationSnapshot = CyberSimulationSnapshot.new()
	snapshot.actor_prototypes = _actor_session.snapshot()
	snapshot.actor_usables = _usable_session.snapshot()
	snapshot.rigid_body_epoch = rigid_body_epoch
	snapshot.physical_actor_effects = _physical_effect_receipts.duplicate(true)
	snapshot.physical_actor_effect_admission = physical_actor_effect_admission()
	snapshot.physical_usables = _physical_usables.snapshot()
	_mutex.lock()
	snapshot.physical_usables["admission"] = _physical_usable_admission.duplicate(true)
	_mutex.unlock()
	snapshot.actor_prototype_status = _actor_prototype_status
	snapshot.actor_prototype_reset_serial = _actor_prototype_result_serial
	snapshot.actor_prototype_reset_applied = _actor_prototype_reset_applied
	snapshot.serial = _snapshot_serial
	snapshot.published_usec = Time.get_ticks_usec()
	snapshot.physics_world_generation = _world_generation
	if _last_native_tick_world_generation == _world_generation:
		snapshot.last_native_tick_started_usec = _last_native_tick_started_usec
		snapshot.last_native_tick_completed_usec = _last_native_tick_completed_usec
		snapshot.last_native_tick_world_generation = _last_native_tick_world_generation
		snapshot.last_native_tick_body_sample = _last_native_tick_body_sample
		snapshot.last_native_tick_body_publication = _last_native_tick_body_publication
		snapshot.last_native_tick_lateness_usec = _last_native_tick_lateness_usec
	snapshot.world_revision = _snapshot_world_revision
	snapshot.simulation_world_revision = int(_world.revision)
	snapshot.hard_surface_revision = _snapshot_hard_surface_revision
	snapshot.cells = _snapshot_cells
	snapshot.render_snapshot_serial = _pending_render_snapshot_serial
	snapshot.render_acknowledged_serial = acknowledged_render_serial
	snapshot.render_ack_observed_usec = ack_observed_usec
	snapshot.render_publication_ack_gated = ack_gated_publication
	snapshot.render_publication_gate_holds = _render_publication_gate_holds
	snapshot.render_pending_patch_count = _pending_render_patch_rectangles.size()/RENDER_PATCH_METADATA_STRIDE
	snapshot.render_pending_patch_bytes = _pending_render_patch_cells.size()
	snapshot.offered_body_sample = offered_body_sample
	snapshot.offered_body_publication = offered_body_publication
	snapshot.render_world_generation = _pending_render_world_generation
	snapshot.render_channels = _pending_render_channels
	snapshot.render_full_refresh = _pending_render_full_refresh
	snapshot.render_tick_index = _pending_render_tick_index
	snapshot.render_generated_usec = _pending_render_generated_usec
	snapshot.render_character_position = _pending_render_character_position
	snapshot.render_character_velocity = _pending_render_character_velocity
	snapshot.render_character_grounded = _pending_render_character_grounded
	snapshot.render_rigid_body_states = _pending_render_rigid_body_states
	snapshot.render_simulation_time_ms = _pending_render_simulation_time_ms
	snapshot.render_worker_step_time_ms = _pending_render_worker_step_time_ms
	snapshot.render_worker_overruns = _pending_render_worker_overruns
	snapshot.hard_surface_rectangles = _snapshot_hard_surface_rectangles
	snapshot.hard_surface_rectangles_valid = _snapshot_hard_surface_rectangles_valid
	snapshot.hard_surface_chunk_rectangles = _snapshot_hard_surface_chunk_rectangles
	snapshot.hard_surface_chunk_rectangles_valid = (
		_snapshot_hard_surface_chunk_rectangles_valid
	)
	snapshot.character_position = _character.position
	snapshot.character_velocity = _character.velocity
	snapshot.character_grounded = _character.grounded
	snapshot.player_representation = (
		("sampled-baseline" if _character.runtime_enclosure_recovery_enabled else "sampled-burial-safe")
		if _sampled_character_enabled
		else "barrel-rapier"
	)
	snapshot.player_body_id = 0 if _sampled_character_enabled else 1
	if not snapshot.actor_prototypes.is_empty():
		snapshot.player_representation = "actor-prototype/" + str(snapshot.actor_prototypes.models[0])
	snapshot.current_rigid_body_states = rigid_body_states.duplicate()
	snapshot.consumed_rigid_body_publication = _lockstep_completed_publication
	snapshot.lockstep_fence_active = _lockstep_fence_applies()
	snapshot.character_runtime_recovery_enabled = (
		_character.runtime_enclosure_recovery_enabled
	)
	snapshot.character_runtime_enclosed = _character.runtime_enclosed
	snapshot.character_runtime_recovery_attempts = _character.runtime_recovery_attempts
	snapshot.character_runtime_recovery_successes = _character.runtime_recovery_successes
	snapshot.character_runtime_recovery_upward_cells = _character.runtime_recovery_upward_cells
	snapshot.character_invalid_spawn_recovery_attempts = (
		_character.invalid_spawn_recovery_attempts
	)
	snapshot.character_invalid_spawn_recovery_successes = (
		_character.invalid_spawn_recovery_successes
	)
	snapshot.character_last_recovery_kind = _character.last_recovery_kind
	snapshot.character_last_recovery_offset = _character.last_recovery_offset
	snapshot.tick_index = _world.tick_index
	snapshot.moves_last_tick = _world.moves_last_tick
	snapshot.scanned_last_tick = _world.scanned_last_tick
	snapshot.dormant_cells_skipped_last_tick = _world.dormant_cells_skipped_last_tick
	snapshot.active_blocks_last_tick = _world.active_blocks_last_tick
	snapshot.eligible_blocks_last_tick = _world.eligible_blocks_last_tick
	snapshot.adaptive_block_stride_last_tick = _world.adaptive_block_stride_last_tick
	snapshot.deferred_blocks_last_tick = _world.deferred_blocks_last_tick
	snapshot.frozen_blocks_last_tick = _world.frozen_blocks_last_tick
	snapshot.scheduler_jobs_last_tick = _world.scheduler_jobs_last_tick
	snapshot.scheduler_parallel_phases_last_tick = _world.scheduler_parallel_phases_last_tick
	snapshot.scheduler_thread_capacity_hint = _scheduler_thread_capacity_hint
	snapshot.native_worker_request = _native_worker_request
	snapshot.native_worker_participation = _sample_worker_participation(now_usec)
	snapshot.backend_name = _backend_name
	snapshot.sparse_flight_moves_last_tick = _world.sparse_flight_moves_last_tick
	snapshot.rigid_body_results = _world.rigid_body_results() if _workbench_extent == Vector2i.ZERO else PackedFloat32Array()
	snapshot.rigid_body_contacts_last_tick = _world.rigid_body_contacts_last_tick
	snapshot.rigid_body_displaced_last_tick = _world.rigid_body_displaced_last_tick
	snapshot.rigid_body_unresolved_last_tick = _world.rigid_body_unresolved_last_tick
	snapshot.simulation_time_ms = _world.simulation_time_ms
	snapshot.worker_step_time_ms = worker_step_time_ms
	snapshot.snapshot_copy_time_ms = copy_time_ms
	snapshot.render_exchange_time_ms = render_exchange_time_ms
	snapshot.hard_surface_packet_time_ms = hard_surface_packet_time_ms
	snapshot.worker_overruns = _worker_overruns
	if _world.has_method(&"get_tick_failure_count"):
		snapshot.tick_failure_count = int(_world.get_tick_failure_count())
		snapshot.last_tick_error = str(_world.get_last_tick_error())
	snapshot.paused = paused
	snapshot.lab_context = {
		"tick":snapshot.tick_index,
		"paused":paused,
		"visited_cells":snapshot.scanned_last_tick,
		"active_blocks":snapshot.active_blocks_last_tick,
		"moves":snapshot.moves_last_tick,
		"active":_lab_active,
		"floor":_lab_floor,
		"status":_lab_status,
		"inputs":_lab_inputs.duplicate(true),
		"input_limit":256,
		"profile":_lab_profile.duplicate(true),
		"profile_hash":_lab_profile_hash,
		"player_environment_profile":_player_environment_profile.duplicate(true),
		"actor_prototypes":snapshot.actor_prototypes,
		"actor_usables":snapshot.actor_usables,
		"sampled_character_enabled":_sampled_character_enabled,
		"sampled_runtime_recovery_enabled":(
			_character.runtime_enclosure_recovery_enabled
		),
		"scenario_request_serial":_scenario_request_serial,
		"scenario_request_applied":_scenario_request_applied,
		"water_exit_request_serial":_water_exit_request_serial,
		"water_exit_request_applied":_water_exit_request_applied,
		"micro_active":_micro_active,
		"liquid_solver_policy":_liquid_policy_receipt_snapshot(),
		"native_default_demo":_default_liquid_origin(),
		"liquid_host_observation":_default_liquid_identity.duplicate(true) \
			if int(_default_liquid_origin().get("session_generation",-1)) == int(_default_liquid_identity.get("session_generation",-2)) \
			else _scenario_host.liquid_host_observation(),
		"liquid_construction_receipt":_world.get_applied_liquid_construction_receipt() \
			if _world.has_method(&"get_applied_liquid_construction_receipt") else {},
		"liquid_construction_attempt":_world.get_liquid_construction_attempt() \
			if _world.has_method(&"get_liquid_construction_attempt") else {},
		"microscenario":_scenario_host.summary() if _lab_active else {},
		"micro_capture_serial":_micro_capture_serial,
		"micro_capture":_micro_capture, # Immutable one-slot result; replaced, never mutated.
		"water_active":_water_lab_active,
		"water_policy":_water_policy.duplicate(true),
		"water_policy_hash":_water_policy_hash,
		"water_policy_provenance":_water_policy_provenance.duplicate(true),
		"water_recipe_hash":_water_recipe_hash,
		"water_blind_label":_water_blind_label,
		"water_actions":_water_action_history.duplicate(true),
		"water_observations":_water_observations.duplicate(true),
		"water_accounting":{
			"initial_integer":_water_initial_integer,
			"initial_requested_numerator_255":_water_initial_requested_numerator_255,
			"initial_quantization_error_numerator_255":_water_initial_quantization_error_numerator_255,
			"explicit_source":_water_explicit_source,
			"explicit_sink":_water_explicit_sink,
			"outflow":0,
			"current":_water_current_integer if _water_lab_active else 0,
		},
	}
	if _workbench_extent != Vector2i.ZERO:
		var response_usec := _coupling_response_time(snapshot)
		if _workbench_display.get("coupling_only",false) and response_usec < 0:
			# A later authoring/status publication may change the World without
			# changing the offered body sample. Retire its stale force packet and
			# allow the SAME offered sample to prepare against the new World.
			_workbench_result = {}
			_workbench_display = {}
			_workbench_completed_sample = -1
			_workbench_prepared_sample = -1
			_coupling_rounds_remaining = 0
		snapshot.lab_context["coupling_response_usec"] = response_usec
		snapshot.lab_context["workbench_gcr"] = _workbench_result
		if _m4_live: snapshot.lab_context["object_shard_m4"] = _m4_last_frame
		snapshot.lab_context["workbench_display"] = _workbench_display
		# The immutable geometry packet is throttled; this revision identifies
		# edits already present at the same completion as the body response.
		snapshot.lab_context["workbench_hard_surface_revision"] = current_hard_surface_revision
		snapshot.lab_context["workbench_completed_sample"] = _workbench_completed_sample
		snapshot.lab_context["workbench_refusal"] = _workbench_refusal
		snapshot.lab_context["workbench_source"] = _workbench_source.receipt()
		snapshot.lab_context["workbench_equipment"] = _workbench_equipment.receipt()
		_mutex.lock()
		snapshot.lab_context["workbench_emitters"] = _workbench_emitter_receipts.duplicate(true)
		_mutex.unlock()
		snapshot.lab_context["workbench_step_serial"] = _workbench_step_serial
		snapshot.lab_context["workbench_pause_ack_serial"] = _workbench_pause_ack_serial
		if _world.has_method(&"get_water_spray"):
			var spray: Dictionary = _world.get_water_spray()
			spray["receipt"] = _water_spray_receipt.duplicate(true)
			snapshot.lab_context["water_spray"] = spray
		if _world.has_method(&"get_wave_flow_status"):
			snapshot.lab_context["wave_flow"] = _world.get_wave_flow_status()
	# Finish all native observations before either mailbox exposes a healthy
	# turn. A getter can discover a fault even after a successful native tick.
	if _world.has_method(&"has_failed") and _world.has_failed():
		_simulation_failed = true
	if _physics_causal_trace and trace_generation > 0 and workbench_physics:
		var event: Dictionary = _workbench_phase_event("native_observations_ready",
			copy_start_usec,Time.get_ticks_usec(),_workbench_consumed_sample,
			"native_failed" if _simulation_failed else "healthy",_world_generation,
			snapshot.tick_index,current_hard_surface_revision)
		event["completed_body_sample"] = _workbench_completed_sample
		_append_render_cadence_event(event,trace_generation)
	if _simulation_failed:
		_publish_failure_snapshot()
		return
	if workbench_physics and not _combined_physics_publication:
		var physics_completion: CyberSimulationSnapshot = _publish_workbench_physics_snapshot(snapshot, trace_generation)
		if physics_completion != null:
			snapshot.physics_handoff_usec = physics_completion.physics_handoff_usec
			snapshot.first_physics_handoff_usec = physics_completion.first_physics_handoff_usec
	# The early mailbox can overlap owned material copies and metadata packing.
	_refresh_published_render_payload()
	snapshot.render_patch_rectangles = _published_render_patch_rectangles
	snapshot.render_patch_cells = _published_render_patch_cells
	if render_generation_advanced:
		var render_micro: Dictionary = snapshot.lab_context.get("microscenario", {})
		var render_presentation: Dictionary = render_micro.get("presentation", {})
		var render_profile: Dictionary = snapshot.lab_context.get("profile", {})
		_pending_render_context = {
			# This stamp travels with this material publication, not a newer
			# status snapshot that happens to repeat its pending render payload.
			"native_completed_usec":_last_native_tick_completed_usec \
				if _last_native_tick_world_generation == _world_generation else -1,
			"actor_prototypes": snapshot.actor_prototypes.duplicate(true),
			"actor_usables": snapshot.actor_usables.duplicate(true),
			"micro_active": bool(snapshot.lab_context.get("micro_active", false)),
			"profile": {"name": str(render_profile.get("name", ""))},
			"profile_hash": str(snapshot.lab_context.get("profile_hash", "")),
			"water_policy_hash": str(snapshot.lab_context.get("water_policy_hash", "")),
			"player_environment_profile": snapshot.lab_context.get(
				"player_environment_profile",
				{}
			).duplicate(true),
			"microscenario": {
				"id": str(render_micro.get("id", "")),
				"definition_hash": str(render_micro.get("definition_hash", "")),
				"source_recipe": str(render_micro.get("source_recipe", "")),
				"source_recipe_hash": str(render_micro.get("source_recipe_hash", "")),
				"seed": int(render_micro.get("seed", 0)),
				"mode": str(render_micro.get("mode", "")),
				"presentation": {
					"profile": str(render_presentation.get("profile", "")),
				},
			},
		}
		if _workbench_extent != Vector2i.ZERO and _workbench_display.get("revision",-1) == _snapshot_world_revision:
			_pending_render_context["workbench_display"] = _workbench_display
		_freeze_capture(_pending_render_context)
	snapshot.render_context = _pending_render_context
	snapshot.snapshot_publication_time_ms = float(
		Time.get_ticks_usec() - publication_start_usec
	) / 1000.0

	_mutex.lock()
	snapshot.worker_handoff_usec = Time.get_ticks_usec()
	if render_generation_advanced and trace_generation > 0:
		_append_render_cadence_event_locked({"kind":"render_publication",
			"start_usec":render_exchange_started_usec,"completed_usec":render_exchange_completed_usec,
			"handoff_usec":snapshot.worker_handoff_usec,"snapshot_serial":snapshot.serial,
			"render_serial":snapshot.render_snapshot_serial,"world_generation":snapshot.render_world_generation,
			"tick_index":snapshot.render_tick_index,"revision":snapshot.world_revision,
			"generated_usec":snapshot.render_generated_usec,"body_sample":snapshot.last_native_tick_body_sample,
			"acknowledged_render_serial":acknowledged_render_serial,"ack_gated":ack_gated_publication,
			"forced_refresh_bypasses_ack":ack_gated_publication and force_render_full_refresh
				and render_serial_before > acknowledged_render_serial,
			"patch_count":snapshot.render_pending_patch_count,"patch_bytes":snapshot.render_pending_patch_bytes,
			"native_capture_usec":native_render_capture_usec,"native_capture_status":native_render_status,
			"native_force_full_requested":force_render_full_refresh,"native_recovery_status":native_render_recovery_status,
			"full_refresh":snapshot.render_full_refresh},trace_generation)
	if workbench_physics and _combined_physics_publication:
		var admitted: bool = _running and rigid_body_epoch == _physical_effect_epoch \
			and _workbench_sample.get("epoch", -1) == rigid_body_epoch
		if admitted and _record_owner_first_handoff: _record_first_handoff_locked(snapshot)
		_published_physics_snapshot = snapshot if admitted else null
		if _physics_causal_trace and trace_generation > 0 and _published_physics_snapshot != null:
			snapshot.physics_handoff_usec = snapshot.worker_handoff_usec
			_trace_workbench_handoff_locked(snapshot,trace_generation,"combined")
	_published_snapshot = snapshot
	_mutex.unlock()

	if workbench_physics: _notify_workbench_completion(rigid_body_epoch)


func _notify_workbench_completion(rigid_body_epoch: int) -> void:
	if _notify_sample_completion and _workbench_completed_sample >= 0 \
			and (_last_notified_sample != _workbench_completed_sample or _last_notified_epoch != rigid_body_epoch):
		_last_notified_sample = _workbench_completed_sample
		_last_notified_epoch = rigid_body_epoch
		workbench_sample_completed.emit()


func has_failed() -> bool:
	_mutex.lock()
	var failed: bool = _published_snapshot != null and _published_snapshot.simulation_failed
	_mutex.unlock()
	return failed


func _publish_failure_snapshot() -> void:
	_actor_session.set_suspended(true)
	# Copy the last valid publication, never partial cells/character/body results.
	# The previous snapshot and its packed payloads remain immutable.
	var previous: CyberSimulationSnapshot = _published_snapshot
	if (
		previous != null and previous.simulation_failed
		and previous.actor_prototype_reset_serial == _actor_prototype_result_serial
	):
		return
	var snapshot: CyberSimulationSnapshot = CyberSimulationSnapshot.new()
	if previous != null:
		for property: Dictionary in previous.get_property_list():
			if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				snapshot.set(property.name, previous.get(property.name))
	_snapshot_serial += 1
	snapshot.serial = _snapshot_serial
	snapshot.published_usec = Time.get_ticks_usec()
	snapshot.simulation_failed = true
	snapshot.actor_prototype_status = _actor_prototype_status
	snapshot.actor_prototype_reset_serial = _actor_prototype_result_serial
	snapshot.actor_prototype_reset_applied = _actor_prototype_reset_applied
	snapshot.paused = true
	snapshot.rigid_body_results = PackedFloat32Array()
	snapshot.failed_tick_index = int(_world.get_attempted_tick_index())
	snapshot.tick_failure_count = int(_world.get_tick_failure_count())
	snapshot.last_tick_error = str(_world.get_last_tick_error())
	_mutex.lock()
	_pending_emissions.clear()
	snapshot.worker_handoff_usec = Time.get_ticks_usec()
	_published_physics_snapshot = snapshot if _running else null
	_published_snapshot = snapshot
	_mutex.unlock()


func _take_native_render_snapshot(force_full: bool) -> Dictionary:
	# Value-only observation seam; ordinary native and publication policy is unchanged.
	return _world.take_render_snapshot(force_full)


func _observe_render_acknowledgement(_serial: int) -> void:
	pass # Test subclasses observe the exact mutex-latched ACK.


func _clear_pending_render_patches() -> void:
	_pending_render_full_refresh = false
	_pending_render_baseline_bytes = 0
	_pending_render_patch_rectangles = PackedInt32Array()
	_pending_render_patch_cells = PackedByteArray()
	_pending_render_payload_generation += 1


func _refresh_published_render_payload() -> void:
	if _published_render_payload_generation == _pending_render_payload_generation:
		return
	# A lone complete packet stays immutable. The first appended delta detaches
	# it from the worker journal. Once the journal contains deltas, every
	# publication needs its own bytes because subsequent appends mutate it.
	_published_render_patch_rectangles = _pending_render_patch_rectangles.duplicate()
	if _pending_render_baseline_bytes > 0 and _pending_render_patch_cells.size() == _pending_render_baseline_bytes:
		_published_render_patch_cells = _pending_render_patch_cells
	else:
		_published_render_patch_cells = _pending_render_patch_cells.duplicate()
	_published_render_payload_generation = _pending_render_payload_generation


func _append_native_render_packet(packet: Dictionary) -> void:
	var packet_cells: PackedByteArray = packet.get("cells", PackedByteArray())
	var packet_rectangles: PackedInt32Array = packet.get(
		"rectangles",
		PackedInt32Array()
	)
	if packet_cells.is_empty() or packet_rectangles.is_empty():
		return

	var packet_serial: int = int(packet.get("serial", 0))
	var packet_channels: int = int(packet.get("channels", 2))
	var packet_full_refresh: bool = bool(packet.get("full_refresh", false))
	var extent: Vector2i = _workbench_extent if _workbench_extent != Vector2i.ZERO else \
		Vector2i(CyberCellWorld.WORLD_WIDTH, CyberCellWorld.WORLD_HEIGHT)
	if packet_full_refresh:
		if packet_channels not in [1, 2] or packet_rectangles != PackedInt32Array([
				0, 0, extent.x, extent.y, 0, extent.x * packet_channels]) \
				or packet_cells.size() != extent.x * extent.y * packet_channels:
			_pending_render_recovery_required = true
			return
		_pending_render_patch_rectangles = packet_rectangles.duplicate()
		_pending_render_patch_cells = packet_cells
		_snapshot_cells = packet_cells
		_pending_render_baseline_bytes = packet_cells.size()
		_pending_render_full_refresh = true
		_pending_render_recovery_required = false
	else:
		if _pending_render_recovery_required:
			return
		var data_offset_base: int = _pending_render_patch_cells.size()
		var dirty_budget: int = maxi(CyberCellWorld.WORLD_WIDTH * CyberCellWorld.WORLD_HEIGHT, extent.x * extent.y) * 2
		var baseline_metadata: int = RENDER_PATCH_METADATA_STRIDE if _pending_render_baseline_bytes > 0 else 0
		if packet_channels not in [1, 2] \
				or (data_offset_base > 0 and packet_channels != _pending_render_channels) \
				or packet_rectangles.size() % RENDER_PATCH_METADATA_STRIDE != 0 \
				or data_offset_base - _pending_render_baseline_bytes + packet_cells.size() > dirty_budget \
				or _pending_render_patch_rectangles.size() - baseline_metadata + packet_rectangles.size() \
					> MAX_PENDING_RENDER_PATCHES * RENDER_PATCH_METADATA_STRIDE:
			_pending_render_recovery_required = true
			return
		if baseline_metadata > 0 and data_offset_base == _pending_render_baseline_bytes:
			_pending_render_patch_cells = _pending_render_patch_cells.duplicate()
		_pending_render_patch_cells.append_array(packet_cells)
		for metadata_offset: int in range(
			0,
			packet_rectangles.size(),
			RENDER_PATCH_METADATA_STRIDE
		):
			_pending_render_patch_rectangles.append(packet_rectangles[metadata_offset])
			_pending_render_patch_rectangles.append(packet_rectangles[metadata_offset + 1])
			_pending_render_patch_rectangles.append(packet_rectangles[metadata_offset + 2])
			_pending_render_patch_rectangles.append(packet_rectangles[metadata_offset + 3])
			_pending_render_patch_rectangles.append(
				packet_rectangles[metadata_offset + 4] + data_offset_base
			)
			_pending_render_patch_rectangles.append(packet_rectangles[metadata_offset + 5])

	# Native exchange serials restart on validated World replacement. Desktop
	# acknowledgements belong to the worker lifetime and must remain monotonic.
	_pending_render_snapshot_serial = maxi(_pending_render_snapshot_serial+1,packet_serial)
	_pending_render_channels = packet_channels
	_pending_render_payload_generation += 1
