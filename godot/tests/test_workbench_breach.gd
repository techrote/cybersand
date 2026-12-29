extends "res://tests/test_workbench_mechanical_support.gd"

# Observe only completed, paused intervals under the Workbench's existing
# Structures lease. The regional Water metric excludes ballistic parcels.
# The full census below includes them and any Water owned by a shard.
const Breach = preload("res://scripts/workbench_breach.gd")
const WOOD := Setup.WOOD
const ACID := Setup.ACID
const WATER := Setup.WATER
var drive: Control


func run() -> void:
	root.size = Vector2i(1440,810)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var doc := Breach.build(bridge.default_liquid_policy())
	check(Setup.validate(doc).is_empty(),"ordinary saved start format")
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":doc,
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":true}})
	if not check(change_scene_to_file("res://main.tscn")==OK,"open ordinary Main"): finish(); return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
			"Main initializes"): finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"spillway installed"): finish(); return
	if "--from-drive" in OS.get_cmdline_user_args():
		bench.workspace_layout.open_scene(true)
		drive = bench.scene_composer.live
		drive.share.pressed.emit()
	else:
		host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	check(await _exercise(),"spillway and corrosion in one shared World")
	await finish()

func _read(label: String) -> Dictionary:
	var frame: Dictionary = controller.material.frame()
	var world: Object = host.simulation_worker._world
	var wave: Dictionary = world.get_wave_flow_status()
	var catchment: Dictionary = world.water_experiment_observation(Breach.CATCH.position,Breach.CATCH.size)
	var total := int(wave.water_quantity)
	var bodies := []
	for item: Dictionary in frame.shards:
		if item.owns_inventory:
			for i: int in item.materials.size():
				if item.materials[i] == WATER: total += int(item.states_a[i])
		if item.has_body:
			bodies.append({"id":item.id,"x":item.position_x,"y":item.position_y,
				"angle":item.rotation,"wood":item.materials.count(WOOD)})
	var ledger: Dictionary = frame.accounting
	var drive: Dictionary = bench.actor_observation(1).get("pixeltanks",{})
	var result := {"label":label,"tick":frame.tick,"bodies":bodies,"wave":wave.enabled,
		"total":total,"downstream":int(catchment.water_integer),"wet_cells":int(catchment.water_cells),
		"wood":actual_count(frame,WOOD),"cut":int(ledger.authored_destroyed[WOOD]),
		"corroded":int(ledger.destroyed[WOOD]),"acid":actual_count(frame,ACID),
		"amphibian":drive.get("position",Vector2.ZERO),"wet_area":drive.get("water",{}).get("wet_area",0)}
	check(frame.tick == catchment.tick and int(world.get_tick_index()) == frame.tick,"matched Water and structural interval / "+label)
	records.append(result)
	print("BREACH ",JSON.stringify(result))
	return result

