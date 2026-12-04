extends SceneTree
## Actual-engine component qualification. The separate Workbench test owns UI gates.
const Salva = preload("res://scripts/workbench_salva_session.gd")
const Owned = preload("res://scripts/rapier_owned_session.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Rig = preload("res://scripts/physical_actor_rig.gd")
var failures: Array[String] = []
var checks := 0
var records: Array[Dictionary] = []
var native: Object
var viewport: SubViewport
var board: Node2D
var owner: CyberRapierOwnedSession
var fluid: RefCounted
var generation := 0
var revision := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WORKBENCH_SALVA_SESSION: " + label)
	return value

func fresh() -> void:
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"extent":Vector2i(512,512),"workbench":true,"workers":1}), "real native world")
	generation = native.get_liquid_policy_session_generation()
	check(native.diagnostic_fill_rect(Vector2i(0,440), Vector2i(512,12), 1), "native floor authored")
	check(native.diagnostic_fill_rect(Vector2i(20,20), Vector2i(12,420), 1), "native left wall authored")
	check(native.diagnostic_fill_rect(Vector2i(480,20), Vector2i(12,420), 1), "native right wall authored")
	viewport = SubViewport.new()
	viewport.world_2d = Salva.create_world(4.0)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	board = Node2D.new()
	viewport.add_child(board)
	owner = Owned.new()
	var empty: Array[RigidBody2D] = []
	check(owner.initialize_cohort(viewport.world_2d.space, empty, PackedVector2Array(), PackedInt64Array()) == OK, "actual empty owned cohort")
	fluid = Salva.new()
	fluid.mechanical_segments = int(OS.get_environment("SALVA_TEST_SEGMENTS")) if OS.has_environment("SALVA_TEST_SEGMENTS") else fluid.mechanical_segments
	check(fluid.bind(board, owner, generation, Vector2i(512,512), 4.0).accepted, "same-world particle admission")
	check(fluid.set_enabled(true).accepted, "Salva enabled")
	install_terrain()

func install_terrain() -> void:
	var chunks: PackedInt32Array = native.get_hard_surface_chunk_rectangles()
	check(owner.queue_hard_surface_chunk_snapshot(chunks), "native chunk geometry queued")
	while owner.pending_hard_surface_chunks() > 0:
		owner.process_hard_surface_collider_budget(128, 100000)
	revision += 1
	check(owner.hard_surface_install_failure().is_empty(), "native geometry installed")

func advance(count: int) -> bool:
	for _index: int in range(count):
		var before: Dictionary = fluid.telemetry()
		var backend_before: int = owner.solver_segment_count()
		var required: int = fluid.mechanical_segments if int(before.count) > 0 else 1
		if not check(fluid.before_step(generation, revision).accepted, "fluid prepared on existing owner"): return false
		if not check(owner.advance().accepted, "exactly one owned mechanical step"): return false
		if not check(fluid.after_step(generation).accepted, "completed fluid population observed"): return false
		check(owner.solver_segment_count()-backend_before == required, "explicit actual solver segment count")
		check(absf(float(fluid.telemetry().advanced_seconds)-float(before.advanced_seconds)-owner.fixed_delta()) < 0.0000001,
			"subdivision preserves actual interval duration")
		check(native.simulation_tick(), "actual native world continues between fluid intervals")
	return true

func close_fixture() -> void:
	fluid.shutdown("qualification_world_replacement")
	owner.shutdown()
	check(owner.terrain_resource_accounting().get("unreleased",[]).is_empty(), "terrain lifetime released")
	viewport.free()
	fluid = null
	owner = null
	native = null

