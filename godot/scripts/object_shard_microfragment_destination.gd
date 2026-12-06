extends RefCounted

## Derived compact physics resources, subordinate to the existing Main owner.
## No native material authority, no acknowledgement API, and no space stepping.
## Installation readback is evidence for Coordinator admission, never admission.
const MAX_SLOTS: int = 32
const MAX_CELLS: int = 1024
const MAX_SHAPES: int = 256
const NATIVE_COMPACT_CELLS: int = 64
const NATIVE_COMPACT_SHAPES: int = 16
const SERVER: StringName = &"RapierPhysicsServer2D"
var _owner: WeakRef
var _space: RID
var _generation: int = 0
var _native_instance: int = 0
var _world_incarnation: int = 0
var _slots: Dictionary = {}
var _last_transaction: int = 0
var _shapes: Dictionary = {}
var _fault: String = ""
var _last_step: int = -1
var _last_tick: int = -1


func initialize(owner: RefCounted) -> Dictionary:
	if _owner != null or not is_instance_valid(owner):
		return _refuse("single_owner_lifetime")
	if (not owner.has_method("_material_boundary") or not owner._material_boundary()
		or not ClassDB.class_exists(SERVER) or not owner._space.is_valid()
		or not is_instance_valid(owner._native_world)
		or not owner._native_world.is_class("CyberNativeCellWorld")):
		return _refuse("actual_selected_material_owner_required")
	_owner = weakref(owner)
	_space = owner._space
	_generation = owner.generation()
	_native_instance = owner._native_world.get_instance_id()
	_world_incarnation = owner._material_incarnation
	_last_step = owner._manual_step_count
	_last_tick = owner._native_world.get_tick_index()
	return {"accepted":true,"generation":_generation,"space_id":_space.get_id(),"material_credit":false}


func _current_owner() -> RefCounted:
	if _owner == null:
		return null
	var owner: RefCounted = _owner.get_ref()
	if (not is_instance_valid(owner) or not owner._on_owner_thread() or not owner._initialized
		or owner.generation() != _generation or owner._space != _space or not owner._native_is_current()
		or owner._native_world.get_instance_id() != _native_instance
		or owner._material_incarnation != _world_incarnation):
		return null
	return owner


func _at_boundary() -> bool:
	var owner: RefCounted = _current_owner()
	return owner != null and owner._material_boundary() and _fault.is_empty()


func _refuse(reason: String) -> Dictionary:
	return {"accepted":false,"reason":reason,"fault":_fault,"material_credit":false}


func _quarantine(reason: String) -> Dictionary:
	_fault = reason
	return _refuse(reason)


func _usage() -> Vector3i:
	var cells: int = 0
	var shapes: int = 0
	for slot: Dictionary in _slots.values():
		cells += slot.occupied.size() / 2
		shapes += slot.rectangles.size() / 4
	return Vector3i(_slots.size(),cells,shapes)


func _cover(occupied: PackedInt32Array) -> PackedInt32Array:
	# Exact row runs, coalesced vertically. Empty extent owns no shapes or mass.
	var rows: Dictionary = {}
	for index: int in range(0,occupied.size(),2):
		var y: int = occupied[index + 1]
		if not rows.has(y):
			rows[y] = []
		rows[y].append(occupied[index])
	var ys: Array = rows.keys()
	ys.sort()
	var rectangles: Array[Rect2i] = []
	var last: Dictionary = {}
	for y: int in ys:
		var xs: Array = rows[y]
		xs.sort()
		var cursor: int = 0
		var next: Dictionary = {}
		while cursor < xs.size():
			var start: int = int(xs[cursor])
			var end: int = start + 1
			cursor += 1
			while cursor < xs.size() and int(xs[cursor]) == end:
				end += 1
				cursor += 1
			var key := Vector2i(start,end - start)
			var previous: int = int(last.get(key,-1))
			if previous >= 0 and rectangles[previous].end.y == y:
				var rectangle: Rect2i = rectangles[previous]
				rectangle.size.y += 1
				rectangles[previous] = rectangle
				next[key] = previous
			else:
				next[key] = rectangles.size()
				rectangles.append(Rect2i(start,y,end - start,1))
		last = next
	var packed := PackedInt32Array()
	for rectangle: Rect2i in rectangles:
		packed.append_array(PackedInt32Array([rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y]))
	return packed


