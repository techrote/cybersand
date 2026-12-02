extends SceneTree

# Matched population profile. Same authored start, same view, same light
# observer. Only the number of exact one-cell support cuts changes.
const Fixture = preload("res://tests/support/object_shard_m4_population_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const TerrainCut = preload("res://tests/support/object_shard_m4_dynamics_cut.gd")
const Bridge = preload("res://scripts/object_shard_physics_bridge.gd")
const BACKEND_COUNTERS: Array[String] = ["collision_objects","shapes","physics_engine_shapes","spaces",
	"physics_worlds","joints","fluids","ids"]
var f: RefCounted
var requested: int = 0
var seconds: float = 4.0
var medium: String = "dry"
var structural_material: int = Setup.WOOD
var result: Dictionary = {}
var matrix: bool = false
var matrix_deadline_msec: int = 0
var trace_stalls: bool = false

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bodies="): requested=int(arg.trim_prefix("--bodies="))
		elif arg.begins_with("--seconds="): seconds=clampf(float(arg.trim_prefix("--seconds=")),3.0,10.0)
		elif arg.begins_with("--medium="): medium=arg.trim_prefix("--medium=")
		elif arg=="--matrix": matrix=true
		elif arg=="--trace-stalls": trace_stalls=true
	# Existing inert RedBrick gives Lava a stable owned-population control.
	# Destructive Wood/Lava chemistry is qualified by its separate corpus.
	if medium=="lava": structural_material=43
	if matrix: _run_matrix.call_deferred()
	else: _run.call_deferred()

func _initial_structural_count() -> int:
	return 972 if structural_material==Setup.WOOD else 960

func _initial_wood_count() -> int:
	return 972 if structural_material==Setup.WOOD else 12

func _counts() -> Dictionary:
	var owned: int = 0
	var awake: int = 0
	for row: Dictionary in f.frame().get("shards",[]):
		if not row.get("has_body",false): continue
		owned+=1
		awake+=int(not row.get("sleeping",true))
	return {"owned":owned,"awake":awake}

func _actual_counts() -> Dictionary:
	var owned: int = 0
	var awake: int = 0
	for entry: Dictionary in f.runtime().bridge.bodies.values():
		if not entry.get("active",false): continue
		owned+=1
		awake+=int(not bool(PhysicsServer2D.body_get_state(entry.rid,PhysicsServer2D.BODY_STATE_SLEEPING)))
	return {"owned":owned,"awake":awake}

func _boundary() -> Dictionary:
	var diag: Dictionary = f.diagnostics()
	return {"tick":f.tick(),"generation":f.frame().get("world_generation"),
		"main_steps":f.host.rapier_bridge.manual_step_count(),"actual":_actual_counts(),
		"native_counts":_counts(),"native":f.frame().get("metrics",{}).duplicate(true),
		"runtime":diag,"worker":f.host.simulation_worker.object_shard_owner_profile(),
		"execution":{"native_worker_request":f.host.latest_snapshot.native_worker_request,
			"native_worker_capacity":f.host.latest_snapshot.scheduler_thread_capacity_hint,
			"physics_ticks_per_second":Engine.physics_ticks_per_second,
			"liquid_policy":Array(f.bench.applied.liquid_policy)}}

func _deltas(after: Dictionary,before: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in after:
		if after[key] is int and before.get(key,0) is int and not key.contains("max"):
			out[key]=int(after[key])-int(before.get(key,0))
	return out

func _stage_deltas(after: Dictionary,before: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in after:
		if after[key] is Dictionary:
			out[key]=_deltas(after[key],before.get(key,{}))
	return out

func _summarize(before: Dictionary,after: Dictionary,elapsed: int) -> Dictionary:
	var native: int = int(after.tick)-int(before.tick)
	var intervals: int = int(after.runtime.physical_intervals)-int(before.runtime.physical_intervals)
	var steps: int = int(after.main_steps)-int(before.main_steps)
	return {"elapsed_usec":elapsed,"semantic_ticks":native,"physical_intervals":intervals,"actual_main_segments":steps,
		"semantic_ticks_per_second":native*1000000.0/maxi(1,elapsed),
		"physical_intervals_per_second":intervals*1000000.0/maxi(1,elapsed),
		"physical_segments_per_second":steps*1000000.0/maxi(1,elapsed),
		"actual_before":before.actual,"actual_after":after.actual,
		"execution_before":before.execution,"execution_after":after.execution,
		"native_counter_deltas":_deltas(after.native,before.native),
		"worker_counter_deltas":_deltas(after.worker,before.worker),
		"runtime_counter_deltas":_deltas(after.runtime,before.runtime),
		"main_stage_deltas":_stage_deltas(after.runtime.get("main_costs",{}),before.runtime.get("main_costs",{})),
		"control_timing_deltas":_control_deltas(after.runtime.get("control_timing",{}),before.runtime.get("control_timing",{})),
		"geometry_events":_geometry_events(after,before),
		"scope":"Attached coordinator world_ns does not time the ordinary owner World tick. Native tick duration comes from the copied simulation snapshot. occupancy_ns includes relocation. Main stage and control spans overlap worker and pump time; do not sum them as wall time."}

func _distribution(values: Array) -> Dictionary:
	if values.is_empty(): return {"samples":0}
	var ordered: Array = values.duplicate()
	ordered.sort()
	return {"samples":ordered.size(),"p50":ordered[maxi(0,ceili(ordered.size()*0.50)-1)],
		"p95":ordered[maxi(0,ceili(ordered.size()*0.95)-1)],
		"p99":ordered[maxi(0,ceili(ordered.size()*0.99)-1)],"worst":ordered.back()}

func _mutate_population() -> bool:
	result["mutations"]=[]
	var owners: Array = f.runtime().bridge.bodies.keys()
	owners.sort()
	for owner: int in owners:
		var row: Dictionary = {}
		for candidate: Dictionary in f.runtime().publication.get("shards",[]):
			if int(candidate.id)==owner: row=candidate
		var target: Dictionary = {}
		if not row.is_empty():
			var transform := Transform2D(float(row.rotation),Vector2(float(row.position_x),float(row.position_y)))
			for cell: int in range(row.materials.size()):
				if int(row.roles[cell])!=1 or int(row.materials[cell])!=structural_material: continue
				var position := Vector2i((transform*Vector2(cell%int(row.width)+0.5,floorf(float(cell)/int(row.width))+0.5)).floor())
				var visible: Dictionary = f.runtime().visible_target(position)
				if int(visible.get("owner",0))==owner and int(visible.get("cell",-1))==cell:
					target=visible
					break
		if not f.expect(not target.is_empty(),"one exact current structural corner exists for each mutation"): return false
		var tick: int = f.tick()
		var steps: int = f.runtime().physical_steps
		var rid: int = f.runtime().bridge.bodies[owner].rid.get_id()
		var started: int = Time.get_ticks_usec()
		var request: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
		if not f.expect(request.get("ok",false),"exact current geometry mutation admitted"): return false
		if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"mutation receives native completion"): return false
		if not await f.pause(): return false
		var elapsed: int = Time.get_ticks_usec()-started
		var receipt: Dictionary = {}
		for terminal: Dictionary in f.bench.object_shard_m4_port.results:
			if terminal.get("action_id")==request.action_id and terminal.get("port_generation")==request.port_generation:
				receipt=terminal.duplicate(true)
		var body: Dictionary = f.runtime().bridge.bodies.get(owner,{})
		if not f.expect(receipt.get("outcome")=="Applied" and not body.is_empty() and body.rid.get_id()==rid \
			and int(body.geometry_revision)>int(row.geometry_revision) and f.body_count()==requested \
			and f.tick()==tick and f.runtime().physical_steps==steps,
			"source-bound mutation rebuilds the same physical owner without consuming simulation time"): return false
		result.mutations.append({"owner":owner,"rid":rid,"elapsed_usec":elapsed,"tick":tick,
			"old_revision":row.geometry_revision,"new_revision":body.geometry_revision,"receipt":receipt})
	var costs: Array = []
	for mutation: Dictionary in result.mutations: costs.append(mutation.elapsed_usec)
	result["mutation_latency_usec"]=_distribution(costs)
	result["final_structural_material_count"]=f.material_count(structural_material)
	return f.expect(int(result.final_structural_material_count)==_initial_structural_count()-requested*(2 if structural_material==Setup.WOOD else 1),
		"one structural cell per admitted body is the only mutation material debit")

func _control_deltas(after: Dictionary,before: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in after:
		out[key]=_stage_deltas(after[key],before.get(key,{}))
	return out

func _geometry_events(after: Dictionary,before: Dictionary) -> Array:
	var out: Array = []
	var prior: Array = before.runtime.get("physics",{}).get("events",[])
	for event: Dictionary in after.runtime.get("physics",{}).get("events",[]):
		if event.get("kind")=="GeometryInstalled" and not prior.has(event):
			out.append(event)
	return out

func _install() -> bool:
	var generation: int = int(f.frame().world_generation)
	var authored: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1]]
	if medium!="dry":
		var material: int = {"water":Setup.WATER,"sand":Setup.SAND,"lava":Setup.LAVA}[medium]
		authored.edits.append([3,432,506,32,material])
	# Same twelve assemblies even in the zero-body control. Empty actor roster
	# avoids an unrelated rigid actor changing the contact workload.
	for i: int in range(12):
		var x: int = 16+i*40
		authored.edits.append([x,420,20,4,structural_material])
		authored.edits.append([x+20,421,1,1,Setup.WOOD])
		authored.edits.append([x+21,421,3,43,1])
	if not f.expect(f.bench.apply(authored),"matched twelve grounded planks admitted"): return false
	if not await f.until(f.installed,"matched native World installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>generation and f.runtime().owns_terrain(),
		"new matched native World attached"): return false
	if not await f.pause(): return false
	return f.expect(f.body_count()==0 and f.material_count(structural_material)==_initial_structural_count() \
		and f.material_count(Setup.WOOD)==_initial_wood_count(),
		"same intact authored material population before all cohort cuts")

func _stall_state(at_usec: int) -> Dictionary:
	# Only already-copied Main publications and small Main timing dictionaries.
	# No worker mutex, native World query, bridge diagnostic or collider readback.
	var runtime: Variant = f.runtime()
	var frame: Dictionary = f.frame()
	var snapshot: CyberSimulationSnapshot = f.host.latest_snapshot
	return {"at_usec":at_usec,"world_generation":frame.get("world_generation"),
		"world_revision":frame.get("world_revision"),"publication_sequence":frame.get("publication_sequence"),
		"native_tick":f.tick(),"physical_steps":runtime.physical_steps,"physical_intervals":runtime.physical_intervals,
		"phase":runtime.phase,"pending_kind":runtime._pending_kind,"pending_serial":runtime._pending_serial,
		"pump":{"calls":runtime.pump_calls,"usec_total":runtime.total_pump_usec,"usec_max":runtime.max_pump_usec,
			"waits":runtime.pump_waits,"budget_exhaustions":runtime.pump_budget_exhaustions},
		"native_counters":frame.get("metrics",{}).duplicate(),
		"main_stage_counters":runtime._costs.duplicate(true),
		"worker_control_counters":runtime._control_timing.duplicate(true),
		"latest_snapshot":{"tick":snapshot.tick_index,"native_tick_ms":snapshot.simulation_time_ms,
			"worker_step_ms":snapshot.worker_step_time_ms,"snapshot_copy_ms":snapshot.snapshot_copy_time_ms,
			"snapshot_publication_ms":snapshot.snapshot_publication_time_ms}}

func _window(label: String) -> bool:
	var before: Dictionary = _boundary()
	var start: int = Time.get_ticks_usec()
	var prior: int = start
	var prior_tick: int = f.tick()
	var cohorts: Dictionary = {}
	var samples: Dictionary = {"callback_usec":[],"observed_semantic_interval_usec":[],
		"native_tick_ms":[],"worker_step_ms":[],"snapshot_copy_ms":[],"snapshot_publication_ms":[]}
	var semantic_tick_advances: Array[int] = []
	var last_tick_observed_at: int = start
	var snapshot_tick: int = int(f.host.latest_snapshot.tick_index)
	var skipped_snapshot_ticks: int = 0
	var batched_tick_observations: int = 0
	var previous_trace: Dictionary = _stall_state(start) if trace_stalls else {}
	var stall_events: Array[Dictionary] = []
	var stalls_observed: int = 0
	var trace_calls: int = 0
	var trace_usec: int = 0
	var trace_max_usec: int = 0
	if not f.play(): return false
	while Time.get_ticks_usec()-start<int(seconds*1000000.0) and f.runtime().held_reason.is_empty() \
		and not f.host.simulation_worker.has_failed() \
		and (matrix_deadline_msec==0 or Time.get_ticks_msec()<matrix_deadline_msec):
		await process_frame
		var now: int = Time.get_ticks_usec()
		samples.callback_usec.append(now-prior)
		if trace_stalls:
			var trace_start: int = Time.get_ticks_usec()
			var current_trace: Dictionary = _stall_state(now)
			if now-prior>100000:
				stalls_observed+=1
				var event: Dictionary = {"started_usec":prior,"ended_usec":now,"gap_usec":now-prior,
					"before":previous_trace,"after":current_trace}
				if stall_events.size()<16: stall_events.append(event)
				else:
					var smallest: int = 0
					for index: int in range(1,stall_events.size()):
						if int(stall_events[index].gap_usec)<int(stall_events[smallest].gap_usec): smallest=index
					if now-prior>int(stall_events[smallest].gap_usec): stall_events[smallest]=event
			previous_trace=current_trace
			var observed: int = Time.get_ticks_usec()-trace_start
			trace_calls+=1
			trace_usec+=observed
			trace_max_usec=maxi(trace_max_usec,observed)
		var current_tick: int = f.tick()
		var tick_advance: int = current_tick-prior_tick
		semantic_tick_advances.append(tick_advance)
		if tick_advance>0:
			if tick_advance==1:
				samples.observed_semantic_interval_usec.append(now-last_tick_observed_at)
			else: batched_tick_observations+=1
			last_tick_observed_at=now
		var snapshot: CyberSimulationSnapshot = f.host.latest_snapshot
		if snapshot.tick_index>snapshot_tick:
			skipped_snapshot_ticks+=maxi(0,snapshot.tick_index-snapshot_tick-1)
			samples.native_tick_ms.append(snapshot.simulation_time_ms)
			samples.worker_step_ms.append(snapshot.worker_step_time_ms)
			samples.snapshot_copy_ms.append(snapshot.snapshot_copy_time_ms)
			samples.snapshot_publication_ms.append(snapshot.snapshot_publication_time_ms)
			snapshot_tick=snapshot.tick_index
		var counts: Dictionary = _counts()
		var key: String = "%d/%d"%[counts.owned,counts.awake]
		if not cohorts.has(key): cohorts[key]={"wall_usec":0,"semantic_ticks":0,"callbacks":0}
		cohorts[key].wall_usec+=now-prior
		cohorts[key].semantic_ticks+=tick_advance
		cohorts[key].callbacks+=1
		prior=now
		prior_tick=current_tick
	var elapsed: int = maxi(1,Time.get_ticks_usec()-start)
	var after: Dictionary = _boundary()
	var row: Dictionary = _summarize(before,after,elapsed)
	row["started_usec"]=start
	row["ended_usec"]=start+elapsed
	row["cohorts"]=cohorts
	row["held_reason"]=f.runtime().held_reason
	row["native_counts_before"]=before.native_counts
	row["native_counts_after"]=after.native_counts
	row["cost_distributions"]={}
	for key: String in samples: row.cost_distributions[key]=_distribution(samples[key])
	row["raw_cost_samples"]=samples
	row["semantic_tick_advances"]=semantic_tick_advances
	stall_events.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.started_usec)<int(b.started_usec))
	row["stall_trace"]={"enabled":trace_stalls,"threshold_usec":100000,"capacity":16,
		"observed":stalls_observed,"discarded":maxi(0,stalls_observed-stall_events.size()),"events":stall_events,
		"observer_calls":trace_calls,"observer_usec":trace_usec,"observer_max_usec":trace_max_usec,
		"scope":"Optional callback joins from copied Main publications and timing dictionaries; no worker lock or live World/physics query. Largest16 gaps over100ms retained; every gap remains in callback raw samples. Worker control spans cover acknowledged commands, not every ordinary native tick. Latest snapshot timings may omit batched ticks. Stage spans overlap and are not additive; all durations include OS scheduling. Trace overhead is measured separately and may affect the next callback."}
	row["sampling"]={"skipped_snapshot_ticks":skipped_snapshot_ticks,"batched_tick_observations":batched_tick_observations,
		"scope":"Latest copied native snapshots only; status republications are deduplicated by native tick. Observer intervals include scheduling/render waits and are not native compute time. All callback stalls are retained."}
	result[label]=row
	var valid: bool = f.expect(row.semantic_ticks>0 and row.physical_intervals>0 \
		and absi(int(row.semantic_ticks)-int(row.physical_intervals))<=1 \
		and row.actual_main_segments>0 and f.runtime().held_reason.is_empty() \
		and before.generation==after.generation and not f.host.simulation_worker.has_failed(),
		"measured real native and physical clocks progress on the same World")
	valid=f.expect(int(after.runtime.native_pose_acknowledgements)==int(after.runtime.native_pose_echo_checks),
		"measured native motion acknowledgements retain exact echoes") and valid
	valid=f.expect(before.execution==after.execution,"worker settings and execution policy remain unchanged through the window") and valid
	for key: String in cohorts:
		valid=f.expect(int(key.get_slice("/",0))==requested,"actual owned population remains constant") and valid
	if not await f.pause(): return false
	return valid