func gravity_retirement_handoff() -> void:
	fresh()
	check(not fluid.snapshot().fluid_allocated, "zero particle mode has no fluid pipeline population")
	var points := PackedVector2Array()
	for y: int in range(8):
		for x: int in range(8): points.append(Vector2(100+x*8,80+y*8))
	var added: Dictionary = fluid.admit(points)
	check(added.accepted and added.admitted == 64, "64 real particles authored")
	check(not fluid.set_enabled(false).accepted, "live quantity prevents silent disable")
	var start: PackedVector2Array = fluid.snapshot().positions
	check(advance(30), "gravity evolution")
	var end: PackedVector2Array = fluid.snapshot().positions
	var start_y := 0.0
	var end_y := 0.0
	for p: Vector2 in start: start_y += p.y
	for p: Vector2 in end: end_y += p.y
	check(end_y > start_y + 64.0 * 10.0, "gravity moves actual particles downward")
	var retiring: Dictionary = fluid.erase_indices(PackedInt32Array([0,1,2]), fluid.snapshot().population_revision)
	check(retiring.accepted, "retirement submitted")
	check(fluid.snapshot().count == 64 and fluid.snapshot().pending_retire == 3, "request is still particle owned")
	check(not fluid.admit(PackedVector2Array([Vector2(300,80)])).accepted, "mutation locked during deferred retirement")
	check(not fluid.take_handoff().accepted, "pending retirement blocks owner handoff")
	check(not fluid.retirement_receipt(retiring.retirement.ticket).completed, "no early retirement credit")
	check(advance(1), "deferred retirement step")
	check(fluid.retirement_receipt(retiring.retirement.ticket).completed and fluid.snapshot().count == 61, "retirement acknowledged from backend count")
	var pre: Dictionary = fluid.snapshot()
	check(fluid.take_handoff().accepted, "particle handoff holds values before owner replacement")
	check(fluid.has_owned_liquid() and fluid.snapshot().handoff_particles == 61, "handoff remains authoritative material")
	owner.shutdown()
	viewport.free()
	viewport = SubViewport.new()
	viewport.world_2d = Salva.create_world(4.0)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	board = Node2D.new()
	viewport.add_child(board)
	owner = Owned.new()
	var empty: Array[RigidBody2D] = []
	check(owner.initialize_cohort(viewport.world_2d.space, empty, PackedVector2Array(), PackedInt64Array()) == OK, "replacement owner")
	check(fluid.bind(board, owner, generation, Vector2i(512,512),4.0).accepted, "handoff rebind")
	check(fluid.set_enabled(true).accepted and fluid.restore_handoff().accepted, "handoff physically restored")
	var post: Dictionary = fluid.snapshot()
	check(post.positions == pre.positions and post.created == pre.created and post.removed == pre.removed \
		and post.advanced_seconds == pre.advanced_seconds, "handoff preserves positions quantity and actual advanced time")
	install_terrain()
	check(advance(1), "restored particles continue")
	var cleared: Dictionary = fluid.clear()
	check(cleared.accepted and advance(1), "clear acknowledged by subsequent step")
	check(not fluid.has_owned_liquid() and not fluid.snapshot().fluid_allocated, "empty fluid retires completely")
	check(owner.requested_solver_segments() == 1, "zero-fluid interval restores ordinary single solver invocation")
	check(fluid.set_enabled(false).accepted, "ordinary mode available after retirement")
	records.append({"case":"gravity_retirement_handoff","initial_particles":64,"retired":3,
		"gravity_displacement":(end_y-start_y)/64.0,"snapshot":fluid.snapshot()})
	close_fixture()

