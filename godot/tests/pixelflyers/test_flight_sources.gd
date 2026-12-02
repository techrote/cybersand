extends SceneTree
const Sources = preload("res://scripts/pixelflyers/flight_source_bridge.gd")
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
var checks: int = 0
var failures: Array[String] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)
		push_error("FLIGHT_SOURCE: "+why)
func observed() -> Dictionary:
	return {"id":"engine-2-3","position":Vector2(500,400),"point_velocity":Vector2(120,0),
		"wind":Vector2(30,0),"thrust":Vector2(640,0),"reference_thrust":640.0,
		"propulsion_fraction":1.0,"interval_ticks":3}
func run() -> void:
	var value: Dictionary = observed()
	var translated: Dictionary = Sources.engine(value)
	check(translated.valid and not translated.no_op and translated.sources.size()==1,"actual intact powered observation yields one exhaust burst")
	check(translated.sources[0].rate==0.0 and translated.sources[0].burst==3,"finite observation has no recurring stale-position source")
	check(translated.admitted_residual_velocity==Vector2(54,0),"actual point velocity minus ambient plus exhaust velocity")
	check(not translated.velocity_limited,"ordinary motion inherits exact residual")
	var reversed: Dictionary = value.duplicate(true)
	reversed.thrust = Vector2(-640,0)
	check(Sources.engine(reversed).admitted_residual_velocity==Vector2(126,0),"reversed actual propulsion changes jet direction")
	var fast: Dictionary = value.duplicate(true)
	fast.point_velocity = Vector2(1200,0)
	var limited: Dictionary = Sources.engine(fast)
	check(limited.velocity_limited and limited.requested_residual_velocity==Vector2(1134,0) and limited.admitted_residual_velocity==Vector2(320,0),"donor residual bound and lost motion remain explicit")
	var damaged: Dictionary = value.duplicate(true)
	damaged.propulsion_fraction = 0.5
	damaged.thrust = Vector2(320,0)
	var broken: Dictionary = Sources.engine(damaged)
	check(broken.valid and broken.sources.size()==2 and broken.sources[1].kind=="smoke","powered partial native propulsion support produces admitted damage smoke")
	var off: Dictionary = value.duplicate(true)
	off.thrust = Vector2.ZERO
	check(Sources.engine(off).no_op,"zero actual force never creates powered-engine emission")
	off = value.duplicate(true)
	off.propulsion_fraction = 0.0
	check(Sources.engine(off).no_op,"unsupported propulsion emits no powered proxy")
	for key: String in Sources.KEYS:
		var missing: Dictionary = value.duplicate(true)
		missing.erase(key)
		check(not Sources.engine(missing).valid,"missing observation rejected: "+key)
	for patch: Dictionary in [{"unknown":true},{"position":Vector2(NAN,0)},{"point_velocity":Vector2(20001,0)},
		{"wind":Vector2(321,0)},{"thrust":Vector2(INF,0)},{"reference_thrust":0.0},
		{"propulsion_fraction":1.1},{"interval_ticks":0},{"interval_ticks":16},{"interval_ticks":2.5},{"id":"space forbidden"}]:
		var bad: Dictionary = value.duplicate(true)
		bad.merge(patch,true)
		check(not Sources.engine(bad).valid,"invalid observation rejected "+str(patch))
	var weather = Runtime.new()
	var config: Dictionary = Air.default_config()
	config.wind = [30.0,0.0]
	config.transport = {"enabled":true}
	check(weather.configure(config,Vector2(8192,1024),value.position),"source transport world configures")
	var receipt: Dictionary = Sources.submit_engine(weather,value)
	check(receipt.accepted and receipt.accepted_count==1 and receipt.native_material_writes==0,"actual source admission acknowledged")
	check(weather.plumes.diagnostics().particle_count==3 and weather.plumes.diagnostics().source_count==0,"only finite puffs become owned")
	var before: Array = weather.plumes.snapshot_particles()
	check(weather.advance(1.0/30.0,value.position).accepted,"admitted puffs advance on ordinary weather tick")
	var after: Array = weather.plumes.snapshot_particles()
	for index: int in before.size():
		check(absf(float(after[index].position.x-before[index].position.x)-2.8)<0.0001,"ambient wind applied exactly once to inherited point velocity")
	value.position = Vector2(620,400)
	check(Sources.submit_engine(weather,value).accepted,"same engine identity emits from new actual point without stale refusal")
	check(weather.plumes.diagnostics().particle_count==6 and weather.plumes.diagnostics().source_count==0,"new observation retains no static emitter")
	var last_id: int = int(weather.plumes.snapshot_particles().back().id)
	for step: int in 40: check(weather.advance(1.0/30.0,value.position).accepted,"ordinary retained puff transport")
	check(weather.plumes.diagnostics().particle_count==6 and int(weather.plumes.snapshot_particles().back().id)==last_id,"no more puffs after aircraft observations stop")
	var admission: int = int(weather.snapshot().regional_state.source_attempts)
	off.thrust = Vector2.ZERO
	check(Sources.submit_engine(weather,off).accepted and int(weather.snapshot().regional_state.source_attempts)==admission,"unpowered no-op consumes no source attempt")
	check(not Sources.submit_engine(null,value).valid,"invalid target refused")
	var capacity_config: Dictionary = Air.default_config()
	capacity_config.transport = {"particle_capacity":1}
	var tiny = Runtime.new()
	check(tiny.configure(capacity_config,Vector2(8192,1024),Vector2(500,400)),"partial admission target configures")
	damaged.interval_ticks = 1
	var partial: Dictionary = Sources.submit_engine(tiny,damaged)
	check(partial.partial and partial.accepted_count==1 and partial.refused_count==1 and tiny.plumes.diagnostics().particle_count==1,"partial admission preserves admitted puffs with explicit receipt")
	print("PIXELFLYERS_FLIGHT_SOURCES_RESULT "+JSON.stringify({"assertions":checks,"failures":failures,"scope":"Copied applied propulsion to bounded moving proxy bursts; no native material writes, independent clock or fuel law."}))
	quit(0 if failures.is_empty() else 1)
