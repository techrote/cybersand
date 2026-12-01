extends SceneTree

## Reconstructed qualification suite; execution receipts belong to this source.
const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Dictionary = {}
var long_ticks: int = 18000


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--long-ticks="):
			var value: String = argument.trim_prefix("--long-ticks=")
			if not value.is_valid_int() or int(value) < 300 or int(value) > 180000:
				check(false, "long-ticks must be an integer in 300..180000")
			else:
				long_ticks = int(value)
	_direct_boundary_continuity()
	_width_and_replay()
	_late_sources_and_eviction()
	_long_run()
	receipts.environment = {"engine": Engine.get_version_info().string, "os": OS.get_name(),
		"architecture": Engine.get_architecture_name(), "rendering_measured": false,
		"physical_owner_hardware_measured": false,
		"determinism_scope": "Same configuration, route, source sequence and pinned runtime; no cross-platform bit-identity claim.",
		"timing_policy": "Advisory wall time; capacity, finite-state and semantic-clock assertions are correctness gates."}
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "traversal", "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "receipts": receipts}))
	quit(0 if failures.is_empty() else 1)


func wind_fixture() -> Dictionary:
	var config: Dictionary = Wind.default_config()
	config.seed = 19840722
	config.prevailing = [18.0, 0.0]
	config.turbulence = 9.0
	config.turbulence_scale = 192.0
	config.primitives = [
		Wind.make_primitive("thermal", Vector2(2100, 500), Vector2(240, 360), 30.0, "thermal"),
		Wind.make_primitive("downdraft", Vector2(4100, 480), Vector2(280, 310), 25.0, "down"),
		Wind.make_primitive("ridge", Vector2(6100, 800), Vector2(500, 320), 40.0, "ridge"),
		Wind.make_primitive("vortex", Vector2(3400, 480), Vector2(260, 260), 25.0, "eddy")]
	return config


func configuration(width: float = 8192.0) -> Dictionary:
	return {"world_size": Vector2(width, 1024), "focus": Vector2(512, 512),
		"wind": wind_fixture(), "clouds": {"seed": 19840722, "background_cloud": 0.18,
			"ambient_humidity": 0.42}, "plumes": {"seed": 19840722, "capacity": 1024}}


func route(at_tick: int) -> Vector2:
	# 30 cells/tick = 900 cells/second, with an explicit wrap across the 8192-wide domain.
	return Vector2(128.0 + fposmod(float(at_tick) * 30.0, 7936.0),
		512.0 + sin(float(at_tick) * 0.017) * 96.0)


func _direct_boundary_continuity() -> void:
	var wind = Wind.new()
	check(wind.configure(wind_fixture()), "continuity wind configures")
	var maximum: float = 0.0
	var finite: bool = true
	var pairs: int = 0
	for at_tick: int in [0, 77, 300, 1024, 18000]:
		for x: int in range(32, 8192, 32):
			for y: float in [320.0, 512.0, 800.0]:
				var left: Vector2 = wind.velocity(Vector2(float(x) - 0.01, y), at_tick)
				var right: Vector2 = wind.velocity(Vector2(float(x) + 0.01, y), at_tick)
				maximum = maxf(maximum, left.distance_to(right))
				finite = finite and left.is_finite() and right.is_finite()
				pairs += 1
	check(finite and maximum < 0.1, "direct field has no transport-tile jumps in representative fixture")
	receipts.direct_tile_boundaries = {"pairs": pairs, "position_separation_cells": 0.02,
		"maximum_velocity_difference_cells_per_second": maximum,
		"scope": "Representative analytic field sampled across every 32-cell x boundary; not a universal derivative bound."}


