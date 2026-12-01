extends SceneTree

const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func calm() -> Dictionary:
	var config: Dictionary = Wind.default_config()
	config.prevailing = [0.0, 0.0]
	config.shear = [0.0, 0.0]
	config.turbulence = 0.0
	return config


func field_for(primitive: Dictionary, prevailing: Vector2 = Vector2.ZERO):
	var field = Wind.new()
	var config: Dictionary = calm()
	config.prevailing = [float(prevailing.x), float(prevailing.y)]
	config.primitives = [primitive]
	check(field.configure(config), "single source admits: " + str(primitive.kind))
	return field


func run() -> void:
	var field = Wind.new()
	var config: Dictionary = calm()
	check(field.configure(config), "quiet configuration admitted")
	check(field.velocity(Vector2(200, 400), 8000) == Vector2.ZERO, "quiet field stays still without hidden wind")
	var reference: Dictionary = field.sample(Vector2(200, 1024), 0)
	check(reference.valid and reference.density == 1.0, "reference density is dimensionless authored density")
	check(field.sample(Vector2(200, 0), 0).density < reference.density, "density decreases with altitude")
	check(field.sample(Vector2(200, 0), 0).temperature_proxy < reference.temperature_proxy, "temperature lapse responds to altitude")
	check(not field.sample(Vector2(NAN, 4), 0).valid, "nonfinite position refuses sample")
	check(not field.sample(Vector2.ZERO, -1).valid, "negative semantic tick refuses sample")
	check(not field.sample(Vector2.ZERO, Wind.MAX_TICK + 1).valid, "unsupported semantic tick refuses sample")
	check(field.velocity(Vector2(INF, 0), 0) == Vector2.ZERO, "invalid velocity query safely returns zero")
	check(not field.advance(-1) and field.diagnostics().last_advance_tick == 0, "invalid advance preserves semantic clock")
	check(field.advance(90) and not field.advance(89), "advance refuses clock reversal")
	var snapshot: Dictionary = field.configuration()
	for bad: Array in [["turbulence", NAN], ["turbulence_scale", 0], ["prevailing", [INF, 0]],
		["humidity_proxy", 2], ["seed", 0.5], ["turbulence_period_ticks", 0], ["unrecognized", 1]]:
		var refused: Dictionary = config.duplicate(true)
		refused[bad[0]] = bad[1]
		check(not field.configure(refused), "invalid configuration refused: " + str(bad[0]))
		check(field.configuration() == snapshot, "refused configuration preserves accepted state: " + str(bad[0]))
	snapshot.prevailing[0] = 300.0
	check(field.configuration().prevailing[0] == 0.0, "configuration returns an independent copy")

	var thermal: Dictionary = Wind.make_primitive("thermal", Vector2(400, 500), Vector2(100, 250), 64.0, "lift")
	field = field_for(thermal)
	var lift: Dictionary = field.sample(Vector2(400, 500), 0)
	check(lift.velocity == Vector2(0, -64) and lift.vertical_flow == 64.0, "thermal exposes positive vertical flow and negative y velocity")
	check(lift.temperature_proxy > field.sample(Vector2(600, 500), 0).temperature_proxy, "thermal contributes local temperature proxy")
	check(field.velocity(Vector2(500, 500), 0) == Vector2.ZERO, "thermal compact support reaches exact zero at edge")
	check(field.velocity(Vector2(499.9, 500), 0).length() < 0.001, "thermal edge has smooth vanishing strength")
	var down: Dictionary = Wind.make_primitive("downdraft", Vector2(400, 500), Vector2(100, 250), 48.0, "sink")
	field = field_for(down)
	check(field.sample(Vector2(400, 500), 0).vertical_flow == -48.0, "downdraft is complementary descending flow")

	var gust: Dictionary = Wind.make_primitive("gust", Vector2(100, 500), Vector2(40, 100), 80.0, "front")
	gust.start_tick = 30
	gust.lifetime_ticks = 120
	gust.propagation = [90.0, 0.0]
	gust.direction = [0.6, -0.8]
	field = field_for(gust)
	check(field.velocity(Vector2(100, 500), 29) == Vector2.ZERO, "gust absent before its authored start")
	check(field.velocity(Vector2(100, 500), 30) == Vector2.ZERO, "gust starts without a discontinuous impulse")
	var travelling: Vector2 = field.velocity(Vector2(190, 500), 60)
	check(travelling.is_equal_approx(Vector2(48, -64)), "gust propagates spatially with authored direction and strength")
	check(field.velocity(Vector2(100, 500), 60) == Vector2.ZERO, "propagating gust leaves its old location")
	check(field.velocity(Vector2(457, 500), 149).length() < 0.3, "finite gust fades smoothly near expiry")
	check(field.velocity(Vector2(460, 500), 150) == Vector2.ZERO, "gust expires at exclusive end tick")

	var vortex: Dictionary = Wind.make_primitive("vortex", Vector2(500, 500), Vector2(100, 100), 80.0, "eddy")
	field = field_for(vortex)
	check(field.velocity(Vector2(500, 500), 0) == Vector2.ZERO, "vortex has a finite stationary core")
	check(field.velocity(Vector2(550, 500), 0).y > 0.0 and absf(field.velocity(Vector2(550, 500), 0).x) < 0.001, "vortex motion is tangential")
	check(field.velocity(Vector2(450, 500), 0).y < 0.0, "opposing vortex sides circulate coherently")
	check(field.velocity(Vector2(600, 500), 0) == Vector2.ZERO, "vortex ends at finite support")

	var ridge: Dictionary = Wind.make_primitive("ridge", Vector2(500, 900), Vector2(300, 200), 32.0, "ridge")
	field = field_for(ridge, Vector2(24, 0))
	check(field.velocity(Vector2(350, 800), 0).y < -1.0, "ridge lifts wind on windward slope")
	check(field.velocity(Vector2(650, 800), 0).y > 1.0, "ridge descends on lee slope")
	check(field.velocity(Vector2(500, 100), 0) == Vector2(24, 0), "ridge influence attenuates away with altitude")
	check(field.velocity(Vector2(799.99, 850), 0).distance_to(field.velocity(Vector2(800.01, 850), 0)) < 0.01, "ridge and lee rotor fade at lateral support boundary")
	check(field.velocity(Vector2(350, 838.115), 0).distance_to(field.velocity(Vector2(350, 838.135), 0)) < 0.01, "ridge proxy fades across its authored terrain surface")
	field = field_for(ridge, Vector2(-24, 0))
	check(field.velocity(Vector2(650, 800), 0).y < -1.0, "reversed wind swaps windward ridge lift")
	check(field.velocity(Vector2(350, 800), 0).y > 1.0, "reversed wind swaps lee descent")
	field = field_for(ridge)
	check(field.velocity(Vector2(350, 800), 0) == Vector2.ZERO, "ridge creates no wind in otherwise still air")

	field = field_for(Wind.make_primitive("valley", Vector2(500, 700), Vector2(180, 100), 12.0, "corridor"), Vector2(20, 0))
	check(field.velocity(Vector2(500, 700), 0).x == 32.0, "valley corridor accelerates existing horizontal wind")
	field = field_for(Wind.make_primitive("canopy", Vector2(500, 700), Vector2(180, 100), 40.0, "trees"), Vector2(20, 0))
	check(field.velocity(Vector2(500, 700), 0).x < 20.0, "canopy reduces local prevailing wind")
	field = field_for(Wind.make_primitive("sea_breeze", Vector2(500, 700), Vector2(180, 100), 12.0, "shore"))
	check(field.velocity(Vector2(500, 700), 0).x == 12.0, "sea breeze is a local directed source")
	check(field.sample(Vector2(500, 700), 0).humidity_proxy > field.sample(Vector2(800, 700), 0).humidity_proxy, "sea breeze carries a local humidity proxy")

	_test_turbulence()
	_test_dynamic_sources()
	_test_capacity_and_extremes()
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "wind", "checks": checks, "failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)


