extends HBoxContainer

signal order_feedback(id: int, text: String, refused: bool)

# A Pressure roster enrols actual Workbench instances. A sortie never creates,
# hides, freezes or positions a body. The only actuator is an accepted lease.
const Guidance = preload("res://scripts/pressure_fleet_guidance.gd")
const MAX_UNITS := 8
const SETTLE := 9
const REPAIR := 60
const AUTO := ["hold","move","follow","home","park"]
const POINTER_RANGE := 192.0
const BUTTONS := {
	"pilot":["Pilot","Take direct control. W lifts, A/D steer, C levels, Ctrl brakes. Q/E depend on the craft."],
	"hold":["Lift","Lift clear or brake into a hover here. Uses one autopilot."],
	"move":["Move","Choose a point up to 192 cells from this flyer. Right click or Escape cancels."],
	"follow":["Follow","Follow the runner locally. A closed wall can stop the approach."],
	"home":["Home","Return toward the authored pad and attempt to land. Check for obstacles."],
	"park":["Land","Set down here. With no free autopilot, cut thrust and descend under gravity."],
	"runner":["Runner","Return control to the runner. When airborne, hold if an autopilot is free or coast under gravity."]
}


static func fresh() -> Dictionary:
	return {"airborne":3,"auto":2,"human":1,"units":[]}


static func _integer(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v>=low and v<=high and v==floorf(v)


static func problem(value: Variant, setup: Dictionary = {}) -> String:
	if not value is Dictionary or value.size()!=4 or not value.has_all(["airborne","auto","human","units"]) \
			or not _integer(value.airborne,1,MAX_UNITS) or not _integer(value.auto,0,MAX_UNITS) \
			or value.auto>value.airborne or not _integer(value.human,1,1):
		return "Choose 1–8 flight slots and no more autopilots than slots. One human pilot."
	if not value.units is Array or value.units.size()>MAX_UNITS: return "Enrol up to eight flyers."
	if not setup.is_empty() and not setup.get("actors") is Array: return "Missing actor roster."
	var seen := {}
	for row: Variant in value.units:
		if not row is Dictionary or row.size()!=3 or not row.has_all(["id","model","stock"]) \
				or not _integer(row.id,1,2147483646) or seen.has(int(row.id)) or not row.model is String \
				or not Guidance.supports(row.model) or not _integer(row.stock,0 if row.model=="midge" else 1,99):
			return "Each flyer needs a unique instance and 1–99 hulls. Zero enables replenishable Midge."
		seen[int(row.id)] = true
		if setup.is_empty(): continue
		if setup.get("start_pilot",0)==row.id:
			return "Flight pads start parked. Choose another starting pilot and deploy after loading."
		var found := false
		for actor: Dictionary in setup.actors:
			if actor.id!=row.id: continue
			found = actor.model==row.model
			var controls: Dictionary = actor.get("control",{})
			if controls.get("source","human") not in ["human","passive"] or not controls.get("enabled",true):
				return "Flyer #%d needs Human or Passive control enabled for deployment." % row.id
			break
		if not found: return "Missing fleet instance #%d. Reassign the pad before replacing its craft." % row.id
	return ""


static func canonical(value: Dictionary) -> Dictionary:
	var result := fresh()
	result.airborne = int(value.airborne)
	result.auto = int(value.auto)
	for row: Dictionary in value.units:
		result.units.append({"id":int(row.id),"model":str(row.model),"stock":int(row.stock)})
	return result


static func enlist(setup: Dictionary, value: Dictionary, model: String, at: Vector2, stock: int = 1) -> String:
	if not Guidance.supports(model) or not at.is_finite(): return "Choose a supported flight pad."
	var row := {"id":int(setup.next_id),"model":model,"stock":stock}
	var candidate := value.duplicate(true)
	candidate.units.append(row)
	var issue := problem(candidate)
	if not issue.is_empty(): return issue
	var setup_script = load("res://scripts/workbench_setup.gd")
	setup.actors.append(setup_script.instance(model,row.id,at))
	setup.next_id += 1
	value.units.append(row)
	return ""


var _wb: Control
var _config := {}
var _units := {}
var _probes := {}
var _runner := 0
var _direct := 0
var _selected := 0
var _point_id := 0
var _session_id := 0
var _epoch := -1
var _tick := -1
var _redraw := 0
var _extent := Vector2i.ZERO
var _roster := OptionButton.new()
var _meter := Label.new()
var _buttons := {}
var _marker: Control


func mount(wb: Control, parent: Control) -> void:
	_wb = wb
	name = "FlightRoster"
	hide()
	parent.add_child(self)
	_marker = preload("res://scripts/pressure_fleet_marker.gd").new()
	_marker.mount(self,wb.host)
	_roster.focus_mode = Control.FOCUS_NONE
	_roster.fit_to_longest_item = false
	_roster.clip_text = true
	_roster.custom_minimum_size.x = 182
	_roster.item_selected.connect(func(index: int) -> void:
		cancel()
		_selected = _roster.get_item_id(index)
		_refresh())
	_roster.get_popup().about_to_popup.connect(_wb._cancel)
	add_child(_roster)
	for op: String in BUTTONS:
		var button: Button = wb._button(self,BUTTONS[op][0],_press.bind(op))
		button.tooltip_text = BUTTONS[op][1]
		button.focus_mode = Control.FOCUS_NONE
		_buttons[op] = button
	_meter.clip_text = true
	_meter.custom_minimum_size.x = 113
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_meter)


