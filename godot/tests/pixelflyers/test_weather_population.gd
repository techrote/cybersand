extends SceneTree
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const DT: float = 1.0/60.0
var checks: int = 0
var failures: Array[String] = []
var measurements: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("WEATHER_POPULATION: " + message)

func population(capacity: int) -> void:
	var weather = Runtime.new()
	var config: Dictionary = Air.preset("storm_front")
	config.transport.particle_capacity = capacity
	check(weather.configure(config,Vector2(8192,1024),Vector2(800,500)),"dense source weather configures")
	for index: int in capacity/128:
		check(weather.emit({"id":"burst-"+str(index),"kind":"smoke","position":Vector2(800,500),
			"burst":128,"rate":0.0,"radius":16.0,"heat":1.0,"amount":1.0,"puff_lifetime_ticks":90}).accepted,"full bounded burst admitted")
	for index: int in 32:
		check(weather.emit({"id":"thermal-"+str(index),"kind":"thermal","center":[800.0,500.0],
			"radius":[100.0,200.0],"strength":12.0,"lifetime_ticks":60}).accepted,"bounded finite source admitted")
	check(weather.plumes.diagnostics().particle_count == capacity,"puff population reaches exact selected capacity")
	check(weather.source_wind.dynamic_source_count() == 32,"finite wind reaches exact source capacity")
	check(not weather.emit({"id":"overflow-puff","kind":"dust","position":Vector2(800,500),"burst":1}).accepted,"over-capacity puff refused with retained old pool")
	check(not weather.emit({"id":"overflow-wind","kind":"thermal","center":[800.0,500.0],"radius":[100.0,200.0],"strength":12.0,"lifetime_ticks":60}).accepted,"over-capacity finite field refused")
	var samples: Array[int] = []
	for step: int in 90:
		var result: Dictionary = weather.advance(DT,Vector2(800,500))
		check(result.accepted,"full-pool shared transport step")
		check(weather.plumes.diagnostics().particle_count <= capacity and weather.source_wind.dynamic_source_count() <= 32,"dense populations stay bounded")
		check(Vector2(weather.sample(Vector2(800,490)).wind).length() <= 320.001,"all finite disturbances share bounded final air")
		samples.append(int(result.get("update_usec",0)))
	var saved: Dictionary = weather.snapshot()
	var reopened = Runtime.new()
	check(reopened.restore(JSON.parse_string(JSON.stringify(saved,"",true,true))),"dense full population reconstructs")
	check(reopened.plumes.diagnostics().particle_count == weather.plumes.diagnostics().particle_count,"dense reconstruction retains every admitted puff")
	check(weather.advance(DT,Vector2(7000,500)).accepted,"high-speed distant focus activation")
	check(weather.plumes.diagnostics().particle_count == 0,"all off-window puffs retire, with no unbounded historical reservoir")
	var old_air: WeakRef = weakref(weather.air)
	var old_clouds: WeakRef = weakref(weather.clouds)
	var old_plumes: WeakRef = weakref(weather.plumes)
	var old_cache: WeakRef = weakref(weather.grid)
	var old_sources: WeakRef = weakref(weather.source_wind)
	check(weather.reconfigure(Air.preset("clear")),"ordinary retuning prepares and retires old weather owners")
	for retired: WeakRef in [old_air,old_clouds,old_plumes,old_cache,old_sources]:
		check(retired.get_ref() == null,"replaced owner is actually released (no callback reference cycle)")
	samples.sort()
	measurements.append({"puff_capacity":capacity,"finite_wind_sources":32,"host_steps":90,
		"median_update_usec":samples[samples.size()/2],"p95_update_usec":samples[floori(samples.size()*0.95)],
		"p99_update_usec":samples[floori(samples.size()*0.99)],"maximum_update_usec":samples.back(),
		"snapshot_bytes":JSON.stringify(saved).to_utf8_buffer().size(),"native_material_writes":0})

func admission_budget() -> void:
	var weather = Runtime.new()
	var config: Dictionary = Air.preset("clear")
	config.transport = {"enabled":true}
	check(weather.configure(config,Vector2(8192,1024),Vector2(500,500)),"explicit transport budget configures")
	var dose: Dictionary = {"kind":"humidity","position":Vector2(500,500),"radius":8.0,"amount":0.01}
	for index: int in 64: check(weather.emit(dose).accepted,"within common semantic-tick source budget")
	check(not weather.emit(dose).accepted,"sixty-fifth source attempt refused")
	var restored = Runtime.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(weather.snapshot(),"",true,true))),"exhausted admission counter reconstructs")
	check(not restored.emit(dose).accepted,"reconstruction cannot silently replenish current-tick admission budget")
	check(restored.advance(DT,Vector2(500,500)).accepted and not restored.emit(dose).accepted,"half transport step cannot replenish budget")
	check(restored.advance(DT,Vector2(500,500)).accepted and restored.emit(dose).accepted,"next actual transport tick replenishes bounded budget")

func world_extent_independence() -> void:
	var a = Runtime.new()
	var b = Runtime.new()
	var config: Dictionary = Air.preset("expedition")
	check(a.configure(config,Vector2(8192,1024),Vector2(500,400)) and b.configure(config,Vector2(524288,1024),Vector2(500,400)),"same field admitted at small and large outer width")
	for step: int in 120:
		var focus := Vector2(500+step*40,400)
		check(a.advance(DT,focus).accepted and b.advance(DT,focus).accepted,"matched regional focus step")
		check(a.clouds.state_digest() == b.clouds.state_digest(),"local cloud laws do not scan or depend on outer world width")
		check(a.sample(focus).wind == b.sample(focus).wind,"identical authored air remains width-independent")
	check(a.grid.diagnostics().samples_built == b.grid.diagnostics().samples_built,"regional cache work count is independent of world width")

func run() -> void:
	population(512)
	population(2048)
	admission_budget()
	world_extent_independence()
	print("PIXELFLYERS_WEATHER_POPULATION_RESULT " + JSON.stringify({"assertions":checks,"failures":failures,"measurements":measurements,
		"scope":"bounded scripted atmospheric pools; timings on shared cloud host exclude rendering, native World and aircraft physics"}))
	quit(0 if failures.is_empty() else 1)
