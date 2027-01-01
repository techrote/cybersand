extends VBoxContainer

# The strip only routes gestures to the existing owners. Hiding it cannot
# pause simulation, throw away the editing frame, or change any defaults.
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const MINT := Color("73e2cc")
const AMBER := Color("ffc880")
const SMOKE := Color("9db6cd")
const ICE := Color("dce9f7")
const WARN := Color("ff9f87")
const BLUE := Color("91caff")
const ICON := {
	"paint":"M3 10L11 2Q13 1 14 4L6 12Q6 14 1 14Z M9 4L12 7",
	"scene":"M8 1L14 4V12L8 15 2 12V4Z M2 4L8 7 14 4 M8 7V15",
	"kits":"M2 2H7V7H2Z M10 2H14V7H10Z M2 10H7V14H2Z M12 10V14 M10 12H14",
	"drive":"M2 8A6 6 0 1 1 2 8.1Z M2 7H14 M8 7V14 M6 7L8 9 10 7",
	"course":"M3 14V2H14L11 5 14 8H3 M1 14H6",
	"layers":"M1 5L8 2 15 5 8 8Z M1 8L8 11 15 8 M1 11L8 14 15 11",
	"runs":"M1 8H4L6 3 9 13 11 7H15",
	"search":"M2 7A5 5 0 1 1 2 7.1 M11 11L15 15",
	"desk":"M2 2H5V5H2Z M8 2H14V5H8Z M2 8H5V14H2Z M8 8H14V14H8Z",
}
const Prefs = preload("res://scripts/workbench_workspace_preferences.gd")

const MODES := {"paint":"Paint","scene":"Scene","kits":"Kits","drive":"Drive","course":"Course",
	"layers":"Layers","tools":"Tools","cast":"Cast","runs":"Runs","shelf":"Controls"}
const PURPOSE := {"paint":"Draw materials and change brushes","scene":"Place, clone and tune actors",
	"kits":"Capture or place a group","drive":"Pilot, transfer, tow and share Structures",
	"course":"Draw stages and score deliveries","layers":"Edit plane, visibility, locks and palette",
	"tools":"Return to the current tools","cast":"Inspect actors and equipment",
	"runs":"Review playtest measurements and routes","shelf":"Show the full controls"}
const SYSTEMS := [
	["Play & simulation"], ["Deckwalker · Start and controls","drive.deckwalker"], ["Equipment Lab","drive.equipment_lab"], ["Actor configuration","tools.actors"],["Procedural behaviour","tools.ambient"],
	["Water Lab","tools.water"],["Boating","tools.boats"],["Hull physics","tools.boat_physics"],
	["Flight & Wind","tools.pixelflyers"],["Structures & Mechanics","tools.mechanics"],
	["Simulation area","workspace.area"],["Engine Lab","tools.engine"],
	["Make a map"],["Patterns","studio.patterns"],["Fieldwork","fieldwork.toggle"],["Copperlight","yard.copperlight"],["Creative tools","tools.creative"],["Materials Lab","tools.materials"],
	["Strata Theatre","tools.strata"],["Architecture","tools.architecture"],["Generator","tools.generator"],
	["Art batches","tools.art"],["Batch Lab","tools.batch"],["Reciprocal assembly","tools.assembly"]]
var touch_pad: Control
var wb: Control
var layout: Node
var compact := false
var context := true
var bar := HFlowContainer.new()
var strip := HBoxContainer.new()
var switcher: Button
var home := MenuButton.new()
var maps: Button
var labs := MenuButton.new()
var route_menu := MenuButton.new()
var navigation := {}
var readouts := {}
var _drive: Button
var _step: Button
var _playtest: Button
var _break: Button
var _isolate: Button
var restore_button: Button
var _cancel: Button
var _message: Button
var _more := MenuButton.new()
var _shown := false
var _last_width := 0
var _view_key := []
var _size_key := []
var _find: Button
var _fold: Button
var _links := {}
var _clock := 0.0
var _status_on := false

