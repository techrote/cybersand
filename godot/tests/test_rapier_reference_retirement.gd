extends SceneTree

const Reference = preload("res://scripts/prepared_reference_body_session.gd")
const Trial = preload("res://scripts/prepared_trial_body_session.gd")

class RefusingBridge extends "res://scripts/rapier_physics_bridge.gd":
	var refused_body_id: int = 0
	var refusal_enabled := true
	func _release_terrain_resource(rid: RID, kind: String) -> bool:
		if refusal_enabled and kind == "body" and rid.get_id() == refused_body_id: return false
		return super._release_terrain_resource(rid,kind)

var checks := 0
var failures: Array[String] = []
var receipts: Array[Dictionary] = []
var templates: Array[RigidBody2D] = []
var template_graph: Node

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value: failures.append(label)
	return value

func prepared(kind: String, parent: Node) -> RefCounted:
	var candidate: RefCounted = Reference.new() if kind == "reference_body" else Trial.new()
	var ok := false
	if kind == "reference_body":
		ok = candidate.prepare_reference(parent,templates,Vector2(8,14))
	else:
		var state := PackedFloat32Array([1,160,176,0,8,14,0,0,0,templates[0].mass,0])
		ok = candidate.prepare_trial(parent,templates[0],"barrel",71,state)
	if not check(ok,"%s actual private owner prepares" % kind): return candidate
	check(candidate.session == null and candidate.physics_bridge().is_initialized(),
		"%s owns a real bridge without an articulated session" % kind)
	check(candidate.install_terrain(PackedInt32Array([1,3,11,0,240,320,8,400,240,16,8]))
		and candidate.prepare_terrain_budget(8,0),"%s installs actual terrain bodies and shapes" % kind)
	return candidate

func complete(rows: Dictionary) -> bool:
	return rows.unreleased.is_empty() and rows.registered_bodies == 0 and rows.registered_shapes == 0 \
		and rows.created_bodies == rows.released_bodies and rows.created_shapes == rows.released_shapes

func direct_close(kind: String, adopted: bool) -> void:
	var candidate: RefCounted = prepared(kind,root)
	if candidate.viewport == null: return
	for frame in range(2):
		await physics_frame
		check(candidate.verify_physics_frame(),"%s frozen readiness frame %d" % [kind,frame])
	check(candidate.ready(),"%s readiness preserves real frozen owner" % kind)
	if adopted: candidate.adopt()
	var bridge: RefCounted = candidate.physics_bridge()
	var retained_world: World2D = candidate.viewport.world_2d
	var world_witness: WeakRef = weakref(retained_world)
	var view_id: int = candidate.viewport.get_instance_id()
	var before: Dictionary = bridge.terrain_resource_accounting()
	check(before.registered_bodies >= 2 and before.registered_shapes == 2,
		"%s witness includes live raw terrain resources" % kind)
	var steps: int = bridge.manual_step_count()
	candidate.close()
	var after: Dictionary = bridge.terrain_resource_accounting()
	receipts.append({"kind":kind,"adopted":adopted,"before":before,"after":after})
	check(not bridge.is_initialized() and complete(after),
		"%s %s close retires the actual bridge before its World" % [kind,"adopted" if adopted else "pending"])
	check(not is_instance_id_valid(view_id) and candidate.viewport == null,
		"%s close releases private scene nodes" % kind)
	check(bridge.manual_step_count() == steps,"%s close performs no physical step" % kind)
	# The predecessor is cleaned while this test-owned World is still alive.
	# That cleanup never converts the failed close observation into a pass.
	bridge.shutdown()
	retained_world = null
	check(world_witness.get_ref() == null,"%s complete cleanup releases the last World reference" % kind)
	var retired: Dictionary = bridge.terrain_resource_accounting()
	candidate.close()
	check(bridge.terrain_resource_accounting() == retired,"%s repeated close is idempotent" % kind)
	if failures.is_empty() and adopted:
		var reopened: bool = candidate.prepare_reference(root,templates,Vector2(8,14)) if kind == "reference_body" \
			else candidate.prepare_trial(root,templates[0],"barrel",72,
				PackedFloat32Array([1,160,176,0,8,14,0,0,0,templates[0].mass,0]))
		check(reopened and candidate.install_terrain(PackedInt32Array([1,3,3]))
			and candidate.prepare_terrain_budget(8,0) and not candidate.ready(),
			"%s complete retirement permits fresh preparation without borrowing old readiness" % kind)
		for frame in range(2):
			await physics_frame
			check(candidate.verify_physics_frame() and candidate.ready() == (frame == 1),
				"%s fresh preparation observes both required physical frames" % kind)
		candidate.close()
		check(complete(bridge.terrain_resource_accounting()),"%s repeated preparation retires all new raw resources" % kind)

