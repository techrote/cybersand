extends SceneTree
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const DT: float = 1.0 / 60.0
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const WindLab = preload("res://scripts/atmosphere_lab/wind_field.gd")
var assertions: int = 0
var failures: Array[String] = []
var measurements: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_FLIGHT: " + message)

func motion(velocity: Vector2 = Vector2(100.0, 0.0), angle: float = -0.1) -> Dictionary:
	return {"position": Vector2(100.0, 400.0), "velocity": velocity, "angle": angle,
		"angular_velocity": 0.0, "mass": 2.0, "inertia": 200.0, "center_of_mass": Vector2.ZERO}

func air(density: float = 1.0, wind: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"valid": true, "density": density, "wind": wind}

func test_configuration() -> void:
	var flight = Flight.new()
	for id: String in Flight.MODELS:
		check(flight.configure(Flight.default_profile(id)), "default " + id + " profile admitted")
	var previous: Dictionary = flight.configuration()
	check(not flight.configure({"max_thrust": NAN}), "nonfinite thrust rejected")
	check(flight.configuration() == previous, "failed config preserves accepted profile")
	check(not flight.configure({"unreviewed_field": 12}), "unknown field rejected")
	var bad: Dictionary = Flight.default_profile("surfaces")
	bad.surfaces.append(bad.surfaces[0].duplicate(true))
	check(not flight.configure(bad), "duplicate aerodynamic surface identity rejected")
	check(flight.configure({"model": "thrust", "max_thrust": 500.0}), "bounded partial profile accepts defaults")
	for input: Dictionary in [{"torque": NAN}, {"thrust": 1.1}, {"pump": 1}, {"assistance": "teleport"}, {"surprise": false}]:
		check(not flight.advance(motion(), input, air(), DT).valid, "malformed control refused")
	check(not flight.advance(motion(), {}, air(), 1.0).valid, "oversized time step refused")
	var bad_motion: Dictionary = motion()
	bad_motion.angle = 1.0e300
	check(not flight.advance(bad_motion, {}, air(), DT).valid, "unrepresentable rotation refused")
	check(not flight.advance(motion(), {}, air(), DT, {"aerodynamic_surfaces": [{"id": "main_wing", "area_fraction": -0.1, "center": Vector2.ZERO}]}).valid,
		"negative geometric area refused")

func test_aerodynamic_invariants() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "lumped", "max_thrust": 0.0}), "lumped model configures")
	var ordinary: Dictionary = flight.advance(motion(), {}, air(), DT)
	var half_density: Dictionary = flight.advance(motion(), {}, air(0.5), DT)
	var tailwind: Dictionary = flight.advance(motion(), {}, air(1.0, Vector2(20.0, 0.0)), DT)
	var vacuum: Dictionary = flight.advance(motion(), {}, air(0.0), DT)
	check(ordinary.valid and ordinary.lift.y < 0.0, "positive angle of attack yields upward force")
	check(absf(Vector2(ordinary.lift).dot(Vector2(100.0, 0.0))) < 0.001, "lift does no work along relative airflow")
	check(Vector2(ordinary.drag).dot(Vector2(100.0, 0.0)) < 0.0, "drag opposes relative flow")
	check(Vector2(half_density.lift).distance_to(Vector2(ordinary.lift) * 0.5) < 0.001, "half air density halves lift")
	check(Vector2(half_density.drag).distance_to(Vector2(ordinary.drag) * 0.5) < 0.001, "half air density halves drag")
	check(Vector2(tailwind.lift).distance_to(Vector2(ordinary.lift) * 0.64) < 0.001, "tailwind gives independent squared-airspeed ratio")
	check(Vector2(vacuum.lift) == Vector2.ZERO and Vector2(vacuum.drag) == Vector2.ZERO, "vacuum has no aerodynamic forces")
	var carried: Dictionary = flight.advance(motion(Vector2(40.0, 15.0)), {}, air(1.0, Vector2(40.0, 15.0)), DT)
	check(Vector2(carried.lift) == Vector2.ZERO and Vector2(carried.drag) == Vector2.ZERO, "co-moving air has zero force")
	var braked: Dictionary = flight.advance(motion(), {"airbrake": true}, air(), DT)
	check(Vector2(braked.drag).length() > Vector2(ordinary.drag).length() * 3.0, "airbrake increases physical drag")
	var flapped: Dictionary = flight.advance(motion(), {"flaps": true}, air(), DT)
	check(Vector2(flapped.lift).length() > Vector2(ordinary.lift).length(), "flaps increase attached-flow lift")
	var stall: Dictionary = flight.advance(motion(Vector2(100.0, 0.0), -1.45), {}, air(), DT)
	check(stall.surfaces[0].stalled and Vector2(stall.drag).length() > Vector2(ordinary.drag).length() * 4.0, "high incidence gives separated high-drag flow")
	check(Vector2(stall.lift).length() < Vector2(ordinary.lift).length(), "broadside stall loses useful lift")
	var recovered: Dictionary = flight.advance(motion(), {}, air(), DT)
	check(not recovered.surfaces[0].stalled and Vector2(recovered.lift).is_equal_approx(ordinary.lift), "recovery restores response without sticky state")
	var shifted: Dictionary = motion()
	shifted.center_of_mass = Vector2(7.0, -1.0)
	var central: Dictionary = flight.advance(shifted, {}, air(), DT, {"aerodynamic_surfaces": [{"id": "main_wing", "area_fraction": 1.0, "center": Vector2(-1.0, -2.0)}]})
	check(absf(float(central.aerodynamic_torque)) < 0.001, "lumped approximation applies force centrally despite shifted actual COM")
	flight.configure({"model": "lumped", "max_thrust": 0.0, "lumped_at_center_of_mass": false})
	var offset: Dictionary = flight.advance(shifted, {}, air(), DT, {"aerodynamic_surfaces": [{"id": "main_wing", "area_fraction": 1.0, "center": Vector2(-1.0, -2.0)}]})
	check(absf(float(offset.aerodynamic_torque)) > 10.0, "optional off-center region retains material centroid torque")
	measurements.aerodynamics = {"ordinary_lift": ordinary.lift, "ordinary_drag": ordinary.drag,
		"tailwind_lift": tailwind.lift, "half_density_lift": half_density.lift,
		"stall_lift": stall.lift, "stall_drag": stall.drag, "airbrake_drag": braked.drag}

