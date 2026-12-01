extends SceneTree
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const LabEquipment = preload("res://scripts/machinery_lab/equipment.gd")
const Telemetry = preload("res://scripts/machinery_lab/telemetry.gd")
const BaseEquipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0
var winch_ownership: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for kind: String in ["excavator", "bulldozer", "crane", "recovery"]:
		await run_machine(kind)
	await refused_receipt_stops_before_tick()
	await winch_refresh_overflow_releases_prior_target()
	await earlier_hook_claim_revokes_later_winch_force()
	check(rows.size() == 4, "all four native machinery owners exercised")
	check(semantic_ticks >= 960, "all expected coupled semantic steps completed")
	check(winch_ownership.size() == 2 and winch_ownership.has("overflow") and winch_ownership.has("serialized_claim"),
		"reachable overflow and ordered ownership witnesses completed")
	print("MACHINERY_RUNTIME " + JSON.stringify({"checks": checks, "failures": failures,
		"rows": rows, "semantic_ticks": semantic_ticks, "wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"winch_ownership": winch_ownership,
		"owner_physically_qualified": false}))
	quit(0 if failures.is_empty() else 1)

func run_machine(kind: String) -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	var model: String = str({"excavator": "excavator", "bulldozer": "terraformer", "crane": "atlas", "recovery": "proteus"}[kind])
	check(runtime.configure({"vehicle": model, "architecture": "sampled", "environment": "articulation", "extent": Vector2i(512,512), "workers": 1}), kind + ": native owner admitted")
	if not runtime.active():
		runtime.free()
		return
	check(runtime.equipment.get_script() == LabEquipment, kind + ": lab equipment factory used")
	var epoch: int = runtime.machinery_generation
	var telemetry = Telemetry.new()
	for tick: int in range(180):
		var prior: int = runtime.tick
		var observed: Dictionary = runtime.step({"brake": true, "outriggers": tick == 40}, true)
		if runtime.failed or runtime.tick != prior + 1:
			check(false, kind + ": native/rigid transaction: " + runtime.last_error)
			break
		semantic_ticks += 1
		check(telemetry.record(float(observed.step_ms), float(observed.physics_ms), runtime._bodies,
			int(observed.equipment.joint_count)), kind + ": finite physics observation")
	runtime.set_paused(true)
	var saved: Dictionary = runtime.capture_state()
	check(bool(saved.get("ok", false)), kind + ": continuation captured")
	var before_tick: int = runtime.tick
	var restored: bool = runtime.restore_state(saved)
	check(restored, kind + ": fresh owner reconstructs: " + runtime.last_error)
	check(runtime.equipment.get_script() == LabEquipment, kind + ": continuation preserves lab equipment subtype")
	check(runtime.machinery_generation != epoch and runtime.tick == before_tick, kind + ": fresh World epoch and retained semantic clock")
	check(not bool(runtime.equipment.refresh_observation().tether.active), kind + ": no stale live tether after reconstruction")
	for tick: int in range(60 if restored else 0):
		var prior: int = runtime.tick
		runtime.step({}, true)
		if runtime.failed or runtime.tick != prior + 1:
			check(false, kind + ": reconstructed native/rigid progression: " + runtime.last_error)
			break
		semantic_ticks += 1
	var body_ids: Array[int] = []
	for body: RigidBody2D in runtime._bodies: body_ids.append(body.get_instance_id())
	rows.append({"kind": kind, "tick": runtime.tick, "telemetry": telemetry.summary(),
		"equipment": runtime.equipment.refresh_observation(), "native_generation": runtime.machinery_generation})
	runtime.close()
	check(not runtime.active() and runtime._bodies.is_empty(), kind + ": bridge and owner lists retired")
	runtime.free()
	await process_frame
	for id: int in body_ids: check(not is_instance_id_valid(id), kind + ": physical body retired")

