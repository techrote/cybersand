extends "res://tests/test_workbench_world_reactions.gd"
## The three Salt Choir districts. Each stands untouched, answers its cuts the way its author meant, each on a fresh
## copy, and comes back from an ordinary save cell for cell with its layers and lamps. -- --world=ID runs one of them.
const COPPER := 53
const MOSS := 246
const DISTRICTS := {
	"greenglass":[
		# One hanger. Bay A's gallery falls to the cast floor of its own bay; Bay B, both legs and the viewport stay.
		{"name":"hanger","cut":[1318,357,8],"turns":200,"stays":[Rect2i(1402,304,172,696),Rect2i(1385,504,14,496),Rect2i(1236,482,160,20),Rect2i(846,315,390,211)],
			"goes":Rect2i(1290,392,40,9)},
		# One drain. The charge stays in its glazed sump, eats the prop that stands there and lets the lid down.
		{"name":"acid","cut":[1292,937,5],"turns":700,"stays":[Rect2i(1385,756,14,244),Rect2i(1236,756,14,244),Rect2i(1402,752,172,248),Rect2i(1250,994,135,6)],
			"goes":Rect2i(1304,828,41,6),"holds":[ACID,Rect2i(1250,873,135,127),1200],"gone":[COPPER,Rect2i(1336,960,4,30)]},
		# One plug, with nothing spilled: the hopper empties and moves nothing else.
		{"name":"soda ash","cut":[1368,847,4],"turns":400,"stays":[Rect2i(1385,756,14,244),Rect2i(1236,482,160,20),Rect2i(1258,897,68,44)],"rests":true},
	],
	# One sluice. The header runs down four trays, the pond spills into the sealed case, the moss grows; every floor stays dry.
	"growladder":[
		{"name":"header","cut":[266,274,8],"turns":1500,"stays":[Rect2i(276,320,250,170),Rect2i(480,112,14,250)],"rests":true,
			"drains":Rect2i(212,240,50,48),"fills":Rect2i(508,500,376,56),"wakes":Rect2i(598,580,102,66),
			"dry":[Rect2i(290,500,186,90),Rect2i(647,584,50,52),Rect2i(200,590,280,122),Rect2i(492,568,100,340),Rect2i(704,568,190,340)]},
	],
	# One rod. The shutter lands in its own tray, under the lamp's line and over the bridge; the way in stays open.
	"instrumentwells":[
		{"name":"shutter","cut":[1066,440,5],"turns":300,"stays":[Rect2i(1200,350,120,350),Rect2i(990,482,38,36),Rect2i(990,592,110,40),Rect2i(990,664,162,14)],
			"goes":Rect2i(1058,472,17,36),"clear":[Rect2i(1000,634,90,30),Rect2i(1030,496,190,8)]},
	],
}


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	var wanted: Array = CasePart.of(DISTRICTS.keys())
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--world="): wanted = [argument.trim_prefix("--world=")]
	for id: String in wanted: if not await keeps(id) or not await answers(id): return false
	return true


func solid(cells: PackedByteArray, wide: int, area: Rect2i) -> int:
	var n := 0
	for y: int in range(area.position.y,area.end.y): for x: int in range(area.position.x,area.end.x): if cells[y*wide+x] not in [0,WATER]: n += 1
	return n


