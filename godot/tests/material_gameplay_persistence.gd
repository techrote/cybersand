extends "res://tests/material_gameplay_application_observation.gd"

# Paired ordinary Workbench processes share only an explicitly isolated user
# profile. The writer saves edited authored geometry, resets it, then replaces
# the gallery. The fresh process reopens the actual named file, not a recipe.
const QUARRY := "mig001_flooded_quarry"
const OTHER := "mig001_saltworks_reservoir"
const SAVE_NAME := "mig002-qualification-quarry"
const SHELF := Rect2i(438,330,118,5)

func identity() -> Dictionary:
	var result: Dictionary = super.identity()
	result.persistence_driver = FileAccess.get_sha256("res://tests/material_gameplay_persistence.gd")
	return result

func digest(cells: PackedInt32Array) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(cells.to_byte_array())
	return hash.finish().hex_encode()

func install_recipe(id: String) -> bool:
	var previous := int(worker.paint_state().generation)
	if not check(_gallery.select_scene(id),"choose gallery recipe "+id): return false
	if not check(_gallery.load_selected().get("ok",false),"ordinary gallery replacement admitted "+id): return false
	var serial := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed(id,previous,serial): return false
	var state: Dictionary = bench.material_audition.material_gameplay_state()
	return check(state.get("scene_id","")==id and state.get("last_load",{}).get("status","")=="completed"
		and int(state.last_load.request_serial)==serial and int(state.last_load.generation)==int(worker.paint_state().generation)
		and state.get("last_intervention",{}).is_empty(),"gallery acknowledges only the new generation and clears prior intervention")

func write_start(path: String) -> bool:
	if not check(not FileAccess.file_exists(path),"isolated writer refuses an existing named user file"): return false
	if not await install_recipe(QUARRY): return false
	var initial := await capture(SHELF)
	if not check(initial.size()==SHELF.get_area() and initial.count(0)<initial.size(),"initial quarry shelf contains real native material"): return false
	var action: Dictionary = bench.material_audition.request_material_gameplay_intervention(QUARRY,0)
	if not check(action.get("ok",false),"ordinary shelf intervention admitted"): return false
	if not await until(settled,"edited shelf reaches native owner boundary"): return false
	var state: Dictionary = bench.material_audition.material_gameplay_state()
	if not check(state.last_intervention.get("receipt",{}).get("status","")=="completed","shelf intervention genuinely completes"): return false
	var edited := await capture(SHELF)
	if not check(edited.size()==initial.size() and edited.count(0)==edited.size() and edited!=initial,"native shelf is actually erased"): return false
	bench._name.text = SAVE_NAME
	if not check(bench.save_setup(),"ordinary Save start commits the edited authored start"): return false
	var saved := FileAccess.get_sha256(path)
	var loaded: Dictionary = Setup.read_named(SAVE_NAME)
	if not check(saved.length()==64 and loaded.has("setup") and loaded.setup.edits==bench.applied.edits,"named file validates and preserves the actual authored edits"): return false
	if not await install_recipe(QUARRY): return false
	var reset := await capture(SHELF)
	if not check(reset==initial and int(worker.paint_state().tick)==0,"same gallery entry restores initial shelf at tick zero"): return false
	if not await install_recipe(OTHER): return false
	var before: Dictionary = worker.paint_state()
	var wrong: Dictionary = bench.material_audition.request_material_gameplay_intervention(QUARRY,0)
	var after: Dictionary = worker.paint_state()
	if not check(not wrong.get("ok",false) and int(before.generation)==int(after.generation) and int(before.revision)==int(after.revision),"old gallery intervention refuses without modifying replacement World"): return false
	if not check(FileAccess.get_sha256(path)==saved,"reset and different gallery replacement preserve the named user file"): return false
	observations.append({"persistence_mode":"write","save_name":SAVE_NAME,"save_sha256":saved,
		"initial_shelf_sha256":digest(initial),"edited_shelf_sha256":digest(edited),"restored_shelf_sha256":digest(reset),
		"native_region":[438,330,118,5],"save_preserved":true,"old_intervention_refused":true})
	return true

func reopen_start(path: String) -> bool:
	var expected := OS.get_environment("MIG002_EXPECTED_SAVE_SHA")
	var initial_hash := OS.get_environment("MIG002_EXPECTED_INITIAL_SHA")
	var edited_hash := OS.get_environment("MIG002_EXPECTED_EDITED_SHA")
	if not check(expected.length()==64 and initial_hash.length()==64 and edited_hash.length()==64
		and FileAccess.get_sha256(path)==expected,"fresh process sees the exact producer save bytes"): return false
	var parsed: Dictionary = Setup.read_named(SAVE_NAME)
	if not check(parsed.has("setup"),"fresh process reads ordinary authored format"): return false
	var previous := int(worker.paint_state().generation)
	bench._name.text = SAVE_NAME
	if not check(bench.load_setup(),"ordinary named Load start admitted in a fresh process"): return false
	var serial := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("named-edited-quarry",previous,serial): return false
	if not check(bench.applied.edits==parsed.setup.edits,"reopened World retains saved authored edits"): return false
	var actual := await capture(SHELF)
	if not check(actual.size()==SHELF.get_area() and actual.count(0)==actual.size()
		and digest(actual)==edited_hash,"fresh native World contains the saved erased shelf"): return false
	var state: Dictionary = bench.material_audition.material_gameplay_state()
	var rejected: Dictionary = bench.material_audition.request_material_gameplay_intervention(QUARRY,0)
	if not check(state.get("scene_id","").is_empty() and not rejected.get("ok",false),"named edited start is not silently rebound to original recipe"): return false
	if not await install_recipe(QUARRY): return false
	var restored := await capture(SHELF)
	if not check(restored.size()==SHELF.get_area() and digest(restored)==initial_hash,"original gallery recipe restores its native initial shelf"): return false
	if not check(FileAccess.get_sha256(path)==expected,"fresh reopen and reset preserve exact named save bytes"): return false
	observations.append({"persistence_mode":"reopen","save_name":SAVE_NAME,"save_sha256":expected,
		"initial_shelf_sha256":initial_hash,"edited_shelf_sha256":digest(actual),"restored_shelf_sha256":digest(restored),
		"native_region":[438,330,118,5],"save_preserved":true,"old_intervention_refused":true})
	return true

func run() -> void:
	root.size = Vector2i(1280,800)
	source_identity = identity()
	var mode := OS.get_environment("MIG002_PERSISTENCE_MODE")
	if check(mode in ["write","reopen"],"explicit persistence case selected") and check(DisplayServer.get_name()!="headless","actual graphical Workbench required"):
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher")
		await scene_changed
		check(current_scene.launch("shared_workbench"),"ordinary Development workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		bench._extent[0].value = 1024
		bench._extent[1].value = 512
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready,"native Workbench ready",120000):
			bench.open_materials_lab()
			await process_frame
			_gallery = bench._materials_lab_panel.gameplay_panel
			bench._materials_lab_window.hide()
			var path := Setup._path(SAVE_NAME)
			if mode=="write":
				check(await write_start(path),"writer completed all persistence and replacement witnesses")
			else:
				check(await reopen_start(path),"fresh reader completed all persistence and reset witnesses")
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	check(identity()==source_identity,"source and runtime fingerprints unchanged")
	check(observations.size()==1,"exactly one completed persistence observation")
	_save_record()
	print("MIG002_PERSISTENCE_RESULT ",JSON.stringify({"mode":mode,"checks":checks,"failures":failures,"observations":observations.size()}))
	quit(1 if not failures.is_empty() else 0)
