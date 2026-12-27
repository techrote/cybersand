extends "res://tests/test_workbench_service_district.gd"

## Read only completed PAINT snapshots. This room is a qualitative comparison
## under shared lighting, separate from the isolated Reaction Atlas counts.
func look(label: String, origin: Vector2, span: Vector2i) -> void:
	ui._set_view(origin,span)
	for frame: int in 5: await process_frame
	await capture(label)


func tally() -> Dictionary:
	var counts := {}
	for i: int in 8:
		for row: int in 2:
			var cells := await readback(Rect2i(27+188*i,462+227*row,160,118))
			if cells.is_empty(): return {}
			var key := str(row)+"-"+str(i)
			counts[key] = {}
			for id: int in [3,6,7,8,12,13,30,149,153,210,236]:
				var n := cells.count(id)
				if n: counts[key][str(id)] = n
	print("ASSAY ",native_tick()," ",JSON.stringify(counts))
	return counts


func exercise() -> bool:
	root.size = Vector2i(1440,900)
	if not await until(paused_publication,"Ready"): return false
	if is_instance_valid(ui.playbook): ui.playbook.hide()
	editor = ui.paint_editor
	var old: int = identity().generation
	if not check(Exemplar._install(ui,"assay",""),"Open Assay Hall · "+ui.message): return false
	if not await until(func() -> bool: return paused_publication() and identity().generation != old and ui._name.text == "assay","Hall ready"): return false
	ui.workspace_layout.set_collapsed(true)
	ui.set_camera(2)
	for frame: int in 6: await process_frame
	await capture("hall")
	await look("faces",Vector2(0,66),Vector2i(612,344))
	await look("trials-start",Vector2(8,392),Vector2i(1140,450))
	var initial := await tally()
	if initial.is_empty() or not ui.toggle_pause(): return false
	if not await advance("Burn and corrode",210): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Pause trials"): return false
	await capture("trials-hot")
	var mid := await tally()
	if mid.is_empty(): return false
	await look("trip",Vector2(1104,656),Vector2i(432,240))
	if not ui.toggle_pause() or not await advance("Settling",520): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Pause settling"): return false
	var final := await tally()
	if final.is_empty(): return false
	await look("trials-settled",Vector2(8,392),Vector2i(1140,450))
	await look("roots",Vector2(725,626),Vector2i(440,248))
	return check(final["0-0"].get("7",0) < final["0-2"].get("7",0),"Ignited Wood differs from the cold beam") \
		and check(final["0-3"].get("12",0) > final["0-4"].get("12",0),"Lining holds better than the defective seam") \
		and check(final["1-4"].get("236",0) > final["1-5"].get("236",0),"Wet roots grow beside dormant controls")
