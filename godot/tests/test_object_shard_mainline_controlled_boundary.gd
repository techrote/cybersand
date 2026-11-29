extends SceneTree

# Controlled callback ordering with the real ordinary worker, World, Main and
# Rapier. No snapshot, ACK, ownership receipt or successful action is supplied
# by this observer. Automatic Main callbacks are restored before final census.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var f: RefCounted
var evidence: Dictionary = {}
var callbacks_controlled: bool = false

func _initialize() -> void:
	_run.call_deferred()

func _packet(packet: Variant) -> Dictionary:
	if packet == null: return {}
	return {"serial":packet.serial,"tick":packet.tick_index,
		"physics_world_generation":packet.physics_world_generation,
		"simulation_world_revision":packet.simulation_world_revision,
		"render_world_generation":packet.render_world_generation,
		"world_revision":packet.world_revision,"render_serial":packet.render_snapshot_serial,
		"patch_bytes":packet.render_patch_cells.size(),"failed":packet.simulation_failed}

func _observe() -> Dictionary:
	# take_latest_snapshot only locks, reads the immutable mailbox and unlocks;
	# it does not dequeue, acknowledge, publish, edit or touch native World.
	var mailbox: Variant = f.host.simulation_worker.take_latest_snapshot(-1)
	return {"observed_usec":Time.get_ticks_usec(),"mailbox":_packet(mailbox),
		"consumed":_packet(f.host.latest_snapshot),"frame":{
			"world_generation":f.frame().get("world_generation",-1),
			"world_revision":f.frame().get("world_revision",-1),
			"tick":f.frame().get("tick",-1),
			"publication_sequence":f.frame().get("publication_sequence",-1)},
		"uploaded":{"generation":f.host.last_uploaded_world_generation,
			"revision":f.host.last_uploaded_revision,
			"serial":f.host.last_uploaded_render_snapshot_serial},
		"phase":f.runtime().phase,"physics_ready":f.runtime().physics_ready(),
		"manual_steps":f.host.rapier_bridge.manual_step_count(),
		"physical_intervals":f.runtime().physical_intervals,
		"motion_lease":f.runtime()._motion_lease,
		"pending_serial":f.runtime()._pending_serial,
		"coherent":f.coherent(),"paint":f.host.simulation_worker.paint_state()}

func _matching(value: Dictionary) -> bool:
	var packet: Dictionary = value.mailbox
	var frame: Dictionary = value.frame
	return not packet.is_empty() and not packet.failed \
		and int(packet.tick)==int(frame.tick) \
		and int(packet.physics_world_generation)==int(frame.world_generation) \
		and int(packet.simulation_world_revision)==int(frame.world_revision) \
		and int(packet.render_world_generation)==int(frame.world_generation) \
		and int(packet.world_revision)==int(frame.world_revision)

func _run() -> void:
	f = Fixture.new(self)
	if DisplayServer.get_name()=="headless": root.size = Vector2i(1920,1080)
	if not await f.open("tower"): await _finish(); return
	# This case explicitly qualifies the selected immediate full/two-slot
	# policy. Other fixtures exercise deadline and step holds. The observer
	# never changes a publisher or forces a snapshot/upload/acknowledgement.
	evidence.publication_policy = {"material":f.host.material_publication_status(),
		"deadline":f.host.material_deadline_status(),"steps":f.host.material_step_status(),
		"deadline_environment":OS.get_environment("CYBERSAND_DIAG_MATERIAL_DEADLINE_HZ"),
		"step_environment":OS.get_environment("CYBERSAND_DIAG_MATERIAL_STEP_INTERVAL")}
	if not f.expect(evidence.publication_policy.material.get("backend")=="full" \
		and int(evidence.publication_policy.material.get("full_image_slots",0))==2 \
		and not bool(evidence.publication_policy.deadline.get("enabled",true)) \
		and not bool(evidence.publication_policy.steps.get("enabled",true)),
		"actual selected full two-slot publication uses the supported immediate policy"):
		await _finish(); return
	if not f.expect(f.bench.place("runner",Vector2(342,420)),"ordinary runner placement is admitted") \
		or not await f.until(f.installed,"ordinary actor and native World installed"):
		await _finish(); return
	if not f.play() or not await f.until(func(): return f.runtime().owns_terrain(),"real structural native owner attached") \
		or not await f.pause():
		await _finish(); return
	if not await f.cut_supports("tower",2) or not f.play() \
		or not await f.until(func(): return f.body_count()>0,"real tower detaches before controlled ordering") \
		or not await f.pause():
		await _finish(); return
	evidence.setup = _observe()
	evidence.initial_wood = f.material_count(7)
	evidence.initial_brick = f.material_count(43)
	f.expect(f.material_count(CyberCellWorld.SAND)==0,"controlled footprint starts with no Sand")
	f.host.set_process(false)
	f.host.set_physics_process(false)
	callbacks_controlled = true
	var start_tick: int = f.tick()
	var start_revision: int = int(f.frame().world_revision)
	f.bench._brush.value = 2
	evidence.paint_admitted = f.bench.paint(Vector2i(456,80),CyberCellWorld.SAND)
	if not f.expect(bool(evidence.paint_admitted),"ordinary worker queue admits thirteen actual Sand cells") \
		or not f.play():
		await _finish(); return
	var observations: Array[Dictionary] = []
	var ready: bool = false
	var observations_total: int = 0
	var deadline: int = Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec()<deadline and not f.host.simulation_worker.has_failed():
		# Service only genuine already-admitted native/Rapier work. The real
		# production physics callback is the sole source of each next interval.
		f.runtime().poll(f.host)
		var now: Dictionary = _observe()
		observations_total += 1
		if observations.size()<128: observations.append(now)
		if int(now.frame.tick)>start_tick and int(now.frame.world_revision)>start_revision \
			and bool(now.physics_ready) and _matching(now) \
			and not bool(now.paint.get("legacy_busy",true)):
			ready = true
			evidence.before_boundary = now
			break
		if not (bool(now.physics_ready) and int(now.frame.tick)>start_tick):
			f.host._physics_process(1.0/60.0)
		await process_frame
	evidence.ordering_observations = observations
	evidence.ordering_observations_total = observations_total
	evidence.ordering_observations_omitted = observations_total-observations.size()
	if not f.expect(ready,"real completed native interval and matching ordinary mailbox are available before next physics callback"):
		await _finish(); return
	var before: Dictionary = evidence.before_boundary
	f.expect(int(before.consumed.serial)<int(before.mailbox.serial),
		"read-only mailbox observation leaves the prior Main packet unconsumed")
	f.expect(int(before.mailbox.patch_bytes)>0,
		"new ordinary mailbox contains authentic changed material payload")
	# This is an allowed ordering when physics callbacks precede _process.
	# Both lanes invoke the exact production callback with the same real owner.
	f.host._physics_process(1.0/60.0)
	evidence.after_boundary = _observe()
	var after: Dictionary = evidence.after_boundary
	f.expect(int(after.manual_steps)>int(before.manual_steps),
		"next interval performs actual Main-owned Rapier work")
	f.expect(int(after.consumed.serial)>=int(before.mailbox.serial),
		"next interval consumes its already-published ordinary completion")
	f.expect(int(after.uploaded.generation)==int(before.frame.world_generation) \
		and int(after.uploaded.revision)==int(before.frame.world_revision) \
		and int(after.uploaded.serial)>=int(before.mailbox.render_serial),
		"selected immediate publication receives the matching material before next physical interval")
	f.expect(f.coherent() and f.material_count(CyberCellWorld.SAND)==13,
		"actual uploaded image contains all thirteen Sand cells at that boundary")
	await _finish()

