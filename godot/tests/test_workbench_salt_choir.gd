extends "res://tests/test_workbench_world_reactions.gd"
## The three Salt Choir districts. Each stands untouched, answers one cut the way its author meant, and comes back
## from an ordinary save cell for cell with its layers and lamps. -- --world=ID runs one of them.
const DISTRICTS := {
	# One hanger. Bay A's gallery falls inside its own bay; Bay B, its gallery and the roof over both stay.
	"greenglass":{"cut":[1318,357,8],"turns":200,"stays":[Rect2i(1402,304,172,696),Rect2i(1236,304,160,8),Rect2i(1236,482,160,20)],
		"goes":Rect2i(1290,392,56,9)},
	# One plug. The header runs down four trays to the pond and none of it reaches the floor beneath them.
	"growladder":{"cut":[264,282,5],"turns":900,"stays":[Rect2i(276,320,250,150)],"solids":true,
		"drains":Rect2i(212,240,50,48),"fills":Rect2i(508,500,376,56),"dry":Rect2i(290,480,186,110)},
	# One rod. The shutter lands on the bridge below it, clear of the lamp's line; the prototype hangs on.
	"instrumentwells":{"cut":[1066,440,5],"turns":200,"stays":[Rect2i(1200,350,120,350),Rect2i(990,482,38,36)],
		"goes":Rect2i(1058,480,17,40),"arrives":Rect2i(1050,550,40,62)},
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
	var plan: Dictionary = DISTRICTS[id]
	if not await awake_in(id): return false
	await spend(90)
	check(ctl.fault.is_empty() and ctl.gave == 0 and loose() == 0,"%s stands untouched: %d gave, %d loose %s" % [id,ctl.gave,loose(),ctl.fault])
	ctl.settle_for_pause()
	var wide: int = host.world_extent.x
	var before := matter()
	ui.breakable.radius = plan.cut[2]
	if not check(ui.breakable.blast(Vector2i(plan.cut[0],plan.cut[1])),id+" takes the cut"): return false
	await spend(plan.turns)
	ctl.settle_for_pause()
	var after := matter()
	check(ctl.fault.is_empty() and ctl.gave == 0,"%s: nothing else gave way: %d %s" % [id,ctl.gave,ctl.fault])
	for area: Rect2i in plan.stays: check(solid(after,wide,area) == solid(before,wide,area),"%s: %s still stands" % [id,area])
	if plan.has("goes"): check(loose() == 1 and solid(after,wide,plan.goes) < solid(before,wide,plan.goes)/4,id+": the one piece came down")
	if plan.has("drains"):
		var gone: int = within(before,wide,WATER,plan.drains)-within(after,wide,WATER,plan.drains)
		var came: int = within(after,wide,WATER,plan.fills)-within(before,wide,WATER,plan.fills)
		check(gone > 2000 and came > 1500,"%s: %d cells left the header, %d reached the pond" % [id,gone,came])
		check(within(after,wide,WATER,plan.dry) == 0,id+": the floor under the trays is dry")
	return await lets_go(id)
