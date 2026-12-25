extends Control

## Demolition Shift: a replayable job on one ordinary, editable Structures start.
## This node picks the start, turns a click into a live cut, burns the authored
## fuse and reads the result back. It never moves a body, writes a cell or
## decides an outcome: supports, crossings and cargo are measured in the shared
## native World and its one Rapier space. Site data: tools/demolition/site.py.
const Charges = preload("res://scripts/workbench_charges.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const PowerTune = preload("res://scripts/workbench_power_tune.gd")
const SITE := "res://data/demolition/shift.json"
const META := &"cybersand_demolition_shift"
const REACH := 200.0
const STEP := 10.0 # Tallest step the tracked machines climb.
const GAP := 14.0
const HEADROOM := 30.0
const CREDIT_TURNS := 30
const CUT_REFUSALS := {"nothing_to_cut":"Nothing here can be cut. Aim at a beam, post, slab or loose rubble.","too_thick":"Too thick to cut here."}
const FALL_TICKS := 61.0 # Roof to road on the long wall.
const PILOT := 1
const CORE := 2
const DRIVE_KEYS := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]
const TINT := Color("ffc760")
enum Phase {OFF,OPENING,READY,PLAYING,DONE}

var wb: Control
var site: Dictionary = {}
var job: Dictionary = {}
var ride := ""
var phase := Phase.OFF
var torch := true
var cuts: Array[Dictionary] = []
var events: Array[Dictionary] = []
var ridden: Dictionary = {} # Live body id -> turns the pilot stood on it.
var report: Dictionary = {}
var fuse_tick := -1
var core_tick := -1 # Turn the core was delivered at the lift.
var _lifting := 0
var _loaded := false
var _spilled := 0
var lift := "" # "high" or "low", wherever the core was handed over.
var _stock := false
var _power_box: CheckButton
var aboard := 0
var restart_usec := 0
var _charges := Charges.new()
var _towed := false
var _credit := 0 # Turns the core has sat still in a lift bay, for the ring on screen.
var _over := 0
var _baseline: Dictionary = {}
var _tries := 0
var _next_try := 0
var _autoplay := false
var _installed: Array = [] # The job and ride the live site was built for.
var _plan: Dictionary = {}
var _hover := Vector2i(-1,-1)
var _notice := ""
var _notice_until := 0
var _card: PanelContainer
var _title: Label
var _jobs: OptionButton
var _rides: OptionButton
var _go: Button
var _text: Label
var _bar: HBoxContainer
var _status: Label
var _torch_box: CheckButton


func mount(bench: Control) -> void:
	wb = bench
	name = "DemolitionShift"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 35
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("shift.open","Demolition Shift · choose a job","Cut supports, use the rubble, ride the cage down and clock out.",open)
	wb.actions.register_action("shift.restart","Demolition Shift · restart","Rebuild the uncut site with new physics bodies and play again.",restart)
	wb.actions.register_action("shift.leave","Demolition Shift · leave","Hide the job and keep the World for editing.",leave)
	hide()
	set_process(false)
	var pending: Dictionary = wb.get_tree().get_meta(META,{})
	if not pending.is_empty():
		wb.get_tree().remove_meta(META)
		_adopt(pending)
	elif "--demolition" in OS.get_cmdline_user_args() and not wb.get_tree().has_meta(&"cybersand_demolition_opened"):
		wb.get_tree().set_meta(&"cybersand_demolition_opened",true)
		_open_when_ready.call_deferred()


func _open_when_ready() -> void:
	while is_instance_valid(wb) and wb.is_inside_tree() and (wb.applied.is_empty() or wb.busy() or not wb.host.paused): await wb.get_tree().process_frame
	if is_instance_valid(wb) and wb.is_inside_tree() and phase == Phase.OFF: open()


static func read() -> Dictionary:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(SITE))
	return row if row is Dictionary and row.get("format") == "cybersand-demolition-shift" and int(row.get("version",0)) == 1 else {}


## The ordinary start for a job. Anyone can open, edit and save it.
static func build(data: Dictionary, model: String, policy: PackedInt32Array, hot: bool = true) -> Dictionary:
	var doc: Dictionary = Setup.fresh(policy,Vector2i(int(data.extent[0]),int(data.extent[1])))
	for place: Array in [[model,data.spawn.pilot],[Setup.BARREL,data.spawn.core]]:
		var feet: float = Catalog.bounds(str(place[0])).end.y
		var actor: Dictionary = Setup.instance(str(place[0]),doc.actors.size()+1,Vector2(float(place[1][0]),float(place[1][1])-feet-1.0))
		Maps.hand_over(actor)
		if place[0] == Setup.BARREL: # Lying down it rides on a deck; standing it topples.
			actor["spawn_rotation_degrees"] = 90.0
			actor.spawn[1] = float(place[1][1])-Catalog.bounds(Setup.BARREL).size.x*0.5-1.0
		if hot and PowerTune.offers(str(place[0])): actor.options["tune"] = PowerTune.HOT
		doc.actors.append(actor)
	doc.next_id = doc.actors.size()+1
	doc.selected = PILOT
	Setup.stamp_looks(doc,true)
	doc.brush = 4
	return doc


