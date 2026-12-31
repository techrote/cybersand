extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Walk from Arrival past the parked Midge, take the first lift, dismount
# through the lip and drop down the next shaft. Read completed poses only.


func point() -> Vector2:
	return bench.body_state(1).position


func traversal() -> Dictionary:
	return bench.actor_observation(1).traversal


func exercise() -> void:
	if not check(bench.toggle_pause(),"run"): return
	if not await turns(30): return
	var start := point()
	if not check(traversal().support=="terrain" and bench.pilot_id()==1,"Arrival footing"): return
	key(KEY_D,true)
	key(KEY_W,true)
	for i: int in 24:
		if not await turns(6): return
		if traversal().climbing: break
	key(KEY_D,false)
	if not check(traversal().climbing and traversal().ladder=="lift-1107-442","walk to lift"): return
	var grip := point()
	print("PRESSURE GRIP ",grip," ",traversal().relative_velocity)
	for i: int in 22:
		if not await turns(10): return
		if point().y<428.0: break
	key(KEY_W,false)
	if not check(grip.y-point().y>90.0,"climb through open shaft"): return
	key(KEY_D,true)
	if not await turns(23): return
	key(KEY_D,false)
	if not await turns(25): return
	var landing := point()
	if not check(landing.x>=1140 and landing.y<442 and not traversal().climbing,"upper landing"): return
	key(KEY_D,true)
	for i: int in 22:
		if not await turns(4): return
		if point().x>=1244.0: break
	key(KEY_D,false)
	if not await turns(10): return
	if not check(traversal().drop,"second shaft allows descent"): return
	key(KEY_S,true)
	tap(KEY_SPACE)
	for i: int in 14:
		if not await turns(14): return
		if point().y>536.0: break
	key(KEY_S,false)
	if not await turns(10): return
	print("PRESSURE LIFTS ",[start,grip,landing,point()]," ",traversal())
	check(absf(point().y-start.y)<8.0 and traversal().support in ["terrain","deck"],
		"drop onto the next intact surface")
