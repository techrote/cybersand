extends "res://tests/test_deckwalker_play.gd"

# -- --map=industry --pilot-by-instance --desk --lighting
# Use the preinstalled network without moving a machine or changing a cell.
func units() -> Dictionary:
	var rows := {}
	for item: Dictionary in bench.actor_observation(1).equipment.machines.units: rows[item.id] = item
	return rows


func readout(label: String) -> void:
	var current := {}
	for item: Dictionary in units().values(): current[item.id] = [item.kind,item.state,item.cycles,item.stored]
	records.append({"label":label,"machines":current,"position":bench.actor_observation(1).position})
	print("PLANT ",label," ",current," ",bench.actor_observation(1).position)


func exercise() -> void:
	if not check(bench.toggle_pause(),"run industry"): return
	if not await turns(65): return
	readout("first branch")
	var first := units()
	if not check(first.size()>=19 and first[4].stored>0 and first[6].stored==0,"first store receives product"): return
	tap(KEY_I)
	if not await turns(80): return
	readout("second branch")
	var second := units()
	check(not second[1].enabled and second[4].stored==first[4].stored and second[6].stored>0,
		"runner selects alternate receiver")
	check(second[3].cycles==second[4].stored+second[6].stored,"exact goods through both branches")
	check(second[9].stored>0 and second[8].cycles>=9,"physical belt deliveries")

