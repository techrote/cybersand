extends SceneTree

# Real Long Coast cells under the native Workbench owner. This measures cellular
# work, publication packets, terrain invalidation and exact native continuation.
# Rapier navigation and GPU frame rate are separate integrated-owner witnesses.
const Setup = preload("res://scripts/workbench_setup.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Canvas = preload("res://scripts/pixelboats_canvas.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const WARMUP := 64
const MEASURED := 128
var bridge: Variant
var failures: Array[String]=[]
var checks:=0
var rows: Array[Dictionary]=[]

func check(value: bool,label: String) -> bool:
	checks+=1
	if not value:
		failures.append(label)
		push_error("PIXELBOATS_LARGE_WORLD_NATIVE: "+label)
	return value

func _initialize() -> void:
	run.call_deferred()

func definition_for(data: Dictionary,runs: Array) -> Dictionary:
	var extent:=Setup.extent_of(data)
	var definition:=Contract.base(Contract.WORKBENCH_ID)
	definition.schema_version=2
	definition["extent"]=[extent.x,extent.y]
	definition["presentation"]={"title":"Long Coast qualification","instructions":"Real authored cellular terrain",
		"duration_ticks":600,"baseline":"workbench","profile":"pixelboats large-world","regions":[]}
	definition.interest={"policy":"fixed","region":[0,0,extent.x,extent.y]}
	definition.execution.policy="fixed"
	definition.execution.cadence_lod_enabled=false
	definition.tools=["paint","erase"]
	definition.rectangles=runs
	return Contract.validate(definition)

func options(extent: Vector2i,checked: Dictionary) -> Dictionary:
	return {"workbench_extent":extent,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[]},
		"region":PackedInt32Array([0,0,extent.x,extent.y]),"intent":"exploratory","pacing":"fixed_steps",
		"definition_hash":checked.hash,"initial_bodies":PackedFloat32Array(),
		"workbench_wave_flow":true,"workbench_wave_substeps":2,"workbench_worker_threads":4,
		"cadence_lod_enabled":false,"simulation_window_enabled":true,
		"liquid_surface_adhesion_enabled":true}

func install(world: Variant,checked: Dictionary,settings: Dictionary) -> bool:
	var token: int=bridge.prepare_liquid_world(world,PackedInt32Array(checked.definition.rectangles),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(checked.definition.partial_water_fills),bridge.default_liquid_policy(),settings)
	return token>0 and bridge.commit_liquid_world(world,token)

func percentile(values: PackedFloat64Array,part: float) -> float:
	if values.is_empty(): return 0.0
	var sorted:=values.duplicate()
	sorted.sort()
	return sorted[clampi(ceili(part*sorted.size())-1,0,sorted.size()-1)]

func valid_packet(packet: Dictionary,extent: Vector2i) -> bool:
	if packet.get("failed",false): return false
	var regions: PackedInt32Array=packet.get("rectangles",PackedInt32Array())
	var cells: PackedByteArray=packet.get("cells",PackedByteArray())
	if regions.size()%6!=0: return false
	for index: int in range(0,regions.size(),6):
		var x:=regions[index]
		var y:=regions[index+1]
		var width:=regions[index+2]
		var height:=regions[index+3]
		var offset:=regions[index+4]
		var stride:=regions[index+5]
		if x<0 or y<0 or width<1 or height<1 or x+width>extent.x or y+height>extent.y: return false
		if offset<0 or stride<width*2 or offset+(height-1)*stride+width*2>cells.size(): return false
	return true

func semantic_step(world: Variant) -> bool:
	world.water_driver_before_tick()
	return bool(world.simulation_tick())

