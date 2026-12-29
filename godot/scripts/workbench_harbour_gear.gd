extends VBoxContainer

# The parent refreshes this view at instrument cadence. No input polling,
# observation leases, retained body references or local tow simulation.
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Towing = preload("res://scripts/pixelboat_towing.gd")
const MINT := Color("82e3bb")
const DIM := Color("bccddd")
const AMBER := Color("ffd37b")

var wb: Control
var attach := Button.new()
var release := Button.new()
var title := Label.new()
var state := Label.new()
var link := Label.new()
var hints := Label.new()
var status := Label.new()
var _row := HBoxContainer.new()
var _shown := []
var _down := []
var _names := {}


func mount(bench: Control) -> void:
	wb = bench
	add_theme_constant_override("separation",3)
	for text: Label in [title,state,link,hints,status]:
		add_child(text)
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_theme_font_size_override("font_size",14)
		if text == title: text.add_theme_color_override("font_color",MINT)
		if text == hints: text.add_theme_color_override("font_color",DIM)
	add_child(_row)
	move_child(_row,status.get_index())
	for button: Button in [attach,release]:
		_row.add_child(button)
		button.focus_mode = FOCUS_NONE
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",14)
		button.button_down.connect(func() -> void: _down = _shown)
		button.pressed.connect(_tow.bind(button == attach))
	release.text = "Release"
	release.tooltip_text = "Let go of the piloted vessel’s current line."
	attach.tooltip_text = "Tow the inspected actor by its main body. Bring fittings within %d cells with a clear line." % int(Towing.ATTACH_RANGE)
	refresh()


func _caption(model: String) -> String:
	if not _names.has(model): _names[model] = str(Catalog.definition(model).get("name",model))
	return _names[model]


func _feedback(text: String, warning: bool = false) -> void:
	status.text = text
	status.tooltip_text = text
	status.add_theme_color_override("font_color",AMBER if warning else DIM)
	status.visible = not text.is_empty()


func _hide_tow() -> void:
	_row.visible = false
	attach.disabled = true
	release.disabled = true


func _idle(reason: String) -> void:
	_hide_tow()
	_shown = []
	title.text = reason
	title.tooltip_text = reason
	for text: Label in [state,link,hints]:
		text.text = ""
		text.tooltip_text = ""
	_feedback("")


func refresh() -> void:
	if not is_instance_valid(wb) or not is_instance_valid(wb.host):
		_idle("Waiting for Workbench")
		return
	if wb.busy() or not wb._held_owner_reason().is_empty() or wb._mechanical_owner_retired():
		_idle("World busy · controls held")
		return
	var session: Variant = wb.host.physical_actor_session
	var pilot: int = wb.pilot_id()
	if pilot <= 0:
		_idle("Observer · choose a pilot")
		return
	if not is_instance_valid(session) or not session.active() or session.epoch != wb.host._physical_epoch \
			or wb.pilot_slot < 0 or session.slot_for_instance(pilot) != wb.pilot_slot:
		_idle("Waiting for pilot #%d" % pilot)
		return
	var view: Dictionary = wb.actor_observation(pilot)
	var model := str(view.get("model",""))
	if view.get("instance_id") != pilot or view.get("producer") != "human" or not view.get("controller_enabled",false) \
			or view.get("fault","") != "" or wb.actor(wb.applied,pilot).get("model") != model:
		_idle("Pilot #%d unavailable" % pilot)
		return
	title.text = "#%d · %s" % [pilot,_caption(model)]
	title.tooltip_text = title.text
	var selected: int = wb.selected_id()
	var boat: bool = StringName(model) in Catalog.Boats.IDS
	if not boat: _hide_tow()
	var line: Dictionary = session.pixelboat_tow_state(pilot) if boat else {}
	var token := [session.get_instance_id(),session.epoch,wb.host.last_uploaded_world_generation,
		pilot,view.control_generation,selected,line.get("state"),line.get("target_instance"),line.get("target_part")]
	if token != _shown:
		_feedback("")
		_shown = token
	if boat:
		_boat(view.get("boat",{}),line,selected,selected > 0 and selected != pilot \
			and session.slot_for_instance(selected) >= 0 and not wb.actor(wb.applied,selected).is_empty())
	elif Catalog.Tracked.has_model(model):
		_tracks(view.get("pixeltanks",{}))
	elif Catalog.PixelFlyers.has_model(model):
		_flight(view)
	else:
		state.text = "Speed %.1f cells/s" % Vector2(view.get("velocity",Vector2.ZERO)).length()
		link.text = ""
		hints.text = "Pilot a vessel for tow gear."
	for text: Label in [state,link,hints]: text.tooltip_text = text.text


