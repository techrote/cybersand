extends RefCounted

# Explicit browser qualification only. Every mutation below belongs to a private
# temporary World; the live scene, process worker setting and Rapier World2D are
# never borrowed. This is correctness evidence, not normal-play performance.
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const Capabilities = preload("res://scripts/web_capabilities.gd")
const TICKS: int = 24
const TIMEOUT_MSEC: int = 120000


static func _check(report: Dictionary, passed: bool, name: String) -> bool:
	report.checks.append({"name":name,"passed":passed})
	if not passed: report.failures.append(name)
	return passed


static func _digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()


static func _sample(tree: SceneTree, requested: int, wave: bool) -> Dictionary:
	var resolution: Dictionary = Benchmark.worker_resolution(requested)
	if not bool(resolution.get("ok", false)):
		return {"ok":false,"error":"Worker resolution failed","resolution":resolution}
	var setting_before: Variant = ProjectSettings.get_setting("cybersand/native_worker_threads", 0)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world == null or bridge == null:
		return {"ok":false,"error":"Native runtime unavailable"}
	if not world.diagnostic_reset({"workers":int(resolution.resolved_workers),"telemetry":false}):
		return {"ok":false,"error":"Private per-World worker request refused"}
	if not bridge.build_world(world, Benchmark.fixture(256), wave):
		return {"ok":false,"error":"Private fixture refused: "+str(bridge.get_last_error())}
	world.set_simulation_window(Vector2i.ZERO, Vector2i(256,256), 0, 0)
	var hashes: Array[String] = []
	var physical_hashes: Array[String] = []
	var moves: int = 0
	var parallel_phases: int = 0
	var maximum_workers_observed: int = 0
	var elapsed_native_ms: float = 0.0
	var started: int = Time.get_ticks_msec()
	for tick: int in range(TICKS):
		await tree.process_frame
		if Time.get_ticks_msec() - started > TIMEOUT_MSEC:
			return {"ok":false,"error":"Bounded native probe timed out"}
		if not world.simulation_tick():
			return {"ok":false,"error":"Native tick refused: "+str(world.get_last_tick_error())}
		moves += int(world.get_moves_last_tick())
		parallel_phases += int(world.get_scheduler_parallel_phases_last_tick())
		elapsed_native_ms += float(world.get_simulation_time_ms())
		var statistics: Dictionary = bridge.inspect_statistics(world)
		maximum_workers_observed = maxi(maximum_workers_observed,
			int(statistics.get("values", {}).get("worker_threads_observed",0)))
		# Wave intentionally refuses CYSD1/continuation serialization. Compare
		# copied material bytes plus its canonical physical hash, which includes
		# retained flux, rather than weakening that serialization boundary.
		var payload: PackedByteArray = world.get_cells() if wave else bridge.export_level(world)
		if payload.size() != 1024*1024*(1 if wave else 5):
			return {"ok":false,"error":"Native level observation missing or truncated: "+str(bridge.get_last_error())}
		hashes.append(_digest(payload))
		var physical_hash: String = str(world.get_physical_state_hash())
		if physical_hash.length() != 16:
			return {"ok":false,"error":"Native physical hash unavailable"}
		physical_hashes.append(physical_hash)
	var result := {"ok":true,"requested_workers":requested,
		"actual_workers":int(world.get_worker_threads()),"resolution":resolution,
		"wave":wave,"wave_enabled":bool(world.get_wave_flow_status().enabled),
		"hash_payload":"material-grid" if wave else "CYSD1-cell-state",
		"ticks":int(world.get_tick_index()),"hashes":hashes,"physical_hashes":physical_hashes,
		"moves":moves,"parallel_phases":parallel_phases,
		"maximum_workers_observed":maximum_workers_observed,
		"mean_native_tick_ms":elapsed_native_ms/TICKS,
		"global_setting_unchanged":ProjectSettings.get_setting("cybersand/native_worker_threads",0)==setting_before}
	# Exercise the C++ exception boundary and its strong rejection guarantee on
	# a FreeMass saved-start payload. Wave has a distinct physical-state contract.
	if not wave:
		var retained: PackedByteArray = bridge.export_level(world)
		result["empty_import_refused"] = not bridge.import_level(world, PackedByteArray())
		result["empty_import_error"] = str(bridge.get_last_error())
		result["empty_import_retains_payload"] = bridge.export_level(world) == retained
		var invalid: PackedByteArray = retained.duplicate()
		invalid[0] = 255
		result["material_import_refused"] = not bridge.import_level(world, invalid)
		result["material_import_retains_payload"] = bridge.export_level(world) == retained
	else:
		var retained_hash: String = str(world.get_physical_state_hash())
		result["legacy_save_refused"] = bridge.export_level(world).is_empty()
		result["legacy_save_error"] = str(bridge.get_last_error())
		result["physical_save_refused"] = bridge.export_physical_state(world).is_empty()
		result["save_refusal_retains_state"] = str(world.get_physical_state_hash()) == retained_hash
	# Explicitly drop both owners before a successor creates another pool.
	world = null
	bridge = null
	await tree.process_frame
	return result


