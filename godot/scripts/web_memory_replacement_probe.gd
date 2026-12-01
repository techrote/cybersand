extends RefCounted

## Opt-in repeated private native owner replacement. The validated envelope
## fixture retains constructor/adoption/three-tick/render/retirement scopes.
## Capacity after retirement is not a live allocation or physical RSS count.
const Envelope = preload("res://scripts/web_memory_probe.gd")
const Benchmark = preload("res://scripts/worker_benchmark.gd")
const MAX_ROUNDS: int = 6
const MAX_WALL_USEC: int = 600000000
const MEMORY_FIELDS: Array[String] = ["godot_static_bytes","wasm_linear_capacity_bytes","wasm_linear_limit_bytes"]
const SAMPLE_MEMORY_FIELDS: Array[String] = ["before","after_default_constructor",
	"candidate_and_predecessor_live","after_commit","after_native_render_copy","after_retirement"]
const SOURCE_PATHS: Dictionary = {
	"replacement_probe_sha256":"scripts/web_memory_replacement_probe.gd",
	"envelope_probe_sha256":"scripts/web_memory_probe.gd",
	"fixture_sha256":"tests/fixtures/persistent_area_native_fixture.gd",
	"worker_benchmark_sha256":"scripts/worker_benchmark.gd"}


static func source_receipt() -> Dictionary:
	# Normal exports remap .gd into .gdc. The packaged source manifest binds
	# original source bytes; hashing a missing .gd would be an invalid witness.
	var path := "res://web-application-source.json"
	var embedded: bool = FileAccess.file_exists(path)
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if embedded else null
	var inputs: Dictionary = manifest.get("inputs",{}) if manifest is Dictionary else {}
	var result := {"kind":"embedded_application_source_manifest" if embedded else "readable_source_files",
		"manifest_sha256":FileAccess.get_sha256(path) if embedded else null,
		"source_commit":manifest.get("source_commit",null) if manifest is Dictionary else null,
		"files":{},"scope":"Embedded manifest values identify original source bytes, not compiled GDScript bytecode. Readable source projects hash their existing files directly. Missing identities stay null."}
	for key: String in SOURCE_PATHS:
		var source: String = SOURCE_PATHS[key]
		var identity: Variant = inputs.get(source,null) if embedded else \
			FileAccess.get_sha256("res://"+source) if FileAccess.file_exists("res://"+source) else null
		result.files[key] = identity if identity is String and identity.length() == 64 else null
	return result


static func normalize_memory(observation: Dictionary) -> Dictionary:
	var result := {"raw_observation":observation.duplicate(true),
		"scope":"Positive whole-byte observations only. Missing, zero, negative, fractional or non-finite counters are unavailable (null), never zero allocation. Godot tracked bytes exclude native/browser/driver allocations; WASM linear capacity is not physical committed/resident memory or live use."}
	for key: String in MEMORY_FIELDS:
		var raw: Variant = observation.get(key,null)
		var available: bool = (raw is int or raw is float) and is_finite(float(raw)) \
			and float(raw) > 0.0 and float(raw) == floor(float(raw)) and float(raw) <= 9007199254740991.0
		result[key] = int(raw) if available else null
	return result


static func retired_memory_change(first: Dictionary, last: Dictionary) -> Dictionary:
	var result := {"comparison":"last complete round retirement minus first complete round retirement",
		"scope":"Trend only. Godot allocations include intentionally retained sample receipts. Reuse/fragmentation/cache growth remain possible; no leak verdict."}
	var before: Dictionary = normalize_memory(first)
	var after: Dictionary = normalize_memory(last)
	for key: String in MEMORY_FIELDS:
		result[key+"_delta"] = int(after[key])-int(before[key]) \
			if before[key] != null and after[key] != null else null
	return result


static func _memory() -> Dictionary:
	return normalize_memory(Envelope._memory())


static func progress_snapshot(report: Dictionary) -> Dictionary:
	# Bound observer work: publish one newly completed sample, never the growing
	# sample history. The caller owns its copy and cannot mutate the report.
	var result := {"schema":report.schema,"terminal":report.terminal,"ok":report.ok,
		"status":"cancelled" if report.cancelled else ("complete" if report.ok else "failed") if report.terminal else "running",
		"cancelled":report.cancelled,"requested_rounds":report.requested_rounds,
		"completed_samples":report.samples.size(),"progress":report.progress.duplicate(true),
		"failures":report.failures.duplicate(),"source_files":report.source_files.duplicate(),
		"source_identity":report.source_identity.duplicate(true),
		"progress_publication_usec":report.progress_publication_usec,
		"progress_publications":report.progress_publications,
		"largest_sample_wall_usec":report.largest_sample_wall_usec,
		"largest_sample_identity":report.largest_sample_identity.duplicate() if report.largest_sample_identity is Dictionary else null}
	if report.progress.get("phase","") == "sample_complete" and not report.samples.is_empty():
		result["sample"] = report.samples[-1].duplicate(true)
	return result


static func _publish(report: Dictionary, progress: Callable) -> void:
	if not progress.is_valid(): return
	var started: int = Time.get_ticks_usec()
	# No World, bridge or live scene object enters this copied receipt.
	progress.call(progress_snapshot(report))
	report.progress_publication_usec += Time.get_ticks_usec()-started
	report.progress_publications += 1


static func _cancel_requested(cancelled: Callable) -> bool:
	return cancelled.is_valid() and bool(cancelled.call())