## The site's cells and their looks, checked against the hash in the site file.
static func cells(data: Dictionary, chosen: Dictionary) -> Dictionary:
	var sheet := "shift-jam" if chosen.get("jam",false) else "shift"
	var row: Dictionary = data.play[sheet]
	var raw := FileAccess.get_file_as_bytes(SITE.get_base_dir().path_join(sheet+".play")).decompress(int(row.bytes),FileAccess.COMPRESSION_DEFLATE)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	if not raw.is_empty(): digest.update(raw)
	if raw.size() != int(row.bytes) or digest.finish().hex_encode() != str(row.sha256): return {}
	return {"schema":1,"extent":Vector2i(int(data.extent[0]),int(data.extent[1])),"cells":raw,"sha256":str(row.sha256)}


func running() -> bool:
	return phase != Phase.OFF


func open() -> bool:
	if site.is_empty(): site = read()
	if site.is_empty(): return wb.refuse("The Demolition Shift site file is missing or from another version.")
	_build_card()
	if job.is_empty(): _choose(str(site.jobs[0].id),str(site.jobs[0].ride))
	_brief()
	show()
	set_process(true)
	return true


func start(job_id: String, model: String = "", play: bool = false, stock: bool = false) -> bool:
	if site.is_empty(): site = read()
	if site.is_empty(): return wb.refuse("The Demolition Shift site file is missing or from another version.")
	var chosen: Array = site.jobs.filter(func(row: Dictionary) -> bool: return row.id == job_id)
	if chosen.is_empty(): return wb.refuse("Unknown job.")
	if model.is_empty(): model = str(chosen[0].ride)
	if not Catalog.supports(model,"human"): return wb.refuse("Nobody can drive that machine.")
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	var doc := build(site,model,policy,not stock)
	var sheet := cells(site,chosen[0])
	if sheet.is_empty(): return wb.refuse("The site's cells are damaged.")
	var error := Setup.validate(doc)
	if not error.is_empty(): return wb.refuse(error)
	var request := {"job":job_id,"ride":model,"play":play,"stock":stock,"asked":Time.get_ticks_usec()}
	# A Structures lease ends with its World. The next site is always a new Main,
	# a new native World, new actors and a new physics space.
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired():
		wb.get_tree().set_meta(META,request)
		if wb.host.workbench_restart(doc,{},sheet,false,"demolition-shift"): return true
		wb.get_tree().remove_meta(META)
		return wb.refuse("Could not restart: "+str(wb.host.microscenario_error))
	if not wb.host.paused and not wb.toggle_pause(): return false
	if not wb.apply(doc,false,0,false,false,{},sheet,false): return false
	_adopt(request)
	return true


func restart() -> bool:
	if job.is_empty(): return open()
	return start(str(job.id),ride,true,_stock)


func leave() -> bool:
	phase = Phase.OFF
	if is_instance_valid(wb.workspace_layout): wb.workspace_layout.set_collapsed(false)
	hide()
	set_process(false)
	wb.message = "Shift closed. Structures still owns this World; Restore start to edit from the beginning."
	return true


func _adopt(request: Dictionary) -> void:
	if site.is_empty(): site = read()
	_build_card()
	_choose(str(request.job),str(request.ride))
	_stock = bool(request.get("stock",false))
	if is_instance_valid(_power_box): _power_box.set_pressed_no_signal(not _stock)
	_installed = [job.id,ride,_stock]
	cuts.clear()
	events.clear()
	ridden.clear()
	report.clear()
	_baseline.clear()
	fuse_tick = -1
	core_tick = -1
	aboard = 0
	_lifting = 0
	_loaded = false
	_spilled = 0
	lift = ""
	_charges = Charges.new(site.blast.size())
	_towed = false
	_credit = 0
	_over = 0
	_tries = 0
	_autoplay = bool(request.get("play",false))
	restart_usec = int(request.get("asked",0))
	phase = Phase.OPENING
	_card.hide()
	show()
	set_process(true)


