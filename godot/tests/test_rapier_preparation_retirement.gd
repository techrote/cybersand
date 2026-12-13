extends "res://tests/test_workbench_actor_composition.gd"

class RefusedCaptureBridge extends "res://scripts/workbench_physics_bridge.gd":
	var refused_body_id: int = 0
	var refusal_enabled := true
	func pack_sample(drives: Array[bool]) -> Dictionary:
		if refusal_enabled: return {}
		return super.pack_sample(drives)
	func _release_terrain_resource(rid: RID, kind: String) -> bool:
		if refusal_enabled and kind == "body" and rid.get_id() == refused_body_id: return false
		return super._release_terrain_resource(rid,kind)

class RefusedPreparation extends "res://scripts/prepared_physical_session.gd":
	var failed_bridge: RefCounted
	var failed_world: WeakRef
	var failed_view_id := 0
	var failed_session_id := 0
	var failed_body: RID
	var field_preservation := false
	func _capture_frozen_pose() -> bool:
		failed_bridge = physics_bridge()
		failed_world = weakref(viewport.world_2d)
		failed_view_id = viewport.get_instance_id()
		failed_session_id = session.get_instance_id()
		failed_body = failed_bridge._hard_surface_body
		var before: Dictionary = failed_bridge.terrain_resource_accounting()
		var stored: Dictionary = {}
		for property: Dictionary in failed_bridge.get_property_list():
			if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				stored[property.name] = failed_bridge.get(property.name)
		failed_bridge.set_script(RefusedCaptureBridge)
		for key: String in stored: failed_bridge.set(key,stored[key])
		field_preservation = failed_bridge.terrain_resource_accounting() == before
		failed_bridge.refused_body_id = failed_body.get_id()
		failed_bridge.refusal_enabled = true
		# The ordinary capture method refuses its absent detached sample and
		# calls its real close() before prepare() returns to Main.
		return super._capture_frozen_pose()

var failed_candidate: RefCounted
var receipts: Array[Dictionary] = []

func make_refused_candidate() -> RefCounted:
	failed_candidate = RefusedPreparation.new()
	return failed_candidate

func run() -> void:
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		await finish();return
	ui = host.shared_workbench
	if not await until(installed,"initial native owner"):
		await finish();return
	check(ui.load_mixed_actor_workshop(),"ordinary mixed actor owner requested")
	if not await until(func() -> bool: return installed() and host.physical_actor_session != null,"initial physical owner admitted"):
		await finish();return
	var playable: CyberPhysicalActorSession = host.physical_actor_session
	var playable_id: int = playable.get_instance_id()
	var epoch: int = host._body_owner_epoch()
	var steps: int = playable.bridge.manual_step_count()
	host._prepared_physical_factory = make_refused_candidate
	check(not ui.load_mixed_actor_workshop(),"ordinary frozen-sample preparation refusal is reported")
	check(failed_candidate != null and failed_candidate.field_preservation,"capture refusal preserves actual allocated bridge before cleanup")
	check(failed_candidate.last_error == "Invalid provisional workbench hull samples","failure uses the real prepared-capture refusal branch")
	check(host._pending_physical_candidate == null,"failed preparation never becomes pending or admitted")
	check(host.physical_actor_session == playable and playable.active() and host._body_owner_epoch() == epoch
		and playable.bridge.manual_step_count() == steps,"failed preparation preserves existing playable World and performs no hidden step")
	check(not is_instance_id_valid(failed_candidate.failed_view_id) and not is_instance_id_valid(failed_candidate.failed_session_id),
		"failed preparation independently retires provisional scene nodes")
	var bridge: RefCounted = failed_candidate.failed_bridge
	var pending: Dictionary = bridge.terrain_resource_accounting()
	receipts.append(pending)
	check(not bridge.is_initialized() and pending.unreleased.size() == 1,"failed preparation preserves exact refused terrain resource")
	check(failed_candidate.failed_world.get_ref() != null,"failed pre-admission capture retains dependent World lifetime")
	var found := false
	for row: Dictionary in host.physics_retirement_rows():
		if int(row.owner_id) == bridge.get_instance_id():
			found = not row.complete and row.terrain_rids == 1 and row.retained_worlds == 1
	check(found,"Main retains failed preparation custody before local candidate is dropped")
	bridge.refusal_enabled = false
	for attempt: int in range(8):
		if bridge.terrain_resource_accounting().unreleased.is_empty(): break
		await process_frame
	var final: Dictionary = bridge.terrain_resource_accounting()
	receipts.append(final)
	check(final.unreleased.is_empty() and final.created_bodies == final.released_bodies
		and final.created_shapes == final.released_shapes and final.registered_bodies == 0
		and final.registered_shapes == 0,"existing Main process retires failed-preparation raw resources exactly")
	check(failed_candidate.failed_world.get_ref() == null,"last dependent resource retirement releases failed private World")
	check(host.physics_retirement_rows().is_empty(),"failed preparation leaves no completed custody in Main")
	# The uncorrected control is cleaned only after the failed final-row oracle.
	# Its backend diagnostic remains in that control's raw evidence.
	if not final.unreleased.is_empty(): bridge.shutdown()
	host._prepared_physical_factory = Callable()
	check(ui.load_mixed_actor_workshop(),"ordinary replacement can recover after refused preparation")
	await until(func() -> bool: return installed() and host.physical_actor_session != null \
		and host.physical_actor_session.get_instance_id() != playable_id,"fresh ordinary owner activates after refused preparation")
	check(host.physical_actor_session.active() and host._production_physics_fault.is_empty(),"recovered ordinary application remains usable")
	await finish()

func finish() -> void:
	if failed_candidate != null and failed_candidate.failed_bridge != null:
		failed_candidate.failed_bridge.refusal_enabled = false
		failed_candidate.failed_bridge.shutdown()
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all real leases retire after failed preparation and recovery")
	print("RAPIER_PREPARATION_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"receipts":receipts,"scope":"actual Main pre-admission capture refusal, resource custody, recovery"}))
	quit(0 if failures.is_empty() else 1)
