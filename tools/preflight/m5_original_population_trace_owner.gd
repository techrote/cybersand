extends "res://scripts/object_shard_owned_session.gd"

# Observe, never alter, the selected original case's normal interval protocol.
# World and solver clocks are separately preserved at every boundary.
var trace_representation: String = ""

func trace0291(phase: String, receipt: Dictionary = {}) -> void:
	if not is_instance_valid(_native_world):
		return
	var tick: int = _native_world.get_tick_index()
	if tick < 89 or tick > 97:
		return
	var point := Vector2i(64,87)
	var state: Dictionary = m5_status()
	var snapshot: Dictionary = material_snapshot()
	var bodies: Array[Dictionary] = []
	for id: Variant in _material_bodies:
		var body: Dictionary = _material_bodies[id]
		var node: RigidBody2D = body.node
		var rid: RID = node.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		bodies.append({"id":str(id),"rid":str(rid.get_id()),"geometry_revision":body.revision,
			"pose":[pose.origin.x,pose.origin.y,pose.get_rotation()],"velocity":[velocity.x,velocity.y,
				PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)]})
	print("M5_0291_BOUNDARY ",JSON.stringify({"representation":trace_representation,"phase":phase,"tick":tick,"step":_manual_step_count,
		"point":[point.x,point.y],"cell":_native_world.object_shard_inspect_cell(point),
		"mask":_native_world.rigid_body_id_at(point.x,point.y),"claims":state.get("motion",[]),
		"debris":state.get("debris",{}),"native_status":_native_world.mechanical_interval_status(),
		"shards":snapshot.get("shards",[]),"terrain":snapshot.get("terrain_chunks",[]),
		"solver":bodies,"receipt":receipt},"",true,true))

func prepare_segment() -> Dictionary:
	trace0291("before_prepare")
	var receipt: Dictionary = super.prepare_segment()
	trace0291("after_prepare",receipt)
	return receipt

func advance_segment(full_evidence: bool = true) -> Dictionary:
	trace0291("before_advance")
	var receipt: Dictionary = super.advance_segment(full_evidence)
	trace0291("after_advance",receipt)
	return receipt

func complete_interval() -> Dictionary:
	trace0291("before_complete")
	var receipt: Dictionary = super.complete_interval()
	trace0291("after_complete",receipt)
	return receipt

func synchronize_population(discover: bool = true, maximum_operations: int = 256) -> Dictionary:
	trace0291("before_sync")
	var receipt: Dictionary = super.synchronize_population(discover,maximum_operations)
	trace0291("after_sync",receipt)
	return receipt
