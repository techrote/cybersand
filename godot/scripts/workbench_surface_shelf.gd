extends VBoxContainer

## The shelf borrows the existing true preview pass. Samples never enter
## the simulation, the PAINT history or the exported starting recipe.
const Help = preload("res://scripts/material_renaissance_help.gd")
const Finish = preload("res://scripts/material_finish.gd")
const NOTES := {
	"wood":"A dry edge carries fire. Douse the burning edge.",
	"steel-plate":"Structural metal. Conducts heat. Use lining for acid.",
	"aluminium-panel":"Light plate. Each finish has the same strength.",
	"dark-glass":"Brittle. Back it with a second plane to see the tint.",
	"rammed-earth":"Fixed earth. Use Rich Loam to feed growth.",
	"rich-loam":"Feeds roots. Check wet racks in Test before building up.",
	"glazed-lining":"Acid barrier. Cover the bottom and both corners.",
	"acid":"Finite charge. Seams expose the vessel beneath.",
	"concrete":"A stain changes the surface only. Check support in Test.",
	"alloy-filings":"Loose metal grains. No rigid support.",
	"trellis-bud":"Plant on Rich Loam. Water the root to wake attached buds.",
	"latch-relay":"Arm from the left while dry. Wet amber to fire. Dry to reset.",
	"signal-lamp":"Beside a pulse source it lights briefly. Try a Latch Relay.",
	"water":"Douses fire. Damp edges slow a second ignition.",
	"lava":"Thin on concrete cools to granite. Water leaves stone.",
	"chemical-glass":"Holds acid. Seal the joint where glass meets its lining.",
	"fire":"Touch a dry beam. A gap or wet face can stop the flame.",
}
var editor: Control
var compare := Button.new()
var look := OptionButton.new()
var note := Label.new()
var actions := HBoxContainer.new()
var area := Button.new()
var next := Button.new()
var _shown := -1
var _key := []
var _clip := {}


func mount(owner_editor: Control) -> void:
	editor = owner_editor
	var line := HBoxContainer.new()
	add_child(line)
	look.fit_to_longest_item = false
	look.size_flags_horizontal = SIZE_EXPAND_FILL
	look.item_selected.connect(func(i: int) -> void:
		var studio: Control = editor.bench.workspace_layout.studio
		var value: int = editor.procedural_options.secondary if studio.second else editor.paint_value()
		studio._load_choice(Finish.value(Finish.material_of(value),look.get_item_id(i)),studio.second))
	line.add_child(look)
	compare.text = "A / B"
	compare.focus_mode = FOCUS_NONE
	compare.toggle_mode = true
	compare.tooltip_text = "Compare both choices in this light at 4, 16 and 64 cells. Pause on Play. Click again to clear."
	compare.toggled.connect(func(active: bool) -> void:
		if active:
			editor.cancel_preview()
			if is_instance_valid(editor.review): editor.review.close()
			if not editor.host.paused or not editor.bench.strata_play_edit_reason().is_empty():
				compare.set_pressed_no_signal(false)
				editor._say("Pause on the Play plane to compare surfaces.")
		_key = [])
	line.add_child(compare)
	actions.hide()
	add_child(actions)
	for choice: Array in [[next,"Next B","Cycle the finishes of A into B. Keep A unchanged."],
			[area,"Split","Split the current selection into A above and B below, at the current zoom. Toggle for strips."],
			[Button.new(),"Use A","Paint with A."],[Button.new(),"Use B","Swap and paint with B."]]:
		var button: Button = choice[0]
		button.text = choice[1]
		button.tooltip_text = choice[2]
		button.focus_mode = FOCUS_NONE
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",12)
		actions.add_child(button)
	next.pressed.connect(_next_finish)
	area.toggle_mode = true
	actions.get_child(2).pressed.connect(_use.bind(false))
	actions.get_child(3).pressed.connect(_use.bind(true))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size",12)
	note.modulate = Color("a6cbcd")
	note.max_lines_visible = 3
	add_child(note)


func _next_finish() -> void:
	var studio: Control = editor.bench.workspace_layout.studio
	var a: int = editor.paint_value()
	var b: int = editor.procedural_options.secondary
	var id := Finish.material_of(a)
	var values := [id]
	for row: Array in Finish.for_base(id): values.append(Finish.value(id,row[0]))
	if values.size() < 2: return
	var cursor := values.find(b if b in values else a)
	var choice: int = values[(cursor+1)%values.size()]
	if choice == a: choice = values[(cursor+2)%values.size()]
	studio._load_choice(choice,true)
	studio._select_slot(true)