func mount(bench: Control, open_compact: bool) -> void:
	wb = bench
	name = "Navigator"
	layout = wb.workspace_layout
	hide()
	set_process(false)
	size_flags_horizontal = SIZE_EXPAND_FILL
	wb.add_child(self)
	wb.move_child(self,0)
	add_theme_constant_override("separation",3)
	var actions: Node = wb.actions
	layout._button(layout.quick_actions,"Maps",wb.open_playbook,"Open a map or saved start")
	if not OS.has_feature("web") and not wb.get_tree().has_meta(&"cybersand_test_play"):
		layout._button(layout.quick_actions,"Test copy",_test,"Pause to try the authored start in a disposable player.")
	switcher = layout._button(layout.quick_actions,"Desk",func() -> void: set_compact(true),
		"Compact command bar, context strip, saved layouts and direct access to Studio.")
	switcher.focus_mode = FOCUS_NONE
	actions.register_action("nav.desk","Desk · compact or full toolbar","Change navigation only. Restore the full toolbar from Desk.",toggle_compact)
	actions.register_action("nav.context","Desk · show or hide context","Show the applied area, solver, pilot and current tool.",toggle_context)
	actions.register_action("nav.layouts","Desk · saved layouts","Save or recall your workspace, separately from authored maps.",wb.layouts.open)
	actions.register_action("tools.ambient","Procedural behaviour","Inspect locomotion and automatic behaviour for the selected actor.",
		func() -> void: wb.open_ambient_profile(wb.selected_id()),_ambient_reason)
	for key: String in MODES:
		actions.register_action("nav."+key,"Desk · "+MODES[key],PURPOSE[key],goto.bind(key))
	_build()
	wb.route.stage_resolved.connect(_update)
	if open_compact or OS.has_feature("web"):
		set_compact.call_deferred(true)
	resized.connect(_resize)

func _ambient_reason() -> String:
	var actor: Dictionary = wb.actor(wb.applied,wb.selected_id())
	return "" if not actor.is_empty() and Catalog.AmbientActuator.supports(str(actor.model)) else "Inspect a supported actor first."

func boat_target() -> int:
	return wb.pixelboats._first_boat() if not wb.applied.is_empty() else 0

func composition_gesture() -> bool:
	var c: RefCounted = wb.scene_composer
	return c != null and c.active and (c.stamp.is_armed() or (c.designing and c.designer._drag))

func _blocked() -> bool:
	return wb.modal_input_blocked() or wb._pan or wb._camera_gesture_active() or composition_gesture()

func _current() -> String:
	if layout.preset!="Studio" or not is_instance_valid(layout.studio) or not layout.studio.visible: return ""
	var s: Control = layout.studio
	if not s.scene_mode: return "paint"
	var c: RefCounted = wb.scene_composer
	return "course" if c.designing else "kits" if c.packing else "drive" if c.driving else "scene"

func goto(mode: String) -> bool:
	if not mode in MODES: return false
	if _blocked(): return wb.refuse("Finish or cancel the current gesture before navigating.")
	if mode=="course" and (wb.busy() or not wb.host.paused): return wb.refuse("Pause before drawing a course.")
	wb._commit_field()
	if layout.canvas_only: layout.toggle_canvas()
	if mode=="shelf":
		layout.set_collapsed(false)
		return not layout.collapsed
	if mode=="runs":
		var pane: Control = wb.run_desk
		if not pane.visible: pane.toggle()
		if pane._minimised:
			pane._minimised = false
			pane._refresh()
		return pane.visible
	if layout.preset!="Studio" and not layout.apply_preset("Studio"): return false
	var s: Control = layout.studio
	layout.set_collapsed(true)
	s.show_tools(true)
	if mode!="tools" and not (mode=="cast" and s.scene_mode):
		s.set_scene_mode(mode not in ["paint","layers"],mode=="kits",mode=="drive",mode=="course")
	s.show_palette(mode in ["cast","layers"])
	var target: Control = s.right if mode in ["layers","cast"] and not s._single else s.left
	var scroll: ScrollContainer = target.get_parent()
	scroll.scroll_vertical = 0
	if mode=="layers":
		scroll.ensure_control_visible.call_deferred(s.target)
	if compact: reflow()
	return true