func _cover_native_compact(occupied: PackedInt32Array) -> PackedInt32Array:
	# Frozen historical exact-union control. Production reservation uses the
	# canonical full-body cover; a smaller transposed cover is not evidence of
	# equivalent selected-backend contact geometry.
	var original: PackedInt32Array = _cover(occupied)
	if original.size() / 4 <= NATIVE_COMPACT_SHAPES:
		return original
	var transposed := PackedInt32Array()
	for index: int in range(0,occupied.size(),2):
		transposed.append_array(PackedInt32Array([occupied[index + 1],occupied[index]]))
	var alternate: PackedInt32Array = _cover(transposed)
	if alternate.size() / 4 > NATIVE_COMPACT_SHAPES:
		return original
	for index: int in range(0,alternate.size(),4):
		var rectangle := Rect2i(alternate[index],alternate[index + 1],alternate[index + 2],alternate[index + 3])
		alternate[index] = rectangle.position.y
		alternate[index + 1] = rectangle.position.x
		alternate[index + 2] = rectangle.size.y
		alternate[index + 3] = rectangle.size.x
	return alternate


func reserve_physics(specification: Dictionary) -> Dictionary:
	if not _at_boundary():
		return _refuse("material_boundary")
	for key: String in ["transaction","reservation_generation","destination_generation","geometry_revision",
		"material_revision","completed_tick","component_digest","occupied","position","rotation","velocity","angular_velocity","mass","inertia","com"]:
		if not specification.has(key):
			return _refuse("specification_schema")
	for key: String in ["transaction","reservation_generation","destination_generation","geometry_revision","material_revision"]:
		if typeof(specification[key]) != TYPE_INT or int(specification[key]) <= 0:
			return _refuse("identity")
	var tx: int = int(specification.transaction)
	# Native transactions are strictly increasing within this owner lifetime.
	# A scalar high-water fence rejects every old receipt without accumulating a
	# permanent history entry for each successfully retired fragment.
	if tx <= _last_transaction:
		return _refuse("transaction_reuse_or_order")
	var owner: RefCounted = _current_owner()
	if (typeof(specification.completed_tick) != TYPE_INT or int(specification.completed_tick) != owner._native_world.get_tick_index()
		or typeof(specification.component_digest) != TYPE_STRING or str(specification.component_digest).is_empty()
		or typeof(specification.occupied) != TYPE_PACKED_INT32_ARRAY):
		return _refuse("capture_frontier_or_payload")
	for key: String in ["position","velocity","com"]:
		if typeof(specification[key]) != TYPE_VECTOR2 or not Vector2(specification[key]).is_finite():
			return _refuse("physical_vector")
	for key: String in ["rotation","angular_velocity","mass","inertia"]:
		if typeof(specification[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(specification[key])):
			return _refuse("physical_scalar")
	var occupied: PackedInt32Array = specification.occupied
	if occupied.is_empty() or occupied.size() % 2 != 0 or occupied.size() / 2 > MAX_CELLS:
		return _refuse("occupied_count")
	# This marker belongs only to native M5's bounded compact slots. Independent
	# raw-resource callers retain their original row-run cover and limits.
	if specification.has("native_compact_slot") and (typeof(specification.native_compact_slot) != TYPE_BOOL
		or not specification.native_compact_slot or occupied.size() / 2 > NATIVE_COMPACT_CELLS):
		return _refuse("native_compact_slot_limit")
	var native_compact: bool = specification.get("native_compact_slot",false)
	var seen: Dictionary = {}
	var com := Vector2.ZERO
	for index: int in range(0,occupied.size(),2):
		var cell := Vector2i(occupied[index],occupied[index + 1])
		if cell.x < 0 or cell.y < 0 or cell.x > 65535 or cell.y > 65535 or seen.has(cell):
			return _refuse("occupied_identity")
		seen[cell] = true
		com += Vector2(cell) + Vector2(0.5,0.5)
	var mass: float = float(occupied.size() / 2)
	com /= mass
	var inertia: float = 0.0
	for cell: Vector2i in seen:
		inertia += (Vector2(cell) + Vector2(0.5,0.5) - com).length_squared() + 1.0 / 6.0
	if not is_equal_approx(mass,float(specification.mass)) or not com.is_equal_approx(specification.com) or not is_equal_approx(inertia,float(specification.inertia)):
		return _refuse("unit_square_mass_policy")
	var rectangles: PackedInt32Array = _cover(occupied)
	if native_compact and rectangles.size() / 4 > NATIVE_COMPACT_SHAPES:
		return _refuse("native_compact_shape_limit")
	var used: Vector3i = _usage()
	if used.x >= MAX_SLOTS or used.y + int(mass) > MAX_CELLS or used.z + rectangles.size() / 4 > MAX_SHAPES:
		return _refuse("experimental_destination_capacity")
	var rid: RID = PhysicsServer2D.body_create()
	if not rid.is_valid():
		return _refuse("body_allocation")
	# Reserve Godot resources and exact shape capacity without inserting live
	# backend colliders. Both full and compact bodies enter the selected space
	# only after the source/terrain transaction reaches its installation fence.
	# Earlier insertion made contact-pair orientation depend on representation.
	PhysicsServer2D.body_set_mode(rid,PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_collision_layer(rid,0)
	PhysicsServer2D.body_set_collision_mask(rid,0)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(float(specification.rotation),specification.position))
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_FRICTION,0.78)
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_BOUNCE,0.0)
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,owner._material_gravity / maxf(1.0,float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))))
	PhysicsServer2D.body_set_continuous_collision_detection_mode(rid,PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	PhysicsServer2D.body_set_max_contacts_reported(rid,32)
	var keys: Array[Vector2i] = []
	for index: int in range(0,rectangles.size(),4):
		var key := Vector2i(rectangles[index + 2],rectangles[index + 3])
		if not _shapes.has(key):
			var shape: RID = PhysicsServer2D.rectangle_shape_create()
			if not shape.is_valid():
				PhysicsServer2D.free_rid(rid)
				_release_shapes(keys)
				return _refuse("shape_allocation")
			PhysicsServer2D.shape_set_data(shape,Vector2(key) * 0.5)
			_shapes[key] = {"rid":shape,"references":0}
		_shapes[key].references += 1
		keys.append(key)
		PhysicsServer2D.body_add_shape(rid,_shapes[key].rid,Transform2D(0.0,Vector2(rectangles[index],rectangles[index + 1]) + Vector2(key) * 0.5))
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_MASS,mass)
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA,inertia)
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS,com)
	var slot: Dictionary = specification.duplicate(true)
	slot["rid"] = rid
	slot["rectangles"] = rectangles
	slot["shape_keys"] = keys
	slot["installed"] = false
	if (not _geometry_matches(slot) or PhysicsServer2D.body_get_space(rid).is_valid()
			or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_STATIC
			or PhysicsServer2D.body_get_collision_layer(rid) != 0 or PhysicsServer2D.body_get_collision_mask(rid) != 0):
		PhysicsServer2D.free_rid(rid)
		_release_shapes(keys)
		return _refuse("reservation_readback")
	_slots[tx] = slot
	_last_transaction = tx
	return {"accepted":true,"transaction":tx,"reservation_generation":slot.reservation_generation,"resource_id":rid.get_id(),
		"cells":int(mass),"shape_count":rectangles.size() / 4,"rectangles":rectangles.duplicate(),"installed":false,"material_credit":false}


