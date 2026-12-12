extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")

class DynamicOwner extends "res://scripts/rapier_owned_session.gd":
	func initialize_owned(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array,
			ids: PackedInt64Array) -> Error:
		if not _dynamic_roster:
			return initialize_cohort(space, bodies, sizes, ids)
		return super.initialize_owned(space, bodies, sizes, ids)

class DynamicAssembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	func _new_owner() -> RefCounted:
		return DynamicOwner.new()

const RATINGS: Dictionary = {"spring_stiffness": 40.0, "spring_damping": 4.0,
	"traction_stiffness": 8.0, "traction": 0.6, "load_limit": 20.0}
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_CONTACT_ROSTER_FRONTIER: " + label)
	return value

func _bind(candidate: RefCounted) -> RefCounted:
	var adapter: RefCounted = Adapter.new()
	var identity: Callable = func() -> Dictionary:
		return {"world_generation": candidate.generation(),
			"roster_revision": int(candidate._owner.roster_status().roster_revision)}
	var bound: Dictionary = adapter.bind(candidate, candidate.capture, identity)
	_check(bound.get("ok", false), "bind actual dynamic owner and live capture: " + str(bound)
		+ (" capture=" + str(candidate.capture()) if not bound.get("ok", false) else ""))
	return adapter

func _member(candidate: RefCounted, id: int, revision: int, size: Vector2) -> Dictionary:
	return {"logical_id": id, "node": candidate._bodies[id],
		"geometry_revision": revision, "size": size}

func _contact(candidate: RefCounted, sample: Dictionary, x: float) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(candidate._view.world_2d.space)
	var from := Vector2(x, 103)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2.DOWN * 30.0, 2)
	var hit: Dictionary = space.intersect_ray(query)
	if not _check(not hit.is_empty() and hit.get("rid") == candidate._bodies[202].get_rid(),
			"actual support ray resolves current mechanical body"):
		return {}
	return {"generation": sample.snapshot.generation, "step": sample.snapshot.step,
		"point": hit.position, "normal": hit.normal, "compression": 16.0 - from.distance_to(hit.position),
		"support": 1.0, "friction": 0.8, "support_id": 202,
		"support_velocity": Vector2.ZERO, "bearing_suppressed": false}

func _stamp(contact: Dictionary, sample: Dictionary) -> Dictionary:
	var copy: Dictionary = contact.duplicate(true)
	copy["roster_revision"] = int(sample.status.roster_revision)
	return copy

func _retire(candidate: RefCounted, adapter: RefCounted) -> void:
	adapter.retire()
	var result: Dictionary = candidate.retire()
	for _frame: int in range(4):
		if result.get("complete", false):
			break
		await process_frame
		result = candidate.retire()
	_check(result.get("complete", false), "dynamic cohort resources retire naturally")

