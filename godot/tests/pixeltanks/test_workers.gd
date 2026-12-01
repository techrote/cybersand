extends SceneTree
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_WORKERS_FAIL: "+label)

func distribution(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {}
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in values: total += value
	return {"samples":values.size(),"mean_ms":total/values.size(),"p50_ms":sorted[int((sorted.size()-1)*0.50)],
		"p95_ms":sorted[int((sorted.size()-1)*0.95)],"p99_ms":sorted[int((sorted.size()-1)*0.99)],
		"maximum_ms":sorted[-1],"total_ms":total}

func advance(runtime: Node, count: int, input: Dictionary) -> void:
	var before: int = runtime.tick
	for step: int in range(count):
		runtime.step(input,true)
		if runtime.failed: break
	semantic_ticks += runtime.tick-before
	expect(runtime.tick-before==count and not runtime.failed,"requested shared native/Rapier ticks complete")
	expect(runtime.tick==int(runtime.world.get_tick_index()),"worker budget preserves the shared semantic clock")

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for workers: int in [1,4]:
		var runtime: Node = Runtime.new()
		root.add_child(runtime)
		var ok: bool = runtime.configure({"extent":Vector2i(8192,1024),"environment":"traverse",
			"vehicle":"scout","architecture":"sampled","workers":workers})
		expect(ok,"principal Traverse admits requested native worker budget")
		if not ok:
			runtime.free()
			continue
		expect(int(runtime.world.get_worker_threads())==workers,"actual native worker budget matches the requested value")
		var initial_hash: String = runtime.world.get_physical_state_hash()
		advance(runtime,180,{})
		var start_position: Vector2 = runtime.observation().position
		var step_ms: Array[float] = []
		var native_ms: Array[float] = []
		var wall_start: int = Time.get_ticks_usec()
		var start_tick: int = runtime.tick
		for tick: int in range(480):
			var state: Dictionary = runtime.step({"drive":0.7,"brace":true},true)
			if runtime.failed: break
			step_ms.append(float(state.step_ms))
			native_ms.append(float(state.native_ms))
		var wall_seconds: float = (Time.get_ticks_usec()-wall_start)/1000000.0
		semantic_ticks += runtime.tick-start_tick
		expect(step_ms.size()==480 and not runtime.failed,"matched worker comparison finishes all480 drive steps")
		var observation: Dictionary = runtime.observation()
		expect(observation.position.is_finite() and observation.position.x>start_position.x+50.0,
			"parallel native execution retains actual physical forward progress")
		var final_hash: String = runtime.world.get_physical_state_hash()
		var row := {"workers":workers,"extent":"8192 wide x1024 high","measured_ticks":step_ms.size(),
			"seconds":wall_seconds,"semantic_steps_per_second":step_ms.size()/maxf(wall_seconds,0.000001),
			"step_time":distribution(step_ms),"native_time":distribution(native_ms),
			"initial_native_hash":initial_hash,"final_native_hash":final_hash,
			"position":observation.position,"distance":observation.position.x-start_position.x,
			"native_active_blocks":int(runtime.world.get_active_blocks_last_tick()),
			"native_scanned_cells":int(runtime.world.get_scanned_last_tick()),
			"native_scheduler_jobs":int(runtime.world.get_scheduler_jobs_last_tick()),
			"native_parallel_phases":int(runtime.world.get_scheduler_parallel_phases_last_tick()),
			"scope":"matched actual runtime, no rendering; fixed1or4 native workers; no owner-hardware speed claim"}
		runtime.set_paused(true)
		var continuation: Dictionary = runtime.capture_state()
		expect(continuation.get("ok",false) and int(continuation.get("workers",-1))==workers,
			"continuation records the actual native worker budget")
		expect(runtime.restore_state(continuation),"worker-aware continuation reopens")
		# The live physical hash also includes transient rigid occupancy.
		# Continuation deliberately rebuilds that occupancy; compare the complete
		# serialized native authority and cargo at the paused boundary instead.
		var reopened: Dictionary = runtime.capture_state()
		var restored_workers: int = int(runtime.world.get_worker_threads())
		var native_equal: bool = bool(reopened.get("ok",false)) and reopened.native==continuation.native
		var cargo_equal: bool = bool(reopened.get("ok",false)) and reopened.cargo==continuation.cargo
		expect(restored_workers==workers,"reopen preserves the actual native worker budget")
		expect(native_equal and cargo_equal,"reopen preserves complete serialized native state and cargo tuples")
		row["continuation"] = {"workers":restored_workers,"native_bytes_equal":native_equal,
			"cargo_equal":cargo_equal,"native_bytes":PackedByteArray(continuation.native).size(),
			"scope":"exact CYPS and cargo; transient rigid occupancy is intentionally reconstructed"}
		expect(runtime.observation().position.distance_to(observation.position)<0.01,
			"worker-aware reopen preserves mechanical pose")
		advance(runtime,30,{"drive":0.7})
		rows.append(row)
		print("PIXELTANKS_WORKERS_PROGRESS "+JSON.stringify(row))
		runtime.close()
		runtime.free()
		await process_frame
	if rows.size()==2:
		expect(rows[0].initial_native_hash==rows[1].initial_native_hash,"worker comparisons start from identical native physical state")
		expect(rows[0].final_native_hash==rows[1].final_native_hash,"matched worker budgets retain identical final native physical state")
		expect(Vector2(rows[0].position).distance_to(Vector2(rows[1].position))<0.01,
			"matched worker budgets retain equivalent actual chassis pose")
	print("PIXELTANKS_WORKERS_RESULT "+JSON.stringify({"schema":1,"checks":checks,"failures":failures,"rows":rows,
		"semantic_ticks":semantic_ticks,"wall_seconds":(Time.get_ticks_usec()-started)/1000000.0,
		"owner_physically_qualified":false,"default_workers":1,"scope":"bounded source-bound worker comparison and continuation; no performance acceptance threshold"}))
	quit(0 if failures.is_empty() else 1)
