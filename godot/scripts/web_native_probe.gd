extends RefCounted

# Explicit browser qualification only. Every mutation below belongs to a private
# temporary World; the live scene, process worker setting and Rapier World2D are
# never borrowed. This is correctness evidence, not normal-play performance.
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const Capabilities = preload("res://scripts/web_capabilities.gd")
const Cell = preload("res://scripts/cell_world.gd")
const RESERVED_ID := 10
const SPOT_TICKS := 16
const TICKS: int = 24
const TIMEOUT_MSEC: int = 120000
const MATERIAL_TICKS: int = 768
const MATERIAL_BATCH: int = 4
const MATERIAL_SLICE_USEC: int = 8000


# Diagnostic only: a bounded console receipt survives failure of terminal
# browser publication. No additional World observations or native calls.
static func _phase(trace: Dictionary, specimen: String, stage: String, completed: int = 0, details: Dictionary = {}) -> void:
	trace.sequence += 1
	var row := {"schema":"cybersand-web-native-phase-v1","sequence":trace.sequence,
		"specimen":specimen,"phase":stage,"completed":completed,"elapsed_usec":Time.get_ticks_usec()-int(trace.start_usec),"details":details}
	trace["last"] = row
	print("WEB_NATIVE_PHASE ", JSON.stringify(row))


# Limit both ticks per callback and elapsed slice work. An already-started
# synchronous native call is not preemptible by this qualification apparatus.
static func material_should_yield(index: int, batch: int, slice_start: int, now: int) -> bool:
	return index == 0 or index % clampi(batch, 1, MATERIAL_BATCH) == 0 or now-slice_start >= MATERIAL_SLICE_USEC


static func _check(report: Dictionary, passed: bool, name: String) -> bool:
	report.checks.append({"name":name,"passed":passed})
	if not passed: report.failures.append(name)
	return passed


static func _digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()


