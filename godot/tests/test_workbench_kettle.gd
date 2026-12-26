extends "res://tests/test_workbench_session_lifetime.gd"
## Drives Put the Kettle On the way a person does: ordinary keys, the radio's
## Take button and Cut + run. --from=N starts at job N with the vehicles where
## the earlier jobs would have left them, so stretches can be tried in parallel.
## --until=N stops after that job. --low takes the detours.
const Kettle = preload("res://scripts/workbench_kettle.gd")
const RIDES := {5:[Vector2(2920,500),Vector2(3120,470),Vector2(3270,270)], 6:[Vector2(3330,60),Vector2(3432,84),Vector2(3432,112)]}
const PARTS := [[0,4],[5,9],[10,13]]
var first := 0
var last := 99
var low := false
var gaps: Array[float] = []
var log_rows: Array = []

func option(key_name: String, fallback: int) -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"+key_name+"="): return int(a.get_slice("=",1))
	return fallback

func exercise() -> bool:
	# --case-part=2/3 is the middle third of the shift, each third from its own staged start.
	var part: Vector2i = preload("res://tests/support/case_part.gd").selection()
	if not check(part==Vector2i.ONE or (part.y==PARTS.size() and part.x>0),"case part"): return false
	var span: Array = [0,99] if part.y==1 else PARTS[part.x-1]
	first = option("from",span[0])
	last = option("until",span[1])
	low = "--low" in OS.get_cmdline_user_args()
	var made := Kettle.make(ui._liquids.bridge.default_liquid_policy())
	if not check(made.errors.is_empty(),"recipe "+str(made.errors)): return false
	var jobs: int = made.setup.route_events.size()
	var data: Dictionary = made.setup
	if low and first==0: data.actors[0].spawn = [720,546]
	if first > 0:
		data.route_events = data.route_events.slice(first)
		_stage(data)
	if not check(ui.ensure_strata().load_document({"setup":data,"document":made.document}),"load "+str(ui.message)): return false
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)==Kettle.EXTENT and paused_publication(),"installed"): return false
	print("WW22 installed at ",Time.get_ticks_msec()/1000," s ",ui.route._rows.size()," jobs")
	for i: int in range(first,mini(jobs,last+1)):
		var row: Dictionary = ui.route._rows[ui.route.progress]
		var begun := physical_tick()
		if not await job(i,row): return false
		print("WW22 job ",i," ",row.label," ok in ",physical_tick()-begun," steps at ",Time.get_ticks_msec()/1000," s")
		if i==0 and low and not await _cellar(): return false
	if "--fail" in OS.get_cmdline_user_args() and not await _come_up_short(): return false
	await shot("end")
	return true

## The detour starts behind the first marker: cut the timber hatch, reverse
## into the hole and take the haulage tunnel under the magnesium.
func _cellar() -> bool:
	if not host.paused and not check(ui.toggle_pause(),"pause at the hatch"): return false
	if not await until(paused_publication,"hatch pause"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(420,440),Vector2i(480,270))
	if not check(ui.strata.select_layer("play"),"Play target "+str(ui.message)): return false
	ui.paint_editor.select_tool("Eraser")
	ui._brush.value = 4
	for i: int in 4: await process_frame
	for down: bool in [true,false]:
		var cell := Vector2(638 if down else 714,563)
		var content: Rect2 = host.view_content_rect()
		var point: Vector2 = content.position+(cell+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
		var event := InputEventMouseButton.new()
		event.position = host.world_view.get_global_transform_with_canvas()*point
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	if not await until(func() -> bool: return "Brush completed" in str(ui.message),"hatch cut"): return false
	await shot("hatch")
	if not check(ui.toggle_pause(),"play after the hatch "+str(ui.message)) or not await advance("settle",10): return false
	key(KEY_A,true)
	var fell := await until(func() -> bool: return ui.body_state(1).position.y>640.0,"Scout drops through the hatch")
	key(KEY_A,false)
	print("WW22 cellar at ",ui.body_state(1).get("position"))
	await shot("cellar")
	return fell and await advance("land",40)


## No rain, no lift: the boat must stop at the weir and the course must say so.
## Restart then puts the first driver back with nothing held.
func _come_up_short() -> bool:
	var at: int = ui.route.progress
	if host.paused and not check(ui.toggle_pause(),"play dry "+str(ui.message)): return false
	if not await advance("neutral",10): return false
	if not check(ui.pilot_id()==3,"the boat has the helm, not #%d"%ui.pilot_id()): return false
	key(KEY_W,true)
	for leg: int in 6:
		if not await advance("dry run",420): return false
		print("WW22 dry ",ui.body_state(ui.pilot_id()).position.round())
	key(KEY_W,false)
	var s: Dictionary = ui.body_state(ui.pilot_id())
	print("WW22 dry run ends ",s.position.round()," r ",snappedf(s.rotation,0.01)," ",ui.route.status())
	await shot("dry")
	if not check(ui.route.progress<=at+1 and ui.route.progress<ui.route._rows.size() and s.position.x<Kettle.CANAL[1] and s.position.x>Kettle.CANAL[1]-120,"the weir holds a dry boat"): return false
	if not check(ui.toggle_pause(),"pause after failure") or not await until(paused_publication,"failure paused"): return false
	if not check(ui.route.retry(),"restart "+str(ui.message)): return false
	if not await until(func() -> bool: return paused_publication() and native_tick()==0,"fresh start"): return false
	var pilot := int(ui.route._rows[0].actor)
	if not check(ui.route.progress==0 and ui.pilot_id()==pilot,"first driver again"): return false
	var before: Vector2 = ui.body_state(pilot).position
	if not check(ui.toggle_pause(),"play restarted") or not await advance("hands off",40): return false
	return check(absf(ui.body_state(pilot).position.x-before.x)<6.0,"nothing is still held after restart")


func _stage(data: Dictionary) -> void:
	var spots := {}
	if first>1: spots[1] = Vector2(1560,790) if low else Vector2(1660,696)
	if first>4: spots[1] = Vector2(2770,766) if low else Vector2(2770,606)
	if first>6: spots[2] = Vector2(3432,112)
	if first>11: spots[4] = Vector2(6590,820)
	for actor: Dictionary in data.actors:
		if actor.id==3 and not OS.get_environment("BOAT").is_empty(): data.actors[2] = Setup.instance(OS.get_environment("BOAT"),3,Kettle.CREW[2][2])
		if spots.has(actor.id): actor.spawn = [spots[actor.id].x,spots[actor.id].y]
	if first>2: data.edits.append([1764,632,100,88,0])
	if first>7 and "--fail" not in OS.get_cmdline_user_args(): data.edits.append([3500,Kettle.HIGH_WATER,1920,Kettle.LOW_WATER-Kettle.HIGH_WATER,3])

func shot(label: String) -> void:
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))

