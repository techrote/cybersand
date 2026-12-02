extends SceneTree
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
const StateValues = preload("res://scripts/atmosphere_lab/state_values.gd")
const DT: float = 1.0/60.0
var checks: int = 0
var failures: Array[String] = []
var measurements: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("WEATHER_CONTINUITY: " + message)

func close_particles(a: Array, b: Array) -> bool:
	if a.size() != b.size(): return false
	for index: int in a.size():
		if a[index][0] != b[index][0] or a[index][1] != b[index][1] or a[index][9] != b[index][9] or a[index][10] != b[index][10]: return false
		for field: int in range(2,9):
			if absf(float(a[index][field])-float(b[index][field])) > 0.00001: return false
	return true

func run() -> void:
	spatial_configuration_round_trip()
	var original = Runtime.new()
	check(original.configure(Air.preset("thermal_frontier"),Vector2(8192,1024),Vector2(1200,500)),"live weather configures")
	check(original.submit_event({"id":"fire:continuity","kind":"fire","position":Vector2(1200,500),"radius":24.0,"intensity":0.8,"duration_ticks":180}).complete,"live finite thermal and smoke admitted")
	check(original.submit_event({"id":"spray:continuity","kind":"spray","position":Vector2(1220,480),"radius":32.0,"intensity":0.9,"duration_ticks":180}).complete,"live cloud anomaly admitted")
	check(original.emit({"id":"dust:continuity","kind":"dust","position":Vector2(1190,500),"velocity":Vector2(10,-3),"rate":31.0,"burst":11,"lifetime_ticks":90,"puff_lifetime_ticks":300,"radius":9.0,"amount":1.4,"heat":0.4}).accepted,"live moving dust admitted")
	for step: int in 17: check(original.advance(DT,Vector2(1200+step*1.7,500)).accepted,"warm active region")
	check(original.emit({"id":"late-thermal","kind":"thermal","center":[1230.0,500.0],"radius":[55.0,120.0],"strength":42.0,"lifetime_ticks":120}).accepted,"new finite source marks transport cache dirty")
	var before: Dictionary = original.snapshot()
	check(before.regional_state.cache_dirty,"snapshot includes pending cache refresh")
	var encoded: String = JSON.stringify(before,"",true,true)
	var decoded: Variant = JSON.parse_string(encoded)
	check(Runtime.validate_snapshot(decoded).is_empty(),"JSON-safe state validates without constructing grids: " + Runtime.validate_snapshot(decoded))
	var reopened = Runtime.new()
	check(reopened.restore(decoded),"active-region state restores: " + reopened.last_error)
	if not reopened.configured:
		print("PIXELFLYERS_WEATHER_CONTINUITY_RESULT " + JSON.stringify({"assertions":checks,"failures":failures}))
		quit(1)
		return
	check(original.clouds.state_digest() == reopened.clouds.state_digest(),"all retained scalar bytes survive JSON round-trip")
	check(close_particles(original.plumes.snapshot_state().particles,reopened.plumes.snapshot_state().particles),"retained particle IDs, velocities, ages and quantities survive")
	check(original.source_wind.dynamic_source_count() == reopened.source_wind.dynamic_source_count(),"all finite source identities survive")
	check(original.plumes.snapshot_state().sources.size() == reopened.plumes.snapshot_state().sources.size(),"emitter lifetime/credit state survives")
	check(original.grid.snapshot_state() == reopened.grid.snapshot_state(),"derived transport interpolant survives to avoid restore-boundary drift")
	var maximum_air_delta: float = 0.0
	for step: int in 240:
		var focus := Vector2(1230.0+step*1.2,500.0+20.0*sin(float(step)*0.03))
		check(original.advance(DT,focus).accepted and reopened.advance(DT,focus).accepted,"matched post-restore step")
		var a: Dictionary = original.sample(focus-Vector2(8,15))
		var b: Dictionary = reopened.sample(focus-Vector2(8,15))
		maximum_air_delta = maxf(maximum_air_delta,Vector2(a.wind).distance_to(Vector2(b.wind)))
		check(Vector2(a.wind).distance_to(Vector2(b.wind)) <= 0.00001,"restored local air follows same evolving field")
		check(original.clouds.state_digest() == reopened.clouds.state_digest(),"retained scalar evolution remains byte-identical on this runtime")
		check(close_particles(original.plumes.snapshot_state().particles,reopened.plumes.snapshot_state().particles),"continued puffs retain identity and motion including future emission")
	var accepted: Dictionary = reopened.snapshot()
	var malformed: Array[Dictionary] = []
	var bad: Dictionary = accepted.duplicate(true)
	bad.regional_state.clouds.cloud.pop_back();malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.clouds.heat[0] = NAN;malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.clouds.origin[0] += 1;malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.source_wind.tick += 1;malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.cache.tick = 1000000;malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.cache.values.pop_back();malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.source_attempts = 66;malformed.append(bad)
	bad = accepted.duplicate(true);bad.configuration.erase("seed");malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.plumes.particles[0][6] = -1.0;malformed.append(bad)
	bad = accepted.duplicate(true);bad.regional_state.plumes.particles[1][0] = bad.regional_state.plumes.particles[0][0];malformed.append(bad)
	for index: int in malformed.size():
		check(not reopened.restore(malformed[index]),"invalid bounded regional state refused " + str(index))
		check(reopened.snapshot() == accepted,"rejected regional state preserves all accepted physics-relevant weather " + str(index))
	var legacy: Dictionary = before.duplicate(true)
	legacy.version = 1
	legacy.transient_policy = Runtime.RESTART_POLICY
	legacy.erase("regional_state")
	var old_save = Runtime.new()
	check(old_save.restore(legacy),"v1 explicit restart envelope remains supported")
	check(old_save.tick == int(floor(float(legacy.seconds)*30.0+0.0000001)) and old_save.plumes.diagnostics().particle_count == 0,"legacy clock retained with declared transient discard")
	var old_seconds: float = original.seconds
	check(original.reconfigure(Air.preset("archipelago")),"live weather edit admits prepared new fields")
	check(original.seconds == old_seconds and original.plumes.diagnostics().particle_count == 0,"retune preserves weather clock with explicit transient reset")
	measurements = {"snapshot_json_bytes":encoded.to_utf8_buffer().size(),"snapshot_puffs":before.regional_state.plumes.particles.size(),
		"snapshot_emitters":before.regional_state.plumes.sources.size(),"snapshot_finite_wind_sources":before.regional_state.source_wind.dynamic.size(),
		"retained_cloud_cells":before.regional_state.clouds.cloud.size(),"post_restore_host_steps":240,"maximum_air_delta":maximum_air_delta,
		"scope":"same-runtime retained local weather; evicted remote state absent; native thermodynamics/material state unaffected"}
	print("PIXELFLYERS_WEATHER_CONTINUITY_RESULT " + JSON.stringify({"assertions":checks,"failures":failures,"measurements":measurements}))
	quit(0 if failures.is_empty() else 1)

