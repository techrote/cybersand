extends SceneTree

# An actual completed GUI edit establishes the old presentation latch. A real
# replacement then attaches while only the Workbench child process is withheld.
# Main, native worker and Rapier keep running; no owner identity, admission or
# successful native/presentation receipt is supplied by this headless observer.
const InputFixture = preload("res://tests/support/object_shard_m4_live_input_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var input: RefCounted
var f: RefCounted
var evidence: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _identity() -> Dictionary:
	var caps: Dictionary = f.runtime().capabilities
	return {"port_generation":f.bench.object_shard_m4_port.generation,
		"world_generation":caps.get("world_generation",0),"session":caps.get("session",0),
		"world_incarnation":caps.get("world_incarnation",0),"owner_epoch":caps.get("owner_epoch",0),
		"shard_session":caps.get("shard_session",0),"transport_generation":caps.get("transport_generation",0)}

func _publication(value: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in ["publication_sequence","world_generation","world_revision","render_serial","tick", "next_transaction", "session", "owner_epoch", "shard_session", "world_incarnation", "transport_generation"]:
		result[key] = value.get(key)
	return result

func _snapshot() -> Dictionary:
	var port: RefCounted = f.bench.object_shard_m4_port
	return {"observed_usec":Time.get_ticks_usec(),"paused":f.host.paused,
		"bench_processing":f.bench.is_processing(),"capabilities":f.runtime().capabilities.duplicate(true),
		"current_identity":_identity(),"diagnostic_identity":f.bench._object_shard_diagnostic_identity.duplicate(true),
		"editing":f.bench.object_shard_edit_diagnostics(),"last_presented_action":f.bench._object_shard_last_presented_action,
		"publication":_publication(f.runtime().publication),"owner_frame":_publication(f.frame()),
		"physics_ready":f.runtime().physics_ready(),"coherent":f.coherent(),
		"port_latest_edit_presented":port.latest_edit_presented(f.runtime().publication,f.runtime().capabilities),
		"pending_count":port.pending_count(),"results":port.results.duplicate(true),
		"last_native_delivery":port._latest_edit_delivery.duplicate(true),
		"uploaded_world_generation":f.host.last_uploaded_world_generation,
		"uploaded_world_revision":f.host.last_uploaded_revision,
		"uploaded_render_serial":f.host.last_uploaded_render_snapshot_serial,
		"native_tick":f.tick(),"physical_steps":f.runtime().physical_steps,
		"physical_intervals":f.runtime().physical_intervals,"message":f.bench.message}

func _run() -> void:
	input = InputFixture.new(self)
	f = input.f
	if not await f.open("editing_yard") or not await input.install_panel("sleeping"):
		await _finish(); return
	evidence.publication_policy = f.host.material_publication_status()
	if not f.expect(evidence.publication_policy.get("backend")=="full" \
		and int(evidence.publication_policy.get("full_image_slots",0))==2,
		"actual accepted full two-slot publication remains selected"):
		await _finish(); return
	# Establish a genuine previous completion before controlling callback order.
	if not await f.until(func(): return _identity()==f.bench._object_shard_diagnostic_identity,
		"ordinary child callback observes the first actual owner identity"):
		await _finish(); return
	input.select_tool(0,6)
	if not await input.tap(Vector2(164,458),MOUSE_BUTTON_RIGHT):
		await _finish(); return
	evidence.previous_completion = _snapshot()
	if not f.expect(f.bench._object_shard_last_presented_action>0 \
		and int(evidence.previous_completion.editing.counts.get("presented",0))==1,
		"genuine previous GUI transaction establishes a completed presentation latch"):
		await _finish(); return
	var authored: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],[140,440,48,12,7],[162,452,4,12,1]]
	if not f.expect(f.bench.apply(authored),"actual sleeping panel replacement is admitted"):
		await _finish(); return
	evidence.after_retirement = _snapshot()
	f.expect(f.bench._object_shard_last_presented_action==0 \
		and int(evidence.after_retirement.current_identity.port_generation)>int(evidence.previous_completion.current_identity.port_generation),
		"actual owner retirement clears its completed action latch before any replacement input")
	if not await f.until(f.installed,"actual replacement World is installed"):
		await _finish(); return
	evidence.before_withholding = _snapshot()
	f.bench.set_process(false)
	f.bench.set_camera(2)
	if not f.play() or not await f.until(func(): return f.runtime().owns_terrain(),"real new structural owner attaches while only child process is withheld") \
			or not await f.pause():
		await _finish(); return
	evidence.before_inventory = await f.validate_quantity_ledger()
	evidence.before_press = _snapshot()
	if not f.expect(_identity()!=f.bench._object_shard_diagnostic_identity,"controlled real attachment leaves the child observer identity stale before input"):
		await _finish(); return
	if not f.expect(f.whole_canvas_coherent() and f.material_count(1)==27408 and f.material_count(7)==576,
		"independent coherent authored census has all 27408 Wall and 576 Wood cells"):
		await _finish(); return
	input.select_tool(0,6)
	var before_admission: int = input.admitted_count()
	input.press(Vector2(164,458),MOUSE_BUTTON_RIGHT)
	evidence.after_press = _snapshot()
	if not f.expect(input.admitted_count()==before_admission+1 and f.bench.object_shard_m4_port.pending_count()==1,
		"one actual GUI press receives one real bounded native admission before the child callback"):
		input.release(); await _finish(); return
	input.release()
	evidence.after_release = _snapshot()
	f.bench.set_process(true)
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0 \
			and not f.bench.object_shard_m4_port.results.is_empty() and f.runtime().physics_ready() \
			and f.coherent() and f.bench.object_shard_m4_port.latest_edit_presented(f.runtime().publication,f.runtime().capabilities),
		"actual native ACK and later coherent material publication complete independently of the diagnostic latch"):
		await _finish(); return
	evidence.after_real_completion = _snapshot()
	var terminal: Dictionary = f.bench.object_shard_m4_port.results.back()
	var native: Dictionary = terminal.get("native_receipt",{})
	f.expect(terminal.get("ok")==true and terminal.get("outcome")=="Applied" and native.get("domain")=="terrain" \
		and int(native.get("removed_cells",-1))==46 and int(native.get("changed_cells",-1))==46 \
		and int(native.get("geometry_rebuilds",-1))==0,"actual terrain transaction acknowledges exactly 46 removed cells and no body geometry rebuild")
	f.expect(int(f.runtime().publication.get("next_transaction",-1))>int(native.get("transaction_id",-1)),
		"independent visible transaction ordering is later than the actual applied transaction")
	f.expect(f.material_count(1)==27408-46 and f.material_count(7)==576 and f.body_count()==0,
		"actual coherent visible image has the exact 46-cell Wall debit and unchanged Wood")
	evidence.after_inventory = await f.validate_quantity_ledger()
	f.expect(int(evidence.after_inventory.get("raw_world_material_counts",[])[1])==27408-46 \
		and int(evidence.after_inventory.get("raw_world_material_counts",[])[7])==576,
		"independent raw native grid confirms the exact 46-cell debit and unchanged Wood")
	var editing: Dictionary = f.bench.object_shard_edit_diagnostics()
	f.expect(evidence.after_press.diagnostic_identity==evidence.after_press.current_identity \
		and int(evidence.after_press.editing.counts.get("attempt",0))==1 \
		and int(evidence.after_press.editing.counts.get("admitted",0))==1,
		"actual input synchronizes owner identity before retaining its attempt and admission")
	f.expect(int(editing.get("counts",{}).get("attempt",0))==1 and int(editing.get("counts",{}).get("admitted",0))==1 \
		and int(editing.get("counts",{}).get("receipt",0))==1 and int(editing.get("counts",{}).get("presented",0))==1 \
		and editing.get("pending",{}).is_empty(),
		"genuine attempt admission receipt and coherent presentation survive the next child callback once each")
	f.expect(f.bench._object_shard_last_presented_action==int(terminal.get("action_id",-1)) \
		and "presented" in f.bench.message and not "presentation pending" in f.bench.message,
		"completion latch and user-facing status describe the actual acknowledged coherent transaction")
	f.expect(f.tick()==int(evidence.before_press.native_tick) and f.runtime().physical_steps==int(evidence.before_press.physical_steps) \
		and f.runtime().physical_intervals==int(evidence.before_press.physical_intervals),
		"paused edit and observation advance no native chemistry or Rapier interval")
	evidence.final = _snapshot()
	await _finish()

func _finish() -> void:
	if f != null and f.host != null:
		if is_instance_valid(f.bench): f.bench.set_process(true)
		if input.button!=0 and is_instance_valid(f.bench): input.release(true)
		f.validate_display()
		evidence.display_coherence = f.display_witness()
		evidence.inventory_witnesses = f.inventory_witnesses
		evidence.pointer_events = input.events
		await f.close()
	var result: Dictionary = {"schema":"objectshard-mainline-input-identity-v1", "source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scope":"controlled headless real GUI/native-owner replacement and diagnostic completion lineage; separate from autonomous graphical qualification",
		"checks":f.checks,"failures":f.failures,"evidence":evidence}
	var output: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("receipt.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")+"\n"); file.close()
	print(JSON.stringify(result))
	quit(0 if f.failures.is_empty() else 1)
