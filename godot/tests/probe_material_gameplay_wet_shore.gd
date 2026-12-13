extends SceneTree

# Bounded, explicitly experimental native-only comparison of the admitted
# Quarry shore. This companion does not render or install the Workbench.
# Both modes use the same ordinary material recipe and finite Water inventory.
const Provider = preload("res://scripts/material_gameplay_physical_scenes.gd")
const CROP := Rect2i(384,256,384,256)
const HORIZON := 1920
const SAMPLE_TICKS := [120,240,480,720,960,1440,1920]
var report: Dictionary = {}
var failures := 0
var output_directory := ""
var recipe: Array = []
var events: Array = []
var policy: PackedInt32Array

func _initialize() -> void:
	run.call_deferred()

func crop_edit(edit: Array) -> Array:
	var clipped := Rect2i(int(edit[0]),int(edit[1]),int(edit[2]),int(edit[3])).intersection(CROP)
	if not clipped.has_area(): return []
	return [clipped.position.x-CROP.position.x,clipped.position.y-CROP.position.y,
		clipped.size.x,clipped.size.y,int(edit[4])]

func metrics(world: Variant,phase: String) -> Dictionary:
	var snapshot: Dictionary = world.diagnostic_snapshot(Vector2i.ZERO,CROP.size)
	if not snapshot.has("cells"):
		failures += 1
		return {"error":"snapshot unavailable","detail":snapshot}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(snapshot.cells)
	var wetness_histogram: Dictionary = {}
	var support_histogram: Dictionary = {}
	var wet_sand := 0
	var sand_state_sum := 0
	var sand_state_read_errors := 0
	var cells: PackedByteArray = snapshot.cells
	for index: int in cells.size():
		if cells[index] != 2: continue
		# This read-only binding returns stored material/state_a for every
		# in-bounds cell. Its PressureFlow "available" flag is not a wetness flag.
		var stored: Dictionary = world.inspect_pressure_cell(Vector2i(index%CROP.size.x,index/CROP.size.x))
		if int(stored.get("material",-1)) != 2 or not stored.has("state_a"):
			sand_state_read_errors += 1
			continue
		var compact := int(stored.state_a)
		var wetness := compact & 255
		var support := (compact >> 10) & 63
		wetness_histogram[str(wetness)] = int(wetness_histogram.get(str(wetness),0))+1
		support_histogram[str(support)] = int(support_histogram.get(str(support),0))+1
		sand_state_sum += wetness
		if wetness > 0: wet_sand += 1
	var counts: Dictionary = {}
	var means: Dictionary = {}
	for material: int in 198:
		if int(snapshot.counts[material]) > 0:
			counts[str(material)] = snapshot.counts[material]
			means[str(material)] = float(snapshot.sum_y[material])/float(snapshot.counts[material])
	var regions: Dictionary = {}
	for named: Array in [["below_spoil",Rect2i(54,79,118,121)],["shore_below_sump",Rect2i(126,129,76,100)],["sump",Rect2i(202,141,148,66)]]:
		var region: Dictionary = world.diagnostic_snapshot(named[1].position,named[1].size)
		var sparse: Dictionary = {}
		for material: int in 198:
			if int(region.counts[material]) > 0: sparse[str(material)] = region.counts[material]
		regions[named[0]] = sparse
	if sand_state_read_errors > 0: failures += 1
	return {"phase":phase,"completed_ticks":snapshot.completed_ticks,"attempted_ticks":snapshot.attempted_ticks,
		"counts":counts,"mean_y":means,"water_stored_quantity":snapshot.water_mass,
		"material_sha256":digest.finish().hex_encode(),"native_state_hash":snapshot.hash,
		"native_physical_hash":world.get_physical_state_hash(),"regions":regions,
		"sand_state":{"wet_cells":wet_sand,"wetness_sum":sand_state_sum,"wetness_histogram":wetness_histogram,
			"ground_traced_support_histogram":support_histogram,"read_errors":sand_state_read_errors},
		"primitives":world.get_material_primitives_configuration(),"active_chunks":snapshot.active_chunks,
		"scheduled_cores":snapshot.cores,"scanned_last_tick":world.scanned_last_tick,"moves_last_tick":world.moves_last_tick}

