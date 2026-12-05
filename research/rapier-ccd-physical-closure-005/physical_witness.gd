extends SceneTree
## Supplemental witnesses; no modification to the historical 50-row oracle.
const Bench = preload("res://scripts/rapier_collision_bench.gd")
const LEASES: StringName = &"_cybersand_physics_space_leases_v1"

class SegmentedOwner extends "res://scripts/mechanical_interval_session.gd":
	func initialize_owned(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array,
			ids: PackedInt64Array) -> Error:
		if not _dynamic_roster:
			return initialize_cohort(space, bodies, sizes, ids)
		return super.initialize_owned(space, bodies, sizes, ids)

class Assembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	func _new_owner() -> RefCounted:
		return SegmentedOwner.new()

var errors: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> bool:
	if not ok: errors.append(reason)
	return ok

func authored(kind: String) -> Dictionary:
	var b := Bench.new()
	var spec: Dictionary = b.authored(2 if kind in ["crossing", "rotated_crossing", "population"] else (3 if kind == "near_miss" else (1 if kind == "coherent_wall" else 0)))
	if kind == "rotated_wall":
		spec.bodies[1].pose = Transform2D(0.25, spec.bodies[1].pose.origin)
		spec.bodies[1].rest_pose = spec.bodies[1].pose
	elif kind == "rotated_crossing":
		spec.bodies[1].pose = Transform2D(0.25, spec.bodies[1].pose.origin)
		spec.bodies[1].rest_pose = spec.bodies[1].pose
	elif kind == "coherent_wall":
		# An authored two-piece coherent body, not an M5 registry/fragmentation test.
		spec.bodies[0].shapes.append({"kind":"rectangle","data":Vector2(8,4),"pose":Transform2D(0,Vector2(0,7)),"disabled":false})
	elif kind == "population":
		var original: Array = spec.bodies.duplicate(true)
		for lane: int in range(1,4):
			for item: Dictionary in original:
				var copy: Dictionary = item.duplicate(true)
				copy.id = lane*1000 + int(item.id)
				copy.pose = Transform2D(0, item.pose.origin + Vector2(0,512*lane))
				copy.rest_pose = copy.pose
				spec.bodies.append(copy)
	elif kind == "repeated":
		spec.bodies[0].bounce = 1.0
		spec.bodies[1].bounce = 1.0
		var wall: Dictionary = spec.bodies[1].duplicate(true)
		wall.id = 303
		wall.pose = Transform2D(0,Vector2(0,32))
		wall.rest_pose = wall.pose
		spec.bodies.append(wall)
	b.free()
	return spec

func vec(v: Vector2) -> Array:
	return [v.x,v.y]

func contacts(assembly: RefCounted) -> Array:
	var result: Array = []
	for id: int in assembly._bodies:
		var body: RigidBody2D = assembly._bodies[id]
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		var observations: Array = []
		if state != null:
			for j: int in range(state.get_contact_count()):
				observations.append({"normal":vec(state.get_contact_local_normal(j)),
					"impulse":vec(state.get_contact_impulse(j)),
					"position":vec(state.get_contact_local_position(j)),
					"local_shape":state.get_contact_local_shape(j)})
		result.append({"id":id,"direct_state_available":state!=null,"contacts":observations})
	return result

func fixture(kind: String, segments: int, workers: int) -> void:
	print("CCD005_CASE_BEGIN ",kind," ",segments," ",workers)
	var spec: Dictionary = authored(kind)
	var candidate: RefCounted = Assembly.new()
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(native.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":workers}),"native admission"):
		return
	if not check(candidate.stage(self,spec).get("ok",false) and candidate.activate().get("ok",false),"assembly admission "+kind):
		candidate.retire()
		return
	var owner: RefCounted = candidate._owner
	for body: RigidBody2D in candidate._bodies.values():
		if not body.freeze: body.max_contacts_reported = 16
	check(owner.bind_native_world(native).get("accepted",false),"native owner binding")
	var trace: Array = [{"step":0,"states":Array(candidate.observe().states)}]
	var observations: Array = []
	var costs: Array = []
	var turns: int = 16 if kind == "repeated" else 8
	for turn: int in range(turns):
		if not check(owner.begin_interval(segments).get("accepted",false),"interval begin"): break
		for part: int in range(segments):
			var t: int = Time.get_ticks_usec()
			if not check(owner.prepare_segment().get("accepted",false) and owner.advance_segment().get("accepted",false),"segment advance"): break
			costs.append(Time.get_ticks_usec()-t)
			var value: Dictionary = candidate.observe()
			check(value.step==turn*segments+part+1,"step sequence")
			for x: float in value.states: check(is_finite(x),"nonfinite state")
			trace.append({"step":value.step,"states":Array(value.states)})
			observations.append({"step":value.step,"bodies":contacts(candidate)})
		check(owner.complete_interval().get("accepted",false),"interval complete")
		check(native.get_tick_index()==turn+1,"native tick")
		check(absf(owner.interval_status().consumed_delta-1.0/60.0)<1e-12,"interval elapsed")
	var first_response: Array = []
	var initial: Array = trace[0].states
	if trace.size()>segments:
		var first: Array = trace[segments].states
		for i: int in range(spec.bodies.size()):
			var o: int = i*10
			var free: Vector2 = Vector2(initial[o],initial[o+1])+Vector2(initial[o+3],initial[o+4])/60.0
			first_response.append({"id":spec.bodies[i].id,
				"displacement_departure":free.distance_to(Vector2(first[o],first[o+1])),
				"velocity_departure":Vector2(initial[o+3],initial[o+4]).distance_to(Vector2(first[o+3],first[o+4])),
				"angular_velocity":first[o+5]})
	var retired: Dictionary = candidate.retire()
	for frame: int in range(8):
		if retired.get("complete",false): break
		await process_frame
		retired = candidate.retire()
	check(retired.get("complete",false),"retirement "+kind)
	rows.append({"kind":kind,"segments":segments,"workers":workers,"population":spec.bodies.size(),
		"native_ticks":native.get_tick_index(),"mechanical_steps":trace.size()-1,
		"trajectory":trace,"contacts":observations,"prepare_and_advance_usec":costs,
		"first_turn_response":first_response,"retirement":retired.get("complete",false)})
	print("CCD005_CASE_END ",kind," ",segments," ",workers)

func run() -> void:
	for workers: int in [1,6]:
		for segments: int in [1,4,16]:
			for kind: String in ["rotated_wall","coherent_wall","crossing","near_miss","rotated_crossing","population","repeated"]:
				await fixture(kind,segments,workers)
	check(rows.size()==42,"extended census")
	check((get_meta(LEASES,{}) as Dictionary).is_empty(),"lease retirement")
	print("CCD005_WITNESS ",JSON.stringify({"ok":errors.is_empty(),"errors":errors,"rows":rows,
		"scope":"Supplemental actual-engine observations, not independent M5 registry or physical acceptance; contacts may be unavailable."}))
	quit(0 if errors.is_empty() else 1)
