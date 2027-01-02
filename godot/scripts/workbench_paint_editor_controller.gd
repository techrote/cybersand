extends HFlowContainer

signal deferred_brush_finished(token: int, receipt: Dictionary)
signal strata_operation_finished(token: int, receipt: Dictionary)
signal history_action_finished(receipt: Dictionary)
signal cells_operation_finished(token: int, receipt: Dictionary)
signal selection_changed(region: Rect2i)
## A restored selection updates the inspectors but is not a request to reframe Art.
signal selection_drawn(region: Rect2i)

# One human editor over the existing host and exclusive native worker.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const Reactions = preload("res://scripts/workbench_reaction_recipes.gd")
const Stamps = preload("res://scripts/workbench_material_stamps.gd")
const History = preload("res://scripts/workbench_paint_editor_history.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Store = preload("res://scripts/workbench_generated_map.gd")
const MaterialBaseline = preload("res://scripts/workbench_material_baseline.gd")
const TOOLS := ["Brush","Eraser","Line","Rectangle","Outline","Select","Fill","Paste","Taper Line",
	"Curve","Mirror Line","Gradient","Texture","Pattern","Contour","Flip H","Flip V","Rotate 90",
	"Repeat Stamp","Tile","Gallery Stamp","Replace Material","GEN brush"]
const MAX_CELLS := 262144
const MAX_HISTORY := 32
const HISTORY_CELLS := 1048576
var bench: Control
var host: Control
var selection := Rect2i()
var cursor := Vector2i(-1,-1)
var _pointer_screen := Vector2.INF
var anchor := Vector2i(-1,-1)
var gen_brush: Control
var review: Control
var shelf: Control
var dragging := false
var drag_erase := false
var _live_stroke := false
var stroke: Array[Vector2i] = []
var clipboard: Dictionary = {}
var material_id := 2
# Authored look for the next placement; 0 is the material's own appearance.
var finish_id := 0
# These controls are made in mount(). An editor that is never mounted must not leak their popups.
var _finish_select: OptionButton
var _tools := OptionButton.new()
var tools: OptionButton = _tools
var _status := Label.new()
var procedural_options: Dictionary = Procedural.defaults()
var _creative_popup: PopupPanel
var _secondary_select: OptionButton
var _gallery_select: OptionButton
var _recipe_select: OptionButton
var _kit_select: OptionButton
var _kit_name: LineEdit
var _kit: Array[Dictionary] = []
var _stamp_slots: Array[Dictionary] = [{},{},{},{}]
var _stamp_slot: int = 0
var _copy := Button.new()
var _paste := Button.new()
var _transparent_paste: CheckBox
var _undo_button := Button.new()
var _redo_button := Button.new()
var _cancel_button := Button.new()
var _overlay: Control
var _planner: Thread
var _inline_plan: Variant = null
var _planning_job: Dictionary = {}
var _planning_cancelled := false
var _operation: Dictionary = {}
var _undo_stack: Array = []
var _redo_stack: Array = []
var _history_fence: Dictionary = {}
var _save_hold := false
var _message := "Drag to paint · paused construction"
var last_result: Dictionary = {}
var last_receipt: Dictionary = {}
var _phase_profile_enabled: bool = OS.get_environment("CYBERSAND_PAINT_PHASE_PROFILE") == "1"
var _fill_phase_accum: Dictionary = {}
var _retired_operation := 0
var _retired_history_job: Dictionary = {}
var completed_actions := 0
var crew: RefCounted                # changes the map's machines together with what is drawn (worldsmith/crew.gd)
var _agent_history: Dictionary = {}
var _agent_submission := -1
var _agent_group := 0
var _next_history_group := 0
var _history_replay: Dictionary = {}
var history_notice := ""

func mount(workbench: Control) -> void:
	bench = workbench
	host = bench.host
	_finish_select = OptionButton.new()
	_kit_select = OptionButton.new()
	_kit_name = LineEdit.new()
	_transparent_paste = CheckBox.new()
	host.world_view.mouse_exited.connect(_clear_pointer)
	add_theme_constant_override("h_separation",5)
	for text: String in TOOLS: _tools.add_item(text)
	_tools.tooltip_text = "Brush / Eraser also work while running. Pause for shapes, selection, Fill and Undo/Redo. B Brush · E Eraser · L Line · R Rectangle · O Outline · S Select · G Fill · V Paste · Taper Line: drag from full brush radius to a one-cell tip"
	_tools.item_selected.connect(func(index: int) -> void: select_tool(TOOLS[index]))
	add_child(_tools)
	_finish_select.focus_mode = Control.FOCUS_NONE
	_finish_select.item_selected.connect(func(index: int) -> void: select_finish(_finish_select.get_item_id(index)))
	add_child(_finish_select)
	_refresh_finishes()
	_mount_creative_options()
	for entry: Array in [[_copy,"Copy",copy_selection],[_paste,"Paste",func() -> void: select_tool("Paste")],
			[_undo_button,"Undo",undo],[_redo_button,"Redo",redo],[_cancel_button,"Cancel",cancel]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(entry[2])
		add_child(button)
	_copy.tooltip_text = "Ctrl+C · capture exact native materials in the selection"
	_paste.tooltip_text = "Ctrl+V · drag a multi-material stamp; Empty is included"
	_undo_button.tooltip_text = "Ctrl+Z · undo manual or agent edits; Stop the agent first; simulation invalidates history"
	_redo_button.tooltip_text = "Ctrl+Y / Ctrl+Shift+Z"
	_cancel_button.tooltip_text = "Escape · cancel preview or stop after the current native slice"
	_status.text = _message
	_status.custom_minimum_size = Vector2(300,20)
	add_child(_status)
	var overlay_script: Script = load("res://scripts/workbench_paint_editor_overlay.gd")
	if overlay_script != null:
		_overlay = overlay_script.new()
		_overlay.editor = self
		host.world_view.add_child(_overlay)
	for id: int in host.simulation_worker.paint_materials(): Setup._stamp_material(id)

func _mount_creative_options() -> void:
	var button := Button.new()
	button.text="Creative…"
	button.tooltip_text="Secondary material, seed, pattern scale, curve bend, gallery, reaction recipes, stamp slots and transparent paste"
	button.focus_mode=Control.FOCUS_NONE
	add_child(button)
	_creative_popup=PopupPanel.new()
	add_child(_creative_popup)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size=Vector2(340,0)
	_creative_popup.add_child(panel)
	var title := Label.new()
	title.text="Procedural brush settings"
	panel.add_child(title)
	var help := Label.new()
	help.text="Pause, select a tool and drag. Gallery and transformed stamps place at the cursor. Replace targets the secondary material."
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(help)
	_secondary_select=OptionButton.new()
	for id: int in host.simulation_worker.paint_materials():
		_secondary_select.add_item(host.material_name(id),id)
	_secondary_select.select(_secondary_select.get_item_index(int(procedural_options.secondary)))
	_secondary_select.item_selected.connect(func(index: int)->void:
		set_procedural_option("secondary",_secondary_select.get_item_id(index)))
	_add_creative_row(panel,"Secondary material",_secondary_select)
	for setting: Array in [["seed","Seed",0,1000000],["scale","Scale / repeat count",1,64],["bend","Curve bend",-128,128]]:
		var spin := SpinBox.new()
		spin.min_value=float(setting[2]); spin.max_value=float(setting[3]); spin.step=1
		spin.value=float(procedural_options[setting[0]])
		var key: String = str(setting[0])
		spin.value_changed.connect(func(value: float)->void: set_procedural_option(key,int(value)))
		_add_creative_row(panel,str(setting[1]),spin)
	_gallery_select=OptionButton.new()
	for name: String in Procedural.GALLERY: _gallery_select.add_item(name)
	_gallery_select.item_selected.connect(func(index: int)->void: select_gallery(index))
	_add_creative_row(panel,"Gallery specimen",_gallery_select)
	var gallery_button := Button.new()
	gallery_button.text="Place selected gallery specimen"
	gallery_button.pressed.connect(func()->void:
		select_gallery(_gallery_select.selected)
		_creative_popup.hide())
	panel.add_child(gallery_button)
	_recipe_select=OptionButton.new()
	for recipe: Array in Reactions.RECIPES:
		_recipe_select.add_item(str(recipe[0]))
		_recipe_select.set_item_tooltip(_recipe_select.item_count-1,str(recipe[1]))
	_recipe_select.tooltip_text="Working arrangements that start with one trigger you paint yourself."
	_add_creative_row(panel,"Reaction recipe",_recipe_select)
	var recipe_button := Button.new()
	recipe_button.text="Place selected reaction recipe"
	recipe_button.pressed.connect(func()->void:
		if select_recipe(_recipe_select.selected): _creative_popup.hide())
	panel.add_child(recipe_button)
	_kit_select.tooltip_text = "Shipped tiles and stamps, then your own. A tile repeats across the rectangle you drag."
	_add_creative_row(panel,"Material kit",_kit_select)
	var kit_row := HBoxContainer.new()
	var kit_place := Button.new()
	kit_place.text = "Use selected"
	kit_place.pressed.connect(func() -> void:
		if select_kit(_kit_select.selected): _creative_popup.hide())
	kit_row.add_child(kit_place)
	_kit_name.placeholder_text = "Name for the current copy"
	_kit_name.max_length = 48
	_kit_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kit_row.add_child(_kit_name)
	var kit_save := Button.new()
	kit_save.text = "Save copy"
	kit_save.tooltip_text = "Keep the copied cells, with their looks, as a stamp every canvas can use"
	kit_save.pressed.connect(func() -> void: save_kit(_kit_name.text.strip_edges()))
	kit_row.add_child(kit_save)
	panel.add_child(kit_row)
	refresh_kit()
	_transparent_paste.text = "Transparent paste · skip Empty"
	_transparent_paste.tooltip_text = "Keep material beneath Empty on Paste and decorative STRATA transforms. Transformed Play stamps still include Empty."
	_transparent_paste.toggled.connect(func(enabled: bool) -> void:
		cancel_preview()
		_paste.tooltip_text = "Ctrl+V · Skip Empty on the selected plane." if enabled else "Ctrl+V · drag a multi-material stamp; Empty is included")
	panel.add_child(_transparent_paste)
	var honest := CheckBox.new()
	honest.text = "Show the finished picture before placing"
	honest.tooltip_text = "While paused, brush, line and Paste on Play are drawn by the World's own shaders, with its lamps and shadows. Off shows tints by material number, as Windows without an OpenGL driver always does."
	honest.button_pressed = true
	honest.toggled.connect(func(enabled: bool) -> void:
		if _overlay != null: _overlay.true_preview.on = enabled)
	panel.add_child(honest)
	var slots := OptionButton.new()
	for index: int in range(4): slots.add_item("Stamp %d" % (index+1))
	slots.item_selected.connect(func(index: int)->void: _stamp_slot=index)
	_add_creative_row(panel,"Session stamp",slots)
	var row := HBoxContainer.new()
	for item: Array in [["Store copy",store_stamp],["Recall copy",recall_stamp]]:
		var action := Button.new()
		action.text=item[0]
		action.pressed.connect(item[1])
		row.add_child(action)
	panel.add_child(row)
	var close := Button.new()
	close.text="Done"
	close.pressed.connect(func()->void: _creative_popup.hide())
	panel.add_child(close)
	button.pressed.connect(func()->void:
		cancel_preview()
		_creative_popup.popup_centered(Vector2i(380,560)))

func _add_creative_row(parent: VBoxContainer,caption: String,control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text=caption
	label.custom_minimum_size=Vector2(135,0)
	row.add_child(label)
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(control)
	parent.add_child(row)

func set_procedural_option(key: String,value: int) -> bool:
	var next: Dictionary = procedural_options.duplicate()
	if not next.has(key): return false
	next[key]=value
	if not Procedural._valid_options(next): return false
	procedural_options=next
	cancel_preview()
	return true

func select_gallery(index: int) -> void:
	if index<0 or index>=Procedural.GALLERY.size(): return
	set_procedural_option("specimen",index)
	select_material(int(Procedural.GALLERY_PALETTES[index][0]))
	set_procedural_option("secondary",int(Procedural.GALLERY_PALETTES[index][1]))
	if is_instance_valid(_secondary_select):
		_secondary_select.select(_secondary_select.get_item_index(int(procedural_options.secondary)))
	if is_instance_valid(_gallery_select): _gallery_select.select(index)
	select_tool("Gallery Stamp")
	_say("Gallery: "+str(Procedural.GALLERY[index])+" · click to place 64 × 48 specimen")

func select_recipe(index: int) -> bool:
	# A recipe becomes the ordinary clipboard. Paste keeps its preview, native
	# admission and Undo; nothing starts until the user adds the trigger.
	var stamp: Dictionary = Reactions.stamp(index)
	if stamp.is_empty() or busy() or not _ready_to_author(): return false
	stamp.generation=int(_current().generation)
	stamp.origin=Vector2i.ZERO
	clipboard=stamp
	select_tool("Paste")
	_say("%s · click to place. Then: %s" % [Reactions.RECIPES[index][0],Reactions.RECIPES[index][1]])
	return true

func refresh_kit() -> void:
	_kit = Stamps.library()
	_kit_select.clear()
	for entry: Dictionary in _kit:
		_kit_select.add_item(("Tile · " if entry.tile else "")+str(entry.name)+(" · yours" if entry.mine else ""))
		_kit_select.set_item_tooltip(_kit_select.item_count-1,str(entry.use))
		_kit_select.set_item_disabled(_kit_select.item_count-1,not str(entry.error).is_empty())

func select_kit(index: int) -> bool:
	if index < 0 or index >= _kit.size() or busy() or not _ready_to_author(): return false
	var entry: Dictionary = Stamps.read(_kit[index].path)
	if entry.has("error"):
		_say(str(entry.error))
		return false
	var stamp: Dictionary = Stamps.unpack(entry)
	stamp.generation = int(_current().generation)
	stamp.origin = Vector2i.ZERO
	clipboard = stamp
	select_tool("Tile" if entry.tile else "Paste")
	_say("%s · %s%s" % [entry.name,"drag a rectangle to tile. " if entry.tile else "click to place. ",entry.use])
	return true

func save_kit(title: String, use: String = "") -> bool:
	if clipboard.is_empty() or title.is_empty():
		_say("Copy a selection and give it a name first.")
		return false
	var size: Vector2i = clipboard.size
	if size.x > Stamps.MAX_SIDE or size.y > Stamps.MAX_SIDE:
		_say("A stamp may be up to %d cells a side." % Stamps.MAX_SIDE)
		return false
	var error: String = Stamps.save_mine(Stamps.pack(clipboard,title,use))
	_say(error if not error.is_empty() else "Saved stamp %s. It is in the Material kit on every canvas." % title)
	refresh_kit()
	return error.is_empty()

func store_stamp() -> bool:
	if clipboard.is_empty() or busy(): return false
	var total: int = clipboard.materials.size()
	for i: int in range(_stamp_slots.size()):
		if i!=_stamp_slot: total+=_stamp_slots[i].get("materials",PackedInt32Array()).size()
	if total>MAX_CELLS:
		_say("Four session stamps share the existing 262144-cell budget.")
		return false
	# Values only. No old generation, native receipt, approval or source fence.
	_stamp_slots[_stamp_slot]={"size":clipboard.size,"materials":clipboard.materials.duplicate()}
	_say("Stored session stamp %d." % (_stamp_slot+1))
	return true

func recall_stamp() -> bool:
	if busy() or _stamp_slots[_stamp_slot].is_empty() or not _ready_to_author(): return false
	var stamp: Dictionary = _stamp_slots[_stamp_slot].duplicate(true)
	stamp.generation=int(_current().generation)
	stamp.origin=Vector2i.ZERO
	clipboard=stamp
	select_tool("Paste")
	_say("Recalled session stamp %d · choose a destination for fresh native admission." % (_stamp_slot+1))
	return true

func procedural_preview_inputs(tool: String,from: Vector2i,to: Vector2i) -> Dictionary:
	return {"tool":tool,"anchor":from,"cursor":to,"radius":radius(),"material":paint_value(),
		"params":procedural_options.duplicate(),"clipboard":clipboard,"selection":selection}

func busy() -> bool:
	return (crew != null and crew.busy()) or _planner != null or _inline_plan != null or not _operation.is_empty() or not _history_replay.is_empty()

func history_replaying() -> bool:
	return not _history_replay.is_empty() or str(_planning_job.get("history_action","")) != "" \
		or str(_operation.get("job",{}).get("history_action","")) != ""

func history_available(action: String) -> bool:
	if action not in ["undo","redo"] or busy() or host == null or not host.paused: return false
	if bench.is_flatten_pending(): return false
	if bench.has_method("art_history_guard") and not str(bench.art_history_guard()).is_empty(): return false
	if action == "redo" and _save_hold: return false
	var stack: Array = _undo_stack if action == "undo" else _redo_stack
	var state := _current()
	return not stack.is_empty() and not _history_fence.is_empty() and _source(state) == _history_fence \
		and not bool(state.get("busy",true)) and not bool(state.get("art_busy",false)) \
		and not bool(state.get("legacy_busy",false)) and not bool(state.get("transition_busy",false))

func recovery_required() -> bool:
	return _save_hold

func save_allowed() -> bool:
	var state := _current()
	if busy() or bool(state.get("busy",false)) or bool(state.get("art_busy",false)) \
			or bool(state.get("legacy_busy",false)) or bool(state.get("transition_busy",false)):
		_say("Wait for all native edits and their completion receipts before saving.")
		return false
	if _save_hold:
		_say("Partial edit cannot be saved. Undo it or Restore start first.")
		return false
	return true

func paint_mode_active() -> bool:
	return bench != null and not bench.applied.is_empty() and bench._tool.selected == 0

func tool_name() -> String:
	return TOOLS[maxi(0,_tools.selected)]

func radius() -> int:
	return clampi(int(bench._brush.value),0,24) if bench != null else 0

func extent() -> Vector2i:
	return Setup.extent_of(bench.applied) if bench != null and not bench.applied.is_empty() else Vector2i.ZERO

func drag_region() -> Rect2i:
	return Rect2i(anchor.min(cursor),anchor.max(cursor)-anchor.min(cursor)+Vector2i.ONE)

func select_material(id: int) -> void:
	if host != null and id not in host.simulation_worker.paint_materials():
		_say("That material is unavailable in the loaded native runtime.")
		return
	if bench != null and is_instance_valid(bench.get("breakable")): bench.breakable.editor_selected()
	if material_id != id: finish_id = 0
	material_id = id
	_refresh_finishes()
	cancel_preview()
	if bench != null:
		for index: int in bench._material.item_count:
			if bench._material.get_item_id(index) == id:
				bench._material.select(index)
				break
	if host != null: _say("%s · %s · radius %d" % [tool_name(),host.material_name(id),radius()])

# What a stroke writes: the material, with the chosen look when there is one.
func paint_value() -> int:
	return CyberMaterialFinish.value(material_id,finish_id)

func select_finish(finish: int) -> bool:
	if not CyberMaterialFinish.valid_value(CyberMaterialFinish.value(material_id,finish)): return false
	finish_id = finish
	_refresh_finishes()
	cancel_preview()
	if host != null: _say("%s · %s look" % [host.material_name(material_id),CyberMaterialFinish.label(finish)])
	return true

func _refresh_finishes() -> void:
	if _finish_select == null: return
	var rows: Array = CyberMaterialFinish.for_base(material_id)
	_finish_select.visible = not rows.is_empty()
	_finish_select.clear()
	_finish_select.add_item("Default look",0)
	for row: Array in rows:
		_finish_select.add_item(str(row[3]),int(row[0]))
		_finish_select.set_item_tooltip(_finish_select.item_count-1,str(row[4]))
	_finish_select.select(_finish_select.get_item_index(finish_id))
	_finish_select.tooltip_text = "Look of the next strokes. It changes appearance only and is saved with each cell. Converting or repainting a cell drops it."

func select_tool(tool: String) -> void:
	var index := TOOLS.find(tool)
	if index < 0: return
	if bench != null and is_instance_valid(bench.get("breakable")): bench.breakable.editor_selected()
	if bench != null and bench.get("actor_interaction") != null: bench.actor_interaction.cancel("paint_tool_selected")
	cancel_preview()
	if is_instance_valid(gen_brush): gen_brush.cancel()
	if tool == "GEN brush":
		var layout: Node = bench.workspace_layout
		if layout.canvas_only: layout.toggle_canvas()
		if layout.preset != "Studio" and not layout.apply_preset("Studio"): return
		layout.studio.show_tools(true)
		layout.studio.set_scene_mode(false)
		layout.studio.show_palette(false)
	_tools.select(index)
	if bench != null: bench._tool.select(0)
	var source := clipboard
	if is_instance_valid(bench) and is_instance_valid(bench.get("strata")) and bench.strata.active_layer() != "play":
		source = bench.strata.clipboard
	if (tool == "Paste" or (tool in Procedural.STAMP_TOOLS and tool!="Gallery Stamp")) and source.is_empty():
		_say("Select a region, then Copy before pasting or transforming.")
	elif tool=="Gallery Stamp": _say("Choose a specimen under Creative… then click to place.")
	elif tool=="Replace Material": _say("Drag a region; replace only the secondary material with the selected material.")

func _say(message: String) -> void:
	_message = message
	_status.text = message
	if bench != null: bench.message = message

func invalidate_history(reason: String = "Source changed") -> void:
	var had_history := not _undo_stack.is_empty() or not _redo_stack.is_empty() or not _agent_history.is_empty()
	_undo_stack.clear()
	_redo_stack.clear()
	_history_fence.clear()
	_agent_history.clear()
	_agent_submission = -1
	_agent_group = 0
	_history_replay.clear()
	history_notice = ""
	if had_history: _say(reason+" · undo history cleared.")

# Called on the main thread around the existing agent's authored-stamp recorder.
# Native ownership and material policy stay in their original executors.
func before_agent_receipt(receipt: Dictionary, submission: int) -> void:
	if int(receipt.get("changed",0)) == 0: return
	var before: Dictionary = receipt.get("before_source",{})
	var after := _source(receipt)
	if not host.paused or before.is_empty() or _source(_current()) != after \
			or int(before.get("generation",-1)) != int(after.generation) \
			or int(before.get("tick",-1)) != int(after.tick):
		invalidate_history("Agent drawing overlapped simulation or a World change")
		return
	if not _history_fence.is_empty() and _source(before) != _history_fence:
		invalidate_history("Another edit changed the source before agent drawing")
	if submission != _agent_submission:
		finish_agent_history()
		_agent_submission = submission
	# Each retained part fits one existing PAINT request. A single Undo drains
	# adjacent parts of this group; a human interleave starts another group.
	if not _agent_history.is_empty() \
			and _agent_history.rows.size()+receipt.get("readback",[]).size() > MAX_CELLS:
		_seal_agent_history()
	if _agent_group == 0:
		_next_history_group += 1
		_agent_group = _next_history_group
	if _agent_history.is_empty():
		_agent_history = {"rows":{},"before_edits":bench.applied.edits.duplicate(true),
			"agent_group":_agent_group,"submission":submission}

func after_agent_receipt(receipt: Dictionary) -> void:
	if int(receipt.get("changed",0)) == 0 or _agent_history.is_empty(): return
	var width := extent().x
	for row: Array in receipt.get("readback",[]):
		if row[2] == row[3]: continue
		var key := int(row[1])*width+int(row[0])
		var pair: Vector2i = _agent_history.rows.get(key,Vector2i(int(row[2]),int(row[3])))
		pair.y = int(row[3])
		_agent_history.rows[key] = pair
	_history_fence = _source(receipt)

func _seal_agent_history() -> void:
	if _agent_history.is_empty(): return
	var pending := _agent_history
	_agent_history = {}
	var ordered: Array = pending.rows.keys()
	ordered.sort()
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var after := PackedInt32Array()
	cells.resize(ordered.size()*3)
	before.resize(ordered.size())
	after.resize(ordered.size())
	var width := extent().x
	var count := 0
	for key: int in ordered:
		var pair: Vector2i = pending.rows[key]
		if pair.x == pair.y: continue
		cells[count*3] = key%width
		cells[count*3+1] = key/width
		cells[count*3+2] = pair.y
		before[count] = pair.x
		after[count] = pair.y
		count += 1
	cells.resize(count*3)
	before.resize(count)
	after.resize(count)
	if cells.is_empty():
		# A paused paint/erase round trip has no net effect. Its redundant
		# stamps must not consume Undo or erase an existing Redo branch.
		bench.applied.edits = pending.before_edits.duplicate(true)
		return
	_redo_stack.clear()
	_undo_stack.append({"label":"Agent drawing","origin":"agent","agent_group":pending.agent_group,
		"cells":cells,"before":before,"after":after,"before_edits":pending.before_edits,
		"after_edits":bench.applied.edits.duplicate(true),"recover_only":false})
	_trim_history()

func finish_agent_history() -> void:
	if not _agent_history.is_empty():
		if host.paused and _source(_current()) == _history_fence:
			_seal_agent_history()
		else:
			invalidate_history("Simulation or another edit changed the agent result")
	_agent_submission = -1
	_agent_group = 0

func installed() -> void:
	if is_instance_valid(review): review.close()
	if is_instance_valid(gen_brush): gen_brush.cancel()
	cancel_preview()
	var retired_context := _operation.duplicate(false) if str(_operation.get("kind","")) in ["art_context","gen_context"] else {}
	if not _operation.is_empty():
		_finish_deferred(_operation.get("job",{}), {"status":"invalidated","reason":"World replaced before human edit completion."})
		_retired_operation = int(_operation.operation_id)
		_retired_history_job = _operation.get("job",{})
		if _retired_history_job.has("parts"): _retired_history_job.parts.revert()
		host.simulation_worker.paint_stop()
	if _planner != null or _inline_plan != null: _planning_cancelled = true
	_operation.clear()
	selection = Rect2i()
	clipboard.clear()
	_save_hold = false
	invalidate_history("World replaced")
	if _overlay != null: _overlay.invalidate()
	if not retired_context.is_empty():
		_finish_art_context(retired_context,{"status":"invalidated","reason":"World replaced before context capture completed.","materials":PackedInt32Array()})

func flattened() -> void:
	# Admission guarantees no planner/edit/receipt remains. Retire only the old
	# construction history; preserve tools, clipboard and the current native World.
	cancel_preview()
	_save_hold = false
	invalidate_history("Authored baseline flattened")
	if _overlay != null: _overlay.invalidate()

func cancel_preview() -> void:
	dragging = false
	drag_erase = false
	_live_stroke = false
	stroke.clear()
	if _overlay != null: _overlay.queue_redraw()

func cancel() -> void:
	if is_instance_valid(bench) and is_instance_valid(bench.workspace_layout):
		var studio: Control = bench.workspace_layout.studio
		if is_instance_valid(studio): studio.dropper.set_pressed_no_signal(false)
	if is_instance_valid(review): review.invalidate()
	if is_instance_valid(shelf): shelf.compare.set_pressed_no_signal(false)
	if is_instance_valid(gen_brush): gen_brush.cancel()
	if bench != null and bench.has_method("strata_edit_action"):
		var routed: Dictionary = bench.strata_edit_action("cancel")
		if routed.get("handled",false): return
	cancel_preview()
	_history_replay.clear()
	if _planner != null or _inline_plan != null: _planning_cancelled = true
	if host != null and not _operation.is_empty():
		# A completed capture can already be waiting in the worker's receipt
		# slot. Stop fences future native slices, but that successful read must
		# not start a new Fill planner after the user cancelled this action.
		_operation.cancel_requested = true
		host.simulation_worker.paint_stop()
	_say("Stopping paint…" if busy() else "Preview cancelled.")

func _source(state: Dictionary) -> Dictionary:
	return {"generation":int(state.get("generation",-1)),"revision":int(state.get("revision",-1)),
		"tick":int(state.get("tick",-1)),"authoring_generation":int(state.get("authoring_generation",1))}

func _current() -> Dictionary:
	return host.simulation_worker.paint_state() if host != null else {}

# Art borrows this owner's read-only capture slot. It never consumes PAINT's
# receipt mailbox, and it never obtains a live World reference.
func art_context_state() -> Dictionary:
	var state := _current()
	return {"source":_source(state),"extent":extent(),"paused":host != null and host.paused,
		"busy":busy() or bool(state.get("busy",true)) or bool(state.get("art_busy",false))
			or bool(state.get("legacy_busy",false)) or bool(state.get("transition_busy",false))
			or bool(state.get("flatten_busy",false)),
		"tool":tool_name(),"material":material_id,"selection":selection,
		"backend":"CyberNativeCellWorld","max_capture_cells":MAX_CELLS}

func art_context_capture(region: Rect2i, completion: Callable, include_finishes: bool = false) -> Dictionary:
	if not completion.is_valid(): return {"ok":false,"error":"A context capture needs its response owner."}
	if not _queue_capture("gen_context" if include_finishes else "art_context",region): return {"ok":false,"error":_message}
	_operation.completion = completion
	return {"ok":true,"operation_id":int(_operation.operation_id)}

func art_context_cancel(operation_id: int) -> bool:
	if str(_operation.get("kind","")) not in ["art_context","gen_context"] or int(_operation.get("operation_id",-1)) != operation_id:
		return false
	_operation.cancel_requested = true
	host.simulation_worker.paint_stop()
	return true

func _finish_art_context(operation: Dictionary, receipt: Dictionary) -> void:
	if str(operation.get("kind","")) not in ["art_context","gen_context"]: return
	# Retire progress before returning ownership. The callback may immediately
	# queue another capture or choose its own next-action message.
	var message := str(receipt.get("reason","")).strip_edges()
	if str(receipt.get("status","")) == "completed":
		message = "Native context captured · %d cells." % receipt.get("materials",PackedInt32Array()).size()
	elif message.is_empty():
		message = "Native context capture did not complete."
	_say(message)
	var completion: Callable = operation.get("completion",Callable())
	if not completion.is_valid(): return
	var copied := receipt.duplicate(true)
	copied.source = _source(receipt)
	copied.extent = extent()
	completion.call(copied)

func _ready_to_author(allow_hold: bool = false, continuing_history: bool = false, live_brush: bool = false) -> bool:
	if host == null or bench.applied.is_empty(): return false
	if bench.has_method("strata_play_edit_reason"):
		var layer_reason: String = bench.strata_play_edit_reason()
		if not layer_reason.is_empty():
			_say(layer_reason)
			return false
	if bench.is_flatten_pending() or bool(_current().get("flatten_busy",false)):
		_say("Wait for Flatten material capture and baseline adoption.")
		return false
	if _planner != null or _inline_plan != null or not _operation.is_empty() or (not continuing_history and not _history_replay.is_empty()) \
			or not host.pending_microscenario_apply.is_empty() or bench.step_pending \
			or host.simulation_worker.has_failed() or bool(_current().get("busy",true)) \
			or bool(_current().get("art_busy",false)) or (not live_brush and bool(_current().get("legacy_busy",false))):
		_say("Wait for the current native operation.")
		return false
	if host.water_controlled_run_active() or host._microscenario_execution_locked():
		_say("This controlled session does not admit painting.")
		return false
	if bench._stream.button_pressed or bool(host.tower_context.get("workbench_source",{}).get("stream_enabled",false)):
		_say("Stop the active powder stream before authoring.")
		return false
	if not host.paused and not live_brush:
		_say("Pause the simulation before drawing, copying or filling.")
		return false
	if _save_hold and not allow_hold:
		_say("Undo the partial edit or Restore start before continuing.")
		return false
	return true

func _pixel(event: InputEventMouse) -> Vector2i:
	return host.world_cell_from_pointer_position(event.position, true)

func _clear_pointer() -> void:
	_pointer_screen = Vector2.INF
	if not dragging: cursor = Vector2i(-1,-1)

func refresh_pointer() -> void:
	if dragging or not _pointer_screen.is_finite(): return
	# Keep the pointer in screen space so stationary hover previews also follow
	# toolbar zoom, camera follow, window stretch and layout changes. No input
	# is synthesized and active stroke/selection anchors remain untouched.
	var local: Vector2 = host._world_view_screen_transform().affine_inverse() * _pointer_screen
	cursor = host.world_cell_from_pointer_position(local)

func world_input(event: InputEvent) -> bool:
	if not paint_mode_active() or not event is InputEventMouse: return false
	_pointer_screen = host._world_view_pointer_screen_position(event.position, host._world_view_screen_transform())
	if event is InputEventMouseButton and event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed: cancel_preview()
		return false
	if event is InputEventMouseMotion and bench._pan: return false
	var position: Vector2i = _pixel(event) if dragging or event is InputEventMouseButton \
		else host.world_cell_from_pointer_position(event.position)
	if position.x >= 0: cursor = position
	if host.paused and is_instance_valid(shelf) and is_instance_valid(bench.workspace_layout):
		var studio: Control = bench.workspace_layout.studio
		if is_instance_valid(studio) and studio.dropper.button_pressed:
			if event is InputEventMouseButton and event.pressed:
				studio.sample_cell(position,event.button_index != MOUSE_BUTTON_LEFT)
			return true
		if shelf.compare.button_pressed and event is InputEventMouseButton and event.pressed:
			shelf.compare.button_pressed = false
			_say("Comparison closed · paint with A")
			return true
	if not host.paused:
		if dragging and not _live_stroke: cancel_preview()
		return _live_brush_input(event,position)
	if _live_stroke:
		cancel_preview()
		return true
	if event is InputEventMouseMotion:
		if dragging and position.x >= 0 and (tool_name() in ["Brush","Eraser","GEN brush"] or drag_erase):
			if stroke.is_empty() or stroke.back() != cursor:
				if stroke.size() >= 4096:
					cancel_preview()
					_say("Stroke sample budget reached; draw a shorter gesture.")
				else: stroke.append(cursor)
		return true
	if not event is InputEventMouseButton: return false
	if event.pressed:
		if position.x < 0 or not _ready_to_author(): return true
		anchor = cursor
		drag_erase = event.button_index == MOUSE_BUTTON_RIGHT or tool_name() == "Eraser"
		if tool_name() == "Fill" and not drag_erase:
			fill_at(cursor)
			return true
		dragging = true
		stroke = [cursor]
		return true
	if not dragging: return true
	if position.x < 0:
		cancel_preview()
		_say("Drawing cancelled outside the canvas.")
		return true
	var job := {"tool":"Brush" if drag_erase else tool_name(),"anchor":anchor,"cursor":cursor,
		"radius":radius(),"material":0 if drag_erase else paint_value(),"stroke":stroke.duplicate()}
	dragging = false
	stroke.clear()
	if tool_name() == "GEN brush":
		if is_instance_valid(gen_brush): gen_brush.gesture(job,drag_erase)
		drag_erase = false
		return true
	if job.tool == "Select":
		selection = Rect2i(anchor.min(cursor),anchor.max(cursor)-anchor.min(cursor)+Vector2i.ONE)
		selection_changed.emit(selection)
		selection_drawn.emit(selection)
		_say("Selected %d × %d · Ctrl+C captures native materials." % [selection.size.x,selection.size.y])
	elif job.tool == "Paste": paste_at(cursor)
	elif job.tool == "Replace Material":
		replace_region(Rect2i(anchor.min(cursor),anchor.max(cursor)-anchor.min(cursor)+Vector2i.ONE))
	elif job.tool in Procedural.TOOLS:
		if job.tool in Procedural.STAMP_TOOLS and job.tool!="Gallery Stamp":
			if clipboard.is_empty() or int(clipboard.get("generation",-1))!=int(_current().get("generation",-2)):
				_say("Copy a current native selection before transforming.")
				return true
		job.params=procedural_options.duplicate()
		job.clipboard=clipboard.duplicate(true) if job.tool in Procedural.STAMP_TOOLS and job.tool!="Gallery Stamp" else {}
		job.selection=selection
		_begin_plan(job,str(job.tool))
	else: _begin_plan(job,str(job.tool))
	return true

# Running brush gestures reuse the original bounded Workbench disc queue and
# authored-stamp recorder. Simulation already invalidates paused edit history;
# live strokes do not pretend to capture an atomic before/after cell snapshot.
# All other PAINT tools retain their acknowledged paused transaction path.
func _live_brush_input(event: InputEventMouse, position: Vector2i) -> bool:
	if event is InputEventMouseButton:
		if not event.pressed:
			if _live_stroke: _live_brush_stamp(position)
			cancel_preview()
			return true
		if event.button_index != MOUSE_BUTTON_RIGHT and tool_name() not in ["Brush","Eraser"]:
			_say("Use Brush / Eraser while running; pause for shapes, selection and Fill.")
			return true
		if position.x < 0 or not _ready_to_author(false,false,true): return true
		dragging = true
		_live_stroke = true
		drag_erase = event.button_index == MOUSE_BUTTON_RIGHT or tool_name() == "Eraser"
		stroke.clear()
	_live_brush_stamp(position)
	return true

func _live_brush_stamp(position: Vector2i) -> void:
	if not dragging or position.x < 0: return
	if not stroke.is_empty() and stroke.back() == position: return
	if stroke.size() >= 4096:
		cancel_preview()
		_say("Live stroke sample budget reached; release and draw a shorter gesture.")
		return
	if not _ready_to_author(false,false,true): return
	if bench.paint(position,0 if drag_erase else paint_value()):
		stroke.append(position)
		_say("Live brush · actors keep running · pause for precise shapes and Undo/Redo.")
	else:
		_say(str(bench.message))

func key_input(event: InputEvent) -> bool:
	if not paint_mode_active() or not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode == KEY_S and (event.ctrl_pressed or event.meta_pressed):
		bench._commit_field()
		bench.save_setup()
		return true
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit: return false
	if event.keycode == KEY_ESCAPE:
		if busy() or dragging or host.paused:
			cancel()
			return true
		return false
	if not host.paused: return false
	if event.ctrl_pressed or event.meta_pressed:
		match event.keycode:
			KEY_C: copy_selection()
			KEY_V: select_tool("Paste")
			KEY_Z:
				if event.shift_pressed: redo()
				else: undo()
			KEY_Y: redo()
			_: return false
		return true
	var key_tools := {KEY_B:"Brush",KEY_E:"Eraser",KEY_L:"Line",KEY_R:"Rectangle",
		KEY_O:"Outline",KEY_S:"Select",KEY_G:"Fill",KEY_V:"Paste"}
	if key_tools.has(event.keycode):
		select_tool(key_tools[event.keycode])
		return true
	if event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
		bench._brush.value = clampi(radius()+(-1 if event.keycode == KEY_BRACKETLEFT else 1),0,24)
		return true
	return false

func _request(kind: String, state: Dictionary) -> Dictionary:
	var guards: Array = []
	if bench.applied.get("source",[]).size() == 3:
		guards.append(Rect2i(int(bench.applied.source[0]),int(bench.applied.source[1]),4,24))
	return {"kind":kind,"expected_generation":int(state.generation),
		"expected_revision":int(state.revision),"expected_tick":int(state.tick),
		"expected_authoring_generation":int(state.get("authoring_generation",1)),"protected":guards}

func _queue_capture(kind: String, region: Rect2i, seed: Vector2i = Vector2i.ZERO,
		expected_source: Dictionary = {}) -> bool:
	if not _ready_to_author(): return false
	if not region.has_area() or region.size.x*region.size.y > MAX_CELLS \
			or not Rect2i(Vector2i.ZERO,extent()).encloses(region):
		_say("Select a complete region of at most 262144 cells inside the canvas.")
		return false
	var state := _current()
	if not expected_source.is_empty() and _source(state) != expected_source:
		_say("Native source changed during fill expansion; no paint applied.")
		return false
	var request := _request("capture",state)
	request.region = region
	var admitted: Dictionary = host.simulation_worker.paint_queue(request)
	if admitted.get("status","") != "queued":
		_say(str(admitted.get("reason","Native capture refused.")))
		return false
	_operation = {"kind":kind,"operation_id":admitted.operation_id,"seed":seed,
		"material":paint_value(),"generation":state.generation}
	_say("Capturing native materials…")
	return true

func copy_selection() -> bool:
	if bench != null and bench.has_method("strata_edit_action"):
		var routed: Dictionary = bench.strata_edit_action("copy")
		if routed.get("handled",false): return bool(routed.get("ok",false))
	return _queue_capture("copy",selection)

func fill_at(point: Vector2i) -> bool:
	if _phase_profile_enabled: _fill_phase_accum={"capture_elapsed_usec":0,"capture_inside_step_wall_usec":0,"capture_attempts":0}
	var region := selection
	if not region.has_area() or not region.has_point(point):
		var size := Vector2i(256,256).min(extent())
		region = Rect2i((point-size/2).clamp(Vector2i.ZERO,extent()-size),size)
	return _queue_capture("fill",region,point)

func replace_region(region: Rect2i) -> bool:
	if int(procedural_options.secondary)==paint_value():
		_say("Select distinct source (secondary) and replacement materials.")
		return false
	if not _queue_capture("replace",region): return false
	_operation.source_material=int(procedural_options.secondary)
	return true

func paste_at(point: Vector2i) -> bool:
	if clipboard.is_empty():
		_say("Select a region and Copy first.")
		return false
	if int(clipboard.generation) != int(_current().get("generation",-1)):
		clipboard.clear()
		_say("The source World changed. Copy a new selection.")
		return false
	var skip_empty: bool = _transparent_paste != null and _transparent_paste.button_pressed
	return _begin_plan({"tool":"Paste","cursor":point,"clipboard":clipboard.duplicate(true),
		"skip_empty":skip_empty},"Transparent paste" if skip_empty else "Paste")

func commit_cells(cells: PackedInt32Array, label: String = "Paint", completion_token: int = 0) -> bool:
	# An optional value token lets a caller distinguish its own completion,
	# including cancellation/refusal before native admission. Existing callers
	# retain the same queue, planning, history and receipt ownership.
	return _begin_plan({"tool":"Cells","cells":cells.duplicate(),"cells_completion_token":completion_token},label)


# Content and provenance use the same preflight and receipt as a human stroke.
# Partial receipts record the ordinary prefix without claiming a whole proposal.
func commit_proposal(cells: PackedInt32Array, expected: PackedInt32Array, metadata_key: String,
		after: Array, label: String, completion_token: int = 0) -> bool:
	if metadata_key not in ["gen_regions","art_receipts"] or cells.is_empty() or expected.size()*3 != cells.size():
		return false
	var meta := {"key":metadata_key,"before":bench.applied.get(metadata_key,[]).duplicate(true),"after":after.duplicate(true)}
	return _begin_plan({"tool":"Cells","cells":cells.duplicate(),"expected_before":expected.duplicate(),
		"metadata":meta,"cells_completion_token":completion_token},label)


## A Worldsmith placement: these Play cells and the parts other owners hold, as one action with
## one Undo. `parts` is a worldsmith/transaction.gd. Cells may be empty.
func commit_assembly(parts: RefCounted, cells: PackedInt32Array, expected: PackedInt32Array, label: String, completion_token: int = 0) -> bool:
	if expected.size()*3 != cells.size(): return false
	if cells.is_empty():
		if not _ready_to_author(): return false
		finish_agent_history()
		var why: String = parts.apply(true)
		if why.is_empty(): _record_parts(parts,label)
		_say(label+" placed." if why.is_empty() else why)
		_finish_deferred({"cells_completion_token":completion_token},{"status":"completed" if why.is_empty() else "refused","applied":0,"reason":why,"recorded":why.is_empty()})
		return why.is_empty()
	return _begin_plan({"tool":"Cells","cells":cells.duplicate(),"expected_before":expected.duplicate(),
		"parts":parts,"cells_completion_token":completion_token},label)


## An accepted lamp or structure edit takes its turn in Undo. While the World runs there is no
## turn to take: the next tick retires Play's history, as it always has.
func record_owner_edit(parts: RefCounted) -> bool:
	if host == null or not host.paused or busy() or _save_hold: return false
	var state := _current()
	if bool(state.get("busy",true)) or bool(state.get("legacy_busy",false)) or bool(state.get("art_busy",false)) or not bool(state.get("paused",false)): return false
	finish_agent_history()
	_record_parts(parts,parts.label)
	return true


func _record_parts(parts: RefCounted, label: String) -> void:
	var now := _source(_current())
	if not _history_fence.is_empty() and _history_fence != now: invalidate_history("The source changed")
	_history_fence = now
	_redo_stack.clear()
	_undo_stack.append({"label":label,"cells":PackedInt32Array(),"before":PackedInt32Array(),"after":PackedInt32Array(),
		"before_edits":[],"after_edits":[],"recover_only":false,"parts":parts})
	parts.settle()
	completed_actions += 1
	_trim_history()


func assembly_is_next(token: String) -> bool:
	return not _undo_stack.is_empty() and _undo_stack.back().has("parts") and _undo_stack.back().parts.token == token


# A record without Play cells is over when its owners answer.
func _reverse_parts(action: String, record: Dictionary) -> bool:
	var why: String = record.parts.apply(action == "redo")
	if why.is_empty():
		record.parts.settle()
		(_undo_stack if action == "undo" else _redo_stack).pop_back()
		(_redo_stack if action == "undo" else _undo_stack).append(record)
		completed_actions += 1
	_say("%s %s." % [action.capitalize(),record.label] if why.is_empty() else why)
	_notify_history({"history_action":action,"history_record":record,"label":action.capitalize()+" "+str(record.label)},
		{"status":"completed" if why.is_empty() else "refused","reason":why,"recorded":true},false)
	return why.is_empty()


static func _set_metadata(setup: Dictionary, metadata: Dictionary, reverse: bool) -> void:
	var values: Array = metadata.before if reverse else metadata.after
	if values.is_empty(): setup.erase(metadata.key)
	else: setup[metadata.key] = values.duplicate(true)


func strata_capture(region: Rect2i, token: int) -> bool:
	# Strata borrows the ordinary queue and its single receipt consumer. It
	# neither reads the Play World nor competes for worker publications.
	if token <= 0 or not _queue_capture("strata_capture", region): return false
	_operation.job = {"strata_token": token}
	return true


func strata_commit(cells: PackedInt32Array, token: int, expected_before: PackedInt32Array = PackedInt32Array()) -> bool:
	if token <= 0 or cells.is_empty() or cells.size() > 4096 * 3: return false
	var job := {"tool":"Cells", "cells":cells.duplicate(), "strata_token":token}
	if not expected_before.is_empty(): job.expected_before = expected_before.duplicate()
	return _begin_plan(job, "Strata native placement")


func strata_stop(token: int) -> void:
	# Stop only this caller's owned operation; never cancel unrelated painting.
	if int(_planning_job.get("strata_token", -1)) == token: _planning_cancelled = true
	if int(_operation.get("job", {}).get("strata_token", -1)) == token:
		_operation.cancel_requested = true
		host.simulation_worker.paint_stop()

func begin_deferred_brush(point: Vector2i, material: int, brush_radius: int, token: int) -> bool:
	if CyberMaterialFinish.material_of(material) not in host.simulation_worker.paint_materials() or brush_radius < 0 or brush_radius > 24:
		_say("Deferred human brush has an unsupported material or radius.")
		return false
	return _begin_plan({"tool":"Brush","anchor":point,"cursor":point,"stroke":[point],
		"radius":brush_radius,"material":material,"deferred_art_token":token},"Human brush")

func _finish_deferred(job: Dictionary, receipt: Dictionary) -> void:
	if int(job.get("cells_completion_token",0)) > 0:
		cells_operation_finished.emit(int(job.cells_completion_token),receipt.duplicate(true))
	if job.has("deferred_art_token"):
		deferred_brush_finished.emit(int(job.deferred_art_token),receipt.duplicate(true))
	if job.has("strata_token"):
		strata_operation_finished.emit(int(job.strata_token),receipt.duplicate(true))

func _begin_plan(job: Dictionary, label: String) -> bool:
	if not _ready_to_author(): return false
	finish_agent_history()
	job.setup = bench.applied.duplicate(true)
	if job.has("parts"): job.parts.dress(job.setup,true)
	job.generated = bench._generated_active.duplicate(true)
	job.material_baseline = bench._material_baseline.duplicate(false)
	job.extent = extent()
	job.fence = _source(_current())
	job.label = label
	return _start_planner(job)

func _start_planner(job: Dictionary) -> bool:
	if _phase_profile_enabled: job.phase_profile=true
	_planning_job = job
	_planning_cancelled = false
	if preload("res://scripts/web_execution_policy.gd").inline_jobs():
		# Only copied input is prepared here. The next ordinary process turn
		# still owns admission, cancellation, source and generation checks.
		_inline_plan = _plan(job)
		_say("Planning "+str(job.label)+"…")
		return true
	_planner = Thread.new()
	var error: Error = _planner.start(_plan.bind(job))
	if error != OK:
		_planner = null
		_planning_job = {}
		_history_replay.clear()
		_say("Could not start bounded paint planning.")
		_finish_deferred(job,{"status":"refused","applied":0,"reason":_message})
		_notify_history(job,{"status":"refused","reason":_message},false)
		return false
	_say("Planning "+str(job.label)+"…")
	return true

# Copied values only: this thread never reads a World or scene object.
func _plan(job: Dictionary) -> Dictionary:
	var profile: bool = bool(job.get("phase_profile",false))
	var geometry_started: int = Time.get_ticks_usec() if profile else 0
	var cells := PackedInt32Array()
	var shape: Dictionary = {}
	var dimensions: Vector2i = job.extent
	match str(job.tool):
		"Cells": cells = job.cells
		"Replace Material":
			shape=Procedural.replace_material(job.region,job.materials,int(job.source_material),int(job.material))
			if not shape.get("accepted",false): return shape
			cells=shape.cells
		"Curve","Mirror Line","Gradient","Texture","Pattern","Contour","Flip H","Flip V","Rotate 90","Repeat Stamp","Tile","Gallery Stamp":
			shape=Procedural.plan(str(job.tool),job.anchor,job.cursor,int(job.radius),int(job.material),dimensions,
				job.params,job.get("clipboard",{}),job.get("selection",Rect2i()),MAX_CELLS)
			if not shape.get("accepted",false): return shape
			cells=shape.cells
		"Line","Taper Line": shape = Shapes.line(job.anchor,job.cursor,int(job.radius),dimensions,MAX_CELLS,job.tool == "Taper Line")
		"Rectangle","Outline":
			shape = Shapes.rectangle(job.anchor,job.cursor,job.tool == "Rectangle",dimensions,MAX_CELLS)
		"Brush","Eraser":
			var samples: Array = job.stroke.duplicate()
			if samples.is_empty(): samples.append(job.anchor)
			if samples.back() != job.cursor: samples.append(job.cursor)
			var keys := {}
			var work_bound := 0
			for index: int in maxi(1,samples.size()-1):
				var from: Vector2i = samples[mini(index,samples.size()-1)]
				var to: Vector2i = samples[mini(index+1,samples.size()-1)]
				work_bound += (maxi(absi(to.x-from.x),absi(to.y-from.y))+1)*(2*int(job.radius)+1)*(2*int(job.radius)+1)
				if work_bound > 16000000: return {"accepted":false,"error":"Stroke planning budget reached; draw a shorter gesture."}
				var segment: Dictionary = Shapes.line(from,to,int(job.radius),dimensions,MAX_CELLS)
				if not segment.accepted: return segment
				var pairs: PackedInt32Array = segment.cells
				for i: int in range(0,pairs.size(),2):
					keys[pairs[i+1]*dimensions.x+pairs[i]] = true
					if keys.size() > MAX_CELLS: return {"accepted":false,"error":"Stroke exceeds 262144 cells."}
			var ordered: Array = keys.keys()
			ordered.sort()
			cells.resize(ordered.size()*3)
			for i: int in ordered.size():
				cells[i*3] = int(ordered[i])%dimensions.x
				cells[i*3+1] = int(ordered[i])/dimensions.x
				cells[i*3+2] = int(job.material)
		"Paste":
			var clip: Dictionary = job.clipboard
			var clip_size: Vector2i = clip.size
			if clip_size.x <= 0 or clip_size.y <= 0 or clip_size.x > dimensions.x or clip_size.y > dimensions.y \
					or clip.materials.size() != clip_size.x * clip_size.y or clip.materials.size() > MAX_CELLS:
				return {"accepted":false,"error":"Paste requires a complete copied rectangle within the 262144-cell limit."}
			var source := PackedInt32Array()
			source.resize(clip.materials.size()*2)
			for i: int in clip.materials.size():
				source[i*2] = i%clip_size.x
				source[i*2+1] = i/clip_size.x
			shape = Shapes.stamp_materials(source,clip.materials,Vector2i.ZERO,job.cursor,dimensions,MAX_CELLS)
			if not shape.accepted: return shape
			# Validate the entire original footprint before omitting Empty. The
			# resulting single packet is shared by native admission and history.
			var skip_empty := bool(job.get("skip_empty",false))
			var written := 0
			cells.resize(clip.materials.size()*3)
			for i: int in clip.materials.size():
				if skip_empty and shape.materials[i] == 0: continue
				cells[written] = shape.cells[i*2]
				cells[written+1] = shape.cells[i*2+1]
				cells[written+2] = shape.materials[i]
				written += 3
			if written == 0: return {"accepted":false,"error":"Only Empty was copied. Transparent paste has nothing to place."}
			cells.resize(written)
		"Fill":
			shape = Shapes.fill_connected(job.seed,job.region.position,job.region.size,
				job.materials,dimensions,MAX_CELLS)
		_: return {"accepted":false,"error":"Unknown paint tool."}
	if cells.is_empty():
		if not shape.get("accepted",false): return shape
		cells.resize(int(shape.count)*3)
		for i: int in int(shape.count):
			cells[i*3] = shape.cells[i*2]
			cells[i*3+1] = shape.cells[i*2+1]
			cells[i*3+2] = int(job.material)
	var history_started: int = Time.get_ticks_usec() if profile else 0
	var candidate: Dictionary
	var base: Dictionary = job.setup
	if job.has("metadata"):
		base = base.duplicate(true)
		_set_metadata(base,job.metadata,job.get("history_action","") == "undo")
	if job.has("override_edits"):
		candidate = base.duplicate(true)
		candidate.edits = job.override_edits.duplicate(true)
		var error: String = Setup.validate(candidate)
		if not error.is_empty(): return {"accepted":false,"error":error}
		var body: String = JSON.stringify(candidate)
		if not job.get("material_baseline",{}).is_empty():
			error = MaterialBaseline.validate_document(candidate,job.material_baseline)
			if not error.is_empty(): return {"accepted":false,"error":error}
		elif not job.generated.is_empty():
			body = JSON.stringify({"format":Store.FORMAT,"version":1,
				"generation":Store.provenance(job.generated),"starting_setup":candidate})
		elif Setup.rectangles(candidate).has("error"):
			return {"accepted":false,"error":"Restored authoring state exceeds its rectangle budget."}
		if body.to_utf8_buffer().size() > Setup.BYTE_LIMIT:
			return {"accepted":false,"error":"Restored authoring state exceeds the file budget."}
	else:
		var prepared: Dictionary = History.prepare(base,cells,job.generated,job.get("material_baseline",{}))
		if not prepared.accepted: return prepared
		candidate = prepared.setup
	var planned: Dictionary = {"accepted":true,"error":"","cells":cells,"setup":candidate}
	if str(job.tool)=="Replace Material": planned.expected_before=shape.expected_before
	if profile: planned.phase_profile={"geometry_wall_usec":history_started-geometry_started,
		"history_prepare_wall_usec":Time.get_ticks_usec()-history_started}
	return planned

func _consume_plan() -> void:
	if _inline_plan != null:
		var inline_result: Variant = _inline_plan
		_inline_plan = null
		_admit_plan(inline_result)
		return
	if _planner == null or _planner.is_alive(): return
	var planned: Variant = _planner.wait_to_finish()
	_planner = null
	_admit_plan(planned)

func _admit_plan(planned: Variant) -> void:
	var job := _planning_job
	_planning_job = {}
	if _planning_cancelled:
		_history_replay.clear()
		_say("Planning cancelled; no cells queued.")
		_finish_deferred(job,{"status":"cancelled","applied":0,"reason":_message})
		_notify_history(job,{"status":"cancelled","reason":_message},false)
		return
	if planned is Dictionary and str(job.get("tool","")) == "Fill" \
			and str(planned.get("unread_edge","")) != "":
		# No edit has been queued; grow one bounded native capture toward the
		# actual unread component boundary and retry against the same source.
		if _source(_current()) != job.fence or not host.paused:
			_say("Native source changed during fill expansion; no paint applied.")
			return
		var expanded: Rect2i = Shapes.grow_fill_capture(job.region,
			str(planned.unread_edge),job.extent,MAX_CELLS,planned.get("component_bounds",Rect2i()))
		if not expanded.has_area():
			_say("Fill requires more than 262144 sampled cells. Use a smaller enclosed region.")
			return
		if _queue_capture("fill",expanded,job.seed,job.fence):
			_say("Expanding fill capture to %d × %d cells…" % [expanded.size.x,expanded.size.y])
		return
	if not planned is Dictionary or not planned.get("accepted",false):
		_history_replay.clear()
		_say(str(planned.get("error","Paint planning failed.")) if planned is Dictionary else "Paint planning failed.")
		_finish_deferred(job,{"status":"refused","applied":0,"reason":_message})
		_notify_history(job,{"status":"refused","reason":_message},false)
		return
	if _source(_current()) != job.fence or not host.paused or not host.pending_microscenario_apply.is_empty():
		_history_replay.clear()
		_say("Native source changed during planning; draw again.")
		_finish_deferred(job,{"status":"invalidated","applied":0,"reason":_message})
		_notify_history(job,{"status":"invalidated","reason":_message},false)
		return
	var request := _request("edit",job.fence)
	request.cells = planned.cells
	if job.has("expected_before"): request.expected_before = job.expected_before
	if str(job.tool)=="Replace Material":
		request.expected_before=planned.expected_before
		request.source_allowed=PackedInt32Array([CyberMaterialFinish.material_of(job.source_material)])
	# The other owners of a placement go first and can be taken back at once. Play goes last.
	if job.has("parts"):
		var why: String = job.parts.apply(str(job.get("history_action","")) != "undo")
		if not why.is_empty():
			_history_replay.clear()
			_say(why)
			_finish_deferred(job,{"status":"refused","applied":0,"reason":_message})
			_notify_history(job,{"status":"refused","reason":_message},false)
			return
	var admitted: Dictionary = host.simulation_worker.paint_queue(request)
	if admitted.get("status","") != "queued":
		if job.has("parts"): job.parts.revert()
		_history_replay.clear()
		_say(str(admitted.get("reason","Native paint refused.")))
		_finish_deferred(job,{"status":"refused","applied":0,"reason":_message})
		_notify_history(job,{"status":"refused","reason":_message},false)
		return
	if host.has_method("material_edit_admitted"):
		host.material_edit_admitted()
	_operation = {"kind":"edit","operation_id":admitted.operation_id,"job":job,"planned":planned}
	_say(str(job.label)+" queued · awaiting native confirmation…")

func _process(_delta: float) -> void:
	if host == null: return
	refresh_pointer()
	_consume_plan()
	var state := _current()
	var receipt_id: int = int(state.get("result_operation_id",0))
	var owned_id: int = int(_operation.get("operation_id",-1))
	if bool(state.get("receipt_ready",false)) and (receipt_id == owned_id or (receipt_id > 0 and receipt_id == _retired_operation)):
		var receipt: Dictionary = host.simulation_worker.paint_take_result()
		if not receipt.is_empty(): _receive(receipt)
		if receipt_id == _retired_operation: _retired_operation = 0
		state = _current()
	# The agent's acknowledged before/after fence is recorded when its owner
	# consumes the receipt. Do not clear history in the publication/consume gap.
	if not busy() and not bool(state.get("art_busy",false)) \
			and not _history_fence.is_empty() and _source(state) != _history_fence:
		invalidate_history("Simulation or another edit changed the source")
	if not clipboard.is_empty() and int(clipboard.generation) != int(state.get("generation",-1)):
		clipboard.clear()
	_copy.disabled = busy() or not selection.has_area()
	_paste.disabled = busy() or clipboard.is_empty()
	_undo_button.disabled = not history_available("undo")
	_redo_button.disabled = not history_available("redo")
	_undo_button.tooltip_text = "Ctrl+Z · "+(str(_undo_stack.back().label) if not _undo_stack.is_empty() else "No recorded edit") \
		+" · Stop the agent first. "+history_notice
	_cancel_button.disabled = not busy() and not dragging
	if not _operation.is_empty():
		_status.text = "%s · %s · %d / %d cells" % [_operation.get("kind","Paint"),state.get("status","queued"),
			int(state.get("applied",state.get("checked",0))),int(state.get("requested_cells",0))]
	if bench != null and bench.has_method("strata_edit_action") and is_instance_valid(bench.strata):
		bench.strata.update_editor_controls(self)

func _receive(receipt: Dictionary) -> void:
	last_result = receipt.duplicate(true)
	last_receipt = last_result
	if int(receipt.get("operation_id",-1)) == _retired_operation:
		var retired := receipt.duplicate(true)
		retired.status = "invalidated"
		retired.reason = "History result belongs to the previous World; current start is unchanged."
		retired.recorded = false
		_notify_history(_retired_history_job,retired,false)
		_retired_history_job = {}
		return
	if _operation.is_empty() or int(receipt.get("operation_id",-1)) != int(_operation.operation_id): return
	var operation := _operation
	_operation = {}
	var current := _current()
	if str(operation.get("kind","")) in ["art_context","strata_capture"] and receipt.get("materials") is PackedInt32Array:
		# These readers count and copy material identity. Looks stay with Play cells.
		receipt = receipt.duplicate(false)
		var plain: PackedInt32Array = receipt.materials.duplicate()
		for i: int in plain.size(): plain[i] = CyberMaterialFinish.material_of(plain[i])
		receipt.materials = plain
	if str(operation.get("kind","")) in ["art_context","gen_context"]:
		var observed := receipt.duplicate(false)
		if bool(operation.get("cancel_requested",false)):
			observed.status = "cancelled"
			observed.reason = "Context capture cancelled."
			observed.materials = PackedInt32Array()
		elif _source(receipt) != _source(current) or int(receipt.get("observed_generation",-1)) != int(current.get("generation",-2)):
			observed.status = "invalidated"
			observed.reason = "Native World changed before context capture publication."
			observed.materials = PackedInt32Array()
		_finish_art_context(operation,observed)
		return
	if int(receipt.generation) != int(current.get("generation",-1)) \
			or int(receipt.get("observed_generation",-1)) != int(receipt.generation):
		if operation.get("job",{}).has("parts"): operation.job.parts.revert()
		invalidate_history("Old World result retired")
		_say("Paint result belongs to the previous World; current start is unchanged.")
		var retired := receipt.duplicate(true)
		retired.status = "invalidated"
		retired.reason = _message
		retired.recorded = false
		_finish_deferred(operation.get("job",{}),retired)
		_notify_history(operation.get("job",{}),retired,false)
		return
	if str(operation.kind) != "edit":
		if _phase_profile_enabled and operation.kind=="fill":
			_fill_phase_accum.capture_elapsed_usec=int(_fill_phase_accum.get("capture_elapsed_usec",0))+int(receipt.get("elapsed_usec",0))
			_fill_phase_accum.capture_inside_step_wall_usec=int(_fill_phase_accum.get("capture_inside_step_wall_usec",0))+int(receipt.get("authoring_phase_profile",{}).get("inside_step_wall_usec",0))
			_fill_phase_accum.capture_attempts=int(_fill_phase_accum.get("capture_attempts",0))+1
		if operation.kind == "strata_capture":
			var copied := receipt.duplicate(true)
			if bool(operation.get("cancel_requested",false)):
				copied.status = "cancelled"
				copied.reason = "Strata capture stopped before approval; no write queued."
			_finish_deferred(operation.get("job",{}), copied)
			return
		if bool(operation.get("cancel_requested",false)):
			_say("Capture cancelled; no follow-up paint was queued.")
			return
		if str(receipt.status) != "completed":
			_say(str(receipt.get("reason","Native capture cancelled.")))
			return
		if operation.kind == "copy":
			clipboard = {"size":receipt.region.size,"materials":receipt.materials.duplicate(),
				"generation":receipt.generation,"origin":receipt.region.position}
			_say("Copied %d native cells including Empty · Ctrl+V to paste." % receipt.materials.size())
		elif operation.kind=="replace":
			if _source(receipt)!=_source(current):
				_say("Replacement source changed during capture; nothing queued.")
				return
			var replacement_job: Dictionary = {"tool":"Replace Material","region":receipt.region,"materials":receipt.materials,
				"source_material":operation.source_material,"material":operation.material,"setup":bench.applied.duplicate(true),
				"generated":bench._generated_active.duplicate(true),"extent":extent(),"material_baseline":bench._material_baseline.duplicate(false),
				"fence":_source(receipt),"label":"Replace Material"}
			_start_planner(replacement_job)
		else:
			var job := {"tool":"Fill","region":receipt.region,"materials":receipt.materials,
				"seed":operation.seed,"material":operation.material,"setup":bench.applied.duplicate(true),
				"generated":bench._generated_active.duplicate(true),"extent":extent(),
				"material_baseline":bench._material_baseline.duplicate(false),
				"fence":_source(receipt),"label":"Fill"}
			_start_planner(job)
		return
	if _phase_profile_enabled:
		var phase: Dictionary = operation.get("planned",{}).get("phase_profile",{}).duplicate(true)
		if str(operation.job.get("tool",""))=="Fill": phase.merge(_fill_phase_accum,true)
		last_receipt.creative_phase_profile=phase
	if operation.job.has("parts") and (int(receipt.get("applied",0))*3 != operation.planned.cells.size() or str(receipt.status) != "completed"):
		_unwind(operation,receipt)
		return
	if operation.job.has("unwinding"):
		_unwound(operation,receipt)
		return
	_receive_edit(operation,receipt,current)
	if operation.job.has("parts"):
		if _save_hold: operation.job.parts.revert()
		else: operation.job.parts.settle()
	var completed := receipt.duplicate(true)
	completed.recorded = not _save_hold
	if _save_hold: completed.reason = _message
	_finish_deferred(operation.job,completed)

# A placement is whole or it is not there. Play refused, or stopped part way: the other owners go
# back now, and any cells that did land are painted back to what they were.
func _unwind(operation: Dictionary, receipt: Dictionary) -> void:
	var job: Dictionary = operation.job
	_history_replay.clear()
	var whole: bool = job.parts.revert()
	var reason := str(receipt.get("reason","")).strip_edges()
	if reason.is_empty(): reason = "The edit was stopped."
	var landed := int(receipt.get("applied",0))
	if landed > 0:
		var cells: PackedInt32Array = receipt.cells.duplicate()
		for i: int in landed: cells[i*3+2] = receipt.before[i]
		var request := _request("edit",_source(_current()))
		request.cells = cells
		request.expected_before = receipt.after
		var admitted: Dictionary = host.simulation_worker.paint_queue(request)
		if admitted.get("status","") == "queued":
			_operation = {"kind":"edit","operation_id":admitted.operation_id,"planned":{"cells":cells},
				"job":{"label":job.label,"unwinding":job,"reason":reason,"whole":whole}}
			_say("Taking %s back…" % job.label)
			return
		whole = false
	_rest(job,reason,whole,receipt)


func _unwound(operation: Dictionary, receipt: Dictionary) -> void:
	var complete: bool = str(receipt.status) == "completed" and int(receipt.applied)*3 == operation.planned.cells.size()
	_rest(operation.job.unwinding,operation.job.reason,complete and operation.job.whole,receipt)


func _rest(job: Dictionary, reason: String, whole: bool, receipt: Dictionary) -> void:
	# Both stacks still describe the same cells; only the native revision has moved on.
	if whole:
		if not _history_fence.is_empty(): _history_fence = _source(_current())
		_say("Nothing was changed. "+reason)
	else:
		_save_hold = true
		invalidate_history("A placement could not be taken back")
		_say("Could not take the piece back completely. Restore start before saving. "+reason)
	completed_actions += 1
	var answer := receipt.duplicate(true)
	answer.merge({"status":"refused","applied":0,"reason":_message,"recorded":whole},true)
	_finish_deferred(job,answer)
	_notify_history(job,answer,false)


func _receive_edit(operation: Dictionary, receipt: Dictionary, current: Dictionary) -> void:
	var job: Dictionary = operation.job
	var applied_count := int(receipt.get("applied",0))
	if applied_count == 0:
		_history_replay.clear()
		_say(str(receipt.get("reason","No cells applied.")))
		_notify_history(job,receipt,false)
		return
	if bench.applied.edits != job.setup.edits:
		_save_hold = true
		invalidate_history("Authoring record changed during native editing")
		_say("Native edit completed against a changed authoring record. Restore start before saving.")
		var unrecorded := receipt.duplicate(true)
		unrecorded.status = "invalidated"
		unrecorded.reason = _message
		unrecorded.recorded = false
		_notify_history(job,unrecorded,false)
		return
	var complete: bool = str(receipt.status) == "completed" and applied_count*3 == operation.planned.cells.size()
	var action: String = str(job.get("history_action",""))
	if not complete and action == "undo" and bool(job.get("history_record",{}).get("recover_only",false)):
		# A restored prefix does not describe the remaining unsaved suffix.
		_save_hold = true
		invalidate_history("Partial recovery was stopped")
		_say("Recovery stopped part way. Restore start before saving or continuing.")
		completed_actions += 1
		_notify_history(job,receipt,false)
		return
	var prepared: Dictionary = {"accepted":true,"setup":operation.planned.setup} if complete \
		else History.prepare(job.setup,receipt.cells,job.generated,job.get("material_baseline",{}))
	var before_edits: Array = job.setup.edits.duplicate(true)
	if prepared.accepted:
		bench.applied.edits = prepared.setup.edits.duplicate(true)
		if complete and job.has("metadata"): _set_metadata(bench.applied,job.metadata,action == "undo")
		_save_hold = false
	else:
		_save_hold = true
	if complete and not action.is_empty() and prepared.accepted:
		var record: Dictionary = job.history_record
		if action == "undo":
			if not _undo_stack.is_empty(): _undo_stack.pop_back()
			if not record.get("recover_only",false): _redo_stack.append(record)
		else:
			if not _redo_stack.is_empty(): _redo_stack.pop_back()
			_undo_stack.append(record)
		_history_fence = _source(receipt)
	else:
		_history_replay.clear()
		if not action.is_empty(): invalidate_history("History operation stopped part way")
		_redo_stack.clear()
		if bool(receipt.get("recovery_possible",false)) and _source(receipt) == _source(current):
			var record := {"label":str(job.label),"cells":receipt.cells.duplicate(),
				"before":receipt.before.duplicate(),"after":receipt.after.duplicate(),
				"before_edits":before_edits,"after_edits":bench.applied.edits.duplicate(true),
				"recover_only":not prepared.accepted}
			if complete and prepared.accepted and job.has("metadata"): record.metadata = job.metadata
			if complete and prepared.accepted and job.has("parts"): record.parts = job.parts
			_undo_stack.append(record)
			_trim_history()
			_history_fence = _source(receipt)
		else:
			invalidate_history("Source changed after partial editing")
	completed_actions += 1
	if _save_hold:
		_say("%d native cells applied; prefix exceeds save capacity. Undo or Restore start." % applied_count)
	elif complete:
		_say("%s completed · %d cells confirmed and recorded." % [job.label,applied_count])
	else:
		_say("%s stopped · %d / %d cells confirmed and recorded. Undo reverses this prefix." % [
			job.label,applied_count,int(receipt.requested_cells)])
	if not action.is_empty():
		var stack: Array = _undo_stack if action == "undo" else _redo_stack
		var group := int(job.history_record.get("agent_group",0))
		var more: bool = complete and not _save_hold and not _history_replay.is_empty() \
			and group > 0 and not stack.is_empty() and int(stack.back().get("agent_group",0)) == group
		_notify_history(job,receipt,more)
		if more:
			# Receipt listeners may Stop or replace the World at this boundary.
			# Never recreate the replay token that their cancellation just retired.
			if str(_history_replay.get("action","")) != action or int(_history_replay.get("group",0)) != group:
				var replaced := int(_current().get("generation",-1)) != int(job.fence.generation)
				_notify_history(job,{"status":"invalidated" if replaced else "cancelled",
					"reason":"World replaced at the confirmed part boundary." if replaced else "History stopped at the confirmed part boundary.",
					"recorded":not replaced and not _save_hold},false)
			elif not _start_reverse(action,true):
				_history_replay.clear()
		else:
			_history_replay.clear()

func _notify_history(job: Dictionary, receipt: Dictionary, more: bool) -> void:
	if str(job.get("history_action","")) == "": return
	history_action_finished.emit({"action":str(job.history_action),"status":str(receipt.get("status","refused")),
		"label":str(job.get("label","History")),"origin":str(job.get("history_record",{}).get("origin","manual")),
		"applied":int(receipt.get("applied",0)),"changed":int(receipt.get("changed",0)),
		"reason":str(receipt.get("reason","")),"remaining_group":more,
		"recorded":bool(receipt.get("recorded",not _save_hold))})

## The history of this very map, set aside while its machine session is replaced: paused, with the
## same cells and the same record of them.
func history_out() -> Dictionary:
	return {"undo":_undo_stack.duplicate(),"redo":_redo_stack.duplicate(),"fence":_history_fence.duplicate(),"at":_source(_current()),"edits":bench.applied.get("edits",[]),"canvas":bench.document_id}


## Given back when it is still that map, and nothing has run or been drawn since. Every cell it
## would take back is compared with the World when it is, as ever.
func history_back(held: Dictionary) -> bool:
	var now := _source(_current())
	if not host.paused or held.canvas != bench.document_id or bench.applied.get("edits",[]) != held.edits or int(now.tick) != int(held.at.tick) or int(now.authoring_generation) != int(held.at.authoring_generation): return false
	if not held.fence.is_empty() and held.fence != held.at: return false
	_undo_stack = held.undo
	_redo_stack = held.redo
	_history_fence = now if not held.fence.is_empty() else {}
	return true


func _trim_history() -> void:
	var total := 0
	for record: Dictionary in _undo_stack: total += record.before.size()
	while _undo_stack.size() > MAX_HISTORY or total > HISTORY_CELLS:
		var oldest: Dictionary = _undo_stack.pop_front()
		total -= oldest.before.size()
		var group := int(oldest.get("agent_group",0))
		if group > 0:
			for record: Dictionary in _undo_stack:
				if int(record.get("agent_group",0)) != group: continue
				record.partial_history = true
				record.label = "Agent drawing (retained tail)"
				history_notice = "History is limited to 32 parts / 1048576 cells; the oldest part of this agent drawing is no longer undoable."
				_say(history_notice)

func undo() -> bool:
	if bench != null and bench.has_method("strata_edit_action"):
		var routed: Dictionary = bench.strata_edit_action("undo")
		if routed.get("handled",false): return bool(routed.get("ok",false))
	return _reverse("undo")

func redo() -> bool:
	if bench != null and bench.has_method("strata_edit_action"):
		var routed: Dictionary = bench.strata_edit_action("redo")
		if routed.get("handled",false): return bool(routed.get("ok",false))
	return _reverse("redo")

func _reverse(action: String) -> bool:
	if bench != null and bench.has_method("art_history_guard"):
		var reason: String = bench.art_history_guard()
		if not reason.is_empty():
			_say(reason)
			return false
	finish_agent_history()
	return _start_reverse(action)

func _start_reverse(action: String, continuing_history: bool = false) -> bool:
	var stack: Array = _undo_stack if action == "undo" else _redo_stack
	var record: Dictionary = stack.back() if not stack.is_empty() else {}
	var notification := {"history_action":action,"history_record":record,
		"label":action.capitalize()+" "+str(record.get("label","history"))}
	if not _ready_to_author(action == "undo",continuing_history):
		if continuing_history: _notify_history(notification,{"status":"refused","reason":_message},false)
		return false
	if _history_fence.is_empty() or _source(_current()) != _history_fence:
		invalidate_history("Native source changed")
		if continuing_history: _notify_history(notification,{"status":"invalidated","reason":_message},false)
		return false
	if stack.is_empty():
		if continuing_history: _notify_history(notification,{"status":"invalidated","reason":"No further recorded history part."},false)
		return false
	if record.has("crew") and crew != null and not crew.stepping: return crew.reverse(action,record)
	if record.has("parts") and record.cells.is_empty(): return _reverse_parts(action,record)
	var group := int(record.get("agent_group",0))
	_history_replay = {"action":action,"group":group} if group > 0 else {}
	var target: PackedInt32Array = record.before if action == "undo" else record.after
	var expected: PackedInt32Array = record.after if action == "undo" else record.before
	var cells: PackedInt32Array = record.cells.duplicate()
	for i: int in target.size(): cells[i*3+2] = target[i]
	var job := {"tool":"Cells","cells":cells,"expected_before":expected.duplicate(),
		"override_edits":record.before_edits if action == "undo" else record.after_edits,
		"history_action":action,"history_record":record,"setup":bench.applied.duplicate(true),
		"generated":bench._generated_active.duplicate(true),"extent":extent(),
		"material_baseline":bench._material_baseline.duplicate(false),
		"fence":_source(_current()),"label":action.capitalize()+" "+str(record.label)}
	if record.has("metadata"): job.metadata = record.metadata
	if record.has("parts"):
		job.parts = record.parts
		job.parts.dress(job.setup,action == "redo")
	return _start_planner(job)

func local_to_cell(position: Vector2) -> Vector2i:
	return host.world_cell_from_local_point(position)

func _exit_tree() -> void:
	if host != null and is_instance_valid(host) and not _operation.is_empty(): host.simulation_worker.paint_stop()
	_finish_deferred(_operation.get("job",{}),{"status":"invalidated","reason":"Workbench closed before the human completion receipt was consumed."})
	if _planner != null:
		_planner.wait_to_finish()
		_planner = null
	if not _planning_job.is_empty():
		_finish_deferred(_planning_job,{"status":"cancelled","applied":0,"reason":"Workbench closed during human stroke planning."})
	_inline_plan = null
	_planning_job = {}
