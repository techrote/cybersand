extends "res://tests/test_object_shard_m5_destruction_tools.gd"

## Actual authored scene population, native environmental inputs and user control
## witnesses. This supplements, and does not replace, the retained 405 trajectories.
const Gallery = preload("res://scripts/object_shard_m5_scene_gallery.gd")
const GALLERY_WORKERS: Array[int] = [1,2,4,6,1,2,4,6,2]
const GALLERY_RENDER_WARMUP: int = 30
const GALLERY_RENDER_SAMPLES: int = 120
var gallery_records: Array[Dictionary] = []
var gallery_captures: Array[Dictionary] = []
var gallery_catalogue: Dictionary = {}
var gallery_live_requested: bool = false
var gallery_live_timing: Dictionary = {}
var gallery_view_controls: Dictionary = {}
var gallery_view_captures: Array[Dictionary] = []


func gallery_native_catalogue() -> Dictionary:
	if gallery_catalogue.is_empty():
		var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
		var declared: Dictionary = bridge.inspect_material_catalogue()
		var materials: Array[Dictionary] = []
		for material: Dictionary in declared.materials:
			materials.append({"id":material.id,"name":material.name,"valid":material.valid,"rgba":Array(material.rgba)})
		gallery_catalogue = {"schema_version":declared.schema_version,"allocated_slots":declared.allocated_slots,
			"materials":materials,"scope":"Actual loaded catalogue identities; scene reactions cover their explicitly admitted materials"}
	return gallery_catalogue


# Brick and steel take a bite in two stages. The first only marks the cell, for half its cost.
func gallery_marked(material: int) -> int:
	var marked := 0
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if not shard.owns_inventory: continue
		for index: int in shard.materials.size():
			if int(shard.materials[index]) == material and int(shard.states_a[index]) == 192: marked += 1
	var cells: PackedByteArray = workshop._world.diagnostic_snapshot(Vector2i.ZERO,workshop._extent,false).cells
	for cell: int in cells.size():
		if int(cells[cell]) == material:
			var at := Vector2i(cell%workshop._extent.x,cell/workshop._extent.x)
			if int(workshop._world.object_shard_inspect_cell(at).get("state_a",0)) == 192: marked += 1
	return marked


func gallery_observation() -> Dictionary:
	var frame: Dictionary = workshop._owner.material_snapshot()
	# Read actual stored native cells independently of the convenience snapshot
	# carrier. Its cached census is never the sole material-authority oracle.
	var native_scan: Dictionary = workshop._world.diagnostic_snapshot(Vector2i.ZERO,workshop._extent,false)
	var resident: Dictionary = workshop._world.inspect_material_census(2097152)
	var catalogue: Dictionary = gallery_native_catalogue()
	var water: Dictionary = workshop._world.water_experiment_observation(Vector2i.ZERO,workshop._extent)
	var water_units: int = int(water.get("water_integer",0))
	var full: Array[Dictionary] = []
	var water_contacts: Array[Dictionary] = []
	for shard: Dictionary in frame.shards:
		if not shard.owns_inventory:
			continue
		for index: int in range(shard.materials.size()):
			if int(shard.materials[index]) == 3:
				water_units += int(shard.states_a[index])
		full.append({"id":str(shard.id),"generation":str(shard.generation),"material_revision":str(shard.material_revision),
			"position":[shard.position_x,shard.position_y],"rotation":shard.rotation,"velocity":[shard.vx,shard.vy],
			"angular_velocity":shard.angular_velocity,"mass":shard.mass,"inertia":shard.inertia,
			"width":shard.width,"height":shard.height,"materials":Array(shard.materials),
			"states_a":Array(shard.states_a),"states_b":Array(shard.states_b),"temperature":Array(shard.temperature),
			"roles":Array(shard.roles),"geometry_revision":str(shard.geometry_revision),
			"applied_physics_revision":str(shard.applied_physics_revision),"has_body":shard.has_body})
		if water_units>0:
			var pose := Transform2D(float(shard.rotation),Vector2(float(shard.position_x),float(shard.position_y)))
			for cell: int in range(shard.roles.size()):
				if int(shard.roles[cell])!=1:
					continue
				var center: Vector2 = pose*(Vector2(cell%int(shard.width),cell/int(shard.width))+Vector2(0.5,0.5))
				var point := Vector2i(center.floor())
				for offset: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var neighbour: Vector2i = point+offset
					if water_contacts.size()<64 and workshop._world.stored_material_at(neighbour.x,neighbour.y)==3:
						water_contacts.append({"body_id":str(shard.id),"local_cell":cell,"structural_world_cell":[point.x,point.y],
							"native_water_cell":[neighbour.x,neighbour.y],"actual_water":workshop._world.object_shard_inspect_cell(neighbour)})
	var acid: Array[Dictionary] = []
	if int(frame.world_material_counts[12])>0:
		var cells: PackedByteArray = native_scan.cells
		for cell: int in range(cells.size()):
			if int(cells[cell])==12:
				var point := Vector2i(cell%workshop._extent.x,cell/workshop._extent.x)
				acid.append({"position":[point.x,point.y],"actual":workshop._world.object_shard_inspect_cell(point)})
	var physical: Array = tool_snapshot().full_physical
	for body: Dictionary in physical:
		var node: RigidBody2D = workshop._owner._material_bodies[int(body.id)].node
		var transform: Transform2D = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		body["position"] = [transform.origin.x,transform.origin.y]
		body["rotation"] = transform.get_rotation()
		body["linear_velocity"] = [velocity.x,velocity.y]
		body["angular_velocity"] = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	return {"tick":workshop._world.get_tick_index(),"physics_step":workshop._owner._manual_step_count,
		"counts":complete_inventory(workshop._owner).complete_material_counts,"world_counts":Array(frame.world_material_counts),
		"full":full,"physical":physical,"accounting":frame.accounting.duplicate(true),
		"world_scan":{"counts":Array(native_scan.counts),"completed_tick":native_scan.completed_ticks,
			"catalogue_slots":catalogue.allocated_slots,
			"attempted_tick":native_scan.attempted_ticks,"failed":native_scan.failed,"extent":[workshop._extent.x,workshop._extent.y],
			"origin":[0,0],"state_hash":native_scan.hash,"scope":"Independent scan of actual stored World cells, including native empty space"},
		"resident_scan":{"ok":resident.ok,"schema":resident.schema,"outcome":resident.outcome,"tick":resident.tick,
			"maximum_cells":resident.maximum_cells,"resident_chunks":resident.resident_chunks,"scanned_cells":resident.scanned_cells,
			"material_counts":Array(resident.material_counts),"outside_viewport_counts":Array(resident.outside_viewport_counts)},
		"water":water,"water_units":water_units,"water_contacts":water_contacts,"acid":acid,
		"liquid_policy":workshop._world.get_liquid_solver_policy(),
		"wave":workshop._world.get_wave_flow_status(),"full_count":workshop._owner._material_bodies.size(),
		"native_instance_id":str(workshop._world.get_instance_id()),"space_id":str(workshop._owner._space.get_id())}