func install(value: Dictionary, runner_id: int) -> void:
	hide()
	_marker.hide()
	_config = {}
	_units.clear()
	_probes.clear()
	_roster.clear()
	_session_id = 0
	_tick = -1
	_runner = runner_id
	_selected = 0
	_direct = 0
	cancel()
	var session: Node = _wb.host.physical_actor_session
	if not is_instance_valid(session): return
	session.pressure_fleet_pilot = 0
	session.pressure_fleet_ports = {}
	if value.is_empty(): return
	var issue := problem(value,_wb.applied)
	if not issue.is_empty():
		_wb.refuse(issue)
		return
	_config = canonical(value)
	_extent = Vector2i(_wb.applied.extent[0],_wb.applied.extent[1])
	_session_id = session.get_instance_id()
	_epoch = session.epoch
	for row: Dictionary in _config.units:
		var actor: Dictionary = _wb.actor(_wb.applied,row.id)
		var index := Guidance.Flyers.index_for_id(row.model)
		if index>=0:
			var slot: int = session.slot_for_instance(row.id)
			session.pressure_fleet_ports[row.id] = {"slot":slot,"model":row.model,
				"body":session.bridge.actor_body_index(slot),"caps":Guidance.Flyers.capabilities(index)}
		var pad := Vector2(actor.spawn[0],actor.spawn[1])
		_units[row.id] = {"id":row.id,"model":row.model,"profile":Guidance.profile(actor),"pad":pad,
			"cargo":actor.get("pixelflyers",{}).get("payload",{}).get("capacity",0)>0,
			"target":pad,"mode":"parked","stock":row.stock,"free":row.stock==0,"health":100.0,
			"still":0,"until":0,"speed":0.0,"accepted":0,"generation":-1}
		Guidance.reset(_units[row.id])
		_roster.add_item(row.model,row.id)
		if _selected==0: _selected = row.id
	visible = not _units.is_empty()
	_marker.visible = visible and _wb.applied.deckwalker.get("pressure",{}).get("hud",true)
	if visible: changed_pilot()


func _active() -> bool:
	var session: Node = _wb.host.physical_actor_session
	return not _units.is_empty() and is_instance_valid(session) and _session_id==session.get_instance_id() and _epoch==session.epoch


func enlisted(id: int) -> bool:
	return _units.has(id) and _active()


