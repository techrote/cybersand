class_name CyberSimulationWorker
extends RefCounted

const QuickLiquids = preload("res://scripts/quick_liquids.gd")
const TrackEnvironment = preload("res://scripts/pixeltanks/workbench_track_environment.gd")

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
const MaterialPrimitivesMailbox = preload("res://scripts/material_primitives_mailbox.gd")
const SIMULATION_HZ: float = 60.0
const FIXED_TIMESTEP: float = 1.0 / SIMULATION_HZ
const TICK_INTERVAL_USEC: int = 16667
const MAX_BACKLOG_TICKS: int = 3
const LOCKSTEP_POLL_USEC: int = 100
const WORKBENCH_SAMPLE_POLL_USEC: int = 250
const WORKBENCH_IDLE_HEARTBEAT_USEC: int = 250000
# Low 16 bits: material ID and its authored look.
const EMISSION_MATERIAL_MASK: int = 65535
const EMISSION_FLAGS_SHIFT: int = 16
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
# Web keeps the admitted command/ownership/publication path. The browser
# callback grants one owner turn; native pthreads parallelize that turn only.
var _synchronous_owner: bool = false
var _synchronous_turn_active: bool = false
var _synchronous_turns: int = 0
var _synchronous_turn_last_usec: int = 0
var _synchronous_turn_max_usec: int = 0
var _synchronous_turn_total_usec: int = 0
var _synchronous_lockstep_hold_start_usec: int = -1
var _synchronous_lockstep_hold_timed_out: bool = false
var _synchronous_next_tick_usec: int = -1
var _synchronous_rate_holds: int = 0
var _web_startup_refusal: String = ""
var _material_audition := MaterialAuditionMailbox.new() # All access under _mutex.
var _material_primitives := MaterialPrimitivesMailbox.new() # Instance-scoped; all access under _mutex.
var _native_worker_request: int = int(ProjectSettings.get_setting("cybersand/native_worker_threads", 0))
# The Linux test build uses the compiled native phased backend. Unsupported
# platforms retain the script world as a functional compatibility fallback.
var _world: Variant
var _gameplay_water: bool

# CMR-001: the ordinary owner may explicitly hand its joined native World to
# the main-thread mechanical owner. This is one custody transfer, not a second
# World or a second background loop. Retirement requires session replacement.
var _mechanical_lease_id: int = 0
var _mechanical_lease_active: bool = false
var _mechanical_replacement_required: bool = false
var _mechanical_lease_generation: int = -1
var _mechanical_native_generation: int = -1
var _mechanical_world_instance: int = 0
var _mechanical_published_tick: int = -1
var _mechanical_publication_fault: String = ""

var _mechanical_pump_started_usec: int = 0
var _mechanical_publication_pending: bool = false
var _mechanical_status_publication_pending: bool = false
var _mechanical_lease_pause: bool = true

func _init(gameplay_water: bool = false, synchronous_owner: bool = false) -> void:
	# Bounded identity generations must cover the same hard range as admission.
	# These two packed arrays cost 64 KiB together, independent of live actors.
	_physical_effect_generations.resize(PhysicalEffects.MAX_ACTORS)
	_physical_effect_generations.fill(0)
	_physical_usable_cancelled_generations.resize(PhysicalUsables.MAX_ACTORS)
	_physical_usable_cancelled_generations.fill(-1)
	_gameplay_water = gameplay_water
	_synchronous_owner = OS.has_feature("web") or synchronous_owner \
		or bool(ProjectSettings.get_setting("cybersand/web_force_synchronous_owner",false))
	if OS.has_feature("web"):
		_web_startup_refusal = preload("res://scripts/web_execution_policy.gd").worker_request_error(_native_worker_request)
		if _web_startup_refusal.is_empty() and not ClassDB.class_exists(&"CyberNativeCellWorld"):
			_web_startup_refusal = "The source-built native browser runtime is unavailable. Reload the complete evaluator through its preview server."
		if not _web_startup_refusal.is_empty():
			# Refuse before native construction can allocate an unsupported pool.
			# Main/Launcher display this reason; no alternative World is created.
			_simulation_failed = true
			return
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
var _scope_generation := -1
var _scope_request := Rect2i()
var _scope_basin := false
# Bounded, opt-in qualification of *applied* source coverage. The worker
# observes its own World after successful ticks. Only copied values leave it.
var _scope_probes := PackedVector2Array()
var _scope_trace: Array = []

var _frontier: RefCounted
const FrontierQueue = preload("res://scripts/workbench_frontier_queue.gd")

var _frontier_generation := -1

var _scope_reply := {}
var _scope_selected := Rect2i()
var _scope_selected_generation := -1
const Scope = preload("res://scripts/workbench_simulation_scope.gd")
const WaveLaw = preload("res://scripts/workbench_wave_law.gd")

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
# Only the experimental compiled slice path may request an extra worker quantum.
var _paint_native_burst: bool = OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES") == "1" and OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST") == "1"
var _paint_native_cycles: int = 0
var _paint_native_wall_usec: int = 0
var _paint_native_max_cycle_usec: int = 0
var _paint_native_max_steps: int = 0
var _paint_native_max_apply_steps: int = 0
var _paint_phase_profile: bool = OS.get_environment("CYBERSAND_PAINT_PHASE_PROFILE") == "1"
var _paint_phase_work: Dictionary = {}
# Qualification-only barriers, disabled unless explicitly enabled before startup.
var _paint_contract_gates: bool = OS.get_environment("CYBERSAND_PAINT_CONTRACT_GATES") == "1"
var _paint_contract_phase: String = ""
var _paint_contract_engaged: bool = false
var _paint_contract_released: bool = false
# Diagnostics only: a bounded barrier can consume the real 6ms quantum.
# Exclude that deliberate test wait from exactly one subsequent step admission.
var _paint_contract_same_cycle: bool = OS.get_environment("CYBERSAND_PAINT_CONTRACT_GATES") == "1" \
	and OS.get_environment("CYBERSAND_PAINT_CONTRACT_SAME_CYCLE") == "1" \
	and OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES") == "1" \
	and OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST") == "1"
var _paint_contract_injected: String = ""
var _paint_contract_same_cycle_witness: Dictionary = {}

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
const MATERIAL_CAPTURE_MAX_BYTES := preload("res://scripts/workbench_canvas_limits.gd").MATERIAL_BYTES
const MATERIAL_CAPTURE_TIMEOUT_USEC := 15000000
const PIXELBOATS_CHECKPOINT_MAX_BYTES := 512*1024*1024
const PIXELBOATS_CHECKPOINT_TIMEOUT_USEC := 60000000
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
var _resident_prefetch_inline_result: Dictionary = {}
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
	if _resident_prefetch_thread == null and _resident_prefetch_inline_result.is_empty():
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
		if _synchronous_owner and not OS.has_feature("threads"):
			# The candidate remains private and bounded; adoption on a later
			# owner turn retains cancellation, source and generation fences.
			_resident_prefetch_inline_result = _persistent_build_prefetch(request)
			_mutex.lock()
			_resident_private_preparations_started += 1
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
	if (_resident_prefetch_thread != null and _resident_prefetch_thread.is_alive()) \
			or (held and not cancelled and running): return
	var prepared: Dictionary = _resident_prefetch_thread.wait_to_finish() \
		if _resident_prefetch_thread != null else _resident_prefetch_inline_result
	_resident_prefetch_thread = null
	_resident_prefetch_inline_result = {}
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
# One private reservation/disposition for the existing lab slot, never a second
# work queue. Only the exclusive worker claims or executes a reserved Step.
var _paused_step_intent: Dictionary = {} # Mutex-owned: queued or claimed.
var _paused_step_disposition: Dictionary = {} # Mutex-owned copied terminal value.
var _paused_step_completion_ready: Dictionary = {} # One healthy publication, not pause ACK.
# Mutex-owned live scenario outcomes. Unacknowledged receipts are never evicted.
const LIVE_SCENARIO_RECEIPT_CAPACITY: int = 32
var _live_scenario_receipts: Dictionary = {}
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
# Diagnostic-only observations of one prepared physical admission. Keys carry
# their kind: *_at_usec absolute Time.get_ticks_usec(), *_duration_usec elapsed,
# *_count counts, *_flag 0/1 and *_id identifiers. They ride the Main-bound
# publication beside (never inside) its identity, readiness, receipt and hash
# inputs, and no admission, ownership or readiness decision reads them.
var _lab_request_usec: int = 0
var _admission_marks: Dictionary = {}
# The host of the current install only; cleared at every latch so a different
# host's earlier marks can never be merged into this transaction.
var _admission_host: CyberMicroScenarioHost
# Commit-turn observations, bound to the preparation token they describe.
var _prepared_ready_usec: int = 0
var _commit_marks: Dictionary = {}
var _commit_publication_pending: bool = false
var _commit_marks_published: Dictionary = {}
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
# PIXELBOATS: copied, generation-bound Water forcing commands. Admission is
# distinct from native application; the published request ID acknowledges it.
var _water_driver_requests: Array[Dictionary] = []
var _water_driver_receipt: Dictionary = {}
var _water_driver_request_serial: int = 0
# One change of the running Wave law at a time; a later one replaces it unread.
var _wave_law_request: Dictionary = {}
var _wave_law_receipt: Dictionary = {}
var _wave_law_serial: int = 0
var _wave_camera: Rect2i = Rect2i() # what distance detail is measured from, besides actors
var _wave_tiers_wanted: bool = false
var _workbench_step_serial: int = 0
var _completed_workbench_step_publication: bool = false # Worker-exclusive, consumed once.
var _workbench_completed_sample: int = -1
var _workbench_result: Dictionary = {}
var _track_cargo := preload("res://scripts/pixeltanks/workbench_tracked_cargo.gd").new()
var _track_delivery := {}

var _workbench_consumed_sample: Dictionary = {}
# Payload inventories remain with the same exclusive native World owner.
var _pixelflyers_payloads := preload("res://scripts/pixelflyers/payload_owner.gd").new()
var _pixelflyers_payload_cancelled := false
var _pixelflyers_cancelled_instances: Dictionary = {}
var _workbench_display: Dictionary = {}
var _workbench_retired_response: Dictionary = {}
var _workbench_refusal: String = ""
var _workbench_prepared_sample: int = -1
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

# Bind terminal outcomes to both the caller serial and owner admission revision.
func _finish_live_scenario_locked(command: Dictionary, status: String, reason: String) -> bool:
	var serial: int = int(command.get("scenario_request_serial",0))
	var receipt: Dictionary = _live_scenario_receipts.get(serial,{})
	if receipt.is_empty() or receipt.status != "pending" or int(receipt.revision) != int(command.get("_owner_request_revision",-1)):
		return false
	receipt.status = status
	receipt.reason = reason
	receipt.completed_usec = Time.get_ticks_usec()
	# Only the worker-side successful apply path reads its current generation.
	if status == "committed": receipt.world_generation = _world_generation
	return true

func live_scenario_outcome(serial: int) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = _live_scenario_receipts.get(serial,{}).duplicate(true)
	if not result.is_empty(): result.owner_running = _running
	_mutex.unlock()
	return result

func acknowledge_live_scenario_outcome(serial: int) -> void:
	_mutex.lock()
	var receipt: Dictionary = _live_scenario_receipts.get(serial,{})
	if not receipt.is_empty() and receipt.status != "pending":
		_live_scenario_receipts.erase(serial)
	_mutex.unlock()

func _finish_stopped_live_scenarios() -> void:
	_mutex.lock()
	for serial: int in _live_scenario_receipts:
		var receipt: Dictionary = _live_scenario_receipts[serial]
		if receipt.status == "pending":
			receipt.status = "stopped"
			receipt.reason = "Simulation worker stopped before scenario completion."
			receipt.completed_usec = Time.get_ticks_usec()
	_mutex.unlock()

func queue_lab(command: Dictionary, require_running: bool = false, track_live_receipt: bool = true) -> bool:
	# Legacy direct laboratory callers may stage a command before starting the
	# owner. Live application callers require an accepting worker instead.
	_mutex.lock()
	if require_running and not _running:
		_mutex.unlock()
		return false
	if _mechanical_lease_active:
		_lab_status = "Scene replacement and generic single-step commands yield to the active mechanical owner."
		_mutex.unlock()
		return false
	if _persistent_lease and (not command.has("scenario_reset") or \
			str(command.get("controlled_liquid_setup",{}).get("persistent_operation_id","")) != _persistent_operation_id \
			or not _persistent_prepared_info.is_empty() or not _lab_request.is_empty() or _world_change_inflight):
		_persistent_refusal = "The area continuation owner is frozen; retry after the operation."
		_mutex.unlock()
		return false
	var serial: int = int(command.get("scenario_request_serial",0))
	# The original Water Feel Main consumer owns its generation-fenced snapshot
	# receipt. It must not reserve a second, unconsumed live-scenario receipt.
	var track: bool = require_running and track_live_receipt and serial > 0 and str(command.get("controlled_liquid_setup",{}).get("persistent_operation_id","")).is_empty()
	if track and (_live_scenario_receipts.has(serial) or _live_scenario_receipts.size() >= LIVE_SCENARIO_RECEIPT_CAPACITY):
		_mutex.unlock()
		return false
	if _persistent_lease: _persistent_refusal = ""
	_cancel_queued_paused_step_locked("superseded_by_control")
	_publish_lab_request_locked(command, track)
	_mutex.unlock()
	return true


func _publish_lab_request_locked(command: Dictionary, track: bool = false) -> void:
	_paused_step_completion_ready = {}
	var serial: int = int(command.get("scenario_request_serial",0))
	_finish_live_scenario_locked(_lab_request,"superseded","A newer scene command replaced the queued scenario.")
	_material_audition.refuse_pending("A scene control command superseded the pending configuration.","scene_command")
	_lab_request_revision += 1
	_paint_epoch += 1
	_invalidate_art_locked("Canvas command changed")
	_lab_request = command.duplicate(true)
	_lab_request["_owner_request_revision"] = _lab_request_revision
	_lab_request_usec = Time.get_ticks_usec()
	if track:
		_live_scenario_receipts[serial] = {"serial":serial,"revision":_lab_request_revision,
			"status":"pending","reason":"","admitted_usec":Time.get_ticks_usec()}
	_pending_physical_effects.clear()
	_cancel_physical_usables_locked()
	if command.has("step") or command.has("reset") or command.has("water_reset") or command.has("scenario_reset") or command.has("default_liquid_reset") or command.has("floor"): _paused = true


