class_name CyberObjectShardPhysicsBridge
extends RefCounted

# A separate, revisioned material-body adapter. This does not relax the immutable
# Workbench roster contract. Only this main-thread owner creates or frees RIDs.
const RAPIER: StringName = &"RapierPhysicsServer2D"
const MAX_BODIES: int = 3
const MAX_SHAPES_PER_BODY: int = 512
const MAX_TERRAIN_CHUNKS: int = 64
const FIXED_DELTA: float = 1.0 / 60.0
const MAX_DIAGNOSTIC_EVENTS: int = 128
const MAX_MOTION_SUBSTEPS: int = 16
const BASE_MOTION_SUBSTEPS: int = 4
const MAX_SEGMENT_TRANSLATION: float = 4.0
const MAX_SEGMENT_ROTATION: float = 0.20
const MAX_SEGMENT_CORNER_MOTION: float = 8.0
const SMALL_BODY_ROTATION_ARC: float = MAX_SEGMENT_CORNER_MOTION - MAX_SEGMENT_TRANSLATION
const MAX_OBSERVED_ROTATION: float = PI / 2.0
const MAX_CONSTRAINT_COLLIDERS: int = 4096+1+256+16+256
const MAX_CONSTRAINT_SHAPES: int = 65536
const MAX_CONSTRAINT_PAIRS: int = 65536
const MotionRecovery = preload("res://scripts/object_shard_motion_recovery.gd")
const ConstraintGeometry = preload("res://scripts/object_shard_constraint_geometry.gd")


# Mirror native contact::motion_envelope. Extra angular displacement on a small
# offcut costs at most four cells of conservative corner arc. The original
# translation/corner/sampling budgets and the large-body .20 ceiling remain.
static func segment_rotation_limit(rotation_radius: float) -> float:
	if not is_finite(rotation_radius) or rotation_radius <= 0.0: return 0.0
	return minf(MAX_OBSERVED_ROTATION,maxf(MAX_SEGMENT_ROTATION,SMALL_BODY_ROTATION_ARC/rotation_radius))

var session: int = 0
var body_capacity: int = MAX_BODIES
var terrain_capacity: int = MAX_TERRAIN_CHUNKS
# M4 may borrow the existing Main Rapier space; it must never create, step,
# destroy or pretend to own that space. M3 standalone retains its private mode.
var _adopted_main_space: bool = false
var _last_main_step_serial: int = 0
var space: RID
var bodies: Dictionary = {}
var terrain: Dictionary = {}
var pose_serial: int = 0
var steps: int = 0
var motion_refused: bool = false
var last_error: String = ""
var diagnostic_events: Array[Dictionary] = []
var last_motion: Dictionary = {}
var material_constraints: int = 0
var last_material_constraint: Dictionary = {}
var _constrained_main_ids: Array[int] = []
# Main-thread handshake state. An actual solver segment cannot be cancelled or
# rolled back after it advances; its exact native application must be acknowledged.
var motion_phase: String = "Idle"
var motion_operation_sequence: int = 0
var motion_segment_sequence: int = 0
var _motion_expected_tick: int = -1
var _motion_last_completed_tick: int = -1
# Native sessions are monotonic. This retirement watermark deliberately survives
# shutdown, so reinitializing the same owner cannot reset its physics clock.
var _last_physics_session: int = 0
# Native Registry issues strictly increasing IDs within one session. A scalar
# watermark fences retired reservations without accumulating an unbounded map.
var _last_reserved_body_id: int = 0
var _motion_pending_poses: Array = []
var _motion_pending_delta: float = 0.0
var _motion_roster: Dictionary = {}
var timings: Dictionary = {"geometry_install_usec": 0, "terrain_install_usec": 0,
	"rapier_step_usec": 0, "rapier_flush_usec": 0, "pose_copy_usec": 0,
	"geometry_install_max_usec": 0, "terrain_install_max_usec": 0}


func begin_frame() -> void:
	if not _main_owner():
		return
	# Event costs belong to the frame that performed them. Several installations
	# may occur during one handoff; accumulate those, never repeat the last event.
	for key: String in ["geometry_install_usec", "terrain_install_usec", "rapier_step_usec", "rapier_flush_usec", "pose_copy_usec"]:
		timings[key] = 0


func initialize(incarnation: int, existing_main_space: RID = RID(), maximum_bodies: int = MAX_BODIES, maximum_terrain_chunks: int = MAX_TERRAIN_CHUNKS) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if incarnation <= 0 or maximum_bodies < 1 or maximum_bodies > 16 or maximum_terrain_chunks < 1 or maximum_terrain_chunks > 256 \
		or (not existing_main_space.is_valid() and (maximum_bodies != MAX_BODIES or maximum_terrain_chunks != MAX_TERRAIN_CHUNKS)):
		return _motion_refusal("InvalidSessionOrCapacity")
	if incarnation <= _last_physics_session:
		return _motion_refusal("RetiredSession")
	shutdown()
	_last_physics_session = incarnation
	_motion_last_completed_tick = -1
	if not ClassDB.class_exists(RAPIER) or str(ProjectSettings.get_setting(
		"physics/2d/physics_engine", "")) != "Rapier2D":
		return _refuse("RapierUnavailable")
	if incarnation <= 0:
		return _refuse("InvalidSession")
	session = incarnation
	body_capacity = maximum_bodies
	terrain_capacity = maximum_terrain_chunks
	_adopted_main_space = existing_main_space.is_valid()
	_last_main_step_serial = 0
	space = existing_main_space if _adopted_main_space else PhysicsServer2D.space_create()
	if not space.is_valid():
		return _refuse("SpaceReservationFailed")
	if not _adopted_main_space:
		PhysicsServer2D.space_set_active(space, false)
	return {"ok": true, "session": session}


func install_terrain(chunks: Array) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	var started: int = Time.get_ticks_usec()
	if not space.is_valid() or chunks.size() > terrain_capacity:
		return _refuse("TerrainCapacity")
	# Validate the complete publication before replacing any installed chunk.
	for chunk: Dictionary in chunks:
		if int(chunk.get("session", session)) != session or not _valid_rectangles(chunk.get("rectangles", []), 4096):
			return _refuse("InvalidTerrainPublication")
		var previous: Dictionary = terrain.get(int(chunk.id), {})
		if not previous.is_empty() and (int(chunk.revision) < int(previous.revision) or (
			int(chunk.revision) == int(previous.revision) and str(chunk.digest) != str(previous.digest))):
			return _refuse("StaleTerrainPublication")
	var receipts: Array = []
	for chunk: Dictionary in chunks:
		var id: int = int(chunk.id)
		var previous: Dictionary = terrain.get(id, {})
		if previous.is_empty() or int(previous.revision) != int(chunk.revision):
			var reserved: Dictionary = _new_compound(chunk.rectangles, Transform2D.IDENTITY, false)
			if not reserved.get("ok", false):
				return _refuse("TerrainInstallationFailed")
			reserved["revision"] = int(chunk.revision)
			reserved["digest"] = str(chunk.digest)
			reserved["constraint_rectangles"] = PackedInt32Array(chunk.rectangles).duplicate()
			reserved["installed_after_step"] = steps
			terrain[id] = reserved
			if not previous.is_empty():
				_destroy_compound(previous)
		var installed: Dictionary = terrain[id]
		# Read actual backend shape count. Merely queuing the snapshot is never an ACK.
		if PhysicsServer2D.body_get_shape_count(installed.rid) != installed.shapes.size():
			return _refuse("TerrainReadbackFailed")
		if not _readback_shapes(installed.rid, chunk.rectangles):
			return _refuse("TerrainContentReadbackFailed")
		receipts.append({"id": id, "revision": installed.revision, "digest": installed.digest})
	_record("terrain_install", Time.get_ticks_usec() - started)
	return {"ok": true, "session": session, "chunks": receipts, "installed": true}


func reserve_body(shard: Dictionary) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	if not space.is_valid() or int(shard.get("session", 0)) != session:
		return _refuse("RetiredSession")
	if not _valid_body_identity(shard):
		return _refuse("InvalidBodyIdentity")
	var id: int = int(shard.id)
	if bodies.has(id):
		var existing: Dictionary = bodies[id]
		if not _matching(shard).is_empty() and _same_installed_geometry(shard, existing):
			return _body_receipt(shard, existing)
		return _refuse("BodyIdentityConflict")
	if id <= _last_reserved_body_id:
		return _refuse("RetiredBodyIdentity")
	if bodies.size() >= body_capacity or not _valid_rectangles(shard.rectangles, MAX_SHAPES_PER_BODY):
		return _refuse("ShapeCapacity")
	var domain: Dictionary = _motion_domain(shard)
	if domain.is_empty(): return _refuse("InvalidMotionDomain")
	var pose := Transform2D(float(shard.get("rotation", 0.0)), Vector2(
		float(shard.get("position_x", shard.origin_x)), float(shard.get("position_y", shard.origin_y))))
	var reserved: Dictionary = _new_compound(shard.rectangles, pose, true)
	if not reserved.get("ok", false):
		return reserved
	reserved["generation"] = int(shard.generation)
	reserved["body_generation"] = int(shard.get("body_generation", shard.generation))
	reserved["geometry_revision"] = int(shard.geometry_revision)
	reserved["geometry_digest"] = str(shard.geometry_digest)
	reserved["transaction"] = int(shard.transaction)
	reserved["active"] = false
	reserved["rotation"] = float(shard.get("rotation", 0.0))
	reserved["wrapped_rotation"] = pose.get_rotation()
	reserved["sampled_pose"] = pose
	reserved["com"] = Vector2(float(shard.com_x), float(shard.com_y))
	reserved["rectangles"] = PackedInt32Array(shard.rectangles)
	reserved["bounds_diagonal"] = _bounds_diagonal(shard)
	reserved["motion_reference"] = domain.reference
	reserved["motion_radius"] = domain.radius
	reserved["rotation_radius"] = domain.rotation_radius
	reserved["motion_material_revision"] = int(shard.get("material_revision",0))
	reserved["last_geometry_step"] = steps
	reserved["last_geometry_usec"] = 0
	reserved["last_sleeping"] = false
	if not _set_mass(reserved, shard):
		_destroy_compound(reserved)
		return _refuse("InvalidMass")
	if not _readback_shapes(reserved.rid, shard.rectangles):
		_destroy_compound(reserved)
		return _refuse("ShapeReadbackFailed")
	bodies[id] = reserved
	_last_reserved_body_id = id
	return _body_receipt(shard, reserved)


