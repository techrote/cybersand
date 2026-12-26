extends "res://tests/test_workbench_session_lifetime.gd"
# Paced companion to Meridian on the tall map: opening minute, the cistern
# emptying, a full-height climb beside it, a cross-map flight and the return.
# The camera moves on wall time so a slow frame does not shorten the journey.
const Kettle = preload("res://scripts/workbench_kettle.gd")
const RAIN := 1
var meter := preload("res://tests/workbench_pace_meter.gd").new()


func exercise() -> bool:
	var made := Kettle.make(ui._liquids.bridge.default_liquid_policy())
	if not check(made.errors.is_empty(),"recipe "+str(made.errors)): return false
	if not check(ui.ensure_strata().load_document({"setup":made.setup,"document":made.document}),"load "+str(ui.message)): return false
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)==Kettle.EXTENT and paused_publication(),"installed"): return false
	if not await meter.start(host,ui,"kettle"): return false
	var done := await _tour()
	meter.stop()
	return done


func _tour() -> bool:
	var view: Vector2i = host.current_view_size
	ui.set_camera(0)
	ui._set_view(Vector2(360,380),view)
	for i: int in 6: await process_frame
	if not check(ui.toggle_pause(),"play "+str(ui.message)): return false
	meter.mark("opening")
	if not await _hold(4.0): return false
	if not await _pause(): return false
	var field: Control = ui.fieldwork
	if not check(field.show_strip(false) and field.choose(RAIN),"frame the plug"): return false
	field.duration.select(field.duration.get_item_index(0))
	for i: int in 4: await process_frame
	if not check(field.begin(true),"pull the plug "+str(field.status.text)): return false
	if not await until(func() -> bool: return field._phase=="running" and not host.paused,"plug pulled"): return false
	meter.mark("rain")
	if not await _hold(3.0): return false
	meter.mark("climb")
	if not await _glide([Vector2(3380,560),Vector2(3380,20),Vector2(3300,560)],4.0,view): return false
	meter.mark("cross")
	if not await _glide([Vector2(3300,560),Vector2(7100,420),Vector2(5200,100)],5.0,view): return false
	meter.mark("return")
	if not await _glide([Vector2(5200,100),Vector2(3400,420)],2.0,view): return false
	if not await _hold(2.0): return false
	return await _pause()


func _pause() -> bool:
	var ok: bool = ui.toggle_pause()
	meter.mark("paused")
	return check(ok,"pause") and await until(paused_publication,"paused")


func _hold(seconds: float) -> bool:
	var end := Time.get_ticks_usec()+int(seconds*1e6)
	while Time.get_ticks_usec()<end: await process_frame
	return check(not host.paused,"still running")


func _glide(stops: Array, seconds: float, view: Vector2i) -> bool:
	var began := Time.get_ticks_usec()
	var t := 0.0
	while t < 1.0:
		t = minf(1.0,(Time.get_ticks_usec()-began)/(seconds*1e6))
		var leg := mini(int(t*(stops.size()-1)),stops.size()-2)
		var part := t*(stops.size()-1)-leg
		ui._set_view(stops[leg].lerp(stops[leg+1],part*part*(3.0-2.0*part)),view)
		await process_frame
	return check(not host.paused,"still running")
