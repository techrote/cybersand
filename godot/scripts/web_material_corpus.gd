extends RefCounted

# Private, opt-in native specimen. It neither changes the ordinary Workbench
# extent nor borrows the live scene's World, worker pool or presentation clock.
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const Memory = preload("res://scripts/web_memory_probe.gd")
const Probe = preload("res://scripts/web_native_probe.gd")
const Cell = preload("res://scripts/cell_world.gd")
const SPECIES = [167,173,180,192]
const STAGE_LIMIT_MS: int = 150000

static func _quantiles(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {}
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	var out: Dictionary = {"samples":ordered.size(),"max":ordered[-1]}
	for p: int in [50,95,99]:
		out[str("p",p)] = ordered[clampi(ceili(float(p)*ordered.size()/100.0)-1,0,ordered.size()-1)]
	return out

static func _paint_sample(tree: SceneTree, cancelled: Callable) -> Dictionary:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var result: Dictionary = {"ok":false,"paint":[],"progression":[]}
	if world == null or bridge == null or not world.diagnostic_reset({"workers":1,"telemetry":false}):
		result.error = "Private material adapter unavailable"
		return result
	var rectangles := PackedInt32Array([0,0,256,1,1,0,255,256,1,1,0,0,1,256,1,255,0,1,256,1,1,224,254,16,56])
	if not bridge.build_world(world,rectangles,false):
		result.error = str(bridge.get_last_error())
		return result
	world.set_simulation_window(Vector2i.ZERO,Vector2i(256,256),0,0)
	var points: Array[Vector2i] = []
	for id: int in range(132,198):
		var index: int = id-132
		@warning_ignore("integer_division")
		var point := Vector2i(16+(index%10)*22,16+(index/10)*27)
		points.append(point)
		world.paint_disc(point.x,point.y,0,id)
		var cell: Dictionary = bridge.inspect_cell(world,point)
		result.paint.append({"id":id,"cell":cell})
		if not cell.get("ok",false) or int(cell.get("material",-1))!=id or int(world.stored_material_at(point.x,point.y))!=id:
			result.error = "Native paint/readback refused at identity "+str(id)
			return result
	var before: PackedByteArray = world.get_cells()
	result.initial_material_sha256 = Probe._digest(before)
	result.initial_physical_hash = str(world.get_physical_state_hash())
	var started: int = Time.get_ticks_msec()
	for tick: int in range(32):
		if cancelled.call() or Time.get_ticks_msec()-started>STAGE_LIMIT_MS:
			result.error = "Paint specimen cancelled or bounded time exhausted"
			return result
		if tick%4==0: await tree.process_frame
		if not world.simulation_tick():
			result.error = str(world.get_last_tick_error())
			return result
		if (tick+1)%8==0:
			var cells: PackedByteArray = world.get_cells()
			var counts: Array[int] = []
			for id: int in range(132,198): counts.append(cells.count(id))
			result.progression.append({"tick":tick+1,"counts_132_197":counts,
				"material_sha256":Probe._digest(cells),"physical_hash":str(world.get_physical_state_hash())})
	var saved: PackedByteArray = bridge.export_level(world)
	result.saved_start_sha256 = Probe._digest(saved)
	result.saved_start_equal = not saved.is_empty() and bridge.import_level(world,saved) and bridge.export_level(world)==saved
	result.ok = result.paint.size()==66 and result.progression.size()==4 and result.saved_start_equal
	if not result.ok: result.error = "Expanded material saved-start witness incomplete"
	world = null
	bridge = null
	await tree.process_frame
	return result

# Replicated, enclosed 256-cell habitat tiles, not a claim about one contiguous
# mature forest. Each 512 square contains all four donor habitat families.
static func _definition(width: int,height: int) -> Dictionary:
	var definition: Dictionary = Fixture.definition()
	definition.extent = [width,height]
	definition.interest.region = [0,0,width,height]
	definition.rectangles = []
	var species_index: int = 0
	for y: int in range(0,height,256):
		for x: int in range(0,width,256):
			var species: int = SPECIES[species_index%SPECIES.size()]
			species_index += 1
			definition.rectangles.append_array([x,y,256,1,1,x,y+255,256,1,1,x,y+1,1,254,1,x+255,y+1,1,254,1])
			if species==192:
				definition.rectangles.append_array([x+1,y+197,254,1,1,x+1,y+192,254,5,3,x+128,y+191,1,1,192,x+127,y+191,1,1,139])
			else:
				definition.rectangles.append_array([x+1,y+195,254,45,56,x+128,y+194,1,1,species])
	return definition

# Private qualification only. Reconstruct the finite potential from the same
# raw low byte and credits as megaflora.hpp and test_megaflora_fungal.cpp.
# This sealed fixture has no timber inputs. Compare the exact native ledger
# with the copied low-page flora locations before reading each stored tuple.
static func _census(world: Variant, cells: PackedByteArray, width: int) -> Dictionary:
	var ids := PackedInt32Array(range(Cell.BROAD_OAK,Cell.LIVING_LATTICE+1))
	var counts: PackedInt64Array = world.get_material_counts(ids)
	var water: Dictionary = world.get_wave_flow_status()
	if counts.size()!=ids.size() or not water.get("healthy",false):
		return {"ok":false}
	var credits := PackedInt32Array([Cell.PACKED_EARTH,Cell.RICH_LOAM,Cell.ASH,Cell.NANO_WASTE,Cell.NANO_FEED])
	var soil: PackedInt64Array = world.get_material_counts(credits)
	if soil.size()!=credits.size(): return {"ok":false}
	var potential: int = soil[0]*64 + soil[1]*96 + soil[2]*16 + soil[3]*8 + soil[4]*200
	for i: int in range(ids.size()):
		if counts[i]==0: continue
		var offset: int = cells.find(ids[i])
		var population := 0
		while offset>=0:
			@warning_ignore("integer_division")
			var point := Vector2i(offset%width,offset/width)
			var cell: Dictionary = world.inspect_pressure_cell(point)
			if cell.get("material",-1)!=ids[i] or not cell.has("state_a"):
				return {"ok":false}
			potential += 1 + (int(cell.state_a)&255)
			population += 1
			offset = cells.find(ids[i],offset+1)
		if population!=counts[i]: return {"ok":false}
	return {"ok":true,"population_ids_167_197":counts,"water_quantity":water.water_quantity,
		"finite_potential":potential,"completed_tick":world.get_tick_index()}

static func _checkpoint(world: Variant,width: int) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var cells: PackedByteArray = world.get_cells()
	var census := _census(world,cells,width)
	return {"census":census,"material_sha256":Probe._digest(cells),"bytes":cells.size(),
		"physical_hash":str(world.get_physical_state_hash()),"copy_census_hash_usec":Time.get_ticks_usec()-started}

static func _landscape(tree: SceneTree,width: int,height: int,workers: int,target: int,progress: Callable,cancelled: Callable) -> Dictionary:
	var result: Dictionary = {"extent":[width,height],"target_ticks":target,"ok":false,
		"before":Memory._memory(),"checkpoints":[],"requested_resolved_workers":workers}
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world==null or bridge==null:
		result.error = "Native adapter unavailable"
		return result
	var checked: Dictionary = Contract.validate(_definition(width,height))
	if not checked.get("ok",false):
		result.error = str(checked.get("error","Definition refused"))
		return result
	result.definition_hash = checked.hash
	var options: Dictionary = {"workbench_extent":Vector2i(width,height),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),"geometry":PackedFloat64Array(),"bodies":[]},
		"region":PackedInt32Array([0,0,width,height]),"intent":"controlled","pacing":"fixed_steps",
		"definition_hash":checked.hash,"initial_bodies":PackedFloat32Array(),"simulation_window_enabled":true,
		"cadence_lod_enabled":false,"liquid_surface_adhesion_enabled":true,"workbench_worker_threads":workers}
	var started: int = Time.get_ticks_usec()
	var token: int = Fixture.prepare({"world":world,"bridge":bridge,"checked":checked},options)
	result.prepare_usec = Time.get_ticks_usec()-started
	result.candidate_and_predecessor_live = Memory._memory()
	started = Time.get_ticks_usec()
	if token<=0 or not bridge.commit_liquid_world(world,token):
		result.error = str(bridge.get_last_error())
		return result
	result.commit_usec = Time.get_ticks_usec()-started
	result.after_commit = Memory._memory()
	result.actual_workers = int(world.get_worker_threads())
	var initial: Dictionary = _checkpoint(world,width)
	result.checkpoints.append(initial)
	if not initial.census.get("ok",false) or initial.bytes!=width*height or initial.physical_hash.length()!=16:
		result.error = "Initial native census/copy unavailable"
		return result
	# The finite adapter extent, not an unconditional legacy 1024 bound, owns inspection.
	var edge: Dictionary = world.inspect_pressure_cell(Vector2i(width-1,height-1))
	var outside: Dictionary = world.inspect_pressure_cell(Vector2i(width,height-1))
	if int(edge.get("material",-1))!=Cell.WALL or outside.has("material"):
		result.error = "Prepared extent inspection boundary mismatch"
		return result
	result.extent_inspection = {"inside":edge,"outside_refused":true}
	var max_workers: int = 0
	var native_times: Array[float] = []
	var callback_times: Array[float] = []
	var active_last: Array[int] = []
	var visited_last: Array[int] = []
	var started_ms: int = Time.get_ticks_msec()
	var last_callback: int = Time.get_ticks_usec()
	var completed: int = 0
	var bounded: bool = true
	for tick: int in range(target+64):
		if cancelled.call() or Time.get_ticks_msec()-started_ms>STAGE_LIMIT_MS:
			bounded = false
			result.error = "Landscape cancelled or measured stage time exhausted"
			break
		if tick%4==0:
			await tree.process_frame
			var now: int = Time.get_ticks_usec()
			callback_times.append(float(now-last_callback)/1000.0)
			last_callback = now
		if tick==target:
			# Remove a small attached crown/seed-area strip. Do not introduce energy.
			var oak := PackedInt32Array([Cell.BROAD_OAK])
			var before: PackedInt64Array = world.get_material_counts(oak)
			world.paint_disc(128,194,2,Cell.EMPTY)
			var after: PackedInt64Array = world.get_material_counts(oak)
			if before.size()!=1 or after.size()!=1 or after[0]>=before[0]:
				bounded = false
				result.error = "No oak cells removed by damage"
				break
			result.removed_oak_cells = before[0]-after[0]
			result.damage_tick = int(world.get_tick_index())
		if not world.simulation_tick():
			bounded = false
			result.error = str(world.get_last_tick_error())
			break
		completed += 1
		native_times.append(float(world.get_simulation_time_ms()))
		var stat: Dictionary = bridge.inspect_statistics(world)
		if not stat.get("ok",false):
			bounded = false
			result.error = "Native completed tick statistics unavailable"
			break
		var values: Dictionary = stat.values
		max_workers = maxi(max_workers,int(values.get("worker_threads_observed",0)))
		active_last.append(int(values.get("active_blocks_after",0)))
		visited_last.append(int(values.get("visited_cells",0)))
		if completed%64==0 or completed==target:
			var row: Dictionary = _checkpoint(world,width)
			result.checkpoints.append(row)
			progress.call({"extent":[width,height],"completed":completed,"target":target+64,
				"latest":row,"memory":Memory._memory()})
			if not row.census.get("ok",false) or row.bytes!=width*height or row.physical_hash.length()!=16 or int(row.census.finite_potential)>int(initial.census.finite_potential) or int(row.census.water_quantity)!=int(initial.census.water_quantity):
				bounded = false
				result.error = "Native census, finite nutrient or closed Water invariant failed"
				break
	result.completed_ticks = completed
	result.elapsed_ms = Time.get_ticks_msec()-started_ms
	result.native_tick_ms = _quantiles(native_times)
	result.callback_batch_ms = _quantiles(callback_times)
	result.native_tick_samples = native_times
	result.active_blocks_samples = active_last
	result.visited_cells_samples = visited_last
	result.maximum_workers_observed = max_workers
	var packet: Dictionary = world.take_render_snapshot(true,true)
	var pixels: PackedByteArray = packet.get("cells",PackedByteArray())
	result.native_render_bytes = pixels.size()
	result.after_native_render_copy = Memory._memory()
	var growth: Dictionary = result.checkpoints[-1]
	if completed>=target:
		for item: Dictionary in result.checkpoints:
			if int(item.census.get("completed_tick",-1))==target:
				growth = item
				break
	var grew: bool = growth.census.get("ok",false)
	if grew:
		for id: int in SPECIES:
			grew = grew and int(growth.census.population_ids_167_197[id-167])>int(initial.census.population_ids_167_197[id-167])
	result.all_four_families_grew = grew
	result.ok = bounded and completed==target+64 and grew and pixels.size()==width*height*4 \
		and packet.get("full_refresh",false) and packet.get("channels",0)==4 and not packet.get("failed",false)
	if not result.ok and not result.has("error"): result.error = "Growth or native render packet witness incomplete"
	pixels = PackedByteArray()
	packet = {}
	world = null
	bridge = null
	await tree.process_frame
	result.after_retirement = Memory._memory()
	return result

