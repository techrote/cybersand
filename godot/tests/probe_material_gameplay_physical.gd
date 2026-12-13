extends SceneTree

# Native material-only companion to the mounted application gallery.
# Rigid actors are deliberately absent here and need actual Workbench evidence.
# Source-matched runtime required; no image emitted by this script is a screenshot.
# All recipes, edits and physical laws are supplied by the existing native owner.
const Provider = preload("res://scripts/material_gameplay_physical_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var output_directory := ""
var horizon := 960
var report: Dictionary = {}
var policy: PackedInt32Array
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func metrics(world: Variant, scene: String, phase: String) -> Dictionary:
	var counts: Dictionary = {}
	var sums: Dictionary = {}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var water_mass := 0
	var snapshot: Dictionary = {}
	for x: int in [0,512]:
		snapshot = world.diagnostic_snapshot(Vector2i(x,0),Vector2i(512,512))
		if not snapshot.has("cells"):
			return {"error":"snapshot unavailable","detail":snapshot}
		digest.update(snapshot.cells)
		water_mass += int(snapshot.water_mass)
		for m: int in 198:
			var key := str(m)
			counts[key] = int(counts.get(key,0)) + int(snapshot.counts[m])
			sums[key] = int(sums.get(key,0)) + int(snapshot.sum_y[m])
	var means: Dictionary = {}
	for key: String in counts:
		if int(counts[key]) > 0: means[key] = float(sums[key])/float(counts[key])
	var regions: Dictionary = {}
	var boxes: Dictionary = {"spoil_below_shelf":Rect2i(438,335,118,121),"stone_undercut":Rect2i(94,399,154,72),"left_of_sump":Rect2i(510,385,76,100)} if scene == Provider.IDS[0] else {"hopper":Rect2i(74,128,182,144),"chute":Rect2i(153,272,175,126),"loading_bay":Rect2i(318,368,187,82),"stone_stockpile":Rect2i(814,320,112,120)}
	for name: String in boxes:
		var box: Rect2i = boxes[name]
		var sub: Dictionary = world.diagnostic_snapshot(box.position,box.size)
		var sparse: Dictionary = {}
		for m: int in 198:
			if int(sub.counts[m]) > 0: sparse[str(m)] = int(sub.counts[m])
		regions[name] = sparse
	return {"phase":phase,"completed_ticks":snapshot.completed_ticks,"attempted_ticks":snapshot.attempted_ticks,
		"counts":counts,"mean_y":means,"water_mass":water_mass,"material_sha256":digest.finish().hex_encode(),
		"native_state_hash":snapshot.hash,"native_physical_hash":world.get_physical_state_hash(),"regions":regions,
		"active_chunks":snapshot.active_chunks,"scheduled_cores":snapshot.cores,"scanned_last_tick":world.scanned_last_tick,
		"moves_last_tick":world.moves_last_tick,"failed":snapshot.failed}
func trial(id: String, intervene: bool, repeat: int) -> void:
	var setup := Provider.create(id,policy)
	var setup_error := Setup.validate(setup)
	if not setup_error.is_empty():
		failures += 1
		report.trials.append({"scene":id,"error":setup_error})
		return
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var options := {"workers":1,"extent":Vector2i(1024,512),"liquid_policy":policy,"wave_flow":true,"telemetry":true}
	var reset: bool = world.diagnostic_reset(options)
	if not reset:
		failures += 1
		report.trials.append({"scene":id,"error":"reset failed","native_error":world.last_tick_error})
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,Vector2i(1024,512),0,0)
	var installed := 0
	var begun := Time.get_ticks_usec()
	for edit: Array in setup.edits:
		if not world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4]):
			failures += 1
			break
		installed += 1
	var samples: Array = [metrics(world,id,"initial")]
	var edits_applied: Array = []
	var times: Array[float] = []
	var events := Provider.interventions(id) if intervene else []
	var run_id := "%s-%s-%d" % [id,"intervention" if intervene else "control",repeat]
	var result := {"run":run_id,"scene":id,"repeat":repeat,"intervention":intervene,"authored_rectangles":setup.edits.size(),
		"installed_rectangles":installed,"installation_ms":float(Time.get_ticks_usec()-begun)/1000.0,
		"recipe_sha256":FileAccess.get_sha256("res://scripts/material_gameplay_physical_scenes.gd"),
		"actor_scope":"No rigid actors installed in this diagnostic native-only consumer; Sorting barrel is excluded",
		"options":{"workers":1,"extent":[1024,512],"liquid_policy":Array(policy),"wave_flow":true,"telemetry":true},
		"primitives":world.get_material_primitives_configuration(),"wave_initial":world.get_wave_flow_status(),"samples":samples,"edits":edits_applied}
	for tick: int in range(1,horizon+1):
		var started := Time.get_ticks_usec()
		var ok: bool = world.simulation_tick()
		times.append(float(Time.get_ticks_usec()-started)/1000.0)
		if not ok:
			failures += 1
			result["failure"]={"requested_tick":tick,"completed_tick":world.tick_index,"error":world.last_tick_error}
			break
		if tick in [120,240,300,480,600,720,960,1920,2880,3840,4800] or tick == horizon:
			samples.append(metrics(world,id,"before-edit" if tick in [240,480,720] and intervene else "observation"))
			print("PHYSICAL_NATIVE_PROGRESS ",run_id," tick=",tick," moves=",world.moves_last_tick)
		for event: Dictionary in events:
			if int(event.at_tick) == tick:
				var receipts: Array = []
				for edit: Array in event.edits:
					var accepted: bool = world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4])
					receipts.append({"edit":edit,"accepted":accepted})
					if not accepted: failures += 1
				edits_applied.append({"event":event.id,"completed_tick":world.tick_index,"receipts":receipts})
				samples.append(metrics(world,id,"after-edit-"+str(event.id)))
	var total := 0.0
	for ms: float in times: total += ms
	times.sort()
	result["timing"]={"scope":"synchronous native simulation_tick call wall time; no rendering or rigid actor cost",
		"count":times.size(),"total_ms":total,"mean_ms":total/maxi(times.size(),1),"p50_ms":times[int(times.size()*0.50)],
		"p95_ms":times[mini(times.size()-1,int(times.size()*0.95))],"max_ms":times.back(),"equivalent_unpaced_hz":1000.0*times.size()/total}
	result["native_error"]=world.last_tick_error
	result["actual_workers"]=world.get_worker_threads()
	result["completed_ticks"]=world.tick_index
	result["wave_final"]=world.get_wave_flow_status()
	report.trials.append(result)
	var file := FileAccess.open(output_directory.path_join(run_id+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t")+"\n")
	print("PHYSICAL_NATIVE_TRIAL ",JSON.stringify({"run":run_id,"completed_ticks":world.tick_index,"timing":result.timing,"error":world.last_tick_error}))
func run() -> void:
	output_directory = OS.get_environment("MIG_PHYSICAL_OUTPUT_DIR")
	if output_directory.is_empty(): output_directory = ProjectSettings.globalize_path("user://material-gameplay-physical")
	if DirAccess.make_dir_recursive_absolute(output_directory) != OK:
		push_error("Cannot create physical observation output directory")
		quit(2)
		return
	var requested := OS.get_environment("MIG_PHYSICAL_HORIZON")
	if not requested.is_empty():
		if not requested.is_valid_int() or int(requested) < 960 or int(requested) > 4800:
			push_error("MIG_PHYSICAL_HORIZON must be 960..4800 completed ticks")
			quit(2)
			return
		horizon = int(requested)
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null:
		quit(2)
		return
	policy=bridge.default_liquid_policy()
	report={"source_commit":OS.get_environment("MIG_SOURCE_COMMIT"),"source_tree":OS.get_environment("MIG_SOURCE_TREE"),
		"started_utc":Time.get_datetime_string_from_system(true),"horizon":horizon,
		"source_identity_note":"Empty caller-supplied source identity is unknown, not inferred from a recipe hash",
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"godot":Engine.get_version_info(),"platform":OS.get_name(),"display":DisplayServer.get_name(),"trials":[],
		"native_random_regime":"material_lifecycle::random(completed/attempted tick,x,y,stream); no configurable seed in diagnostic_reset",
		"scope":"native material-only diagnostic execution of authored gameplay environments; not mounted Workbench, rigid-actor or screenshot evidence"}
	for id: String in Provider.IDS:
		trial(id,false,1)
		trial(id,true,1)
		trial(id,true,2)
	if report.trials.size() != Provider.IDS.size()*3:
		failures += 1
	for result: Dictionary in report.trials:
		if int(result.get("completed_ticks",-1)) != horizon or result.get("failure",{}).size() > 0:
			failures += 1
	report["failures"]=failures
	report["finished_utc"]=Time.get_datetime_string_from_system(true)
	var file := FileAccess.open(output_directory.path_join("physical-native-report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	print("PHYSICAL_NATIVE_COMPLETE failures=",failures," trials=",report.trials.size())
	quit(1 if failures else 0)