func activate(shard: Dictionary) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	var body: Dictionary = _matching(shard)
	if body.is_empty():
		return _refuse("StaleBody")
	# Native publications must confirm the completed debit, installed terrain
	# and occupancy barrier. Physics-only fixtures have no native lifecycle.
	if shard.has("lifecycle") and (str(shard.lifecycle) not in ["ReadyToActivate", "Active"] \
		or not bool(shard.get("owns_inventory", false))):
		return _refuse("NativeActivationBarrierPending")
	if not _same_installed_geometry(shard, body):
		return _refuse("StaleGeometry")
	var inherited_velocity := Vector2(float(shard.get("vx",0.0)),float(shard.get("vy",0.0)))
	var inherited_angular: float = float(shard.get("angular_velocity",0.0))
	if not inherited_velocity.is_finite() or not is_finite(inherited_angular):
		return _refuse("InvalidInitialVelocity")
	if bool(body.active):
		# A delayed duplicate activation is an observation of the installed body,
		# not another physics action. In particular it must not wake a sleeper,
		# refresh its contact graph or disturb its settled pose/velocity.
		var duplicate: Dictionary = _body_receipt(shard, body)
		duplicate["activated"] = PhysicsServer2D.body_get_mode(body.rid) == PhysicsServer2D.BODY_MODE_RIGID \
			and PhysicsServer2D.body_get_collision_layer(body.rid) == 1 \
			and PhysicsServer2D.body_get_collision_mask(body.rid) == 1
		duplicate["ok"] = duplicate.activated
		duplicate["duplicate"] = true
		return duplicate
	PhysicsServer2D.body_set_mode(body.rid, PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_collision_layer(body.rid, 1)
	PhysicsServer2D.body_set_collision_mask(body.rid, 1)
	PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,inherited_velocity)
	PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,inherited_angular)
	PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	PhysicsServer2D.body_set_max_contacts_reported(body.rid, 32)
	var result: Dictionary = _body_receipt(shard, body)
	result["activated"] = PhysicsServer2D.body_get_mode(body.rid) == PhysicsServer2D.BODY_MODE_RIGID \
		and PhysicsServer2D.body_get_space(body.rid) == space \
		and PhysicsServer2D.body_get_collision_layer(body.rid) == 1 \
		and PhysicsServer2D.body_get_collision_mask(body.rid) == 1 \
		and _readback_shapes(body.rid, shard.rectangles) \
		and _readback_mass(body.rid, float(shard.mass), Vector2(float(shard.com_x), float(shard.com_y)), float(shard.inertia)) \
		and Vector2(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).is_equal_approx(inherited_velocity) \
		and is_equal_approx(float(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),inherited_angular)
	result["ok"] = result.activated
	if not result.activated:
		# Backend state may already be changed. Retain the RID for diagnosis and
		# whole-owner shutdown, but never mint an idempotent success or step it.
		# Ordinary Main also holds its native activation barrier on this receipt.
		var held: Dictionary = _motion_hold("ActivationReadbackFailed", {
			"id": int(shard.id), "body_generation": int(shard.body_generation),
			"geometry_revision": int(shard.geometry_revision), "rid": body.rid.get_id(),
			"receipt": result})
		held["quarantine"] = true
		return held
	body["active"] = true
	_event("BodyActivated", int(shard.id), {"geometry_revision": body.geometry_revision})
	return result


func install_geometry(shard: Dictionary) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	var started: int = Time.get_ticks_usec()
	var body: Dictionary = _matching(shard)
	if body.is_empty():
		return _refuse("StaleBody")
	var revision: int = int(shard.geometry_revision)
	if revision < int(body.geometry_revision):
		return _refuse("StaleGeometry")
	if revision == int(body.geometry_revision):
		if not _same_installed_geometry(shard, body):
			return _refuse("GeometryDigestConflict")
		var refreshed: Dictionary = refresh_motion_domain(shard)
		if not refreshed.get("ok",false): return refreshed
		return _body_receipt(shard, body)
	if not _valid_rectangles(shard.rectangles, MAX_SHAPES_PER_BODY):
		return _refuse("ShapeCapacity")
	if shard.rectangles.is_empty():
		# Inventory remains native-owned in Draining. A zero-mass rigid body is
		# neither constructed nor used as a material-lifetime handle.
		_destroy_compound(body)
		bodies.erase(int(shard.id))
		return {"ok": true, "retired_body": true, "session": session,
			"id": int(shard.id), "generation": int(shard.generation), "geometry_revision": revision}
	var domain: Dictionary = _motion_domain(shard)
	if domain.is_empty(): return _refuse("InvalidMotionDomain")
	# Cargo can change mass without changing rigid occupancy. Keep existing shape
	# handles/contact manifolds when the exact rectangle publication is unchanged.
	var shapes_changed: bool = PackedInt32Array(shard.rectangles) != body.rectangles
	var mass_changed: bool = not _readback_mass(body.rid, float(shard.mass),
		Vector2(float(shard.com_x), float(shard.com_y)), float(shard.inertia))
	var fresh: Array[RID] = []
	if shapes_changed:
		fresh = _reserve_shapes(shard.rectangles)
		if fresh.size() != shard.rectangles.size() / 4:
			return _refuse("ShapeReservationFailed")
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = float(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var sleeping: bool = bool(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING))
	var old_com: Vector2 = body.com
	var old_shapes: Array = body.shapes
	if shapes_changed:
		PhysicsServer2D.body_clear_shapes(body.rid)
		_add_shapes(body.rid, fresh, shard.rectangles)
		body["shapes"] = fresh
	if ((shapes_changed or mass_changed) and not _set_mass(body, shard)) or not _readback_shapes(body.rid, shard.rectangles):
		# Invalid native mass is an integration fault after backend mutation;
		# keep the material owner paused, never label this a harmless refusal.
		if shapes_changed:
			for shape: RID in old_shapes:
				PhysicsServer2D.free_rid(shape)
		return {"ok": false, "quarantine": true, "outcome": "MassInstallationFailed"}
	var new_com := Vector2(float(shard.com_x), float(shard.com_y))
	var shift: Vector2 = pose.basis_xform(new_com - old_com)
	if shapes_changed or mass_changed:
		PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
		PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
			velocity + Vector2(-shift.y, shift.x) * angular)
		PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, angular)
		# Sleep belongs to the old contact graph. Reapplying it after replacing
		# colliders suppresses contact refresh in the selected Rapier runtime:
		# settled bodies free-fall into their support before violent correction.
		# Wake for the changed physics; Rapier decides when the new graph sleeps.
		PhysicsServer2D.body_set_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	if shapes_changed:
		for shape: RID in old_shapes:
			PhysicsServer2D.free_rid(shape)
	body["geometry_revision"] = revision
	body["geometry_digest"] = str(shard.geometry_digest)
	body["com"] = new_com
	body["rectangles"] = PackedInt32Array(shard.rectangles)
	body["bounds_diagonal"] = _bounds_diagonal(shard)
	body["motion_reference"] = domain.reference
	body["motion_radius"] = domain.radius
	body["rotation_radius"] = domain.rotation_radius
	body["motion_material_revision"] = int(shard.get("material_revision",0))
	body["last_geometry_step"] = steps
	body["last_geometry_usec"] = Time.get_ticks_usec() - started
	_event("GeometryInstalled", int(shard.id), {"geometry_revision": revision,
		"shape_replacement": shapes_changed, "mass_changed": mass_changed,
		"was_sleeping": sleeping, "wake_for_changed_physics": shapes_changed or mass_changed,
		"install_usec": body.last_geometry_usec})
	_record("geometry_install", int(body.last_geometry_usec))
	return _body_receipt(shard, body)


func refresh_motion_domain(shard: Dictionary) -> Dictionary:
	# Products can move within retained native storage without changing rigid
	# geometry. Refresh the published occupied-carrier domain at the exact
	# between-interval owner barrier; never alter a RID or pending physical step.
	if not _main_owner() or _motion_in_progress() or motion_refused:
		return {"ok":false,"outcome":"MotionBarrierPending"}
	var body: Dictionary = _matching(shard)
	if body.is_empty() or int(shard.geometry_revision)!=int(body.geometry_revision) \
		or str(shard.geometry_digest)!=str(body.geometry_digest) \
		or PackedInt32Array(shard.rectangles)!=body.rectangles:
		return {"ok":false,"outcome":"StaleMotionGeometry"}
	var revision: int = int(shard.get("material_revision",0))
	if revision<int(body.get("motion_material_revision",0)):
		return {"ok":false,"outcome":"StaleMotionMaterial"}
	var domain: Dictionary = _motion_domain(shard)
	if domain.is_empty() or not Vector2(domain.reference).is_equal_approx(body.com):
		return {"ok":false,"outcome":"InvalidMotionDomain"}
	if revision==int(body.get("motion_material_revision",0)) and \
		(float(domain.radius)!=float(body.motion_radius) or float(domain.rotation_radius)!=float(body.rotation_radius)):
		return {"ok":false,"outcome":"MotionDomainIdentityConflict"}
	body.motion_reference = domain.reference
	body.motion_radius = domain.radius
	body.rotation_radius = domain.rotation_radius
	body.motion_material_revision = revision
	return {"ok":true,"outcome":"ExactMaterialMotionDomain","material_revision":revision}

func freeze_for_reabsorption(shard: Dictionary, transaction: int) -> Dictionary:
	if not _main_owner() or _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	var body: Dictionary = _matching(shard)
	if body.is_empty() or transaction <= 0: return _refuse("StaleBody")
	if body.has("reabsorption_transaction"):
		return {"ok":int(body.reabsorption_transaction)==transaction \
			and PhysicsServer2D.body_get_mode(body.rid)==PhysicsServer2D.BODY_MODE_STATIC \
			and PhysicsServer2D.body_get_collision_layer(body.rid)==0 \
			and PhysicsServer2D.body_get_collision_mask(body.rid)==0,"transaction":transaction}
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var source := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
	if not actual.is_equal_approx(source) or not _same_installed_geometry(shard,body):
		return _refuse("ReabsorptionSourcePoseChanged")
	PhysicsServer2D.body_set_mode(body.rid,PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_collision_layer(body.rid,0)
	PhysicsServer2D.body_set_collision_mask(body.rid,0)
	body["active"] = false
	body["reabsorption_transaction"] = transaction
	var frozen: bool = PhysicsServer2D.body_get_mode(body.rid)==PhysicsServer2D.BODY_MODE_STATIC \
		and PhysicsServer2D.body_get_collision_layer(body.rid)==0 and PhysicsServer2D.body_get_collision_mask(body.rid)==0
	_event("ReabsorptionFrozen",int(shard.id),{"transaction":transaction,"frozen":frozen})
	return {"ok":frozen,"transaction":transaction,"id":int(shard.id),"frozen":frozen}


# Called ONLY by ordinary Main after its existing rapier_bridge.step()
# completed. A monotonic Main serial cannot replace the native applied-pose
# receipt, but rejects duplicate/stale sampling. This function does not step.
func capture_completed_main_step(main_step_serial: int, completed_delta: float = FIXED_DELTA) -> Dictionary:
	if not _main_owner() or not _adopted_main_space or not space.is_valid():
		return {"ok":false,"outcome":"MainRapierSpaceRequired"}
	if main_step_serial <= _last_main_step_serial or main_step_serial <= 0:
		return {"ok":false,"outcome":"StaleMainPhysicsStep"}
	if motion_refused or _motion_in_progress():
		return {"ok":false,"outcome":"PendingUnacknowledgedMotion"}
	if not is_finite(completed_delta) or completed_delta<=0.0 or completed_delta>FIXED_DELTA:
		return {"ok":false,"outcome":"InvalidMainStepDelta"}
	var observed: Dictionary = {}
	for id: int in bodies:
		var body: Dictionary = bodies[id]
		if not body.active: continue
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var previous: Transform2D = body.sampled_pose
		var angular: float = float(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var angle: float = wrapf(pose.get_rotation()-float(body.wrapped_rotation),-PI,PI)
		var distance: float = (pose*body.motion_reference).distance_to(previous*body.motion_reference)
		var corner_motion: float = distance+float(body.motion_radius)*absf(angle)
		var evidence := {"id":id,"delta":completed_delta,"translation":distance,"rotation":angle,"corner_motion":corner_motion,
			"storage_origin_translation":pose.origin.distance_to(previous.origin),"motion_reference":body.motion_reference}
		if not pose.is_finite() or not is_finite(angular) or absf(angular)*completed_delta>=PI:
			return _motion_hold("UnresolvedCompleteRotation",evidence)
		if distance>MAX_SEGMENT_TRANSLATION or absf(angle)>segment_rotation_limit(float(body.rotation_radius)) or corner_motion>MAX_SEGMENT_CORNER_MOTION:
			return _motion_hold("SegmentMotionEnvelopeExceeded",evidence)
		observed[id] = {"pose":pose,"rotation":float(body.rotation)+angle,
			"sleeping":bool(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING))}
	# Read and validate every body before advancing any published continuous
	# angle. This is the same physical motion contract as the standalone path.
	for id: int in observed:
		var body: Dictionary = bodies[id]
		var actual: Dictionary = observed[id]
		body["prior_main_observation"] = body.get("last_main_observation",{}).duplicate(true)
		body.rotation = actual.rotation
		body.wrapped_rotation = actual.pose.get_rotation()
		body.sampled_pose = actual.pose
		if actual.sleeping != body.last_sleeping:
			_event("Sleeping" if actual.sleeping else "Waking",id,{"geometry_revision":body.geometry_revision})
		body.last_sleeping = actual.sleeping
	var poses: Array = _sample_poses_unfenced()
	if motion_refused:
		return {"ok":false,"outcome":last_error}
	_last_main_step_serial = main_step_serial
	_constrained_main_ids.clear()
	steps += 1
	_remember_main_observations(poses,"completed_main_step")
	return {"ok":true,"outcome":"RealMainSpacePoseReadback",
		"main_step_serial":main_step_serial,"poses":poses,
		"body_count":poses.size(),"session":session}

func _remember_main_observations(poses: Array, source: String) -> void:
	for pose: Dictionary in poses:
		var body: Dictionary = bodies.get(int(pose.get("id",0)),{})
		if body.is_empty() or not body.active: continue
		body["last_main_observation"] = {"source":source,"step":steps,
			"main_step_serial":_last_main_step_serial,"pose":pose.duplicate(true),
			"transform":PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)}