func toggle_compact() -> bool:
	set_compact(not compact)
	return true

func toggle_context() -> bool:
	if not compact:
		set_compact(true)
		set_context(true)
	else: set_context(not context)
	return true

func set_compact(value: bool) -> void:
	if compact==value: return
	if _blocked():
		wb.refuse("Finish or cancel the active tool first.")
		return
	if value and not _shown: _build()
	if is_instance_valid(touch_pad) and not value: touch_pad._toggler.button_pressed = false
	compact = value
	layout.quick_actions.visible = not value
	visible = value
	set_process(value)
	_status_on = false
	wb._status.visible = not value
	wb._last_status_ms = -1000
	if is_instance_valid(layout.studio):
		layout.studio.paint_button.get_parent().visible = not value
		layout.studio.reflow()
	if value: reflow()

func set_context(value: bool) -> void:
	context = value
	if compact: reflow()

func _button(parent: Control, title: String, fn: Callable, tip: String, ink: Color = ICE) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.text = title
	b.tooltip_text = tip
	b.pressed.connect(fn)
	b.add_theme_color_override("font_color",ink)
	b.add_theme_color_override("font_pressed_color",MINT)
	parent.add_child(b)
	return b

func _menu(node: MenuButton, title: String, hint: String, build: Callable) -> void:
	bar.add_child(node)
	node.text = CyberWebCapabilities.menu_label(title)
	node.flat = false
	node.focus_mode = FOCUS_NONE
	node.tooltip_text = hint
	node.get_popup().about_to_popup.connect(build.bind(node.get_popup()))
	node.get_popup().id_pressed.connect(_menu_go.bind(node.get_popup()))

func _build() -> void:
	_shown = true
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_theme_constant_override("h_separation",3)
	bar.add_theme_constant_override("v_separation",2)
	add_child(bar)
	_menu(home,"Desk","Current layout, presets and saved layouts",_desk)
	home.add_theme_color_override("font_color",MINT)
	maps = _button(bar,"Maps",_invoke.bind("yard.playbook"),"Playbook · Browse maps and replay challenges.",MINT)
	_drive = _button(bar,"Play  P",_invoke.bind("simulation.pause"),"Play or pause [P]",AMBER)
	_step = _button(bar,"Step",_invoke.bind("simulation.step"),"Advance one physical step [.]")
	restore_button = _button(bar,"Restore start",_restore_authored,
		"Discard the live run and return to the paused authored start.",AMBER)
	_cancel = _button(bar,"Stop",_invoke.bind("tools.stop"),"Cancel the active tool",WARN)
	_menu(route_menu,"Build","Switch editor or show the controls",_build_menu)
	for id: String in ["paint","scene","kits","drive","course","layers"]:
		var b := _button(bar,MODES[id],goto.bind(id),PURPOSE[id])
		b.toggle_mode = true
		navigation[id] = b
	_menu(labs,"Labs","Open a system or inspect the active vessel",_systems)
	_menu(_more,"View","Camera, panels and instruments",_views)
	_playtest = _button(bar,"Test",_test,"Try the current start in a fresh disposable Workbench.",BLUE)
	_break = _button(bar,"Breakable",_invoke.bind("world.breakable"),"Switch on live destruction. Off restores the authored start.",WARN)
	_break.toggle_mode = true
	navigation["runs"] = _button(bar,"Runs",_runs,"Record a playtest or view a comparison.",BLUE)
	_find = _button(bar,"Find",wb.actions.open_controls,"Find a tool or parameter. Ctrl+K searches commands.",MINT)
	_fold = _button(bar,"Rails",_toggle_studio,"Fold or restore both Studio rails without leaving the current tool.")
	_isolate = _button(bar,"Canvas",layout.toggle_canvas,"Focus and restore with Ctrl+Shift+F1.")
	if OS.has_feature("web") and CyberWebCapabilities.physics().ok:
		touch_pad = preload("res://scripts/web_pilot_pad.gd").new()
		touch_pad.mount(wb,bar)
	add_child(strip)
	strip.add_theme_constant_override("separation",3)
	for row: Array in [
			["plane","nav.layers",MINT],["brush","nav.paint",ICE],["actor","nav.cast",BLUE],
			["water","tools.water",BLUE],["area","workspace.area",SMOKE],["tick","nav.runs",MINT]]:
		var item := _button(strip,row[0],_context_action.bind(row[0]),row[0],row[2])
		_links[row[0]] = row[1]
		item.flat = true
		item.clip_text = true
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		readouts[row[0]] = item
	_message = _button(strip,"Status",_toggle_status,"Expand the Workbench status.",AMBER)
	_message.size_flags_horizontal = SIZE_EXPAND_FILL
	_message.clip_text = true
	_message.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_message.flat = true