func _boat(action: Dictionary, line: Dictionary, selected: int, distinct: bool) -> void:
	_row.visible = true
	var attached: bool = line.get("state","") == "attached"
	attach.text = "Tow #%d" % selected if distinct else "Tow"
	attach.disabled = not distinct or attached
	release.disabled = not attached
	state.text = "Propeller · paused" if wb.host.paused else "Propeller · awaiting step"
	if action.has_all(["wetness","force"]):
		state.text = "Prop wet %.0f%% · thrust %.1f" % [100.0*float(action.wetness),Vector2(action.force).length()]
	link.text = "Inspect another actor to tow."
	if attached:
		link.text = "→ #%d · %.1f cells · tension %.1f" % [line.target_instance,line.length,line.load]
	elif line.get("state","") == "broken":
		link.text = "Line broke · %s" % str(line.get("reason","")).replace("_"," ")
	elif distinct:
		link.text = "Inspect #%d · no line" % selected
	hints.text = "W/S thrust · A/D pitch\nT nearest / release\nZ reel in · Y pay out"


func _tracks(drive: Dictionary) -> void:
	var gear: Dictionary = drive.get("equipment",{})
	state.text = "Tracks · awaiting step"
	if drive.has("brake_latched"):
		state.text = "%s · %d contacts" % ["Brake latched" if drive.brake_latched else "Latch off",drive.get("contact_count",0)]
	link.text = "Ride %+.1f · %.1f cells/s" % [drive.get("ride_offset",0.0),drive.get("chassis_speed",0.0)] if drive.has("ride_offset") else ""
	hints.text = "A/D drive · S brake · H latch\nQ/E ride · Shift brace"
	match str(gear.get("kind","")):
		"crane":
			link.text = "Feet %s · grapple %s" % ["down" if gear.outriggers_deployed else "up","held" if gear.grapple_attached else "free"]
			hints.text += "\nG feet · M hook · K lift · N drop"
		"blade","excavator":
			link.text = "%s · %d cells" % [str(gear.kind).capitalize(),gear.get("bucket_cells",0)]
			hints.text += "\nI/K tool · M load · N dump"
	if not gear.is_empty():
		var tether: Dictionary = gear.get("tether",{})
		_feedback("Winch tension %.1f" % tether.tension if tether.get("active",false) else "V winch · B anchor")
	else: _feedback("")


func _flight(view: Dictionary) -> void:
	var craft: Dictionary = view.get("pixelflyers",{})
	var cargo: Dictionary = craft.get("payload",{})
	state.text = "Speed %.1f cells/s · %+.0f°" % [Vector2(view.get("velocity",Vector2.ZERO)).length(),-rad_to_deg(float(view.get("rotation",0.0)))]
	link.text = "Cargo %d/%d · trim %+.2f" % [cargo.stock,cargo.capacity,craft.get("trim",0.0)] if cargo.has_all(["stock","capacity"]) else "Awaiting flight telemetry"
	hints.text = "W/S thrust · A/D turn · Q/E trim\nV release · C collect"


func _tow(connect_line: bool) -> void:
	# Guard both the press and release edges against a handoff or a reset,
	# including replacing a World with an identical set of instance IDs.
	var prior := _shown if _down.is_empty() else _down
	_down = []
	refresh()
	if prior.is_empty() or prior != _shown or (attach.disabled if connect_line else release.disabled) or not wb._editable():
		_feedback("Target changed · check pilot and line",true)
		return
	var session: Variant = wb.host.physical_actor_session
	var pilot: int = wb.pilot_id()
	var target: int = wb.selected_id()
	var authority: Dictionary = session.workbench_control(pilot)
	if authority.get("status","") not in ["human","paused"] or authority.get("source","") != "human":
		_feedback("Check pilot control first.",true)
		return
	var accepted: bool = session.pixelboat_tow_attach(pilot,target,0,session.epoch) if connect_line \
		else session.pixelboat_tow_release(pilot,session.epoch)
	refresh()
	if accepted:
		_feedback("Tow attached to #%d" % target if connect_line else "Line released")
	elif connect_line:
		_feedback("Refused · check range (≤%d),\nclear path and free line slots." % int(Towing.ATTACH_RANGE),true)
	else:
		_feedback("Release refused · check link",true)
