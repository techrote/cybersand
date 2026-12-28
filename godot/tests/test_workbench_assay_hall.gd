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
			for id: int in [3,6,7,8,12,13,30,149,153,210,236,318]:
				var n := cells.count(id)
				if n: counts[key][str(id)] = n
			if row == 0 and i in [3,4,5]:
				counts[key]["tray"] = cells.slice(86*160).count(12)
	for i: int in 4:
		var pan := await readback(Rect2i(384*i+20,848,344,36))
		counts["pan"+str(i)] = [pan.count(8),pan.count(318)]      # still molten, crusted over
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
	var wet := PackedInt32Array()
	for i: int in [6,7]:
		for j: int in 5: wet.append_array(PackedInt32Array([27+188*i+52+18*j,734,3]))
	if not editor.commit_cells(wet,"Wet relay cups"): return false
	if not await until(func() -> bool: return not editor.busy(),"Water receipt"): return false
	if not ui.toggle_pause() or not await advance("Wet trip",21): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Lamp"): return false
	await capture("trip-wet")
	for side: int in 2:
		var state := []
		for j: int in 5:
			var x := 27+188*(side+6)+52+18*j
			state.append([host.image.get_pixel(x-1,733).g8,host.image.get_pixel(x,733).g8])
		print("RELAY ",side," ",state)
		for pair: Array in state:
			if not check((pair[1] > 0) == (side == 0),"Only the intact armed line lights"): return false
	if not ui.toggle_pause() or not await advance("Settling",499): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Pause settling"): return false
	var final := await tally()
	if final.is_empty(): return false
	await look("trials-settled",Vector2(8,392),Vector2i(1140,450))
	await look("roots",Vector2(725,626),Vector2i(440,248))
	await look("pans",Vector2(0,536),Vector2i(1536,360))
	return check(final["0-0"].get("7",0) < final["0-2"].get("7",0),"Ignited Wood differs from the cold beam") \
		and check(final["0-1"]["7"] == initial["0-1"]["7"] and not final["0-1"].has("6"),"Drenched beam survived") \
		and check(final["0-3"].tray == 0 and final["0-4"].tray > 0 and final["0-5"].tray > 0,"Only damaged and bare tanks leak below the floor") \
		and check(final["0-7"].get("318",0) > 0 and final["0-7"].get("13",0) + final["0-7"].get("318",0) + final["0-7"].get("8",0) == initial["0-7"]["13"] + initial["0-7"]["8"] and final["0-6"]["8"] == initial["0-6"]["8"],"Wet lava deposit accounted for") \
		and check(final.pan0 == [320,0] and final.pan1[1] > 0 and final.pan1[0]+final.pan1[1] == 320 and final.pan3[1] == 0,"Dry cooling depends on stock and exposure") \
		and check(final["1-0"]["153"] > final["1-1"]["153"] and final["1-2"]["7"] < final["1-3"]["7"],"Hall visitor and goo pockets differ from controls") \
		and check(final["1-4"].get("236",0) > final["1-5"].get("236",0),"Wet roots grow beside dormant controls")