func gallery_intervals(count: int, key: String) -> bool:
	for interval: int in range(count):
		var before: int = workshop._world.get_tick_index()
		var before_physics: int = workshop._owner._manual_step_count
		if not check(workshop._step(),key+":actual shared interval accepted"):
			return false
		check(workshop._world.get_tick_index()==before+1,key+":exactly one native interval")
		check(workshop._owner._manual_step_count==before_physics+workshop._segments,key+":configured selected mechanical segments")
	return true


func gallery_await_render_anchor() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	# The first startup post-draw notification can still report frame zero.
	# Establish the retained positive-counter anchor with another completed
	# display frame; the paused native/mechanical owner does not advance.
	if Engine.get_process_frames()==0 or Engine.get_frames_drawn()==0:
		await process_frame
		await RenderingServer.frame_post_draw


func gallery_begin_live_timing(key: String, intervals: int) -> void:
	workshop._present()
	var before: Dictionary = gallery_rendered_boundary()
	var display: Dictionary = workshop._display_observation(true)
	await gallery_await_render_anchor()
	gallery_live_timing = {"schema":"cybersand.m5.gallery.live-rendered-intervals.v1","case":key,
		"sample_intervals":intervals,"excluded_intervals":0,"warmup_intervals":0,
		"scope":"Every original scene continuation interval; one explicit owner call and presentation per rendered frame",
		"clock_scope":"Monotonic wall elapsed around synchronous main-thread calls; scheduling/preemption included; CPU cycles unmeasured",
		"spacing_scope":"Consecutive completion spacing includes fixed qualification observation work between Timber phases",
		"completion_boundary":"RenderingServer.frame_post_draw; no GPU fence or physical display scanout observation",
		"owner_fps_acceptance":false,"screenshot_cost_included":false,
		"max_fps":Engine.max_fps,"vsync_mode":DisplayServer.window_get_vsync_mode(),
		"low_processor_usage_mode":OS.low_processor_usage_mode,
		"before":before,"display_before":display,
		"anchor":{"post_draw_usec":Time.get_ticks_usec(),"process_frame":Engine.get_process_frames(),
			"drawn_frame":Engine.get_frames_drawn()},"frames":[]}


func gallery_continuation(count: int, key: String) -> bool:
	if not gallery_live_requested:
		return gallery_intervals(count,key)
	for interval: int in range(count):
		await process_frame
		var tick_before: int = workshop._world.get_tick_index()
		var physics_before: int = workshop._owner._manual_step_count
		var started: int = Time.get_ticks_usec()
		var accepted: bool = workshop._step()
		var stepped: int = Time.get_ticks_usec()
		var tick_after: int = workshop._world.get_tick_index()
		var physics_after: int = workshop._owner._manual_step_count
		var presentation_started: int = Time.get_ticks_usec()
		workshop._present()
		var presented: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var completed: int = Time.get_ticks_usec()
		gallery_live_timing.frames.append({"index":gallery_live_timing.frames.size(),"phase":key,
			"process_frame":Engine.get_process_frames(),"drawn_frame":Engine.get_frames_drawn(),
			"started_usec":started,"stepped_usec":stepped,"presentation_started_usec":presentation_started,
			"presented_usec":presented,"post_draw_usec":completed,"accepted":accepted,
			"tick_before":tick_before,"tick_after":tick_after,"published_tick":int(workshop._frame.tick),
			"physics_before":physics_before,"physics_after":physics_after})
		# Preserve the original assertion population and original interval count.
		if not check(accepted,key+":actual shared interval accepted"):
			return false
		check(tick_after==tick_before+1,key+":exactly one native interval")
		check(physics_after==physics_before+workshop._segments,key+":configured selected mechanical segments")
	return true


func gallery_drained() -> bool:
	for pump: int in range(40):
		if workshop._authoring_queue.is_empty() and not workshop._native_edit_pumping:
			return not workshop._stopped
		workshop._pump_renaissance_work()
	return false


func gallery_native_cells(points: Array[Vector2i]) -> Array[Dictionary]:
	var observed: Array[Dictionary] = []
	for point: Vector2i in points:
		observed.append({"position":[point.x,point.y],"actual":workshop._world.object_shard_inspect_cell(point),
			"stored_material":workshop._world.stored_material_at(point.x,point.y),
			"mask":workshop._world.rigid_body_id_at(point.x,point.y)})
	return observed


