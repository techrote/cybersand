extends HBoxContainer

# Mission state is scoped to the installed Deckwalker session. Only accepted
# owner turns enter step. Save the start, never these latches or the fleet.
const Rules = preload("res://scripts/pressure_campaign.gd")
const Orders = preload("res://scripts/workbench_work_orders.gd")
const NAMES := ["Cold Berths","Cinder Mill","Ballast"]
var wb: Control
var strip: Control
var panel: Window
var fleet := Rules.Fleet.new()
var threats := Rules.Threats.new()
var config := {}
var jobs := ["","",""]
var relays := [false,false]
var restored := false
var won := false
var outcome := ""
var cause := ""
var wet := -1
var high := 0
var _wettest := PackedInt32Array()
var _exit_tick := -1
var _production := Orders.new()
var _supply := Orders.new()
var _seen := ""
var _read := -1
var _orders := {}
var trigger := false
var alternate := false
var _rack := MenuButton.new()
var _track := OptionButton.new()
var _view := MenuButton.new()
var _watch := 0
var _prior_size := Vector2i.ZERO
var _camera_choices := []
var order_notice := {}
const PILOT := -1
const FREE := -2
const FIT := -3
const OVERVIEW := -4
var _status := Label.new()
var _select := -1
var _expiry := -1
var _choice := -1
var _last_refresh := -1
var _cue := AudioStreamPlayer.new()
var _button: Button
var chart: Control


func mount(owner_strip: Control) -> void:
	strip = owner_strip
	wb = strip.wb
	name = "Pressure"
	hide()
	wb.add_child(self)
	wb.actions.register_action("drive.pressure","Pressure · Mission and flight",
		"Author goals, flight pads, encounters and free roam. Ctrl+Shift+Q",open)
	_button = wb._button(self,"Log",toggle)
	_button.focus_mode = Control.FOCUS_NONE
	_button.tooltip_text = "Show the mission log, controls and relay map"
	wb._button(self,"Rules",open).tooltip_text = "Edit this mission and roster · Ctrl+Shift+Q"
	_rack.text = CyberWebCapabilities.menu_label("Rack")
	_rack.focus_mode = Control.FOCUS_NONE
	_rack.tooltip_text = "Choose a held head during play. Pause and use Equipment to edit the loadout."
	_rack.get_popup().about_to_popup.connect(_heads)
	_rack.get_popup().id_pressed.connect(choose)
	add_child(_rack)
	fleet.mount(wb,self)
	fleet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fleet.order_feedback.connect(_order_feedback)
	_view.focus_mode = Control.FOCUS_NONE
	_view.text = CyberWebCapabilities.menu_label("View")
	_view.tooltip_text = "Follow a pilot, runner or flyer without transferring control. Fit shows the whole district."
	_view.get_popup().about_to_popup.connect(_views)
	_view.get_popup().index_pressed.connect(_view_pressed)
	add_child(_view)
	_track.focus_mode = Control.FOCUS_NONE
	_track.tooltip_text = "Focus a bearing without changing the route or ordering a flyer."
	for label: String in ["Nearest"]+NAMES+["Transit","West relay","East relay"]: _track.add_item(label)
	_track.get_popup().about_to_popup.connect(wb._cancel)
	add_child(_track)
	_status.clip_text = true
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.modulate = Color("f7c477")
	add_child(_status)
	threats.mount(wb)
	threats.craft_hit.connect(fleet.hit)
	chart = preload("res://scripts/pressure_chart.gd").new()
	chart.mount(self)
	add_child(_cue)
	_cue.stream = preload("res://scripts/industry_overlay.gd")._click()


func picking() -> bool:
	return _rack.get_popup().visible or _view.get_popup().visible or _track.get_popup().visible or fleet.picking()


# Follow is presentation state only. Never change the inspector, authored
# start, flight order or the actor receiving the human lease.
func watch_id() -> int:
	if _watch==0 or config.is_empty() or wb._applied_camera_mode!=1: return 0
	if _watch==PILOT: return wb.pilot_id()
	if fleet.enlisted(_watch) and fleet._units[_watch].mode=="lost":
		unwatch()
	return _watch


func unwatch() -> void:
	_watch = 0


