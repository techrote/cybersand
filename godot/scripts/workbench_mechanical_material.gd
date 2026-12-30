extends RefCounted

# Ordinary Workbench component. The caller lends its existing native World at
# an exclusive, completed worker boundary. Only the physical space is private;
# no native World, simulation clock or competing scene controller is created.
const MaterialOwner = preload("res://scripts/object_shard_owned_session.gd")
# The same span as the native owner: any canvas the Workbench can make.
const MAX_WORLD_SIDE: int = 8192
const MAX_WORLD_CELLS: int = 16777216
const MAX_SEGMENTS: int = 16
const MAX_EDIT_CELLS: int = 16384
const MAX_SUPPORT_CELLS: int = 256
# What can be part of a loose piece. The engine's rule decides; nothing here keeps a list.
static var COHERENT_MATERIAL_IDS: Array = Array(ClassDB.class_call_static("CyberNativeCellWorld","structural_materials"))

# Main's existing retirement collector can retain this value after its scene
# disappears. No scheduler or physics authority is introduced: retry only asks
# the existing sole owner to finish after an in-flight query ends.
class RetirementCustody extends RefCounted:
	var _component: RefCounted
	var _id: int
	var _receipt: Dictionary = {}
	func _init(component: RefCounted) -> void:
		_component = component
		_id = component.get_instance_id()
	func retry() -> Dictionary:
		if _component != null:
			_receipt = _component.stop()
			if _receipt.get("accepted",false):
				_component = null
		return rows()
	func rows() -> Dictionary:
		if OS.get_thread_caller_id() != OS.get_main_thread_id():
			return {"owner_id":_id,"complete":false,"reason":"main_thread_required"}
		return {"owner_id":_id,"complete":_component == null and _receipt.get("accepted",false),
			"retained_worlds":1 if _component != null and is_instance_valid(_component._world) else 0,
			"private_viewports":1 if _component != null and is_instance_valid(_component._viewport) else 0,
			"material_bodies":_component._owner._material_bodies.size() if _component != null and _component._owner != null else 0,
			"receipt":_receipt.duplicate(true),"scope":"native material owner and isolated physical-space retirement"}

var _world: Object
var _world_instance: int = 0
var _world_generation: int = 0
var _bounds: Rect2i
var _viewport: SubViewport
var _host: Node2D
var _owner: RefCounted
var _frame: Dictionary = {}
var _last_result: Dictionary = {}
var _lifetime_started: bool = false
var _active: bool = false
var _busy: bool = false
var _fault: String = ""
var _intervals: int = 0
var _defer_viewport_retirement: bool = false
var _retirement_requires_replacement: bool = false


func initialize(parent: Node, world: Object, bounds: Rect2i,
		gravity: float = 156.0, actors: Node = null, body_capacity: int = MaterialOwner.ORDINARY_BODIES, falls: bool = false) -> Dictionary:
	if not _on_main_thread():
		return _refuse("main_thread_required")
	if _lifetime_started:
		return _refuse("component_single_lifetime")
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return _refuse("live_workbench_host_required")
	if not is_instance_valid(world) or not world.is_class("CyberNativeCellWorld"):
		return _refuse("actual_native_world_required")
	if (bounds.position.x < 0 or bounds.position.y < 0 or bounds.size.x < 64 or bounds.size.y < 64
		or bounds.size.x > MAX_WORLD_SIDE or bounds.size.y > MAX_WORLD_SIDE
		or bounds.size.x * bounds.size.y > MAX_WORLD_CELLS):
		return _refuse("material_world_bounds", "Structures supports a resident region up to 8192 cells a side.")
	if not is_finite(gravity) or gravity < 0.0 or gravity > 1000.0:
		return _refuse("material_gravity")
	if not world.has_method("object_shard_status") or not world.has_method("mechanical_interval_status"):
		return _refuse("cumulative_native_runtime_required")
	var native_status: Dictionary = world.mechanical_interval_status()
	if native_status.get("owner_bound",false) or str(native_status.get("phase","idle")) != "idle":
		return _refuse("native_world_already_owned")
	# A supplied World must have an actual completed boundary. This component
	# never advances a hidden warm-up tick or silently replaces authored matter.
	if int(world.get_tick_index()) <= 0:
		return _refuse("completed_native_tick_required")
	_world = world
	_world_instance = world.get_instance_id()
	_world_generation = int(world.get_liquid_policy_session_generation())
	_bounds = bounds
	_host = Node2D.new()
	_host.name = "NativeMaterialRepresentation"
	if actors != null:
		# Use the accepted graph's actual space. No viewport, second step
		# or duplicate terrain. Actors remain rooted with their current owner.
		var first: RigidBody2D = actors.bodies().front()
		first.get_viewport().add_child(_host)
	else:
		_viewport = SubViewport.new()
		_viewport.name = "WorkbenchStructuresPhysics"
		_viewport.world_2d = World2D.new()
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# This is an explicitly owned physics resource, not part of the caller's
		# presentation scene. A contact callback may close that scene while the sole
		# owner still owes consumed time and native retirement. Root it independently
		# from admission so no unsafe query-time reparent is required.
		parent.get_tree().root.add_child(_viewport)
		PhysicsServer2D.space_set_active(_viewport.world_2d.space,false)
		_viewport.add_child(_host)
	_owner = MaterialOwner.new()
	_owner.canvas_frame = true
	_owner.served_covers = falls and MaterialOwner.ServedCover.available()
	_lifetime_started = true
	var admitted: Dictionary = _owner.initialize_material_owner(_host,_world,_bounds,gravity,"shared_uniform60",4,body_capacity)
	if actors != null and admitted.get("accepted",false):
		admitted = _owner.bind_workbench_actors(actors)
	if not admitted.get("accepted",false):
		var reason: String = str(admitted.get("reason","material_owner_refused"))
		var retirement: Dictionary = stop()
		return _record({"accepted":false,"reason":reason,"native_receipt":admitted,
			"retirement":retirement,"requires_world_replacement":retirement.get("requires_world_replacement",false)})
	_active = true
	if _world.has_method("object_shard_keep_sides"): _world.object_shard_keep_sides(true)
	if not _refresh_frame():
		return _hold("material_initial_readback")
	_remember_origins()
	return _record({"accepted":true,"reason":"ordinary_workbench_material_owner",
		"native_instance_id":_world_instance,"native_generation":_world_generation,
		"same_world":true,"body_count":_body_count(),"bounds":_bounds,
		"native_tick":int(_frame.get("tick",-1))})


