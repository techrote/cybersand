extends PopupPanel

## Compact control for the opt-in relief and local light. Every slider changes the live picture at once.
## Nothing here touches the World, a save or the Compatibility renderer.
const FILE := "user://workbench/lighting.json"
const NIGHT := {"on":true,"relief":1.0,"light":1.0,"shadow":0.8,"ambient":0.6,"mirror":0.8,"foliage":0.8,"surface":1.0,"lamps":1.0,"torch":0.0}
const ROWS := [["relief","Relief",1.6,"Grooves, seams and rounded edges on built surfaces"],["light","Lamp light",1.6,"Fire, lava, neon and lit lamps light what is near them"],
	["shadow","Shadows",1.0,"Solid cells block that light"],["ambient","Daylight",1.0,"Lower it for night: the lamps do the rest"],
	["mirror","Water mirror",1.0,"Calm liquid reflects what stands above it"],["foliage","Foliage",1.0,"Light through leaves, slow gusts and a faint night glow"],
	["surface","Texture",1.5,"Each material's own surface: bark, leaves, cast metal, stains, rubbed edges, contact shadow"],
	["lamps","Machine lamps",1.6,"Headlamps, engine glow and charge light carried by the machines"],
	["torch","Torch at cursor",1.5,"A warm light that follows the mouse"]]
const MACHINES := {"painted":true,"contact":true,"names":false}      # work without Vulkan too
var wb: Control
var values: Dictionary = NIGHT.merged(MACHINES)
var _on := CheckButton.new()
var _state := Label.new()
var _painted := CheckButton.new()
var _contact := CheckButton.new()
var _names := CheckButton.new()
var _sliders := {}
var notice: HBoxContainer

func mount(bench: Control) -> void:
	wb = bench
	# A saved choice wins. Explicit fallback launches keep their plain path.
	var asked: bool = "--lighting" in OS.get_cmdline_user_args() or wb._default_desk
	asked = asked or (OS.get_name() in ["Windows","Linux","macOS"] and RenderingServer.get_current_rendering_driver_name() == "vulkan")
	values.on = asked
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary: take(saved)
	var box := VBoxContainer.new()
	add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_on.text = "Relief and local light"
	_on.toggled.connect(func(on: bool) -> void: change("on",on))
	top.add_child(_on)
	var reset := Button.new()
	reset.text = "Night defaults"
	reset.pressed.connect(func() -> void:
		var on: bool = values.on
		values.merge(NIGHT,true)
		values.on = on
		apply())
	top.add_child(reset)
	for row: Array in ROWS:
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size.x = 120
		line.add_child(label)
		var slider := HSlider.new()
		slider.max_value = row[2]
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(190,20)
		slider.tooltip_text = row[3]
		slider.value_changed.connect(func(v: float) -> void: change(row[0],v))
		line.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 36
		line.add_child(figure)
		_sliders[row[0]] = [slider,figure]
		box.add_child(line)
	var machines := HFlowContainer.new()
	box.add_child(machines)
	for row: Array in [[_painted,"Painted machines","Off shows the bare collider shapes","painted"],[_contact,"Contact shadows","Dark where a machine meets the ground, and a landing mark below it","contact"],[_names,"Names in play","Name tags always show while paused. This keeps them on while playing","names"]]:
		row[0].text = row[1]
		row[0].tooltip_text = row[2]
		row[0].toggled.connect(func(on: bool) -> void: change(row[3],on))
		machines.add_child(row[0])
	_state.add_theme_font_size_override("font_size",12)
	box.add_child(_state)
	wb.add_child(self)
	apply(false)
	# Godot changes driver by itself when Vulkan is missing. Say which one is running and what that means.
	var driver := RenderingServer.get_current_rendering_driver_name()
	if asked and not CyberMaterialRelief.available().is_empty():
		_fallback_notice("No Vulkan here, so lighting is off. This is the plain %s picture." % driver)
	elif asked and driver != "vulkan":
		_fallback_notice("No Vulkan here. Lighting runs on %s instead and may look or perform differently." % driver)

# Stays until dismissed: the status line is replaced by the next action.
func _fallback_notice(text: String) -> void:
	notice = HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_child(label)
	var dismiss := Button.new()
	dismiss.text = "Dismiss"
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.pressed.connect(notice.hide)
	notice.add_child(dismiss)
	wb.add_child(notice)

# From a file: what is not a known switch or a strength within reach is left as it was.
func take(look: Dictionary) -> void:
	for key: String in ["on"]+MACHINES.keys(): if look.get(key) is bool: values[key] = look[key]
	for key: String in NIGHT: if key != "on" and look.get(key) is float and is_finite(look[key]): values[key] = clampf(look[key],0.0,1.6)

func change(key: String, value: Variant) -> void:
	if values.get(key) == value: return
	values[key] = value
	apply()

# A map may ask for its own light. It is used only while the user has the pass switched on.
func suggest(look: Dictionary) -> void:
	for key: String in NIGHT:
		if key != "on" and look.has(key): values[key] = float(look[key])
	apply(false)

func apply(keep: bool = true) -> void:
	var wanted: Dictionary = values.duplicate() if values.on else {}
	for key: String in ["on"]+MACHINES.keys(): wanted.erase(key)
	var overlay: Control = wb.host.physical_actor_overlay
	if overlay != null: overlay.show_machines(values.painted,values.contact)
	_painted.set_pressed_no_signal(values.painted)
	_contact.set_pressed_no_signal(values.contact)
	_names.set_pressed_no_signal(values.names)
	var reason: String = wb.host.set_material_relief(wanted)
	_on.set_pressed_no_signal(values.on and reason.is_empty())
	for key: String in _sliders:
		_sliders[key][0].set_value_no_signal(values[key])
		_sliders[key][1].text = "%.2f" % values[key]
	_state.text = reason if not reason.is_empty() else "Running on %s." % RenderingServer.get_video_adapter_name() if values.on else "Off. The ordinary picture is unchanged."
	if not values.on and not CyberMaterialRelief.available().is_empty(): _state.text = CyberMaterialRelief.available()
	if not keep: return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILE.get_base_dir()))
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(values))

func open() -> bool:
	popup_centered(Vector2i(400,398))
	return true
