extends "res://tests/test_worldsmith_bench.gd"
## Kept versions belong to one authored document: not to its size, its name or its file.
## -- --part=same|other


func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not host.paused: ui.toggle_pause()
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard"): return false
	if not await rail(): return false
	var part: String = (CasePart.of(["same","other"])+[""])[0]
	for argument: String in OS.get_cmdline_user_args(): if argument.begins_with("--part="): part = argument.trim_prefix("--part=")
	if part == "other": return await other()
	return await same_map()


func rail() -> bool:
	if not check(ui.actions.invoke("studio.worldsmith"),"the rail / "+ui.message): return false
	smith = ui.worldsmith
	smith.show_page("try")
	return await until(func() -> bool: return ui._save_block_reason().is_empty(),"ready to keep a version")


func kept() -> bool: return smith.variants.ours("A") and smith.variants.ours("B")


func same_map() -> bool:
	var start := state()
	var id: String = ui.document_id
	check(id.length() == 32,"the map has an identity")
	smith.variants.pin("A")
	if not await stroke(Vector2i(700,440)): return false
	var was: Dictionary = ui.applied.structures.duplicate(true)
	var fewer := was.duplicate(true)
	fewer.joins = fewer.joins.filter(func(join: Dictionary) -> bool: return not str(join.id).begins_with("TieWest"))
	check(ui.adopt_structures(fewer) == "" and ui.paint_editor.record_owner_edit(Transaction.done(ui,"One tie fewer","structures",was,fewer)),"a tie fewer")
	smith.variants.pin("B")
	var changed := state()
	var told: Dictionary = smith.variants.differences(smith.variants.slots.A,smith.variants.slots.B)
	check(told.get("play") == "2 cells" and "TieWest" in told.get("structures",""),"what differs / %s" % told)
	# A name is a label.
	ui._name.text = "another-name"
	smith.variants.sync()
	check(kept() and not smith.variants._ui.Atry.disabled,"renamed: still its versions")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"ready to save"): return false
	check(ui.save_setup() and kept() and ui.document_id == id,"saved under that name: still its versions / "+ui.message)
	for action: String in ["undo","undo","redo","redo"]: if not await step(action,{}): return false
	check(kept() and ui.document_id == id,"Undo and Redo: still its versions")
	same(changed,"Undo and Redo")
	# Both come back from a disposable copy.
	for slot: String in ["A","B"]:
		smith.variants.attempt(slot)
		if not check(ui.test_play.running(),"trying %s / %s" % [slot,smith._note.text]): return false
		if not await until(func() -> bool: return not ui.test_play.running(),"the copy came back"): return false
		await frames(4)
		check(kept() and ui.document_id == id and smith.variants.slots[slot].seen.get("ok",false),"%s came back to its own map / %s" % [slot,smith.variants.slots[slot].seen])
	same(changed,"after both")
	# Taking over the ties alone, as one turn in the same Undo.
	smith.variants.wanted.play = false
	var turns: int = ui.paint_editor._undo_stack.size()
	smith.variants.adopt("A")
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"taken over"): return false
	var mixed := state()
	check(mixed.structures == start.structures and mixed.play == changed.play and ui.paint_editor._undo_stack.size() == turns+1,"ties from A, drawing from B, one turn / "+smith._note.text)
	if not await step("undo",changed): return false
	if not await step("redo",mixed): return false
	for want: Dictionary in [changed,{},start]: if not await step("undo",want): return false
	for want: Dictionary in [{},changed]: if not await step("redo",want): return false
	# The map changes while a version is on its way in.
	smith.variants.wanted.play = true
	var lamps: Array = ui.strata.placed_lights().duplicate(true)
	var dimmed := lamps.duplicate(true)
	dimmed[0].strength = 0.3
	smith.variants.adopt("A")
	check(ui.paint_editor.busy() and ui.strata.set_scenery({"lights":dimmed}),"a lamp is dimmed meanwhile")
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"stale"): return false
	check("changed after the preview" in str(ui.paint_editor._message),"a stale version is refused / "+str(ui.paint_editor._message))
	ui.strata.set_scenery({"lights":lamps})
	same(changed,"a stale version")
	# The same start laid again, and a new World under it, are still this map.
	if not check(ui.restore_start(),"Restore start / "+ui.message): return false
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0,"restored"): return false
	await frames(4)
	check(kept() and ui.document_id == id,"Restore start: still its versions")
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable / "+ui.message): return false
	check(ui.document_id == id,"Breakable runs this map")
	var old: int = current_scene.get_instance_id()
	check(ui.breakable.want(false),"Breakable off")
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != old and current_scene.get("shared_workbench") != null and not current_scene.shared_workbench.applied.is_empty() and not current_scene.shared_workbench.busy(),"a World made anew"): return false
	take(current_scene)
	await frames(6)
	if not await rail(): return false
	check(ui.document_id == id and kept(),"Breakable and back: still its versions")
	return same(changed,"Breakable and back")


func other() -> bool:
	smith.variants.pin("A")
	if not await stroke(Vector2i(700,440)): return false
	smith.variants.pin("B")
	var name_: String = ui._name.text
	# The very same start opened again. Nothing in it says it is the one that was open.
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard again"): return false
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled"): return false
	await frames(4)
	if not await refuses("the same start opened again"): return false
	# Another map of the same size, under the same name.
	var blank: Dictionary = Setup_.fresh(ui._liquids.bridge.default_liquid_policy(),Vector2i(1536,768))
	blank.edits = [[0,700,1536,68,62]]
	if not await open({"setup":blank,"document":Document_.default_document(Vector2i(1536,768)).merged({"presentation":{"enabled":true,"mode":"stack","active":"play","solo":"","parallax_strength":0.5,"fog_strength":0.2}},true)},"a blank of that size"): return false
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled"): return false
	ui._name.text = name_
	await frames(4)
	if not await refuses("another map of the same size and name"): return false
	# A fresh comparison is asked for, and lets the old one go.
	smith.variants.pin("A")
	check(smith.variants.ours("A") and smith.variants.slots.B.is_empty(),"a new version starts a comparison of its own")
	if not await stroke(Vector2i(300,300)): return false
	smith.variants.pin("B")
	check(kept() and smith.variants.differences(smith.variants.slots.A,smith.variants.slots.B).get("play") == "2 cells","and compares this map with itself")
	return true


func refuses(what: String) -> bool:
	var before := state()
	check(not kept() and not smith.variants.ours("A") and not smith.variants.ours("B"),what+": not its versions")
	for control: String in ["Atry","Atake","Btry","Btake"]: check(smith.variants._ui[control].disabled,"%s: %s is off" % [what,control])
	check("no longer open" in smith.variants._ui.Atext.text and smith.variants._ui.parts.get_child_count() == 0,what+": says so / "+smith.variants._ui.Atext.text)
	# And behind the buttons.
	for slot: String in ["A","B"]:
		check(smith.variants.adoption(slot).has("error"),what+": no plan")
		smith.variants.adopt(slot)
		check("another map was opened" in smith._note.text and not ui.paint_editor.busy(),what+": taking over is refused / "+smith._note.text)
		smith.variants.attempt(slot)
		check(not ui.test_play.running(),what+": trying is refused")
	return same(before,what)
