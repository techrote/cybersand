extends SceneTree

# Actual prepared Workbench replacement, owned synchronously between native
# ticks. This proves stored-tuple retention and admission, not scheduler replay,
# mounted settings UI, exact live continuation, or Wave Flow support.
const Contract = preload("res://scripts/microscenario_contract.gd")
const EXTENT := Vector2i(512,512)
const SPECIES := [167,181,190,197]
const GROWTH_TICKS := 512
var checks := 0
var failures: Array[String] = []
var result: Dictionary = {}
var evidence := ""

func check(value: bool, detail: String) -> bool:
	checks += 1
	if not value:
		failures.append(detail)
		push_error("MEGAFLORA002_RETAINED: " + detail)
	return value

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func identity() -> Dictionary:
	var runtime := "godot/addons/cybersand_native/bin/"
	runtime += "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var source_root := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var files := {}
	for name: String in [runtime,"godot/tests/test_megaflora002_retained.gd",
		"godot/scripts/microscenario_contract.gd","godot/native_extension/cyber_prepared_liquid_world.hpp",
		"godot/native_extension/workbench_retained_setup.hpp","native/include/cybersand/water_normalization.hpp",
		"native/include/cybersand/megaflora.hpp","native/include/cybersand/material.hpp"]:
		files[name] = FileAccess.get_sha256(source_root.path_join(name))
	return {"source_commit":OS.get_environment("MEGAFLORA_SOURCE_SHA"),"files":files,
		"runtime":runtime,"runtime_sha256":files[runtime],"engine":Engine.get_version_info(),
		"os":OS.get_name(),"display":DisplayServer.get_name(),"workers_requested":1}

func snapshot(world: Variant, bridge: Variant) -> Dictionary:
	# Exhaustive stored tuples across the actual finite extent. A six-byte row
	# uses Material8, state_a16LE, state_b8, temperature16LE. It deliberately
	# excludes epoch/sleep queues, which retained preparation reconstructs.
	var bytes := PackedByteArray()
	bytes.resize(EXTENT.x*EXTENT.y*6)
	var counts := PackedInt64Array()
	counts.resize(198)
	var developed := PackedInt64Array()
	developed.resize(198)
	var nutrient := 0
	var water := 0
	var examples: Array = []
	var offset := 0
	for y: int in range(EXTENT.y):
		for x: int in range(EXTENT.x):
			var cell: Dictionary = bridge.inspect_material_lab_cell(world,Vector2i(x,y))
			if not bool(cell.get("ok",false)):
				check(false,"complete native tuple read at %d,%d" % [x,y])
				return {}
			var material := int(cell.material)
			var state_a := int(cell.state_a)
			var state_b := int(cell.state_b)
			var temperature := int(cell.stored_temperature_raw)
			bytes[offset] = material
			bytes.encode_u16(offset+1,state_a)
			bytes[offset+3] = state_b
			bytes.encode_u16(offset+4,temperature & 65535)
			offset += 6
			counts[material] += 1
			if material>=167 and material<=197:
				nutrient += state_a & 255
				if state_a>255:
					developed[material] += 1
					if examples.size()<16:
						examples.append([x,y,material,state_a,state_b,temperature])
			if material==3: water += state_a
	return {"tuple_sha256":digest(bytes),"tuple_bytes":bytes,"cells":EXTENT.x*EXTENT.y,
		"counts":Array(counts),"developed":Array(developed),"flora_nutrient_low_byte":nutrient,
		"water_quantity":water,"developed_examples":examples,"tick":world.get_tick_index()}

func summary(value: Dictionary) -> Dictionary:
	var copied := value.duplicate()
	copied.erase("tuple_bytes")
	return copied

func _initialize() -> void:
	evidence = OS.get_environment("MEGAFLORA_RETAINED_EVIDENCE_DIR")
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	run.call_deferred()

