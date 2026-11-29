extends SceneTree

# Compound integration witness: ordinary configured actors, a collapsing native
# structure, segmented Main-owned Rapier, and accepted full material publication.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const SAND_RADIUS: int = 2
const SAND_CELLS_PER_STAMP: int = 13
# Halfway from the lowest authored stamp (y=80) to the tower scene floor (464).
# The first visible edit must show real material during its free fall.
const SAND_FLIGHT_CHECKPOINT_Y: int = 272
var f: RefCounted
var evidence: Dictionary = {}
var observing: bool = false
var samples: int = 0
var invalid_actor_frames: int = 0
var actor_steps: Dictionary = {}
var material_serials: Dictionary = {}
var initial_actor_count: int = 0
var examples: Array[Dictionary] = []
var material_timeline: Array[Dictionary] = []
var material_timeline_omitted: int = 0
var material_edits: Array[Dictionary] = []

func _publication_identity(at: String) -> Dictionary:
	var snapshot: Variant = f.host.latest_snapshot
	return {"at":at,"observed_usec":Time.get_ticks_usec(),"native_tick":f.tick(),"actor_tick":f.host.physical_actor_session.tick,
		"native_world_generation":f.frame().get("world_generation",-1),
		"native_world_revision":f.frame().get("world_revision",-1),
		"native_publication_sequence":f.frame().get("publication_sequence",-1),
		"uploaded_world_generation":f.host.last_uploaded_world_generation,
		"uploaded_world_revision":f.host.last_uploaded_revision,
		"uploaded_render_serial":f.host.last_uploaded_render_snapshot_serial,
		"visible_world_revision":f.runtime().publication.get("world_revision",-1),
		"snapshot_simulation_world_revision":snapshot.simulation_world_revision,
		"snapshot_world_revision":snapshot.world_revision,
		"snapshot_render_serial":snapshot.render_snapshot_serial,
		"render_acknowledged_serial":snapshot.render_acknowledged_serial,
		"pending_patch_bytes":snapshot.render_patch_cells.size(),
		"coherent":f.coherent()}

func _sand_in_flight_column(point: Vector2i) -> Dictionary:
	var count: int = 0
	var minimum_y: int = -1
	for y: int in range(SAND_FLIGHT_CHECKPOINT_Y):
		for x: int in range(point.x-4,point.x+5):
			if f.host.image.get_pixel(x,y).r8==CyberCellWorld.SAND:
				count += 1
				if minimum_y<0: minimum_y = y
	return {"count":count,"minimum_y":minimum_y,"x_min":point.x-4,"x_max":point.x+4,
		"checkpoint_y_exclusive":SAND_FLIGHT_CHECKPOINT_Y,
		"scope":"independently sampled actual uploaded material pixels in this stamp's isolated upper-air column"}