func watch(id: int) -> bool:
	if config.is_empty() or not strip._current() or wb.busy(): return false
	var why: String = wb.camera_navigation.unavailable()
	if not why.is_empty(): return wb.refuse(why)
	if id==OVERVIEW:
		chart._arrival = false
		chart.expanded = true
		chart.overview_only = true
	elif id==FIT or id==FREE:
		if id==FIT and wb._applied_camera_mode!=2: _prior_size = wb.host.current_view_size
		wb.set_camera(2 if id==FIT else 0)
	else:
		if id==PILOT:
			if wb.pilot_id()<=0: return wb.refuse("Choose a pilot to follow first.")
		elif id!=strip._config.actor and not fleet.enlisted(id):
			return wb.refuse("Choose a runner or an enrolled flyer to watch.")
		elif fleet.enlisted(id) and fleet._units[id].mode=="lost":
			return wb.refuse("Lost hull. Again restores the pad.")
		var from_fit: bool = wb._applied_camera_mode==2
		_watch = id
		wb.set_camera(1,true)
		if from_fit:
			var next := _prior_size if _prior_size!=Vector2i.ZERO else Vector2i(480,270)
			wb._set_view(wb.host.camera_origin,next)
			wb.focus_selected()
	if id!=OVERVIEW: clear_chart()
	_last_refresh = -1
	chart.queue_redraw()
	return true


func clear_chart() -> void:
	if config.is_empty() or not chart.expanded: return
	chart.expanded = false
	chart.overview_only = false
	chart.queue_redraw()


func _view_choice(text: String, value: int, active: bool) -> void:
	var menu := _view.get_popup()
	menu.add_radio_check_item(text)
	menu.set_item_checked(menu.item_count-1,active)
	_camera_choices.append(value)


func _views() -> void:
	wb._cancel()
	var menu := _view.get_popup()
	menu.clear()
	_camera_choices.clear()
	var pilot: int = wb.pilot_id()
	_view_choice("Follow pilot"+("  #%d" % pilot if pilot>0 else ""),PILOT,_watch==PILOT)
	menu.set_item_disabled(0,pilot<=0)
	var runner: int = strip._config.actor
	_view_choice("Watch runner  #%d" % runner,runner,_watch==runner)
	for unit: Dictionary in fleet._units.values():
		var craft := str(unit.model).trim_prefix("pxf_").capitalize()
		_view_choice("Watch #%d  %s  ·  %s" % [unit.id,craft,unit.mode],unit.id,_watch==unit.id)
		menu.set_item_disabled(menu.item_count-1,unit.mode=="lost")
	_view_choice("Free camera",FREE,wb._applied_camera_mode==0)
	_view_choice("Fit district",FIT,wb._applied_camera_mode==2)
	menu.add_item("Flight overview")
	_camera_choices.append(OVERVIEW)


func _view_pressed(index: int) -> void:
	if index>=0 and index<_camera_choices.size(): watch(_camera_choices[index])


func _order_feedback(id: int, text: String, refused: bool) -> void:
	if config.is_empty(): return
	if fleet._point_id>0: clear_chart()
	order_notice = {"id":id,"text":text,"refused":refused,"until":Time.get_ticks_msec()+3000}
	_last_refresh = -1
	chart.queue_redraw()


func _heads() -> void:
	wb._cancel()
	var popup := _rack.get_popup()
	popup.clear()
	var item: Dictionary = wb.actor_observation(strip._config.actor).equipment
	for index: int in item.get("rack",[]):
		var head: Dictionary = strip.Start.Industry.Heads.entry(strip._config.industry.tools,index)
		var line := popup.item_count
		popup.add_radio_check_item(head.name,index)
		popup.set_item_checked(line,item.usable_index==index)
		popup.set_item_tooltip(line,strip.Kit.hint(index,head,item.stock))


func choose(index: int) -> void:
	if config.is_empty() or not strip._current() or wb.pilot_id()!=strip._config.actor or wb.host.paused or wb.busy(): return
	var session: Node = wb.host.physical_actor_session
	var gear = session._equipment[session.industry_actor]
	if not gear.can_select(index):
		strip._tell("Pick up the rack or wait for pending work.")
		return
	_select = index
	_choice = gear.equipment_epoch
	_expiry = session.tick+8


# Same input envelope as keyboard cycling. No direct writes to the mount.
func selected(index: int) -> int:
	if _select<0: return index
	var session: Node = wb.host.physical_actor_session
	var gear = session._equipment[session.industry_actor]
	if _choice!=gear.equipment_epoch or session.tick>_expiry or not gear.can_select(_select):
		_select = -1
		return index
	return _select