func hint(id: int) -> String:
	if not enlisted(id): return ""
	var u: Dictionary = _units[id]
	if u.profile.pxf:
		if u.cargo:
			var tray: Dictionary = _wb.actor_observation(id).get("pixelflyers",{}).get("payload",{})
			var stock := str(tray.get("stock","?"))
			return "Cargo "+stock+"  ·  V/C dispense or collect  ·  W/S thrust  ·  ` runner"
		return "W/S thrust  ·  Q/E trim  ·  Ctrl pump  ·  ` runner"
	var session: Node = _wb.host.physical_actor_session
	var pad: Dictionary = session.pressure_fleet_ports.get(id,{})
	if pad.is_empty(): return ""
	var results := PackedStringArray()
	for receipt: Dictionary in _wb.host.tower_context.get("workbench_emitters",[]):
		if receipt.get("instance_id")!=id or receipt.get("session")!=session.bridge._session \
				or receipt.get("epoch")!=session.epoch or receipt.get("generation")!=session._generations[pad.slot] \
				or session.tick-int(receipt.get("tick",-120))>72 or not receipt.has("changed_cells"): continue
		var label: String = {3:"Water",8:"Lava",12:"Acid",26:"Powder"}.get(receipt.material,"")
		if not label.is_empty():
			results.append(label+" "+("+1" if receipt.changed_cells==1 else str(receipt.reason).replace("_"," ")))
	if not results.is_empty(): return "  ·  ".join(results)+"  ·  ` runner"
	var help := "W lift  ·  A/D turn  ·  C level"
	if u.profile.board: help = "A/D strafe  ·  W/S rise or descend"
	elif pad.caps.dispenser_q==12: help = "Q acid  ·  E lava  ·  W lift  ·  C level"
	elif pad.caps.dispenser_s==26: help = "S powder  ·  Q/E side jets  ·  C level"
	elif pad.caps.dispenser_q==3: help = "Q/E water  ·  W lift  ·  C level"
	elif pad.caps.dispenser_q==8: help = "Q/E lava  ·  W lift  ·  C level"
	elif pad.caps.side_thrusters: help = "Q/E side jets  ·  W lift  ·  C level"
	return help+"  ·  ` runner"


func _airborne() -> int:
	var count := 0
	for u: Dictionary in _units.values():
		if u.mode not in ["parked","lost","repair","empty"]: count += 1
	return count


func _automatic() -> int:
	var count := 0
	for u: Dictionary in _units.values():
		if u.mode in AUTO: count += 1
	return count


func snapshot() -> Dictionary:
	var rows := {}
	for u: Dictionary in _units.values():
		rows[u.id] = {"id":u.id,"model":u.model,"mode":u.mode,"stock":u.stock,"free":u.free,
			"health":u.health,"pad":u.pad,"target":u.target,"blocked":u.blocked,"accepted":u.accepted,
			"steering":u.steering,"reason":u.reason,"waypoint":u.waypoint}
	return {"airborne":_airborne(),"auto":_automatic(),"human":int(_direct!=0),"pilot":_direct,
		"selected":_selected,"picking":_point_id,"units":rows}


func _feedback(text: String, id: int = 0, refused: bool = true) -> bool:
	_wb.message = text
	order_feedback.emit(id if id!=0 else _selected,text,refused)
	_refresh()
	return false


func _refresh() -> void:
	if _units.is_empty() or not _units.has(_selected): return
	var selected: Dictionary = _units[_selected]
	var index := 0
	for u: Dictionary in _units.values():
		var condition: String = u.mode if u.reason.is_empty() else u.reason
		if u.mode=="repair": condition = "refit %d" % maxi(0,u.until-_tick)
		var hulls: String = "∞" if u.free else str(u.stock)
		_roster.set_item_text(index,"#%d %s ×%s · %s" % [u.id,str(u.model).trim_prefix("pxf_").capitalize(),hulls,condition])
		_roster.set_item_tooltip(index,"Hull %d%% · %s · %s" % [roundi(u.health),"free Midge recovery" if u.free else "%d hulls" % u.stock,
			condition if u.reason.is_empty() else "%s · %s · %s" % [u.mode,u.steering,u.reason]])
		index += 1
	_roster.select(_roster.get_item_index(_selected))
	if selected.profile.pxf:
		_buttons.pilot.tooltip_text = "W/S thrust · A/D rotate · Q/E trim · Ctrl pump · Shift brace"
		if selected.cargo: _buttons.pilot.tooltip_text += " · V dispense · C collect"
	else:
		_buttons.pilot.tooltip_text = Guidance.Flyers.controls(Guidance.Flyers.index_for_id(selected.model))
	_buttons.hold.text = "Lift" if selected.mode=="parked" else "Hold"
	_buttons.move.text = "Pick…" if _point_id else "Move"
	_meter.text = "Air %d/%d  Auto %d/%d" % [_airborne(),_config.airborne,_automatic(),_config.auto]
	_meter.tooltip_text = "Direct pilot #%d · %s" % [_wb.pilot_id(),_roster.get_item_tooltip(_roster.selected)]
	_roster.tooltip_text = _meter.tooltip_text
	_redraw = _tick+6