func _controller() -> Node:
	return wb.host.workbench_mechanics


func _opening() -> void:
	if wb.applied.is_empty() or wb.busy() or not wb.host.paused or wb.host.physical_actor_session == null: return
	wb.host.prepare_workbench_mechanics()
	var ctl := _controller()
	if not ctl.active():
		if ctl._enable_pending or Time.get_ticks_msec() < _next_try: return
		_next_try = Time.get_ticks_msec()+80
		_tries += 1
		if _tries > 60:
			phase = Phase.OFF
			_say("The site could not start: "+str(wb.message))
			return
		ctl.enable_from_drive()
		return
	for row: Dictionary in site.keep: _baseline[row.id] = _member_cells(row.region)
	wb.pilot_instance(PILOT)
	# Fill the pane: 270 cells high, as wide as its shape allows.
	var pane: Vector2 = wb.host.world_view.size
	var window := Vector2i(clampi(int(270.0*pane.x/maxf(pane.y,1.0)),480,int(site.extent[0])),270)
	wb._set_view(_position(PILOT)-Vector2(window)*Vector2(0.5,0.63),window)
	wb.set_camera(1)
	if not site.get("lighting",{}).is_empty(): wb.lighting.suggest(site.lighting)
	restart_usec = Time.get_ticks_usec()-restart_usec if restart_usec > 0 else 0
	# The paint controls fold away for the job; ▸ Controls brings them back.
	if is_instance_valid(wb.workspace_layout): wb.workspace_layout.set_collapsed(true)
	phase = Phase.READY
	if _autoplay: _play()
	else: _brief()


func _play() -> void:
	if phase != Phase.READY or not wb.toggle_pause(): return
	phase = Phase.PLAYING
	_card.hide()
	wb.message = str(job.name)+" · "+str(job.brief)


func ticks() -> int:
	return _controller().completed_intervals if running() and _controller() != null else 0


func _position(id: int) -> Vector2:
	return Vector2(wb.body_state(id).get("position",Vector2(-1,-1)))


func _zone(key: String) -> Rect2:
	var box: Array = site.zones[key]
	return Rect2(box[0],box[1],box[2],box[3])


## Called once per completed shared turn, inside its publication. Read only: a
## cut or a pause waits until the turn has been handed over.
func completed_step() -> void:
	if phase != Phase.PLAYING or not _controller().active(): return
	var tick := ticks()
	var at := _position(PILOT)
	var body := body_under(at)
	if body > 0:
		if not ridden.has(body): _note("ride",{"body":body,"at":at})
		ridden[body] = int(ridden.get(body,0))+1
	var core := _position(CORE)-at
	aboard = aboard+1 if absf(core.x) < 24.0 and core.y < -4.0 and core.y > -21.0 else 0
	if aboard == 20 and core_tick < 0: _say("Core aboard. It only stays if you are smooth.")
	# Delivered means brought: for half a second, stopped inside a lift bay, the
	# core rested on the deck or hung on the machine's own line.
	var towing: bool = _towing_core()
	# Half a second off the deck is a spill, not a bounce. Say it once each time.
	if aboard > 30: _loaded = true
	_spilled = _spilled+1 if _loaded and aboard == 0 and not towing and core_tick < 0 else 0
	if _spilled == 30:
		_loaded = false
		_note("spill",{"at":at+core})
		# The stock setup has no working line.
		_say("The core is off. Point at it and press V to winch it." if ride == "pixeltank_scout_virtual" and not _stock else "The core is off.")
	var bay := "high" if _zone("high").has_point(at+core) else "low" if _zone("lift").has_point(at+core) else ""
	var parked: bool = (aboard > 30 or towing) and not bay.is_empty() and Vector2(wb.body_state(PILOT).linear_velocity).length() < 4.0
	_lifting = _lifting+1 if parked else 0
	var owed: bool = core_tick < 0 or (lift == "low" and bay == "high")
	_credit = _lifting if owed else 0
	if towing != _towed:
		_towed = towing
		_note("line",{"on":towing,"at":at+core})
		if owed: _say("Line on the core. Haul it into a lift bay and stop." if towing else "Line off the core.")
	if _lifting == CREDIT_TURNS and (core_tick < 0 or (lift == "low" and bay == "high")):
		core_tick = tick
		_note("core",{"at":at+core,"carried":aboard,"towed":towing,"lift":bay})
		lift = bay
		_say("Core delivered: high lift." if bay == "high" else "Core delivered: low lift. The high one pays more.")
	if fuse_tick < 0 and _zone("fuse").has_point(at):
		fuse_tick = tick
		_note("fuse",{"at":at})
		_say("Fuse lit. Keep moving.")
	if fuse_tick >= 0:
		var index := _charges.due(tick,func(i: int) -> bool:
			var charge: Dictionary = site.blast[i]
			# The keystone fills the pit ahead. A machine that outruns the clock drops it early.
			return tick >= _blast_turn(i) or (charge.has("ahead") and at.x < float(charge.ahead)))
		if index >= 0:
			_charges.wait(index,tick)
			_blast.call_deferred(index)
	var state: Dictionary = wb.body_state(PILOT)
	_over = _over+1 if absf(wrapf(float(state.get("rotation",0.0)),-PI,PI)) > 2.2 and Vector2(state.get("linear_velocity",Vector2.ZERO)).length() < 4.0 else 0
	if _over == 90 and str(ride).begins_with("pixeltank"): _say("On your roof. Backspace restarts the shift.",9000)
	if _zone("out").has_point(at) and fuse_tick >= 0: _finish.call_deferred()


