extends "res://tests/test_deckwalker_play.gd"

# -- --map=deckwalker --pilot-by-instance --desk --lighting
# Walk to Pure Rope on the unmodified start. Observe loaded contact on
# both sides of a single real ceiling catch through the foreground gantry.
var peak_tension := 0.0
var crossed := false
var highest := INF


func _aim(cell: Vector2) -> void:
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position + (cell-host.presentation_camera_origin()) * content.size / Vector2(host.current_view_size)
	var motion := InputEventMouseMotion.new()
	motion.position = host.world_view.get_global_transform_with_canvas() * local
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _observe_line() -> void:
	var ride: Dictionary = bench.actor_observation(2)
	if not ride.rope_attached: return
	highest = minf(highest,ride.position.y)
	peak_tension = maxf(peak_tension,ride.tension)
	if ride.position.x < ride.anchor.x and ride.tension > 0.0: crossed = true


func exercise() -> void:
	var session: Node = host.physical_actor_session
	var bodies: Array = session.bridge._body_rids.duplicate()
	if not check(bench.pilot_id() == 1 and bench.toggle_pause(),"pilot and play"): return
	if not await turns(24): return
	key(KEY_D,true)
	await turns(12)
	key(KEY_D,false)
	if not await turns(8): return
	var start: Vector2 = bench.goal.accepted_root(2)
	tap(KEY_QUOTELEFT)
	if not check(bench.pilot_id() == 2 and bench.goal.accepted_root(2) == start,"transfer at current pose"): return
	if not await turns(8): return
	var strip: Control = bench.cableworks
	check(strip.visible and session.workbench_control(1).lease_remaining == 0
		and host.workbench_presentation_frame.get("follow_instance_id") == 2,"camera and lease follow Pure Rope")
	_aim(Vector2(1338,440))
	if not await turns(8): return
	var sight: Vector2 = bench.actor_observation(2).cable.next
	if not check(sight.is_finite() and sight.y < 430 and sight.x < start.x,"clear shot to Play above the gantry"): return
	if not strip.latch: strip._latch.pressed.emit()
	controller.turn_finished.connect(_observe_line)
	tap(KEY_SPACE)
	key(KEY_X,true)
	await turns(15)
	key(KEY_X,false)
	var reeled: Dictionary = bench.actor_observation(2)
	check(reeled.cable.latched and reeled.anchor.distance_to(sight) < 2.0
		and reeled.cable.payout < start.distance_to(sight)-10.0 and peak_tension > 0.0,"tap latches and X hauls")
	if not await turns(70): return
	controller.turn_finished.disconnect(_observe_line)
	var swing: Dictionary = bench.actor_observation(2)
	check(crossed and highest < start.y-15 and swing.rope_attached and swing.anchor == reeled.anchor,
		"same catch bears load across the swing")
	tap(KEY_C)
	if not await turns(45): return
	var landed: Dictionary = bench.actor_observation(2)
	check(not landed.rope_attached and landed.traversal.support != "air","C releases and the ride lands")
	var runner: Vector2 = bench.goal.accepted_root(1)
	tap(KEY_QUOTELEFT)
	if not check(bench.pilot_id() == 1 and bench.goal.accepted_root(1) == runner,"return to the nearby runner"): return
	if not await turns(5): return
	key(KEY_D,true)
	await turns(10)
	key(KEY_D,false)
	check(bench.goal.accepted_root(1).x > runner.x+3.0 and session.workbench_control(2).lease_remaining == 0
		and host.workbench_presentation_frame.get("follow_instance_id") == 1,"Acrobat walks again with the only lease")
	check(session == host.physical_actor_session and bodies == session.bridge._body_rids
		and controller.active() and bench.route.progress == 0,"one cast and no false Course credit")
	records.append({"start":start,"anchor":swing.anchor,"peak":peak_tension,"highest":highest,
		"swing":swing.position,"landed":landed.position,"support":landed.traversal.support,"runner":runner})