func test_material_geometry() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "surfaces", "max_thrust": 0.0}), "distributed model configures")
	var intact: Dictionary = flight.advance(motion(), {}, air(), DT)
	var change: Dictionary = {"aerodynamic_surfaces": [
		{"id": "main_wing", "area_fraction": 0.5, "center": Vector2(2.0, -1.0)},
		{"id": "tail", "area_fraction": 1.0, "center": Vector2(-8.0, 0.0)}]}
	var damaged: Dictionary = flight.advance(motion(), {}, air(), DT, change)
	check(damaged.surfaces[0].area == intact.surfaces[0].area * 0.5, "occupancy fraction changes wing area")
	check(Vector2(damaged.surfaces[0].lift).distance_to(Vector2(intact.surfaces[0].lift) * 0.5) < 0.001, "half material area yields half wing lift")
	check(absf(float(damaged.aerodynamic_torque) - float(intact.aerodynamic_torque)) > 10.0, "material centroid changes aerodynamic torque")
	var shifted: Dictionary = motion()
	shifted.center_of_mass = Vector2(3.0, 0.0)
	var moved_com: Dictionary = flight.advance(shifted, {}, air(), DT)
	check(absf(float(moved_com.aerodynamic_torque) - float(intact.aerodynamic_torque)) > 10.0, "COM shift changes surface lever arms")
	var all_gone: Dictionary = {"surface_availability": {"main_wing": 0.0, "tail": 0.0}}
	check(Vector2(flight.advance(motion(), {}, air(), DT, all_gone).lift) == Vector2.ZERO, "absent wing cells means zero lift")
	var sum_force := Vector2.ZERO
	var sum_torque: float = float(damaged.control_torque)
	for entry: Dictionary in damaged.forces:
		sum_force += Vector2(entry.force)
		sum_torque += (Vector2(entry.offset) - Vector2(damaged.center_of_mass_world_offset)).cross(Vector2(entry.force))
	check(sum_force.distance_to(damaged.total_force) < 0.001, "force entries sum to owner force")
	check(absf(sum_torque - float(damaged.total_torque)) < 0.001, "offset and control torque sum without double-count")
	measurements.material_geometry = {"intact_lift": intact.lift, "changed_lift": damaged.lift,
		"intact_torque": intact.aerodynamic_torque, "changed_torque": damaged.aerodynamic_torque,
		"com_shift_torque": moved_com.aerodynamic_torque}

func test_controls() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "thrust", "body_drag_area": 0.0}), "thrust model configures")
	var state: Dictionary = motion(Vector2.ZERO, 0.0)
	var ordinary: Dictionary = flight.advance(state, {}, air(), DT)
	var pump: Dictionary = flight.advance(state, {"pump": true}, air(), DT)
	var light: Dictionary = flight.advance(state, {"unweight": true}, air(), DT)
	var both: Dictionary = flight.advance(state, {"pump": true, "unweight": true}, air(), DT)
	check(pump.mass == ordinary.mass and pump.inertia == ordinary.inertia, "Pump leaves inertial mass/inertia unchanged")
	check(Vector2(pump.effective_weight).y == 624.0 and Vector2(pump.gravity_modifier).y == 312.0, "Pump doubles loading with exact additive force")
	check(absf(Vector2(light.effective_weight).y - 62.4) < 0.001, "Unweight sets bounded local effective load")
	check(Vector2(both.gravity_modifier) == Vector2.ZERO and both.gravity_multiplier == 1.0, "simultaneous controls restore ordinary gravity")
	for _tick: int in range(60):
		ordinary = flight.advance(state, {"thrust": 1.0}, air(), DT)
	check(Vector2(ordinary.thrust).y < -639.0, "throttle spools up actual thrust")
	var boost: Dictionary = flight.advance(state, {"thrust": 1.0, "boost": true}, air(), DT)
	check(boost.boost_active and Vector2(boost.thrust).length() > Vector2(ordinary.thrust).length() * 1.9, "boost adds bounded thrust")
	for _tick: int in range(180):
		boost = flight.advance(state, {"thrust": 1.0, "boost": true}, air(), DT)
	check(not boost.boost_active, "held boost cannot retrigger indefinitely")
	flight.cancel()
	var cancelled: Dictionary = flight.advance(state, {}, air(), DT)
	check(Vector2(cancelled.thrust) == Vector2.ZERO and not cancelled.boost_active, "cancel clears throttle/boost")
	var glide: Dictionary = flight.advance(state, {"thrust": 1.0, "glide": true}, air(), DT)
	check(Vector2(glide.thrust) == Vector2.ZERO and not glide.powered, "glide disables held propulsion")
	var no_engine: Dictionary = flight.advance(state, {"thrust": 1.0, "boost": true}, air(), DT, {"propulsion_fraction": 0.0})
	check(Vector2(no_engine.thrust) == Vector2.ZERO, "destroyed propulsion produces zero thrust")
	state.angular_velocity = 2.0
	var spinning: Dictionary = flight.advance(state, {}, air(), DT)
	var braced: Dictionary = flight.advance(state, {"brace": true}, air(), DT)
	check(float(braced.total_torque) < float(spinning.total_torque), "Brace adds opposing torque")
	flight.configure({"max_thrust": 1000000.0, "max_acceleration": 100.0, "body_drag_area": 0.0})
	state.angular_velocity = 0.0
	var saturated: Dictionary = flight.advance(state, {"thrust": 1.0, "pump": true}, air(), DT)
	check(saturated.force_scale < 1.0 and Vector2(saturated.gravity_modifier).y == 312.0, "saturation cannot weaken gravity modifier")

	flight.configure({"model": "thrust", "assistance": "hover"})
	var damaged_hover: Dictionary = flight.advance(state, {}, air(), DT, {"propulsion_fraction": 0.1})
	check((Vector2(damaged_hover.thrust) + Vector2(damaged_hover.assistance_force)).length() <= 64.001, "assistance shares actual damaged propulsion capacity")
	var huge_motion: Dictionary = motion(Vector2(1.0e30, -1.0e30), 0.0)
	var extreme: Dictionary = flight.advance(huge_motion, {"assistance": "altitude"}, air(), DT)
	check(extreme.valid and Vector2(extreme.total_force).is_finite(), "finite overspeed cannot overflow assisted-force arithmetic")