func _library_input(manifest: String) -> Dictionary:
	var platform: String = OS.get_name().to_lower()
	var result := {"manifest":manifest,"manifest_sha256":FileAccess.get_sha256(manifest),
		"platform":platform,"path":"","sha256":""}
	if platform not in ["linux","windows"]: return result
	var config := ConfigFile.new()
	if config.load(manifest)!=OK: return result
	# Both supported build modes select the same installed byte identity.
	var debug: String = str(config.get_value("libraries",platform+".debug.x86_64",""))
	var release: String = str(config.get_value("libraries",platform+".release.x86_64",""))
	if debug.is_empty() or debug!=release: return result
	result.path = debug if debug.begins_with("res://") else manifest.get_base_dir().path_join(debug)
	result.sha256 = FileAccess.get_sha256(result.path)
	return result

func _finish() -> void:
	if f != null and f.host != null and callbacks_controlled:
		f.host.set_process(true)
		f.host.set_physics_process(true)
		callbacks_controlled = false
		if await f.pause():
			var inventory: Dictionary = await f.validate_quantity_ledger()
			var raw: Variant = inventory.get("raw_world_material_counts",PackedInt64Array())
			if bool(evidence.get("paint_admitted",false)):
				f.expect(raw.size()>2 and int(raw[2])==13,"final independent native inventory retains exactly thirteen Sand cells")
			else:
				evidence.final_sand_check_omitted = "ordinary paint was not admitted; preserve the earlier setup failure"
			if evidence.has("initial_wood") and evidence.has("initial_brick"):
				f.expect(f.material_count(7)==int(evidence.initial_wood) and f.material_count(43)==int(evidence.initial_brick),
					"controlled scheduling preserves all structural Wood and Brick")
			else:
				evidence.final_structural_comparison_omitted = "initial material census was not established"
			f.validate_physics()
			evidence.final_inventory = inventory
		else:
			evidence.final_inventory_omitted = "the genuine final pause barrier failed"
	else:
		evidence.final_inventory_omitted = "controlled callbacks were not entered; preserve the earlier setup failure"
	evidence.library_inputs = {
		"native":_library_input("res://addons/cybersand_native/cybersand_native.gdextension"),
		"rapier":_library_input("res://addons/godot-rapier2d/godot-rapier2d.gdextension")}
	f.expect(str(evidence.library_inputs.native.sha256).length()==64 \
		and str(evidence.library_inputs.rapier.sha256).length()==64,
		"both actual platform native libraries have retained byte hashes")
	evidence.input_hashes = {"main":FileAccess.get_sha256("res://scripts/main.gd"),
		"worker":FileAccess.get_sha256("res://scripts/simulation_worker.gd"),
		"observer":FileAccess.get_sha256("res://tests/test_object_shard_mainline_controlled_boundary.gd"),
		"native":evidence.library_inputs.native.sha256,"rapier":evidence.library_inputs.rapier.sha256}
	var result := {"schema":"objectshard-controlled-real-mailbox-boundary-v1",
		"scope":"controlled ordering of actual Main callbacks with real native worker and Rapier; separate from ordinary autonomous graphical qualification",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"base_source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":f.checks,"failures":f.failures,"evidence":evidence}
	var output: String = OS.get_environment("CYBERSAND_CONTROLLED_BOUNDARY_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result)+"\n")
	print(JSON.stringify(result))
	var failed: bool = not f.failures.is_empty()
	await f.close()
	quit(1 if failed else 0)
