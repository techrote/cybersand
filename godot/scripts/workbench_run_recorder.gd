extends RefCounted

# Main-thread observer only. One run covers one installed World and actor owner.
# Counter deltas and cost means span the run. Percentiles and raw columns cover
# the latest LIMIT process intervals, even if a creator leaves capture running.
const LIMIT := 4096
const REPORT_US := 250000
const COLUMNS := ["elapsed","frame_ms","native_ticks","actor_steps","manual_steps","draws",
	"native_ms","worker_ms","publication_ms","upload_ms","pilot","rapier_steps","accepted_segments","owner_ms"]

var active := false
var recording := false
var live: Dictionary = {}
var last: Dictionary = {}
var serial := 0

var _wb: Control
var _context: Dictionary
var _rows: Array[Array] = []
var _frames := 0
var _start_us := 0
var _end_us := 0
var _report_us := 0
var _ticks := 0
var _steps := -1
var _manual := -1
var _rapier := -1
var _segments := -1
var _owner_sum := 0.0
var _owner_samples := 0
var _draws := -1
var _rendered := false
var _last_upload := 0
var _native_sum := 0.0
var _worker_sum := 0.0
var _publication_sum := 0.0
var _native_samples := 0
var _upload_sum := 0.0
var _upload_samples := 0
var _active_cells := -1
var _fallback := ""

func mount(wb: Control) -> void:
	retire()
	_wb = wb

func retire() -> void:
	if active: _finish("Interrupted","Workbench closed")
	_wb = null

func _snapshot(host: Control) -> CyberSimulationSnapshot:
	# Structures publishes synchronously before completed_intervals advances.
	# The normal UI snapshot can still be showing the previous owner or tick.
	if host.workbench_mechanical_active(): return host.simulation_worker.take_latest_snapshot(0)
	return host.latest_snapshot

func arm(duration: float = 0.0) -> bool:
	if not is_instance_valid(_wb) or not is_instance_valid(_wb.host): return false
	if active: return _wb.refuse("A playtest is already armed or running.")
	if not is_finite(duration) or duration < 0.0: return _wb.refuse("Use a non-negative duration in seconds.")
	if _wb.applied.is_empty() or _wb.busy(): return _wb.refuse("Wait for the current World transaction.")
	if _wb._mechanical_owner_retired(): return _wb.refuse("Restore start before recording.")
	var fault := _problem()
	if not fault.is_empty(): return _wb.refuse(fault)
	var host: Control = _wb.host
	var snap := _snapshot(host)
	var shared: bool = host.workbench_mechanical_active()
	var ctl: Node = host.workbench_mechanics
	var session: CyberPhysicalActorSession = host.physical_actor_session
	_context = {"duration":duration,"generation":snap.physics_world_generation,"epoch":host._physical_epoch,
		"shared":shared,"lease_id":ctl.lease_id if shared else 0,
		"controller":ctl.get_instance_id() if shared else 0,
		"material_owner":ctl.material._owner.get_instance_id() if shared else 0,
		"worker":host.simulation_worker.get_instance_id(),"owner":session.get_instance_id() if session != null else 0,
		"backend":snap.backend_name,"worker_request":snap.native_worker_request,"failure_count":snap.tick_failure_count,
		"extent":[host.world_extent.x,host.world_extent.y],"name":str(_wb.applied.get("name","")),
		"water":_wb._water_identity(host.tower_context),"scope":_wb.simulation_scope.mode}
	_rows.clear()
	_frames = 0
	_start_us = 0
	_end_us = 0
	_ticks = 0
	_steps = 0 if session != null else -1
	_manual = _steps
	_rapier = _steps
	_segments = 0 if shared else -1
	_owner_sum = 0.0
	_owner_samples = 0
	_rendered = DisplayServer.get_name() != "headless"
	_draws = 0 if _rendered else -1
	_native_sum = 0.0
	_worker_sum = 0.0
	_publication_sum = 0.0
	_upload_sum = 0.0
	_native_samples = 0
	_upload_samples = 0
	_active_cells = -1
	_fallback = ""
	active = true
	if host.paused: _report("Armed","Waiting for Play")
	else: _begin()
	return true

