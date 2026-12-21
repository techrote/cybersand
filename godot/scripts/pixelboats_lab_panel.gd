extends RefCounted

const Laboratory = preload("res://scripts/pixelboats_lab.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const BoatInput = preload("res://scripts/pixelboats_input.gd")
const MaritimeWorlds = preload("res://scripts/pixelboats_maritime_worlds.gd")
const Plot = preload("res://scripts/pixelboats_plot.gd")
const Overlay = preload("res://scripts/pixelboats_overlay.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const PLOT_FIELDS := [["y","Vertical position / cells"],["attitude","Pitch / radians"],["vx","Horizontal velocity / cells per second"],
	["mass","Actual loaded hull mass"],["buoyancy_force_estimate","Hull hydrostatic lift / native force"],["planing_force_estimate","Hull planing force / magnitude"],
	["drag_force_estimate","Hull Water resistance / magnitude"],["water_a","Aft compartment / quantity"],["water_b","Fore compartment / quantity"],
	["tank_actual_fill","Actual tank fill / fraction"],["anchor_load","Anchor load / native force"],["tow_load","Tow tension / native force"],
	["propulsive_power","Propulsive power / Water frame"],["shaft_power_limit","Available shaft power"]]
const VESSEL_FIELDS: Array = [
	["base_gravity_multiplier","Neutral weight ×",0.1,4,0.05,1],
	["pump_multiplier","Pump ×",1,4,0.05,2.5],["unweight_multiplier","Unweight ×",0.1,1,0.05,0.2],
	["gravity_ramp","Weight ramp / s",0.1,30,0.1,10],["thrust_multiplier","Thrust ×",0,3,0.05,1],
	["throttle_slew","Throttle response",0.25,10,0.05,2.4],["steering_torque","Steering torque",0,12000,50,3200],
	["ballast","Solid ballast mass",0,12,0.1,0],["trim","Solid ballast trim",-1,1,0.05,0],
	["angular_damping","Hull angular damping",0,4,0.01,0.04],
	["brace_damping","Brace damping",0,12,0.1,3.5],["kick_impulse","Kick impulse",0,200,1,42],
	["kick_cooldown","Kick cooldown / s",0.1,10,0.1,0.8]]
const TETHER_FIELDS: Array = [
	["anchor_offset_x","Anchor fore / aft offset",-24,24,0.5,0],
	["anchor_offset_y","Anchor vertical offset",-12,12,0.5,0],
	["tether_length","Length",4,300,1,36],["tether_slack","Slack",0,100,1,4],
	["tether_stiffness","Stiffness",1,1200,1,180],["tether_damping","Damping",0,150,1,28],
	["tether_max_force","Force limit",50,12000,50,3500],["break_threshold","Break threshold / 0 disables",0,20000,100,5000],
	["drogue_drag","Drogue drag",0,60,0.5,8],["reel_speed","Retrieval speed",1,80,1,24]]
var owner: RefCounted
var window: Window
var laboratory := Laboratory.new()
var fields: Dictionary = {}
var marine_fields: Dictionary = {}
var marine_enabled: CheckButton
var finite_power: CheckButton
var shaft_power: SpinBox
var anchor_mode: OptionButton
var valve: OptionButton
var bilge: CheckButton
var preset: OptionButton
var preset_help: Label
var measurements: RichTextLabel
var status: Label
var vertical_plot: Control
var load_plot: Control
var vertical_selection: OptionButton
var load_selection: OptionButton
var overlay: Control
var experiment_active := false
var experiment_actor := 0
var experiment_action: Dictionary = {}
var _last_experiment_tick := -1
var _last_observed_tick := -1
var _history_sealed := false
var _displayed_actor := 0
var _published_fields: Dictionary = {}
var _last_report: Dictionary = {}
var _message := "Live controls affect the selected vessel. Measurements use native cell units."
var _prior_callback_hz := -1
var speed: OptionButton
var marine_switches: Dictionary = {}
var tow_target: OptionButton
var tow_targets: Array[Dictionary] = []

func bind(panel: RefCounted) -> void:
	owner = panel

func _row(parent: Control) -> HFlowContainer:
	return owner.wb._row(parent)

func _caption(parent: Control,text: String,size: int = 14) -> Label:
	return owner._caption(parent,text,size)

func _button(parent: Control,text: String,callback: Callable) -> void:
	owner.wb._button(parent,text,callback)

func _fields(parent: Control, definitions: Array, marine: bool = false) -> void:
	var row: HFlowContainer
	for index: int in definitions.size():
		if index % 3 == 0: row = _row(parent)
		var item: Array = definitions[index]
		var control := SpinBox.new()
		owner.wb._spin(row,str(item[1]),control,float(item[2]),float(item[3]),float(item[4]),float(item[5]))
		if marine: marine_fields[str(item[0])] = control
		else: fields[str(item[0])] = control

func _tab(tabs: TabContainer,title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	return body

func _build() -> void:
	var wb: Control = owner.wb
	window = Window.new()
	window.hide()
	window.title = "CyberSand / Pixelboats Physics Lab"
	window.transient = true
	window.exclusive = false
	window.theme = wb.theme
	WindowPolicy.configure(window,wb.get_window(),Vector2i(1020,760),Vector2i(740,520))
	wb.add_child(window)
	window.close_requested.connect(close)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,14)
	window.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	margin.add_child(outer)
	_caption(outer,"PIXELBOATS / PHYSICS LAB",22)
	_caption(outer,"Actual Rapier bodies and cellular Water. Upward screen motion has negative y; rotation is planar pitch.")
	var row := _row(outer)
	_button(row,"Play / pause",func() -> void: wb.toggle_pause())
	_button(row,"Single step",func() -> void: wb.step_once())
	speed = OptionButton.new()
	wb._picker(row,speed,["Normal speed","Half speed","Quarter speed"],set_speed)
	speed.tooltip_text = "Requests 60, 30 or 15 physical callbacks per wall-clock second. Each completed Rapier step retains its fixed 1/60 simulation delta; throughput can be lower under load."
	_button(row,"Reset vessel",func() -> void: stop_experiment(); owner.reset_boat())
	_button(row,"Restore world start",func() -> void: stop_experiment(); wb.restore_start())
	_button(row,"Pilot and close",func() -> void: owner.pilot_boat(); close())
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(tabs)
	var body := _tab(tabs,"Vessel")
	_caption(body,"Weight controls change force; ballast and flooding change inertial mass.",16)
	_fields(body,VESSEL_FIELDS)
	row = _row(body)
	finite_power = CheckButton.new()
	finite_power.text = "Finite propeller power"
	finite_power.toggled.connect(func(active: bool) -> void: shaft_power.editable = active)
	row.add_child(finite_power)
	shaft_power = SpinBox.new()
	wb._spin(row,"Shaft rating / native power",shaft_power,1,250000,1,8800)
	_caption(body,"Finite power limits the propeller's translational and rotational work at the actual wet fitting. The rating scales with Thrust ×, throttle and wetness. It leaves independent A/D pitch torque available. Existing voyages retain their original force law until this control is enabled.")
	_caption(body,"Apply while paused or live. Accepted changes take effect at the next physical step. Neutral weight, Pump and Unweight are absolute vessel-gravity multipliers; holding both returns to the configured neutral weight. They preserve inertial mass. Hull angular damping is separate from held Brace.")
	row = _row(body)
	_button(row,"Apply vessel parameters",apply_fields)
	_button(row,"Restore vessel defaults",reset_defaults)
	body = _tab(tabs,"Anchor and drogue")
	anchor_mode = OptionButton.new()
	wb._picker(_row(body),anchor_mode,["Laboratory tether","Physical anchor"])
	_fields(body,TETHER_FIELDS)
	_caption(body,"X deploys or retrieves the selected anchor mode. Attachment offsets are hull-local cells from its authored fitting. C deploys or retrieves the wet drag body. Tethers can become slack, load and break. The finite roster carries two physical payloads. G releases one; hold H to winch nearby released cargo back to its own cradle.")
	_button(_row(body),"Apply constraint parameters",apply_fields)
	body = _tab(tabs,"Tow and salvage")
	_caption(body,"Connect actual vessels and cargo",17)
	row = _row(body)
	tow_target = OptionButton.new()
	row.add_child(tow_target)
	_button(row,"Refresh targets",_sync_tow_targets)
	row = _row(body)
	_button(row,"Attach selected target",func() -> void: _tow_action(true))
	_button(row,"Release tow line",func() -> void: _tow_action(false))
	_caption(body,"Approach a target before attaching. T attaches the nearest eligible vessel or object, or releases your current tow. Hold Z to reel in and Y to pay out. A slack line transmits no force; excessive loading can break it. The target must stay within the line's physical range.")
	_caption(body,"G releases one of your existing payloads. H winches your own nearby released payload into its cradle. Cross-vessel cargo retains its original body ownership while towed; releasing a cable leaves the same object in the World.")
	_caption(body,MaritimeWorlds.guidance(str(owner._settings().scene),owner.wb.host.world_extent))
	_sync_tow_targets()
	body = _tab(tabs,"Flooding")
	row = _row(body)
	valve = OptionButton.new()
	wb._picker(row,valve,["Both valves closed","Aft valve open","Fore valve open","Both valves open","Internal equalizer only","Aft + equalizer","Fore + equalizer","Both + equalizer"])
	bilge = CheckButton.new()
	bilge.text = "Bilge pump"
	row.add_child(bilge)
	_fields(body,[["ingress_per_second","Ingress rate",0,32,0.5,12],["bilge_per_second","Bilge rate",0,64,0.5,18]])
	_caption(body,"Internal compartments receive material after external Water is removed. The equalization manifold transfers between the two retained grids without touching the World. Bilge water returns only where the world accepts it. V toggles bilge during piloting; Ctrl Pump changes weight.")
	marine_enabled = CheckButton.new()
	marine_enabled.text = "Enable Water ballast and damage controls"
	marine_enabled.toggled.connect(_enable_marine_fields)
	_row(body).add_child(marine_enabled)
	_fields(body,[["tank_fill","Target Water fill / -1 manual",-1,1,0.01,-1],
		["tank_trim","Fore / aft tank trim",-1,1,0.05,0],["tank_rate","Tank pumping / cells per second",0,64,1,24],
		["breach_a","Aft breach severity",0,1,0.05,0],["breach_b","Fore breach severity",0,1,0.05,0],
		["depth_target","Target vertical position / cells",0,8192,1,0]],true)
	row = _row(body)
	for pair: Array in [["damage_enabled","Impact damage"],["depth_hold","Ballast depth hold"],["level_trim","Level trim with tank pump"],["emergency_blow","Emergency tank emptying"]]:
		var toggle := CheckButton.new()
		toggle.text = str(pair[1])
		row.add_child(toggle)
		marine_switches[str(pair[0])] = toggle
	_caption(body,"The two shared Water tanks also receive flooding. Target fill meters real Water into or out of them; -1 leaves them under manual valve and bilge control. A wet breach bypasses its valve. Depth hold adjusts only tank fill from measured position and vertical speed. It cannot overcome insufficient buoyancy, blocked outlets, excessive damage or grounding.")
	_caption(body,"Level trim uses the finite internal pump to move existing Water fore or aft from actual pitch and pitch rate. It shares the tank pumping rate with depth control. Empty or saturated tanks, an open equalizer, damage and excessive loading can defeat it; manual solid-ballast trim and pitch controls remain available.")
	row = _row(body)
	_button(row,"Hold current depth",_hold_current_depth)
	_button(row,"Emergency empty and ascend",_emergency_ascent)
	_button(_row(body),"Apply flooding parameters",apply_fields)
	body = _tab(tabs,"Experiments")
	row = _row(body)
	preset = OptionButton.new()
	wb._picker(row,preset,Laboratory.PRESETS.map(func(v: Dictionary) -> String: return str(v.label)),_show_preset_help)
	_button(row,"Run selected experiment",start_experiment)
	_button(row,"Stop and release input",stop_experiment)
	preset_help = _caption(body,"")
	_show_preset_help(preset.selected)
	_caption(body,"Schedules use completed physical ticks. Restore world start before running for repeatable initial conditions. Pause stops the physical clock.")
	row = _row(body)
	vertical_selection = OptionButton.new()
	load_selection = OptionButton.new()
	var plot_labels: Array = PLOT_FIELDS.map(func(pair: Array) -> String: return str(pair[1]))
	wb._picker(row,vertical_selection,plot_labels)
	wb._picker(row,load_selection,plot_labels)
	load_selection.select(10)
	row = _row(body)
	vertical_plot = Plot.new()
	load_plot = Plot.new()
	row.add_child(vertical_plot)
	row.add_child(load_plot)
	row = _row(body)
	_button(row,"Export this session CSV",export_session)
	_button(row,"Clear measurement history",new_session)
	_caption(body,"History is bounded to 900 observed samples. Export is explicit; missing measurements remain empty. UI polling does not claim to sample every simulation tick.")
	body = _tab(tabs,"Measurements")
	row = _row(body)
	for pair: Array in [["mass","Centre of mass"],["forces","Weight and buoyancy"],["tethers","Tethers"],["compartments","Compartments"]]:
		var toggle := CheckButton.new()
		toggle.text = str(pair[1])
		toggle.button_pressed = str(pair[0]) == "tethers"
		toggle.toggled.connect(_overlay_option.bind(str(pair[0])))
		row.add_child(toggle)
	_caption(body,"Force arrows are scaled and capped for legibility. Counts cover this Workbench's dynamic bodies, terrain bodies, collision shapes and carrying joints. Submission time measures CPU upload work, not GPU completion. Raw receipts retain engine field names.")
	measurements = RichTextLabel.new()
	measurements.custom_minimum_size = Vector2(640,330)
	measurements.size_flags_vertical = Control.SIZE_EXPAND_FILL
	measurements.fit_content = true
	measurements.selection_enabled = true
	body.add_child(measurements)
	status = _caption(outer,_message,12)
	if not is_instance_valid(overlay):
		overlay = Overlay.new()
		wb.host.world_view.add_child(overlay)
		overlay.bind(wb)

func open() -> void:
	if owner == null or owner.wb == null: return
	owner.wb._cancel()
	if not is_instance_valid(window): _build()
	_sync_fields()
	WindowPolicy.open(window)

func close() -> void:
	if is_instance_valid(window): window.hide()
	if owner != null and owner.wb != null: owner.wb.get_window().grab_focus()

func shutdown() -> void:
	stop_experiment()
	_restore_speed()
	if is_instance_valid(overlay): overlay.queue_free()
	if is_instance_valid(window): window.queue_free()
	owner = null

func installed() -> void:
	stop_experiment()
	if owner != null and owner._first_boat() == 0: _restore_speed()
	laboratory = Laboratory.new()
	_history_sealed = false
	_last_observed_tick = -1
	_last_report.clear()
	if is_instance_valid(window): _sync_fields()

func _rig() -> Variant:
	return owner.selected_rig() if owner != null else null

func set_speed(index: int) -> void:
	if owner == null or owner.wb == null or owner.wb.busy() or index < 0 or index > 2: return
	if _prior_callback_hz < 0: _prior_callback_hz = Engine.physics_ticks_per_second
	owner.wb._cancel()
	owner.wb.host.engine_lab_set_rapier_hz([60,30,15][index])
	_message = "Simulation speed requested; each physical step keeps its fixed 1/60-second integration."

func _restore_speed() -> void:
	if _prior_callback_hz >= 0:
		Engine.physics_ticks_per_second = _prior_callback_hz
		_prior_callback_hz = -1
	if is_instance_valid(speed): speed.select(0)

func _may_refresh_field(key: String,current: Variant,focused: bool,force: bool) -> bool:
	if force: return true
	if focused: return false
	if not _published_fields.has(key): return true
	var previous: Variant = _published_fields[key]
	if current is float or current is int:
		return is_equal_approx(float(current),float(previous))
	return current == previous

func _sync_fields(force: bool = true) -> void:
	var rig: Variant = _rig()
	if rig == null or not is_instance_valid(window): return
	var selected: int = owner._first_boat()
	var replace_all: bool = force or _displayed_actor != selected
	if replace_all: _published_fields.clear()
	_displayed_actor = selected
	window.title = "CyberSand / Pixelboats Physics Lab · #%d" % selected
	var state: Dictionary = rig.pixelboat_state()
	var values: Dictionary = state.get("parameters",state.get("settings",{}))
	var flood: Dictionary = state.get("flood_settings",{})
	for key: String in fields:
		if not values.has(key) and not flood.has(key): continue
		var control: SpinBox = fields[key]
		if not _may_refresh_field(key,control.value,control.get_line_edit().has_focus(),replace_all): continue
		control.set_value_no_signal(float(values[key] if values.has(key) else flood[key]))
		# Store the displayed, possibly quantized value, not the raw runtime
		# number. Otherwise an untouched rounded control would look like a draft.
		_published_fields[key] = control.value
	if _may_refresh_field("finite_power",finite_power.button_pressed,finite_power.has_focus(),replace_all):
		finite_power.set_pressed_no_signal(float(values.get("shaft_power",0.0))>0.0)
		_published_fields.finite_power = finite_power.button_pressed
	if _may_refresh_field("shaft_power",shaft_power.value,shaft_power.get_line_edit().has_focus(),replace_all):
		var model := StringName(str(owner.wb.actor(owner.wb.applied,selected).get("model",Boat.ID)))
		var rating: float = float(values.get("shaft_power",0.0))
		shaft_power.set_value_no_signal(rating if rating>0.0 else float(Boat.vessel_parameters(model).thrust)*40.0)
		_published_fields.shaft_power = shaft_power.value
	shaft_power.editable = finite_power.button_pressed
	var marine_defaults := {"tank_fill":-1.0,"tank_trim":0.0,"tank_rate":24.0,"breach_a":0.0,"breach_b":0.0,"depth_target":0.0}
	for key: String in marine_fields:
		var control: SpinBox = marine_fields[key]
		if not _may_refresh_field(key,control.value,control.get_line_edit().has_focus(),replace_all): continue
		control.set_value_no_signal(float(flood.get(key,marine_defaults[key])))
		_published_fields[key] = control.value
	var active: bool = int(flood.get("version",1))>=2
	if active or _may_refresh_field("marine_enabled",marine_enabled.button_pressed,marine_enabled.has_focus(),replace_all):
		marine_enabled.set_pressed_no_signal(active)
		_published_fields.marine_enabled = active
	marine_enabled.disabled = active
	_enable_marine_fields(marine_enabled.button_pressed)
	if _may_refresh_field("anchor_mode",anchor_mode.selected,anchor_mode.has_focus() or anchor_mode.get_popup().visible,replace_all):
		anchor_mode.select(1 if str(values.get("anchor_mode","laboratory")) == "physical" else 0)
		_published_fields.anchor_mode = anchor_mode.selected
	if _may_refresh_field("valve_mask",valve.selected,valve.has_focus() or valve.get_popup().visible,replace_all):
		valve.select(clampi(int(flood.get("valve_mask",0)),0,7))
		_published_fields.valve_mask = valve.selected
	if _may_refresh_field("bilge",bilge.button_pressed,bilge.has_focus(),replace_all):
		bilge.set_pressed_no_signal(bool(flood.get("bilge",false)))
		_published_fields.bilge = bilge.button_pressed
	for key: String in marine_switches:
		var control: CheckButton = marine_switches[key]
		if _may_refresh_field(key,control.button_pressed,control.has_focus(),replace_all):
			control.set_pressed_no_signal(bool(values.get(key,false) if key=="level_trim" else flood.get(key,false)))
			_published_fields[key] = control.button_pressed
	if replace_all: _sync_tow_targets()

func _field_edited(key: String, displayed: Variant) -> bool:
	return not _published_fields.has(key) or displayed != _published_fields[key]

func _target_current() -> bool:
	# Selection can change after a field was drawn but before the next refresh.
	var id := int(owner._first_boat())
	if id > 0 and id == _displayed_actor: return true
	if id > 0: _sync_fields()
	_message = "Vessel changed. Check the selected vessel before applying."
	return false

func apply_fields() -> void:
	if owner.wb.busy():
		_message = "Finish the current owner transaction before changing parameters."
		return
	if not _target_current(): return
	var rig: Variant = _rig()
	if rig == null:
		_message = "Select or place a Pixelboats vessel first."
		return
	var current: Dictionary = rig.pixelboat_state()
	var parameters: Dictionary = current.get("parameters",{})
	var values: Dictionary = {}
	# SpinBox display steps may round geometry-derived loading or a running
	# governor's demand. Applying an unrelated edit must retain those exact
	# runtime values, not replace them with the rounded display approximation.
	for key: String in fields:
		if _field_edited(key,fields[key].value): values[key] = fields[key].value
	if finite_power.button_pressed:
		if _field_edited("finite_power",true) or _field_edited("shaft_power",shaft_power.value):
			values.shaft_power = shaft_power.value
	elif _field_edited("finite_power",false) and parameters.has("shaft_power") and float(parameters.shaft_power)>0.0:
		values.shaft_power = 0.0
	if _field_edited("anchor_mode",anchor_mode.selected): values.anchor_mode = "physical" if anchor_mode.selected == 1 else "laboratory"
	if _field_edited("valve_mask",valve.selected): values.valve_mask = valve.selected
	if _field_edited("bilge",bilge.button_pressed): values.bilge = bilge.button_pressed
	if marine_enabled.button_pressed:
		var enable_machinery: bool = int(current.get("flood_settings",{}).get("version",1))<2
		for key: String in marine_fields:
			if enable_machinery or _field_edited(key,marine_fields[key].value): values[key] = marine_fields[key].value
		for key: String in marine_switches:
			if enable_machinery or _field_edited(key,marine_switches[key].button_pressed): values[key] = marine_switches[key].button_pressed
	_message = "Parameters applied to the selected vessel." if rig.set_pixelboat_parameters(values) else "The runtime refused these parameters; previous settings remain active."
	_sync_fields()

func _enable_marine_fields(active: bool) -> void:
	for control: SpinBox in marine_fields.values(): control.editable = active
	for control: CheckButton in marine_switches.values(): control.disabled = not active

func _sync_tow_targets() -> void:
	if not is_instance_valid(tow_target) or owner == null or owner.wb == null: return
	var previous: Dictionary = tow_targets[tow_target.selected] if tow_target.selected >= 0 and tow_target.selected < tow_targets.size() else {}
	tow_target.clear()
	tow_targets.clear()
	var session: Variant = owner.wb.host.physical_actor_session
	if session != null: tow_targets = session.pixelboat_tow_targets(owner._first_boat())
	for index: int in tow_targets.size():
		var target: Dictionary = tow_targets[index]
		tow_target.add_item(str(target.label))
		if target.get("instance_id") == previous.get("instance_id") and target.get("part") == previous.get("part"):
			tow_target.select(index)
	if tow_targets.is_empty(): tow_target.add_item("No other physical targets in this World")
	tow_target.disabled = tow_targets.is_empty()

func _tow_action(attach: bool) -> void:
	if owner == null or owner.wb.busy() or not _target_current(): return
	var session: Variant = owner.wb.host.physical_actor_session
	if session == null: return
	var source := int(owner._first_boat())
	var accepted := false
	if attach:
		if tow_target.selected < 0 or tow_target.selected >= tow_targets.size(): return
		var target: Dictionary = tow_targets[tow_target.selected]
		accepted = session.pixelboat_tow_attach(source,int(target.instance_id),int(target.part),int(session.epoch))
	else:
		accepted = session.pixelboat_tow_release(source,int(session.epoch))
	_message = ("Physical tow attached. Pilot with T / Z / Y; watch line tension." if attach else "Tow released; the original target remains in the World.") if accepted else "Attachment refused. Move closer to an eligible target, release any existing cable and refresh the target list."

func _hold_current_depth() -> void:
	var rig: Variant = _rig()
	if rig == null or owner.wb.busy() or not _target_current(): return
	var state: Dictionary = owner.wb.body_state(owner._first_boat())
	if not state.get("position") is Vector2: return
	var accepted: bool = rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":state.position.y,"emergency_blow":false,"bilge":false})
	_message = "Ballast controller requested for this vertical position, using real Water transfer." if accepted else "This vessel refused depth control."
	_sync_fields()

func _emergency_ascent() -> void:
	var rig: Variant = _rig()
	if rig == null or owner.wb.busy() or not _target_current(): return
	var accepted: bool = rig.set_pixelboat_parameters({"depth_hold":false,"emergency_blow":true,"tank_fill":0.0})
	_message = "Emergency tank emptying requested. Ascent requires buoyancy and accepting outlets." if accepted else "This vessel refused emergency emptying."
	_sync_fields()

func reset_defaults() -> void:
	if owner.wb.busy() or not _target_current(): return
	var rig: Variant = _rig()
	if rig == null: return
	var defaults: Dictionary = rig._definition.get("boat",Boat.boat_defaults()).duplicate(true)
	if rig.pixelboat_state().get("parameters",{}).has("shaft_power"):
		defaults.shaft_power = float(defaults.get("shaft_power",0.0))
	defaults.merge({"valve_mask":0,"bilge":false,"ingress_per_second":12.0,"bilge_per_second":18.0},true)
	if int(rig.pixelboat_state().get("flood_settings",{}).get("version",1))>=2:
		defaults.merge({"tank_fill":-1.0,"tank_trim":0.0,"tank_rate":24.0,"depth_hold":false,"level_trim":false,"emergency_blow":false},true)
	_message = "Vessel defaults restored." if rig.set_pixelboat_parameters(defaults) else "Defaults were refused by this runtime."
	_sync_fields()

func start_experiment() -> void:
	if _rig() == null or not _target_current() or not owner.pilot_boat(): return
	var session: Variant = owner.wb.host.physical_actor_session
	if session == null: return
	var item: Dictionary = Laboratory.PRESETS[preset.selected]
	if str(item.id)=="neutral_flotation":
		var state: Dictionary = _rig().pixelboat_state()
		if float(state.get("water_mass",0.0))>0.0 or bool(state.get("flood_settings",{}).get("depth_hold",false)) or bool(state.get("parameters",{}).get("level_trim",false)):
			_message = "Neutral flotation needs a dry unassisted start. Restore world start or empty the tanks and turn off Depth hold and Level trim first."
			return
	stop_experiment()
	if not laboratory.start(str(item.id),int(session.tick)):
		_message = "Experiment was refused."
		return
	experiment_actor = owner.wb.pilot_id()
	_history_sealed = false
	experiment_active = true
	experiment_action = BoatInput.from_state({})
	_last_experiment_tick = -1
	if owner.wb.host.paused: owner.wb.toggle_pause()
	_message = "Running "+str(item.label)+" against the actual vessel."

func _show_preset_help(index: int) -> void:
	if not is_instance_valid(preset_help) or index < 0 or index >= Laboratory.PRESETS.size(): return
	preset_help.text = str(Laboratory.PRESETS[index].get("help",""))
	preset.tooltip_text = preset_help.text

func pilot_changed() -> void:
	# Only piloted boats poll experimental_action(). Retire the schedule at
	# handoff, even if the player switches back before the next input poll.
	if not experiment_active or owner == null or owner.wb == null: return
	if owner.wb.pilot_id() != experiment_actor:
		stop_experiment()
		# Do not mix a completed experiment and another pilot's samples.
		_history_sealed = true
		_message = "Pilot changed. History frozen. Clear history or run a new experiment to restart."

func stop_experiment() -> void:
	var was_active := experiment_active
	experiment_active = false
	experiment_action.clear()
	laboratory.stop()
	_last_experiment_tick = -1
	# A handoff already revoked the outgoing lease. Never cancel its successor.
	if owner != null and owner.wb != null and owner.wb.host != null \
			and (not was_active or owner.wb.pilot_id() == experiment_actor):
		owner.wb.host.cancel_playable_course_input()
	if was_active:
		_sync_fields(false)
		_message = "Experiment stopped; held inputs released. Measurements remain available."

func experimental_action() -> Dictionary:
	if not experiment_active or owner == null or owner.wb == null: return {}
	var host: Control = owner.wb.host
	if owner.wb.pilot_id() != experiment_actor or host.simulation_worker.has_failed() or not host.pending_microscenario_apply.is_empty():
		stop_experiment()
		return {}
	# Selection and piloting are independent Workbench operations. Parameters
	# must not follow a new selection while input drives the previous hull.
	if owner._first_boat() != experiment_actor:
		stop_experiment()
		_message = "Experiment stopped after vessel selection changed."
		return {}
	if not host._actor_window_has_focus() and not (is_instance_valid(window) and window.visible and window.has_focus()):
		stop_experiment()
		_message = "Experiment stopped after application focus loss."
		return {}
	if host.paused: return {}
	var session: Variant = host.physical_actor_session
	if session == null: return {}
	var tick := int(session.tick)
	if tick != _last_experiment_tick:
		_last_experiment_tick = tick
		for command: Dictionary in laboratory.advance(tick):
			if command.has("parameters"):
				var rig: Variant = _rig()
				if rig == null or not rig.set_pixelboat_parameters(command.parameters):
					stop_experiment()
					_message = "Experiment stopped: a runtime parameter change was refused."
					return {}
			if command.has("input"): experiment_action.boat = BoatInput.normalized(command.input)
			if command.has("move"): experiment_action.move = command.move
			if command.has("trim"): experiment_action.trim = command.trim
		if not laboratory.is_running():
			stop_experiment()
			_message = "Experiment schedule completed. Measurements remain available."
			return {}
	return experiment_action.duplicate(true)

func record_completed_step(snapshot: CyberSimulationSnapshot) -> void:
	# Experiment sampling belongs to completed mechanics, not the slower UI
	# refresh. This hook never advances a body, commands Water or redraws panels.
	if not experiment_active or snapshot == null or owner == null or owner.wb == null: return
	if owner.wb.pilot_id() != experiment_actor: return
	var rig: Variant = _rig()
	var session: Variant = owner.wb.host.physical_actor_session
	if rig == null or session == null or owner._first_boat()!=experiment_actor: return
	var tick := int(session.tick)
	if tick==_last_observed_tick: return
	var body: RigidBody2D = rig._parts[0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var state: Dictionary = rig.pixelboat_state()
	state.position=pose.origin
	state.attitude=pose.get_rotation()
	state.linear_velocity=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	state.angular_velocity=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	state.hydro=rig._hydro_observation
	state.tow=session.pixelboat_tow_state(experiment_actor)
	state.tow_load=state.tow.get("load",0.0)
	state.vessel_model=str(rig._definition.id)
	state.depth=pose.origin.y-float(round(owner.wb.host.world_extent.y*0.58))
	state.external_water_quantity=int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",0))
	state.owned_water_quantity=0
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		state.owned_water_quantity+=int(row.get("flooding",{}).get("quantity",0))
	state.combined_water_quantity=state.external_water_quantity+state.owned_water_quantity
	for key: String in ["propulsor_speed","propulsive_power","shaft_power_limit","propulsion_power_scale"]:
		if rig._boat_state.has(key): state[key]=rig._boat_state[key]
	_last_observed_tick=tick
	laboratory.observe(state,{"physics_tick":tick,"native_tick":snapshot.tick_index,"physics_delta":session.bridge.fixed_delta(),
		"render_fps":Engine.get_frames_per_second(),"simulation_ms":snapshot.simulation_time_ms})

func refresh(_context: Dictionary) -> void:
	var rig: Variant = _rig()
	if rig == null or owner == null or owner.wb == null: return
	if is_instance_valid(window):
		if _displayed_actor != owner._first_boat(): _sync_fields()
		elif window.visible: _sync_fields(false)
	var host: Control = owner.wb.host
	if not is_instance_valid(overlay):
		overlay = Overlay.new()
		host.world_view.add_child(overlay)
		overlay.bind(owner.wb)
	var session: Variant = host.physical_actor_session
	if session == null: return
	var state: Dictionary = rig.pixelboat_state().duplicate(true)
	var native_tick := int(host.latest_snapshot.tick_index) if host.latest_snapshot != null else -1
	var physics_tick := int(session.tick)
	state.native_tick = native_tick
	state.tick = physics_tick
	state.external_water_quantity=int(host.latest_snapshot.lab_context.get("wave_flow",{}).get("water_quantity",0)) if host.latest_snapshot!=null else 0
	state.owned_water_quantity=0
	if host.latest_snapshot!=null:
		for row: Dictionary in host.latest_snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
			state.owned_water_quantity+=int(row.get("flooding",{}).get("quantity",0))
	state.combined_water_quantity=state.external_water_quantity+state.owned_water_quantity
	state.render_fps = Engine.get_frames_per_second()
	state.hydro = rig._hydro_observation.duplicate(true)
	state.tow = session.pixelboat_tow_state(owner._first_boat())
	state.tow_load = state.tow.get("load",0.0)
	state.vessel_model = str(owner.wb.actor(owner.wb.applied,owner._first_boat()).get("model",""))
	for key: String in ["throttle","wetness","propulsor_speed","propulsive_power","shaft_power_limit","propulsion_power_scale"]:
		if rig._boat_state.has(key): state[key]=rig._boat_state[key]
	state.depth = float(Vector2(state.get("position",Vector2.ZERO)).y)-float(round(host.world_extent.y*0.58))
	state.physics_delta = session.bridge.fixed_delta()
	var bodies: Array = session.bodies()
	state.body_count = bodies.size()
	var bridge: Variant = session.bridge
	var dynamic_shapes := 0
	for body: RigidBody2D in bodies: dynamic_shapes += PhysicsServer2D.body_get_shape_count(body.get_rid())
	state.collision_shapes = dynamic_shapes+bridge.hard_surface_shape_count()
	state.terrain_bodies = bridge._hard_surface_chunk_bodies.size()+(1 if bridge._hard_surface_body.is_valid() else 0)
	state.owned_bodies = int(state.body_count)+int(state.terrain_bodies)
	state.physics_ms = bridge.last_step_time_ms()
	state.collider_update_ms = bridge.last_hard_surface_build_time_ms()
	state.upload_ms = host.upload_time_ms
	state.cellular_ms = host.latest_snapshot.simulation_time_ms if host.latest_snapshot != null else null
	var publication: Dictionary = host.material_publication_status()
	state.submitted_bytes = publication.get("submitted_bytes")
	state.publication_mode = publication.get("mode",publication.get("requested_mode","unavailable"))
	var joints := 0
	var contacts := 0
	for actor_rig: Variant in session._rigs:
		joints += actor_rig.physical_joint_count()
		for body: RigidBody2D in actor_rig.bodies(): contacts += body.get_contact_count()
	state.joint_count = joints
	state.contact_count = contacts
	_last_report = state
	if not _history_sealed and physics_tick != _last_observed_tick:
		_last_observed_tick = physics_tick
		var sample_context := {}
		sample_context.physics_tick = physics_tick
		sample_context.native_tick = native_tick
		sample_context.physics_delta = state.physics_delta
		sample_context.render_fps = state.render_fps
		sample_context.simulation_ms = state.cellular_ms
		laboratory.observe(state,sample_context)
	if is_instance_valid(overlay): overlay.present(state,rig,owner.wb.body_state(owner._first_boat()))
	if not is_instance_valid(window) or not window.visible: return
	status.text = _message
	var lines: Array[String] = []
	for pair: Array in [["hull_mass","Hull + ballast + internal Water mass"],["attached_mass","Vessel assembly mass (attached bodies)"],["inertia","Loaded hull moment of inertia"],
			["center_of_mass","Loaded hull COM / world"],["effective_weight","Effective weight"],["gravity_multiplier","Weight multiplier"],
			["linear_velocity","Linear velocity"],["angular_velocity","Angular velocity"],["attitude","Attitude / radians"],
			["anchor_load","Anchor load"],["drogue_load","Drogue load"],["payload_count","Remaining payloads"],
			["tow_load","Tow-line tension"],["depth","Depth below launch waterline / cells"],["neutral_tank_fill","Estimated neutral Water fill"],
			["throttle","Actual throttle command"],["wetness","Propeller Water contact fraction"],
			["propulsor_speed","Stern velocity relative to Water"],["propulsive_power","Propulsive power in Water frame"],
			["shaft_power_limit","Available shaft power"],["propulsion_power_scale","Power-limited thrust fraction"],
			["water_mass","Internal water mass"],["body_count","Dynamic bodies"],["owned_bodies","Owned Rapier bodies including terrain"],
			["collision_shapes","Collision shapes"],["joint_count","Carrying joints"],
			["contact_count","Reported contacts"],["tick","Completed physical tick"],["native_tick","Native cellular tick"],
			["render_fps","Render FPS"],["physics_ms","Rapier step / ms"],["cellular_ms","Native cellular step / ms"],
			["collider_update_ms","Last collider maintenance / ms"],["upload_ms","CPU texture submission / ms"],
			["submitted_bytes","Last texture submission / bytes"],["publication_mode","Publication path"]]:
		lines.append(str(pair[1])+": "+_value(state.get(str(pair[0]))))
	var hydro_reading: Dictionary = state.get("hydro",{})
	lines.append("Wet-supported hull fraction: "+_value(hydro_reading.get("immersion")))
	lines.append("Displaced wet area / cells squared: "+_value(hydro_reading.get("wet_area")))
	for pair: Array in [["buoyancy_impulse","Hull hydrostatic force estimate"],["planing_impulse","Hull planing force estimate"],["resistance_impulse","Hull Water resistance estimate"]]:
		var measured: Variant = hydro_reading.get(str(pair[0]))
		lines.append(str(pair[1])+": "+_value(measured/float(state.physics_delta) if measured is Vector2 and float(state.physics_delta)>0.0 else null))
	lines.append("Hull force estimates exclude the additional Water resistance of attached gear and contact loads from other bodies.")
	var flotation: Dictionary = state.get("flotation",{})
	lines.append("Whole-assembly flotation: "+("current native samples" if bool(flotation.get("available",false)) else str(flotation.get("reason","unavailable"))))
	if bool(flotation.get("available",false)):
		for pair: Array in [["displaced_mass","Displaced Water mass / attached assembly"],
			["full_displacement_mass","Full displacement capacity / Water mass"],
			["buoyancy_force","Measured assembly hydrostatic force"],["resistance_force","Measured assembly Water resistance"],
			["full_buoyancy_reserve","Full-immersion lift minus current effective weight"],
			["required_submerged_fraction","Required submerged fraction / above 1 cannot float neutrally"],
			["hull_water_relative_velocity","Hull velocity relative to sampled Water"],
			["hull_mean_draft","Mean immersed hull depth / cells"],
			["hull_length","Measured hull length / cells"],["hull_depth","Measured hull depth / cells"],
			["fluid_gravity","Displaced-fluid gravity / unaffected by Pump"],["coupled_delta","Actual coupled interval / seconds"]]:
			var value: Variant = flotation.get(str(pair[0]))
			lines.append(str(pair[1])+": "+("%.6f" % float(value) if str(pair[0])=="coupled_delta" else _value(value)))
		if bool(flotation.get("overloaded",false)):
			lines.append("Current weight exceeds full displacement. Release Pump or reduce carried mass to recover flotation reserve.")
		lines.append("Mean immersed depth is wet hull area divided by hull length. It excludes equipment and is distinct from maximum keel depth on waves or the authored-waterline position reference.")
		lines.append("Assembly readings exclude terrain contact, tether forces and legacy overlap/parcel impulses.")
	var flood_reading: Dictionary = state.get("flooding",{})
	lines.append("Aft / fore compartment Water quanta: "+_value(flood_reading.get("compartment_quantities")))
	lines.append("Tank actual / requested fill: "+_value(flood_reading.get("tank_actual_fill"))+" / "+_value(flood_reading.get("tank_fill")))
	lines.append("Aft / fore breach severity: "+_value(flood_reading.get("breach_a"))+" / "+_value(flood_reading.get("breach_b")))
	lines.append("External / owned / combined Water quanta: "+_value(state.get("external_water_quantity"))+" / "+_value(state.get("owned_water_quantity"))+" / "+_value(state.get("combined_water_quantity")))
	var tow_reading: Dictionary = state.get("tow",{})
	lines.append("Tow state / length: "+_value(tow_reading.get("state"))+" / "+_value(tow_reading.get("length")))
	lines.append("Winch work / brake dissipation: "+_value(tow_reading.get("winch_work"))+" / "+_value(tow_reading.get("brake_work")))
	lines.append("Native hydromechanics receipt: "+JSON.stringify(state.get("hydro",{})))
	lines.append("Native flooding receipt: "+JSON.stringify(state.get("flooding",{})))
	lines.append("Physical tow: "+JSON.stringify(state.get("tow",{})))
	measurements.text = "\n".join(lines)
	var history: Array = laboratory.snapshot().get("history",[])
	var vertical_field: Array=PLOT_FIELDS[vertical_selection.selected]
	var load_field: Array=PLOT_FIELDS[load_selection.selected]
	vertical_plot.present(history,str(vertical_field[0]),str(vertical_field[1]))
	load_plot.present(history,str(load_field[0]),str(load_field[1]))

func _value(value: Variant) -> String:
	if value == null: return "unavailable"
	if value is float: return "%.3f" % value
	return str(value)

func _overlay_option(enabled: bool,key: String) -> void:
	if is_instance_valid(overlay):
		overlay.options[key] = enabled
		overlay.queue_redraw()

func new_session() -> void:
	stop_experiment()
	laboratory = Laboratory.new()
	_history_sealed = false
	_last_observed_tick = -1
	_message = "Measurement history cleared for a new explicit session."

func export_session() -> void:
	var folder := "user://pixelboats/experiments"
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK and error != ERR_ALREADY_EXISTS:
		_message = "Could not create experiment output folder."
		return
	var timestamp := Time.get_datetime_string_from_system().replace(":","-")
	var path := folder+"/session-"+timestamp+"-"+str(Time.get_ticks_msec())+".csv"
	var exported := laboratory.export_csv(path)
	_message = "Experiment exported." if exported else "Experiment export failed."
	if exported: preload("res://scripts/export_path_actions.gd").show_for(status,path)
