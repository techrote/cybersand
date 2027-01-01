extends "look.gd"
## The Worldsmith rail in use, photographed as a person sees it. -- SOURCE OUT
func shot(path: String) -> void:
	await frames(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("LOOK ",path.get_file())


func load_map(wb: Control, record: Dictionary) -> void:
	wb.ensure_strata().load_document(record)
	while wb.busy() or wb._pending_request_serial != 0: await process_frame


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
	await load_map(wb,Document.read_path(args[0]))
	wb.lighting.change("on",true)
	wb.open_worldsmith()
	var smith: Control = wb.worldsmith
	wb._select_camera_mode(0)
	wb._set_view(Vector2(1180,330),Vector2i(360,202))
	await frames(10)
	smith.selection.box(Rect2i(1250,364,130,92))
	smith.show_page("select")
	await shot(args[1]+"/1-select.png")
	smith.show_page("piece")
	smith.mark = "socket"
	smith._mark_at(Vector2i(1259,372),MOUSE_BUTTON_LEFT)
	smith._mark_at(Vector2i(1371,372),MOUSE_BUTTON_LEFT)
	smith.mark = "clear"
	smith._mark_box(Rect2i(1278,426,76,14))
	smith._ui.title.text = "Carrier bay"
	smith._ui.category.text = "Mine"
	smith._describe()
	smith._sync()
	await shot(args[1]+"/2-piece.png")
	await smith.keep()
	await load_map(wb,Maps.make(Maps.read("tailrace-yard"),wb._liquids.bridge.default_liquid_policy()))
	smith.show_page("shelf")
	for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == "Carrier bay": smith._ui.items.select(i)
	smith._describe_entry()
	wb._set_view(Vector2(470,360),Vector2i(360,202))
	await shot(args[1]+"/3-shelf.png")
	smith.place_entry()
	smith.corner = Vector2i(560,430)
	await frames(30)
	var seen: Control = wb.paint_editor._overlay
	print("LOOK rest %.2f clip %d wanted %s active %s on %s play %s busy %s visible %s" % [smith._rest,smith.clip().size(),seen._true_wanted,seen.true_preview.active(),seen.true_preview.on,seen._on_play(),wb.paint_editor.busy(),seen.is_visible_in_tree()])
	await shot(args[1]+"/4-place.png")
	smith.corner = Vector2i(620,372)
	smith._stale()
	await shot(args[1]+"/5-conflict.png")
	quit(0)