static func _sample(tree: SceneTree, requested: int, wave: bool, trace: Dictionary, specimen: String) -> Dictionary:
	_phase(trace, specimen, "worker-resolution-enter", 0, {"requested":requested,"wave":wave})
	var resolution: Dictionary = Benchmark.worker_resolution(requested)
	if not bool(resolution.get("ok", false)):
		return {"ok":false,"error":"Worker resolution failed","resolution":resolution}
	_phase(trace, specimen, "world-construction-enter", 0, resolution)
	var setting_before: Variant = ProjectSettings.get_setting("cybersand/native_worker_threads", 0)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world == null or bridge == null:
		return {"ok":false,"error":"Native runtime unavailable"}
	_phase(trace, specimen, "world-reset-enter")
	if not world.diagnostic_reset({"workers":int(resolution.resolved_workers),"telemetry":false}):
		return {"ok":false,"error":"Private per-World worker request refused"}
	_phase(trace, specimen, "fixture-build-enter")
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
	var frame_wait_usec: int = 0
	var tick_call_usec: int = 0
	var observation_usec: int = 0
	for tick: int in range(TICKS):
		var wait_start := Time.get_ticks_usec()
		if tick % 8 == 0: _phase(trace, specimen, "frame-wait", tick)
		await tree.process_frame
		frame_wait_usec += Time.get_ticks_usec()-wait_start
		if Time.get_ticks_msec() - started > TIMEOUT_MSEC:
			return {"ok":false,"error":"Bounded native probe timed out"}
		var tick_start := Time.get_ticks_usec()
		if tick % 8 == 0: _phase(trace, specimen, "tick-enter", tick)
		if not world.simulation_tick():
			return {"ok":false,"error":"Native tick refused: "+str(world.get_last_tick_error())}
		tick_call_usec += Time.get_ticks_usec()-tick_start
		var observation_start := Time.get_ticks_usec()
		moves += int(world.get_moves_last_tick())
		parallel_phases += int(world.get_scheduler_parallel_phases_last_tick())
		elapsed_native_ms += float(world.get_simulation_time_ms())
		var statistics: Dictionary = bridge.inspect_statistics(world)
		maximum_workers_observed = maxi(maximum_workers_observed,
			int(statistics.get("values", {}).get("worker_threads_observed",0)))
		# Wave intentionally refuses CYSD1/continuation serialization. Compare
		# copied material bytes plus its canonical physical hash, which includes
		# retained flux, rather than weakening that serialization boundary.
		if tick % 8 == 0: _phase(trace, specimen, "export-enter", tick)
		var payload: PackedByteArray = world.get_cells() if wave else bridge.export_level(world)
		if payload.size() != 1024*1024*(1 if wave else 5):
			return {"ok":false,"error":"Native level observation missing or truncated: "+str(bridge.get_last_error())}
		if tick % 8 == 0: _phase(trace, specimen, "payload-digest-enter", tick)
		hashes.append(_digest(payload))
		if tick % 8 == 0: _phase(trace, specimen, "physical-hash-enter", tick)
		var physical_hash: String = str(world.get_physical_state_hash())
		if physical_hash.length() != 16:
			return {"ok":false,"error":"Native physical hash unavailable"}
		physical_hashes.append(physical_hash)
		observation_usec += Time.get_ticks_usec()-observation_start
		_phase(trace, specimen, "tick-complete", tick+1)
	var result := {"ok":true,"requested_workers":requested,
		"actual_workers":int(world.get_worker_threads()),"resolution":resolution,
		"wave":wave,"wave_enabled":bool(world.get_wave_flow_status().enabled),
		"hash_payload":"material-grid" if wave else "CYSD1-cell-state",
		"ticks":int(world.get_tick_index()),"hashes":hashes,"physical_hashes":physical_hashes,
		"moves":moves,"parallel_phases":parallel_phases,
		"maximum_workers_observed":maximum_workers_observed,
		"mean_native_tick_ms":elapsed_native_ms/TICKS,
		"timing_usec":{"frame_wait":frame_wait_usec,"tick_call":tick_call_usec,"observation":observation_usec},
		"global_setting_unchanged":ProjectSettings.get_setting("cybersand/native_worker_threads",0)==setting_before}
	# Exercise the C++ exception boundary and its strong rejection guarantee on
	# a FreeMass saved-start payload. Wave has a distinct physical-state contract.
	_phase(trace, specimen, "serialization-rejection-enter", TICKS)
	if not wave:
		var retained: PackedByteArray = bridge.export_level(world)
		result["empty_import_refused"] = not bridge.import_level(world, PackedByteArray())
		result["empty_import_error"] = str(bridge.get_last_error())
		result["empty_import_retains_payload"] = bridge.export_level(world) == retained
		var invalid: PackedByteArray = retained.duplicate()
		# Sand Cast (255) is valid. The unassigned sink slot is still reserved.
		invalid[0] = RESERVED_ID
		result["material_import_refused"] = not bridge.import_level(world, invalid)
		result["material_import_retains_payload"] = bridge.export_level(world) == retained
	else:
		var retained_hash: String = str(world.get_physical_state_hash())
		result["legacy_save_refused"] = bridge.export_level(world).is_empty()
		result["legacy_save_error"] = str(bridge.get_last_error())
		result["physical_save_refused"] = bridge.export_physical_state(world).is_empty()
		result["save_refusal_retains_state"] = str(world.get_physical_state_hash()) == retained_hash
	# Explicitly drop both owners before a successor creates another pool.
	_phase(trace, specimen, "retirement-enter", TICKS)
	world = null
	bridge = null
	_phase(trace, specimen, "retirement-released", TICKS)
	await tree.process_frame
	_phase(trace, specimen, "retirement-frame-complete", TICKS, result.timing_usec)
	return result


