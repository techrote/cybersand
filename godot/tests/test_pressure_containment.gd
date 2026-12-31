extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Untouched stock start, then one live cut. Read stored cells only at the
# completed Structures boundary. Obstacle masks cannot count as lining.
const BATH := Rect2i(649,541,53,24)
const PANE := Rect2i(655,560,26,5)
const RETURN := Rect2i(655,565,26,39)
const TRAY := Rect2i(640,565,68,39)
const ABOVE_ENAMEL := Rect2i(640,600,68,4)
const ETCHED := 192  # material_lifecycle::kEtched


func _count(box: Rect2i, material: int) -> int:
	var world: Object = controller.material._world
	var n := 0
	for y: int in range(box.position.y,box.end.y):
		for x: int in range(box.position.x,box.end.x):
			if world.stored_material_at(x,y)==material: n+=1
	return n


# The first accepted Acid bite marks surviving Reinforced Concrete.
# Sampling between turns distinguishes corrosion from a falling fragment.
func _etched() -> bool:
	var world: Object = controller.material._world
	for y: int in range(RETURN.position.y,RETURN.end.y):
		for x: int in range(RETURN.position.x,RETURN.end.x):
			var cell: Dictionary = world.inspect_pressure_cell(Vector2i(x,y))
			if cell.material==58 and cell.state_a==ETCHED: return true
	return false


func _services() -> bool:
	return _count(Rect2i(630,660,143,1),62)==143 and _count(Rect2i(632,782,76,1),62)==76 \
		and _count(Rect2i(710,784,48,26),3)>1100 and _count(Rect2i(637,604,74,4),322)==296 \
		and bench.foreground.state("header-gallery").phase=="attached" \
		and bench.foreground.state("cargo-gallery").phase=="attached"


func _stock() -> bool:
	var game: Control = bench.deckwalker.pressure
	var gear: Dictionary = bench.actor_observation(1).equipment
	return game.count()==0 and game.fleet.snapshot().airborne==0 and bench.pilot_id()==1 \
		and gear.stock.amounts[3]==108*gear.stock.water_unit and gear.accepted_uses==0 and not gear.machines.units[6].enabled


func _intact() -> bool:
	return _count(BATH,12)==935 and _count(PANE,71)==130 and _count(RETURN,58)==RETURN.get_area() \
		and _count(TRAY,12)==0 and not _etched() and controller.gave==0 and _services() and _stock()


func exercise() -> void:
	var start: PackedByteArray = bench._material_baseline.cells
	if not check(bench.toggle_pause(),"run stock Pressure"): return
	for i: int in 16:
		if not await turns(48): return
		if i in [1,11,15]:
			print("BATH ",controller.completed_intervals," acid ",_count(BATH,12)," pane ",_count(PANE,71)," breaks ",controller.gave)
			if not check(_intact(),"unattended bay, lower decks, water and inventory"): return
	# The intentional salt fuse by Arrival still frees the cable drum.
	var drum := false
	for shard: Dictionary in controller.material._frame.get("shards",[]):
		if shard.has_body:
			drum = drum or Rect2(920,610,100,48).has_point(Vector2(shard.position_x,shard.position_y))
			check(shard.position_x>900,"no unintended loose west structure")
	check(drum,"arrival drum still releases")
	bench.set_camera(0)
	bench._set_view(Vector2(511,484),Vector2i(320,180))
	for frame: int in 5: await process_frame
	await capture("pressure-lined")
	if not check(controller.settle_for_pause(),"join before cut"): return
	var cut := []
	for y: int in range(560,565):
		for x: int in range(665,671): cut.append(Vector2i(x,y))
	var receipt: Dictionary = controller.sever(cut)
	if not check(receipt.get("accepted",false) and _count(PANE,71)==100 and _count(RETURN,58)==RETURN.get_area() and not _etched(),
			"live sever removes only the chosen pane strip"): return
	var etched := false
	for i: int in 15:
		if not await turns(48): return
		etched = etched or _etched()
	var lower := _count(ABOVE_ENAMEL,12)
	var caught := _count(TRAY,12)
	var lost := RETURN.get_area()-_count(RETURN,58)
	print("SPILL ",controller.completed_intervals," caught ",caught," above enamel ",lower,
		" etched ",etched," concrete lost ",lost," breaks ",controller.gave)
	check(etched,"Acid etched surviving concrete after the cut")
	check(lower>0,"spill reached the bottom four rows above the enamel")
	check(caught>90 and lost>60 and _count(BATH,12)<830,"native corrosion and captured spill after the breach")
	check(_count(Rect2i(618,615,152,45),12)==0 and _services() and _stock(),"refuge and unrelated services survive")
	await capture("pressure-spill")
	var old: int = host.get_instance_id()
	if not check(bench.deckwalker.retry(),"Again after local damage"): return
	if not await replacement(old): return
	if not check(bench.toggle_pause(),"restart"): return
	if not await turns(12): return
	check(start==bench._material_baseline.cells and _intact(),"restore authored glass, stock, supports and bath")