func _exercise() -> bool:
	if not check(bench.applied.actors.size()==1 and bench.applied.actors[0].model==Breach.PILOT,
			"Amphibian on the same map"): return false
	var session: Node = host.physical_actor_session
	var rid: RID = session.bodies()[0].get_rid()
	var generation: int = host.last_uploaded_world_generation
	if drive == null:
		controller._mixed.button_pressed = true
		controller._panel.hide()
		controller.enable()
	if not await until(func() -> bool: return controller.active() or not controller._enable_pending,"lease"): return false
	if not check(controller.active(),"shared admission / "+str(controller.last_action)): return false
	bench.set_camera(0)
	bench._set_view(Vector2(Breach.VIEW.position),Breach.VIEW.size)
	var initial := _read("initial")
	if not await _advance(15): return false
	_read("seating")
	if not await _advance(57): return false
	var loaded := _read("loaded")
	var inspected: Dictionary
	if drive != null:
		drive.refresh()
		drive.pick.button_pressed = true
		drive.pick.pressed.emit()
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		var area: Rect2 = host.view_content_rect()
		event.position = area.position + (Vector2(Breach.TARGET)+Vector2(0.5,0.5)-host.presentation_camera_origin()) * area.size / Vector2(host.current_view_size)
		bench._world_input(event)
		inspected = controller.last_action
		check(not drive.split.disabled and controller.selected_id > 0,"Drive inspection")
	else: inspected = controller.inspect(Breach.TARGET)
	if not check(inspected.get("domain","") == "coherent" and inspected.get("material")==WOOD,
			"real timber under reservoir / "+str(inspected.get("domain",""))): return false
	var world: Object = host.simulation_worker._world
	var touching := 0
	for x: int in range(Breach.FLOOR_BEAM.position.x+4,Breach.FLOOR_BEAM.end.x-4):
		var bottom := Vector2i(x,Breach.TARGET.y-1)
		if world.stored_material_at(x,bottom.y-1)==WATER and world.rigid_body_id_at(x,bottom.y)!=0:
			touching += 1
	records.append({"contact_columns":touching,"sill_id":inspected.body_id})
	print("SILL_CONTACT ",touching)
	check(initial.wave and initial.total>0 and loaded.total==initial.total and loaded.downstream==0 \
		and touching>0 and loaded.wood==initial.wood,"uncut sill in direct contact holds native Water")
	await capture("breach-loaded")
	var split: Dictionary
	if drive != null:
		drive.split.pressed.emit()
		split = controller.last_action
	else: split = controller.action("split")
	if not check(split.accepted and split.get("split_outcome")=="separated" and split.new_body_ids.size()==1,
			"ordinary Split creates one additional body / "+str(split.get("reason",""))): return false
	var cut := _read("cut")
	check(split.cut.axis=="column" and split.committed_cells==Breach.FLOOR_BEAM.size.y \
		and cut.bodies.size()==loaded.bodies.size()+1 and cut.tick==loaded.tick \
		and cut.wood==loaded.wood-split.committed_cells and cut.cut==loaded.cut+split.committed_cells,
		"paused seam cut debits only its four Wood cells")
	if not await _advance(30): return false
	var early := _read("opening")
	await capture("breach-opening")
	if not await _advance(90): return false
	var after := _read("flood")
	var halves := {}
	for piece: Dictionary in after.bodies:
		if piece.id == inspected.body_id or piece.id == split.new_body_ids[0]:
			halves[piece.id] = piece.angle
	check(halves.size()==2 and halves[inspected.body_id]*halves[split.new_body_ids[0]] < -0.01,
		"both actual timber halves rotate apart")
	check(early.total==initial.total and cut.total==initial.total and after.total==initial.total \
		and after.wood==cut.wood and after.downstream>initial.total/20 and after.wet_cells>1,
		"material conserved while appreciable Water reaches the previously dry bay")
	await capture("breach-flood")
	if drive != null: bench.scene_composer.studio.set_scene_mode(false)
	if not await _acid(): return false
	var charged := _read("charged")
	check(charged.acid==Breach.TRAY.get_area() and charged.wood==after.wood,"PAINT charges empty space only")
	if not await _advance(72): return false
	var attacked := _read("attack")
	var loss: int = attacked.corroded - charged.corroded
	check(loss>0 and charged.wood-attacked.wood==loss and charged.cut==attacked.cut,
		"native corrosion consumes coherent Wood independently of the authored cut")
	check(host.physical_actor_session == session and session.bodies()[0].get_rid()==rid \
		and host.last_uploaded_world_generation==generation and bench.actor_observation(1).pixeltanks.vehicle_id=="amphibian",
		"same Amphibian, session and World throughout")
	await capture("breach-corrosion")
	return true

func _acid() -> bool:
	var editor: Control = bench.paint_editor
	editor.select_tool("Rectangle")
	editor.select_material(ACID)
	var before: int = editor.completed_actions
	var area: Rect2 = host.view_content_rect()
	for pressed: bool in [true,false]:
		var cell: Vector2i = Breach.TRAY.position if pressed else Breach.TRAY.end-Vector2i.ONE
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = area.position + (Vector2(cell)+Vector2(0.5,0.5)-host.presentation_camera_origin()) * area.size / Vector2(host.current_view_size)
		bench._world_input(event)
	if not check(editor.busy(),"ordinary PAINT rectangle admitted / "+str(bench.message)): return false
	if not await until(func() -> bool: return not editor.busy(),"Acid edit"): return false
	return check(editor.completed_actions > before and editor.last_receipt.get("status")=="completed",
		"Acid charge acknowledged / "+str(bench.message))
