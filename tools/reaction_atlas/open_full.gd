extends "open.gd"
# The full-material evaluator's opener: the pocket guide plus Run and Reset for the pocket shown.
# Both are ordinary paint edits made through the Workbench editor, with its admission and Undo.
# Run clears the pocket, paints the saved cells and the listed trigger, plays, and pauses once the last
# measured stage has had time to happen. The reader judges the result; nothing here declares success.
var base := PackedByteArray()
var turn := 0
var state: Label
var run_button: Button
var reset_button: Button

func run() -> void:
	await super.run()
	if panel == null: return
	if OS.has_environment("ATLAS_LIT"): wb.lighting.change("on",true)
	base = Baseline.read_named(OS.get_environment("REACTION_ATLAS_GRID")).baseline.cells

func build() -> void:
	super.build()
	var row := HBoxContainer.new()
	run_button = button(row,"Run","Reset this one, paint its trigger and play to its last stage",func() -> void: go(true))
	reset_button = button(row,"Reset","Put back the saved cells and stay paused",func() -> void: go(false))
	state = Label.new()
	state.add_theme_font_size_override("font_size",13)
	row.add_child(state)
	panel.get_child(0).add_child(row)
	panel.get_child(0).move_child(row,1)

func show_pocket(index: int) -> void:
	super.show_pocket(index)
	var p: Dictionary = guide.pockets[index]
	run_button.visible = p.has("run")
	reset_button.visible = p.has("run")
	if turn == 0 or host.paused: state.text = "Paused. Press Run." if p.has("run") else ""

func settled() -> void:
	await process_frame
	while wb.paint_editor.busy() or host.simulation_worker.paint_state().busy or wb.busy(true): await process_frame

func paused(on: bool) -> void:
	# Play / Pause is refused while an edit is settling; press again like a person would.
	while host.paused != on:
		wb.toggle_pause()
		await process_frame

func put(area: Rect2i, cells: PackedInt32Array, label: String) -> bool:
	var editor: Control = wb.paint_editor
	await paused(true)
	await settled()
	while not editor._ready_to_author(): await process_frame
	var kept: Dictionary = editor.clipboard
	var skip: bool = editor._transparent_paste.button_pressed
	editor._transparent_paste.set_pressed_no_signal(false)
	editor.clipboard = {"size":area.size,"materials":cells,"origin":Vector2i.ZERO,"generation":int(editor._current().generation)}
	var ok: bool = editor.paste_at(area.position)
	editor.clipboard = kept
	editor._transparent_paste.set_pressed_no_signal(skip)
	await settled()
	if not ok: state.text = "%s refused: %s" % [label,editor._message]
	return ok

func saved(area: Rect2i, paints: Array) -> PackedInt32Array:
	var cells := PackedInt32Array()
	cells.resize(area.get_area())
	for y: int in area.size.y:
		for x: int in area.size.x: cells[y*area.size.x+x] = base.decode_u16(2*((area.position.y+y)*int(guide.width)+area.position.x+x))
	for r: Array in paints:
		if int(r[0]) != 0: continue
		for y: int in int(r[4]):
			for x: int in int(r[3]): cells[(int(r[2])-area.position.y+y)*area.size.x+int(r[1])-area.position.x+x] = int(r[5])
	return cells

func go(play: bool) -> void:
	turn += 1
	var mine := turn
	var p: Dictionary = guide.pockets[at]
	var area := Rect2i(p.box[0],p.box[1],p.box[2],p.box[3])
	if play and p.get("reload",false) and body.visible: fold.pressed.emit()   # a room fills the view; its guide would cover it
	state.text = "Resetting…"
	if p.get("reload",false):
		# A whole room is larger than one edit, so it is opened again, then its triggers are painted.
		await paused(true)
		await settled()
		while not wb.load_setup(): await process_frame
		for i: int in 20: await process_frame
		await settled()
	else:
		var none := PackedInt32Array()
		none.resize(area.get_area())
		if not await put(area,none,"Clear") or not await put(area,saved(area,p.paints if play else []),"Reset"): return
	if mine != turn: return
	if not play: state.text = "Reset. Paused."; return
	if p.get("reload",false):
		for r: Array in p.paints:
			var fill := PackedInt32Array()
			fill.resize(int(r[3])*int(r[4])); fill.fill(int(r[5]))
			if int(r[0]) == 0 and not await put(Rect2i(r[1],r[2],r[3],r[4]),fill,"Trigger"): return
	var from: int = host.latest_snapshot.tick_index
	await paused(false)
	while mine == turn and int(host.latest_snapshot.tick_index)-from < int(p.run):
		state.text = "Tick %d of %d%s" % [int(host.latest_snapshot.tick_index)-from,int(p.run)," · paused" if host.paused else ""]
		await process_frame
	if mine != turn: return
	await paused(true)
	state.text = "Stopped at tick %d. P plays on." % (int(host.latest_snapshot.tick_index)-from)
