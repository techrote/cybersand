extends "res://tests/test_pixelboats_workbench.gd"
## A blank Workbench followed by Logic Foundry only. The map owns every cell.
## Scripted Play/Pause, Overview, free camera and a normal Restore Start.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const MILL := Rect2i(160,127,70,278)
const PROCESS := Rect2i(785,490,425,261)
var receipts: Array[Dictionary] = []


func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var complete := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Blank canvas"): complete = await exercise()
	check(complete,"Logic Foundry comparison complete")
	var record := {"checks":checks,"failures":failures,"native":_native_sha256,"screenshots":screenshots,
		"receipts":receipts,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info().hash,"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),
		"input":"Scripted Workbench install, camera, play/pause and restore. Native PAINT readback."}
	print("LOGIC_FOUNDRY ",JSON.stringify(record))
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


func frame_view(prefix: String, name: String, origin := Vector2i.ZERO) -> void:
	if name=="overview":
		ui.set_camera(2)
	else:
		ui.set_camera(0)
		ui._set_view(Vector2(origin),Vector2i(768,448))
	for i: int in 8: await process_frame
	await capture(prefix+"-"+name)


func exercise() -> bool:
	if DisplayServer.get_name()!="headless" and not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	if not check(Maps._install(ui,"foundry",""),"Open Foundry - "+ui.message): return false
	if not await until(func() -> bool: return still() and ui._name.text=="foundry","Layered start installed"): return false
	if not check(native_tick()==0 and ui.applied.actors.is_empty(),"Paused without a pilot"): return false
	await capture("workbench")
	var original := await sample(MILL)
	if not check(original.count(24)==13,"One wet A socket"): return false
	var editor: Control = ui.paint_editor
	if not check(editor.commit_cells(PackedInt32Array([214,384,0]),"Cut Q0"),"Player can sever the trunk"): return false
	if not await until(still,"Cut accepted"): return false
	var cut := await sample(MILL)
	if not check(cut!=original and cut.count(297)==original.count(297)-1,"Exactly one missing Odd Gate"): return false
	if not check(editor.undo(),"Reconstruct Q0") or not await until(still,"Undo settled"): return false
	if not check(await sample(MILL)==original,"Trunk restored"): return false
	ui._name.text = "Foundry-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save full layered start - "+ui.message): return false
	if ui._status.has_meta("cybersand_export_path_actions"):
		ui._status.get_meta("cybersand_export_path_actions").hide()
	if not output.is_empty():
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join("Logic Foundry.cysstrat"))==OK,"Export start")
	var generation: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"Reopen - "+ui.message): return false
	if not await until(func()->bool: return still() and generation!=host.last_uploaded_world_generation,"Reopened"): return false
	if not check(await sample(MILL)==original and ui.applied.has(Setup.EQUIPMENT_KEY),"Cells and equipment survived reopen"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var before := await sample(PROCESS)
	if before.is_empty(): return false
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	await frame_view("01","overview")
	if not check(ui.toggle_pause(),"Play"): return false
	if not await until(func() -> bool: return native_tick()>=400,"Ripple"): return false
	await frame_view("02","ALU")
	await frame_view("03","decoder",Vector2i(768,0))
	await frame_view("04","overview")
	if not await until(func() -> bool: return native_tick()>=950,"Interlock"): return false
	await frame_view("05","sort",Vector2i(768,448))
	if not await until(func() -> bool: return native_tick()>=1800,"Boiler"): return false
	if not check(ui.toggle_pause(),"Pause"): return false
	if not await until(still,"PAINT available"): return false
	await frame_view("06","overview")
	await frame_view("07","reactors",Vector2i(768,448))
	await frame_view("08","memory",Vector2i(0,448))
	var after := await sample(PROCESS)
	receipts.append({"tick":native_tick(),"glass":after.count(213),"before_bolts":before.count(253),"after_bolts":after.count(253)})
	var eq: Dictionary = host.tower_context.get("workbench_equipment",{})
	var tray := await sample(Rect2i(830,777,44,34))
	receipts.append({"equipment":eq,"oil":tray.count(16)})
	check(tray.count(16)>0,"Program opened the oil shutter")
	if eq.has("pipe"):
		check(eq.pipe.supplied==0 and eq.drain.drained_water==eq.pipe.stock+eq.nozzle.injected_water,"Closed pipe ledger")
	check(int(eq.get("nozzle",{}).get("emitted",0))>0,"Zero-stock nozzle reuses the drained feed")
	check(after.count(213)==96 and before.count(253)==98 and after.count(253)==0,"Glass sorted and alloy released")
	var old: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore start"): return false
	if not await until(func()->bool: return still() and old!=host.last_uploaded_world_generation,"Restored"): return false
	return check(native_tick()==0 and await sample(PROCESS)==before,"Unspent cassettes restored")
