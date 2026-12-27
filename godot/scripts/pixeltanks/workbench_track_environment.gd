extends RefCounted

# The World owner samples motion-qualified bearing once per consumed pose.
# Only value copies reach the suspension. No World reference or callback
# crosses the worker boundary. Zero means unsupported or masked by a body.
const MAX_SECTIONS := 16
const MAX_SIDE := 160
# Twelve stations, two end runs, two riser queries, four possible pad
# refinements per contact. A two-section crawler has two such allowances.
const RAYS_PER_SECTION := 80
const MAX_RAY := 96.0


static func _region(pose: Transform2D, width: float, extent: Vector2i) -> Rect2i:
	# Chassis stations, inclined end runs, projected roller reach and the
	# 12-cell shoulders used by PixelTanks' finite-pad normal estimator.
	var reach := width * 0.5 + 28.0
	var box: Rect2 = (pose * Rect2(-reach, -4.0, reach * 2.0, 50.0)).grow(13.0)
	var first := Vector2i(box.position.floor())
	var region := Rect2i(first, Vector2i(box.end.ceil()) - first)
	return region.intersection(Rect2i(Vector2i.ZERO, extent))


static func capture(world: Object, extent: Vector2i, sample: Dictionary, generation: int, shared: bool) -> Dictionary:
	var slots: Variant = sample.get("track_sections")
	if not slots is PackedInt32Array or slots.is_empty() or slots.size() > MAX_SECTIONS \
			or not world.has_method("workbench_track_surface_crop") \
			or not world.has_method("prepare_workbench_tracked_terrain"):
		return {}
	# A joined Structures owner may only read an already prepared sensor.
	if not shared and not world.prepare_workbench_tracked_terrain():
		return {}
	var poses: Array = sample.get("display_poses",[])
	var geometry: PackedFloat64Array = sample.geometry
	var results := {}
	for index: int in slots:
		if index < 0 or index >= poses.size() or index >= sample.bodies.size() or results.has(index): return {}
		var member: Dictionary = sample.bodies[index]
		var pose: Transform2D = poses[index]
		var offset: int = (int(member.first_proxy) - 1) * 4
		if not pose.is_finite() or offset < 0 or offset + 3 >= geometry.size(): return {}
		var rect := _region(pose, geometry[offset + 2], extent)
		if not rect.has_area() or rect.size.x > MAX_SIDE or rect.size.y > MAX_SIDE: return {}
		# Friction and load need the actual ID, including stocks above 255.
		var cells: Variant = world.workbench_track_surface_crop16(rect.position,rect.size) \
			if world.has_method("workbench_track_surface_crop16") else world.workbench_track_surface_crop(rect.position,rect.size)
		if not (cells is PackedInt32Array or cells is PackedByteArray): return {}
		if cells.size() != rect.get_area(): return {}
		results[index] = {"rect":rect,"cells":cells,"pose":pose,"world_generation":generation,
			"revision":int(world.revision),"tick":int(world.tick_index),"session":sample.session,
			"epoch":sample.epoch,"sample":int(sample.states[10]),"id":member.id,
			"instance_id":member.instance_id,"actor_instance_id":member.actor_instance_id}
	return results


static func matches(frame: Variant, member: Dictionary, pose: Transform2D, packet: Dictionary, serial: int) -> bool:
	if not frame is Dictionary or not frame.get("rect") is Rect2i or not (frame.get("cells") is PackedByteArray or frame.get("cells") is PackedInt32Array) \
			or not packet.get("sample_tick") is int or not frame.get("tick") is int \
			or not frame.get("revision") is int or not frame.get("world_generation") is int:
		return false
	var rect: Rect2i = frame.rect
	return frame.get("session") == packet.session and frame.get("epoch") == packet.epoch \
		and frame.get("id") == member.id and frame.get("instance_id") == member.instance_id \
		and frame.get("actor_instance_id") == member.actor_instance_id and frame.get("sample") == serial \
		and frame.get("pose") == pose and rect.has_area() and rect.size.x <= MAX_SIDE and rect.size.y <= MAX_SIDE \
		and frame.cells.size() == rect.get_area() and frame.tick >= packet.sample_tick \
		and frame.tick <= packet.sample_tick + 1 and frame.revision >= 0 and frame.world_generation >= 0


static func probe(frame: Dictionary, from: Vector2, to: Vector2) -> Dictionary:
	# Mirror mechanical_terrain_probe's half-cell walk and contact law.
	# Running off the observed patch never extrapolates a surface.
	var delta := to - from
	var length := delta.length()
	if not from.is_finite() or not to.is_finite() or length <= 0.0 or length > MAX_RAY: return {}
	var rect: Rect2i = frame.rect
	var cells: Variant = frame.cells
	var stride := rect.size.x
	var steps := maxi(1, ceili(length * 2.0))
	for step: int in range(steps + 1):
		var point := from + delta * (float(step) / steps)
		var cell := Vector2i(point.floor()) - rect.position
		if cell.x < 1 or cell.y < 1 or cell.x >= stride - 1 or cell.y >= rect.size.y - 1: return {}
		var offset := cell.y * stride + cell.x
		var material := int(cells[offset])
		if material == 0: continue
		var soft := CyberInteractionPolicy.supports_load(material)
		var friction := 0.62 if soft else 0.9
		match material:
			CyberCellWorld.ICE: friction = 0.08
			CyberCellWorld.WET_ASPHALT,CyberCellWorld.WET_COBBLESTONE: friction = 0.32
			CyberCellWorld.DUST: friction = 0.38
			CyberCellWorld.STONE: friction = 0.78
		var normal := Vector2(int(cells[offset-1]!=0)-int(cells[offset+1]!=0),
			int(cells[offset-stride]!=0)-int(cells[offset+stride]!=0))
		normal = normal.normalized() if normal != Vector2.ZERO else -delta.normalized()
		if normal.dot(delta) > 0.0: normal = -normal
		return {"hit":true,"position":Vector2(point.x, floorf(point.y) + (1.0 if delta.y < 0.0 else 0.0)),
			"normal":normal,"material_id":material,"support":0.72 if soft else 1.0,"friction":friction,
			"native_granular_bearing":soft,"displaceable":soft,"samples":step+1}
	return {}
