extends SceneTree

const Plumes = preload("res://scripts/atmosphere_lab/plume_field.gd")
var checks := 0
var failures: Array[String] = []
var _callback_count := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("PLUME_FAILURE: " + message)


func _source(kind: String = "smoke", id: String = "source") -> Dictionary:
	return {"id": id, "kind": kind, "position": Vector2.ZERO}


func _zero(_position: Vector2, _tick: int) -> Vector2:
	return Vector2.ZERO


func _wind(_position: Vector2, _tick: int) -> Vector2:
	return Vector2(30.0, 0.0)


func _bad(_position: Vector2, _tick: int) -> Vector2:
	return Vector2(NAN, 0.0)


func _huge(_position: Vector2, _tick: int) -> Vector2:
	return Vector2(1000000.0, 0.0)


func _second_bad(_position: Vector2, _tick: int) -> Vector2:
	_callback_count += 1
	return Vector2(NAN, 0.0) if _callback_count == 2 else Vector2(30, 0)


func _run() -> void:
	_test_admission()
	_test_transport()
	_test_sources_and_capacity()
	_test_visibility()
	_test_determinism_and_streaming()
	print("ATMOSPHERE_TEST: " + JSON.stringify({"suite": "plumes", "checks": checks,
		"failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)


func _test_admission() -> void:
	var field = Plumes.new()
	check(field.configuration() == Plumes.default_config(), "default configuration is exact")
	check(field.diagnostics().packed_pool_bytes == 1024 * 53, "packed pool accounting includes wind scratch and 64-bit identities")
	check(field.emit(_source(), 0), "valid burst admitted at initial tick")
	var state: Array = field.snapshot_particles()
	for invalid: Dictionary in [{"capacity": 2049}, {"max_sources": 65}, {"seed": -1},
		{"capacity": 2.5}, {"active_extent": [NAN, 100]}, {"active_extent": [10, 100]}, {"unknown": 1}]:
		check(not field.configure(invalid), "invalid config refused: " + str(invalid))
		check(field.snapshot_particles() == state, "invalid config preserves live particles")
	var invalid_values: Array = [["position", [INF, 0]], ["position", [0]], ["radius", 0],
		["heat", NAN], ["rate", 121], ["amount", 0], ["burst", 129], ["lifetime_ticks", 0],
		["puff_lifetime_ticks", 2.3], ["kind", "native_smoke"], ["id", ""], ["unknown", true],
		["velocity", Vector2(2000, 0)]]
	for pair: Array in invalid_values:
		var source: Dictionary = _source()
		source[pair[0]] = pair[1]
		check(not field.emit(source, 0), "invalid source refused: " + str(pair[0]))
		check(field.snapshot_particles() == state, "invalid source leaves burst state unchanged")
	check(not field.emit(_source(), 1), "future source tick refused")
	check(not field.advance(_zero, 2), "skipped tick refused")
	check(not field.advance(Callable(), 1), "invalid callback refused")
	check(not field.advance(_bad, 1), "non-finite wind refused")
	check(field.snapshot_particles() == state and field.diagnostics().tick == 0,
		"bad callback cannot partially advance particles or tick")
	check(field.advance(_zero, 1), "same next tick can recover after bad callback")
	check(not field.advance(_zero, 1), "duplicate tick refused")
	check(not field.sample(Vector2(INF, 0)).valid, "invalid sample is explicitly invalid")
	check(field.transmittance(Vector2(NAN, 0), Vector2.ZERO) == 0.0, "invalid visibility query fails closed")
	var old_focus: Vector2 = field.diagnostics().focus
	field.focus(Vector2(NAN, 0))
	check(field.diagnostics().focus == old_focus, "invalid focus preserves residency")
	state = field.snapshot_particles()
	var copied: Array = field.snapshot_particles()
	copied[0].position = Vector2(999, 999)
	check(field.snapshot_particles() == state, "particle snapshot mutation cannot alter owner state")
	var copied_config: Dictionary = field.configuration()
	copied_config.capacity = 2
	check(field.configuration().capacity == 1024, "configuration snapshot is owned copy")
	field.configure({})
	var several := _source()
	several.burst = 3
	field.emit(several, 0)
	state = field.snapshot_particles()
	_callback_count = 0
	check(not field.advance(_second_bad, 1), "failure on second callback is refused")
	check(_callback_count == 2 and field.snapshot_particles() == state and field.diagnostics().tick == 0,
		"a later bad sample leaves earlier sampled particles and clock unchanged")


func _test_transport() -> void:
	var field = Plumes.new()
	var source := _source()
	source.radius = 10.0
	source.heat = 2.0
	check(field.emit(source, 0), "hot smoke source admitted")
	var initial: Dictionary = field.snapshot_particles()[0]
	var center: Vector2 = initial.position
	check(is_equal_approx(field.sample(center).smoke, 1.0), "amount defines initial center density")
	check(is_equal_approx(field.sample(center).heat, 2.0), "heat source is locally queryable")
	check(field.sample(center + Vector2(11, 0)).smoke == 0.0, "puff has finite support")
	for tick: int in range(1, 31):
		check(field.advance(_wind, tick), "hot smoke sequential update")
	var after: Dictionary = field.snapshot_particles()[0]
	check(absf(after.position.x - center.x - 30.0) < 0.0002, "smoke advects by actual shared wind")
	check(after.position.y < center.y - 50.0, "heat drives rising smoke")
	check(after.radius > initial.radius and after.density < initial.density, "diffusion expands and dilutes smoke")
	check(after.mass < initial.mass and after.heat < initial.heat, "smoke mass proxy decays and heat cools")
	var dust = Plumes.new()
	check(dust.emit(_source("dust"), 0), "dust admitted")
	var dust_start: Vector2 = dust.snapshot_particles()[0].position
	for tick: int in range(1, 31):
		dust.advance(_wind, tick)
	var dust_end: Vector2 = dust.snapshot_particles()[0].position
	check(absf(dust_end.x - dust_start.x - 30.0) < 0.0002 and absf(dust_end.y - dust_start.y - 8.0) < 0.0002,
		"dust follows wind and explicit settling proxy")
	var short_lived = Plumes.new()
	source = _source("exhaust")
	source.puff_lifetime_ticks = 3
	check(short_lived.emit(source, 0), "short exhaust admitted")
	for tick: int in range(1, 4):
		short_lived.advance(_zero, tick)
	check(short_lived.diagnostics().particle_count == 0 and short_lived.diagnostics().retired_age == 1,
		"exhaust expires at its declared age without accumulation")
	var clamp_probe = Plumes.new()
	clamp_probe.emit(_source(), 0)
	var clamp_start: Vector2 = clamp_probe.snapshot_particles()[0].position
	check(clamp_probe.advance(_huge, 1), "finite extreme callback bounded")
	check(clamp_probe.snapshot_particles()[0].position.distance_to(clamp_start) <= Plumes.MAX_WIND * Plumes.DT + 0.001,
		"extreme wind cannot produce unbounded particle motion")
	check(clamp_probe.diagnostics().wind_clamped == 1, "wind limiting is explicit in diagnostics")


func _test_sources_and_capacity() -> void:
	var field = Plumes.new()
	field.configure({"capacity": 8, "max_sources": 1})
	var source := _source()
	source.rate = 30.0
	source.lifetime_ticks = 10
	source.puff_lifetime_ticks = 30
	check(field.emit(source, 0), "persistent finite source admitted")
	check(not field.emit(source, 0), "duplicate persistent identity refused")
	var second: Dictionary = source.duplicate(true)
	second.id = "second"
	check(not field.emit(second, 0), "source cap enforced before mutation")
	for tick: int in range(1, 12):
		check(field.advance(_zero, tick), "persistent emission advances")
	var stats: Dictionary = field.diagnostics()
	check(stats.particle_count == 8 and stats.emitted == 8 and stats.dropped_capacity == 2,
		"persistent overflow is counted exactly and pool stays bounded")
	check(stats.source_count == 0 and stats.sources_expired == 1, "finite source retires without ongoing engine state")
	for tick: int in range(12, 80):
		field.advance(_zero, tick)
	check(field.diagnostics().particle_count == 0 and field.diagnostics().emitted == 8,
		"overflow emission never backlogs after space becomes available")
	field.configure({"capacity": 2})
	source = _source()
	source.burst = 3
	source.rate = 30.0
	check(not field.emit(source, 0), "overcapacity burst refused atomically")
	check(field.diagnostics().particle_count == 0 and field.diagnostics().source_count == 0,
		"refused burst does not leave registered persistent source")
	field.configure({})
	source = _source()
	source.rate = 1.5
	source.lifetime_ticks = 60
	field.emit(source, 0)
	for tick: int in range(1, 62):
		field.advance(_zero, tick)
	check(field.diagnostics().emitted == 3, "fractional rate emits exact count over two seconds")
	field.configure({})
	field.emit({"id": "a", "kind": "smoke", "position": Vector2.ZERO, "rate": 30.0}, 0)
	check(field.stop_source("a"), "registered source can stop")
	field.advance(_zero, 1)
	check(field.diagnostics().emitted == 0, "stopped source cannot emit")
	field.configure({"capacity": 2048, "max_sources": 64})
	for index: int in 64:
		source = _source("smoke", "source-%02d" % index)
		source.rate = 120.0
		source.lifetime_ticks = 9
		check(field.emit(source, 0), "maximum registry source admitted")
	for tick: int in range(1, 10):
		field.advance(_zero, tick)
	check(field.diagnostics().particle_count == 2048 and field.diagnostics().dropped_capacity == 256,
		"full 64-source load respects hard 2048 particle bound")
	check(field.diagnostics().source_count == 0 and field.diagnostics().sources_expired == 64,
		"all sources retire on their final declared emitting tick")


func _test_visibility() -> void:
	var field = Plumes.new()
	var source := _source()
	source.radius = 10.0
	field.emit(source, 0)
	var center: Vector2 = field.snapshot_particles()[0].position
	var start := center + Vector2(-20, 0)
	var end := center + Vector2(20, 0)
	var expected := exp(-0.0225 * 10.0 * 16.0 / 15.0)
	check(absf(field.transmittance(start, end) - expected) < 0.000001, "analytic central chord optical depth matches independent closed form")
	check(absf(field.transmittance(start, end) - field.transmittance(end, start)) < 0.000001,
		"visibility is symmetric under segment reversal")
	check(field.transmittance(center, center) == 1.0, "zero-length sightline has no attenuation")
	check(field.transmittance(center + Vector2(-20, 12), center + Vector2(20, 12)) == 1.0,
		"sightline outside finite support remains clear")
	var lower := center + Vector2(-5, 3)
	var upper := center + Vector2(8, 3)
	var samples := 4096
	var numeric_tau := 0.0
	var dx := lower.distance_to(upper) / samples
	for index: int in samples:
		var point := lower.lerp(upper, (index + 0.5) / samples)
		numeric_tau += float(field.sample(point).extinction) * dx
	check(absf(field.transmittance(lower, upper) - exp(-numeric_tau)) < 0.000001,
		"partial off-axis chord matches independent numerical quadrature")
	check(field.transmittance(center + Vector2(-4000, 0), center + Vector2(4000, 0)) < 0.9,
		"long sightline still detects thin plume without sparse ray misses")
	var clean = Plumes.new()
	source = _source("clean_exhaust")
	source.heat = 2.0
	clean.emit(source, 0)
	center = clean.snapshot_particles()[0].position
	check(clean.sample(center).heat > 1.9 and clean.sample(center).extinction == 0.0,
		"clean exhaust exposes heat without false smoke opacity")
	check(clean.transmittance(center - Vector2(100, 0), center + Vector2(100, 0)) == 1.0,
		"clean exhaust remains optically transparent")


func _test_determinism_and_streaming() -> void:
	var left = Plumes.new()
	var right = Plumes.new()
	var source := _source("ash")
	source.rate = 24.0
	source.heat = 1.0
	source.lifetime_ticks = 180
	left.configure({"seed": 1234, "capacity": 128})
	right.configure({"seed": 1234, "capacity": 128})
	left.emit(source, 0)
	right.emit(source, 0)
	for tick: int in range(1, 901):
		left.advance(_wind, tick)
		# Unrelated presentation/diagnostic queries must not change the timeline.
		right.sample(Vector2(tick % 100, 0))
		right.transmittance(Vector2.ZERO, Vector2(100, 20))
		right.advance(_wind, tick)
		if tick % 150 == 0:
			check(left.snapshot_particles() == right.snapshot_particles(), "seeded plume state repeats independently of diagnostic cadence")
	check(left.diagnostics().emitted == 128 and left.diagnostics().dropped_capacity == 16 and left.diagnostics().particle_count <= 128,
		"long fixed-step run has bounded and exact source emission")
	var differently_seeded = Plumes.new()
	differently_seeded.configure({"seed": 5})
	differently_seeded.emit(_source(), 0)
	left.configure({"seed": 6})
	left.emit(_source(), 0)
	check(left.snapshot_particles()[0].position != differently_seeded.snapshot_particles()[0].position,
		"seed changes aperture placement coherently")
	var streamed = Plumes.new()
	streamed.configure({"active_extent": Vector2(512, 512), "capacity": 64})
	source = _source()
	source.rate = 30.0
	source.lifetime_ticks = 120
	streamed.emit(source, 0)
	for tick: int in range(1, 31):
		streamed.advance(_zero, tick)
	check(streamed.diagnostics().particle_count == 30, "local source produces resident puffs")
	streamed.focus(Vector2(8192, 0))
	check(streamed.diagnostics().particle_count == 0 and streamed.diagnostics().retired_outside == 30,
		"high-speed focus jump immediately retires distant plume state")
	for tick: int in range(31, 91):
		streamed.advance(_zero, tick)
	check(streamed.diagnostics().suppressed_outside == 60, "inactive source emission is explicitly counted")
	streamed.focus(Vector2.ZERO)
	streamed.advance(_zero, 91)
	check(streamed.diagnostics().particle_count == 1, "returning camera receives current emission without distant catch-up")
	streamed.focus(Vector2(8192, 0))
	check(not streamed.emit(_source("dust", "distant-burst"), 91), "off-window burst has explicit refusal")
	check(streamed.diagnostics().native_material_writes == 0, "plume layer claims no native material authority")
