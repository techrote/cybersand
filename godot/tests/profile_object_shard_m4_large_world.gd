extends "res://tests/profile_object_shard_m4_dynamics_population.gd"

# A separate bounded actual-engine specimen; the fixed twenty-case population
# contract stays unchanged. Ordinary support cuts create the mixed population.
const LARGE_EXTENT := Vector2i(1024,1024)

func _initialize() -> void:
	requested=12
	medium=_selected_medium()
	seconds=4.0
	for arg: String in OS.get_cmdline_user_args():
		if arg=="--trace-stalls": trace_stalls=true
	matrix_deadline_msec=Time.get_ticks_msec()+Fixture.Watchdogs.milliseconds("complex_fixture_seconds")
	_run.call_deferred()

func _selected_medium() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--medium="): return arg.trim_prefix("--medium=")
	return "water"

func _receipt_schema() -> String:
	return "objectshard-m4-large-world-population-v1"

func _plank(index: int) -> Vector2i:
	return Vector2i(24+index*80,932 if index<6 else 416)

func _install() -> bool:
	if not f.expect(medium in ["water","sand"],"explicit large-canvas native environment"): return false
	var generation: int=int(f.frame().world_generation)
	var authored: Dictionary=Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),LARGE_EXTENT)
	authored.edits=[[0,976,1024,48,1],[0,0,3,1024,1],[1021,0,3,1024,1],
		[3,944,1018,32,Setup.WATER if medium=="water" else Setup.SAND]]
	for index: int in range(12):
		var at: Vector2i=_plank(index)
		authored.edits.append([at.x,at.y,20,4,Setup.WOOD])
		authored.edits.append([at.x+20,at.y+1,1,1,Setup.WOOD])
		authored.edits.append([at.x+21,at.y+1,3,975-at.y,1])
	if not f.expect(f.bench.apply(authored),"ordinary 1024-square Workbench recipe admitted"): return false
	if not await f.until(f.installed,"large native World installed"): return false
	f.expected_extent=LARGE_EXTENT
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>generation and f.runtime().owns_terrain(),
		"large World attaches to the actual ordinary native and Rapier owners"): return false
	if not await f.pause(): return false
	return f.expect(f.whole_canvas_coherent() and f.host.current_view_size==LARGE_EXTENT \
		and f.body_count()==0 and f.material_count(Setup.WOOD)==972,
		"complete actual 1024-square canvas and all twelve grounded Wood planks agree")

func _release(first: int, last: int) -> bool:
	var supports: Array=[]
	for index: int in range(first,last): supports.append(_plank(index)+Vector2i(20,1))
	var cut: Dictionary=await TerrainCut.erase(f,supports)
	if cut.is_empty(): return false
	result.connector_cuts.append(cut)
	if not f.play(): return false
	if not await f.until(func(): return f.body_count()==last,"ordinary support cuts create the requested actual population"): return false
	if not await f.pause(): return false
	return f.expect(f.material_count(Setup.WOOD)==972-last and _actual_counts().owned==last,
		"large-World release debits only the exact native connector cells")

func _settle(label: String) -> bool:
	var started: int=f.tick()
	if not f.play(): return false
	var deadline: int=f.operation_deadline_msec()
	while Time.get_ticks_msec()<deadline and f.runtime().held_reason.is_empty() \
		and not f.host.simulation_worker.has_failed() and f.tick()<started+480:
		if f.tick()>=started+120 and _actual_counts()=={"owned":requested,"awake":0}: break
		await process_frame
	if not await f.pause(): return false
	var ticks: int=f.tick()-started
	var actual: Dictionary=_actual_counts()
	result[label]={"warmup_ticks":ticks,"actual":actual,"maximum_ticks":480,"maximum_boundary_drain_ticks":1}
	return f.expect(ticks>=120 and ticks<=481 and actual=={"owned":requested,"awake":0},
		"large-World population naturally sleeps within the declared opportunity")

func _settled_window(label: String) -> bool:
	if not await _window(label): return false
	return f.expect(result[label].cohorts.size()==1 and result[label].cohorts.has("%d/0"%requested) \
		and _actual_counts()=={"owned":requested,"awake":0},
		"complete large-World settled window retains natural sleeping population")

