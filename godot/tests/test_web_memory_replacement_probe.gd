extends SceneTree

## Guard/receipt qualification only. This also runs in an isolated project with
## no native extension, proving refused/cancelled requests need no native class.
const Probe = preload("res://scripts/web_memory_replacement_probe.gd")
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error("WEB_MEMORY_REPLACEMENT_GUARDS: "+message)


func _run() -> void:
	var identity: Dictionary = Probe.source_receipt()
	check(identity.kind == "readable_source_files","Isolated source qualification declares direct file hashes")
	for key: String in Probe.SOURCE_PATHS:
		check(identity.files[key] == FileAccess.get_sha256("res://"+Probe.SOURCE_PATHS[key]),"Readable source hash matches its exact file: "+key)
	var missing: Dictionary = Probe.normalize_memory({})
	for key: String in Probe.MEMORY_FIELDS:
		check(missing[key] == null,"Missing "+key+" stays unavailable")
	var zero: Dictionary = Probe.normalize_memory({"godot_static_bytes":0,"wasm_linear_capacity_bytes":0})
	check(zero.godot_static_bytes == null and zero.wasm_linear_capacity_bytes == null,"Release/unavailable zero is not live zero-byte allocation")
	check(zero.raw_observation.godot_static_bytes == 0,"Original zero observation remains distinguishable from a missing field")
	var positive: Dictionary = Probe.normalize_memory({"godot_static_bytes":512,"wasm_linear_capacity_bytes":65536.0,
		"wasm_linear_limit_bytes":4294967296})
	check(positive.godot_static_bytes == 512 and positive.wasm_linear_capacity_bytes == 65536 \
		and positive.wasm_linear_limit_bytes == 4294967296,"Observed whole-byte sizes retain exact values")
	for invalid: Variant in [-1,0.25,"65536",NAN,INF,9007199254740992.0]:
		check(Probe.normalize_memory({"godot_static_bytes":invalid}).godot_static_bytes == null,"Invalid/nonfinite/nonintegral counter is unavailable: "+str(invalid))
	var growth: Dictionary = Probe.retired_memory_change({"wasm_linear_capacity_bytes":65536},{"wasm_linear_capacity_bytes":131072})
	check(growth.wasm_linear_capacity_bytes_delta == 65536,"Observed capacity growth remains a signed delta")
	check(growth.godot_static_bytes_delta == null,"Missing tracked allocation is not converted into zero")
	var decline: Dictionary = Probe.retired_memory_change({"godot_static_bytes":512},{"godot_static_bytes":256})
	check(decline.godot_static_bytes_delta == -256,"Two real tracked values can legitimately decline")
	for unavailable: Dictionary in [{},{"godot_static_bytes":null},{"godot_static_bytes":0}]:
		check(Probe.retired_memory_change({"godot_static_bytes":512},unavailable).godot_static_bytes_delta == null,"Unavailable retirement cannot create a false negative delta")
		check(Probe.retired_memory_change(unavailable,{"godot_static_bytes":512}).godot_static_bytes_delta == null,"Unavailable baseline cannot create a false positive delta")
	for rounds: int in [-1,0,1,7]:
		var published: Array[Dictionary] = []
		var progress := func(value: Dictionary) -> void: published.append(value)
		var result: Dictionary = await Probe.run(null,rounds,progress)
		check(result.terminal and not result.ok and result.samples.is_empty(),"Out-of-range request terminates before any sample: "+str(rounds))
		check(not result.has("worker_resolution") and result.expected_samples == 0,"Refusal precedes native ClassDB resolution: "+str(rounds))
		check(published.size() == 1 and published[0].terminal,"Refusal publishes one final original receipt")
		result["caller_mutation"] = true
		check(not published[0].has("caller_mutation"),"Published receipt is copied, not a mutable report alias")
	var no_tree: Dictionary = await Probe.run(null,2)
	check(no_tree.terminal and not no_tree.ok and not no_tree.has("worker_resolution"),"Missing tree refuses before native resolution")
	var cancel: Callable = func() -> bool: return true
	var cancelled: Dictionary = await Probe.run(null,2,Callable(),cancel)
	check(cancelled.terminal and cancelled.cancelled and not cancelled.ok,"Early cancellation is a terminal non-success outcome")
	check(cancelled.samples.is_empty() and not cancelled.has("worker_resolution"),"Early cancellation constructs no private sample and needs no native class")
	check(cancelled.largest_sample_wall_usec == 0 and cancelled.largest_sample_identity == null,"No completed sample does not invent a maximum")
	var witness: Dictionary = no_tree.duplicate(true)
	witness.terminal = false
	witness.samples = [{"ordinal":0,"nested":{"owned":"old"}},{"ordinal":1,"nested":{"owned":"new"}}]
	witness.progress = {"phase":"sample_complete","round":0}
	var published_sample: Dictionary = Probe.progress_snapshot(witness)
	check(published_sample.status == "running" and published_sample.completed_samples == 2,"Progress reports status and completed count without the full history")
	check(not published_sample.has("samples") and published_sample.sample.ordinal == 1,"Only the newly completed sample is published")
	published_sample.sample.nested.owned = "caller mutation"
	published_sample.progress.phase = "caller mutation"
	check(witness.samples[-1].nested.owned == "new" and witness.progress.phase == "sample_complete","Nested sample and progress fields have no report alias")
	for phase: String in ["sample_started","round_complete","complete"]:
		witness.progress.phase = phase
		check(not Probe.progress_snapshot(witness).has("sample"),"Previous sample is not duplicated at boundary "+phase)
	check(Probe.progress_snapshot(cancelled).status == "cancelled","Terminal cancellation remains distinguishable from failure")
	check(Probe.progress_snapshot(no_tree).status == "failed","Terminal refusal remains distinguishable from completion")
	print("WEB_MEMORY_REPLACEMENT_GUARDS "+JSON.stringify({"checks":checks,"failures":failures,
		"native_class_available":ClassDB.class_exists(&"CyberNativeCellWorld"),"engine":Engine.get_version_info(),
		"probe_sha256":FileAccess.get_sha256("res://scripts/web_memory_replacement_probe.gd"),
		"test_sha256":FileAccess.get_sha256("res://tests/test_web_memory_replacement_probe.gd"),
		"scope":"Actual production guard and receipt code; no native memory/endurance or gameplay result"}))
	quit(0 if failures.is_empty() else 1)
