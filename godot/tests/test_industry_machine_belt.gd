extends "res://tests/test_industry_machine_workbench.gd"

# No steering. Only the accepted belt contact can accelerate the runner.
var riding := 0
var max_v := 0.0


func _bear() -> void:
	var runner: Dictionary = ui.actor_observation(1)
	if runner.get("traversal",{}).get("support") == "belt":
		riding += 1
		max_v = maxf(max_v,runner.velocity.x)


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	var industry := Industry.fresh()
	industry.machines.units = [_row(1,"conveyor",280,{"existing":true,"enabled":false})]
	industry.machines.next_id = 2
	config.edits.append(Machines.stamp(industry.machines.units[0]))
	config.deckwalker.industry = industry
	if not check(ui.apply(config),"belt start · "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui.breakable.want(true)
	if not await until(func()->bool: return ui.breakable.awake,"admitted"): return false
	var ctl: Node = host.workbench_mechanics
	ctl.turn_finished.connect(_bear)
	if not check(ui.toggle_pause(),"play"): return false
	if not await _turns(40): return false
	var start: Dictionary = ui.actor_observation(1)
	if not check(riding==0 and not _state(1).active and absf(start.velocity.x)<1.5,"idle on an unpowered belt"): return false
	_tap(KEY_I)
	if not await _turns(65): return false
	var runner: Dictionary = ui.actor_observation(1)
	evidence.append({"ticks":riding,"peak":max_v,"position":runner.position,"support":runner.traversal})
	check(_state(1).active and riding>3 and max_v>5.0 and runner.position.x>start.position.x+4.0,"belt carries runner by support velocity")
	return true