func install(deck: Dictionary) -> void:
	if is_instance_valid(panel): panel.hide()
	config = deck.get("pressure",{})
	unwatch()
	_prior_size = Vector2i.ZERO
	_camera_choices.clear()
	_view.get_popup().hide()
	order_notice.clear()
	visible = not config.is_empty()
	jobs = ["","",""]
	relays = [false,false]
	restored = false
	won = false
	outcome = ""
	cause = ""
	wet = -1
	high = 0
	_wettest.clear()
	_exit_tick = -1
	_seen = ""
	_read = -1
	cancel()
	_orders.clear()
	_track.select(0)
	_last_refresh = -1
	_production.reset()
	_supply.reset()
	fleet.install(config.get("fleet",{}),deck.get("actor",0))
	threats.reset(config.get("threats",{}),deck.get("actor",0))
	chart.reset()
	var session: Node = wb.host.physical_actor_session
	if session==null: return
	session.pressure_active = not config.is_empty()
	session.pressure_probes = Rules.probes(config) if session.pressure_active and config.mission else []
	session.pressure_sample = {}


func open() -> bool:
	if not wb.applied.has("deckwalker"): return strip.open()
	if not wb.applied.deckwalker.has("industry"): return strip.open_lab()
	if wb.busy(): return wb.refuse("Wait for the installed start.")
	if not wb.host.paused and not wb.toggle_pause(): return false
	if not is_instance_valid(panel):
		panel = preload("res://scripts/pressure_panel.gd").new()
		panel.mount(self)
	return panel.present()


func cancel() -> void:
	_select = -1
	trigger = false
	alternate = false
	fleet.cancel()


func release(button: int) -> void:
	if button==MOUSE_BUTTON_LEFT: trigger = false
	elif button==MOUSE_BUTTON_RIGHT: alternate = false


func world_input(event: InputEvent) -> bool:
	if not config.get("mission",false) or wb.host.paused: return false
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT))!=0
	if event.pressed and wb.pilot_id()==strip._config.actor and not wb.host._actor_input_rearm \
			and wb.host._actor_window_has_focus() and not wb.busy() and not wb.actor_interaction.blocks_human_input() \
			and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed) \
			and wb.host.world_cell_from_pointer_position(event.position,true).x>=0:
		if event.button_index==MOUSE_BUTTON_LEFT: trigger = true
		else: alternate = true
		wb.host._publish_workbench_keyboard()
	return true


func toggle() -> void:
	chart.expanded = not chart.expanded
	chart.overview_only = false
	chart.queue_redraw()


func refresh() -> void:
	visible = not config.is_empty() and not wb.workspace_layout.canvas_only
	if not visible: return
	_rack.visible = strip.visible and wb.pilot_id()==strip._config.actor
	_rack.disabled = wb.host.paused or strip._config.kit.items.is_empty()
	_track.visible = config.mission
	var now := Time.get_ticks_msec()
	if _last_refresh>now: return
	_last_refresh = now+105
	var id := watch_id()
	_view.text = "View #%d" % id if id>0 else CyberWebCapabilities.menu_label("View")
	var pilot: int = wb.pilot_id()
	var who := "Pilot #%d" % pilot if pilot>0 else "Observer"
	var alert := threats.summary()
	_status.text = who+"  ·  "+alert if not alert.is_empty() else who
	_status.tooltip_text = _status.text
	_button.text = "Transit ✓" if won else ("Log  %d/%d" % [count(),config.required] if config.mission else "Log")
	_button.tooltip_text = ("Close" if chart.expanded else "Open")+" briefing and district chart  ·  "+threats.summary()


func count() -> int:
	return 3-jobs.count("")


func snapshot() -> Dictionary:
	return {"jobs":jobs.duplicate(),"relays":relays.duplicate(),"wet":wet,"high":high,"restored":restored,
		"complete":won,"result":outcome,"fleet":fleet.snapshot(),"threats":threats.snapshot()}


func _signal(text: String, pitch := 1.0) -> void:
	strip._tell(text)
	_cue.pitch_scale = pitch
	_cue.play()


func _award(index: int, reason: String) -> void:
	if jobs[index]!="": return
	jobs[index] = reason
	if config.heal: strip.recover(NAMES[index])
	_signal(NAMES[index]+"  ·  "+reason,0.7+count()*0.32)


