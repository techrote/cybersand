extends "res://m5_original_population_trace_owner.gd"

# Actual per-claim World reads complement the unchanged historical trace.
# This changes neither original inputs nor the selected mechanical behavior.
func trace0291(phase: String, receipt: Dictionary = {}) -> void:
	super.trace0291(phase,receipt)
	if not is_instance_valid(_native_world):
		return
	var tick: int = _native_world.get_tick_index()
	if tick < 89 or tick > 97:
		return
	var state: Dictionary = m5_status()
	var claims: Array[Dictionary] = []
	for claim: Dictionary in state.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		claims.append({"serial":str(claim.serial),"position":[point.x,point.y],"velocity_q":claim.velocity_q,
			"payload":_native_world.object_shard_inspect_cell(point),
			"stored_material":_native_world.stored_material_at(point.x,point.y),
			"mask":_native_world.rigid_body_id_at(point.x,point.y)})
	print("M5_0291_CLAIM_CUSTODY ",JSON.stringify({"schema":"cybersand.objectshard.case0291.segment-custody.v4",
		"representation":trace_representation,"phase":phase,"tick":tick,"step":_manual_step_count,
		"active":int(state.get("motion_active",0)),"available":bool(state.get("motion_observation_available",true)),
		"debris":state.get("debris",{}),"claims":claims},"",true,true))
