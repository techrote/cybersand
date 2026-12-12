extends RefCounted
const Settings = preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
const Shared = Settings.Shared

var host: Control
var window: Window
var _profile: OptionButton
var _gas: CheckButton
var _status: Label
var _metrics: Label
var _readback: CodeEdit
var _fields: Dictionary = {}
var _switches: Dictionary = {}
var _actual: Dictionary = {}
var _request: Dictionary = {}
var _confirmation: ConfirmationDialog
var _pending: Dictionary = {}
var _clock: float = 0.0
var _frame_ms: float = 0.0

func build(owner: Control) -> void:
	host=owner
	window=Window.new()
	window.title="PixelTanks · Water and simulation"
	window.size=Vector2i(1060,760)
	window.transient=true
	window.visible=false
	window.close_requested.connect(func() -> void: window.hide())
	window.window_input.connect(func(event: InputEvent) -> void:
		var navigation: Node=host.get_node_or_null("/root/FeatureNavigation")
		if navigation!=null: navigation.handle_navigation_input(event,window))
	host.add_child(window)
	var box:=VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(box)
	_label(box,"Stage a Water profile, then rebuild this tank environment. The vehicle and original map remain selected.",15)
	var row:=HFlowContainer.new()
	box.add_child(row)
	_profile=OptionButton.new()
	for spec: Array in Shared.WATER_PROFILES: _profile.add_item(str(spec[0]))
	_profile.item_selected.connect(stage_profile)
	row.add_child(_profile)
	_button(row,"Apply / rebuild current environment",request_apply)
	_button(row,"Save current continuation",func() -> void: host._save(); _status.text=host._message)
	_button(row,"Play / pause",func() -> void: host._toggle_pause())
	_button(row,"Step",func() -> void: host._single_step())
	_button(row,"Close",func() -> void: window.hide())
	_status=_label(box,"Staged values do not alter the running World. Apply replaces terrain edits, cargo and vehicle poses; save first if needed.",13)
	_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var tabs:=TabContainer.new()
	tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	var general: VBoxContainer=_page(tabs,"Solver and PressureFlow")
	_label(general,"PressureFlow options apply to PF profiles. Gas controls preserve the native policy envelope.",14)
	_gas=CheckButton.new()
	_gas.text="PressureFlow gas / sealed compartments"
	general.add_child(_gas)
	for spec: Array in Settings.GENERAL_SWITCHES+Settings.PF_SWITCHES: _add_switch(general,spec)
	for spec: Array in Settings.PF_SPINS+Settings.FACE_SPINS: _add_field(general,spec)
	var wave: VBoxContainer=_page(tabs,"Wave Flow")
	var presets:=OptionButton.new()
	for spec: Dictionary in Shared.WAVE_PRESETS: presets.add_item(str(spec.label))
	presets.item_selected.connect(_wave_preset)
	wave.add_child(presets)
	for spec: Array in Shared.WAVE_SPINS: _add_field(wave,spec)
	var spill: VBoxContainer=_page(tabs,"Waterwall spill")
	for spec: Array in Shared.SPILL_SWITCHES: _add_switch(spill,spec)
	for spec: Array in Shared.SPILL_SPINS: _add_field(spill,spec)
	var applied: VBoxContainer=_page(tabs,"Applied native settings")
	_label(applied,"Read directly from the active native World. Requested values are shown beside each field.",14)
	_readback=CodeEdit.new()
	_readback.editable=false
	_readback.custom_minimum_size.y=460
	_readback.size_flags_vertical=Control.SIZE_EXPAND_FILL
	applied.add_child(_readback)
	_metrics=_label(box,"Awaiting completed simulation steps.",13)
	_metrics.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_confirmation=ConfirmationDialog.new()
	_confirmation.title="Rebuild current tank environment"
	_confirmation.confirmed.connect(_confirm_apply)
	window.add_child(_confirmation)
	stage_profile(0)

func _page(parent: TabContainer, caption: String) -> VBoxContainer:
	var scroll:=ScrollContainer.new()
	scroll.name=caption
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var box:=VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box

func _label(parent: Node, caption: String, size: int) -> Label:
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",size)
	parent.add_child(label)
	return label

func _button(parent: Node, caption: String, action: Callable) -> void:
	var button:=Button.new()
	button.text=caption
	button.pressed.connect(action)
	parent.add_child(button)

func _add_switch(parent: Control, spec: Array) -> void:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	var control:=CheckButton.new()
	control.text=str(spec[1])
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_switches[spec[0]]=control
	_actual[spec[0]]=_label(row,"native —",12)
	control.toggled.connect(func(enabled: bool) -> void: _switch_changed(str(spec[0]),enabled))