func _on_main_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


func _current() -> bool:
	return (_on_main_thread() and _active and _owner != null and is_instance_valid(_world)
		and _world.get_instance_id() == _world_instance
		and int(_world.get_liquid_policy_session_generation()) == _world_generation)


func _boundary() -> bool:
	if not _current() or _busy or not _fault.is_empty():
		return false
	var status: Dictionary = _owner.interval_status()
	return str(status.get("phase","")) == "idle" and not status.get("requires_world_replacement",false)


func _record(value: Dictionary) -> Dictionary:
	if _on_main_thread():
		_last_result = value.duplicate(true)
	return value


func _refuse(reason: String, message: String = "") -> Dictionary:
	return _record({"accepted":false,"reason":reason,"message":message,
		"requires_world_replacement":not _fault.is_empty()})


func _hold(reason: String, detail: Dictionary = {}) -> Dictionary:
	_fault = reason
	return _record({"accepted":false,"reason":reason,"detail":detail.duplicate(true),
		"requires_world_replacement":true})


func _refresh_frame() -> bool:
	if not _current():
		return false
	var current: Dictionary = _owner.presentation_snapshot()
	if not current.get("ok",false):
		return false
	_frame = current
	return true


func _body_count() -> int:
	var count: int = 0
	for shard: Dictionary in _frame.get("shards",[]):
		if shard.get("has_body",false):
			count += 1
	return count


func synchronize(discover: bool = true) -> Dictionary:
	if not _boundary():
		return _refuse("material_boundary")
	_busy = true
	var result: Dictionary = _owner.synchronize_population(discover)
	_busy = false
	if not _refresh_frame():
		return _hold("material_synchronization_readback",result)
	_remember_origins()
	if result.get("requires_world_replacement",false):
		_fault = str(result.get("reason","material_synchronization_held"))
	return _record(result)


var _pending_before: int = -1
var _pending_segments: int = 0


func advance(segments: int = 4, commands: Array[Dictionary] = [], background: bool = false) -> Dictionary:
	if not _boundary():
		return _refuse("material_boundary")
	if segments < 1 or segments > MAX_SEGMENTS:
		return _refuse("mechanical_segment_count")
	_parent = 0
	var before: int = int(_world.get_tick_index())
	_busy = true
	var result: Dictionary = _owner.run_material_interval(segments,commands,background)
	if result.get("pending",false):
		_pending_before = before
		_pending_segments = segments
		return result
	return _finish_interval(result,before,segments)


func pending() -> bool:
	return _pending_before >= 0


func ready_to_publish() -> bool:
	return pending() and _current() and _world.mechanical_async_ready()


func collect() -> Dictionary:
	if not pending() or not _current(): return _refuse("stale_interval")
	var before := _pending_before
	_pending_before = -1
	return _finish_interval(_owner.finish_material_interval(),before,_pending_segments)


func _finish_interval(result: Dictionary, before: int, segments: int) -> Dictionary:
	_busy = false
	if not _refresh_frame():
		return _hold("material_interval_readback",result)
	_remember_origins()
	var after: int = int(_world.get_tick_index())
	result["native_tick_before"] = before
	result["native_tick_after"] = after
	result["native_ticks_advanced"] = after - before
	result["completed_intervals"] = after - before
	result["mechanical_segment_count"] = segments
	if result.get("accepted",false):
		if after != before + 1:
			return _hold("native_interval_time_disagreement",result)
		_intervals += 1
	elif result.get("requires_world_replacement",false):
		_fault = str(result.get("reason","material_interval_held"))
	return _record(result)


func frame(include_world: bool = false) -> Dictionary:
	if not _current() or _busy:
		return {}
	# Ordinary presentation uses the Workbench's existing native publication.
	# The optional full image is only for an explicit inspection request.
	# Anyone else gets a complete observation of the same boundary, of their own.
	return _owner.material_snapshot(include_world)


func presentation_bodies() -> Array[Dictionary]:
	return _drawing_rows(true)


# The stock overlay only consumes completed values synchronously. Keep the
# detached packed arrays alive for this call instead of copying three planes
# per moving rectangle on every pose. External readers and appearance hooks
# retain their own copies and cannot change a later draw or role assignment.
func _drawing_rows(detach: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Only detached, previously accepted rows are readable during a loan.
	if not _current() or (_busy and not pending()):
		return result
	for shard: Dictionary in _frame.get("shards",[]):
		if not shard.get("has_body",false):
			continue
		result.append({"id":int(shard.id),"generation":int(shard.generation),"has_body":true,
			"material_revision":int(shard.material_revision),"geometry_revision":int(shard.geometry_revision),
			"width":int(shard.width),"height":int(shard.height),"rgba":shard.rgba,
			"cells":shard.materials,"render_cells":shard.get("render_cells",PackedByteArray()),
			"position":Vector2(float(shard.position_x),float(shard.position_y)),
			"position_x":float(shard.position_x),"position_y":float(shard.position_y),
			"rotation":float(shard.rotation),"sleeping":bool(shard.sleeping)})
		if detach:
			var row := result[-1]
			row.rgba = row.rgba.duplicate()
			row.cells = row.cells.duplicate()
			row.render_cells = row.render_cells.duplicate()
		# Native bounds follow a split down to the child's source cells, even
		# after motion or a deferred allocation. A rounded pose may instead
		# sample another face or lose the finish entirely.
		if shard.has("origin_x") and shard.has("origin_y"):
			result[-1]["authored_origin"] = Vector2i(int(shard.origin_x),int(shard.origin_y))
	return result


# Existing crack admission and addressing, independent of presentation. A member freed from
# the World is first seen on its own cells, before any motion. A piece cut from a
# loose body starts on that body's own grid at a whole-cell offset. A
# piece whose parent is not known gets none: no origin is better than a wrong one.
var _authored: Dictionary = {}
var _parent: int = 0 # The body being cut right now, or zero for the World.
var _parent_pose := Transform2D.IDENTITY
var _orphans: bool = false # A cut piece is still waiting for a body slot.


func _note_parent(id: int) -> void:
	var shard := _shard(id) if id > 0 else {}
	_parent = id if not shard.is_empty() else 0
	if _parent > 0: _parent_pose = Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))


