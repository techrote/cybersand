extends "res://tests/test_living_landscapes_006_app.gd"

# Separate functional diagnostic; the unchanged original deadline remains binding.
func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	observed.living_landscapes_007_app_sha256 = FileAccess.get_sha256("res://tests/test_living_landscapes_007_app.gd")
	return observed

func scene_entries() -> Array:
	var requested := OS.get_environment("MEGAFLORA_007_SCENE")
	if requested.is_empty(): return super.scene_entries()
	return super.scene_entries().filter(func(entry: Dictionary) -> bool: return entry.id == requested)

func expected_scene_count() -> int:
	return 8 if OS.get_environment("MEGAFLORA_007_SCENE").is_empty() else 1

func megaflora_play_timeout(id: String) -> int:
	return int(super.megaflora_play_timeout(id)*1.5)

func megaflora_play(id: String,start_tick: int) -> bool:
	var count_before := measurements.size()
	var success: bool = await super.megaflora_play(id,start_tick)
	if measurements.size() == count_before+1:
		var observed: Dictionary = measurements.back()
		observed.historical_deadline_seconds = super.megaflora_play_timeout(id)
		observed.historical_deadline_passed = success and float(observed.elapsed_seconds)<=float(observed.historical_deadline_seconds)
		observed.functional_watchdog_only = true
		observed.scope = "007 functional continuation; original deadline remains separate"
		measurements[measurements.size()-1] = observed
	return success

func megaflora_gallery(entries: Array) -> bool:
	for entry: Dictionary in entries:
		if not await super.megaflora_gallery([entry]): return false
		var id: String = entry.id
		var extent := Vector2i(bench.applied.extent[0],bench.applied.extent[1])
		var all_cells := await capture_tiled(Rect2i(Vector2i.ZERO,extent))
		if not check(all_cells.size()==extent.x*extent.y,"007 complete cut-selection readback: "+id): return false
		var index := -1
		for i: int in range(all_cells.size()):
			if all_cells[i]>=FIRST_FLORA and all_cells[i]<=LAST_FLORA:
				index = i
				break
		if not check(index>=0,"007 actual live cut site: "+id): return false
		var point := Vector2i(index%extent.x,int(index/extent.x))
		var original := all_cells[index]
		var region := Rect2i(point,Vector2i.ONE)
		if not check(editor.commit_cells(PackedInt32Array([point.x,point.y,0]),"007 live landscape cut"),"007 ordinary eraser edit: "+id): return false
		if not await until(settled,"007 native cut receipt: "+id): return false
		if not check(await capture(region)==PackedInt32Array([0]),"007 observed native cell erased: "+id): return false
		if not await reverse("undo"): return false
		if not check(await capture(region)==PackedInt32Array([original]),"007 native cut undo restores material: "+id): return false
		bench._name.text = "living007-"+id
		if not check(bench.save_setup(),"007 authored start save: "+id): return false
		var saved: Dictionary = Setup.read_named(bench._name.text)
		if not check(not saved.has("error") and not saved.get("setup",{}).is_empty(),"007 persisted authored recipe: "+id): return false
		var generation := int(worker.paint_state().generation)
		if not check(bench.load_setup(),"007 authored start reopen: "+id): return false
		var serial := int(host.pending_microscenario_apply.get("serial",0))
		if not await laboratory_installed(id+"-authored-reopen",generation,serial): return false
		if not check(bench.applied==saved.get("setup",{}),"007 exact authored recipe readback, not live continuation: "+id): return false
		witnesses[-1]["ordinary_eraser_cut"] = {"coordinate":[point.x,point.y],"before_material":original,"after_material":0,"undo_restored_material":true}
		witnesses[-1]["authored_save_reopen"] = true
		witnesses[-1]["exact_live_state_continuation_claimed"] = false
	return failures.is_empty()