func _paint_changing_material() -> bool:
	# A detached body's poses can advance while its former World cells stay
	# unchanged. Accepted publication correctly reuses that material image.
	# Exercise repeated full uploads with three real ordinary terrain mutations,
	# rather than relying on incidental contact damage to dirty the static grid.
	f.bench._brush.value = SAND_RADIUS
	if not f.expect(int(f.bench.applied.brush)==SAND_RADIUS and f.material_count(CyberCellWorld.SAND)==0,
		"ordinary radius-two Sand brush starts with an independently empty Sand inventory"): return false
	for index: int in range(3):
		var point := Vector2i(456+12*index,80-16*index)
		var before: Dictionary = _publication_identity("before_ordinary_paint")
		var flight_before: Dictionary = _sand_in_flight_column(point)
		var empty_footprint_cells: int = 0
		for y: int in range(-SAND_RADIUS,SAND_RADIUS+1):
			for x: int in range(-SAND_RADIUS,SAND_RADIUS+1):
				if x*x+y*y<=SAND_RADIUS*SAND_RADIUS \
					and f.host.image.get_pixelv(point+Vector2i(x,y)).r8==CyberCellWorld.EMPTY:
					empty_footprint_cells += 1
		if not f.expect(not f.host.paused and f.body_count()>0 and f.whole_canvas_coherent() \
			and empty_footprint_cells==SAND_CELLS_PER_STAMP \
			and int(flight_before.count)==0 \
			and f.material_count(CyberCellWorld.SAND)==index*SAND_CELLS_PER_STAMP,
			"each ordinary Sand mutation starts in thirteen visible empty cells during live actor and structural progression"): return false
		if not f.expect(f.bench.paint(point,CyberCellWorld.SAND),
			"ordinary worker queue admits an actual Sand mutation during collapse"): return false
		var admitted_usec: int = Time.get_ticks_usec()
		if not await f.until(func(): return not f.host.simulation_worker.paint_state().get("legacy_busy",true) \
			and int(f.frame().get("world_generation",-1))==int(before.native_world_generation) \
			and int(f.frame().get("world_revision",-1))>int(before.native_world_revision) \
			and f.host.last_uploaded_world_generation==int(before.uploaded_world_generation) \
			and f.host.last_uploaded_revision>int(before.uploaded_world_revision) \
			and f.host.last_uploaded_render_snapshot_serial>int(before.uploaded_render_serial) \
			and f.whole_canvas_coherent() and f.material_count(CyberCellWorld.SAND)==(index+1)*SAND_CELLS_PER_STAMP,
			"queued ordinary Sand mutation reaches a changed native revision and coherent uploaded material"): return false
		var coherent_observed_usec: int = Time.get_ticks_usec()
		var flight_after: Dictionary = _sand_in_flight_column(point)
		# Continue every later accounting/physical assertion even if this real
		# liveness witness fails; eventual conservation cannot erase that failure.
		f.expect(int(flight_after.count)>0,
			"first coherent Sand publication visibly arrives before material crosses the halfway free-fall plane")
		material_edits.append({"point":point,"material":CyberCellWorld.SAND,"radius":SAND_RADIUS,
			"empty_footprint_cells":empty_footprint_cells,"added_cells":SAND_CELLS_PER_STAMP,
			"in_flight_before":flight_before,"in_flight_after":flight_after,
			"queue_admitted_usec":admitted_usec,"coherent_observed_usec":coherent_observed_usec,
			"admission_to_coherent_observation_usec":coherent_observed_usec-admitted_usec,
			"queue_admitted":true,"before":before,"after":_publication_identity("ordinary_paint_published"),
			"visible_sand_cells":f.material_count(CyberCellWorld.SAND),
			"paint_state":f.host.simulation_worker.paint_state(),
			"scope":"ordinary queue admission plus drained native/publication/content observations; no invented per-brush native transaction receipt"})
	return true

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
	if material_timeline.size()<256: material_timeline.append(_publication_identity("callback"))
	else: material_timeline_omitted += 1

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
	f.expect(evidence.before.material_publication.get("backend")=="full" \
		and int(evidence.before.material_publication.get("full_image_slots",0))==2,
		"ordinary accepted full two-slot material publication is active for the compound workload")
	if not await f.cut_supports("tower",2): await _finish(); return
	observing = true
	process_frame.connect(_observe)
	if not f.play() or not await f.until(func(): return f.body_count()>0,"tower detaches beside the active actor"):
		await _finish(); return
	if not await _paint_changing_material() \
		or not await f.advance(90,"actor, structural bodies and native material advance together"):
		await _finish(); return
	if not await f.pause(): await _finish(); return
	observing = false
	# A final admitted interval can drain after Pause without advancing the
	# suspended actor semantic tick. Await its exact completed receipt, not an
	# older submitted frame with the same tick. Headless observes the naturally
	# applied geometry here; only a graphical run supplies rendered evidence.
	evidence.paused_actor_boundary_before_apply = _paused_actor_boundary()
	await f.until(_paused_actor_submission_ready,"actual submitted actor frame catches the drained physical interval")
	evidence.paused_actor_boundary_after_apply = _paused_actor_boundary()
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
	f.expect(material_edits.size()==3 and f.material_count(CyberCellWorld.SAND)==3*SAND_CELLS_PER_STAMP,
		"all three actual ordinary terrain edits retain exactly thirty-nine visible Sand cells")
	var inventory: Dictionary = await f.validate_quantity_ledger()
	var raw_counts: Variant = inventory.get("raw_world_material_counts",PackedInt64Array())
	var total_counts: Variant = inventory.get("total_material_counts",PackedInt64Array())
	f.expect(raw_counts.size()>CyberCellWorld.SAND and total_counts.size()>CyberCellWorld.SAND \
		and int(raw_counts[CyberCellWorld.SAND])==3*SAND_CELLS_PER_STAMP \
		and int(total_counts[CyberCellWorld.SAND])==3*SAND_CELLS_PER_STAMP,
		"independent raw native grid and total ownership ledger contain exactly thirty-nine admitted Sand cells")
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

