extends SceneTree
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const DT: float = 1.0 / 60.0
var assertions: int = 0
var failures: Array[String] = []
var measurements: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_WEATHER: " + message)

func clock_and_configuration() -> void:
	var weather = Runtime.new()
	for preset: String in ["clear", "crosswind", "gusts", "thermals", "storm", "shear", "lab_clear", "lab_headwind", "lab_tailwind", "lab_crosswind", "lab_gust_damage", "expedition", "thermal_frontier", "canyon", "archipelago", "storm_front", "stratos"]:
		var config: Dictionary = Air.preset(preset)
		check(weather.configure(config, Vector2(8192,1024), Vector2(400,400)), preset + " shared weather configures: " + weather.last_error)
		var enhanced: bool = preset in ["expedition", "thermal_frontier", "canyon", "archipelago", "storm_front", "stratos"]
		check(weather.transport_enabled == enhanced, preset + " transport is explicit for enhanced presets only")
		check(weather.snapshot().configuration.transport.enabled == enhanced, preset + " new shared snapshots record effective transport admission")
		var reference = Air.new()
		check(reference.configure(config), preset + " reference configures")
		for step: int in 12:
			check(weather.advance(DT, Vector2(400,400)).accepted, preset + " semantic step")
			var expected: Dictionary = reference.sample(Vector2(400,400), weather.seconds)
			var actual: Dictionary = weather.sample(Vector2(400,400))
			check(actual.valid and actual.wind == expected.wind and actual.density == expected.density, preset + " transport cannot alter reference aerodynamic field")
			check(actual.velocity == actual.wind, preset + " ambient velocity alias reports actual sampled wind")
			check(reference.velocity(Vector2(400,400), weather.seconds) == expected.wind, preset + " vector-only transport query matches mechanical air exactly")
	check(weather.configure(Air.preset("expedition"), Vector2(8192,1024), Vector2(300,400)), "clock setup")
	for step: int in 120: check(weather.advance(DT, Vector2(300,400)).accepted, "clock advances")
	check(absf(weather.seconds - 2.0) < 1e-10 and weather.tick == 60, "120 completed host steps give exactly 2 seconds and 60 transport ticks")
	var before: Dictionary = weather.snapshot()
	var first_aircraft: Dictionary = weather.sample(Vector2(300,400))
	for index: int in 30: weather.sample(Vector2(index * 11,400))
	var new_aircraft: Dictionary = weather.sample(Vector2(300,400))
	check(first_aircraft.wind == new_aircraft.wind and first_aircraft.weather_seconds == new_aircraft.weather_seconds, "staggered consumers share weather without a per-aircraft epoch")
	check(weather.snapshot() == before, "sampling does not advance clock or change persistent state")
	check(weather.advance(0.0, Vector2(7000,400)).accepted and weather.snapshot() == before, "pause is exact no-op including focus")
	check(not weather.advance(-0.01, Vector2(300,400)).accepted and weather.snapshot() == before, "invalid timestep retains state")
	check(not weather.configure({"wind": [NAN,0.0]}), "malformed replacement refused")
	check(weather.snapshot() == before, "refused configure preserves accepted weather")
	check(not weather.configure({"transport":{"particle_capacity":2049}}), "transport capacity bounded")
	measurements.clock = {"seconds": weather.seconds, "tick": weather.tick, "host_steps":weather.diagnostics().host_steps}