func _width_and_replay() -> void:
	var small = World.new()
	var large = World.new()
	check(small.configure(configuration(8192)), "8192-wide world configures")
	check(large.configure(configuration(524288)), "524288-wide world configures")
	var completed: bool = true
	var identical_samples: bool = true
	var direct_air: bool = true
	for index: int in 300:
		var position: Vector2 = route(index)
		for world: Variant in [small, large]:
			completed = world.focus(position) and completed
			if index % 30 == 0:
				completed = bool(world.emit({"id": "replay-" + str(index), "kind": "dust", "position": position,
					"burst": 8, "radius": 5.0, "puff_lifetime_ticks": 120}).accepted) and completed
				completed = bool(world.emit({"kind": "vapour", "position": position, "radius": 64.0,
					"amount": 0.2}).accepted) and completed
			completed = world.advance() and completed
			var point: Vector2 = position + Vector2(72, -32)
			direct_air = world.air_sample(point).velocity == world.wind.velocity(point, world.tick) and direct_air
		identical_samples = small.sample(position) == large.sample(position) and identical_samples
	var sd: Dictionary = small.diagnostics()
	var ld: Dictionary = large.diagnostics()
	check(completed and small.tick == 300 and large.tick == 300, "paired routes finish every tick")
	check(identical_samples and small.clouds.state_digest() == large.clouds.state_digest()
		and small.plumes.snapshot_particles() == large.plumes.snapshot_particles(), "same seed and route reproduce scalar, puff and query state")
	check(direct_air, "aircraft interface stays direct through focus changes and cache rebuilds")
	check(sd.clouds.active_cells == ld.clouds.active_cells and sd.clouds.scalar_buffer_bytes == ld.clouds.scalar_buffer_bytes
		and sd.plumes.packed_pool_bytes == ld.plumes.packed_pool_bytes and sd.cache.packed_bytes == ld.cache.packed_bytes,
		"64-times wider virtual domain keeps identical bounded payload capacities")
	check(sd.wind.query_count == ld.wind.query_count and sd.cache.samples_built == ld.cache.samples_built
		and sd.cache.queries == ld.cache.queries and sd.clouds.activated_cells == ld.clouds.activated_cells,
		"same route performs equal query, cache and activation work at both world widths")
	var before: int = int(ld.clouds.activated_cells)
	var jumped: bool = large.focus(Vector2(523776, 512))
	for index: int in 3:
		jumped = large.advance() and jumped
	var far: Dictionary = large.diagnostics()
	check(jumped and large.sample(Vector2(523776, 512)).valid, "rapid focus jump activates a far-world destination")
	check(int(far.clouds.activated_cells) - before == int(far.clouds.active_cells)
		and far.clouds.active_cells == sd.clouds.active_cells and far.cache.samples == sd.cache.samples,
		"far jump activates only its destination window without intervening tiles")
	check(far.plumes.particle_count == 0 and far.plumes.retired_outside > 0, "far jump retires off-window puffs")
	receipts.width_comparison = {"small_width": 8192, "large_width": 524288, "paired_ticks": 300,
		"small_direct_queries": sd.wind.query_count, "large_direct_queries": ld.wind.query_count,
		"small_cache_samples_built": sd.cache.samples_built, "large_cache_samples_built": ld.cache.samples_built,
		"scalar_buffer_bytes_each": sd.clouds.scalar_buffer_bytes, "puff_pool_bytes_each": sd.plumes.packed_pool_bytes,
		"cache_bytes_each": sd.cache.packed_bytes, "active_cloud_cells_each": sd.clouds.active_cells,
		"far_destination_x": 523776, "destination_activated_cells": int(far.clouds.activated_cells) - before,
		"persistent_dynamic_cells": far.clouds.persistent_dynamic_cells,
		"scope": "Widths are bounds/metadata, never full-world storage. Identical local route normalizes work."}