func _switch_changed(key: String, enabled: bool) -> void:
	# Keep the same dependent spill controls as the cumulative Water Lab.
	# Disabling spill must not leave an invisible parcel request behind.
	if key=="workbench_wave_spill" and not enabled:
		for dependent: String in ["workbench_wave_spill_parcels","workbench_wave_spill_full_face"]:
			_switches[dependent].set_pressed_no_signal(false)
	if key=="workbench_wave_spill_parcels" and enabled:
		_switches.workbench_wave_spill.set_pressed_no_signal(true)
		_switches.workbench_ballistic.set_pressed_no_signal(true)
	_update_enabled()

func _add_field(parent: Control, spec: Array) -> void:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	var label:=_label(row,str(spec[1]),14)
	label.custom_minimum_size.x=220
	var control:=SpinBox.new()
	control.min_value=float(spec[2])
	control.max_value=float(spec[3])
	control.step=float(spec[4])
	control.value=float(spec[5])
	control.custom_minimum_size.x=110
	row.add_child(control)
	_fields[spec[0]]=control
	_actual[spec[0]]=_label(row,"native —",12)
	if spec.size()>6 and spec[6] is String: control.tooltip_text=str(spec[6])

func stage_profile(index: int) -> void:
	var candidate: Dictionary=Settings.profile(index)
	if candidate.is_empty(): return
	if not _request.is_empty():
		# Transport profiles do not erase the owner's independent gas and
		# scheduling choices; worker count remains on the current scenario.
		var previous: Dictionary=requested()
		candidate.gas=bool(previous.get("gas",false))
		for key: String in ["workbench_fine_cores","pressure_gas_compartment_capacity",
			"pressure_gas_cadence","pressure_gas_atmosphere_recheck","pressure_gas_atmosphere_cells"]:
			if previous.options.has(key): candidate.options[key]=previous.options[key]
	_request=candidate
	_profile.select(index)
	_sync_requested()
	_status.text=str(Shared.WATER_PROFILES[index][0])+" staged. Apply rebuilds the current original environment; the live World is unchanged."

func _sync_requested() -> void:
	var options: Dictionary=_request.get("options",{})
	for spec: Array in Settings.PF_SPINS+Settings.FACE_SPINS+Shared.WAVE_SPINS+Shared.SPILL_SPINS:
		_fields[spec[0]].set_value_no_signal(float(options.get(spec[0],spec[5])))
	for key: String in _switches: _switches[key].set_pressed_no_signal(bool(options.get(key,false)))
	_gas.set_pressed_no_signal(bool(_request.get("gas",false)))
	_update_enabled()

func _update_enabled() -> void:
	if _request.is_empty(): return
	var wave: bool=bool(_request.options.get("workbench_wave_flow",false))
	var pressure: bool=not wave and int(_request.profile)!=0
	var spill: bool=wave and bool(_switches.workbench_wave_spill.button_pressed)
	var face: bool=bool(_switches.workbench_ballistic.button_pressed) and bool(_switches.workbench_face_release.button_pressed)
	_gas.disabled=not pressure
	for spec: Array in Settings.PF_SWITCHES: _switches[spec[0]].disabled=not pressure
	for spec: Array in Settings.PF_SPINS: _fields[spec[0]].editable=pressure
	for spec: Array in Settings.FACE_SPINS: _fields[spec[0]].editable=face
	for spec: Array in Shared.WAVE_SPINS: _fields[spec[0]].editable=wave
	for spec: Array in Shared.SPILL_SWITCHES: _switches[spec[0]].disabled=not wave
	for spec: Array in Shared.SPILL_SPINS: _fields[spec[0]].editable=spill

func _wave_preset(index: int) -> void:
	if _request.is_empty() or not bool(_request.options.get("workbench_wave_flow",false)): return
	if index<0 or index>=Shared.WAVE_PRESETS.size(): return
	var values: Dictionary={}
	for spec: Array in Shared.WAVE_SPINS: values[spec[0]]=int(spec[5])
	var preset: Dictionary=Shared.WAVE_PRESETS[index]
	if bool(preset.get("gameplay",false)):
		var gameplay: Dictionary=Settings.profile(5).options
		for key: String in values: values[key]=gameplay.get(key,values[key])
	else: values.merge(preset.get("values",{}),true)
	for key: String in values: _fields[key].set_value_no_signal(int(values[key]))
	_status.text="Wave tuning staged; Apply rebuilds the current environment."