func run_canvas(preset: Dictionary) -> void:
	var extent: Vector2i=preset.extent
	var recipe: Dictionary=Scenes.create("long_coast",bridge.default_liquid_policy(),extent)
	var started:=Time.get_ticks_usec()
	var rectangles:=Setup.rectangles(recipe)
	var authored_usec:=Time.get_ticks_usec()-started
	if not check(not rectangles.has("error"),"canonical rectangle construction "+str(extent)): return
	var checked:=definition_for(recipe,rectangles.runs)
	if not check(checked.get("ok",false),"scenario validation "+str(extent)+" / "+str(checked.get("error",""))): return
	var settings:=options(extent,checked)
	var world: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	started=Time.get_ticks_usec()
	if not check(install(world,checked,settings),"native installation "+str(extent)+" / "+str(bridge.get_last_error())): return
	var initialization_usec:=Time.get_ticks_usec()-started
	var initial_status: Dictionary=world.get_wave_flow_status()
	var water_before: String=initial_status.water_quantity
	check(initial_status.healthy and initial_status.enabled,"healthy Wave owner "+str(extent))
	check(int(initial_status.water_cells)>extent.x*20,"meaningful populated Water extent "+str(extent))
	var packet: Dictionary=world.take_render_snapshot(true)
	check(valid_packet(packet,extent) and packet.full_refresh,"initial finite render packet "+str(extent))
	check(packet.cells.size()==extent.x*extent.y*2,"complete initial 2-channel material packet")
	world.get_hard_surface_chunk_rectangles()
	var initial_colliders: Dictionary=world.diagnostic_hard_surface_packet_stats()
	var sea:=Scenes.waterline(extent)
	var driver: Dictionary=world.set_water_driver({"enabled":true,
		"region":Rect2i(maxi(32,int(extent.x*0.65)),sea-20,8,96),
		"period_ticks":96,"amplitude":6.0,"current":0.25,"restart":true})
	if not check(driver.get("accepted",false),"rough-water driver configured "+str(extent)): return
	for tick: int in WARMUP:
		if not check(semantic_step(world),"warm-up semantic step "+str(extent)): return
	world.take_render_snapshot(false)
	var native_usec:=PackedFloat64Array()
	var packet_usec:=PackedFloat64Array()
	var submitted_bytes:=0
	var full_packets:=0
	var maximum_patch_count:=0
	started=Time.get_ticks_usec()
	for tick: int in MEASURED:
		var before:=Time.get_ticks_usec()
		if not check(semantic_step(world),"measured semantic step "+str(extent)): return
		native_usec.append(Time.get_ticks_usec()-before)
		before=Time.get_ticks_usec()
		packet=world.take_render_snapshot(false)
		packet_usec.append(Time.get_ticks_usec()-before)
		if not check(valid_packet(packet,extent),"bounded render packet "+str(extent)): return
		submitted_bytes+=packet.cells.size()
		if packet.full_refresh: full_packets+=1
		maximum_patch_count=maxi(maximum_patch_count,packet.rectangles.size()/6)
	var elapsed_usec:=Time.get_ticks_usec()-started
	var status: Dictionary=world.get_wave_flow_status()
	check(int(status.completed_tick)==WARMUP+MEASURED,"actual completed semantic ticks "+str(extent))
	check(status.healthy,"healthy after populated rough-water run "+str(extent))
	check(str(status.water_quantity)==water_before,"finite Water conservation before editing "+str(extent))
	check(full_packets==0,"ordinary activity avoids whole-world publication fallback "+str(extent))
	var record: Dictionary={"canvas_id":preset.id,"height":extent.y,"width":extent.x,
		"cellular_positions":extent.x*extent.y,"workload":"actual Long Coast terrain, finite Water, active driver; no rigid bodies",
		"warmup_ticks":WARMUP,"measured_semantic_ticks":MEASURED,"elapsed_usec":elapsed_usec,
		"simulation_steps_per_second":float(MEASURED)*1000000.0/maxi(1,elapsed_usec),
		"native_step_p50_usec":percentile(native_usec,0.5),"native_step_p95_usec":percentile(native_usec,0.95),
		"native_step_p99_usec":percentile(native_usec,0.99),"native_step_max_usec":percentile(native_usec,1.0),
		"render_packet_p50_usec":percentile(packet_usec,0.5),"render_packet_p95_usec":percentile(packet_usec,0.95),
		"rendered_frames_per_second":null,"gpu_texture_transfer_usec":null,
		"render_packet_bytes":submitted_bytes,"full_refresh_packets":full_packets,
		"maximum_dirty_patches":maximum_patch_count,"authored_construction_usec":authored_usec,
		"native_initialization_usec":initialization_usec,"resident_cell_bytes":status.resident_cell_bytes,
		"wave_side_storage_bytes":status.storage_bytes,"process_peak_rss_bytes":null,
		"resident_chunks":status.chunks,"active_chunks":status.active_chunks,
		"native_workers_requested":status.workers_requested,"native_workers_observed":status.workers_observed,
		"water_quantity":status.water_quantity,"water_cells":status.water_cells,
		"initial_terrain_full_mask_copies":initial_colliders.full_mask_copies,
		"qualification_scope":"native CPU measurement; GPU, Rapier navigation and Windows hardware require separate witnesses"}
	record["local_edit_witnesses"]=qualify_local_edits(world,extent,sea)
	if extent==Vector2i(8192,1024):
		qualify_checkpoint(world,checked,settings,record)
	rows.append(record)
	print("PIXELBOATS_LARGE_WORLD_NATIVE_ROW ",JSON.stringify(record))
	# RefCounted adapter owns all chunks, masks, staging buffers and workers.
	world=null

