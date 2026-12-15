extends RefCounted

# HYDROMECHANICS-002: explicit, opt-in flotation calm control.
#
# Measured cause (docs/operations/pixelboats-hydromechanics-002.md): on
# gameplay Wave Water the cellular hull mask relocates and launches the Water it
# sweeps, so the native hydrostatic force lags the hull and does net positive
# work on heave/pitch (negative damping). Real hulls lose that energy by
# radiating waves. This control adds the missing passive damping on the main
# thread, from the hull's own hydrostatic stiffness:
#
#   K_heave = rho * g * L          K_pitch = rho * g * L^3 / 12      (2D, per unit depth)
#   F = -tau * K_heave * w * (v_y - u_y)     M = -tau * K_pitch * w * omega
#
# rho is the hull's Water density coefficient, g the coupled gravity, L the
# body's local X span (not its longest extent or a measured waterline),
# w = clamp(4 f (1 - f), 0, 1) the free-surface
# weight of its wetted fraction f (zero in air and when fully submerged, where a
# waterplane has no stiffness), u the sampled Water velocity and tau seconds.
# Work in the Water frame is -tau K w v_rel^2 <= 0: it can only remove energy.
# Heave and pitch use separate time constants. Pitch defaults to zero so thrust
# bow-rise and the player's direct pitch torque keep their full, lively effect;
# a calm-pitch setting is a separate, explicit choice.
# Each step removes at most half of the relative velocity, so it cannot
# overshoot. tau = 0 is the unchanged native response.
const MAXIMUM_TAU := 1.0
const MAXIMUM_STEP_FRACTION := 0.5

static func valid_tau(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0 and float(value) <= MAXIMUM_TAU

static func waterline_length(rects: Array) -> float:
	var low := INF
	var high := -INF
	for rect: Dictionary in rects:
		low = minf(low, Vector2(rect.center).x - Vector2(rect.size).x*0.5)
		high = maxf(high, Vector2(rect.center).x + Vector2(rect.size).x*0.5)
	return maxf(0.0, high-low) if is_finite(low) else 0.0

static func free_surface_weight(receipt: Dictionary) -> float:
	var area := float(receipt.get("area", 0.0))
	if not (area > 0.0): return 0.0
	var fraction := clampf(float(receipt.get("wet_area", 0.0))/area, 0.0, 1.0)
	return clampf(4.0*fraction*(1.0-fraction), 0.0, 1.0)

static func response(receipt: Dictionary, velocity: Vector2, angular_velocity: float, mass: float, inertia: float,
		gravity: float, density: float, length: float, tau: float, dt: float, pitch_tau: float = 0.0) -> Dictionary:
	var result := {"impulse":Vector2.ZERO, "torque":0.0, "weight":0.0, "heave_coefficient":0.0, "pitch_coefficient":0.0}
	if not valid_tau(tau) or not valid_tau(pitch_tau) or (tau <= 0.0 and pitch_tau <= 0.0) or not (mass > 0.0) or not (inertia > 0.0) or not (dt > 0.0) \
			or not (length > 0.0) or not (gravity > 0.0) or not (density > 0.0) \
			or not velocity.is_finite() or not is_finite(angular_velocity): return result
	var weight := free_surface_weight(receipt)
	if weight <= 0.0: return result
	var flow: Vector2 = receipt.get("mean_flow", Vector2.ZERO)
	if not flow.is_finite(): flow = Vector2.ZERO
	var heave := tau*density*gravity*length*weight
	var pitch := pitch_tau*density*gravity*length*length*length/12.0*weight
	var heave_gain := minf(heave*dt, MAXIMUM_STEP_FRACTION*mass)
	var pitch_gain := minf(pitch*dt, MAXIMUM_STEP_FRACTION*inertia)
	result.impulse = Vector2(0.0, -heave_gain*(velocity.y-flow.y))
	result.torque = -pitch_gain*angular_velocity
	result.weight = weight
	result.heave_coefficient = heave
	result.pitch_coefficient = pitch
	return result
