extends SceneTree

# Deterministic owner-input replays of issue983 in the actual authored workshop.
# Failed intervals remain evidence, not successful conversion demonstrations.
const Workshop = preload("res://object_shard_m5_destruction.tscn")
const Gallery = preload("res://scripts/object_shard_m5_scene_gallery.gd")
var workshop: Node
var report: Dictionary = {"schema":"cybersand.owner-playthrough-m5.v1","inputs":[],"observations":[]}
var case_name: String = "tower"
var output_dir: String = ""
var require_corrected: bool = false

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--case="): case_name = arg.trim_prefix("--case=")
		if arg == "--require-corrected": require_corrected = true
	output_dir = OS.get_environment("CYBERSAND_M5_OWNER_EVIDENCE")
	run.call_deferred()

func observe(label: String) -> Dictionary:
	workshop._present()
	var owner: RefCounted = workshop._owner
	var status: Dictionary = owner.m5_status()
	var full: Array = []
	for shard: Dictionary in owner.material_snapshot().shards:
		if not shard.get("has_body",false): continue
		var node: RigidBody2D = owner._material_bodies[int(shard.id)].node
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(node.get_rid())
		full.append({"id":int(shard.id),"position":[shard.position_x,shard.position_y],
			"rotation":shard.rotation,"mass":shard.mass,"structural":shard.structural,"islands":shard.islands,
			"velocity":[shard.vx,shard.vy,shard.angular_velocity],"sleeping":bool(PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING)),
			"gravity_scale":node.gravity_scale,"linear_damp":node.linear_damp,"angular_damp":node.angular_damp,
			"contact_count":direct.get_contact_count() if direct != null else -1,
			"actual_gravity":[direct.total_gravity.x,direct.total_gravity.y] if direct != null else [],
			"actual_linear_damp":direct.total_linear_damp if direct != null else -1.0,
			"actual_angular_damp":direct.total_angular_damp if direct != null else -1.0})
	var row: Dictionary = {"label":label,"tick":workshop._world.get_tick_index(),
		"physics_step":owner._manual_step_count,"full":full,"compact":status.get("microfragments",[]),
		"motion_active":status.get("motion_active",0),"pending":status.get("pending",false),
		"counts":workshop._renaissance_census(status),"stopped":workshop._stopped,"notice":workshop._notice.text,
		"last_interval":workshop._last_interval_observation.duplicate(true)}
	if case_name == "acid":
		var native: Dictionary = owner.material_snapshot(true)
		var materials: PackedByteArray = native.world_materials
		var acid: Array = []
		for at: int in range(materials.size()):
			if materials[at] == 12:
				var cell := Vector2i(at%int(native.width),at/int(native.width))
				acid.append(_acid_payload(cell))
		row["acid_cells"] = acid
	report.observations.append(row)
	return row

func _acid_payload(cell: Vector2i) -> Dictionary:
	var value: Dictionary = workshop._world.object_shard_inspect_cell(cell)
	return {"position":[cell.x,cell.y],"state_a":value.get("state_a",-1)}

func capture(label: String) -> void:
	if output_dir.is_empty() or DisplayServer.get_name()=="headless": return
	workshop._present()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(output_dir)
	if image != null:
		var path: String = output_dir.path_join(case_name+"-"+label+".png")
		report.get_or_add("screenshots",[]).append({"path":path,"saved":image.save_png(path)==OK})

func intervals(count: int, label: String) -> bool:
	var tick_before: int = workshop._world.get_tick_index()
	var physics_before: int = workshop._owner._manual_step_count
	var started: int = Time.get_ticks_usec()
	report.inputs.append({"control":"Single interval","repeat":count,"label":label,"tick":tick_before})
	var accepted: bool = true
	for i: int in range(count):
		if not workshop._step():
			accepted = false
			break
	report.get_or_add("interval_timings",[]).append({"label":label,"requested_intervals":count,
		"native_ticks":workshop._world.get_tick_index()-tick_before,
		"actual_physics_steps":workshop._owner._manual_step_count-physics_before,
		"wall_usec":Time.get_ticks_usec()-started,"segments_per_interval":workshop._segments,
		"accepted":accepted,"scope":"Synchronous native and mechanical progression; presentation capture excluded"})
	return accepted