# Independent bounded material specimen. The live application owns neither this
# temporary World nor its paint; no special simulation path is introduced.
static func _material_sample(tree: SceneTree, trace: Dictionary, batch: int) -> Dictionary:
	const SPECIMEN := "botanical"
	_phase(trace, SPECIMEN, "world-construction-enter", 0, {"batch":batch,"slice_usec":MATERIAL_SLICE_USEC})
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world == null or bridge == null:
		return {"ok":false,"error":"Material probe native classes missing"}
	_phase(trace, SPECIMEN, "world-reset-enter")
	if not world.diagnostic_reset({"workers":1,"telemetry":false}):
		return {"ok":false,"error":"Material probe reset refused"}
	var rectangles := PackedInt32Array([0,0,256,1,1,0,255,256,1,1,
		0,0,1,256,1,255,0,1,256,1,1,195,254,45,56,
		72,194,1,1,167,176,194,1,1,168])
	_phase(trace, SPECIMEN, "fixture-build-enter")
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
	_phase(trace, SPECIMEN, "initial-readback-enter")
	var before: PackedByteArray = world.get_cells()
	var initial := [before.count(167),before.count(168)]
	if initial != [1,1]:
		return {"ok":false,"error":"Unexpected seed population","initial":initial}
	var native_ms: float = 0.0
	var frame_wait_usec: int = 0
	var tick_call_usec: int = 0
	var observation_usec: int = 0
	var callback_count: int = 0
	var slice_start: int = 0
	for index: int in range(MATERIAL_TICKS):
		if material_should_yield(index, batch, slice_start, Time.get_ticks_usec()):
			var wait_start := Time.get_ticks_usec()
			if index % 16 == 0: _phase(trace, SPECIMEN, "frame-wait", index)
			await tree.process_frame
			slice_start = Time.get_ticks_usec()
			frame_wait_usec += slice_start-wait_start
			callback_count += 1
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			return {"ok":false,"error":"Material probe exceeded existing bound","completed":index,"checkpoints":checkpoints}
		var tick_start := Time.get_ticks_usec()
		if index % 16 == 0: _phase(trace, SPECIMEN, "tick-enter", index)
		if not world.simulation_tick():
			return {"ok":false,"error":"Material native tick refused: "+str(world.get_last_tick_error()),"completed":index}
		tick_call_usec += Time.get_ticks_usec()-tick_start
		native_ms += float(world.get_simulation_time_ms())
		if (index+1) % 128 == 0:
			_phase(trace, SPECIMEN, "checkpoint-observation-enter", index+1)
			var observation_start := Time.get_ticks_usec()
			var bytes: PackedByteArray = world.get_cells()
			checkpoints.append({"tick":index+1,"oak":bytes.count(167),"spire":bytes.count(168),
				"gas":bytes.count(132),"material_sha256":_digest(bytes),
				"physical_hash":str(world.get_physical_state_hash())})
			observation_usec += Time.get_ticks_usec()-observation_start
		if (index+1) % 16 == 0:
			_phase(trace, SPECIMEN, "ticks-complete", index+1, {"callbacks":callback_count,"frame_wait_usec":frame_wait_usec,"tick_call_usec":tick_call_usec,"observation_usec":observation_usec})
	_phase(trace, SPECIMEN, "saved-start-export-enter", MATERIAL_TICKS)
	var final: PackedByteArray = world.get_cells()
	var saved: PackedByteArray = bridge.export_level(world)
	_phase(trace, SPECIMEN, "saved-start-import-enter", MATERIAL_TICKS)
	if saved.is_empty() or not bridge.import_level(world,saved):
		return {"ok":false,"error":"Expanded material saved-start replacement refused","checkpoints":checkpoints}
	_phase(trace, SPECIMEN, "saved-start-readback-enter", MATERIAL_TICKS)
	var saved_equal: bool = bridge.export_level(world) == saved
	var result := {"ok":final.count(167)>initial[0] and final.count(168)>initial[1] and saved_equal,
		"initial":initial,"checkpoints":checkpoints,"completed":MATERIAL_TICKS,"saved_start_equal":saved_equal,
		"saved_start_sha256":_digest(saved),"elapsed_ms":Time.get_ticks_msec()-start,
		"native_ms":native_ms,"workers":int(world.get_worker_threads()),
		"pacing":{"batch":batch,"slice_usec":MATERIAL_SLICE_USEC,"callbacks":callback_count,
			"frame_wait_usec":frame_wait_usec,"tick_call_usec":tick_call_usec,"observation_usec":observation_usec}}
	_phase(trace, SPECIMEN, "retirement-enter", MATERIAL_TICKS)
	world = null
	bridge = null
	_phase(trace, SPECIMEN, "retirement-released", MATERIAL_TICKS)
	await tree.process_frame
	_phase(trace, SPECIMEN, "retirement-frame-complete", MATERIAL_TICKS, result.pacing)
	return result