func try_queue_paused_step(command: Dictionary, fence: Dictionary) -> Dictionary:
	# A deferred attempt must not change the slot, revisions, epochs or controls.
	if command.size()!=3 or not command.get("step") is bool or not command.step \
		or not command.get("workbench_step_serial") is int or not command.get("scenario_mode") is String:
		return {"accepted":false}
	for key: String in ["generation","tick","serial","pause_ack"]:
		if not fence.get(key) is int: return {"accepted":false}
	if int(fence.generation)<1 or int(fence.tick)<0 or int(fence.serial)<1 \
		or command.workbench_step_serial!=fence.serial: return {"accepted":false}
	_mutex.lock()
	var snapshot: CyberSimulationSnapshot = _published_snapshot
	var idle: bool = _running and _paused and _frame_command_paused \
		and not _mechanical_lease_active and not _mechanical_replacement_required \
		and not _persistent_lease and not _persistent_mode and _persistent_request.is_empty() \
		and _resident_prefetch_request.is_empty() and _paused_step_intent.is_empty() \
		and _lab_request.is_empty() and not _reset_requested and not _world_change_inflight \
		and not _reset_actor_prototype_request and _prepared_physical_publication.is_empty() \
		and _prepared_physical_frame_hold.is_empty() and _prepared_frame_hold.is_empty() \
		and _paused_step_inputs_idle_locked()
	var paused_proof: bool = snapshot!=null and snapshot.paused \
		and snapshot.lab_context.get("paused_step_cell_only") is bool and snapshot.lab_context.paused_step_cell_only \
		and _paint_context.get("paused") is bool and _paint_context.paused
	var completed_proof: bool = _paused_step_completion_matches_locked(snapshot) \
		and fence.get("completion_publication") is int and fence.get("completion_step_serial") is int \
		and fence.completion_publication==_paused_step_completion_ready.publication_serial \
		and fence.completion_step_serial==_paused_step_completion_ready.serial
	var matches: bool = snapshot!=null and not snapshot.simulation_failed and (paused_proof or completed_proof) \
		and snapshot.backend_name=="native-phased" \
		and snapshot.physics_world_generation==fence.generation and snapshot.tick_index==fence.tick \
		and snapshot.lab_context.get("workbench_refusal") is String and snapshot.lab_context.workbench_refusal.is_empty() \
		and snapshot.lab_context.get("workbench_step_serial") is int \
		and int(fence.serial)>int(snapshot.lab_context.workbench_step_serial) \
		and snapshot.lab_context.get("workbench_pause_ack_serial") is int \
		and int(snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=_workbench_pause_request_serial \
		and int(fence.pause_ack)>=_workbench_pause_request_serial \
		and _paint_context.get("generation") is int and _paint_context.get("tick") is int \
		and _paint_context.get("generation")==fence.generation \
		and _paint_context.get("tick")==fence.tick
	if not idle or not matches:
		_mutex.unlock()
		return {"accepted":false}
	_publish_lab_request_locked(command)
	var token: int = _lab_request_revision
	_lab_request["_paused_step_token"] = token
	_lab_request["_paused_step_generation"] = int(fence.generation)
	_lab_request["_paused_step_tick"] = int(fence.tick)
	_paused_step_intent = {"token":token,"generation":int(fence.generation),"tick":int(fence.tick),
		"serial":int(fence.serial),"state":"queued"}
	if completed_proof:
		# Revalidate the same completion-origin epochs again at owner claim.
		_paused_step_intent["completion_pause_request"] = _workbench_pause_request_serial
		_paused_step_intent["completion_paint_epoch"] = _paint_epoch
		_paused_step_intent["completion_authoring_generation"] = _authoring_generation
		_paused_step_intent["completion_settings_revision"] = _construction_settings_revision
	_paused_step_disposition = {}
	_mutex.unlock()
	return {"accepted":true,"token":token}


func _retire_paused_step_locked(status: String, reason: String) -> void:
	if _paused_step_intent.is_empty(): return
	_paused_step_disposition = _paused_step_intent.duplicate()
	_paused_step_disposition["state"] = status
	_paused_step_disposition["reason"] = reason
	_paused_step_disposition.make_read_only()
	_paused_step_intent = {}


func _cancel_queued_paused_step_locked(reason: String) -> void:
	if _paused_step_intent.is_empty() or _paused_step_intent.state!="queued": return
	if _lab_request.get("_paused_step_token",-1)==_paused_step_intent.token: _lab_request = {}
	_retire_paused_step_locked("cancelled",reason)


func _paused_step_inputs_idle_locked() -> bool:
	var states: Variant = _workbench_sample.get("states",PackedFloat64Array())
	var bodies: Variant = _workbench_sample.get("bodies",[])
	return _prepared_physical_publication.is_empty() and _prepared_physical_frame_hold.is_empty() \
		and _prepared_frame_hold.is_empty() and _pending_player_environment_profile.is_empty() \
		and not _paint_holds_slot_locked() and not _art_holds_slot_locked() \
		and not _legacy_edits_pending_locked() and not _material_capture_holds_slot_locked() \
		and not _material_audition.enabled and _workbench_source_commands.is_empty() \
		and _workbench_equipment_commands.is_empty() and _water_spray_requests.is_empty() \
		and _water_driver_requests.is_empty() and _wave_law_request.is_empty() \
		and _workbench_emitters.is_empty() and _rigid_body_states.is_empty() \
		and _pending_physical_effects.is_empty() and _pending_physical_usables.is_empty() \
		and _physical_usable_frame.is_empty() and states is PackedFloat64Array and states.is_empty() \
		and bodies is Array and bodies.is_empty()


func _paused_step_cell_only() -> bool:
	# Exclusive owner values only. Admission callers read this copied proof,
	# never a live World, actor, source or equipment object.
	return _backend_name=="native-phased" and _lab_active and _micro_active \
		and _workbench_extent!=Vector2i.ZERO and not _water_lab_active \
		and not _actor_session.active() \
		and not (_sampled_character_enabled and _scenario_host.player_enabled()) \
		and _workbench_consumed_sample.get("states",PackedFloat64Array()).is_empty() \
		and _workbench_consumed_sample.get("bodies",[]).is_empty() \
		and not bool(_workbench_source.receipt().get("armed",false)) \
		and not _workbench_equipment.configured and _water_spray_receipt.is_empty() and _water_driver_receipt.is_empty()


func _check_paused_step_owner(command: Dictionary, conflicting_turn: bool, claim: bool = false) -> bool:
	# First validate before controls; claim again after the original input
	# consumers immediately before the existing native tick. Later controls
	# remain next-turn work, without holding this mutex across execution.
	var generation: int = _world_generation
	var tick: int = int(_world.tick_index)
	var completed_serial: int = _workbench_step_serial
	var cell_only: bool = _paused_step_cell_only()
	_mutex.lock()
	var matches: bool = not _paused_step_intent.is_empty() \
		and command.get("_paused_step_token") is int \
		and command._paused_step_token==_paused_step_intent.token
	var completion_current: bool = not _paused_step_intent.has("completion_pause_request") or (
		_paused_step_intent.completion_pause_request==_workbench_pause_request_serial \
		and _workbench_pause_ack_serial>=_workbench_pause_request_serial \
		and _paused_step_intent.completion_paint_epoch==_paint_epoch \
		and _paused_step_intent.completion_authoring_generation==_authoring_generation \
		and _paused_step_intent.completion_settings_revision==_construction_settings_revision)
	var accepted: bool = matches and _paused_step_intent.state=="queued" and _running \
		and completion_current and not conflicting_turn and cell_only and not _simulation_failed \
		and _paused and _frame_command_paused and _lab_request_revision==_paused_step_intent.token \
		and not _reset_requested and not _mechanical_lease_active and not _persistent_lease \
		and _persistent_request.is_empty() and _resident_prefetch_request.is_empty() \
		and _paused_step_inputs_idle_locked() \
		and command.get("workbench_step_serial") is int \
		and int(command.workbench_step_serial)==int(_paused_step_intent.serial) \
		and int(_paused_step_intent.serial)>completed_serial \
		and generation==_paused_step_intent.generation and tick==_paused_step_intent.tick
	if accepted and claim: _paused_step_intent["state"] = "claimed"
	elif not accepted and matches: _retire_paused_step_locked("cancelled","owner_fence_changed")
	_mutex.unlock()
	return accepted


func _finish_paused_step(command: Dictionary, native_ticked: bool) -> void:
	var executed: bool = native_ticked and not _simulation_failed \
		and _world_generation==int(command.get("_paused_step_generation",-1)) \
		and int(_world.tick_index)==int(command.get("_paused_step_tick",-2))+1 \
		and _workbench_step_serial==int(command.get("workbench_step_serial",-1))
	_mutex.lock()
	if not _paused_step_intent.is_empty() and command.get("_paused_step_token",-1)==_paused_step_intent.token:
		if executed:
			# Keep the reservation until all native getters and healthy immutable
			# publication finish. An executed tick is not publication acceptance.
			_paused_step_intent["state"] = "executed"
		else: _retire_paused_step_locked("cancelled","native_tick_not_completed")
	_mutex.unlock()


func _publish_paused_step_locked(snapshot: CyberSimulationSnapshot, completion_cell_only: bool = false) -> void:
	# A ticket authorizes only the next admission from this exact healthy
	# publication. It never relabels the ticking turn as paused or advances ACK.
	_paused_step_completion_ready = {}
	if not _paused_step_intent.is_empty() and _paused_step_intent.state=="executed":
		var healthy: bool = _running and not snapshot.simulation_failed \
			and snapshot.physics_world_generation==_paused_step_intent.generation \
			and snapshot.tick_index==int(_paused_step_intent.tick)+1 \
			and snapshot.lab_context.get("workbench_step_serial",-1)==_paused_step_intent.serial
		if healthy and completion_cell_only and snapshot.serial>0 and _paused and _frame_command_paused \
			and _lab_request_revision==_paused_step_intent.token and _lab_request.is_empty() \
			and not _reset_requested and not _world_change_inflight \
			and snapshot.lab_context.get("workbench_refusal") is String and snapshot.lab_context.workbench_refusal.is_empty() \
			and snapshot.lab_context.get("workbench_pause_ack_serial") is int \
			and int(snapshot.lab_context.workbench_pause_ack_serial)==_workbench_pause_ack_serial \
			and int(snapshot.lab_context.workbench_pause_ack_serial)>=_workbench_pause_request_serial \
			and _paint_context.get("revision",-1)==snapshot.simulation_world_revision:
			_paused_step_completion_ready = {"publication_serial":snapshot.serial,
				"generation":snapshot.physics_world_generation,"tick":snapshot.tick_index,
				"serial":int(_paused_step_intent.serial),"pause_request":_workbench_pause_request_serial,
				"pause_ack":int(snapshot.lab_context.workbench_pause_ack_serial),
				"control_revision":_lab_request_revision,"paint_epoch":_paint_epoch,
				"authoring_generation":_authoring_generation,"settings_revision":_construction_settings_revision,
				"world_revision":snapshot.simulation_world_revision}
			_paused_step_completion_ready.make_read_only()
			snapshot.lab_context["paused_step_completion_ready"] = _paused_step_completion_ready.duplicate()
		_retire_paused_step_locked("completed" if healthy else "cancelled",
			"healthy_publication" if healthy else "publication_fence_changed")
	if not _paused_step_disposition.is_empty():
		snapshot.lab_context["paused_step_disposition"] = _paused_step_disposition.duplicate()


func _paused_step_completion_matches_locked(snapshot: CyberSimulationSnapshot) -> bool:
	# Copied values only. All ordinary admission/owner/physical fences still
	# apply; this replaces only the publication-paused evidence for that turn.
	var proof: Dictionary = _paused_step_completion_ready
	return not proof.is_empty() and snapshot!=null and not snapshot.simulation_failed \
		and _running and _paused and _frame_command_paused \
		and snapshot.backend_name=="native-phased" and snapshot.serial==proof.publication_serial \
		and snapshot.physics_world_generation==proof.generation and snapshot.tick_index==proof.tick \
		and snapshot.simulation_world_revision==proof.world_revision \
		and snapshot.lab_context.get("workbench_step_serial",-1)==proof.serial \
		and snapshot.lab_context.get("workbench_pause_ack_serial",-1)==proof.pause_ack \
		and proof.pause_request==_workbench_pause_request_serial and proof.pause_ack>=_workbench_pause_request_serial \
		and proof.control_revision==_lab_request_revision and proof.paint_epoch==_paint_epoch \
		and proof.authoring_generation==_authoring_generation and proof.settings_revision==_construction_settings_revision \
		and _paint_context.get("generation",-1)==proof.generation and _paint_context.get("tick",-1)==proof.tick \
		and _paint_context.get("revision",-1)==proof.world_revision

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

func prepared_physical_commit_marks() -> Dictionary:
	_mutex.lock()
	var copied: Dictionary = _commit_marks_published.duplicate()
	_mutex.unlock()
	return copied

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
	if current:
		_prepared_physical_ready = {"ready":ready,"reason":reason}
		_prepared_ready_usec = Time.get_ticks_usec()
	_mutex.unlock()
	return current

func _retire_prepared_physical_liquid(reason: String = "") -> void:
	if _pending_physical_liquid.is_empty(): return
	var retired_command: Dictionary = _pending_physical_liquid.command
	_pending_physical_liquid.bridge.discard_liquid_world(_world,int(_pending_physical_liquid.token))
	_pending_physical_liquid = {}
	_mutex.lock()
	if not reason.is_empty():
		_finish_live_scenario_locked(retired_command,"refused",reason)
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
	var ready_at_usec: int = _prepared_ready_usec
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
	_commit_marks = {"preparation_token_id":int(_pending_physical_liquid.token),
		"main_ready_at_usec":ready_at_usec,"worker_ready_seen_at_usec":Time.get_ticks_usec()}
	_commit_publication_pending = false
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

func _retire_workbench_world_locked() -> void:
	# Successful commit already requires zero carried material.
	if not _track_cargo.reset():
		_simulation_failed = true
		_lab_status = "Refused retirement of unresolved tracked inventory."
		return
	_track_delivery = {}

	# The existing successful prepared-commit retirement, shared by legacy
	# Water replacement only after its native World was accepted.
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
	_pixelflyers_payloads.reset()
	_pixelflyers_payload_cancelled = false
	_pixelflyers_cancelled_instances.clear()
	_water_driver_requests.clear()
	_water_driver_receipt = {}
	_wave_law_request = {}
	_wave_law_receipt = {}
	_published_physics_snapshot = null
	_workbench_result = {}
	_workbench_consumed_sample = {}
	_workbench_display = {}
	_workbench_retired_response = {}
	_workbench_completed_sample = -1
	_workbench_refusal = ""
	_workbench_prepared_sample = -1

func _commit_controlled_liquid_candidate(bridge: Variant, token: int, request_revision: int,
		settings_revision: int, command: Dictionary, definition: Dictionary, profile: Dictionary,
		owner_execution: Dictionary) -> Variant:
	var guard_started_usec: int = Time.get_ticks_usec()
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
		var sampled_usec: int = Time.get_ticks_usec()
		var values: Dictionary = bridge.prepared_liquid_world_values(_world,token)
		if values.is_empty():
			_prepared_liquid_owner_error = bridge.get_last_error()
			return false
		var marks: Dictionary = _admission_marks.duplicate()
		if _admission_host != null: marks.merge(_admission_host.admission_marks)
		marks["preparation_token_id"] = token
		marks["worker_guard_started_at_usec"] = guard_started_usec
		marks["worker_sampled_at_usec"] = sampled_usec
		marks["worker_values_at_usec"] = Time.get_ticks_usec()
		values.worker_admission_diagnostics = marks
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
	if completing: _commit_marks["worker_commit_started_at_usec"] = Time.get_ticks_usec()
	var committed: bool = bridge.commit_liquid_world(_world, token) if current else false
	if completing:
		_commit_marks["worker_commit_ended_at_usec"] = Time.get_ticks_usec()
		_commit_marks["committed_flag"] = 1 if committed else 0
		if bridge.has_method(&"get_last_liquid_commit_timing"):
			var native_commit: Dictionary = bridge.get_last_liquid_commit_timing()
			for key: Variant in native_commit:
				var name := str(key)
				if key is String and native_commit[key] is int and _commit_marks.size() < 40 and \
						(name.ends_with("_duration_usec") or name.ends_with("_duration_nsec")):
					_commit_marks["native_commit_" + name] = native_commit[key]
	if committed:
		_persistent_mode = not str(persistent_setup.get("persistent_operation_id","")).is_empty()
		_scheduler_thread_capacity_hint = int(_world.get_worker_threads())
		var accepted_setup: Dictionary = command.get("controlled_liquid_setup",{})
		if accepted_setup.has("workbench_worker_threads"):
			_native_worker_request = int(accepted_setup.workbench_worker_threads)
		_retire_workbench_world_locked()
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
		_admission_host = _scenario_host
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
		_admission_host = _scenario_host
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
		if water_setup.is_empty():
			# The legacy constructor has committed. The prior Workbench sample
			# must not become a body/cadence authority in the new Water World.
			_mutex.lock()
			_retire_workbench_world_locked()
			_workbench_sample = {}
			_workbench_extent = Vector2i.ZERO
			_rigid_body_states = PackedFloat32Array()
			_rigid_body_epoch = 0
			_set_physical_actor_epoch_locked(0)
			_mutex.unlock()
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
		_scenario_request_applied = true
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
		_admission_marks["worker_install_options_at_usec"] = Time.get_ticks_usec()
		_admission_host = install_host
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
var _growth_rule: Dictionary = {} # Mutex-owned.
var _quick_liquids: Variant = null # Mutex-owned. Null leaves the World as its maker set it.
var _choices_world: int = -1 # The World generation these were last given to.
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
		var args := OS.get_cmdline_user_args()
		var wetting := args.has("--sand-wetting")
		var mechanisms := 15 if args.has("--endampen-all") else 0
		var profiles := args.has("--material-primitives")
		var opt_in := wetting or mechanisms != 0 or profiles
		var factory := &"create_material_primitives_world"
		var available := ClassDB.class_has_method(&"CyberNativeCellWorld",factory)
		var startup_refusal := ""
		var native_world: Object
		if opt_in and available:
			# Configuration precedes the first cell construction. Never clear a
			# populated World merely to make a compact-state profile admissible.
			native_world = ClassDB.class_call_static(&"CyberNativeCellWorld",factory,
				_gameplay_water,wetting,mechanisms,profiles)
			if native_world == null:
				startup_refusal = "Native construction refused the requested material configuration."
				native_world = ClassDB.class_call_static(&"CyberNativeCellWorld",&"create_gameplay_world") if _gameplay_water else ClassDB.instantiate(&"CyberNativeCellWorld")
		else:
			native_world = ClassDB.class_call_static(&"CyberNativeCellWorld",&"create_gameplay_world") if _gameplay_water else ClassDB.instantiate(&"CyberNativeCellWorld")
		if native_world != null:
			if native_world.has_method(&"get_material_primitives_configuration"):
				_material_primitives.observe(native_world.get_material_primitives_configuration(),_world_generation)
			if opt_in and not available:
				startup_refusal = "This native build does not support the requested material configuration."
			if not startup_refusal.is_empty():
				_material_primitives.startup_refusal = startup_refusal
			return native_world
	if OS.get_cmdline_user_args().has("--sand-wetting") or OS.get_cmdline_user_args().has("--endampen-all") \
			or OS.get_cmdline_user_args().has("--material-primitives"):
		_material_primitives.startup_refusal = "Native material experiments require a matching native runtime."
	return CyberCellWorld.new()


func _material_primitives_refusal_locked() -> String:
	if not _running: return "The native owner is stopped."
	if _mechanical_lease_active or _mechanical_replacement_required:
		return "Replace the mechanically owned session before changing native material options."
	if _persistent_lease or _persistent_mode:
		return "Native material options are unavailable during persistent-area ownership."
	if _simulation_failed: return "The native World failed; recover it before changing material options."
	if not _material_primitives.configuration.get("ok",false) \
			or _material_primitives.observed_generation != _world_generation:
		return "This native owner has no healthy material-configuration interface."
	if _reset_requested or not _lab_request.is_empty() or _world_change_inflight \
			or not _prepared_physical_publication.is_empty():
		return "Wait for the pending native World replacement."
	if _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked() \
			or _material_capture_holds_slot_locked():
		return "Wait for the current native authoring transaction."
	return ""


func queue_material_primitives_configuration(kind: String, value: Variant,
		expected_generation: int) -> Dictionary:
	_mutex.lock()
	var answer: Dictionary = _material_primitives.submit(kind,value,expected_generation,
		_world_generation,_material_primitives_refusal_locked())
	_mutex.unlock()
	return answer


func get_material_primitives_configuration() -> Dictionary:
	_mutex.lock()
	var answer: Dictionary = _material_primitives.snapshot(_world_generation)
	answer["available"] = _material_primitives_refusal_locked().is_empty()
	_mutex.unlock()
	return answer


func acknowledge_material_primitives_configuration(request_sequence: int) -> bool:
	_mutex.lock()
	var answer: bool = _material_primitives.acknowledge(request_sequence)
	_mutex.unlock()
	return answer


func _refresh_material_primitives_configuration_locked() -> void:
	# Exclusive owner only (or constructor before thread start). An observed
	# generation belongs to this actual getter, never to a cached UI relabel.
	if _mechanical_lease_active or _persistent_lease: return
	if _material_primitives.observed_generation == _world_generation \
			and _material_primitives.observed_failed == _simulation_failed: return
	var observed: Dictionary = _world.get_material_primitives_configuration() \
		if _world.has_method(&"get_material_primitives_configuration") else {"ok":false}
	_material_primitives.observe(observed,_world_generation,_simulation_failed)


# What soft growth in mid-air does: every 0 ticks it stays; otherwise it is looked for
# that often and falls, unless the given cells (any material) are behind it. Kept
# here, so that a World installed later follows the same rule.
func set_growth_rule(every: int, extent: Vector2i, cells: PackedByteArray) -> void:
	_mutex.lock()
	_growth_rule = {"every":every,"extent":extent,"cells":cells}
	_choices_world = -1
	_mutex.unlock()


# Oil, acid, lava and their like fall fast and find their level. See quick_liquids.gd.
func set_quick_liquids(on: bool) -> void:
	_mutex.lock()
	_quick_liquids = on
	_choices_world = -1
	_mutex.unlock()


# Choices about how the running World behaves, given to each World as it arrives.
func _apply_running_choices() -> void:
	_mutex.lock()
	var rule: Dictionary = _growth_rule
	var quick: Variant = _quick_liquids
	var due: bool = _choices_world != _world_generation
	_choices_world = _world_generation
	_mutex.unlock()
	if not due or _simulation_failed or not _world.has_method(&"set_growth_fall"): return
	if quick != null: QuickLiquids.apply(_world,quick)
	if rule.is_empty(): return
	_world.set_growth_anchor(rule.extent,rule.cells)
	_world.set_growth_fall(int(rule.every))


func _consume_material_primitives_request() -> void:
	# Runs on the exclusive owner even when paused. Holding its mutex makes
	# generation validation, one bounded native setter and its receipt atomic
	# against Stop and newly admitted replacement requests.
	_mutex.lock()
	_refresh_material_primitives_configuration_locked()
	if _material_primitives.pending.is_empty():
		_mutex.unlock()
		return
	var request: Dictionary = _material_primitives.pending
	var refusal := _material_primitives_refusal_locked()
	if refusal.is_empty() and int(request.generation) != _world_generation:
		refusal = "The native World was replaced before this option could apply."
	if not refusal.is_empty():
		_material_primitives.refuse(refusal)
		_mutex.unlock()
		return
	var accepted := false
	if refusal.is_empty():
		match str(request.kind):
			"wetting": accepted = _world.set_sand_wetting_enabled(bool(request.value))
			"mechanisms": accepted = _world.set_absorption_mechanisms(int(request.value))
			"profiles": accepted = _world.set_behaviour_primitives_enabled(bool(request.value))
		if not accepted:
			refusal = "Native state ownership refused this option; the prior configuration is retained."
	var observed: Dictionary = _world.get_material_primitives_configuration() \
		if _world.has_method(&"get_material_primitives_configuration") else {"ok":false}
	_material_primitives.finish("applied" if accepted else "refused",observed,_world_generation,refusal)
	_mutex.unlock()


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


func _mechanical_admission_error_locked(expected_generation: int) -> String:
	if not _whole_scope_locked():
		return "Select Whole canvas in Details and wait for the area change before enabling Structures."

	if not _material_primitives.pending.is_empty():
		return "Wait for the native material-configuration receipt before transferring ownership."
	if _mechanical_lease_active or _mechanical_replacement_required:
		return "This native owner already transferred mechanical custody; replace the session."
	if not _running or _workbench_extent == Vector2i.ZERO:
		return "Open an ordinary native Workbench before enabling structures."
	if not _paused or not _frame_command_paused:
		return "Pause the Workbench before enabling structures."
	if _workbench_pause_ack_serial < _workbench_pause_request_serial:
		return "Wait for the native owner to acknowledge Pause."
	if expected_generation >= 0 and expected_generation != _world_generation:
		return "The native World changed before mechanical enablement."
	if _simulation_failed or not _workbench_refusal.is_empty():
		return "The native World is held; reset it before enabling structures."
	if _persistent_lease or _persistent_mode or not _resident_prefetch_request.is_empty():
		return "Persistent Areas cannot transfer native custody to this mechanical mode."
	if _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked() \
			or _material_capture_holds_slot_locked():
		return "Wait for authoring and capture receipts before enabling structures."
	if _world_change_inflight or _reset_requested or not _lab_request.is_empty() \
			or not _prepared_physical_publication.is_empty():
		return "Wait for the current World replacement before enabling structures."
	if not _pending_physical_effects.is_empty() or not _pending_physical_usables.is_empty() \
			or not _workbench_emitters.is_empty() \
			or (not _workbench_source_commands.is_empty() and (_workbench_source_commands.size()!=1 \
				or _workbench_source_commands[0].command!="stop")) \
			or not _workbench_equipment_commands.is_empty() or not _water_spray_requests.is_empty() \
			or not _water_driver_requests.is_empty() or not _wave_law_request.is_empty() \
			or not _pending_player_environment_profile.is_empty():
		return "Wait for pending commands (effects %d, uses %d, emitters %d, sources %d, equipment %d, spray %d, waves %d, profile %d)." % [
			_pending_physical_effects.size(), _pending_physical_usables.size(), _workbench_emitters.size(),
			_workbench_source_commands.size(), _workbench_equipment_commands.size(), _water_spray_requests.size(),
			_water_driver_requests.size()+int(not _wave_law_request.is_empty()), _pending_player_environment_profile.size()]
	return ""


var _mechanical_actor_identity: Dictionary = {}

func _mixed_sample_matches(identity: Dictionary, sample: Dictionary) -> bool:
	return not identity.is_empty() and identity.get("session",-1)==sample.get("session",-2) \
		and identity.get("epoch",-1)==sample.get("epoch",-2) \
		and int(identity.get("members",0))>0 and identity.members==sample.get("bodies",[]).size() \
		and int(identity.get("proxies",0))>0 and identity.proxies<=4064 \
		and sample.get("states",PackedFloat64Array()).size()==identity.proxies*CyberRigidBodyCoupling.GCR_INPUT_STRIDE

var _leased_equipment := false
var _leased_liquid := false

# `liquid`: valves, a drain and a nozzle go on working while the lease lasts, without the actors'
# own equipment. They take their turn between two completed intervals, as they do for Deckwalker.
func workbench_mechanical_acquire(expected_generation: int = -1, roster: Dictionary = {}, equipment: bool = false, liquid: bool = false) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return {"accepted":false,"reason":"Mechanical custody belongs to the main thread."}
	# Between synchronous callbacks the ordinary owner has already returned
	# and joined every native pool job. Never transfer during an active turn.
	if _synchronous_turn_active or (not _synchronous_owner and not _thread.is_started()):
		return {"accepted":false,"reason":"Mechanical enablement requires an idle owner boundary."}
	_mutex.lock()
	var reason: String = _mechanical_admission_error_locked(expected_generation)
	if not reason.is_empty():
		_mutex.unlock()
		return {"accepted":false,"reason":reason}
	# Stop is published before joining. No mutable native pointer is returned
	# until the previous owner and every native pool job have completed.
	_running = false
	_mutex.unlock()
	if _thread.is_started(): _thread.wait_to_finish()
	_mutex.lock()
	_running = true # Logical owner stays available to the existing edit mailboxes.
	reason = _mechanical_admission_error_locked(expected_generation)
	if reason.is_empty() and (_actor_session.active() or _sampled_character_enabled \
			or (roster.is_empty() and (not _rigid_body_states.is_empty() or not _workbench_sample.get("states",PackedFloat64Array()).is_empty() \
			or not _workbench_sample.get("bodies",[]).is_empty()))):
		reason = "Remove ordinary actors and controllers before enabling coherent structures (actors=%s, sampled=%s, generic=%d, Workbench=%d, states=%d)." % [
			_actor_session.active(),_sampled_character_enabled,_rigid_body_states.size(),
			_workbench_sample.get("bodies",[]).size(),_workbench_sample.get("states",PackedFloat64Array()).size()]
	# Opening the panel cancels input. The only queued command allowed
	# across this handoff is that cancellation. Consume it after joining:
	# a paused World that has already played would never get to it.
	if reason.is_empty() and not _workbench_source_commands.is_empty():
		_workbench_source.command(_workbench_source_commands.pop_front())
	if reason.is_empty() and not roster.is_empty():
		# The prepared actor graph retains a copy of its initial bodies.
		# Generic producers are fenced by set_rigid_body_states while this
		# roster is installed. Accept only that roster's own initial packet.
		if not _mixed_sample_matches(roster,_workbench_sample) or int(_workbench_sample.states[10])!=roster.serial \
				or _rigid_body_epoch!=roster.epoch or _rigid_body_states.size()!=roster.members*CyberRigidBodyCoupling.INPUT_STRIDE \
				or not _prepared_physical_frame_hold.is_empty():
			reason = "The paused Workbench roster or sample changed. Wait for the last actor step."
	if reason.is_empty() and (_water_lab_active or (_micro_active and _scenario_host.fixed_execution())):
		reason = "Registered experiments retain their own execution owner."
	if reason.is_empty() and (bool(_workbench_source.receipt().get("armed",false)) \
			or (_workbench_equipment.configured and not liquid and (not equipment or roster.is_empty()))):
		reason = "Disarm native sources and equipment before enabling coherent structures."
	if reason.is_empty() and (not is_instance_valid(_world) or not _world.is_class("CyberNativeCellWorld") \
			or not _world.has_method(&"mechanical_interval_status") or _world.has_failed()):
		reason = "The selected source-matched native mechanical runtime is unavailable."
	if reason.is_empty() and _world.has_method(&"get_water_driver") \
			and bool(_world.get_water_driver().get("settings",{}).get("enabled",false)):
		reason = "Turn off the maritime wave/current driver before transferring native custody to Structures."
	if not reason.is_empty():
		_mutex.unlock()
		# A refused transfer returns custody to the same original loop. It does
		# not reset the World, actor state, authored data or native tick.
		var resumed: Error = _resume_native_after_mechanical_refusal()
		if resumed != OK:
			reason += " Native owner restart failed (%d); restore the session." % resumed
			_mutex.lock()
			_running = false
			_simulation_failed = true
			_workbench_refusal = reason
			_mutex.unlock()
			_publish_failure_snapshot(reason)
		return {"accepted":false,"reason":reason,"native_owner_resumed":resumed == OK}
	_mechanical_lease_id += 1
	_mechanical_lease_active = true
	_mechanical_actor_identity = roster.duplicate()
	_leased_equipment = equipment and not roster.is_empty()
	_leased_liquid = liquid and not _leased_equipment
	_mechanical_replacement_required = true
	_mechanical_lease_generation = _world_generation
	_mechanical_native_generation = int(_world.get_liquid_policy_session_generation())
	_mechanical_world_instance = _world.get_instance_id()
	_mechanical_published_tick = int(_world.tick_index)
	_mechanical_lease_pause = true
	_mechanical_publication_pending = true
	_mechanical_status_publication_pending = true
	_published_physics_snapshot = null
	_workbench_result = {}
	_workbench_display = {}
	_workbench_retired_response = {}
	_workbench_consumed_sample = {}
	_workbench_sample = {}
	_workbench_prepared_sample = -1
	_workbench_completed_sample = -1
	var result: Dictionary = {"accepted":true,"reason":"Exclusive native custody transferred after join.",
		"world":_world,"generation":_world_generation,"lease_id":_mechanical_lease_id,
		"native_instance_id":_mechanical_world_instance,"native_tick":_mechanical_published_tick,
		"workers":int(_world.get_worker_threads()),"replacement_required":true}
	_mutex.unlock()
	return result


func _resume_native_after_mechanical_refusal() -> Error:
	if _synchronous_owner: return OK
	return _thread.start(Callable(self,"_worker_loop"))


func _mechanical_frontier_error(lease_id: int) -> String:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return "mechanical_owner_thread"
	if not _mechanical_lease_active or lease_id != _mechanical_lease_id: return "stale_mechanical_lease"
	if _thread.is_started(): return "native_worker_still_running"
	if not _mechanical_publication_fault.is_empty(): return _mechanical_publication_fault

	if not _running or _world_generation != _mechanical_lease_generation: return "native_owner_replaced"
	if not is_instance_valid(_world) or _world.get_instance_id() != _mechanical_world_instance \
			or int(_world.get_liquid_policy_session_generation()) != _mechanical_native_generation:
		return "native_world_replaced"
	if _world.has_failed(): return "native_world_failed"
	var boundary: Dictionary = _world.mechanical_interval_status(false)
	if str(boundary.get("phase","")) not in ["idle","complete","cancelled"]:
		return "Complete the native mechanical interval before authoring or publication."
	return ""


func workbench_mechanical_pump(lease_id: int, paused: bool = true) -> Dictionary:
	var reason: String = _mechanical_frontier_error(lease_id)
	if not reason.is_empty(): return {"accepted":false,"reason":reason}
	var before_revision: int = int(_world.revision)
	var before_tick: int = int(_world.tick_index)
	var before_pause: bool = _mechanical_lease_pause
	var before_pause_ack: int = _workbench_pause_ack_serial
	_mechanical_pump_started_usec = Time.get_ticks_usec()
	_mutex.lock()
	_paused = paused
	_mechanical_lease_pause = paused
	if (_leased_equipment or _leased_liquid) and not _workbench_equipment_commands.is_empty():
		for request: Dictionary in _workbench_equipment_commands:
			_workbench_equipment.command(_world,request,_workbench_extent)
		_workbench_equipment_commands.clear()
		_mechanical_status_publication_pending = true
	var paint_was_busy: bool = _paint_busy
	var emissions: Array[Vector4i] = _pending_emissions
	var cells: Array[Dictionary] = _pending_cell_emissions
	_pending_emissions = []
	_pending_cell_emissions = []
	_legacy_edit_inflight = not emissions.is_empty() or not cells.is_empty()
	var interest: Vector2i = _interest_center
	var origin: Vector2i = _view_origin
	var size: Vector2i = _view_size
	var horizontal: int = _horizontal_buffer
	var vertical: int = _vertical_buffer
	var window: bool = _simulation_window_enabled
	var cadence: bool = _cadence_lod_enabled
	var adhesion: bool = _liquid_surface_adhesion_enabled
	_mutex.unlock()
	apply_world_execution_settings(_world, _micro_active and _scenario_host.fixed_interest(),
		window,cadence,adhesion,interest,origin,size,horizontal,vertical)
	if _micro_active: _scenario_host.apply_interest()
	# Native paint_disc already uses the attached coherent-material coordinator
	# and its quantity ledger. No raw cell array or second scene owner is used.
	_apply_emissions(emissions,cells)
	_consume_paint(paused)
	_mutex.lock()
	_legacy_edit_inflight = false
	if paused and _frame_command_paused:
		_workbench_pause_ack_serial = _workbench_pause_request_serial
	_mechanical_status_publication_pending = _mechanical_status_publication_pending or paint_was_busy \
		or _render_full_refresh_requested or before_pause != paused or before_pause_ack != _workbench_pause_ack_serial
	_mutex.unlock()
	var changed: bool = int(_world.revision) != before_revision
	if _world.has_failed() or int(_world.tick_index) != before_tick:
		return {"accepted":false,"reason":"Native authoring failed or advanced semantic time.","changed":changed}
	return {"accepted":true,"changed":changed,"publication_required":changed or _mechanical_status_publication_pending,
		"revision":int(_world.revision),
		"native_tick":before_tick,"lease_id":lease_id}


func workbench_mechanical_publish(lease_id: int, step_serial: int = 0, sample: Dictionary = {},
		response: Dictionary = {}, accept_actor: Callable = Callable()) -> Dictionary:
	var reason := _mechanical_frontier_error(lease_id)
	if not reason.is_empty(): return {"accepted":false,"reason":reason}
	var tick: int = int(_world.tick_index)
	var advanced: bool = tick > _mechanical_published_tick
	if tick < _mechanical_published_tick or tick > _mechanical_published_tick + 1:
		return {"accepted":false,"reason":"A native mechanical publication skipped its semantic frontier."}
	if step_serial > _workbench_step_serial and not advanced:
		return {"accepted":false,"reason":"Single-step publication requires one completed native interval."}
	# Exclusive synchronous owner. The tick, sample and timing below are
	# provisional until the last native read AND the actor batch succeed.
	# No actor callable is stored or passed to a running worker.
	var previous: Dictionary = {}
	if advanced:
		previous = {
			"consumed":_workbench_consumed_sample, "sample":_workbench_sample,
			"completed":_workbench_completed_sample, "prepared":_workbench_prepared_sample,
			"result":_workbench_result, "display":_workbench_display,
			"start":_last_native_tick_started_usec, "end":_last_native_tick_completed_usec,
			"generation":_last_native_tick_world_generation,"body":_last_native_tick_body_sample,
			"publication":_last_native_tick_body_publication,"lateness":_last_native_tick_lateness_usec,
		}
		reason = _stage_mechanical_interval(tick,sample,response,accept_actor)
		if reason.is_empty() and _leased_liquid and not _mechanical_lease_pause:
			_workbench_equipment.before_tick(_world)
			if _world.has_failed(): reason = "mechanical_liquid_equipment_world"
	if reason.is_empty():
		var elapsed_ms: float = float(Time.get_ticks_usec() - _mechanical_pump_started_usec) / 1000.0 if _mechanical_pump_started_usec > 0 else 0.0
		reason = _compose_snapshot(elapsed_ms,_mechanical_lease_pause,_render_snapshot_interval_usec,
			_mechanical_publication_pending,PackedFloat32Array(),0 if _mechanical_actor_identity.is_empty() else _rigid_body_epoch,
			accept_actor if advanced and not _mechanical_actor_identity.is_empty() else Callable(),step_serial)
	if not reason.is_empty():
		# The raw native frontier cannot be retried, including by a status
		# publication. Hold this lease until its World is replaced.
		_mechanical_publication_fault = reason
		if advanced:
			_workbench_consumed_sample = previous.consumed
			_workbench_sample = previous.sample
			_workbench_completed_sample = previous.completed
			_workbench_prepared_sample = previous.prepared
			_workbench_result = previous.result
			_workbench_display = previous.display
			_last_native_tick_started_usec = previous.start
			_last_native_tick_completed_usec = previous.end
			_last_native_tick_world_generation = previous.generation
			_last_native_tick_body_sample = previous.body
			_last_native_tick_body_publication = previous.publication
			_last_native_tick_lateness_usec = previous.lateness
		return {"accepted":false,"reason":reason,"native_tick":tick,"native_advanced":advanced}
	_mechanical_publication_pending = false
	_mechanical_status_publication_pending = false
	return {"accepted":true,"reason":"published","native_tick":tick,"native_advanced":advanced,
		"snapshot_serial":_snapshot_serial,"step_serial":_workbench_step_serial,"lease_id":lease_id,
		"liquid":_published_snapshot.lab_context.get("workbench_equipment",{}) if advanced and (_leased_equipment or _leased_liquid) else {},
		"equipment":_published_snapshot.physical_usables if advanced and _leased_equipment else {}}


func _stage_mechanical_interval(tick: int, sample: Dictionary, response: Dictionary, accept_actor: Callable) -> String:
	_last_native_tick_started_usec = -1
	_last_native_tick_completed_usec = Time.get_ticks_usec()
	_last_native_tick_world_generation = _world_generation
	_last_native_tick_body_sample = -1
	_last_native_tick_body_publication = -1
	_last_native_tick_lateness_usec = 0
	if _mechanical_actor_identity.is_empty(): return ""
	if not accept_actor.is_valid() or not _mixed_sample_matches(_mechanical_actor_identity,sample):
		return "mechanical_actor_sample_missing"
	if response.get("sample_tick",-1)!=tick-1: return "missing_shared_response"
	var serial := int(sample.states[10])
	if serial == _workbench_completed_sample: return "stale_shared_sample"
	_workbench_consumed_sample = sample
	_workbench_sample = sample
	_workbench_completed_sample = serial
	_workbench_prepared_sample = serial
	_last_native_tick_body_sample = serial
	_capture_workbench_result(response)
	if _workbench_display.is_empty():
		if _workbench_result.get("reason","") == "tracked_surface_unavailable": return "tracked_surface_unavailable"
		return "mechanical_actor_response_missing"
	# The joined worker is idle and the segment job has completed. Advance
	# the ordinary device and payload owners once, before snapshot composition.
	# A failed interval holds the entire lease, never replay this packet.
	if _leased_equipment and not _mechanical_lease_pause:
		var frame: Variant = sample.get("equipment_frame")
		if not frame is Dictionary or frame.get("epoch",-1) != _mechanical_actor_identity.epoch:
			return "mechanical_equipment_frame"
		if not sample.get("equipment_requests") is Array: return "mechanical_equipment_requests"
		var equipment_error := _physical_usables.advance(FIXED_TIMESTEP, _world, frame,
			sample.equipment_requests, _workbench_extent, _workbench_equipment, true)
		if not equipment_error.is_empty(): return "mechanical_equipment_" + equipment_error
		if _world.has_failed(): return "mechanical_equipment_world"
		if sample.has("pressure_emitters"):
			_workbench_emitter_receipts = preload("res://scripts/pressure_fleet_emitter.gd").consume(_world,sample,_workbench_extent)
			if _world.has_failed(): return "mechanical_pressure_emitter_world"
	if not sample.get("pixelflyers",[]).is_empty():
		var transfer: Dictionary = _pixelflyers_payloads.consume(_world,_workbench_extent,sample,
			not _mechanical_lease_pause,not _mechanical_lease_pause)
		if transfer.get("halt_required",false) or _world.has_failed() or not str(transfer.get("refusal","")).is_empty():
			return "mechanical_aircraft_transfer "+str(transfer.get("refusal",""))
	return ""


func workbench_mechanical_status() -> Dictionary:
	_mutex.lock()
	var result: Dictionary = {"active":_mechanical_lease_active,"lease_id":_mechanical_lease_id,
		"generation":_mechanical_lease_generation,"native_instance_id":_mechanical_world_instance,
		"published_tick":_mechanical_published_tick,"paused":_mechanical_lease_pause,
		"replacement_required":_mechanical_replacement_required}
	_mutex.unlock()
	return result


func workbench_mechanical_release(lease_id: int) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return {"accepted":false,"reason":"mechanical_owner_thread"}
	_mutex.lock()
	if not _mechanical_lease_active or lease_id != _mechanical_lease_id:
		_mutex.unlock()
		return {"accepted":false,"reason":"stale_mechanical_lease"}
	_mechanical_lease_active = false
	_leased_equipment = false
	_leased_liquid = false
	_workbench_equipment_commands.clear()
	_running = false
	_published_physics_snapshot = null
	_mutex.unlock()
	# The caller must retire its mechanical resources and replace the scene.
	# This never erases coherent inventory or resumes a mechanically held World.
	return {"accepted":true,"replacement_required":true,"reason":"Replace the session to resume ordinary native ownership."}


func startup_refusal() -> String:
	return _web_startup_refusal


func start_worker(spawn_position: Vector2) -> Error:
	if not _web_startup_refusal.is_empty(): return ERR_INVALID_PARAMETER
	if _mechanical_lease_active or _mechanical_replacement_required:
		return ERR_ALREADY_IN_USE
	if _thread.is_started() or (_synchronous_owner and _running):
		return OK
	# Missing WASM must fail visibly, never substitute the old script laws.
	if OS.has_feature("web") and not ClassDB.class_exists(&"CyberNativeCellWorld"):
		return ERR_UNAVAILABLE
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
	if _synchronous_owner:
		_synchronous_lockstep_hold_start_usec = -1
		_synchronous_lockstep_hold_timed_out = false
		_synchronous_next_tick_usec = -1
		return OK
	var start_error: Error = _thread.start(Callable(self, "_worker_loop"))
	if start_error != OK:
		_mutex.lock()
		_running = false
		_mutex.unlock()
	return start_error


func is_synchronous_owner() -> bool:
	return _synchronous_owner


func advance_synchronous() -> bool:
	# One callback grants at most one native tick. Paused commands, replacement
	# handshakes and immutable publication still use the ordinary owner path.
	# Never spin for a Main-owned result or sleep on the browser event loop.
	if _mechanical_lease_active or _mechanical_replacement_required: return false
	if not _synchronous_owner or not _running or _synchronous_turn_active \
			or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return false
	_synchronous_turn_active = true
	var started_usec := Time.get_ticks_usec()
	_run_owner_loop(true)
	_synchronous_turn_last_usec = Time.get_ticks_usec() - started_usec
	_synchronous_turn_max_usec = maxi(_synchronous_turn_max_usec,_synchronous_turn_last_usec)
	_synchronous_turn_total_usec += _synchronous_turn_last_usec
	_synchronous_turn_active = false
	_synchronous_turns += 1
	return true


func advance_synchronous_paced() -> bool:
	return _advance_synchronous_at_usec(Time.get_ticks_usec())


func _advance_synchronous_at_usec(now_usec: int) -> bool:
	# Production browser callbacks retain the native target rate. Explicit
	# diagnostic turns use advance_synchronous() and do not stand in for this
	# interactive pacing witness. No callback sleeps or drains a tick backlog.
	if _mechanical_lease_active or _mechanical_replacement_required: return false
	if not _synchronous_owner or not _running or _synchronous_turn_active \
			or OS.get_thread_caller_id() != OS.get_main_thread_id() or now_usec < 0:
		return false
	_mutex.lock()
	var owner_paused: bool = _paused
	var interval_usec: int = _engine_lab_pixel_interval_usec
	_mutex.unlock()
	if not owner_paused and _synchronous_next_tick_usec >= 0 and now_usec < _synchronous_next_tick_usec:
		_synchronous_rate_holds += 1
		return false
	if _synchronous_next_tick_usec < 0:
		_synchronous_next_tick_usec = now_usec
	var before_tick: int = int(_world.tick_index)
	var before_generation: int = _world_generation
	var advanced: bool = advance_synchronous()
	if not advanced: return false
	if _world_generation != before_generation or owner_paused:
		# Paused service, including an explicit native Step, accumulates no
		# timer debt and cannot defer a later resume behind that Step's timer.
		_synchronous_next_tick_usec = -1
	elif int(_world.tick_index) > before_tick:
		_synchronous_next_tick_usec += interval_usec
		if now_usec - _synchronous_next_tick_usec > interval_usec * MAX_BACKLOG_TICKS:
			_synchronous_next_tick_usec = now_usec + interval_usec
	return true


func execution_owner_status() -> Dictionary:
	return {"mode":"synchronous" if _synchronous_owner else "paced_thread",
		"running":_running,"thread_started":_thread.is_started(),
		"synchronous_turns":_synchronous_turns,"native_workers":_scheduler_thread_capacity_hint,
		"synchronous_rate_holds":_synchronous_rate_holds,"synchronous_target_hz":_engine_lab_pixel_target_hz,
		"synchronous_next_tick_usec":_synchronous_next_tick_usec,
		"synchronous_turn_last_ms":_synchronous_turn_last_usec/1000.0,
		"synchronous_turn_max_ms":_synchronous_turn_max_usec/1000.0,
		"synchronous_turn_total_ms":_synchronous_turn_total_usec/1000.0,
		"synchronous_turn_scope":"Complete owner turn including commands, native tick if admitted, and publication; a paused/held turn need not tick. Excludes Main Rapier and renderer."}


func stop_worker() -> void:
	if _world == null and not _web_startup_refusal.is_empty(): return
	_mutex.lock()
	# A stopped owner may later resume the same World. Retain compartment stock,
	# but require a fresh admitted frame before another held payload operation.
	_pixelflyers_payload_cancelled = true
	_paused_step_completion_ready = {}
	_cancel_queued_paused_step_locked("owner_stopped")
	_material_primitives.stop(_world_generation)
	_mechanical_lease_active = false
	_mechanical_lease_generation = -1
	_running = false
	_published_physics_snapshot = null
	_material_audition.refuse_pending("The native owner stopped before activation.","stopped")
	# A restarted owner cannot inherit an unlatched command from this lifetime.
	_lab_request = {}
	_lab_request_revision += 1
	_paint_epoch += 1
	_invalidate_art_locked("Simulation worker stopped")
	_persistent_stop_locked()
	_resident_prefetch_cancelled = true
	_mutex.unlock()
	if not _thread.is_started():
		_persistent_retire_candidate()
		_retire_prepared_physical_liquid()
		# A synchronous owner may still own a private threaded preparation.
		# Join that owner before destroying its candidate or publishing stop.
		if _synchronous_owner and _resident_prefetch_thread != null:
			_resident_prefetch_thread.wait_to_finish()
			_resident_prefetch_thread = null
		_resident_prefetch_inline_result = {}
		_persistent_finish_stopped_prefetch()
		_mutex.lock()
		_published_physics_snapshot = null
		if not _paused_step_intent.is_empty(): _retire_paused_step_locked("cancelled","owner_stopped")
		_mutex.unlock()
		_finish_stopped_live_scenarios()
		if _synchronous_owner: _actor_session.set_suspended(true)
		return
	_thread.wait_to_finish()
	_mutex.lock()
	_published_physics_snapshot = null
	if not _paused_step_intent.is_empty(): _retire_paused_step_locked("cancelled","owner_stopped")
	_mutex.unlock()

	# A preparation owns no active World. Join before releasing its private
	# candidate so normal exit never destroys a World another thread is using.
	if _resident_prefetch_thread != null:
		_resident_prefetch_thread.wait_to_finish()
		_resident_prefetch_thread = null
	_persistent_finish_stopped_prefetch()
	_finish_stopped_live_scenarios()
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
		liquid_surface_adhesion_enabled: bool,
		scope_generation: int = -1, scope_request: Rect2i = Rect2i(), scope_basin: bool = false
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
		_paused_step_completion_ready = {}
	if not paused: _paused_step_completion_ready = {}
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
		_scope_generation = scope_generation
		_scope_request = scope_request
		_scope_basin = scope_basin

		_interest_center = interest_center
		_view_origin = view_origin
		_view_size = view_size
		_horizontal_buffer = horizontal_buffer
		_vertical_buffer = vertical_buffer
		_simulation_window_enabled = simulation_window_enabled
		_cadence_lod_enabled = cadence_lod_enabled
		_liquid_surface_adhesion_enabled = liquid_surface_adhesion_enabled
	_mutex.unlock()


func bind_frontier(generation: int) -> RefCounted:
	_mutex.lock()
	var allowed: bool = _paused and _running and _backend_name=="native-phased" \
		and _workbench_extent==FrontierQueue.SIZE and generation==_world_generation \
		and not _persistent_mode and not _mechanical_lease_active and not _world_change_inflight \
		and _workbench_sample.get("states",[]).is_empty() and _frontier == null \
		and not _paint_holds_slot_locked() and not _legacy_edits_pending_locked() and not _art_holds_slot_locked()
	allowed = allowed and generation != _frontier_generation
	if allowed:
		_frontier = FrontierQueue.new(generation)
		_frontier_generation = generation
	var result: RefCounted = _frontier if allowed else null
	_mutex.unlock()
	return result

func workbench_scope_status() -> Dictionary:
	_mutex.lock()
	var row := _scope_reply.duplicate(true)
	_mutex.unlock()
	return row

func workbench_scope_whole() -> bool:
	_mutex.lock()
	var ready := _whole_scope_locked()
	_mutex.unlock()
	return ready

func _whole_scope_locked() -> bool:
	return not (_scope_generation == _world_generation and _scope_request.has_area()) and not (
		_scope_reply.get("generation",-1) == _world_generation and _scope_reply.get("region",Rect2i()).has_area())

func trace_workbench_interest(points: PackedVector2Array) -> void:
	_mutex.lock()
	_scope_probes = points.slice(0,8)
	_scope_trace = []
	_mutex.unlock()

func workbench_interest_trace() -> Array:
	_mutex.lock()
	var rows := _scope_trace.duplicate(true)
	_mutex.unlock()
	return rows

func _record_interest(points: PackedVector2Array) -> void:
	var hits := 0
	for index: int in points.size():
		if _world.applied_workbench_cell(Vector2i(points[index])): hits |= 1 << index
	var record := {"tick":int(_world.tick_index),"cells":_world.applied_workbench_cells(),"points":hits,
		"start_us":_last_native_tick_started_usec,"end_us":_last_native_tick_completed_usec,
		"sample":_last_native_tick_body_sample,"lateness_us":_last_native_tick_lateness_usec,
		"scanned":int(_world.scanned_last_tick),"blocks":int(_world.active_blocks_last_tick),
		"moves":int(_world.moves_last_tick),

		"fallback":_scope_reply.fallback,"regions":_scope_reply.regions,"request":_scope_reply.requested}
	_mutex.lock()
	if _scope_trace.size()<1024 and points==_scope_probes: _scope_trace.append(record)
	_mutex.unlock()

func _select_scope(generation: int, request: Rect2i, sample: Dictionary) -> Rect2i:
	if generation != _world_generation or not request.has_area() or _persistent_mode or _mechanical_lease_active or _backend_name != "native-phased":
		return Rect2i()
	var bounds := Rect2i(Vector2i.ZERO,_workbench_extent)
	if not bounds.encloses(request): return Rect2i()
	var active: Rect2i = Scope.include_actors(request,sample,bounds)
	if not _workbench_consumed_sample.is_empty():
		active = Scope.include_actors(active,_workbench_consumed_sample,bounds)
	return active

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
			or not _water_spray_requests.is_empty() or not _water_driver_requests.is_empty() or not _wave_law_request.is_empty() \
			or not _paint_pending.is_empty() or not _art_pending.is_empty()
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
		CyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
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
	if _mechanical_lease_active:
		result.reason = "mechanical_owner_active"
		_mutex.unlock()
		return result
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
	_pixelflyers_payload_cancelled = false
	_pixelflyers_cancelled_instances.clear()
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

func workbench_retired_sample_current(receipt: Dictionary) -> bool:
	# Recheck copied control/mailbox state before Main requests another actual
	# pose observation. No native World getter, force reuse or new step is involved.
	_mutex.lock()
	var snapshot: CyberSimulationSnapshot = _published_physics_snapshot
	var states: Variant = _workbench_sample.get("states",null)
	var current: bool = _running and not _paused and not _simulation_failed and not _persistent_lease \
		and not _reset_requested and not _world_change_inflight and _lab_request.is_empty() \
		and _prepared_physical_publication.is_empty() and _prepared_physical_frame_hold.is_empty() \
		and snapshot != null and not snapshot.simulation_failed and not receipt.is_empty() \
		and snapshot.lab_context.get("workbench_retired_response",{}) == receipt \
		and receipt.get("world_generation",-1) == snapshot.physics_world_generation \
		and receipt.get("session",-1) == _workbench_sample.get("session",-2) \
		and receipt.get("epoch",-1) == _workbench_sample.get("epoch",-2) \
		and receipt.get("epoch",-1) == _physical_effect_epoch \
		and states != null and states.size() > 10 and int(states[10]) == receipt.get("sample",-1)
	_mutex.unlock()
	return current


func _workbench_response_retired_for(sample: Dictionary) -> bool:
	# Exclusive-owner state: retain that native has already prepared this mask.
	var states: Variant = sample.get("states",null)
	return not _workbench_retired_response.is_empty() and states != null and states.size() > 10 \
		and _workbench_retired_response.get("world_generation",-1) == _world_generation \
		and _workbench_retired_response.get("session",-1) == sample.get("session",-2) \
		and _workbench_retired_response.get("epoch",-1) == sample.get("epoch",-2) \
		and _workbench_retired_response.get("sample",-1) == int(states[10]) \
		and int(states[10]) == _workbench_prepared_sample


func cancel_workbench_emission() -> void:
	_mutex.lock()
	_cancel_workbench_emission_locked()
	_mutex.unlock()

func _cancel_workbench_emission_locked() -> void:
	if _persistent_lease: return
	_pixelflyers_payload_cancelled = true
	_workbench_emitters.clear()
	_workbench_source_commands = _workbench_source_commands.filter(func(v: Dictionary) -> bool: return v.command == "configure")
	if _workbench_extent != Vector2i.ZERO:
		_workbench_source_commands.append({"command":"stop","origin":Vector2i.ZERO,"material":0})

func queue_water_spray(settings: Dictionary) -> bool:
	_mutex.lock()
	var ok := not _mechanical_lease_active and not _persistent_lease and _water_spray_requests.size() < 8
	if ok: _water_spray_requests.append(settings.duplicate(true))
	_mutex.unlock()
	return ok

func queue_water_driver(settings: Dictionary, expected_generation: int = -1) -> int:
	# Only scalar/native-value settings cross the mailbox: no scene objects or
	# unbounded nested payloads. Native validates ranges and the actual Water law.
	if settings.size() > 7: return 0
	for key: Variant in settings:
		if not key is String or key not in ["enabled","region","period_ticks","amplitude","current","restart"]:
			return 0
		var value: Variant = settings[key]
		if key in ["enabled","restart"] and not value is bool: return 0
		if key == "region" and not value is Rect2i: return 0
		if key == "period_ticks" and not value is int: return 0
		if key in ["amplitude","current"] and (not (value is int or value is float) or not is_finite(float(value))):
			return 0
	_mutex.lock()
	var admitted := _running and not _simulation_failed and not _persistent_lease \
		and not _mechanical_lease_active and not _mechanical_replacement_required \
		and not _material_capture_holds_slot_locked() and _paused_step_intent.is_empty() \
		and _workbench_extent != Vector2i.ZERO and not _world_change_inflight and not _reset_requested \
		and _prepared_physical_publication.is_empty() and _lab_request.is_empty() \
		and _water_driver_requests.size() < 8 \
		and (expected_generation < 0 or expected_generation == _world_generation)
	var request_id := 0
	if admitted:
		_water_driver_request_serial += 1
		request_id = _water_driver_request_serial
		_water_driver_requests.append({"request_id":request_id,"world_generation":_world_generation,
			"settings":settings.duplicate()})
	_mutex.unlock()
	return request_id

# Change the Wave law of the running World, at once or over some of its ticks. The
# receipt in the next snapshot says whether native took it. 0: nothing was queued.
func queue_wave_law(request: Dictionary, expected_generation: int = -1) -> int:
	if not WaveLaw.valid(request): return 0
	_mutex.lock()
	var admitted := _running and not _simulation_failed and not _persistent_lease \
		and not _mechanical_lease_active and not _mechanical_replacement_required \
		and _workbench_extent != Vector2i.ZERO and not _world_change_inflight and not _reset_requested \
		and _prepared_physical_publication.is_empty() and _lab_request.is_empty() \
		and (expected_generation < 0 or expected_generation == _world_generation)
	var id := 0
	if admitted:
		_wave_law_serial += 1
		id = _wave_law_serial
		_wave_law_request = request.duplicate(true)
		_wave_law_request["world_generation"] = _world_generation
	_mutex.unlock()
	return id


func set_wave_view(camera: Rect2i, tiers: bool) -> void:
	_mutex.lock()
	_wave_camera = camera
	_wave_tiers_wanted = tiers
	_mutex.unlock()

func queue_workbench_source(origin: Vector2i, material: int, command: String) -> bool:
	_mutex.lock()
	var ok := not _mechanical_lease_active and not _persistent_lease and _workbench_extent != Vector2i.ZERO and _prepared_physical_publication.is_empty() and _lab_request.is_empty() and _workbench_source_commands.size() < 8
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
	var owner := (_mechanical_lease_active and (_leased_equipment or _leased_liquid) and _mechanical_publication_fault.is_empty()) \
		or (not _mechanical_lease_active and not _mechanical_replacement_required)
	var ok := owner and not _persistent_lease and _workbench_extent != Vector2i.ZERO and not _world_change_inflight and not _reset_requested \
		and _prepared_physical_publication.is_empty() \
		and _lab_request.is_empty() and _workbench_equipment_commands.size() < 16 \
		and str(request.get("command","")) in ["configure","valve","drain","nozzle","tune","stop","observe"]
	if ok: _workbench_equipment_commands.append(request.duplicate(true))
	_mutex.unlock()
	return ok

# A body entering unsimulated space stops the session. The arriving pose is
# retained for inspection and a prepared reposition/reset starts a new epoch.
static func _workbench_sample_inside(states: PackedFloat64Array, extent: Vector2i,
		members: Array = []) -> bool:
	for offset: int in range(0,states.size(),CyberRigidBodyCoupling.GCR_INPUT_STRIDE):
		if offset + CyberRigidBodyCoupling.GCR_INPUT_STRIDE > states.size(): return false
		var center := Vector2(states[offset+1],states[offset+2])
		var angle := states[offset+3]
		var half := Vector2(states[offset+4],states[offset+5])*0.5
		var projected := Vector2(absf(cos(angle))*half.x+absf(sin(angle))*half.y,
			absf(sin(angle))*half.x+absf(cos(angle))*half.y)
		if Rect2(Vector2.ZERO,Vector2(extent)).encloses(Rect2(center-projected,2.0*projected)): continue
		# Only the production bridge's material-geometry roster can opt in.
		# Do not admit malformed/non-finite samples or change ordinary proxies.
		if not center.is_finite() or not projected.is_finite() or not is_finite(angle) \
				or absf(center.x)>1000000.0 or absf(center.y)>1000000.0 \
				or half.x<=0.0 or half.y<=0.0: return false
		var id: float = states[offset]
		if not is_finite(id) or id<1.0 or id>32768.0 or id!=floorf(id): return false
		var aircraft := false
		for member: Dictionary in members:
			var first: int = int(member.get("first_proxy",0))
			var count: int = int(member.get("count",0))
			if first>0 and count>0 and id>=first and id<first+count:
				aircraft = member.get("material_geometry",false)==true
				break
		if not aircraft: return false
	return true

# Private owner builds immutable display poses from the *consumed* mask
# sample and the native receipt. A newer pending main-thread sample may
# already exist. Rendering never reads it or grants it application authority.
func _capture_workbench_result(frozen: Dictionary = {}) -> void:
	_workbench_result = _world.workbench_coupling_results() if frozen.is_empty() else frozen
	_workbench_display = {}
	var packet := _workbench_result
	var sample := _workbench_consumed_sample
	if not packet.get("valid",false) or packet.get("session") != sample.get("session") or packet.get("epoch") != sample.get("epoch"): return
	var states: PackedFloat64Array = sample.states
	var poses := {}
	if not packet.get("rows") is Array or packet.rows.size() != sample.bodies.size(): return
	for row: Variant in packet.rows:
		if not row is Dictionary or not row.get("id") is int or row.id < 1 or row.id > sample.bodies.size(): return
		var member: Dictionary = sample.bodies[int(row.id)-1]
		if poses.has(member.instance_id): return
		var offset: int = (int(member.first_proxy)-1)*CyberRigidBodyCoupling.GCR_INPUT_STRIDE
		if offset < 0 or offset+13 >= states.size(): return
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
			var local_com: Variant = member.get("local_com", Vector2.ZERO)
			var reported_local_com: Variant = row.get("local_com", Vector2.ZERO)
			if not local_com is Vector2 or not local_com.is_finite() \
					or not reported_local_com is Vector2 or local_com != reported_local_com: return
			# Occupancy geometry is COM-relative; display poses retain the actual
			# body origin. Rebase before projecting the proxy, and independently
			# bind local COM to the completed native receipt. Otherwise a changed
			# origin plus compensating local COM can preserve every world point
			# while publishing a different body's authored transform.
			var expected_proxy: Vector2 = pose * (Vector2(sample.geometry[g],sample.geometry[g+1]) + local_com)
			var sampled_proxy := Vector2(states[offset+1],states[offset+2])
			var tolerance: float = 4.0 * 0.00000011920928955078125 * maxf(128.0,maxf(absf(sampled_proxy.x),absf(sampled_proxy.y)))
			if not pose.is_finite() or pose.get_rotation() != states[offset+3] \
					or absf(expected_proxy.x-sampled_proxy.x) > tolerance or absf(expected_proxy.y-sampled_proxy.y) > tolerance \
					or pose * local_com != row.com \
					or row.com != Vector2(states[offset+12],states[offset+13]): return
		poses[int(row.instance_id)] = {"pose":pose,"sample":int(row.sample),"generation":int(row.generation)}
	if sample.has("track_sections"):
		# The same owner that just validated the consumed mask reads native
		# terrain. Never add fields to a frozen ObjectShard response in place.
		var surfaces := TrackEnvironment.capture(_world,_workbench_extent,sample,_world_generation,_mechanical_lease_active)
		if surfaces.is_empty():
			# Keep the verified envelope for the bridge's ownership check. No
			# native wrenches or old surface rows may cross a failed read.
			_workbench_result = {"valid":false,"reason":"tracked_surface_unavailable",
				"session":packet.session,"epoch":packet.epoch,"response":packet.get("response",""),
				"sample_tick":packet.get("sample_tick",-1),"rows":[]}
			return
		_workbench_result = packet.duplicate()
		_workbench_result["track_surfaces"] = surfaces
	_workbench_display = {"session":int(packet.session),"epoch":int(packet.epoch),"sample_tick":int(packet.sample_tick),
		"tick":int(_world.tick_index),"revision":int(_world.revision),"world_generation":_world_generation,"instances":poses,
		"native_completed_usec":_last_native_tick_completed_usec
			if _last_native_tick_world_generation == _world_generation else -1}


func _interstitial_workbench_response(sample: int) -> bool:
	if not _workbench_result.get("valid",false) or _workbench_display.is_empty(): return false
	# An accepted moving hull can change retained Water flux without changing
	# material occupancy. Transport that reaction in a real semantic tick before
	# offering another Rapier-only completion against the older water state.
	if _world.has_method(&"get_water_driver") \
			and int(_world.get_water_driver().get("wake",{}).get("last_changed_faces",0)) > 0:
		return false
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
		and _workbench_equipment_commands.is_empty() and _water_spray_requests.is_empty() \
		and _water_driver_requests.is_empty() and _wave_law_request.is_empty() \
		and not _pixelflyers_payloads.pending(_workbench_consumed_sample,not _pixelflyers_payload_cancelled)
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
	var payload_sample: Dictionary = sample
	if not _pixelflyers_cancelled_instances.is_empty():
		payload_sample = sample.duplicate(true)
		for entry: Dictionary in payload_sample.get("pixelflyers",[]):
			if _pixelflyers_cancelled_instances.has(int(entry.get("instance_id",-1))): entry["operation"] = ""
	var payload_receipt: Dictionary = _pixelflyers_payloads.consume(_world,_workbench_extent,payload_sample,
		not paused and not _paused and not _pixelflyers_payload_cancelled,not paused and not _paused)
	if payload_receipt.get("halt_required",false):
		_simulation_failed = true
		_workbench_refusal = "PixelFlyers material transfer requires quarantine."
	if _world.has_method(&"set_water_spray"):
		for request: Dictionary in _water_spray_requests:
			_water_spray_receipt = _world.set_water_spray(request)
		_water_spray_requests.clear()
	for request: Dictionary in _water_driver_requests:
		var receipt := {"accepted":false,"refusal":"Water forcing is unavailable on this backend."}
		if int(request.world_generation) != _world_generation:
			receipt.refusal = "The Water forcing request belongs to a retired World."
		elif _world.has_method(&"set_water_driver"):
			receipt = _world.set_water_driver(request.settings)
		receipt["request_id"] = int(request.request_id)
		receipt["world_generation"] = int(request.world_generation)
		_water_driver_receipt = receipt.duplicate(true)
	_water_driver_requests.clear()
	if not _wave_law_request.is_empty():
		var law := _wave_law_request
		_wave_law_request = {}
		_wave_law_receipt = WaveLaw.apply(_world,law) if int(law.world_generation) == _world_generation \
			else {"accepted":false,"refusal":"The World this law was meant for has been replaced."}
		_wave_law_receipt.merge({"request_id":_wave_law_serial,"world_generation":int(law.world_generation)})
	if not paused:
		WaveLaw.look(_world,_wave_camera,sample.get("states",PackedFloat64Array()),CyberRigidBodyCoupling.GCR_INPUT_STRIDE)
		_workbench_source.before_tick(_world,sample)
		_workbench_equipment.before_tick(_world)
		if _world.has_method(&"water_spray_before_tick"): _world.water_spray_before_tick()
		if _world.has_method(&"water_driver_before_tick"): _world.water_driver_before_tick()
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
	if (_synchronous_owner and _running) or _thread.is_started() or hold_timeout_usec < 1000 or hold_timeout_usec > 10000000:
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
	if _mechanical_lease_active:
		_mutex.unlock()
		return {"accepted":false,"status":"refused","reason":"mechanical_owner_active","requested":effects.size(),"queued":0,"refused":effects.size()}
	if _persistent_lease or _persistent_mode or not _prepared_physical_frame_hold.is_empty():
		var held: Dictionary = {"epoch":body_epoch,"status":"refused","reason":"prepared_owner_adoption_pending",
			"requested":effects.size(),"queued":0,"refused":effects.size()}
		_mutex.unlock()
		return held
	if _workbench_extent != Vector2i.ZERO and not _workbench_sample.is_empty():
		# Native Workbench commit has already retired the old generic packet.
		# Main may still display its predecessor until consuming the commit ACK;
		# that old producer cannot refill this mailbox during the handoff gap.
		_mutex.unlock()
		return {"accepted":false,"epoch":body_epoch,"status":"refused","reason":"workbench_body_sample_required",
			"requested":effects.size(),"queued":0,"refused":effects.size()}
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
	if _mechanical_lease_active or (_workbench_extent != Vector2i.ZERO and not _workbench_sample.is_empty()):
		var refused := {"frame_admitted":false,"status":"refused",
			"reason":"mechanical_owner_active" if _mechanical_lease_active else "workbench_body_sample_required",
			"requested":requests.size(),"queued":0,"refused":requests.size(),"pending":_physical_usable_inflight.size()}
		_mutex.unlock()
		return refused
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
			else:
				reason = PhysicalUsables.batch_error(requests, frame, _physical_usable_inflight)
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
			_physical_usables.advance(FIXED_TIMESTEP, _world, frame, admitted,_physical_world_extent(), _workbench_equipment)
		else:
			frame.suspended = true
			_physical_usables.advance(FIXED_TIMESTEP, _world, frame, admitted,_physical_world_extent(), _workbench_equipment)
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
	# Cancel already-copied payload requests at the same fence as equipment.
	# Other aircraft retain their own material/control authority.
	for body: Dictionary in _workbench_sample.get("bodies",[]):
		if actor_id == -1 or int(body.get("actor_slot",-1)) == actor_id:
			_pixelflyers_cancelled_instances[int(body.get("actor_instance_id",body.get("instance_id",-1)))] = true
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
	if _synchronous_owner: _synchronous_next_tick_usec = -1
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
	if _mechanical_lease_active: reason = "Coherent material and mechanical state cannot be captured by the native-only area format."
	elif not _material_primitives.pending.is_empty(): reason = "Wait for the native material-configuration receipt before persistent ownership."
	elif not _running: reason = "Native owner stopped."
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
				or not _water_driver_requests.is_empty() or not _wave_law_request.is_empty() \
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
	if _world.has_method(&"get_water_driver") and bool(_world.get_water_driver().get("settings",{}).get("enabled",false)):
		return "The active wave/current driver pins this area; turn it off before persistent travel."
	_mutex.lock()
	var queued := not _pending_physical_effects.is_empty() or not _pending_physical_usables.is_empty() \
		or not _workbench_emitters.is_empty() or not _workbench_source_commands.is_empty() \
		or not _workbench_equipment_commands.is_empty() or not _water_spray_requests.is_empty() \
		or not _water_driver_requests.is_empty() or not _wave_law_request.is_empty() \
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
	_workbench_retired_response = {}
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
	if bool(request.get("checkpoint",false)) and (not _paused or not _frame_command_paused):
		return "Pixelboats checkpoint requires the simulation to remain paused."
	return ""

func material_capture_request(expected_generation: int, capacity_bytes: int = MATERIAL_CAPTURE_MAX_BYTES) -> Dictionary:
	return _request_material_capture(expected_generation,capacity_bytes,false)

func pixelboats_checkpoint_request(expected_generation: int) -> Dictionary:
	return _request_material_capture(expected_generation,PIXELBOATS_CHECKPOINT_MAX_BYTES,true)

func pixelboats_checkpoint_poll(token: int) -> Dictionary:
	return material_capture_poll(token)

func pixelboats_checkpoint_finish(token: int) -> Dictionary:
	return material_capture_finish(token,false)

func _request_material_capture(expected_generation: int, capacity_bytes: int, checkpoint: bool) -> Dictionary:
	_mutex.lock()
	var reason := ""
	if _mechanical_lease_active: reason = "Coherent structures are not included in native-only capture; replace the session before saving or flattening."
	elif _persistent_lease: reason = "The area continuation owner is frozen."
	elif not _running or _workbench_extent == Vector2i.ZERO: reason = "The native Workbench is not ready."
	elif _simulation_failed: reason = "The native owner failed."
	elif expected_generation != _world_generation: reason = "Stale session/World generation; retry with the current canvas."
	elif _material_capture_holds_slot_locked(): reason = "A material capture is already pending."
	elif _paint_holds_slot_locked() or _art_holds_slot_locked() or _legacy_edits_pending_locked():
		reason = "Wait for pending paint/agent edits and their native completion receipts."
	elif _world_change_inflight or _reset_requested or not _lab_request.is_empty() or not _prepared_physical_publication.is_empty():
		reason = "Wait for the native canvas transaction."
	elif not _workbench_refusal.is_empty(): reason = _workbench_refusal
	elif checkpoint and (not _paused or not _frame_command_paused):
		reason = "Pause and freeze the vessel before saving a Pixelboats checkpoint."
	elif not checkpoint and (capacity_bytes < _workbench_extent.x*_workbench_extent.y*3 or capacity_bytes > MATERIAL_CAPTURE_MAX_BYTES):
		reason = "Insufficient or unsupported material staging capacity (maximum 24 MiB)."
	if reason.is_empty():
		_material_capture_sequence += 1
		_material_capture_request = {"token":_material_capture_sequence,"generation":_world_generation,
			"owner_revision":_lab_request_revision,"authoring_generation":_authoring_generation,
			"extent":_workbench_extent,"checkpoint":checkpoint,
			"deadline":Time.get_ticks_usec()+(PIXELBOATS_CHECKPOINT_TIMEOUT_USEC if checkpoint else MATERIAL_CAPTURE_TIMEOUT_USEC)}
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

func _consume_material_capture(local_paused: bool, native_ticked_this_turn: bool) -> void:
	_mutex.lock()
	if _material_capture_request.is_empty() or not _material_capture_result.is_empty():
		_mutex.unlock()
		return
	var request := _material_capture_request.duplicate(false)
	if bool(request.get("checkpoint",false)) and (not local_paused or native_ticked_this_turn):
		_mutex.unlock()
		return
	_material_capture_inflight = true
	var error := _material_capture_error_locked(request)
	_mutex.unlock()
	var result := {"ok":false,"error":error}
	if error.is_empty():
		var boundary_usec := Time.get_ticks_usec()
		if bool(request.get("checkpoint",false)):
			if not _world.has_method(&"capture_pixelboats_checkpoint"):
				result.error = "Native runtime lacks exact Pixelboats capture; rebuild the source-matched extension."
			else:
				result = _world.capture_pixelboats_checkpoint()
		else:
			var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge") if ClassDB.class_exists(&"CyberDemoBridge") else null
			if bridge == null or not bridge.has_method(&"capture_material_baseline"):
				result.error = "Native runtime lacks material baseline capture; rebuild the source-matched extension."
			else:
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
		if _pending_emissions.size() >= MAX_PENDING_BRUSH_COMMANDS:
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

func art_queue(points: PackedInt32Array, material: int, scope: Rect2i, protected: Array, epoch: int, allowed: Array = [0,58], approval: Dictionary = {}) -> Dictionary:
	if points.is_empty() or points.size()%2 != 0 or points.size()/2 > MAX_BRUSH_FOOTPRINT_CELLS or material not in _paint_materials or material not in allowed:
		return {"status":"refused","reason":"Invalid native chunk","requested":points.size()/2,
			"changed":0,"unchanged":0,"checked":0,"excluded":0,"refused":points.size()/2,"confirmed":0}
	_mutex.lock()
	var reason := ""
	var retryable := false
	if _mechanical_lease_active: reason = "Agent construction is unsupported while coherent structures own the native World; ordinary Paint remains available."
	elif _persistent_lease: reason = "The area continuation owner is frozen."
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
		if _frontier != null: _frontier.stop("Art command")
		_art_pending = {"points":points.duplicate(),"material":material,"scope":scope,"protected":protected.duplicate(),"epoch":epoch,
			"generation":_world_generation,"settings_revision":_construction_settings_revision,"approval":approval.duplicate(true)}
	_mutex.unlock()
	return {"status":"queued"} if reason.is_empty() else {"status":"refused","reason":reason,
		"requested":points.size()/2,"changed":0,"unchanged":0,"checked":0,"excluded":0,
		"refused":points.size()/2,"confirmed":0,"retryable":retryable}

func _consume_art() -> void:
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
		# A hand-finished wall is outside the ordinary Empty/plain-wall source policy.
		var before: int = _world.stored_paint_value_at(x,y) if _world.has_method(&"stored_paint_value_at") else _world.stored_material_at(x,y)
		if not approval.is_empty() and not bool(approval.get("allow_destructive",false)) and before != 0 and before != int(command.material):
			refused += 1
			failure = "Approved construction does not permit replacing occupied material."
			break
		if before not in [0,58]:
			excluded += 1
			continue
		if before != int(command.material): _world.emit_disc(x,y,0,int(command.material))
		var actual: int = _world.stored_paint_value_at(x,y) if _world.has_method(&"stored_paint_value_at") else _world.stored_material_at(x,y)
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
	if _pending_cell_emissions.size() >= MAX_PENDING_BRUSH_COMMANDS:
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
	if not _paused_step_disposition.is_empty(): result.paused_step_disposition = _paused_step_disposition.duplicate()
	if _paused_step_completion_matches_locked(_published_snapshot):
		result.paused_step_completion_ready = _paused_step_completion_ready.duplicate()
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
	elif not _mechanical_publication_fault.is_empty(): reason = _mechanical_publication_fault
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
		if _frontier != null: _frontier.stop("Drawing or selection")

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


# Test-only synchronization adapted from the independently reviewed #703
# native owner barriers. No synthetic receipt or native mutation occurs.
# The test wait remains bounded and cannot extend the actual burst quantum.
func paint_contract_arm_gate(phase: String) -> bool:
	if not _paint_contract_gates or phase not in ["before_consume","after_first_write"]: return false
	_mutex.lock()
	var allowed: bool = _running and _paint_contract_phase.is_empty() and not _paint_contract_engaged
	if allowed:
		_paint_contract_phase = phase
		_paint_contract_released = false
	_mutex.unlock()
	return allowed


func paint_contract_gate_engaged() -> bool:
	_mutex.lock()
	var engaged: bool = _paint_contract_engaged
	_mutex.unlock()
	return engaged


func paint_contract_release_gate() -> bool:
	_mutex.lock()
	var engaged: bool = _paint_contract_engaged
	if engaged: _paint_contract_released = true
	_mutex.unlock()
	return engaged


# A simulated owner-context fence is deliberately not a real World replacement
# or authored-baseline adoption. The ordinary contract suite separately
# exercises real World replacement and real occupancy/source policies.
func paint_contract_inject_fence(kind: String) -> bool:
	if not _paint_contract_same_cycle or kind not in ["authoring","policy","transition"]: return false
	_mutex.lock()
	var allowed: bool = _paint_contract_engaged and _paint_contract_phase == "after_first_write" \
		and _paint_contract_injected.is_empty()
	if allowed: _paint_contract_injected = kind
	_mutex.unlock()
	return allowed


func _paint_contract_wait_gate(phase: String) -> bool:
	_mutex.lock()
	var armed: bool = _paint_contract_phase == phase
	if armed: _paint_contract_engaged = true
	_mutex.unlock()
	if not armed: return false
	var deadline_usec: int = Time.get_ticks_usec() + 15000000
	while Time.get_ticks_usec() < deadline_usec:
		_mutex.lock()
		var released: bool = _paint_contract_released or not _running
		_mutex.unlock()
		if released: break
		OS.delay_usec(250)
	_mutex.lock()
	var acknowledged: bool = _paint_contract_released and _running
	_paint_contract_phase = ""
	_paint_contract_engaged = false
	_paint_contract_released = false
	_mutex.unlock()
	return acknowledged


func _paint_contract_after_step(receipt: Dictionary) -> bool:
	if _paint_contract_gates and receipt.is_empty() \
			and int(_paint_owner.applied) == PaintEditorExecutor.SLICE_CELLS:
		return _paint_contract_wait_gate("after_first_write")
	return false


# Caller owns _mutex and the worker owns the World. Refresh the complete
# context before each additional bounded slice, not just the Stop epoch.
func _paint_step_context_locked(local_paused: bool) -> Dictionary:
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
	if _paint_contract_same_cycle:
		match _paint_contract_injected:
			"authoring": context.authoring_generation = int(context.authoring_generation) + 1
			"policy": context.paint_allowed = false
			"transition": context.error = "The canvas is changing."
	return context


func _paint_profiled_step(context: Dictionary) -> Dictionary:
	if not _paint_phase_profile: return _paint_owner.step(_world,context)
	var phase: String = str(_paint_owner.status)
	var started: int = Time.get_ticks_usec()
	var result: Dictionary = _paint_owner.step(_world,context)
	var elapsed: int = Time.get_ticks_usec()-started
	_paint_phase_work[phase]=int(_paint_phase_work.get(phase,0))+elapsed
	return result


func _consume_paint(local_paused: bool) -> void:
	# Only the exclusive native owner runs this method: the ordinary worker,
	# or the main thread after that worker has joined and lent its World.
	if _paint_contract_gates: _paint_contract_wait_gate("before_consume")
	_mutex.lock()
	var context := _paint_step_context_locked(local_paused)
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
		_paint_native_cycles = 0
		_paint_native_wall_usec = 0
		_paint_native_max_cycle_usec = 0
		_paint_native_max_steps = 0
		_paint_native_max_apply_steps = 0
		_paint_contract_same_cycle_witness = {}
		_paint_phase_work = {}
	var receipt: Dictionary = {}
	if not _paint_native_burst:
		receipt = _paint_profiled_step(context)
		if _paint_contract_gates: _paint_contract_after_step(receipt)
	else:
		# Soft 6ms elapsed-work budget, hard four-step cap. A single native
		# step is not preemptible; do not begin another after the budget.
		var started_usec := Time.get_ticks_usec()
		var steps: int = 0
		var apply_steps: int = 0
		var resume_diagnostic: bool = false
		for i: int in range(4):
			if i > 0:
				if not resume_diagnostic and Time.get_ticks_usec() - started_usec >= 6000: break
				_mutex.lock()
				context = _paint_step_context_locked(local_paused)
				_mutex.unlock()
			var before: int = _paint_owner.applied
			var phase_before: String = _paint_owner.status
			receipt = _paint_profiled_step(context)
			steps += 1
			var after: int = _paint_owner.applied
			if after > before: apply_steps += 1
			if resume_diagnostic:
				_paint_contract_same_cycle_witness = {
					"diagnostic_timing_override":true,"cycle":_paint_native_cycles+1,
					"first_step":i,"second_step":i+1,"applied_before":before,
					"applied_after":after,"termination":str(receipt.get("termination","")),
					"reason":str(receipt.get("reason",""))}
				resume_diagnostic = false
			if not receipt.is_empty(): break
			# Diagnostic-only alignment ensures the first application slice
			# starts a fresh owner cycle, with a remaining step available.
			if _paint_contract_same_cycle and phase_before == "validating" \
					and str(_paint_owner.status) == "executing" and after == 0: break
			if _paint_contract_gates:
				var released: bool = _paint_contract_after_step(receipt)
				if _paint_contract_same_cycle and released and i < 3:
					resume_diagnostic = true
		var elapsed: int = Time.get_ticks_usec() - started_usec
		_paint_native_cycles += 1
		_paint_native_wall_usec += elapsed
		_paint_native_max_cycle_usec = maxi(_paint_native_max_cycle_usec, elapsed)
		_paint_native_max_steps = maxi(_paint_native_max_steps, steps)
		_paint_native_max_apply_steps = maxi(_paint_native_max_apply_steps, apply_steps)
		if not receipt.is_empty():
			receipt.native_burst_profile = {
				"worker_cycles":_paint_native_cycles,
				"worker_wall_usec":_paint_native_wall_usec,
				"maximum_cycle_usec":_paint_native_max_cycle_usec,
				"maximum_steps_per_cycle":_paint_native_max_steps,
				"maximum_apply_steps_per_cycle":_paint_native_max_apply_steps,
				"hard_step_limit":4, "soft_budget_usec":6000}
			if _paint_contract_same_cycle and not _paint_contract_same_cycle_witness.is_empty():
				receipt.same_cycle_fence = _paint_contract_same_cycle_witness.duplicate(true)
	if _paint_phase_profile and not receipt.is_empty():
		var inside: int = 0
		for v: int in _paint_phase_work.values(): inside+=v
		receipt.authoring_phase_profile={"inside_step_wall_usec":inside,"capture_wall_usec":int(_paint_phase_work.get("capturing",0)),
			"validation_wall_usec":int(_paint_phase_work.get("validating",0)),
			"application_wall_usec":int(_paint_phase_work.get("executing",0)),
			"outside_step_elapsed_usec":maxi(0,int(receipt.get("elapsed_usec",0))-inside)}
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
		_paint_contract_injected = ""
	_mutex.unlock()


func _service_paused_capture_before(deadline_usec: int) -> void:
	# A read-only capture does not advance semantic time. Use the remainder of
	# this already scheduled owner turn instead of sleeping between each bounded
	# slice. Every slice re-enters the unchanged source/cancellation checks. Do
	# not service edits, a new request or a second World through this path.
	while Time.get_ticks_usec() < deadline_usec:
		_mutex.lock()
		var continuing: bool = _running and _paused and _paint_busy \
			and _paint_pending.is_empty() and _paint_owner != null \
			and str(_paint_owner.command.get("kind", "")) == "capture"
		_mutex.unlock()
		if not continuing: return
		_consume_paint(true)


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
	if _mechanical_lease_active:
		_lab_status = "Replace the session to reset an active coherent-material owner."
		_mutex.unlock()
		return
	if _persistent_lease:
		_mutex.unlock()
		return
	_cancel_queued_paused_step_locked("superseded_by_reset")
	_paused_step_completion_ready = {}
	_material_audition.refuse_pending("Canvas reset retired the pending material configuration.","scene_command")
	if _finish_live_scenario_locked(_lab_request,"superseded","An ordinary reset replaced the queued scenario."):
		_lab_request = {}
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
	if _mechanical_lease_active:
		return "Material profile replacement requires a fresh session while coherent structures are enabled."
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
	if _mechanical_lease_active or _persistent_lease:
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


func _apply_emissions(local_emissions: Array, local_cell_emissions: Array) -> void:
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

func _worker_loop() -> void:
	# Keep the existing zero-argument desktop Thread entry/override contract.
	# Browser turns share the body without changing this established hook.
	_run_owner_loop(false)


func _run_owner_loop(single_turn: bool) -> void:
	var next_tick_usec: int = Time.get_ticks_usec()
	var lockstep_hold_start_usec: int = _synchronous_lockstep_hold_start_usec if single_turn else -1
	var lockstep_hold_timed_out: bool = _synchronous_lockstep_hold_timed_out if single_turn else false
	while true:
		_completed_workbench_step_publication = false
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
		_consume_material_primitives_request()
		_apply_running_choices()
		if persistent_holding:
			if single_turn: return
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
			if single_turn:
				_synchronous_lockstep_hold_start_usec = lockstep_hold_start_usec
				_synchronous_lockstep_hold_timed_out = lockstep_hold_timed_out
				return
			CyberNativeCellWorld.precise_delay_usec(LOCKSTEP_POLL_USEC)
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
			if single_turn:
				_synchronous_lockstep_hold_start_usec = -1
				_synchronous_lockstep_hold_timed_out = false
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
		var local_workbench_sample: Dictionary = {}
		var scope_generation: int
		var scope_request: Rect2i
		var scope_basin: bool
		var scope_probes: PackedVector2Array

		var frontier: RefCounted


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
		local_rigid_body_states = _rigid_body_states
		local_rigid_body_epoch = _rigid_body_epoch
		local_body_publication = _rigid_body_publication
		if not physical_wait:
			local_physical_effects = _pending_physical_effects
			_pending_physical_effects = []
		local_physical_usable_frame = _physical_usable_frame.duplicate(true)
		local_workbench_sample = _workbench_sample
		scope_generation = _scope_generation
		scope_request = _scope_request
		scope_basin = _scope_basin
		scope_probes = _scope_probes
		if not physical_wait:
			local_physical_usables = _pending_physical_usables
			_pending_physical_usables = []
		var retain_cells: bool = _workbench_extent != Vector2i.ZERO and _lab_request.get("controlled_liquid_setup",{}).get("workbench_retain_cells",false)
		if not physical_wait or retain_cells:
			local_emissions = _pending_emissions
			_pending_emissions = []
			local_cell_emissions = _pending_cell_emissions
			_pending_cell_emissions = []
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
		if not _lab_request.is_empty():
			_admission_marks = {"worker_requested_at_usec":_lab_request_usec,"worker_latched_at_usec":Time.get_ticks_usec()}
			_admission_host = null
		_lab_request = {}
		if not persistent_command.is_empty(): local_lab = persistent_command
		_legacy_edit_inflight = not local_emissions.is_empty() or not local_cell_emissions.is_empty()
		frontier = _frontier
		if frontier != null and (_legacy_edit_inflight or _art_holds_slot_locked() or _material_capture_holds_slot_locked() or _paint_holds_slot_locked()):
			frontier.stop("Manual edit or capture")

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
			# Stop may arrive between the initial check and the owner latch.
			_persistent_retire_candidate()
			_retire_prepared_physical_liquid()
			return

		var step_start_usec: int = Time.get_ticks_usec()
		if local_lab.has("_paused_step_token") and not _check_paused_step_owner(local_lab,
			local_reset_requested or not persistent_command.is_empty() \
			or not local_emissions.is_empty() or not local_cell_emissions.is_empty() \
			or not local_player_environment_profile.is_empty()):
			local_lab = {}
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
			_mutex.lock()
			_finish_live_scenario_locked(local_lab,"refused",_lab_status)
			_mutex.unlock()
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
			if single_turn: return
			OS.delay_usec(1000)
			next_tick_usec = Time.get_ticks_usec()
			continue
		if not local_lab.is_empty(): _admission_marks["worker_apply_started_at_usec"] = Time.get_ticks_usec()
		var lab_applied := _apply_lab(local_lab)
		# A deferred candidate retains its exact admission revision until commit or retirement.
		if not local_lab.is_empty() and _pending_physical_liquid.is_empty() and _persistent_candidate.is_empty():
			_mutex.lock()
			_finish_live_scenario_locked(local_lab,"committed" if lab_applied else "refused",
				"" if lab_applied else _lab_status)
			_mutex.unlock()
		if local_lab.get("_prepared_physical_commit",false) and _commit_marks.has("worker_ready_seen_at_usec") \
				and not _commit_marks.has("worker_apply_finished_at_usec"):
			_commit_marks["worker_apply_finished_at_usec"] = Time.get_ticks_usec()
			if _admission_host != null:
				for key: String in _admission_host.admission_marks:
					if str(key).ends_with("_at_usec"): _commit_marks["commit_" + key] = _admission_host.admission_marks[key]
			# Only a committed transaction publishes; a refused commit's marks retire.
			_commit_publication_pending = lab_applied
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
			scope_generation = _scope_generation
			scope_request = _scope_request
			scope_basin = _scope_basin
			scope_probes = _scope_probes
			_mutex.unlock()
			if local_actor_prototype_request:
				_actor_prototype_result_serial = local_actor_prototype_serial
				_actor_prototype_reset_applied = false
				_actor_prototype_status = "Refused actor reset: scenario transition took priority"
			local_reset_requested = false
			if local_lab.has("water_reset") and local_lab.get("controlled_liquid_setup",{}).is_empty():
				local_rigid_body_states = PackedFloat32Array()
				local_rigid_body_epoch = 0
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
			if single_turn: return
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
			if single_turn: return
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
		var selected_scope := Rect2i()
		var regions := []
		var scope_fallback := ""
		if _micro_active and _workbench_extent != Vector2i.ZERO:
			selected_scope = _select_scope(scope_generation,scope_request,local_workbench_sample)
			if scope_basin:
				if selected_scope.has_area():
					regions = Scope.independent(scope_request,local_workbench_sample,_workbench_consumed_sample,Rect2i(Vector2i.ZERO,_workbench_extent))
				if regions.is_empty():
					selected_scope = Rect2i()
					scope_fallback = "unsupported area or actor coverage"
				else:
					for rect: Rect2i in regions: selected_scope = selected_scope.merge(rect)
			_scenario_host.set_workbench_interest(selected_scope,regions)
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

		var union_cells: int = _scenario_host.apply_interest() if _micro_active else 0
		if not regions.is_empty() and union_cells <= 0:
			regions = []
			selected_scope = Rect2i()
			scope_fallback = "Requires WaveFlow and 64-cell cores" if union_cells == -1 else "native region refusal"
		if _workbench_extent != Vector2i.ZERO and (_scope_selected_generation != _world_generation or _scope_selected != selected_scope \
				or _scope_reply.get("requested",Rect2i()) != scope_request or _scope_reply.get("regions",[]) != regions \
				or _scope_reply.get("fallback","") != scope_fallback):
			_scope_selected_generation = _world_generation
			_scope_selected = selected_scope
			var bounds := Rect2i(Vector2i.ZERO,_workbench_extent)
			if regions.is_empty():
				# Do not infer 64-cell coverage on unaligned Visible / Border
				# requests. Their applied scheduling core can be 32 instead.
				union_cells = bounds.get_area()
				if selected_scope.has_area():
					union_cells = selected_scope.get_area() if Scope.grid_cover(selected_scope,bounds)==selected_scope else -1
			_mutex.lock()
			_scope_reply = {"generation":_world_generation,"requested":scope_request,"region":selected_scope,
				"regions":regions,"independent":not regions.is_empty(),"fallback":scope_fallback,"active_cells":union_cells,
				"expanded":selected_scope.has_area() and selected_scope != scope_request}
			_mutex.unlock()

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
				var sample: Dictionary = local_workbench_sample
				workbench_serial = int(sample.states[10]) if not sample.states.is_empty() else -1
				if workbench_serial >= 0 and workbench_serial == _workbench_prepared_sample:
					local_paused = true
				if _workbench_refusal.is_empty() and not _workbench_response_retired_for(sample) \
						and (_workbench_result.is_empty() or not local_paused):
					var prepare_started_usec: int = Time.get_ticks_usec() if trace_physics else 0
					var pre_coupling_revision: int = int(_world.revision) if _independent_coupling else -1
					var accepted_mask := false
					if not _workbench_sample_inside(sample.states,_workbench_extent,sample.get("bodies",[])):
						_workbench_refusal = "A body reached the finite canvas edge. Move, reset or remove it while paused."
					elif not _world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,
						sample.session,sample.epoch,not local_paused):
						_workbench_refusal = "The workbench body sample was refused. Rebuild or reset the selected setup."
						# A coupling exception quarantines the World: publish it as a
						# native failure (with its error), never as a healthy snapshot.
						if _world.has_failed(): _simulation_failed = true
					else:
						_workbench_retired_response = {}
						_workbench_prepared_sample = workbench_serial
						_workbench_consumed_sample = sample
						accepted_mask = true
						# The main owner fences outgoing samples until receipt consumption.
						# A newer accepted pose therefore retires the prior delivery.
						if _track_delivery.get("sample",-1) != workbench_serial: _track_delivery = {}
						var tool_transfer := false
						if sample.has("track_tools"):
							var delivery: Dictionary = _track_cargo.consume(_world,_workbench_extent,sample,
								not local_paused and not local_pause_request)
							if delivery.get("halt_required",false) or _world.has_failed():
								_workbench_refusal = "Tracked material transfer held. "+str(delivery.get("refusal",""))
								if _world.has_failed(): _simulation_failed = true
							if not delivery.get("receipts",[]).is_empty() or delivery.get("halt_required",false):
								tool_transfer = true
								_track_delivery = {"sample":workbench_serial,"session":sample.session,
									"epoch":sample.epoch,"halt_required":delivery.get("halt_required",false),
									"receipts":delivery.get("receipts",[]).duplicate(true)}
						if _independent_coupling and not tool_transfer and not local_paused and not local_pause_request \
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
					if not accepted_mask and _track_cargo.pending(sample):
						_track_delivery = _track_cargo.refused_before_dispatch(sample,"body_mask_refused")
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
			if physical_effects_allowed and not local_physical_effects.is_empty():
				_consume_physical_effects(local_physical_effects, local_rigid_body_epoch)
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

			if not local_paused and not _simulation_failed and not coupling_only \
				and local_lab.has("_paused_step_token") and not _check_paused_step_owner(local_lab,false,true):
				# Discard all Step keys, including its completion serial.
				local_lab = {}
				local_paused = true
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
				if not _simulation_failed and _workbench_extent != Vector2i.ZERO:
					var results_started_usec: int = Time.get_ticks_usec() if trace_physics else 0
					_capture_workbench_result()
					if _world.has_failed():
						_simulation_failed = true
					else:
						_workbench_completed_sample = workbench_serial
						if not scope_probes.is_empty(): _record_interest(scope_probes)

					if results_started_usec > 0:
						_append_render_cadence_event(_workbench_phase_event("coupling_results",
							results_started_usec,Time.get_ticks_usec(),local_workbench_sample,
							"native_failed" if _simulation_failed else "healthy" if _workbench_result.get("valid",false) else "refused",
							_world_generation,int(_world.tick_index)),local_trace_generation)
				if not _simulation_failed and local_lab.has("workbench_step_serial"):
					_workbench_step_serial = int(local_lab.workbench_step_serial)
					_completed_workbench_step_publication = bool(local_lab.get("step",false))
				if _lab_active and _scenario_host.active() and not _scenario_host.after_tick():
					_lab_status = _scenario_host.last_error
					local_paused = true
					_mutex.lock()
					_paused = true
					_mutex.unlock()
				if _world.has_method(&"has_failed") and _world.has_failed():
					_simulation_failed = true
				lockstep_ticked = _lockstep_record_tick(local_body_publication, not _simulation_failed)

		if local_lab.has("_paused_step_token"):
			_finish_paused_step(local_lab,native_ticked_this_turn)
		# Failure must still retire a queued author operation with a receipt.
		if _simulation_failed: _consume_art()
		if frontier != null:
			frontier.owner_pump(_world,_world_generation,_micro_active and not _simulation_failed and not _persistent_mode and not _mechanical_lease_active and _workbench_extent==FrontierQueue.SIZE and local_workbench_sample.get("states",[]).is_empty())
			if frontier.state().retired:
				_mutex.lock()
				if _frontier == frontier: _frontier = null
				_mutex.unlock()

		_consume_paint(local_paused)
		# Desktop can use its scheduled idle tail for capture. Browser work
		# returns after the existing bounded authoring slice so input can run.
		if not single_turn and local_paused and not _simulation_failed:
			_service_paused_capture_before(next_tick_usec + local_pixel_interval_usec)
		if _world.has_method(&"has_failed") and _world.has_failed():
			_simulation_failed = true
		_mutex.lock()
		_legacy_edit_inflight = false
		_world_change_inflight = false
		if _material_audition.enabled:
			_material_audition.consume(_world,_world_generation,_material_audition_error_locked())
		_mutex.unlock()
		_consume_material_capture(local_paused,native_ticked_this_turn)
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

		if single_turn:
			return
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
				CyberNativeCellWorld.precise_delay_usec(WORKBENCH_SAMPLE_POLL_USEC)
				now_usec = Time.get_ticks_usec()
			next_tick_usec = mini(next_tick_usec, now_usec)
		var wait_usec: int = next_tick_usec - now_usec
		if wait_usec > 0:
			OS.delay_usec(wait_usec)
		elif -wait_usec > local_pixel_interval_usec * MAX_BACKLOG_TICKS:
			_worker_overruns += 1
			var running_canvas := native_ticked_this_turn and not local_paused and not local_pause_request \
					and not _simulation_failed and not local_reset_requested \
					and _workbench_extent != Vector2i.ZERO and workbench_serial < 0 \
					and local_rigid_body_states.is_empty()
			next_tick_usec = now_usec - retained_overrun_usec(-wait_usec, local_pixel_interval_usec, running_canvas)