func _press(op: String) -> void:
	if op=="move":
		if _point_id!=0:
			cancel()
			_feedback("Move cancelled.",_selected,false)
			return
		if not _ready_to_command() or not _eligible(_units[_selected],true): return
		_point_id = _selected
		_feedback("Pick a nearby point in the world. Right click or Escape cancels.",_selected,false)
		return
	cancel()
	command(_selected,op)


func cancel() -> void:
	_point_id = 0
	if _buttons.has("move"): _buttons.move.text = "Move"


func picking() -> bool:
	return _roster.get_popup().visible


func pick(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y and event.pressed \
			and _direct!=0 and _active() and not _wb.host.paused and not picking():
		var pads := Input.get_connected_joypads()
		if not pads.is_empty() and pads[0]==event.device:
			if not _wb.host._actor_input_rearm: command(_direct,"runner")
			return true
	if event is InputEventKey and event.pressed and not event.echo and _active() and not _wb.host.paused \
			and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed) \
			and _wb.host._actor_window_has_focus() and not _wb.modal_input_blocked() and not picking():
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return false
		if event.keycode==KEY_QUOTELEFT and _direct!=0:
			if not _wb.host._actor_input_rearm: command(_direct,"runner")
			return true
		# Preserve the ordinary number-to-model bindings. An absent model
		# must not replace the selected actor or restart a live sortie.
		if event.keycode>=KEY_1 and event.keycode<=KEY_8 and (_direct!=0 or _wb.pilot_id()==_runner):
			if _direct==0 and event.keycode in [KEY_7,KEY_8] and _wb.applied.deckwalker.has("industry"): return false
			if _wb.host._actor_input_rearm: return true
			var model := Guidance.Flyers.stable_id(event.keycode-KEY_1)
			for unit: Dictionary in _units.values():
				if unit.model==model:
					command(unit.id,"pilot")
					return true
			_feedback("No %s pad. Enrol a placed craft in the flight roster." % model.capitalize(),-1)
			return true
	if _point_id==0: return false
	if not _active() or _wb.host.paused or _wb.modal_input_blocked() or not _wb.host._actor_window_has_focus():
		cancel()
		return false
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		cancel()
		_feedback("Move cancelled.",_selected,false)
		return true
	if not event is InputEventMouseButton or not event.pressed or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return false
	if event.button_index==MOUSE_BUTTON_RIGHT:
		cancel()
		_feedback("Move cancelled.",_selected,false)
		return true
	if get_global_rect().has_point(event.position): return false
	var local: Vector2 = _wb.host.world_view.get_global_transform_with_canvas().affine_inverse()*event.position
	if _wb.host.world_cell_from_pointer_position(local,true).x<0: return false
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if hovered!=null and hovered!=_wb.host.world_view and not _wb.host.world_view.is_ancestor_of(hovered): return false
	var id := _point_id
	cancel()
	if _wb._submitted_pick_frame_valid(_wb.host.workbench_presentation_frame):
		command(id,"move",_wb.host.world_position_from_local_point(local,true))
	else:
		_feedback("Wait for a fresh world frame and choose Move again.")
	return true


func _ready_to_command(id: int = 0) -> bool:
	if not _active() or _wb.busy() or _wb.host.paused or _wb.modal_input_blocked() \
			or _wb.actor_interaction.blocks_human_input() or _wb._camera_gesture_active() \
			or not _wb.host._actor_window_has_focus():
		return _feedback("Resume play and finish the current edit to command the flight roster.",id)
	if _wb.host.workbench_mechanical_active() and not _wb.host.workbench_mechanics.settle_for_pause():
		return _feedback("Flight command waiting for a completed physical turn.",id)
	return true


func _eligible(u: Dictionary, auto: bool) -> bool:
	if u.mode in ["lost","empty","repair","down"]:
		return _feedback("#%d unavailable · %s." % [u.id,u.mode],u.id)
	if auto and not u.mode in AUTO and _automatic()>=_config.auto:
		return _feedback("Autopilot limit %d. Land a craft or take direct control." % _config.auto,u.id)
	if u.mode!="parked": return true
	if _airborne()>=_config.airborne:
		return _feedback("All %d flight slots occupied. Wait for touchdown." % _config.airborne,u.id)
	var view: Dictionary = _wb.actor_observation(u.id)
	if view.is_empty() or not str(view.get("fault","")).is_empty(): return _feedback("Flyer unavailable.",u.id)
	if not _clear_above(u,view):
		return _feedback("Launch blocked. Clear at least nine cells above #%d." % u.id,u.id)
	return true


