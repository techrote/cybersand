extends Control

## The whole World breaks. One switch, for any map: what is drawn stands, carries its
## load, and gives where it is weakest once something is taken away or added.
##
## It hands the World to Structures with the Collapse Theatre's own preset and turns on
## general strength. The wish stays on between maps until it is switched off, because a
## World is always made anew: opening, restarting or restoring one wakes it again.
const Setup = preload("res://scripts/workbench_setup.gd")
const META := &"cybersand_breakable"
const TINT := Color("ff8a4c")
const PIECES := 128        # Loose pieces at once. The theatre's one tower does with 48.
const GROWTH_EVERY := 6
const TRIES := 60
const TOOLS := ["Click blasts","Click cuts","Click paints"]

var wb: Control
var wanted := false
var awake := false         # This World is live, with strength on.
var back_walls := true     # The layers drawn behind Play go down with it, as the map has it in STRATA.
var growth_clings := true  # Plants hang on where they grew; else they fall with what bore them.
var radius := 14
var tool := 0
var _kept_tool := false
var _tool_choice: OptionButton
var blasts := 0
var _tries := 0
var _next := 0
var _resume := false
var _waking := false
var _letting_go := false   # Switched off on the way; what was playing plays on.
var _told := false
var _pieces_before := 0    # How many loose pieces Structures was set to, for whoever starts it by hand.
var _button: CheckButton
var _bar: PanelContainer
var _status: Label
var _shown := []
var _supports: Control
var _inspect: Button


func mount(bench: Control) -> void:
	wb = bench
	name = "BreakableWorld"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 44
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("world.breakable","Breakable world","Everything solid carries its load and can break, on any map. Again to switch off.",func() -> bool: return want(not wanted))
	var tree: SceneTree = wb.get_tree()
	if "--breakable" in OS.get_cmdline_user_args() and not tree.has_meta(META): tree.set_meta(META,true)
	wanted = bool(tree.get_meta(META,false))


## Asks for it, or lets go of it. Off restores the map as it was drawn.
func want(on: bool) -> bool:
	if on and OS.has_feature("web") and not CyberWebCapabilities.physics().ok:
		return wb.refuse("Breakable requires Rapier2D. "+str(CyberWebCapabilities.physics().reason))
	wanted = on
	wb.get_tree().set_meta(META,on)
	_tries = 0
	_told = false
	if on: return true
	# It may be let go of while it is still on its way: before Structures has the World, when
	# it must not get it any more, or just after, when the World goes back like any other.
	var on_its_way := _waking
	_waking = false
	if (awake or on_its_way) and wb.host.workbench_mechanical_active(): return again(on_its_way and _resume)
	awake = false
	if on_its_way: _give_back()
	return true


## The same map as drawn. What was playing plays on from there.
func again(play: bool = false) -> bool:
	return wb.restore_structures_start(play or not wb.host.paused)


# What the bar is set to, for the Main that a restart makes anew.
func choices() -> Dictionary:
	return {"tool":tool,"radius":radius,"back_walls":back_walls,"growth_clings":growth_clings}


func choose(kept: Dictionary) -> void:
	for key: String in choices(): if kept.has(key): set(key,kept[key])
	_kept_tool = kept.has("tool")


func editor_selected() -> void:
	if not awake or not wb.applied.has("deckwalker"): return
	tool = 2
	if is_instance_valid(_tool_choice): _tool_choice.select(tool)


# Structures as it was before it was asked, and the game as it was before it was paused for it.
func _give_back() -> void:
	if ctl() != null and ctl().cancel_enable() and _pieces_before > 0: ctl().set_body_capacity(_pieces_before)
	_pieces_before = 0
	_letting_go = _resume


# The World this one replaced was playing.
func play_on() -> void:
	_letting_go = true


func ctl() -> Node:
	return wb.host.workbench_mechanics


# The theatre and the demolition jobs run Structures their own way.
func _busy_elsewhere() -> bool:
	return [wb.theatre,wb.demolition].any(func(owner_: Variant) -> bool: return is_instance_valid(owner_) and owner_.running())


