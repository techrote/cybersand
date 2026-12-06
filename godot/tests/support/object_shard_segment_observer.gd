extends "res://scripts/object_shard_owned_session.gd"

# Opt-in qualification observer. It reads the actual selected resource after
# each completed solver segment and then retains the native receipt for that
# same consumed step. It never writes a body pose, velocity, claim or clock.
var observed_rid: RID
var segment_samples: Array[Dictionary] = []

func _native_segment_payload(observation: Dictionary) -> Dictionary:
	var payload: Dictionary = super._native_segment_payload(observation)
	if not observed_rid.is_valid():
		return payload
	var pose: Transform2D = PhysicsServer2D.body_get_state(observed_rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var linear: Vector2 = PhysicsServer2D.body_get_state(observed_rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(observed_rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(observed_rid)
	var manifolds: Array[Dictionary] = []
	if direct != null:
		for index: int in range(direct.get_contact_count()):
			var normal: Vector2 = direct.get_contact_local_normal(index)
			var local: Vector2 = direct.get_contact_local_position(index)
			var other: Vector2 = direct.get_contact_collider_position(index)
			var local_velocity: Vector2 = direct.get_contact_local_velocity_at_position(index)
			var other_velocity: Vector2 = direct.get_contact_collider_velocity_at_position(index)
			var impulse: Vector2 = direct.get_contact_impulse(index)
			manifolds.append({"collider":str(direct.get_contact_collider(index).get_id()),
				"local_shape":direct.get_contact_local_shape(index),"collider_shape":direct.get_contact_collider_shape(index),
				"normal":[normal.x,normal.y],"local_position":[local.x,local.y],"collider_position":[other.x,other.y],
				"local_velocity":[local_velocity.x,local_velocity.y],"collider_velocity":[other_velocity.x,other_velocity.y],
				"impulse":[impulse.x,impulse.y]})
	var world_com: Vector2 = pose*com
	segment_samples.append({"physics_step":_manual_step_count,"native_tick_before":_native_world.get_tick_index(),
		"interval_id":_interval_id,"segment_index":_completed_segments-1,"segment_count":_segment_count,
		"segment_delta":_segment_delta,"consumed_delta":_consumed_delta,
		"resource_id":str(observed_rid.get_id()),"space_id":str(PhysicsServer2D.body_get_space(observed_rid).get_id()),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation()],
		"velocity":[linear.x,linear.y,PhysicsServer2D.body_get_state(observed_rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"world_com":[world_com.x,world_com.y],"local_com":[com.x,com.y],
		"mass":PhysicsServer2D.body_get_param(observed_rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(observed_rid,PhysicsServer2D.BODY_PARAM_INERTIA),
		"effective_inverse_mass":direct.inverse_mass if direct!=null else null,
		"effective_inverse_inertia":direct.inverse_inertia if direct!=null else null,
		"sleeping":PhysicsServer2D.body_get_state(observed_rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"ccd":PhysicsServer2D.body_get_continuous_collision_detection_mode(observed_rid),
		"contacts":manifolds,"submitted_native_poses":payload.get("poses",[]).duplicate(true)})
	return payload

func advance_segment(full_evidence: bool = true) -> Dictionary:
	var before: int = segment_samples.size()
	var receipt: Dictionary = super.advance_segment(full_evidence)
	if segment_samples.size() == before+1:
		segment_samples[-1]["native_receipt"] = _last_native_receipt.duplicate(true)
		segment_samples[-1]["native_frontier"] = _native_world.mechanical_interval_status()
		segment_samples[-1]["accepted"] = receipt.get("accepted",false)
	return receipt
