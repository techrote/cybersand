extends "desk3.gd"
## The pages of Worldsmith IV, by pointer and the same buttons. -- OUT


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	set_meta("cybersand_feature","shared_workbench")
	var host: Node = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	while host.shared_workbench == null or host.latest_snapshot == null or host.shared_workbench.applied.is_empty() or host.shared_workbench.busy(true): await process_frame
	wb = host.shared_workbench
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	await load_("heartwood-mere")
	wb.lighting.change("on",true)
	wb.open_worldsmith()
	smith = wb.worldsmith
	wb._select_camera_mode(0)
	# 1. A linked tree, and what is known of it.
	wb._set_view(Vector2(20,180),Vector2i(640,360))
	smith.show_page("select")
	var crown: Dictionary = wb.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.title == "Trunk crown")[0]
	smith.parts_list.choose([crown.id])
	await shot("1-linked")
	# 2. A mark: what it changed, and the way to take it off.
	wb._set_view(Vector2(1240,900),Vector2i(480,270))
	smith.parts_list.choose([wb.applied.assemblies.filter(func(g: Dictionary) -> bool: return g.get("recipe",{}).has("under"))[0].id])
	await shot("2-mark")
	# 3. A limb taken up again, with its curves.
	wb._set_view(Vector2(1060,60),Vector2i(560,315))
	smith.set_expert(true)
	smith.parts_list.choose([chosen("Upper east limb").id])
	smith.parts_list.rework()
	smith.brushes.shape("width","Two knots")
	smith.brushes._deep()
	smith.brushes.redraw()
	smith._process(0.3)
	await shot("3-curve")
	smith.brushes.clear()
	smith.set_expert(false)
	# 4. The shelf: one of each, in a palette.
	smith.show_page("shelf")
	smith._ui.find.text = "trunk"
	smith._ui.one.button_pressed = true
	smith._list()
	for i: int in smith._ui.items.item_count: if smith._ui.items.get_item_metadata(i).title == "Trunk crown": smith._ui.items.select(i)
	smith.look = "Autumn"
	smith.fill_shelf()
	await shot("4-shelf")
	smith.look = ""
	smith._ui.find.text = ""
	# 5. A machine in its berth, on the ridge's sky.
	wb._set_view(Vector2(330,380),Vector2i(560,315))
	var made: Dictionary = smith.Mechanisms.make(smith.Mechanisms.fresh("berth").merged({"params":smith.Mechanisms.fresh("berth").params.merged({"machine":5},true)},true))
	smith.take_in_hand(made.asset)
	smith.policy.any_support = true
	smith.pin_at(Vector2i(520,430))
	smith._process(0.3)
	smith._look()
	await shot("5-machine")
	# 6. All linked copies.
	smith.show_page("select")
	smith.parts_list.copies().open()
	await shot("6-copies")
	quit(0)