func _test_turbulence() -> void:
	var field = Wind.new()
	var twin = Wind.new()
	var config: Dictionary = calm()
	config.seed = 4831
	config.turbulence = 30.0
	check(field.configure(config) and twin.configure(config), "independent seeded fields configure")
	var samples: Array[Vector2] = []
	var maximum_divergence: float = 0.0
	var maximum_speed: float = 0.0
	for index: int in 128:
		var point := Vector2(40.0 + index * 61.75, 80.0 + fposmod(index * 31.25, 800.0))
		var tick: int = index * 7
		var value: Vector2 = field.velocity(point, tick)
		samples.append(value)
		maximum_speed = maxf(maximum_speed, value.length())
		var dx: Vector2 = field.turbulence_velocity(point + Vector2(0.5, 0), tick) - field.turbulence_velocity(point - Vector2(0.5, 0), tick)
		var dy: Vector2 = field.turbulence_velocity(point + Vector2(0, 0.5), tick) - field.turbulence_velocity(point - Vector2(0, 0.5), tick)
		maximum_divergence = maxf(maximum_divergence, absf(dx.x + dy.y))
	check(maximum_divergence < 0.00015, "turbulence numerical divergence stays near zero away from float quantization")
	check(maximum_speed <= 30.0001, "multiscale turbulence respects its summed amplitude bound")
	for index: int in range(127, -1, -1):
		var point := Vector2(40.0 + index * 61.75, 80.0 + fposmod(index * 31.25, 800.0))
		check(twin.velocity(point, index * 7) == samples[index], "seeded field is independent of sample order " + str(index))
	var point := Vector2(811, 349)
	check(field.velocity(point, 0) == field.velocity(point, int(config.turbulence_period_ticks)), "clock-wrap endpoint is exactly continuous")
	var before_seam: float = field.velocity(point, 359).distance_to(field.velocity(point, 360))
	var after_seam: float = field.velocity(point, 360).distance_to(field.velocity(point, 361))
	check(before_seam < 3.0 and after_seam < 3.0, "adjacent semantic ticks do not jump at turbulence clock wrap")
	check(field.velocity(point, 70).distance_to(field.velocity(point + Vector2(0.01, 0.01), 70)) < 0.02, "nearby positions see coherent flow")
	config.seed = 4832
	check(twin.configure(config) and twin.velocity(point, 70) != field.velocity(point, 70), "different seed changes coherent structure")
	var saved: Vector2 = field.velocity(point, 70)
	field.velocity(Vector2(8192, 1024), 700000)
	check(field.velocity(point, 70) == saved, "fast distant query does not activate or disturb local weather")