func _geometry_matches(slot: Dictionary) -> bool:
	var rid: RID = slot.rid
	var rectangles: PackedInt32Array = slot.rectangles
	if PhysicsServer2D.body_get_shape_count(rid) != rectangles.size() / 4:
		return false
	for index: int in range(rectangles.size() / 4):
		var at: int = index * 4
		var half := Vector2(rectangles[at + 2],rectangles[at + 3]) * 0.5
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var expected := Transform2D(0.0,Vector2(rectangles[at],rectangles[at + 1]) + half)
		if (PhysicsServer2D.shape_get_type(shape) != PhysicsServer2D.SHAPE_RECTANGLE
			or not Vector2(PhysicsServer2D.shape_get_data(shape)).is_equal_approx(half)
			or not PhysicsServer2D.body_get_shape_transform(rid,index).is_equal_approx(expected)):
			return false
	return (is_equal_approx(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),float(slot.mass))
		and is_equal_approx(float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)),float(slot.inertia))
		and Vector2(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)).is_equal_approx(slot.com))


func install_physics(transaction: int, reservation_generation: int) -> Dictionary:
	# Main owner calls after actual debit and source geometry commitment. Native
	# credit remains distinct: this method only installs and reads real resources.
	if not _at_boundary() or not _slots.has(transaction):
		return _refuse("installation_boundary")
	var slot: Dictionary = _slots[transaction]
	var owner: RefCounted = _current_owner()
	if slot.installed or int(slot.reservation_generation) != reservation_generation or int(slot.completed_tick) != owner._native_world.get_tick_index():
		return _refuse("installation_frontier")
	if not _geometry_matches(slot):
		return _quarantine("reserved_geometry_changed")
	var rid: RID = slot.rid
	if (PhysicsServer2D.body_get_space(rid).is_valid()
		or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_STATIC
		or PhysicsServer2D.body_get_collision_layer(rid) != 0
		or PhysicsServer2D.body_get_collision_mask(rid) != 0):
		return _quarantine("reserved_physical_frontier_changed")
	# Attachment creates the backend body/colliders while still frozen. Keep
	# this ordering aligned with full-body activation after terrain commitment.
	PhysicsServer2D.body_set_space(rid,_space)
	PhysicsServer2D.body_set_mode(rid,PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_collision_layer(rid,1)
	PhysicsServer2D.body_set_collision_mask(rid,1)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,slot.velocity)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,slot.angular_velocity)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING,false)
	# Partial installation retains its actual RID and cannot cancel or retry.
	slot.installed = true
	var actual: Dictionary = _read_slot(slot)
	var expected := Transform2D(float(slot.rotation),slot.position)
	if (actual.is_empty() or not Transform2D(actual.transform).is_equal_approx(expected)
		or not Vector2(actual.velocity).is_equal_approx(slot.velocity)
		or not is_equal_approx(float(actual.angular_velocity),float(slot.angular_velocity))):
		return _quarantine("installation_readback_after_commit")
	actual["accepted"] = true
	actual["kind"] = "MicrofragmentPhysicalInstallationObserved"
	actual["material_credit"] = false
	return actual