func _remember_origins() -> void:
	var live: Dictionary = {}
	var waiting: bool = false
	for shard: Dictionary in _frame.get("shards",[]):
		var id: int = int(shard.id)
		live[id] = true
		waiting = waiting or shard.get("fragment_deferred",false) or shard.get("split_pending",false)
		if _authored.has(id) or not shard.get("has_body",false): continue
		if _parent > 0:
			var offset: Vector2 = _parent_pose.affine_inverse()*Vector2(float(shard.position_x),float(shard.position_y))
			var origin: Variant = _authored.get(_parent)
			_authored[id] = origin+Vector2i(offset.round()) if origin != null and offset.distance_to(offset.round()) < 0.05 else null
		elif _orphans: _authored[id] = null
		else: _authored[id] = Vector2i(Vector2(float(shard.position_x),float(shard.position_y)).round())
	_orphans = waiting
	for id: int in _authored.keys(): if not live.has(id): _authored.erase(id)


func body_summary(id: int) -> Dictionary:
	# The ordinary inspector needs only completed scalar values. Keeping this
	# separate avoids copying every body's cell payload and terrain roster each
	# time the inspector label refreshes; the rich detached frame API is retained.
	if not _current() or (_busy and not pending()) or id <= 0:
		return {}
	var shard: Dictionary = _shard(id)
	if shard.is_empty():
		return {}
	return {"id":int(shard.id),"generation":int(shard.generation),"has_body":true,
		"structural":int(shard.get("structural",0)),"mass":float(shard.mass),
		"inertia":float(shard.inertia),"com_x":float(shard.com_x),"com_y":float(shard.com_y),
		"material_revision":int(shard.material_revision),"geometry_revision":int(shard.geometry_revision),
		"applied_physics_revision":int(shard.applied_physics_revision),"pose_serial":int(shard.pose_serial),
		"position_x":float(shard.position_x),"position_y":float(shard.position_y),
		"rotation":float(shard.rotation),"vx":float(shard.vx),"vy":float(shard.vy),
		"sleeping":bool(shard.sleeping),"native_tick":int(_frame.get("tick",-1)),
		"native_generation":_world_generation}


func remove_wall_support(region: Rect2i, source: Dictionary) -> Dictionary:
	# Match the paused PAINT selection against the real frontier *after* the
	# worker pump. The native coordinator authenticates all ambient Wall cells,
	# rejects mixed custody before writing and installs the resulting terrain.
	if not _boundary(): return _refuse("material_boundary")
	if not region.has_area() or region.size.x > MAX_SUPPORT_CELLS or region.size.y > MAX_SUPPORT_CELLS \
			or not _bounds.has_point(region.position) or not _bounds.encloses(region) or region.get_area() > MAX_SUPPORT_CELLS:
		return _refuse("support_region", "Select 1–256 Wall cells inside this canvas.")
	var before: int = int(_world.get_tick_index())
	if int(source.get("tick",-1)) != before or int(source.get("revision",-1)) != int(_world.revision):
		return _refuse("support_stale", "The World changed. Select the support again.")
	var cells: Array[Vector2i] = []
	for y: int in range(region.position.y,region.end.y):
		for x: int in range(region.position.x,region.end.x):
			cells.append(Vector2i(x,y))
	_busy = true
	var result: Dictionary = _owner.request_world_support_removal(cells)
	_busy = false
	result["region"] = region
	if result.get("requires_world_replacement",false):
		return _hold(str(result.get("reason","support_installation")),result)
	if not result.get("accepted",false):
		if int(result.get("changed_cells",0)) != 0:
			return _hold("support_partial_change",result)
		return _record(result)
	if not result.get("committed",false) or int(result.get("removed_cells",0)) != cells.size() \
			or int(result.get("changed_cells",0)) != cells.size() or int(_world.get_tick_index()) != before:
		return _hold("support_receipt_disagreement",result)
	for cell: Vector2i in cells:
		if int(_world.stored_material_at(cell.x,cell.y)) != 0:
			return _hold("support_occupancy_disagreement",result)
	if not _refresh_frame(): return _hold("support_readback",result)
	return _record(result)


func brush_admission(center: Vector2i, radius: int) -> Dictionary:
	# Live Workbench stamps are queued without a per-cell completion receipt.
	# Refuse a complete stamp before its queue/history publication if any cell
	# overlaps owned material. The native coordinator remains the final write
	# guard when the accepted surrounding-native stamp is later consumed.
	if not _boundary():
		return _refuse("material_brush_boundary")
	if radius < 0 or radius > 24 or not _bounds.has_point(center):
		return _refuse("material_brush_bounds")
	var squared: int = radius * radius
	for dy: int in range(-radius,radius + 1):
		for dx: int in range(-radius,radius + 1):
			if dx * dx + dy * dy > squared:
				continue
			var cell := center + Vector2i(dx,dy)
			if not _bounds.has_point(cell):
				continue
			if int(_world.rigid_body_id_at(cell.x,cell.y)) != 0:
				return _refuse("coherent_brush_overlap",
					"This brush overlaps coherent material. Paint the surrounding cells, or pause and use a supported Structures action.")
	return {"accepted":true,"reason":"native_brush_clear","native_tick":int(_world.get_tick_index()),
		"native_generation":_world_generation,"native_instance_id":_world_instance}


func _shard(id: int) -> Dictionary:
	for shard: Dictionary in _frame.get("shards",[]):
		if (shard.get("has_body",false) and (id == 0 or int(shard.id) == id)):
			return shard
	return {}


func _first_structural_cell(shard: Dictionary) -> int:
	return shard.roles.find(1) if shard.has("roles") else -1


