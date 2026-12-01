extends SceneTree
const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
var checks: int = 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	var world = World.new()
	check(not world.air_sample(Vector2.ZERO).valid, "unconfigured query refused")
	check(world.configure({}), "world configured")
	var point := Vector2(1024, 512)
	for i: int in 8:
		check(world.emit({"id": "pool-" + str(i), "kind": "smoke", "position": point, "burst": 128, "radius": 20.0, "amount": 1.0}).accepted, "pool source admitted")
	check(world.plumes.diagnostics().particle_count == 1024, "full pool fixture")
	var before: int = world.plumes.diagnostics().sample_queries
	var started: int = Time.get_ticks_usec()
	var valid: bool = true
	for i: int in 1000:
		var result: Dictionary = world.air_sample(point + Vector2(float(i % 10), 0))
		valid = valid and bool(result.valid) and result.velocity.is_finite()
	var elapsed: int = Time.get_ticks_usec() - started
	check(valid, "1000 finite air-only queries")
	check(world.plumes.diagnostics().sample_queries == before, "air-only query never scans particulate pool")
	var fast: Dictionary = world.air_sample(point)
	var rich: Dictionary = world.sample(point)
	for key: String in ["velocity", "density", "vertical_flow", "turbulence", "humidity_proxy", "temperature_proxy", "wind_temperature_proxy", "wind_humidity_proxy"]:
		check(fast[key] == rich[key], "neutral metadata consistent: " + key)
	check(not fast.has("particulates") and rich.has("particulates"), "rich particulate inspection is explicit")
	check(rich.extinction > fast.extinction, "rich optical proxy includes smoke")
	check(not world.air_sample(Vector2(NAN, 0)).valid, "NaN query refused")
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "air_query", "checks": checks, "failures": failures, "passed": failures.is_empty(), "receipts": {"queries": 1000, "pool": 1024, "elapsed_usec": elapsed, "timing_advisory": true}}))
	quit(0 if failures.is_empty() else 1)