func _read_slot(slot: Dictionary) -> Dictionary:
	var rid: RID = slot.rid
	if (not _geometry_matches(slot) or PhysicsServer2D.body_get_space(rid) != _space
		or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID
		or PhysicsServer2D.body_get_collision_layer(rid) != 1 or PhysicsServer2D.body_get_collision_mask(rid) != 1):
		return {}
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	if not pose.is_finite() or not velocity.is_finite() or not is_finite(omega):
		return {}
	var contacts: Array[int] = []
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	if direct != null:
		for index: int in range(direct.get_contact_count()):
			contacts.append(direct.get_contact_collider(index).get_id())
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var shape_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		shapes.append({"resource_id":shape.get_id(),"half_extents":[half.x,half.y],
			"transform":[shape_pose.x.x,shape_pose.x.y,shape_pose.y.x,shape_pose.y.y,shape_pose.origin.x,shape_pose.origin.y]})
	var actual_mass: float = float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS))
	var actual_inertia: float = float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA))
	var actual_com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	if (direct == null or not is_equal_approx(direct.inverse_mass,1.0 / actual_mass)
		or not is_equal_approx(direct.inverse_inertia,1.0 / actual_inertia)
		or not direct.center_of_mass_local.is_equal_approx(actual_com)):
		return {}
	var evidence: Dictionary = {"resource_id":rid.get_id(),"space_id":_space.get_id(),"owner_generation":_generation,
		"destination_generation":slot.destination_generation,"geometry_revision":slot.geometry_revision,
		"component_digest":slot.component_digest,"pose":[pose.origin.x,pose.origin.y,pose.get_rotation()],
		"velocity":[velocity.x,velocity.y,omega],"mass":actual_mass,"inertia":actual_inertia,
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"com":[actual_com.x,actual_com.y],"shapes":shapes.duplicate(true),"contacts":contacts.duplicate(),
		"direct_state_available":direct != null}
	if direct != null:
		evidence["effective_inverse_mass"] = direct.inverse_mass
		evidence["effective_inverse_inertia"] = direct.inverse_inertia
		evidence["effective_local_com"] = [direct.center_of_mass_local.x,direct.center_of_mass_local.y]
	return {"transaction":slot.transaction,"reservation_generation":slot.reservation_generation,"destination_generation":slot.destination_generation,
		"owner_generation":_generation,"world_incarnation":_world_incarnation,"resource_id":rid.get_id(),"space_id":_space.get_id(),
		"geometry_revision":slot.geometry_revision,"material_revision":slot.material_revision,"component_digest":slot.component_digest,
		"transform":pose,"world_com":pose * Vector2(slot.com),"velocity":velocity,"angular_velocity":omega,
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"mass":actual_mass,"inertia":actual_inertia,"com":actual_com,"shape_readback":shapes,
		"contact_resource_ids":contacts,"physical_evidence":evidence}