func _test_dynamic_sources() -> void:
	var field = Wind.new()
	var twin = Wind.new()
	check(field.configure(calm()) and twin.configure(calm()), "dynamic source independent instances configure")
	var source: Dictionary = {"kind": "thermal", "center": [300.0, 500.0], "radius": [80.0, 160.0], "strength": 70.0, "lifetime_ticks": 60}
	check(field.emit(source, 10) and twin.emit(source, 10), "dynamic finite heat column admitted")
	source.strength = 0.0
	check(field.velocity(Vector2(300, 500), 30).y == -70.0, "source is copied on admission")
	check(field.sample(Vector2(300, 500), 30) == twin.sample(Vector2(300, 500), 30), "same dynamic event history reproduces sample")
	check(field.velocity(Vector2(300, 500), 9) == Vector2.ZERO, "future dynamic source stays inactive before start")
	check(field.advance(70) and field.diagnostics().dynamic_sources == 0, "expired dynamic source is reclaimed")
	check(field.diagnostics().expired_sources == 1, "expiry is observable")
	check(field.velocity(Vector2(300, 500), 70) == Vector2.ZERO, "quiet field returns after transient expiry")
	check(not field.emit({"kind": "thermal"}, 69), "source cannot be inserted behind the advanced clock")
	check(not field.emit({"kind": "thermal", "lifetime_ticks": 0}, 70), "dynamic unbounded lifetime refused")
	check(not field.emit({"kind": "thermal", "lifetime_ticks": 1}, 70), "subsample zero-impulse source refused")
	check(not field.emit({"kind": "thermal", "strength": INF}, 70), "nonfinite dynamic source refused")
	check(not field.emit({"kind": "gust", "direction": [0, 0]}, 70), "zero gust direction refused")
	check(not field.emit({"kind": "vacuum"}, 70), "unknown dynamic source kind refused")
	check(field.configure(calm()), "explicit configure resets clock and retained dynamics")
	check(field.emit({"kind": "gust", "lifetime_ticks": 60}, 0), "reset admits initial-time event again")
	var copied: Array[Dictionary] = field.source_descriptors()
	copied[0].strength = 0.0
	check(field.source_descriptors()[0].strength == 32.0, "diagnostic source descriptors cannot mutate field authority")
	check(field.configure(calm()) and field.diagnostics().dynamic_sources == 0 and field.diagnostics().query_count == 0, "configure resets source and work counters")


