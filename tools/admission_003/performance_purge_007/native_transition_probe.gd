# Supplemental observer correction: get_cells() is the native R8 material projection;
# take_render_snapshot() separately publishes RG8 material/condition bytes. Neither
# representation changes the protected persistent 8-byte native Cell storage.
# The prior309-check/32-failure observation remains preserved, not reinterpreted.
extends SceneTree

# Additive direct-native control. This SceneTree is the exclusive native owner:
# no worker thread, Main, Rapier stepping or graphical population runs here.
# Authored native API inputs follow the existing retained-pressure test pattern;
# they do not claim the unchanged DAM fixture's qualified setup identity.
const Contract = preload("res://scripts/microscenario_contract.gd")
const Coupling = preload("res://scripts/rigid_body_coupling.gd")
const DAM = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
var bridge: Object
var checked: Dictionary
var pressure := PackedInt32Array()
var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var legacy_level := PackedByteArray()
var output_path := ""

func _initialize() -> void:
	output_path = OS.get_environment("CYBERSAND_007_NATIVE_TRANSITION_OUTPUT")
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("NATIVE_TRANSITION_007: " + label)
	return ok

func digest(bytes: PackedByteArray) -> String:
	return str(bridge.sha256_hex(bytes,false))

func identity(world: Object) -> Dictionary:
	var cells: PackedByteArray = world.get_cells()
	var status: Dictionary = world.get_wave_flow_status()
	return {"physical_hash":str(world.get_physical_state_hash()),
		"physical_hash_version":int(world.get_physical_state_hash_version()),
		"generation":int(world.get_liquid_policy_session_generation()),
		"revision":int(world.get_revision()),"tick":int(world.get_tick_index()),
		"attempted_tick":int(world.get_attempted_tick_index()),
		"material_format":"R8","material_bytes":cells.size(),"material_r_sha256":digest(cells),
		"policy":world.get_liquid_solver_policy(),
		"water_semantics":world.get_water_experiment_policy(),
		"construction_options":status.get("construction_options",{}),
		"wave_enabled":status.get("enabled",false),
		"workbench_results":world.workbench_coupling_results(),
		"healthy":not world.has_failed() and bool(status.get("healthy",false)),
		"workers":int(world.get_worker_threads())}

func sample_args() -> Array:
	return [PackedFloat64Array(),PackedFloat64Array(),[],1,1,false]

func source_world(side: int, capacity: int) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var options := {"workbench_extent":Vector2i(side,side),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[]},
		"region":PackedInt32Array([0,0,side,side]),"intent":"exploratory",
		"definition_hash":checked.hash,"initial_bodies":PackedFloat32Array(),
		"workbench_worker_threads":1,"workbench_ballistic":true,
		"pressure_gas_compartment_capacity":capacity,"pressure_bulk_transport":true,
		"pressure_bulk_ballistic_pour":8,"pressure_bulk_inertia":true}
	var rectangles := PackedInt32Array([24,190,128,4,1,24,24,4,170,1,
		148,24,4,170,1,28,80,120,110,3])
	var token: int = bridge.prepare_liquid_world(world,rectangles,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),pressure,options)
	if not check(token>0,"PF source prepares %d/C%d: %s" % [side,capacity,bridge.get_last_error()]):
		return null
	if not check(bridge.commit_liquid_world(world,token),
		"PF source commits %d/C%d: %s" % [side,capacity,bridge.get_last_error()]):
		return null
	var status: Dictionary = world.get_wave_flow_status()
	var actual: Dictionary = status.get("construction_options",{})
	check(actual.get("pressure_bulk_transport",false) and actual.get("pressure_bulk_inertia",false)
		and int(actual.get("pressure_bulk_ballistic_pour",-1))==8
		and int(actual.get("pressure_gas_compartment_capacity",-1))==capacity
		and actual.get("workbench_ballistic",false) and not status.get("enabled",true),
		"source genuinely enables compatible PF-only options")
	check(world.callv("prepare_workbench_coupling",sample_args()),
		"source has an actual native Workbench owner")
	check(world.get_cells().size()==side*side,
		"source R8 material projection has the actual authored extent")
	check(int(world.get_worker_threads())==1,"source native worker choice is effective")
	return world

func refusal(world: Object, label: String, method: String, arguments: Array) -> void:
	var before := identity(world)
	var accepted: bool = bridge.callv(method,arguments)
	var error: String = bridge.get_last_error()
	var after := identity(world)
	check(not accepted and not error.is_empty(),label+": real validation refuses")
	check(after==before,label+": exact native physical/material/policy/generation/work identity retained")
	check(world.callv("prepare_workbench_coupling",sample_args()),
		label+": original Workbench ownership remains usable")
	records.append({"kind":"refusal","label":label,"method":method,"accepted":accepted,
		"error":error,"before":before,"after":after})