func _exercise() -> bool:
	if not await _install(): return false
	result["recipe_sha256"]=JSON.stringify(Array(Setup.rectangles(f.bench.applied).runs)).sha256_text()
	result["canvas"]=[512,512]
	result["camera_origin"]=[f.host.camera_origin.x,f.host.camera_origin.y]
	result["view_size"]=[f.host.current_view_size.x,f.host.current_view_size.y]
	result["capacity"]=f.runtime().bridge.body_capacity
	if not f.expect(requested<=int(result.capacity),"requested body population within existing bridge capacity"): return false
	f.bench.set_object_shard_diagnostics_enabled(false)
	var before: Dictionary = _boundary()
	var start: int = Time.get_ticks_usec()
	var supports: Array = []
	for i: int in range(requested):
		supports.append(Vector2i(36+i*40,421))
	if requested>0:
		var cut: Dictionary = await TerrainCut.erase(f,supports)
		if cut.is_empty(): return false
		result["connector_cut"]=cut
		if not f.play(): return false
		if not await f.until(func(): return f.body_count()==requested,"requested actual physical population installed"): return false
		if not await f.pause(): return false
	var admitted: Dictionary = _boundary()
	result["admission"]=_summarize(before,admitted,Time.get_ticks_usec()-start)
	result["admission_wood"]=f.material_count(Setup.WOOD)
	if not f.expect(admitted.actual.owned==requested and int(result.admission_wood)==_initial_wood_count()-requested,
		"exact body count and authored connector material debits before sampling: "+str({"wood":result.admission_wood,"expected":_initial_wood_count()-requested,"actual":admitted.actual})): return false
	# Do not charge deep independent fixture diagnostics to the measured window.
	if process_frame.is_connected(f._observe_callback): process_frame.disconnect(f._observe_callback)
	if RenderingServer.frame_post_draw.is_connected(f._observe_draw): RenderingServer.frame_post_draw.disconnect(f._observe_draw)
	if not await _window("cold_post_admission"): return false
	result["cold_all_awake_observed"]=requested==0 or result.cold_post_admission.cohorts.has("%d/%d"%[requested,requested])
	if not f.expect(result.cold_all_awake_observed,"cold window actually contains the all-awake requested cohort"): return false
	var warm_start: int = f.tick()
	if not f.play(): return false
	var deadline: int = Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
	if matrix_deadline_msec>0: deadline=mini(deadline,matrix_deadline_msec)
	while Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty() \
		and not f.host.simulation_worker.has_failed() and f.tick()<warm_start+480:
		if f.tick()>=warm_start+120 and _actual_counts()=={"owned":requested,"awake":0}: break
		await process_frame
	if not await f.pause(): return false
	result["warmup_ticks"]=f.tick()-warm_start
	result["settled_established"]=f.tick()>=warm_start+120 and _actual_counts()=={"owned":requested,"awake":0}
	result["settled_opportunity"]={"established":result.settled_established,"warmup_ticks":result.warmup_ticks,
		"actual_backend_counts":_actual_counts(),"maximum_ticks":480,"maximum_boundary_drain_ticks":1}
	if not f.expect(result.warmup_ticks<=481 and (result.settled_established or result.warmup_ticks>=480),
		"bounded sleep opportunity completes before settled or persistent-contact sampling"): return false
	if medium=="dry" and not f.expect(result.settled_established,
		"settled opportunity established by real backend sleep and >=120 warmup ticks"): return false
	if result.settled_established:
		if not await _window("settled"): return false
		if not f.expect(result.settled.cohorts.size()==1 and result.settled.cohorts.has("%d/0"%requested) \
			and _actual_counts()=={"owned":requested,"awake":0},"whole settled window retains natural sleeping population"): return false
	else:
		# A liquid/granular contact can remain legitimately awake. Preserve the
		# failed sleep opportunity and label the measured actual cohort; never
		# relabel it as settled or force an artificial sleep for a better rate.
		if not await _window("persistent_contact"): return false
	if not await _mutate_population(): return false
	if not await _window("post_mutation"): return false
	f.validate_physics()
	result["final_inventory"]=await f.validate_quantity_ledger()
	return f.failures.is_empty()