func _test_capacity_and_extremes() -> void:
	var field = Wind.new()
	check(field.configure(calm()), "capacity test configures")
	for index: int in Wind.MAX_DYNAMIC:
		check(field.emit({"kind": "thermal", "id": "dynamic-" + str(index), "lifetime_ticks": 60}, 0), "dynamic slot admitted " + str(index))
	check(not field.emit({"kind": "thermal"}, 0), "dynamic overflow refused instead of silently replacing a source")
	check(field.diagnostics().dynamic_sources == 32, "dynamic resident count is capped")
	check(field.velocity(Vector2.ZERO, 20).length() <= Wind.MAX_VELOCITY + 0.001, "overlapping dynamic flow obeys global speed cap")
	check(field.advance(60) and field.diagnostics().dynamic_sources == 0, "all capacity slots are reclaimed at expiry")
	check(field.emit({"kind": "thermal"}, 60), "reclaimed capacity admits later sources")
	var config: Dictionary = calm()
	for index: int in Wind.MAX_AUTHORED:
		config.primitives.append(Wind.make_primitive("thermal", Vector2(500, 500), Vector2(500, 500), 320.0, "authored-" + str(index)))
	check(field.configure(config), "maximum authored source count admitted")
	check(field.velocity(Vector2(500, 500), 0).length() <= Wind.MAX_VELOCITY + 0.001, "overlapping authored sources obey total speed limit")
	config.primitives.append(Wind.make_primitive("thermal", Vector2.ZERO, Vector2.ONE, 1.0, "overflow"))
	check(not field.configure(config) and field.diagnostics().authored_sources == 32, "authored overflow preserves accepted bounded field")
	check(not field.emit({"kind": "thermal", "id": "authored-0"}, 0), "dynamic and authored identities cannot collide")
	var malformed: Dictionary = calm()
	var invalid: Dictionary = Wind.make_primitive("thermal", Vector2.ZERO, Vector2.ONE, 1.0, "invalid")
	invalid.radius[0] = 0.0
	malformed.primitives = [invalid]
	check(not field.configure(malformed), "zero-radius source refused")
	invalid.radius[0] = 1.0
	invalid.start_tick = Wind.MAX_TICK
	invalid.lifetime_ticks = 10
	check(not field.configure(malformed), "source lifetime cannot exceed supported clock range")
	check(field.configure(Wind.default_config()), "extreme queries use clean default field")
	var all_finite: bool = true
	for index: int in 512:
		var tick: int = index * 4000000
		var sample: Dictionary = field.sample(Vector2(index * 8192.0, -index * 2048.0), tick)
		all_finite = all_finite and sample.valid and sample.velocity.is_finite() and is_finite(float(sample.density)) and float(sample.density) >= 0.0
	check(all_finite, "long semantic time and multi-world distances remain finite")
	check(field.diagnostics().resident_field_tiles == 0 and field.diagnostics().full_world_updates == 0, "analytic weather never allocates distant tiles or full-world updates")
