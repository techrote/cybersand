extends VBoxContainer

## Studio's building rail. Select a working part of the map, look at what it is made of, keep it,
## and put it somewhere else. Nothing here writes to the map except Place, Clear and their Undo,
## and those go through PAINT as one action.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Selection = preload("res://scripts/worldsmith/selection.gd")
const Capture = preload("res://scripts/worldsmith/capture.gd")
const Placement = preload("res://scripts/worldsmith/placement.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")
const Overlay = preload("res://scripts/worldsmith/overlay.gd")
const Variants = preload("res://scripts/worldsmith/variants.gd")
const Layout = preload("res://scripts/worldsmith/layout.gd")
const Pieces = preload("res://scripts/worldsmith/pieces.gd")
const BrushPage = preload("res://scripts/worldsmith/brush_page.gd")
const Kits = preload("res://scripts/worldsmith/kits.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const NetPage = preload("res://scripts/worldsmith/net_page.gd")
const KitWindow = preload("res://scripts/worldsmith/kit_window.gd")
const RegionPage = preload("res://scripts/worldsmith/region_page.gd")
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
const CheckPage = preload("res://scripts/worldsmith/check_page.gd")
const Palettes = preload("res://scripts/worldsmith/palettes.gd")
const MADE := ["steel","stone","wood","glass","earth"]
const DOES := ["hangs","lights","carries water","is climbed","is mounted","is laid in runs","has settings","is solid","only looks"]
const NOWHERE := Vector2i(-99999,-99999)
const PAGES := {"select":"Select","piece":"Piece","shelf":"Shelf","place":"Place","brush":"Brush","net":"Pipes","fill":"Fill","check":"Check","try":"Try"}
const TOOLS := {"box":"Drag a box.","lasso":"Draw round it.","mask":"Paint over what you want. It adds; Ctrl takes away.","touch":"Click something solid. Takes all that is joined to it, ties too.",
	"same":"Click a colour. Takes all of it that hangs together on one layer.","piece":"Click a piece this map remembers. Click again for the part inside it."}
const KEYS_HELP := " Shift adds, Ctrl takes away, both keep only what overlaps."
const LAYER_PICKS := ["What is in front","Play","Rear architecture","Background","Effects"]
const MARKS := {"socket":"Click where another piece can join. Click it again to turn it, right-click to remove it.","protect":"Drag over cells the piece must never draw on.","clear":"Drag over space that must stay open.",
	"module":"Drag over the part that may repeat.","origin":"Click the point the piece is held by."}
const SNAPS := [1,4,8,16]
const SETTLE := 0.16                # seconds the pointer rests before the finished picture is drawn

var wb: Control
var studio: Control
var planes: Planes
var placement: Placement
var library := Library.new()
var selection := Selection.new()
var variants: RefCounted
var layout: RefCounted
var brushes: RefCounted
var nets: RefCounted
var fills: RefCounted
var checks: RefCounted
var parts_list: RefCounted          # pieces the map remembers
var mask_size := 6
var flood_layer := 0
var alone := false                  # everything but the selection in shade
var guides: Array = []              # edges the piece in hand lines up with
var overlay: Overlay
var opened := false
var page := "select"
var tool := "box"
var mark := ""
var drag := {}
# What was selected, as a piece that may be kept.
var draft := {}
var relations: Array = []
var blocked: Array = []
var pieces := {"whole":"","ids":[]}  # remembered pieces the selection holds whole
var skip: Array = []
var behind := {}                      # stock left behind, "layer:value"
# The piece in hand.
var source := {}                    # as it came from the shelf
var lifted := {}                    # when it is being moved: {asset, area, fence}. It still stands there.
var piece := {}                     # as it would go in
var turns := 0
var mirror := false
var modules := 1
var left_out: Array = []
var swaps := {}                     # stock painted over, "layer:value" -> value
var policy: Dictionary = Placement.POLICY.duplicate()
var look := ""                       # the palette the shelf is looked at in
var form := ""                       # an earlier form of the picked piece, when one is looked at
var _form_of := ""
var shelf := {}                     # where the piece in hand came from: {title, digest}
var _deep: Array = []               # controls only an expert view shows
var expert := false                 # every number and the detail of every page
var linked := false                 # placed copies remember that
var corner := NOWHERE
var nudge := Vector2i.ZERO
var grab := NOWHERE                  # where in the piece the hand has it, while it is pulled
var snap := 1
var again := false
var found := {}                     # the last survey
var meeting := {}                   # the nearest two sockets, and why not if they would not join
var joining := true
var snaps := {"sockets":true,"edges":true,"surfaces":false}
var one_axis := false               # Shift held: along one line only
var _axis_from := NOWHERE
var pinned := false                 # laid out where it was drawn; the pointer does not carry it
var _shape_key := 0
var _refusal := ""                  # the map's last no, and the place it was said about
var _refused_at := NOWHERE
var last := {}                      # the last placed piece and where
var _serial := 7001
var _waiting := {}
var _seen := 0                      # selection edition the draft was made from
var _rest := 0.0
var _clip := {}
var _world := -1
var _rows := {}
var _tabs := {}
var _ui := {}
var _pages := {}
var _note: Label
var _tool_before := ""
var _dialog: ConfirmationDialog
var _files: FileDialog


func _button(parent: Control, text: String, fn: Callable, tip := "", toggle := false) -> Button:
	var button: Button = studio._button(parent,text,fn)
	button.tooltip_text = tip
	button.toggle_mode = toggle
	return button


func _row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",3)
	parent.add_child(line)
	return line


# A short value between two buttons. It keeps its room.
func _value(parent: Control) -> Label:
	var label: Label = studio._label(parent)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 76
	return label


func _text(parent: Control, lines := 2) -> Label:
	var label: Label = studio._label(parent)
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.y = lines*18
	label.add_theme_color_override("font_color",Color("b8cddb"))
	return label


func _choice(parent: Control, names: Array, fn: Callable, tip := "") -> OptionButton:
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.focus_mode = FOCUS_NONE
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	for name_: String in names: pick.add_item(name_)
	pick.tooltip_text = tip
	pick.item_selected.connect(fn)
	parent.add_child(pick)
	return pick


func _field(parent: Control, hint: String, most: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.max_length = most
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func mount(s: Control, bench: Control) -> void:
	studio = s
	wb = bench
	name = "Worldsmith"
	hide()
	set_process(false)
	add_theme_constant_override("separation",3)
	size_flags_vertical = SIZE_EXPAND_FILL
	planes = Planes.new(wb)
	placement = Placement.new(wb,planes)
	variants = Variants.new(self)
	layout = Layout.new(self)
	parts_list = Pieces.new(self)
	brushes = BrushPage.new(self)
	nets = NetPage.new(self)
	fills = RegionPage.new(self)
	checks = CheckPage.new(self)
	overlay = Overlay.new()
	overlay.smith = self
	wb.host.world_view.add_child(overlay)
	overlay.hide()
	var head := _row(self)
	var title_: Label = studio._title(head,"Worldsmith")
	title_.size_flags_horizontal = SIZE_EXPAND_FILL
	title_.custom_minimum_size.x = 96
	_ui.expert = _button(head,"Expert",func() -> void: set_expert(_ui.expert.button_pressed),"Show every number, ramps, layers and the detail of each page",true)
	_button(head,"← Draw",close,"Back to the drawing tools. The selection is kept.")
	var bar := GridContainer.new()
	bar.columns = 4
	add_child(bar)
	for id: String in PAGES:
		_tabs[id] = _button(bar,PAGES[id],show_page.bind(id),{"select":"Choose a part of the map","piece":"What it is made of, and how it joins","shelf":"Pieces you can place","place":"Put the piece in hand on the map","brush":"Draw things that grow or are fitted where they are drawn","net":"Draw a whole network of pipe with its tanks and valves, as one thing","fill":"Fill an area by rules: what it is made of, where it is open, what grows and stands in it","check":"What holds what, what meets, and what does not","try":"Keep two versions and try them in play"}[id],true)
		_tabs[id].add_theme_font_size_override("font_size",11)
		_pages[id] = VBoxContainer.new()
		_pages[id].add_theme_constant_override("separation",3)
		_pages[id].size_flags_vertical = SIZE_EXPAND_FILL
	_note = _text(self,3)
	for id: String in PAGES: add_child(_pages[id])
	_build_select(_pages.select)
	_build_piece(_pages.piece)
	_build_shelf(_pages.shelf)
	_build_place(_pages.place)
	brushes.build(_pages.brush)
	nets.build(_pages.net)
	fills.build(_pages.fill)
	checks.build(_pages.check)
	variants.build(_pages.try)
	wb.paint_editor.cells_operation_finished.connect(_answered)
	wb.paint_editor.history_action_finished.connect(_history_moved)
	_deep = [_ui.paint,_ui.rear,_ui.stock,_ui.invert,_ui.edit_row]
	set_expert(bool(library.choice("expert",false)))


func set_expert(on: bool) -> void:
	if expert != on: library.keep_choice("expert",on)
	expert = on
	for control: Control in _deep: control.visible = on
	_ui.expert.set_pressed_no_signal(on)
	_shape_key = 0
	brushes._params()
	_sync()


func active() -> bool: return opened and is_visible_in_tree() and not studio.scene_mode


func open() -> bool:
	if is_instance_valid(wb.patterns) and wb.patterns.opened: wb.patterns.close()
	wb.paint_editor.cancel_preview()
	if not opened:
		_tool_before = wb.paint_editor.tool_name()
		wb.paint_editor.select_tool("Select")
	opened = true
	set_process(true)
	overlay.show()
	for control: Control in studio.paint_controls: control.hide()
	studio.show_palette(false)
	studio.reflow()
	_follow_world()
	if not selection.area.has_area() and wb.paint_editor.selection.has_area(): selection.box(wb.paint_editor.selection)
	show_page(page if page != "place" or not piece.is_empty() else "select")
	return true


func close() -> void:
	if not opened: return
	opened = false
	set_process(false)
	drag = {}
	overlay.hide()
	corner = NOWHERE
	if not lifted.is_empty():
		_let_go()
		page = "select"
	if selection.area.has_area(): wb.paint_editor.selection = selection.area
	if not _tool_before.is_empty() and wb.paint_editor.tool_name() == "Select": wb.paint_editor.select_tool(_tool_before)
	if not studio.is_queued_for_deletion():
		for control: Control in studio.paint_controls: control.visible = not studio.scene_mode
		studio.reflow()
		studio.left.get_parent().scroll_vertical = 0


## The few keys that matter right now, for the corner of the view.
func hint() -> String:
	match page:
		"select":
			if not selection.area.has_area(): return {"piece":"Click a piece · again for its part · Shift adds","mask":"Paint · Ctrl takes away","same":"Click a colour · Alt for any finish"}.get(tool,"Drag · Shift adds · Ctrl takes away")
			return "Enter look inside · G move · Ctrl+D copy · Ctrl+G group · Delete clear"
		"place":
			if layout.mode == "run": return "Pull a square to change it · drag on from the end · Shift+click for a branch · Enter places · Esc" if layout.points.size() > 1 else "Drag a route"
			return ("Enter places" if pinned else "Click places")+" · R turn · M mirror · Shift one axis · arrows nudge · End drop · Esc"
		"brush": return ("Paint what stays · Ctrl unpins" if brushes.pinning else "Paint what stays open · Ctrl takes off" if brushes.clearing else "Pull a handle" if brushes.bending else "Enter places · Esc drops it") if not brushes.made.is_empty() else "Draw a stroke"
		"net","fill": return maker().hint()
		"check": return "Double-click a line to go there"
	return ""


func cancel() -> void:
	drag = {}
	mark = ""
	if page == "place": show_page("shelf" if not source.is_empty() and lifted.is_empty() else "select")
	_sync()


func _exit_tree() -> void:
	if is_instance_valid(overlay) and not overlay.is_queued_for_deletion(): overlay.queue_free()


func say(text: String, bad := false) -> bool:
	_note.text = text
	_note.add_theme_color_override("font_color",Overlay.CORAL if bad else Color("b8cddb"))
	return not bad


# Another map: nothing that pointed into the old one means anything here.
func _follow_world() -> void:
	if wb.applied.is_empty() or wb.busy(): return
	var now: int = wb.host.last_uploaded_world_generation
	if now == _world: return
	var was := _world
	_world = now
	planes.forget()
	checks.seen = {}
	if was < 0: return
	selection.clear()
	draft = {}
	last = {}
	corner = NOWHERE
	if not lifted.is_empty():
		_let_go()
	if opened: show_page(page if page in ["select","shelf","brush","net","fill","check","try"] else "select")


func _process(delta: float) -> void:
	if studio.scene_mode: close(); return
	_follow_world()
	if maker() != null: maker().process(delta)
	if in_hand() and corner != NOWHERE and not wb.busy():
		_rest += delta
		_hold_on()
		if found.get("corner",NOWHERE) != corner or found.get("fence",{}) != placement.fence(): _look()
	if page == "try": variants.refresh()


## Something would go in where it is shown: on the Place page, or a drawn stroke.
func in_hand() -> bool: return not piece.is_empty() and (page == "place" or (maker() != null and pinned))


## The page that is drawing something, if the one that is open does.
func maker(id := page) -> RefCounted: return {"brush":brushes,"net":nets,"fill":fills}.get(id)


func show_page(id: String) -> void:
	var was: RefCounted = maker()
	if was != null and id != page:
		# The stroke is let go. What was just taken in hand is not.
		page = id
		was.clear()
		if id != "place":
			pinned = false
			corner = NOWHERE
			_let_go()
	if maker(id) != null and was != maker(id):
		_let_go()
		policy = Placement.POLICY.duplicate()
	# What a stroke asked of its place is not asked of anything else.
	elif was != null and maker(id) == null: policy = Placement.POLICY.duplicate()
	if id == "piece" and not pick_up(): id = "select"
	# Turning to another page lets go of a piece being moved. It is still where it was.
	if id != "place" and not lifted.is_empty(): _let_go()
	if id == "place" and piece.is_empty():
		say("Pick a piece from the shelf first.",true)
		id = "shelf"
	page = id
	mark = ""
	drag = {}
	_rest = 0.0
	if id == "shelf": fill_shelf()
	if id == "place" and wb.strata_play_edit_reason() != "" and is_instance_valid(wb.strata) and wb.strata.active_layer() != "play": wb.strata.select_layer("play")
	_sync()


func _let_go() -> void:
	grab = NOWHERE
	lifted = {}
	source = {}
	piece = {}
	corner = NOWHERE
	pinned = false
	placement.lift({},Rect2i())


func _stock_name(id: int) -> String: return "open space" if id == 0 else str(wb.host.material_name(id)).capitalize()


func _sync() -> void:
	for id: String in PAGES:
		_tabs[id].set_pressed_no_signal(id == page)
		_pages[id].visible = id == page
	match page:
		"select": _sync_select()
		"piece": _sync_piece()
		"place": _sync_place()
		"brush","net","fill": maker().sync()
		"check": checks.sync()
		"try": variants.sync()
	overlay.queue_redraw()


# ---- select ----------------------------------------------------------------------------------

func _build_select(box: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for id: String in TOOLS: _ui[id] = _button(grid,id.capitalize(),func() -> void:
		tool = id
		_sync(),TOOLS[id]+KEYS_HELP,true)
	_ui.mask_row = _row(box)
	_button(_ui.mask_row,"−",func() -> void:
		mask_size = maxi(1,mask_size-2)
		_sync(),"Smaller")
	_ui.mask_size = _value(_ui.mask_row)
	_button(_ui.mask_row,"+",func() -> void:
		mask_size = mini(64,mask_size+2)
		_sync(),"Larger")
	_ui.flood_layer = _choice(box,LAYER_PICKS,func(i: int) -> void: flood_layer = i,"Which layer the click looks at")
	var line := _row(box)
	_ui.edit_row = line
	_button(line,"Wider",func() -> void: _chosen(selection.grow(2)),"Two cells more all round")
	_button(line,"Tighter",func() -> void: _chosen(selection.grow(-2)),"Two cells less all round")
	_button(line,"Crop",func() -> void:
		selection.crop(planes)
		_chosen(""),"Only as large as what is drawn in it")
	_ui.alone = _button(line,"Alone",func() -> void:
		alone = _ui.alone.button_pressed,"Shade everything else",true)
	_ui.sum = _text(box,4)
	line = _row(box)
	_ui.take = _button(line,"Look inside",show_page.bind("piece"),"See what it is made of and how it joins. Enter")
	_ui.hand = _button(line,"Place a copy",copy_in_hand,"Take a copy in hand without keeping it. Ctrl+D")
	line = _row(box)
	_ui.wipe = _button(line,"Clear it",clear_selected,"Take this part out of the map, its lamps and ties too. Delete")
	_ui.move = _button(line,"Move it",move_selected,"Take it in hand. It stays here until you put it down, and then goes in one step. Esc leaves it. G")
	line = _row(box)
	_button(line,"Last placed",select_last,"Select the piece you placed last, to change it or keep a version")
	_button(line,"None",func() -> void:
		selection.clear()
		_sync(),"Drop the selection. Esc")
	parts_list.build(box)
	line = _row(box)
	_button(line,"Undo",func() -> void: wb.paint_editor.undo(),"Ctrl+Z")
	_button(line,"Redo",func() -> void: wb.paint_editor.redo(),"Ctrl+Y")


func _sync_select() -> void:
	for id: String in TOOLS: _ui[id].set_pressed_no_signal(id == tool)
	_ui.mask_row.visible = tool == "mask"
	_ui.mask_size.text = "%d cells across" % (mask_size*2+1)
	_ui.flood_layer.visible = tool == "same"
	_ui.alone.set_pressed_no_signal(alone)
	_read_selection()
	parts_list.sync()


func _read_selection() -> void:
	var on := selection.area.has_area()
	for id: String in ["take","hand","wipe","move"]: _ui[id].disabled = not on
	var marks: Array = parts_list.held().filter(Marks.is_mark)
	if not on and not marks.is_empty():
		_ui.sum.text = "\n".join(marks.slice(0,3).map(func(r: Dictionary) -> String: return "%s · %d cells changed%s" % [r.title,Marks.count(r),"" if r.parent.is_empty() else ", on “%s”" % Groups.find(Groups.of(wb.applied),r.parent).get("title","")]))
		say("It changes what is there and goes along with it. Rework changes it, Take off gives back what was under it.")
		return
	if not on:
		_ui.sum.text = "Nothing selected." if not Groups.of(wb.applied).is_empty() else "Nothing selected. New here? Take a piece from the Shelf, or draw a stroke with Brush. One Ctrl+Z takes either back."
		say(TOOLS[tool]+KEYS_HELP)
		return
	if not pick_up():
		_ui.sum.text = "%d × %d" % [selection.area.size.x,selection.area.size.y]
		return
	_ui.sum.text = "%d × %d · %s" % [selection.area.size.x,selection.area.size.y,_contents(draft)]


func _contents(asset: Dictionary) -> String: return "\n".join(Assembly.owners(asset).map(func(o: String) -> String: return "%s · %s" % [Assembly.OWNER_NAMES[o],Assembly.part_line(asset,o)]))


## Reads the selection again when it or the map has changed. What the author said about the piece stays.
func pick_up() -> bool:
	if not selection.area.has_area(): return say("Select a part of the map first.",true)
	var key := hash([selection.edition,skip,behind,placement.fence()])
	if not draft.is_empty() and key == _seen: return true
	var got := Capture.take(wb,planes,selection.area,selection.mask,skip,"Untitled piece",selection.rear,behind,selection.layers,selection.named)
	if got.has("error"):
		draft = {}
		return say(got.error,true)
	var had := draft
	draft = got.asset
	relations = got.relations
	blocked = got.blocked
	pieces = got.pieces
	_seen = key
	if had.is_empty() or had.size != draft.size: had = last.piece if not last.is_empty() and last.area == selection.area else {}
	if not had.is_empty(): _carry(had)
	return true


# The same area read again keeps its title, sockets and rules. Support sockets come from the ties.
func _carry(had: Dictionary) -> void:
	for key: String in ["title","note","category","tags","origin","protect","clearance","fixed"]: if had.has(key): draft[key] = had[key]
	var own: Array = had.sockets.filter(func(s: Dictionary) -> bool: return not s.has("join"))
	draft.sockets = draft.sockets.filter(func(s: Dictionary) -> bool: return s.has("join") or not own.any(func(o: Dictionary) -> bool: return o.id == s.id))+own
	if had.has("fit"):
		draft.fit = had.fit
		if not Assembly.fit_problem(draft).is_empty(): draft.erase("fit")


func select_last() -> void:
	if last.is_empty(): say("Nothing has been placed on this map yet.",true); return
	var rows: Array = Groups.of(wb.applied)
	if last.get("kept",false) and not rows.any(func(r: Dictionary) -> bool: return Groups.rect(r) == last.area): say("What was placed last is no longer there. Ctrl+Y may bring it back.",true); return
	for i: int in range(rows.size()-1,-1,-1):
		if rows[i].parent.is_empty() and Groups.rect(rows[i]) == last.area: select_piece(rows[i]); return
	selection.box(last.area)
	draft = {}
	show_page("select")


## A remembered piece, cell for cell on each layer, with the ties and lamps it names.
func select_piece(row: Dictionary) -> void:
	select_pieces([row])


func look_at(area: Rect2i) -> void:
	var extent := Placement.Setup.extent_of(wb.applied)
	var size_ := Vector2i(maxi(area.size.x*2,320),maxi(area.size.y*2,180)).min(extent)
	wb._select_camera_mode(0)
	wb._set_view(Vector2((area.get_center()-size_/2).clamp(Vector2i.ZERO,extent-size_)),size_)


## The selection is about to be made again or to give way. It stays where it is until then.
## `same`: what comes is this piece still, and keeps its name.
func take_down(same := true) -> bool:
	if not pick_up(): return false
	if not blocked.is_empty(): return say("%s %s" % [blocked[0].id,blocked[0].why],true)
	var why := _tethered()
	if not why.is_empty(): return say(why,true)
	lifted = {"asset":draft.duplicate(true),"area":selection.area,"fence":placement.fence(),"gone":false,"pieces":pieces.ids.duplicate(),"whole":pieces.whole,"crew":pieces.get("crew",[]).duplicate(),"instead":true,"same":same and not str(pieces.whole).is_empty()}
	var view := Rect2i(Vector2i(wb.host.presentation_camera_origin().floor()),wb.host.current_view_size)
	if not view.grow(-8).intersects(selection.area): look_at(selection.area)
	return true


## Another piece where the selection stands. The old one goes and the new one comes in one step.
func put_instead(asset: Dictionary, at := NOWHERE) -> bool:
	if not take_down(false): return false
	corner = at if at != NOWHERE else Transaction.Groups.instead(draft,asset,selection.area.position)
	take_in_hand(asset,true)
	pin_at(corner)
	return true


## Several remembered pieces as one selection.
func select_pieces(rows: Array) -> void:
	if rows.is_empty(): return
	_hold_rows(rows)
	show_page("select")


func _hold_rows(rows: Array) -> void:
	parts_list.chosen = rows.map(func(r: Dictionary) -> String: return r.id)
	parts_list.taken = hash(rows)
	if rows.all(Marks.is_mark):
		# Nothing of its own to take in hand.
		selection.clear()
		skip = []
		behind = {}
		draft = {}
		return
	var got := Groups.together(rows)
	selection.whole(got.area,got.masks,got.named)
	skip = []
	behind = {}
	draft = {}


func copy_in_hand() -> void:
	if not pick_up(): return
	if not blocked.is_empty(): say("%s %s" % [blocked[0].id,blocked[0].why],true); return
	take_in_hand(draft)


func _clear() -> bool:
	if not pick_up(): return false
	if not blocked.is_empty(): return say("%s %s" % [blocked[0].id,blocked[0].why],true)
	var area := selection.area
	var plan := placement.removal(draft,area,pieces.get("crew",[]))
	if not plan.ok: return say(plan.conflicts[0].why,true)
	_waiting = {"what":"clear"}
	_serial += 1
	return _send(Transaction.clearing(wb,plan,area,draft,placement.fence,pieces.ids),plan)


# One edit, by the owner that can do all of it: PAINT, or PAINT and then the cast.
func _send(parts: RefCounted, plan: Dictionary) -> bool:
	var ok: bool = placement.crew().commit(parts,plan.play.cells,plan.play.expected,plan.title,plan.crew,_serial) if plan.has("crew") else wb.paint_editor.commit_assembly(parts,plan.play.cells,plan.play.expected,plan.title,_serial)
	if not ok: _waiting = {}
	return ok or say(str(wb.paint_editor._message),true)


func clear_selected() -> void: _clear()


## The selection in hand, and still on the map. Only an accepted place clears where it stood.
func move_selected() -> void:
	if not pick_up(): return
	var why := _tethered()
	if not why.is_empty(): say(why,true); return
	lifted = {"asset":draft.duplicate(true),"area":selection.area,"fence":placement.fence(),"gone":false,"pieces":pieces.ids.duplicate(),"whole":pieces.whole,"crew":pieces.get("crew",[]).duplicate()}
	corner = selection.area.position
	take_in_hand(draft,true)


# What holds the selection to the rest of the map, or the rest to it. A copy can name such a thing
# and leave it; moving the piece would have to cut it.
func _tethered() -> String: return tether(relations,blocked)


static func tether(relations: Array, blocked: Array) -> String:
	for row: Dictionary in blocked: return "%s: %s" % [row.id,row.why]
	for row: Dictionary in relations:
		if row.kind == Capture.Kind.SOCKET: return "%s hangs from outside the selection. Select its support too, or place a copy." % row.id
		if row.kind != Capture.Kind.LEFT_OUT or row.why == "Left out by you.": continue
		if row.owner == "structures": return "%s holds something outside the selection. Select that too, or place a copy." % row.id
		if row.owner == "gear" and str(row.id).begins_with("Link"): return "%s watches a place outside the selection. Select that too, or place a copy." % row.id
	return ""


# Edits elsewhere do not matter to a piece in hand. An edit to the piece itself does.
func _hold_on() -> void:
	# While an edit is under way its owners are not all done. Ask when they are.
	if lifted.is_empty() or lifted.gone or wb.busy() or lifted.fence == placement.fence(): return
	var got := Capture.take(wb,planes,lifted.area,selection.mask,skip,"Untitled piece",selection.rear,behind,selection.layers,selection.named)
	lifted.fence = placement.fence()
	lifted.gone = selection.area != lifted.area or got.has("error") or not got.blocked.is_empty() \
		or ["play","rear","lights","structures"].any(func(key: String) -> bool: return got.asset[key] != lifted.asset[key])
	_stale()


# ---- piece -----------------------------------------------------------------------------------

func _build_piece(box: VBoxContainer) -> void:
	_ui.parts = VBoxContainer.new()
	box.add_child(_ui.parts)
	_ui.stock = _choice(box,["What it is made of"],func(i: int) -> void:
		var key: String = _ui.stock.get_item_metadata(i) if i > 0 else ""
		if key.is_empty(): return
		if behind.has(key): behind.erase(key)
		else: behind[key] = true
		if not pick_up(): behind.erase(key)
		_sync.call_deferred(),"Pick a stock to leave it behind, or to take it along again")
	_ui.invert = _button(box,"The other stocks instead",func() -> void:
		var all := Assembly.stocks(draft).map(func(r: Array) -> String: return "%s:%d" % [r[0],r[1]])
		if behind.is_empty(): return
		var was := behind
		behind = {}
		for key: String in all: behind[key] = true
		if not pick_up(): behind = was
		_sync.call_deferred(),"Keep only what was left behind, and leave the rest")
	_ui.story = _text(box,2)
	studio._title(box,"How it joins")
	var bar := GridContainer.new()
	bar.columns = 3
	box.add_child(bar)
	for id: String in MARKS: _ui["mark_"+id] = _button(bar,{"socket":"Socket","protect":"Protect","clear":"Keep open","module":"Repeat","origin":"Handle"}[id],func() -> void:
		mark = "" if mark == id else id
		_sync(),MARKS[id],true)
	_ui.kind = _choice(bar,["Edge","Pipe","Decor","Mount"],func(_i: int) -> void: pass,"Edge: solid against solid. Pipe: the opening goes on. Decor: only looks joined. Mount: sits on something solid.")
	_ui.family = _field(box,"Family, such as deck",24)
	_ui.family.tooltip_text = "Sockets of one family join. Pieces that share it can be laid as a run."
	_ui.rules = _text(box,2)
	studio._title(box,"Keep it")
	_ui.title = _field(box,"Name",64)
	_ui.title.text_submitted.connect(func(_t: String) -> void: keep())
	var line := _row(box)
	_ui.category = _field(line,"Category",32)
	_ui.tags = _field(line,"tags, comma",120)
	line = _row(box)
	_ui.keep = _button(line,"Keep on shelf",keep,"Save it as a piece you can place on any map")
	_ui.keep.modulate = Overlay.MINT
	_button(line,"Place a copy",copy_in_hand,"Take a copy in hand without keeping it")


func _sync_piece() -> void:
	for child: Node in _ui.parts.get_children():
		_ui.parts.remove_child(child)
		child.queue_free()
	var shown: Array = Assembly.owners(draft)
	for id: String in ["play"]+Assembly.REAR+["lights","structures","surfaces","crew","gear"]:
		if id not in shown and id not in skip: continue
		var line := CheckBox.new()
		line.focus_mode = FOCUS_NONE
		line.clip_text = true
		line.text = "%s · %s" % [Assembly.OWNER_NAMES[id],Assembly.part_line(draft,id) if id in shown else "left out"]
		line.button_pressed = id in shown
		line.tooltip_text = line.text
		line.toggled.connect(func(on: bool) -> void:
			if on: skip.erase(id)
			else: skip.append(id)
			if not pick_up(): skip.erase(id)
			_sync.call_deferred())
		_ui.parts.add_child(line)
	_fill_stock(_ui.stock,"What it is made of",Assembly.stocks(draft),behind,"left behind")
	var told := PackedStringArray()
	for row: Dictionary in blocked: told.append("✕ %s: %s" % [row.id,row.why])
	for row: Dictionary in relations:
		if row.kind == Capture.Kind.SOCKET: told.append("↗ %s: %s" % [row.id,row.why])
		elif row.kind == Capture.Kind.LEFT_OUT and row.why != "Left out by you.": told.append("– %s: %s" % [row.id,row.why])
	for row: Dictionary in Capture.works(draft,relations): told.append("%s %s · %d · %s" % [{"along":"●","stays":"○","refused":"✕"}[row.goes],row.part,row.n,{"along":"goes along","stays":"stays here","refused":"not in one step"}[row.goes]])
	_ui.story.text = "\n".join(told.slice(0,8)) if not told.is_empty() else "Complete in itself."
	_ui.story.tooltip_text = "\n".join(told+PackedStringArray(Capture.works(draft,relations).map(func(r: Dictionary) -> String: return "%s: %s" % [r.part,r.why])))
	for id: String in MARKS: _ui["mark_"+id].set_pressed_no_signal(mark == id)
	var open: int = draft.sockets.filter(func(s: Dictionary) -> bool: return not s.has("join")).size()
	_ui.rules.text = "%d sockets · %d supports\n%s" % [open,draft.sockets.size()-open,"Repeats 1–%d times" % int(draft.fit.most) if draft.has("fit") else "One size"]
	if not _ui.title.has_focus(): _ui.title.text = "" if draft.title == "Untitled piece" else draft.title
	if not _ui.category.has_focus(): _ui.category.text = "" if draft.category == "Unsorted" else draft.category
	if not _ui.tags.has_focus(): _ui.tags.text = ", ".join(draft.tags)
	_ui.keep.disabled = not blocked.is_empty()
	say("%s cannot come along yet. See below." % blocked[0].id if not blocked.is_empty() else MARKS[mark] if not mark.is_empty() else "Untick what should stay behind.",not blocked.is_empty())


# A list of stocks with their colours. The ones in `changed` stay listed, with what became of them.
func _fill_stock(pick: OptionButton, title: String, rows: Array, changed: Dictionary, said: String) -> void:
	pick.clear()
	pick.add_item("%s · %d" % [title,rows.size()])
	var shown: Array = changed.keys().map(func(key: String) -> Array: return [key.get_slice(":",0),int(key.get_slice(":",1)),0])+rows
	for row: Array in shown.slice(0,40):
		var key := "%s:%d" % [row[0],row[1]]
		if row[2] > 0 and changed.has(key): continue
		var name_: String = studio._name_of(row[1])
		pick.add_icon_item(studio._swatch(row[1]),"%s · %s%s" % [name_,{"play":"Play","scripted":"Rear","background":"Back","effects":"FX"}[row[0]]," · "+said if changed.has(key) else " · %d" % row[2]])
		pick.set_item_metadata(pick.item_count-1,key)
	pick.select(0)


func _describe() -> void:
	var title: String = _ui.title.text.strip_edges()
	draft.title = title if not title.is_empty() else "Untitled piece"
	draft.category = _ui.category.text.strip_edges() if not _ui.category.text.strip_edges().is_empty() else "Unsorted"
	draft.tags = []
	for tag: String in _ui.tags.text.split(",",false):
		if not tag.strip_edges().is_empty() and draft.tags.size() < 16: draft.tags.append(tag.strip_edges().left(24))


func keep(replace := false) -> bool:
	if not pick_up() or not blocked.is_empty(): return false
	_describe()
	if draft.title == "Untitled piece":
		_ui.title.grab_focus()
		return say("Give it a name.",true)
	# A version of something on the shelf says which one it came from.
	if not last.is_empty() and last.area == selection.area: draft.provenance.parent = last.digest
	var kept := draft.duplicate(true)
	if not replace and FileAccess.file_exists(library.path_of(kept.title)):
		_ask("Replace the piece “%s” on the shelf?\nCopies already placed on maps stay as they are." % kept.title,func() -> void: keep(true))
		return false
	var done := library.save(kept,await _photograph(selection.area),replace)
	if done.has("error"): return say(done.error,true)
	say("Kept “%s”. Find it on the shelf, on any map." % kept.title)
	return true


## The lit picture of the area itself, when it is all in view. Otherwise the shelf draws it flat.
func _photograph(area: Rect2i) -> Image:
	if DisplayServer.get_name() == "headless": return null
	var box := Rect2(overlay.to_screen(Vector2(area.position)),Vector2.ZERO)
	box.end = overlay.to_screen(Vector2(area.end))
	if not wb.host.view_content_rect().encloses(box) or box.size.x < 24 or box.size.y < 24: return null
	overlay.hide()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	overlay.visible = opened
	var at: Transform2D = wb.host.world_view.get_global_transform_with_canvas()
	var cut := Rect2i(Rect2(at*box.position,at.basis_xform(box.size))).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	if not cut.has_area(): return null
	image = image.get_region(cut)
	image.convert(Image.FORMAT_RGB8)
	var factor := minf(1.0,384.0/maxi(cut.size.x,cut.size.y))
	if factor < 1.0: image.resize(maxi(1,roundi(cut.size.x*factor)),maxi(1,roundi(cut.size.y*factor)),Image.INTERPOLATE_LANCZOS)
	return image


func _ask(text: String, yes: Callable) -> void:
	if not is_instance_valid(_dialog):
		_dialog = ConfirmationDialog.new()
		_dialog.title = "Worldsmith"
		add_child(_dialog)
	for c: Dictionary in _dialog.confirmed.get_connections(): _dialog.confirmed.disconnect(c.callable)
	_dialog.confirmed.connect(yes,CONNECT_ONE_SHOT)
	_dialog.dialog_text = text
	_dialog.popup_centered()


func _mark_at(cell: Vector2i, button: int) -> void:
	var local := cell-selection.area.position
	if not Rect2i(Vector2i.ZERO,selection.area.size).has_point(local): say("Mark inside the piece.",true); return
	if mark == "origin": draft.origin = [local.x,local.y]
	elif button == MOUSE_BUTTON_RIGHT:
		draft.sockets = draft.sockets.filter(func(s: Dictionary) -> bool: return s.has("join") or Vector2(s.at[0]-local.x,s.at[1]-local.y).length() > 6.0)
	else:
		for socket: Dictionary in draft.sockets:
			if socket.has("join") or Vector2(socket.at[0]-local.x,socket.at[1]-local.y).length() > 3.0: continue
			socket.facing = Assembly.FACINGS[(Assembly.FACINGS.find(socket.facing)+1)%4]
			_sync()
			return
		# It faces out of the nearest side, for the shape of the piece. Another click turns it.
		var spot := (Vector2(local)+Vector2(0.5,0.5))/Vector2(selection.area.size)
		var gaps := [1.0-spot.x,1.0-spot.y,spot.x,spot.y]
		var side := gaps.find(gaps.min())
		var n := 1
		while draft.sockets.any(func(s: Dictionary) -> bool: return s.id == "%s %d" % [Assembly.FACINGS[side],n]): n += 1
		if draft.sockets.size() >= Assembly.MOST_SOCKETS: say("That is as many sockets as a piece can have.",true); return
		draft.sockets.append({"id":"%s %d" % [Assembly.FACINGS[side],n],"at":[local.x,local.y],"facing":Assembly.FACINGS[side],"kind":["edge","pipe","decor","mount"][_ui.kind.selected]}.merged(_measured(local,Assembly.FACINGS[side]),true))
	_sync()


# How wide the face is where it was clicked: the solid for an edge, the opening for a pipe.
func _measured(at: Vector2i, facing: String) -> Dictionary:
	var kind: String = ["edge","pipe","decor","mount"][_ui.kind.selected]
	var out := {}
	var family: String = _ui.family.text.strip_edges().to_lower()
	if not family.is_empty(): out.family = family
	var along := Vector2i.DOWN if facing in ["left","right"] else Vector2i.RIGHT
	var from: Vector2i = selection.area.position
	var solid := func(p: Vector2i) -> bool: return planes.at("play",from+p) != 0
	var room := Rect2i(Vector2i.ZERO,selection.area.size)
	if kind not in ["edge","pipe"] or solid.call(at) != (kind == "edge"): return out
	var low := at
	var high := at
	while room.has_point(low-along) and solid.call(low-along) == (kind == "edge"): low -= along
	while room.has_point(high+along) and solid.call(high+along) == (kind == "edge"): high += along
	var span := absi(high.x-low.x)+absi(high.y-low.y)+1
	# An opening with no wall on one side is not a bore.
	if span > 256 or (kind == "pipe" and not (room.has_point(low-along) and room.has_point(high+along))): return out
	var middle := low+along*((span-1)/2)
	out.merge({"span":span,"at":[middle.x,middle.y]})
	if kind == "edge":
		var stock := CyberMaterialFinish.material_of(planes.at("play",from+at))
		for name_: String in Assembly.STOCKS: if stock in Assembly.STOCKS[name_]: out.stock = name_
	return out


func _mark_box(box: Rect2i) -> void:
	box = box.intersection(selection.area)
	if not box.has_area(): return
	box.position -= selection.area.position
	match mark:
		"protect": draft.protect.append([box.position.x,box.position.y,box.size.x,box.size.y])
		"clear": draft.clearance.append([box.position.x,box.position.y,box.size.x,box.size.y])
		"module":
			var across := box.size.x < box.size.y if selection.area.size.x >= box.size.x*2 else selection.area.size.x >= selection.area.size.y
			var from := box.position.x if across else box.position.y
			var wide := box.size.x if across else box.size.y
			var long := selection.area.size.x if across else selection.area.size.y
			draft.fit = {"axis":"x" if across else "y","from":from,"to":from+wide,"least":1,"most":clampi((Assembly.SIDE-long)/wide+1,2,16)}
			var why := Assembly.fit_problem(draft)
			if not why.is_empty():
				draft.erase("fit")
				_sync()
				say(why,true)
				return
	_sync()


# ---- shelf -----------------------------------------------------------------------------------

func _build_shelf(box: VBoxContainer) -> void:
	_ui.find = _field(box,"Name, tag, socket or part",48)
	_ui.find.clear_button_enabled = true
	_ui.find.text_changed.connect(func(_t: String) -> void: _list())
	var facets := GridContainer.new()
	facets.columns = 2
	box.add_child(facets)
	_ui.group = _choice(facets,["Everything"],func(_i: int) -> void: _list(),"Which part of the shelf")
	_ui.fits = _choice(facets,["Fits anything","Fits the selection","Fits what I see"],func(_i: int) -> void: _list(),"Only what could join an open socket there, turned if need be")
	_ui.made = _choice(facets,["Made of anything"]+MADE.map(func(m: String) -> String: return "Made of "+m),func(_i: int) -> void: _list())
	_ui.does = _choice(facets,["Does anything"]+DOES.map(func(d: String) -> String: return d[0].to_upper()+d.substr(1)),func(_i: int) -> void: _list())
	_ui.one = _button(facets,"One of each",_list,"Show a piece once for all its variants: what has the same name up to the comma",true)
	_ui.items = ItemList.new()
	_ui.items.name = "Pieces"
	_ui.items.custom_minimum_size.y = 190
	_ui.items.size_flags_vertical = SIZE_EXPAND_FILL
	_ui.items.fixed_icon_size = Vector2i(72,48)
	_ui.items.allow_reselect = true
	_ui.items.item_selected.connect(func(_i: int) -> void: _describe_entry())
	_ui.items.item_activated.connect(func(_i: int) -> void: place_entry())
	box.add_child(_ui.items)
	_ui.preview = TextureRect.new()
	_ui.preview.custom_minimum_size.y = 128
	_ui.preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ui.preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ui.preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui.preview.tooltip_text = "Its layers as drawn. Click to see it mirrored."
	_ui.preview.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _ui.preview.flip_h = not _ui.preview.flip_h)
	box.add_child(_ui.preview)
	_ui.inks = _row(box)
	_ui.look = _choice(box,["As it was made"],func(i: int) -> void:
		look = "" if i == 0 else _ui.look.get_item_text(i)
		_describe_entry(),"Look at the shelf in a palette. A piece is taken in hand in it too.")
	_ui.about = _text(box,4)
	var line := _row(box)
	_ui.use = _button(line,"Place",place_entry,"Take it in hand. Double-click does the same")
	_ui.use.modulate = Overlay.MINT
	_ui.instead = _button(line,"Swap in",func() -> void:
		var entry := entry_now()
		if entry.is_empty() or entry.kind not in ["piece","mechanism"]: return
		var got := Library.read(entry.path) if entry.kind == "piece" else Mechanisms.make(Mechanisms.fresh(entry.mechanism))
		if got.has("error"): say(got.error,true)
		else: put_instead(got.asset),"Put it where the selection stands, in one step. Sockets are lined up where both have them.")
	_ui.star = _button(line,"★",func() -> void:
		var entry := entry_now()
		if not entry.is_empty():
			library.mark(entry,not entry.favourite)
			fill_shelf(),"Keep it at the top",true)
	_ui.form = MenuButton.new()
	_ui.form.flat = false
	_ui.form.focus_mode = Control.FOCUS_NONE
	_ui.form.tooltip_text = "The forms this piece has had. Look at one, place it, or make it the present one again."
	line.add_child(_ui.form)
	_ui.form.about_to_popup.connect(_fill_forms)
	_ui.form.get_popup().index_pressed.connect(func(i: int) -> void: show_form(str(_ui.form.get_popup().get_item_metadata(i))))
	var more := MenuButton.new()
	more.text = "More ▾"
	more.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(more)
	for text: String in ["Duplicate","Rename…","Export to a file…","Import a file…","Move to trash","Make this form the present one"]: more.get_popup().add_item(text)
	more.get_popup().index_pressed.connect(_more)


## The picked piece in the form and the colours that are being looked at. {} or {"error"} if it cannot be.
func asset_now() -> Dictionary:
	var entry := entry_now()
	if entry.is_empty() or not entry.error.is_empty(): return {}
	var got := {}
	if entry.kind == "piece": got = Library.read(entry.path) if form.is_empty() else {"asset":library.form(form)}
	elif entry.kind == "mechanism": got = Mechanisms.make(Mechanisms.fresh(entry.mechanism))
	if got.has("error"): return got
	if got.get("asset",{}).is_empty(): return {"error":"That form is not kept on this computer."}
	return got


func _dressed(asset: Dictionary) -> Dictionary:
	var row: Dictionary = library.palettes().get(look,Palettes.bundled().get(look,{}))
	return asset if look.is_empty() or not Palettes.problem(row).is_empty() else Assembly.repainted(asset,Palettes.swaps_for(asset,row))


func _fill_forms() -> void:
	var menu: PopupMenu = _ui.form.get_popup()
	menu.clear()
	var entry := entry_now()
	if entry.get("kind","") != "piece" or not entry.error.is_empty(): return
	var now: String = library.digest_of(entry)
	var rows: Array = library.forms(library.id_of(entry))
	if not rows.any(func(r: Dictionary) -> bool: return r.digest == now): rows.append({"n":0,"digest":now,"time":"","note":""})
	rows.reverse()
	for row: Dictionary in rows:
		menu.add_item(("Form %d" % row.n if row.n > 0 else "Form")+("  "+row.time if not row.time.is_empty() else "")+("  ·  now" if row.digest == now else "")+("  ·  "+row.note if not row.note.is_empty() else ""))
		menu.set_item_metadata(menu.item_count-1,"" if row.digest == now else row.digest)


func show_form(digest: String) -> void:
	form = digest
	_describe_entry()


func entry_now() -> Dictionary:
	var at: PackedInt32Array = _ui.items.get_selected_items()
	return _ui.items.get_item_metadata(at[0]) if not at.is_empty() else {}


func fill_shelf() -> void:
	library.refresh()
	var was: String = _ui.group.get_item_text(_ui.group.selected) if _ui.group.selected >= 0 else ""
	_ui.look.clear()
	_ui.look.add_item("As it was made")
	for name_: String in library.palettes().keys()+Palettes.bundled().keys(): _ui.look.add_item(name_)
	for i: int in _ui.look.item_count: if _ui.look.get_item_text(i) == look: _ui.look.select(i)
	_ui.group.clear()
	_ui.group.add_item("Everything")
	_ui.group.add_item("★ Favourites")
	var groups := {}
	for entry: Dictionary in library.entries: groups[entry.category] = true
	var names := groups.keys()
	names.sort()
	for name_: String in names: _ui.group.add_item(name_)
	for i: int in _ui.group.item_count: if _ui.group.get_item_text(i) == was: _ui.group.select(i)
	_list()


func _list() -> void:
	var held := entry_now()
	var items: ItemList = _ui.items
	items.clear()
	var group: String = ["","★"][_ui.group.selected] if _ui.group.selected < 2 else _ui.group.get_item_text(_ui.group.selected)
	var facets := {"made":MADE[_ui.made.selected-1] if _ui.made.selected > 0 else "","does":DOES[_ui.does.selected-1] if _ui.does.selected > 0 else "","fits":[]}
	if _ui.fits.selected > 0:
		facets.fits = open_sockets(_ui.fits.selected == 2)
		if facets.fits.is_empty(): facets.fits = [{"kind":"none"}]
	var found := library.entries.filter(func(e: Dictionary) -> bool: return Library.matches(e,_ui.find.text,group) and Library.suits(e,facets)) as Array
	var kin := {}
	for entry: Dictionary in found: kin[_kin(entry)] = int(kin.get(_kin(entry),0))+1
	var shown := {}
	for entry: Dictionary in found:
		if _ui.one.button_pressed and shown.has(_kin(entry)): continue
		shown[_kin(entry)] = true
		var more: String = "  +%d" % (kin[_kin(entry)]-1) if _ui.one.button_pressed and kin[_kin(entry)] > 1 else ""
		var i := items.add_item(("★ " if entry.favourite else "")+(entry.title if more.is_empty() else str(entry.title).get_slice(",",0)+more),_icon(entry))
		items.set_item_metadata(i,entry)
		items.set_item_tooltip(i,entry.line if entry.error.is_empty() else entry.error)
		if not entry.error.is_empty(): items.set_item_custom_fg_color(i,Overlay.CORAL)
		if held.get("key","") == entry.key: items.select(i)
	_describe_entry()


static func _kin(entry: Dictionary) -> String: return "%s:%s:%s" % [entry.kind,entry.category,str(entry.title).get_slice(",",0)]


## Sockets nothing has met yet: of the selected pieces, or of all that is in view.
func open_sockets(in_view := false) -> Array:
	var all := placement.sockets_here()
	var view := Rect2i(Vector2i(wb.host.presentation_camera_origin().floor()),wb.host.current_view_size)
	return all.filter(func(a: Dictionary) -> bool:
		if a.kind == "mount" or all.any(func(b: Dictionary) -> bool: return b.group != a.group and Assembly.mates(a,b)): return false
		return view.has_point(Vector2i(int(a.at[0]),int(a.at[1]))) if in_view else a.group in parts_list.chosen)


func _show_entry(entry: Dictionary) -> void:
	for child: Node in _ui.inks.get_children():
		_ui.inks.remove_child(child)
		child.queue_free()
	_ui.preview.flip_h = false
	var asset: Dictionary = asset_now().get("asset",{})
	if not asset.is_empty(): asset = _dressed(asset)
	_ui.preview.visible = not asset.is_empty()
	if asset.is_empty(): _ui.preview.texture = null; return
	_ui.preview.texture = ImageTexture.create_from_image(Assembly.picture(asset,520))
	for row: Array in Assembly.stocks(asset).slice(0,10):
		var ink := ColorRect.new()
		ink.color = Assembly.ink(int(row[1]))
		ink.custom_minimum_size = Vector2(18,14)
		ink.tooltip_text = "%s · %s · %d cells" % [studio._name_of(row[1]),Assembly.OWNER_NAMES[row[0]],row[2]]
		_ui.inks.add_child(ink)


func _icon(entry: Dictionary) -> Texture2D:
	if not entry.has("icon"):
		var image := Library.picture(entry)
		if image != null:
			var factor := minf(144.0/image.get_width(),96.0/image.get_height())
			image.resize(maxi(1,roundi(image.get_width()*factor)),maxi(1,roundi(image.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
			image.convert(Image.FORMAT_RGBA8)
			var card := Image.create_empty(144,96,false,Image.FORMAT_RGBA8)
			card.fill(Color("0b141c"))
			card.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),(Vector2i(144,96)-image.get_size())/2)
			entry.icon = ImageTexture.create_from_image(card)
		else: entry.icon = null
	return entry.icon


func _describe_entry() -> void:
	var entry := entry_now()
	if entry.get("key","") != _form_of:
		_form_of = entry.get("key","")
		form = ""
	_ui.form.disabled = entry.get("kind","") != "piece" or not entry.error.is_empty()
	_ui.form.text = "Now ▾" if form.is_empty() else library.form_name(library.id_of(entry),form).capitalize()+" ▾"
	_ui.use.disabled = entry.is_empty() or not entry.error.is_empty()
	_ui.star.disabled = entry.is_empty()
	_ui.instead.disabled = entry.is_empty() or entry.kind not in ["piece","mechanism"] or not entry.error.is_empty() or not selection.area.has_area()
	_ui.star.set_pressed_no_signal(entry.get("favourite",false))
	_show_entry(entry)
	if entry.is_empty():
		_ui.about.text = "%d on the shelf." % library.entries.size()
		say("Select a part of a map and keep it, or pick a piece here.")
		return
	_ui.about.text = entry.line if entry.error.is_empty() else entry.error
	if entry.kind == "mechanism":
		_ui.use.text = "Place"
		say("Made to measure. Take it in hand and set its size.")
		return
	_ui.use.text = {"piece":"Place","cast":"Open Kits","art":"Open Parts"}[entry.kind]
	if entry.kind != "piece" or not entry.error.is_empty():
		say("Kept in its own format. This opens the panel it belongs to." if entry.error.is_empty() else "This piece cannot be used as it is.",not entry.error.is_empty())
		return
	var got := asset_now()
	if got.has("error"): say(got.error,true); return
	var asset: Dictionary = got.asset
	var joins := {}
	for socket: Dictionary in asset.sockets: joins[socket.kind] = joins.get(socket.kind,0)+1
	_ui.about.text += "\n%s%s%s" % ["Joins: "+", ".join(joins.keys().map(func(k: String) -> String: return "%d %s" % [joins[k],k]))+("" if entry.families.is_empty() else " ("+", ".join(entry.families)+")") if not joins.is_empty() else "No sockets"," · repeats 1–%d" % int(asset.fit.most) if asset.has("fit") else "","\nFrom "+str(asset.provenance.get("map","")) if asset.provenance.has("region") else ""]
	if not asset.note.is_empty(): _ui.about.text += "\n"+asset.note
	_ui.about.text += "\n"+_needs(entry,asset)
	if not form.is_empty():
		_ui.about.text = "Against the present form, this one has:\n"+Pieces.Revisions.words(Pieces.Revisions.differences(Library.read(entry.path).asset,asset))
		say("An earlier form. Place it as it was, or bring it back with More.")
		return
	say("Came with the program. Placing it makes your own copy." if entry.bundled else "Yours. Placed copies stand on their own.")


# What it brings, and what this map still has room for. How many of it stand here, and how many of
# those are behind the shelf.
func _needs(entry: Dictionary, asset: Dictionary) -> String:
	var out := PackedStringArray()
	if not asset.lights.is_empty() and is_instance_valid(wb.strata) and wb.strata.has_document():
		var room: int = Assembly.Lights.MOST-wb.strata.placed_lights().size()
		out.append("%d lamps, and room for %d%s" % [asset.lights.size(),room,": too few" if room < asset.lights.size() else ""])
	if not asset.structures.joins.is_empty(): out.append("%d ties" % asset.structures.joins.size())
	var id := library.id_of(entry)
	var here := Groups.of(wb.applied).filter(func(r: Dictionary) -> bool: return r.has("link") and (r.link.get("source","") == id if r.link.has("source") else r.link.title == entry.title)) as Array
	if not here.is_empty():
		var now := library.digest_of(entry)
		var old: int = here.filter(func(r: Dictionary) -> bool: return r.link.digest != now).size()
		return ("Brings "+" · ".join(out)+"\n" if not out.is_empty() else "")+"%d linked here%s" % [here.size(),", %d in an older form" % old if old > 0 else ""]
	return "Brings "+" · ".join(out) if not out.is_empty() else "Stands on its own."


func place_entry() -> void:
	var entry := entry_now()
	if entry.is_empty() or not entry.error.is_empty(): return
	match entry.kind:
		"cast": wb.actions.invoke("nav.kits")
		"art": wb.paint_editor.review.open()
		"mechanism": take_in_hand(Mechanisms.make(Mechanisms.fresh(entry.mechanism)).asset)
		_:
			var got := asset_now()
			if got.has("error"): say(got.error,true); return
			var digest := Assembly.digest(got.asset)
			library.keep(got.asset,library.id_of(entry))
			take_in_hand(got.asset,false,{"title":got.asset.title,"digest":digest,"source":library.id_of(entry)})
			if not look.is_empty() and page == "place": use_palette(look)


func _more(i: int) -> void:
	var entry := entry_now()
	if i == 3: _pick_file(false); return
	if entry.is_empty() or entry.kind != "piece": say("Pick a piece first.",true); return
	match i:
		0,1:
			_name_dialog(entry.title+(" copy" if i == 0 else ""),func(title: String) -> void:
				var done := {}
				if i == 1: done = library.rename(entry,title)
				else:
					var got := Library.read(entry.path)
					if got.has("asset"):
						got.asset.provenance.parent = Assembly.digest(got.asset)
						got.asset.title = title
						done = library.save(got.asset,Library.picture(entry))
					else: done = got
				fill_shelf()
				if done.has("error"): say(done.error,true))
		5:
			if form.is_empty(): say("Pick an earlier form first, beside the star.",true); return
			if entry.bundled: say("This came with the program. Place the earlier form, or duplicate it.",true); return
			var back := library.form(form)
			back.title = entry.title
			var done := library.save(back,null,true,"Back to "+library.form_name(library.id_of(entry),form))
			fill_shelf()
			say(done.error if done.has("error") else "That form is the present one again. What was there is kept as a form too.",done.has("error"))
		2: _pick_file(true)
		4: _ask("Move “%s” to the trash?\nCopies placed on maps stay." % entry.title,func() -> void:
			var why := library.remove(entry)
			fill_shelf()
			if not why.is_empty(): say(why,true))


func _name_dialog(title: String, done: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Name"
	var field := LineEdit.new()
	field.text = title
	field.max_length = 64
	field.custom_minimum_size.x = 280
	dialog.add_child(field)
	dialog.register_text_enter(field)
	dialog.confirmed.connect(func() -> void:
		done.call(field.text.strip_edges())
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	field.grab_focus()


func _pick_file(out: bool) -> void:
	if not is_instance_valid(_files):
		_files = FileDialog.new()
		_files.access = FileDialog.ACCESS_FILESYSTEM
		_files.add_filter("*.assembly.json","Worldsmith piece")
		_files.add_filter("*.json","JSON")
		add_child(_files)
		_files.file_selected.connect(func(path: String) -> void:
			if _files.file_mode == FileDialog.FILE_MODE_SAVE_FILE: export_piece(path)
			else: import_piece(path))
	_files.file_mode = FileDialog.FILE_MODE_SAVE_FILE if out else FileDialog.FILE_MODE_OPEN_FILE
	_files.title = "Export piece" if out else "Import piece"
	if out: _files.current_file = Library.slug(entry_now().title)+Library.EXTENSION
	_files.popup_centered_clamped(Vector2i(760,520),0.9)


## What is in hand, kept as a piece of its own. The one it came from stays as it is.
func shelve() -> void:
	if piece.is_empty(): return
	var held := piece.duplicate(true)
	_name_dialog(str(held.title),func(title: String) -> void: shelve_as(held,title))


func shelve_as(asset: Dictionary, title: String) -> bool:
	if title.is_empty(): return false
	asset.title = title
	if asset.has("recipe") and asset.recipe.get("kind","") == "brush" and "variation" not in asset.tags: asset.tags.append("variation")
	var done := library.save(asset,null)
	fill_shelf()
	return say(done.error,true) if done.has("error") else say("“%s” is on the shelf too." % title)


func export_piece(path: String) -> bool:
	var got := Library.read(entry_now().path)
	var why: String = str(got.get("error","")) if got.has("error") else Library.export_to(got.asset,path)
	return say(why,true) if not why.is_empty() else say("Exported to "+path.get_file())


func import_piece(path: String) -> bool:
	var got := Library.read(path)
	if got.has("error"): return say(got.error,true)
	var done := library.save(got.asset,null)
	fill_shelf()
	return say(done.error,true) if done.has("error") else say("“%s” is on the shelf." % got.asset.title)


# ---- place -----------------------------------------------------------------------------------

func _build_place(box: VBoxContainer) -> void:
	_ui.hand_name = studio._title(box,"Piece")
	var line := _row(box)
	_button(line,"⟲",turn.bind(-1),"Turn left. Shift+R")
	_button(line,"⟳",turn.bind(1),"Turn right. R")
	_ui.flip = _button(line,"Mirror",func() -> void:
		mirror = not mirror
		_make(),"Left becomes right. M",true)
	_button(line,"Drop",drop,"Down until it stands on something. End")
	layout.build(box)
	_ui.fit_row = _row(box)
	studio._label(_ui.fit_row).text = "Modules"
	_button(_ui.fit_row,"−",fit.bind(-1),"One fewer. [")
	_ui.fit_count = _value(_ui.fit_row)
	_button(_ui.fit_row,"+",fit.bind(1),"One more. ]")
	_ui.shape = VBoxContainer.new()
	box.add_child(_ui.shape)
	_ui.hold = VBoxContainer.new()
	box.add_child(_ui.hold)
	_ui.paint = _choice(box,["Repaint"],func(i: int) -> void:
		if i < 1: return
		var key: String = _ui.paint.get_item_metadata(i)
		if swaps.has(key): swaps.erase(key)
		else: swaps[key] = wb.paint_editor.paint_value()
		if not _make():
			swaps.erase(key)
			_make(),"Pick a stock of the piece to paint it with material A of the palette. Pick it again to undo that.")
	_ui.palette = MenuButton.new()
	_ui.palette.text = "Palette ▾"
	_ui.palette.flat = false
	_ui.palette.focus_mode = FOCUS_NONE
	_ui.palette.tooltip_text = "Repaint the whole piece in hand by a named palette. Finishes change only the look; another stock changes what it is, and that is said."
	box.add_child(_ui.palette)
	_ui.palette.about_to_popup.connect(func() -> void:
		var menu: PopupMenu = _ui.palette.get_popup()
		menu.clear()
		menu.add_item("As it came")
		menu.add_item("Keep this repaint…")
		for name_: String in library.palettes().keys()+Palettes.bundled().keys():
			menu.add_item(name_)
			var all := Palettes.bundled()
			all.merge(library.palettes(),true)
			var row := all[name_] as Dictionary
			var n := Palettes.swaps_for(source,row).size() if Palettes.problem(row).is_empty() else 0
			menu.set_item_tooltip(menu.item_count-1,"%s %s" % [row.get("about",""),"Changes %d paints of this piece." % n if n > 0 else "Names none of this piece's paints."])
			menu.set_item_disabled(menu.item_count-1,n == 0))
	_ui.palette.get_popup().index_pressed.connect(func(i: int) -> void:
		if i == 0: repaint({})
		elif i == 1: _name_dialog("",func(name_: String) -> void: if not name_.is_empty(): library.keep_palette(name_,palette_now()))
		else: use_palette(_ui.palette.get_popup().get_item_text(i)))
	_ui.painted = _text(box,1)
	_ui.overlap = _choice(box,Placement.OVERLAPS.map(func(k: String) -> String: return "Play: "+Placement.OVERLAP_NAMES[k].to_lower()),func(i: int) -> void:
		policy.overlap = Placement.OVERLAPS[i]
		_stale(),"What happens where Play already has something else")
	_ui.rear = _choice(box,["refuse","keep","replace"].map(func(k: String) -> String: return "Rear: "+Placement.OVERLAP_NAMES[k].to_lower()),func(i: int) -> void:
		policy.rear = Placement.OVERLAPS[i]
		_stale(),"The same for the layers behind")
	line = _row(box)
	_ui.openings = _button(line,"Cut openings",func() -> void:
		policy.openings = _ui.openings.button_pressed
		_stale(),"Openings the piece carries clear what is there. Empty space in a piece never does.",true)
	_ui.any = _button(line,"Any support",func() -> void:
		policy.any_support = _ui.any.button_pressed
		_stale(),"Let a hanging tie hold on to a different solid than it was made for, and let a fitting hang on nothing",true)
	_ui.snaps = _row(box)
	for id: String in snaps: _ui["snap_"+id] = _button(_ui.snaps,id.capitalize(),func() -> void: snaps[id] = _ui["snap_"+id].button_pressed,{"sockets":"Go to a socket that fits","edges":"Line up with the edges and middles of pieces near by","surfaces":"Come down the last few cells to what is below"}[id],true)
	_ui.reach = _button(line,"Find support",func() -> void:
		if corner == NOWHERE: say("Hold it where it should hang first.",true); return
		var got := placement.reach_support(corner)
		if got.has("error"): say(got.error,true); return
		piece = got.asset
		placement.use(piece)
		pinned = true
		_stale()
		say(got.line),"Hang its ties from the first fixed thing in their line, here. Moving it on lets go of that again.")
	line = _row(box)
	_ui.snap = _choice(line,SNAPS.map(func(n: int) -> String: return "Free" if n == 1 else "Grid %d" % n),func(i: int) -> void: snap = SNAPS[i],"Where its corner may stand")
	_ui.linked = _button(line,"Linked",func() -> void: linked = _ui.linked.button_pressed,"The copy remembers which piece of the shelf it is. When that one is changed, this map stays as it is, and you are offered the change.",true)
	_ui.joining = _button(line,"Snap",func() -> void:
		joining = _ui.joining.button_pressed
		meeting = {},"Go to a socket that fits, or to the surface a mount sits on. Off: free.",true)
	_ui.again = _button(line,"Repeat",func() -> void: again = _ui.again.button_pressed,"Stay in hand after each one",true)
	layout.build_ways(box)
	_ui.layers = _button(box,"Turn layers on",func() -> void:
		if wb.ensure_strata().set_enabled(true): _stale(),"This map has no rear layers yet")
	_ui.level = _button(box,"Bring the rear to its depth",func() -> void:
		for id: String in _off_depth(): wb.strata.set_layer_settings(id,{"depth":float(piece.rear[id].depth)})
		_stale(),"The rear layers of this map stand at another depth than the piece was made for, so its rear parts would sit beside its front. This moves the whole layer.")
	_ui.counts = _text(box,2)
	_ui.trouble = _text(box,3)
	_ui.plan = ItemList.new()
	_ui.plan.custom_minimum_size.y = 74
	_ui.plan.focus_mode = FOCUS_NONE
	_ui.plan.tooltip_text = "What is in the way. Click one to go there."
	_ui.plan.item_selected.connect(func(i: int) -> void:
		var row: Dictionary = _ui.plan.get_item_metadata(i)
		if row.box.has_area(): look_at(row.box))
	box.add_child(_ui.plan)
	line = _row(box)
	_ui.go = _button(line,"Place",place_now,"Click on the map, or Enter")
	_ui.go.modulate = Overlay.MINT
	_button(line,"Let go",cancel,"Esc")
	_button(line,"Shelve…",shelve,"Keep what is in hand, as it is turned, sized and painted, as a piece of its own")


func take_in_hand(asset: Dictionary, moving := false, from := {}) -> void:
	if not moving: lifted = {}
	shelf = from
	source = asset.duplicate(true)
	turns = 0
	mirror = false
	modules = 1
	left_out = []
	swaps = {}
	nudge = Vector2i.ZERO
	# Machines are placed from Kits. Say so on the page, and do not stop the rest for it.
	if source.has("cast"): left_out.append("cast")
	if moving: layout.mode = "one"
	layout.hold(source)
	if _make(): show_page("place")


## The same hand holding something else: what was laid out of the piece, or the piece again.
func hold_one(asset: Dictionary) -> void:
	source = asset.duplicate(true)
	turns = 0
	mirror = false
	modules = 1
	swaps = {}
	left_out = []
	nudge = Vector2i.ZERO
	piece = {}
	_make()


func pin_at(at: Vector2i) -> void:
	pinned = true
	corner = at
	meeting = {}
	_stale()


## Source, less what is left out, at its length, turned. In that order, so each step can refuse.
func _make() -> bool:
	var was := piece
	var made := Assembly.modules(Assembly.without(Assembly.repainted(source,swaps),left_out),modules)
	if made.has("asset") and not swaps.is_empty():
		for row: Dictionary in [made.asset]+made.asset.get("groups",[]): if row.has("recipe"): Palettes.paint_recipe(row.recipe,swaps)
	if made.has("asset"): made = Assembly.turned(made.asset,turns,mirror)
	if made.has("error"):
		say(made.error,true)
		return false
	piece = made.asset
	placement.lift(Assembly.without(lifted.asset,left_out) if not lifted.is_empty() else {},lifted.get("area",Rect2i()),lifted.get("pieces",[]),lifted.get("crew",[]) if "crew" not in left_out else [])
	placement.use(piece)
	if not was.is_empty() and corner != NOWHERE: corner += Assembly.origin_of(was)-Assembly.origin_of(piece)
	_stale()
	if page == "place": _sync()
	return true


func use_palette(name_: String) -> bool:
	var row: Dictionary = library.palettes().get(name_,Palettes.bundled().get(name_,{}))
	var why := Palettes.problem(row)
	if not why.is_empty(): return say(why,true)
	return repaint(Palettes.swaps_for(source,row))


## The piece in hand in other paint. Refused whole when a tie would lose its hold.
func repaint(next: Dictionary) -> bool:
	var why := Palettes.stop(source,next)
	if not why.is_empty(): return say(why,true)
	var was := swaps
	swaps = next
	if _make(): return true
	swaps = was
	_make()
	return false


func palette_now() -> Dictionary:
	var out := {"about":"Kept from "+str(source.get("title","")),"map":{}}
	for row: Dictionary in Palettes.changes(source,swaps): out.map["%d:%d" % [row.from & 65535,row.from >> 16]] = "%d:%d" % [row.to & 65535,row.to >> 16]
	return out


func _stale() -> void:
	found = {}
	_clip = {}
	_rest = 0.0


func turn(by: int) -> void:
	var was := turns
	turns = posmod(turns+by,4)
	if not _make(): turns = was


func fit(by: int) -> void:
	if not lifted.is_empty() and not lifted.get("instead",false): say("A piece being moved keeps its length. Place a copy to change it.",true); return
	var was := modules
	modules = maxi(1,modules+by)
	if not _make(): modules = was


func drop() -> void:
	if corner == NOWHERE: return
	var far := placement.fall(corner)
	if far < 0: say("Nothing below to stand on.",true); return
	nudge += Vector2i(0,far)
	corner += Vector2i(0,far)
	_stale()


func _sync_place() -> void:
	if source.is_empty(): return
	_ui.hand_name.text = ("" if lifted.is_empty() else "Changing " if lifted.get("same",false) else "Instead: " if lifted.get("instead",false) else "Moving ").to_upper()+str(source.title).to_upper()
	_ui.go.text = "Place" if lifted.is_empty() else "Change it" if lifted.get("same",false) else "Put it there" if lifted.get("instead",false) else "Move here"
	_ui.flip.set_pressed_no_signal(mirror)
	layout.sync()
	_sync_shape()
	_ui.joining.set_pressed_no_signal(joining)
	_ui.snaps.visible = expert and joining
	for id: String in snaps: _ui["snap_"+id].set_pressed_no_signal(snaps[id])
	_ui.linked.visible = not shelf.is_empty() and lifted.is_empty() and layout.mode == "one"
	_ui.linked.set_pressed_no_signal(linked)
	_ui.fit_row.visible = source.has("fit") and (lifted.is_empty() or lifted.get("instead",false))
	_ui.fit_count.text = "%d of %d" % [modules,int(source.fit.most)] if source.has("fit") else ""
	for child: Node in _ui.hold.get_children():
		_ui.hold.remove_child(child)
		child.queue_free()
	var can := {}
	for row: Dictionary in Assembly.abilities(source): can[row.owner] = row
	for id: String in Assembly.owners(source):
		var line := CheckBox.new()
		line.focus_mode = FOCUS_NONE
		line.clip_text = true
		line.text = "%s · %s" % [Assembly.OWNER_NAMES[id],Assembly.part_line(source,id)]
		line.button_pressed = id not in left_out
		line.disabled = id == "cast"
		var limits := PackedStringArray()
		for move: String in Assembly.MOVES: if not can[id][move].is_empty(): limits.append("No %s: %s" % [move,can[id][move]])
		line.tooltip_text = "Kept before machines could be part of a piece. They are placed from Kits." if id == "cast" else "Moves, mirrors and turns." if limits.is_empty() else "\n".join(limits)
		line.toggled.connect(func(on: bool) -> void:
			if on: left_out.erase(id)
			else: left_out.append(id)
			_make())
		_ui.hold.add_child(line)
	_fill_stock(_ui.paint,"Repaint",Assembly.stocks(source),swaps,"repainted")
	_ui.painted.text = Palettes.line(Palettes.changes(source,swaps))
	_ui.painted.visible = not _ui.painted.text.is_empty()
	_ui.painted.tooltip_text = "\n".join(Palettes.changes(source,swaps).map(func(r: Dictionary) -> String: return "%s: %s → %s, %d cells%s" % [Assembly.OWNER_NAMES[r.layer],studio._name_of(r.from),studio._name_of(r.to),r.n,"" if r.stock else ", look only"]))
	_ui.overlap.select(Placement.OVERLAPS.find(policy.overlap))
	_ui.rear.select(Placement.OVERLAPS.find(policy.rear))
	_ui.openings.set_pressed_no_signal(policy.openings)
	_ui.openings.visible = not source.play.carve.is_empty() or source.rear.values().any(func(r: Dictionary) -> bool: return not r.carve.is_empty())
	_ui.any.set_pressed_no_signal(policy.any_support)
	_ui.any.visible = source.sockets.any(func(s: Dictionary) -> bool: return s.has("join") or s.kind == "mount")
	_ui.reach.visible = source.sockets.any(func(s: Dictionary) -> bool: return s.has("join"))
	_ui.again.set_pressed_no_signal(again)
	_ui.again.visible = lifted.is_empty()
	_ui.level.visible = not _off_depth().is_empty()
	_ui.layers.visible = (not source.rear.is_empty() or not source.lights.is_empty()) and not (is_instance_valid(wb.strata) and wb.strata.enabled())
	_report()


func _off_depth() -> Array:
	if not is_instance_valid(wb.strata) or not wb.strata.has_document(): return []
	return piece.get("rear",{}).keys().filter(func(id: String) -> bool: return absf(float(Placement.Document.plane(wb.strata._document,id).depth)-float(piece.rear[id].depth)) > 0.01)


# What the piece in hand can be told: the numbers a mechanism is drawn from, and its settings.
func _sync_shape() -> void:
	var key := hash([source.get("recipe",{}).get("mechanism",""),source.get("recipe",{}).get("controls",[]),source.title,source.get("knobs",[]).map(func(k: Dictionary) -> String: return k.label),layout.mode])
	if key == _shape_key: return
	_shape_key = key
	for child: Node in _ui.shape.get_children():
		_ui.shape.remove_child(child)
		child.queue_free()
	var line := func(label: String, least: float, most: float, step: float, value: float, done: Callable) -> void:
		var row := _row(_ui.shape)
		var text := studio._label(row) as Label
		text.text = label
		text.custom_minimum_size.x = 84
		var slide := HSlider.new()
		slide.min_value = least
		slide.max_value = most
		slide.step = step
		slide.size_flags_horizontal = SIZE_EXPAND_FILL
		slide.size_flags_vertical = SIZE_SHRINK_CENTER
		slide.focus_mode = FOCUS_NONE
		row.add_child(slide)
		var exact := SpinBox.new()
		exact.custom_minimum_size.x = 74
		row.add_child(exact)
		slide.share(exact)
		slide.value = value
		slide.value_changed.connect(done)
	if layout.mode == "one" and source.get("recipe",{}).get("kind","") == "mechanism":
		for row: Array in Mechanisms.KINDS[source.recipe.mechanism][2]:
			if row.size() > 6:
				var pick := _choice(_ui.shape,row[6],func(n: int) -> void: reshape(row[0],n+1),row[1])
				pick.select(int(source.recipe.params[row[0]])-1)
			else: line.call(row[1],row[2],row[3],row[5],source.recipe.params[row[0]],func(v: float) -> void: reshape(row[0],v))
	if layout.mode == "one" and source.get("recipe",{}).get("kind","") == "kit":
		var now := Kits.numbers(source.recipe)
		for c: Dictionary in source.recipe.controls:
			line.call(str(c.label)+(", "+str(c.unit) if not str(c.get("unit","")).is_empty() else ""),c.least,c.most,c.step,now[c.id],func(v: float) -> void: reshape(c.id,v))
			_ui.shape.get_child(-1).tooltip_text = "Changes "+", ".join(Kits.depends(source.recipe,c.id).map(func(id: String) -> String: return source.recipe.parts.filter(func(p: Dictionary) -> bool: return p.id == id)[0].title.to_lower()))+"."
		_button(_ui.shape,"Its numbers…",func() -> void: KitWindow.new(self).open(),"Give this kit another number, or take one away")
	for i: int in source.get("knobs",[]).size():
		var knob: Dictionary = source.knobs[i]
		line.call(knob.label,knob.least,knob.most,1.0 if knob.field == "linked" else (knob.most-knob.least)/200.0,knob.value,func(v: float) -> void: tune(i,v))


## Another size of the mechanism in hand. Its settings are kept.
func reshape(key: String, value: float) -> bool:
	var recipe: Dictionary = source.recipe.duplicate(true)
	if recipe.kind == "kit":
		recipe.values[key] = value
		return _as_kit(recipe)
	recipe.params[key] = value
	var made := Mechanisms.make(recipe)
	if made.has("error"): return say(made.error,true)
	var kept := {}
	for i: int in source.get("knobs",[]).size(): kept[i] = source.knobs[i].value
	var frame := Assembly.frame_of(recipe)
	var stood := Assembly.turned(Palettes.dressed(Assembly.tuned(made.asset,kept),recipe.get("paint",{})),frame.turns,frame.mirror)
	if stood.has("error"): return say(stood.error,true)
	source = stood.asset
	layout.base = source
	return _make()


# A kit with other numbers. What was set on its parts stays set, by what it is called.
func _as_kit(recipe: Dictionary) -> bool:
	var made := Kits.make(recipe,str(source.title),fills._piece_of)
	if made.has("error"): return say(made.error,true)
	var kept := {}
	for i: int in made.asset.get("knobs",[]).size(): for knob: Dictionary in source.get("knobs",[]): if knob.label == made.asset.knobs[i].label: kept[i] = knob.value
	source = Palettes.dressed(Assembly.tuned(made.asset,kept),recipe.get("paint",{}))
	if recipe.has("paint"): Hands.lay(source)
	layout.base = source
	var n := Kits.fresh_parts
	return _make() and say("%d of %d parts made again. Enter or a click places it." % [n,recipe.parts.size()])


func tune(i: int, value: float) -> bool:
	source = Assembly.tuned(source,{i:value})
	if layout.mode == "one": layout.base = source
	return _make()


func _look() -> void:
	found = placement.survey(corner,policy)
	found.fence = placement.fence()
	var stop := placement.obstacle()
	if stop.is_empty() and lifted.get("gone",false): stop = "What you took in hand has changed where it stands. Let go and take it again."
	if not stop.is_empty(): found.conflicts.push_front({"owner":"","why":stop,"box":Rect2i()})
	_report()


func _report() -> void:
	if maker() != null:
		maker().sync()
		if not _refusal.is_empty(): say(_refusal,true)
		return
	if found.is_empty():
		_ui.counts.text = ""
		_ui.trouble.text = ""
		_ui.go.disabled = true
		say("Move over the map. Click places it. Arrows nudge." if lifted.is_empty() else "It stays where it is until you put it down. Esc leaves it there.")
		return
	var sums := {"added":0,"replaced":0,"kept":0,"cleared":0}
	for id: String in found.counts: for key: String in sums: sums[key] += found.counts[id][key]
	_ui.counts.text = "%d new · %d replaced\n%d kept · %d opened" % [sums.added,sums.replaced,sums.kept,sums.cleared]
	var told := PackedStringArray()
	for line: String in found.notes.slice(0,4): told.append("· "+line)
	var full := Placement.budget_line(placement.budget(piece),expert)
	if not full.is_empty(): told.append("· "+full)
	_ui.trouble.text = "\n".join(told)
	_ui.plan.clear()
	_ui.plan.visible = not found.conflicts.is_empty()
	for row: Dictionary in found.conflicts.slice(0,24):
		var i: int = _ui.plan.add_item("✕ "+(Assembly.OWNER_NAMES[row.owner]+": " if row.owner in Assembly.OWNER_NAMES else "")+row.why)
		_ui.plan.set_item_custom_fg_color(i,Overlay.CORAL)
		_ui.plan.set_item_metadata(i,row)
		_ui.plan.set_item_tooltip(i,row.why+(" At %d, %d." % [row.box.position.x,row.box.position.y] if row.box.has_area() else "")+remedy(row))
	_ui.go.disabled = not found.conflicts.is_empty() or wb.busy()
	# What an owner said last stays to be read until the piece is moved.
	if not _refusal.is_empty() and corner == _refused_at and found.conflicts.is_empty(): say(_refusal,true); return
	_refusal = ""
	say(("Ready. Enter places it." if pinned else "Ready. Click places it.") if found.conflicts.is_empty() else "It cannot go here yet.",not found.conflicts.is_empty())


# What an author could do about it, in the words of the page.
func remedy(row: Dictionary) -> String:
	if "already taken" in row.why: return "\nMove it, or choose below the palette what gives way."
	if "fixed to the hull" in row.why: return "\nMark a zone there as fixed in Structures."
	if "at its support" in row.why: return "\nMove it under what it was made for, press Find support, or allow Any support."
	if "sit on" in row.why: return "\nBring it to a surface with Snap on, or allow Any support."
	if "protected" in row.why: return "\nThe map's author protected this. Leave it out, or lift the protection where it was set."
	if "lamps" in row.why: return "\nUntick the lamps of the piece, or take others away."
	return ""


# Which machines in hand are the ones that stood there: all of them when a piece is moved, and by
# model and turn when it is made again.
func _same_crew() -> Dictionary:
	var out := {}
	if not lifted.get("instead",false):
		for i: int in lifted.crew.size(): out[i+1] = lifted.crew[i]
		return out
	if not lifted.get("same",false): return out
	var left: Array = lifted.crew.duplicate()
	for actor: Dictionary in piece.get("crew",[]):
		for id: int in left:
			if wb.actor(wb.applied,id).get("model","") != actor.model: continue
			out[int(actor.id)] = id
			left.erase(id)
			break
	return out


func place_now() -> bool:
	if corner == NOWHERE or piece.is_empty(): return say("Take a piece in hand and move over the map first.",true)
	if is_instance_valid(wb.light_rig) and not wb.light_rig._commit.is_stopped(): wb.light_rig.commit()
	_hold_on()
	if lifted.get("gone",false):
		_look()
		return false
	var how := policy.duplicate()
	if linked and not shelf.is_empty() and lifted.is_empty() and layout.mode == "one": 
		how.link = Pieces.link_of(shelf,source,piece,{"turns":turns,"mirror":mirror,"modules":modules,"swaps":swaps,"left_out":left_out})
		if not str(shelf.get("source","")).is_empty():
			how.link["source"] = shelf.source
			# The form it is placed in stays at hand, whatever the shelf or the program does later.
			var was := library.form(shelf.digest)
			if not was.is_empty(): library.keep(was,shelf.source,"",true)
	elif lifted.has("link"): how.link = lifted.link
	if not lifted.get("crew",[]).is_empty(): how["keep"] = _same_crew()
	var marks: Array = Groups.of(wb.applied).filter(func(r: Dictionary) -> bool: return r.id in lifted.get("pieces",[]) and Marks.is_mark(r)) if lifted.get("same",false) and page == "place" else []
	if not marks.is_empty(): placement.use(Marks.laid_on(piece,corner,marks))
	elif page == "place" and not lifted.get("hand",{}).is_empty():
		# What somebody drew into it since stays where it is.
		var with_hand := Hands.kept({"asset":piece,"at":corner},lifted.hand)
		piece = with_hand.asset
		corner = with_hand.at
		placement.use(piece)
	var plan := placement.prepare(corner,how)
	if not marks.is_empty(): placement.use(piece)
	if not plan.ok:
		found = plan
		_report()
		return false
	if page == "place": layout.keep_parts()
	_serial += 1
	_refusal = ""
	_waiting = {"same":lifted.get("same",false),"what":"place" if lifted.is_empty() else "instead" if lifted.get("instead",false) else "move","corner":corner,"piece":piece,"digest":Assembly.digest(source),"id":maker().editing if maker() != null else ""}
	var parts: RefCounted = Transaction.marking(wb,plan,Marks.row_of(piece,corner+(Vector2i(int(piece.recipe.off[0]),int(piece.recipe.off[1])) if piece.recipe.has("off") else Vector2i.ZERO)),brushes.editing,placement.fence) if page == "brush" and brushes.marking() \
		else Transaction.from_plan(wb,plan,placement.fence) if lifted.is_empty() \
		else Transaction.replacing(wb,plan,{"asset":lifted.asset,"area":lifted.area,"pieces":lifted.pieces,"whole":lifted.whole},placement.going(),placement.fence,lifted.get("same",false)) if lifted.get("instead",false) \
		else Transaction.relocating(wb,plan,{"asset":Assembly.without(lifted.asset,left_out),"area":lifted.area,"pieces":lifted.pieces,"whole":lifted.whole,"turns":turns,"mirror":mirror},placement.going(),placement.fence)
	return _send(parts,plan)


## Undo or Redo is done, with its last part. What the map remembers of its pieces may be another
## list now: a piece that went is neither shown nor held, one that stayed stays as it was picked.
func _history_moved(receipt: Dictionary) -> void:
	if receipt.remaining_group: return
	_stale()
	var stay: Array = parts_list.held()
	if stay.size() != parts_list.chosen.size() or (not stay.is_empty() and hash(stay) != parts_list.taken):
		if not stay.is_empty(): _hold_rows(stay)
		else:
			parts_list.chosen = []
			selection.clear()
			draft = {}
			if page == "piece": page = "select"
	if opened: _sync()


func _answered(token: int, receipt: Dictionary) -> void:
	if token != _serial or _waiting.is_empty(): return
	var job := _waiting
	_waiting = {}
	_stale()
	if receipt.get("status") != "completed" or not receipt.get("recorded",true):
		_refusal = str(receipt.get("reason","The map refused it."))
		if "rectangle" in _refusal: _refusal += " Flatten Play makes room for more. Undo does not reach back over that."
		_refused_at = corner
		say(_refusal,true)
		return
	if job.what == "clear":
		draft = {}
		selection.clear()
		if page != "select": show_page("select")
		else: _sync()
		say("Cleared. Ctrl+Z brings all of it back.")
		return
	if job.what == "names":
		if opened: _sync()
		say(job.said)
		return
	if job.what in ["move","instead"]:
		_let_go()
	if maker() != null:
		# Ready for the next stroke; this one is a piece like any other.
		maker().clear()
		var rows: Array = Groups.of(wb.applied)
		var now: Dictionary = Groups.find(rows,job.id) if not str(job.id).is_empty() else rows[-1] if not rows.is_empty() else {}
		if str(job.id).is_empty():
			now = {}
			for row: Dictionary in rows: if row.parent.is_empty() and Groups.rect(row) == Rect2i(job.corner,Assembly.size_of(job.piece)): now = row
		if now.is_empty() and not rows.is_empty() and Marks.is_mark(rows[-1]): now = rows[-1]
		if now.get("recipe",{}).get("kind","") in ["brush","net","region"]: _hold_rows([now])
		elif not parts_list.held().is_empty(): _hold_rows(parts_list.held())
		_sync()
		say("Placed. Draw the next, or take this one up again. Ctrl+Z takes it back.")
		return
	last = {"area":Rect2i(job.corner,Assembly.size_of(job.piece)),"piece":job.piece,"digest":job.digest}
	last.kept = Groups.of(wb.applied).any(func(r: Dictionary) -> bool: return Groups.rect(r) == last.area)
	nudge = Vector2i.ZERO
	layout.clear()
	if not again or job.what != "place": select_last()
	else:
		if not layout.base.is_empty() and layout.mode in ["run","row"]:
			hold_one(layout.base)
			corner = NOWHERE
		_sync()
	say(("Moved “%s”. Ctrl+Z puts it back." if job.what == "move" else "Changed “%s”. Ctrl+Z puts it back." if job.what == "instead" and job.same else "“%s” stands there instead. Ctrl+Z brings the old one back." if job.what == "instead" else "Placed “%s”. Ctrl+Z takes all of it back.") % job.piece.title)


## The finished picture stands in for the drawn ghost once the pointer rests and nothing is wrong.
func shown_truly() -> bool: return _rest >= SETTLE and not _clip.is_empty() and wb.paint_editor._overlay.true_preview.active()


func clip() -> Dictionary:
	if not in_hand() or corner == NOWHERE or _rest < SETTLE or found.is_empty() or not found.conflicts.is_empty() or piece.play.cells.is_empty() \
			or Assembly.size_of(piece).x*Assembly.size_of(piece).y > wb.paint_editor._overlay.MAX_TRUE_CELLS: return {}
	if _clip.is_empty():
		var cells := placement.grid("play").duplicate()
		if not policy.openings: for i: int in cells.size(): if cells[i] == 0: cells[i] = -1
		_clip = {"size":Assembly.size_of(piece),"materials":cells}
	_clip.at = corner
	return _clip


# ---- hands -----------------------------------------------------------------------------------

func drag_box() -> Rect2i:
	var a: Vector2i = drag.from
	var b: Vector2i = drag.to
	return Rect2i(a.min(b),(a-b).abs()+Vector2i.ONE)


func _aim(cell: Vector2i) -> void:
	if pinned: return
	var to := cell-(grab if grab != NOWHERE else Assembly.origin_of(piece))+nudge
	if one_axis and corner != NOWHERE:
		if _axis_from == NOWHERE: _axis_from = corner
		if absi(to.x-_axis_from.x) >= absi(to.y-_axis_from.y): to.y = _axis_from.y
		else: to.x = _axis_from.x
	else: _axis_from = NOWHERE
	if snap > 1: to = Vector2i((Vector2(to)/snap).round())*snap
	meeting = {}
	guides = []
	if one_axis:
		if to != corner:
			corner = to
			_rest = 0.0
		return
	if nudge == Vector2i.ZERO:
		var near := placement.meets(to,placement.sockets_here()) if joining and snaps.sockets else []
		if not near.is_empty():
			meeting = near[0]
			if meeting.why.is_empty(): to = meeting.corner
		elif joining:
			var seated := placement.seat(to)
			if seated == to and snaps.surfaces:
				var down := placement.fall(to)
				if down > 0 and down <= 6: seated = to+Vector2i(0,down)
			if seated == to and snaps.edges: to = _line_up(to)
			to = seated if seated != to and guides.is_empty() else to
	if to == corner: return
	corner = to
	_rest = 0.0


# An edge or the middle on a line with a piece near by.
func _line_up(to: Vector2i) -> Vector2i:
	var size_ := Assembly.size_of(piece)
	var near := Rect2i(to,size_).grow(160)
	var best := [5,5]
	var by := Vector2i.ZERO
	var found_ := [{},{}]
	for row: Dictionary in Groups.of(wb.applied):
		var box := Groups.rect(row)
		if not row.parent.is_empty() or not near.intersects(box) or row.id in lifted.get("pieces",[]): continue
		for k: int in 2:
			for mine: int in [0,size_[k]/2,size_[k]]:
				for theirs: int in [box.position[k],box.get_center()[k],box.end[k]]:
					var off: int = theirs-(to[k]+mine)
					if absi(off) >= best[k]: continue
					best[k] = absi(off)
					by[k] = off
					found_[k] = {"axis":k,"at":theirs,"box":box}
	for line: Dictionary in found_: if not line.is_empty(): guides.append(line)
	return to+by


func world_input(event: InputEvent) -> bool:
	if not event is InputEventMouse: return false
	if event is InputEventMouseButton and event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return false
	var cell: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
	if page == "place" and layout.input(event,cell): return true
	if maker() != null: return maker().input(event,cell)
	if page == "try" and not variants.drawing.is_empty() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if cell.x >= 0: drag = {"from":cell,"to":cell,"plan":true}
		return true
	if event is InputEventMouseMotion:
		if page == "place" and cell.x >= 0:
			one_axis = event.shift_pressed
			_aim(cell)
		elif drag.has("grip"):
			if cell.x >= 0 and Vector2(cell-drag.from).length() > 4.0: _pull_off(cell)
		elif not drag.is_empty() and cell.x >= 0:
			if drag.has("dab"):
				var why := selection.dab(drag.to,cell,mask_size,drag.dab)
				if not why.is_empty(): say(why,true)
			drag.to = cell
			if drag.has("points") and Vector2i(drag.points[-1]) != cell: drag.points.append(Vector2(cell))
		return true
	if not event.pressed:
		if page == "place" and grab != NOWHERE:
			_let_down()
			return true
		if drag.is_empty(): return true
		if drag.has("grip"):
			var at_: Vector2i = drag.from
			drag = {}
			parts_list.at(at_,0)
			return true
		var done := drag
		var box := drag_box()
		drag = {}
		if done.has("plan"): variants.drawn(box)
		elif page == "piece": _mark_box(box)
		else: _finish_drag(done,box)
		return true
	if cell.x < 0: return true
	match page:
		"place":
			if event.button_index == MOUSE_BUTTON_RIGHT: cancel()
			else:
				_aim(cell)
				place_now()
		"piece":
			if mark in ["socket","origin"]: _mark_at(cell,event.button_index)
			elif not mark.is_empty() and event.button_index == MOUSE_BUTTON_RIGHT:
				if mark == "module": draft.erase("fit")
				else: draft["protect" if mark == "protect" else "clearance"].clear()
				_sync()
			elif not mark.is_empty(): drag = {"from":cell,"to":cell}
			else: _begin(cell,event)
		_:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				selection.clear()
				_sync()
			else: _begin(cell,event)
	return true


func _begin(cell: Vector2i, event: InputEventMouseButton) -> void:
	if page not in ["select","check"]: show_page("select")
	var less := event.ctrl_pressed or event.meta_pressed
	var how := 2 if less and event.shift_pressed else -1 if less else 1 if event.shift_pressed else 0
	match tool:
		"piece":
			if how == 0 and not parts_list.held().is_empty() and selection.area.has_point(cell) and _on_it(cell):
				# A click goes on to the part inside. A pull moves it.
				drag = {"from":cell,"to":cell,"grip":true}
				return
			if not parts_list.at(cell,clampi(how,-1,1)): say("No piece here. What was drawn by hand has to be grouped first.",true)
			return
		"same":
			var layer: String = ["","play","scripted","background","effects"][flood_layer]
			if layer.is_empty():
				for id: String in ["play","effects","scripted","background"]: if planes.at(id,cell) != 0: layer = id; break
			if layer.is_empty(): say("Nothing is drawn here.",true)
			else: _chosen(selection.flood(planes,layer,cell,not event.alt_pressed,how))
			return
		"mask":
			drag = {"from":cell,"to":cell,"dab":-1 if less else 1}
			var why := selection.dab(cell,cell,mask_size,drag.dab)
			if not why.is_empty(): say(why,true)
			return
	if tool == "touch":
		_chosen(selection.touch(planes,cell,wb.applied.get("structures",{}),how))
		return
	drag = {"from":cell,"to":cell,"how":how}
	if tool == "lasso": drag.points = PackedVector2Array([Vector2(cell)])


func _on_it(cell: Vector2i) -> bool:
	for id: String in selection.layers:
		var at_: Vector2i = cell-selection.area.position
		if selection.layers[id].size() == selection.area.get_area() and selection.layers[id][at_.y*selection.area.size.x+at_.x]: return true
	return false


# The chosen piece off its place, held where it was taken. It stands there until it is let down.
func _pull_off(cell: Vector2i) -> void:
	var at_: Vector2i = drag.from-selection.area.position
	drag = {}
	move_selected()
	if page != "place": return
	grab = at_
	pinned = false
	_aim(cell)


func _let_down() -> void:
	grab = NOWHERE
	_look()
	if found.conflicts.is_empty(): place_now(); return
	pinned = true
	# Let down where it was taken from, nothing has happened.
	if corner == lifted.get("area",Rect2i()).position: cancel(); return
	say("It cannot go here: %s Nudge it with the arrows, or Esc." % found.conflicts[0].why,true)


func _finish_drag(done: Dictionary, box: Rect2i) -> void:
	if done.has("dab"): _chosen(""); return
	_chosen(selection.lasso(done.points,done.how) if done.has("points") else selection.box(box,done.how))


func _chosen(why: String) -> void:
	draft = {}
	parts_list.chosen = []
	skip = []
	behind = {}
	_sync()
	if not why.is_empty(): say(why,true)


func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed: return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if event.ctrl_pressed or event.meta_pressed:
		if event.keycode == KEY_D and not event.echo and page in ["select","piece"]:
			copy_in_hand()
			return true
		if event.keycode == KEY_G and not event.echo and page in ["select","piece"]:
			if event.shift_pressed: parts_list.ungroup()
			else: parts_list.group()
			return true
		return false
	var step := 8 if event.shift_pressed else 1
	var ways := {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
	if ways.has(event.keycode):
		if in_hand() and corner != NOWHERE:
			nudge += ways[event.keycode]*step
			corner += ways[event.keycode]*step
			meeting = {}
			_stale()
			return true
		if page == "select" and selection.area.has_area():
			var moved: Rect2i = selection.area
			moved.position += ways[event.keycode]*step
			if Rect2i(Vector2i.ZERO,Placement.Setup.extent_of(wb.applied)).encloses(moved):
				selection.shift(moved.position-selection.area.position)
				_sync()
			return true
		return false
	if event.echo: return false
	if page == "place" and layout.key(event): return true
	if page == "fill" and fills.key(event): return true
	match event.keycode:
		KEY_ESCAPE:
			if maker() != null and not maker().made.is_empty(): maker().clear()
			elif not drag.is_empty() or not mark.is_empty() or page in ["place","piece","brush","net","fill"]:
				drag = {}
				if mark.is_empty() and page != "select": show_page("select")
				mark = ""
				_sync()
			elif selection.area.has_area(): selection.clear(); _sync()
			else: close()
		KEY_ENTER,KEY_KP_ENTER:
			if in_hand(): place_now()
			elif page == "select" and selection.area.has_area(): show_page("piece")
			else: return false
		KEY_DELETE:
			if page == "select" and not selection.area.has_area() and not parts_list.held().is_empty() and parts_list.held().all(Marks.is_mark): return parts_list.take_off()
			if page not in ["select","piece"] or not selection.area.has_area(): return false
			clear_selected()
		KEY_G:
			if page != "select" or not selection.area.has_area(): return false
			move_selected()
		KEY_R:
			if page != "place": return false
			turn(-1 if event.shift_pressed else 1)
		KEY_M:
			if page != "place": return false
			mirror = not mirror
			if not _make(): mirror = not mirror
		KEY_END:
			if page != "place": return false
			drop()
		KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
			if page != "place" or not source.has("fit"): return false
			fit(1 if event.keycode == KEY_BRACKETRIGHT else -1)
		_: return false
	return true