func qualify_local_edits(world: Variant,extent: Vector2i,sea: int) -> int:
	world.get_hard_surface_chunk_rectangles()
	world.take_render_snapshot(false)
	var count:=0
	for x: int in range(64,extent.x,64):
		var before: Dictionary=world.diagnostic_hard_surface_packet_stats()
		var y:=maxi(32,sea-190)
		world.paint_disc(x,y,1,Setup.WALL)
		world.get_hard_surface_chunk_rectangles()
		var after: Dictionary=world.diagnostic_hard_surface_packet_stats()
		check(after.full_mask_copies==before.full_mask_copies,"local edit avoids full terrain scan at "+str(x))
		check(int(after.tile_mask_copies)-int(before.tile_mask_copies)<=9,
			"terrain invalidation bounded around seam "+str(x))
		check(int(after.last_changed_tiles)<=9,"changed terrain chunks bounded at "+str(x))
		var packet: Dictionary=world.take_render_snapshot(false)
		check(valid_packet(packet,extent) and not packet.full_refresh,"local patch bounded at "+str(x))
		check(packet.cells.size()<extent.x*extent.y*2,"local edit does not transfer full canvas at "+str(x))
		check(int(world.inspect_wave_flow_cell(Vector2i(x,y)).material)==Setup.WALL,
			"edit retained across internal seam "+str(x))
		count+=1
	return count

func qualify_checkpoint(source: Variant,checked: Dictionary,settings: Dictionary,record: Dictionary) -> void:
	var started:=Time.get_ticks_usec()
	var captured: Dictionary=source.capture_pixelboats_checkpoint()
	record["checkpoint_capture_usec"]=Time.get_ticks_usec()-started
	if not check(captured.get("ok",false),"principal checkpoint capture / "+str(captured.get("error",""))): return
	var capsule: Dictionary=captured.capsule
	record["checkpoint_native_bytes"]=capsule.bytes.size()
	record["checkpoint_captured_tick"]=capsule.completed_tick
	var path: String="user://pixelboats-large-world-checkpoint-test.bin"
	started=Time.get_ticks_usec()
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if not check(file!=null,"checkpoint file creation"): return
	file.store_var(capsule,false)
	file.flush()
	var error:=file.get_error()
	file.close()
	if not check(error==OK,"checkpoint binary write"):
		DirAccess.remove_absolute(path)
		return
	record["checkpoint_write_usec"]=Time.get_ticks_usec()-started
	captured.clear()
	capsule.clear()
	started=Time.get_ticks_usec()
	file=FileAccess.open(path,FileAccess.READ)
	if not check(file!=null,"checkpoint binary reopen"):
		DirAccess.remove_absolute(path)
		return
	record["checkpoint_file_bytes"]=file.get_length()
	var reopened: Variant=file.get_var(false)
	file.close()
	record["checkpoint_read_usec"]=Time.get_ticks_usec()-started
	DirAccess.remove_absolute(path)
	if not check(reopened is Dictionary,"checkpoint value-only binary round-trip"): return
	var target: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var restore:=settings.duplicate(true)
	restore.workbench_checkpoint=reopened
	restore.workbench_worker_threads=1
	started=Time.get_ticks_usec()
	if not check(install(target,checked,restore),"principal checkpoint installation / "+str(bridge.get_last_error())): return
	record["checkpoint_restore_usec"]=Time.get_ticks_usec()-started
	var equal: bool=source.get_physical_state_hash()==target.get_physical_state_hash()
	check(equal,"principal exact hash after disk reopen")
	check(source.get_water_driver().phase_ticks==target.get_water_driver().phase_ticks,
		"principal actuator phase restored")
	var resumed:=0
	for tick: int in 16:
		if not check(semantic_step(source) and semantic_step(target),"principal resumed semantic steps"): break
		resumed+=1
		equal=equal and source.get_physical_state_hash()==target.get_physical_state_hash()
		if not check(equal,"principal exact 4-worker / 1-worker continuation"): break
	record["checkpoint_resumed_ticks"]=resumed
	record["checkpoint_exact_continuation"]=equal
	record["checkpoint_scope"]="native World and driver; integrated owner witness covers vessel and UI"
	target=null

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		check(false,"native runtime available")
		quit(1)
		return
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var selected: String=""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--canvas="): selected=argument.trim_prefix("--canvas=")
	if not selected.is_empty() and not check(Canvas.extent(selected)!=Vector2i.ZERO,"known requested canvas"):
		quit(1)
		return
	for preset: Dictionary in Canvas.presets():
		if not selected.is_empty() and preset.id!=selected: continue
		run_canvas(preset)
		if not failures.is_empty(): break
	print("PIXELBOATS_LARGE_WORLD_NATIVE ","PASS" if failures.is_empty() else "FAIL",
		" checks=",checks," canvases=",rows.size()," warmup_per_canvas=",WARMUP,
		" measured_per_canvas=",MEASURED," no_gpu_fps_claim=true")
	quit(0 if failures.is_empty() else 1)