func inspect(cell: Vector2i) -> Dictionary:
	if not _boundary() or not _bounds.has_point(cell):
		return _refuse("material_inspection_boundary")
	# Highest owner ID is the existing native foreground ordering. A cell that
	# belongs to biological terrain never becomes coherent because of its colour.
	var selected: Dictionary = {}
	for shard: Dictionary in _frame.get("shards",[]):
		if not shard.get("owns_inventory",false) or int(shard.id) < int(selected.get("body_id",0)):
			continue
		var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
		var local := Vector2i((pose.affine_inverse() * (Vector2(cell) + Vector2(0.5,0.5))).floor())
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
			continue
		var index: int = local.y * int(shard.width) + local.x
		if int(shard.roles[index]) == 0:
			continue
		selected = {"accepted":true,"domain":"coherent","body_id":int(shard.id),
			"cell":index,"position":cell,"material":int(shard.materials[index]),
			"structural":int(shard.roles[index]) == 1,"body":shard.duplicate(true)}
	if not selected.is_empty():
		return selected
	return {"accepted":true,"domain":"native","position":cell,
		"material":int(_world.stored_material_at(cell.x,cell.y)),
		"native":_world.object_shard_inspect_cell(cell)}


# One bounded stamp between accepted turns. Validate every destination before
# the first write. A native failure mid-stamp must hold the lease.
func place_salvage(cells: Array[Vector2i], material: int) -> Dictionary:
	if not _boundary() or cells.is_empty() or cells.size() > 72 or material not in [19,62]:
		return _refuse("salvage_boundary")
	var seen := {}
	for cell in cells:
		var target := inspect(cell)
		if target.get("domain") != "native" or target.material != 0 or seen.has(cell):
			return _refuse("occupied")
		seen[cell] = true
	var count := 0
	for cell in cells:
		var receipt: Dictionary = _world.object_shard_edit_cell(cell,material,0,0,200)
		if not receipt.get("ok",false):
			if count == 0: return _refuse(str(receipt.get("outcome","owner_refused")))
			return _hold("partial_salvage_stamp",{"placed":count,"receipt":receipt})
		count += 1
	var result := _edited("salvage",{"ok":true},0,0)
	result["placed"] = count
	return result


func edit_cell(cell: Vector2i, material: int, state_a: int = 0,
		state_b: int = 0, temperature: int = 200) -> Dictionary:
	if not _boundary() or not _bounds.has_point(cell):
		return _refuse("material_edit_boundary")
	var target: Dictionary = inspect(cell)
	if str(target.get("domain","")) == "coherent":
		if material != 0 or not target.get("structural",false):
			return _refuse("coherent_material_replacement_unsupported",
				"Erase structural material or edit the surrounding native cells; replacement of owned material is unavailable.")
		return action("erase",int(target.body_id),int(target.cell))
	var edited: Dictionary = _world.object_shard_edit_cell(cell,material,state_a,state_b,temperature)
	edited["accepted"] = bool(edited.get("ok",false))
	if not edited.accepted:
		edited["reason"] = str(edited.get("outcome","native_edit_refused"))
	# Discovery waits for the completed authoring operation/next interval. A
	# multi-cell brush must not acquire each cell as a separate rigid body.
	if not _refresh_frame():
		return _hold("material_edit_readback",edited)
	return _record(edited)


func action(kind: String, id: int = 0, cell: int = -1, segments: int = 4) -> Dictionary:
	if not _boundary():
		return _refuse("material_action_boundary")
	var shard: Dictionary = _shard(id)
	if shard.is_empty():
		return _refuse("select_material_body", "Select an admitted material body first.")
	var actual_id: int = int(shard.id)
	if kind == "pulse":
		var commands: Array[Dictionary] = [{"kind":"impulse","body_id":actual_id,
			"impulse":Vector2(0.0,-18.0 * float(shard.mass)),"torque":0.0}]
		return advance(segments,commands)
	if kind == "split":
		return _split(actual_id)
	if kind not in ["erase","ignite","inspect","return","reabsorb"]:
		return _refuse("material_action_unsupported")
	var selected: int = _first_structural_cell(shard) if cell < 0 else cell
	var operation: String = "reabsorb" if kind == "return" else kind
	var changed: Dictionary = _owner.request_material_action(actual_id,selected,operation)
	changed["accepted"] = bool(changed.get("ok",false))
	if not changed.accepted:
		changed["reason"] = str(changed.get("outcome",changed.get("reason","native_action_refused")))
		return _record(changed)
	var installed: Dictionary = synchronize(false)
	if not installed.get("accepted",false):
		return _record({"accepted":false,"reason":"material_action_committed_installation_pending",
			"committed":true,"native_receipt":changed,"continuation":installed,
			"requires_world_replacement":installed.get("requires_world_replacement",false)})
	return _record(changed)


# The player sees the same automatic cut that Split would request. Only
# project the selected shard, once, while paused. No World image readback.
func split_preview(id: int) -> Dictionary:
	if id <= 0 or not _boundary(): return {}
	var body := _shard(id)
	if body.is_empty() or body.width * body.height > MAX_EDIT_CELLS: return {}
	var plan := _split_plan(body)
	if plan.is_empty(): return {}
	return {"generation":body.generation,"geometry":body.geometry_revision,"material":body.material_revision,
		"cells":plan.cells,"width":body.width,
		"pose":Transform2D(body.rotation,Vector2(body.position_x,body.position_y))}


func current_preview(id: int, preview: Dictionary) -> bool:
	if id <= 0 or preview.is_empty(): return false
	var body := _shard(id)
	return not body.is_empty() and preview.generation==body.generation and preview.geometry==body.geometry_revision \
		and preview.material==body.material_revision and preview.pose==Transform2D(body.rotation,Vector2(body.position_x,body.position_y))


# One straight cut through whatever stands at a cell: a fixed member or a loose
# body. The slot takes the shortest way across, so pointing at a hanger, a post
# or a slab cuts it through. Rock and other material that cannot break off is
# never cut, and a member thicker than the reach is refused, not notched.
const CUT_REACH := 44
const CUT_WIDTH := 3
var split_in_one := true # Off only to measure the older cell-by-cell Split.
const SCRAP_CELLS := 240 # A loose piece this small is cut up whole. The native ledger debits every cell.
const CUT_WAYS: Array[Vector2i] = [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,-1)]


