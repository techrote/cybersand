extends SceneTree
## Opens a saved layered start in the real Workbench and photographs parts of it as they are lit.
## godot --path godot --script ../tools/worldsmith/look.gd -- FILE|map:ID OUT x,y,w,h[,name] …
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
func _initialize() -> void: run.call_deferred()


func frames(n: int) -> void: for i: int in n: await process_frame


func run() -> void:
	var args := OS.get_cmdline_user_args()
	set_meta("cybersand_feature","shared_workbench")
	var host: Node = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	while host.shared_workbench == null or host.latest_snapshot == null or host.shared_workbench.applied.is_empty() or host.shared_workbench.busy(true): await process_frame
	var wb: Control = host.shared_workbench
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	var record: Dictionary = Maps.make(Maps.read(args[0].trim_prefix("map:")),wb._liquids.bridge.default_liquid_policy()) if args[0].begins_with("map:") else Document.read_path(args[0])
	if record.has("error") or not wb.ensure_strata().load_document(record):
		push_error(str(record.get("error",wb.message)))
		quit(1)
		return
	while wb.busy() or wb._pending_request_serial != 0: await process_frame
	wb.lighting.change("on",true)
	wb.workspace_layout.set_collapsed(true)
	wb.workspace_layout.toggle_canvas()
	wb._select_camera_mode(0)
	await frames(20)
	for spec: String in args.slice(2):
		var p := spec.split(",")
		wb._set_view(Vector2(int(p[0]),int(p[1])),Vector2i(int(p[2]),int(p[3])))
		await frames(40)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var view: Control = host.world_view
		var at: Transform2D = view.get_global_transform_with_canvas()
		var box: Rect2 = host.view_content_rect()
		image = image.get_region(Rect2i(Rect2(at*box.position,at.basis_xform(box.size))).intersection(Rect2i(Vector2i.ZERO,image.get_size())))
		image.save_png(args[1].path_join((p[4] if p.size() > 4 else "%s-%s" % [p[0],p[1]])+".png"))
		print("LOOK ",spec," ",image.get_size())
	quit(0)