func test_atmosphere() -> void:
	var atmosphere = Atmosphere.new()
	check(atmosphere.configure({"density": 1.0, "reference_y": 1024.0, "density_scale_height": 1024.0}), "altitude atmosphere configures")
	var low: Dictionary = atmosphere.sample(Vector2(200.0, 1024.0), 0.0)
	var high: Dictionary = atmosphere.sample(Vector2(200.0, 0.0), 0.0)
	check(absf(float(low.density) - 1.0) < 0.000001 and absf(float(high.density) - exp(-1.0)) < 0.000001,
		"one scale height gives independent exponential density oracle")
	check(atmosphere.configure(Atmosphere.preset("thermals", Vector2(1024, 1024))), "thermal configures")
	var up: Dictionary = atmosphere.sample(Vector2(512.0, 563.2), 2.0)
	var outside: Dictionary = atmosphere.sample(Vector2(0.0, 0.0), 2.0)
	check(Vector2(up.thermal).y < -74.9 and Vector2(outside.thermal) == Vector2.ZERO, "thermal has rising core and no distant force")
	check(atmosphere.configure(Atmosphere.preset("storm")), "storm configures")
	var a: Dictionary = atmosphere.sample(Vector2(3400, 400), 12.3)
	var b: Dictionary = atmosphere.sample(Vector2(3400, 400), 12.3)
	check(a.wind == b.wind and a.density == b.density and a.turbulence == b.turbulence, "same sample/seed/time reproducible")
	var c: Dictionary = atmosphere.sample(Vector2(3410, 410), 12.4)
	check(a.wind != c.wind and Vector2(a.wind).length() <= Atmosphere.MAX_WIND, "wind varies within hard bound")
	var previous: Dictionary = atmosphere.configuration()
	check(not atmosphere.configure({"turbulence": INF}) and atmosphere.configuration() == previous, "invalid config preserves accepted field")
	check(not atmosphere.sample(Vector2(NAN, 0.0), 0.0).valid, "nonfinite sample refused")
	var timing: Array[int] = []
	for tick: int in range(2000):
		var sample: Dictionary = atmosphere.sample(Vector2(tick * 4, 400), tick * DT)
		timing.append(int(sample.sample_usec))
	timing.sort()
	measurements.atmosphere = {"sampling_calls": timing.size(), "median_usec": timing[timing.size() / 2],
		"p95_usec": timing[int(timing.size() * 0.95)], "reference_density": low.density,
		"one_scale_height_density": high.density, "thermal_core": up.thermal, "storm_sample": a.wind}

func test_wind_lab_preflight() -> void:
	var field = Atmosphere.new()
	var flight = Flight.new()
	check(flight.configure({"model": "lumped", "max_thrust": 0.0}), "matched lab force profile")
	var expected: Dictionary = {"lab_clear": Vector2.ZERO, "lab_headwind": Vector2(-20,0),
		"lab_tailwind": Vector2(20,0), "lab_crosswind": Vector2(0,20)}
	var force_cases: Dictionary = {}
	for id: String in expected:
		check(field.configure(Atmosphere.preset(id)), "Wind Lab preset " + id)
		var sample: Dictionary = field.sample(motion().position, DT)
		check(bool(sample.valid) and sample.wind == expected[id], "matched ambient velocity " + id)
		var receipt: Dictionary = flight.advance(motion(), {}, sample, DT)
		check(receipt.valid and receipt.relative_velocity == Vector2(100,0) - Vector2(expected[id]),
			"actual air-relative force input " + id)
		force_cases[id] = receipt
	check(float(force_cases.lab_headwind.airspeed) > float(force_cases.lab_clear.airspeed)
		and float(force_cases.lab_tailwind.airspeed) < float(force_cases.lab_clear.airspeed), "head/tail airspeed ordering")
	check(field.configure(Atmosphere.preset("lab_gust_damage")), "bounded authored Wind Lab field")
	var position := Vector2(8192 * 0.12, 1024 * 0.35)
	var left: Dictionary = field.sample(position, 2.0 / 30.0)
	var right: Dictionary = field.sample(position, 3.0 / 30.0)
	var middle: Dictionary = field.sample(position, 2.5 / 30.0)
	check(middle.valid and middle.field_samples == 2 and Vector2(middle.wind).distance_to(Vector2(left.wind).lerp(Vector2(right.wind),0.5)) < 0.001,
		"two bounded donor queries interpolate the 30 Hz semantic field")
	check(field.sample(position, 2.5 / 30.0).wind == middle.wind, "same semantic sample reproducible")
	var prior: Dictionary = field.configuration()
	var incompatible: Dictionary = prior.duplicate(true)
	incompatible.gust_amplitude = 10.0
	check(not field.configure(incompatible) and field.configuration() == prior, "mixed backend refusal preserves accepted configuration")
	check(not field.sample(position, 1.0e100).valid, "donor clock overflow refused")
	check(field.configure(Atmosphere.preset("clear")) and not field.sample(position, DT).has("backend"),
		"legacy weather remains available after lab field")
	var material: Dictionary = {"aerodynamic_surfaces": [{"id":"main_wing","area_fraction":1.0,
		"supported_fraction":0.25,"center":Vector2.ZERO}], "control_authority":0.25}
	var response: Dictionary = flight.advance(motion(), {"torque":0.5}, air(), DT, material)
	var intact: Dictionary = flight.advance(motion(), {"torque":0.5}, air(), DT)
	check(response.valid and response.surfaces[0].area_fraction == 0.25 and response.surfaces[0].retained_area_fraction == 1.0,
		"supported-area contract distinguishes support from retained material")
	check(is_equal_approx(float(response.steering_torque), float(intact.steering_torque) * 0.25),
		"control authority scales active steering")
	material.control_authority = 1.5
	check(not flight.advance(motion(), {}, air(), DT, material).valid, "out-of-range authority refused")
	measurements.wind_lab_preflight = {"cases":force_cases,"interpolated_wind":middle.wind}


func test_glide_assistance() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "surfaces", "max_thrust": 0.0, "angular_damping": 0.0}),
		"unpowered glide assistance configures without changing profile schema")
	var input: Dictionary = {"glide": true, "assistance": "glide"}
	var state: Dictionary = motion(Vector2(80.0, 0.0), -0.1)
	state.angular_velocity = 0.5
	var full: Dictionary = flight.advance(state, input, air(), DT)
	check(full.valid and not full.powered and full.thrust == Vector2.ZERO and full.assistance_force == Vector2.ZERO,
		"glide assistance creates no propulsion or translational force")
	check(absf(float(full.stabilisation_torque) + 700.0) < 0.001 and full.assistance_control_scale == 1.0,
		"unpowered rotation damping follows bounded inertia-times-gain oracle")
	flight.reset()
	state.velocity = Vector2(40.0, 0.0)
	var slow: Dictionary = flight.advance(state, input, air(), DT)
	check(absf(float(slow.stabilisation_torque) - float(full.stabilisation_torque) * 0.25) < 0.001,
		"half airspeed provides quarter glide-assist dynamic-pressure authority")
	flight.reset()
	state.velocity = Vector2(80.0, 0.0)
	var thin: Dictionary = flight.advance(state, input, air(0.5), DT)
	check(absf(float(thin.stabilisation_torque) - float(full.stabilisation_torque) * 0.5) < 0.001,
		"half density halves glide-assist pressure authority")
	for field: Dictionary in [air(0.0), air(1.0, state.velocity)]:
		flight.reset()
		var no_air: Dictionary = flight.advance(state, input, field, DT)
		check(no_air.stabilisation_torque == 0.0 and no_air.assistance_control_scale == 0.0,
			"vacuum or co-moving air supplies no fictional aerodynamic assistance")
	flight.reset()
	var broken: Dictionary = flight.advance(state, input, air(), DT, {"control_authority": 0.0, "propulsion_fraction": 0.0})
	check(broken.stabilisation_torque == 0.0 and broken.assistance_force == Vector2.ZERO,
		"lost native control linkage disables gliding assistance")
	flight.reset()
	var damaged: Dictionary = flight.advance(state, input, air(), DT, {"control_authority": 0.25, "propulsion_fraction": 0.0})
	check(absf(float(damaged.stabilisation_torque) - float(full.stabilisation_torque) * 0.25) < 0.001,
		"remaining native controls retain bounded gliding assistance after engine loss")
	check(Flight.validate_continuation(flight.continuation_state(), flight.configuration()).is_empty(),
		"new glide controller targets retain validated continuation compatibility")
	flight.reset()
	var prior_mode: Dictionary = flight.advance(state, {"glide": true, "assistance": "attitude"}, air(), DT)
	check(prior_mode.stabilisation_torque == 0.0 and prior_mode.assistance_force == Vector2.ZERO,
		"existing powered assistance mode preserves its original unpowered baseline")
	measurements.glide_assistance = {"full_torque": full.stabilisation_torque, "half_speed_torque": slow.stabilisation_torque,
		"half_density_torque": thin.stabilisation_torque, "quarter_control_torque": damaged.stabilisation_torque}


