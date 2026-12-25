extends "res://scripts/workbench_collapse_theatre.gd"

## Towers to explore, wreck and build in. A tower is an ordinary editable start
## put together from themed floors; the start carries its plan, so Save, Load and
## Restore keep it together with everything painted over it.
##
## Paused or playing, it is a plain Workbench map. Go live hands the World to
## Structures, reads what every room really weighs now, and from then on the
## same load model as the Collapse Theatre decides what gives.
const Plan = preload("res://scripts/workbench_tower_plan.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const ActorCatalog = preload("res://scripts/workbench_actor_catalog.gd")
const TowerPanel = preload("res://scripts/workbench_tower_panel.gd")
const TOWER_META := &"cybersand_tower"
const BLUE := Color("58c4ff")
const REACH := 220.0       # How far somebody inside can cut. With nobody inside there is no limit.
const NEAR := 14.0         # A click this close to a leg is on it.
const RIDERS := [["","Nobody · free camera"],["acrobat","Afterimage · on foot"],["surveyor","Surveyor · hovers"],["pxf_wisp","Wisp · flies"]]
const GAPS := [0,6,12,24,48]
enum Tool {CUT,CHARGE,OFF}

var plan: Dictionary = {}
var tool := Tool.CUT
var gap := 12              # Turns between one charge and the next.
var charges: Array = []    # joint ids, in the order they go
var fired := -1            # The turn the first one went.
var cuts := 0
var result := ""           # How the goal ended, once it has.
var reached := -1
var panel: Control
var _pending := {}
var _weighed := {}         # module -> cells it has now over cells it was drawn with
var _hover := ""
var _marks: Control
var _seen_start := []


func mount(bench: Control) -> void:
	wb = bench
	name = "Towers"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = -10
	z_index = 45
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("towers.open","Towers","Skyscrapers of themed floors: build, explore, wreck. Stack your own.",open)
	if wb.get_tree().has_meta(TOWER_META):
		_pending = wb.get_tree().get_meta(TOWER_META)
		wb.get_tree().remove_meta(TOWER_META)
	elif not wb.get_tree().has_meta(&"cybersand_tower_opened"):
		for word: String in OS.get_cmdline_user_args():
			if not word.begins_with("--tower="): continue
			wb.get_tree().set_meta(&"cybersand_tower_opened",true)
			_open_named.call_deferred(word.trim_prefix("--tower="))
	set_process(true)
	hide()


func _open_named(id: String) -> void:
	while is_instance_valid(wb) and wb.is_inside_tree() and (wb.applied.is_empty() or wb.busy() or not wb.host.paused): await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return
	for row: Dictionary in Plan.presets(): if row.id == id: raise(row.plan)
	if "--tower-live" in OS.get_cmdline_user_args(): _pending = {"live":true,"play":false}


# ---- building

func open() -> bool:
	if Plan.library().is_empty(): return wb.refuse("The tower floor library is missing or damaged.")
	if panel == null:
		panel = TowerPanel.new()
		panel.towers = self
		add_child(panel)
	panel.edit(plan if standing() else {})
	show()
	return true


## This World is a tower, or was painted from one.
func standing() -> bool:
	return wb != null and wb.applied.has(Setup.TOWER)


static func document(row: Dictionary, composed: Dictionary, policy: PackedInt32Array) -> Dictionary:
	var doc: Dictionary = Setup.fresh(policy,composed.sheet.extent)
	Setup.stamp_looks(doc,true)
	doc.brush = 4
	doc[Setup.TOWER] = Plan.canonical(row)
	var rider := str(doc[Setup.TOWER].goal.rider)
	if not rider.is_empty() and ActorCatalog.supports(rider,"human"):
		var at := entry(doc[Setup.TOWER],composed)
		var actor: Dictionary = Setup.instance(rider,1,at-Vector2(0,ActorCatalog.bounds(rider).end.y+1.0))
		Maps.hand_over(actor)
		if actor.has("pixelflyers"): actor.pixelflyers.merge({"assistance":"attitude","unlimited_energy":true,"impact_damage":false,"environment_damage":false},true)
		doc.actors.append(actor)
		doc.next_id = 2
		doc.selected = 1
	return doc


## Where somebody comes in: at the foot of the shaft, or in the top room when the point is to get out.
static func entry(row: Dictionary, composed: Dictionary) -> Vector2:
	var high := 0
	for i: int in row.stacks.size(): if composed.tops[i] < composed.tops[high]: high = i
	var stack: Dictionary = row.stacks[high]
	var right: bool = stack.open == "right"
	if row.goal.kind == "escape": return Vector2(int(stack.x)+(96 if right else 24),composed.tops[high]+34)
	return Vector2(int(stack.x)+(120+Plan.SHAFT/2 if right else -Plan.SHAFT/2),composed.ground)


func raise(row: Dictionary) -> bool:
	var wrong := Plan.problem(row)
	if not wrong.is_empty(): return wb.refuse(wrong)
	var composed := Plan.compose(Plan.canonical(row))
	var doc := document(row,composed,wb._liquids.bridge.default_liquid_policy())
	var error := Setup.validate(doc)
	if not error.is_empty(): return wb.refuse(error)
	_rest()
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired():
		wb.get_tree().set_meta(TOWER_META,{"live":false})
		if wb.host.workbench_restart(doc,{},composed.sheet,false,"tower"): return true
		wb.get_tree().remove_meta(TOWER_META)
		return wb.refuse("Could not open the tower: "+str(wb.host.microscenario_error))
	if not wb.host.paused and not wb.toggle_pause(): return false
	return wb.apply(doc,false,0,false,false,{},composed.sheet,false)


## Stop running the building. The World stays as it is.
func _rest() -> void:
	phase = Phase.OFF
	_restore_speed()
	charges.clear()
	if ctl() != null and ctl().turn_finished.is_connected(_turn_finished): ctl().turn_finished.disconnect(_turn_finished)


# ---- going live

func go_live(play: bool = false) -> bool:
	if running(): return true
	if not standing(): return wb.refuse("Open or build a tower first.")
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired(): return again(true,play)
	if not wb.host.paused and not wb.toggle_pause(): return false
	plan = wb.applied[Setup.TOWER]
	data = Plan.compose(plan)
	data["shows"] = []
	data["tiers"] = []
	_adopt({"show":"tower","tier":"tower","play":play,"bodies":0,"speed":"Full speed"})
	directing = false
	fired = -1
	cuts = 0
	result = ""
	reached = -1
	return true


## The same tower again, with everything that was painted on it before it went live.
func again(live: bool = true, play: bool = false) -> bool:
	if not running() and not wb.host.workbench_mechanical_active() and not wb._mechanical_owner_retired():
		return go_live(play) if live else wb.restore_start()
	var kept := {"live":live,"play":play,"charges":charges.duplicate() if fired < 0 else [],"gap":gap,"tool":tool}
	_rest()
	wb.get_tree().set_meta(TOWER_META,kept)
	if wb.restore_structures_start(): return true
	wb.get_tree().remove_meta(TOWER_META)
	return wb.refuse("Could not restart: "+str(wb.host.microscenario_error))


func restart(play: bool = true) -> bool:
	return again(true,play)


func staffed() -> bool:
	return not wb.applied.get("actors",[]).is_empty()


func piloted() -> bool:
	return staffed() and wb.pilot_id() > 0


func _present() -> void:
	_weigh()
	if staffed(): _follow()
	else: _whole()
	if _autoplay: play()
	else: _say({"fell":"Click legs to set charges, Enter fires them. %d%% has to come down." % int(plan.goal.share),"escape":"Cut your way out. The legs go %d seconds after you start." % int(plan.goal.fuse),
		"climb":"Live. Get to the top room."}.get(plan.goal.kind,"Live. Click cuts. Everything you painted has its weight."),6000)


# What a room weighs is what is drawn in it now: heavy things painted in load the
# legs, and what was cut out does not. A leg is as good as the cells left in it.
func _weigh() -> void:
	var wide := int(data.extent[0])
	var drawn: PackedByteArray = data.sheet.cells
	var now: PackedByteArray = _stood
	var was: Dictionary = Plan.masses(data.modules,func(x: int, y: int) -> int: return drawn[(y*wide+x)*2])
	var has: Dictionary = Plan.masses(data.modules,func(x: int, y: int) -> int: return now[y*wide+x])
	for id: String in was:
		_weighed[id] = int(has[id])-int(was[id])
		model.modules[id].mass = maxf(1.0,model.modules[id].mass+_weighed[id])
	for i: int in 16: _read_joints(i)


func _follow() -> void:
	wb.pilot_instance(1)
	var pane: Vector2 = wb.host.world_view.size
	var window := Vector2i(clampi(int(270.0*pane.x/maxf(pane.y,1.0)),420,Setup.extent_of(wb.applied).x),270)
	wb._set_view(_at()-Vector2(window)*0.5,window)
	wb.set_camera(1)


func _whole() -> void:
	wb.set_camera(0)
	var size_ := Setup.extent_of(wb.applied)
	wb._set_view(Vector2.ZERO,size_)


func _at() -> Vector2:
	if not is_instance_valid(wb.host.physical_actor_session): return Vector2.ZERO
	var state: Dictionary = wb.host.physical_actor_session.workbench_actor_state(1)
	return state.get("position",Vector2.ZERO)


func play() -> void:
	if phase == Phase.READY and wb.toggle_pause():
		phase = Phase.RUNNING
		_note("start",{"plan":plan.name})


# ---- cutting and charges

func cut(cell: Vector2i) -> bool:
	if phase not in [Phase.READY,Phase.RUNNING]: return false
	if piloted() and _at().distance_to(Vector2(cell)) > REACH: return _no("Out of reach. Get closer.")
	var done: Dictionary = ctl().cut(cell)
	if not done.get("accepted",false): return _no({"nothing_to_cut":"Nothing here can be cut. Aim at a wall, a slab or a leg.","too_thick":"Too thick to cut here."}.get(done.get("reason",""),str(done.get("message","Not ready to cut yet. Try again."))))
	cuts += 1
	_note("hand cut",{"at":[cell.x,cell.y],"cells":done.get("removed_cells",0)})
	return true


func _no(words: String) -> bool:
	_say(words)
	return false


## The leg or bridge end under a point, or "".
func joint_at(at: Vector2) -> String:
	var best := ""
	var near := NEAR
	for row: Dictionary in data.get("joints",[]):
		if not model.joints[row.id].intact: continue
		for r: Array in row.cells:
			var box := Rect2(r[0],r[1],r[2],r[3])
			var away: float = at.distance_to(at.clamp(box.position,box.end))
			if away < near:
				near = away
				best = row.id
	return best


func allowed() -> int:
	return int(plan.goal.charges) if plan.goal.kind == "fell" else 99


func charge(id: String) -> bool:
	if id.is_empty() or fired >= 0: return false
	if id in charges: charges.erase(id)
	elif charges.size() >= allowed(): return _no("All %d charges are set. Click one to take it back." % allowed())
	else: charges.append(id)
	queue_redraw()
	return true


func fire() -> bool:
	if charges.is_empty(): return _no("Set a charge first: click a leg.")
	if fired >= 0 or phase not in [Phase.READY,Phase.RUNNING]: return false
	fired = ticks()+1
	if phase == Phase.READY: play()
	elif wb.host.paused: wb.toggle_pause()
	return true


func _before_edits(tick: int) -> void:
	if plan.goal.kind == "escape" and fired < 0 and tick >= int(plan.goal.fuse)*60:
		charges = data.joints.filter(func(j: Dictionary) -> bool: return j.b == "ground").map(func(j: Dictionary) -> String: return j.id)
		fired = tick
	if fired >= 0:
		var gone: Array = []
		for i: int in charges.size():
			var joint: Dictionary = model.joints[charges[i]]
			if tick >= fired+i*gap and joint.intact: gone.append({"joint":charges[i],"turn":tick,"why":"eaten through","stress":0.0})
		if not gone.is_empty(): _let_go(gone)
	_judge(tick)


# ---- goals

func share_down() -> float:
	return 1.0-float(model.held())/maxi(1,model.modules.size())


func _judge(_tick: int) -> void:
	if not result.is_empty(): return
	match str(plan.goal.kind):
		"fell":
			if fired < 0 or ticks() < fired+charges.size()*gap+90 or _quiet < 60 or not waiting.is_empty(): return
			var down := roundi(share_down()*100.0)
			result = "%d%% down with %d charges%s." % [down,charges.size()," and %d cuts" % cuts if cuts > 0 else ""]
			result = ("Done. " if down >= int(plan.goal.share) else "Not enough. ")+result
		"escape":
			var low := INF
			var high := -INF
			for stack: Dictionary in plan.stacks:
				low = minf(low,float(stack.x))
				high = maxf(high,float(stack.x)+120.0)
			if _at().x < low-24.0 or _at().x > high+24.0: result = "Out in %.1f s, %d cuts." % [ticks()/60.0,cuts]
		"climb": _top()
	if not result.is_empty():
		_note("goal",{"words":result})
		_say(result+" Backspace goes again.",12000)


func _top() -> void:
	var high := 0
	for i: int in plan.stacks.size(): if _tops()[i] < _tops()[high]: high = i
	var x := float(plan.stacks[high].x)
	var at := _at()
	if at.x > x and at.x < x+120.0 and at.y < _tops()[high]+36.0:
		reached = wb.host.latest_snapshot.tick_index if wb.host.latest_snapshot != null else 0
		result = "Top room in %.1f s." % (reached/60.0)


func _tops() -> Array:
	var ground: int = Plan.height(plan)-Plan.DEPTH
	return plan.stacks.map(func(s: Dictionary) -> int: return Plan.slab(ground,s,s.floors.size()-1))


# ---- every frame

func _process(_delta: float) -> void:
	if wb == null or wb.applied.is_empty(): return
	if not _pending.is_empty() and not wb.busy() and wb.host.paused and standing():
		var asked := _pending
		_pending = {}
		if asked.get("live",false) and go_live(bool(asked.get("play",false))):
			gap = int(asked.get("gap",gap))
			tool = int(asked.get("tool",tool)) as Tool
			charges = asked.get("charges",[])
	var start := [wb.applied.get(Setup.TOWER,{}).hash(),wb.applied.get("actors",[]).size()]
	if start != _seen_start and not wb.busy():
		_seen_start = start
		if standing() and not running():
			plan = wb.applied[Setup.TOWER]
			result = ""
			tool = Tool.CHARGE if plan.goal.kind == "fell" else Tool.CUT
			if _pending.is_empty(): _arrive()
	visible = standing() or (panel != null and panel.visible)
	if not visible: return
	if phase == Phase.OPENING: _opening()
	if running() and ctl() != null and not ctl().fault.is_empty(): _say("Structures held: "+ctl().fault+" · Backspace starts again.",2000)
	if standing() and not running() and plan.goal.kind == "climb" and result.is_empty() and not wb.host.paused and staffed():
		_top()
		if not result.is_empty(): _say(result+" Go live to take it down.",12000)
	if running() and tool != Tool.OFF: _hover = joint_at(Vector2(wb.host.world_cell_from_pointer_position(wb.host.world_view.get_local_mouse_position(),true)))
	else: _hover = ""
	if standing(): _build_bar()
	_refresh_bar()
	queue_redraw()


# A tower has just been opened as an ordinary map.
func _arrive() -> void:
	if staffed(): _follow()
	else: _whole()
	_say(str(plan.name)+(" · P to explore. " if staffed() else " · ")+"Paint anything. Go live when you want it to fall.",7000)


func key_input(event: InputEvent) -> bool:
	if panel != null and panel.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		panel.hide()
		return true
	if not running() or not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	match event.keycode:
		KEY_BACKSPACE:
			restart(false)
			return true
		KEY_ENTER,KEY_KP_ENTER:
			fire()
			return true
	if phase == Phase.READY and piloted() and event.keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		play()
		if phase == Phase.RUNNING: wb.host._actor_input_rearm = false
	return false


func world_input(event: InputEvent) -> bool:
	if phase not in [Phase.READY,Phase.RUNNING] or tool == Tool.OFF or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		var cell: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
		if cell.x >= 0:
			if tool == Tool.CHARGE: charge(joint_at(Vector2(cell)))
			else: cut(cell)
	return true


# ---- the bar

func _build_bar() -> void:
	if _bar != null: return
	var plate := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1620e6")
	style.border_color = BLUE
	style.border_width_left = 4
	style.set_content_margin_all(6)
	plate.add_theme_stylebox_override("panel",style)
	plate.position = Vector2(8,6)
	add_child(plate)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation",8)
	plate.add_child(_bar)
	for item: Array in [["Tower","Tower…","Change floors, stacks, bridges and the goal.",func() -> void: open()],["Play","Play","Explore it as an ordinary map, or run the live one.",func() -> void: play() if phase == Phase.READY and wb.host.paused else wb.toggle_pause()],
			["Live","Go live","Hand it to Structures: from now on it can fall. Your painting stays.",func() -> void: go_live()],["Fire","Fire","Set off the charges in the order they were set. Enter.",func() -> void: fire()],
			["Again","Again","The same tower with everything you painted, live and paused. Backspace.",func() -> void: restart(false)],["Edit","Back to editing","Restore the tower as a plain map.",func() -> void: again(false)]]:
		var button := Button.new()
		button.name = item[0]
		button.text = item[1]
		button.tooltip_text = item[2]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(item[3])
		_bar.add_child(button)
	var use := OptionButton.new()
	use.name = "Use"
	use.focus_mode = Control.FOCUS_NONE
	use.tooltip_text = "What a click does while the tower is live."
	for words: String in ["Click cuts","Click sets charges","Click paints"]: use.add_item(words)
	use.item_selected.connect(func(index: int) -> void: tool = index as Tool)
	_bar.add_child(use)
	var delay := OptionButton.new()
	delay.name = "Gap"
	delay.focus_mode = Control.FOCUS_NONE
	delay.tooltip_text = "Time between one charge and the next."
	for turns_: int in GAPS: delay.add_item("%.1f s apart" % (turns_/60.0) if turns_ > 0 else "All at once",turns_)
	delay.item_selected.connect(func(index: int) -> void: gap = GAPS[index])
	_bar.add_child(delay)
	_status = Label.new()
	_bar.add_child(_status)


func _refresh_bar() -> void:
	if _bar == null: return
	_bar.get_parent().visible = standing()
	if not standing(): return
	var now := [phase,wb.host.paused,charges.size(),cuts,tool,gap,result,fired,ticks()/6,plan.hash()]
	if now == _bar_shows: return
	_bar_shows = now
	var live := phase in [Phase.READY,Phase.RUNNING]
	_bar.get_node("Play").text = "Play" if wb.host.paused else "Pause"
	for id: String in ["Again","Edit","Use"]: _bar.get_node(id).visible = live
	_bar.get_node("Live").visible = not live
	for id: String in ["Fire","Gap"]: _bar.get_node(id).visible = live and tool == Tool.CHARGE and fired < 0
	(_bar.get_node("Use") as OptionButton).selected = tool
	(_bar.get_node("Gap") as OptionButton).selected = GAPS.find(gap)
	var words := str(plan.name)
	if live: words += "   %.1f s   %d of %d standing" % [ticks()/60.0,model.held(),model.modules.size()]
	if live and tool == Tool.CHARGE: words += "   %d%s charges" % [charges.size()," of %d" % allowed() if allowed() < 99 else ""]
	_status.text = words+("   "+result if not result.is_empty() else "")


func _draw() -> void:
	super._draw()
	if not running() or wb.applied.is_empty() or phase == Phase.OPENING: return
	var area: Rect2 = wb.host.view_content_rect()
	var cells_: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells_.x <= 0 or cells_.y <= 0: return
	var scale_px := area.size/Vector2(cells_)
	var origin: Vector2 = wb.host.presentation_camera_origin()
	var font := get_theme_default_font()
	for row: Dictionary in data.joints:
		var joint: Dictionary = model.joints[row.id]
		if not joint.intact: continue
		var set_: int = charges.find(row.id)
		if set_ < 0 and row.id != _hover and joint.stress < 0.9: continue
		var r: Array = row.cells[0]
		var box := Rect2(area.position+(Vector2(r[0],r[1])-origin)*scale_px,Vector2(r[2],r[3])*scale_px)
		if not area.intersects(box): continue
		var ink := Color("ff5a3c") if set_ >= 0 else Color("ffd34d") if joint.stress >= 0.9 else Color.WHITE
		draw_rect(box.grow(2),ink,false,2)
		if set_ >= 0: draw_string(font,box.position+Vector2(box.size.x+5,box.size.y*0.5+5),str(set_+1),HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
		elif row.id == _hover: draw_string(font,box.position+Vector2(box.size.x+5,box.size.y*0.5+5),"%d%% loaded" % roundi(joint.stress*100.0),HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)


func report() -> Dictionary:
	return {"plan":plan,"ticks":ticks(),"standing":model.held() if model != null else 0,"modules":model.modules.size() if model != null else 0,"charges":charges.duplicate(),"cuts":cuts,"result":result,
		"weighed":_weighed.duplicate(),"laid":laid,"crumbled":crumbled,"peak":peak.duplicate(),"events":events.duplicate(true)}
