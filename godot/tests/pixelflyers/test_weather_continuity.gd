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
	transport_admission_round_trip()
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

func transport_admission_round_trip() -> void:
	var config: Dictionary = Air.preset("gusts",Vector2(512,512))
	config.seed = 713
	var legacy = Runtime.new()
	check(legacy.configure(config,Vector2(512,512),Vector2(240,200)),"legacy analytical runtime configures")
	check(not legacy.transport_enabled,"fresh legacy configuration does not silently enable transported weather")
	var initial_grid: Dictionary = legacy.grid.snapshot_state()
	var initial_cloud_digest: String = legacy.clouds.state_digest()
	for step: int in 24: check(legacy.advance(DT,Vector2(240+step,200)).accepted,"legacy common clock advances")
	check(legacy.tick==12 and legacy.clouds.diagnostics().steps==0 \
		and legacy.plumes.diagnostics().tick==0,"legacy shared time advances without cloud or plume work")
	check(legacy.grid.snapshot_state()==initial_grid and legacy.clouds.state_digest()==initial_cloud_digest,"no hidden transport rebuild for analytical-only flight")
	var disabled: Dictionary = legacy.snapshot()
	check(disabled.configuration.transport.enabled==false,"new disabled snapshot states its admission explicitly")
	var disabled_restore = Runtime.new()
	check(disabled_restore.restore(JSON.parse_string(JSON.stringify(disabled,"",true,true))),"new disabled snapshot reconstructs")
	check(not disabled_restore.transport_enabled and StateValues.equivalent(disabled,disabled_restore.snapshot()),"disabled continuation remains exact rather than migrating to enabled")
	check(disabled.regional_state.seconds_ieee754.length()==16 \
		and disabled.regional_state.seconds_ieee754.hex_decode().decode_double(0)==disabled.seconds,
		"bounded eight-byte clock witness reproduces the actual accepted shared time")
	var bad_clock: Array[Dictionary] = []
	var clock_copy: Dictionary = disabled.duplicate(true)
	clock_copy.regional_state.seconds_ieee754 = "0000000000000000";bad_clock.append(clock_copy)
	clock_copy = disabled.duplicate(true);clock_copy.seconds += 0.000001;bad_clock.append(clock_copy)
	clock_copy = disabled.duplicate(true);clock_copy.regional_state.seconds_ieee754 = "not hexadecimal!";bad_clock.append(clock_copy)
	clock_copy = disabled.duplicate(true);clock_copy.regional_state.seconds_ieee754 = "000000000000f07f";bad_clock.append(clock_copy)
	for bad_value: Dictionary in bad_clock:
		check(not Runtime.validate_snapshot(bad_value).is_empty(),"invalid or inconsistent exact scalar clock is refused")
		check(not disabled_restore.restore(bad_value) and StateValues.equivalent(disabled,disabled_restore.snapshot()),"clock rejection preserves accepted continuation exactly")

	config.transport = {"enabled":true}
	var active = Runtime.new()
	check(active.configure(config,Vector2(512,512),Vector2(240,200)),"explicit legacy transport configures")
	check(active.submit_event({"id":"historic-fire","kind":"fire","position":Vector2(240,200),"radius":12.0,"intensity":0.5,"duration_ticks":90}).complete,"historical active state has actual admitted smoke and finite lift")
	for step: int in 11: check(active.advance(DT,Vector2(240+step,200)).accepted,"warm historical retained transport")
	var expected: Dictionary = active.snapshot()
	var historical: Dictionary = expected.duplicate(true)
	historical.configuration.erase("transport")
	historical.regional_state.erase("seconds_ieee754")
	check(Runtime.validate_snapshot(historical).is_empty(),"prior v2 implicit-on envelope remains valid")
	var migrated = Runtime.new()
	check(migrated.restore(JSON.parse_string(JSON.stringify(historical,"",true,true))),"prior v2 implicit-on state reconstructs")
	check(migrated.transport_enabled and StateValues.equivalent(expected,migrated.snapshot()),"prior v2 state preserves full retained physics and gains explicit enabled configuration")
	for step: int in 36:
		var focus := Vector2(251+step,200)
		check(active.advance(DT,focus).accepted and migrated.advance(DT,focus).accepted,"matched migrated transport advances")
		check(active.clouds.state_digest()==migrated.clouds.state_digest() \
			and close_particles(active.plumes.snapshot_state().particles,migrated.plumes.snapshot_state().particles) \
			and active.sample(focus).wind==migrated.sample(focus).wind,"historical migration preserves actual continued cloud, puff and air evolution")
	var bad: Dictionary = historical.duplicate(true)
	bad.regional_state.clouds.tick = 0
	check(not Runtime.validate_snapshot(bad).is_empty(),"historical implicit-on state still enforces transport clock fences")
	var current: Dictionary = migrated.snapshot()
	var conflicting: Dictionary = historical.configuration.duplicate(true)
	conflicting.transport = {"enabled":false}
	check(not migrated.configure(conflicting,Vector2(512,512),Vector2(240,200),historical),"explicit disabled candidate cannot reinterpret prior implicit-on retained state")
	check(StateValues.equivalent(current,migrated.snapshot()),"rejected historical reinterpretation preserves accepted owner")
	var prior_v1: Dictionary = historical.duplicate(true)
	prior_v1.version = 1
	prior_v1.transient_policy = Runtime.RESTART_POLICY
	prior_v1.erase("regional_state")
	var restart = Runtime.new()
	check(restart.restore(prior_v1) and restart.transport_enabled and restart.plumes.diagnostics().particle_count==0,"prior v1 implicit-on restart keeps its original transport meaning and explicit discard policy")
	var at_seconds: float = migrated.seconds
	check(migrated.reconfigure(Air.preset("gusts",Vector2(512,512))),"new legacy retuning is admitted")
	check(not migrated.transport_enabled and migrated.seconds==at_seconds \
		and migrated.snapshot().configuration.transport.enabled==false,"retuning uses new opt-in semantics without changing shared time")