func test_assistance_strength() -> void:
	var legacy: Dictionary = Flight.default_profile("thrust")
	legacy.erase("assistance_scale")
	check(Flight.validate(legacy).is_empty(), "existing full profiles remain valid without optional assistance scale")
	var flight = Flight.new()
	check(flight.configure(legacy) and flight.configuration().assistance_scale == 1.0,
		"legacy profile configuration preserves full established assistance")
	for invalid: Variant in [-0.01, 1.01, NAN, true, "half"]:
		check(not flight.configure({"assistance_scale": invalid}), "invalid optional assistance scale refused")
	var state: Dictionary = motion(Vector2(80.0, 0.0), -0.1)
	state.angular_velocity = 0.5
	var observed: Dictionary = {}
	for mode: String in ["attitude", "velocity", "hover", "altitude", "glide"]:
		var input: Dictionary = {"assistance": mode, "target_velocity": Vector2(40.0, -20.0), "target_altitude": 500.0}
		var results: Dictionary = {}
		for strength: float in [0.0, 0.5, 1.0]:
			check(flight.configure({"model": "thrust", "body_drag_area": 0.0, "assistance_scale": strength}),
				"bounded assistance strength configures")
			results[str(strength)] = flight.advance(state, input, air(), DT)
		var full: Dictionary = results["1.0"]
		var half: Dictionary = results["0.5"]
		var zero: Dictionary = results["0.0"]
		check(zero.stabilisation_torque == 0.0 and zero.assistance_force == Vector2.ZERO,
			mode + " zero strength revokes only optional assistance")
		check(absf(float(half.stabilisation_torque) - float(full.stabilisation_torque) * 0.5) < 0.001
			and Vector2(half.assistance_force).distance_to(Vector2(full.assistance_force) * 0.5) < 0.001,
			mode + " half strength halves assistance before shared force envelopes")
		check(zero.damping_torque == full.damping_torque and zero.mass == full.mass and zero.inertia == full.inertia,
			mode + " assistance scale preserves passive damping and mass properties")
		observed[mode] = {"full_force": full.assistance_force, "half_force": half.assistance_force,
			"full_torque": full.stabilisation_torque, "half_torque": half.stabilisation_torque,
			"zero_control_scale": zero.assistance_control_scale}
	flight.configure({"model": "thrust", "assistance_scale": 0.0})
	var direct: Dictionary = flight.advance(state, {"thrust": 1.0, "torque": 1.0}, air(), DT)
	check(Vector2(direct.thrust).length() > 0.0 and direct.steering_torque == 600.0,
		"zero assistance strength retains direct thrust and steering controls")
	measurements.assistance_strength = observed


func test_actuator_continuation() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "surfaces", "thrust_response_seconds": 0.6, "assistance": "altitude"}),
		"continuation fixture configures")
	var state: Dictionary = motion(Vector2(100.0, 0.0), -0.1)
	for tick: int in range(90):
		check(flight.advance(state, {"thrust": 0.7, "torque": 0.3, "boost": tick >= 80, "target_altitude": 500.0}, air(), DT).valid,
			"continuation warmup advances real actuator response")
	var saved: Dictionary = flight.continuation_state()
	check(saved.thrust_level > 0.5 and saved.boost_remaining > 0.0 and saved.boost_cooldown > saved.boost_remaining,
		"snapshot retains nontrivial actuator response and cooldown")
	check(saved.assist_mode == "altitude" and saved.assist_altitude == 500.0 and absf(float(saved.assist_angle) - float(state.angle)) > 0.1,
		"snapshot retains accumulated attitude target and mode")
	check(not saved.has("boost_held") and saved.size() == Flight.CONTINUATION_KEYS.size(), "continuation excludes all held inputs")
	var restored = Flight.new()
	check(restored.configure(flight.configuration()), "restored force model configures same profile")
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(saved, "", true, true))
	check(Flight.validate_continuation(decoded, flight.configuration()).is_empty() and restored.restore_continuation(decoded),
		"actual JSON encode/decode restores bounded actuator state")
	for tick: int in range(30):
		var original: Dictionary = flight.advance(state, {}, air(), DT)
		var continued: Dictionary = restored.advance(state, {}, air(), DT)
		check(original.total_force == continued.total_force and original.total_torque == continued.total_torque
			and original.throttle == continued.throttle and original.boost_cooldown == continued.boost_cooldown,
			"restored actuator targets reproduce released-input forces without replaying held commands")
	var stable: Dictionary = restored.continuation_state()
	for mutation: Dictionary in [{"version": true}, {"thrust_level": 1.1}, {"thrust_level": -0.9},
		{"boost_remaining": -1.0}, {"boost_cooldown": 100.0}, {"assist_angle": INF},
		{"assist_mode": "teleport"}, {"assist_altitude": 1.0e20}, {"boost_held": true}]:
		var invalid: Dictionary = stable.duplicate(true)
		invalid.merge(mutation, true)
		check(not restored.restore_continuation(invalid) and restored.continuation_state() == stable,
			"invalid continuation refuses atomically without changing accepted actuator state")
	check(restored.restore_continuation(saved), "active boost state restores for cooldown check")
	var fresh_press: Dictionary = restored.advance(state, {"boost": true}, air(), DT)
	check(float(fresh_press.boost_remaining) < float(saved.boost_remaining), "fresh boost press cannot bypass restored cooldown")
	restored.cancel()
	var cancelled: Dictionary = restored.continuation_state()
	check(cancelled.thrust_level == 0.0 and cancelled.boost_remaining == 0.0 and cancelled.boost_cooldown == 0.0
		and cancelled.assist_mode == "manual" and cancelled.assist_angle == 0.0 and cancelled.assist_altitude == 0.0,
		"ordinary cancel still clears response and controller targets")
	measurements.actuator_continuation = {"saved": saved, "released_input_endpoint": stable,
		"fresh_press_boost_remaining": fresh_press.boost_remaining, "cancelled": cancelled}