func inject_refusal(bridge: RefCounted) -> void:
	var saved := {}
	for property: Dictionary in bridge.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE: saved[property.name] = bridge.get(property.name)
	var before: Dictionary = bridge.terrain_resource_accounting()
	var refused: int = bridge._hard_surface_body.get_id()
	bridge.set_script(RefusingBridge)
	for key: String in saved: bridge.set(key,saved[key])
	bridge.refused_body_id = refused;bridge.refusal_enabled = true
	check(bridge.terrain_resource_accounting() == before,"refusal preserves all actual allocated bridge fields")

func main_custody(kind: String, route: String) -> void:
	# Use Main's real retirement methods without starting its worker or _ready.
	var host: Control = load("res://main.tscn").instantiate()
	var candidate: RefCounted = prepared(kind,root)
	if candidate.viewport == null: host.free();return
	var bridge: RefCounted = candidate.physics_bridge()
	var world_witness: WeakRef = weakref(candidate.viewport.world_2d)
	var view_id: int = candidate.viewport.get_instance_id()
	inject_refusal(bridge)
	if route == "pre_admission":
		host._retire_prepared_candidate(candidate)
	elif route == "pending":
		host._pending_physical_candidate = candidate
		host._close_pending_physical_candidate()
	else:
		host._accepted_reference_candidate = candidate
		host.rapier_bridge = bridge
		host._close_prepared_reference_bodies()
	var rows: Array[Dictionary] = host.physics_retirement_rows()
	check(rows.size() == 1 and not rows[0].complete and rows[0].terrain_rids == 1 and rows[0].retained_worlds == 1,
		"%s %s Main keeps exact refused raw resource and World custody" % [kind,route])
	check(not is_instance_id_valid(view_id) and world_witness.get_ref() != null,
		"%s refused raw resource outlives scene nodes with its exact World" % kind)
	if route == "adopted":
		check(host.rapier_bridge != bridge and not host.rapier_bridge.is_initialized(),
			"%s later application cannot reuse the retired bridge" % kind)
	candidate = null
	check(world_witness.get_ref() != null,"Main retains custody after provisional owner is dropped")
	bridge.refusal_enabled = false
	for custody: RefCounted in host._physics_retirements: custody.retry()
	check(complete(bridge.terrain_resource_accounting()) and world_witness.get_ref() == null,
		"%s exact retry completes release without a physical step" % kind)
	check(bridge.manual_step_count() == 0,"retirement retry never advances mechanics")
	receipts.append({"kind":kind,"route":route,"held":rows,"final":bridge.terrain_resource_accounting()})
	host.free()

func run() -> void:
	template_graph = load("res://main.tscn").instantiate()
	for name in ["TestBody1","TestBody2","TestBody3"]:
		templates.append(template_graph.get_node("RigidBodies/"+name))
	for kind in ["reference_body","trial_body"]:
		await direct_close(kind,false)
		await direct_close(kind,true)
	# Refusal controls require the ordinary close primitive to work first.
	if failures.is_empty():
		for kind in ["reference_body","trial_body"]:
			for route in ["pre_admission","pending","adopted"]: main_custody(kind,route)
	templates.clear();template_graph.free()
	await process_frame
	print("RAPIER_REFERENCE_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"receipts":receipts,"scope":"actual prepared reference/trial bridge retirement and Main raw-resource custody"}))
	quit(0 if failures.is_empty() else 1)