func _process(_delta: float) -> void:
	if wb == null or wb.applied.is_empty(): return
	awake = awake and ctl() != null and ctl().active()
	if wanted and not awake and not _busy_elsewhere() and _tries < TRIES: _wake()
	elif _letting_go and not wanted and not wb.busy(): # Once the step that was under way is done.
		_letting_go = false
		if wb.host.paused: wb.toggle_pause()
	_dress()


func _wake() -> void:
	if wb.busy() or wb.presenting or Time.get_ticks_msec() < _next: return
	if wb._mechanical_owner_retired(): return
	if ctl() != null and ctl().owns_world():
		if ctl().active() and _waking: _ready_now()
		elif ctl().active() and not _told:
			_told = true
			wb.message = "Structures already runs in this World. Restore the start to make it breakable from there."
		return
	if not _waking:
		_waking = true
		_resume = not wb.host.paused or _letting_go
		_letting_go = false
	if not wb.host.paused:
		wb.toggle_pause()
		return
	if not wb.applied.get("actors",[]).is_empty() and wb.host.physical_actor_session == null: return
	wb.host.prepare_workbench_mechanics()
	if ctl()._enable_pending: return
	_next = Time.get_ticks_msec()+80
	_tries += 1
	if _pieces_before == 0: _pieces_before = ctl().body_capacity
	ctl().set_body_capacity(PIECES)
	ctl().drawing_stands = true
	ctl().falls = true
	ctl().enable_from_drive()
	if ctl().active(): _ready_now()
	elif _tries >= TRIES:
		var why := str(wb.message)
		want(false) # A switch that shows on and does nothing would be a lie.
		wb.message = "This map could not be made breakable: "+why


func _ready_now() -> void:
	_waking = false
	# Keep explicit Test copy / Again choices. Opening a fresh Deckwalker
	# start leaves ordinary PAINT and placement gestures with the editor.
	if not _kept_tool and wb.applied.has("deckwalker"): tool = 2
	ctl().use_collapse()
	var world: Object = ctl().material._world
	if growth_clings: world.set_growth_anchor(Setup.extent_of(wb.applied),world.get_cells())
	else: world.set_growth_anchor(Vector2i.ZERO,PackedByteArray())
	world.set_growth_fall(GROWTH_EVERY)
	awake = ctl().set_strength(true)
	ctl().back_walls(awake and back_walls)
	ctl().spectated = wb.pilot_id() <= 0
	ctl().overlap_alone = wb.pilot_id() <= 0
	ctl()._overlay.layer.warm()
	wb.message = "Breakable: everything solid carries its load now." if awake else "Structures is on, but this library has no general strength."
	if _resume and wb.host.paused: wb.toggle_pause()


# ---- tools

## Breaks everything solid within `radius` of a point to rubble.
func blast(at: Vector2i) -> bool:
	if not awake: return false
	var cells: Array[Vector2i] = []
	var size := Setup.extent_of(wb.applied)
	for y: int in range(maxi(0,at.y-radius),mini(size.y,at.y+radius+1)):
		for x: int in range(maxi(0,at.x-radius),mini(size.x,at.x+radius+1)):
			if Vector2(x,y).distance_squared_to(Vector2(at)) <= float(radius*radius): cells.append(Vector2i(x,y))
	var done: Dictionary = ctl().blast(at,radius,cells)
	if done.get("accepted",false):
		blasts += 1
		ctl().hit_walls(Vector2(at),radius*0.85)
	return done.get("accepted",false)


func world_input(event: InputEvent) -> bool:
	if not awake or tool == 2 or _busy_elsewhere() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		var cell: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
		if cell.x >= 0:
			if ctl().structures.cut_at(cell,radius if tool == 0 else 2): return true
			if tool == 0: blast(cell)
			else: ctl().cut(cell)
	return true


# ---- the switch, and a small bar while it is on

func caption() -> String:
	if awake and wanted: return "Breakable · live"
	return "Breakable…" if wanted else "Breakable"


