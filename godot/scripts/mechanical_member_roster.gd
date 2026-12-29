extends RefCounted

# Implementation helper called only by the leased mechanical owner. It never
# advances a solver or owns a second space. Scene references remain main-thread
# local; commands and published roster records contain values only.
const MAX_SHAPES: int = 1024 # An owner of more bodies than usual raises its own roster_shape_capacity.


static var _reads_roster: int = -1 # Whether this library makes the member checks itself.
static var _native_reader: int = 0 # Whether this library reads rectangles itself: 1 yes, 2 no.


static func configuration(rid: RID, body: RigidBody2D = null) -> Array:
	if _native_reader == 0:
		_native_reader = 1 if ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_has_method(&"CyberNativeCellWorld",&"body_configuration") else 2
	if _native_reader == 1:
		var read: Array = ClassDB.class_call_static(&"CyberNativeCellWorld",&"body_configuration",rid,body if is_instance_valid(body) else null)
		if not read.is_empty(): return read
	var shapes: Array = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid, index)
		shapes.append([shape.get_id(), PhysicsServer2D.shape_get_type(shape),
			PhysicsServer2D.shape_get_data(shape), PhysicsServer2D.body_get_shape_transform(rid, index)])
	# Godot exposes no disabled-slot getter. Under this scene-backed contract
	# these authored flags belong to the exclusive consumer; raw server changes
	# to slot enablement are outside the supported geometry contract.
	var enabled_slots: Array = []
	if is_instance_valid(body):
		for child: Node in body.get_children():
			if child is CollisionShape2D:
				enabled_slots.append([child.get_instance_id(), (child as CollisionShape2D).disabled])
	return [PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
		PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA),
		PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS), shapes, enabled_slots]


