extends SceneTree
var trials: Array = []
var failures: Array = []
var policy := PackedInt32Array()
var bridge: Variant
var output_directory := ""
func _initialize() -> void: run.call_deferred()
func sample(world: Variant) -> Dictionary:
	var value: Dictionary = world.diagnostic_snapshot(Vector2i.ZERO,Vector2i(64,64))
	var counts: Dictionary = {}
	for id: int in range(value.counts.size()):
		if int(value.counts[id]) > 0: counts[str(id)] = int(value.counts[id])
	return {"tick":int(world.tick_index),"counts":counts,"water_mass":value.water_mass,"state_hash":value.hash,"physical_hash":world.get_physical_state_hash(),"hash_version":world.get_physical_state_hash_version()}
func trial(partner: int, wave: bool, repetition: int) -> void:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":1,"extent":Vector2i(64,64),"liquid_policy":policy,"wave_flow":wave}):
		failures.append({"partner":partner,"wave":wave,"error":"reset"});return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,Vector2i(64,64),0,0)
	var edits: Array = [[8,16,4,44,1],[52,16,4,44,1],[8,56,48,4,1],[12,20,40,36,3],[26,40,8,8,partner]]
	for row: Array in edits:
		if not world.diagnostic_fill_rect(Vector2i(row[0],row[1]),Vector2i(row[2],row[3]),row[4]):
			failures.append({"partner":partner,"wave":wave,"error":"paint"});return
	var result := {"partner":partner,"wave_flow":wave,"repetition":repetition,"edits":edits,"workers":1,"policy":Array(policy),"acknowledged_policy":world.get_liquid_solver_policy(),"wave_status":world.get_wave_flow_status(),"material_primitives":world.get_material_primitives_configuration(),"samples":[sample(world)]}
	for tick: int in range(256):
		if not world.simulation_tick():
			failures.append({"partner":partner,"wave":wave,"error":"tick","completed":int(world.tick_index)});break
		if int(world.tick_index) in [64,256]: result.samples.append(sample(world))
	trials.append(result)
	print("MIG001_CONTACT ",partner," Wave=",wave," repeat=",repetition," final=",JSON.stringify(result.samples.back().counts))
	world = null
func run() -> void:
	output_directory = OS.get_environment("MIG001_EVIDENCE_DIR")
	if output_directory.is_empty(): output_directory = "user://material-gameplay-laboratory"
	DirAccess.make_dir_recursive_absolute(output_directory)
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("Native missing");quit(1);return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	policy = bridge.default_liquid_policy()
	for material: int in [106,102,117,108,23,32,8]:
		for wave: bool in [false,true]:
			for repetition: int in [1,2]: trial(material,wave,repetition)
	if trials.size() != 28: failures.append("Incomplete trial population")
	for first: int in range(0,trials.size()-1,2):
		var a: Dictionary = trials[first]
		var b: Dictionary = trials[first+1]
		if a.samples.size() != b.samples.size(): failures.append("Repeated sample population differs")
		else:
			for i: int in range(a.samples.size()):
				if a.samples[i].physical_hash != b.samples[i].physical_hash:
					failures.append({"repeat_mismatch":a.partner,"wave":a.wave_flow,"tick":a.samples[i].tick})
	var result := {"source_foundation":"521cf16d94e16e49811fd4707556b96fcc642c36","godot":Engine.get_version_info().string,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),
		"execution_project_commit":OS.get_environment("MIG001_EXECUTION_PROJECT_COMMIT"),
		"native_provenance_sha256":FileAccess.get_sha256("res://addons/cybersand_native/runtime-provenance.linux.json"),
		"godot_file_sha256":FileAccess.get_sha256(OS.get_executable_path()),"scope":"Reduced witness discovered in actual game-like saltworks, native diagnostic execution, not a graphical scene or standalone substitute.","trials":trials,"failures":failures}
	var file := FileAccess.open(output_directory.path_join("reactive-native-contact-witness.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t")+"\n");file.close()
	print("MIG001_CONTACT_RESULT ",trials.size()," ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
