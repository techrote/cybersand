extends "res://tests/test_workbench_worlds.gd"
## The layers drawn behind Play go down with it: where a tower falls its back wall does, the sky and what the
## author keeps do not, the document never changes, and one switch mends it all.
const Document_ = preload("res://scripts/depth/workbench_layer_document.gd")
const KEEP := [600,560,240,100] # In the wall of the second tower.


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	return await falls_with_its_tower()


func shown(id: String) -> PackedByteArray: return ui.strata.presenter._surfaces[id].cell_image.get_data()
func filled(cells: PackedByteArray) -> int:
	var materials := Image.create_from_data(ui.strata.presenter.extent.x,ui.strata.presenter.extent.y,false,Image.FORMAT_RG8,cells)
	materials.convert(Image.FORMAT_R8)
	return materials.get_width()*materials.get_height()-materials.get_data().count(0)
func part(cells: PackedByteArray, area: Array) -> PackedByteArray:
	return Image.create_from_data(ui.strata.presenter.extent.x,ui.strata.presenter.extent.y,false,Image.FORMAT_RG8,cells).get_region(Rect2i(area[0],area[1],area[2],area[3])).get_data()


func falls_with_its_tower() -> bool:
	if not await awake_in("stress1"): return false
	var drawn := {}
	for id: String in ["scripted","effects","background"]: drawn[id] = shown(id)
	await spend(60)
	check(shown("effects") == drawn.effects and shown("scripted") == drawn.scripted,"what nobody touches keeps its walls")
	# The author's own choices, as STRATA sets them.
	ctl.settle_for_pause()
	check(ui.strata.set_back_walls("stay") and ui.strata._document.presentation.back_walls == "stay","walls can be told to stay / %s busy %s" % [ui.message,ui.busy()])
	ctl.back_walls(true)
	check(ctl._walls == null,"and then nothing watches them")
	check(ui.strata.set_back_walls("near") and not ui.strata._document.presentation.has("back_walls"),"the usual rule needs no entry")
	check(ui.strata.keep_wall(Rect2i(KEEP[0],KEEP[1],KEEP[2],KEEP[3])),"an area can be kept")
	check(Document_.validate(ui.strata._document).is_empty(),"and is part of a sound document")
	var bad: Dictionary = ui.strata._document.duplicate(true)
	bad.presentation.keep_walls = [[0,0,-4,8]]
	check(not Document_.validate(bad).is_empty(),"a kept area that is none is refused")
	ctl.back_walls(true)
	if not check(ctl._walls != null,"the walls are watched again"): return false
	var authored: int = ui.strata.layer_owner.layer_materials("effects").count(0)
	var list: Array = JSON.parse_string("[[146,794,335,80],[598,810,308,64]]")
	for row: Array in list:
		var cells: Array[Vector2i] = []
		for y: int in range(row[1],row[1]+row[3]): for x: int in range(row[0],row[0]+row[2]): cells.append(Vector2i(x,y))
		while not cells.is_empty():
			ctl.settle_for_pause()
			ctl.sever(cells.slice(0,14000),true)
			cells = cells.slice(14000)
			await spend(1)
	await spend(60)
	var falling: MultiMeshInstance2D = ui.strata.presenter._worn.effects.pieces
	check(not falling._air.is_empty() and falling.visible,"pieces of wall are in the air")
	if DisplayServer.get_name() != "headless": # Without a renderer nothing is kept to look at.
		var latest: int = falling._air.back().x
		check(falling.multimesh.get_instance_transform_2d(latest) == Transform2D.IDENTITY and falling.multimesh.get_instance_custom_data(latest).b > 0.0,"where they can be seen")
		check(falling.multimesh.mesh.surface_get_array_len(0) == 2*25+3*4,"two folding skins and three impact flecks share one mesh")
		check(falling.multimesh.visible_instance_count > latest,"the latest airborne piece is drawn")
		if ctl._overlay.layer.ready_to_draw():
			check(falling.material.get_shader_parameter("caster") == ctl._overlay.layer._casters.get_texture(),"moving silhouettes reach the rear plane")
		var turn: float = falling.material.get_shader_parameter("turn")
		ui.set_camera(0)
		ui._set_view(Vector2(80,580),Vector2i(480,270))
		ui.strata.presenter.sync_view()
		var plane: TextureRect = ui.strata.presenter._drawables.effects
		check(falling.scale.is_equal_approx(plane.size/Vector2(ui.strata.presenter.extent))
				and turn == falling.material.get_shader_parameter("turn"),"zoom keeps the pieces on their own plane without advancing the fall")
		ui.set_camera(2)
	await spend(200)
	check(ctl.fault.is_empty() and loose() > 0,"towers come down %s" % ctl.fault)
	var worn := shown("effects")
	var lost: int = filled(drawn.effects)-filled(worn)
	check(lost > 20000,"and their back walls with them: %d cells" % lost)
	check(part(worn,KEEP) == part(drawn.effects,KEEP),"but not the area that is kept")
	check(shown("background") == drawn.background,"nor the sky")
	check(ui.strata.layer_owner.layer_materials("effects").count(0) == authored,"the layer itself is as authored")
	# A blast goes through.
	var before := shown("effects")
	ctl.hit_walls(Vector2(700,600),4000.0)
	await spend(30)
	check(part(shown("effects"),KEEP) == part(drawn.effects,KEEP) and filled(shown("effects")) <= filled(before),"a blast respects the kept area too")
	ctl.back_walls(false)
	check(ctl._overlay.layer._casters == null,"switching off rear walls also retires the shared shadow map")
	check(shown("effects") == drawn.effects and shown("scripted") == drawn.scripted and ui.strata.presenter._worn.is_empty(),"switching it off mends every wall")
	return await lets_go("stress1")
