extends SceneTree
# Slow sub-cell pan over one paused map, one plane at a time, for layers.py. The camera is set the way follow sets it.
# BENCH = {"map":id,"at":[x,y],"view":[w,h],"step":cells a frame,"n":frames,"arms":[[name,[visible planes],{relief settings}],...]}
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var host: Node
var wb: Control
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("BENCH"))
	var out := OS.get_environment("OUT")
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	if not Maps._install(wb,str(job.map),""): print("BENCH FAIL ",wb.message); quit(1); return
	while wb._name.text != str(job.map) or not ready_now(): await process_frame
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(0)
	wb._set_view(Vector2(job.at[0],job.at[1]),Vector2i(int(job.view[0]),int(job.view[1])))
	var show: Node = wb.strata.presenter
	var info := {"driver":RenderingServer.get_current_rendering_driver_name(),"zero":[]}
	for a: Array in job.arms:
		host.set_material_relief(a[2])
		for p: Dictionary in show._document.planes: p.visible = p.id in a[1]
		show._document.atmosphere.enabled = false
		for q: Node in show._atmospheres.values(): q.visible = false
		show._apply_visibility()
		for q: Node in show._atmospheres.values(): q.visible = false
		for i: int in 40: await process_frame
		for i: int in int(job.n):
			host.camera_origin = Vector2(job.at[0]+i*float(job.step),job.at[1]+i*float(job.step)*0.6)
			await process_frame
			await RenderingServer.frame_post_draw
			var c: Rect2 = host.view_content_rect()
			var t: Transform2D = host._world_view_screen_transform()
			root.get_texture().get_image().get_region(Rect2i(Rect2(t*c.position,c.size*t.get_scale()))).save_png(out.path_join("%s-%02d.png" % [a[0],i]))
			if a == job.arms[0]: info.zero.append([host.presentation_camera_screen_transform().origin.x,host.presentation_camera_screen_transform().origin.y])
	print("BENCH ",JSON.stringify(info))
	quit(0)