func _late_sources_and_eviction() -> void:
	var world = World.new()
	var config: Dictionary = configuration()
	config.clouds = {"ambient_humidity": 0.0, "background_cloud": 0.0,
		"condensation_rate": 0.0, "cloud_decay": 0.0, "evaporation_rate": 0.0}
	check(world.configure(config), "source residency world configures")
	var near := Vector2(512, 512)
	var far := Vector2(7000, 512)
	check(world.emit({"kind": "cloud", "position": near, "radius": 96.0, "amount": 1.0}).accepted
		and world.clouds.sample(near).cloud_density > 0.0, "local cloud source materializes")
	check(not world.emit({"kind": "vapour", "position": far, "radius": 64.0, "amount": 1.0}).accepted,
		"distant cloud source is refused without retained backlog")
	check(not world.emit({"id": "distant-burst", "kind": "smoke", "position": far, "burst": 8}).accepted,
		"distant particulate burst is refused")
	var suppression_before_rate: int = int(world.plumes.diagnostics().suppressed_outside)
	check(world.emit({"id": "distant-rate", "kind": "smoke", "position": far,
		"rate": 30.0, "lifetime_ticks": 60, "puff_lifetime_ticks": 90, "burst": 0}).accepted,
		"finite distant source is admitted within source capacity")
	var thermal: Dictionary = Wind.make_primitive("thermal", near, Vector2(120, 180), 10.0, "expires")
	thermal.lifetime_ticks = 60
	check(world.emit(thermal).accepted, "finite dynamic wind source is admitted")
	var advanced: bool = true
	for index: int in 90: advanced = world.advance() and advanced
	var before: Dictionary = world.diagnostics()
	check(advanced and before.plumes.particle_count == 0 and int(before.plumes.suppressed_outside) - suppression_before_rate == 60,
		"distant timed emissions discard all sixty due puffs without catch-up")
	check(before.plumes.source_count == 0 and before.plumes.sources_expired == 1
		and before.wind.dynamic_sources == 0 and before.wind.expired_sources == 1, "finite sources expire on semantic time")
	check(not world.plumes.emit({"id": "late", "kind": "dust", "position": near}, world.tick - 1),
		"late particulate emission is rejected")
	check(not world.clouds.emit({"kind": "cloud", "position": near, "radius": 64.0, "amount": 1.0}, world.tick - 3),
		"late scalar emission is rejected")
	thermal.start_tick = world.tick - 1
	check(not world.wind.emit(thermal, world.tick - 1), "late wind emission is rejected")
	check(world.focus(far) and world.advance() and world.plumes.diagnostics().particle_count == 0,
		"visiting an expired distant source emits no historical backlog")
	check(world.focus(near) and world.clouds.sample(near).cloud_density == 0.0,
		"evicted dynamic cloud is intentionally not resurrected on return")
	receipts.source_residency = {"suppressed_distant_puffs": before.plumes.suppressed_outside,
		"suppressed_timed_emissions": int(before.plumes.suppressed_outside) - suppression_before_rate,
		"expired_particulate_sources": before.plumes.sources_expired, "expired_wind_sources": before.wind.expired_sources,
		"persistent_dynamic_cells": before.clouds.persistent_dynamic_cells,
		"return_policy": "Re-entered scalar windows regenerate procedural background; discarded dynamic material does not persist."}