func finish() -> void:
	result.checks = checks
	result.failures = failures
	result.ok = failures.is_empty()
	result.identity_after = identity()
	result.source_unchanged = result.identity_before == result.identity_after
	if not result.source_unchanged:
		check(false,"runtime and probe sources remain identical throughout the run")
		result.checks = checks
		result.ok = false
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("retained-botany.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"  ")+"\n")
		else: check(false,"retained result can be written")
	print("MEGAFLORA002_RETAINED ",JSON.stringify(result))
	quit(int(not failures.is_empty()))

func run() -> void:
	result = {"schema_version":1,"scope":"Local actual native Workbench retained preparation; exact stored tuple preservation with Wave Flow disabled. No exact scheduler continuation or mounted UI claim.",
		"identity_before":identity(),"extent":[EXTENT.x,EXTENT.y],"growth_ticks":GROWTH_TICKS,
		"physical_windows_acceptance":false,"tuple_encoding":"row-major Material8,state_a16LE,state_b8,temperature16LE"}
	var expected := OS.get_environment("MEGAFLORA_EXPECTED_NATIVE_SHA256").to_lower()
	if not expected.is_empty() and not check(result.identity_before.runtime_sha256==expected,"loaded adapter file matches expected SHA256"):
		finish()
		return
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(world!=null and bridge!=null,"actual native owner and preparer instantiate"):
		finish()
		return
	var definition: Dictionary = Contract.base("megaflora002.retained-botany")
	definition.rectangles = [1,430,510,40,56,100,429,1,1,167,230,429,1,1,181,
		340,429,1,1,190,440,429,1,1,197,10,480,25,6,100,11,481,23,4,0,12,482,20,3,3]
	definition.interest.region = [0,0,EXTENT.x,EXTENT.y]
	var checked: Dictionary = Contract.validate(definition)
	if not check(checked.get("ok",false),"finite seed/substrate/pool recipe validates"):
		result.recipe_error = checked
		finish()
		return
	result.recipe = definition
	result.definition_sha256 = checked.hash
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var options := {"workbench_extent":EXTENT,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),"geometry":PackedFloat64Array(),"bodies":[]},
		"region":PackedInt32Array([0,0,EXTENT.x,EXTENT.y]),"intent":"exploratory",
		"definition_hash":checked.hash,"initial_bodies":PackedFloat32Array(),
		"workbench_wave_flow":false,"workbench_worker_threads":1,"cadence_lod_enabled":false}
	var args := [world,PackedInt32Array(definition.rectangles),checked.transport.packed,
		PackedInt32Array(definition.water_semantics),PackedInt32Array(),policy,options]
	var token: int = bridge.callv("prepare_liquid_world",args)
	if not check(token>0,"ordinary native Workbench initial preparation: "+str(bridge.get_last_error())) \
		or not check(bridge.commit_liquid_world(world,token),"initial Workbench candidate commits"):
		finish()
		return
	check(not bool(world.get_wave_flow_status().get("enabled",true)),"Wave Flow disabled in actual initial owner")
	var completed := true
	for tick: int in range(GROWTH_TICKS): completed = bool(world.simulation_tick()) and completed
	if not check(completed and world.get_tick_index()==GROWTH_TICKS,"actual native development reaches requested tick boundary"):
		finish()
		return
	var before := snapshot(world,bridge)
	if before.is_empty():
		finish()
		return
	result.before = summary(before)
	for material: int in SPECIES:
		check(before.counts[material]>1,"native seed grows actual tissue for species "+str(material))
		check(before.developed[material]>0,"species has real high-byte developmental state "+str(material))
	var generation: int = world.get_liquid_policy_session_generation()
	var before_physical: String = world.get_physical_state_hash()
	options.workbench_retain_cells = true
	options.workbench_worker_threads = 33
	token = bridge.callv("prepare_liquid_world",args)
	check(token==0,"out-of-range retained worker setting is refused")
	check(world.get_liquid_policy_session_generation()==generation and world.get_physical_state_hash()==before_physical,
		"refused setting preserves the source owner exactly")
	options.workbench_worker_threads = 4
	options.workbench_response = "LA"
	token = bridge.callv("prepare_liquid_world",args)
	if not check(token>0,"retained developed botanical setup is admitted: "+str(bridge.get_last_error())):
		finish()
		return
	check(world.get_liquid_policy_session_generation()==generation and world.get_physical_state_hash()==before_physical,
		"staging retained settings does not mutate the source owner")
	if not check(bridge.commit_liquid_world(world,token),"retained worker/response settings commit"):
		finish()
		return
	check(world.get_liquid_policy_session_generation()==generation+1,"successful retained replacement advances generation exactly once")
	check(world.get_worker_threads()==4,"new native worker setting is actually installed")
	check(not bool(world.get_wave_flow_status().get("enabled",true)),"Wave Flow remains disabled in replacement")
	var after := snapshot(world,bridge)
	if after.is_empty():
		finish()
		return
	result.after = summary(after)
	result.conversion = world.get_applied_liquid_construction_receipt().get("workbench_conversion",{})
	check(after.tuple_bytes==before.tuple_bytes,"all262144 material/resource/development/role/temperature tuples preserve exact bytes")
	check(after.developed==before.developed,"all developed flora high-byte lanes survive retained preparation")
	check(after.flora_nutrient_low_byte==before.flora_nutrient_low_byte,"finite nutrient low-byte total remains unchanged")
	check(after.water_quantity==before.water_quantity,"actual pool Water quantity remains unchanged")
	check(not result.conversion.get("requested",true),"same liquid policy requires no forced inventory conversion")
	check(world.simulation_tick() and not world.has_failed(),"replacement can complete a subsequent native tick")
	result.successful_post_install_ticks = 1
	finish()
