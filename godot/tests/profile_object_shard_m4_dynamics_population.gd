extends SceneTree

# Matched population profile. Same authored start, same view, same light
# observer. Only the number of exact one-cell support cuts changes.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const TerrainCut = preload("res://tests/support/object_shard_m4_dynamics_cut.gd")
var f: RefCounted
var requested: int = 0
var seconds: float = 4.0
var result: Dictionary = {}

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bodies="): requested=int(arg.trim_prefix("--bodies="))
		elif arg.begins_with("--seconds="): seconds=clampf(float(arg.trim_prefix("--seconds=")),3.0,10.0)
	_run.call_deferred()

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
		"runtime":diag,"worker":f.host.simulation_worker.object_shard_owner_profile()}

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
		"native_counter_deltas":_deltas(after.native,before.native),
		"worker_counter_deltas":_deltas(after.worker,before.worker),
		"runtime_counter_deltas":_deltas(after.runtime,before.runtime),
		"main_stage_deltas":_stage_deltas(after.runtime.get("main_costs",{}),before.runtime.get("main_costs",{})),
		"control_timing_deltas":_control_deltas(after.runtime.get("control_timing",{}),before.runtime.get("control_timing",{})),
		"geometry_events":_geometry_events(after,before),
		"scope":"world_ns is native World work; occupancy_ns includes relocation, not an isolated mask cost. Main stage and control spans overlap worker and pump time; do not sum them as wall time."}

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
	# Same twelve assemblies even in the zero-body control. Empty actor roster
	# avoids an unrelated rigid actor changing the contact workload.
	for i: int in range(12):
		var x: int = 16+i*40
		authored.edits.append([x,420,20,4,Setup.WOOD])
		authored.edits.append([x+20,421,1,1,Setup.WOOD])
		authored.edits.append([x+21,421,3,43,1])
	if not f.expect(f.bench.apply(authored),"matched twelve grounded planks admitted"): return false
	if not await f.until(f.installed,"matched native World installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>generation and f.runtime().owns_terrain(),
		"new matched native World attached"): return false
	if not await f.pause(): return false
	return f.expect(f.body_count()==0 and f.material_count(Setup.WOOD)==972,
		"same intact authored material population before all cohort cuts")

func _window(label: String) -> bool:
	var before: Dictionary = _boundary()
	var start: int = Time.get_ticks_usec()
	var prior: int = start
	var prior_tick: int = f.tick()
	var cohorts: Dictionary = {}
	if not f.play(): return false
	while Time.get_ticks_usec()-start<int(seconds*1000000.0) and f.runtime().held_reason.is_empty() \
		and not f.host.simulation_worker.has_failed():
		await process_frame
		var now: int = Time.get_ticks_usec()
		var counts: Dictionary = _counts()
		var key: String = "%d/%d"%[counts.owned,counts.awake]
		if not cohorts.has(key): cohorts[key]={"wall_usec":0,"semantic_ticks":0,"callbacks":0}
		cohorts[key].wall_usec+=now-prior
		cohorts[key].semantic_ticks+=f.tick()-prior_tick
		cohorts[key].callbacks+=1
		prior=now
		prior_tick=f.tick()
	var elapsed: int = maxi(1,Time.get_ticks_usec()-start)
	var after: Dictionary = _boundary()
	var row: Dictionary = _summarize(before,after,elapsed)
	row["cohorts"]=cohorts
	row["held_reason"]=f.runtime().held_reason
	row["native_counts_before"]=before.native_counts
	row["native_counts_after"]=after.native_counts
	result[label]=row
	var valid: bool = f.expect(row.semantic_ticks>0 and row.physical_intervals>0 \
		and absi(int(row.semantic_ticks)-int(row.physical_intervals))<=1 \
		and row.actual_main_segments>0 and f.runtime().held_reason.is_empty() \
		and before.generation==after.generation and not f.host.simulation_worker.has_failed(),
		"measured real native and physical clocks progress on the same World")
	valid=f.expect(int(after.runtime.native_pose_acknowledgements)==int(after.runtime.native_pose_echo_checks),
		"measured native motion acknowledgements retain exact echoes") and valid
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
	if not f.expect(admitted.actual.owned==requested and int(result.admission_wood)==972-requested,
		"exact body count and authored connector material debits before sampling: "+str({"wood":result.admission_wood,"expected":972-requested,"actual":admitted.actual})): return false
	# Do not charge deep independent fixture diagnostics to the measured window.
	if process_frame.is_connected(f._observe_callback): process_frame.disconnect(f._observe_callback)
	if RenderingServer.frame_post_draw.is_connected(f._observe_draw): RenderingServer.frame_post_draw.disconnect(f._observe_draw)
	if not await _window("cold_post_admission"): return false
	result["cold_all_awake_observed"]=requested==0 or result.cold_post_admission.cohorts.has("%d/%d"%[requested,requested])
	if not f.expect(result.cold_all_awake_observed,"cold window actually contains the all-awake requested cohort"): return false
	var warm_start: int = f.tick()
	if not f.play(): return false
	var deadline: int = Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty() \
		and not f.host.simulation_worker.has_failed() and f.tick()<warm_start+480:
		if f.tick()>=warm_start+120 and _actual_counts()=={"owned":requested,"awake":0}: break
		await process_frame
	if not await f.pause(): return false
	result["warmup_ticks"]=f.tick()-warm_start
	result["settled_established"]=f.tick()>=warm_start+120 and _actual_counts()=={"owned":requested,"awake":0}
	if not f.expect(result.settled_established,"settled opportunity established by real backend sleep and >=120 warmup ticks"): return false
	if not await _window("settled"): return false
	if not f.expect(result.settled.cohorts.size()==1 and result.settled.cohorts.has("%d/0"%requested) \
		and _actual_counts()=={"owned":requested,"awake":0},"whole settled window retains natural sleeping population"): return false
	f.validate_physics()
	result["final_inventory"]=await f.validate_quantity_ledger()
	return f.failures.is_empty()

func _run() -> void:
	f=Fixture.new(self)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	result={"schema":"objectshard-m4-dynamics-population-v1","requested_bodies":requested,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"requested_window_seconds":seconds,
		"display":DisplayServer.get_name(),"platform":OS.get_name(),"engine":Engine.get_version_info(),
		"scope":"post-admission cold and solver-settled populations; native published awake cohorts, actual backend readback at window boundaries; optional diagnostics OFF"}
	var passed: bool = false
	if f.expect(requested in [0,1,3,6,12],"explicit bounded cohort") and await f.open("tower"):
		passed=await _exercise()
	result["checks"]=f.checks
	result["failures"]=f.failures
	result["inventory_witnesses"]=f.inventory_witnesses
	await f.close()
	print(JSON.stringify(result))
	quit(0 if passed and f.failures.is_empty() else 1)