func test_regional_control_and_drag() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "surfaces", "max_thrust": 0.0}), "functional-damage force profile")
	var regions: Array = [
		{"id": "main_wing", "area_fraction": 1.0, "supported_fraction": 1.0, "attached_fraction": 1.0, "center": Vector2.ZERO, "control_authority": 1.0},
		{"id": "tail", "area_fraction": 1.0, "supported_fraction": 1.0, "attached_fraction": 1.0, "center": Vector2(-8.0, 0.0), "control_authority": 1.0}]
	var intact: Dictionary = {"aerodynamic_surfaces": regions, "control_authority": 1.0}
	var passive: Dictionary = flight.advance(motion(), {}, air(), DT, intact)
	var active: Dictionary = flight.advance(motion(), {"trim": -0.5, "flaps": true, "torque": 0.5}, air(), DT, intact)
	var broken: Dictionary = intact.duplicate(true)
	broken.aerodynamic_surfaces[1].control_authority = 0.0
	broken.control_authority = 0.0
	var loss: Dictionary = flight.advance(motion(), {"trim": -0.5, "flaps": true, "torque": 0.5}, air(), DT, broken)
	check(loss.valid and loss.steering_torque == 0.0, "native linkage loss removes active steering")
	check(loss.surfaces[1].lift == passive.surfaces[1].lift and loss.surfaces[1].drag == passive.surfaces[1].drag,
		"disconnected tail control cannot change trim or flaps but retains passive supported aerodynamics")
	check(loss.surfaces[0].lift == active.surfaces[0].lift, "tail linkage loss preserves independently available main-wing control")
	var unsupported: Dictionary = intact.duplicate(true)
	unsupported.aerodynamic_surfaces[0].supported_fraction = 0.0
	var skin: Dictionary = flight.advance(motion(), {}, air(), DT, unsupported)
	var dynamic_pressure: float = 0.5 * 100.0 * 100.0 * 0.002
	var expected_drag: float = dynamic_pressure * 28.0 * 0.035
	check(skin.surfaces[0].lift == Vector2.ZERO and absf(Vector2(skin.surfaces[0].drag).x + expected_drag) < 0.001,
		"attached unsupported skin retains parasite drag without fictional induced drag or lift")
	unsupported.aerodynamic_surfaces[0].attached_fraction = 0.0
	var detached: Dictionary = flight.advance(motion(), {}, air(), DT, unsupported)
	check(detached.surfaces[0].lift == Vector2.ZERO and detached.surfaces[0].drag == Vector2.ZERO,
		"detached pending-custody matter contributes no parent surface force")
	var root_lost: Dictionary = intact.duplicate(true)
	root_lost.aerodynamic_surfaces[1].supported_fraction = 0.275
	root_lost.aerodynamic_surfaces[1].root_connected = false
	var cable: Dictionary = flight.advance(motion(), {"trim": -0.5, "flaps": true}, air(), DT, root_lost)
	check(cable.surfaces[1].lift == Vector2.ZERO and cable.surfaces[1].control_authority == 0.0
		and Vector2(cable.surfaces[1].drag).length() > 0.0,
		"supported control cable cannot replace disconnected structural root; attached skin still drags")
	var rough: Dictionary = intact.duplicate(true)
	rough.aerodynamic_surfaces[0].drag_multiplier = 2.0
	var damaged: Dictionary = flight.advance(motion(), {}, air(), DT, rough)
	check(damaged.surfaces[0].lift == passive.surfaces[0].lift
		and Vector2(damaged.surfaces[0].drag).distance_to(Vector2(passive.surfaces[0].drag) * 2.0) < 0.001,
		"bounded roughness changes regional drag without inventing lift loss")
	for mutation: Dictionary in [{"control_authority": -0.1}, {"control_authority": NAN}, {"attached_fraction": 0.5}, {"attached_fraction": 1.1}, {"drag_multiplier": 4.1}, {"drag_multiplier": INF}, {"root_connected": 1}, {"linkage_connected": "false"}]:
		var invalid: Dictionary = intact.duplicate(true)
		invalid.aerodynamic_surfaces[0].merge(mutation, true)
		check(not flight.advance(motion(), {}, air(), DT, invalid).valid, "invalid regional function/drag observation refuses whole step")
	check(not flight.advance(motion(), {}, air(), DT, {"body_drag_multiplier": -1.0}).valid,
		"invalid hull drag multiplier refused")
	measurements.regional_function = {"passive_tail": passive.surfaces[1], "broken_tail": loss.surfaces[1],
		"unsupported_skin": skin.surfaces[0], "detached_surface": detached.surfaces[0], "rough_surface": damaged.surfaces[0]}