# When the picture just published was due, rather than when it came. World turns arrive a
# little early or late around the same 60 Hz. Measured from its arrival, every early turn
# would leave the picture a turn old. At most one interval is owed, so pictures still
# average no more than the chosen rate.
static func render_beat(last_usec: int, now_usec: int, interval_usec: int) -> int:
	return clampi(last_usec+interval_usec,now_usec-interval_usec,now_usec)


# Preserve the usual three-tick catch-up bound across short scheduler stalls.
# Each catch-up turn still samples commands and earns its own tick normally.
static func retained_overrun_usec(late_usec: int, interval_usec: int, running_canvas: bool) -> int:
	if not running_canvas or interval_usec != TICK_INTERVAL_USEC or late_usec > 200000:
		return 0
	return mini(maxi(late_usec, 0), MAX_BACKLOG_TICKS * interval_usec)


# Looks change only when one is painted or its cell becomes something else. Copy the plane
# then, at most eight times a second while running; a stale number is never drawn over a
# different material, so a short wait is invisible.
var _finish_plane := PackedByteArray()
var _finish_extent := Vector2i.ZERO
var _finish_serial: int = 0
var _finish_source := Vector2i(-1,-1)
var _finish_copied_usec: int = 0
func _capture_finishes(now_usec: int) -> void:
	if not _world.has_method(&"get_finish_revision"): return
	var source := Vector2i(_world_generation,int(_world.get_finish_revision()))
	if source == _finish_source: return
	if source.x == _finish_source.x and now_usec - _finish_copied_usec < 125000 and not _paused: return
	_finish_source = source
	_finish_copied_usec = now_usec
	var plane := PackedByteArray()
	if source.y > 0: plane = _world.refresh_finish_plane() if _world.has_method(&"refresh_finish_plane") else _world.copy_finish_plane()
	if plane.is_empty() and _finish_plane.is_empty(): return
	_finish_plane = plane
	_finish_extent = _workbench_extent if _workbench_extent != Vector2i.ZERO else Vector2i(CyberCellWorld.WORLD_WIDTH,CyberCellWorld.WORLD_HEIGHT)
	_finish_serial += 1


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
		"track_cargo":_track_delivery,

		"pixelflyers_payload":_pixelflyers_payloads.receipt(),
		"coupling_only_completions":_coupling_only_count,
		"coupling_response_usec":_coupling_response_time(snapshot),
		"workbench_hard_surface_revision":source.lab_context.workbench_hard_surface_revision,
		"workbench_completed_sample":_workbench_completed_sample,
		"workbench_refusal":_workbench_refusal,
		"workbench_step_serial":_workbench_step_serial,
	}
	if not _workbench_retired_response.is_empty():
		snapshot.lab_context["workbench_retired_response"] = _workbench_retired_response.duplicate()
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
	_compose_snapshot(worker_step_time_ms,paused,render_snapshot_interval_usec,force_render_full_refresh,
		rigid_body_states,rigid_body_epoch)