func winch_refresh_overflow_releases_prior_target() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"atlas", "environment":"articulation",
		"extent":Vector2i(2048,512), "workers":1}), "ownership overflow: native World admitted")
	if not runtime.active():
		await retire_ownership_fixture(runtime)
		return
	# Legal fleet and object authoring creates every endpoint. No fake target
	# registry, altered target limit or synthetic tether is used in this witness.
	var models: Array[String] = ["proteus", "proteus", "proteus"]
	var positions: Array[Vector2] = [Vector2(270,310), Vector2(600,270), Vector2(940,270)]
	for index: int in range(models.size()):
		var added: bool = runtime.spawn_vehicle(Definitions.entry(models[index], "sampled"), positions[index])
		check(added, "ownership overflow: legal fleet member %d admitted" % index)
		if not added:
			await retire_ownership_fixture(runtime)
			return
	for index: int in range(3): runtime.step({"brake":true}, true)
	check(not runtime.failed, "ownership overflow: actual native/rigid setup advances")
	if runtime.failed:
		await retire_ownership_fixture(runtime)
		return
	var crane: Node2D = runtime.fleet[0].equipment
	var hook: RigidBody2D = crane.bodies()[crane._bucket_index]
	var added_load: bool = runtime.spawn_object("crate", BaseEquipment._pose(hook).origin + Vector2.DOWN * 11.0)
	check(added_load, "ownership overflow: independent crate authored below real hook")
	if not added_load:
		await retire_ownership_fixture(runtime)
		return
	runtime.step({}, true)
	check(not runtime.failed, "ownership overflow: payload enters actual physics space")
	if runtime.failed:
		await retire_ownership_fixture(runtime)
		return
	var load_body: RigidBody2D = runtime.objects.bodies()[0]
	var source: Node2D = runtime.fleet[1].equipment
	check(runtime.select_vehicle(1), "ownership overflow: winch owner selected")
	runtime._refresh_grapple_targets()
	var aim: Vector2 = BaseEquipment._pose(load_body).origin - source._tether_origin()
	var attached: bool = source.attach_tether(aim, true)
	check(attached and source._tether.target_ref != null
		and source._tether.target_ref.get_ref() == load_body, "ownership overflow: real ray attaches admitted crate")
	if not attached:
		await retire_ownership_fixture(runtime)
		return
	var peak_before: float = 0.0
	for index: int in range(4):
		runtime.step({"reel":1.0, "brake":true}, true)
		peak_before = maxf(peak_before, float(source.refresh_observation().tether.get("tension",0.0)))
	check(not runtime.failed and peak_before > 0.0, "ownership overflow: admitted tether performs bounded real work")
	var prior_admissions: int = int(source.refresh_observation().recovery.admitted_dynamic_targets)
	check(prior_admissions > 0 and prior_admissions <= source.MAX_WINCH_TARGETS,
		"ownership overflow: prior admissions fit the unchanged cap")
	var hooked: bool = crane.attach_grapple()
	check(hooked and load_body in crane.attached_payload_bodies(), "ownership overflow: another owner acquires actual payload pin")
	if runtime.failed or not hooked:
		await retire_ownership_fixture(runtime)
		return
	# Ownership has changed since the preceding valid admission. Populate the
	# supported maximum without another force phase, then use the normal step.
	for index: int in range(15):
		var added: bool = runtime.spawn_object("crate", Vector2(700 + index * 40, 100))
		check(added, "ownership overflow: loose object %d admitted" % (index + 2))
		if not added:
			await retire_ownership_fixture(runtime)
			return
	var released: int = 0
	for member: Dictionary in runtime.fleet:
		var capacity: float = float(member.vehicle.definition.ballast_capacity)
		for index: int in range(4):
			var prepared: bool = member.vehicle.set_ballast(capacity)
			var dropped: bool = prepared and member.vehicle.release_ballast()
			check(prepared and dropped, "ownership overflow: legal physical ballast release")
			if not dropped:
				await retire_ownership_fixture(runtime)
				return
			released += 1
	var overflow_targets: int = runtime.objects.count() + released + runtime.fleet.size() - 1 - 1
	check(runtime.fleet.size() == 4 and runtime.objects.count() == 16 and released == 16,
		"ownership overflow: admitted fleet, object and released-mass limits reached")
	check(overflow_targets == 34 and overflow_targets > source.MAX_WINCH_TARGETS,
		"ownership overflow: even after excluding the held load, admissions exceed32")
	var before: int = runtime.tick
	var native_before: int = int(runtime.world.get_tick_index())
	runtime.step({"reel":1.0, "brake":true}, true)
	var observed: Dictionary = source.refresh_observation()
	check(not runtime.failed and runtime.tick == before + 1 and int(runtime.world.get_tick_index()) == native_before + 1,
		"ownership overflow: bounded refusal preserves normal native/rigid transaction")
	check(not bool(observed.tether.active) and str(observed.tether.reason) == "target_refresh_refused",
		"ownership overflow: prior live tether explicitly releases before reeling")
	check(int(observed.recovery.admitted_dynamic_targets) == 0 and not source._target_admitted(load_body),
		"ownership overflow: refused replacement clears stale ownership admissions")
	check(is_zero_approx(float(observed.tether.get("tension",0.0)))
		and is_zero_approx(float(observed.recovery.step.get("applied_tension",0.0))),
		"ownership overflow: no further winch force despite positive reel input")
	check(is_instance_valid(load_body) and load_body in crane.attached_payload_bodies(),
		"ownership overflow: release retains the other owner's body and actual hook")
	winch_ownership["overflow"] = {"case":"full_fleet_target_refresh_refusal", "fleet":runtime.fleet.size(),
		"loose_objects":runtime.objects.count(), "released_ballast":released, "eligible_before_cap":overflow_targets,
		"target_cap":source.MAX_WINCH_TARGETS, "previous_admissions":prior_admissions,
		"previous_peak_tension":peak_before, "post_refresh_tension":float(observed.tether.get("tension",0.0)),
		"post_refresh_admissions":int(observed.recovery.admitted_dynamic_targets),
		"reason":str(observed.tether.reason), "other_owner_hook_retained":load_body in crane.attached_payload_bodies(),
		"native_ticks":int(runtime.world.get_tick_index()), "registered_bodies":runtime._bodies.size()}
	await retire_ownership_fixture(runtime)