func _context_action(key: String) -> void:
	if key=="brush" and _current() in ["scene","drive","kits","course"]:
		_invoke("tools.actors" if wb.selected_id()>0 else "nav.cast")
	else: _invoke(_links[key])

func _test() -> void:
	_invoke("play.return" if wb.test_play.child else "play.test")

func _runs() -> void:
	if wb.run_desk.visible: wb.run_desk.toggle()
	else: goto("runs")

func _toggle_status() -> void:
	_status_on = not _status_on
	wb._status.visible = _status_on if compact else true

func _invoke(key: String) -> void:
	wb.actions.invoke(key)

func _link(p: PopupMenu, title: String, action: Callable, note := "", checked: int = -1) -> void:
	var id := p.item_count
	if checked >= 0:
		p.add_check_item(title,id)
		p.set_item_checked(id,checked==1)
	else: p.add_item(title,id)
	p.set_item_metadata(id,action)
	if not note.is_empty(): p.set_item_tooltip(id,note)

func _menu_go(id: int, p: PopupMenu) -> void:
	var cb: Variant = p.get_item_metadata(id)
	if cb is Callable and cb.is_valid(): cb.call_deferred()

func _restore_authored() -> void:
	if _blocked():
		wb.refuse("Finish or cancel the active gesture before restoring the start.")
		return
	wb.restore_start()


func _desk(p: PopupMenu) -> void:
	p.clear()
	_link(p,"Commands     Ctrl+K",wb.actions.open_palette)
	_link(p,"Playbook · Maps…",_invoke.bind("yard.playbook"),maps.tooltip_text)
	if not restore_button.visible:
		_link(p,"Restore start",_restore_authored,restore_button.tooltip_text)
	_link(p,"Show full controls",goto.bind("shelf"))
	_link(p,"Context strip",toggle_context,"",int(context))
	_link(p,"Full toolbar",set_compact.bind(false))
	_link(p,"Saved layouts…",wb.layouts.open)
	for title: String in wb.layouts.names():
		_link(p,"↳  "+title,wb.layouts.load_slot.bind(title))
	p.add_separator("Workspace")
	for preset: String in Prefs.PRESETS:
		_link(p,preset,layout.apply_preset.bind(preset),"",int(layout.preset==preset))
	p.add_separator()
	_link(p,"Save start    Ctrl+S",_invoke.bind("world.save"))
	_link(p,"Load or name a start",_names)
	_link(p,"Feature launcher    F2",layout.request_launcher_exit)

func _names() -> void:
	if not goto("shelf"): return
	layout.tabs.current_tab = 0
	wb._name.grab_focus()
	wb._name.select_all()
	layout.shelf.ensure_control_visible.call_deferred(wb._name)

func _build_menu(p: PopupMenu) -> void:
	p.clear()
	for k: String in MODES:
		_link(p,MODES[k],goto.bind(k),PURPOSE[k],int(k==_current()))

