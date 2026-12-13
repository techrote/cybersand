extends RefCounted

# Explicit browser qualification. A private synchronous owner exercises the
# actual RAMCACHE preparation/import/cancellation APIs. No live application
# World, profile store, process worker setting or scene is mutated.
const Worker = preload("res://scripts/simulation_worker.gd")
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const WATCHDOG_MS: int = 60000

var _tree: SceneTree
var _worker: CyberSimulationWorker
var _report: Dictionary
var _authoring: Dictionary
var _original: Dictionary
var _source_hash: String
var _native_bound: int
var _frames: int = 0


func _pool_state() -> Dictionary:
	if not OS.has_feature("web"): return {}
	var encoded: Variant = JavaScriptBridge.eval("""JSON.stringify((() => {
		const p = typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.PThread;
		return p ? {running:p.runningWorkers?.length ?? null, unused:p.unusedWorkers?.length ?? null,
			finished:p.finishedThreads?.size ?? null, pthreads:Object.keys(p.pthreads || {}).length} : {};
	})())""")
	var parsed: Variant = JSON.parse_string(str(encoded))
	return parsed if parsed is Dictionary else {}


func _check(value: bool, label: String) -> bool:
	_report.checks.append({"name":label,"passed":value})
	if not value: _report.failures.append(label)
	return value


func _step() -> void:
	await _tree.process_frame
	_worker.advance_synchronous()
	_frames += 1