func sources_and_residency() -> void:
	var weather = Runtime.new()
	var config: Dictionary = Air.preset("lab_clear")
	config.transport = {"enabled":true}
	check(weather.configure(config, Vector2(8192,1024), Vector2(500,500)), "explicit source-transport setup")
	var baseline: Dictionary = weather.sample(Vector2(500,490))
	var source: Dictionary = {"id":"engine:0", "kind":"fire", "position":Vector2(500,500), "radius":12.0, "intensity":0.8, "duration_ticks":30}
	var receipt: Dictionary = weather.submit_event(source)
	check(receipt.complete and receipt.accepted_count == 2 and receipt.native_material_writes == 0, "actual copied fire event admits smoke and finite thermal without material writes")
	check(weather.plumes.diagnostics().particle_count > 0, "admitted smoke creates a retained transported puff")
	check(weather.sample(Vector2(500,490)).wind == baseline.wind, "finite thermal enters continuously at zero strength")
	for step: int in 8: check(weather.advance(DT, Vector2(500,500)).accepted, "thermal finite ramp step")
	check(weather.sample(Vector2(500,490)).wind.y < baseline.wind.y - 10.0, "admitted finite thermal changes actual queried flight air after its finite ramp")
	var repeated: Dictionary = weather.submit_event(source)
	check(not repeated.complete, "duplicate live source is refused rather than duplicated")
	for step: int in 61: check(weather.advance(DT, Vector2(500,500)).accepted, "source transport step")
	check(weather.source_wind.diagnostics().dynamic_sources == 0, "finite thermal retires at its common clock deadline")
	var outside: Vector2 = weather.sample(Vector2(7000,300)).wind
	check(weather.advance(DT, Vector2(7000,300)).accepted, "large focus jump admitted")
	check(Vector2(weather.sample(Vector2(7000,300)).wind) == outside, "calm analytical wind does not depend on regional activation")
	check(weather.plumes.diagnostics().particle_count == 0, "off-window puffs retire explicitly")
	check(weather.clouds.diagnostics().cell_capacity <= 512, "cloud population bounded independently of world extent")
	var malformed: Dictionary = weather.snapshot()
	check(not weather.advance(DT, Vector2(7000,300), [{"unknown":true}]).accepted and weather.snapshot() == malformed, "bad source batch cannot advance time")
	measurements.sources = weather.diagnostics()

func restore_and_traversal() -> void:
	var weather = Runtime.new()
	check(weather.configure(Air.preset("storm_front"), Vector2(8192,1024), Vector2(500,400)), "traversal config")
	var durations: Array[int] = []
	for step: int in 360:
		var point := Vector2(200 + step * 20, 420.0 + 200.0 * sin(float(step) * 0.02))
		var result: Dictionary = weather.advance(DT, point)
		check(result.accepted, "1200 cell/s traversing weather admits update")
		check(weather.sample(point).valid, "continuous moving flight query")
		durations.append(int(result.get("update_usec",0)))
	var persisted: Dictionary = weather.snapshot()
	var reopened = Runtime.new()
	check(reopened.restore(persisted), "weather restores semantic epoch: " + reopened.last_error)
	check(absf(reopened.seconds - weather.seconds) < 1e-10 and reopened.tick == weather.tick, "restoration preserves shared time")
	for point: Vector2 in [Vector2(200,400),Vector2(3700,300),Vector2(8000,900)]:
		check(reopened.sample(point).wind == weather.sample(point).wind, "restored analytical airflow is phase continuous")
	check(reopened.plumes.diagnostics().particle_count == 0 and persisted.transient_policy == Runtime.TRANSIENT_POLICY, "active-region continuation policy is explicit")
	check(reopened.advance(DT, Vector2(6000,400)).accepted, "nonzero-epoch donor transport resumes correctly")
	var bad: Dictionary = persisted.duplicate(true)
	bad.seconds = -1.0
	var retained: Dictionary = reopened.snapshot()
	check(not reopened.restore(bad) and reopened.snapshot() == retained, "invalid restore cannot replace accepted weather")
	durations.sort()
	measurements.traversal = {"semantic_seconds":weather.seconds, "host_steps":360, "route_speed":1200,
		"median_usec":durations[durations.size()/2], "p95_usec":durations[floori(durations.size()*0.95)],
		"p99_usec":durations[floori(durations.size()*0.99)], "maximum_usec":durations.back(),
		"clouds":weather.clouds.diagnostics(), "plumes":weather.plumes.diagnostics()}

func run() -> void:
	clock_and_configuration()
	sources_and_residency()
	restore_and_traversal()
	print("PIXELFLYERS_WEATHER_RESULT " + JSON.stringify({"assertions":assertions,"failures":failures,"measurements":measurements}))
	quit(0 if failures.is_empty() else 1)