func native_terrain_replacement() -> void:
	fresh()
	check(native.diagnostic_fill_rect(Vector2i(60,260),Vector2i(300,12),1), "real native shelf authored")
	check(native.diagnostic_fill_rect(Vector2i(60,40),Vector2i(12,220),1), "reservoir left side authored")
	check(native.diagnostic_fill_rect(Vector2i(348,40),Vector2i(12,220),1), "reservoir right side authored")
	install_terrain()
	var points := PackedVector2Array()
	for y: int in range(8):
		for x: int in range(8): points.append(Vector2(140+x*8,130+y*8))
	check(fluid.admit(points).get("admitted",0) == 64, "shelf fluid authored")
	check(advance(120), "reservoir settles over native geometry")
	var held: PackedVector2Array = fluid.snapshot().positions
	var held_max_y := -INF
	var held_mean_y := 0.0
	for point: Vector2 in held:
		held_max_y = maxf(held_max_y,point.y)
		held_mean_y += point.y/float(held.size())
	check(held.size() == 64 and held_max_y < 270.0, "native shelf retains all particles")
	var previous_revision := revision
	check(native.diagnostic_fill_rect(Vector2i(60,260),Vector2i(300,12),0), "ordinary native terrain removal")
	install_terrain()
	check(revision > previous_revision, "removed terrain commits a newer collision revision")
	check(advance(90), "liquid responds after committed native removal")
	var released: PackedVector2Array = fluid.snapshot().positions
	var below := 0
	var released_mean_y := 0.0
	for point: Vector2 in released:
		if point.y > 290.0: below += 1
		released_mean_y += point.y/float(released.size())
	check(released.size() == 64 and below >= 60, "native terrain edit releases conserved liquid")
	check(released_mean_y > held_mean_y+100.0, "removed native boundary no longer confines particles")
	records.append({"case":"native_terrain_replacement","held_max_y":held_max_y,
		"held_mean_y":held_mean_y,"released_mean_y":released_mean_y,"below_removed_shelf":below,
		"population":released.size(),"terrain_revision_before":previous_revision,
		"terrain_revision_after":revision,"native_ticks":210,"segments_per_interval":fluid.mechanical_segments})
	close_fixture()

func rotor(wet: bool) -> Dictionary:
	fresh()
	fluid.density = 1000.0
	var rig := Rig.new()
	board.add_child(rig)
	var definition: Dictionary = Catalog.definition("salva_waterwheel")
	var options := {"response":"LA","budget":20.0,"mass_multiplier":1.0,"inertia_multiplier":1.0}
	check(rig.configure(definition,Vector2(270,300),0,1,-1,options,true) == OK, "ordinary catalogue waterwheel configured")
	var body: RigidBody2D = rig.bodies()[0]
	var roster: Dictionary = owner.roster_status()
	var members: Array[Dictionary] = [{"logical_id":1,"node":body,"size":Vector2(72,72),"geometry_revision":0}]
	var reconciled: Dictionary = owner.reconcile_members(owner.generation(),roster.roster_revision,members)
	check(reconciled.accepted,"waterwheel enters same mechanical cohort")
	if wet:
		var points := PackedVector2Array()
		for y: int in range(12):
			for x: int in range(4): points.append(Vector2(282+x*8,110+y*8))
		var receipt: Dictionary = fluid.admit(points)
		check(receipt.accepted and receipt.admitted==48,"off-center falling liquid")
	var maximum := 0.0
	for _index: int in range(120):
		if not advance(1): break
		maximum = maxf(maximum,absf(float(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))))
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var result := {"case":"wet_rotor" if wet else "dry_rotor","peak_omega":maximum,
		"angle":pose.get_rotation(),"center_error":pose.origin.distance_to(Vector2(270,300)),"steps":owner.manual_step_count(),
		"backend_segments":owner.solver_segment_count(),"advanced_seconds":fluid.telemetry().advanced_seconds}
	records.append(result)
	fluid.shutdown("qualification_end")
	owner.shutdown()
	rig.close()
	viewport.free()
	fluid = null
	owner = null
	native = null
	return result

func run() -> void:
	gravity_retirement_handoff()
	native_terrain_replacement()
	var dry: Dictionary = rotor(false)
	var wet: Dictionary = rotor(true)
	check(dry.peak_omega < 0.001, "passive dry wheel has no invisible drive")
	check(wet.peak_omega > 0.1 and wet.peak_omega > dry.peak_omega + 0.1, "actual shared-space fluid drives rotation")
	check(wet.center_error < 2.0, "fixed wheel support remains bounded")
	print("WORKBENCH_SALVA_SESSION ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"Actual native terrain and same-space service; Workbench UI qualified separately"}))
	quit(0 if failures.is_empty() else 1)
