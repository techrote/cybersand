extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Optionally set CYBERSAND_DIAG_ACTOR_AUTHORITY=material_history and
# CYBERSAND_DIAG_PRESENTATION=coherent before launching.
var game: Control


func _camera(id: int) -> bool:
	if not await turns(5): return false
	# Coherent presentation can briefly withhold a pose during handoff.
	# Wait for a fresh frame for this ID instead of accepting its predecessor.
	if not await until(func() -> bool:
		var current: Dictionary = host.workbench_presentation_frame
		return current.get("follow_instance_id")==id and current.get("follow_target",Vector2.INF).is_finite() \
			and not current.get("follow_held",false),"fresh view #%d" % id,6000):
		print("WATCH REFUSAL ",host.workbench_presentation_frame.get("reasons",{}))
		return false
	var frame: Dictionary = host.workbench_presentation_frame
	var origin: Vector2 = host.camera_origin
	var target: Vector2 = frame.get("follow_target",Vector2.INF)
	var centre := origin+Vector2(host.current_view_size)*0.5
	print("WATCH ",id," policy ",frame.get("policy")," frame ",frame.get("follow_instance_id"),
		" target ",target," centre ",centre," root ",bench.goal.accepted_root(id))
	if not check(bench.follow_id()==id and frame.get("follow_instance_id")==id and target.is_finite(),
			"presentation follows explicit instance #%d" % id): return false
	var bearing: Vector2 = game.chart.bearing_origin(Vector2.INF)
	check(bearing.is_finite() and bearing.distance_to(target)<18,"bearings use the observed hull")
	return check(centre.distance_to(target)<3.0,"camera centres the watched pose")


func exercise() -> void:
	game = bench.deckwalker.pressure
	var fleet: Control = game.fleet
	var session: Node = host.physical_actor_session
	var run_id: String = session.run_id
	var authored: Dictionary = bench.authored_start().duplicate(true)
	var inspector: int = bench.selected_id()
	if DisplayServer.get_name()=="headless": root.size = Vector2i(1280,720)
	for i: int in 4: await process_frame
	var flyers: Array = fleet.snapshot().units.keys()
	print("WATCH STRIP ",game.get_combined_minimum_size()," ",game.get_global_rect()," chart ",game.chart.size)
	check(game.chart.expanded and game.chart.overview().size()==flyers.size(),"arrival log with every pad")
	check(root.get_visible_rect().encloses(game.get_global_rect()),"flight controls fit")
	await capture("pressure-watch-arrival")
	game._view.show_popup()
	await process_frame
	check(game.picking() and game._camera_choices.has(4),"View lists Needle")
	game._view.get_popup().hide()
	game._view_pressed(game._camera_choices.find(4))
	check(game.watch_id()==4 and bench.pilot_id()==1 and bench.selected_id()==inspector,"camera only")
	check(not game.watch(7) and game.watch_id()==4,"opponent cannot be watched as a flyer")
	check(bench.authored_start()==authored and fleet.snapshot().airborne==0,"watch leaves the start and orders untouched")
	if not check(bench.toggle_pause(),"play"): return
	if not await turns(22): return
	if not _verify_mode() or not await _camera(4): return
	check(fleet.snapshot().units[4].mode=="parked" and game.count()==0,"watching a parked hull is not a flight")
	if not check(fleet.command(4,"hold"),"guided lift"): return
	if not await turns(25): return
	if not await _camera(4): return
	await capture("pressure-watch-lift")
	var guided: Dictionary = session.workbench_control(4)
	var target: Vector2 = fleet.snapshot().units[4].target
	check(not fleet.command(4,"move",Vector2.ZERO),"out of range")
	var unit: Dictionary = game.chart.overview()[flyers.find(4)]
	check(unit.refused and unit.watched and unit.mode=="hold" and unit.target==target,"refusal retains original order")
	check(game.order_notice.id==4 and game.order_notice.refused,"notice names the affected flyer")
	if not check(fleet.command(5,"pilot"),"take direct control of Kestrel"): return
	if not await _camera(4): return
	check(bench.pilot_id()==5 and session.workbench_control(4).generation==guided.generation
		and session.workbench_control(4).accepted>guided.accepted,"guidance and direct lease coexist with watch")
	var y: float = bench.actor_observation(5).position.y
	key(KEY_W,true)
	var climbed := await turns(24)
	key(KEY_W,false)
	if not climbed: return
	check(bench.actor_observation(5).position.y<y-1.0 and game.watch_id()==4 and fleet.snapshot().units[4].mode=="hold",
		"thrust reaches the direct pilot while watching another craft")
	game.toggle()
	await capture("pressure-watch-log")
	game.toggle()
	if not check(game.watch(5) and fleet.command(5,"hold"),"pin craft before handing it to guidance"): return
	if not await _camera(5): return
	check(bench.pilot_id()==1 and fleet.snapshot().units[5].mode=="hold" and fleet.snapshot().auto==2,
		"the runner pilots while the camera stays on the second guided flight")
	if not check(fleet.command(5,"pilot"),"retake the watched flight"): return
	var before: Dictionary = session.workbench_control(5)
	if not check(game.watch(game.PILOT),"follow current pilot"): return
	if not await _camera(5): return
	check(session.workbench_control(5).generation==before.generation,"following preserves the lease")
	if not check(fleet.command(5,"runner"),"return"): return
	if not await _camera(1): return
	var old_size: Vector2i = host.current_view_size
	game.toggle()
	check(game.chart.expanded,"briefing open before fit")
	check(game.watch(game.FIT) and game.watch_id()==0 and host.current_view_size==Setup.extent_of(bench.applied),"fit")
	check(not game.chart.expanded,"full district is unobstructed")
	await capture("pressure-watch-fit")
	check(game.watch(4) and host.current_view_size==old_size,"restore zoom")
	if not await _camera(4): return
	bench.set_camera(1)
	check(game.watch_id()==0 and bench.follow_id()==bench.selected_id(),"Follow selected releases the pin")
	if not check(game.watch(4),"watch again after Follow selected"): return
	bench.set_camera(0)
	check(game.watch_id()==0 and bench.follow_id()==bench.selected_id(),"Free clears the pin")
	check(game.watch(game.OVERVIEW) and game.chart.expanded and game.chart.overview_only,"flight overview")
	if not await turns(3): return
	await capture("pressure-watch-overview")
	fleet._press("move")
	check(fleet._point_id>0 and not game.chart.expanded,"Move exposes the actual playfield")
	fleet.cancel()
	check(game.watch_id()==0 and session.run_id==run_id and bench.pilot_id()==1,"no owner replacement or takeover")
	if not check(game.watch(4) and fleet.hit(4,100.0),"disabled hull still exists"): return
	if not await _camera(4): return
	check(fleet.snapshot().units[4].mode=="down" and game.count()==0,"watching a disabled hull grants no credit")
	if not check(game.watch(6),"watch a different pad"): return
	fleet._disable(fleet._units[6],true)
	check(game.watch_id()==0 and not game.watch(6) and bench.follow_id()==bench.selected_id(),"lost hull releases watch")
	game._views()
	check(game._view.get_popup().is_item_disabled(game._camera_choices.find(6)),"lost hull unavailable in View")


func _verify_mode() -> bool:
	var frame: Dictionary = host.workbench_presentation_frame
	print("WATCH MODE ",frame.get("policy")," ",host.workbench_actor_authority()," ",frame.get("valid"))
	return check(frame.get("policy")==("physical_owner" if host.workbench_actor_authority()=="physical_owner" else "coherent"),"presentation policy")