func _poses() -> Array:
	var poses: Array = []
	for shard: Dictionary in _frame.get("shards",[]):
		if shard.get("owns_inventory",false):
			var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
			poses.append([shard,pose.affine_inverse(),(pose*Rect2(0,0,int(shard.width),int(shard.height))).grow(1.0)])
	return poses


# The foreground owner of a cell: its body id (0 for the World) and material.
# Same transform and same highest-id order as the native picker, without
# copying any body.
func _member_at(cell: Vector2i, poses: Array) -> Vector2i:
	var found := Vector2i(-1,0)
	var centre := Vector2(cell)+Vector2(0.5,0.5)
	for entry: Array in poses:
		if not (entry[2] as Rect2).has_point(centre): continue
		var shard: Dictionary = entry[0]
		if int(shard.id) < found.x: continue
		var local := Vector2i((entry[1] * centre).floor())
		if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height): continue
		var index: int = local.y*int(shard.width)+local.x
		if int(shard.roles[index]) != 0:
			found = Vector2i(int(shard.id),int(shard.materials[index]) if int(shard.roles[index]) == 1 else 0)
	if found.x > 0: return found
	var material := int(_world.stored_material_at(cell.x,cell.y))
	return Vector2i(0,material if material in COHERENT_MATERIAL_IDS else 0)


func cut_plan(at: Vector2i) -> Dictionary:
	if not _boundary() or not _bounds.has_point(at): return {"reason":"cut_boundary"}
	var poses := _poses()
	var member := _member_at(at,poses)
	if member.y == 0: return {"reason":"nothing_to_cut"}
	if member.x > 0 and int(_shard(member.x).get("structural",0)) <= SCRAP_CELLS:
		return {"accepted":true,"body_id":member.x,"material":member.y,"cells":_band_cells(member.x),"length":0.0,"from":at,"to":at,"scrap":true}
	var best: Array = []
	for way: Vector2i in CUT_WAYS:
		var ends: Array = []
		for side: int in [1,-1]:
			var step := 0
			while step <= CUT_REACH:
				var next := at+way*side*(step+1)
				if not _bounds.has_point(next): break
				var there := _member_at(next,poses)
				if there.x != member.x or there.y == 0: break
				step += 1
			ends.append(step)
		var length := float(ends[0]+ends[1]+1)*Vector2(way).length()
		# A slanted cut must save a clear quarter of the work to be worth its longer edge.
		var cost := length*(1.0 if way.x == 0 or way.y == 0 else 1.25)
		if best.is_empty() or cost < float(best[4]): best = [length,way,ends[0],ends[1],cost]
	if float(best[0]) > CUT_REACH: return {"reason":"too_thick","length":best[0]}
	# Every cell whose centre lies in the band goes, so no crumbs stay on its edges.
	var cells: Dictionary = {}
	var along := Vector2(best[1]).normalized()
	var first: Vector2i = at-best[1]*int(best[3])
	var last: Vector2i = at+best[1]*int(best[2])
	var box := Rect2i(first,Vector2i.ZERO).expand(last).grow(CUT_WIDTH+1).intersection(_bounds)
	for y: int in range(box.position.y,box.end.y):
		for x: int in range(box.position.x,box.end.x):
			var offset := Vector2(x-at.x,y-at.y)
			if absf(offset.cross(along)) > CUT_WIDTH*0.5: continue
			var there := _member_at(Vector2i(x,y),poses)
			if there.x == member.x and there.y != 0: cells[Vector2i(x,y)] = there.y
	if member.x > 0: return {"accepted":true,"body_id":member.x,"material":member.y,"cells":_band_cells(member.x,at,along,box),"length":best[0],
		"from":last,"to":first}
	return {"accepted":true,"body_id":member.x,"material":member.y,"cells":cells.keys(),"length":best[0],
		"from":last,"to":first}


# Cut live or paused. One guarded native edit, one geometry rebuild, one custody
# receipt; the freed pieces are admitted by the ordinary discovery that follows.
func cut(at: Vector2i) -> Dictionary:
	var plan := cut_plan(at)
	if not plan.get("accepted",false):
		return _refuse(str(plan.reason),{"nothing_to_cut":"Nothing here can be cut. Aim at a beam, post, slab or loose rubble.",
			"too_thick":"Too thick to cut here."}.get(plan.reason,"Wait for the current turn."))
	var before: Dictionary = {}
	for shard: Dictionary in _frame.get("shards",[]): before[int(shard.id)] = true
	_note_parent(int(plan.body_id))
	var changed: Dictionary = _erase_owned(int(plan.body_id),plan.cells) if int(plan.body_id) > 0 else _erase_fixed(plan.cells)
	if not changed.get("ok",false):
		_parent = 0
		return _record(changed.merged({"accepted":false,"reason":str(changed.get("outcome","cut_refused"))},true))
	var installed: Dictionary = synchronize(true)
	_parent = 0
	var created: Array[int] = []
	for shard: Dictionary in _frame.get("shards",[]):
		if not before.has(int(shard.id)): created.append(int(shard.id))
	return _record({"accepted":installed.get("accepted",false) or installed.get("deferred",false),"reason":"cut","operation":"cut",
		"requires_world_replacement":installed.get("requires_world_replacement",false),"body_id":plan.body_id,"material":plan.material,
		"at":at,"from":plan.from,"to":plan.to,"removed_cells":int(changed.get("removed_cells",changed.get("changed_cells",0))),
		"native_edit_usec":int(changed.get("native_edit_ns",0))/1000,"new_body_ids":created,"installation":installed})


# Take a whole set of fixed structural cells out in one native edit and one
# geometry rebuild, however many joints they belong to. Cells that are already
# gone are left out; the receipt says how many went.
# With `crumble` they turn to rubble where they are, one cell for one.
func sever(cells: Array, crumble: bool = false) -> Dictionary:
	if not _boundary(): return _refuse("cut_boundary","Wait for the current turn.")
	var whole := _fixed_of(cells)
	if whole.is_empty(): return _refuse("nothing_to_cut","Nothing standing there to cut.")
	return _edited("sever",_erase_fixed(whole,"crumble" if crumble else "erase"),0,whole.size())


