extends SceneTree

const Grid = preload("res://scripts/atmosphere_lab/velocity_grid.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Dictionary = {}
var fail_callback: bool = false
var callback_calls: int = 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func affine(position: Vector2, at_tick: int) -> Vector2:
	return Vector2(position.x * 0.05 + position.y * 0.03 + float(at_tick) * 0.01,
		-position.x * 0.02 + position.y * 0.04 - float(at_tick) * 0.01)


func fallible(position: Vector2, at_tick: int) -> Vector2:
	callback_calls += 1
	if fail_callback and callback_calls % 17 == 0: return Vector2(NAN, 0)
	return affine(position, at_tick)


func run() -> void:
	var grid = Grid.new()
	check(not grid.rebuild(Vector2.ZERO, 0), "unconfigured cache refuses rebuild")
	check(grid.velocity(Vector2.ZERO, 0) == Vector2.ZERO and grid.diagnostics().samples == 0,
		"unconfigured cache query has finite neutral fallback")
	check(grid.configure(Vector2(1024, 640), 64.0, fallible), "representative cache configures")
	check(grid.diagnostics().samples == 247, "default transport stencil has 247 bounded samples")
	var point := Vector2(1001.25, 512.75)
	check(grid.velocity(point, 7) == affine(point, 7) and grid.diagnostics().outside_queries == 1,
		"unbuilt cache uses direct callback")
	check(grid.rebuild(Vector2(1024, 512), 7), "cache rebuild succeeds")
	var maximum_error: float = 0.0
	for index: int in 1024:
		point = grid.bounds.position + Vector2(fposmod(float(index) * 17.197, grid.bounds.size.x - 0.1),
			fposmod(float(index) * 29.173, grid.bounds.size.y - 0.1))
		maximum_error = maxf(maximum_error, grid.velocity(point, 7).distance_to(affine(point, 7)))
	check(maximum_error < 0.00005, "bilinear cache reproduces an affine field within float precision")
	point = Vector2(1001.25, 512.75)
	check(grid.velocity(point, 9).distance_to(affine(point, 7)) < 0.00005,
		"interior transport query explicitly retains rebuild-time field between rebuilds")
	var outside: Vector2 = grid.bounds.end + Vector2(3, 5)
	check(grid.velocity(outside, 9) == affine(outside, 9), "outside cache falls back at requested semantic tick")
	check(not grid.needs_focus(Vector2(1024.1, 512.1)) and grid.needs_focus(Vector2(1088.1, 512.1)),
		"focus tracking distinguishes same stencil from one-cell shift")
	check(grid.rebuild(Vector2(1024, 512), 9) and grid.velocity(point, 9).distance_to(affine(point, 9)) < 0.00005,
		"next rebuild refreshes temporal values")
	_invalid_configuration_is_transactional(grid)
	_failed_rebuild_is_transactional(grid)
	_exact_capacity_limit()
	_negative_and_fractional_coordinates()
	receipts.affine = {"interior_queries": 1024, "maximum_error_cells_per_second": maximum_error,
		"samples": 247, "scope": "Affine interpolation correctness; nonlinear field approximation is measured separately."}
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "velocity_grid", "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "receipts": receipts}))
	quit(0 if failures.is_empty() else 1)


func _invalid_configuration_is_transactional(grid: Variant) -> void:
	var before: Dictionary = grid.diagnostics()
	var data: PackedByteArray = grid.values.to_byte_array()
	for candidate: Dictionary in [
		{"extent": Vector2(1e30, 128), "pitch": 8.0},
		{"extent": Vector2(128, 1e30), "pitch": 8.0},
		{"extent": Vector2(INF, 128), "pitch": 64.0},
		{"extent": Vector2(128, NAN), "pitch": 64.0},
		{"extent": Vector2.ZERO, "pitch": 64.0},
		{"extent": Vector2(-128, 128), "pitch": 64.0},
		{"extent": Vector2(8192, 8192), "pitch": 8.0},
		{"extent": Vector2(128, 128), "pitch": 0.0},
		{"extent": Vector2(128, 128), "pitch": NAN},
		{"extent": Vector2(128, 128), "pitch": INF}]:
		check(not grid.configure(candidate.extent, candidate.pitch, fallible),
			"cache refuses invalid or oversized configuration: " + str(candidate))
		check(grid.diagnostics() == before and grid.values.to_byte_array() == data,
			"refused cache configuration preserves published stencil and counters")
	check(not grid.configure(Vector2(128, 128), 64.0, Callable()), "invalid callback is refused")
	check(grid.diagnostics() == before and grid.values.to_byte_array() == data,
		"callback refusal preserves live cache")
	receipts.huge_finite_refusal = {"input_extent": [1e30, 128], "pitch": 8,
		"preserved_samples": before.samples, "policy": "Capacity checked before ceil-to-integer conversion and allocation."}


func _failed_rebuild_is_transactional(grid: Variant) -> void:
	var before: Dictionary = grid.diagnostics()
	var data: PackedByteArray = grid.values.to_byte_array()
	check(not grid.rebuild(Vector2(NAN, 0), 10), "nonfinite rebuild center is refused")
	check(not grid.rebuild(Vector2.ZERO, -1), "negative rebuild tick is refused")
	fail_callback = true
	callback_calls = 0
	check(not grid.rebuild(Vector2(1408, 640), 10) and callback_calls == 17,
		"mid-rebuild nonfinite callback fails after partial private scratch work")
	check(grid.diagnostics() == before and grid.values.to_byte_array() == data,
		"failed rebuild publishes no partial values, origin, tick or completion counters")
	fail_callback = false
	check(grid.rebuild(Vector2(1408, 640), 10), "healthy callback recovers after rejected rebuild")
	check(grid.velocity(Vector2(1408, 640), 10).distance_to(affine(Vector2(1408, 640), 10)) < 0.00005,
		"recovered stencil contains only fresh valid values")
	var count: int = callback_calls
	check(grid.velocity(Vector2(NAN, 0), 10) == Vector2.ZERO and callback_calls == count,
		"invalid query never reaches callback or interpolation")


func _exact_capacity_limit() -> void:
	var grid = Grid.new()
	check(grid.configure(Vector2(488, 488), 8.0, affine) and grid.diagnostics().samples == Grid.MAX_SAMPLES,
		"exact 4096-sample capacity is admitted")
	check(grid.rebuild(Vector2.ZERO, 0) and grid.diagnostics().samples_built == Grid.MAX_SAMPLES,
		"capacity-sized stencil actually evaluates every sample")
	var before: Dictionary = grid.diagnostics()
	check(not grid.configure(Vector2(496, 488), 8.0, affine) and grid.diagnostics() == before,
		"one additional sample column exceeds capacity without replacing live stencil")
	check(grid.diagnostics().packed_bytes == grid.values.to_byte_array().size(),
		"payload receipt reports actual packed runtime element widths")
	check(grid.configure(Vector2(1, 1), 64.0, affine) and grid.diagnostics().samples == 16
		and grid.diagnostics().rebuilds == 0 and grid.diagnostics().samples_built == 0,
		"valid reconfigure resets stencil, counters and large allocation")


func _negative_and_fractional_coordinates() -> void:
	var grid = Grid.new()
	check(grid.configure(Vector2(717, 513), 64.5, affine) and grid.rebuild(Vector2(-530.25, -299.75), 21),
		"fractional pitch and negative-world focus configure and rebuild")
	var error: float = 0.0
	for index: int in 128:
		var point: Vector2 = grid.bounds.position + Vector2(fposmod(float(index) * 23.71, grid.bounds.size.x - 1),
			fposmod(float(index) * 13.19, grid.bounds.size.y - 1))
		error = maxf(error, grid.velocity(point, 21).distance_to(affine(point, 21)))
	check(error < 0.00005, "negative/fractional interpolation preserves affine field")
