"""Generate isolated instrumentation/architecture variants of the frozen method.

The original bridge is always retained as the control.  Every text substitution
has a unique exact anchor; generated output is archived by the runner before it
executes.  Delta retention and detaching are research hypotheses, not fixes.
"""

HELPERS = r'''
func _research_phase(label: String, previous: int) -> int:
	var now: int = Time.get_ticks_usec()
	research_stages[label] = now - previous
	return now

func _research_rects(raw: Variant) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for at: int in range(0, raw.size(), 4):
		out.append(Rect2i(raw[at], raw[at+1], raw[at+2], raw[at+3]))
	return out

func _research_pack(rects: Array[Rect2i]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for rect: Rect2i in rects:
		out.append_array(PackedInt32Array([rect.position.x, rect.position.y, rect.size.x, rect.size.y]))
	return out

func _research_multiset(raw: Variant) -> Dictionary:
	var counts: Dictionary = {}
	for rect: Rect2i in _research_rects(raw):
		counts[rect] = int(counts.get(rect, 0)) + 1
	return counts

func _readback_shapes(body_rid: RID, rectangles: Variant) -> bool:
	# The source packet remains canonical.  Actual server order is independent
	# after retaining existing colliders and appending new ones.
	for entry: Dictionary in bodies.values():
		if entry.rid == body_rid and entry.has("_research_server_rectangles"):
			var actual: PackedInt32Array = entry._research_server_rectangles
			if _research_multiset(actual) != _research_multiset(rectangles):
				return false
			return super._readback_shapes(body_rid, actual)
	return super._readback_shapes(body_rid, rectangles)

func _research_prepare_delta(body: Dictionary, target: Variant) -> bool:
	var old_rects: Array[Rect2i] = _research_rects(body.get("_research_server_rectangles", body.rectangles))
	var new_rects: Array[Rect2i] = _research_rects(target)
	var old_rids: Array = body.shapes
	var keep: Array[bool] = []
	keep.resize(old_rects.size())
	keep.fill(false)
	var available: Dictionary = {}
	for index: int in range(old_rects.size()):
		var indices: Array = available.get(old_rects[index], [])
		indices.append(index)
		available[old_rects[index]] = indices
	var additions: Array[Rect2i] = []
	for rect: Rect2i in new_rects:
		var found: int = -1
		var indices: Array = available.get(rect, [])
		if not indices.is_empty():
			found = int(indices.pop_back())
			available[rect] = indices
		if found >= 0:
			keep[found] = true
		else:
			additions.append(rect)
	var fresh: Array[RID] = _reserve_shapes(_research_pack(additions))
	if fresh.size() != additions.size():
		return false
	var removed: Array[RID] = []
	for index: int in range(old_rects.size()):
		if not keep[index]:
			removed.append(old_rids[index])
	_research_plan = {"old_rects": old_rects, "old_rids": old_rids, "keep": keep,
		"additions": additions, "fresh": fresh, "removed": removed}
	return true

func _research_apply_delta(body: Dictionary) -> void:
	var old_rects: Array[Rect2i] = _research_plan.old_rects
	var actual_rects: Array[Rect2i] = []
	var actual_rids: Array[RID] = []
	for index: int in range(old_rects.size() - 1, -1, -1):
		if not _research_plan.keep[index]:
			PhysicsServer2D.body_remove_shape(body.rid, index)
	for index: int in range(old_rects.size()):
		if _research_plan.keep[index]:
			actual_rects.append(old_rects[index])
			actual_rids.append(_research_plan.old_rids[index])
	_add_shapes(body.rid, _research_plan.fresh, _research_pack(_research_plan.additions))
	actual_rects.append_array(_research_plan.additions)
	actual_rids.append_array(_research_plan.fresh)
	body["shapes"] = actual_rids
	body["_research_server_rectangles"] = _research_pack(actual_rects)
'''


