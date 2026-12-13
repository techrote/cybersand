extends "res://tests/test_workbench_actor_composition.gd"

# Actual ordinary Main/Workbench replacement with one real retained terrain RID.
# Only the per-resource release seam refuses; every original bridge field and
# physics RID survives the test-script substitution unchanged.
class RefusedTerrainBridge extends "res://scripts/workbench_physics_bridge.gd":
	var refused_body_id: int = 0
	var refusal_enabled: bool = false
	func _release_terrain_resource(rid: RID, kind: String) -> bool:
		if refusal_enabled and kind == "body" and rid.get_id() == refused_body_id:
			return false
		return super._release_terrain_resource(rid,kind)

const Prepared = preload("res://scripts/prepared_physical_session.gd")

var retirement_receipts: Array[Dictionary] = []
var retained_bridge: RefCounted
var old_world: WeakRef
var old_view_id: int = 0
var old_session_id: int = 0
var raw_body: RID

func install_release_refusal(value: RefCounted) -> void:
	var before: Dictionary = value.terrain_resource_accounting()
	var stored: Dictionary = {}
	for property: Dictionary in value.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			stored[property.name] = value.get(property.name)
	var original_id: int = value.get_instance_id()
	value.set_script(RefusedTerrainBridge)
	for key: String in stored: value.set(key,stored[key])
	check(value.get_instance_id() == original_id and value.terrain_resource_accounting() == before,
		"fault seam preserves exact existing bridge resource ownership")
	raw_body = value._hard_surface_body
	check(raw_body.is_valid(),"actual default terrain body exists before refusal")
	value.refused_body_id = raw_body.get_id()
	value.refusal_enabled = true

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
	check(ui.load_mixed_actor_workshop(),"ordinary mixed actor workshop requested")
	if not await until(func() -> bool: return installed() and host.physical_actor_session != null,"native and physical owners admitted"):
		await finish();return
	await exercise_pending_candidates()
	retained_bridge = host.physical_actor_session.bridge
	check(retained_bridge.production_owner_active() == OS.get_cmdline_user_args().has("--rapier-production-owned"),
		"ordinary requested ownership route active")
	check(host._accepted_physical_candidate != null,"ordinary prepared physical owner available")
	old_world = weakref(host._accepted_physical_candidate.viewport.world_2d)
	old_view_id = host._accepted_physical_candidate.viewport.get_instance_id()
	old_session_id = host.physical_actor_session.get_instance_id()
	install_release_refusal(retained_bridge)
	var old_bridge_id: int = retained_bridge.get_instance_id()
	check(ui.load_mixed_actor_workshop(),"replacement requested with independent old-resource refusal")
	if await until(func() -> bool: return installed() and host.physical_actor_session != null \
		and host.physical_actor_session.bridge.get_instance_id() != old_bridge_id,"replacement owner activated"):
		await process_frame
		await process_frame
		var pending: Dictionary = retained_bridge.terrain_resource_accounting()
		retirement_receipts.append(pending)
		check(not retained_bridge.is_initialized() and pending.unreleased.size() == 1,
			"old authority closes while exactly the refused terrain RID remains")
		check(not is_instance_id_valid(old_view_id) and not is_instance_id_valid(old_session_id),
			"unrelated old viewport/session nodes retire independently")
		check(old_world.get_ref() != null,"exact old World2D remains owned until its dependent raw body retires")
		if old_world.get_ref() != null:
			check(PhysicsServer2D.body_get_space(raw_body) == old_world.get_ref().space,
				"actual refused raw body still belongs to its live retained space")
		check(host.has_method("physics_retirement_rows"),"ordinary Main exposes strict pending retirement rows")
		if host.has_method("physics_retirement_rows"):
			check(not host.physics_retirement_rows().is_empty(),"ordinary host retains explicit resource custody")
		retained_bridge.refusal_enabled = false
		if host.has_method("physics_retirement_rows"):
			await until(func() -> bool: return retained_bridge.terrain_resource_accounting().unreleased.is_empty(),
				"existing Main process retries old resource retirement")
		else:
			# Keep the pre-fix control's pending RID releasable. Its resulting
			# backend diagnostic is retained, never hidden from qualification.
			retained_bridge.shutdown()
		var final: Dictionary = retained_bridge.terrain_resource_accounting()
		retirement_receipts.append(final)
		check(final.unreleased.is_empty() and final.created_bodies == final.released_bodies
			and final.created_shapes == final.released_shapes and final.registered_bodies == 0
			and final.registered_shapes == 0,"old raw-resource final rows close exactly after actual retry")
		check(old_world.get_ref() == null,"completed resource retirement releases the retained World2D")
		check(host.physical_actor_session.active() and host._production_physics_fault.is_empty(),
			"new ordinary owner remains usable throughout independent old cleanup")
	await finish()