func _clear_above(u: Dictionary, view: Dictionary) -> bool:
	# One bounded pad check in the session's actual space catches overhangs
	# above a wing tip which the ordinary centre-line sensor cannot see.
	var offset: Vector2 = u.profile.offset.rotated(view.rotation)
	var pos: Vector2 = view.position+offset
	var half: Vector2 = u.profile.half
	var c := absf(cos(view.rotation))
	var s := absf(sin(view.rotation))
	var vertical := s*half.x+c*half.y
	var width := c*half.x+s*half.y
	if pos.y<vertical+9.0 or float(view.get("ceiling_distance",0.0))+offset.y<vertical+9.0 \
			or pos.x<width or pos.x>_extent.x-width: return false
	var session: Node2D = _wb.host.physical_actor_session
	var shape := RectangleShape2D.new()
	shape.size = Vector2(2.0*width,8.98)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0,pos+Vector2.UP*(vertical+4.5))
	query.collision_mask = 1
	query.exclude = [session._rigs[view.actor_id].bodies()[0].get_rid()]
	return session.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()


func allow_pilot(id: int) -> bool:
	if not enlisted(id): return true
	return _eligible(_units[id],false)


func _assign(u: Dictionary, source: String) -> bool:
	var session: Node = _wb.host.physical_actor_session
	var control: Dictionary = session.workbench_configuration(u.id)
	if control.is_empty(): return false
	control.source = source
	control.policy = "external"
	control.enabled = true
	control.decision_ticks = 1
	if not session.set_workbench_control(u.id,control): return false
	u.generation = session.workbench_control(u.id).generation
	return true


func _coast(u: Dictionary) -> void:
	u.mode = "coast"
	u.still = 0
	Guidance.reset(u)
	_assign(u,"passive")


func _steady(view: Dictionary) -> bool:
	return view.get("grounded",false) and absf(view.velocity.y)<4.0 and absf(view.velocity.x)<7.0


func _dispatch(u: Dictionary, op: String, target: Vector2 = Vector2.ZERO) -> bool:
	if not u.mode in AUTO and not _assign(u,"policy"): return _feedback("Flight controller refused the handoff.",u.id)
	if op in ["hold","park"]:
		var view: Dictionary = _wb.actor_observation(u.id)
		target = view.position
		if op=="hold" and (u.mode=="parked" or _steady(view)):
			var vertical: float = absf(sin(view.rotation))*u.profile.half.x+absf(cos(view.rotation))*u.profile.half.y
			var gap: float = view.ceiling_distance+u.profile.offset.rotated(view.rotation).y-vertical
			target.y -= clampf(gap-3.0,6.0,28.0)
	if op=="home": target = u.pad
	u.mode = op
	u.still = 0
	u.target = target
	Guidance.reset(u)
	return true


func changed_pilot() -> void:
	if not _active(): return
	cancel()
	var next: int = _wb.pilot_id()
	var old := _direct
	_direct = next if _units.has(next) else 0
	_wb.host.physical_actor_session.pressure_fleet_pilot = _direct
	if _direct!=0:
		_selected = _direct
		var u: Dictionary = _units[_direct]
		u.mode = "direct"
		Guidance.reset(u)
		u.still = 0
	if old!=0 and old!=next:
		var prior: Dictionary = _units[old]
		if prior.mode=="direct":
			if _automatic()>=_config.auto or _steady(_wb.actor_observation(old)) or not _dispatch(prior,"hold"):
				_coast(prior)
	_refresh()


func command(id: int, op: String, at: Vector2 = Vector2.ZERO) -> bool:
	if not _ready_to_command(id): return false
	if op=="runner":
		var released := _direct
		if not _wb.pilot_instance(_runner): return false
		if released!=0 and _units[released].mode=="coast":
			_feedback("Runner active. #%d coasting until touchdown." % released,released,false)
		else: _feedback("Runner active.",_runner,false)
		return true
	if not _units.has(id): return _feedback("Select a flight pad.")
	var u: Dictionary = _units[id]
	if op=="pilot":
		if not _wb.pilot_instance(id): return false
		order_feedback.emit(id,_wb.message,false)
		return true
	if op not in AUTO: return false
	if op=="move":
		var origin: Vector2 = _wb.actor_observation(id).position
		if not at.is_finite() or not Rect2(Vector2.ZERO,Vector2(_extent)).has_point(at) or at.distance_to(origin)>POINTER_RANGE:
			return _feedback("Choose a point in the world within 192 cells of #%d." % id,id)
	if op in ["home","park"] and u.mode=="parked": return _feedback("Already parked.",id)
	var coast: bool = op=="park" and u.mode=="direct" and _automatic()>=_config.auto
	if not coast and not _eligible(u,true): return false
	if id==_direct:
		var ok: bool = _wb.pilot_instance(_runner)
		if not ok: return false
		if coast:
			_feedback("No free autopilot. #%d descending under gravity." % id,id,false)
			return true
	if not _dispatch(u,op,at): return false
	_selected = id
	_feedback("#%d · %s" % [id,op.capitalize()],id,false)
	return true