func spatial_configuration_round_trip() -> void:
	var config: Dictionary = Air.preset("expedition",Vector2(1024,512))
	# A real float32 position loses one float64 ULP in engine JSON parsing.
	# The donor already samples its Vector2 value: retain that physical value.
	config.lab_primitives[2].center[0] = 245.75999450683594
	var reference = Wind.new()
	check(reference.configure(Air._lab_config(config)),"raw authored donor reference configures")
	var live = Runtime.new()
	check(live.configure(config,Vector2(1024,512),Vector2(300,300)),"spatial canonical configuration accepted")
	var before: Dictionary = live.snapshot()
	var decoded: Variant = JSON.parse_string(JSON.stringify(before,"",true,true))
	var restored = Runtime.new()
	check(restored.restore(decoded),"full precision spatial JSON state reconstructs")
	check(StateValues.equivalent(before,restored.snapshot()),"entire accepted snapshot exactly equivalent after spatial reconstruction")
	for at_tick: int in [0,1,17,30,59,120,360]:
		for point: Vector2 in [Vector2(100,100),Vector2(245.76,256),Vector2(500,300),Vector2(900,100)]:
			var expected: Vector2 = reference.velocity(point,at_tick)
			check(live.air.velocity(point,float(at_tick)/30.0)==expected,"canonical storage leaves actual donor vector samples unchanged")
			check(restored.air.velocity(point,float(at_tick)/30.0)==expected,"reconstructed field matches actual spatial sampling exactly")
