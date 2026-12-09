extends "res://tests/test_workbench_wave.gd"

# Additional real-owner regression. The original Wave1274 fixture remains
# unchanged. A supported slow render-publication setting exposes the ordering
# between one completed native Step and the material image that its UI retains.
# No direct native calls, worker-private writes or forced draw synchronization.
var material_observations: Array[Dictionary] = []

func bytes_sha(bytes: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish().hex_encode()

func state_row(label: String) -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	return {"label":label,"time_usec":Time.get_ticks_usec(),
		"generation":generation(),"tick":snapshot.tick_index,"snapshot_serial":snapshot.serial,
		"simulation_revision":snapshot.simulation_world_revision,"render_revision":snapshot.world_revision,
		"render_serial":snapshot.render_snapshot_serial,"render_tick":snapshot.render_tick_index,
		"render_generated_usec":snapshot.render_generated_usec,
		"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision,"uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"step_pending":panel.step_pending,"step_serial":panel.step_serial,
		"physical_owner":host.physical_actor_session!=null,
		"paused_step_disposition":host.simulation_worker.paint_state().get("paused_step_disposition",{}),
		"image_sha256":bytes_sha(host.image.get_data()),
		"current_sha256":bytes_sha(host._presentation_current_bytes),
		"previous_sha256":bytes_sha(host._presentation_previous_bytes),
		"wave":wave().duplicate(true)}

func image_current() -> bool:
	return host.latest_snapshot != null and host.last_uploaded_world_generation == generation() \
		and host.latest_snapshot.world_revision == host.latest_snapshot.simulation_world_revision \
		and host.last_uploaded_revision == host.latest_snapshot.simulation_world_revision

func one_step(label: String, moving: bool) -> bool:
	if not await until(func() -> bool: return idle() and image_current() \
		and bool(host.simulation_worker.paint_state().get("paused",false)),label+" baseline is published and paused"): return false
	var before := state_row(label+"_before")
	material_observations.append(before)
	if not require(panel.step_once(),label+" original Step admitted"): return false
	require(not panel.apply_liquids() and panel.step_pending and generation()==int(before.generation),
		label+" in-flight Step refuses a competing owner transaction")
	if not await until(func() -> bool: return idle() and host.latest_snapshot.tick_index == int(before.tick)+1,
		label+" original Step acknowledgement"): return false
	var completed := state_row(label+"_acknowledged")
	material_observations.append(completed)
	require(int(completed.generation)==int(before.generation) and int(completed.tick)==int(before.tick)+1,
		label+" one native tick in the retained owner")
	require(not host.simulation_worker.has_failed() and not host.latest_snapshot.simulation_failed,
		label+" native owner remains healthy")
	require(completed.wave.water_quantity==before.wave.water_quantity,label+" exact native Water quantity retained")
	require(image_current(),label+" Step acknowledges the current material image")
	require(completed.image_sha256==completed.current_sha256,label+" immutable publication matches CPU image")
	if moving:
		require(int(completed.simulation_revision)>int(before.simulation_revision),label+" actual native material change")
		require(completed.image_sha256!=before.image_sha256,label+" material image changes with the completed Step")
	else:
		require(int(completed.simulation_revision)==int(before.simulation_revision),label+" unchanged native revision")
		require(completed.image_sha256==before.image_sha256 and int(completed.uploaded_serial)==int(before.uploaded_serial),
			label+" unchanged Step requires no new material upload")
	# Preserve the diagnostic consequence of an early acknowledgement. This
	# ordinary wait is within the unchanged registered watchdog and grants no
	# acceptance to the failed acknowledgement predicate above.
	if not await until(image_current,label+" eventual current material publication"): return false
	var settled := state_row(label+"_published")
	material_observations.append(settled)
	require(settled.wave==completed.wave and int(settled.tick)==int(completed.tick),
		label+" later material publication executes no additional native tick")
	return true

func install_material_fixture(moving: bool) -> bool:
	var recipe: Dictionary = Setup.fresh(panel._liquids.bridge.default_liquid_policy(),Vector2i(512,512))
	recipe.edits = [[0,220,256,4,Setup.WALL],[0,0,4,220,Setup.WALL],[252,0,4,220,Setup.WALL]]
	if moving: recipe.edits.append_array([[4,100,96,120,Setup.WATER],[100,180,152,40,Setup.WATER]])
	var before := generation()
	return require(panel.apply(recipe),"ordinary material fixture requested") \
		and await installed_after(before,"ordinary material fixture")

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,900)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	if "--workbench" not in OS.get_cmdline_user_args(): current_scene.launch("shared_workbench")
	await scene_changed
	host=current_scene
	panel=host.shared_workbench
	if await until(idle,"ordinary Workbench installed"):
		host.workbench_water_options.workbench_wave_flow=true
		host.workbench_water_options.workbench_worker_threads=1
		for key: String in TUNING: host.workbench_water_options["workbench_wave_"+key]=TUNING[key]
		# Existing public rendering control only. Native60Hz, manual Step count,
		# worker250us polling and scientific configuration remain unchanged.
		host.render_snapshot_hz=1
		host.simulation_worker.set_render_snapshot_hz(1)
		if await install_material_fixture(true): await one_step("moving_wave",true)
		if await install_material_fixture(false): await one_step("unchanged_wall",false)
	var result := {"schema":"cybersand.workbench.step-material-completion.v1","checks":checks,
		"failures":failures,"observations":material_observations,"render_snapshot_hz":1,
		"platform":OS.get_name(),"engine":Engine.get_version_info().string,
		"scope":"Real Main/native Step and immutable material publication; no graphical, timing or Mature acceptance"}
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	print("WORKBENCH_STEP_MATERIAL_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