func _towing_core() -> bool:
	var session: Node = wb.host.physical_actor_session
	var pilot: Node = session._rigs[session.slot_for_instance(PILOT)]
	var core: Node = session._rigs[session.slot_for_instance(CORE)]
	return pilot.has_method("held_body") and pilot.held_body() != null and pilot.held_body() == core.bodies()[0]


## The fuse is a clock, cut for the machine's cruising pace. Dawdle and the roof
## lands on you or in front of you; nothing waits for the pilot.
func _blast_turn(index: int) -> int:
	var row: Dictionary = site.blast[index]
	var pace := float(_ride_row(ride).get("pace",site.pace))/60.0
	var start_x := _zone("fuse").end.x
	var turn := (start_x-float(row.ahead))/pace if row.has("ahead") else (start_x-float(row.clear)+78.0)/pace-FALL_TICKS
	return fuse_tick+maxi(12,int(turn))+int(row.get("slack",0))


func _blast(index: int) -> void:
	if phase != Phase.PLAYING or not _controller().active(): return
	var at: Array = site.blast[index].at
	var result: Dictionary = _controller().cut(Vector2i(int(at[0]),int(at[1])))
	var before: int = _charges.rows[index].state
	var state := _charges.settle(index,ticks(),result)
	_note("blast",{"charge":index+1,"state":["waiting","fired","cleared","dud"][state],"accepted":result.get("accepted",false),"reason":str(result.get("reason","")),
		"tries":_charges.rows[index].tries,"cells":result.get("removed_cells",0),"bodies":result.get("new_body_ids",[]),"usec":result.get("cut_usec",0)})
	if before != Charges.WAITING: return
	match state:
		Charges.FIRED: _say("Charge %d of %d" % [_charges.count(Charges.FIRED),site.blast.size()],900)
		Charges.CLEARED: _say("Charge %d: already cleared" % (index+1),1500)
		Charges.DUD: _say("Charge %d did not go off" % (index+1),2500)


## One torch cut where the player points. The site has two rules and no hidden
## answer: be within reach, and stand on the cage before cutting its post.
func cut(cell: Vector2i) -> bool:
	if phase != Phase.PLAYING and phase != Phase.READY: return false
	var at := _position(PILOT)
	if at.distance_to(Vector2(cell)) > REACH: return _refuse("Out of reach. Drive closer.")
	for row: Dictionary in site.marks:
		if row.has("aboard") and absf(cell.x-float(row.at[0])) < 12.0 and cell.y < int(row.at[1])+60:
			var box: Array = row.aboard
			if not Rect2(box[0],box[1],box[2],box[3]).has_point(at): return _refuse("Drive onto the cage until you touch its post.")
	# The clock starts with the first thing that happens, not the first click.
	if phase == Phase.READY:
		var plan: Dictionary = _controller().material.cut_plan(cell)
		if not plan.get("accepted",false): return _refuse(CUT_REFUSALS.get(plan.get("reason",""),"Not ready to cut yet. Try again."))
		_play()
	var result: Dictionary = _controller().cut(cell)
	if not result.get("accepted",false): return _refuse(str(result.get("message",result.get("reason","Cut refused."))))
	cuts.append({"tick":ticks(),"at":[cell.x,cell.y],"cells":result.removed_cells,"body":result.body_id,"new":result.new_body_ids,"usec":result.get("cut_usec",0),"mark":_mark_at(cell)})
	if result.get("installation",{}).get("deferred",false): _say("Cut through. It lets go when the site has room for another loose piece.")
	return true