func test_surface_atmosphere() -> void:
	var flight = Flight.new()
	check(flight.configure({"model": "surfaces", "max_thrust": 0.0}), "spatial-surface flight configures")
	var state: Dictionary = motion(Vector2(100.0, 0.0), -0.1)
	var baseline: Dictionary = flight.advance(state, {}, air(), DT)
	var matched: Dictionary = air()
	matched.surface_samples = [{"id": "main_wing", "wind": Vector2.ZERO, "density": 1.0},
		{"id": "tail", "wind": Vector2.ZERO, "density": 1.0}]
	var explicit: Dictionary = flight.advance(state, {}, matched, DT)
	check(explicit.valid and explicit.total_force == baseline.total_force and explicit.total_torque == baseline.total_torque,
		"explicit uniform local samples preserve undamaged force baseline exactly")
	var spatial: Dictionary = matched.duplicate(true)
	spatial.surface_samples[0].wind = Vector2(20.0, 0.0)
	spatial.surface_samples[0].density = 0.5
	spatial.surface_samples[1].wind = Vector2(-20.0, 0.0)
	var sampled: Dictionary = flight.advance(state, {}, spatial, DT)
	check(sampled.valid and Vector2(sampled.surfaces[0].lift).distance_to(Vector2(baseline.surfaces[0].lift) * 0.32) < 0.001,
		"local wing density and tailwind follow independent rho*v-squared oracle")
	check(Vector2(sampled.surfaces[1].lift).distance_to(Vector2(baseline.surfaces[1].lift) * 1.44) < 0.001,
		"tail uses its own headwind without applying body-centre wind twice")
	check(Vector2(sampled.surfaces[0].relative_velocity) == Vector2(80.0, 0.0)
		and Vector2(sampled.surfaces[1].relative_velocity) == Vector2(120.0, 0.0), "surface relative-air receipts differ spatially")
	check(sampled.wind == baseline.wind and sampled.airspeed == baseline.airspeed, "body-centre instrumentation retains its own sample")
	state.angle = 0.0
	state.angular_velocity = 2.0
	state.center_of_mass = Vector2(2.0, -1.0)
	var material: Dictionary = {"aerodynamic_surfaces": [
		{"id": "main_wing", "area_fraction": 0.5, "center": Vector2(5.0, -1.0)},
		{"id": "tail", "area_fraction": 1.0, "center": Vector2(-8.0, 0.0)}]}
	var points: Array = flight.sampling_points(state, material)
	var rotating: Dictionary = flight.advance(state, {}, spatial, DT, material)
	check(points.size() == 2 and points[0].position == Vector2(state.position) + Vector2(5.0, -1.0),
		"sampling uses surviving material centroid in world coordinates")
	check(Vector2(rotating.surfaces[0].point_velocity) == Vector2(100.0, 6.0)
		and Vector2(rotating.surfaces[1].point_velocity) == Vector2(98.0, -20.0), "surface velocity includes independent omega-cross-lever oracle")
	check(Vector2(rotating.surfaces[0].relative_velocity) == Vector2(80.0, 6.0)
		and Vector2(rotating.surfaces[1].relative_velocity) == Vector2(118.0, -20.0), "rotating point velocity subtracts its own ambient wind")
	for index: int in range(points.size()):
		check(points[index].offset == rotating.surfaces[index].offset, "sample and application offset are identical")
		check(Vector2(rotating.surfaces[index].drag).dot(Vector2(rotating.surfaces[index].relative_velocity)) <= 0.0,
			"local drag opposes actual local relative air")
	var invalid_sets: Array = [[], [matched.surface_samples[0]],
		[matched.surface_samples[0], matched.surface_samples[0]],
		[{"id": "missing", "wind": Vector2.ZERO, "density": 1.0}, matched.surface_samples[1]],
		[{"id": "main_wing", "wind": Vector2(NAN, 0.0), "density": 1.0}, matched.surface_samples[1]],
		[{"id": "main_wing", "wind": Vector2.ZERO, "density": -1.0}, matched.surface_samples[1]],
		[{"id": "main_wing", "wind": Vector2.ZERO, "density": 1.0, "valid": false}, matched.surface_samples[1]],
		[{"id": "main_wing", "wind": Vector2.ZERO, "density": 1.0, "valid": 1}, matched.surface_samples[1]]]
	for invalid: Array in invalid_sets:
		var malformed: Dictionary = air()
		malformed.surface_samples = invalid
		check(not flight.advance(state, {}, malformed, DT).valid, "incomplete, duplicate or invalid local atmosphere refused")
	check(flight.configure({"model": "lumped"}), "central lumped surface configures")
	points = flight.sampling_points(state, material)
	check(points.size() == 1 and points[0].position == Vector2(state.position) + Vector2(state.center_of_mass),
		"lumped COM approximation samples at actual force application point")
	check(flight.configure({"model": "thrust"}) and flight.sampling_points(state).is_empty(),
		"thrust-only model requests no wing samples")
	measurements.surface_atmosphere = {"uniform_force": explicit.total_force, "spatial_force": sampled.total_force,
		"spatial_torque": sampled.total_torque, "rotating_surfaces": rotating.surfaces}


func test_rotational_drag_budget() -> void:
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.max_thrust = 0.0
	profile.gravity = 0.0
	profile.angular_damping = 0.0
	profile.body_drag_area = 0.0
	profile.post_stall_drag = 0.0
	profile.aero_scale = 0.1
	profile.surfaces = [{"id": "main_wing", "offset": [20.0, 0.0], "area": 1000.0,
		"incidence": 0.0, "lift_slope": 0.0, "camber": 0.0, "drag_coefficient": 8.0,
		"induced_drag": 0.0, "stall_angle": 0.3}]
	var flight = Flight.new()
	check(flight.configure(profile), "bounded high-drag rotational specimen configures")
	var state: Dictionary = motion(Vector2.ZERO, 0.0)
	state.angular_velocity = 0.3
	var force: Dictionary = flight.advance(state, {}, air(), DT)
	var point_mass: float = 1.0 / (1.0 / 2.0 + 20.0 * 20.0 / 200.0)
	var expected_drag: float = 0.8 * point_mass * 6.0 / DT * 1000.0 / 1000.01
	check(force.valid and absf(Vector2(force.surfaces[0].drag).length() - expected_drag) < 0.001,
		"surface drag budget includes inverse rotational mass at the actual point")
	var after_velocity: Vector2 = Vector2(force.total_force) * DT / 2.0
	var after_omega: float = 0.3 + float(force.total_torque) * DT / 200.0
	var initial_energy: float = 0.5 * 200.0 * 0.3 * 0.3
	var final_energy: float = after_velocity.length_squared() + 0.5 * 200.0 * after_omega * after_omega
	var after_point_velocity: Vector2 = after_velocity + Vector2(0.0, 20.0 * after_omega)
	check(final_energy <= initial_energy + 0.00001,
		"still-air drag cannot inject kinetic energy through rotational overshoot")
	check(after_point_velocity.dot(Vector2(0.0, 6.0)) >= 0.0,
		"bounded isolated surface drag does not reverse its local flow in one step")
	measurements.rotational_drag = {"initial_energy": initial_energy, "final_energy": final_energy,
		"expected_point_mass": point_mass, "expected_drag": expected_drag, "actual_drag": force.surfaces[0].drag,
		"after_velocity": after_velocity, "after_angular_velocity": after_omega, "after_point_velocity": after_point_velocity}