func trial(wetting: bool,repeat: int) -> void:
	var mode := "wetting-cohesion" if wetting else "ordinary-disabled"
	var world: Variant = ClassDB.class_call_static(&"CyberNativeCellWorld",&"create_material_primitives_world",false,wetting,1 if wetting else 0,false)
	if world == null:
		failures += 1
		report.trials.append({"mode":mode,"repeat":repeat,"error":"native experimental factory refused"})
		return
	var factory_configuration: Dictionary = world.get_material_primitives_configuration()
	var options := {"workers":1,"extent":CROP.size,"liquid_policy":policy,"wave_flow":true,"telemetry":true}
	if not world.diagnostic_reset(options):
		failures += 1
		report.trials.append({"mode":mode,"repeat":repeat,"error":"diagnostic reset refused","native_error":world.last_tick_error})
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,CROP.size,0,0)
	var installed := 0
	for edit: Array in recipe:
		if not world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4]):
			failures += 1
			break
		installed += 1
	var result := {"mode":mode,"repeat":repeat,"factory_configuration":factory_configuration,
		"installed_rectangles":installed,"actual_workers":world.get_worker_threads(),
		"wave_initial":world.get_wave_flow_status(),"samples":[metrics(world,"initial")],"edits":[]}
	var times: Array[float] = []
	for tick: int in range(1,HORIZON+1):
		var started := Time.get_ticks_usec()
		var ok: bool = world.simulation_tick()
		times.append(float(Time.get_ticks_usec()-started)/1000.0)
		if not ok:
			failures += 1
			result["failure"]={"requested_tick":tick,"completed_tick":world.tick_index,"error":world.last_tick_error}
			break
		if tick in SAMPLE_TICKS:
			result.samples.append(metrics(world,"before-edit" if tick in [240,720] else "observation"))
			print("WET_SHORE_PROGRESS ",mode," repeat=",repeat," tick=",tick)
		for event: Dictionary in events:
			if int(event.at_tick) != tick: continue
			var receipts: Array = []
			for edit: Array in event.edits:
				var accepted: bool = world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4])
				receipts.append({"edit":edit,"accepted":accepted})
				if not accepted: failures += 1
			result.edits.append({"id":event.id,"completed_tick":world.tick_index,"receipts":receipts})
			result.samples.append(metrics(world,"after-edit-"+str(event.id)))
	var total := 0.0
	for ms: float in times: total += ms
	times.sort()
	result["timing"]={"scope":"native-only synchronous simulation_tick wall time; state sampling and rendering excluded",
		"count":times.size(),"mean_ms":total/maxi(times.size(),1),
		"p95_ms":times[mini(times.size()-1,int(times.size()*0.95))] if not times.is_empty() else 0.0,
		"max_ms":times.back() if not times.is_empty() else 0.0}
	result["completed_ticks"]=world.tick_index
	result["native_error"]=world.last_tick_error
	result["wave_final"]=world.get_wave_flow_status()
	if int(result.completed_ticks) != HORIZON: failures += 1
	report.trials.append(result)
	print("WET_SHORE_TRIAL ",JSON.stringify({"mode":mode,"repeat":repeat,"completed_ticks":world.tick_index,
		"wet_sand":result.samples.back().sand_state.wet_cells,"water_quantity":result.samples.back().water_stored_quantity}))

