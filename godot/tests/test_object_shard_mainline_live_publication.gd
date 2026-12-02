extends SceneTree

# Actual GUI gestures cross terrain/owned material under accepted publication,
# then exercise sleeping geometry and a replacement while intent is outstanding.
const InputFixture = preload("res://tests/support/object_shard_m4_live_input_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const StrataDocument = preload("res://scripts/depth/workbench_layer_document.gd")
var input: RefCounted
var f: RefCounted
var evidence: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _sleeping() -> bool:
	return not _sleeping_target().is_empty()

func _target() -> Dictionary:
	return f.moving_target(7) if f.coherent() else {}

func _sleeping_target() -> Dictionary:
	var target: Dictionary = _target()
	if target.is_empty() or not f.runtime().bridge.bodies.has(int(target.owner)): return {}
	var body: Dictionary = f.runtime().bridge.bodies[int(target.owner)]
	return target if bool(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING)) else {}

func _last_native() -> Dictionary:
	var results: Array = f.bench.object_shard_m4_port.results
	return {} if results.is_empty() else results.back().get("native_receipt",{}).duplicate(true)

func _capture() -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var output: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	var path: String = output.path_join("live-sleeping-cuts.png")
	var frame: Image = root.get_texture().get_image()
	f.expect(frame.save_png(path)==OK,"actual renderer framebuffer after repeated sleeping-body cuts retained")
	evidence.framebuffer = {"sha256":FileAccess.get_sha256(path),"size":frame.get_size(),
		"scope":"actual rendered Workbench capture; no physical monitor acceptance"}