# An ordinary save under a name of its own, opened again from the file.
func keeps(id: String) -> bool:
	var row := Maps.read(id)
	if not check(not row.has("error") and row.actors.is_empty() and row.lights.size() > 3,id+" is installed with its lamps"): return false
	for layer: String in row.planes: check(row.planes[layer].size() < 32768-2500,"%s leaves room to paint on %s: %d" % [id,layer,row.planes[layer].size()])
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	if not check(ui.ensure_strata().load_document(Maps.make(row,ui._liquids.bridge.default_liquid_policy())),id+" opens / "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.busy() and not ui.applied.is_empty() and Setup_.extent_of(ui.applied) == size,id+" is on the canvas"): return false
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),id+" can be saved"): return false
	ui._name.text = "SaltChoir-%d" % OS.get_process_id()
	var path: String = Setup_._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),id+" saves / "+str(ui.message)): return false
	var kept: Dictionary = preload("res://scripts/depth/workbench_layer_document.gd").read_named(ui._name.text)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(not kept.has("error"),id+" reads back / "+str(kept.get("error",""))): return false
	check(kept.baseline.cells == row.baseline.cells,id+" keeps every Play cell and finish")
	check(kept.document.presentation.lights.size() == row.lights.size(),id+" keeps its lamps")
	return true


func answers(id: String) -> bool:
	for plan: Dictionary in DISTRICTS[id]: if not await answer(id,plan): return false
	return true


func answer(id: String, plan: Dictionary) -> bool:
	var what: String = id+", "+str(plan.name)
	if not await awake_in(id): return false
	await spend(90)
	check(ctl.fault.is_empty() and ctl.gave == 0 and loose() == 0,"%s: stands untouched: %d gave, %d loose %s" % [what,ctl.gave,loose(),ctl.fault])
	ctl.settle_for_pause()
	var wide: int = host.world_extent.x
	var before := matter()
	ui.breakable.radius = plan.cut[2]
	if not check(ui.breakable.blast(Vector2i(plan.cut[0],plan.cut[1])),what+": takes the cut"): return false
	await spend(plan.turns)
	ctl.settle_for_pause()
	var after := matter()
	check(ctl.fault.is_empty() and ctl.gave == 0,"%s: nothing else gave way: %d %s" % [what,ctl.gave,ctl.fault])
	for area: Rect2i in plan.stays: check(solid(after,wide,area) >= solid(before,wide,area)-int(plan.get("scratch",0)),"%s: %s still stands: %d of %d" % [what,area,solid(after,wide,area),solid(before,wide,area)])
	if plan.has("rests"): check(loose() == 0,"%s: nothing came down: %d" % [what,loose()])
	if plan.has("goes"): check(loose() == 1 and solid(after,wide,plan.goes) < solid(before,wide,plan.goes)/4,"%s: the one piece came down: %d loose, %d left" % [what,loose(),solid(after,wide,plan.goes)])
	if plan.has("holds"):
		var kept := within(after,wide,plan.holds[0],plan.holds[1])
		check(kept > plan.holds[2] and kept == within(after,wide,plan.holds[0],Rect2i(Vector2i.ZERO,host.world_extent)),"%s: the spill is all in its sump: %d" % [what,kept])
	if plan.has("gone"): check(within(before,wide,plan.gone[0],plan.gone[1]) > 0 and within(after,wide,plan.gone[0],plan.gone[1]) == 0,what+": the prop's foot is eaten")
	for area: Rect2i in plan.get("clear",[]): check(solid(after,wide,area) == 0,"%s: %s is open" % [what,area])
	if plan.has("drains"):
		var gone: int = within(before,wide,WATER,plan.drains)-within(after,wide,WATER,plan.drains)
		var rose: int = within(after,wide,WATER,plan.fills)-within(before,wide,WATER,plan.fills)
		check(gone > 1800 and rose > 200,"%s: %d cells left the header and the pond rose by %d" % [what,gone,rose])
		check(within(before,wide,WATER,plan.wakes) == 0 and within(after,wide,WATER,plan.wakes) > 700,"%s: the case took %d" % [what,within(after,wide,WATER,plan.wakes)])
		check(within(after,wide,MOSS,plan.wakes) >= 24,"%s: moss grew to %d" % [what,within(after,wide,MOSS,plan.wakes)])
		for area: Rect2i in plan.dry: check(within(after,wide,WATER,area) == 0,"%s: %s is dry" % [what,area])
	return await lets_go(id)