func check_destination(world: Object, label: String, before: Dictionary,
		preserve_pressure: bool, expected_wave: bool) -> void:
	var after := identity(world)
	var options: Dictionary = after.construction_options
	check(after.healthy and after.tick==0 and after.workers==1,
		label+": admitted replacement starts healthy at native tick zero")
	check(int(after.generation)==int(before.generation)+1 and int(after.revision)>int(before.revision),
		label+": one committed native generation and new revision")
	check(after.material_format=="R8" and after.material_bytes==1024*1024,
		label+": retired canvas R8 material projection has the actual 1024-square extent")
	check(bool(after.wave_enabled)==expected_wave,label+": requested Wave destination remains explicit")
	if preserve_pressure:
		for key: String in ["pressure_bulk_transport","pressure_bulk_inertia",
			"pressure_bulk_ballistic_pour","pressure_gas_compartment_capacity","workbench_ballistic"]:
			check(options.get(key)==before.construction_options.get(key),
				label+": compatible explicit PF option retained: "+key)
	else:
		check(not options.get("pressure_bulk_transport",true) and not options.get("pressure_bulk_inertia",true)
			and int(options.get("pressure_bulk_ballistic_pour",-1))==0
			and int(options.get("pressure_gas_compartment_capacity",-1))==1024,
			label+": only incompatible PF destination controls are normalized")
	var packet: Dictionary = world.take_render_snapshot(true)
	var rects: PackedInt32Array = packet.get("rectangles",PackedInt32Array())
	var render_cells: PackedByteArray = packet.get("cells",PackedByteArray())
	check(not packet.get("failed",false) and rects.size()==6 and rects[0]==0 and rects[1]==0
		and rects[2]==1024 and rects[3]==1024,
		label+": native completed-image packet reflects destination extent")
	check(int(packet.get("channels",0))==2 and packet.get("full_refresh",false)
		and render_cells.size()==1024*1024*2 and rects.size()==6
		and rects[4]==0 and rects[5]==1024*2,
		label+": separate full RG8 completed-image payload has exact channels, bytes, offset and stride")
	check(not world.callv("prepare_workbench_coupling",sample_args()),
		label+": old Workbench ownership is retired")
	var body := PackedFloat32Array()
	Coupling.append_input(body,1,Vector2(64,64),0.0,Vector2(8,6),
		Vector2.ZERO,0.0,2.0,77)
	world.prepare_rigid_body_coupling(body,false)
	var results: PackedFloat32Array = world.rigid_body_results()
	check(results.size()==Coupling.RESULT_STRIDE and int(results[0])==1
		and int(results[Coupling.RESULT_SAMPLE_SERIAL])==77
		and world.rigid_body_id_at(64,64)==1,
		label+": real reference-body coupling accepts current native owner")
	world.prepare_rigid_body_coupling(PackedFloat32Array(),false)
	check(world.rigid_body_results().is_empty() and world.rigid_body_id_at(64,64)==0,
		label+": body retirement clears current occupancy")
	check(world.simulation_tick() and int(world.get_tick_index())==1 and not world.has_failed(),
		label+": exactly one real native tick completes after replacement")
	records.append({"kind":"destination","label":label,"before":before,"after":after,
		"completed_image_rectangles":Array(rects),"completed_image_channels":int(packet.get("channels",0)),
		"completed_image_format":"RG8","completed_image_bytes":render_cells.size(),
		"completed_image_sha256":digest(render_cells),"reference_body_results":Array(results),
		"post_tick":int(world.get_tick_index()),"post_tick_physical_hash":str(world.get_physical_state_hash()),
		"post_tick_moves":int(world.get_moves_last_tick()),
		"post_tick_scanned":int(world.get_scanned_last_tick())})