func _mark_at(cell: Vector2i) -> String:
	for row: Dictionary in site.marks:
		if Vector2(cell).distance_to(Vector2(row.at[0],row.at[1])) < 40.0: return str(row.id)
	return ""


func _refuse(reason: String) -> bool:
	_say(reason)
	return wb.refuse(reason)


func _say(words: String, milliseconds: int = 3600) -> void:
	_notice = words
	_notice_until = Time.get_ticks_msec()+milliseconds
	queue_redraw()


func _note(kind: String, data: Dictionary) -> void:
	events.append(data.merged({"kind":kind,"tick":ticks()}))


# ---- readings from the shared space

func _space() -> PhysicsDirectSpaceState2D:
	return PhysicsServer2D.space_get_direct_state(_controller().material._owner._space)


func _actor_rids() -> Array[RID]:
	var result: Array[RID] = []
	for rig: Node in wb.host.physical_actor_session._rigs:
		for body: RigidBody2D in rig.bodies(): result.append(body.get_rid())
	return result


func _body_id(collider: Variant) -> int:
	if not collider is RigidBody2D: return 0
	var bodies: Dictionary = _controller().material._owner._material_bodies
	for id: Variant in bodies: if bodies[id].node == collider: return int(id)
	return 0


## The loose body right under a point, or 0 for rock, a fixed member or air.
func body_under(at: Vector2) -> int:
	var query := PhysicsRayQueryParameters2D.create(at,at+Vector2(0.0,24.0),1,_actor_rids())
	return _body_id(_space().intersect_ray(query).get("collider"))


## Walk a road the way a machine would: no step taller than ten cells, no gap
## wider than fourteen, thirty cells of headroom. Rock and rubble count alike.
func survey(row: Dictionary) -> Dictionary:
	var space := _space()
	var skip := _actor_rids()
	var level := float(row.y)
	var gap := 0.0
	var over: Dictionary = {}
	# A dip narrower than the gap a machine spans is bridged, not driven down
	# into, so the next rise counts from the brink and not from the bottom.
	var brink := level
	var brink_x := int(row.x[0])
	for x: int in range(int(row.x[0]),int(row.x[1]),2):
		var query := PhysicsRayQueryParameters2D.create(Vector2(x+0.5,level-HEADROOM),Vector2(x+0.5,level+18.0),1,skip)
		query.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			gap += 2.0
			if gap > GAP: return {"open":false,"why":"gap","at":x}
			continue
		var top := Vector2(hit.position).y
		if x-brink_x > GAP: brink = level
		if top < minf(level,brink)-STEP-0.6: return {"open":false,"why":"blocked","at":x,"body":_body_id(hit.get("collider"))}
		gap = 0.0
		level = top
		if top <= brink or x-brink_x > GAP:
			brink = top
			brink_x = x
		var id := _body_id(hit.get("collider"))
		if id > 0: over[id] = true
	return {"open":true,"over":over.keys()}


func _member_cells(box: Array) -> int:
	var material: RefCounted = _controller().material
	var loose: Array = material._poses()
	var count := 0
	for y: int in range(int(box[1]),int(box[1])+int(box[3]),4):
		for x: int in range(int(box[0]),int(box[0])+int(box[2]),4):
			if material._member_at(Vector2i(x,y),loose).y != 0: count += 1
	return count


func _finish() -> void:
	if phase != Phase.PLAYING or not _controller().active(): return
	phase = Phase.DONE
	if not wb.host.paused: wb.toggle_pause()
	var kept: Dictionary = {}
	for row: Dictionary in site.keep: kept[row.id] = float(_member_cells(row.region))/maxf(1.0,float(_baseline[row.id])) >= 0.9
	var roads: Dictionary = {}
	for row: Dictionary in site.ways: roads[row.id] = survey(row)
	var met: Dictionary = {}
	for goal: String in job.goals:
		met[goal] = core_tick >= 0 if goal == "core" else true if goal == "out" else bool(roads[goal].open) if roads.has(goal) else bool(kept.get(goal,false))
	var seconds := ticks()/60.0
	var medal := ""
	if not met.values().has(false):
		var times: Array = job.get("medals",[])
		medal = ["Gold","Silver","Bronze","Done"][times.reduce(func(sum: int, limit: float) -> int: return sum+int(seconds > limit),0)] if not times.is_empty() else {"high":"Gold","low":"Silver"}.get(lift,"Done") if "core" in job.goals else "Done"
	report = {"job":job.id,"ride":ride,"ticks":ticks(),"seconds":snappedf(seconds,0.1),"met":met,"medal":medal,"kept":kept,"roads":roads,"core":core_tick >= 0,"lift":lift,"stock":_stock,
		"cuts":cuts.duplicate(true),"ridden":ridden.duplicate(),"events":events.duplicate(true)}
	_debrief()


