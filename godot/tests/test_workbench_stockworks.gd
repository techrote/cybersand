extends "res://tests/test_pixelboats_workbench.gd"
## A blank Workbench followed by Stockworks only. The map owns every cell.
## Scripted Play/Pause, Overview, free camera and a normal Restore Start.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const BANK := Rect2i(940,168,396,252)
const SORT := Rect2i(40,245,700,150)
const NURSERY := Rect2i(546,564,430,220)
var receipts: Array[Dictionary] = []


func run() -> void:
	root.size = Vector2i(1920,1140)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var complete := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Blank canvas"): complete = await exercise()
	check(complete,"Stockworks comparison complete")
	var record := {"checks":checks,"failures":failures,"native":_native_sha256,"screenshots":screenshots,
		"receipts":receipts,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info().hash,"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),
		"input":"Scripted Workbench install, camera, play/pause and restore. Native PAINT readback."}
	print("STOCKWORKS ",JSON.stringify(record))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("lifetime.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record,"\t"))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func still() -> bool:
	return installed() and host.paused and not ui.presenting and not ui.paint_editor.busy() \
		and host.simulation_worker.paint_state().get("paused",false)


func sample(area: Rect2i) -> PackedInt32Array:
	var out := {}
	var admission: Dictionary = ui.paint_editor.art_context_capture(area,func(r: Dictionary) -> void: out.merge(r),true)
	if not check(admission.ok,"Read PAINT at %s / %s" % [area,admission.get("error","")]): return PackedInt32Array()
	if not await until(func() -> bool: return not out.is_empty(),"Read stock"): return PackedInt32Array()
	if not check(out.status == "completed" and out.materials.size() == area.get_area(),"Complete native observation"): return PackedInt32Array()
	return out.materials


func at(values: PackedInt32Array, area: Rect2i, x: int, y: int) -> int:
	return values[(y-area.position.y)*area.size.x+x-area.position.x]


func frame_view(prefix: String, name: String, origin := Vector2i.ZERO) -> void:
	if name=="overview":
		ui.set_camera(2)
	else:
		ui.set_camera(0)
		ui._set_view(Vector2(origin),Vector2i(768,448))
	for i: int in 8: await process_frame
	await capture(prefix+"-"+name)


func compare(prefix: String) -> void:
	await frame_view(prefix,"overview")
	await frame_view(prefix,"nursery",Vector2i(384,448))
	await frame_view(prefix,"probe",Vector2i(768,0))
	await frame_view(prefix,"sort",Vector2i.ZERO)


func exercise() -> bool:
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	if not check(Maps._install(ui,"stockworks",""),"Open Stockworks"): return false
	if not await until(func() -> bool: return still() and ui._name.text=="stockworks","Layered start installed"): return false
	if not check(native_tick()==0 and ui.applied.actors.is_empty(),"Paused without a pilot"): return false
	var gear := await sample(BANK)
	var sieves := await sample(SORT)
	var beds := await sample(NURSERY)
	if gear.is_empty() or sieves.is_empty() or beds.is_empty(): return false
	if not check(at(gear,BANK,952,192)==CyberMaterialFinish.value(287,86) and at(gear,BANK,1120,192)==CyberMaterialFinish.value(300,88),"Brine Probe and Drop Glass finishes survive install"): return false
	for i: int in 3:
		if not check(at(sieves,SORT,148+244*i,256)==CyberMaterialFinish.value(272+i,83+i),"Screen identity and finish %d"%i): return false
	receipts.append({"phase":"installed","tick":native_tick(),"plane_sha256":ui._material_baseline.sha256,
		"drop_glass":gear.count(CyberMaterialFinish.value(300,88))})
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	if not check(ui.workspace_layout.canvas_only,"Canvas view"): return false
	await compare("01-loaded")
	if not check(ui.toggle_pause(),"Play"): return false
	if not await until(func() -> bool: return native_tick()>=98,"First grain release"): return false
	await capture("02-falling-sort")
	if not await until(func() -> bool: return native_tick()>=300,"Release and growth"): return false
	if not check(ui.toggle_pause(),"Pause"): return false
	if not await until(still,"PAINT available"): return false
	await compare("03-settled")
	var after := await sample(BANK)
	var sorted_stock := await sample(SORT)
	var grown := await sample(NURSERY)
	if after.is_empty() or sorted_stock.is_empty() or grown.is_empty(): return false
	var top := after.slice(0,BANK.size.x*100)
	var bottom := after.slice(BANK.size.x*166)
	var under := sorted_stock.slice((258-SORT.position.y)*SORT.size.x)
	var wet := grown.slice(0,NURSERY.size.x*161)
	var dry := grown.slice(NURSERY.size.x*170)
	var row := {"phase":"settled","tick":native_tick(),"upper_cullet":top.count(213),
		"lower_held":bottom.count(CyberMaterialFinish.value(300,88)),
		"sand_below":under.count(2),"salt_below":under.count(23),
		"glass_below":under.count(213),"metal_below":under.count(235),
		"wet":[wet.count(278),wet.count(280),wet.count(285)],"dry":[dry.count(278),dry.count(280),dry.count(285)]}
	receipts.append(row)
	if not check(row.upper_cullet==360 and row.lower_held==360,"Salt water releases the full floor, fresh water keeps it"): return false
	if not check(row.sand_below==0 and row.salt_below>0 and row.glass_below>0 and row.metal_below>0,"Three feeds through with sand retained"): return false
	for i: int in 3:
		if not check(row.wet[i]>3*row.dry[i] and row.dry[i]>0,"Growth beside wet sockets %d"%i): return false
	var old: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore authored start"): return false
	if not await until(func() -> bool: return still() and old!=host.last_uploaded_world_generation,"Fresh Stockworks"): return false
	var restored := await sample(BANK)
	if not check(native_tick()==0 and restored==gear,"Both floors and their finishes reset"): return false
	# Let the ordinary lighting history settle after the new World arrives.
	for i: int in 30: await process_frame
	await frame_view("04-reset","overview")
	receipts.append({"phase":"restored","tick":native_tick(),"drop_glass":restored.count(CyberMaterialFinish.value(300,88))})
	return true
