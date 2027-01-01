extends RefCounted

# One Water control surface for the ordinary Shared Workbench. This owns only
# presentation: existing solver, spray, equipment and policy objects are moved
# into its tabs without creating a second native owner or changing their APIs.
# Kept non-modal so Water can be tuned while the user sees and edits the canvas.

var window: Window
var tabs: TabContainer
var pages: Dictionary = {}
var _workbench: Control
var persistence_note: Label
# The Character page is for watching Water while it changes, so the window gives up its
# general text there and lies along the lower edge of the canvas.
const FULL := Vector2i(1120,730)
const SLIM := Vector2i(1180,282)
var _general: Array[Control] = []
var _slim := false

# Setup v2 stores the applied material policy, not this session's construction
# controls. Keep the same boundary visible in the Lab and ordinary Save/Load.
const AUTHORED_WATER_SCOPE := "Water scope: authored saves store the applied material law (including PF gas on/off), rule radius and starting normalization. Wave/tuning/spill, native workers, PF 2048/Fast PF gas/bulk/pour/inertia, Ballistic Water/Face release/IN signed/Fine cores and live spray are session-only; reapply after reopening. FreeMass files use this session's Wave selection."

const GROUPS := [
	["solvers","Solvers & scenes","Choose a Water law, a repeatable authored scene and the native pool size. A request is not active until native acknowledges Apply."],
	["wave","Wave tuning","Experimental FreeMass-carried Wave Flow. Tune the 18 native parameters plus Body push (how hard Water presses actors); presets stage values. Waterwall spill (bottom of this tab) is a separate switch for exposed faces and waterfalls. The active World is reported below."],
	["transport","Transport & spray","Ballistic Water, inertial motion, face release, gas and fine scheduling are law-specific. Spray and jets are separate live effects."],
	["equipment","Equipment","Operate valves, drains and nozzles, or create a reusable equipment start. These devices are saved with the authored canvas."],
	["advanced","Advanced policy","Per-material liquid assignments, normalization and comparison policy. These are construction requests, not a second simulation."],
	["character","Character",""],
]

func build(workbench: Control) -> void:
	_workbench = workbench
	window = Window.new()
	window.title = "CyberSand / Water Lab"
	window.size = Vector2i(1120,730)
	window.min_size = Vector2i(740,470)
	window.transient = true
	window.exclusive = false
	# Embedded-capable like the former Wave dialogs; suitable for headless
	# qualification and physical Windows with the same Workbench owner.
	window.force_native = false
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.theme = workbench.theme
	window.hide()
	workbench.add_child(window)
	window.close_requested.connect(window.hide)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	window.add_child(margin)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation",8)
	margin.add_child(root)

	var heading := Label.new()
	heading.text = "WATER LAB"
	heading.add_theme_font_size_override("font_size",19)
	root.add_child(heading)
	var guidance := Label.new()
	guidance.text = "One place for Water solvers, authored experiments, Wave tuning, transport and apparatus. Nothing changes natively until acknowledged."
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(guidance)

	tabs = TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	pages["tabs"] = tabs
	for group: Array in GROUPS:
		var scroll := ScrollContainer.new()
		scroll.name = str(group[1])
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tabs.add_child(scroll)
		var inset := MarginContainer.new()
		inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side: String in ["left","right","top","bottom"]:
			inset.add_theme_constant_override("margin_"+side,8)
		scroll.add_child(inset)
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation",8)
		inset.add_child(body)
		if str(group[2]).is_empty():
			pages[str(group[0])] = body
			continue
		var explanation := Label.new()
		explanation.text = str(group[2])
		explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(explanation)
		pages[str(group[0])] = body

	var separator := HSeparator.new()
	root.add_child(separator)
	# Native readback lives outside the tabs; users can always distinguish
	# STAGED/REFUSED/APPLIED while editing in any section of the Water Lab.
	var status := VBoxContainer.new()
	root.add_child(status)
	pages["status"] = status
	_general = [heading,guidance,separator,status]

	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",10)
	root.add_child(actions)
	_button(actions,"Apply solver / tuning",func() -> void: workbench.water_spray._apply_wave())
	_button(actions,"Restore native Wave values",func() -> void: workbench.water_spray._revert_wave())
	_button(actions,"Close Water Lab",window.hide)
	persistence_note = Label.new()
	persistence_note.name = "PersistenceScope"
	persistence_note.text = "Apply may rebuild the native World. Comparison Load replaces the authored canvas; save it first. Wave reconfiguration resets face momentum.\n" + AUTHORED_WATER_SCOPE
	persistence_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(persistence_note)
	_general.append_array([actions,persistence_note])
	tabs.tab_changed.connect(func(_tab: int) -> void: _fit())

func _button(parent: Control, label: String, action: Callable) -> Button:
	var control := Button.new()
	control.text = label
	control.focus_mode = Control.FOCUS_NONE
	control.pressed.connect(func() -> void:
		if _workbench != null: _workbench._commit_field(control.get_viewport())
		action.call())
	parent.add_child(control)
	return control

func select_tab(index: int) -> void:
	if tabs != null:
		tabs.current_tab = clampi(index,0,tabs.get_tab_count()-1)

func open() -> void:
	if window == null: return
	if _workbench != null: _workbench._cancel()
	window.popup_centered_clamped(FULL,0.92)
	_slim = false
	_fit()

func on_character() -> bool:
	return tabs != null and tabs.get_current_tab_control() != null and tabs.get_current_tab_control().name == "Character"

func _fit() -> void:
	for control: Control in _general: control.visible = not on_character()
	if window == null or not window.visible or _slim == on_character(): return
	_slim = on_character()
	var room := Vector2i(_workbench.get_viewport().get_visible_rect().size)
	window.min_size = Vector2i(740,200) if _slim else Vector2i(740,470)
	window.size = (SLIM if _slim else FULL).min(Vector2i(Vector2(room)*(0.98 if _slim else 0.92)))
	window.position = Vector2i((room.x-window.size.x)/2,room.y-window.size.y-8 if _slim else (room.y-window.size.y)/2)
