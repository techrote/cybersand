extends SceneTree
# The Display panel on a real window: exact cells, resize, wheel, picking, fullscreen, render resolution, edges.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
var bad := 0
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func still(n: int = 12) -> void: for i: int in n: await process_frame
func check(label: String, ok: bool, more: Variant = "") -> void:
	if not ok: bad += 1
	print("DISPLAY ","ok   " if ok else "FAIL ",label," ",more)
func exact(label: String) -> void:
	var c: Rect2 = host.view_content_rect()
	var t: Transform2D = host._world_view_screen_transform()
	var px: Vector2 = c.size*Vector2(t.x.x,t.y.y)/Vector2(host.current_view_size)
	var corner: Vector2 = t*c.position
	var room: Vector2 = host.world_view.size-c.size
	var whole := absf(px.x-roundf(px.x)) < 0.001 and px.x > 0.9 and absf(px.x-px.y) < 0.001 and corner.distance_to(corner.round()) < 0.001
	var full: bool = (room.x < px.x+0.01 or host.current_view_size.x == 1536) and room.y < px.y+0.01       # unless the map itself is narrower
	check(label,whole and full,"window %s viewport %s canvas %s view %s cell px %s spare %s" % [root.size,root.get_visible_rect().size,host.world_view.size,host.current_view_size,px,room])
	var miss := 0
	for i: int in 200:
		var cell := Vector2i(host.camera_origin)+Vector2i(3+i*7%(host.current_view_size.x-8),3+i*5%(host.current_view_size.y-8))
		var local: Vector2 = host.PixelCamera.world_to_local(Vector2(cell)+Vector2(0.5,0.5),host.presentation_camera_origin(),host.current_view_size,c)
		if host.world_cell_from_pointer_position(local) != cell: miss += 1
	check("  pointer finds the cell it is over",miss == 0,miss)
func photo(name: String) -> void:
	await still(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name+".png"))
func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	check("harness keeps the fitted view",host.view_cell_pixels == 0.0)
	wb.display.start()
	if not Maps._install(wb,"kernel",""): print("BENCH FAIL ",wb.message); quit(1); return
	while wb._name.text != "kernel" or not ready_now(): await process_frame
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	wb.set_camera(0)
	wb._set_view(Vector2(430,1170),Vector2i(480,270))
	await still()
	exact("window")
	await photo("window")
	var middle: Vector2 = host.camera_origin+Vector2(host.current_view_size)*0.5
	var px: float = host.view_cell_pixels
	for s: Vector2i in [Vector2i(1280,720),Vector2i(1111,777),Vector2i(1700,950)]:
		root.size = s
		await still()
		exact("resized")
		check("  same cell size and centre",host.view_cell_pixels == px and middle.distance_to(host.camera_origin+Vector2(host.current_view_size)*0.5) < 1.5)
	for d: int in [-1,-1,1,1,1,1]:
		var at: Vector2 = host.view_content_rect().get_center()+Vector2(90,40)
		var over: Vector2 = host.world_position_from_local_point(at)
		wb.zoom_by(d,at)
		await still()
		if host.view_cell_pixels >= 1.0: exact("wheel to %d px" % int(host.view_cell_pixels))
		var at_edge: bool = host.camera_origin.x == 0.0 or host.current_view_size.x == 1536
		check("  stays under the pointer",at_edge or over.distance_to(host.world_position_from_local_point(at)) < 1.2/minf(host.view_cell_pixels,1.0),over-host.world_position_from_local_point(at))
	wb.set_camera(2)
	await still()
	check("overview shows the whole map",host.current_view_size == Vector2i(1536,2048),[host.current_view_size,host.view_cell_pixels])
	await photo("overview")
	wb.set_camera(0)
	wb._set_view(Vector2(430,1170),Vector2i(480,270))
	Input.warp_mouse(Vector2(600,500))
	for job: Array in [["borderless",[0,0]],["exclusive",[0,0]],["borderless",[1920,1080]],["borderless",[1280,720]]]:
		wb.display.values.render = job[1]
		wb.display.change("mode",job[0])
		await still(40)
		exact("%s at %s" % job)
		check("  fills the monitor",root.size == DisplayServer.screen_get_size(root.current_screen),[root.size,DisplayServer.window_get_mode()])
		check("  picture fills it",host.world_view.size == root.get_visible_rect().size)
		await photo("%s-%d" % [job[0],job[1][0]])
		if job[0] == "exclusive":
			wb.display._peek = true; wb.display.set_process(false); wb.display._filling = true; host.world_view.top_level = false; host.world_view.get_parent().queue_sort(); wb.display._filling = false
			await still(20)
			exact("toolbars back")
			wb.display._peek = false; wb.display.set_process(true)
			await still(20)
	wb.display.change("mode","windowed")
	await still(40)
	exact("back in a window")
	check("saved",FileAccess.file_exists(wb.display.FILE))
	wb.display.change("cells","fit")
	await still()
	check("fit still works",host.view_cell_pixels == 0.0)
	print("BENCH {\"failures\":%d}" % bad)
	quit(0)
