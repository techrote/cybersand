extends SceneTree

# HYDROMECHANICS-002 focused contract for the opt-in flotation calm control and
# the optional thrust-line bow-rise gain. Pure GDScript; no World or Rapier.
const Calm = preload("res://scripts/pixelboat_flotation_damping.gd")
const Rig = preload("res://scripts/physical_actor_rig.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const Controller = preload("res://scripts/pixelboat_controller.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FLOTATION_CALM "+label)
	print("FLOTATION_CALM_CHECK ",label," ",ok)

func receipt(fraction: float, flow: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"area":100.0, "wet_area":100.0*fraction, "mean_flow":flow}

func shaft_case(gain: float, command: float, omega: float, local_velocity: Vector2, angle: float, label: String) -> void:
	var dt := 1.0/60.0
	var mass := 3.5
	var inertia := 1000.0
	var mount := Vector2(-26,8)
	var velocity := local_velocity.rotated(angle) # COM velocity relative to sampled Water.
	var arm := mount.rotated(angle)
	var speed := (velocity+Vector2(-omega*arm.y,omega*arm.x)).dot(Vector2.RIGHT.rotated(angle))
	var tuning := Boat.boat_defaults()
	tuning.thrust_pitch = gain
	tuning.shaft_power = 1.0
	var controller: Variant = Controller.new()
	check(controller.configure(tuning,220.0), label+" configures")
	controller.throttle = command
	var r: Dictionary = controller.advance({"move":Vector2(0,-command),"boat":{}},angle,mount,1.0,dt,omega,inertia,speed,mass)
	# Independent work of the RETURNED force and moment, not its power readback.
	var force: Vector2 = r.force
	var torque := float(r.torque) # No steering/brace is commanded in this fixture.
	var power := force.dot(velocity)+torque*omega
	var work := power*dt+0.5*dt*dt*(force.length_squared()/mass+torque*torque/inertia)
	check(bool(r.valid) and is_finite(work) and work<=float(r.shaft_step_work_limit)+0.00001, label+" actual wrench work obeys shaft budget")
	check(absf(float(r.propulsive_power)-power)<=0.00001*maxf(1.0,absf(power)), label+" power readback includes gained rotation")
	check(absf(float(r.propulsive_step_work)-work)<=0.00001*maxf(1.0,absf(work)), label+" finite work readback matches actual wrench")

func test_shaft_power() -> void:
	# Previously gain 4 reported 1/60 work but applied 0.0624183 (3.745x budget).
	shaft_case(4.0,1.0,0.0,Vector2.ZERO,0.0,"stationary gain 4 counterexample")
	for gain: float in [0.0,1.0,2.5,4.0]:
		for command: float in [-1.0,1.0]:
			for omega: float in [-3.0,3.0]:
				shaft_case(gain,command,omega,Vector2(command*20.0,-2.0),0.61,
					"gain %.1f command %.0f omega %.0f" % [gain,command,omega])
	# An explicit unity gain has exactly the same force, moment and readback as
	# an absent gain, with and without the optional finite shaft-power control.
	for rating: float in [0.0,8800.0]:
		var responses := []
		for explicit: bool in [false,true]:
			var tuning := Boat.boat_defaults()
			if explicit: tuning.thrust_pitch = 1.0
			if rating>0.0: tuning.shaft_power = rating
			var controller: Variant = Controller.new()
			controller.configure(tuning,220.0)
			controller.throttle = -1.0
			responses.append(controller.advance({"move":Vector2(0,1),"boat":{}},0.0,Vector2(-26,8),1.0,1.0/60.0,3.0,1000.0,-44.0,3.5))
		check(responses[0]==responses[1], "unity/absent gain exact response at shaft rating "+str(rating))
	var invalid: Variant = Controller.new()
	var tuning := Boat.boat_defaults()
	tuning.thrust_pitch = 4.0
	tuning.shaft_power = 1.0
	invalid.configure(tuning)
	check(not bool(invalid.advance({"boat":{}},0.0,Vector2(-26,8),1.0,1.0/60.0,NAN,1000.0,0.0,3.5).valid), "gained wrench refuses nonfinite rotation")

func _initialize() -> void:
	var dt := 1.0/60.0
	# Off is exactly zero.
	var off := Calm.response(receipt(0.5), Vector2(3,7), 2.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.0, dt)
	check(off.impulse == Vector2.ZERO and off.torque == 0.0, "tau 0 is the unchanged response")
	# Heave-only default leaves pitch untouched (thrust bow-rise and player torque).
	var heave := Calm.response(receipt(0.5), Vector2(3,7), 2.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.4, dt)
	check(heave.torque == 0.0, "heave calm does not damp pitch by default")
	check(heave.impulse.x == 0.0 and heave.impulse.y < 0.0, "heave calm opposes downward relative motion only")
	var expected := 0.4*0.02*156.0*40.0*1.0*dt*7.0
	check(is_equal_approx(-heave.impulse.y, expected), "heave impulse = tau rho g L w v dt")
	# Passive in the Water frame: zero relative vertical motion, zero response.
	var riding := Calm.response(receipt(0.5, Vector2(0,7)), Vector2(3,7), 0.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.4, dt)
	check(riding.impulse == Vector2.ZERO, "no response when moving with sampled Water")
	for vy: float in [-30.0, -1.0, 0.5, 12.0]:
		var r := Calm.response(receipt(0.4), Vector2(0,vy), 0.0, 5.0, 900.0, 156.0, 0.02, 40.0, 1.0, dt)
		check(r.impulse.y*vy <= 0.0, "dissipative for vertical speed "+str(vy))
		# Never removes more than half of the relative speed in one step.
		check(absf(r.impulse.y)/5.0 <= 0.5*absf(vy)+1e-9, "no overshoot for vertical speed "+str(vy))
	# Free-surface weight: none in air or fully submerged.
	check(Calm.response(receipt(0.0), Vector2(0,5), 1.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.4, dt, 0.4).impulse == Vector2.ZERO, "dry hull unaffected")
	check(Calm.response(receipt(1.0), Vector2(0,5), 1.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.4, dt, 0.4).impulse == Vector2.ZERO, "fully submerged body unaffected")
	# Explicit pitch calm is separate and dissipative.
	var pitch := Calm.response(receipt(0.5), Vector2.ZERO, 2.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.0, dt, 0.2)
	check(pitch.torque < 0.0 and pitch.impulse == Vector2.ZERO, "explicit pitch calm opposes rotation only")
	check(absf(pitch.torque) <= 0.5*900.0*2.0+1e-9, "pitch calm cannot overshoot")
	# Bounds and invalid inputs.
	check(not Calm.valid_tau(-0.1) and not Calm.valid_tau(1.1) and not Calm.valid_tau(NAN) and not Calm.valid_tau("0.2"), "tau bounded 0..1 numeric")
	check(Calm.response(receipt(0.5), Vector2(INF,0), 0.0, 5.0, 900.0, 156.0, 0.02, 40.0, 0.4, dt).impulse == Vector2.ZERO, "non-finite velocity refused")
	check(is_equal_approx(Calm.waterline_length([{"center":Vector2(-4,0),"size":Vector2(30,6)},{"center":Vector2(10,2),"size":Vector2(8,4)}]), 33.0), "waterline length spans the body rectangles")
	check(Calm.waterline_length([{"center":Vector2.ZERO,"size":Vector2(4,200)}])==4.0, "damping length is local X span, not longest extent")
	# Review options: absent keys keep the original admission; bad values refuse.
	var options := {"response":"LA-SELECTIVE","budget":20.0,"mass_multiplier":1.0,"inertia_multiplier":1.0}
	check(Rig.valid_review_options(options), "original options unchanged")
	options.flotation_damping = 0.4
	options.flotation_pitch_damping = 0.0
	check(Rig.valid_review_options(options), "calm options admitted")
	options.flotation_damping = 2.0
	check(not Rig.valid_review_options(options), "out-of-range calm refused")
	# Boat tuning: thrust_pitch is optional and bounded; defaults omit it.
	check(not Boat.boat_defaults().has("thrust_pitch"), "defaults omit thrust_pitch (saves unchanged)")
	var tuning := Boat.boat_defaults()
	tuning.thrust_pitch = 2.5
	check(Boat.validate_boat(tuning).is_empty(), "thrust_pitch admitted")
	tuning.thrust_pitch = 5.0
	check(not Boat.validate_boat(tuning).is_empty(), "thrust_pitch bounded")
	# Bow-rise gain scales only the thrust-line moment.
	var torques := []
	for gain: float in [1.0, 2.5]:
		var controller: Variant = Controller.new()
		var t := Boat.boat_defaults()
		if gain != 1.0: t.thrust_pitch = gain
		controller.configure(t, 250.0)
		controller.throttle = 1.0
		var r: Dictionary = controller.advance({"move":Vector2(0,-1),"boat":{}},0.0,Vector2(-26,8),1.0,dt,0.0,900.0,0.0,5.0)
		torques.append(r)
	if torques.size() == 2 and torques[0].get("valid",false) and torques[1].get("valid",false):
		check(torques[0].force == torques[1].force, "bow-rise gain leaves thrust force unchanged")
		check(is_equal_approx(float(torques[1].torque), 2.5*float(torques[0].torque)), "bow-rise gain scales the thrust moment")
	else:
		check(false, "controller produced a valid thrust response")
	test_shaft_power()
	print("FLOTATION_CALM_RESULT ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(1 if failures else 0)
