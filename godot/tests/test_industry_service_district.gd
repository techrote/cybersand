extends "res://tests/test_deckwalker_play.gd"

# Short views into the same authored district. Rebuild through the real
# authoring transaction to inspect distant floors without teleporting.
func _unit(id: int) -> Dictionary:
	for unit: Dictionary in bench.actor_observation(1).equipment.machines.units:
		if unit.id==id: return unit
	return {}


func _start(x: int, y: int) -> bool:
	var old: int = host.get_instance_id()
	if not host.paused and not bench.toggle_pause(): return false
	var start: Dictionary = bench.authored_start().duplicate(true)
	start.actors[0].spawn = [x,y]
	if not check(bench.apply(start,false,0,false,false,bench._generated_active,bench._material_baseline,false,{},{},true,{},{},true),"apply inspection spawn"): return false
	if not await replacement(old): return false
	return not host.paused or check(bench.toggle_pause(),"run service floor")


func exercise() -> void:
	if not await _start(964,733): return
	if not await turns(35): return
	var world: Object = controller.material._world
	print("UNDERCROFT ",_unit(22)," ",_unit(23)," ",_unit(24))
	check(_unit(24).stored==0 and _unit(23).cycles>0,"Water to Moist Cell to Signal Lamp to dispensing hopper")
	check(_unit(11).stored==36 and _unit(12).cycles==0,"no feed before switch")
	check(bench.workspace_layout.collapsed and not bench.workspace_layout.group_visible("performance"),"preserve desk across rebuild")
	var gear: Dictionary = bench.actor_observation(1).equipment
	print("MILL READY ",bench.goal.accepted_root(1)," ",host._actor_window_has_focus()," ",host._actor_input_rearm," ",gear.interaction)
	check(gear.interaction.get("id")==10,"reachable local switch")
	check(host._actor_window_has_focus() and not host._actor_input_rearm,"focused and armed pilot")
	tap(KEY_I)
	if not await turns(58): return
	print("MILL REQUEST ",bench.actor_observation(1).equipment.last_receipt)
	print("SEQUENCE ",_unit(10)," ",_unit(12)," ",_unit(13)," ",_unit(14))
	check(_unit(10).enabled and _unit(12).cycles>0 and _unit(13).cycles>0 and _unit(14).cycles>0,"Glass through both stages and a material transfer")
	check(world.stored_material_at(1015,747)==31,"real Concrete in salvage bay")
	await capture("industry-mill")
	if not await _start(1459,737): return
	if not await turns(95): return
	print("NURSERY ",_unit(16)," ",_unit(17)," ",_unit(18))
	check(_unit(17).cycles>0 and _unit(18).cycles>0,"wet gate starts real Seed and Water deliveries")
	if not await turns(68): return
	world = controller.material._world
	print("GROWTH ",world.inspect_pressure_cell(Vector2i(1493,750)))
	check(world.stored_material_at(1493,750)==236,"new stem above a watered root")
	await capture("industry-nursery")
