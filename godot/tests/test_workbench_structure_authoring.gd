extends "res://tests/test_workbench_mechanical_support.gd"

# Reuse the PAINT Select gesture, Withdraw Wall button and real interval
# observer from the original loaded-support regression.
const ORIGIN := Vector2i(264,305)
const RIG := "pixeltank_recovery_crawler_virtual"
const WALL := 1
const TIMBER := 48*6
const PIER_CELLS := 4*24

func _roster() -> Array:
	var session: Node = host.physical_actor_session
	var result := [host.last_uploaded_world_generation,session.get_instance_id(),session.epoch]
	for body: RigidBody2D in session.bodies(): result.append(body.get_rid().get_id())
	return result

func _quiet() -> bool:
	if not installed() or not host.paused or host.physical_actor_session == null: return false
	var state: Dictionary = host.simulation_worker.paint_state()
	return not state.busy and state.paused and state.tick == host.latest_snapshot.tick_index \
		and state.revision == host.latest_snapshot.simulation_world_revision

func run() -> void:
	root.size = Vector2i(1280,720)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var doc := Setup.fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	doc.edits.append([0,336,512,20,WALL])
	doc.actors.append(Setup.instance(RIG,1,Vector2(105,278)))
	doc.next_id = 2
	doc.selected = 1
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":doc,"workbench_water_options":{"workbench_worker_threads":1}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"open ordinary Main"): finish(); return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
			"Main initializes"): finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(_quiet,"authored World ready"): finish(); return
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	check(await _exercise_span(),"ordinary span authoring through loaded release")
	await finish()

func _exercise_span() -> bool:
	var original: Dictionary = bench.applied.duplicate(true)
	var cast := _roster()
	if not check(original.actors.size()==1 and original.actors[0].model == RIG and cast.size()==6,
			"same tracked assembly plus two support feet"): return false
	var span: Control = controller.span
	controller._span_toggle.button_pressed = true
	controller._span_toggle.pressed.emit()
	if not check(span.visible and not controller.owns_world(),"authoring before Enable"): return false
	span.setup(Vector2i(490,305),48,24)
	check(not span.preview() and span.last.status=="refused","no clipped footprint")
	span.setup(Vector2i(80,268),48,24)
	check(not span.preview() and span.last.status=="refused","no actor overwrite")
	span.setup(ORIGIN+Vector2i.DOWN,48,24)
	if not check(span.preview(),"check native floor"): return false
	if not await until(func() -> bool: return span.last.status != "checking","occupied capture"): return false
	check(span.last.status=="refused" and bench.applied==original,"occupied pier tips refuse entire proposal")
	span.setup(ORIGIN,48,24)
	if not check(span.preview(),"preview clear span"): return false
	if not await until(func() -> bool: return span.last.status != "checking","preview"): return false
	if not check(span.last.status=="preview" and span._ghost.visible and bench.applied==original,
			"no pre-commit mutation / "+str(span.last)): return false
	await capture("span-controls",controller._panel)
	span._view.pressed.emit()
	await capture("span-preview")
	controller.open_panel()
	span._cancel.pressed.emit()
	check(span.plan.is_empty() and not span._ghost.visible and bench.applied==original,"cancel removes preview")
	if not span.preview() or not await until(func() -> bool: return span.last.status != "checking","repreview"): return false
	if not check(span.last.status=="preview","fresh placement / "+str(span.last)): return false
	var built: Dictionary = span.plan.duplicate(true)
	span._place.pressed.emit()
	if not await until(func() -> bool: return span.last.status != "placing" and _quiet(),"native receipt"): return false
	if not check(span.last.status=="placed" and span.last.applied==TIMBER+2*PIER_CELLS and _roster()==cast,
			"placement confirmed without replacing machine / "+str(span.last)): return false
	var authored: Array = bench.applied.edits.duplicate(true)
	if not check(bench.paint_editor.undo(),"one undo"): return false
	if not await until(_quiet,"undo ACK"): return false
	check(bench.applied.edits==original.edits and _roster()==cast,"undo restores exact start")
	if not check(bench.paint_editor.redo(),"one redo"): return false
	if not await until(_quiet,"redo ACK"): return false
	check(bench.applied.edits==authored and _roster()==cast,"redo restores span and machine")
	controller._mixed.button_pressed = true
	controller._panel.hide()
	controller.enable()
	if not await until(func() -> bool: return controller.active() or not controller._enable_pending,"Enable"): return false
	if not check(controller.active(),"shared activation / "+str(controller.last_action)): return false
	bench._set_view(Vector2(224,260),Vector2i(128,128))
	if not await _advance(72): return false
	var bodies: Array = controller.material.presentation_bodies()
	if not check(bodies.size()==1 and bodies[0].width==50 and bodies[0].height==8,"one free beam"): return false
	var beam: Dictionary = bodies[0]
	var seated: Dictionary = controller.material.frame()
	check(absf(beam.position.y-ORIGIN.y)<0.25 and actual_count(seated,Setup.WOOD)==TIMBER,
		"beam settles one cell onto the two piers")
	await capture("span-seated")
	for pier: Rect2i in [built.left,built.right]:
		await _select_region(pier)
		controller._withdraw.pressed.emit()
		if not check(controller.last_action.accepted and controller.last_action.removed_cells==PIER_CELLS,
				"whole pier withdrawn / "+str(controller.last_action)): return false
		if not await until(_quiet,"pier publication"): return false
	if not await _advance(48): return false
	var released: Dictionary = controller.material.body_summary(beam.id)
	var after: Dictionary = controller.material.frame()
	if not check(not released.is_empty(),"beam still present"): return false
	var drop: float = released.position_y - beam.position.y
	records.append({"start":ORIGIN,"left":built.left,"right":built.right,"roster":cast,
		"seated":beam.position,"drop":drop,"timber":actual_count(after,Setup.WOOD),"tick":after.tick})
	check(drop>8.0 and actual_count(after,Setup.WOOD)==TIMBER and actual_count(seated,WALL)-actual_count(after,WALL)==2*PIER_CELLS,
		"actual gravity drop, exact live Wall debit and preserved Wood")
	check(bench.applied.edits==authored and _roster()==cast,"saved start and mixed roster intact")
	await capture("span-released")
	return true