func _previous_native_observation(body: Dictionary, shard: Dictionary) -> Dictionary:
	var observed: Dictionary = body.get("prior_main_observation",{})
	if observed.is_empty() or str(observed.get("source","")) not in ["completed_main_step","material_constraint_readback"] \
		or not observed.get("step") is int or int(observed.step)<=0 or int(observed.step)>=steps \
		or int(body.last_geometry_step)>=int(observed.step) or not observed.get("transform") is Transform2D:
		return {}
	var pose: Dictionary = observed.get("pose",{})
	for key: String in MotionRecovery.IDENTITY_KEYS+["pose_serial","geometry_digest"]:
		if pose.get(key)!=shard.get(key): return {}
	if pose.get("x")!=shard.get("position_x") or pose.get("y")!=shard.get("position_y") \
		or pose.get("rotation")!=shard.get("rotation"): return {}
	for key: String in ["vx","vy","angular_velocity","sleeping"]:
		if pose.get(key)!=shard.get(key): return {}
	var actual: Transform2D = observed.transform
	if not actual.is_finite() or actual.origin.x!=pose.get("x") or actual.origin.y!=pose.get("y"):
		return {}
	return observed

func constrain_completed_main_motion(refusal: Dictionary, native_frame: Dictionary,
		attempted_poses: Array, main_step_serial: int, collision_roster: Dictionary) -> Dictionary:
	# A material exclusion constraint is a real, dissipative correction inside
	# the already executed interval. It is not a second solver step or a replay
	# of actor/native effects. Native must prove its whole plan was precommit.
	if not _main_owner() or not _adopted_main_space or not space.is_valid() \
		or motion_refused or _motion_in_progress():
		return {"ok":false,"outcome":"MaterialConstraintOwnerBarrier"}
	if not MotionRecovery.reversible_displacement(refusal):
		return {"ok":false,"outcome":"MaterialConstraintNativeProofRequired"}
	if main_step_serial<=0 or main_step_serial!=_last_main_step_serial \
		or int(native_frame.get("session",0))!=session \
		or native_frame.get("tick")!=refusal.get("semantic_tick"):
		return {"ok":false,"outcome":"MaterialConstraintStaleInterval"}
	var proof: Dictionary = refusal.motion_diagnostic
	var before: Dictionary = proof.before
	var attempted: Dictionary = proof.attempted
	var id: int = int(before.id)
	if _constrained_main_ids.has(id) or _constrained_main_ids.size()>=MotionRecovery.MAX_CONSTRAINTS_PER_SEGMENT:
		return {"ok":false,"outcome":"MaterialConstraintAlreadyApplied"}
	var required: int = 0
	for candidate: Dictionary in bodies.values():
		if candidate.active: required += 1
	if attempted_poses.is_empty() or attempted_poses.size()!=required:
		return {"ok":false,"outcome":"MaterialConstraintIncompleteRoster"}
	var seen: Dictionary = {}
	var responsible: Dictionary = {}
	for value: Variant in attempted_poses:
		if not value is Dictionary: return {"ok":false,"outcome":"MaterialConstraintInvalidPose"}
		var pose: Dictionary = value
		var owner_id: int = int(pose.get("id",0))
		if seen.has(owner_id) or not _matches_live_completed_pose(pose):
			return {"ok":false,"outcome":"MaterialConstraintChangedPhysicalState"}
		seen[owner_id] = true
		if owner_id==id: responsible = pose
	if responsible.is_empty(): return {"ok":false,"outcome":"MaterialConstraintMissingOwner"}
	for key: String in MotionRecovery.IDENTITY_KEYS+["pose_serial"]+MotionRecovery.MOTION_KEYS:
		if responsible.get(key)!=attempted.get(key):
			return {"ok":false,"outcome":"MaterialConstraintAttemptMismatch"}
	var shard: Dictionary = {}
	for value: Variant in native_frame.get("shards",[]):
		if value is Dictionary and int(value.get("id",0))==id:
			if not shard.is_empty(): return {"ok":false,"outcome":"MaterialConstraintDuplicateNativeOwner"}
			shard = value
	var body: Dictionary = _matching(shard) if not shard.is_empty() else {}
	if body.is_empty() or not _same_installed_geometry(shard,body):
		return {"ok":false,"outcome":"MaterialConstraintStaleGeometry"}
	for key: String in MotionRecovery.IDENTITY_KEYS+["pose_serial"]:
		if shard.get(key)!=before.get(key): return {"ok":false,"outcome":"MaterialConstraintBeforeMismatch"}
	if shard.get("position_x")!=before.get("x") or shard.get("position_y")!=before.get("y") \
		or shard.get("rotation")!=before.get("rotation"):
		return {"ok":false,"outcome":"MaterialConstraintBeforeMismatch"}
	var target := Transform2D(float(before.rotation),Vector2(float(before.x),float(before.y)))
	var policy: String = "previous_native_pose"
	var group: Dictionary = {}
	var strict_target: bool = false
	var pair_budget: Dictionary = {"used":0}
	var guard: Dictionary = _material_constraint_sweep(body,target,float(before.rotation),collision_roster,{},[],pair_budget)
	if not guard.get("ok",false) and guard.get("outcome")=="MaterialConstraintCollision":
		var contact: Dictionary = _static_terrain_previous_contact(body,shard,guard)
		if contact.get("ok",false):
			target = contact.target
			guard = _material_constraint_sweep(body,target,float(before.rotation),collision_roster,contact,[],pair_budget)
			strict_target = bool(guard.get("ok",false))
		else: guard["previous_contact_refusal"] = contact.get("outcome")
	if not guard.get("ok",false) and guard.get("outcome")=="MaterialConstraintCollision":
		if _body_id_from_rid_number(int(guard.get("collider",0)))>0:
			group = _coupled_previous_native_plan(id,guard,native_frame,collision_roster,pair_budget)
			if not group.get("ok",false): return group
			guard = group.guard
			policy = "previous_native_pose_group"
		else:
			var escape: Dictionary = _static_terrain_upward_target(body,target,float(before.rotation),guard)
			if escape.get("ok",false):
				target = escape.target
				guard = _material_constraint_sweep(body,target,float(before.rotation),collision_roster,escape,[],pair_budget)
				if guard.get("ok",false): policy = escape.proof.policy
			else:
				guard["upward_target_refusal"] = escape.get("outcome","NoExistingTerrainContact")
	if not guard.get("ok",false): return guard
	var members: Dictionary = group.get("members",{})
	var owner_ids: Array = group.get("owner_ids",[])
	if members.is_empty():
		members[id] = {"body":body,"target":target,"shard":shard,"strict_target":strict_target,
			"observation":{"pose":before.duplicate(true)}}
	var selected: Array = members.keys()
	selected.sort()
	# No mutating call precedes the complete current-space collision guard.
	var targets: Array = []
	for owner: int in selected:
		var member: Dictionary = members[owner]
		var installed: Dictionary = member.body
		member["previous"] = PhysicsServer2D.body_get_state(installed.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		member["previous_rotation"] = float(installed.rotation)
		var target_evidence: Dictionary = member.observation.pose.duplicate(true)
		if member.observation.has("step"):
			target_evidence["prior_actual_step"] = member.observation.step
			target_evidence["prior_actual_source"] = member.observation.source
			target_evidence["body_geometry_installed_after_step"] = installed.last_geometry_step
		targets.append(target_evidence)
		PhysicsServer2D.body_set_state(installed.rid,PhysicsServer2D.BODY_STATE_TRANSFORM,member.target)
		PhysicsServer2D.body_set_state(installed.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2.ZERO)
		PhysicsServer2D.body_set_state(installed.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0)
		PhysicsServer2D.body_set_state(installed.rid,PhysicsServer2D.BODY_STATE_SLEEPING,false)
	var evidence: Dictionary = {"id":id,"main_step_serial":main_step_serial,
		"before":before.duplicate(true),"attempted":attempted.duplicate(true),"guard":guard,
		"action":"perfectly_inelastic_material_exclusion","physical_steps_advanced":0,
		"actor_effects_replayed":false,"geometry_revision":body.geometry_revision,"target_policy":policy,
		"owner_ids":owner_ids,"targets":targets,"charged_pair_queries":pair_budget.used,"pair_query_limit":MAX_CONSTRAINT_PAIRS}
	var observed: Dictionary = {}
	for owner: int in selected:
		var member: Dictionary = members[owner]
		var installed: Dictionary = member.body
		var actual: Transform2D = PhysicsServer2D.body_get_state(installed.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(installed.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = float(PhysicsServer2D.body_get_state(installed.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var observed_delta: float = wrapf(actual.get_rotation()-float(installed.wrapped_rotation),-PI,PI)
		var exact: bool = not owner_ids.is_empty() or bool(member.get("strict_target",false))
		if not actual.is_finite() or (actual!=member.target if exact else not actual.is_equal_approx(member.target)) \
			or velocity!=Vector2.ZERO or angular!=0.0 \
			or PhysicsServer2D.body_get_mode(installed.rid)!=PhysicsServer2D.BODY_MODE_RIGID \
			or bool(PhysicsServer2D.body_get_state(installed.rid,PhysicsServer2D.BODY_STATE_SLEEPING)) \
			or absf(observed_delta)>segment_rotation_limit(float(installed.rotation_radius)):
			evidence["readback_refused_owner"] = owner
			evidence["exact_basis_and_origin_required"] = exact
			return _motion_hold("MaterialConstraintReadbackFailed",evidence)
		observed[owner] = {"pose":actual,"rotation":float(member.previous_rotation)+observed_delta}
	# The continuous angle comes from the actual backend change, not a fabricated
	# old-pose packet. Every body's complete corrected packet is read from RIDs.
	for owner: int in selected:
		var installed: Dictionary = members[owner].body
		installed.rotation = observed[owner].rotation
		installed.wrapped_rotation = observed[owner].pose.get_rotation()
		installed.sampled_pose = observed[owner].pose
		installed.last_sleeping = false
		_constrained_main_ids.append(owner)
	var corrected: Array = _sample_poses_unfenced()
	if motion_refused or not MotionRecovery.constrained_poses(attempted_poses,corrected,proof,policy,owner_ids,native_frame):
		return _motion_hold("MaterialConstraintPoseReadbackFailed",evidence)
	for pose: Dictionary in corrected:
		if int(pose.id)==id: evidence["corrected"] = pose.duplicate(true)
	evidence["correction_origin_travel"] = observed[id].pose.origin.distance_to(members[id].previous.origin)
	_remember_main_observations(corrected,"material_constraint_readback")
	material_constraints += 1
	last_material_constraint = evidence.duplicate(true)
	_event("MaterialMotionConstrained",id,evidence)
	return {"ok":true,"outcome":"RealMaterialConstraintReadback","session":session,
		"main_step_serial":main_step_serial,"poses":corrected,"constraint":evidence}


func _matches_live_completed_pose(pose: Dictionary) -> bool:
	if int(pose.get("session",0))!=session or int(pose.get("pose_serial",0))!=pose_serial: return false
	var body: Dictionary = bodies.get(int(pose.get("id",0)),{})
	if body.is_empty() or not body.active: return false
	for key: String in ["generation","body_generation","geometry_revision","geometry_digest"]:
		if pose.get(key)!=body.get(key): return false
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return actual==body.sampled_pose and pose.get("x")==actual.origin.x and pose.get("y")==actual.origin.y \
		and pose.get("rotation")==body.rotation and pose.get("vx")==velocity.x and pose.get("vy")==velocity.y \
		and pose.get("angular_velocity")==PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY) \
		and pose.get("sleeping")==PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING)


func _material_constraint_sweep(body: Dictionary, target: Transform2D, target_angle: float,
		collision_roster: Dictionary, escape: Dictionary = {}, coordinated_rids: Array = [], pair_budget: Dictionary = {}) -> Dictionary:
	if collision_roster.get("ok")!=true or collision_roster.get("space")!=space \
		or not collision_roster.get("rids") is Array or not collision_roster.get("manual_steps") is int \
		or int(collision_roster.manual_steps)<0:
		return {"ok":false,"outcome":"MaterialConstraintColliderRosterRequired"}
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var reference: Vector2 = body.motion_reference
	var first: Vector2 = actual*reference
	var last: Vector2 = target*reference
	var rotation: float = target_angle-float(body.rotation)
	var distance: float = first.distance_to(last)
	var corner_motion: float = distance+float(body.motion_radius)*absf(rotation)
	if not actual.is_finite() or not target.is_finite() or not is_finite(corner_motion) \
		or distance>MAX_SEGMENT_TRANSLATION or absf(rotation)>segment_rotation_limit(float(body.rotation_radius)) \
		or corner_motion>MAX_SEGMENT_CORNER_MOTION:
		return {"ok":false,"outcome":"MaterialConstraintMotionEnvelope"}
	var pieces: int = maxi(1,int(ceil(corner_motion/.5)))
	if pieces>16: return {"ok":false,"outcome":"MaterialConstraintSweepCapacity"}
	var rids: Array = collision_roster.rids.duplicate()
	for owner: Dictionary in bodies.values(): rids.append(owner.rid)
	for chunk: Dictionary in terrain.values(): rids.append(chunk.rid)
	if rids.size()>MAX_CONSTRAINT_COLLIDERS:
		return {"ok":false,"outcome":"MaterialConstraintColliderCapacity"}
	var seen: Dictionary = {}
	var colliders: Array[Dictionary] = []
	var shape_count: int = 0
	var layer: int = PhysicsServer2D.body_get_collision_layer(body.rid)
	var mask: int = PhysicsServer2D.body_get_collision_mask(body.rid)
	var whole_sweep := Rect2(first,Vector2.ZERO).expand(last).grow(float(body.motion_radius))
	for value: Variant in rids:
		if not value is RID or not value.is_valid() or PhysicsServer2D.body_get_space(value)!=space:
			return {"ok":false,"outcome":"MaterialConstraintForeignCollider"}
		var rid: RID = value
		if rid==body.rid or seen.has(rid): continue
		seen[rid] = true
		# These members are checked together by the synchronized relative-path
		# certificate before any body mutation. They are never ignored merely
		# because they share a structural owner or an old contact.
		if coordinated_rids.has(rid): continue
		# Rapier's mutual filter accepts either direction. Testing all installed
		# shapes (including any disabled ones) is deliberately conservative.
		if (PhysicsServer2D.body_get_collision_layer(rid)&mask)==0 \
			and (PhysicsServer2D.body_get_collision_mask(rid)&layer)==0: continue
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		if not transform.is_finite(): return {"ok":false,"outcome":"MaterialConstraintInvalidCollider"}
		var count: int = PhysicsServer2D.body_get_shape_count(rid)
		shape_count += count
		if shape_count>MAX_CONSTRAINT_SHAPES:
			return {"ok":false,"outcome":"MaterialConstraintShapeCapacity","shapes":shape_count}
		for index: int in range(count):
			var shape: Shape2D = _constraint_shape_copy(PhysicsServer2D.body_get_shape(rid,index))
			if shape==null: return {"ok":false,"outcome":"MaterialConstraintUnsupportedCollider","collider":rid.get_id(),"shape":index}
			var pose: Transform2D = transform*PhysicsServer2D.body_get_shape_transform(rid,index)
			if not pose.is_finite(): return {"ok":false,"outcome":"MaterialConstraintInvalidCollider"}
			var bounds: Rect2 = pose*shape.get_rect()
			if whole_sweep.intersects(bounds,true):
				colliders.append({"rid":rid,"shape_index":index,"shape":shape,"pose":pose,"bounds":bounds})
	# Pinned Rapier queries use a step-built BVH; an object moved/inserted after
	# the completed step is invisible to body_test_motion. These Shape2D calls
	# instead invoke Rapier's pairwise narrowphase with actual RID geometry and
	# transforms. They neither touch the BVH nor advance the solver clock.
	var margin: float = float(body.motion_radius)*absf(rotation)/float(pieces)*.5
	var queries: int = 0
	for piece: int in range(pieces):
		var a: float = float(piece)/float(pieces)
		var b: float = float(piece+1)/float(pieces)
		var angle: float = float(body.rotation)+rotation*(a+b)*.5
		var basis := Transform2D(angle,Vector2.ZERO)
		var from := Transform2D(angle,first.lerp(last,a)-basis.basis_xform(reference))
		var motion: Vector2 = first.lerp(last,b)-first.lerp(last,a)
		for index: int in range(body.rectangles.size()/4):
			var offset: int = index*4
			var query := RectangleShape2D.new()
			query.size = Vector2(body.rectangles[offset+2],body.rectangles[offset+3])+Vector2.ONE*(2.0*margin)
			var center := Vector2(body.rectangles[offset],body.rectangles[offset+1]) \
				+Vector2(body.rectangles[offset+2],body.rectangles[offset+3])*.5
			var pose: Transform2D = from*Transform2D(0.0,center)
			var bounds: Rect2 = pose*query.get_rect()
			bounds = bounds.merge(Rect2(bounds.position+motion,bounds.size))
			for collider: Dictionary in colliders:
				# Strict AABB separation (including exact boundary equality) proves
				# no interior overlap anywhere on this conservative swept shape.
				# This admits an exact tangential floor contact without an epsilon.
				if not bounds.intersects(collider.bounds,false): continue
				queries += 1
				if queries>MAX_CONSTRAINT_PAIRS or not _charge_constraint_pair(pair_budget):
					return {"ok":false,"outcome":"MaterialConstraintPairCapacity","queries":queries,
						"charged_pair_queries":pair_budget.get("used",queries),"pair_query_limit":MAX_CONSTRAINT_PAIRS}
				# The midpoint-oriented rectangle, enlarged by R*half-angle in
				# both axes, contains every material point on the rotation arc.
				if query.collide_with_motion(pose,motion,collider.shape,collider.pose,Vector2.ZERO):
					# Proven outward motion cannot deepen existing native-floor
					# penetration or enter from an initially clear side. Every
					# other collider pair retains the strict collision guard.
					var key: String = str(collider.rid.get_id())+":"+str(collider.shape_index)
					if escape.get("floor_shapes",{}).has(key): continue
					return {"ok":false,"outcome":"MaterialConstraintCollision","queries":queries,"pieces":pieces,
						"collider":collider.rid.get_id(),"shape":collider.shape_index,"piece":piece+1,
						"rotation_margin":margin,"manual_steps":collision_roster.manual_steps}
	return {"ok":true,"outcome":"CurrentRapierDirectShapeSweepClear","queries":queries,"pieces":pieces,
		"colliders":seen.size(),"installed_shapes":shape_count,"candidate_shapes":colliders.size(),
		"translation":distance,"rotation":rotation,"corner_travel":corner_motion,"rotation_margin":margin,
		"manual_steps":collision_roster.manual_steps,"monotone_escape":escape.get("proof",{})}


func _charge_constraint_pair(budget: Dictionary) -> bool:
	if budget.is_empty(): return true
	if not budget.get("used") is int or int(budget.used)<0 or int(budget.used)>=MAX_CONSTRAINT_PAIRS: return false
	budget.used = int(budget.used)+1
	return true


func _current_constraint_terrain(rid_id: int, before_step: int = -1) -> Dictionary:
	if before_step<0: before_step = steps
	for id: int in terrain:
		var record: Dictionary = terrain[id]
		if record.rid.get_id()!=rid_id: continue
		if not record.get("installed_after_step") is int or int(record.installed_after_step)>=before_step \
			or not record.get("constraint_rectangles") is PackedInt32Array \
			or PhysicsServer2D.body_get_mode(record.rid)!=PhysicsServer2D.BODY_MODE_STATIC \
			or PhysicsServer2D.body_get_space(record.rid)!=space \
			or PhysicsServer2D.body_get_state(record.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)!=Transform2D.IDENTITY \
			or PhysicsServer2D.body_get_collision_layer(record.rid)!=1 \
			or PhysicsServer2D.body_get_collision_mask(record.rid)!=1 \
			or not _readback_constraint_rectangles(record.rid,record.constraint_rectangles): return {}
		return {"id":id,"record":record}
	return {}


func _readback_constraint_rectangles(rid: RID, rectangles: PackedInt32Array) -> bool:
	if PhysicsServer2D.body_get_shape_count(rid)!=rectangles.size()/4: return false
	for index: int in range(rectangles.size()/4):
		var offset: int = index*4
		var half := Vector2(rectangles[offset+2],rectangles[offset+3])*.5
		var center := Vector2(rectangles[offset],rectangles[offset+1])+half
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		if PhysicsServer2D.shape_get_type(shape)!=PhysicsServer2D.SHAPE_RECTANGLE \
			or PhysicsServer2D.shape_get_data(shape)!=half \
			or PhysicsServer2D.body_get_shape_transform(rid,index)!=Transform2D(0,center): return false
	return true


func _compound_bounds(body: Dictionary, transform: Transform2D) -> Rect2:
	var bounds := Rect2()
	var first: bool = true
	for offset: int in range(0,body.rectangles.size(),4):
		var rectangle := Rect2(Vector2(body.rectangles[offset],body.rectangles[offset+1]),
			Vector2(body.rectangles[offset+2],body.rectangles[offset+3]))
		var actual: Rect2 = transform*rectangle
		bounds = actual if first else bounds.merge(actual)
		first = false
	return bounds


func _static_terrain_upward_target(body: Dictionary, before: Transform2D, before_angle: float,
		collision: Dictionary) -> Dictionary:
	# Only a pre-existing, unchanged floor owned by this adapter can authorize
	# bounded outward motion. An actual pose may already be clear while its
	# previous native pose or the conservative reverse sweep touches the floor.
	# A newly inserted collider, actor, structure or side wall still refuses.
	var source: Dictionary = _current_constraint_terrain(int(collision.get("collider",0)))
	if source.is_empty(): return {"ok":false,"outcome":"UnqualifiedExistingTerrain"}
	var rectangles: PackedInt32Array = source.record.constraint_rectangles
	var offset: int = int(collision.get("shape",-1))*4
	if offset<0 or offset+3>=rectangles.size(): return {"ok":false,"outcome":"UnqualifiedTerrainShape"}
	var floor_y: float = float(rectangles[offset+1])
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var current_bounds: Rect2 = _compound_bounds(body,actual)
	var old_bounds: Rect2 = _compound_bounds(body,before)
	if current_bounds.position.y>=floor_y:
		return {"ok":false,"outcome":"BodyBelowTerrainTopPlane"}
	# The accepted pose may already be exactly clear: a new real solver step
	# can rotate its corners into the floor by a tiny amount. Select the least
	# upward grid clearance satisfying both endpoint clearance and the same
	# conservative monotone-point proof. Native still owns the final mask.
	var target: Transform2D = before
	if old_bounds.end.y>floor_y:
		target.origin.y = floorf(before.origin.y-(old_bounds.end.y-floor_y))
	var first: Vector2 = actual*body.motion_reference
	var last: Vector2 = target*body.motion_reference
	var rotation: float = before_angle-float(body.rotation)
	var normal_travel: float = first.y-last.y
	var rotation_travel: float = float(body.motion_radius)*absf(rotation)
	if is_finite(normal_travel) and is_finite(rotation_travel) and normal_travel<rotation_travel:
		target.origin.y = floorf(target.origin.y-(rotation_travel-normal_travel))
		last = target*body.motion_reference
		normal_travel = first.y-last.y
	if target.origin.y>before.origin.y or before.origin.y-target.origin.y>MAX_SEGMENT_TRANSLATION \
		or _compound_bounds(body,target).end.y>floor_y:
		return {"ok":false,"outcome":"UpwardTerrainTargetEnvelope"}
	# For every material point, d(y)/dt <= COMdy + R*abs(dtheta).
	# Thus its y never increases anywhere on the path: existing penetration
	# cannot deepen, and an already-clear point cannot enter this floor.
	if not is_finite(normal_travel) or not is_finite(rotation_travel) or normal_travel<rotation_travel:
		return {"ok":false,"outcome":"ExistingTerrainPenetrationWouldIncrease"}
	var left: float = minf(first.x,last.x)-float(body.motion_radius)
	var right: float = maxf(first.x,last.x)+float(body.motion_radius)
	var intervals: Array[Vector2] = []
	var floor_shapes: Dictionary = {}
	var sources: Array[Dictionary] = []
	for id: int in terrain:
		var qualified: Dictionary = _current_constraint_terrain(terrain[id].rid.get_id())
		if qualified.is_empty(): continue
		var record: Dictionary = qualified.record
		var packed: PackedInt32Array = record.constraint_rectangles
		var used: bool = false
		for index: int in range(packed.size()/4):
			var at: int = index*4
			if float(packed[at+1])!=floor_y or float(packed[at+1]+packed[at+3])<current_bounds.end.y: continue
			var start: float = float(packed[at])
			var end: float = float(packed[at]+packed[at+2])
			if end<left or start>right: continue
			intervals.append(Vector2(start,end))
			floor_shapes[str(record.rid.get_id())+":"+str(index)] = true
			used = true
		if used:
			sources.append({"id":id,"revision":record.revision,"digest":record.digest,
				"installed_after_step":record.installed_after_step})
	intervals.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
	var covered: float = left
	for interval: Vector2 in intervals:
		if interval.x>covered: break
		covered = maxf(covered,interval.y)
	if covered<right: return {"ok":false,"outcome":"ExistingTerrainPlaneNotContinuous"}
	return {"ok":true,"target":target,"floor_shapes":floor_shapes,"proof":{
		"policy":"static_terrain_monotone_upward" if target.origin.y<before.origin.y else "previous_native_pose",
		"normal":[0.0,-1.0],"floor_y":floor_y,
		"actual_penetration":current_bounds.end.y-floor_y,"native_before_penetration":old_bounds.end.y-floor_y,
		"actual_plane_clear":current_bounds.end.y<=floor_y,
		"normal_travel":normal_travel,"rotation_travel_bound":rotation_travel,
		"minimum_outward_point_travel":normal_travel-rotation_travel,
		"target_x":target.origin.x,"target_y":target.origin.y,"target_rotation":before_angle,
		"continuous_floor_x":[left,right],"terrain":sources,"new_contacts":false,
		"endpoint_positive_penetration":false,"static_geometry_precedes_step":steps}}


func _static_terrain_previous_contact(body: Dictionary, shard: Dictionary,
		collision: Dictionary) -> Dictionary:
	if not _readback_constraint_rectangles(body.rid,body.rectangles):
		return {"ok":false,"outcome":"PreviousContactExactShapesRequired"}
	var observation: Dictionary = _previous_native_observation(body,shard)
	if observation.is_empty(): return {"ok":false,"outcome":"PreviousActualContactRequired"}
	var source: Dictionary = _current_constraint_terrain(int(collision.get("collider",0)),int(observation.step))
	if source.is_empty(): return {"ok":false,"outcome":"PreviousUnchangedTerrainRequired"}
	var rectangles: PackedInt32Array = source.record.constraint_rectangles
	var offset: int = int(collision.get("shape",-1))*4
	if offset<0 or offset+3>=rectangles.size(): return {"ok":false,"outcome":"UnqualifiedTerrainShape"}
	var floor_y: float = float(rectangles[offset+1])
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var path: Dictionary = ConstraintGeometry.path(actual,observation.transform,body.motion_reference)
	if path.is_empty(): return {"ok":false,"outcome":"InvalidPreviousContactPath"}
	var plane: Dictionary = ConstraintGeometry.previous_plane_limit(path,body.rectangles)
	if not plane.get("ok",false) or float(plane.previous_max_y)-float(plane.rounding_allowance)<=floor_y \
		or _compound_bounds(body,actual).position.y>=floor_y:
		return {"ok":false,"outcome":"PreviousContactDepthWouldIncrease","plane":plane}
	var radius: float = float(body.motion_radius)*float(path.maximum_norm)
	var left: float = minf(float(path.com0[0]),float(path.com1[0]))-radius
	var right: float = maxf(float(path.com0[0]),float(path.com1[0]))+radius
	var intervals: Array[Vector2] = []
	var floor_shapes: Dictionary = {}
	var sources: Array[Dictionary] = []
	for id: int in terrain:
		var qualified: Dictionary = _current_constraint_terrain(terrain[id].rid.get_id(),int(observation.step))
		if qualified.is_empty(): continue
		var record: Dictionary = qualified.record
		var packed: PackedInt32Array = record.constraint_rectangles
		var used: bool = false
		for index: int in range(packed.size()/4):
			var at: int = index*4
			if float(packed[at+1])!=floor_y or float(packed[at+1]+packed[at+3])<float(plane.maximum_path_y): continue
			var start: float = float(packed[at])
			var end: float = float(packed[at]+packed[at+2])
			if end<left or start>right: continue
			intervals.append(Vector2(start,end))
			floor_shapes[str(record.rid.get_id())+":"+str(index)] = true
			used = true
		if used: sources.append({"id":id,"revision":record.revision,"digest":record.digest,
			"installed_after_step":record.installed_after_step})
	intervals.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
	var covered: float = left
	for interval: Vector2 in intervals:
		if interval.x>covered: break
		covered = maxf(covered,interval.y)
	if covered<right: return {"ok":false,"outcome":"PreviousContactPlaneNotContinuous"}
	return {"ok":true,"target":observation.transform,"floor_shapes":floor_shapes,"proof":{
		"policy":"previous_native_pose","kind":"observed_static_contact_depth",
		"floor_y":floor_y,"observed_penetration":float(plane.previous_max_y)-floor_y,
		"maximum_path_penetration":float(plane.maximum_path_y)-floor_y,"plane":plane,
		"prior_actual_step":observation.step,"prior_actual_pose_serial":observation.pose.pose_serial,
		"prior_actual_source":observation.source,"body_geometry_installed_after_step":body.last_geometry_step,
		"terrain":sources,"continuous_floor_x":[left,right],"new_contacts":false}}


func _constraint_group_member(id: int, native_frame: Dictionary) -> Dictionary:
	if native_frame.get("quarantined",true)!=false:
		return {"ok":false,"outcome":"MaterialConstraintQuarantinedFrame"}
	if _constrained_main_ids.has(id): return {"ok":false,"outcome":"MaterialConstraintAlreadyApplied","id":id}
	var shard: Dictionary = {}
	for value: Variant in native_frame.get("shards",[]):
		if value is Dictionary and int(value.get("id",0))==id:
			if not shard.is_empty(): return {"ok":false,"outcome":"MaterialConstraintDuplicateNativeOwner"}
			shard = value
	var body: Dictionary = _matching(shard) if not shard.is_empty() else {}
	if body.is_empty() or not body.active or shard.get("geometry_pending",true)!=false \
		or not _same_installed_geometry(shard,body) \
		or not _readback_constraint_rectangles(body.rid,body.rectangles) \
		or PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)!=body.motion_reference:
		return {"ok":false,"outcome":"MaterialConstraintStaleGroupGeometry","id":id}
	var observation: Dictionary = _previous_native_observation(body,shard)
	if observation.is_empty(): return {"ok":false,"outcome":"MaterialConstraintPreviousActualRequired","id":id}
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var path: Dictionary = ConstraintGeometry.path(actual,observation.transform,body.motion_reference)
	if path.is_empty(): return {"ok":false,"outcome":"MaterialConstraintInvalidGroupPath","id":id}
	return {"ok":true,"id":id,"body":body,"shard":shard,"observation":observation,
		"target":observation.transform,"path":path}


func _synchronized_group_sweep(members: Dictionary, pair_budget: Dictionary = {}) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var ids: Array = members.keys()
	ids.sort()
	var geometry: Dictionary = {}
	for id: int in ids:
		var member: Dictionary = members[id]
		var shapes: Array = []
		for index: int in range(member.body.rectangles.size()/4):
			var local: Array = ConstraintGeometry.corners(member.body.rectangles,index,member.path.reference)
			shapes.append({"corners":local,"bounds":ConstraintGeometry.rectangle_bounds(member.path,local)})
		geometry[id] = shapes
	var visited: int = 0
	var certified: int = 0
	var minimum: float = INF
	var minimum_certificate: Dictionary = {}
	var departing_pairs: int = 0
	var departure_examples: Array = []
	for a: int in range(ids.size()):
		for b: int in range(a+1,ids.size()):
			var one: Dictionary = members[ids[a]]
			var two: Dictionary = members[ids[b]]
			for ai: int in range(geometry[ids[a]].size()):
				for bi: int in range(geometry[ids[b]].size()):
					visited += 1
					if visited>MAX_CONSTRAINT_PAIRS or not _charge_constraint_pair(pair_budget):
						return {"ok":false,"outcome":"MaterialConstraintGroupPairCapacity","visited_pairs":visited,
							"charged_pair_queries":pair_budget.get("used",visited),"pair_query_limit":MAX_CONSTRAINT_PAIRS}
					var ar: Dictionary = geometry[ids[a]][ai]
					var br: Dictionary = geometry[ids[b]][bi]
					if ConstraintGeometry.separated_bounds(ar.bounds,br.bounds): continue
					var result: Dictionary = ConstraintGeometry.rectangle_pair(one.path,ar.corners,two.path,br.corners)
					certified += 1
					if not result.get("ok",false):
						var departure: Dictionary = ConstraintGeometry.departing_actual_contact(one.path,ar.corners,two.path,br.corners)
						if departure.get("ok",false):
							departing_pairs += 1
							if departure_examples.size()<16:
								departure_examples.append({"owners":[ids[a],ids[b]],"shapes":[ai,bi],"certificate":departure})
							continue
						return {"ok":false,"outcome":"MaterialConstraintGroupCollision","owners":[ids[a],ids[b]],
							"shapes":[ai,bi],"certificate":result,"contact_departure_refusal":departure,
							"visited_pairs":visited,"certified_pairs":certified}
					if float(result.minimum_separation)<minimum:
						minimum = float(result.minimum_separation)
						minimum_certificate = {"owners":[ids[a],ids[b]],"shapes":[ai,bi],"certificate":result}
	return {"ok":true,"outcome":"SynchronizedExistingContactSeparates" if departing_pairs>0 else "SynchronizedCurrentShapePathsClear","pieces":ConstraintGeometry.PIECES,
		"visited_pairs":visited,"certified_pairs":certified,"minimum_certified_separation":minimum if is_finite(minimum) else 0.0,
		"minimum_certificate":minimum_certificate,
		"departing_pairs":departing_pairs,"departure_examples":departure_examples,
		"wall_usec":Time.get_ticks_usec()-started,
		"basis_source":"actual_current_and_previously_observed_RID_transforms","clock_steps":0}


func _coupled_previous_native_plan(id: int, initial_collision: Dictionary, native_frame: Dictionary,
		collision_roster: Dictionary, pair_budget: Dictionary = {}) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	if pair_budget.is_empty(): pair_budget = {"used":0}
	var blocker_id: int = _body_id_from_rid_number(int(initial_collision.get("collider",0)))
	if blocker_id<=0 or blocker_id==id: return {"ok":false,"outcome":"MaterialConstraintNotStructuralNeighbor"}
	var members: Dictionary = {}
	for owner: int in [id,blocker_id]:
		var member: Dictionary = _constraint_group_member(owner,native_frame)
		if not member.get("ok",false): return member
		members[owner] = member
	var edges: Array = [[id,blocker_id]]
	# Every expansion adds a strictly blocking structural owner. Sixteen owners
	# bound the discovery, mutation and native continuation together.
	for expansion: int in range(MotionRecovery.MAX_CONSTRAINTS_PER_SEGMENT):
		if members.size()+_constrained_main_ids.size()>MotionRecovery.MAX_CONSTRAINTS_PER_SEGMENT:
			return {"ok":false,"outcome":"MaterialConstraintGroupCapacity"}
		var rids: Array = []
		var ids: Array = members.keys()
		ids.sort()
		for owner: int in ids: rids.append(members[owner].body.rid)
		var grow: bool = false
		var foreign_guards: Array = []
		for owner: int in ids:
			var member: Dictionary = members[owner]
			var guard: Dictionary = _material_constraint_sweep(member.body,member.target,float(member.shard.rotation),collision_roster,{},rids,pair_budget)
			if guard.get("outcome")=="MaterialConstraintCollision":
				var contact: Dictionary = _static_terrain_previous_contact(member.body,member.shard,guard)
				if contact.get("ok",false):
					guard = _material_constraint_sweep(member.body,member.target,float(member.shard.rotation),collision_roster,contact,rids,pair_budget)
				else: guard["previous_contact_refusal"] = contact.get("outcome")
			if guard.get("ok",false):
				foreign_guards.append({"id":owner,"guard":guard})
				continue
			var next: int = _body_id_from_rid_number(int(guard.get("collider",0))) if guard.get("outcome")=="MaterialConstraintCollision" else 0
			if next<=0 or members.has(next): return guard
			var added: Dictionary = _constraint_group_member(next,native_frame)
			if not added.get("ok",false): return added
			members[next] = added
			edges.append([owner,next])
			grow = true
			break
		if grow: continue
		var internal: Dictionary = _synchronized_group_sweep(members,pair_budget)
		if not internal.get("ok",false): return internal
		return {"ok":true,"members":members,"owner_ids":ids,"guard":{
			"ok":true,"outcome":"CurrentStructuralGroupConstraintCertified","owner_ids":ids,
			"blocking_edges":edges,"internal":internal,"foreign":foreign_guards,"manual_steps":collision_roster.manual_steps,
			"wall_usec":Time.get_ticks_usec()-started,"charged_pair_queries":pair_budget.used,"pair_query_limit":MAX_CONSTRAINT_PAIRS}}
	return {"ok":false,"outcome":"MaterialConstraintGroupCapacity"}


func _body_id_from_rid_number(number: int) -> int:
	for id: int in bodies:
		if bodies[id].rid.get_id()==number: return id
	return 0


func _constraint_shape_copy(rid: RID) -> Shape2D:
	# Copy the installed server value, never an authoring recipe or stale scene
	# node transform. Unsupported shape types remain an explicit closed gate.
	var data: Variant = PhysicsServer2D.shape_get_data(rid)
	match PhysicsServer2D.shape_get_type(rid):
		PhysicsServer2D.SHAPE_RECTANGLE:
			if not data is Vector2 or not data.is_finite() or data.x<=0.0 or data.y<=0.0: return null
			var shape := RectangleShape2D.new()
			shape.size = data*2.0
			return shape
		PhysicsServer2D.SHAPE_CIRCLE:
			if not (data is int or data is float) or not is_finite(float(data)) or float(data)<=0.0: return null
			var shape := CircleShape2D.new()
			shape.radius = float(data)
			return shape
		PhysicsServer2D.SHAPE_CAPSULE:
			if not data is Vector2 or not data.is_finite() or data.x<=0.0 or data.y<=0.0: return null
			var shape := CapsuleShape2D.new()
			shape.height = data.x
			shape.radius = data.y
			return shape
		PhysicsServer2D.SHAPE_CONVEX_POLYGON:
			if not data is PackedVector2Array or data.size()<3 or data.size()>4096: return null
			for point: Vector2 in data:
				if not point.is_finite(): return null
			var shape := ConvexPolygonShape2D.new()
			shape.points = data
			return shape
	return null


func sample_poses() -> Array:
	if not _main_owner() or _motion_in_progress():
		return []
	return _sample_poses_unfenced()


func _sample_poses_unfenced() -> Array:
	if pose_serial == 9223372036854775807:
		_motion_hold("PoseSequenceExhausted", {})
		return []
	var started: int = Time.get_ticks_usec()
	var result: Array = []
	if motion_refused:
		return result
	pose_serial += 1
	var ids: Array = bodies.keys()
	ids.sort()
	for id: int in ids:
		var body: Dictionary = bodies[id]
		if not body.active:
			continue
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		result.append({"session": session, "id": id, "generation": body.generation,
			"body_generation": body.body_generation, "geometry_revision": body.geometry_revision,
			"geometry_digest": body.geometry_digest, "pose_serial": pose_serial,
			"x": pose.origin.x, "y": pose.origin.y, "rotation": body.rotation,
			"vx": velocity.x, "vy": velocity.y,
			"angular_velocity": PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
			"sleeping": PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING)})
	timings.pose_copy_usec = int(timings.pose_copy_usec) + Time.get_ticks_usec() - started
	return result


func step() -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress():
		return _motion_refusal("MotionBarrierPending")
	if not space.is_valid() or motion_refused:
		return _refuse("MotionHeld")
	# Refuse a full-turn ambiguity before a known out-of-envelope manual step.
	# The continuous angle is then updated at every step, not at render cadence.
	for body: Dictionary in bodies.values():
		if body.active and absf(float(PhysicsServer2D.body_get_state(
			body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))) * FIXED_DELTA >= PI:
			motion_refused = true
			return _refuse("UnresolvedCompleteRotation")
	var started: int = Time.get_ticks_usec()
	ClassDB.class_call_static(RAPIER, &"space_step", space, FIXED_DELTA)
	timings.rapier_step_usec = int(timings.rapier_step_usec) + Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	ClassDB.class_call_static(RAPIER, &"space_flush_queries", space)
	timings.rapier_flush_usec = int(timings.rapier_flush_usec) + Time.get_ticks_usec() - started
	steps += 1
	for body: Dictionary in bodies.values():
		if not body.active:
			continue
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var wrapped: float = pose.get_rotation()
		var angular: float = float(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		if not is_finite(angular) or absf(angular) * FIXED_DELTA >= PI:
			motion_refused = true
			return _refuse("UnresolvedCompleteRotation")
		var delta: float = wrapf(wrapped - float(body.wrapped_rotation), -PI, PI)
		if absf(delta) > segment_rotation_limit(float(body.rotation_radius)) + 0.00001:
			motion_refused = true
			return _refuse("RotationEnvelopeExceeded")
		body["rotation"] = float(body.rotation) + delta
		body["wrapped_rotation"] = wrapped
		var sleeping: bool = bool(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING))
		if sleeping != bool(body.last_sleeping):
			_event("Sleeping" if sleeping else "Waking", _body_id(body.rid),
				{"geometry_revision": body.geometry_revision, "angular_velocity": angular})
		body["last_sleeping"] = sleeping
	return {"ok": true}


func step_motion(accept_segment: Callable, expected_semantic_tick: int = -1) -> Dictionary:
	# Synchronous reference adapter over the same incremental implementation used
	# by the exclusive-worker host. It has no separate stepping/receipt logic.
	if not accept_segment.is_valid():
		return _motion_refusal("InvalidMotionConsumer")
	var result: Dictionary = begin_motion_tick(expected_semantic_tick)
	if not result.get("ok", false):
		return result
	while not result.get("finished", false):
		result = advance_motion_segment()
		if not result.get("ok", false) or result.get("finished", false):
			return result
		var receipt: Variant = accept_segment.call(result.poses)
		result = acknowledge_motion_segment(receipt)
		if not result.get("ok", false):
			return result
	return result


func begin_motion_tick(expected_semantic_tick: int = -1) -> Dictionary:
	if _adopted_main_space:
		return {"ok":false,"outcome":"MainOwnsRapierStep"}
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if not space.is_valid() or motion_refused:
		return _motion_refusal("MotionHeld")
	if _motion_in_progress():
		return _motion_refusal("MotionTickAlreadyPending")
	if expected_semantic_tick < 0:
		return _motion_refusal("InvalidSemanticTick")
	if expected_semantic_tick <= _motion_last_completed_tick:
		return _motion_refusal("StaleSemanticTick")
	if motion_operation_sequence == 9223372036854775807:
		return _motion_hold("MotionOperationSequenceExhausted", {})
	motion_operation_sequence += 1
	_motion_expected_tick = expected_semantic_tick
	_motion_pending_poses.clear()
	_motion_pending_delta = 0.0
	_motion_roster = _current_motion_roster()
	last_motion = {"requested_delta": FIXED_DELTA, "completed_delta": 0.0,
		"applied_delta": 0.0, "substeps": 0, "maximum_substeps": MAX_MOTION_SUBSTEPS,
		"applied_segments": 0, "operation_sequence": motion_operation_sequence}
	if bodies.is_empty():
		var empty_step: Dictionary = step()
		if not empty_step.get("ok", false):
			return _motion_hold(str(empty_step.get("outcome", "EmptySpaceStepFailed")), empty_step)
		last_motion.completed_delta = FIXED_DELTA
		last_motion.applied_delta = FIXED_DELTA
		last_motion.substeps = 1
		motion_phase = "Completed"
		_motion_last_completed_tick = expected_semantic_tick
		return _motion_progress(true)
	motion_phase = "Ready"
	return _motion_progress(false)


func advance_motion_segment() -> Dictionary:
	if _adopted_main_space:
		return {"ok":false,"outcome":"MainOwnsRapierStep"}
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if motion_phase == "AwaitingNative":
		return _motion_refusal("AwaitingNativeReceipt")
	if motion_refused or not space.is_valid():
		return _motion_refusal("MotionHeld")
	if motion_phase == "Completed":
		return _motion_progress(true)
	if motion_phase != "Ready":
		return _motion_refusal("MotionTickNotStarted")
	if _current_motion_roster() != _motion_roster:
		return _motion_hold("MotionOwnerRosterChanged", {})
	if motion_segment_sequence == 9223372036854775807 or pose_serial == 9223372036854775807:
		return _motion_hold("MotionSegmentSequenceExhausted", {})
	var remaining: float = maxf(0.0, FIXED_DELTA - float(last_motion.completed_delta))
	var delta: float = minf(remaining, FIXED_DELTA / float(BASE_MOTION_SUBSTEPS))
	for body: Dictionary in bodies.values():
		if not body.active:
			continue
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = absf(float(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)))
		if not velocity.is_finite() or not is_finite(angular):
			return _motion_hold("InvalidVelocity", {"id": _body_id(body.rid)})
		# Half-envelope prediction leaves room for collision impulses. Actual
		# displacement is checked independently after every solver invocation.
		var speed: float = velocity.length()
		if speed > 0.0:
			delta = minf(delta, 0.5 * MAX_SEGMENT_TRANSLATION / speed)
		if angular > 0.0:
			delta = minf(delta, 0.5 * segment_rotation_limit(float(body.rotation_radius)) / angular)
		var corner_speed: float = speed + float(body.motion_radius) * angular
		if corner_speed > 0.0:
			delta = minf(delta, 0.5 * MAX_SEGMENT_CORNER_MOTION / corner_speed)
	var available: int = MAX_MOTION_SUBSTEPS - int(last_motion.substeps)
	if not is_finite(delta) or delta <= 0.0 or remaining / delta > float(available) + 0.0000001:
		return _motion_hold("MotionSubstepCapacity", {"remaining_delta": remaining,
			"proposed_delta": delta, "available_substeps": available})
	var previous: Dictionary = {}
	for id: int in bodies:
		if bodies[id].active:
			previous[id] = PhysicsServer2D.body_get_state(bodies[id].rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var started: int = Time.get_ticks_usec()
	ClassDB.class_call_static(RAPIER, &"space_step", space, delta)
	timings.rapier_step_usec = int(timings.rapier_step_usec) + Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	ClassDB.class_call_static(RAPIER, &"space_flush_queries", space)
	timings.rapier_flush_usec = int(timings.rapier_flush_usec) + Time.get_ticks_usec() - started
	steps += 1
	last_motion.substeps = int(last_motion.substeps) + 1
	last_motion.completed_delta = float(last_motion.completed_delta) + delta
	var next_angles: Dictionary = {}
	for id: int in previous:
		var body: Dictionary = bodies[id]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var angular: float = float(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var angle: float = wrapf(pose.get_rotation() - float(body.wrapped_rotation), -PI, PI)
		var distance: float = (pose*body.motion_reference).distance_to(previous[id]*body.motion_reference)
		var corner_motion: float = distance + float(body.motion_radius) * absf(angle)
		var evidence: Dictionary = {"id": id, "delta": delta, "translation": distance,
			"rotation": angle, "corner_motion": corner_motion, "angular_velocity": angular,
			"storage_origin_translation":pose.origin.distance_to(previous[id].origin),"motion_reference":body.motion_reference,
			"before_x": previous[id].origin.x, "before_y": previous[id].origin.y,
			"after_x": pose.origin.x, "after_y": pose.origin.y}
		if not pose.origin.is_finite() or not is_finite(angle) or not is_finite(angular) or absf(angular) * delta >= PI:
			return _motion_hold("UnresolvedCompleteRotation", evidence)
		if distance > MAX_SEGMENT_TRANSLATION or absf(angle) > segment_rotation_limit(float(body.rotation_radius)) or corner_motion > MAX_SEGMENT_CORNER_MOTION:
			return _motion_hold("SegmentMotionEnvelopeExceeded", evidence)
		next_angles[id] = {"rotation": float(body.rotation) + angle, "wrapped": pose.get_rotation()}
	# All body segments passed before any new angle is published.
	for id: int in next_angles:
		bodies[id].rotation = next_angles[id].rotation
		bodies[id].wrapped_rotation = next_angles[id].wrapped
		var sleeping: bool = bool(PhysicsServer2D.body_get_state(bodies[id].rid, PhysicsServer2D.BODY_STATE_SLEEPING))
		if sleeping != bool(bodies[id].last_sleeping):
			_event("Sleeping" if sleeping else "Waking", id, {"geometry_revision": bodies[id].geometry_revision})
		bodies[id].last_sleeping = sleeping
	_motion_pending_poses = _sample_poses_unfenced().duplicate(true)
	_motion_pending_delta = delta
	motion_segment_sequence += 1
	motion_phase = "AwaitingNative"
	var result: Dictionary = _motion_progress(false)
	result["segment_sequence"] = motion_segment_sequence
	result["poses"] = _motion_pending_poses.duplicate(true)
	result["delta"] = delta
	return result


func acknowledge_motion_segment(receipt: Variant) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if motion_phase != "AwaitingNative":
		return _motion_refusal("MotionAckNotPending")
	if _current_motion_roster() != _motion_roster:
		return _motion_hold("MotionOwnerRosterChanged", {})
	if not _valid_motion_receipt(receipt, _motion_pending_poses, _motion_expected_tick):
		return _motion_hold("NativeSegmentRefused", {"receipt": receipt,
			"segment_sequence": motion_segment_sequence})
	last_motion.applied_segments = int(last_motion.applied_segments) + 1
	last_motion.applied_delta = float(last_motion.applied_delta) + _motion_pending_delta
	_motion_pending_poses.clear()
	_motion_pending_delta = 0.0
	var finished: bool = FIXED_DELTA - float(last_motion.completed_delta) <= 0.000000001
	motion_phase = "Completed" if finished else "Ready"
	if finished:
		_motion_last_completed_tick = _motion_expected_tick
	return _motion_progress(finished)


func _main_owner() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


func _motion_in_progress() -> bool:
	return motion_phase == "Ready" or motion_phase == "AwaitingNative"


func _current_motion_roster() -> Dictionary:
	var roster: Dictionary = {}
	for id: int in bodies:
		var body: Dictionary = bodies[id]
		roster[id] = {"rid": body.rid, "active": body.active, "generation": body.generation,
			"body_generation": body.body_generation, "geometry_revision": body.geometry_revision,
			"geometry_digest": body.geometry_digest}
	return roster


func _motion_progress(finished: bool) -> Dictionary:
	return {"ok": true, "finished": finished, "session": session,
		"operation_sequence": motion_operation_sequence, "phase": motion_phase,
		"motion": last_motion.duplicate(true)}


func _motion_refusal(reason: String) -> Dictionary:
	# Expected stale/duplicate/busy protocol calls do not advance physics, mint
	# a pose serial, overwrite evidence or discard the outstanding acknowledgement.
	return {"ok": false, "outcome": reason, "session": session,
		"operation_sequence": motion_operation_sequence, "phase": motion_phase,
		"motion": last_motion.duplicate(true)}


func _valid_motion_receipt(receipt: Variant, poses: Array, semantic_tick: int) -> bool:
	if not receipt is Dictionary or not receipt.get("ok", false) or not receipt.get("applied", false):
		return false
	if not receipt.get("semantic_tick") is int or int(receipt.semantic_tick) < 0 or (
		semantic_tick >= 0 and int(receipt.semantic_tick) != semantic_tick):
		return false
	var accepted: Variant = receipt.get("accepted_pose_serials")
	if not accepted is Array or accepted.size() != poses.size():
		return false
	var remaining: Dictionary = {}
	for pose: Dictionary in poses:
		remaining[int(pose.id)] = pose
	for row: Variant in accepted:
		if not row is Dictionary or not row.get("id") is int or not remaining.has(int(row.id)):
			return false
		var expected: Dictionary = remaining[int(row.id)]
		for key: String in ["session", "id", "generation", "body_generation", "geometry_revision", "pose_serial"]:
			if not row.get(key) is int or int(row[key]) != int(expected[key]):
				return false
		remaining.erase(int(row.id))
	return remaining.is_empty()


func _motion_hold(reason: String, detail: Dictionary) -> Dictionary:
	motion_phase = "Held"
	motion_refused = true
	last_error = reason
	last_motion["reason"] = reason
	last_motion["detail"] = detail
	_event("MotionHeld", int(detail.get("id", 0)), last_motion.duplicate(true))
	return {"ok": false, "outcome": reason, "session": session, "motion": last_motion.duplicate(true)}


func _motion_domain(shard: Dictionary) -> Dictionary:
	var reference := Vector2(float(shard.get("com_x",NAN)),float(shard.get("com_y",NAN)))
	if not reference.is_finite() or shard.rectangles.is_empty(): return {}
	var low := Vector2(INF,INF)
	var high := Vector2(-INF,-INF)
	for offset: int in range(0,shard.rectangles.size(),4):
		var point := Vector2(float(shard.rectangles[offset]),float(shard.rectangles[offset+1]))
		low = low.min(point)
		high = high.max(point+Vector2(float(shard.rectangles[offset+2]),float(shard.rectangles[offset+3])))
	if int(shard.get("width",0))>0 and int(shard.get("height",0))>0:
		low = (low-Vector2.ONE).max(Vector2.ZERO)
		high = (high+Vector2.ONE).min(Vector2(float(shard.width),float(shard.height)))
	var extent: Vector2 = (low-reference).abs().max((high-reference).abs())
	var radius: float = extent.length()
	var rotation_radius: float = (high-low).length()
	if shard.has("motion_contract"):
		if shard.motion_contract!="material-com-reference-v1" \
			or shard.get("motion_material_revision")!=shard.get("material_revision") \
			or shard.get("motion_geometry_revision")!=shard.get("geometry_revision"): return {}
		for key: String in ["motion_reference_x","motion_reference_y","motion_radius","motion_rotation_radius"]:
			if not (shard.get(key) is float or shard.get(key) is int) or not is_finite(float(shard[key])): return {}
		if not Vector2(float(shard.motion_reference_x),float(shard.motion_reference_y)).is_equal_approx(reference) \
			or float(shard.motion_radius)+.0001<radius or float(shard.motion_rotation_radius)+.0001<rotation_radius: return {}
		radius = float(shard.motion_radius)
		rotation_radius = float(shard.motion_rotation_radius)
	elif shard.has("materials"):
		# A real material publication must carry the occupied Product/Cargo bound;
		# rectangle-only fixtures have no native material inventory to omit.
		return {}
	if not is_finite(radius) or radius<=0.0 or not is_finite(rotation_radius) or rotation_radius<=0.0: return {}
	return {"reference":reference,"radius":radius,"rotation_radius":rotation_radius}


func _bounds_diagonal(shard: Dictionary) -> float:
	if int(shard.get("width", 0)) > 0 and int(shard.get("height", 0)) > 0:
		return Vector2(float(shard.width), float(shard.height)).length()
	# Isolated physics fixtures have no native storage publication. Conservatively
	# enclose their exact rectangle union around the stable lattice origin.
	var extent := Vector2.ZERO
	for offset: int in range(0, shard.rectangles.size(), 4):
		extent.x = maxf(extent.x, absf(float(shard.rectangles[offset])) + float(shard.rectangles[offset + 2]))
		extent.y = maxf(extent.y, absf(float(shard.rectangles[offset + 1])) + float(shard.rectangles[offset + 3]))
	return extent.length()


func remove_body(id: int) -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	if _motion_in_progress() or motion_refused:
		return _motion_refusal("MotionBarrierPending")
	if bodies.has(id):
		_destroy_compound(bodies[id])
		bodies.erase(id)
	return {"ok": true}


func shutdown() -> void:
	if not _main_owner():
		return
	for row: Dictionary in bodies.values():
		_destroy_compound(row)
	for row: Dictionary in terrain.values():
		_destroy_compound(row)
	bodies.clear()
	terrain.clear()
	if space.is_valid() and not _adopted_main_space:
		PhysicsServer2D.free_rid(space)
	space = RID()
	_adopted_main_space = false
	_last_main_step_serial = 0
	session = 0
	_last_reserved_body_id = 0
	# Serials are monotonic for the bridge object's lifetime. Explicit session
	# disposal drops pending poses but cannot make an old ACK match new work.
	steps = 0
	motion_refused = false
	last_error = ""
	diagnostic_events.clear()
	last_motion.clear()
	last_material_constraint.clear()
	_constrained_main_ids.clear()
	motion_phase = "Idle"
	_motion_expected_tick = -1
	_motion_pending_poses.clear()
	_motion_pending_delta = 0.0
	_motion_roster.clear()


func diagnostics() -> Dictionary:
	if not _main_owner():
		return {"ok": false, "outcome": "MainPhysicsOwnerRequired"}
	# Inspection must not create a pose serial or an admission receipt. The last
	# native-accepted serial remains the coordinator/session's separate authority.
	var result: Array[Dictionary] = []
	var ids: Array = bodies.keys()
	ids.sort()
	for id: int in ids:
		var body: Dictionary = bodies[id]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = float(PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var center: Vector2 = PhysicsServer2D.body_get_param(body.rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.rid)
		result.append({"id": id, "generation": body.generation, "body_generation": body.body_generation,
			"active": body.active, "geometry_revision": body.geometry_revision,
			"geometry_digest": body.geometry_digest, "x": pose.origin.x, "y": pose.origin.y,
			"rotation": body.rotation, "backend_rotation": pose.get_rotation(),
			"vx": velocity.x, "vy": velocity.y, "angular_velocity": angular,
			"sleeping": PhysicsServer2D.body_get_state(body.rid, PhysicsServer2D.BODY_STATE_SLEEPING),
			"mass": PhysicsServer2D.body_get_param(body.rid, PhysicsServer2D.BODY_PARAM_MASS),
			"com_x": center.x, "com_y": center.y,
			"inertia": PhysicsServer2D.body_get_param(body.rid, PhysicsServer2D.BODY_PARAM_INERTIA),
			"motion_reference":body.motion_reference,"motion_radius":body.motion_radius,"rotation_radius":body.rotation_radius,
			"reported_contacts": state.get_contact_count() if state != null else -1,
			"shape_count": PhysicsServer2D.body_get_shape_count(body.rid),
			"last_geometry_step": body.last_geometry_step, "last_geometry_usec": body.last_geometry_usec,
			"segment_rotation_limit": segment_rotation_limit(float(body.rotation_radius)),
			"nominal_rotation_headroom": segment_rotation_limit(float(body.rotation_radius)) - absf(angular) * FIXED_DELTA,
			"nominal_translation_headroom": 4.0 - velocity.length() * FIXED_DELTA})
	return {"session": session, "physics_steps": steps, "last_sampled_pose_serial": pose_serial,
		"motion_refused": motion_refused, "last_error": last_error,
		"motion_phase": motion_phase, "operation_sequence": motion_operation_sequence,
		"segment_sequence": motion_segment_sequence, "awaiting_native": motion_phase == "AwaitingNative",
		"last_completed_semantic_tick": _motion_last_completed_tick, "last_physics_session": _last_physics_session,
		"bodies": result, "events": diagnostic_events.duplicate(true), "motion": last_motion.duplicate(true),
		"material_constraints":material_constraints,"last_material_constraint":last_material_constraint.duplicate(true)}


func _body_id(rid: RID) -> int:
	for id: int in bodies:
		if bodies[id].rid == rid:
			return id
	return 0


func _event(kind: String, id: int, detail: Dictionary) -> void:
	if diagnostic_events.size() == MAX_DIAGNOSTIC_EVENTS:
		diagnostic_events.pop_front()
	diagnostic_events.append({"kind": kind, "id": id, "physics_step": steps, "detail": detail})


func _matching(shard: Dictionary) -> Dictionary:
	if not _valid_body_identity(shard):
		return {}
	var body: Dictionary = bodies.get(int(shard.id), {})
	if int(shard.session) != session or body.is_empty() \
		or int(body.generation) != int(shard.generation) \
		or int(body.body_generation) != int(shard.body_generation) \
		or int(body.transaction) != int(shard.transaction):
		return {}
	return body


func _valid_body_identity(shard: Dictionary) -> bool:
	for key: String in ["session", "id", "generation", "body_generation", "transaction", "geometry_revision"]:
		if not shard.get(key) is int or int(shard[key]) <= 0:
			return false
	return shard.get("geometry_digest") is String


func _same_installed_geometry(shard: Dictionary, body: Dictionary) -> bool:
	# Equal revisions/digests alone cannot turn changed shape or mass data into
	# an installed receipt. Read back the real backend before an idempotent ACK.
	if int(shard.geometry_revision) != int(body.geometry_revision) \
		or str(shard.geometry_digest) != str(body.geometry_digest) \
		or not _valid_rectangles(shard.get("rectangles", []), MAX_SHAPES_PER_BODY) \
		or PackedInt32Array(shard.rectangles) != body.rectangles:
		return false
	for key: String in ["mass", "com_x", "com_y", "inertia"]:
		if not (shard.get(key) is float or shard.get(key) is int) or not is_finite(float(shard[key])):
			return false
	return _readback_shapes(body.rid, shard.rectangles) and _readback_mass(body.rid,
		float(shard.mass), Vector2(float(shard.com_x), float(shard.com_y)), float(shard.inertia))


func _body_receipt(shard: Dictionary, body: Dictionary) -> Dictionary:
	return {"ok": true, "session": session, "id": int(shard.id),
		"generation": int(body.generation), "transaction": int(body.transaction),
		"body_generation": body.body_generation, "geometry_revision": body.geometry_revision,
		"geometry_digest": body.geometry_digest, "shape_count": body.shapes.size(),
		"shape_count_readback": PhysicsServer2D.body_get_shape_count(body.rid),
		"reserved": true}


func _new_compound(rectangles: Variant, pose: Transform2D, reserved: bool) -> Dictionary:
	var shapes: Array[RID] = _reserve_shapes(rectangles)
	if shapes.size() != rectangles.size() / 4:
		return _refuse("ShapeReservationFailed")
	var body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_collision_layer(body, 0 if reserved else 1)
	PhysicsServer2D.body_set_collision_mask(body, 0 if reserved else 1)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_FRICTION, 0.78)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_BOUNCE, 0.0)
	PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,
		156.0 / maxf(1.0, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))))
	PhysicsServer2D.body_set_continuous_collision_detection_mode(body, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	_add_shapes(body, shapes, rectangles)
	PhysicsServer2D.body_set_space(body, space)
	return {"ok": true, "rid": body, "shapes": shapes}


func _set_mass(body: Dictionary, shard: Dictionary) -> bool:
	var mass: float = float(shard.mass)
	var inertia: float = float(shard.inertia)
	var com := Vector2(float(shard.com_x), float(shard.com_y))
	if not is_finite(mass) or mass <= 0.0 or not is_finite(inertia) or inertia <= 0.0 or not com.is_finite():
		return false
	PhysicsServer2D.body_set_param(body.rid, PhysicsServer2D.BODY_PARAM_MASS, mass)
	PhysicsServer2D.body_set_param(body.rid, PhysicsServer2D.BODY_PARAM_INERTIA, inertia)
	PhysicsServer2D.body_set_param(body.rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, com)
	return _readback_mass(body.rid, mass, com, inertia)


func _readback_mass(body: RID, mass: float, com: Vector2, inertia: float) -> bool:
	var actual_com: Vector2 = PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	return is_equal_approx(float(PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_MASS)), mass) \
		and is_equal_approx(float(PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_INERTIA)), inertia) \
		and actual_com.is_equal_approx(com)