# Independent bounded material specimen. The live application owns neither this
# temporary World nor its paint; no special simulation path is introduced.
static func _material_sample(tree: SceneTree) -> Dictionary:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world == null or bridge == null:
		return {"ok":false,"error":"Material probe native classes missing"}
	if not world.diagnostic_reset({"workers":1,"telemetry":false}):
		return {"ok":false,"error":"Material probe reset refused"}
	var rectangles := PackedInt32Array([0,0,256,1,1,0,255,256,1,1,
		0,0,1,256,1,255,0,1,256,1,1,195,254,45,56,
		72,194,1,1,167,176,194,1,1,168])
	if not bridge.build_world(world, rectangles, false):
		return {"ok":false,"error":"Expanded material fixture refused: "+str(bridge.get_last_error())}
	world.set_simulation_window(Vector2i.ZERO, Vector2i(256,256), 0, 0)
	if world.stored_material_at(72,194) != 167 or world.stored_material_at(176,194) != 168:
		return {"ok":false,"error":"Expanded botanical identities missing at native readback"}
	# Actual native paint, not a palette-only acknowledgement.
	world.paint_disc(32,100,1,132)
	if world.stored_material_at(32,100) != 132:
		return {"ok":false,"error":"Fuel Gas native paint/readback failed"}
	var checkpoints: Array = []
	var start := Time.get_ticks_msec()
	var before: PackedByteArray = world.get_cells()
	var initial := [before.count(167),before.count(168)]
	if initial != [1,1]:
		return {"ok":false,"error":"Unexpected seed population","initial":initial}
	var native_ms: float = 0.0
	for index: int in range(768):
		await tree.process_frame
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			return {"ok":false,"error":"Material probe exceeded existing bound","completed":index,"checkpoints":checkpoints}
		if not world.simulation_tick():
			return {"ok":false,"error":"Material native tick refused: "+str(world.get_last_tick_error()),"completed":index}
		native_ms += float(world.get_simulation_time_ms())
		if (index+1) % 128 == 0:
			var bytes: PackedByteArray = world.get_cells()
			checkpoints.append({"tick":index+1,"oak":bytes.count(167),"spire":bytes.count(168),
				"gas":bytes.count(132),"material_sha256":_digest(bytes),
				"physical_hash":str(world.get_physical_state_hash())})
	var final: PackedByteArray = world.get_cells()
	var saved: PackedByteArray = bridge.export_level(world)
	if saved.is_empty() or not bridge.import_level(world,saved):
		return {"ok":false,"error":"Expanded material saved-start replacement refused","checkpoints":checkpoints}
	var saved_equal: bool = bridge.export_level(world) == saved
	var result := {"ok":final.count(167)>initial[0] and final.count(168)>initial[1] and saved_equal,
		"initial":initial,"checkpoints":checkpoints,"completed":768,"saved_start_equal":saved_equal,
		"saved_start_sha256":_digest(saved),"elapsed_ms":Time.get_ticks_msec()-start,
		"native_ms":native_ms,"workers":int(world.get_worker_threads())}
	world = null
	bridge = null
	await tree.process_frame
	return result


static func run(tree: SceneTree) -> Dictionary:
	var report := {"schema":"cybersand-web-native-probe-v1","terminal":false,
		"ok":false,"web":OS.has_feature("web"),"threaded":OS.has_feature("threads"),
		"checks":[],"failures":[],"samples":[],
		"scope":"private native Worlds; exact ordered level and physical hashes; not gameplay timing"}
	if not _check(report, ClassDB.class_exists(&"CyberNativeCellWorld") and
			ClassDB.class_exists(&"CyberDemoBridge"), "Native classes registered"):
		report.terminal = true
		return report
	var threaded: bool = not OS.has_feature("web") or OS.has_feature("threads")
	var requested_counts: Array[int] = [1]
	requested_counts.append(4 if threaded else 1)
	for wave: bool in [false,true]:
		var first: Dictionary = await _sample(tree, requested_counts[0], wave)
		report.samples.append(first)
		var second: Dictionary = await _sample(tree, requested_counts[1], wave)
		report.samples.append(second)
		var prefix: String = "Wave" if wave else "Current"
		if not _check(report, bool(first.get("ok",false)) and bool(second.get("ok",false)),
				prefix+" private Worlds complete and retire"):
			continue
		_check(report, first.hashes == second.hashes and first.physical_hashes == second.physical_hashes,
			prefix+" exact per-tick copied bytes and canonical physical hash parity")
		_check(report, first.moves > 0 and first.moves == second.moves,
			prefix+" actually advances material with identical movement")
		_check(report, first.wave_enabled == wave and second.wave_enabled == wave,
			prefix+" actual native Water law matches request")
		_check(report, first.ticks == TICKS and second.ticks == TICKS,
			prefix+" exact bounded tick count")
		_check(report, first.global_setting_unchanged and second.global_setting_unchanged,
			prefix+" process worker setting untouched")
		_check(report, first.actual_workers == 1 and
			second.actual_workers == int(second.resolution.resolved_workers),
			prefix+" native worker readback matches runtime profile")
		if threaded and int(second.resolution.resolved_workers)>1:
			_check(report, second.parallel_phases > 0 and second.maximum_workers_observed > 1,
				prefix+" multiple native workers actually claim tasks")
		if not wave:
			for sample: Dictionary in [first,second]:
				_check(report, sample.empty_import_refused and
					sample.empty_import_error == "Wrong world payload length" and
					sample.empty_import_retains_payload,
					"C++ malformed-length exception preserves private World")
				_check(report, sample.material_import_refused and sample.material_import_retains_payload,
					"C++ invalid-material exception preserves private World")
		else:
			for sample: Dictionary in [first,second]:
				_check(report, sample.legacy_save_refused and sample.physical_save_refused and
					sample.legacy_save_error.contains("not admitted") and sample.save_refusal_retains_state,
					"Wave serialization boundaries refuse without changing physical state")
	if OS.has_feature("web"):
		report["material_sample"] = await _material_sample(tree)
		_check(report, bool(report.material_sample.get("ok",false)), "Expanded native material paint, botanical growth and saved-start replacement")
	report["rapier"] = Capabilities.rapier_probe()
	_check(report, bool(report.rapier.get("ok",false)), "Isolated Rapier manual-step and CCD capability")
	report.ok = report.failures.is_empty()
	report.terminal = true
	return report