static func _finish(report: Dictionary, started: int, progress: Callable) -> Dictionary:
	report["after_all_retired"] = _memory()
	report["wall_usec"] = Time.get_ticks_usec()-started
	report["completed_samples"] = report.samples.size()
	var rounds: int = report.requested_rounds
	report["expected_samples"] = rounds*6 if rounds >= 2 and rounds <= MAX_ROUNDS else 0
	report.ok = report.failures.is_empty() and not report.cancelled and report.completed_samples == report.expected_samples
	report.terminal = true
	report.progress = {"phase":"cancelled" if report.cancelled else "complete"}
	_publish(report,progress)
	return report


static func run(tree: SceneTree, rounds: int = 3, progress: Callable = Callable(),
		cancelled: Callable = Callable()) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var source: Dictionary = source_receipt()
	var report := {"schema":"cybersand-web-memory-replacement-v1", "terminal":false,
		"ok":false,"cancelled":false,"requested_rounds":rounds,"samples":[],"rounds":[],"failures":[],
		"web":OS.has_feature("web"),"threaded":OS.has_feature("threads"),
		"progress":{},"progress_publication_usec":0,"progress_publications":0,
		"largest_sample_wall_usec":0,"largest_sample_identity":null,
		"scope":"Private native Current/Wave owner replacement; no ordinary gameplay or GPU residency claim. WASM capacity is not native live allocation, physically committed/resident bytes or browser RSS. Godot tracked bytes cover only Godot allocations. Retired-capacity growth alone cannot establish a leak.",
		"scheduling_scope":"Cancellation and the 600-second budget are checked between logical samples. Each sample includes three native ticks separated by process-frame yields, and atomic constructor/adoption/render-copy calls. Largest sample wall duration is not maximum uninterrupted browser work. Progress publication cost is separate and cumulative through the previous completed publication.",
		"source_files":source.files,"source_identity":source,
		"before":_memory()}
	# Bounds and early cancellation precede ClassDB worker resolution, all World
	# construction, and any SceneTree access. A null tree is valid for refusals.
	if rounds < 2 or rounds > MAX_ROUNDS:
		report.failures.append("Replacement rounds must be in [2,6]; no native World was constructed.")
		return _finish(report,started,progress)
	if _cancel_requested(cancelled):
		report.cancelled = true
		return _finish(report,started,progress)
	if tree == null:
		report.failures.append("A live SceneTree is required for admitted private samples; no native World was constructed.")
		return _finish(report,started,progress)
	var resolution: Dictionary = Benchmark.worker_resolution(0)
	report["worker_resolution"] = resolution
	if not resolution.get("ok",false):
		report.failures.append("Native Auto worker resolution refused")
		return _finish(report,started,progress)
	for round_index: int in range(rounds):
		var round_started: int = Time.get_ticks_usec()
		var first_sample: int = report.samples.size()
		for wave: bool in [false,true]:
			for side: int in [512,1024,2048]:
				if _cancel_requested(cancelled):
					report.cancelled = true
					break
				if Time.get_ticks_usec()-started >= MAX_WALL_USEC:
					report.failures.append("Finite 600-second budget expired between native samples; remaining samples were not run.")
					break
				report.progress = {"phase":"sample_started","round":round_index,"side":side,"wave":wave}
				_publish(report,progress)
				var sample_started: int = Time.get_ticks_usec()
				var sample: Dictionary = await Envelope._sample(tree,side,wave,int(resolution.resolved_workers))
				sample["sample_wall_usec"] = Time.get_ticks_usec()-sample_started
				sample["round"] = round_index
				sample["temperature"] = "first_pass" if round_index == 0 else "repeated_replacement"
				for key: String in SAMPLE_MEMORY_FIELDS:
					if sample.get(key) is Dictionary: sample[key] = normalize_memory(sample[key])
				if sample.sample_wall_usec > report.largest_sample_wall_usec:
					report.largest_sample_wall_usec = sample.sample_wall_usec
					report.largest_sample_identity = {"round":round_index,"side":side,"wave":wave}
				report.samples.append(sample)
				if not sample.get("ok",false):
					report.failures.append("round %d / %d / %s: %s" % [round_index,side,
						"Wave" if wave else "Current",str(sample.get("error","Unknown refusal"))])
				report.progress = {"phase":"sample_complete","round":round_index,"side":side,"wave":wave}
				_publish(report,progress)
				if not report.failures.is_empty(): break
			if report.cancelled or not report.failures.is_empty(): break
		await tree.process_frame
		report.rounds.append({"round":round_index,"retired":_memory(),
			"complete":report.samples.size()-first_sample == 6 and report.failures.is_empty() and not report.cancelled,
			"completed_samples":report.samples.size()-first_sample,
			"intentionally_retained_sample_receipts":report.samples.size(),
			"round_wall_usec":Time.get_ticks_usec()-round_started})
		report.progress = {"phase":"round_complete","round":round_index}
		_publish(report,progress)
		if report.cancelled or not report.failures.is_empty(): break
	var complete_rounds: Array = report.rounds.filter(func(row: Dictionary) -> bool: return row.complete)
	if complete_rounds.size() >= 2:
		report["retired_memory_change"] = retired_memory_change(complete_rounds[0].retired,complete_rounds[-1].retired)
	await tree.process_frame
	return _finish(report,started,progress)