func _valid_rectangles(rectangles: Variant, limit: int) -> bool:
	if not (rectangles is Array or rectangles is PackedInt32Array) or rectangles.size() % 4 != 0 or rectangles.size() / 4 > limit:
		return false
	for offset: int in range(0, rectangles.size(), 4):
		if int(rectangles[offset + 2]) <= 0 or int(rectangles[offset + 3]) <= 0:
			return false
	return true


func _reserve_shapes(rectangles: Variant) -> Array[RID]:
	var result: Array[RID] = []
	for offset: int in range(0, rectangles.size(), 4):
		var shape: RID = PhysicsServer2D.rectangle_shape_create()
		if not shape.is_valid():
			for reserved: RID in result:
				PhysicsServer2D.free_rid(reserved)
			return []
		PhysicsServer2D.shape_set_data(shape, Vector2(float(rectangles[offset + 2]), float(rectangles[offset + 3])) * 0.5)
		result.append(shape)
	return result


func _add_shapes(body: RID, shapes: Array[RID], rectangles: Variant) -> void:
	for index: int in range(shapes.size()):
		var offset: int = index * 4
		var center := Vector2(float(rectangles[offset]) + float(rectangles[offset + 2]) * 0.5,
			float(rectangles[offset + 1]) + float(rectangles[offset + 3]) * 0.5)
		PhysicsServer2D.body_add_shape(body, shapes[index], Transform2D(0.0, center))