func _disable(u: Dictionary, lost: bool) -> void:
	u.mode = "lost" if lost else "down"
	u.still = 0
	Guidance.reset(u)
	u.health = 0.0
	if not u.free: u.stock = maxi(0,u.stock-1)
	if _direct==u.id:
		if not _wb.pilot_instance(_runner): _wb.release_pilot()
	if not lost: _assign(u,"passive")
	_feedback("#%d lost. Restore the authored start." % u.id if lost else
		"#%d disabled. Recover on touchdown." % u.id if u.free or u.stock>0 else "#%d out of hulls." % u.id,u.id)


# The damage producer retains responsibility for accepting each contact once.
# A disabled flyer remains a physical object. Recovery needs real support.
func hit(instance_id: int, damage: float) -> bool:
	if not enlisted(instance_id) or not is_finite(damage) or damage<=0.0: return false
	var u: Dictionary = _units[instance_id]
	if u.health<=0.0: return false
	u.health = maxf(0.0,u.health-minf(damage,100.0))
	if u.health<=0.0: _disable(u,false)
	return true


func _landed(u: Dictionary) -> void:
	var guided: bool = u.mode in AUTO
	if u.mode=="down":
		if u.free or u.stock>0:
			u.mode = "repair"
			u.until = _tick+REPAIR
		else: u.mode = "empty"
	else:
		u.mode = "parked"
	Guidance.reset(u)
	u.still = 0
	# Disable only the pilot we own. A release or another controller can
	# revoke an order while the craft is already descending.
	if guided and not _assign(u,"passive"): u.mode = "lost"
	_refresh()


# Keep Rapier objects in the main-thread owner. Only scalar gaps reach
# guidance. Sweep a thin section from *inside* the hull so a foot touching
# a deck does not invalidate every lateral sweep at takeoff.
func _section(size: Vector2, body: RID) -> PhysicsShapeQueryParameters2D:
	var shape := RectangleShape2D.new()
	shape.size = size
	var probe := PhysicsShapeQueryParameters2D.new()
	probe.shape = shape
	probe.collision_mask = 1
	probe.exclude = [body]
	return probe


func _range(space: PhysicsDirectSpaceState2D, probe: PhysicsShapeQueryParameters2D,
		at: Vector2, direction: Vector2, radius: float) -> float:
	probe.transform = Transform2D(0.0,at)
	probe.motion = direction*(radius+32.0)
	var fractions := space.cast_motion(probe)
	if fractions.is_empty() or fractions[0]>=1.0: return INF
	return maxf(0.0,fractions[0]*(radius+32.0)-radius)