func _paused_actor_identity(receipt: Dictionary) -> Dictionary:
	var identity: Dictionary = {}
	for key: String in ["owner","bridge","session","epoch","world_generation","step","completed_usec",
		"manual_steps","m4_steps","m4_intervals","m4_owner","m4_replacements"]:
		identity[key] = receipt.get(key,-1)
	return identity

func _paused_actor_boundary() -> Dictionary:
	return {"observed_usec":Time.get_ticks_usec(),"actor_tick":f.host.physical_actor_session.tick,
		"manual_steps":f.host.rapier_bridge.manual_step_count(),"m4_steps":f.runtime().physical_steps,
		"m4_intervals":f.runtime().physical_intervals,"completed_usec":f.host._workbench_completed_step_usec,
		"applied":_paused_actor_identity(f.host.workbench_presentation_frame.get("physical_frame",{})),
		"captured":_paused_actor_identity(f.host._workbench_actor_frame)}

func _paused_actor_submission_ready() -> bool:
	var receipt: Dictionary = f.host.workbench_presentation_frame.get("physical_frame",{})
	var captured: Dictionary = f.host._workbench_actor_frame
	return f.host.paused and f.runtime().physics_ready() and not captured.is_empty() \
		and f.host.workbench_physical_frame_owned(receipt) \
		and _paused_actor_identity(receipt)==_paused_actor_identity(captured) \
		and int(receipt.get("step",-1))==f.host.physical_actor_session.tick \
		and int(receipt.get("completed_usec",-1))==f.host._workbench_completed_step_usec \
		and int(receipt.get("manual_steps",-1))==f.host.rapier_bridge.manual_step_count() \
		and int(receipt.get("m4_steps",-1))==f.runtime().physical_steps \
		and int(receipt.get("m4_intervals",-1))==f.runtime().physical_intervals

func _observe_paused_oracle() -> void:
	var resolved: Dictionary = f.host.workbench_presentation_frame if DisplayServer.get_name()!="headless" \
		else f.host._resolve_workbench_presentation_frame(f.host.workbench_display_frame())
	var receipt: Dictionary = resolved.get("physical_frame",{})
	f.expect(resolved.get("valid",false) and f.host.workbench_physical_frame_owned(receipt),
		"paused actor presentation belongs to the actual completed owner")
	var actual_readbacks: Array[Dictionary] = []
	for slot: int in range(f.host.rapier_bridge._members.size()):
		var rid: RID = f.host.rapier_bridge._body_rids[slot]
		var actual: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var member: Dictionary = f.host.rapier_bridge._members[slot]
		var row: Dictionary = receipt.get("instances",{}).get(member.instance_id,{})
		actual_readbacks.append({"instance_id":member.instance_id,"generation":member.generation,"rid":rid.get_id(),
			"transform":[actual.x.x,actual.x.y,actual.y.x,actual.y.y,actual.origin.x,actual.origin.y]})
		f.expect(row.get("rid")==rid.get_id() and row.get("generation")==member.generation \
			and row.get("pose") is Transform2D and Transform2D(row.pose).is_equal_approx(actual),
			"accepted paused actor pose equals independent real Rapier RID readback")
		if DisplayServer.get_name()!="headless" and resolved.get("poses",{}).has(slot):
			var position: Vector2 = Transform2D(resolved.poses[slot]).origin
			# Picking consumes the same accepted frame used for rendering.
			var hit: Dictionary = f.bench.presented_part_at(position,0.0)
			f.expect(not hit.is_empty(),"a rendered actor part remains pickable beside detached structural material")
	evidence.paused_actor_receipt = receipt
	evidence.paused_actor_rid_readbacks = actual_readbacks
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
	evidence.material_edits = material_edits
	evidence.material_timeline = {"samples":material_timeline,"omitted_samples":material_timeline_omitted,
		"scope":"bounded actual native, uploaded and visible identities; omitted callbacks are explicit, not reconstructed"}
	print(JSON.stringify({"schema":"objectshard-mainline-actor-publication-v1","checks":f.checks,
		"failures":f.failures,"evidence":evidence,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scope":"actual ordinary actor/structure/native publication integration; renderer callbacks are not physical monitor acceptance"}))
	quit(0 if f.failures.is_empty() else 1)