func test_manual_pressure_authority() -> void:
	var flight = Flight.new()
	var legacy: Dictionary = Flight.default_profile("lumped")
	legacy.erase("manual_aero_control_speed")
	check(Flight.validate(legacy).is_empty() and flight.configure(legacy), "legacy direct steering profile retained")
	var controls: Dictionary = {"torque": 0.5, "assistance": "manual"}
	var ordinary: Dictionary = flight.advance(motion(Vector2.ZERO), controls, air(), DT)
	check(ordinary.valid and ordinary.steering_torque == 300.0, "legacy stationary manual torque unchanged")
	check(not flight.configure({"manual_aero_control_speed": -1.0}), "negative manual reference refused")
	check(flight.configure({"model": "lumped", "manual_aero_control_speed": 100.0}), "pressure steering opt-in admitted")
	var fast: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(), DT)
	var slow: Dictionary = flight.advance(motion(Vector2(50,0)), controls, air(), DT)
	var thin: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(0.5), DT)
	var damage: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(), DT, {"control_authority":0.25})
	var tail: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(1.0,Vector2(50,0)), DT)
	var vacuum: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(0.0), DT)
	var carried: Dictionary = flight.advance(motion(Vector2(100,0)), controls, air(1.0,Vector2(100,0)), DT)
	var excess: Dictionary = flight.advance(motion(Vector2(1000,0)), controls, air(), DT)
	check(fast.valid and fast.steering_torque == 300.0, "reference speed reaches rated torque")
	check(slow.steering_torque == 75.0 and tail.steering_torque == 75.0, "half relative speed gives quarter authority")
	check(thin.steering_torque == 150.0 and damage.steering_torque == 75.0, "density and structural linkage scale separately")
	check(vacuum.steering_torque == 0.0 and carried.steering_torque == 0.0, "no dynamic pressure means no manual aero torque")
	check(excess.steering_torque == 300.0 and excess.manual_control_scale == 1.0, "manual authority capped at rated torque")
	check(Flight.validate_continuation(flight.continuation_state(), flight.configuration()).is_empty(), "pressure authority needs no new actuator state")
	measurements.manual_pressure = {"reference":fast.steering_torque,"half_speed":slow.steering_torque,"half_density":thin.steering_torque,"damaged":damage.steering_torque}


func test_wind_sample_consistency() -> void:
	var field = Atmosphere.new()
	for id: String in ["expedition", "thermal_frontier", "canyon", "archipelago", "storm_front", "stratos"]:
		check(field.configure(Atmosphere.preset(id)), "wind reuse preset " + id)
		for index: int in range(64):
			var position := Vector2(float(index * 127), float(100 + index * 13 % 800))
			var seconds: float = float(index * 17) / 60.0
			var sample: Dictionary = field.sample(position, seconds)
			check(sample.valid and Vector2(sample.wind).distance_to(field.velocity(position, seconds)) < 0.001,
				"full and velocity-only field agree: " + id + "/" + str(index))
			check(sample.wind == field.sample(position, seconds).wind, "repeat semantic sample " + id + "/" + str(index))


func test_renaissance_expeditions() -> void:
	var field = Atmosphere.new()
	for id: String in ["alpine_soaring","canyon_descent","thermal_archipelago","storm_corridor","industrial_airlift","mountain_wave"]:
		for extent: Vector2i in [Environments.DEFAULTS[id],Vector2i(512,512)]:
			var scene: Dictionary = Environments.build(id,extent)
			check(not scene.is_empty(),"new expedition recipe "+id)
			if scene.is_empty(): continue
			check(scene.edits.size() <= Environments.MAX_RECTANGLES and scene.landmarks.size() >= 3,"bounded native terrain and objectives "+id)
			check(field.configure(scene.atmosphere),"new expedition field "+id)
			check(field.sample(scene.spawn,0.5).valid,"valid launch weather "+id)
			for edit: Array in scene.edits:
				var region := Rect2(float(edit[0]),float(edit[1]),float(edit[2]),float(edit[3]))
				check(region.size.x > 0 and region.size.y > 0 and Rect2(Vector2.ZERO,Vector2(extent)).encloses(region),"in-bounds terrain "+id)
				check(int(edit[4])!=Environments.WALL or not region.has_point(scene.spawn),"launch outside terrain "+id)
			for landmark: Dictionary in scene.landmarks:
				check(Rect2(Vector2.ZERO,Vector2(extent)).has_point(landmark.position),"in-bounds landmark "+id)
	var wave = WindLab.new()
	var primitive: Dictionary = WindLab.make_primitive("mountain_wave",Vector2(500,500),Vector2(200,100),40.0,"wave")
	check(wave.configure({"prevailing":[30.0,0.0],"shear":[0.0,0.0],"turbulence":0.0,"primitives":[primitive]}),"mountain wave admits bounded field")
	var rise: Vector2 = wave.velocity(Vector2(550,500),0)
	var sink: Vector2 = wave.velocity(Vector2(450,500),0)
	check(rise.y < -30.0 and sink.y > 30.0,"wave alternating lift and sink")
	check(wave.velocity(Vector2(700,500),0).y==0.0,"wave compact edge")
	check(wave.configure({"prevailing":[-30.0,0.0],"shear":[0.0,0.0],"turbulence":0.0,"primitives":[primitive]}),"reversed wave wind")
	check(wave.velocity(Vector2(550,500),0).y > 30.0,"wave phase reverses with wind")
	measurements.mountain_wave = {"rise":rise,"sink":sink}