func validate_before_interval() -> Dictionary:
	if not _at_boundary():
		return _refuse("material_boundary")
	for slot: Dictionary in _slots.values():
		if not slot.installed:
			return _refuse("prepared_destination_pending")
		if _read_slot(slot).is_empty():
			return _quarantine("live_geometry_or_space_changed")
	return {"accepted":true,"count":_slots.size(),"material_credit":false}


func collect_completed() -> Dictionary:
	if not _at_boundary():
		return _refuse("completed_material_boundary")
	var owner: RefCounted = _current_owner()
	var tick: int = owner._native_world.get_tick_index()
	var step: int = owner._manual_step_count
	if tick != _last_tick + 1 or step <= _last_step or step - _last_step > 16:
		return _refuse("completed_frontier")
	var rows: Array[Dictionary] = []
	var ids: Array = _slots.keys()
	ids.sort()
	for id: int in ids:
		var slot: Dictionary = _slots[id]
		if not slot.installed:
			return _refuse("prepared_destination_pending")
		var actual: Dictionary = _read_slot(slot)
		if actual.is_empty():
			return _quarantine("completed_geometry_or_space_changed")
		actual["completed_tick"] = tick
		actual["physics_step"] = step
		rows.append(actual)
	_last_tick = tick
	_last_step = step
	return {"accepted":true,"completed_tick":tick,"physics_step":step,"owner_generation":_generation,
		"rows":rows,"scope":"physical_resources_only","material_credit":false}


