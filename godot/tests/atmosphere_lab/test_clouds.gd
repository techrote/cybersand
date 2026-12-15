extends SceneTree

const Clouds = preload("res://scripts/atmosphere_lab/cloud_field.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Dictionary = {}


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func still_wind(_position: Vector2, _tick: int) -> Vector2:
	return Vector2.ZERO


func east_wind(_position: Vector2, _tick: int) -> Vector2:
	return Vector2(320.0, 0.0)


func quiet_config() -> Dictionary:
	return {"ambient_humidity": 0.0, "lapse_per_cell": 0.0, "background_cloud": 0.0,
		"condensation_rate": 0.0, "evaporation_rate": 0.0, "humidity_relaxation": 0.0,
		"cloud_decay": 0.0, "rain_rate": 0.0, "rain_decay": 0.0,
		"rain_fall_speed": 0.0, "diffusion": 0.0, "latent_heat": 0.0}


func create(config: Dictionary = {}, position := Vector2(512.0, 320.0)) -> RefCounted:
	var field := Clouds.new()
	check(field.configure(config), "cloud test configuration admitted: " + field.last_error)
	check(field.focus(position, 0), "initial active window admitted")
	return field


func source(kind: String, position := Vector2(496.0, 336.0), amount: float = 1.0, radius: float = 64.0) -> Dictionary:
	return {"kind": kind, "position": position, "amount": amount, "radius": radius}


func run() -> void:
	var field: RefCounted = create(quiet_config())
	check(field.diagnostics().active_cells == 640, "default active scalar cells fixed at 640")
	check(field.diagnostics().scalar_buffer_bytes == 20480, "four double-buffered Float32 scalar fields use 20480 payload bytes")
	var configuration: Dictionary = field.configuration()
	configuration.grid_width = 64
	check(field.configuration().grid_width == 32, "configuration result is an independent copy")
	var digest: String = field.state_digest()
	for bad: Dictionary in [{"grid_width": 64.5}, {"grid_height": 33}, {"cell_size": NAN},
			{"seed": -1}, {"unknown": true}, {"background_cloud": INF}, {"diffusion": -0.1}]:
		check(not field.configure(bad), "invalid cloud config refused: " + str(bad))
		check(field.state_digest() == digest, "config refusal preserves scalar state")
	check(not field.focus(Vector2(INF, 0), 0), "nonfinite focus refused")
	check(not field.focus(Vector2.ZERO, -1), "negative semantic tick refused")
	check(not field.sample(Vector2(NAN, 0)).valid, "nonfinite cloud query is invalid")
	for bad: Dictionary in [{"kind": "native_water", "position": Vector2.ZERO, "radius": 10.0, "amount": 1.0},
			{"kind": "cloud", "position": Vector2.ZERO, "radius": -1.0, "amount": 1.0},
			{"kind": "cloud", "position": Vector2.ZERO, "radius": 10.0, "amount": NAN},
			{"kind": "cloud", "position": Vector2.ZERO, "radius": 10.0, "amount": 1.0, "heat": "hot"}]:
		check(not field.emit(bad, 0), "invalid cloud source refused")
		check(field.state_digest() == digest, "source refusal preserves scalar state")
	check(field.emit(source("cloud"), 0), "cloud source deposited")
	var initial_density: float = field.sample(Vector2(496, 336)).cloud_density
	check(initial_density > 0.9, "cloud source has nonzero local material proxy")
	check(field.advance(east_wind, 3), "one fixed cloud step admitted")
	check(absf(field.sample(Vector2(528, 336)).cloud_density - initial_density) < 0.00001,
		"constant wind moves an exact lattice cell in the independently predicted direction and distance")
	check(field.sample(Vector2(496, 336)).cloud_density < initial_density, "density leaves the source cell")
	var moved_digest: String = field.state_digest()
	check(not field.advance(still_wind, 3), "duplicate cloud tick refused")
	check(not field.advance(still_wind, 9), "skipped cloud tick refused")
	check(field.state_digest() == moved_digest, "clock refusal preserves state")
	var calls: Array[int] = [0]
	var invalid_wind: Callable = func(_point: Vector2, _tick: int) -> Vector2:
		calls[0] += 1
		return Vector2(NAN, 0) if calls[0] == 7 else Vector2.ONE
	check(not field.advance(invalid_wind, 6), "invalid seventh callback refuses whole update")
	check(field.state_digest() == moved_digest, "late callback failure leaves all scalar cells unchanged")
	check(field.emit(source("vapour"), 4) and field.emit(source("vapour"), 5), "substep source ticks admitted")
	check(not field.emit(source("vapour"), 6), "future cloud-boundary source requires the new cloud tick")
	check(not field.emit(source("vapour"), 2), "old source tick refused")

	var chemistry_config: Dictionary = quiet_config()
	chemistry_config.condensation_rate = 3.0
	chemistry_config.evaporation_rate = 1.0
	var chemistry: RefCounted = create(chemistry_config)
	check(chemistry.emit(source("vapour", Vector2(496, 336), 3.0, 96.0), 0), "humid parcel deposited")
	var initial: Dictionary = chemistry.diagnostics()
	for tick: int in range(3, 93, 3):
		check(chemistry.advance(still_wind, tick), "condensation step " + str(tick))
	var grown: Dictionary = chemistry.diagnostics()
	check(grown.cloud_sum > 1.0 and grown.condensed > 1.0, "supersaturation grows visible cloud")
	check(absf(initial.humidity_sum - grown.humidity_sum - grown.cloud_sum) < 0.001,
		"closed calm phase-exchange control approximately preserves total proxy quantity")
	check(chemistry.saturation_at(Vector2(512, 100)) < chemistry.saturation_at(Vector2(512, 100), 20.0),
		"warmer parcel supports more humidity proxy")
	var dry_config: Dictionary = quiet_config()
	dry_config.ambient_temperature = 80.0
	dry_config.evaporation_rate = 2.0
	var dry: RefCounted = create(dry_config)
	dry.emit(source("cloud"), 0)
	var cloud_before: float = dry.diagnostics().cloud_sum
	for tick: int in range(3, 63, 3):
		dry.advance(still_wind, tick)
	check(dry.diagnostics().cloud_sum < cloud_before * 0.1 and dry.diagnostics().evaporated > 0.0,
		"dry warm air evaporates a cloud instead of accumulating it")

	var precipitation_config: Dictionary = quiet_config()
	precipitation_config.rain_threshold = 0.2
	precipitation_config.rain_rate = 2.0
	precipitation_config.rain_fall_speed = 320.0
	var rain: RefCounted = create(precipitation_config)
	rain.emit(source("cloud", Vector2(496, 336), 2.0), 0)
	rain.advance(still_wind, 3)
	check(rain.diagnostics().rain_sum > 0.0, "dense cloud converts into finite precipitation proxy")
	var falling_config: Dictionary = quiet_config()
	falling_config.rain_fall_speed = 320.0
	var falling: RefCounted = create(falling_config)
	falling.emit(source("rain"), 0)
	var before_rain: float = falling.sample(Vector2(496, 336)).precipitation
	falling.advance(still_wind, 3)
	check(absf(falling.sample(Vector2(496, 368)).precipitation - before_rain) < 0.00001,
		"precipitation falls one predicted lattice cell while air is calm")
	check(falling.diagnostics().native_material_writes == 0, "precipitation performs no native Water writes")
	var mixing_config: Dictionary = quiet_config()
	mixing_config.diffusion = 2.0
	var mixing: RefCounted = create(mixing_config)
	mixing.emit(source("cloud", Vector2(496, 336), 1.0, 1.0), 0)
	var mixing_sum: float = mixing.diagnostics().cloud_sum
	mixing.advance(still_wind, 3)
	check(mixing.sample(Vector2(528, 336)).cloud_density > 0.04
		and mixing.sample(Vector2(496, 336)).cloud_density < 0.81,
		"bounded neighbour mixing spreads a narrow cloud into nearby cells")
	check(absf(mixing.diagnostics().cloud_sum - mixing_sum) < 0.00001,
		"interior calm mixing control retains total cloud proxy")
	var centered_source: RefCounted = create(quiet_config())
	var corner_source: RefCounted = create(quiet_config())
	centered_source.emit(source("vapour", Vector2(496, 336), 1.0, 1.0), 0)
	corner_source.emit(source("vapour", Vector2(512, 320), 1.0, 1.0), 0)
	check(absf(centered_source.diagnostics().humidity_sum - corner_source.diagnostics().humidity_sum) < 0.00001,
		"narrow trail source survives a lattice corner without near-total emission loss")
	var merging: RefCounted = create(quiet_config())
	merging.emit(source("cloud", Vector2(400, 336), 1.0, 64.0), 0)
	merging.emit(source("cloud", Vector2(624, 336), 1.0, 64.0), 0)
	var gap_before: float = merging.sample(Vector2(512, 336)).cloud_density
	var converging: Callable = func(point: Vector2, _tick: int) -> Vector2:
		return Vector2(clampf((512.0 - point.x) * 0.7, -100.0, 100.0), 0.0)
	for tick: int in range(3, 183, 3):
		merging.advance(converging, tick)
	check(gap_before == 0.0 and merging.sample(Vector2(512, 336)).cloud_density > 0.02,
		"two disconnected clouds merge under a supplied converging wind")
	var rising: RefCounted = create(quiet_config())
	rising.emit(source("cloud"), 0)
	var rising_before: float = rising.sample(Vector2(496, 336)).cloud_density
	var lift: Callable = func(_point: Vector2, _tick: int) -> Vector2:
		return Vector2(0.0, -320.0)
	rising.advance(lift, 3)
	check(absf(rising.sample(Vector2(496, 304)).cloud_density - rising_before) < 0.00001,
		"vertical wind carries clouds upward without interpreting aircraft forces")
	var spray: RefCounted = create(quiet_config())
	spray.emit(source("spray"), 0)
	check(spray.diagnostics().cloud_sum > 0.0 and spray.diagnostics().rain_sum > 0.0,
		"spray source splits into mist and falling proxies")

	var stream: RefCounted = create(quiet_config())
	stream.emit(source("cloud"), 0)
	var retained: float = stream.sample(Vector2(496, 336)).cloud_density
	check(stream.focus(Vector2(544, 320), 0), "one-column focus shift admitted")
	check(stream.sample(Vector2(496, 336)).cloud_density == retained, "overlapping global cells retain exact state")
	check(stream.diagnostics().evicted_cells == 20 and stream.diagnostics().activated_cells == 660,
		"one-column shift activates and evicts exactly twenty cells")
	check(stream.focus(Vector2(8192, 320), 0), "large-world teleport admitted without path iteration")
	check(stream.diagnostics().active_cells == 640 and stream.diagnostics().persistent_dynamic_cells == 0,
		"distant traversal cannot grow scalar state")
	check(stream.diagnostics().discarded_cloud > 0.0, "evicted cloud quantity is explicitly recorded")
	check(not stream.emit(source("cloud"), 0), "distant source is refused with no hidden backlog")
	stream.focus(Vector2(512, 320), 0)
	check(stream.sample(Vector2(496, 336)).cloud_density == 0.0, "revisit regenerates background rather than resurrecting discarded dynamic state")
	var edge: float = stream.diagnostics().active_rect.position.x
	check(absf(stream.sample(Vector2(edge - 0.01, 320)).cloud_density
		- stream.sample(Vector2(edge + 0.01, 320)).cloud_density) < 0.0001, "active-window boundary query remains continuous")
	var boundary: RefCounted = create(quiet_config(), Vector2(543.99, 320))
	boundary.emit(source("cloud", Vector2(48, 336), 4.0, 32.0), 0)
	boundary.emit(source("cloud", Vector2(128, 336), 2.0, 32.0), 0)
	var edge_old: float = boundary.sample(Vector2(48, 336)).cloud_density
	var band_old: float = boundary.sample(Vector2(128, 336)).cloud_density
	var raw_old: float = boundary.diagnostics().cloud_sum
	boundary.focus(Vector2(544.01, 320), 0)
	check(absf(boundary.sample(Vector2(48, 336)).cloud_density - edge_old) < 0.00001,
		"review regression: 0.02-cell focus motion across a grid threshold cannot switch edge density by 2.75")
	check(band_old > 0.5 and absf(boundary.sample(Vector2(128, 336)).cloud_density - band_old) < 0.002,
		"nonzero edge-band density changes continuously across a snapped focus threshold")
	check(boundary.diagnostics().cloud_sum == raw_old,
		"halo transition retains overlapping raw cloud state exactly")
	var reset_config: Dictionary = quiet_config()
	boundary.configure(reset_config)
	var fresh := Clouds.new()
	fresh.configure(reset_config)
	check(boundary.state_digest() == fresh.state_digest()
		and boundary.diagnostics().active_rect == fresh.diagnostics().active_rect
		and boundary.diagnostics().focus == Vector2.ZERO,
		"configure resets origin and continuous focus, matching a fresh instance")
	var boundary_cases: Array = [
		[Vector2(543.99, 320), Vector2(544.01, 320)],
		[Vector2(544.01, 320), Vector2(543.99, 320)],
		[Vector2(-0.01, 320), Vector2(0.01, 320)],
		[Vector2(512, 351.99), Vector2(512, 352.01)],
		[Vector2(512, 352.01), Vector2(512, 351.99)]]
	var largest_edge_jump: float = 0.0
	for pair: Array in boundary_cases:
		var crossing: RefCounted = create(quiet_config(), pair[0])
		var points: Array[Vector2] = [pair[0] + Vector2(-416, 0), pair[0] + Vector2(416, 0),
			pair[0] + Vector2(0, -224), pair[0] + Vector2(0, 224)]
		var before_edges: Array[float] = []
		for point: Vector2 in points:
			crossing.emit(source("cloud", point, 2.0, 32.0), 0)
			before_edges.append(crossing.sample(point).cloud_density)
		crossing.focus(pair[1], 0)
		var continuous: bool = true
		for index: int in points.size():
			var jump: float = absf(crossing.sample(points[index]).cloud_density - before_edges[index])
			largest_edge_jump = maxf(largest_edge_jump, jump)
			continuous = continuous and before_edges[index] > 0.2 and jump < 0.005
		check(continuous, "all four nonzero edge bands stay continuous during forward/reverse and negative-coordinate focus crossings")
	var weather_config: Dictionary = quiet_config()
	weather_config.background_cloud = 1.2
	weather_config.cloud_decay = 1.0
	var weather: RefCounted = create(weather_config, Vector2(543.99, 320))
	for step_tick: int in range(3, 93, 3):
		weather.advance(still_wind, step_tick)
	var transition_before: float = weather.sample(Vector2(960, 336)).cloud_density
	weather.focus(Vector2(544.01, 320), 90)
	check(absf(weather.sample(Vector2(960, 336)).cloud_density - transition_before) < 0.003,
		"evolved clouds blend continuously to a different procedural background during focus crossing")

	var a: RefCounted = create({"seed": 45, "background_cloud": 1.2, "ambient_humidity": 0.65})
	var b: RefCounted = create({"seed": 45, "background_cloud": 1.2, "ambient_humidity": 0.65})
	var started: int = Time.get_ticks_usec()
	var all_steps: bool = true
	for tick: int in range(3, 903, 3):
		if tick % 30 == 0:
			var center := Vector2(fposmod(float(tick) * 13.0, 8192.0), 320.0)
			all_steps = a.focus(center, tick) and b.focus(center, tick) and all_steps
		all_steps = a.advance(still_wind, tick) and b.advance(still_wind, tick) and all_steps
	check(all_steps, "300-step mirrored large-world route advances without failure")
	check(a.state_digest() == b.state_digest(), "same seed/source/focus/semantic ticks reproduce exact scalar bytes")
	check(a.diagnostics().active_cells == 640 and a.diagnostics().evicted_cells > 640,
		"long traversal repeatedly churns bounded windows")
	var finite_cells: bool = true
	for cell: Dictionary in a.snapshot_cells():
		finite_cells = finite_cells and is_finite(cell.humidity) and cell.humidity >= 0.0 and cell.humidity <= 4.0 \
			and is_finite(cell.cloud_density) and cell.cloud_density >= 0.0 and cell.cloud_density <= 4.0 \
			and is_finite(cell.precipitation) and cell.precipitation >= 0.0 and cell.precipitation <= 4.0
	check(finite_cells, "long-run humidity, cloud and rain values stay finite and bounded")
	receipts = {"mirrored_route_steps": 300, "elapsed_usec": Time.get_ticks_usec() - started,
		"largest_subcell_focus_density_jump": largest_edge_jump,
		"state_digest": a.state_digest(), "grid_cells": 640, "cloud_growth": grown.cloud_sum,
		"evicted_cells": a.diagnostics().evicted_cells}
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "clouds", "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "receipts": receipts}))
	quit(0 if failures.is_empty() else 1)
