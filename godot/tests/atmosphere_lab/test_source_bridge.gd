extends SceneTree

const Bridge = preload("res://scripts/atmosphere_lab/source_bridge.gd")
const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
var checks: int = 0
var failures: Array[String] = []

class RecordingTarget extends RefCounted:
	var calls: Array[Dictionary] = []
	var response: Dictionary = {"accepted": true, "reason": ""}
	func emit(source: Dictionary) -> Dictionary:
		calls.append(source)
		return response

class UnknownTarget extends RefCounted:
	func emit(_source: Dictionary) -> Variant:
		return "missing admission record"


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func event(kind: String, id: String = "material-event") -> Dictionary:
	return {"version": 1, "id": id, "kind": kind, "position": Vector2(1024, 512),
		"radius": 16.0, "intensity": 0.75, "duration_ticks": 90}


func new_world(extra: Dictionary = {}) -> RefCounted:
	var config: Dictionary = {"wind": {"prevailing": [0.0, 0.0], "shear": [0.0, 0.0], "turbulence": 0.0}}
	config.merge(extra, true)
	var world := World.new()
	check(world.configure(config), "source bridge world configured")
	return world


func run() -> void:
	var expected: Dictionary = {"fire": ["smoke", "thermal"], "evaporation": ["humidity"],
		"spray": ["spray"], "dry_disturbance": ["dust"], "damaged_engine": ["smoke", "exhaust"],
		"clean_engine": ["clean_exhaust"], "canopy_shed": ["dust"]}
	for kind: String in Bridge.KINDS:
		var input: Dictionary = event(kind)
		var original: Dictionary = input.duplicate(true)
		var translated: Dictionary = Bridge.translate(input)
		check(translated.valid and translated.sources.size() <= 2, "bounded translation for " + kind)
		var kinds: Array[String] = []
		for source: Dictionary in translated.sources:
			kinds.append(source.kind)
		check(kinds == expected[kind], "exact source family mapping for " + kind)
		check(Bridge.translate(input) == translated and input == original,
			"deterministic translation leaves input unchanged: " + kind)
		var world: RefCounted = new_world()
		var receipt: Dictionary = Bridge.submit(world, input)
		check(receipt.valid and receipt.accepted and receipt.complete and not receipt.partial,
			"every translated source is admitted by actual component owners: " + kind)
		check(receipt.accepted_count == expected[kind].size() and receipt.unknown_count == 0,
			"per-source admission count for " + kind)
		check(receipt.native_material_writes == 0 and not receipt.rolled_back,
			"adapter claims no native material transfer or rollback")
	var canopy: Dictionary = Bridge.translate(event("canopy_shed"))
	check("no biological seed/spore identity" in canopy.proxy_note, "canopy shedding explicitly remains a dust proxy")
	var hot: Dictionary = Bridge.translate(event("fire"))
	check(hot.sources[0].heat > 0.0 and hot.sources[1].strength > 0.0
		and hot.sources[1].lifetime_ticks == 90, "fire couples heated smoke to finite thermal flow")
	var evaporation: Dictionary = Bridge.translate(event("evaporation"))
	check(absf(evaporation.sources[0].amount - 0.225) < 0.000001,
		"evaporation converts the explicit three-second event window to one bounded proxy dose")
	var maximum: Dictionary = event("spray", "x".repeat(48))
	maximum.intensity = 1.0
	maximum.duration_ticks = 900
	maximum.radius = 64.0
	check(Bridge.translate(maximum).valid and Bridge.translate(maximum).sources[0].amount <= 4.0,
		"maximum scalar event remains inside component capacity without clipping")
	maximum.kind = "fire"
	for source: Dictionary in Bridge.translate(maximum).sources:
		check(source.id.length() <= 64, "derived source identity fits downstream 64-character limit")
	var zero: Dictionary = event("fire")
	zero.intensity = 0.0
	var idle_target := RecordingTarget.new()
	var no_op: Dictionary = Bridge.submit(idle_target, zero)
	check(no_op.valid and no_op.status == "no_op" and no_op.complete and idle_target.calls.is_empty(),
		"zero intensity is an explicit no-op with no target calls")
	var input: Dictionary = event("fire")
	var copy: Dictionary = Bridge.translate(input)
	copy.sources[0].position = Vector2(99, 99)
	copy.sources[1].center[0] = 999.0
	check(input.position == Vector2(1024, 512) and Bridge.translate(input).sources[1].center[0] == 1024.0,
		"mutating returned nested source values cannot affect the input or future translation")
	var recording := RecordingTarget.new()
	var copied_receipt: Dictionary = Bridge.submit(recording, input)
	copied_receipt.receipts[0].target_receipt.accepted = false
	check(recording.response.accepted, "returned target receipts are deep copies")
	check(recording.calls.size() == 2 and recording.calls[0].kind == "smoke" and recording.calls[1].kind == "thermal",
		"submission preserves deterministic smoke-then-thermal order")

	for pair: Array in [["version", 2], ["id", ""], ["id", "x".repeat(49)], ["id", "unsafe id"],
		["id", "path/name"], ["kind", "native-water"], ["position", Vector2(INF, 0)],
		["position", Vector2(NAN, 0)], ["position", Vector2(1000001, 0)], ["position", [0, 0]],
		["radius", 0], ["radius", 65], ["radius", INF], ["intensity", NAN], ["intensity", -0.1],
		["intensity", 1.01], ["duration_ticks", 0], ["duration_ticks", 1], ["duration_ticks", 2.5],
		["duration_ticks", INF], ["duration_ticks", 901], ["unknown", 1]]:
		var invalid: Dictionary = event("fire")
		invalid[pair[0]] = pair[1]
		var target := RecordingTarget.new()
		var refused: Dictionary = Bridge.submit(target, invalid)
		check(not Bridge.translate(invalid).valid and not refused.valid and target.calls.is_empty(),
			"invalid event refused before target mutation: " + str(pair[0]))
	var missing: Dictionary = event("fire")
	missing.erase("duration_ticks")
	check(not Bridge.translate(missing).valid, "duration is required, never invented")
	check(not Bridge.submit(null, event("fire")).valid, "missing event target refused")
	check(not Bridge.submit(RefCounted.new(), event("fire")).valid, "target without admission method refused")
	var unknown: Dictionary = Bridge.submit(UnknownTarget.new(), event("fire"))
	check(unknown.valid and unknown.status == "unknown" and unknown.unknown_count == 2
		and not unknown.complete and unknown.refused_count == 0,
		"missing target acknowledgements remain unknown, never falsely reported as refusals or success")

	var full_wind: RefCounted = new_world()
	for index: int in 32:
		check(full_wind.emit({"id": "occupied-" + str(index), "kind": "thermal", "center": [1024.0, 512.0],
			"radius": [32.0, 64.0], "strength": 1.0, "lifetime_ticks": 90}).accepted,
			"fill actual dynamic wind capacity")
	var partial: Dictionary = Bridge.submit(full_wind, event("fire", "partial-fire"))
	check(partial.valid and partial.partial and not partial.accepted and partial.accepted_count == 1
		and partial.refused_count == 1 and not partial.rolled_back,
		"smoke admitted and thermal refused produces explicit partial-capacity receipt")
	check(partial.receipts[0].target == "plumes" and partial.receipts[0].accepted
		and partial.receipts[1].target == "wind" and not partial.receipts[1].accepted,
		"partial receipt identifies every accepted/refused target")
	check(full_wind.plumes.diagnostics().particle_count == 1 and full_wind.wind.diagnostics().dynamic_sources == 32,
		"successful smoke remains present and wind cap remains enforced without rollback")
	var full_plumes: RefCounted = new_world({"plumes": {"max_sources": 1}})
	full_plumes.emit({"id": "occupied-plume", "kind": "smoke", "position": Vector2(1024, 512), "rate": 1.0})
	var later_success: Dictionary = Bridge.submit(full_plumes, event("fire", "other-fire"))
	check(later_success.partial and not later_success.receipts[0].accepted and later_success.receipts[1].accepted,
		"refusal of first component does not hide a later admitted component")
	var quarantine: RefCounted = new_world()
	quarantine.quarantined = true
	var stopped: Dictionary = Bridge.submit(quarantine, event("fire"))
	check(stopped.valid and stopped.status == "refused" and stopped.accepted_count == 0
		and stopped.refused_count == 2 and not stopped.partial,
		"quarantined host refuses all targets with complete refusal records")

	var batch: Array = []
	for index: int in 16:
		batch.append(event("fire", "batch-" + str(index)))
	var batch_target := RecordingTarget.new()
	var batch_receipt: Dictionary = Bridge.submit_batch(batch_target, batch)
	check(batch_receipt.valid and batch_receipt.complete and batch_receipt.source_count == 32
		and batch_target.calls.size() == 32, "maximum event batch emits at most thirty-two sources")
	batch.append(event("fire", "overflow"))
	var untouched := RecordingTarget.new()
	check(not Bridge.submit_batch(untouched, batch).valid and untouched.calls.is_empty(),
		"oversized batch refused before any target call")
	var duplicate: Array = [event("fire", "same"), event("spray", "same")]
	check(not Bridge.submit_batch(untouched, duplicate).valid and untouched.calls.is_empty(),
		"duplicate event identity within one batch is refused before submission")
	var invalid_batch: Array = [event("fire", "first"), {"kind": "fire"}]
	check(not Bridge.submit_batch(untouched, invalid_batch).valid and untouched.calls.is_empty(),
		"invalid later event cannot cause an unreported earlier submission")
	check(not Bridge.submit_batch(untouched, [false]).valid, "non-dictionary batch entry refused")
	check(Bridge.submit_batch(untouched, []).status == "no_op", "empty batch is explicit no-op")

	var lifetime: RefCounted = new_world()
	Bridge.submit(lifetime, event("fire", "finite-fire"))
	var advanced: bool = true
	var witnessed_lift: bool = false
	for tick: int in range(1, 181):
		advanced = lifetime.advance() and advanced
		if tick == 30:
			witnessed_lift = lifetime.sample(Vector2(1024, 512)).vertical_flow > 20.0
	check(advanced and witnessed_lift, "submitted fire creates measurable local upward air velocity")
	check(lifetime.wind.diagnostics().dynamic_sources == 0 and lifetime.plumes.diagnostics().source_count == 0
		and lifetime.plumes.diagnostics().particle_count == 0,
		"finite event expires its wind, emission source and every emitted puff")
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "source_bridge", "checks": checks,
		"failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)