func _fixed_of(cells: Array) -> Array:
	if _world.has_method("object_shard_fixed_cells"): return _world.object_shard_fixed_cells(cells)
	var poses := _poses()
	return cells.filter(func(cell: Vector2i) -> bool:
		if not _bounds.has_point(cell): return false
		var member := _member_at(cell,poses)
		return member.x == 0 and member.y != 0)


# Everything solid of `cells` turns to rubble where it is, standing or loose.
func blast(at: Vector2i, radius: int, cells: Array) -> Dictionary:
	if not _boundary(): return _refuse("cut_boundary","Wait for the current turn.")
	var whole: Array = _fixed_of(cells)
	var broken: int = _world.object_shard_blast_pieces(Vector2(at)+Vector2(0.5,0.5),radius) if _world.has_method("object_shard_blast_pieces") else 0
	if whole.is_empty() and broken == 0: return _refuse("nothing_to_cut","Nothing solid within the blast.")
	var changed: Dictionary = _erase_fixed(whole,"crumble") if not whole.is_empty() else {"ok":true}
	if broken > 0 and not changed.get("ok",false): changed = {"ok":true}
	return _edited("blast",changed,0,whole.size()+broken)


# Break one loose piece along cells named by where they were authored, so a
# crack drawn on the plan is found again on any piece at any angle.
func crack(id: int, authored: Array) -> Dictionary:
	if not _boundary(): return _refuse("cut_boundary","Wait for the current turn.")
	var shard := _shard(id)
	if shard.is_empty() or _authored.get(id) == null: return _refuse("nothing_to_cut","That piece is gone.")
	var origin: Vector2i = _authored[id]
	var width := int(shard.width)
	var cells := PackedInt32Array()
	for cell: Vector2i in authored:
		var local := cell-origin
		if local.x < 0 or local.y < 0 or local.x >= width or local.y >= int(shard.height): continue
		if int(shard.roles[local.y*width+local.x]) == 1: cells.append(local.y*width+local.x)
	if cells.is_empty(): return _refuse("nothing_to_cut","Nothing of that piece is there.")
	_note_parent(id)
	return _edited("crack",_erase_owned(id,cells),id,cells.size())


# Hand a piece at rest back to the World, cell for cell, and free its body.
# A scrap crumbles instead: loose native rubble, moving or not.
func lay(id: int, crumble: bool = false) -> Dictionary:
	if not _boundary(): return _refuse("material_action_boundary")
	if _shard(id).is_empty(): return _refuse("select_material_body")
	var staged: Dictionary = _owner.request_material_action(id,_first_structural_cell(_shard(id)),"crumble" if crumble else "lay")
	if not staged.get("ok",false):
		return _record({"accepted":false,"reason":str(staged.get("outcome",staged.get("reason","native_action_refused"))),"operation":"crumble" if crumble else "lay","body_id":id})
	return _edited("crumble" if crumble else "lay",staged,id,0)


func _edited(operation: String, changed: Dictionary, id: int, cells: int) -> Dictionary:
	if not changed.get("ok",false):
		_parent = 0
		return _record(changed.merged({"accepted":false,"reason":str(changed.get("outcome","edit_refused")),"operation":operation},true))
	var before: Dictionary = {}
	for shard: Dictionary in _frame.get("shards",[]): before[int(shard.id)] = true
	var installed: Dictionary = synchronize(true)
	_parent = 0
	var created: Array[int] = []
	for shard: Dictionary in _frame.get("shards",[]):
		if not before.has(int(shard.id)): created.append(int(shard.id))
	return _record({"accepted":installed.get("accepted",false) or installed.get("deferred",false),"reason":operation,"operation":operation,
		"requires_world_replacement":installed.get("requires_world_replacement",false),"body_id":id,"removed_cells":cells,
		"native_edit_usec":int(changed.get("native_edit_ns",0))/1000,"new_body_ids":created,"installation":installed})


func _edit_identity() -> Dictionary:
	return {"operation":"erase","native_instance_id":_owner._native_instance,"shard_session":_owner._material_session,
		"world_incarnation":_owner._material_incarnation}


# Off unless a show asks for it. See Coordinator::set_geometry_pace.
func set_geometry_pace(ticks: int, together: bool = false) -> bool:
	if not _world.has_method("object_shard_set_geometry_pace") or not (_world.object_shard_set_geometry_pace(ticks,true) if together else _world.object_shard_set_geometry_pace(ticks)): return false
	_owner.steady_shapes = ticks > 0
	return true


# Solid crumbs that hang on nothing: glass that set in mid-air, a fleck of lagging.
# The solver takes each for fixed ground. They shatter where they are, and fall.
func drop_specks(limit: int = 24) -> Dictionary:
	if not _boundary(): return _refuse("cut_boundary","Wait for the current turn.")
	var cells: Array = _world.object_shard_loose_specks(limit) if _world.has_method("object_shard_loose_specks") else []
	if cells.is_empty(): return _refuse("nothing_to_cut")
	return _edited("specks",_erase_fixed(cells.slice(0,256),"crumble"),0,mini(cells.size(),256))


# How large a piece may be ground to rubble. A scrap unless a show asks for more.
func set_crumble_limit(cells: int) -> bool:
	return _world.has_method("object_shard_set_crumble_limit") and _world.object_shard_set_crumble_limit(cells)


# Crumbs that hang on nothing shatter by themselves every so many turns.
func set_speck_pace(ticks: int) -> bool:
	return _world.has_method("object_shard_set_speck_pace") and _world.object_shard_set_speck_pace(ticks)


# Cells of rubble left of every hundred that break, by what broke them. The rest
# is destroyed, and booked as such.
# How much may come loose in one turn, in cells of bounding box. The rest follows on the next.
func set_intake(area: int, pieces: int = 0) -> void:
	_owner.intake_area = area; _owner.intake_pieces = pieces


# In how many turns the solver's answer for all of the ground is read back once.
func set_terrain_rounds(turns: int) -> void:
	_owner.terrain_rounds = maxi(1,turns)
	_owner.roster_rounds = _owner.terrain_rounds