static func reconcile(owner: RefCounted, expected_generation: int, expected_revision: int,
		members: Array[Dictionary]) -> Dictionary:
	if not owner._on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not owner._initialized or not owner._dynamic_roster or owner._compatibility_mode:
		return owner._refuse_command("dynamic_roster_required")
	if owner._stepping or not owner._queued_commands.is_empty() or not owner._cohort_reconciliation_allowed():
		return owner._refuse_command("roster_boundary")
	if not owner._cohort_fault.is_empty() and owner._cohort_fault != "geometry_revision_pending":
		return owner._refuse_command("cohort_quarantined")
	if expected_generation != owner._generation or expected_revision != owner._roster_revision:
		return owner._refuse_command("roster_frontier")
	if members.size() > CyberRigidBodyCoupling.MAX_BODIES or owner._roster_revision >= owner.MAX_ID:
		return owner._refuse_command("roster_capacity")
	var bodies: Array[RigidBody2D] = []
	var rids: Array[RID] = []
	var ids := PackedInt64Array()
	var sizes := PackedVector2Array()
	var slots: Dictionary = {}
	var rid_slots: Dictionary = {}
	var revisions: Dictionary = {}
	var configurations: Dictionary = {}
	var shape_count: int = 0
	if _reads_roster < 0:
		_reads_roster = 1 if ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_has_method(&"CyberNativeCellWorld",&"roster_read") else 0
	var read: Dictionary = {}
	if _reads_roster == 1:
		# The same checks as below, made of every member in one call.
		read = ClassDB.class_call_static(&"CyberNativeCellWorld",&"roster_read",members,owner._space,{"slots":owner._logical_slots,"rids":owner._body_rids,
			"sizes":owner._body_sizes,"revisions":owner._geometry_revisions,"configurations":owner._member_configurations,"maximum_id":owner.MAX_ID,
			"rounds":owner.roster_rounds,"round":owner.next_roster_round()},owner.roster_shape_capacity)
		if read.has("refused") and read.refused != "not_read":
			if read.fault: owner._cohort_fault = "geometry_revision_pending"
			return owner._refuse_command(read.refused)
	if read.has("bodies"):
		bodies.assign(read.bodies)
		rids.assign(read.rids)
		ids = read.ids
		sizes = read.sizes
		slots = read.slots
		rid_slots = read.rid_slots
		revisions = read.revisions
		configurations = read.configurations
	else: for member: Dictionary in members:
		if not owner._exact_keys(member, ["logical_id", "node", "size", "geometry_revision"]):
			return owner._refuse_command("member_schema")
		if (typeof(member.logical_id) != TYPE_INT or member.logical_id <= 0 or member.logical_id > owner.MAX_ID
				or slots.has(member.logical_id) or typeof(member.geometry_revision) != TYPE_INT
				or member.geometry_revision < 0 or member.geometry_revision > owner.MAX_ID
				or not member.node is RigidBody2D or not is_instance_valid(member.node)
				or typeof(member.size) != TYPE_VECTOR2 or not member.size.is_finite()
				or member.size.x <= 0.0 or member.size.y <= 0.0):
			return owner._refuse_command("member_identity")
		var body: RigidBody2D = member.node
		var rid: RID = body.get_rid()
		if (not body.is_inside_tree() or not rid.is_valid() or rid_slots.has(rid)
				or PhysicsServer2D.body_get_space(rid) != owner._space):
			return owner._refuse_command("member_space")
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var mass: float = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
		var count: int = PhysicsServer2D.body_get_shape_count(rid)
		shape_count += count
		if (not pose.is_finite() or not velocity.is_finite() or not is_finite(omega)
				or not is_finite(mass) or mass <= 0.0 or count == 0 or shape_count > owner.roster_shape_capacity):
			return owner._refuse_command("member_properties")
		var actual: Array = configuration(rid, body)
		if owner._logical_slots.has(member.logical_id):
			var old_slot: int = int(owner._logical_slots[member.logical_id])
			var changed: bool = (rid != owner._body_rids[old_slot] or member.size != owner._body_sizes[old_slot]
				or actual != owner._member_configurations.get(member.logical_id, []))
			var previous: int = int(owner._geometry_revisions[member.logical_id])
			if member.geometry_revision < previous or (changed and member.geometry_revision <= previous):
				if changed:
					owner._cohort_fault = "geometry_revision_pending"
				return owner._refuse_command("stale_geometry_revision")
		var slot: int = bodies.size()
		slots[member.logical_id] = slot
		rid_slots[rid] = slot
		bodies.append(body)
		rids.append(rid)
		ids.append(member.logical_id)
		sizes.append(member.size)
		revisions[member.logical_id] = member.geometry_revision
		configurations[member.logical_id] = actual
	if (ids == owner._logical_ids and rids == owner._body_rids and sizes == owner._body_sizes
			and revisions == owner._geometry_revisions and configurations == owner._member_configurations):
		owner._cohort_fault = ""
		return {"accepted": true, "reason": "roster_unchanged", "generation": owner._generation,
			"roster_revision": owner._roster_revision, "retired_ids": PackedInt64Array()}
	# Nothing above changes membership, solver time, command authority or a
	# previous publication. This is the explicit physical retirement frontier.
	var retired_ids := PackedInt64Array()
	for old_slot: int in range(owner._body_rids.size()):
		var rid: RID = owner._body_rids[old_slot]
		if not rid_slots.has(rid):
			if is_instance_valid(owner._bodies[old_slot]):
				PhysicsServer2D.body_set_space(rid, RID())
				if PhysicsServer2D.body_get_space(rid).is_valid():
					owner._cohort_fault = "member_detachment_unconfirmed"
					return {"accepted": false, "reason": owner._cohort_fault,
						"partial": not retired_ids.is_empty(), "generation": owner._generation,
						"roster_revision": owner._roster_revision, "retired_ids": retired_ids}
			retired_ids.append(owner._logical_ids[old_slot])
	owner._bodies = bodies
	owner._body_rids = rids
	owner._body_sizes = sizes
	owner._logical_ids = ids
	owner._logical_slots = slots
	owner._body_index_by_rid = rid_slots
	owner._geometry_revisions = revisions
	owner._member_configurations = configurations
	owner._body_masses.resize(bodies.size())
	owner._transforms.resize(bodies.size())
	owner._linear_velocities.resize(bodies.size())
	owner._angular_velocities.resize(bodies.size())
	owner._sleeping.resize(bodies.size())
	owner._applied_sample_serials.resize(bodies.size())
	owner._applied_sample_serials.fill(-1)
	owner._last_result_snapshot_serial = -1
	if not owner.diagnostic_applications.is_empty():
		owner.diagnostic_applications.resize(bodies.size() * 6)
		owner.diagnostic_applications.fill(0.0)
	owner._roster_revision += 1
	owner._cohort_fault = ""
	owner.refresh_all_states()
	owner._publish()
	return {"accepted": true, "reason": "roster_committed", "generation": owner._generation,
		"roster_revision": owner._roster_revision, "body_ids": ids.duplicate(),
		"retired_ids": retired_ids, "physics_step": owner._manual_step_count}
