extends "res://tests/test_physical_usables_runtime.gd"
## Supplemental CPU copy control using the original real-native fixture helpers.
## No native solver tick, rendered frame or full-application FPS is measured.

const BLOCKS := 12
const COPIES_PER_BLOCK := 64
var copy_rows: Array = []
var fixture_rows: Array = []

func digest_value(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()

func measured_call(operation: String) -> Dictionary:
	if operation == "snapshot":
		return runtime.snapshot()
	if runtime.has_method("advance"):
		runtime.call("advance",1.0 / 60.0, world, frame, [])
		return {}
	# Literal cb372 baseline worker behavior: advance, construct and discard
	# the returned snapshot. Existing step() semantics are unchanged.
	runtime.call("step",1.0 / 60.0, world, frame, [])
	return {}

func probe_fixture(label: String, owners: Array) -> void:
	_reset(12)
	frame.actors.clear()
	for index: int in owners.size():
		var owner := int(owners[index])
		frame.actors.append(_actor(12, owner, Vector2(100.5 + index * 40.0,100.5),owner+1))
	_masks()
	var requests: Array = []
	for owner: int in owners:
		requests.append(_request("use",owner))
	var launched: Dictionary = _step(requests)
	_check(str(launched.last_error).is_empty() and launched.actors.size() == owners.size()
		and launched.projectiles.size() == owners.size() and launched.receipts.size() == owners.size(),
		"copy control original real-native launch "+label)
	for receipt: Dictionary in launched.receipts:
		_check(bool(receipt.accepted),"copy control original admitted receipt "+label)
	if failures: return
	# Keep actual projectiles/receipts/actor observation payloads, then use the
	# original suspended-frame authority so repeated calls do no physical work.
	frame.suspended = true
	runtime.step(1.0 / 60.0, world, frame, [])
	var baseline: Dictionary = runtime.snapshot()
	var expected := digest_value(baseline)
	var native_revision: int = world.get_revision()
	var returned: Dictionary = runtime.snapshot()
	_check(returned == baseline,"copy control repeat snapshot identity "+label)
	if not returned.actors.is_empty():
		returned.actors[0].charge = -12345.0
		returned.actors[0]["consumer_marker"] = {"nested":[1,2,3]}
	returned.projectiles.clear()
	if not returned.receipts.is_empty():
		returned.receipts[0].accepted = false
		returned.receipts[0]["consumer_marker"] = {"nested":[4,5]}
	_check(runtime.snapshot() == baseline,"copy control consumer cannot mutate owner "+label)
	if failures: return
	var start_rows := copy_rows.size()
	for operation: String in ["snapshot","worker_advance"]:
		for _warmup: int in range(16):
			measured_call(operation)
		_check(runtime.snapshot() == baseline,"copy control warmup has no state changes "+label+" "+operation)
		for block: int in range(BLOCKS):
			var observed_actor_rows := 0
			var last: Dictionary = {}
			var began := Time.get_ticks_usec()
			for _iteration: int in range(COPIES_PER_BLOCK):
				last = measured_call(operation)
				if operation == "snapshot":
					observed_actor_rows += int(last.actor_count)
			var ended := Time.get_ticks_usec()
			var elapsed := ended-began
			if operation == "snapshot":
				_check(last == baseline and observed_actor_rows == owners.size()*COPIES_PER_BLOCK,
					"copy control snapshot population unchanged "+label)
			var after: Dictionary = runtime.snapshot()
			_check(after == baseline and world.get_revision() == native_revision,
				"copy control owner/native revision unchanged "+label+" "+operation)
			copy_rows.append({"fixture":label,"operation":operation,"block":block,
				"iterations":COPIES_PER_BLOCK,"elapsed_usec":elapsed,
				"started_usec":began,"ended_usec":ended,
				"actor_rows":owners.size(),"expected_internal_actor_slots":int(owners.back())+1,
				"slot_count_scope":"inferred from the unchanged source first-frame allocation; not introspected",
				"state_sha256":digest_value(after),"native_revision":native_revision})
			if failures: return
	fixture_rows.append({"fixture":label,"owners":owners,"state_sha256":expected,
		"initial_snapshot":baseline,"native_revision":native_revision,
		"raw_blocks":copy_rows.size()-start_rows,"native_solver_ticks_in_timed_window":0})

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("USABLE007_COPY requires genuine CyberNativeCellWorld")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	probe_fixture("one",[0])
	if not failures: probe_fixture("eight",[0,1,2,3,4,5,6,7])
	if not failures: probe_fixture("sparse_high_ids",[0,63,64,127,255,4095])
	var output := OS.get_environment("CYBERSAND_007_COPY_OUTPUT")
	_check(not output.is_empty(),"copy control output path supplied")
	var native_library := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"cybersand007.usable-copy-control.v1","checks":checks,"failures":failures,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"os":OS.get_name(),
		"engine":Engine.get_version_info(),"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_library),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"original_fixture_sha256":FileAccess.get_sha256("res://tests/test_physical_usables_runtime.gd"),
		"usable_source_sha256":FileAccess.get_sha256("res://scripts/usable_runtime.gd"),
		"physical_source_sha256":FileAccess.get_sha256("res://scripts/physical_usable_runtime.gd"),
		"worker_source_sha256":FileAccess.get_sha256("res://scripts/simulation_worker.gd"),
		"advance_without_snapshot_available":runtime.has_method("advance"),
		"blocks_per_operation":BLOCKS,"iterations_per_block":COPIES_PER_BLOCK,
		"fixtures":fixture_rows,"raw_blocks":copy_rows,
		"physical_gpu_acceptance":false,"full_application_performance":false,
		"state_identity_scope":"Complete detached physical-usable owner snapshot plus native revision; not a native-cell physical hash",
		"scope":"Read/copy and suspended physical-owner advance only, using actual original native fixture state. Original native solver receives no timed tick. Wrapper/dictionary overhead is included. Same-host ABBA and equal fixture hashes required before comparing CPU copy cost."}
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file == null:
			_check(false,"copy control cannot open evidence output")
		else:
			file.store_string(JSON.stringify(result))
			file.close()
	print("USABLE007_COPY ",JSON.stringify({"checks":checks,"failures":failures,
		"fixtures":fixture_rows.size(),"raw_blocks":copy_rows.size()}))
	quit(1 if failures else 0)
