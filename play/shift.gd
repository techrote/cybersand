
const RIDES := {5:[Vector2(2920,500),Vector2(3120,470),Vector2(3270,270)], 6:[Vector2(3330,60),Vector2(3432,84),Vector2(3432,112)]}
const CANAL := Rect2i(3500,440,1920,240)
var frames: Array[float] = []
var last := 0
func _tick() -> void:
	if host != null and is_instance_valid(host) and not host.paused and last > 0: frames.append((Time.get_ticks_usec()-last)/1000.0)
	last = Time.get_ticks_usec()
func water(r: Rect2i) -> int: return int(host.simulation_worker._world.water_experiment_observation(r.position,r.size).water_integer)
func tick() -> int: return host.physical_actor_session.tick
func play_shift() -> bool: # The whole shift by keys and the radio's own button.
	process_frame.connect(_tick); var from := Time.get_ticks_msec(); await shot("start")
	print("HAND canal ",water(CANAL)," cistern ",water(Rect2i(3400,100,420,460)))
	for i: int in ui.route._rows.size():
		var row: Dictionary = ui.route._rows[i]; var t := tick(); var ms := Time.get_ticks_msec(); frames.clear()
		if not await _job(i,row): await shot("stuck%02d" % i); return say(false,"job %d %s at %s  %s" % [i,row.label,ui.body_state(ui.pilot_id()).get("position"),ui.route.status()])
		frames.sort(); var n_ := frames.size(); var s := (Time.get_ticks_msec()-ms)/1000.0
		print("HAND job %02d %-14s %5.1f s, %4.1f steps/s, frame %.1f ms, 1%% worst %.1f, longest %.0f; %s; %s" % [i,row.label,s,(tick()-t)/s,frames[n_/2] if n_ else 0.0,frames[int(n_*0.99)] if n_ else 0.0,frames[-1] if n_ else 0.0,"canal %d" % water(CANAL) if host.paused else "running",str(ui.message).left(60)])
		await shot("done%02d" % i)
	print("HAND shift took ",(Time.get_ticks_msec()-from)/1000," s ",ui.route.status()); return true
func _job(i: int, row: Dictionary) -> bool:
	if host.paused:
		if ui.route.radio.go.is_visible_in_tree() and not ui.route.radio.go.disabled: click_at(ui.route.radio.go.get_global_transform_with_canvas()*(ui.route.radio.go.size*0.5)); await wait(14)
		else: return say(false,"radio button")
	if row.action == "survey":
		if not await click(ui.fieldwork.operate.text): return false
		return await until(func() -> bool: return ui.fieldwork._phase.is_empty() and host.paused and ui.route.progress > i,"survey "+row.label,40000)
	if host.paused: await key(KEY_P); await wait(12)
	var id: int = ui.pilot_id(); if not say(id==int(row.actor),"pilot #%d for %s" % [id,row.label]): return false
	var held := {}; var goal := 0; var t := Time.get_ticks_msec()
	while ui.route.progress == i and not host.paused and Time.get_ticks_msec()-t < 75000:
		await process_frame; var s: Dictionary = ui.body_state(id)
		if s.is_empty(): continue
		if id == 2: goal = _fly(held,s,RIDES.get(i,[]),goal)
		else: _hold(held,KEY_W if id==3 else KEY_D,true)
	for k: int in held: if held[k]: press(k,false)
	await wait(12); return ui.route.progress == i+1
func _hold(held: Dictionary, k: Key, on: bool) -> void:
	if bool(held.get(k,false)) != on: held[k] = on; press(k,on)
func _fly(held: Dictionary, s: Dictionary, goals: Array, goal: int) -> int:
	var p: Vector2 = s.position; var v: Vector2 = s.linear_velocity
	if goal < goals.size()-1 and p.distance_to(goals[goal]) < 34.0: goal += 1
	var to: Vector2 = goals[goal]-p; var want := Vector2(clampf(to.x*0.7,-100,100),clampf(to.y*0.8,-100,45))
	var err := clampf((want.x-v.x)*0.012,-0.45,0.45)-wrapf(s.rotation,-PI,PI)-float(s.angular_velocity)*0.35
	_hold(held,KEY_D,err>0.05); _hold(held,KEY_A,err<-0.05); _hold(held,KEY_W,v.y>want.y); return goal