func _dress() -> void:
	if _button == null and is_instance_valid(wb.workspace_layout) and is_instance_valid(wb.workspace_layout.quick_actions):
		_button = CheckButton.new()
		_button.name = "Breakable"
		_button.visible = not OS.has_feature("web") or CyberWebCapabilities.physics().ok
		_button.text = "Breakable"
		_button.focus_mode = Control.FOCUS_NONE
		_button.tooltip_text = "Everything solid carries its load and can break, on any map. Each curated map offers its own default or your current mode. Off restores this map as drawn."
		_button.toggled.connect(func(on: bool) -> void: if on != wanted: want(on))
		wb.workspace_layout.quick_actions.add_child(_button)
	if _button != null:
		_button.text = caption()
		_button.set_pressed_no_signal(wanted)
	if _bar == null and awake: _build()
	if _bar == null: return
	if _supports != null: _supports.visible = awake and _inspect.button_pressed and not _busy_elsewhere()
	var mission: bool = wb.applied.get("deckwalker",{}).get("pressure",{}).get("mission",false)
	_bar.visible = awake and not _busy_elsewhere() and (not mission or (wb.host.paused and not wb.deckwalker.pressure.chart.expanded))
	if not _bar.visible: return
	var loose: int = ctl().material._frame.get("shards",[]).filter(func(s: Dictionary) -> bool: return s.get("has_body",false)).size()
	var now := [loose,ctl().gave,tool,radius,ctl().fault]
	if now == _shown: return
	_shown = now
	_status.text = "%d loose   %d broken" % [loose,ctl().gave]+("   held: "+ctl().fault if not ctl().fault.is_empty() else "")


func controls_ready() -> bool:
	return wanted and awake and is_instance_valid(_bar) and _bar.is_visible_in_tree()


func _build() -> void:
	_bar = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1620e6")
	style.border_color = TINT
	style.border_width_left = 4
	style.set_content_margin_all(6)
	_bar.add_theme_stylebox_override("panel",style)
	_bar.position = Vector2(8,6)
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	_bar.add_child(row)
	var use := OptionButton.new()
	_tool_choice = use
	use.tooltip_text = "Left click blasts, cuts or uses your editor tool. Actor equipment has its own bindings."
	use.focus_mode = Control.FOCUS_NONE
	for words: String in TOOLS: use.add_item(words)
	use.select(tool)
	use.item_selected.connect(func(index: int) -> void:
		if wb.applied.has("deckwalker"): wb.paint_editor.cancel_preview()
		tool = index)
	row.add_child(use)
	var size_ := SpinBox.new()
	size_.min_value = 2
	size_.max_value = 60
	size_.value = radius
	size_.suffix = "cells"
	size_.tooltip_text = "How far a blast reaches."
	size_.value_changed.connect(func(value: float) -> void: radius = int(value))
	row.add_child(size_)
	var repeat := Button.new()
	repeat.text = "Again"
	repeat.tooltip_text = "The same map as drawn, breakable from the start."
	repeat.focus_mode = Control.FOCUS_NONE
	repeat.pressed.connect(again)
	row.add_child(repeat)
	var lab := Button.new()
	lab.text = "Lab"
	lab.tooltip_text = "Structures & Mechanics · Inspect, author and tune"
	lab.focus_mode = Control.FOCUS_NONE
	lab.pressed.connect(ctl().open_panel)
	row.add_child(lab)
	var walls := CheckBox.new()
	walls.text = "Back walls"
	walls.button_pressed = back_walls
	walls.focus_mode = Control.FOCUS_NONE
	walls.tooltip_text = "The layers behind come down with what they were drawn around. STRATA says which, and what is kept. Off mends them."
	walls.toggled.connect(func(on: bool) -> void:
		back_walls = on
		if awake: ctl().back_walls(on))
	row.add_child(walls)
	_inspect = Button.new()
	_inspect.text = "Supports"
	_inspect.toggle_mode = true
	_inspect.focus_mode = Control.FOCUS_NONE
	_inspect.tooltip_text = "Sample fixed Play cells and outline loose bodies. Thin marks flag geometry. Use Test copy to see what actually holds. Toggle for a fresh comparison."
	_inspect.toggled.connect(func(on: bool) -> void:
		if on and _supports == null:
			_supports = preload("res://scripts/workbench_support_view.gd").new()
			_supports.mount(self)
		if _supports != null: _supports.visible = on)
	row.add_child(_inspect)
	_status = Label.new()
	row.add_child(_status)