func _use(swap: bool) -> void:
	var studio: Control = editor.bench.workspace_layout.studio
	if swap: studio._swap()
	else: studio._select_slot(false)
	compare.button_pressed = false
	if editor.tool_name() in ["Select","Eraser","GEN brush","Paste","Replace Material"]: editor.select_tool("Brush")
	editor._say("Paint · "+studio._name_of(editor.paint_value()))


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not editor.paint_mode_active() or not editor.host.paused or editor.busy() or editor.dragging:
		compare.set_pressed_no_signal(false)
	actions.visible = compare.button_pressed
	if not is_visible_in_tree(): return
	if compare.button_pressed:
		var selected: Rect2i = editor.selection
		var limit: int = preload("res://scripts/workbench_paint_editor_overlay.gd").MAX_TRUE_CELLS
		area.disabled = selected.size.y < 2 or selected.get_area()>limit
		if area.disabled: area.set_pressed_no_signal(false)
		area.tooltip_text = "Select 2+ rows, up to %d cells." % limit if area.disabled else "A above, B below. Toggle for strips."
		next.disabled = Finish.for_base(editor.material_id).is_empty()
	var studio: Control = editor.bench.workspace_layout.studio
	var active: int = editor.procedural_options.secondary if studio.second else editor.paint_value()
	if _shown == active: return
	_shown = active
	var id := Finish.material_of(active)
	var finish := Finish.finish_of(active)
	look.clear()
	look.add_item("Default look",0)
	for row: Array in Finish.for_base(id):
		look.add_item(row[3],row[0])
		look.set_item_tooltip(look.item_count-1,row[4])
	look.disabled = look.item_count == 1
	look.select(maxi(0,look.get_item_index(finish)))
	var key: String = editor.host.material_name(id).to_lower().replace(" ","-")
	var help := Help.for_material(id)
	var line: String = NOTES.get(key,help.get_slice("\n",1).trim_prefix("Watch: "))
	if id >= 238: line = help.get_slice("\n",1).trim_prefix("Watch: ")
	if line.is_empty(): line = help.get_slice("\n",0).trim_prefix("Try: ")
	if finish:
		var use: String = Finish.ROWS[finish-1][4]
		look.tooltip_text = use
		if line.is_empty(): line = use
	else: look.tooltip_text = "Paint a finish without changing the base material."
	var identity := "%s · %d" % [studio._basis(active),id]
	note.text = identity+("\n"+line if not line.is_empty() else "")
	note.tooltip_text = identity+"\n"+line+"\n"+help
	note.visible = true


func clip() -> Dictionary:
	if not compare.button_pressed or not is_visible_in_tree(): return {}
	var centre := Vector2i(editor.host.presentation_camera_origin()) + Vector2i(editor.host.current_view_size)/2
	var size := Vector2i(98,41)
	var at := (centre-size/2).clamp(Vector2i.ZERO,editor.extent()-size)
	var split: bool = area.button_pressed and not area.disabled and editor.selection.size.y >= 2 \
		and editor.selection.get_area() <= preload("res://scripts/workbench_paint_editor_overlay.gd").MAX_TRUE_CELLS
	if split:
		at = editor.selection.position
		size = editor.selection.size
	var key := [editor.paint_value(),editor.procedural_options.secondary,at,size,split]
	if key == _key: return _clip
	_key = key
	var pixels := PackedInt32Array()
	pixels.resize(size.x*size.y)
	if split:
		for i: int in pixels.size(): pixels[i] = key[int(i >= size.x*(size.y/2))]
		_clip = {"size":size,"at":at,"materials":pixels}
		return _clip
	pixels.fill(-1)
	for side: int in 2:
		for y: int in 18:
			for x: int in 94:
				if x < 4 or (x >= 9 and x < 25) or x >= 30:
					pixels[(y+side*23)*size.x+x+2] = key[side]
	_clip = {"size":size,"at":at,"materials":pixels}
	return _clip


func guide(overlay: Control, lit: bool) -> void:
	if _clip.is_empty(): return
	var at: Vector2i = _clip.at
	for side: int in 2:
		var split: bool = _key[4]
		var height: int = _clip.size.y/2 if split else 23
		var corner := at+Vector2i(0,side*height)
		if split and not lit:
			overlay._draw_region(Rect2i(corner,Vector2i(_clip.size.x,height)),overlay._material_tint(int(_key[side]) & 65535))
		for pair: Array in ([] if split else [[2,4],[11,16],[32,64]]):
			var box := Rect2i(corner+Vector2i(pair[0],0),Vector2i(pair[1],18))
			if not lit: overlay._draw_region(box,overlay._material_tint(int(_key[side]) & 65535))
		var text := ("B" if side else "A")+"   ·   4   /   16   /   64"
		if split or overlay._scale.y >= 1.95:
			var studio: Control = editor.bench.workspace_layout.studio
			text = ("B" if side else "A")+" · "+studio._name_of(_key[side])
		var compact: bool = overlay._scale.y < 1.15
		if compact: text = "B" if side else "A"
		if not lit: text += "   ·   tint"
		var pos: Vector2 = overlay._point(Vector2(corner))-Vector2(0,3)
		if compact:
			pos.x -= 22 if lit else 65
			pos.y += 6 if side else 0
		overlay.draw_string_outline(ThemeDB.fallback_font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,4,Color.BLACK)
		overlay.draw_string(ThemeDB.fallback_font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