func exercise_pending_candidates() -> void:
	# Use the actual Main cleanup entry point and actual provisional owner.
	# These candidates never request native admission or replace the live World.
	for cycle: int in range(3):
		var active_session: CyberPhysicalActorSession = host.physical_actor_session
		var active_bridge: RefCounted = active_session.bridge
		var active_steps: int = active_bridge.manual_step_count()
		var active_epoch: int = host._body_owner_epoch()
		var candidate := Prepared.new()
		if not check(candidate.prepare(host,active_session._definitions.duplicate(true),active_epoch+1),
			"real pending candidate prepares in private World cycle %d" % cycle):
			candidate.close()
			return
		var pending_bridge: RefCounted = candidate.physics_bridge()
		var pending_world: WeakRef = weakref(candidate.viewport.world_2d)
		var view_id: int = candidate.viewport.get_instance_id()
		var session_id: int = candidate.session.get_instance_id()
		var steps: int = pending_bridge.manual_step_count()
		install_release_refusal(pending_bridge)
		var pending_body: RID = raw_body
		host._pending_physical_candidate = candidate
		host._close_pending_physical_candidate()
		check(host._pending_physical_candidate == null and not is_instance_id_valid(view_id)
			and not is_instance_id_valid(session_id),"pending rejection independently retires candidate scene nodes")
		var pending: Dictionary = pending_bridge.terrain_resource_accounting()
		check(not pending_bridge.is_initialized() and pending.unreleased.size() == 1,
			"pending rejection closes authority while preserving its actual refused RID")
		check(pending_world.get_ref() != null
			and PhysicsServer2D.body_get_space(pending_body) == pending_world.get_ref().space,
			"pending rejection preserves dependent raw-body World lifetime")
		var found := false
		for row: Dictionary in host.physics_retirement_rows():
			if int(row.owner_id) == pending_bridge.get_instance_id():
				found = not row.complete and row.terrain_rids == 1 and row.retained_worlds == 1
		check(found,"Main accounts exact custody for rejected pending candidate")
		check(host.physical_actor_session == active_session and host._body_owner_epoch() == active_epoch
			and active_session.active() and active_bridge.manual_step_count() == active_steps,
			"rejecting pending ownership preserves existing playable owner without hidden step")
		await process_frame
		await process_frame
		check(pending_world.get_ref() != null and pending_bridge.manual_step_count() == steps,
			"ordinary retry retains pending World without integrating rejected candidate")
		pending_bridge.refusal_enabled = false
		for attempt: int in range(8):
			if pending_bridge.terrain_resource_accounting().unreleased.is_empty(): break
			await process_frame
		var final: Dictionary = pending_bridge.terrain_resource_accounting()
		check(final.unreleased.is_empty() and final.created_bodies == final.released_bodies
			and final.created_shapes == final.released_shapes and final.registered_bodies == 0
			and final.registered_shapes == 0,"rejected candidate final raw-resource rows close exactly")
		check(pending_world.get_ref() == null,"rejected candidate World retires only after last raw RID")
		check(host.physics_retirement_rows().is_empty(),"completed rejected candidate leaves no host custody")
		check(host.physical_actor_session == active_session and active_session.active()
			and host._production_physics_fault.is_empty(),"pending cleanup leaves existing owner usable")
		retirement_receipts.append({"kind":"pending_candidate","cycle":cycle,"pending":pending,"final":final})

func finish() -> void:
	var capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	if not capture.is_empty() and DisplayServer.get_name() != "headless" and host != null:
		await process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(capture)
		check(root.get_texture().get_image().save_png(capture.path_join("ordinary-workbench.png")) == OK,
			"ordinary application review image written")
	if retained_bridge != null:
		retained_bridge.refusal_enabled = false
		retained_bridge.shutdown()
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all actual leases retire at application shutdown")
	print("RAPIER_APPLICATION_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"receipts":retirement_receipts,"scope":"actual ordinary Main native/physical replacement and shutdown"}))
	quit(0 if failures.is_empty() else 1)
