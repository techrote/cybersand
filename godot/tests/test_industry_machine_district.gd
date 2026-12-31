extends "res://tests/test_deckwalker_play.gd"

# -- --map=industry --pilot-by-instance --desk --lighting
# Operate the installed selector without editing a machine or a cell.
func units(label: String) -> Dictionary:
	var rows := {}
	for item: Dictionary in bench.actor_observation(1).equipment.machines.units: rows[item.id] = item
	records.append({"label":label,"selector":rows[1].state,"produced":rows[3].cycles,
		"stores":[rows[4].stored,rows[6].stored],"belt_moves":rows[8].cycles,"deliveries":rows[9].stored,
		"lamp":rows[22].signal,"water":[rows[23].state,rows[23].cycles,rows[23].damage]})
	return rows


func exercise() -> void:
	if not check(bench.toggle_pause(),"run Industry"): return
	if not await turns(2): return
	var initial := units("installed")
	for u: Dictionary in initial.values():
		check(u.built and u.state not in ["unsupported","damaged","disconnected"],"installed frame #%d / %s" % [u.id,u.state])
	if not await turns(63): return
	var first := units("first branch")
	if not check(first.size()>=20 and first[4].stored>0 and first[6].stored==0,"first store receives product"): return
	tap(KEY_I)
	if not await turns(80): return
	var second := units("second branch")
	check(not second[1].enabled and second[4].state=="interlocked" and second[4].stored>=first[4].stored and second[6].stored>0,
		"runner selects alternate receiver")
	var world: Object = controller.material._world
	var buffered := 0
	for id: int in [3,5]:
		var port: Vector2i = second[id].outlet
		buffered += int(world.stored_material_at(port.x,port.y)==2)
	check(second[3].cycles==second[4].stored+second[6].stored+buffered,"exact goods through both branches")
	check(second[23].cycles>0,"native lamp starts fluid delivery")
	check(second[23].state not in ["unsupported","damaged"],"discharge retains its support")
	check(bench.foreground.state("crane-walk").phase=="attached","crane stays supported until cut")
	if first[23].state in ["unsupported","damaged"] and second[23].state==first[23].state:
		check(not second[23].active and second[23].stored==first[23].stored,"lost support halts Water spending")
	check(second[9].stored>0 and second[8].cycles>=9,"physical belt deliveries")