func job(index: int, row: Dictionary) -> bool:
	var at: int = ui.route.progress
	if host.paused:
		if not check(ui.route.radio.focus_job(),"focus "+row.label+" "+str(ui.message)): return false
		for i: int in 6: await process_frame
	await shot("job%02d"%index)
	if row.action=="survey":
		var field: Control = ui.fieldwork
		if not check(field.begin(true),"begin "+row.label+" "+str(field.status.text)): return false
		if not await until(func() -> bool: return field._phase.is_empty() and paused_publication(),"measure "+row.label): return false
		print("WW22 read ",field.status.text)
		await shot("done%02d"%index)
		return check(ui.route.progress==at+1,"survey "+row.label+" "+str(field.status.text))
	if host.paused:
		if not check(ui.toggle_pause(),"play "+row.label+" "+str(ui.message)): return false
		if not await advance("neutral",10): return false
	var id: int = ui.pilot_id()
	if not check(id==int(row.actor),"pilot #%d for %s, have #%d"%[row.actor,row.label,id]): return false
	var limit := physical_tick()+option("limit",4200)
	var held := {}
	var goal := 0
	var next := physical_tick()
	var stuck := 0
	var was := Vector2.INF
	while ui.route.progress==at and physical_tick()<limit and not host.paused:
		var tick := physical_tick()
		await process_frame
		if physical_tick()==tick: continue
		var s: Dictionary = ui.body_state(id)
		if s.is_empty(): continue
		if id==2: goal = _fly(held,s,RIDES.get(index,[]),goal)
		else: _hold(held,KEY_W if id==3 else KEY_D,true)
		if physical_tick()>=next:
			next += 60
			var p: Vector2 = s.position
			print("WW22 ",row.label," ",physical_tick()," ",p.round()," r ",snappedf(s.rotation,0.01)," ",ui.route.status())
			stuck = stuck+1 if p.distance_to(was)<1.5 else 0
			was = p
			if stuck>=6: break
	for k: int in held: if held[k]: key(k,false)
	if not check(ui.route.progress==at+1,row.label+" at "+str(ui.body_state(id).get("position"))+" "+ui.route.status()): return false
	if row.action=="pause": return await until(paused_publication,"stamp")
	for i: int in 8: await process_frame
	return true

func _hold(held: Dictionary, k: Key, on: bool) -> void:
	if bool(held.get(k,false))==on: return
	held[k] = on
	key(k,on)

func _fly(held: Dictionary, s: Dictionary, goals: Array, goal: int) -> int:
	var p: Vector2 = s.position
	var v: Vector2 = s.linear_velocity
	if goal<goals.size()-1 and p.distance_to(goals[goal])<34.0: goal += 1
	var to: Vector2 = goals[goal]-p
	var want := Vector2(clampf(to.x*0.7,-100,100),clampf(to.y*0.8,-100,45))
	var err := clampf((want.x-v.x)*0.012,-0.45,0.45)-wrapf(s.rotation,-PI,PI)-float(s.angular_velocity)*0.35
	_hold(held,KEY_D,err>0.05)
	_hold(held,KEY_A,err<-0.05)
	_hold(held,KEY_W,v.y>want.y)
	return goal
