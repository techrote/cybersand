extends "res://tests/test_workbench_foundry.gd"
## Rewire the program with the paused Oil brush, save and reopen it,
## then observe the first delivery. Pass -- loop for the countdown.
## Each vector is a socket centre x,y and its target Oil bit.
const ALTERNATE := [Vector3i(266,425,0),Vector3i(266,465,1),Vector3i(266,1081,0)]
const COUNTDOWN := [
	# PC0 loads 2 into R0 and jumps to PC1 on Oil.
	Vector3i(266,425,0),Vector3i(266,465,1),Vector3i(266,585,1),Vector3i(266,625,1),Vector3i(266,1001,0),
	# PC1 subtracts 1 from R0. JZ branches to the Bath halt at PC3.
	Vector3i(344,325,0),Vector3i(344,425,1),Vector3i(344,465,0),Vector3i(344,505,0),
	Vector3i(344,625,0),Vector3i(344,865,1),Vector3i(344,1041,1),Vector3i(344,1081,1)
]
const OIL_TRAY := Rect2i(1089,1426,244,54)
const BRINE_TRAY := Rect2i(1473,1426,244,54)


func edit_socket(at: Vector2i, wet: bool) -> PackedInt32Array:
	var region := Rect2i(at-Vector2i(4,4),Vector2i(9,9))
	var target := await sample(region)
	if not check(target.size()==81 and target.count(16)==(0 if wet else 13),"Original pad "+str(at)):
		return PackedInt32Array()
	for i in 81:
		if (Vector2i(i%9,i/9)-Vector2i(4,4)).length_squared()<=4:
			target[i]=16 if wet else 0
	ui._set_view(Vector2(0,at.y-224),Vector2i(576,448))
	for i in 6: await process_frame
	var area: Rect2 = host.view_content_rect()
	var origin := Vector2(host.presentation_camera_origin())
	var pos := area.position+(Vector2(at)+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
	if not check(still() and area.has_point(pos) and host.world_cell_from_pointer_position(pos,true)==at,
			"Resolve paused pointer "+str(at)): return PackedInt32Array()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT if wet else MOUSE_BUTTON_RIGHT
		event.position=pos
		event.pressed=down
		ui._world_input(event)
	if not await until(still,"PAINT complete"): return PackedInt32Array()
	if not check(await sample(region)==target,"Only the 13-cell disc changed at "+str(at)):
		return PackedInt32Array()
	return target


func exercise() -> bool:
	var opened := Maps._install(ui,"foundry3","")
	if not check(opened,"Install Foundry III / "+str(ui.message)): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry3","Paused Foundry III"): return false
	if not check(ui.paint_editor.material_id==16 and ui.paint_editor.radius()==2 and
			ui.paint_editor.paint_mode_active(),"Play Oil radius two"): return false
	ui.set_camera(0)
	var loop := "loop" in OS.get_cmdline_user_args()
	var program := "Countdown" if loop else "Alternate"
	var edits := COUNTDOWN if loop else ALTERNATE
	var expected := {}
	var inputs := []
	for patch: Vector3i in edits:
		var at := Vector2i(patch.x,patch.y)
		var pad := await edit_socket(at,patch.z==1)
		if pad.is_empty(): return false
		expected[at]=pad
		inputs.append(patch.z)
	ui._name.text="%s-III-%d-%d"%[program,OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save "+program+" / "+str(ui.message)): return false
	if ui._status.has_meta("cybersand_export_path_actions"):
		ui._status.get_meta("cybersand_export_path_actions").hide()
	var old: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"Reopen "+program+" / "+str(ui.message)): return false
	if not await until(func()->bool: return still() and old!=host.last_uploaded_world_generation,"Reopened"): return false
	if not check(native_tick()==0,"At authored start"): return false
	if not check(host.current_view_size==Vector2i(1856,1856) and Vector2i(host.camera_origin)==Vector2i.ZERO
			and ui.paint_editor.material_id==16 and ui.paint_editor.radius()==2
			and ui.paint_editor.paint_mode_active(),"Reopened at overview with Oil radius 2"): return false
	for at: Vector2i in expected:
		var region := Rect2i(at-Vector2i(4,4),Vector2i(9,9))
		if not check(await sample(region)==expected[at],"Reopened switch "+str(at)): return false
	if not output.is_empty():
		var copied := DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join(program+" III.cysstrat"))
		if not check(copied==OK,"Export "+program+" III.cysstrat"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check((await sample(OIL_TRAY)).count(16)==0 and (await sample(BRINE_TRAY)).count(24)==0,
			"Empty trays at startup"): return false
	if "--presentation" in OS.get_cmdline_user_args():
		receipts.append({"program":program,"tick":native_tick(),"inputs":inputs,
			"view":str(host.current_view_size),"material":ui.paint_editor.material_id,"radius":ui.paint_editor.radius()})
		return true
	ui.set_camera(2)
	if not check(ui.toggle_pause(),"Run "+program): return false
	if not await until(func()->bool: return native_tick()>=3700,"First delivery"): return false
	if not check(ui.toggle_pause(),"Pause after first delivery") or not await until(still,"Tray inspection"): return false
	var oil := await sample(OIL_TRAY)
	var brine := await sample(BRINE_TRAY)
	var levels := []
	for at: Vector2i in expected:
		var probe: Color = host.image.get_pixel(at.x,at.y+3)
		if not check((probe.r8 | (probe.b8<<8))==286,"Published Oil Float "+str(at)): return false
		levels.append(int(probe.g8>=240))
	receipts.append({"program":program,"tick":native_tick(),"inputs":levels,"oil":oil.count(16),"tar":oil.count(95),
			"brine":brine.count(24),"verdigris":brine.count(54)})
	return check(levels==inputs,"All edited Oil Float outputs") and check(oil.count(16)>0 and oil.count(95)>0 and
			brine.count(24)==0 and brine.count(54)==0,"First stroke used Oil only")