func _run() -> void:
	input = InputFixture.new(self)
	f = input.f
	if not await f.open("editing_yard") or not await input.install_panel("sleeping"):
		await _finish(); return
	var publication: Dictionary = f.host.material_publication_status()
	f.expect(publication.get("backend")=="full" and int(publication.get("full_image_slots",0))==2,
		"ordinary accepted full two-slot material publication is active")
	var worker: int = f.host.simulation_worker.get_instance_id()
	var native: int = int(f.diagnostics().native_instance_id)
	input.select_tool(0,6)
	if not await input.tap(Vector2(164,458),MOUSE_BUTTON_RIGHT):
		await _finish(); return
	f.expect(_last_native().get("domain")=="terrain" and int(_last_native().get("removed_cells",0))>0,
		"ordinary eraser removes the actual terrain support through native acknowledgement")
	evidence.support_cut = _last_native()
	if not f.play() or not await f.until(func(): return f.body_count()>0,"support loss creates a real falling material owner"):
		await _finish(); return
	if not await f.until(func(): return not _target().is_empty(),"falling or settling material has a current visible native witness"):
		await _finish(); return
	var target: Dictionary = _target()
	input.select_tool(0,1)
	var before_admission: int = input.admitted_count()
	input.press(Vector2(target.position),MOUSE_BUTTON_RIGHT)
	if not await f.until(func(): return input.admitted_count()>before_admission,"held eraser receives live structural admission"):
		input.release(true); await _finish(); return
	input.move(Vector2(target.position)+Vector2(7,0))
	if not await f.until(func(): return input.admitted_count()>=before_admission+2,"continued drag receives another bounded native service"):
		input.release(true); await _finish(); return
	input.release(true)
	var released_serial: int = input.admission_serial()
	if not await input.drain(): await _finish(); return
	if not await f.advance(12,"native simulation continues after releasing the continuous erase"):
		await _finish(); return
	f.expect(input.admission_serial()==released_serial,"released drag admits no delayed tail during continuing publication")
	f.expect(f.host.simulation_worker.get_instance_id()==worker and int(f.diagnostics().native_instance_id)==native,
		"terrain and body editing share the original native owner")
	if not await f.until(_sleeping,"real Rapier fragment settles to a sleeping state") or not await f.pause():
		await _finish(); return
	evidence.sleep_before = f.diagnostics()
	var initial_wood: int = f.material_count(7)
	var erased: int = 0
	var cuts: Array[Dictionary] = []
	for repeat: int in range(3):
		if repeat>0:
			if not f.play() or not await f.until(_sleeping,"edited target body naturally returns to sleep") \
				or not await f.pause(): await _finish(); return
		target = _sleeping_target()
		if not f.expect(not target.is_empty(),"fresh visible cut target is the same actually sleeping Rapier body"):
			await _finish(); return
		if not await input.tap(Vector2(target.position),MOUSE_BUTTON_RIGHT):
			await _finish(); return
		var receipt: Dictionary = _last_native()
		f.expect(int(receipt.get("owner",-1))==int(target.owner) and int(receipt.get("removed_cells",0))>0 \
			and int(receipt.get("geometry_rebuilds",-1))==1,
			"each repeated owned cut has one real material debit and collider reconstruction")
		var body: Dictionary = f.runtime().bridge.bodies.get(int(target.owner),{})
		var sleeping_after: bool = not body.is_empty() and bool(PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING))
		f.expect(not body.is_empty() and not sleeping_after,"changed sleeping-body geometry wakes the exact surviving Rapier body")
		erased += int(receipt.get("removed_cells",0))
		cuts.append({"target":target,"sleeping_before":true,"sleeping_after":sleeping_after,"native_receipt":receipt})
		if not await f.pause(): await _finish(); return
	f.expect(f.material_count(7)==initial_wood-erased,"independent visible inventory equals exact acknowledged body debits")
	evidence.repeated_cuts = cuts
	await _capture()
	f.bench._tool.select(0)
	f.bench._brush.value = 2
	f.expect(f.bench.paint(Vector2i(340,100),CyberCellWorld.SAND),"ordinary Sand painting stays available beside edited owned material")
	if not f.play() or not await f.advance(3,"ordinary terrain painting and structural publication progress together") \
		or not await f.pause():
		await _finish(); return
	await f.validate_quantity_ledger()
	f.validate_physics()

	# Both the visible entry point and the saved layered-document route must
	# refuse the unsupported combination before replacing any native owner.
	var generation: int = int(f.diagnostics().world_generation)
	var visible: Dictionary = f.runtime().visible_observation()
	f.bench.open_strata()
	f.expect("structur" in f.bench.message.to_lower(),"visible Strata entry explains active structural-owner refusal")
	var document: Dictionary = StrataDocument.default_document(Vector2i(512,512))
	var layered_name := "objectshard-mainline-layered-refusal"
	f.expect(StrataDocument.write_named(layered_name,f.bench.applied,{}, {},document).is_empty(),
		"a real valid saved layered authored file supplies the adversarial Load route")
	f.bench._name.text = layered_name
	f.expect(not f.bench.load_setup(),"saved layered Load cannot bypass the structural-owner admission boundary")
	f.expect(int(f.diagnostics().world_generation)==generation and f.runtime().visible_observation()==visible \
		and not f.bench.busy(),"refused layered Load leaves native identity, materials and active bodies unchanged")
	f.expect(not f.runtime().can_preserve_world(),"live detached inventory refuses a preservation operation without a continuation codec")

	var authored_name := "objectshard-mainline-authored-start"
	f.bench._name.text = authored_name
	f.expect(f.bench.save_setup(),"ordinary authored-start save remains available after body cuts")
	var saved: Dictionary = Setup.read_named(authored_name)
	f.expect(saved.has("setup") and not saved.setup.has("object_shards") and not saved.setup.has("moving_inventory"),
		"saved start does not claim persistence of damaged live body state")
	target = _target()
	var retired_target: Dictionary = target.duplicate(true)
	var retired_observation: Dictionary = f.runtime().visible_observation().duplicate(true)
	if not f.expect(not target.is_empty(),"replacement adversary retains an authentic old visible body witness"):
		await _finish(); return
	input.select_tool(0,1)
	if not f.play(): await _finish(); return
	var before_retirement: int = input.admitted_count()
	input.press(Vector2(target.position),MOUSE_BUTTON_RIGHT)
	input.move(Vector2(target.position)+Vector2(8,0))
	if not await f.until(func(): return input.admitted_count()>before_retirement \
		and f.bench.object_shard_m4_port.pending_count()>0,
		"replacement captures an admitted native edit still awaiting its acknowledged completion"):
		input.release(true); await _finish(); return
	evidence.retirement_edit_state = f.bench.object_shard_edit_diagnostics()
	evidence.retirement_native_state = f.diagnostics()
	if not f.expect(f.bench.restore_start(),"ordinary replacement cancels pending pointer intent and retires structural ownership") \
		or not await f.until(f.installed,"replacement native authored World installs"):
		input.release(true); await _finish(); return
	input.release(true)
	var replacement_serial: int = input.admission_serial()
	if not f.play() or not await f.until(func(): return int(f.diagnostics().get("world_generation",0))>generation,
		"replacement has a fresh actual native generation") or not await f.pause():
		await _finish(); return
	f.expect(input.admission_serial()==replacement_serial and f.bench._object_shard_pointer_tool==-1 \
		and f.bench.object_shard_m4_port.pending_count()==0,"no old held stroke survives source replacement")
	var fresh_generation: int = int(f.diagnostics().world_generation)
	var stale: Dictionary = f.bench.object_shard_m4_action(retired_target.position,"erase",retired_observation,retired_target)
	f.expect(not stale.get("ok",false) and f.bench.object_shard_m4_port.pending_count()==0 \
		and int(f.diagnostics().world_generation)==fresh_generation,"retired visible body identity cannot mutate the replacement World")
	evidence.stale_refusal = stale
	f.bench._name.text = authored_name
	if not f.expect(f.bench.load_setup(),"saved authored start reopens through its ordinary owner replacement") \
		or not await f.until(f.installed,"saved authored start is installed"):
		await _finish(); return
	if not f.play() or not await f.until(func(): return int(f.diagnostics().get("world_generation",0))>fresh_generation,
		"authored reopen owns another fresh fenced native generation") or not await f.pause():
		await _finish(); return
	evidence.final = f.diagnostics()
	evidence.authored_save_sha256 = FileAccess.get_sha256(Setup._path(authored_name))
	await _finish()

func _finish() -> void:
	if input != null and input.button != 0: input.release(true)
	if f != null and f.host != null:
		f.validate_display()
		evidence.display_coherence = f.display_witness()
		evidence.inventory_witnesses = f.inventory_witnesses
		evidence.editing = f.bench.object_shard_edit_diagnostics()
		evidence.pointer_events = input.events
		await f.close()
	print(JSON.stringify({"schema":"objectshard-mainline-live-publication-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":f.checks,"failures":f.failures,"evidence":evidence,
		"scope":"real GUI terrain/body edits, full publication, sleeping geometry, refused layered Load and structural preservation, cancellation and authored reopen; no live-state persistence claim"}))
	quit(0 if f.failures.is_empty() else 1)