func requested() -> Dictionary:
	var result: Dictionary=_request.duplicate(true)
	if result.is_empty(): return Settings.profile(0)
	var options: Dictionary=result.options
	var wave: bool=bool(options.get("workbench_wave_flow",false))
	var pressure: bool=not wave and int(result.profile)!=0
	for spec: Array in Settings.GENERAL_SWITCHES: options[spec[0]]=bool(_switches[spec[0]].button_pressed)
	if pressure:
		result.gas=_gas.button_pressed
		for spec: Array in Settings.PF_SWITCHES: options[spec[0]]=bool(_switches[spec[0]].button_pressed)
		for spec: Array in Settings.PF_SPINS: options[spec[0]]=int(_fields[spec[0]].value)
	if bool(options.get("workbench_ballistic",false)) and bool(options.get("workbench_face_release",false)):
		for spec: Array in Settings.FACE_SPINS: options[spec[0]]=int(_fields[spec[0]].value)
	else:
		for spec: Array in Settings.FACE_SPINS: options.erase(spec[0])
	if wave:
		for spec: Array in Shared.WAVE_SPINS: options[spec[0]]=int(_fields[spec[0]].value)
		for spec: Array in Shared.SPILL_SWITCHES: options[spec[0]]=bool(_switches[spec[0]].button_pressed)
		if bool(options.get("workbench_wave_spill",false)):
			for spec: Array in Shared.SPILL_SPINS: options[spec[0]]=int(_fields[spec[0]].value)
		else:
			for spec: Array in Shared.SPILL_SPINS: options.erase(spec[0])
	return result

func open() -> void:
	if host.runtime==null or not host.runtime.active(): return
	host.runtime.clear_actions()
	host._rearm=true
	window.popup_centered_clamped(Vector2i(1060,760),0.95)
	_clock=1.0
	refresh(0.0)

func visible() -> bool:
	return is_instance_valid(window) and window.visible

func request_apply() -> void:
	if host.runtime==null or not host.runtime.active(): return
	host.runtime.set_paused(true)
	host._rearm=true
	_pending={"world":host.runtime.world.get_instance_id(),"settings":requested()}
	_confirmation.dialog_text="Rebuild %s with the staged Water settings?\nTerrain edits, cargo, fleet additions and current poses will be replaced by this original scenario. The current vehicle definition remains selected.\nUse Save current continuation first if needed. PixelTanks Wave continuation is not admitted in this development baseline." % str(host.runtime.environment.title)
	_confirmation.popup_centered_clamped(Vector2i(700,230),0.95)

func _confirm_apply() -> void:
	var pending: Dictionary=_pending.duplicate(true)
	_pending.clear()
	if pending.is_empty(): return
	if host.runtime==null or host.runtime.world==null or host.runtime.world.get_instance_id()!=int(pending.world):
		_status.text="The World changed while confirmation was open. Review and request Apply again."
		return
	if host._rebuild_water(pending.settings):
		_request=pending.settings.duplicate(true)
		_status.text="Applied to a fresh paused "+str(host.runtime.environment.title)+". Inspect the native values below; Play resumes simulation."
	else: _status.text=host.runtime.last_error
	_clock=1.0
	refresh(0.0)

func sync_runtime() -> void:
	if host.runtime==null or not host.runtime.active(): return
	_request=host.runtime.config.get("water",Settings.profile(0)).duplicate(true)
	_profile.select(int(_request.get("profile",0)))
	_sync_requested()

func refresh(delta: float) -> void:
	if delta>0: _frame_ms=delta*1000.0
	if not visible() or host.runtime==null or not host.runtime.active(): return
	_clock+=delta
	if _clock<0.25: return
	_clock=0.0
	var native: Dictionary=Settings.applied(host.runtime.world)
	var wave: Dictionary=native.get("wave",{})
	var construction: Dictionary=wave.get("construction_options",{})
	for spec: Array in Shared.WAVE_SPINS:
		var key: String=str(spec[0]).trim_prefix("workbench_wave_")
		var value: Variant=wave.get("substeps") if key=="substeps" else wave.get("parameters",{}).get(key)
		_actual[spec[0]].text="native "+str(value)
	for spec: Array in Shared.SPILL_SWITCHES: _actual[spec[0]].text="native "+str(wave.get("spill",{}).get(spec[2]))
	for spec: Array in Shared.SPILL_SPINS: _actual[spec[0]].text="native "+str(wave.get("spill",{}).get(spec[6]))
	for spec: Array in Settings.GENERAL_SWITCHES+Settings.PF_SWITCHES+Settings.PF_SPINS+Settings.FACE_SPINS:
		_actual[spec[0]].text="native "+str(construction.get(spec[0]))
	_readback.text=JSON.stringify(native,"\t")
	var state: Dictionary=host.runtime.observation()
	_metrics.text="Rendered %.1f FPS · frame %.2f ms · native %d ticks / %.1f ticks/s · coupled %.1f steps/s\nNative %.2f ms · Rapier %.2f ms · coupled %.2f ms · workers %d. %s" % [
		Engine.get_frames_per_second(),_frame_ms,int(state.native_tick),float(state.native_ticks_per_second),
		float(state.semantic_steps_per_second),float(state.native_ms),float(state.physics_ms),
		float(state.step_ms),int(native.workers),
		"PixelTanks Wave continuation is not admitted; Save refuses visibly." if bool(wave.get("enabled",false)) else "Continuation uses the original native save/reopen route."]
