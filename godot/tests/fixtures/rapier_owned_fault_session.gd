extends "res://scripts/rapier_owned_session.gd"

# Deterministic allocation/release refusal fixture. Production never silently
# enables these treatments; actual shape/body state is still read from Rapier.
var refuse_shape_after: int = -1
var shape_attempts: int = 0
var refuse_body: bool = false
var refuse_release_count: int = 0

func _create_hard_surface_shape(rectangle: Rect2i) -> RID:
	var ordinal: int = shape_attempts
	shape_attempts += 1
	if ordinal == refuse_shape_after:
		return RID()
	return super._create_hard_surface_shape(rectangle)

func _create_hard_surface_body() -> RID:
	if refuse_body:
		return RID()
	return super._create_hard_surface_body()

func _release_terrain_resource(rid: RID, kind: String) -> bool:
	if refuse_release_count > 0:
		refuse_release_count -= 1
		return false
	return super._release_terrain_resource(rid, kind)

func terrain_server_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var bodies: Array[RID] = _hard_surface_chunk_bodies.duplicate()
	if _hard_surface_body.is_valid():
		bodies.append(_hard_surface_body)
	for body: RID in bodies:
		var shapes: Array[Dictionary] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(body)):
			var shape: RID = PhysicsServer2D.body_get_shape(body, index)
			shapes.append({"shape_id": shape.get_id(),
				"data": PhysicsServer2D.shape_get_data(shape),
				"transform": PhysicsServer2D.body_get_shape_transform(body, index)})
		rows.append({"body_id": body.get_id(), "shapes": shapes})
	return rows