# The compact specimen uses the same gameplay Water selection and render
# publication as an ordinary World. Hash the owned RGBA packet including
# condition and the high material byte. get_cells() alone has a page marker.
static func _spot_frame(world: Variant) -> Dictionary:
	var packet: Dictionary = world.take_render_snapshot(true)
	var pixels: PackedByteArray = packet.get("cells", PackedByteArray())
	if packet.get("failed",false) or not packet.get("full_refresh",false) or packet.get("channels",0) != 4 \
			or pixels.size() != 1024*1024*4:
		return {"error":"Missing automatic wide render publication"}
	var observed: Array[int] = []
	for x: int in [64,68,72,80]:
		var offset := (30*1024+x)*4
		var id := int(pixels[offset]) + (int(pixels[offset+2]) << 8)
		if id != int(world.stored_material_at(x,30)) or pixels[offset+3] != 255:
			return {"error":"High-page render identity mismatch at x="+str(x)}
		observed.append(id)
	var water: Dictionary = world.get_wave_flow_status()
	var physical := str(world.get_physical_state_hash())
	var counts: PackedInt64Array = world.get_material_counts(PackedInt32Array([Cell.BRINE]))
	if not water.get("healthy",false) or physical.length() != 16 or counts.size() != 1:
		return {"error":"Native Water ledger or physical hash unavailable"}
	return {"tick":int(world.get_tick_index()),"ids":observed,"render_sha256":_digest(pixels),
		"physical_hash":physical,"water_quantity":str(water.water_quantity),"wave":bool(water.enabled),
		"drop_origin":int(world.stored_material_at(24,14)),"brine":int(counts[0])}


static func _spot_sample(tree: SceneTree, wave: bool) -> Dictionary:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if world == null or bridge == null or not world.diagnostic_reset({"workers":1,"telemetry":false}):
		return {"error":"Private native World unavailable"}
	# A sealed Water drop, a hot Sentry and a separate unheated control.
	# FreeMass also has a closed Salt/Water pair. Keep Wave's ledger isolated.
	var rectangles := PackedInt32Array([8,8,44,1,1,8,88,44,1,1,8,9,1,79,1,51,9,1,79,1,
		20,14,12,6,Cell.WATER,64,30,1,1,Cell.SAND_CAST,64,31,18,1,1,
		71,28,3,1,1,71,29,1,1,1,73,29,1,1,1,72,29,1,1,Cell.FIRE])
	if not wave:
		rectangles.append_array(PackedInt32Array([72,68,4,3,1,73,69,1,1,Cell.WATER,74,69,1,1,Cell.SALT]))
	if not bridge.build_world(world,rectangles,wave) or world.get_worker_threads() != 1:
		return {"error":"Gameplay World construction refused: "+str(bridge.get_last_error())}
	var result := {"wave":wave,"workers":1,"frames":[],"moves":0}
	if not wave:
		var level: PackedByteArray = bridge.export_level(world)
		if level.size() != 1024*1024*5 or not bridge.import_level(world,level) \
				or world.stored_material_at(64,30) != Cell.SAND_CAST:
			return {"error":"Sand Cast did not survive CYSD1"}
		var invalid := level.duplicate()
		invalid[0] = RESERVED_ID
		var generation: int = world.get_liquid_policy_session_generation()
		if bridge.import_level(world,invalid) or world.get_liquid_policy_session_generation() != generation \
				or bridge.export_level(world) != level:
			return {"error":"Reserved CYSD1 material accepted or rejection mutated level"}
		result.sand_cast_level_sha256 = _digest(level)
		result.reserved_refused = true
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,Vector2i(128,128),0,0)
	world.paint_disc(68,30,0,Cell.BOILER_SCALE)
	world.paint_disc(72,30,0,Cell.SENTRY_PLATE)
	world.paint_disc(80,30,0,Cell.SENTRY_PLATE)
	var initial: Dictionary = _spot_frame(world)
	if initial.has("error"): return initial
	if initial.ids != [255,256,327,327] or initial.wave != wave or initial.brine != 0 or initial.tick != 0 \
			or initial.drop_origin != Cell.WATER:
		return {"error":"Unexpected initial material identities or Water law","initial":initial}
	if not bridge.export_level(world).is_empty() or str(world.get_physical_state_hash()) != initial.physical_hash:
		return {"error":"Incompatible CYSD1 capture succeeded or changed physical state"}
	result.legacy_capture_refused = true
	result.frames.append(initial)
	for index: int in range(SPOT_TICKS):
		if index%4 == 0: await tree.process_frame
		if not world.simulation_tick(): return {"error":"Native tick failed: "+str(world.get_last_tick_error())}
		result.moves += int(world.get_moves_last_tick())
		if (index+1)%8 == 0:
			var frame := _spot_frame(world)
			if frame.has("error"): return frame
			result.frames.append(frame)
	var last: Dictionary = result.frames[-1]
	if last.tick != SPOT_TICKS or last.ids != [255,256,328,327] or last.wave != wave \
			or result.moves <= 0 or last.drop_origin != Cell.EMPTY:
		return {"error":"Triggered and control Sentries or falling Water failed","sample":result}
	if wave:
		if int(initial.water_quantity) <= 0 or initial.water_quantity != last.water_quantity:
			return {"error":"Closed WaveFlow quantity changed","sample":result}
	elif last.brine != 2 or int(initial.water_quantity)-int(last.water_quantity) != 255 \
			or world.stored_material_at(73,69) != Cell.BRINE or world.stored_material_at(74,69) != Cell.BRINE:
		return {"error":"Salt/Water did not produce two stored Brine cells","sample":result}
	return result