func gallery_case(index: int) -> void:
	var scenario: int = Gallery.FIRST_SCENARIO+index
	var recipe: Dictionary = Gallery.recipe(scenario)
	var key: String = str(recipe.key)
	workshop._scenario = scenario
	workshop._workers = GALLERY_WORKERS[index]
	workshop._replace_world()
	var record: Dictionary = {"case_id":"M5-R2-gallery-"+key+"-v1","key":key,
		"workers_requested":GALLERY_WORKERS[index],"segments":workshop._segments,
		"environment":recipe.environment,"expected_bodies":recipe.expected_bodies,
		"startup_failures":workshop._failures.duplicate(),"notice":workshop._notice.text}
	gallery_records.append(record)
	if not check(not workshop._stopped,key+":actual scene authoring and population accepted"):
		return
	check(workshop._active_workers==GALLERY_WORKERS[index],key+":native requested worker configuration installed")
	check(workshop._owner._material_bodies.size()==int(recipe.expected_bodies),key+":exact authored coherent population")
	check(not workshop._auto_route_after_cut and not workshop._auto_retire_resting,key+":representation policies remain opt-in")
	record["authored_receipt"] = workshop._gallery_authored_receipt.duplicate(true)
	var initial: Dictionary = gallery_observation()
	record["initial"] = initial
	var expected: Array = initial.counts.duplicate()
	for material: int in [1,2,3,7,12,43,62]:
		var expected_count: int = int(workshop._gallery_authored_receipt.authored_material_counts.get(material,0))+(2048 if material==1 else 0)
		check(int(initial.counts[material])==expected_count,key+":native plus coherent exact authored material %d" % material)
	for physical: Dictionary in initial.physical:
		check(physical.installed and not physical.geometry.is_empty(),key+":actual selected-space material resource")
	if key == "industrial-demolition":
		var empty_point: Vector2 = workshop._world_sprite.to_global(Vector2(50.5,143.5))
		var frame_point: Vector2 = workshop._world_sprite.to_global(Vector2(48.5,138.5))
		record["occupied_selection"] = {"empty":workshop._renaissance_body_at(empty_point),"frame":workshop._renaissance_body_at(frame_point),
			"empty_mask":workshop._world.rigid_body_id_at(50,143),"empty_native":workshop._world.object_shard_inspect_cell(Vector2i(50,143))}
		check(record.occupied_selection.empty.is_empty() and not record.occupied_selection.frame.is_empty(),
			"occupied-cell selection passes through empty frame bounds")
	var support: Array[Vector2i] = Gallery.support_cells(recipe,0)
	if not support.is_empty() and key!="timber-workshop":
		record["support_before"] = gallery_native_cells(support)
		var queued: Dictionary = workshop._remove_gallery_supports()
		record["support_queue"] = queued
		check(queued.get("accepted",false) and not queued.get("committed",true),key+":support gesture queues before material mutation")
		check(gallery_observation().counts==initial.counts,key+":queue preparation preserves exact complete census")
		check(gallery_drained(),key+":bounded native support authoring completes")
		expected[1] -= support.size()
		record["after_support"] = gallery_observation()
		record["support_after"] = gallery_native_cells(support)
		check(record.after_support.counts==expected,key+":support erasure is exact explicit native Wall sink")
		var refused: Dictionary = workshop._remove_gallery_supports()
		record["support_repeat_refusal"] = refused
		check(not refused.get("accepted",true) and str(refused.get("reason",""))=="marked_support_changed",key+":stale support marker cannot erase replacement matter")
		check(gallery_observation().counts==expected and workshop._authoring_queue.is_empty(),key+":repeated support refusal makes no write")
	if key == "acid-undercut":
		record["reagent_queue"] = workshop._add_gallery_reagent()
		check(record.reagent_queue.get("accepted",false) and gallery_drained(),"actual marked Acid charges complete")
		var points: Array[Vector2i] = []
		for cell: Dictionary in recipe.reagent:
			points.append(cell.position)
		record["reagent_readback"] = gallery_native_cells(points)
		expected[12] += recipe.reagent.size()
		check(gallery_observation().counts==expected,"three native Acid sources close authored material census")
		record["reagent_repeat_refusal"] = workshop._add_gallery_reagent()
		check(not record.reagent_repeat_refusal.get("accepted",true),"occupied Acid inlet refuses repeated overwrite")
	var intervals: int = 180 if key=="acid-undercut" else 120
	if gallery_live_requested:
		await gallery_begin_live_timing(key,intervals)
	if key=="timber-workshop":
		record["hot_joint_inspections"] = []
		for point: Vector2i in recipe.thermal_joints:
			var inspected: Dictionary = workshop._inspect_renaissance_cell(workshop._world_sprite.to_global(Vector2(point)+Vector2(0.5,0.5)))
			record.hot_joint_inspections.append(inspected)
			check(inspected.get("representation","")=="full" and int(inspected.payload.material)==7
				and int(inspected.payload.state_b)==16 and int(inspected.payload.temperature)==650,
				"authored sacrificial joint retains its real coherent thermal payload")
		record["thermal_phases"] = []
		var previous: int = 0
		var continued: bool = true
		for phase: int in [16,32,64,120]:
			var phase_continued: bool = await gallery_continuation(phase-previous,key+"-phase-%d" % phase)
			continued = phase_continued and continued
			record.thermal_phases.append({"interval":phase,"observation":gallery_observation()})
			previous = phase
		record["continued"] = continued
	else:
		record["continued"] = await gallery_continuation(intervals,key)
	if gallery_live_requested:
		gallery_live_timing["after"] = gallery_rendered_boundary()
		gallery_live_timing["display_after"] = workshop._display_observation(true)
		record["live_rendered_timing"] = gallery_live_timing.duplicate(true)
	record["final"] = gallery_observation()
	record["intervals"] = intervals
	check(int(record.final.tick)==int(initial.tick)+intervals,key+":complete actual continuation population")
	if key == "acid-undercut":
		var losses: Dictionary = {}
		var total_loss: int = 0
		for material: int in [7,43,62]:
			losses[material] = int(initial.counts[material])-int(record.final.counts[material])
			total_loss += int(losses[material])
			check(int(losses[material])>=0,"native corrosion never creates structural target material")
		record["observed_corrosion_losses"] = losses
		check(total_loss>0,"actual gallery Acid input causes structural material loss through existing chemistry")
		check(int(record.final.full_count)>int(initial.full_count),"actual chemical severance admits additional continuing coherent fragments")
		for material: int in [7,43,62]:
			check(int(record.final.accounting.destroyed[material])-int(initial.accounting.destroyed[material])==int(losses[material]),
				"actual structural chemical loss is attributed to native reaction accounting")
		var strength: int = 0
		for acid: Dictionary in record.final.acid:
			strength += int(acid.actual.state_a)
		var marked := {43:gallery_marked(43),62:gallery_marked(62)}
		record["marked_by_acid"] = marked
		var spent: int = 24*int(losses[7])+22*(2*int(losses[43])+int(marked[43]))+64*(2*int(losses[62])+int(marked[62]))
		check(record.final.acid.size()==3 and strength==3*255-spent,"actual Acid charge debit exactly accounts for structural dissolution")
	elif key=="timber-workshop":
		var wood_loss: int = int(initial.counts[7])-int(record.final.counts[7])
		check(wood_loss==3 and int(record.final.accounting.destroyed[7])-int(initial.accounting.destroyed[7])==wood_loss,
			"three actual Wood joints are consumed by the existing reaction ledger")
		check(int(record.final.full_count)==9,"real combustion separates three additional continuing full fragments")
		var supported_loads: int = 0
		for before: Dictionary in initial.full:
			for after: Dictionary in record.final.full:
				if before.id!=after.id:
					continue
				if before.materials.count(7)>0:
					check(int(after.geometry_revision)>int(before.geometry_revision) and after.materials.count(7)==544,
						"thermal source installs its actual changed occupied geometry")
				elif before.materials.count(43)>0 or before.materials.count(62)>0:
					supported_loads += 1
					check(float(after.position[1])>162.0,"supported load falls below the authored upper Wood shelf")
		check(supported_loads==3,"all three independent thermal loads continue after support loss")
		for material: int in [1,43,62]:
			check(record.final.counts[material]==initial.counts[material],"thermal failure preserves inert support/load material")
		check(int(record.final.accounting.authored_destroyed[7])==int(initial.accounting.authored_destroyed[7]),
			"thermal collapse uses no scripted Wood erasure")
	else:
		for material: int in [1,2,7,43,62]:
			check(int(record.final.counts[material])==int(expected[material]),key+":continued nonreactive material custody %d" % material)
	if key == "flooded-foundations":
		check(int(initial.water_units)>0 and int(record.final.water_units)==int(initial.water_units),"Water quantity includes actual native overfill and coherent payloads")
		check(str(record.final.water.state_hash)!=str(initial.water.state_hash),"native Water scene actually evolves")
		check(initial.water_contacts.is_empty() and not record.final.water_contacts.is_empty(),"falling coherent material reaches actual native Water boundary")
	if not bool(recipe.hold_sources):
		var moved: bool = false
		for before: Dictionary in initial.full:
			for after: Dictionary in record.final.full:
				if before.id == after.id and (before.position != after.position or before.rotation != after.rotation):
					moved = true
		check(moved,key+":gravity produces actual coherent motion")
	workshop._present()
	record["presented_material_census"] = workshop._m5_details.text.get_slice("\n\n",0)
	check(record.presented_material_census.contains("Wall %d" % int(record.final.counts[1])),key+":native support material remains visible in the all-owner census")
	for item: Array in [[3,"Water"],[2,"Sand"],[12,"Acid"],[8,"Lava"],[6,"Fire"],[4,"Smoke"]]:
		if int(record.final.counts[int(item[0])])>0:
			check(record.presented_material_census.contains("%s %d" % [str(item[1]),int(record.final.counts[int(item[0])])]),key+":environmental material count matches actual complete custody")
	record["events"] = workshop._diagnostic_events.duplicate(true)
	record["native_edit_pending"] = workshop._owner._m5_native_edit_pending
	record["material_fault"] = workshop._owner._material_fault
	check(not record.native_edit_pending and str(record.material_fault).is_empty(),key+":no held material boundary hidden by UI")