func run() -> void:
	output_directory = OS.get_environment("MIG_PHYSICAL_OUTPUT_DIR")
	if output_directory.is_empty(): output_directory = ProjectSettings.globalize_path("user://material-gameplay-physical")
	if DirAccess.make_dir_recursive_absolute(output_directory) != OK:
		quit(2)
		return
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null:
		quit(2)
		return
	policy = bridge.default_liquid_policy()
	var source := Provider.create(Provider.IDS[0],policy)
	for edit: Array in source.edits:
		var clipped := crop_edit(edit)
		if not clipped.is_empty(): recipe.append(clipped)
	for event: Dictionary in Provider.interventions(Provider.IDS[0]):
		var clipped: Array = []
		for edit: Array in event.edits:
			var rectangle := crop_edit(edit)
			if not rectangle.is_empty(): clipped.append(rectangle)
		if not clipped.is_empty(): events.append({"id":event.id,"at_tick":event.at_tick,"edits":clipped})
	report={"experiment":"mig001-quarry-wet-shore-pair-v1","started_utc":Time.get_datetime_string_from_system(true),
		"source_commit":OS.get_environment("MIG_SOURCE_COMMIT"),"source_tree":OS.get_environment("MIG_SOURCE_TREE"),
		"source_identity_note":"Caller-supplied identity; recipe and probe hashes separately identify authored inputs",
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"provider_sha256":FileAccess.get_sha256("res://scripts/material_gameplay_physical_scenes.gd"),
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),
		"godot":Engine.get_version_info(),"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"scope":"native-only actual admitted material execution; no Workbench, actors, renderer or screenshots",
		"native_random_regime":"deterministic tick/cell/stream; diagnostic_reset has no general seed setter",
		"question":"How does the admitted opt-in wetting plus cohesion mode change the quarry shore after the same finite spoil and sump releases?",
		"attribution_limit":"Paired combined mode only; effects cannot be assigned separately to wetting versus cohesion",
		"recipe":{"provider_scene":Provider.IDS[0],"origin":[CROP.position.x,CROP.position.y],"extent":[CROP.size.x,CROP.size.y],
			"geometry_seed":Provider.AUTHORING_SEED,"ordered_rectangles":recipe,"interventions":events},
		"configuration":{"workers":1,"wave_flow":true,"liquid_policy":Array(policy),"profiles":false,
			"ordinary":{"wetting":false,"absorption_mechanisms":0},"experimental":{"wetting":true,"absorption_mechanisms":1},
			"extra_mechanisms":"none: no heat drying, quench or slurry"},
		"state_inspection":"inspect_pressure_cell stored state_a &255 on material2; pressure available flag is unrelated and not treated as wetness availability",
		"quantity_note":"Water stored quantity is native state_a inventory, not a measured physical volume or material moisture balance",
		"horizon":HORIZON,"trials":[]}
	for wetting: bool in [false,true]:
		for repeat: int in [1,2]: trial(wetting,repeat)
	report["repeat_comparisons"]=[]
	if report.trials.size()==4:
		for pair: int in [0,2]:
			var first: Dictionary = report.trials[pair]
			var second: Dictionary = report.trials[pair+1]
			var matching: bool = first.samples.size()==second.samples.size()
			for index: int in mini(first.samples.size(),second.samples.size()):
				var a: Dictionary = first.samples[index]
				var b: Dictionary = second.samples[index]
				for key: String in ["completed_ticks","phase","material_sha256","native_state_hash","native_physical_hash","sand_state","water_stored_quantity"]:
					matching = matching and a.get(key)!=null and a.get(key)==b.get(key)
			report.repeat_comparisons.append({"mode":first.mode,"all_sampled_state_and_material_frontiers_match":matching})
	report["failures"]=failures
	report["finished_utc"]=Time.get_datetime_string_from_system(true)
	var file := FileAccess.open(output_directory.path_join("physical-native-wet-shore.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	print("WET_SHORE_COMPLETE failures=",failures," repeat_comparisons=",JSON.stringify(report.repeat_comparisons))
	quit(1 if failures else 0)
