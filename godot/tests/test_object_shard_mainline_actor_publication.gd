extends SceneTree

# Compound integration witness: ordinary configured actors, a collapsing native
# structure, segmented Main-owned Rapier, and accepted full material publication.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
var f: RefCounted
var evidence: Dictionary = {}
var observing: bool = false
var samples: int = 0
var invalid_actor_frames: int = 0
var actor_steps: Dictionary = {}
var material_serials: Dictionary = {}
var initial_actor_count: int = 0
var examples: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _observe() -> void:
	if not observing or f.host == null or f.host.physical_actor_session == null: return
	var resolved: Dictionary = f.host.workbench_presentation_frame if DisplayServer.get_name()!="headless" \
		else f.host._resolve_workbench_presentation_frame(f.host.workbench_display_frame())
	var receipt: Dictionary = resolved.get("physical_frame",{})
	var members: int = f.host.rapier_bridge._members.size()
	samples += 1
	var good: bool = resolved.get("valid",false) and resolved.get("actor_authority")=="completed_physics" \
		and receipt.get("world_generation",-1)==f.host.last_uploaded_world_generation \
		and f.host.workbench_physical_frame_owned(receipt) and receipt.get("instances",{}).size()==members \
		and resolved.get("poses",{}).size()==members and members==initial_actor_count
	if not good:
		invalid_actor_frames += 1
		if examples.size()<8:
			examples.append({"actor_tick":f.host.physical_actor_session.tick,"manual_steps":f.host.rapier_bridge.manual_step_count(),
				"phase":f.runtime().phase,"reason":resolved.get("reason"),"poses":resolved.get("poses",{}).size(),
				"members":members,"physical_frame":receipt})
	else:
		actor_steps[int(receipt.step)] = true
	material_serials[int(f.host.last_uploaded_render_snapshot_serial)] = true

func _run() -> void:
	f = Fixture.new(self)
	if not await f.open("tower"): await _finish(); return
	var runner_id: int = int(f.bench.applied.next_id)
	if not f.expect(f.bench.place("runner",Vector2(342,420)),"ordinary Actor Compose places a ground actor beside the tower") \
		or not await f.until(f.installed,"actor and native owner are installed"):
		await _finish(); return
	if not f.play() or not await f.until(func(): return f.runtime().owns_terrain(),"M4 attaches to the actor's actual native World") \
		or not await f.pause():
		await _finish(); return
	initial_actor_count = f.host.rapier_bridge._members.size()
	f.expect(initial_actor_count>0 and not f.bench.actor_observation(runner_id).is_empty(),"actor has real mounted physical members")
	f.expect(f.host.workbench_actor_authority()=="physical_owner","accepted ordinary actor presentation authority is retained")
	var before: Dictionary = f.diagnostics().duplicate(true)
	var before_actor_tick: int = f.host.physical_actor_session.tick
	var worker_id: int = f.host.simulation_worker.get_instance_id()
	var world_id: int = int(before.native_instance_id)
	var wood: int = f.material_count(7)
	var brick: int = f.material_count(43)
	evidence.before = {"actor_tick":before_actor_tick,"native":before,"material_publication":f.host.material_publication_status()}
	if not await f.cut_supports("tower",2): await _finish(); return
	observing = true
	process_frame.connect(_observe)
	if not f.play() or not await f.until(func(): return f.body_count()>0,"tower detaches beside the active actor") \
		or not await f.advance(90,"actor, structural bodies and native material advance together"):
		await _finish(); return
	if not await f.pause(): await _finish(); return
	observing = false
	if DisplayServer.get_name()!="headless":
		await f.until(func(): return f.host.workbench_presentation_frame.get("physical_frame",{}).get("step",-1) \
			==f.host.physical_actor_session.tick,"actual submitted actor frame catches the drained physical interval")
	_observe_paused_oracle()
	f.expect(samples>5 and actor_steps.size()>2,"several actual completed actor frames were observed during collapse")
	f.expect(invalid_actor_frames==0,"no observed actor frame disappears or borrows structural material authority / "+str(examples))
	f.expect(material_serials.size()>2,"actual full material publication continues during the structural collapse")
	f.expect(f.host.physical_actor_session.tick>before_actor_tick \
		and int(f.diagnostics().physical_intervals)>int(before.physical_intervals),"both logical actor and structural interval clocks advance")
	f.expect(f.host.simulation_worker.get_instance_id()==worker_id and int(f.diagnostics().native_instance_id)==world_id,
		"actor and structure retain one original native World and one worker")
	f.expect(f.material_count(7)==wood and f.material_count(43)==brick,
		"collapse beside actors preserves exact Wood and Brick quantities across terrain and bodies")
	await f.validate_quantity_ledger()
	f.validate_physics()
	evidence.after = {"actor_tick":f.host.physical_actor_session.tick,"native":f.diagnostics(),
		"material_publication":f.host.material_publication_status()}
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var output: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
		if not output.is_empty():
			DirAccess.make_dir_recursive_absolute(output)
			f.expect(root.get_texture().get_image().save_png(output.path_join("actor-collapse.png"))==OK,
				"actual rendered combined actor and structural view retained")
	await _finish()

func _observe_paused_oracle() -> void:
	var resolved: Dictionary = f.host.workbench_presentation_frame if DisplayServer.get_name()!="headless" \
		else f.host._resolve_workbench_presentation_frame(f.host.workbench_display_frame())
	var receipt: Dictionary = resolved.get("physical_frame",{})
	f.expect(resolved.get("valid",false) and f.host.workbench_physical_frame_owned(receipt),
		"paused actor presentation belongs to the actual completed owner")
	for slot: int in range(f.host.rapier_bridge._members.size()):
		var rid: RID = f.host.rapier_bridge._body_rids[slot]
		var actual: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var member: Dictionary = f.host.rapier_bridge._members[slot]
		var row: Dictionary = receipt.get("instances",{}).get(member.instance_id,{})
		f.expect(row.get("rid")==rid.get_id() and row.get("generation")==member.generation \
			and row.get("pose") is Transform2D and Transform2D(row.pose).is_equal_approx(actual),
			"accepted paused actor pose equals independent real Rapier RID readback")
		if DisplayServer.get_name()!="headless" and resolved.get("poses",{}).has(slot):
			var position: Vector2 = Transform2D(resolved.poses[slot]).origin
			# Picking consumes the same accepted frame used for rendering.
			var hit: Dictionary = f.bench.presented_part_at(position,0.0)
			f.expect(not hit.is_empty(),"a rendered actor part remains pickable beside detached structural material")
	evidence.paused_actor_receipt = receipt
	evidence.actor_observation_scope = "actual submitted frame and picking" if DisplayServer.get_name()!="headless" else "resolved geometry only; renderer and picking not observed"

func _finish() -> void:
	observing = false
	if process_frame.is_connected(_observe): process_frame.disconnect(_observe)
	if f != null and f.host != null:
		f.validate_display()
		evidence.display_coherence = f.display_witness()
		evidence.inventory_witnesses = f.inventory_witnesses
		await f.close()
	evidence.actor_observations = {"samples":samples,"invalid_frames":invalid_actor_frames,
		"distinct_completed_steps":actor_steps.size(),"distinct_material_publications":material_serials.size(),"examples":examples}
	print(JSON.stringify({"schema":"objectshard-mainline-actor-publication-v1","checks":f.checks,
		"failures":f.failures,"evidence":evidence,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scope":"actual ordinary actor/structure/native publication integration; renderer callbacks are not physical monitor acceptance"}))
	quit(0 if f.failures.is_empty() else 1)