func earlier_hook_claim_revokes_later_winch_force() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"atlas", "environment":"articulation",
		"extent":Vector2i(512,512), "workers":1}), "ordered ownership: native crane owner admitted")
	if not runtime.active():
		await retire_ownership_fixture(runtime)
		return
	var added: bool = runtime.spawn_vehicle(Definitions.entry("proteus", "sampled"), Vector2(270,310))
	check(added, "ordered ownership: later fleet winch owner admitted")
	if not added:
		await retire_ownership_fixture(runtime)
		return
	for index: int in range(3): runtime.step({"brake":true}, true)
	var crane: Node2D = runtime.fleet[0].equipment
	var hook: RigidBody2D = crane.bodies()[crane._bucket_index]
	added = runtime.spawn_object("crate", BaseEquipment._pose(hook).origin + Vector2.DOWN * 11.0)
	check(added, "ordered ownership: independent payload below actual hook")
	if runtime.failed or not added:
		await retire_ownership_fixture(runtime)
		return
	runtime.step({}, true)
	var load_body: RigidBody2D = runtime.objects.bodies()[0]
	var source: Node2D = runtime.fleet[1].equipment
	check(runtime.select_vehicle(1), "ordered ownership: later winch selected for preparation")
	runtime._refresh_grapple_targets()
	var attached: bool = source.attach_tether(BaseEquipment._pose(load_body).origin - source._tether_origin(), true)
	check(attached and source._tether.target_ref != null
		and source._tether.target_ref.get_ref() == load_body, "ordered ownership: actual winch ray reaches loose payload")
	if not attached:
		await retire_ownership_fixture(runtime)
		return
	var peak_before: float = 0.0
	for index: int in range(4):
		runtime.step({"reel":1.0, "brake":true}, true)
		peak_before = maxf(peak_before, float(source.refresh_observation().tether.get("tension",0.0)))
	check(not runtime.failed and peak_before > 0.0 and source._target_admitted(load_body),
		"ordered ownership: previously valid tether applies positive force")
	check(crane.attached_payload_bodies().is_empty(), "ordered ownership: earlier crane has not yet claimed the load")
	if runtime.failed:
		await retire_ownership_fixture(runtime)
		return
	check(runtime.select_vehicle(0), "ordered ownership: earlier crane selected for real hook action")
	var before: int = runtime.tick
	var native_before: int = int(runtime.world.get_tick_index())
	# One ordinary transaction claims the load in member zero's advance and
	# subsequently visits the still-tensioned winch in member one. There is no
	# manual target refresh or direct hook call inside this decisive operation.
	runtime.step({"tool":true, "brake":true}, true)
	var observed: Dictionary = source.refresh_observation()
	check(not runtime.failed and runtime.tick == before + 1 and int(runtime.world.get_tick_index()) == native_before + 1,
		"ordered ownership: normal transaction completes once")
	check(load_body in crane.attached_payload_bodies(), "ordered ownership: earlier member acquires the actual hook pin")
	check(not bool(observed.tether.active) and str(observed.tether.reason) == "target_admission_withdrawn",
		"ordered ownership: new hook claim revokes later winch in the same transaction")
	check(not source._target_admitted(load_body)
		and is_zero_approx(float(observed.recovery.step.get("applied_tension",0.0))),
		"ordered ownership: cached admission cannot deliver a later same-step winch impulse")
	winch_ownership["serialized_claim"] = {"case":"earlier_hook_claim_revokes_later_winch", "fleet":runtime.fleet.size(),
		"claiming_member":0, "winching_member":1, "previous_peak_tension":peak_before,
		"post_claim_tension":float(observed.tether.get("tension",0.0)), "reason":str(observed.tether.reason),
		"native_ticks":int(runtime.world.get_tick_index()), "other_owner_hook_retained":load_body in crane.attached_payload_bodies()}
	await retire_ownership_fixture(runtime)