static func spot(tree: SceneTree) -> Dictionary:
	var trace := {"sequence":0,"start_usec":Time.get_ticks_usec()}
	var report := {"schema":"cybersand-web-native-spot-v1","web":OS.has_feature("web"),
		"threaded":OS.has_feature("threads"),"terminal":false,"ok":false,"checks":[],"failures":[],"samples":[]}
	var setting: Variant = ProjectSettings.get_setting("cybersand/native_worker_threads",0)
	for wave: bool in [false,true]:
		var name := "WaveFlow" if wave else "FreeMass"
		_phase(trace,name,"spot-enter")
		var sample := await _spot_sample(tree,wave)
		report.samples.append(sample)
		await tree.process_frame
		if not _check(report,not sample.has("error"),name+" "+str(sample.get("error","materials and Water"))):
			break
	_check(report,ProjectSettings.get_setting("cybersand/native_worker_threads",0)==setting,"Worker preference unchanged")
	report.ok = report.failures.is_empty()
	report.terminal = true
	_phase(trace,"spot","terminal",report.samples.size(),{"ok":report.ok})
	report.phase_trace = trace
	return report


static func run(tree: SceneTree, material_batch: int = MATERIAL_BATCH) -> Dictionary:
	# Only the explicitly selected spot route skips the long donor campaign.
	if OS.has_feature("web") and bool(JavaScriptBridge.eval(
			"new URL(location.href).searchParams.get('web_native_scope') === 'spot'",true)):
		return await spot(tree)
	var trace := {"sequence":0,"start_usec":Time.get_ticks_usec()}
	material_batch = clampi(material_batch, 1, MATERIAL_BATCH)
	_phase(trace, "probe", "start", 0, {"material_batch":material_batch})
	var report := {"schema":"cybersand-web-native-probe-v1","terminal":false,
		"ok":false,"web":OS.has_feature("web"),"threaded":OS.has_feature("threads"),
		"checks":[],"failures":[],"samples":[],
		"scope":"private native Worlds; exact ordered level and physical hashes; not gameplay timing"}
	if not _check(report, ClassDB.class_exists(&"CyberNativeCellWorld") and
			ClassDB.class_exists(&"CyberDemoBridge"), "Native classes registered"):
		_phase(trace, "probe", "terminal", 0, {"ok":false})
		report["phase_trace"] = trace.duplicate(true)
		report.terminal = true
		return report
	var threaded: bool = not OS.has_feature("web") or OS.has_feature("threads")
	var requested_counts: Array[int] = [1]
	requested_counts.append(4 if threaded else 1)
	for wave: bool in [false,true]:
		var prefix: String = "Wave" if wave else "Current"
		var first: Dictionary = await _sample(tree, requested_counts[0], wave, trace, prefix+"-1")
		report.samples.append(first)
		_phase(trace, prefix+"-1", "sample-return", int(first.get("ticks",0)), {"ok":first.get("ok",false)})
		var second: Dictionary = await _sample(tree, requested_counts[1], wave, trace, prefix+"-2")
		report.samples.append(second)
		_phase(trace, prefix+"-2", "sample-return", int(second.get("ticks",0)), {"ok":second.get("ok",false)})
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
		report["material_sample"] = await _material_sample(tree, trace, material_batch)
		_phase(trace, "botanical", "sample-return", int(report.material_sample.get("completed",0)), {"ok":report.material_sample.get("ok",false)})
		_check(report, bool(report.material_sample.get("ok",false)), "Expanded native material paint, botanical growth and saved-start replacement")
	_phase(trace, "probe", "rapier-enter")
	report["rapier"] = Capabilities.rapier_probe()
	_check(report, bool(report.rapier.get("ok",false)), "Isolated Rapier manual-step and CCD capability")
	report.ok = report.failures.is_empty()
	_phase(trace, "probe", "terminal-report-ready", 0, {"ok":report.ok})
	report["phase_trace"] = trace.duplicate(true)
	report.terminal = true
	return report
