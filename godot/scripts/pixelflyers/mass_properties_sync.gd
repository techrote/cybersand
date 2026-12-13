extends RefCounted
# Pinned Rapier v0.35.2 / 172c66f5a88bf1164c2b8cf2d775ed889edefd75.
# Custom mass + custom COM + custom inertia bypass its pending-update flag.
# An immediate physical impulse can otherwise use the previous solver matrix.
# See docs/systems/pixelflyers-mass-properties.md for the exact source chain.
const RELATIVE_TOLERANCE := 0.00001

static func synchronize(body: RigidBody2D) -> bool:
	# Call on the main thread after the dynamic body and its shapes enter the
	# live space, and after each accepted mass/COM/inertia edit. This is not a
	# simulation step. It must precede any nonzero physical impulse.
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return false
	if not is_instance_valid(body) or not body.is_inside_tree():
		return false
	if body.center_of_mass_mode != RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM:
		return false
	if not is_finite(body.mass) or body.mass <= 0.0 or not is_finite(body.inertia) or body.inertia <= 0.0:
		return false
	if not body.center_of_mass.is_finite():
		return false
	var rid: RID = body.get_rid()
	if not rid.is_valid():
		return false
	# Cached inverse getters do not encode a frozen/static or locked mode.
	# Only a dynamic body can execute the required pending-update path.
	if PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID:
		return false
	var authored_inertia: float = body.inertia
	# Temporarily request automatic inertia only to mark the pending update.
	# Restore custom inertia before triggering force_mass_update, so the
	# authored COM and inertia survive unchanged. Raw server calls leave the
	# RigidBody2D authored property intact. No timestep, pose or velocity edit.
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, 0.0)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, authored_inertia)
	PhysicsServer2D.body_apply_central_impulse(rid, Vector2.ZERO)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	if direct == null:
		return false
	# These getters are the addon's reported inverse values. The qualification
	# gates separately check the physical first-impulse velocity deltas.
	var expected_inverse_mass: float = 1.0 / body.mass
	var expected_inverse_inertia: float = 1.0 / authored_inertia
	return (is_finite(direct.inverse_mass) and is_finite(direct.inverse_inertia)
		and direct.inverse_mass > 0.0 and direct.inverse_inertia > 0.0
		and absf(direct.inverse_mass / expected_inverse_mass - 1.0) < RELATIVE_TOLERANCE
		and absf(direct.inverse_inertia / expected_inverse_inertia - 1.0) < RELATIVE_TOLERANCE)