# Loose pieces collide by a simplified outline, from the next one on. See outline_covers.
func set_outline(on: bool) -> void:
	_owner.outline_covers = on and _owner.served_covers and _world.has_method("outline_install")


# Cells the search for loose parts may walk after each turn, instead of all of it in one.
func set_survey_share(cells: int) -> bool:
	return _world.has_method("object_shard_set_survey_share") and _world.object_shard_set_survey_share(cells)


# Gas, powder or dust that catches fire this fast in one place breaks what is around it; 0 for never.
func set_burst(heat: float) -> bool: return _world.has_method("object_shard_set_burst") and _world.object_shard_set_burst(heat)


# What a moving piece leaves no room for escapes, instead of holding the piece where it is.
func set_vent(on: bool) -> bool: return _world.has_method("object_shard_set_vent") and _world.object_shard_set_vent(on)


func set_rubble_keep(crushed: int, shed: int, cut: int) -> bool:
	return _world.has_method("object_shard_set_rubble_keep") and _world.object_shard_set_rubble_keep(crushed,shed,cut)


# Parts of at most this many cells turn to rubble as they come off. See set_shed_limit.
func set_shed_limit(cells: int) -> bool:
	return _world.has_method("object_shard_set_shed_limit") and _world.object_shard_set_shed_limit(cells)


func _erase_fixed(cells: Array, operation: String = "erase") -> Dictionary:
	return _world.object_shard_workbench_action({"operation":operation}.merged(_edit_identity()).merged({"domain":"terrain","terrain_cells":cells,
		"position":cells[0],"target":{},"observation":{"world_revision":int(_world.revision)}}))


# Local structural cells of one body whose centres lie in a cut band, or all of
# them. Working on the body's own grid leaves no hidden cell behind a turned cut.
func _band_cells(id: int, at := Vector2i.ZERO, along := Vector2.ZERO, box := Rect2i()) -> PackedInt32Array:
	var shard := _shard(id)
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	var width := int(shard.width)
	var result := PackedInt32Array()
	for index: int in shard.roles.size():
		if int(shard.roles[index]) != 1: continue
		if along != Vector2.ZERO:
			var spot: Vector2 = pose*(Vector2(index%width,index/width)+Vector2(0.5,0.5))
			if not Rect2(box).has_point(spot) or absf((spot-Vector2(at)-Vector2(0.5,0.5)).cross(along)) > CUT_WIDTH*0.5: continue
		result.append(index)
	return result


# Every target carries the exact cell it expects. The batch is one geometry
# rebuild, and nothing is written if any witness moved.
func _erase_owned(id: int, cells: PackedInt32Array) -> Dictionary:
	var shard := _shard(id)
	if shard.is_empty() or cells.is_empty(): return {"ok":false,"outcome":"cut_empty"}
	var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	var identity := _edit_identity().merged({"session":int(_owner._material_session),"owner_epoch":0,"transport_generation":0,"local_cells":true})
	var width := int(shard.width)
	var targets: Array = []
	for index: int in cells:
		if index < 0 or index >= shard.roles.size() or int(shard.roles[index]) != 1: continue
		targets.append({"position":Vector2i((pose*(Vector2(index%width,index/width)+Vector2(0.5,0.5))).floor()),"owner":id,"cell":index,
			"generation":int(shard.generation),"body_generation":int(shard.body_generation),"geometry_revision":int(shard.geometry_revision),
			"pose_serial":int(shard.pose_serial),"material_revision":int(shard.material_revision),
			"incarnation":int(shard.incarnations[index]),"session":identity.session,"owner_epoch":0,
			"shard_session":identity.shard_session,"world_incarnation":identity.world_incarnation,
			"transport_generation":0,"publication_sequence":0,
			"expected":{"material":int(shard.materials[index]),"state_a":int(shard.states_a[index]),
				"state_b":int(shard.states_b[index]),"temperature":int(shard.temperature[index])}})
	if targets.is_empty(): return {"ok":false,"outcome":"cut_empty"}
	return _world.object_shard_workbench_action(identity.merged({"targets":targets,"target":targets[0],
		"position":targets[0].position,"observation":{"publication_sequence":0}}))


# FRAGMENT-CONTINUITY-005: one Split request cuts the body's ACTUAL structural
# cells, not its carrier frame. A child keeps its parent's carrier, so the old
# fixed carrier column (width / 2) was empty after the first split and every
# further request "succeeded" with zero cells. The cut is the full line, along
# the occupied extent's longer axis, that best balances structural mass on
# both sides (ties: the old centre column, then the occupied centre).
# Nothing to cut is an honest refusal; a cut that does not disconnect the
# body is reported as a notch, never as a split.
func _split(id: int) -> Dictionary:
	var original: Dictionary = _shard(id)
	var width: int = int(original.get("width",0))
	var height: int = int(original.get("height",0))
	if width < 1 or height < 1 or width * height > MAX_EDIT_CELLS:
		return _refuse("material_split_bounds")
	var plan: Dictionary = _split_plan(original)
	if plan.is_empty():
		return _refuse("material_split_too_small",
			"This body is under three cells across in both directions; erase single cells instead.")
	var before_ids: Dictionary = {}
	for shard: Dictionary in _frame.get("shards",[]):
		before_ids[int(shard.id)] = true
	var structural_before: int = int(original.get("structural",0))
	# The line goes in one witnessed batch with one geometry rebuild. If the
	# batch is refused, nothing was written and the single-cell path below runs.
	_note_parent(id)
	var batch: Dictionary = _erase_owned(id,plan.cells) if split_in_one else {}
	var removed: int = int(batch.get("removed_cells",0)) if batch.get("ok",false) else 0
	if batch.get("partial",false): return _hold("material_split_partial",batch)
	if removed > 0:
		var fitted: Dictionary = synchronize(false)
		if not fitted.get("accepted",false):
			return _record({"accepted":false,"reason":"material_split_partial","committed_cells":removed,"cut":plan.cut,"detail":fitted,
				"requires_world_replacement":fitted.get("requires_world_replacement",false)})
	for cell: int in plan.cells:
		var fresh: Dictionary = _shard(id)
		if fresh.is_empty() or cell >= fresh.roles.size() or int(fresh.roles[cell]) != 1:
			continue
		var edited: Dictionary = action("erase",id,cell)
		if not edited.get("accepted",false):
			return _record({"accepted":false,"reason":"material_split_partial" if removed > 0 else "material_split_refused",
				"committed_cells":removed,"cut":plan.cut,"detail":edited,
				"requires_world_replacement":edited.get("requires_world_replacement",false)})
		removed += 1
	if removed == 0:
		return _refuse("material_split_empty","The chosen cut held no erasable structural cells; nothing changed.")
	var installed: Dictionary = synchronize(true)
	_parent = 0
	installed["committed_cells"] = removed
	installed["operation"] = "split"
	installed["cut"] = plan.cut
	var created: Array[int] = []
	for shard: Dictionary in _frame.get("shards",[]):
		if not before_ids.has(int(shard.id)): created.append(int(shard.id))
	var parent: Dictionary = _shard(id)
	var outcome: String = "notched"
	if not created.is_empty(): outcome = "separated"
	elif int(parent.get("islands",1)) > 1 or parent.get("fragment_deferred",false) or parent.get("split_pending",false):
		outcome = "separated_deferred"
	installed["split_outcome"] = outcome
	installed["new_body_ids"] = created
	installed["structural_before"] = structural_before
	installed["structural_after"] = int(parent.get("structural",0))
	return _record(installed)