func _sample(session: Node) -> int:
	if session.industry_tick<=_read: return 0
	_read = session.industry_tick
	var sample: Dictionary = session.pressure_sample
	var cells: PackedInt32Array = sample.get("cells",PackedInt32Array())
	if config.mission and not won and cells.size()==16:
		wet = cells.count(3)
		if wet>high:
			high = wet
			_wettest = cells.duplicate()
		# Demand actual Water -> Air transitions at the same probe sites.
		if high-wet>=config.dry and jobs[2]=="":
			var drained := 0
			for i: int in cells.size():
				if _wettest[i]==3 and cells[i]==0: drained += 1
			if drained>=config.dry: _award(2,"water receded")
	if not config.hazards: return 0
	var contacts: PackedInt32Array = sample.get("around",PackedInt32Array())
	for mat: int in [8,36,12,32]:
		if contacts.has(mat):
			cause = Rules.Stock.MATERIALS[mat]
			return 1
	if contacts.count(3)>=5:
		cause = "Submerged"
		return 1
	return 0


func _work(session: Node) -> void:
	var mount_owner = session._equipment[session.industry_actor]
	var receipt: Dictionary = mount_owner.last_receipt
	var item := {"instance_id":mount_owner.instance_id,"equipment_epoch":mount_owner.equipment_epoch,
		"body_id":mount_owner.body_id,"machines":mount_owner._machines,"last_receipt":receipt}
	var token: String = receipt.get("request_id","")
	if token!="" and token!=_seen and receipt.get("accepted",false) and receipt.get("consumed",false) \
			and receipt.get("body_id")==item.body_id and receipt.get("equipment_epoch")==item.equipment_epoch:
		var target: Dictionary = receipt.get("target",{})
		if receipt.operation=="machine_unload" and target.get("reason")=="unloaded" and config.hopper>0 \
				and target.get("id")==config.hopper and Rules.area(config.cache).has_point(Vector2(target.cell)):
			_award(0,"component recovered")
		elif config.collect and receipt.get("collected",{}).get(config.material,0)>0:
			_award(0,"component salvaged")
	_seen = token
	if jobs[1]!="": return
	var result := _production.device("produce",item,session.tick,Rules.area(config.mill))
	if result.accepted: _award(1,"line running")
	if config.supply and config.store>0:
		var zone := Rect2(Vector2.ZERO,Vector2(wb.applied.extent[0],wb.applied.extent[1]))
		result = _supply.device("supply",item,session.tick,zone)
		if result.accepted and result.target.id==config.store: _award(1,"reserve supplied")


func _valve(key: String, session: Node, receipt: Dictionary) -> bool:
	var index: int = config[key]
	if index<0: return true
	if not receipt.get("configured",false) or receipt.get("serial",-1)!=wb.equipment.serial or receipt.get("valves",[]).size()<=index: return false
	var valve: Dictionary = receipt.valves[index]
	if valve.state=="open" and valve.waiting==0: return true
	if not valve.open and not wb.busy() and session.tick>=_orders.get(key,0):
		if wb.equipment._send({"command":"valve","index":index,"open":true}):
			_orders[key] = session.tick+18
	return false


func _relays(session: Node, runner: Vector2, liquid: Dictionary) -> void:
	for i: int in 2:
		var zone := Rules.area(config.west if i==0 else config.east)
		if not relays[i]:
			var touched := zone.has_point(runner)
			for id: int in fleet._units:
				var unit: Dictionary = fleet._units[id]
				if touched or unit.mode not in Rules.Fleet.AUTO+["direct"]: continue
				var pos: Variant = wb.goal.accepted_root(id)
				touched = pos is Vector2 and zone.has_point(pos)
			if not touched: continue
			relays[i] = true
			_signal("West relay" if i==0 else "East relay",1.24)
		_valve("left" if i==0 else "right",session,liquid)
	if relays[0] and relays[1] and config.bypass>0: _award(config.bypass-1,"relay bypass")


func step(session: Node, pilot: int, runner: Vector2, liquid: Dictionary) -> int:
	cause = "Payload hit"
	var damage := threats.step(session,pilot,count())
	if session.industry_actor<0: return damage
	var hazard := _sample(session)
	if config.mission and not won:
		_work(session)
		_relays(session,runner,liquid)
		if count()>=config.required:
			var unlocked := _valve("gate",session,liquid)
			var vented := _valve("spill",session,liquid)
			if unlocked and vented and not restored:
				restored = true
				_signal("Transit open  ·  reach the east hub",1.7)
			if unlocked and vented and Rules.area(config.exit).has_point(runner):
				_exit_tick = session.tick
	return maxi(damage,hazard)


# Resolve after Deckwalker has applied impact, contact damage and the clock.
func resolve(tick: int) -> void:
	if won or tick!=_exit_tick: return
	won = true
	outcome = "%d jobs   ·   %d relays   ·   %s" % [count(),relays.count(true),threats.summary()]
	chart.overview_only = false
	chart.expanded = true
	_signal("Transit secured",1.9)
