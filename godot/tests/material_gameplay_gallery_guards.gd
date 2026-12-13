extends "res://tests/material_gameplay_application_observation.gd"

# Real Workbench cancellation witness: a prior successful native receipt must
# never be reused for the next intervention cancelled during PAINT planning.
func run() -> void:
	source_identity = identity()
	check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher")
	await scene_changed
	check(current_scene.launch("shared_workbench"),"ordinary Development workbench")
	await scene_changed
	host = current_scene
	bench = host.shared_workbench
	worker = host.simulation_worker
	editor = bench.paint_editor
	panel = bench._ensure_art_batches()
	art = panel.executor
	if await until(ready,"native Workbench ready",120000):
		bench.open_materials_lab()
		await process_frame
		_gallery = bench._materials_lab_panel.gameplay_panel
		_gallery.select_scene("mig001_flooded_quarry")
		var previous := int(worker.paint_state().generation)
		var loaded: Dictionary = _gallery.load_selected()
		var serial := int(host.pending_microscenario_apply.get("serial",0))
		if check(loaded.get("ok",false),"gallery load admitted") and await laboratory_installed("mig001_flooded_quarry",previous,serial):
			bench._materials_lab_window.hide()
			var admitted: Dictionary = bench.material_audition.material_gameplay_state()
			var receipt: Dictionary = admitted.get("last_load",{})
			check(admitted.get("scene_id","")=="mig001_flooded_quarry" \
				and receipt.get("status","")=="completed" \
				and int(receipt.get("previous_generation",-1))==previous \
				and int(receipt.get("request_serial",-1))==serial \
				and int(receipt.get("generation",-1))==int(worker.paint_state().generation) \
				and int(receipt.get("generation",-1))==int(host.latest_snapshot.physics_world_generation), \
				"gallery binding acknowledges exactly the admitted serial and generation")
			var refused: Dictionary = bench.material_audition.request_material_audition_demo("mig001_nonexistent_recipe")
			var retained: Dictionary = bench.material_audition.material_gameplay_state()
			check(not refused.get("ok",false) and retained.get("scene_id","")==admitted.get("scene_id","") \
				and retained.get("last_load",{})==receipt \
				and int(retained.get("generation",-1))==int(admitted.get("generation",-1)), \
				"immediate recipe refusal preserves the healthy acknowledged gallery binding")
			var first: Dictionary = bench.material_audition.request_material_gameplay_intervention("mig001_flooded_quarry",0)
			if check(first.get("ok",false),"first ordinary intervention accepted") and await until(settled,"first intervention completed"):
				var completed: Dictionary = bench.material_audition.material_gameplay_state().last_intervention.duplicate(true)
				check(completed.get("receipt",{}).get("status","")=="completed","first operation genuinely completes")
				var before: Dictionary = worker.paint_state().duplicate(true)
				var second: Dictionary = bench.material_audition.request_material_gameplay_intervention("mig001_flooded_quarry",1)
				check(second.get("ok",false),"second intervention enters ordinary planner")
				editor.cancel()
				await until(settled,"cancelled intervention settles")
				var cancelled: Dictionary = bench.material_audition.material_gameplay_state().last_intervention.duplicate(true)
				var after: Dictionary = worker.paint_state().duplicate(true)
				observations.append({"first":completed,"second":cancelled,"before":before,"after":after})
				check(int(before.generation)==int(after.generation) and int(before.revision)==int(after.revision),"cancel during planning changes no native cells")
				check(cancelled.get("receipt",{}).get("status","")!="completed","cancelled intervention does not inherit previous success")
				var again: Dictionary = bench.material_audition.request_material_gameplay_intervention("mig001_flooded_quarry",0)
				if check(again.get("ok",false),"already erased intervention accepted") and await until(settled,"no-effect intervention completed"):
					var no_effect: Dictionary = bench.material_audition.material_gameplay_state().last_intervention.duplicate(true)
					observations.append({"no_effect":no_effect})
					check(no_effect.get("receipt",{}).get("status","")=="completed"
						and int(no_effect.receipt.get("changed",-1))==0
						and int(no_effect.receipt.get("operation_id",-1))!=int(completed.receipt.get("operation_id",-1)),"no-effect intervention has its own completion and zero changed cells")
				var closing: Dictionary = bench.material_audition.request_material_gameplay_intervention("mig001_flooded_quarry",2)
				check(closing.get("ok",false),"final intervention enters planning before Workbench closes")
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	_save_record()
	print("MIG001_GALLERY_GUARDS ",JSON.stringify({"checks":checks,"failures":failures,"evidence":evidence}))
	quit(1 if not failures.is_empty() else 0)
