extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Stock Helix, fully loaded, over the service deck. No replacement setup,
# direct body changes, sensor overrides or synthetic flight inputs.
var _fleet: Control
var _notices: Array[String] = []
var _closest := INF
var _generation := -1
var _steps := 0
var _bypassed := false
const HELIX_BOUNDS := Rect2(-19,-6,38,11)


func _track() -> void:
	var view: Dictionary = bench.actor_observation(10)
	# A centre-line reading alone misses the rotating wing tip. The stock
	# overhead across this approach ends at y=168.
	var hull := Transform2D(view.rotation,view.position)*HELIX_BOUNDS
	_closest = minf(_closest,hull.position.y-168.0)
	_bypassed = _bypassed or _fleet._units[10].steering=="bypass"
	_steps += 1


func _move(point: Vector2, ticks: int, obstacle: String = "") -> bool:
	_notices.clear()
	if not check(_fleet.command(10,"move",point),"Move to "+str(point)): return false
	var before: Dictionary = _fleet.snapshot().units[10]
	if _generation<0: _generation = _fleet._units[10].generation
	var end_tick: int = host.physical_actor_session.tick+ticks
	if not await until(func() -> bool: return host.physical_actor_session.tick>=end_tick,"flight to "+str(point),30000): return false
	if not check(controller.settle_for_pause(),"joined flight turn"): return false
	var view: Dictionary = bench.actor_observation(10)
	var flight: Dictionary = _fleet.snapshot()
	var result: Dictionary = flight.units[10]
	records.append({"goal":point,"position":view.position,"velocity":view.velocity,"state":result.steering,
		"reason":result.reason,"waypoint":result.waypoint,"mode":result.mode,"accepted":result.accepted})
	check(flight.auto==1 and flight.airborne==1 and flight.human==0 and bench.pilot_id()==1,"one guided flight")
	check(result.accepted>before.accepted+ticks/2 and result.target==point and view.control_generation==_generation,
		"new order retains its policy generation and target")
	if obstacle.is_empty():
		check(not result.blocked and result.reason.is_empty() and _notices.is_empty(),"clear orders shed stale obstruction")
		return check(result.mode=="hold" and view.position.distance_to(point)<2.5 and view.velocity.length()<4.0,
			"guided arrival at "+str(point))
	check(_notices.size()==1 and _notices[0].contains(obstacle),"one useful obstruction notice")
	return check(result.mode=="move" and result.blocked and result.reason==obstacle and result.steering=="waiting"
		and view.position.distance_to(result.waypoint)<2.5,"brake at a clear point and retain the refused target")


func exercise() -> void:
	var session: Node = host.physical_actor_session
	_fleet = bench.deckwalker.pressure.fleet
	if not check(bench.pilot_id()==1 and bench.toggle_pause(),"stock runner"): return
	if not await turns(25): return
	var start: Dictionary = bench.actor_observation(10)
	var body: RID = session._rigs[start.actor_id].bodies()[0].get_rid()
	if not check(_fleet.snapshot().units[10].pad==Vector2(858,230) and start.pixelflyers.payload.stock==96,"stock Helix pad and payload"): return
	var profile: Dictionary = _fleet._units[10].profile
	check(Rect2(profile.offset-profile.half,profile.half*2.0)==HELIX_BOUNDS,"off-centre Helix hull")
	_fleet.order_feedback.connect(func(id: int, text: String, refused: bool) -> void:
		if id==10 and refused: _notices.append(text))
	controller.turn_finished.connect(_track)
	# The 30-cell centre ray used to invent a wall on every order with
	# more than 11 horizontal cells to go, including the nearer retry.
	if not await _move(Vector2(902,99),326,"Low ceiling"): return
	check(bench.actor_observation(10).position.x>898,"lateral progress under the roof")
	if not await _move(Vector2(885,209),188): return
	if not await _move(Vector2(892,213),128): return
	if not await _move(Vector2(940,211),205,"Wall right"): return
	var at: Vector2 = bench.actor_observation(10).position
	check(at.x<900 and at.x>894,"brake before the starboard wing reaches the locker at x=920")
	if not await _move(Vector2(945,183),288): return
	controller.turn_finished.disconnect(_track)
	records.append({"closest":_closest,"steps":_steps,"bypass":_bypassed})
	check(_steps>900 and _closest>0.0 and _bypassed,"safe overhead clearance and a local bypass")
	check(host.physical_actor_session==session and body==session._rigs[start.actor_id].bodies()[0].get_rid()
		and bench.actor_observation(10).pixelflyers.payload.stock==96,"same physical craft and Sand")
	check(not _fleet.command(10,"move",Vector2(1240,183)) and _fleet.snapshot().units[10].target==Vector2(945,183),
		"out-of-range replacement cannot steal an active hover")
