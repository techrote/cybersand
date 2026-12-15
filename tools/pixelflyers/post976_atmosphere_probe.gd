extends SceneTree

## Isolated source-equivalence and cost witness. Aircraft gameplay is a separate gate.
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const ReferenceAir = preload("res://reference_atmosphere.gd")
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var measurements: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("ATMOSPHERE_RECOVERY: " + message)

func exact_donor_outputs() -> void:
	var tested: int = 0
	var current = Air.new()
	var reference = ReferenceAir.new()
	for preset: String in ["clear", "crosswind", "gusts", "thermals", "storm", "shear", "lab_gust_damage", "mountain_wave"]:
		var config: Dictionary = Air.preset(preset)
		check(current.configure(config) and reference.configure(config), preset + " accepted by both sources")
		for index: int in 1024:
			# Repeated semantic times cover COM/surface query reuse. The second
			# half deliberately walks backwards through the same clock epochs.
			var group: int = index / 16
			var seconds: float = float(group if group < 32 else 63 - group) * DT
			var point := Vector2(float((index * 509) % 8192), float((index * 97) % 1280) - 128.0)
			var a: Dictionary = current.sample(point, seconds)
			var b: Dictionary = reference.sample(point, seconds)
			a.erase("sample_usec")
			b.erase("sample_usec")
			check(a == b, preset + " physical sample exact at " + str(index))
			check(current.velocity(point, seconds) == Vector2(b.wind), preset + " transport velocity equals full mechanical sample")
			tested += 1
		# Retuning at the identical clock must invalidate the cached phase.
		config.seed = 4121
		config.wind = [-23.0, 7.0]
		check(current.configure(config) and reference.configure(config), preset + " retune accepted")
		var changed: Dictionary = current.sample(Vector2(1024, 256), 0.0)
		var expected: Dictionary = reference.sample(Vector2(1024, 256), 0.0)
		changed.erase("sample_usec")
		expected.erase("sample_usec")
		check(changed == expected, preset + " same-time retune matches original source")
	measurements.exact_reference_queries = tested

func controlled_fields() -> void:
	var field = Air.new()
	check(field.configure(Air.preset("clear")), "calm field configures")
	for point: Vector2 in [Vector2.ZERO, Vector2(400, 400), Vector2(8192, 1024), Vector2(200, -64)]:
		check(field.sample(point, 0.0).wind == Vector2.ZERO, "calm-air comparison has exactly zero ambient velocity")
	check(field.configure(Air.preset("thermals")), "thermal field configures")
	check(field.sample(Vector2(4096, 563.2), 1.0).wind.y < -74.0, "thermal centre supplies upward ambient flow")
	check(field.sample(Vector2(0, 563.2), 1.0).wind.y == 0.0, "compact thermal has no outside vertical contribution")
	check(field.configure(Air.preset("gusts")), "gust field configures")
	check(Vector2(field.sample(Vector2(500, 500), 0.0).wind).distance_to(field.sample(Vector2(500, 500), 2.0).wind) > 5.0, "gust has meaningful temporal variation")
	check(Vector2(field.sample(Vector2(500, 500), 2.0).wind) != Vector2(field.sample(Vector2(580, 540), 2.0).wind), "turbulence varies spatially")
	var retained: Dictionary = field.configuration()
	check(not field.configure({"wind": [INF, 0.0]}), "nonfinite wind refused")
	check(field.configuration() == retained, "invalid retune preserves accepted field")
	check(not bool(field.sample(Vector2(NAN, 0), 0.0).valid), "invalid coordinate refused")

func summary(values: Array[int]) -> Dictionary:
	values.sort()
	var total: int = 0
	for value: int in values: total += value
	return {"count": values.size(), "mean_usec": float(total) / values.size(),
		"p50_usec": values[values.size() / 2], "p95_usec": values[floori(values.size() * 0.95)],
		"p99_usec": values[floori(values.size() * 0.99)], "max_usec": values.back()}

func measure_profile(preset: String, population: int, transport: bool) -> Dictionary:
	var weather = Runtime.new()
	var config: Dictionary = Air.preset(preset)
	config["transport"] = {"enabled": transport}
	check(weather.configure(config, Vector2(8192, 1024), Vector2(600, 400)), "performance profile configures")
	var updates: Array[int] = []
	var queries: Array[int] = []
	var checksum: float = 0.0
	for step: int in 360:
		var focus := Vector2(600.0 + step * 2.0, 400.0 + 35.0 * sin(float(step) * 0.03))
		var start: int = Time.get_ticks_usec()
		var receipt: Dictionary = weather.advance(DT, focus)
		var update_usec: int = Time.get_ticks_usec() - start
		check(bool(receipt.accepted), "bounded moving profile advances")
		start = Time.get_ticks_usec()
		for aircraft: int in population:
			for surface: int in 9:
				var point: Vector2 = focus + Vector2(aircraft * 80.0 + (surface - 4) * 4.0, (aircraft % 4) * 24.0)
				var sample: Dictionary = weather.sample(point)
				checksum += float(sample.density) + Vector2(sample.wind).length_squared()
		var query_usec: int = Time.get_ticks_usec() - start
		if step >= 60:
			updates.append(update_usec)
			queries.append(query_usec)
	var diagnostics: Dictionary = weather.diagnostics()
	return {"preset": preset, "aircraft_consumers": population, "samples_per_aircraft": 9,
		"transport_enabled": transport, "measured_host_steps": updates.size(), "warmup_host_steps": 60,
		"host_delta_seconds": DT, "update": summary(updates), "air_query_batch": summary(queries),
		"finite_checksum": is_finite(checksum), "cloud_cells": diagnostics.clouds.cell_capacity,
		"particle_capacity": diagnostics.plumes.capacity, "particle_count": diagnostics.plumes.particle_count,
		"packed_buffer_bytes": int(diagnostics.clouds.scalar_buffer_bytes) + int(diagnostics.plumes.packed_pool_bytes) + int(diagnostics.cache.packed_bytes),
		"native_material_writes": diagnostics.native_material_writes,
		"scope": "Atmosphere only; excludes aircraft forces, native cells, mechanics, render FPS and process overhead."}

func run() -> void:
	exact_donor_outputs()
	controlled_fields()
	var profiles: Array[Dictionary] = []
	for preset: String in ["clear", "gusts", "storm_corridor"]:
		for population: int in [1, 4, 16]:
			profiles.append(measure_profile(preset, population, false))
	profiles.append(measure_profile("storm_corridor", 4, true))
	measurements.profiles = profiles
	print("PIXELFLYERS_POST976_ATMOSPHERE_RESULT " + JSON.stringify({"checks": checks,
		"failures": failures, "measurements": measurements, "engine": Engine.get_version_info()}))
	quit(0 if failures.is_empty() else 1)