func _backend_resources() -> Dictionary:
	var actual: Dictionary = ClassDB.class_call_static(Bridge.RAPIER,&"get_stats")
	var result: Dictionary = {}
	for key: String in BACKEND_COUNTERS:
		f.expect(typeof(actual.get(key))==TYPE_INT and int(actual[key])>=0,
			"actual selected Rapier resource census exposes "+key)
		result[key]=actual.get(key,-1)
	return result

func _run_case() -> Dictionary:
	f=Fixture.new(self)
	f.matrix_deadline_msec=matrix_deadline_msec
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	f.expect(root.world_2d.space.is_valid(),"ordinary viewport World exists before the application resource baseline")
	var backend_before: Dictionary = _backend_resources()
	result={"schema":"objectshard-m4-dynamics-population-v1","requested_bodies":requested,
		"medium":medium,"structural_material":structural_material,"trace_stalls":trace_stalls,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"requested_window_seconds":seconds,
		"display":DisplayServer.get_name(),"platform":OS.get_name(),"engine":Engine.get_version_info(),
		"scope":"post-admission cold and solver-settled populations; native published awake cohorts, actual backend readback at window boundaries; optional diagnostics OFF"}
	var passed: bool = false
	if f.expect(requested in [0,1,3,6,12] and medium in ["dry","water","sand","lava"],"explicit bounded cohort and material environment") and await f.open("tower"):
		passed=await _exercise()
	var retiring: Variant = f.runtime()
	await f.close()
	var backend_after: Dictionary = _backend_resources()
	if retiring!=null:
		result["retirement"]={"phase":retiring.phase,"body_count":retiring.bridge.bodies.size(),
			"terrain_count":retiring.bridge.terrain.size(),"space_valid":retiring.bridge.space.is_valid(),
			"backend_before":backend_before,"backend_after":backend_after}
		passed=f.expect(retiring.phase=="Closed" and retiring.bridge.bodies.is_empty() \
			and retiring.bridge.terrain.is_empty() and not retiring.bridge.space.is_valid() and backend_before==backend_after,
			"ordinary teardown restores the exact actual backend resource census and physical ownership") and passed
	if matrix_deadline_msec>0:
		passed=f.expect(Time.get_ticks_msec()<matrix_deadline_msec,"complete matrix retains its shared fixture deadline through teardown") and passed
	result["checks"]=f.checks
	result["failures"]=f.failures
	result["inventory_witnesses"]=f.inventory_witnesses
	result["passed"]=passed and f.failures.is_empty()
	return result