func _case(replace_support: bool) -> void:
	var candidate: RefCounted = DynamicAssembly.new()
	var chassis: Dictionary = Fixture.body(101, Vector2(100, 100), 200.0, false, Vector2.ZERO)
	chassis.shapes[0].data = Vector2(48, 8)
	chassis.layer = 1
	var support: Dictionary = Fixture.body(202, Vector2(100, 120), 400.0, false, Vector2.ZERO)
	support.mass = 4.0
	support.shapes[0].data = Vector2(64, 8)
	support.layer = 2
	if not _check(candidate.stage(self, Fixture.description([chassis, support])).get("ok", false)
			and candidate.activate().get("ok", false), "actual dynamic cohort admitted"):
		candidate.retire()
		return
	var adapter: RefCounted = _bind(candidate)
	var sample: Dictionary = adapter.sample()
	if not _check(sample.get("ok", false), "initial actual completed sample"):
		await _retire(candidate, adapter)
		return
	var old_contact: Dictionary = _contact(candidate, sample, 118.0)
	if old_contact.is_empty():
		await _retire(candidate, adapter)
		return
	var old_stamped: Dictionary = _stamp(old_contact, sample)
	var initial_revision: int = int(sample.status.roster_revision)
	var initial_step: int = int(sample.snapshot.step)
	var old_support: RigidBody2D = candidate._bodies[202]
	var old_rid: RID = old_support.get_rid()
	var owner: RefCounted = candidate._owner
	var members: Array[Dictionary] = [_member(candidate, 101, 0, Vector2(48, 8))]
	if replace_support:
		# Reuse the same logical ID at the same solver step, after actual physical
		# detachment. The successor's narrow geometry no longer owns the old hit.
		_check(owner.reconcile_members(owner.generation(), initial_revision, members).get("accepted", false),
			"support removed from sole owner without consuming time")
		_check(not PhysicsServer2D.body_get_space(old_rid).is_valid(), "removed support actually detached")
		candidate._view.remove_child(old_support)
		old_support.queue_free()
		support.shapes[0].data = Vector2(2, 8)
		_check(candidate._construct_body(support), "new live support node uses reused logical ID")
		var successor_rid: RID = candidate._bodies[202].get_rid()
		PhysicsServer2D.body_set_state(successor_rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(successor_rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		PhysicsServer2D.body_set_state(successor_rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	else:
		var collision: CollisionShape2D = old_support.get_child(0)
		(collision.shape as RectangleShape2D).size = Vector2(2, 8)
		support.shapes[0].data = Vector2(2, 8)
	candidate._spec.bodies[1] = support.duplicate(true)
	members.append(_member(candidate, 202, 1, Vector2(2, 8)))
	_check(owner.reconcile_members(owner.generation(), owner.roster_status().roster_revision, members).get("accepted", false),
		"fresh geometry roster acknowledged")
	_check(owner.manual_step_count() == initial_step and owner.roster_status().roster_revision > initial_revision,
		"roster changed without a mechanical step")
	_check(not adapter.sample().get("ok", false), "old bound consumer cannot cross roster replacement")
	adapter.retire()
	adapter = _bind(candidate)
	var fresh: Dictionary = adapter.sample()
	if not _check(fresh.get("ok", false), "new consumer binds actual successor roster"):
		await _retire(candidate, adapter)
		return
	var before: PackedFloat64Array = owner.observe().states
	var legacy: Dictionary = Forces.virtual_contacts(fresh, 101, [old_contact], RATINGS, 4.0)
	_check(not legacy.get("ok", false), "dynamic support refuses unstamped predecessor contact")
	var stale: Dictionary = Forces.virtual_contacts(fresh, 101, [old_stamped], RATINGS, 4.0)
	_check(not stale.get("ok", false) and stale.get("reason") == "stale_contact_roster",
		"same-step geometry or reused-ID contact refuses original roster revision")
	# Retain actual adverse physical behavior on the unchanged predecessor:
	# a fresh command envelope must not legitimize an old support observation.
	if legacy.get("ok", false):
		_check(adapter.deliver(fresh.ticket, legacy.intents).get("ok", false), "adverse original commands queued")
		_check(candidate.advance().get("accepted", false), "adverse original commands physically executed")
	var after: PackedFloat64Array = owner.observe().states
	_check(after == before, "refused stale support leaves actual bodies and solver time unchanged")
	rows.append({"operation": "retire_reuse" if replace_support else "geometry_change",
		"original_step": initial_step, "original_roster_revision": initial_revision,
		"successor_roster_revision": int(owner.roster_status().roster_revision),
		"unstamped_accepted": legacy.get("ok", false), "stamped_refusal": stale.get("reason", ""),
		"before": before, "after": after})
	# A fresh contact from the admitted shape must still drive equal/opposite
	# point impulses. This is a functional consumer, not only a refusal check.
	fresh = adapter.sample()
	var contact: Dictionary = _contact(candidate, fresh, 100.0)
	if not contact.is_empty():
		var current: Dictionary = Forces.virtual_contacts(fresh, 101, [_stamp(contact, fresh)], RATINGS, 4.0)
		if _check(current.get("ok", false), "new dynamic support contact is usable"):
			var prior: PackedFloat64Array = owner.observe().states
			_check(adapter.deliver(fresh.ticket, current.intents).get("ok", false)
				and candidate.advance().get("accepted", false), "fresh reciprocal support command physically advances")
			var completed: PackedFloat64Array = owner.observe().states
			var impulse: Vector2 = current.contacts[0].impulse
			var dv_a := Vector2(completed[3] - prior[3], completed[4] - prior[4])
			var dv_b := Vector2(completed[13] - prior[13], completed[14] - prior[14])
			_check(dv_a.distance_to(impulse / 2.0) < 0.00003 and dv_b.distance_to(-impulse / 4.0) < 0.00003,
				"actual fresh chassis and support impulses match independent mass oracle")
			_check((dv_a * 2.0 + dv_b * 4.0).length() < 0.00003, "actual fresh reciprocal linear momentum closes")
	await _retire(candidate, adapter)

func _run() -> void:
	await _case(false)
	await _case(true)
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all actual space leases retired")
	print("MECHANICAL_CONTACT_ROSTER_FRONTIER ", JSON.stringify({"ok": failures.is_empty(),
		"checks": checks, "failures": failures, "rows": rows,
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scope": "same-step dynamic geometry and retired support ID reuse; selected real Rapier owner, no native terrain or full vehicle application admission"}))
	quit(0 if failures.is_empty() else 1)