func _systems(p: PopupMenu) -> void:
	p.clear()
	for pair: Array in SYSTEMS:
		if pair.size()==1:
			p.add_separator(pair[0])
			continue
		var action: String = pair[1]
		if not wb.actions.entries.has(action): continue
		var caption: String = pair[0]
		if action=="tools.boats" and boat_target()>0: caption += "  ·  #"+str(boat_target())
		_link(p,caption,_invoke.bind(action),wb.actions.entries[action].description)
	p.add_separator()
	_link(p,"Find a parameter…",wb.actions.open_controls)

func _views(p: PopupMenu) -> void:
	p.clear()
	if OS.has_feature("web"): _link(p,"Toggle browser fullscreen",wb.display.toggle_fullscreen)
	_link(p,"Full controls     Ctrl+F1",layout.toggle_collapsed,"",int(not layout.collapsed))
	if layout.preset=="Studio":
		_link(p,"Studio tools",_toggle_studio,"",int(layout.studio.visible))
		_link(p,"Instruments",_instruments,"",int(layout.studio_instruments))
		_link(p,"Rulers",layout.studio.set_rulers.bind(not layout.studio.ruler_button.button_pressed),"",int(layout.studio.ruler_button.button_pressed))
	_link(p,"Context strip",toggle_context,"",int(context))
	_link(p,"Expanded status",_toggle_status,"",int(_status_on))
	if wb.applied.has("route_events"):
		_link(p,"Course overlay",_invoke.bind("course.overlay"),"",int(wb.route._overlay))
		_link(p,"Progress",_invoke.bind("course.progress"),"",int(wb.route._progress_visible))

	p.add_separator("Camera")
	for i: int in wb._camera.item_count:
		_link(p,wb._camera.get_item_text(i),wb.set_camera.bind(i),"",int(wb._camera.selected==i))
	_link(p,"Focus selected",wb.focus_selected)
	_link(p,"Fit World    Home",_invoke.bind("camera.fit_world"))
	_link(p,"Previous camera    Alt+Left",_invoke.bind("camera.previous"))
	p.add_separator("Interface size")
	for percent: int in Prefs.SCALES:
		_link(p,"%d%%" % percent,layout.set_text_scale.bind(percent),"",int(layout.text_scale==percent))

func _toggle_studio() -> void:
	if layout.canvas_only: layout.toggle_canvas()
	if layout.preset=="Studio": layout.studio.show_tools(not layout.studio.visible)

func _instruments() -> void:
	if layout.preset!="Studio": return
	layout.studio_instruments = not layout.studio_instruments
	layout.studio.meters.set_pressed_no_signal(layout.studio_instruments)
	wb._last_status_ms = -1000

func _resize() -> void:
	if not compact or _last_width==int(size.x): return
	_last_width = int(size.x)
	reflow.call_deferred()

func _icons(allow: bool, scale: float) -> void:
	var key := [allow,scale]
	if _size_key==key: return
	_size_key = key
	for id: String in ICON:
		var b: Button = home if id=="desk" else _find if id=="search" else navigation[id]
		b.icon = null
		if not allow: continue
		var path := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path d="%s" fill="none" stroke="white" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/></svg>' % ICON[id]
		var img := Image.new()
		if img.load_svg_from_string(path,scale)==OK: b.icon = ImageTexture.create_from_image(img)
		b.add_theme_color_override("icon_normal_color",MINT if id=="desk" else Color("9bb6c8"))
		b.add_theme_color_override("icon_pressed_color",MINT)

