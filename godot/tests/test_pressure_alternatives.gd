extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Reopen the same map with three authored inspection spawns. Only the
# underfloor shot supplies an aim vector in place of the headless pointer.
class Inspector extends Pilot:
	var sight := Vector2.ZERO

	func _publish_workbench_keyboard() -> void:
		if sight==Vector2.ZERO:
			super._publish_workbench_keyboard()
			return
		if paused or physical_actor_session==null or shared_workbench.pilot_id()!=1: return
		var action := {"aim":sight,"equipment":{"aim":sight,"power":1.0,"trigger":Input.is_physical_key_pressed(KEY_M)}}
		var ports := {"q":false,"e":false,"s":false,"boost":false}
		physical_actor_session.submit_workbench_action(1,action,ports,false)


var game: Control
var _map := {}
var _policy := PackedInt32Array()


func _gear() -> Dictionary:
	return bench.actor_observation(1).equipment


func _unit(id: int) -> Dictionary:
	for u: Dictionary in _gear().machines.units:
		if u.id==id: return u
	return {}


func _open(x: int, y: int, head: String, reserve: int = 0) -> bool:
	var start := Maps.make(_map,_policy)
	var deck: Dictionary = start.setup.deckwalker
	start.setup.actors[0].spawn = [x,y]
	deck.kit.items.erase(head)
	deck.kit.items.push_front(head)
	start.setup.actors[0].control.usable_index = Setup.Deckwalker.Kit.first_index(deck.kit)
	if reserve>0: deck.industry.tools.stock.start["31"] = reserve
	var issue := Setup.validate(start.setup)
	if not check(issue.is_empty(),"inspection spawn / "+issue): return false
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":_map}}})
	host = load("res://main.tscn").instantiate()
	host.set_script(Inspector)
	root.add_child(host)
	current_scene = host
	bench = host.shared_workbench
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(),"district ready",WAIT): return false
	controller = host.workbench_mechanics
	game = bench.deckwalker.pressure
	if not check(bench.toggle_pause(),"run authored variant"): return false
	if not await turns(46): return false
	return check(game.count()==0 and _gear().usable_id==head and _gear().stock.mode=="finite","start alone earns no credit")


func _close() -> void:
	key(KEY_M,false)
	if not host.paused: bench.toggle_pause()
	host.queue_free()
	host = null
	for i: int in 4: await process_frame


func _salvage() -> void:
	if not await _open(518,428,"rotary_borer"): return
	var id: int = game.config.material
	check(_gear().stock.amounts.get(id,0)==0 and _unit(1).stored==1,"no initial Synaptech")
	key(KEY_M,true)
	for i: int in 8:
		if not await turns(7): break
		if game.jobs[0]!="": break
	key(KEY_M,false)
	if not await turns(3): return
	print("Salvage ",_gear().stock.amounts.get(id,0)," components, hopper ",_unit(1).stored)
	check(_unit(1).stored==1 and _gear().stock.amounts.get(id,0)>0 and _gear().stock.amounts.get(35,0)>0,
		"auger recovered Glass and the insulated component without unloading hopper 1")
	check(game.count()==1 and game.jobs[0]=="component salvaged","only accepted component salvage earns credit")


func _supply() -> void:
	if not await _open(1500,536,"water_capsule",1): return
	check(_gear().stock.amounts[31]==1 and _unit(6).stored==0,"one authored reserve slot")
	tap(KEY_7)
	if not await turns(7): return
	var receipt: Dictionary = _gear().last_receipt
	print("Supply reserve ",_gear().stock.amounts[31],", hopper ",_unit(6).stored)
	check(receipt.get("accepted",false) and receipt.get("target",{}).get("id")==6 and _unit(6).stored==1
		and _gear().stock.amounts[31]==0,"one Concrete transferred to the correct hopper")
	check(game.count()==1 and game.jobs[1]=="reserve supplied" and _unit(5).cycles==0 and not _unit(2).enabled,
		"supply succeeds without running the line")
	tap(KEY_7)
	if not await turns(6): return
	check(_gear().last_receipt.get("reason")=="no_stock" and _unit(6).stored==1 and game.count()==1,
		"empty bin cannot duplicate stock or credit")


func _breaches() -> int:
	# Called only at a settled join. Sample the middle row of the tank base.
	var openings := 0
	for x: int in range(709,760):
		if controller.material._world.stored_material_at(x,816)!=62: openings += 1
	return openings


func _breach() -> void:
	if not await _open(728,856,"line_cutter"): return
	var wet: int = game.wet
	check(wet>=game.config.dry and _breaches()==0 and not _unit(7).enabled,"sealed basin and idle drain")
	host.sight = Vector2.UP.rotated(-0.16)
	if not await turns(35): return
	key(KEY_M,true)
	for i: int in 6:
		host.sight = Vector2.UP.rotated(-0.16+i*0.075)
		if not await turns(9): break
	key(KEY_M,false)
	for i: int in 8:
		if game.jobs[2]!="": break
		if not await turns(22): return
	var openings := _breaches()
	print("Ballast samples ",wet," -> ",game.wet,", base openings ",openings)
	check(_gear().accepted_uses>0 and openings>0 and not _unit(7).enabled and wet-game.wet>=game.config.dry,
		"a breach drains the tank with the pump switch untouched")
	check(game.count()==1 and game.jobs[2]=="water receded","actual material change earns ballast credit")


func run() -> void:
	root.size = Vector2i(1440,900)
	set_meta("cybersand_feature","shared_workbench")
	Maps.asked(self)
	_map = Maps.read("pressure")
	if not check(_map.has("actors"),"Pressure map available"):
		finish()
		return
	_map.start_breakable = true
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	_policy = bridge.default_liquid_policy()
	for fn: Callable in [_salvage,_supply,_breach]:
		await fn.call()
		if is_instance_valid(host): await _close()
	finish()