func transitions(side: int, capacity: int) -> void:
	var rectangles := PackedInt32Array([0,900,1024,4,1,400,880,40,20,3])
	var profile: PackedInt32Array = checked.transport.packed
	var semantics := PackedInt32Array([1,5,7,0])
	var fills := PackedInt32Array([500,880,8,4,255,0])
	var names := ["waterfeel","explicit_pressure","tuned","world_default","world_gameplay",
		"legacy_reopen","native_reset_default","native_reset_gameplay"]
	for name: String in names:
		var world: Object = source_world(side,capacity)
		if world==null: return
		var label := "%s-from-%d-C%d" % [name,side,capacity]
		if name=="waterfeel":
			refusal(world,label+"-invalid-water-policy","build_water_feel_world",
				[world,rectangles,profile,PackedInt32Array([1,2,7,0]),fills])
			refusal(world,label+"-invalid-fill","build_water_feel_world",
				[world,rectangles,profile,semantics,PackedInt32Array([1024,0,1,1,255,0])])
		elif name=="explicit_pressure":
			refusal(world,label+"-invalid-liquid-policy","build_liquid_policy_world",
				[world,rectangles,profile,semantics,fills,PackedInt32Array([0]),2])
		elif name=="tuned":
			refusal(world,label+"-invalid-transport","build_tuned_world",
				[world,rectangles,PackedInt32Array([0])])
		elif name=="world_default":
			refusal(world,label+"-invalid-rectangles","build_world",
				[world,PackedInt32Array([0,0,-1,4,3]),false])
		elif name=="legacy_reopen":
			refusal(world,label+"-invalid-level","import_level",
				[world,PackedByteArray([67,89,83,68,1])])
		var before := identity(world)
		var accepted := false
		match name:
			"waterfeel":
				accepted=bridge.build_water_feel_world(world,rectangles,profile,semantics,fills)
			"explicit_pressure":
				accepted=bridge.build_liquid_policy_world(world,rectangles,profile,semantics,fills,pressure,2)
			"tuned":
				accepted=bridge.build_tuned_world(world,rectangles,profile)
			"world_default":
				accepted=bridge.build_world(world,rectangles,false)
			"world_gameplay":
				accepted=bridge.build_world(world,rectangles,true)
			"legacy_reopen":
				accepted=bridge.import_level(world,legacy_level)
			"native_reset_default":
				accepted=world.reset_demo_world(false)
			"native_reset_gameplay":
				accepted=world.reset_demo_world(true)
		if check(accepted,label+": original constructor accepts: "+str(bridge.get_last_error())):
			check_destination(world,label,before,name=="explicit_pressure",
				name.ends_with("gameplay"))
			if name=="legacy_reopen":
				var roundtrip: PackedByteArray = bridge.export_level(world)
				# The real tick above has occurred. Re-import the same saved level
				# and compare the exact original serialization before further work.
				check(bridge.import_level(world,legacy_level),label+": second reopening accepts")
				roundtrip=bridge.export_level(world)
				check(roundtrip==legacy_level,label+": exact CYSD1 authored bytes survive reopening")
		else:
			records.append({"kind":"destination-refused","label":label,
				"before":before,"after":identity(world),"error":str(bridge.get_last_error()),
				"native_error":str(world.get_last_tick_error())})
		world=null

func run() -> void:
	check(ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_exists(&"CyberDemoBridge"),
		"genuine native extension is loaded")
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	if bridge==null: finish();return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	if not check(checked.get("ok",false),"unchanged original contract parses"): finish();return
	var baseline: PackedInt32Array = bridge.default_liquid_policy()
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(baseline,3):
		if choice.get("accepted",false) and choice.get("family","")=="pressure_flow_v1" \
			and choice.get("variant","")=="cached_dormant":
			pressure=choice.request
			break
	if not check(not pressure.is_empty(),"actual accepted PF cached_dormant request is available"):
		finish();return
	var saved_world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(bridge.build_world(saved_world,PackedInt32Array([0,900,1024,4,1,400,880,40,20,3]),false),
		"literal CYSD1 level is constructed")
	legacy_level=bridge.export_level(saved_world)
	check(not legacy_level.is_empty(),"literal CYSD1 level exports through original API")
	saved_world=null
	transitions(512,1024)
	transitions(2048,2048)
	finish()

func finish() -> void:
	var record := {"schema":"cybersand007.native-constructor-transition.v2",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"original_fixture_sha256":FileAccess.get_sha256(DAM),
		"exclusive_native_owner":true,"expected_destinations":16,
		"pressure_pockets_runtime_scope":"No public Godot constructor option enables this flag; normalization source reviewed only",
		"performance_measurement":false,"physical_gpu_acceptance":false}
	if not output_path.is_empty():
		var file := FileAccess.open(output_path,FileAccess.WRITE)
		if file==null:
			failures.append("output unavailable")
		else:
			file.store_string(JSON.stringify(record,"\t")+"\n")
	print("NATIVE_TRANSITION_007 ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records.size()}))
	quit(0 if failures.is_empty() else 1)