func _problem() -> String:
	if not is_instance_valid(_wb) or not is_instance_valid(_wb.host): return "Workbench closed"
	var host: Control = _wb.host
	if not host.pending_microscenario_apply.is_empty(): return "World transaction started"
	var held: String = _wb._held_owner_reason()
	if not held.is_empty(): return held
	var shared: bool = host.workbench_mechanical_active()
	if active and shared != _context.shared: return "Structures ownership changed"
	var refusal := str(host.tower_context.get("workbench_refusal",""))
	if not refusal.is_empty(): return refusal
	var snap := _snapshot(host)
	if snap == null or snap.physics_world_generation < 0: return "Waiting for the native World"
	if snap.simulation_failed or host.simulation_worker.has_failed(): return "Native World failed"
	if shared:
		var ctl: Node = host.workbench_mechanics
		if not ctl.active() or not is_instance_valid(ctl.material._owner): return "Structures owner retired"
		if not is_instance_valid(ctl._actors) or ctl._actors != host.physical_actor_session:
			return "Structures recording requires a shared actor space."
		var lease: Dictionary = snap.lab_context.get("mechanical_lease",{})
		var state: Dictionary = host.simulation_worker.workbench_mechanical_status()
		if not state.active or not lease.get("active",false) or state.lease_id != ctl.lease_id \
				or lease.lease_id != ctl.lease_id or state.generation != ctl.generation \
				or lease.generation != ctl.generation or snap.physics_world_generation != ctl.generation \
				or state.published_tick != snap.tick_index or lease.native_tick != snap.tick_index:
			return "Structures publication does not match the lease"
		if active and (ctl.lease_id != _context.lease_id or ctl.get_instance_id() != _context.controller \
				or ctl.material._owner.get_instance_id() != _context.material_owner):
			return "Structures lease changed"
	elif snap.lab_context.has("mechanical_lease") or _wb._mechanical_owner_retired():
		return "Restore start after Structures"
	if active:
		if snap.backend_name != _context.backend: return "Simulation backend changed"
		var session: CyberPhysicalActorSession = host.physical_actor_session
		var owner := session.get_instance_id() if session != null else 0
		if snap.physics_world_generation != _context.generation or host._physical_epoch != _context.epoch \
				or owner != _context.owner or host.simulation_worker.get_instance_id() != _context.worker:
			return "World or actor owner changed"
		if snap.tick_failure_count != _context.failure_count: return "Native tick failure"
	return ""

func _begin() -> void:
	# Rebase on Play, excluding paused edits and single steps from the window.
	var host: Control = _wb.host
	var session: CyberPhysicalActorSession = host.physical_actor_session
	_context.first_tick = _snapshot(host).tick_index
	if _context.shared:
		var ctl: Node = host.workbench_mechanics
		_context.first_interval = ctl.completed_intervals
		_context.first_segment = ctl.completed_segments
		_context.first_rapier = ctl.material._owner.manual_step_count()
	_context.first_step = session.tick if session != null else -1
	_context.first_manual = session.bridge.manual_step_count() if session != null else -1
	_context.first_draw = Engine.get_frames_drawn() if _rendered else -1
	_context.pilot = _wb.pilot_id()
	_context.drive = _wb.scene_composer != null and _wb.scene_composer.driving
	_context.scope = _wb.simulation_scope.mode
	_last_upload = host.last_uploaded_render_snapshot_serial
	_start_us = Time.get_ticks_usec()
	_end_us = _start_us
	recording = true
	_report("Recording","")

func sample() -> void:
	if not active: return
	var fault := _problem()
	if not fault.is_empty():
		_finish("Interrupted",fault)
		return
	var host: Control = _wb.host
	if not recording:
		if not host.paused: _begin()
		return
	var now := Time.get_ticks_usec()
	if now <= _end_us: return
	var snap := _snapshot(host)
	var session: CyberPhysicalActorSession = host.physical_actor_session
	var ticks: int = snap.tick_index - _context.first_tick
	var steps: int = session.tick - _context.first_step if session != null else -1
	var manual: int = session.bridge.manual_step_count() - _context.first_manual if session != null else -1
	var draws: int = Engine.get_frames_drawn() - _context.first_draw if _rendered else -1
	if ticks < _ticks or steps < _steps or manual < _manual or draws < _draws:
		_finish("Interrupted","A playback counter reset")
		return
	var owner_ms := -1.0
	if _context.shared:
		var ctl: Node = host.workbench_mechanics
		var segments: int = ctl.completed_segments - _context.first_segment
		var rapier: int = ctl.material._owner.manual_step_count() - _context.first_rapier
		# One actor completion can contain multiple Rapier segments. Never
		# promote a provisional actor step or a held publication to progress.
		if ticks != ctl.completed_intervals - _context.first_interval or ticks != steps or steps != manual \
				or segments < _segments or segments != rapier:
			_finish("Interrupted","Structures completion counters disagree")
			return
		_segments = segments
		_rapier = rapier
		var interval: Dictionary = ctl.last_interval
		if ticks > _ticks and interval.get("accepted",false) and interval.get("native_tick_after",-1) == snap.tick_index \
				and interval.has("public_turn_usec"):
			owner_ms = float(interval.public_turn_usec) * 0.001
			_owner_sum += owner_ms
			_owner_samples += 1
	else:
		_rapier = manual
	# A process callback may see a repeated snapshot or skip several. Count
	# all accepted ticks, but never multiply one timing by the skipped ticks.
	var native := -1.0
	var worker := -1.0
	var publication := -1.0
	if ticks > _ticks and snap.last_native_tick_world_generation == _context.generation:
		native = snap.simulation_time_ms
		# Under the lease this field spans the main-thread pump, not a worker.
		if not _context.shared:
			worker = snap.worker_step_time_ms
			_worker_sum += worker
		publication = snap.snapshot_publication_time_ms
		_native_sum += native
		_publication_sum += publication
		_native_samples += 1
	var upload := -1.0
	if host.last_uploaded_world_generation == _context.generation and host.last_uploaded_render_snapshot_serial > _last_upload:
		_last_upload = host.last_uploaded_render_snapshot_serial
		upload = host.upload_time_ms
		_upload_sum += upload
		_upload_samples += 1
	_ticks = ticks
	_steps = steps
	_manual = manual
	_draws = draws
	var elapsed := (now - _start_us) / 1000000.0
	var row := [elapsed,(now - _end_us) / 1000.0,ticks,steps,manual,draws,native,worker,publication,upload,
		_wb.pilot_id(),_rapier,_segments,owner_ms]
	if _frames < LIMIT: _rows.append(row)
	else: _rows[_frames % LIMIT] = row
	_frames += 1
	_end_us = now
	if host.paused: _finish("Complete","Paused")
	elif _context.duration > 0.0 and elapsed >= _context.duration: _finish("Complete","Duration reached")
	elif now - _report_us >= REPORT_US: _report("Recording","")