func gallery_rendered_boundary() -> Dictionary:
	return {"tick":workshop._world.get_tick_index(),"physics_step":workshop._owner._manual_step_count,
		"native_instance_id":str(workshop._world.get_instance_id()),
		"counts":workshop._renaissance_census(workshop._owner.m5_status()),
		"paused":workshop._paused,"process_enabled":workshop.is_processing(),
		"pending_authoring":workshop._authoring_queue.size(),"native_edit_pending":workshop._native_edit_pumping}


func gallery_rendered_timing(label: String) -> Dictionary:
	# A fixed paused population isolates actual presentation and rendered-frame
	# completion. Calling _present on every measured frame is explicit benchmark
	# cadence. Paused presentation keeps its 10 Hz limit. Independent
	# material scans, image readbacks, PNG export and JSON serialization stay outside
	# the complete warmup/sample interval. frame_post_draw is an engine boundary,
	# not a GPU fence, display scanout measurement or owner-machine FPS claim.
	var before: Dictionary = gallery_rendered_boundary()
	var display_before: Dictionary = workshop._display_observation(true)
	workshop._present()
	await gallery_await_render_anchor()
	var anchor: Dictionary = {"post_draw_usec":Time.get_ticks_usec(),"process_frame":Engine.get_process_frames(),
		"drawn_frame":Engine.get_frames_drawn()}
	var frames: Array[Dictionary] = []
	frames.resize(GALLERY_RENDER_WARMUP+GALLERY_RENDER_SAMPLES)
	for index: int in range(GALLERY_RENDER_WARMUP+GALLERY_RENDER_SAMPLES):
		await process_frame
		var started: int = Time.get_ticks_usec()
		workshop._present()
		var presented: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var completed: int = Time.get_ticks_usec()
		frames[index] = {"index":index,"phase":"warmup" if index<GALLERY_RENDER_WARMUP else "sample",
			"process_frame":Engine.get_process_frames(),"drawn_frame":Engine.get_frames_drawn(),
			"started_usec":started,"presented_usec":presented,"post_draw_usec":completed}
	var after: Dictionary = gallery_rendered_boundary()
	var display_after: Dictionary = workshop._display_observation(true)
	check(before==after and before.paused and not before.process_enabled and before.pending_authoring==0
		and not before.native_edit_pending,label+":rendered timing preserves the exact paused material/mechanical frontier")
	check(display_before==display_after,label+":actual rendered viewport is stable throughout the frame population")
	check(frames.size()==GALLERY_RENDER_WARMUP+GALLERY_RENDER_SAMPLES
		and frames[-1].process_frame-anchor.process_frame==frames.size()
		and frames[-1].drawn_frame-anchor.drawn_frame==frames.size(),label+":complete actual rendered frame population observed")
	return {"schema":"cybersand.m5.gallery.rendered-frames.v1","case":label,
		"warmup_frames":GALLERY_RENDER_WARMUP,"sample_frames":GALLERY_RENDER_SAMPLES,
		"warmup_policy":"One anchor frame followed by all 30 fixed warmup frames; retain all 120 consecutive samples",
		"presentation_cadence":"One explicit _present call per rendered frame; paused World; paused automatic updates limited to 10 Hz",
		"completion_boundary":"RenderingServer.frame_post_draw; no GPU fence or physical display scanout observation",
		"clock_scope":"Monotonic wall elapsed around synchronous main-thread calls; scheduling/preemption included; CPU cycles unmeasured",
		"screenshot_cost_included":false,"owner_fps_acceptance":false,
		"max_fps":Engine.max_fps,"vsync_mode":DisplayServer.window_get_vsync_mode(),
		"low_processor_usage_mode":OS.low_processor_usage_mode,
		"display_before":display_before,"display_after":display_after,
		"before":before,"after":after,"anchor":anchor,"frames":frames}


