extends SceneTree
const Reactive = preload("/workspace/scratch/288592b42f74/lab-reactive/godot/scripts/material_gameplay_reactive_scenes.gd")
const NATIVE_PATH := "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
var trials: Array = []
var failures: Array = []
var current_trial: Dictionary = {}
var library_before := ""
var bridge: Variant
var policy := PackedInt32Array()

func _initialize() -> void:
	run.call_deferred()

func evidence(world: Variant, phase: String, elapsed_us: int = 0, ticks: int = 0) -> Dictionary:
	var counts: Array = []
	counts.resize(256)
	counts.fill(0)
	var water_mass: int = 0
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	for x: int in [0,512]:
		var snapshot: Dictionary = world.diagnostic_snapshot(Vector2i(x,0),Vector2i(512,512))
		if not snapshot.has("cells"):
			failures.append("Missing native snapshot")
			return {"failure":"snapshot"}
		sha.update(snapshot.cells)
		for id: int in range(mini(snapshot.counts.size(),256)):
			counts[id] += int(snapshot.counts[id])
		water_mass += int(snapshot.get("water_mass",0))
	var sparse: Dictionary = {}
	for id: int in range(256):
		if int(counts[id]) > 0: sparse[str(id)] = counts[id]
	var result := {"tick":int(world.tick_index),"phase":phase,"counts":sparse,"water_mass":water_mass,
		"material_cells_sha256":sha.finish().hex_encode(),"native_tick_elapsed_us":elapsed_us,"native_ticks_in_interval":ticks}
	if ticks > 0:
		result["native_tick_mean_ms"] = float(elapsed_us)/float(ticks)/1000.0
		result["native_tick_hz"] = 1000000.0*float(ticks)/maxi(elapsed_us,1)
	return result

func save_progress() -> void:
	var file := FileAccess.open("/tmp/mig001-reactive-runtime/results.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"source_foundation":"521cf16d94e16e49811fd4707556b96fcc642c36",
		"provider_sha256":FileAccess.get_sha256("/workspace/scratch/288592b42f74/lab-reactive/godot/scripts/material_gameplay_reactive_scenes.gd"),
		"native_file_sha256":library_before,"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"scope":"Actual native execution of authored recipes; no rendered application, FPS or owner Windows claim.",
		"trials":trials,"current_trial":current_trial,"failures":failures},"\t")+"\n")
	file.close()

func trial(id: String, repetition: int, apply_interventions: bool) -> void:
	var setup: Dictionary = Reactive.create(id,policy)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":1,"extent":Vector2i(1024,512),"liquid_policy":policy,"wave_flow":true}):
		failures.append("reset refused: "+id)
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,Vector2i(1024,512),0,0)
	for edit: Array in setup.edits:
		if not world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4]):
			failures.append({"id":id,"paint_refused":edit})
			return
	current_trial = {"id":id,"repetition":repetition,"interventions_enabled":apply_interventions,
		"workers":1,"wave_flow":true,"policy":Array(policy),"source_geometry_rectangles":setup.edits.size(),
		"observer":{"origin":[0,0],"extent":[1024,512],"buffer":[0,0]},"samples":[evidence(world,"initial")],"interventions":[]}
	if world.has_method("get_material_primitive_configuration"):
		current_trial["material_primitive_configuration"] = world.call("get_material_primitive_configuration")
	var edits: Array = Reactive.interventions(id)
	var previous: int = 0
	for frontier: int in [180,181,360,600,601,900,901,1200]:
		var count := frontier-previous
		var elapsed: int = 0
		for index: int in range(count):
			var begin := Time.get_ticks_usec()
			var ok: bool = world.simulation_tick()
			elapsed += Time.get_ticks_usec()-begin
			if not ok:
				failures.append({"id":id,"failure_at_completed_tick":int(world.tick_index)})
				current_trial.samples.append(evidence(world,"failure",elapsed,index))
				save_progress()
				return
		current_trial.samples.append(evidence(world,"evolved",elapsed,count))
		print("MIG001_REACTIVE_PROGRESS ",id," repeat=",repetition," intervention=",apply_interventions," completed=",world.tick_index," mean_ms=",float(elapsed)/maxi(count,1)/1000.0)
		if apply_interventions:
			for intervention: Dictionary in edits:
				if intervention.at_tick != frontier: continue
				var accepted := true
				for edit: Array in intervention.edits:
					accepted = bool(world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4])) and accepted
				current_trial.interventions.append({"id":intervention.id,"after_tick":int(world.tick_index),"accepted":accepted,"edits":intervention.edits})
				if not accepted: failures.append("intervention refused: "+str(intervention.id))
				current_trial.samples.append(evidence(world,"installed_"+str(intervention.id)))
		previous = frontier
		save_progress()
	trials.append(current_trial.duplicate(true))
	current_trial.clear()
	save_progress()
	world = null

func run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("MIG001_REACTIVE: native unavailable")
		quit(1)
		return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	policy = bridge.default_liquid_policy()
	library_before = FileAccess.get_sha256(NATIVE_PATH)
	for id: String in Reactive.IDS:
		for repetition: int in [1,2]: trial(id,repetition,true)
		trial(id,1,false)
	if FileAccess.get_sha256(NATIVE_PATH) != library_before: failures.append("Native file changed during execution")
	save_progress()
	print("MIG001_REACTIVE_RESULT ",JSON.stringify({"trials":trials.size(),"failures":failures,"native_file_sha256":library_before}))
	quit(0 if failures.is_empty() else 1)