func _report(status: String, reason: String) -> void:
	_report_us = Time.get_ticks_usec()
	# A joined worker's last scope reply belongs to pre-transfer scheduling.
	if not _context.shared and status != "Interrupted" and is_instance_valid(_wb) and is_instance_valid(_wb.host):
		var area: Dictionary = _wb.host.simulation_worker.workbench_scope_status()
		if area.get("generation",-1) == _context.generation:
			_active_cells = int(area.get("active_cells",-1))
			if not str(area.get("fallback","")).is_empty(): _fallback = area.fallback
	var elapsed := (_end_us - _start_us) / 1000000.0
	var gaps := PackedFloat64Array()
	gaps.resize(_rows.size())
	for i: int in _rows.size(): gaps[i] = _rows[i][1]
	gaps.sort()
	live = {"status":status,"reason":reason,"elapsed":elapsed,"native_ticks":_ticks,"actor_steps":_steps,
		"shared":_context.shared,"rapier_steps":_rapier,"accepted_segments":_segments,
		"owner_ms":_owner_sum / _owner_samples if _owner_samples > 0 else -1.0,"owner_samples":_owner_samples,
		"manual_steps":_manual,"draws":_draws,"native_hz":_ticks / elapsed if elapsed > 0.0 else -1.0,
		"actor_hz":_steps / elapsed if elapsed > 0.0 and _steps >= 0 else -1.0,
		"fps":_draws / elapsed if elapsed > 0.0 and _draws >= 0 else -1.0,
		"p95_ms":gaps[floori(gaps.size()*0.95)] if not gaps.is_empty() else -1.0,
		"p99_ms":gaps[floori(gaps.size()*0.99)] if not gaps.is_empty() else -1.0,
		"native_ms":_native_sum / _native_samples if _native_samples > 0 else -1.0,
		"worker_ms":_worker_sum / _native_samples if _native_samples > 0 and not _context.shared else -1.0,
		"publication_ms":_publication_sum / _native_samples if _native_samples > 0 else -1.0,
		"upload_ms":_upload_sum / _upload_samples if _upload_samples > 0 else -1.0,
		"native_samples":_native_samples,"upload_samples":_upload_samples,"frames":_frames,
		"retained":_rows.size(),"active_cells":_active_cells,"fallback":_fallback}

func stop(reason: String = "Stopped") -> Dictionary:
	if active:
		var fault := _problem()
		if not fault.is_empty(): _finish("Interrupted",fault)
		else: _finish("Complete" if recording else "Cancelled",reason)
	return last

func _finish(status: String, reason: String) -> void:
	# Stop at the last observed interval. A click is not a process frame.
	_report(status,reason)
	recording = false
	active = false
	serial += 1
	var raw := {}
	for key: String in COLUMNS: raw[key] = []
	for i: int in _rows.size():
		var row: Array = _rows[(_frames - _rows.size() + i) % LIMIT]
		for j: int in COLUMNS.size(): raw[COLUMNS[j]].append(row[j])
	last = live.duplicate()
	last.serial = serial
	last.context = _context
	last.raw = raw
	_rows.clear()