func cancel_prepared(transaction: int, reservation_generation: int) -> Dictionary:
	if not _at_boundary() or not _slots.has(transaction):
		return _refuse("cancellation_boundary")
	var slot: Dictionary = _slots[transaction]
	if slot.installed or int(slot.reservation_generation) != reservation_generation:
		return _refuse("committed_or_stale_cancellation")
	PhysicsServer2D.free_rid(slot.rid)
	_release_shapes(slot.shape_keys)
	_slots.erase(transaction)
	return {"accepted":true,"material_credit":false,"resource_retired":true}


func release_acknowledged(transaction: int, reservation_generation: int) -> Dictionary:
	# The actual native owner has already freed the exact raw body after World
	# credit and terrain acknowledgement. This helper only releases derived shape
	# references. A caller-supplied receipt can never authorize that operation.
	if not _at_boundary() or not _slots.has(transaction):
		return _refuse("retirement_boundary")
	var slot: Dictionary = _slots[transaction]
	if not slot.installed or int(slot.reservation_generation) != reservation_generation:
		return _refuse("retirement_slot_generation")
	var owner: RefCounted = _current_owner()
	var receipt: Dictionary = {}
	for compact: Dictionary in owner.m5_status().get("microfragments",[]):
		var observed: Dictionary = compact.get("resource_retirement",{})
		if (str(observed.get("transaction","")) == str(transaction)
			and str(observed.get("destination_generation","")) == str(reservation_generation)
			and str(observed.get("resource_id","")) == str(slot.rid.get_id())):
			receipt = observed
			break
	for field: String in ["body_freed","native_material_committed","terrain_acknowledged","slot_released"]:
		if not receipt.get(field,false):
			return _refuse("actual_native_retirement_receipt_required")
	if str(receipt.get("owner_generation","")) != str(_generation):
		return _refuse("retirement_owner_generation")
	_release_shapes(slot.shape_keys)
	_slots.erase(transaction)
	return {"accepted":true,"transaction":transaction,"reservation_generation":reservation_generation,
		"resource_retired":true,"derived_shape_references_released":true,"material_credit":false,
		"receipt":receipt.duplicate(true)}


func _release_shapes(keys: Array[Vector2i]) -> void:
	for key: Vector2i in keys:
		_shapes[key].references -= 1
		if int(_shapes[key].references) == 0:
			PhysicsServer2D.free_rid(_shapes[key].rid)
			_shapes.erase(key)


func close_after_owner_retirement() -> Dictionary:
	# Whole-owner disposal only. Natural retirement requires actual destination
	# material credit, which this physical-only helper cannot authenticate.
	if _owner == null:
		return _refuse("owner_missing")
	var owner: RefCounted = _owner.get_ref()
	if (not is_instance_valid(owner) or not owner._on_owner_thread() or owner._initialized
		or owner._stepping or owner._interval_dispatch or owner._native_world != null or owner._native_retirement_pending):
		return _refuse("native_owner_retirement_required")
	var native_retirement: Dictionary = owner._native_retirement_receipt.get("m5_micro_resource_retirement",{})
	var native_resources: Dictionary = {}
	for retired: Dictionary in native_retirement.get("resources",[native_retirement]):
		if retired.get("body_freed",false):
			native_resources[str(retired.get("resource_id",""))] = retired
	for slot: Dictionary in _slots.values():
		# The native material owner releases its exact stored compact RID at
		# acknowledged whole-owner retirement. Physical-only controls still
		# release their own resources here. Pooled shape resources own no matter.
		if not native_resources.has(str(slot.rid.get_id())):
			PhysicsServer2D.free_rid(slot.rid)
		_release_shapes(slot.shape_keys)
	_slots.clear()
	return {"accepted":true,"resources_retired":_slots.is_empty() and _shapes.is_empty(),
		"scope":"whole_owner_disposal","natural_material_retirement":false}