func gallery_capture(label: String) -> void:
	var directory: String = OS.get_environment("CYBERSAND_M5_GALLERY_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		return
	workshop._present()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var timing: Dictionary = await gallery_rendered_timing(label)
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("m5-gallery-"+label+".png")
	var rendered: Image = root.get_texture().get_image()
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	check(saved,"actual rendered gallery capture: "+label)
	gallery_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width() if rendered!=null else 0,"height":rendered.get_height() if rendered!=null else 0,
		"display":workshop._display_observation(true),"rendered_timing":timing,
		"header_bottom":workshop._control_column.global_position.y+workshop._control_column.size.y,
		"world_origin":[workshop._origin.x,workshop._origin.y],"world_scale":workshop._scale,
		"detail_position":[workshop._detail_scroll.position.x,workshop._detail_scroll.position.y],
		"detail_size":[workshop._detail_scroll.size.x,workshop._detail_scroll.size.y]})


func gallery_view_observation() -> Dictionary:
	var state: Dictionary = gallery_rendered_boundary()
	state["full_physical"] = tool_snapshot().full_physical
	state["full_payloads"] = gallery_observation().full
	return state


func gallery_view_capture(zoom: int, clip: Rect2) -> void:
	var directory: String = OS.get_environment("CYBERSAND_M5_GALLERY_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered: Image = root.get_texture().get_image()
	var path: String = directory.path_join("m5-view-%dx.png" % zoom)
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	check(saved,"actual rendered focus capture %dx" % zoom)
	var logical_point := Vector2(clip.end.x+8.0,clip.get_center().y)
	var scale_pixels := Vector2(rendered.get_size())/root.get_visible_rect().size
	var pixel := Vector2i((logical_point*scale_pixels).floor())
	var outside_colour: Color = rendered.get_pixelv(pixel)
	var rgba: Array = [outside_colour.r8,outside_colour.g8,outside_colour.b8,outside_colour.a8]
	check(rgba==[13,21,27,255],"actual focused World texture and overlays are clipped before the inspector margin")
	gallery_view_captures.append({"zoom":zoom,"path":path,"saved":saved,
		"width":rendered.get_width(),"height":rendered.get_height(),"display":workshop._display_observation(true),
		"outside_clip_logical":[logical_point.x,logical_point.y],"outside_clip_pixel":[pixel.x,pixel.y],"outside_clip_rgba":rgba,
		"source":"Actual root Viewport image; no resize, crop or synthetic replacement"})


func gallery_exercise_view_controls() -> void:
	var before: Dictionary = gallery_view_observation()
	var default_origin: Vector2 = workshop._origin
	var default_scale: float = workshop._scale
	var clip: Rect2 = workshop._world_view_rect
	var detail_position: Vector2 = workshop._detail_scroll.position
	var selected: Dictionary = workshop._selected_shard()
	var id: int = int(selected.id)
	var index: int = -1
	for cell: int in range(selected.roles.size()):
		if int(selected.roles[cell])==1:
			index = cell
			break
	var local := Vector2(float(index%int(selected.width))+0.5,float(index/int(selected.width))+0.5)
	var cases: Array[Dictionary] = []
	for zoom: int in [2,4]:
		workshop._set_renaissance_view(zoom)
		await process_frame
		var sprite: Sprite2D = workshop._sprites[id]
		var screen: Vector2 = sprite.to_global(local)
		var hit: Dictionary = workshop._renaissance_body_at(screen)
		var inspected: Dictionary = workshop._inspect_renaissance_cell(screen)
		var native_point: Vector2 = workshop._world_sprite.to_local(screen)
		var hidden_screen: Vector2 = Vector2(clip.end.x+8.0,clip.get_center().y)
		var hidden_world: Vector2i = Vector2i(workshop._world_sprite.to_local(hidden_screen).floor())
		var queued_before: int = workshop._authoring_queue.size()
		var prior_tool: int = workshop._tool
		workshop._tool = 3
		var hidden_click := InputEventMouseButton.new()
		hidden_click.button_index = MOUSE_BUTTON_LEFT
		hidden_click.pressed = true
		hidden_click.position = hidden_screen
		workshop._unhandled_input(hidden_click)
		var hidden_drag := InputEventMouseMotion.new()
		hidden_drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		hidden_drag.position = hidden_screen
		workshop._unhandled_input(hidden_drag)
		workshop._tool = prior_tool
		var hidden_inspection: Dictionary = workshop._inspect_renaissance_cell(hidden_screen)
		check(hit.get("id",-1)==id and hit.get("cell",-1)==index
			and inspected.get("representation","")=="full" and int(inspected.local_index)==index,
			"focused occupied-cell picking uses the exact selected mechanical transform")
		check(Rect2i(Vector2i.ZERO,workshop._extent).has_point(hidden_world)
			and workshop._authoring_queue.size()==queued_before and hidden_inspection.get("reason","")=="outside_view",
			"click and drag outside clipped view cannot edit hidden in-World matter")
		check(workshop._world_view_rect==clip and workshop._detail_scroll.position==detail_position
			and workshop._scale==default_scale*float(zoom) and workshop._world_clip.clip_contents
			and workshop._world_content.global_transform==Transform2D.IDENTITY,
			"focus changes only presentation origin/scale inside the unchanged clipping rectangle")
		cases.append({"zoom":zoom,"origin":[workshop._origin.x,workshop._origin.y],"scale":workshop._scale,
			"focus":[workshop._view_focus_world.x,workshop._view_focus_world.y],
			"clip":[clip.position.x,clip.position.y,clip.size.x,clip.size.y],"clip_enabled":workshop._world_clip.clip_contents,
			"content_global_transform":[workshop._world_content.global_transform.x.x,workshop._world_content.global_transform.x.y,
				workshop._world_content.global_transform.y.x,workshop._world_content.global_transform.y.y,
				workshop._world_content.global_position.x,workshop._world_content.global_position.y],
			"detail_position":[workshop._detail_scroll.position.x,workshop._detail_scroll.position.y],
			"selected_id":str(id),"selected_local_index":index,"selected_local_point":[local.x,local.y],
			"screen_point":[screen.x,screen.y],"world_point":[native_point.x,native_point.y],"hit":hit,"inspection":inspected,
			"hidden_screen":[hidden_screen.x,hidden_screen.y],"hidden_world_cell":[hidden_world.x,hidden_world.y],
			"queued_before":queued_before,"queued_after":workshop._authoring_queue.size(),"hidden_inspection":hidden_inspection})
		await gallery_view_capture(zoom,clip)
	workshop._set_renaissance_view(1)
	await process_frame
	var after: Dictionary = gallery_view_observation()
	check(before==after,"focus, input refusal and whole-World restoration preserve complete native/mechanical custody")
	check(workshop._origin==default_origin and workshop._scale==default_scale and workshop._view_zoom==1,
		"whole-World restoration reproduces the original default coordinate map")
	gallery_view_controls = {"before":before,"after":after,"cases":cases,
		"default_origin":[default_origin.x,default_origin.y],"default_scale":default_scale,
		"clip":[clip.position.x,clip.position.y,clip.size.x,clip.size.y],"detail_position":[detail_position.x,detail_position.y],
		"restored_origin":[workshop._origin.x,workshop._origin.y],"restored_scale":workshop._scale,"restored_zoom":workshop._view_zoom,
		"extent":[workshop._extent.x,workshop._extent.y],"rendered_status":"PASS" if gallery_view_captures.size()==2 else "NOT_RUN",
		"scope":"Presentation-only focus; native cells outside the view and original World extent retain their owners"}


func gallery_button_rects(node: Node, values: Array[Dictionary]) -> void:
	if node is BaseButton and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_global_rect()
		values.append({"label":node.text,"rectangle":[rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y]})
	for child: Node in node.get_children():
		gallery_button_rects(child,values)


func gallery_layout() -> Dictionary:
	await process_frame
	await process_frame
	workshop._layout()
	await process_frame
	var viewport: Vector2 = root.get_visible_rect().size
	var controls: Array[Dictionary] = []
	gallery_button_rects(workshop._control_column,controls)
	for control: Dictionary in controls:
		var rect: Array = control.rectangle
		check(float(rect[0])>=0.0 and float(rect[1])>=0.0 and float(rect[2])>0.0 and float(rect[3])>0.0
			and float(rect[0])+float(rect[2])<=viewport.x and float(rect[1])+float(rect[3])<=viewport.y,
			"actual 1080p control remains reachable: "+str(control.label))
	var header_bottom: float = workshop._control_column.global_position.y+workshop._control_column.size.y
	check(workshop._origin.y>=header_bottom,"World canvas starts below wrapping controls")
	check(workshop._detail_scroll.position.x+workshop._detail_scroll.size.x<=viewport.x
		and workshop._detail_scroll.position.y+workshop._detail_scroll.size.y<=viewport.y,"detail scroll remains within actual viewport")
	return {"viewport":[viewport.x,viewport.y],"controls":controls,"header_bottom":header_bottom,
		"world_origin":[workshop._origin.x,workshop._origin.y],"world_scale":workshop._scale,
		"detail_position":[workshop._detail_scroll.position.x,workshop._detail_scroll.position.y],
		"detail_size":[workshop._detail_scroll.size.x,workshop._detail_scroll.size.y],
		"advanced_visible":workshop._advanced_controls.visible,
		"cut_target":"compact" if not workshop._compact_cut_target.is_empty() else "full",
		"scope":"Actual Control geometry; graphical appearance and OS gestures require separate rendered evidence"}


func gallery_material_tools() -> void:
	workshop._scenario = 3
	workshop._workers = 1
	workshop._replace_world()
	var record: Dictionary = {"case_id":"M5-R2-gallery-material-tools-v1","initial":gallery_observation()}
	gallery_records.append(record)
	workshop._tool = 6
	workshop._rectangle_material = 1
	tool_click(Vector2i(110,221),true)
	tool_click(Vector2i(114,223),false)
	check(gallery_drained(),"region tool creates bounded authored Wall supports")
	workshop._tool = 10
	tool_click(Vector2i(200,200),true)
	tool_click(Vector2i(200,200),false)
	workshop._tool = 12
	tool_click(Vector2i(250,210),true)
	tool_click(Vector2i(250,210),false)
	check(gallery_drained(),"new native material tools complete through ordinary authoring")
	var points: Array[Vector2i] = [Vector2i(110,221),Vector2i(200,200),Vector2i(250,210)]
	record["tool_readback"] = gallery_native_cells(points)
	check(record.tool_readback[0].stored_material==1,"region support material preserved")
	check(record.tool_readback[1].stored_material==3 and int(record.tool_readback[1].actual.state_a)==int(workshop._world.get_water_experiment_policy().maximum),
		"Water paint carries the selected native full quantity")
	check(record.tool_readback[2].stored_material==8 and int(record.tool_readback[2].actual.temperature)==1200,"Lava paint preserves its authored thermal state")
	record["native_inspection"] = []
	workshop._tool = 0
	for point: Vector2i in points:
		var before: Array = complete_inventory(workshop._owner).complete_material_counts
		tool_click(point,true)
		var inspected: Dictionary = workshop._cell_inspection.duplicate(true)
		var direct: Dictionary = workshop._world.object_shard_inspect_cell(point)
		var after: Array = complete_inventory(workshop._owner).complete_material_counts
		record.native_inspection.append({"observation":inspected,"direct":direct,"before":before,"after":after})
		check(inspected.get("representation","")=="native" and not inspected.get("owns_material",true),"click inspector observes native custody without claiming material")
		check(inspected.payload.material==direct.material and inspected.payload.state_a==direct.state_a
			and inspected.payload.state_b==direct.state_b and inspected.payload.temperature==direct.temperature,
			"native cell inspector preserves exact environmental payload")
		check(before==after,"native inspection changes no material census")
	# Restart before the thermal coherent witness so unrelated Water/Lava cannot
	# substitute for the specifically challenged native stateful transfer gate.
	workshop._replace_world()
	for y: int in range(3):
		for x: int in range(7):
			if x==3 and y!=1:
				continue
			workshop._authoring_queue.append({"position":Vector2i(50+x,60+y),"material":7})
	check(gallery_drained(),"authored timber body writes complete")
	workshop._promote_renaissance_structures()
	check(workshop._owner._material_bodies.size()==1,"ordinary timber promotion supplies actual coherent source")
	workshop._split_selected()
	workshop._tool = 13
	tool_click(Vector2i(54,60),true)
	tool_click(Vector2i(54,60),false)
	record["ignited"] = gallery_observation()
	var burning: int = 0
	for shard: Dictionary in record.ignited.full:
		for index: int in range(shard.materials.size()):
			if int(shard.materials[index])==7 and int(shard.states_b[index])>0:
				burning += 1
	check(burning>0,"actual coherent Wood ignition stores existing combustion state")
	workshop._tool = 0
	tool_click(Vector2i(54,60),true)
	record["burning_inspection"] = workshop._cell_inspection.duplicate(true)
	check(record.burning_inspection.get("representation","")=="full" and int(record.burning_inspection.payload.state_b)>0,
		"coherent cell inspector reads actual burning state from selected occupied material")
	var transfer: Dictionary = workshop._owner.request_m5_transfer(workshop._selected,true)
	record["stateful_transfer"] = transfer.duplicate(true)
	record["after_stateful_refusal"] = gallery_observation()
	check(not transfer.get("accepted",false) and not transfer.get("ok",false),"burning detached material refuses unsupported native state transfer")
	check(record.after_stateful_refusal.counts==record.ignited.counts,"unsupported thermal transfer retains complete actual material")
	record["events"] = workshop._diagnostic_events.duplicate(true)
	record["thermal_continued"] = gallery_intervals(24,"thermal-state-retention")
	record["thermal_after"] = gallery_observation()
	var changed_burning_state: bool = false
	for body: Dictionary in record.thermal_after.full:
		for before: Dictionary in record.ignited.full:
			if body.id == before.id and body.states_b != before.states_b:
				changed_burning_state = true
	check(changed_burning_state,"retained coherent combustion continues after stateful transfer refusal")
	workshop._present()
	check(workshop._cell_inspection.tick==record.burning_inspection.tick and
		workshop._cell_inspection_label.text.contains("current tick %d" % workshop._world.get_tick_index()),
		"historical inspected state remains explicitly separate from continuing current time")
	# Inspect an actual occupied compact cell after source material has left its
	# full parent. Its former parent bounds must not intercept this selection.
	workshop._scenario = 0
	workshop._replace_world()
	workshop._split_selected()
	var compact_receipt: Dictionary = workshop._transfer_compact()
	if check(compact_receipt.get("accepted",false),"compact inspection fixture is materially acknowledged"):
		var status: Dictionary = workshop._owner.m5_status()
		var compact: Dictionary = status.microfragments[0]
		var atom: Dictionary = compact.inventory[0]
		var pose: Array = compact.observation.pose
		var transform := Transform2D(float(pose[2]),Vector2(float(pose[0]),float(pose[1])))
		var cell: int = int(atom.local_index)
		var local := Vector2(float(cell%int(compact.bounds[2]))+0.5,float(cell/int(compact.bounds[2]))+0.5)
		var before: Array = workshop._renaissance_census(status)
		var inspected: Dictionary = workshop._inspect_renaissance_cell(workshop._origin+(transform*local)*workshop._scale)
		var detached_copy: Dictionary = inspected.duplicate(true)
		inspected.payload.material = 1
		var after_status: Dictionary = workshop._owner.m5_status()
		var colour: Color = workshop._material_colours.get(int(atom.material),Color.MAGENTA)
		var rendered_rgba: Array = [colour.r8,colour.g8,colour.b8,colour.a8]
		var full_pixel: Array = []
		for shard: Dictionary in workshop._frame.shards:
			for index: int in range(shard.materials.size()):
				if int(shard.materials[index])==43 and int(shard.roles[index])==1:
					full_pixel = Array(shard.rgba.slice(index*4,index*4+4))
					break
			if not full_pixel.is_empty():
				break
		record["compact_inspection"] = {"observation":detached_copy,"inventory":compact.inventory.duplicate(true),
			"destination_generation":str(compact.observation.destination_generation),"slot":compact.slot,
			"before":before,"after":workshop._renaissance_census(after_status),
			"stored_inspection":workshop._cell_inspection.duplicate(true),"receipt":compact_receipt.duplicate(true),
			"rendered_rgba":rendered_rgba,"native_full_pixel_rgba":full_pixel}
		check(rendered_rgba==gallery_native_catalogue().materials[43].rgba and rendered_rgba==full_pixel,
			"compact ambient RedBrick uses the loaded native catalogue and exact full-coherent pixel colour")
		check(detached_copy.get("representation","")=="compact" and detached_copy.slot==0,
			"occupied compact cell is selected through its actual completed transform")
		check(workshop._compact_slot==0 and workshop._compact_picker.selected==0,"compact inspection selects the matching explicit retirement slot")
		check(before==record.compact_inspection.after and workshop._cell_inspection.payload.material==43
			and after_status.microfragments[0].inventory[0].material==43,
			"mutating returned inspection cannot change retained snapshot or authoritative compact material")
	record["authored_state_refusals"] = []
	var active_recipe: Dictionary = workshop._gallery_recipe
	for kind: String in ["outside_part","burn_overflow","repeated_override"]:
		var invalid: Dictionary = Gallery.recipe(Gallery.scenario_for_key("timber-workshop"))
		match kind:
			"outside_part": invalid.parts[0].state_overrides[0].position = Vector2i(1,1)
			"burn_overflow": invalid.parts[0].state_overrides[0].state_b = 256
			"repeated_override": invalid.parts[0].state_overrides.append(invalid.parts[0].state_overrides[0].duplicate(true))
		var before: Array = complete_inventory(workshop._owner).complete_material_counts
		var tick: int = workshop._world.get_tick_index()
		workshop._gallery_recipe = invalid
		var refused: Dictionary = workshop._author_gallery_recipe()
		workshop._gallery_recipe = active_recipe
		var after: Array = complete_inventory(workshop._owner).complete_material_counts
		record.authored_state_refusals.append({"case":kind,"receipt":refused,"before":before,"after":after,
			"tick_before":tick,"tick_after":workshop._world.get_tick_index(),"native_instance_id":str(workshop._world.get_instance_id())})
		check(not refused.get("accepted",true) and refused.get("reason","")=="invalid_authored_recipe"
			and before==after and tick==workshop._world.get_tick_index(),"invalid authored thermal state refuses before any World mutation: "+kind)


func run() -> void:
	gallery_live_requested = OS.get_environment("CYBERSAND_M5_GALLERY_LIVE_TIMING")=="1"
	if gallery_live_requested and not check(DisplayServer.get_name()!="headless"
		and not OS.get_environment("CYBERSAND_M5_GALLERY_CAPTURE").is_empty(),"live rendering requires the actual graphical capture campaign"):
		print("M5_RENAISSANCE_GALLERY_RESULT ",JSON.stringify({"schema":"cybersand.m5.gallery.actual-engine.v1",
			"ok":false,"status":"UNSUPPORTED","reason":"actual_graphical_capture_campaign_required",
			"checks":checks,"failures":failures,"live_rendering_requested":true,"material_owner_created":false,
			"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
			"canonical_405_matched_cases":"NOT_RUN"}))
		quit(1)
		return
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._paused = true
	workshop._segments = 4
	if check(not workshop._stopped,"original laboratory remains executable before gallery qualification"):
		# Preserve the original nine input/timing populations. The appended recut
		# scene owns a separate actual-engine witness and result register.
		for index: int in range(GALLERY_WORKERS.size()):
			await gallery_case(index)
			gallery_records[-1]["layout"] = await gallery_layout()
			await gallery_capture(str(Gallery.ENTRIES[index].key))
			if index==0:
				await gallery_exercise_view_controls()
		gallery_material_tools()
		workshop._advanced_controls.visible = true
		gallery_records[-1]["expanded_layout"] = await gallery_layout()
	var retired: bool = workshop._retire_world()
	check(retired,"final actual gallery owner retires")
	workshop.queue_free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all authored gallery Worlds release selected-space leases")
	print("M5_RENAISSANCE_GALLERY_RESULT ",JSON.stringify({"schema":"cybersand.m5.gallery.actual-engine.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":gallery_records,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"retired":retired,"captures":gallery_captures,
		"view_controls":gallery_view_controls,"view_captures":gallery_view_captures,
		"engine_version_info":Engine.get_version_info(),
		"native_catalogue":gallery_native_catalogue(),
		"live_rendering_requested":gallery_live_requested,
		"executable_path":OS.get_executable_path(),"project_path":ProjectSettings.globalize_path("res://"),
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"canonical_405_matched_cases":"NOT_RUN","scope":"actual authored scenes and bounded UI/native interactions; no general fluid, CCD or physical owner acceptance"},"",true,true))
	quit(0 if failures.is_empty() else 1)
