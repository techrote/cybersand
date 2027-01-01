extends "res://tests/test_worldsmith_bench.gd"
## Two versions of one start, tried in the real disposable copy with its own window and World.
## One has the slung platform on both ties, the other on one. What is drawn stands until something
## beside it goes, so an untouched try reports what holds; cuts are in test_worldsmith_showcase.gd.
## Needs a display: a headless copy returns before anything could break.


func exercise() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	if not await open(Maps.make(Maps.read("tailrace-yard"),ui._liquids.bridge.default_liquid_policy()),"Tailrace Yard"): return false
	if not check(ui.actions.invoke("studio.worldsmith"),"the rail"): return false
	smith = ui.worldsmith
	await frames(4)
	var before := state()
	smith._tabs.try.pressed.emit()
	smith.variants.pin("A")
	# The author's change, through the one way in for structures, and recorded for Undo.
	var was: Dictionary = ui.applied.structures.duplicate(true)
	var weak := was.duplicate(true)
	weak.joins = weak.joins.filter(func(join: Dictionary) -> bool: return not str(join.id).begins_with("TieWest"))
	check(ui.adopt_structures(weak) == "" and ui.paint_editor.record_owner_edit(Transaction.done(ui,"One tie fewer","structures",was,weak)),"one tie fewer")
	smith.variants.pin("B")
	var changed := state()
	var shelf := DirAccess.get_files_at(Library.BUNDLED).size()
	for slot: String in ["A","B"]:
		smith.variants.attempt(slot)
		if not check(ui.test_play.running(),"trying %s / %s" % [slot,smith._note.text]): return false
		if not await until(func() -> bool: return ui.test_play._usable or not ui.test_play.running(),"the copy is up"): return false
		await create_timer(5.0).timeout
		ui.test_play._stop_guest()
		if not await until(func() -> bool: return not ui.test_play.running(),"the copy came back"): return false
		await frames(4)
		print("WS version ",slot," ",smith.variants.slots[slot].seen," · ",smith._note.text)
	var a: Dictionary = smith.variants.slots.A.seen
	var b: Dictionary = smith.variants.slots.B.seen
	check(a.get("ok",false) and b.get("ok",false) and a.breaks and b.breaks,"both were seen with Breakable on / %s %s" % [a,b])
	check(a.get("held",-1) == a.get("ties",-2) and a.get("hanging",-1) == a.get("hung",-2),"as made, everything holds / %s" % a)
	check(b.get("ties",-1) == a.get("ties",-1)-1 and b.get("held",-1) == b.get("ties",-2),"the other has one tie fewer, and says so / %s" % b)
	check("TieWest" in smith.variants.differences(smith.variants.slots.A,smith.variants.slots.B).get("structures",""),"which one is named / %s" % [smith.variants.differences(smith.variants.slots.A,smith.variants.slots.B)])
	same(changed,"the map is as its author left it")
	check(DirAccess.get_files_at(Library.BUNDLED).size() == shelf,"and so is the shelf")
	await capture("versions")
	# Back to the version that held, as one step.
	smith.variants.adopt("A")
	await frames(3)
	same(before,"version A taken over / "+smith._note.text)
	return await step("undo",changed)