func diagnostics() -> Dictionary:
	var references: int = 0
	for shape: Dictionary in _shapes.values():
		references += int(shape.references)
	return {"slots_cells_shapes":_usage(),"limits":Vector3i(MAX_SLOTS,MAX_CELLS,MAX_SHAPES),"pooled_shapes":_shapes.size(),
		"pooled_shape_references":references,
		"fault":_fault,"owner_generation":_generation,"space_id":_space.get_id(),"completed_tick":_last_tick,
		"physics_step":_last_step,"last_transaction":_last_transaction,
		"scope":"physical_resources_only","authoritative_material_cells":0}


func release_split_source(split_transaction: int) -> Dictionary:
	if not _at_boundary():
		return _refuse("split_source_release_boundary")
	var owner: RefCounted = _current_owner()
	var split: Dictionary = owner.m5_status().get("compact_split",{})
	var receipt: Dictionary = split.get("source_retirement",{})
	if (int(split.get("transaction",0)) != split_transaction or str(split.get("phase","")) != "ResourceRetired"
		or not receipt.get("body_freed",false) or not receipt.get("native_material_partition_committed",false)
		or str(receipt.get("owner_generation","")) != str(_generation)):
		return _refuse("actual_split_source_retirement_required")
	var transaction: int = int(receipt.get("transaction",0))
	if not _slots.has(transaction):
		return {"accepted":true,"already_released":true,"material_credit":false,"receipt":receipt.duplicate(true)}
	var slot: Dictionary = _slots[transaction]
	if (not slot.installed or str(slot.rid.get_id()) != str(receipt.get("resource_id",""))
		or int(slot.destination_generation) != int(receipt.get("destination_generation",0))):
		return _refuse("split_source_resource_generation")
	_release_shapes(slot.shape_keys)
	_slots.erase(transaction)
	return {"accepted":true,"material_credit":false,"resource_retired":true,
		"derived_shape_references_released":true,"receipt":receipt.duplicate(true)}


func release_split_cancelled(split_transaction: int) -> Dictionary:
	if not _at_boundary():
		return _refuse("split_cancel_release_boundary")
	var owner: RefCounted = _current_owner()
	var status: Dictionary = owner.m5_status()
	var split: Dictionary = status.get("compact_split",{})
	if int(split.get("transaction",0)) != split_transaction or str(split.get("phase","")) != "Cancelled":
		return _refuse("actual_split_cancellation_required")
	var released: Array[Dictionary] = []
	for child: Dictionary in split.get("children",[]):
		var transaction: int = int(child.transaction)
		if not _slots.has(transaction):
			continue
		var slot: Dictionary = _slots[transaction]
		if slot.installed or int(slot.destination_generation) != int(child.destination_generation):
			return _refuse("split_cancel_live_or_stale_child")
		if not child.get("reserved",false):
			var cancelled: Dictionary = cancel_prepared(transaction,int(slot.destination_generation))
			if not cancelled.get("accepted",false):
				return cancelled
			cancelled["resource_id"] = str(slot.rid.get_id())
			cancelled["transaction"] = str(transaction)
			cancelled["destination_generation"] = str(slot.destination_generation)
			cancelled["body_freed"] = true
			cancelled["scope"] = "cancelled_unregistered_compact_split_child"
			released.append(cancelled)
			continue
		var receipt: Dictionary = status.microfragments[int(child.slot)].get("resource_retirement",{})
		if (not receipt.get("body_freed",false) or str(receipt.get("transaction","")) != str(transaction)
			or str(receipt.get("resource_id","")) != str(slot.rid.get_id())
			or int(receipt.get("destination_generation",0)) != int(slot.destination_generation)):
			return _refuse("split_cancel_actual_native_free_required")
		_release_shapes(slot.shape_keys)
		_slots.erase(transaction)
		released.append(receipt.duplicate(true))
	return {"accepted":true,"material_credit":false,"derived_shape_references_released":true,"resources":released}