func reflow() -> void:
	if not compact or not _shown: return
	var scale: float = layout.text_scale*0.01
	var space := size.x/scale
	var wide := space>=862
	_icons(space>=1120,scale if space>=1160 else scale*0.87)
	maps.visible = not layout.canvas_only and space>=645
	if is_instance_valid(layout.studio): layout.studio.paint_button.get_parent().hide()
	_fold.visible = not layout.canvas_only and layout.preset=="Studio" and space>=731
	_break.visible = not layout.canvas_only
	var narrow := space<510
	route_menu.visible = not wide and not layout.canvas_only
	for title: String in navigation:
		navigation[title].visible = (title=="runs" or wide) and not layout.canvas_only
	_playtest.visible = not OS.has_feature("web") and not layout.canvas_only and not narrow
	_step.visible = not layout.canvas_only
	labs.visible = not layout.canvas_only
	_more.visible = not layout.canvas_only
	_isolate.text = "Show tools" if layout.canvas_only else "Canvas"
	if OS.has_feature("web"):
		_isolate.text = "Workbench" if layout.canvas_only else "Play view"
		_isolate.tooltip_text = "Fold or restore editing tools without changing the world. P starts and pauses play."
		_break.visible = not layout.canvas_only and CyberWebCapabilities.physics().ok
	restore_button.visible = space >= (500 if layout.canvas_only else 1420)
	strip.visible = context and not layout.canvas_only
	var widths := {"plane":81,"brush":141,"actor":166,"water":124,"area":88,"tick":84}
	for k: String in widths:
		var b: Button = readouts[k]
		b.visible = not (space < 805 and k=="water" or space < 700 and k=="brush" or space < 590 and k=="area" or space < 510 and k=="tick")
		b.custom_minimum_size.x = floorf(float(widths[k])*scale)
	_update()

func _process(delta: float) -> void:
	_clock -= delta
	if _clock>0: return
	_clock = 0.15
	var key := [layout.text_scale,layout.canvas_only,layout.preset,layout.collapsed]
	if key!=_view_key:
		_view_key = key
		reflow()
	else: _update()

func _read(id: String, value: String, tip: String, tone: Color) -> void:
	var item: Button = readouts[id]
	if not item.visible: return
	item.text = value
	item.tooltip_text = tip
	if item.get_theme_color("font_color") != tone: item.add_theme_color_override("font_color",tone)

# The immutable catalogue name only changes when inspection changes model.
var _readout_model := ""
var _readout_name := ""


