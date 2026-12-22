extends "res://tests/test_workbench_session_lifetime.gd"

# One fixed camera path over the real Workbench renderer. Every row records
# what the frame was asked to show and where each layer actually landed in
# framebuffer pixels. Use --write-movie for matched pixels, or run live with
# --live to time the same path against the wall clock.
# scene=meridian|overdue|copperlight|<res://script exposing make()>
var rows := []
var gaps := PackedInt64Array()
var live := false
var _last_draw := 0


func _option(key: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(key+"="): return arg.trim_prefix(key+"=")
	return fallback


func exercise() -> bool:
	live = "--live" in OS.get_cmdline_user_args()
	var scene := _option("--motion-scene","meridian")
	if not await _open(scene): return false
	if is_instance_valid(ui.workspace_layout.studio): ui.workspace_layout.studio.show_tools(false)
	for i: int in 30: await process_frame
	var view := Vector2i(int(_option("--motion-view","480")),0)
	view.y = view.x*9/16
	var extent := Setup.extent_of(ui.applied)
	view = view.min(extent)
	var path := _path(extent,view)
	ui.set_camera(0)
	ui._set_view(path[0][1],view)
	for i: int in 10: await process_frame
	RenderingServer.frame_post_draw.connect(_drawn)
	var began := Time.get_ticks_usec()
	var i := 0
	while i < path.size():
		ui._set_view(path[i][1],view)
		await process_frame
		_record(i,path[i],view)
		if live: i = maxi(i+1,roundi((Time.get_ticks_usec()-began)*60.0/1000000.0))
		else: i += 1
	RenderingServer.frame_post_draw.disconnect(_drawn)
	var file := FileAccess.open(output.path_join("motion.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"scene":scene,"view":[view.x,view.y],"extent":[extent.x,extent.y],"live":live,
		"document":ui.strata.document().get("presentation",{}) if is_instance_valid(ui.strata) else {},
		"window":[root.size.x,root.size.y],"rows":rows,"gaps":gaps}))
	file.close()
	return check(rows.size() > (path.size()/2 if live else path.size()-1),"complete path")


func _open(scene: String) -> bool:
	if scene in ["meridian","overdue"]:
		if not check(ui.wideworld.create(false,false,true,scene=="overdue"),scene+" / "+ui.message): return false
		var wanted: Vector2i = ui.wideworld.Recipe.EXTENT
		return await until(func() -> bool: return Setup.extent_of(ui.applied)==wanted and paused_publication(),scene+" installed")
	if scene == "copperlight":
		if not check(ui.yard.create(scene),scene+" / "+ui.message): return false
		return await until(func() -> bool: return Setup.extent_of(ui.applied)==Vector2i(1024,512) and paused_publication(),scene+" installed")
	if not check(ui.has_method("open_wideworld_named") or "districts" in ui,"successor tour present"): return false
	if not check(ui.districts.create(),scene+" / "+ui.message): return false
	return await until(func() -> bool: return ui.districts.is_open() and paused_publication(),scene+" installed")


# [label, origin]. Origins are continuous world cells at a fixed 60 Hz.
func _path(extent: Vector2i, view: Vector2i) -> Array:
	var room := Vector2(extent-view)
	var p := Vector2(room.x*0.105,room.y*0.55)
	var out := []
	var hold := func(label: String, n: int) -> void:
		for i: int in n: out.append([label,p])
	hold.call("still",30)
	for i: int in 80:
		p.x += 137.0/60.0
		out.append(["pan",p])
	hold.call("stop",24)
	for i: int in 60:
		p.x -= 137.0/60.0
		out.append(["reverse",p])
	for i: int in 60:
		p.x += 41.0/60.0
		out.append(["slow",p])
	hold.call("stop",16)
	# Cross at least one district seam at travelling speed, using the full height.
	var from := p
	var span := minf(1700.0,room.x-p.x-8.0)
	for i: int in 150:
		var t := (i+1)/150.0
		var ease := t*t*(3.0-2.0*t)
		p = Vector2(from.x+span*ease,room.y*(0.5+0.48*cos(TAU*(t*1.5)+0.1)))
		out.append(["fly",p])
	hold.call("stop",24)
	return out


func _drawn() -> void:
	var now := Time.get_ticks_usec()
	if _last_draw > 0: gaps.append(now-_last_draw)
	_last_draw = now


func _record(index: int, step: Array, view: Vector2i) -> void:
	# Called at the start of the next frame, so these are the transforms used
	# by the frame which has just been drawn for the requested origin.
	var mapping: Transform2D = host.presentation_camera_screen_transform()
	var content: Rect2 = host.view_content_rect()
	var screen: Transform2D = host._world_view_screen_transform()
	var row := {"i":index,"label":step[0],"ask":[step[1].x,step[1].y],"drawn":Engine.get_frames_drawn(),
		"play":[mapping.origin.x,mapping.origin.y],"scale":mapping.x.x,
		"content":[(screen*content.position).x,(screen*content.position).y,content.size.x*screen.x.x,content.size.y*screen.y.y],"us":Time.get_ticks_usec()}
	var strata: Variant = ui.strata
	if is_instance_valid(strata) and is_instance_valid(strata.presenter):
		for id: String in strata.presenter._drawables:
			var drawable: TextureRect = strata.presenter._drawables[id]
			if drawable.is_visible_in_tree():
				var at: Transform2D = drawable.get_viewport_transform()*drawable.get_global_transform()
				row[id] = [at.origin.x,at.origin.y,drawable.size.x*at.x.x/strata.presenter.extent.x]
	rows.append(row)