func _compose_snapshot(worker_step_time_ms: float, paused: bool, render_snapshot_interval_usec: int,
		force_render_full_refresh: bool, rigid_body_states: PackedFloat32Array, rigid_body_epoch: int,
		accept_actor: Callable = Callable(), mechanical_step: int = 0) -> String:
	# Consume the exact completed turn once; a retained Step serial alone must
	# never accelerate later live/status publications or survive replacement.
	var completed_workbench_step: bool = _completed_workbench_step_publication
	_completed_workbench_step_publication = false
	# A binding may quarantine between ticks (an edit, coupling or observation).
	# Native health, not only simulation_tick's return, owns publication admission.
	if _world.has_method(&"has_failed") and _world.has_failed():
		_simulation_failed = true
	if _simulation_failed:
		_publish_failure_snapshot()
		return "native_world_failed"
	_mutex.lock()
	_refresh_material_primitives_configuration_locked()
	_mutex.unlock()
	# One boolean per publication: no diagnostic dictionary work on ordinary ticks.
	var commit_publication: bool = _commit_publication_pending
	if commit_publication: _commit_marks["worker_snapshot_started_at_usec"] = Time.get_ticks_usec()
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
	var completed_step_publication: bool = false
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
	completed_step_publication = not _paused_step_intent.is_empty() and _paused_step_intent.state=="executed"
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
	var workbench_physics: bool = _workbench_extent != Vector2i.ZERO and not _mechanical_lease_active
	if not workbench_physics:
		_mutex.lock()
		_published_physics_snapshot = null
		_mutex.unlock()
	var render_due: bool = (
		force_render_full_refresh
		or (
			_world.revision != _last_attempted_render_revision
			# An explicit paused Step completes its changed material publication
			# with the native turn. Otherwise its UI acknowledgement can precede
			# the image, and a later refused edit appears to change retained cells.
			# Live cadence and unchanged Steps still use their existing paths.
			and (completed_workbench_step
				or now_usec - _last_render_snapshot_usec >= render_snapshot_interval_usec)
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
		_last_render_snapshot_usec = render_beat(_last_render_snapshot_usec,now_usec,render_snapshot_interval_usec)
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
	_capture_finishes(now_usec)
	snapshot.finish_serial = _finish_serial
	snapshot.finish_plane = _finish_plane
	snapshot.finish_extent = _finish_extent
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
		# The existing frame-pause ticket also belongs to admitted Water/Lab Worlds.
		"workbench_pause_ack_serial":_workbench_pause_ack_serial,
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
	if _mechanical_lease_active:
		snapshot.lab_context["mechanical_lease"] = {"active":true,"lease_id":_mechanical_lease_id,
			"generation":_mechanical_lease_generation,"native_tick":_mechanical_published_tick,
			"replacement_required":true}
	if _workbench_extent != Vector2i.ZERO:
		var response_usec := _coupling_response_time(snapshot)
		if _workbench_display.get("coupling_only",false) and response_usec < 0:
			# A later authoring/status publication may change the World without
			# changing the offered body sample. Native has already prepared it;
			# retire only the stale response and request a fresh Main-owned pose
			# observation. Repreparing the same serial violates native freshness.
			_workbench_retired_response = {"status":"fresh_observation_required",
				"session":int(_workbench_display.session),"epoch":int(_workbench_display.epoch),
				"world_generation":int(_workbench_display.world_generation),
				"sample":int(_workbench_display.coupling_body_sample),
				"prepared_revision":int(_workbench_display.revision),
				"retired_revision":int(snapshot.simulation_world_revision)}
			_workbench_result = {}
			_workbench_display = {}
			_workbench_completed_sample = -1
			_coupling_rounds_remaining = 0
		if not _workbench_retired_response.is_empty():
			snapshot.lab_context["workbench_retired_response"] = _workbench_retired_response.duplicate()
		snapshot.lab_context["coupling_response_usec"] = response_usec
		snapshot.lab_context["workbench_gcr"] = _workbench_result
		snapshot.lab_context["track_cargo"] = _track_delivery

		snapshot.lab_context["pixelflyers_payload"] = _pixelflyers_payloads.receipt()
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
		if _world.has_method(&"get_water_spray"):
			var spray: Dictionary = _world.get_water_spray()
			spray["receipt"] = _water_spray_receipt.duplicate(true)
			snapshot.lab_context["water_spray"] = spray
		if _world.has_method(&"get_water_driver"):
			var driver: Dictionary = _world.get_water_driver()
			driver["receipt"] = _water_driver_receipt.duplicate(true)
			driver["world_generation"] = _world_generation
			snapshot.lab_context["water_driver"] = driver
		if _world.has_method(&"get_wave_flow_status"):
			snapshot.lab_context["wave_flow"] = _world.get_wave_flow_status()
			snapshot.lab_context["wave_law"] = _wave_law_receipt
			if _wave_tiers_wanted and _world.has_method(&"get_wave_tiers"):
				snapshot.lab_context["wave_tiers"] = _world.get_wave_tiers()
	var completion_cell_only: bool = false
	if paused or completed_step_publication:
		var cell_only: bool = _paused_step_cell_only()
		if paused: snapshot.lab_context["paused_step_cell_only"] = cell_only
		if completed_step_publication: completion_cell_only = cell_only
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
		return "native_world_failed"
	# No public step, pose, response or render mailbox can escape before
	# this barrier. Only the joined main-thread lease has an actor acceptor.
	if _mechanical_lease_active:
		if not accept_actor.is_null():
			if not accept_actor.is_valid(): return "mechanical_actor_retired"
			var refusal: Variant = accept_actor.call(snapshot.serial,_workbench_result)
			if not refusal is String: return "mechanical_actor_no_acknowledgement"
			if not refusal.is_empty(): return refusal
		_mechanical_published_tick = snapshot.tick_index
		_workbench_step_serial = maxi(_workbench_step_serial,mechanical_step)
		snapshot.lab_context.mechanical_lease.native_tick = _mechanical_published_tick
		snapshot.lab_context["workbench_step_serial"] = _workbench_step_serial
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
	_publish_paused_step_locked(snapshot,completion_cell_only)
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
	# Bind the first matching publication to the exact committed generation.
	# This is independent of Main observing or uploading that mailbox.
	if _scenario_request_applied:
		var scenario_receipt: Dictionary = _live_scenario_receipts.get(_scenario_request_serial,{})
		if not scenario_receipt.is_empty() and scenario_receipt.status == "committed" and int(scenario_receipt.get("world_generation",-1)) == snapshot.physics_world_generation and not scenario_receipt.has("published_usec"):
			scenario_receipt.published_usec = snapshot.worker_handoff_usec
			scenario_receipt.published_snapshot_serial = snapshot.serial
			scenario_receipt.render_generation = snapshot.render_world_generation
			scenario_receipt.render_serial = snapshot.render_snapshot_serial
	_published_snapshot = snapshot
	if commit_publication:
		_commit_marks["worker_snapshot_published_at_usec"] = Time.get_ticks_usec()
		_commit_marks_published = _commit_marks.duplicate()
		_commit_publication_pending = false
	_mutex.unlock()

	if workbench_physics: _notify_workbench_completion(rigid_body_epoch)
	return ""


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


func _publish_failure_snapshot(owner_error: String = "") -> void:
	_mutex.lock()
	_paused_step_completion_ready = {}
	if not _paused_step_intent.is_empty(): _retire_paused_step_locked("cancelled","native_publication_failed")
	_refresh_material_primitives_configuration_locked()
	_mutex.unlock()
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
	snapshot.last_tick_error = owner_error if not owner_error.is_empty() else str(_world.get_last_tick_error())
	_mutex.lock()
	_pending_emissions.clear()
	snapshot.worker_handoff_usec = Time.get_ticks_usec()
	_published_physics_snapshot = snapshot if _running else null
	_published_snapshot = snapshot
	_mutex.unlock()


func _take_native_render_snapshot(force_full: bool) -> Dictionary:
	# Value-only observation seam; ordinary native and publication policy is unchanged.
	return _world.take_render_snapshot(force_full, true)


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
	# Separate packed array handles protect a pending generation even
	# from an accidental reader write. The next ACK drops both pending
	# references. An append before that ACK rebases into private storage.
	_published_render_patch_rectangles = PackedInt32Array(_pending_render_patch_rectangles)
	_published_render_patch_cells = PackedByteArray(_pending_render_patch_cells)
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
		if packet_channels not in [1, 2, 4] or packet_rectangles != PackedInt32Array([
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
		var dirty_budget: int = maxi(CyberCellWorld.WORLD_WIDTH * CyberCellWorld.WORLD_HEIGHT, extent.x * extent.y) * packet_channels
		var baseline_metadata: int = RENDER_PATCH_METADATA_STRIDE if _pending_render_baseline_bytes > 0 else 0
		# Ocean canvases may dirty more than 256 regions. Retain the donor's
		# finite tile-grid budget and the cumulative one-canvas byte budget.
		var patch_budget: int = MAX_PENDING_RENDER_PATCHES
		if _workbench_extent != Vector2i.ZERO:
			patch_budget = maxi(patch_budget,(extent.x/64+2)*(extent.y/64+2))
		patch_budget = mini(patch_budget,32768)
		if packet_channels not in [1, 2, 4] \
				or (data_offset_base > 0 and packet_channels != _pending_render_channels) \
				or packet_rectangles.size() % RENDER_PATCH_METADATA_STRIDE != 0 \
				or data_offset_base - _pending_render_baseline_bytes + packet_cells.size() > dirty_budget \
				or _pending_render_patch_rectangles.size() - baseline_metadata + packet_rectangles.size() \
					> patch_budget * RENDER_PATCH_METADATA_STRIDE:
			_pending_render_recovery_required = true
			return
		# A native exchange packet is detached from the World. With no
		# backlog its offsets already refer to the start of this journal.
		if data_offset_base == 0:
			_pending_render_patch_rectangles = packet_rectangles
			_pending_render_patch_cells = packet_cells
		else:
			# Never append in place to an incoming packet, baseline or
			# published generation. This also protects a slow renderer
			# when several edits arrive before the first consumption.
			var merged_cells := _pending_render_patch_cells.duplicate()
			var merged_rectangles := _pending_render_patch_rectangles.duplicate()
			merged_cells.append_array(packet_cells)
			var first := merged_rectangles.size()
			merged_rectangles.append_array(packet_rectangles)
			for i: int in range(first+4,merged_rectangles.size(),RENDER_PATCH_METADATA_STRIDE):
				merged_rectangles[i] += data_offset_base
			_pending_render_patch_cells = merged_cells
			_pending_render_patch_rectangles = merged_rectangles

	# Native exchange serials restart on validated World replacement. Desktop
	# acknowledgements belong to the worker lifetime and must remain monotonic.
	_pending_render_snapshot_serial = maxi(_pending_render_snapshot_serial+1,packet_serial)
	_pending_render_channels = packet_channels
	_pending_render_payload_generation += 1