func _physical_poses() -> Dictionary:
	# Explicit boundary observations stay outside all timed windows.
	var poses: Dictionary={}
	for id: int in f.runtime().bridge.bodies:
		var body: Dictionary=f.runtime().bridge.bodies[id]
		var actual: Transform2D=PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		poses[id]={"rid":body.rid.get_id(),"geometry_revision":body.geometry_revision,
			"x":actual.origin.x,"y":actual.origin.y,"rotation":actual.get_rotation(),
			"sleeping":bool(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING))}
	return poses

func _mixed_motion(before: Dictionary, after: Dictionary, old_sleepers: Dictionary) -> bool:
	var falling: int=0
	var retained: int=0
	for id: int in before:
		if not f.expect(after.has(id) and before[id].rid==after[id].rid \
			and before[id].geometry_revision==after[id].geometry_revision,
			"large-World mixed motion preserves actual RID and installed geometry"): return false
		if old_sleepers.has(id):
			retained+=1
			if not f.expect(before[id].sleeping and after[id].sleeping \
				and old_sleepers[id].rid==after[id].rid,
				"prior natural sleeper remains physically owned beside released fragments"): return false
		else:
			falling+=1
			if not f.expect(float(after[id].y)-float(before[id].y)>4.0,
				"newly detached high fragment actually falls in the shared physical World"): return false
	result["mixed_physical_response"]={"before":before,"after":after,"prior_sleepers":old_sleepers,
		"falling_fragments":falling,"retained_sleepers":retained}
	return f.expect(falling==6 and retained==6,"mixed physical witness includes all twelve actual owners")

func _exercise() -> bool:
	if not await _install(): return false
	result["recipe_sha256"]=JSON.stringify(Array(Setup.rectangles(f.bench.applied).runs)).sha256_text()
	result["canvas"]=[1024,1024]
	result["camera_origin"]=[f.host.camera_origin.x,f.host.camera_origin.y]
	result["view_size"]=[f.host.current_view_size.x,f.host.current_view_size.y]
	result["capacity"]=f.runtime().bridge.body_capacity
	result["connector_cuts"]=[]
	f.bench.set_object_shard_diagnostics_enabled(false)
	if process_frame.is_connected(f._observe_callback): process_frame.disconnect(f._observe_callback)
	if RenderingServer.frame_post_draw.is_connected(f._observe_draw): RenderingServer.frame_post_draw.disconnect(f._observe_draw)
	requested=0
	if not await _window("enabled_zero"): return false
	requested=6
	if not await _release(0,6): return false
	if not await _window("six_active"): return false
	if not f.expect(result.six_active.cohorts.has("6/6"),"six-body active window actually observes all six awake"): return false
	if not await _settle("six_sleep_opportunity"): return false
	if not await _settled_window("six_settled"): return false
	result["six_inventory"]=await f.validate_quantity_ledger()
	var old_sleepers: Dictionary=_physical_poses()
	requested=12
	if not await _release(6,12): return false
	result["mixed_actual_before"]=_actual_counts()
	var mixed_before: Dictionary=_physical_poses()
	if not f.expect(result.mixed_actual_before=={"owned":12,"awake":6},
		"six newly released actual bodies coexist with six natural sleepers"): return false
	if not await _window("twelve_mixed_release"): return false
	if not f.expect(result.twelve_mixed_release.cohorts.has("12/6"),
		"measured native publications include the mixed awake and sleeping population"): return false
	if not _mixed_motion(mixed_before,_physical_poses(),old_sleepers): return false
	if not await _settle("twelve_sleep_opportunity"): return false
	if not await _settled_window("twelve_settled"): return false
	if not await _mutate_population(): return false
	if not await _window("twelve_post_mutation"): return false
	f.validate_physics()
	result["final_inventory"]=await f.validate_quantity_ledger()
	return f.failures.is_empty()

func _run() -> void:
	var row: Dictionary=await _run_case()
	row["schema"]=_receipt_schema()
	row["scope"]="Actual ordinary 1024-square native World, shared Main Rapier, zero/six-active/six-sleeping/twelve-mixed/twelve-sleeping/post-mutation windows, exact full resident inventory and backend retirement. Separate authored specimen; no matched 512-vs1024 causal claim or graphical/FPS claim."
	print(JSON.stringify(row))
	quit(0 if row.passed else 1)