# The cut line for _split: {"cut": {axis, index, balance}, "cells": carrier
# indices}. Empty when the occupied extent is under three cells on both axes.
static func _split_plan(shard: Dictionary) -> Dictionary:
	var width: int = int(shard.get("width",0))
	var height: int = int(shard.get("height",0))
	var roles: Variant = shard.get("roles",PackedByteArray())
	var columns := PackedInt32Array(); columns.resize(width)
	var rows := PackedInt32Array(); rows.resize(height)
	var total: int = 0
	for y: int in range(height):
		for x: int in range(width):
			var i: int = y * width + x
			if i < roles.size() and int(roles[i]) == 1:
				columns[x] += 1
				rows[y] += 1
				total += 1
	var x_range: Vector2i = _occupied(columns)
	var y_range: Vector2i = _occupied(rows)
	var span_x: int = x_range.y - x_range.x + 1 if x_range.x >= 0 else 0
	var span_y: int = y_range.y - y_range.x + 1 if y_range.x >= 0 else 0
	if total == 0 or (span_x < 3 and span_y < 3): return {}
	var vertical: bool = span_x >= span_y if span_x >= 3 and span_y >= 3 else span_x >= 3
	var counts: PackedInt32Array = columns if vertical else rows
	var occupied: Vector2i = x_range if vertical else y_range
	var preferred: int = (width if vertical else height) / 2
	var centre: float = float(occupied.x + occupied.y) * 0.5
	var best: int = -1
	var best_key := Vector3(INF, INF, INF)
	var before: int = 0
	for index: int in range(occupied.x, occupied.y + 1):
		var after: int = total - before - counts[index]
		if index > occupied.x and index < occupied.y and counts[index] > 0:
			var key := Vector3(absi(before - after), absi(index - preferred), absf(float(index) - centre))
			if key < best_key:
				best_key = key
				best = index
		before += counts[index]
	if best < 0: return {}
	var cells := PackedInt32Array()
	for k: int in range(height if vertical else width):
		var i: int = k * width + best if vertical else best * width + k
		if i < roles.size() and int(roles[i]) == 1: cells.append(i)
	return {"cut":{"axis":"column" if vertical else "row","index":best,"cells":cells.size(),"balance":int(best_key.x)},"cells":cells}


static func _occupied(counts: PackedInt32Array) -> Vector2i:
	var first: int = -1
	var last: int = -1
	for i: int in range(counts.size()):
		if counts[i] > 0:
			if first < 0: first = i
			last = i
	return Vector2i(first, last)


func capture() -> Dictionary:
	return _refuse("native_coherent_material_capture_unsupported",
		"This save format cannot capture coherent material ownership. Return to a native-only authored session before saving.")


func status() -> Dictionary:
	if not _on_main_thread():
		return {"active":false,"reason":"main_thread_required"}
	return {"active":_active,"current":_current(),"busy":_busy,"fault":_fault,
		"intervals":_intervals,"body_count":_body_count(),"native_instance_id":_world_instance,
		"native_generation":_world_generation,"native_tick":int(_frame.get("tick",-1)),
		"last_result":_last_result.duplicate(true),
		"owner":_owner.material_diagnostics() if _owner != null else {},
		"interval":_owner.interval_status() if _owner != null else {}}


func stop(defer_viewport_free: bool = false) -> Dictionary:
	if not _on_main_thread():
		return _refuse("main_thread_required")
	# Retirement is a lifecycle barrier. Return the loan without publishing.
	if pending(): collect()
	# Main may be leaving SceneTree.root while that parent is removing children.
	# Removing our sibling viewport immediately from that callback is unsafe.
	# Once requested, deferred scene retirement remains sticky across retries.
	_defer_viewport_retirement = _defer_viewport_retirement or defer_viewport_free
	if _owner != null:
		_owner.shutdown()
		if _owner._material_retirement_pending:
			return _record({"accepted":false,"reason":"material_retirement_pending",
				"deferred":true,"requires_world_replacement":true})
		_retirement_requires_replacement = true
	_owner = null
	_active = false
	_frame.clear()
	if is_instance_valid(_viewport):
		if _defer_viewport_retirement or _viewport.is_queued_for_deletion():
			if not _viewport.is_queued_for_deletion():
				_viewport.queue_free()
			return _record({"accepted":false,"reason":"material_viewport_retirement_pending",
				"deferred":true,"requires_world_replacement":_retirement_requires_replacement})
		_viewport.free()
	elif is_instance_valid(_host):
		_host.queue_free()
	_viewport = null
	_world = null
	_host = null
	return _record({"accepted":true,"reason":"material_component_retired",
		"requires_world_replacement":_retirement_requires_replacement,
		"message":"Restart or replace this session before native-only continuation." if _retirement_requires_replacement else ""})


func retirement_custody() -> RefCounted:
	return RetirementCustody.new(self) if _on_main_thread() else null