func _readback_shapes(body: RID, rectangles: Variant) -> bool:
	if PhysicsServer2D.body_get_shape_count(body) != rectangles.size() / 4:
		return false
	for index: int in range(rectangles.size() / 4):
		var offset: int = index * 4
		var half := Vector2(float(rectangles[offset + 2]), float(rectangles[offset + 3])) * 0.5
		var center := Vector2(float(rectangles[offset]), float(rectangles[offset + 1])) + half
		var shape: RID = PhysicsServer2D.body_get_shape(body, index)
		var actual_half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var actual_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(body, index)
		if not actual_half.is_equal_approx(half) or not actual_pose.is_equal_approx(Transform2D(0.0, center)):
			return false
	return true


func _destroy_compound(compound: Dictionary) -> void:
	if compound.get("rid", RID()).is_valid():
		PhysicsServer2D.free_rid(compound.rid)
	for shape: RID in compound.get("shapes", []):
		if shape.is_valid():
			PhysicsServer2D.free_rid(shape)


func _record(stage: String, usec: int) -> void:
	timings[stage + "_usec"] = int(timings[stage + "_usec"]) + usec
	timings[stage + "_max_usec"] = maxi(usec, int(timings[stage + "_max_usec"]))


func _refuse(reason: String) -> Dictionary:
	last_error = reason
	return {"ok": false, "outcome": reason, "session": session}