func _update() -> void:
	if not compact or not is_instance_valid(wb.host): return
	if is_instance_valid(touch_pad):
		touch_pad._toggler.visible = wb.pilot_slot >= 0
		if wb.pilot_slot < 0: touch_pad._toggler.button_pressed = false
	var mode := _current()
	var host: Control = wb.host
	var fault: String = wb._held_owner_reason()
	if host.simulation_worker != null and host.simulation_worker.has_failed(): fault = "World failed"
	_drive.text = "Held" if not fault.is_empty() else "Play  P" if host.paused else "Pause  P"
	_drive.add_theme_color_override("font_color",WARN if not fault.is_empty() else AMBER if host.paused else MINT)
	_step.disabled = not host.paused or wb.step_pending
	drive_actions(mode)
	if not strip.visible or wb.applied.is_empty():
		wb._status.visible = _status_on or not fault.is_empty()
		return
	var pilot: int = wb.pilot_id()
	var inspect: int = wb.selected_id()
	var vessel := boat_target()
	var short := "Pilot #%d" % pilot if pilot>0 else "Observer"
	if inspect>0 and inspect!=pilot: short+=" · View #%d"%inspect
	var actor_note := "Pilot #%d  ·  inspected #%d  ·  Boating #%d" % [pilot,inspect,vessel]
	_read("actor",short,actor_note+"\nOpen Cast to inspect or change pilot.",BLUE)
	var current := "play"
	var locked := false
	if is_instance_valid(wb.strata):
		var planes: Array = wb.strata.tool_layers()
		if not planes.is_empty():
			current = wb.strata.active_layer()
			for layer: Dictionary in planes:
				if layer.id==current: locked = layer.locked or not layer.shown
			if wb.strata.presenter.play_preview:
				current = "preview"
				locked = true
	_read("plane",current.capitalize()+(" · lock" if locked else ""), "Play owns physics. Other planes are visual. Open layer controls.", WARN if locked else MINT)
	var brush: Control = wb.paint_editor
	var material: String = host.material_name(brush.material_id).capitalize()
	var tool: String = brush.tool_name()
	if mode in ["scene","kits","course","drive"]:
		var nameplate: String = wb.actor(wb.applied,inspect).get("model","")
		if nameplate != _readout_model:
			_readout_model = nameplate
			_readout_name = str(Catalog.entry(nameplate).get("name",nameplate.capitalize())) if not nameplate.is_empty() else ""
		var who := _readout_name
		_read("brush",who if inspect>0 else "Choose actor",actor_note+"\n"+who+" · Open configuration",ICE)
	elif is_instance_valid(wb.patterns) and wb.patterns.active():
		var rail: Control = wb.patterns
		var label: String = rail.proof.spec.get("title",rail.asset().get("title",""))
		_read("brush",("Recipe" if rail.proof.spec.has("operations") else rail.style.capitalize())+" · "+label,label+" · decorative preview, no simulation changes",MINT)
	else:
		_read("brush",tool+"  ·  "+material,"Primary "+material+"  /  Secondary "+host.material_name(brush.procedural_options.secondary).capitalize()+"\nGo to Paint.",ICE)
	if readouts.water.visible:
		var water: String = wb._water_identity(host.tower_context)
		_read("water",wb.applied_water_label(),water+"\nOpen Water Lab.",BLUE)
	if readouts.area.visible:
		var scope: RefCounted = wb.simulation_scope
		var area: Dictionary = host.simulation_worker.workbench_scope_status()
		var requested: String = scope.mode.capitalize()
		var reason := str(area.get("fallback",""))
		var ack: bool = scope.acknowledged(host,area,false)
		var label := requested
		if host.workbench_mechanical_active(): label = "Structures"
		elif not ack: label = "Pending"
		elif not reason.is_empty(): label = "Whole !"
		elif area.get("independent",false): label = "Basin +"
		_read("area",label,"Simulation area · requested %s · %s cells\n%s" % [requested,str(area.get("active_cells","—")),reason],AMBER if not ack or not reason.is_empty() else SMOKE)
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	if snap != null:
		_read("tick","t %s" % str(snap.tick_index),"Native tick · generation %d\n%.2f ms simulation. Open Runs for pace and frame gaps." % [snap.physics_world_generation,snap.simulation_time_ms],MINT)
	var problem: bool = not fault.is_empty() or brush.recovery_required()
	var remark: String = wb.message
	if problem: remark = fault if not fault.is_empty() else "Undo or restore the partial edit"
	elif wb.step_pending: remark = "Step pending"
	elif not host.pending_microscenario_apply.is_empty(): remark = "Preparing new World"
	elif wb.run_desk.recorder.active: remark = "Recording · Runs" if wb.run_desk.recorder.recording else "Armed · press P"
	if not problem and not wb.step_pending and not wb.run_desk.recorder.active and host.pending_microscenario_apply.is_empty() and wb.applied.has("route_events") and not host.paused:
		remark = wb.route.status()
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_message.text = remark if not remark.is_empty() else "Status…"
	_message.tooltip_text = wb._status.text+"\n"+actor_note+"\nToggle full status."
	_message.add_theme_color_override("font_color",WARN if problem else AMBER)
	wb._status.visible = _status_on or problem

func drive_actions(mode: String) -> void:
	_fold.text = "Hide rails" if is_instance_valid(layout.studio) and layout.studio.visible else "Show rails"

	for id: String in navigation:
		var b: Button = navigation[id]
		if id=="runs": continue
		b.set_pressed_no_signal(mode==id)
	route_menu.text = CyberWebCapabilities.menu_label(mode.capitalize() if not mode.is_empty() else "Build")
	var running: bool = wb.test_play.running()
	_break.text = wb.breakable.caption()
	_break.set_pressed_no_signal(wb.breakable.wanted)
	_playtest.text = "Return · discard copy" if wb.test_play.child else "Testing…" if running else "Test copy"
	_playtest.tooltip_text = "Discard this disposable copy and resume the editor." if wb.test_play.child else "Pause to try the authored start in a disposable player."
	_playtest.disabled = not wb.test_play.child and (running or not wb.host.paused)
	navigation.runs.text = wb.run_desk.shortcut.text