func _wait(predicate: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec()+WATCHDOG_MS
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		await _step()
	return false


func _request(kind: String, operation: String, values: Dictionary = {}) -> Dictionary:
	var request: Dictionary = values.duplicate(true)
	request.kind = kind
	request.operation_id = operation
	var admitted: Dictionary = _worker.persistent_request(request)
	if not admitted.get("ok",false): return admitted
	var token: int = int(admitted.token)
	if not await _wait(func() -> bool: return _worker.persistent_poll(token).get("status","")!="pending"):
		return {"ok":false,"error":"Private resident owner request watchdog"}
	return _worker.persistent_poll(token)


func _identity(area: String) -> Dictionary:
	return {"session_id":"1".repeat(32),"area_id":area,"incarnation":area.repeat(32),
		"runtime_sha256":"2".repeat(64),"authored_source_sha256":_source_hash}


func _prediction(area: String, operation: String) -> Dictionary:
	return {"identity":_identity(area),"operation_id":operation,"authoring":_authoring,
		"capture":_original,"max_ticks":2,"max_us":100000,
		"reservation_bytes":3*_native_bound+64*1024*1024,"max_native_bytes":_native_bound}


func _prediction_result(token: int) -> Dictionary:
	if not await _wait(func() -> bool: return _worker.persistent_prefetch_poll(token).get("status","")!="pending"):
		return {"ok":false,"error":"Private prefetch watchdog"}
	return _worker.persistent_prefetch_poll(token)


func _paused(value: bool) -> void:
	_worker.set_frame_state(0,false,value,Vector2i(256,256),Vector2i.ZERO,Vector2i(512,512),0,0,true,false,true)


func _installed() -> bool:
	var snapshot: CyberSimulationSnapshot = _worker.take_latest_snapshot(0)
	return snapshot!=null and int(snapshot.lab_context.get("scenario_request_serial",-1))==1 \
		and bool(snapshot.lab_context.get("scenario_request_applied",false))


func _finish() -> Dictionary:
	_report["pool_before_retirement"] = _pool_state()
	if _worker!=null:
		_report["owner_before_retirement"] = _worker.execution_owner_status()
		_worker.stop_worker()
		_worker = null
	# Let browser thread-exit messages retire reusable pool entries. These are
	# observable JS pool counts, not a claim about native allocation or RSS.
	for index: int in range(4): await _tree.process_frame
	_report["pool_after_retirement"] = _pool_state()
	_report["main_frames"] = _frames
	_report.ok = _report.failures.is_empty()
	_report.terminal = true
	return _report


func run(tree: SceneTree, requested_workers: int = 6) -> Dictionary:
	_tree = tree
	_report = {"schema":"cybersand-web-residency-probe-v1","terminal":false,"ok":false,
		"web":OS.has_feature("web"),"threaded":OS.has_feature("threads"),
		"checks":[],"failures":[],"phases":[],
		"scope":"private native three-area RAMCACHE lifecycle; no persistent storage or gameplay timing claim"}
	_report["pool_at_start"] = _pool_state()
	var setting_before: Variant = ProjectSettings.get_setting("cybersand/native_worker_threads",0)
	var resolution: Dictionary = Benchmark.worker_resolution(requested_workers)
	_report["worker_resolution"] = resolution
	if not _check(resolution.get("ok",false),"Bounded native worker request resolves"): return await _finish()
	var workers: int = int(resolution.resolved_workers)
	var fixture: Dictionary = Fixture.create(workers)
	if not _check(not fixture.has("error"),"Native 512 continuation reference constructs"): return await _finish()
	_source_hash = str(fixture.checked.hash)
	var definition: Dictionary = fixture.checked.definition
	var options: Dictionary = fixture.options.duplicate(true)
	var policy: PackedInt32Array = fixture.bridge.default_liquid_policy()
	_authoring = {"setup":Setup.fresh(policy,Vector2i(512,512)),"definition":definition,
		"generated_packet":{},"material_baseline":{},
		"camera":{"origin":Vector2i.ZERO,"view_size":Vector2i(512,512),"zoom":1.0,"mode":"overview"}}
	var expected_hashes: Dictionary = {}
	for tick: int in range(3):
		if tick>0 and not _check(fixture.world.simulation_tick(),"Independent reference actually ticks"): return await _finish()
		var reference: Dictionary = fixture.bridge.capture_workbench_continuation(fixture.world)
		if not _check(str(reference.get("sha256","")).length()==64,"Independent native continuation captures"): return await _finish()
		expected_hashes[tick] = str(reference.sha256)
	# The reference must retire before constructing the resident owners. It is
	# not an additional hidden pool in the capacity observation below.
	fixture = {}
	await _tree.process_frame
	_worker = Worker.new(false,true)
	_worker.set_physical_actor_epoch(31)
	_paused(true)
	if not _check(_worker.start_worker(Vector2(24,222))==OK,"Private synchronous owner starts"): return await _finish()
	_worker.queue_lab({"scenario_reset":definition,"scenario_request_serial":1,"scenario_mode":"Inspect",
		"sampled_character_enabled":false,"runtime_enclosure_recovery_enabled":false,"exploratory_actor_definitions":[],
		"liquid_policy":policy,"controlled_liquid_setup":options})
	if not _check(await _wait(_installed),"Private current Workbench installs"): return await _finish()
	var lease: String = "3".repeat(32)
	var captured: Dictionary = await _request("capture",lease)
	if not _check(captured.get("ok",false),"Active A captures through ordinary owner API"): return await _finish()
	_original = captured.result.capsule
	var bound: Dictionary = await _request("resident_bind",lease,{"identity":_identity("a")})
	if not _check(bound.get("ok",false),"Active A binds real native resident handle"): return await _finish()
	var active_handle: int = int(bound.result.receipt.handle)
	_native_bound = int(bound.result.receipt.native_reservation_bytes)
	_check(int(bound.result.receipt.worker_threads)==workers,"Active native worker capacity matches requested profile")
	if not _check((await _request("release",lease)).get("ok",false),"Initial native lease releases"): return await _finish()
	_paused(false)
	if not _check(await _wait(func() -> bool: return int(_worker.paint_state().tick)>=3),"Active A actually advances"): return await _finish()
	var started_tick: int = int(_worker.paint_state().tick)
	var admitted: Dictionary = _worker.persistent_prefetch_request(_prediction("b","4".repeat(32)))
	if not _check(admitted.get("ok",false),"Cold B preparation admits"): return await _finish()
	var prepared: Dictionary = await _prediction_result(int(admitted.token))
	if not _check(prepared.get("ok",false) and prepared.get("status","")=="ready",
		"B private preparation completes: "+str(prepared.get("error",""))): return await _finish()
	var receipt_b: Dictionary = prepared.result.receipt
	var ticks_b: int = int(receipt_b.completed_tick)
	var held_b: Dictionary = await _request("resident_capture","5".repeat(32),{"receipt":receipt_b})
	if not _check(held_b.get("ok",false),"Inactive B captures without replacing A"): return await _finish()
	_check(ticks_b>0 and ticks_b<=2 and str(held_b.result.capsule.sha256)==str(expected_hashes.get(ticks_b,"")),
		"Prepared native continuation exactly matches uninterrupted reference")
	_check(int(_worker.paint_state().tick)>started_tick,"Active A advances while B prepares")
	_report.phases.append({"phase":"B-ready","native_workers":receipt_b.worker_threads,
		"completed_tick":ticks_b,"continuation_sha256":held_b.result.capsule.sha256,"pool":_pool_state()})
	var before: int = int(_worker.persistent_prefetch_poll(0).private_preparations_started)
	admitted = _worker.persistent_prefetch_request(_prediction("c","6".repeat(32)))
	if not _check(admitted.get("ok",false),"C preparation admits with two resident native Worlds"): return await _finish()
	var token: int = int(admitted.token)
	if not _check(await _wait(func() -> bool: return int(_worker.persistent_prefetch_poll(token).private_preparations_started)>before),
		"Actual private C preparation starts before cancellation"): return await _finish()
	_check(_worker.persistent_prefetch_cancel(token),"Cancellation binds exact outstanding private token")
	var cancelled: Dictionary = await _prediction_result(token)
	_check(cancelled.get("ok",false) and cancelled.get("status","")=="cancelled",
		"Cancelled C joins and retires without adoption")
	_report.phases.append({"phase":"C-cancelled","pool":_pool_state()})
	var residents: Dictionary = await _request("resident_status","7".repeat(32))
	if not _check(residents.get("ok",false) and residents.result.entries.size()==2 \
		and int(residents.result.active.handle)==active_handle,"Cancellation retains exactly A/B and original active A"):
		return await _finish()
	admitted = _worker.persistent_prefetch_request(_prediction("c","8".repeat(32)))
	if not _check(admitted.get("ok",false),"Successor C preparation reuses retired resources"): return await _finish()
	prepared = await _prediction_result(int(admitted.token))
	if not _check(prepared.get("ok",false) and prepared.get("status","")=="ready",
		"Successor C completes with two retained native Worlds"): return await _finish()
	residents = await _request("resident_status","9".repeat(32))
	if not _check(residents.get("ok",false) and residents.result.entries.size()==3 \
		and int(residents.result.active.handle)==active_handle,"Three native resident owners retain original active authority"):
		return await _finish()
	_report.phases.append({"phase":"C-ready-three-HOT","native_workers":prepared.result.receipt.worker_threads,
		"resident_count":residents.result.entries.size(),"private_preparations_started":prepared.private_preparations_started,
		"native_counters":residents.result.get("counters",{}),"pool":_pool_state()})
	_check(ProjectSettings.get_setting("cybersand/native_worker_threads",0)==setting_before,"Process worker setting remains untouched")
	return await _finish()