func _long_run() -> void:
	var world = World.new()
	check(world.configure(configuration()), "long traversal world configures")
	var initial: Dictionary = world.diagnostics()
	var update_times: Array[float] = []
	var total_times: Array[float] = []
	var complete: bool = true
	var finite: bool = true
	var bounded: bool = true
	var memory_stable: bool = true
	var sources_admitted: bool = true
	var maximum_puffs: int = 0
	var maximum_wind_sources: int = 0
	var maximum_plume_sources: int = 0
	var maximum_jump: float = 0.0
	var snapshots: int = 0
	var last_focus: Vector2 = world.world_focus
	var emitted_wind_sources: int = 0
	var emitted_plume_sources: int = 0
	for index: int in long_ticks:
		var all_started: int = Time.get_ticks_usec()
		var position: Vector2 = route(index)
		maximum_jump = maxf(maximum_jump, position.distance_to(last_focus))
		last_focus = position
		if not world.focus(position):
			complete = false
			break
		# Leave a full 300-tick drain at the end; nothing should accumulate forever.
		if index < long_ticks - 300 and index % 300 == 0:
			var thermal: Dictionary = Wind.make_primitive("thermal", position, Vector2(160, 250), 16.0, "long-thermal-" + str(index))
			thermal.start_tick = world.tick
			thermal.lifetime_ticks = 90
			sources_admitted = bool(world.emit(thermal).accepted) and sources_admitted
			emitted_wind_sources += 1
			sources_admitted = bool(world.emit({"id": "long-plume-" + str(index), "kind": "smoke", "position": position,
				"rate": 24.0, "lifetime_ticks": 90, "puff_lifetime_ticks": 24, "burst": 8, "heat": 1.0}).accepted) and sources_admitted
			emitted_plume_sources += 1
		if index < long_ticks - 300 and index % 30 == 0:
			sources_admitted = bool(world.emit({"kind": "vapour", "position": position, "radius": 64.0,
				"amount": 0.3, "heat": 2.0}).accepted) and sources_admitted
		var update_started: int = Time.get_ticks_usec()
		if not world.advance():
			complete = false
			break
		update_times.append(float(Time.get_ticks_usec() - update_started))
		total_times.append(float(Time.get_ticks_usec() - all_started))
		if index % 30 == 0 or index == long_ticks - 1:
			var d: Dictionary = world.diagnostics()
			maximum_puffs = maxi(maximum_puffs, int(d.plumes.particle_count))
			maximum_wind_sources = maxi(maximum_wind_sources, int(d.wind.dynamic_sources))
			maximum_plume_sources = maxi(maximum_plume_sources, int(d.plumes.source_count))
			bounded = int(d.clouds.active_cells) <= 640 and int(d.cache.samples) <= 247 \
				and int(d.plumes.particle_count) <= 1024 and int(d.wind.dynamic_sources) <= 32 \
				and int(d.plumes.source_count) <= 32 and bounded
			memory_stable = d.clouds.scalar_buffer_bytes == initial.clouds.scalar_buffer_bytes \
				and d.plumes.packed_pool_bytes == initial.plumes.packed_pool_bytes \
				and d.cache.packed_bytes == initial.cache.packed_bytes and memory_stable
			finite = _finite(world.sample(position)) and _finite(world.air_sample(position + Vector2(150, -120))) and finite
		if index % 300 == 0 or index == long_ticks - 1:
			finite = _finite(world.clouds.snapshot_cells()) and _finite(world.plumes.snapshot_particles()) and finite
			snapshots += 1
	var final: Dictionary = world.diagnostics()
	check(complete and world.tick == long_ticks and not world.quarantined, "long traversal completes every requested semantic tick: " + world.last_error)
	check(sources_admitted, "long traversal source workload is admitted")
	check(finite, "long traversal sampled state and full scalar/puff snapshots stay finite")
	check(bounded and memory_stable, "long traversal stays inside fixed capacities and packed payload sizes")
	check(maximum_jump > 7000.0, "long traversal includes high-speed window crossings and large single-tick jumps")
	check(final.wind.dynamic_sources == 0 and final.plumes.source_count == 0 and final.plumes.particle_count == 0,
		"drain phase leaves no accumulating dynamic sources or puffs")
	check(final.wind.expired_sources == emitted_wind_sources and final.plumes.sources_expired == emitted_plume_sources,
		"all admitted finite sources are accounted for at expiry")
	check(emitted_plume_sources == 0 or (final.plumes.retired_age > 0 and final.plumes.retired_outside > 0),
		"long traversal exercises both puff age retirement and residency eviction")
	check(final.clouds.persistent_dynamic_cells == 0 and final.wind.resident_field_tiles == 0
		and final.wind.full_world_updates == 0, "distant atmosphere creates no persistent full-world dynamic storage")
	receipts.long_run = {"requested_ticks": long_ticks, "completed_ticks": world.tick,
		"simulated_seconds": float(world.tick) / 30.0, "nominal_proxy_speed_cells_per_second": 900.0,
		"maximum_single_tick_focus_distance": maximum_jump, "full_finite_snapshots": snapshots,
		"maximum_observed_puffs": maximum_puffs, "maximum_observed_wind_sources": maximum_wind_sources,
		"maximum_observed_plume_sources": maximum_plume_sources,
		"active_cloud_cells": final.clouds.active_cells, "cache_samples": final.cache.samples,
		"puff_capacity": final.plumes.capacity, "scalar_buffer_bytes": final.clouds.scalar_buffer_bytes,
		"puff_pool_bytes": final.plumes.packed_pool_bytes, "cache_bytes": final.cache.packed_bytes,
		"activated_cells": final.clouds.activated_cells, "evicted_cells": final.clouds.evicted_cells,
		"wind_sources_expired": final.wind.expired_sources, "plume_sources_expired": final.plumes.sources_expired,
		"puffs_retired_age": final.plumes.retired_age, "puffs_retired_outside": final.plumes.retired_outside,
		"final_puffs": final.plumes.particle_count, "final_wind_sources": final.wind.dynamic_sources,
		"final_plume_sources": final.plumes.source_count, "update_usec": timing(update_times),
		"focus_events_and_update_usec": timing(total_times), "timing_is_advisory": true,
		"memory_scope": "Steady packed buffers only; dictionaries, snapshots, VM, diagnostic arrays and rendering are excluded."}


func _finite(value: Variant) -> bool:
	if value is float: return is_finite(value)
	if value is Vector2 or value is Vector3 or value is Vector4: return value.is_finite()
	if value is Dictionary:
		for item: Variant in value.values():
			if not _finite(item): return false
	if value is Array:
		for item: Variant in value:
			if not _finite(item): return false
	return true


func timing(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {"count": 0}
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	var total: float = 0.0
	for value: float in values: total += value
	return {"count": values.size(), "mean": total / float(values.size()),
		"p50": ordered[maxi(0, ceili(float(values.size()) * 0.50) - 1)],
		"p95": ordered[maxi(0, ceili(float(values.size()) * 0.95) - 1)], "maximum": ordered[-1]}