static func run(tree: SceneTree,progress: Callable,cancelled: Callable) -> Dictionary:
	var report: Dictionary = {"schema":"cybersand-web-material-corpus-v1","terminal":false,"ok":false,
		"scope":"Private native paint, wide Sentry reactions, Water, and bounded mixed-habitat growth/damage. Copied appearance packets do not measure GPU performance.",
		"before":Memory._memory(),"landscapes":[],"failures":[]}
	var resolution: Dictionary = Benchmark.worker_resolution(0)
	report.worker_resolution = resolution
	if not resolution.get("ok",false):
		report.failures.append("Worker resolution refused")
	elif not cancelled.call():
		# Keep the narrow 132..197 growth series comparable. Exercise modern
		# two-byte identities separately, before admitting the larger habitats.
		report.spot = await Probe.spot(tree)
		progress.call({"spot":report.spot})
		if not report.spot.ok:
			report.failures.append_array(report.spot.failures)
	if cancelled.call():
		report.failures.append("Launcher no longer owns qualification")
	if report.failures.is_empty():
		report.paint = await _paint_sample(tree,cancelled)
		if not report.paint.get("ok",false): report.failures.append(str(report.paint.get("error","Paint corpus failed")))
		for size: Vector2i in [Vector2i(512,512),Vector2i(1024,512),Vector2i(1024,1024),Vector2i(2048,1024)]:
			if cancelled.call():
				report.failures.append("Launcher no longer owns qualification")
				break
			var sample: Dictionary = await _landscape(tree,size.x,size.y,int(resolution.resolved_workers),512 if size.x==512 else 256,progress,cancelled)
			report.landscapes.append(sample)
			progress.call({"completed_landscapes":report.landscapes,"paint":report.paint})
			if not sample.get("ok",false):
				report.failures.append(str(size)+": "+str(sample.get("error","Incomplete landscape")))
				break # Do not admit a larger experimental stage after a smaller failure.
	report.after_all_retired = Memory._memory()
	report.terminal = true
	report.ok = report.failures.is_empty() and report.landscapes.size()==4
	return report