func _room(u: Dictionary, view: Dictionary) -> Dictionary:
	var session: Node2D = _wb.host.physical_actor_session
	# Orders track the body origin. Clearance probes track the centre of
	# its collision bounds, which need not coincide on an edited aircraft.
	var pos: Vector2 = view.position+u.profile.offset.rotated(view.rotation)
	var delta: Vector2 = u.target-view.position
	var half: Vector2 = u.profile.half
	if not _probes.has(u.id):
		var body: RID = session._rigs[view.actor_id].bodies()[0].get_rid()
		_probes[u.id] = {"vertical":_section(Vector2(half.x*2.0-0.2,0.2),body),
			"side":_section(Vector2(0.2,half.y*2.0-0.4),body)}
	var probe: Dictionary = _probes[u.id]
	var space := session.get_world_2d().direct_space_state
	var sign_x := signf(delta.x)
	var up := minf(pos.y-half.y,_range(space,probe.vertical,pos,Vector2.UP,half.y))
	var down := minf(_extent.y-pos.y-half.y,_range(space,probe.vertical,pos,Vector2.DOWN,half.y))
	var side := INF
	var bypass := 0.0
	if absf(delta.x)>1.0 and u.mode!="park":
		var heading := Vector2.RIGHT*sign_x
		side = minf((pos.x if sign_x<0.0 else _extent.x-pos.x)-half.x,_range(space,probe.side,pos,heading,half.x))
		# Probe just one hull height above/below a nearby obstruction. Never
		# climb blindly against a wall, or continue a detour past a ceiling.
		if side<minf(13.0,absf(delta.x)+2.0) and u.mode!="hold":
			var step := 2.0*half.y+3.0
			var offset := step if delta.y>0.0 else -step
			for i: int in 2:
				if (down if offset>0 else up)>step+3.0 \
						and _range(space,probe.side,pos+Vector2.DOWN*offset,heading,half.x)>side+6.0:
					bypass = offset
					break
				offset = -offset
	return {"up":up,"down":down,"side":side,"bypass":bypass}


func _guide(u: Dictionary, view: Dictionary) -> void:
	var session: Node = _wb.host.physical_actor_session
	var pos: Vector2 = view.position
	if u.mode=="follow":
		var runner: Dictionary = _wb.actor_observation(_runner)
		if not runner.is_empty():
			var index := _roster.get_item_index(u.id)
			u.target = runner.position+Vector2(-16.0 if index%2 else 16.0,-22.0-10.0*floori(index*0.5))
	elif u.mode=="home":
		if absf(pos.x-u.pad.x)<4.0 and absf(view.velocity.x)<5.0:
			u.mode = "park"
			u.target = u.pad
		else: u.target = u.pad+Vector2.UP*20.0
	elif u.mode=="move" and pos.distance_to(u.target)<2.0 and view.velocity.length()<5.0:
		u.mode = "hold"
	var action := Guidance.steer(u,view,u.target,_room(u,view))
	var packet: Dictionary = session.make_command(view,view.last_sequence+1,action,3)
	if session.submit_workbench_policy(u.id,packet): u.accepted += 1
	else:
		u.blocked = true
		u.reason = "Order refused"
		u.steering = "waiting"
	if u.steering=="waiting" and not u.notified:
		order_feedback.emit(u.id,"#%d · %s. Choose a clear point nearby or take control." % [u.id,u.reason],true)
		u.notified = true


func step() -> void:
	if not _active() or _wb.host.paused: return
	var session: Node = _wb.host.physical_actor_session
	if session.tick<=_tick or session._suspended: return
	_tick = session.tick
	if _direct!=(_wb.pilot_id() if _units.has(_wb.pilot_id()) else 0): changed_pilot()
	for u: Dictionary in _units.values():
		if u.mode in ["lost","empty","parked"]: continue
		var auto: bool = u.mode in AUTO
		var view: Dictionary = _wb.actor_observation(u.id,auto)
		# Pause revokes every lease, including an autopilot. The session's
		# explicit resume fence permits a new observation for the same order.
		if auto and not view.is_empty() and view.policy_adapter=="external" \
				and session._fallback_reasons[view.actor_id]=="resumed":
			u.generation = view.control_generation
		if auto and (view.is_empty() or view.control_generation!=u.generation):
			# A manipulation or another controller revoked this producer.
			# Never borrow the newer lease, even if its name is still policy.
			u.mode = "coast"
			Guidance.reset(u)
			continue
		if view.is_empty() or not str(view.get("fault","")).is_empty() \
				or not Rect2(Vector2.ZERO,Vector2(_extent)).grow(12.0).has_point(view.position):
			_disable(u,true)
			continue
		var landed := _steady(view)
		if u.mode=="repair":
			if not landed: u.until = _tick+REPAIR
			elif _tick>=u.until:
				u.health = 100.0
				u.mode = "parked"
				_feedback("#%d recovered on the ground." % u.id,u.id,false)
			continue
		if landed and u.speed>76.0 and u.health>0.0: hit(u.id,(u.speed-65.0)*1.65)
		u.speed = view.velocity.y
		if u.mode in ["park","coast","down"]:
			u.still = u.still+1 if landed else 0
			if u.still>=SETTLE:
				_landed(u)
				continue
		if u.mode in AUTO and not view.suspended: _guide(u,view)
	if _tick>=_redraw: _refresh()