# ---- panel and overlay

func _build_card() -> void:
	if is_instance_valid(_card): return
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel",_box(Color("0a1620f2"),TINT))
	# Low on the screen: the first thing to cut hangs from the roof.
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM,Control.PRESET_MODE_MINSIZE,14)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",8)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size",20)
	_title.add_theme_color_override("font_color",TINT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jobs = OptionButton.new()
	for row: Dictionary in site.jobs: _jobs.add_item(str(row.name))
	_jobs.tooltip_text = "Same site, different job"
	_rides = OptionButton.new()
	for row: Dictionary in site.rides: _rides.add_item(str(Catalog.definition(str(row.model)).get("name",row.model)))
	_jobs.item_selected.connect(func(i: int) -> void: _choose(str(site.jobs[i].id),str(site.jobs[i].ride)); _brief())
	_rides.item_selected.connect(func(i: int) -> void: _choose(str(job.id),str(site.rides[i].model)); _brief())
	_go = Button.new()
	_go.pressed.connect(_pressed)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(func() -> void: if phase == Phase.OFF: leave() else: _card.hide())
	_power_box = CheckButton.new()
	_power_box.text = "Overpowered"
	_power_box.button_pressed = not _stock
	_power_box.tooltip_text = "Off: the stock machine, with its ordinary weight, grip and engine."
	_power_box.toggled.connect(func(on: bool) -> void: _stock = not on)
	for node: Control in [_title,_jobs,_rides,_power_box,_go,close]:
		if node is BaseButton: node.focus_mode = Control.FOCUS_NONE
		head.add_child(node)
	_text = Label.new()
	_text.custom_minimum_size = Vector2(620,0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(head)
	rows.add_child(_text)
	_card.add_child(rows)
	add_child(_card)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation",10)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size",15)
	_torch_box = CheckButton.new()
	_torch_box.text = "Torch"
	_torch_box.button_pressed = torch
	_torch_box.tooltip_text = "On: click a steel post, slab or loose rubble to cut it. Off: the mouse edits the map as usual."
	_torch_box.toggled.connect(func(on: bool) -> void: torch = on)
	var again := Button.new()
	again.text = "Restart"
	again.tooltip_text = "Backspace"
	again.pressed.connect(restart)
	var board := Button.new()
	board.text = "Jobs"
	board.pressed.connect(open)
	for node: Control in [_status,_torch_box,again,board]:
		if node is BaseButton: node.focus_mode = Control.FOCUS_NONE
		_bar.add_child(node)
	var plate := PanelContainer.new()
	var skin := _box(Color("0a1620d0"),TINT)
	skin.set_content_margin_all(4)
	skin.content_margin_left = 10
	plate.add_theme_stylebox_override("panel",skin)
	plate.position = Vector2(8,6)
	plate.add_child(_bar)
	add_child(plate)


static func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.border_width_left = 4
	box.set_corner_radius_all(4)
	box.set_content_margin_all(12)
	return box


func _ride_row(model: String) -> Dictionary:
	for row: Dictionary in site.get("rides",[]): if row.model == model: return row
	return {}


func _choose(job_id: String, model: String) -> void:
	for i: int in site.jobs.size():
		if site.jobs[i].id == job_id:
			job = site.jobs[i]
			if is_instance_valid(_jobs): _jobs.select(i)
	ride = model
	for i: int in site.rides.size(): if site.rides[i].model == model and is_instance_valid(_rides): _rides.select(i)


func _brief() -> void:
	_title.text = str(job.name)
	_go.text = "Start"
	_text.text = "%s\n\n%s\n%s\n\nClick steel, slabs or loose rubble to cut (Enter cuts the nearest marked post). Backspace restarts. P pauses." % [
		job.brief,_ride_row(ride).get("note",""),Catalog.Physical.controls_text(StringName(ride)) if not ride.begins_with("pixeltank") else "A/D drive · Shift brace · H brake latch"]
	_card.show()


func _pressed() -> void:
	if phase == Phase.READY and _installed == [job.id,ride,_stock]: _play()
	else: start(str(job.id),ride,phase == Phase.DONE,_stock)


func _debrief() -> void:
	_title.text = "%s · %s · %.1f s" % [job.name,report.medal if not str(report.medal).is_empty() else "Not finished",report.seconds]
	_go.text = "Again"
	var lines: Array[String] = []
	var names := {"core":"Core on the lift","out":"Clocked out"}
	for row: Dictionary in site.keep+site.ways: names[row.id] = str(row.name)+(" still standing" if site.keep.has(row) else " open")
	lines.append("Job: "+", ".join(job.goals.map(func(goal: String) -> String: return ("✓ " if report.met[goal] else "✗ ")+str(names[goal]))))
	var standing: Array = site.keep.filter(func(row: Dictionary) -> bool: return report.kept[row.id]).map(func(row: Dictionary) -> String: return str(row.name))
	lines.append("Kept standing: "+(", ".join(standing) if not standing.is_empty() else "nothing"))
	for row: Dictionary in site.ways:
		var road: Dictionary = report.roads[row.id]
		var why := "open"+(" over %d loose piece%s" % [road.over.size(),"" if road.over.size() == 1 else "s"] if not road.over.is_empty() else "") if road.open \
			else "%s at %d" % ["blocked by rubble" if road.get("body",0) > 0 else "a drop" if road.why == "gap" else "blocked",road.at]
		lines.append("%s: %s" % [row.name,why])
	var on := 0
	for turns: int in ridden.values(): on += turns
	lines.append("Core %s · %d cuts · %.1f s driven on %d loose piece%s" % ["on the %s lift" % lift if report.core else "left behind",cuts.size(),on/60.0,ridden.size(),"" if ridden.size() == 1 else "s"])
	_text.text = "\n".join(lines)
	_card.show()


func key_input(event: InputEvent) -> bool:
	if not running() or not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	match event.keycode:
		KEY_BACKSPACE:
			restart()
			return true
		KEY_ENTER,KEY_KP_ENTER:
			if phase == Phase.DONE: restart()
			else: _cut_nearest()
			return true
	if phase == Phase.READY and event.keycode in DRIVE_KEYS:
		_play()
		# This press is the player's first drive input, not a key left over from
		# another pilot or window, so it must not have to be released first.
		if phase == Phase.PLAYING: wb.host._actor_input_rearm = false
	return false


func _cut_nearest() -> void:
	var at := _position(PILOT)
	var best: Dictionary = {}
	for row: Dictionary in _open_marks():
		if best.is_empty() or at.distance_squared_to(Vector2(row.at[0],row.at[1])) < at.distance_squared_to(Vector2(best.at[0],best.at[1])): best = row
	if best.is_empty(): _say("Nothing marked is left to cut.")
	else: cut(Vector2i(int(best.at[0]),int(best.at[1])))


func _open_marks() -> Array:
	if not _controller().active() or _controller().material.pending(): return []
	var loose: Array = _controller().material._poses()
	return site.marks.filter(func(row: Dictionary) -> bool: return _controller().material._member_at(Vector2i(int(row.at[0]),int(row.at[1])),loose).y != 0)


func world_input(event: InputEvent) -> bool:
	if not torch or phase not in [Phase.READY,Phase.PLAYING] or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		var cell: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
		if cell.x >= 0: cut(cell)
	return true


func _process(_delta: float) -> void:
	if phase == Phase.OPENING: _opening()
	_bar.get_parent().visible = phase in [Phase.READY,Phase.PLAYING,Phase.DONE]
	if not running(): return
	var ctl := _controller()
	if ctl != null and not ctl.fault.is_empty(): _say("Structures held: "+ctl.fault+" · Backspace restarts.",2000)
	var goals: Array = job.goals.map(func(goal: String) -> String: return {"core":"core to the lift","plug":"keep the plug","direct":"open the direct road","out":"clock out"}[goal])
	_status.text = "%s   %.1f s   %d cuts   %s" % [job.name,ticks()/60.0,cuts.size(),"  ·  ".join(goals)]
	if phase in [Phase.READY,Phase.PLAYING] and torch and ctl != null and ctl.active() and Engine.get_process_frames() % 4 == 0:
		var cell: Vector2i = wb.host.world_cell_from_pointer_position(wb.host.world_view.get_local_mouse_position(),true)
		_hover = cell
		_plan = ctl.material.cut_plan(cell) if cell.x >= 0 and _position(PILOT).distance_to(Vector2(cell)) <= REACH else {}
	queue_redraw()


func _draw() -> void:
	if not running() or wb.applied.is_empty(): return
	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x <= 0 or cells.y <= 0: return
	var scale_px := area.size/Vector2(cells)
	var origin: Vector2 = wb.host.presentation_camera_origin()
	var place := func(p: Vector2) -> Vector2: return area.position+(p-origin)*scale_px
	var font := get_theme_default_font()
	var at := _position(PILOT)
	if phase in [Phase.READY,Phase.PLAYING]:
		for row: Dictionary in _open_marks():
			var spot := Vector2(row.at[0],row.at[1])
			var middle: Vector2 = place.call(spot)
			if not area.grow(-8).has_point(middle): continue
			var near := at.distance_to(spot) <= REACH
			var ink := Color(TINT,1.0 if near else 0.45)
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				var tip := middle+corner*13.0
				draw_line(tip,tip-Vector2(corner.x*6.0,0),ink,2)
				draw_line(tip,tip-Vector2(0,corner.y*6.0),ink,2)
			if near: _tag(font,middle+Vector2(20,-6),str(row.name),ink,area)
		_power_bar(place.call(at),scale_px)
		if "core" in job.goals: _core_mark(font,place,scale_px,area)
		if _plan.get("accepted",false):
			var cut_ink := Color("ff6a3dcc")
			if _plan.get("scrap",false): draw_arc(place.call(Vector2(_plan.from)),16.0,0.0,TAU,24,cut_ink,3.0)
			else: draw_line(place.call(Vector2(_plan.from)+Vector2(0.5,0.5)),place.call(Vector2(_plan.to)+Vector2(0.5,0.5)),cut_ink,maxf(3.0,3.0*scale_px.x))
	if Time.get_ticks_msec() < _notice_until and not _card.visible:
		var width := font.get_string_size(_notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+28
		var corner := Vector2(area.get_center().x-width/2,area.position.y+44)
		draw_rect(Rect2(corner,Vector2(width,32)),Color("0a1620ee"))
		draw_rect(Rect2(corner,Vector2(4,32)),TINT)
		draw_string(font,corner+Vector2(16,22),_notice,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("ffe7b8"))


# The bar fills through the crawl and cruise, turns red as the shove comes, and
# flashes while it is on. It reads the machine; it does not predict anything.
func _power_bar(middle: Vector2, scale_px: Vector2) -> void:
	var slot: int = wb.host.physical_actor_session.slot_for_instance(PILOT)
	if slot < 0 or not wb.host.physical_actor_session._rigs[slot].has_method("power_state"): return
	var state: Dictionary = wb.host.physical_actor_session._rigs[slot].power_state()
	if state.is_empty() or float(state.heat) <= 0.01: return
	var width := 54.0*maxf(1.0,scale_px.x*0.45)
	var corner := middle+Vector2(-width*0.5,-22.0*scale_px.y)
	var full := clampf(float(state.heat)*0.5,0.0,1.0)
	draw_rect(Rect2(corner,Vector2(width,7)),Color("0a1620d8"))
	draw_rect(Rect2(corner,Vector2(width*full,7)),Color("6de6db").lerp(Color("ff4a2e"),smoothstep(0.36,0.52,full)))
	draw_line(corner+Vector2(width*0.5,-2),corner+Vector2(width*0.5,9),Color("ffe7b8"),2.0)


# Where the core is, what holds it, and how close it is to counting. The ring
# fills only while the core sits still in a bay; it empties when it moves.
func _core_mark(font: Font, place: Callable, scale_px: Vector2, area: Rect2) -> void:
	var core := _position(CORE)
	var bay: String = "high" if _zone("high").has_point(core) else "lift" if _zone("lift").has_point(core) else ""
	var done: bool = core_tick >= 0 and not (lift == "low" and bay == "high")
	var ink := Color("6de6db") if not bay.is_empty() or done else TINT
	for key: String in ["lift","high"]:
		if core_tick >= 0 and (key == "lift" or lift == "high"): continue
		var box := _zone(key)
		var spot := Rect2(place.call(box.position),box.size*scale_px)
		if area.intersects(spot): draw_rect(spot,Color(ink if key == bay else TINT,0.9 if key == bay else 0.3),false,2.0)
	var middle: Vector2 = place.call(core)
	if not area.grow(-8).has_point(middle): return
	if _towed or not bay.is_empty() or done:
		var words := "Delivered" if done else "Hold still" if not bay.is_empty() and (_towed or aboard > 0) else "Set it on the deck or hook it" if not bay.is_empty() else "Hooked"
		_tag(font,middle+Vector2(16,26),words,ink,area)
	if _credit > 0 and not done: draw_arc(middle,15.0,-PI*0.5,-PI*0.5+TAU*float(_credit)/CREDIT_TURNS,24,ink,4.0)


func _tag(font: Font, at: Vector2, words: String, ink: Color, area: Rect2) -> void:
	var width := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12
	at.x = clampf(at.x,area.position.x+4,area.end.x-width-4)
	draw_rect(Rect2(at-Vector2(6,15),Vector2(width,21)),Color("0a1620d8"))
	draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)
