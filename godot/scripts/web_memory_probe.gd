extends RefCounted

# Opt-in finite native envelope qualification, separate from rendered gameplay.
# Every World is private and retired before the next sample. Linear WASM memory
# is allocator capacity and normally does not shrink after its owners retire.
const Contract = preload("res://scripts/microscenario_contract.gd")
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Benchmark = preload("res://scripts/worker_benchmark.gd")


static func _memory() -> Dictionary:
	var result := {"godot_static_bytes":OS.get_static_memory_usage(),
		"scope":"Godot tracked allocations and WebAssembly linear capacity; neither is process RSS or total native live allocation"}
	if OS.has_feature("web"):
		result["wasm_linear_capacity_bytes"] = int(JavaScriptBridge.eval(
			"typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.HEAPU8 ? engine.rtenv.HEAPU8.buffer.byteLength : 0",true))
		result["wasm_linear_limit_bytes"] = int(JavaScriptBridge.eval(
			"typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.getHeapMax ? engine.rtenv.getHeapMax() : 0",true))
	return result


static func _sample(tree: SceneTree, side: int, wave: bool, workers: int) -> Dictionary:
	var height := mini(side, 1024)
	var result := {"extent":[side,height],"wave":wave,"workers":workers,"before":_memory(),"ok":false}
	var started: int = Time.get_ticks_usec()
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	result["default_1024_constructor_usec"] = Time.get_ticks_usec()-started
	result["after_default_constructor"] = _memory()
	var definition: Dictionary = Fixture.definition()
	definition.extent = [side,height]
	definition.interest.region = [0,0,side,height]
	var checked: Dictionary = Contract.validate(definition)
	if not checked.get("ok",false):
		result["error"] = "Envelope definition refused: "+str(checked.get("error",""))
		return result
	var options: Dictionary = {"workbench_extent":Vector2i(side,height),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[]},"region":PackedInt32Array([0,0,side,height]),
		"intent":"controlled","pacing":"fixed_steps","definition_hash":checked.hash,
		"initial_bodies":PackedFloat32Array(),"simulation_window_enabled":true,
		"cadence_lod_enabled":false,"liquid_surface_adhesion_enabled":true,"workbench_worker_threads":workers}
	if wave:
		options.merge(ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options"),true)
	started = Time.get_ticks_usec()
	var token: int = int(bridge.prepare_liquid_world(world,PackedInt32Array(checked.definition.rectangles),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(checked.definition.partial_water_fills),bridge.default_liquid_policy(),options))
	result["prepare_usec"] = Time.get_ticks_usec()-started
	result["candidate_and_predecessor_live"] = _memory()
	if token<=0 or not bridge.commit_liquid_world(world,token):
		result["error"] = "Native envelope prepare/commit refused: "+str(bridge.get_last_error())
		return result
	result["after_commit"] = _memory()
	var moved: int = 0
	for tick: int in range(3):
		await tree.process_frame
		if not world.simulation_tick():
			result["error"] = "Native envelope tick refused: "+str(world.get_last_tick_error())
			return result
		moved += int(world.get_moves_last_tick())
	var packet: Dictionary = world.take_render_snapshot(true, true)
	var pixels: PackedByteArray = packet.get("cells",PackedByteArray())
	result["full_render_bytes"] = pixels.size()
	result["render_channels"] = packet.get("channels",0)
	result["native_statistics"] = bridge.inspect_statistics(world)
	result["wave_status"] = world.get_wave_flow_status()
	result["completed_ticks"] = int(world.get_tick_index())
	result["moves"] = moved
	result["after_native_render_copy"] = _memory()
	result.ok = not bool(packet.get("failed",false)) and packet.get("full_refresh",false) and result.render_channels == 4 \
		and pixels.size() == side * height * 4 \
		and result.completed_ticks==3 and moved>0 and bool(result.wave_status.enabled)==wave
	if not result.ok: result["error"] = "Native extent/law/render packet did not match its admitted request"
	pixels = PackedByteArray()
	packet = {}
	world = null
	bridge = null
	await tree.process_frame
	result["after_retirement"] = _memory()
	return result


static func run(tree: SceneTree) -> Dictionary:
	var report := {"schema":"cybersand-web-memory-envelope-v1","terminal":false,"ok":false,
		"web":OS.has_feature("web"),"threaded":OS.has_feature("threads"),"samples":[],"failures":[],
		"scope":"private 512x512, 1024x1024 and 2048x1024 FreeMass and WaveFlow Worlds; copied native render packets, no browser GPU or ordinary scene performance claim",
		"before":_memory()}
	var resolution: Dictionary = Benchmark.worker_resolution(0)
	report["worker_resolution"] = resolution
	if not resolution.get("ok",false):
		report.failures.append("Native Auto worker resolution refused")
	else:
		for wave: bool in [false,true]:
			for side: int in [512,1024,2048]:
				var result: Dictionary = await _sample(tree,side,wave,int(resolution.resolved_workers))
				report.samples.append(result)
				if not result.get("ok",false): report.failures.append(str(side)+(" Wave: " if wave else " Current: ")+str(result.get("error","Unknown refusal")))
	report["after_all_retired"] = _memory()
	report.terminal = true
	report.ok = report.failures.is_empty()
	return report
