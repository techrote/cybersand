extends SceneTree

const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
const VelocityGrid = preload("res://scripts/atmosphere_lab/velocity_grid.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Dictionary = {}
var benchmark_ticks: int = 300


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--benchmark-ticks="):
			var value: String = argument.trim_prefix("--benchmark-ticks=")
			if not value.is_valid_int() or int(value) < 30 or int(value) > 900:
				check(false, "benchmark-ticks must be an integer in 30..900")
			else:
				benchmark_ticks = int(value)
	var workloads: Array[Dictionary] = []
	for spec: Dictionary in [
		{"id": "default", "cells_x": 32, "puffs": 1024, "mode": "cached"},
		{"id": "double_cells", "cells_x": 64, "puffs": 1024, "mode": "cached"},
		{"id": "double_puffs", "cells_x": 32, "puffs": 2048, "mode": "cached"},
		{"id": "double_both", "cells_x": 64, "puffs": 2048, "mode": "cached"},
		{"id": "analytic_control", "cells_x": 32, "puffs": 1024, "mode": "analytic"}]:
		workloads.append(_workload(spec))
	receipts.workloads = workloads
	receipts.query_and_cache_comparison = _query_comparison()
	receipts.environment = {"engine": Engine.get_version_info().string, "os": OS.get_name(),
		"architecture": Engine.get_architecture_name(), "rendering_measured": false,
		"physical_owner_hardware_measured": false,
		"timing_policy": "Advisory wall-time receipts; correctness gates cover execution, capacities and finite values, not machine-specific speed.",
		"percentiles": "nearest rank over individual semantic update calls; each third tick also updates clouds and cache"}
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "performance", "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "receipts": receipts}))
	quit(0 if failures.is_empty() else 1)


func wind_fixture() -> Dictionary:
	var value: Dictionary = Wind.default_config()
	value.seed = 19840722
	value.prevailing = [14.0, 0.0]
	value.shear = [3.0, 0.0]
	value.turbulence = 8.0
	value.turbulence_scale = 192.0
	value.primitives = [
		Wind.make_primitive("thermal", Vector2(920, 580), Vector2(280, 380), 28.0, "warm-column"),
		Wind.make_primitive("downdraft", Vector2(1260, 500), Vector2(220, 300), 22.0, "descending"),
		Wind.make_primitive("vortex", Vector2(1024, 400), Vector2(330, 270), 30.0, "eddy"),
		Wind.make_primitive("canopy", Vector2(1100, 830), Vector2(400, 100), 25.0, "canopy")]
	return value


func _workload(spec: Dictionary) -> Dictionary:
	var config: Dictionary = {"focus": Vector2(1024, 512), "velocity_mode": spec.mode,
		"wind": wind_fixture(), "clouds": {"seed": 19840722, "grid_width": spec.cells_x,
			"grid_height": 20, "background_cloud": 0.12, "ambient_humidity": 0.45},
		"plumes": {"seed": 19840722, "capacity": spec.puffs}}
	var world = World.new()
	var start: int = Time.get_ticks_usec()
	var configured: bool = world.configure(config)
	check(configured, "workload configuration: " + str(spec.id) + " " + world.last_error)
	if not configured: return {"id": spec.id, "configured": false, "reason": world.last_error}
	var setup_usec: int = Time.get_ticks_usec() - start
	var emitted: bool = true
	var burst_count: int = int(spec.puffs) / 64
	for index: int in burst_count:
		var point := Vector2(1024 + float(index % 4) * 70.0 - 105.0, 512 + float((index / 4) % 4) * 55.0 - 82.5)
		emitted = world.emit({"id": "load-" + str(index), "kind": "smoke", "position": point,
			"burst": 64, "puff_lifetime_ticks": 3600, "radius": 5.0, "heat": 0.0, "amount": 0.3}).accepted and emitted
	check(emitted and world.plumes.diagnostics().particle_count == int(spec.puffs), "fixed puff population loaded: " + str(spec.id))
	var advance_ok: bool = true
	for step: int in 30:
		if not world.advance():
			advance_ok = false
			break
	var before: Dictionary = world.diagnostics()
	var times: Array[float] = []
	var cloud_times: Array[float] = []
	var puff_times: Array[float] = []
	var max_puffs: int = int(before.plumes.particle_count)
	var min_puffs: int = max_puffs
	for step: int in benchmark_ticks:
		start = Time.get_ticks_usec()
		if not world.advance():
			advance_ok = false
			break
		var elapsed: float = float(Time.get_ticks_usec() - start)
		times.append(elapsed)
		if world.tick % 3 == 0: cloud_times.append(elapsed)
		else: puff_times.append(elapsed)
		if step % 30 == 0:
			var count: int = int(world.plumes.diagnostics().particle_count)
			max_puffs = maxi(max_puffs, count)
			min_puffs = mini(min_puffs, count)
	var after: Dictionary = world.diagnostics()
	check(advance_ok and world.tick == 30 + benchmark_ticks and not world.quarantined,
		"fixed workload completes all semantic ticks: " + str(spec.id) + " " + world.last_error)
	check(after.clouds.active_cells == int(spec.cells_x) * 20 and after.plumes.capacity == int(spec.puffs),
		"fixed workload retains requested cloud/puff capacities: " + str(spec.id))
	check(after.clouds.scalar_buffer_bytes == before.clouds.scalar_buffer_bytes and after.plumes.packed_pool_bytes == before.plumes.packed_pool_bytes,
		"fixed workload does not grow packed payload buffers: " + str(spec.id))
	check(after.plumes.particle_count == int(spec.puffs) and min_puffs == int(spec.puffs) and after.plumes.dropped_capacity == 0,
		"fixed workload keeps its entire admitted puff population: " + str(spec.id))
	var sample: Dictionary = world.sample(Vector2(1024, 512))
	check(sample.valid and sample.velocity.is_finite() and is_finite(float(sample.cloud_density)) and is_finite(float(sample.extinction)),
		"fixed workload final sample is finite: " + str(spec.id))
	var measured: Dictionary = timing(times)
	return {"id": spec.id, "velocity_mode": spec.mode, "configured": true,
		"warmup_ticks": 30, "measured_ticks": times.size(), "setup_usec": setup_usec,
		"update_usec": measured, "cloud_and_puff_update_usec": timing(cloud_times),
		"puff_only_update_usec": timing(puff_times), "active_cloud_cells": after.clouds.active_cells,
		"admitted_puffs": spec.puffs, "minimum_observed_puffs": min_puffs, "maximum_observed_puffs": max_puffs,
		"final_puffs": after.plumes.particle_count,
		"packed_payload_bytes": int(after.clouds.scalar_buffer_bytes) + int(after.plumes.packed_pool_bytes) + int(after.cache.packed_bytes),
		"scalar_buffer_bytes": after.clouds.scalar_buffer_bytes, "puff_pool_bytes": after.plumes.packed_pool_bytes,
		"cache_bytes": after.cache.packed_bytes, "cache_samples": after.cache.samples,
		"cache_rebuild_peak_extra_bytes": after.cache.packed_bytes,
		"memory_scope": "Steady packed payloads; cache rebuild adds one cache buffer. GDScript dictionaries, source descriptors, snapshots, VM and renderer memory excluded.",
		"measured_direct_field_queries": int(after.wind.query_count) - int(before.wind.query_count),
		"measured_cache_queries": int(after.cache.queries) - int(before.cache.queries),
		"measured_cache_fallback_queries": int(after.cache.outside_queries) - int(before.cache.outside_queries),
		"measured_cache_samples_built": int(after.cache.samples_built) - int(before.cache.samples_built),
		"measured_particle_wind_queries": int(after.plumes.wind_queries) - int(before.plumes.wind_queries),
		"mean_usec_per_admitted_puff": float(measured.get("mean", 0.0)) / float(spec.puffs),
		"timing_is_advisory": true, "native_cell_updates": 0, "rendering_measured": false}


func _query_comparison() -> Array[Dictionary]:
	var wind = Wind.new()
	check(wind.configure(wind_fixture()), "query benchmark representative wind configures")
	var points: Array[Vector2] = []
	for index: int in 2048:
		points.append(Vector2(560.0 + fposmod(float(index) * 29.731, 928.0), 240.0 + fposmod(float(index) * 17.119, 544.0)))
	var output: Array[Dictionary] = []
	for pitch: float in [32.0, 64.0, 128.0]:
		var cache = VelocityGrid.new()
		check(cache.configure(Vector2(1024, 640), pitch, wind.velocity), "cache comparison configures pitch " + str(pitch))
		var rebuild_times: Array[float] = []
		for repeat: int in 5:
			var start: int = Time.get_ticks_usec()
			check(cache.rebuild(Vector2(1024, 512), 300), "cache comparison rebuilds pitch " + str(pitch))
			rebuild_times.append(float(Time.get_ticks_usec() - start))
		var error_by_age: Array[Dictionary] = []
		for age: int in 3:
			var sum_squared: float = 0.0
			var maximum: float = 0.0
			var finite: bool = true
			for point: Vector2 in points:
				var exact: Vector2 = wind.velocity(point, 300 + age)
				var approximate: Vector2 = cache.velocity(point, 300 + age)
				var error: float = exact.distance_to(approximate)
				sum_squared += error * error
				maximum = maxf(maximum, error)
				finite = finite and exact.is_finite() and approximate.is_finite() and is_finite(error)
			check(finite and maximum <= 2.0 * Wind.MAX_VELOCITY + 0.001, "cache error remains finite and inside absolute velocity bounds at pitch/age " + str(pitch) + "/" + str(age))
			error_by_age.append({"cache_age_ticks": age, "queries": points.size(),
				"rms_error_cells_per_second": sqrt(sum_squared / float(points.size())),
				"maximum_error_cells_per_second": maximum})
		var exact_times: Array[float] = []
		var cached_times: Array[float] = []
		var checksum := Vector2.ZERO
		for repeat: int in 5:
			var start: int = Time.get_ticks_usec()
			for point: Vector2 in points: checksum += wind.velocity(point, 300)
			exact_times.append(float(Time.get_ticks_usec() - start) / float(points.size()))
			start = Time.get_ticks_usec()
			for point: Vector2 in points: checksum += cache.velocity(point, 300)
			cached_times.append(float(Time.get_ticks_usec() - start) / float(points.size()))
		check(checksum.is_finite(), "query benchmark checksum remains finite")
		var boundary_jump: float = 0.0
		for index: int in 64:
			var edge: Vector2 = cache.bounds.position + Vector2(cache.bounds.size.x, (float(index) + 0.5) * cache.bounds.size.y / 64.0)
			boundary_jump = maxf(boundary_jump, cache.velocity(edge - Vector2(0.01, 0), 300).distance_to(cache.velocity(edge + Vector2(0.01, 0), 300)))
		output.append({"pitch_cells": pitch, "cache_samples": cache.diagnostics().samples,
			"cache_bytes": cache.diagnostics().packed_bytes, "rebuild_usec": timing(rebuild_times),
			"direct_usec_per_query": timing(exact_times), "cached_usec_per_query": timing(cached_times),
			"queries_per_repeat": points.size(), "repeats": 5,
			"spatial_and_staleness_error": error_by_age,
			"maximum_cache_to_direct_boundary_difference": boundary_jump,
			"checksum": [checksum.x, checksum.y], "timing_is_advisory": true,
			"error_scope": "representative four-source field; no universal interpolation accuracy guarantee; aircraft use direct queries"})
	return output


func timing(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {"count": 0}
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	var total: float = 0.0
	for value: float in values: total += value
	return {"count": values.size(), "mean": total / float(values.size()),
		"p50": ordered[maxi(0, ceili(float(values.size()) * 0.50) - 1)],
		"p95": ordered[maxi(0, ceili(float(values.size()) * 0.95) - 1)], "maximum": ordered[-1]}