func retire_ownership_fixture(runtime: Node) -> void:
	var retired: Array[int] = []
	for body: RigidBody2D in runtime._bodies: retired.append(body.get_instance_id())
	runtime.close()
	runtime.free()
	await process_frame
	for id: int in retired: check(not is_instance_id_valid(id), "ownership overflow: actual body retired")

func refused_receipt_stops_before_tick() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"excavator","environment":"articulation","extent":Vector2i(512,512),"workers":1}), "receipt refusal fixture admitted")
	if not runtime.active():
		runtime.free()
		return
	var bucket: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
	check(runtime.paint(Vector2i(BaseEquipment._pose(bucket) * Vector2(3,5)),2,6), "refusal fixture has native material at the tool")
	# Corrupt only the consumer acknowledgement cursor. The next native command
	# remains real, but its receipt must be refused before another solver step.
	runtime.equipment._receipt_serial = 1000000
	var failed_before_clock: bool = false
	for index: int in range(12):
		var before: int = runtime.tick
		var native_before: int = int(runtime.world.get_tick_index())
		runtime.step({"tool":true},true)
		if runtime.failed:
			failed_before_clock = runtime.tick == before and int(runtime.world.get_tick_index()) == native_before
			break
	check(runtime.failed and failed_before_clock,"refused material receipt stops both clocks before sampling")
	check(runtime.last_error.contains("receipt refused"),"receipt refusal has an explicit fault reason")
	var stopped: int = runtime.tick
	runtime.step({},true)
	check(runtime.tick == stopped,"failed transaction cannot silently resume")
	runtime.close()
	runtime.free()
	await process_frame