func drain() -> bool:
	for i: int in range(256):
		if not workshop._renaissance_busy(): return true
		workshop._pump_renaissance_work()
		# A compact cut performs at most one owner operation per process frame.
		if workshop._compact_cut_pumping: await process_frame
	return false

func cut_and_release(id: int, compact: bool) -> bool:
	workshop._selected = id
	workshop._present()
	report.inputs.append({"control":"Cut selected","source_id":id,"tick":workshop._world.get_tick_index()})
	workshop._split_selected()
	report.inputs.append({"control":"Release compact" if compact else "Release moving native","source_id":id,"tick":workshop._world.get_tick_index()})
	var queued: Dictionary = workshop._queue_renaissance_route(compact)
	if not queued.get("accepted",false):
		report["route_refusal"] = queued
		return false
	return await drain()

func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	var key: String = {"tower":"fragmentation-tower","footing":"masonry-cascade","acid":"acid-undercut","recut":"recut-workshop"}.get(case_name,"fragmentation-tower")
	workshop._scenario = Gallery.scenario_for_key(key)
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	report["case"] = case_name
	report["engine"] = Engine.get_version_info()
	report["source_id"] = OS.get_environment("CYBERSAND_M5_SOURCE")
	report["runtime_sha256"] = FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")
	report["rapier_sha256"] = FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
	report["script_sha256"] = FileAccess.get_sha256("res://tests/test_owner_playthrough_m5.gd")
	report["recipe"] = workshop._gallery_recipe.duplicate(true)
	report["display"] = DisplayServer.get_name()
	observe("authored")
	await capture("before")
	match case_name:
		"tower":
			if await cut_and_release(2,true) and await cut_and_release(6,false):
				observe("mixed-cohort-ready")
				await capture("mixed-cohort-ready")
				intervals(360,"mixed continuation")
		"footing":
			# The first group is the owner's successful pre-contact control.
			workshop._gallery_support_group = 0
			report.inputs.append({"control":"Remove marked supports","group":0,"tick":1})
			report["early_removal"] = workshop._remove_gallery_supports()
			await drain()
			if intervals(338,"actual loaded rest"):
				observe("loaded-before-removal")
				await capture("loaded-before-removal")
				workshop._gallery_support_group = 1
				report.inputs.append({"control":"Remove marked supports","group":1,"tick":workshop._world.get_tick_index()})
				report["loaded_removal"] = workshop._remove_gallery_supports()
				await drain()
				observe("loaded-after-removal")
				intervals(120,"collapse after withdrawal")
		"acid":
			intervals(120,"supported rest before corrosion")
			observe("before-acid")
			await capture("before-acid")
			report.inputs.append({"control":"Add marked reagent","tick":workshop._world.get_tick_index()})
			report["reagent"] = workshop._add_gallery_reagent()
			await drain()
			var previous: int = 0
			for phase: int in [1,3,6,12,24,36,48,60,120,180,240,300,360]:
				if not intervals(phase-previous,"actual native Acid continuation"): break
				observe("acid-%d" % phase)
				await capture("acid-%d" % phase)
				previous = phase
		"recut":
			workshop._selected = 1
			if await cut_and_release(1,true):
				intervals(300,"released compact resting/contacting")
				workshop._set_renaissance_view(1)
				observe("resting-before-recut")
				for generation: int in range(2):
					workshop._present()
					var chosen: Dictionary = {}
					for compact: Dictionary in workshop._owner.m5_status().get("microfragments",[]):
						if int(compact.get("microfragment_atoms",compact.get("inventory",[]).size())) == (39 if generation==0 else 19):
							chosen = compact
							break
					if chosen.is_empty(): break
					var width: int = int(chosen.bounds[2])
					var height: int = int(chosen.bounds[3])
					var local := Vector2(float(width/2)+0.5,float(height/2)+0.5)
					var pose: Array = chosen.observation.pose
					var point: Vector2 = Transform2D(pose[2],Vector2(pose[0],pose[1]))*local
					var screen: Vector2 = workshop._origin+point*workshop._scale
					workshop._inspect_renaissance_cell(screen)
					report.inputs.append({"control":"Cut compact cell","generation":generation,"tick":workshop._world.get_tick_index()})
					workshop._split_selected()
					await drain()
					report.get_or_add("recuts",[]).append(workshop._last_compact_cut_receipt.duplicate(true))
					observe("recut-%d" % generation)
					if not workshop._last_compact_cut_receipt.get("accepted",false): break
					if not intervals(120,"children continuing after recut"): break
	observe("final")
	await capture("after")
	report["terminal_failure"] = workshop._terminal_interval_failure.duplicate(true)
	report["events"] = workshop._diagnostic_events.duplicate(true)
	report["final_status"] = workshop._owner.m5_status()
	report["completed_without_hold"] = not workshop._stopped
	report["qualification"] = qualify() if require_corrected else {"status":"OBSERVATION_ONLY","passed":false}
	if not output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(output_dir)
		var file: FileAccess = FileAccess.open(output_dir.path_join(case_name+".json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(report,"\t",true,true)); file.close()
	print("OWNER_PLAYTHROUGH_M5_RESULT ",JSON.stringify({"case":case_name,"completed_without_hold":not workshop._stopped,
		"native_tick":workshop._world.get_tick_index(),"terminal_reason":report.terminal_failure.get("reason",""),
		"observations":report.observations.size(),"output":output_dir,"qualification":report.qualification}))
	workshop._retire_world()
	workshop.free()
	quit(1 if require_corrected and not report.qualification.passed else 0)


func qualify() -> Dictionary:
	var failures: Array[String] = []
	if workshop._stopped: failures.append("actual gameplay entered HOLD")
	if case_name == "footing":
		var before: Dictionary = report.observations[1]
		var removed: Dictionary = report.observations[2]
		var after: Dictionary = report.observations.back()
		if int(before.tick)!=339 or int(after.tick)!=459: failures.append("wrong authored load/withdrawal interval")
		if int(before.counts[1])-int(removed.counts[1])!=60: failures.append("loaded support was not exactly removed")
		if before.counts[43]!=after.counts[43] or int(after.counts[43])!=1272: failures.append("coherent masonry census changed")
		if not workshop._cleared_support_groups.has(1): failures.append("successful support marker remains")
		for id: int in [2,6,10]:
			if not before.full[id-1].sleeping: failures.append("load %d was not at actual resting sleep" % id)
			if removed.full[id-1].sleeping: failures.append("load %d was not actually woken" % id)
			if float(after.full[id-1].position[1])-float(before.full[id-1].position[1])<8.0:
				failures.append("load %d did not physically descend after withdrawal" % id)
		for id: int in [3,7,11]:
			if absf(float(after.full[id-1].position[1])-float(before.full[id-1].position[1]))>0.1:
				failures.append("unchanged comparison pier %d drifted" % id)
	elif case_name == "acid":
		var before: Dictionary = report.observations[1]
		var after: Dictionary = report.observations.back()
		if bool(report.recipe.hold_sources): failures.append("sources are artificially suspended")
		if before.full.size()!=3 or after.full.size()<6: failures.append("native corrosion did not produce three continuing fragments")
		for body: Dictionary in before.full:
			if float(body.gravity_scale)<=0.0 or not body.sleeping: failures.append("source was not resting under real gravity")
		for body: Dictionary in after.full:
			if float(body.gravity_scale)<=0.0: failures.append("surviving material is suspended")
			if int(body.id)<=3 and absf(float(body.position[1])-float(before.full[int(body.id)-1].position[1]))>0.25:
				failures.append("counterweighted source lost ordinary physical footing")
			if int(body.id)>3 and float(body.position[1])<210.0: failures.append("severed arm did not fall to ground")
		var loss: int = 0
		for material: int in [7,43,62]:
			var removed: int = int(before.counts[material])-int(after.counts[material])
			if removed<1: failures.append("material %d was not dissolved by native Acid" % material)
			loss += removed
		var strength: int = 0
		for acid: Dictionary in after.acid_cells: strength += int(acid.state_a)
		if after.acid_cells.size()!=3 or strength!=3*255-24*loss: failures.append("Acid strength debit does not close structural dissolution")
	else:
		failures.append("this case currently records evidence without a correction qualification gate")
	return {"status":"PASS" if failures.is_empty() else "FAIL","passed":failures.is_empty(),"failures":failures}