func _run() -> void:
	var row: Dictionary = await _run_case()
	print(JSON.stringify(row))
	quit(0 if row.passed else 1)

func _run_matrix() -> void:
	var started: int = Time.get_ticks_msec()
	var allowance: int = Fixture.Watchdogs.milliseconds("complex_fixture_seconds")
	matrix_deadline_msec=started+allowance
	seconds=4.0
	var original_artifacts: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	var aggregate: Dictionary = {"schema":"objectshard-m4-dynamics-population-matrix-v1", "cases":[],
		"checks":0,"failures":[],"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"display":DisplayServer.get_name(),"deadline_msec":allowance,"watchdog_policy":Fixture.Watchdogs.identity(),
		"scope":"One engine process in fixed dry/water/sand/lava then 0/1/3/6/12 order. Each case creates and retires a fresh ordinary Main, worker, native World and Rapier ownership session. Engine imports, global caches and hardware remain shared; cold means post-admission, not process cold start."}
	for selected_medium: String in ["dry","water","sand","lava"]:
		for count: int in [0,1,3,6,12]:
			var name: String = "population-%s-%d"%[selected_medium,count]
			if Time.get_ticks_msec()>=matrix_deadline_msec:
				aggregate.failures.append("complete population matrix deadline expired before "+name)
				break
			medium=selected_medium
			requested=count
			structural_material=43 if medium=="lava" else Setup.WOOD
			if not original_artifacts.is_empty():
				var directory: String = original_artifacts.path_join(name)
				if DirAccess.make_dir_recursive_absolute(directory)!=OK:
					aggregate.failures.append("cannot create unique population inventory "+name)
					break
				OS.set_environment("CYBERSAND_TEST_ARTIFACT_DIR",directory)
			var case_started: int = Time.get_ticks_msec()
			var row: Dictionary = await _run_case()
			var entry: Dictionary = {"name":name,"receipt":row,"wall_msec":Time.get_ticks_msec()-case_started}
			aggregate.cases.append(entry)
			aggregate.checks+=int(row.checks)
			for failure: String in row.failures: aggregate.failures.append(name+": "+failure)
			if not row.passed and row.failures.is_empty(): aggregate.failures.append(name+": incomplete semantic case")
			print("OBJECTSHARD_POPULATION_CASE "+JSON.stringify(entry))
		if Time.get_ticks_msec()>=matrix_deadline_msec: break
	OS.set_environment("CYBERSAND_TEST_ARTIFACT_DIR",original_artifacts)
	if aggregate.cases.size()!=20: aggregate.failures.append("population matrix incomplete: %d/20 cases"%aggregate.cases.size())
	aggregate["elapsed_msec"]=Time.get_ticks_msec()-started
	print(JSON.stringify(aggregate))
	quit(0 if aggregate.failures.is_empty() and aggregate.cases.size()==20 else 1)