def generate(source: str) -> str:
    begin = source.index("func install_geometry(shard: Dictionary) -> Dictionary:")
    end = source.index("\n\nfunc refresh_motion_domain", begin)
    method = source[begin:end]

    def replace(old, new):
        nonlocal method
        if method.count(old) != 1:
            raise ValueError(f"source instrumentation anchor is not unique: {old!r}")
        method = method.replace(old, new)

    replace("\tvar started: int = Time.get_ticks_usec()",
            "\tvar started: int = Time.get_ticks_usec()\n\tresearch_stages = {}\n\tvar phase_clock: int = started")
    replace("\tvar fresh: Array[RID] = []", "\tphase_clock = _research_phase(\"preflight\", phase_clock)\n\tvar fresh: Array[RID] = []")
    replace('''\tif shapes_changed:
\t\tfresh = _reserve_shapes(shard.rectangles)
\t\tif fresh.size() != shard.rectangles.size() / 4:
\t\t\treturn _refuse("ShapeReservationFailed")''', '''\tif shapes_changed:
\t\tif research_mode == "exact_diff":
\t\t\tif not _research_prepare_delta(body, shard.rectangles):
\t\t\t\treturn _refuse("ShapeReservationFailed")
\t\telse:
\t\t\tfresh = _reserve_shapes(shard.rectangles)
\t\t\tif fresh.size() != shard.rectangles.size() / 4:
\t\t\t\treturn _refuse("ShapeReservationFailed")''')
    replace("\tvar pose: Transform2D = PhysicsServer2D.body_get_state",
            "\tphase_clock = _research_phase(\"reserve_shapes\", phase_clock)\n\tvar pose: Transform2D = PhysicsServer2D.body_get_state")
    replace('''\tvar old_shapes: Array = body.shapes
\tif shapes_changed:
\t\tPhysicsServer2D.body_clear_shapes(body.rid)
\t\t_add_shapes(body.rid, fresh, shard.rectangles)
\t\tbody["shapes"] = fresh''', '''\tvar old_shapes: Array = body.shapes
\tphase_clock = _research_phase("read_body_state", phase_clock)
\tif shapes_changed:
\t\tif research_mode == "exact_diff":
\t\t\told_shapes = _research_plan.removed
\t\t\t_research_apply_delta(body)
\t\t\tphase_clock = _research_phase("remove_add_delta", phase_clock)
\t\telse:
\t\t\tif research_mode == "detached":
\t\t\t\tPhysicsServer2D.body_set_space(body.rid, RID())
\t\t\t\tphase_clock = _research_phase("detach_body", phase_clock)
\t\t\tif research_mode == "reverse":
\t\t\t\tfor index: int in range(PhysicsServer2D.body_get_shape_count(body.rid) - 1, -1, -1):
\t\t\t\t\tPhysicsServer2D.body_remove_shape(body.rid, index)
\t\t\telse:
\t\t\t\tPhysicsServer2D.body_clear_shapes(body.rid)
\t\t\tphase_clock = _research_phase("remove_all_shapes", phase_clock)
\t\t\t_add_shapes(body.rid, fresh, shard.rectangles)
\t\t\tphase_clock = _research_phase("add_all_shapes", phase_clock)
\t\t\tif research_mode == "detached":
\t\t\t\tPhysicsServer2D.body_set_space(body.rid, space)
\t\t\t\tphase_clock = _research_phase("reattach_body", phase_clock)
\t\t\tbody["shapes"] = fresh''')
    replace("\tvar new_com := Vector2", "\tphase_clock = _research_phase(\"mass_and_shape_readback\", phase_clock)\n\tvar new_com := Vector2")
    replace('''\tif shapes_changed:
\t\tfor shape: RID in old_shapes:
\t\t\tPhysicsServer2D.free_rid(shape)
\tbody["geometry_revision"]''', '''\tphase_clock = _research_phase("write_pose_velocity_wake", phase_clock)
\tif shapes_changed:
\t\tfor shape: RID in old_shapes:
\t\t\tPhysicsServer2D.free_rid(shape)
\tphase_clock = _research_phase("free_old_shapes", phase_clock)
\tbody["geometry_revision"]''')
    return '''extends "res://scripts/object_shard_physics_bridge.gd"

# Generated research variant.  No production source is edited.
var research_mode: String = "staged"
var research_stages: Dictionary = {}
var _research_plan: Dictionary = {}

''' + method + "\n" + HELPERS