func test_single_step_preparation() -> void:
	var old = Flight.new()
	var combined = Flight.new()
	check(old.configure({"model":"surfaces"}) and combined.configure({"model":"surfaces"}),"matched preparation profiles")
	var calls: Array[Vector2] = []
	var sampler := func(point: Vector2) -> Dictionary:
		calls.append(point)
		return air(0.8+point.y*0.0002,Vector2(point.x*0.02,point.y*0.01))
	for tick: int in range(96):
		var state: Dictionary = motion(Vector2(100+tick,-15),0.15)
		state.center_of_mass = Vector2(2,3)
		state.angular_velocity = 0.6
		var material: Dictionary = {"aerodynamic_surfaces":[{"id":"main_wing","area_fraction":1.0,
			"supported_fraction":0.5 if tick>=48 else 1.0,"center":Vector2(3,2) if tick>=48 else Vector2.ZERO,
			"drag_center":Vector2(7,6)}],"control_authority":0.5 if tick>=48 else 1.0}
		var controls: Dictionary = {"thrust":0.5,"torque":-0.3}
		var base: Dictionary = sampler.call(Vector2(state.position)+Vector2(state.center_of_mass).rotated(float(state.angle)))
		var points: Array = old.sampling_points(state,material)
		base.surface_samples = []
		for point: Dictionary in points:
			var sample: Dictionary = sampler.call(point.position)
			sample.id = point.id
			base.surface_samples.append(sample)
		var first: Dictionary = old.advance(state,controls,base,DT,material)
		var old_calls: Array[Vector2] = calls.duplicate()
		calls.clear()
		var receipt: Dictionary = combined.advance_sampled(state,controls,sampler,DT,material)
		var second: Dictionary = receipt.forces
		check(first.valid and second.valid and old_calls==calls,"single-step positions and validity retained "+str(tick))
		first.erase("aerodynamic_usec")
		second.erase("aerodynamic_usec")
		check(first==second and old.continuation_state()==combined.continuation_state(),"exact same-step force and actuator receipt "+str(tick))
		calls.clear()
	var state: Dictionary = motion(Vector2(100,0),0.0)
	state.center_of_mass = Vector2(2,0)
	state.angular_velocity = 1.0
	var material: Dictionary = {"aerodynamic_surfaces":[{"id":"main_wing","area_fraction":1.0,
		"supported_fraction":0.5,"attached_fraction":1.0,"center":Vector2(0,0),"drag_center":Vector2(5,6)}]}
	check(not combined.configure({"separate_drag_centers":0.5}),"non-binary drag mode refused")
	check(combined.configure({"model":"surfaces","separate_drag_centers":1.0,"max_thrust":0.0}),"independent drag proxy admitted")
	var output: Dictionary = combined.advance_sampled(state,{},sampler,DT,material)
	var result: Dictionary = output.forces
	check(result.valid and calls.size()==4,"one COM, two lift and one distinct drag sample")
	if result.valid:
		var wing: Dictionary = result.surfaces[0]
		var drag_point := Vector2(state.position)+Vector2(5,6)
		var expected_relative := Vector2(94,3)-Vector2(drag_point.x*0.02,drag_point.y*0.01)
		check(wing.offset==Vector2.ZERO and wing.drag_offset==Vector2(5,6),"distinct native lift and attached centroids")
		check(Vector2(wing.drag_relative_velocity).distance_to(expected_relative)<0.001,"drag uses its own rotating point and wind")
		check(Vector2(wing.drag).dot(expected_relative)<=0.0,"independent drag opposes local relative air")
		var torque: float = float(result.control_torque)
		for entry: Dictionary in result.forces:
			torque += (Vector2(entry.offset)-Vector2(result.center_of_mass_world_offset)).cross(Vector2(entry.force))
		check(absf(torque-float(result.total_torque))<0.001,"separate drag moment accounted exactly once")
		var bad: Dictionary = output.atmosphere.duplicate(true)
		bad.surface_samples[0].erase("drag_sample")
		check(not combined.advance(state,{},bad,DT,material).valid,"missing distinct point air sample refused")
	measurements.independent_drag = {"valid":result.valid,"samples":calls.size()}


func test_legacy_phase_cache() -> void:
	var shared = Atmosphere.new()
	var fresh = Atmosphere.new()
	for preset_id: String in ["gusts","storm","thermals","clear"]:
		var config: Dictionary = Atmosphere.preset(preset_id)
		config.seed = 713
		check(shared.configure(config),"legacy phase configuration "+preset_id)
		for seconds: float in [0.0,0.5,0.5,8.0,0.5,100.0]:
			for index: int in range(8):
				var point := Vector2(index*149,index*89)
				check(fresh.configure(config),"uncached reference config")
				var a: Dictionary = shared.sample(point,seconds)
				var b: Dictionary = fresh.sample(point,seconds)
				a.erase("sample_usec")
				b.erase("sample_usec")
				check(a==b,"same phase exact point receipt after retune/backward time")
		config.seed = 29
		check(shared.configure(config) and fresh.configure(config),"legacy same-time retune")
		check(shared.sample(Vector2(200,200),100.0).wind==fresh.sample(Vector2(200,200),100.0).wind,
			"configuration change invalidates phase at unchanged time")


func test_bounded_stress() -> void:
	var flight = Flight.new()
	flight.configure({"model": "surfaces"})
	var timing: Array[int] = []
	for tick: int in range(3600):
		var phase: float = tick * 0.04
		var state: Dictionary = motion(Vector2(cos(phase), sin(phase)) * (10.0 + tick * 0.4), wrapf(phase * 0.7, -PI, PI))
		state.angular_velocity = sin(phase * 0.31) * 20.0
		var controls: Dictionary = {"thrust": sin(phase), "torque": cos(phase), "pump": tick % 13 == 0,
			"unweight": tick % 17 == 0, "airbrake": tick % 7 == 0, "brace": tick % 11 == 0,
			"boost": tick % 51 < 4, "flaps": tick % 23 < 4, "trim": sin(phase * 0.5)}
		var receipt: Dictionary = flight.advance(state, controls, air(1.0, Vector2(40.0, -30.0)), DT)
		check(receipt.valid and Vector2(receipt.total_force).is_finite() and is_finite(float(receipt.total_torque)), "finite compound receipt " + str(tick))
		check((Vector2(receipt.total_force) - Vector2(receipt.gravity_modifier)).length() <= 1800.01 and absf(float(receipt.total_torque)) <= 12000.01,
			"bounded compound force/torque " + str(tick))
		timing.append(int(receipt.aerodynamic_usec))
	timing.sort()
	measurements.compound = {"steps": timing.size(), "duration_semantic_seconds": timing.size() * DT,
		"median_usec": timing[timing.size() / 2], "p95_usec": timing[int(timing.size() * 0.95)],
		"max_usec": timing[-1], "scope": "force-helper stress; not actual-body or native-world soak"}

func json_value(value: Variant) -> Variant:
	if value is Vector2:
		return [float(value.x), float(value.y)]
	if value is Dictionary:
		var output: Dictionary = {}
		for key: Variant in value:
			output[str(key)] = json_value(value[key])
		return output
	if value is Array:
		var output: Array = []
		for item: Variant in value:
			output.append(json_value(item))
		return output
	return value

func run() -> void:
	var started: int = Time.get_ticks_usec()
	test_configuration()
	test_aerodynamic_invariants()
	test_material_geometry()
	test_controls()
	test_atmosphere()
	test_wind_lab_preflight()
	test_glide_assistance()
	test_assistance_strength()
	test_rotational_drag_budget()
	test_actuator_continuation()
	test_regional_control_and_drag()
	test_surface_atmosphere()
	test_manual_pressure_authority()
	test_wind_sample_consistency()
	test_renaissance_expeditions()
	test_single_step_preparation()
	test_legacy_phase_cache()
	test_bounded_stress()
	var report: Dictionary = {"suite": "pixelflyers_flight_model", "engine": Engine.get_version_info().string,
		"assertions": assertions, "failures": failures, "passed": failures.is_empty(),
		"wall_seconds": float(Time.get_ticks_usec() - started) / 1000000.0, "measurements": measurements}
	report["flight_source_sha256"] = FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd")
	report["atmosphere_source_sha256"] = FileAccess.get_sha256("res://scripts/pixelflyers/atmosphere.gd")
	report = json_value(report)
	var output_path: String = OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not output_path.is_empty():
		var file = FileAccess.open(output_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t"))
	print("PIXELFLYERS_FLIGHT_REPORT=" + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
