extends "res://tests/test_cumulative_mechanical_workbench.gd"

# -- --map=deckwalker --pilot-by-instance --desk --lighting
# Human envelope with a controlled input sampler. Ordinary start, movement,
# collision, published native occupancy and two separate actor assemblies.
class Driver extends Main:
	var command := {}
	func _publish_workbench_keyboard() -> void:
		if command.is_empty() or paused: return
		_actor_input_rearm = false
		var ports := {"q":false, "e":false, "s":false, "boost":false}
		if not physical_actor_session.submit_workbench_action(1,command,ports,false):
			push_error(physical_actor_session.last_error)

var session: Node
var rig: Node
var turn := 0
var valve := -1
var deposited := false
var drilled := false
var initial := ""
var phase := "approach"
var phase_at := 0
var installed_at := -1
var recovered := false
var processed := false
var status := ""


func run() -> void:
	root.size = Vector2i(1440,900)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Node
	scene.set_script(Driver)
	root.add_child(scene)
	current_scene = scene
	host = current_scene
	bench = host.shared_workbench
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(), "Structures ready", 120000):
		finish()
		return
	session = host.physical_actor_session
	controller = host.workbench_mechanics
	rig = session._rigs[0]
	var first: Dictionary = session.workbench_input_view(0).equipment
	if not check(session.deckwalker and first.has("rack") and first.usable_id == "rotary_borer" \
			and bench.pilot_id() == 1, "authored equipment installed"):
		finish()
		return
	initial = first.instance_id
	controller.turn_finished.connect(play)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return phase == "feed" or turn >= 260 or not controller.active(), "active turns",60000)
	if phase == "feed":
		bench.toggle_pause()
		await _paused_commands()
		var gear: Dictionary = session.workbench_input_view(0).equipment
		var inlet := Vector2i((gear.position + Vector2(-ceilf(gear.half_extents.x+2.0),-1.0).rotated(gear.rotation)).round())
		check(bench.breakable.tool == 2, "editor starts with paint priority")
		bench.breakable._tool_choice.select(0)
		bench.breakable._tool_choice.item_selected.emit(0)
		check(bench.breakable.tool == 0, "blast remains available")
		# Support Stone against gravity on the gallery floor.
		if await _feed(inlet + Vector2i.DOWN) and await _feed(inlet):
			check(bench.breakable.tool == 2 and bench.breakable._tool_choice.selected == 2 \
				and bench.breakable.blasts == 0, "choosing a brush reclaims clicks and updates readback")
			_phase("process")
			bench.toggle_pause()
			await until(func() -> bool: return phase == "done" or turn >= 320 or not controller.active(), "process",30000)
	check(controller.active(), controller.fault)
	check(valve >= 0, "nearby shutter accepted through observed mount")
	check(bench.route.progress == 1 and bench.route.receipts[0].evidence.target.kind == "valve", "Course credited shutter once")
	check(drilled and deposited, "cut and deposit changed native material on Structures")
	check(processed, "actual Stone processed after PAINT")
	check(installed_at > 0 and recovered, "processor fixed to support then recovered nearby")
	var final: Dictionary = session.workbench_input_view(0).equipment
	check(final.processor_state.get("stock") == 15, "recovery keeps the used processor stock")
	check(final.instance_id == initial and final.body_id == first.body_id, "same physical mount after use and switch")
	records.append({"turn":turn,"valve":valve,"drilled":drilled,"deposited":deposited,"phase":phase,"installed_at":installed_at,"processed":processed,"recovered":recovered})
	finish()


func _paused_commands() -> void:
	var admitted := 0
	var packet := {"command":"observe","regions":{"shutter":[1400,470,1,1]}}
	var interval: int = controller.completed_intervals
	for serial: int in range(1,18):
		packet.observation = serial
		if host.workbench_equipment(packet): admitted += 1
	check(admitted == 16, "joined liquid mailbox refuses the seventeenth request")
	await until(func() -> bool:
		return host.tower_context.get("workbench_equipment",{}).get("observation_serial",0) == 16,
		"paused pump publishes the last admitted observation",6000)
	check(controller.completed_intervals == interval, "paused inspection did not advance simulation time")


func _feed(inlet: Vector2i) -> bool:
	# Transform the exact port centre through the submitted camera, including
	# fractional follow offsets. No direct calls to native World edit methods.
	var editor: Control = bench.paint_editor
	var before: int = editor.completed_actions
	editor.select_tool("Brush")
	editor.select_material(13)
	bench._brush.value = 0
	await process_frame
	var local: Vector2 = host._world_view_screen_transform().affine_inverse() * \
		(host.workbench_presentation_frame.camera_mapping * (Vector2(inlet) + Vector2(0.5,0.5)))
	if not check(host.world_cell_from_pointer_position(local,true) == inlet, "point at inlet"): return false
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = local
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		bench._world_input(click)
	if not await until(func() -> bool: return editor.completed_actions > before and not editor.busy(), "PAINT receipt", 12000): return false
	print("ANNEX FEED ",inlet," ",editor.last_receipt.get("status")," ",controller.material.inspect(inlet).get("material"))
	return check(controller.material.inspect(inlet).get("material") == 13, "Stone applied at actual port")


func _phase(next: String) -> void:
	phase = next
	phase_at = turn


func play() -> void:
	turn += 1
	var item: Dictionary = session.workbench_input_view(0).equipment
	var center: Vector2 = rig.centre()
	var request := {"usable_index":item.usable_index,"aim":Vector2.RIGHT}
	var action := {"equipment":request, "move":Vector2.ZERO, "aim":Vector2.RIGHT}
	var receipt: Dictionary = item.last_receipt
	if turn % 20 == 1 or status != item.last_result:
		status = item.last_result
		print("ANNEX KIT ", turn, " ", center, " ", phase, " ", item.usable_id, " ", status,
			" ", item.processor_state.get("status",""), " ", receipt.get("source_diagnostic", {}))
	match phase:
		"approach":
			action.move = Vector2.RIGHT
			action.primary = turn >= 9 and turn < 20
			if item.interaction.get("kind") == "valve":
				request.interact = true
				_phase("open")
		"open":
			if receipt.get("operation") == "interact" and receipt.get("accepted") and receipt.target.kind == "valve":
				valve = turn
				_phase("cut")
		"cut":
			if center.x < 1427.0: action.move = Vector2.RIGHT
			else: request.trigger = true
			if receipt.get("operation") == "use" and receipt.get("changed_cells",0) > 0:
				drilled = true
				request.trigger = false
				request.cycle = true
				_phase("fill")
		"fill":
			if item.usable_id == "water_lance":
				request.aim = Vector2(1,-0.45)
				request.trigger = true
				if receipt.get("usable_index") == 1 and receipt.get("changed_cells",0) > 0:
					deposited = true
					request.trigger = false
					request.cycle = true
					_phase("swap")
		"swap":
			if turn - phase_at == 3:
				request.cycle = true
			if item.usable_id == "stone_grinder" and turn - phase_at >= 14:
				request.trigger = true
				_phase("deploy")
		"deploy":
			if item.state == "released" and center.x > item.position.x - 15:
				action.move = Vector2.LEFT
			if item.state == "deployed":
				installed_at = turn
				_phase("clear")
		"clear":
			if center.x > item.position.x - 15: action.move = Vector2.LEFT
			else: _phase("feed")
		"process":
			if item.processor_state.get("cycles",0) > 0:
				var outlet := Vector2i((item.position + Vector2(ceilf(item.half_extents.x+2.0),-1.0).rotated(item.rotation)).round())
				processed = item.processor_state.stock == 15 and controller.material.inspect(outlet).get("material") == 2
				_phase("recover")
		"recover":
			if item.state == "held":
				recovered = true
				_phase("done")
			elif turn - phase_at > 6:
				if item.reattach_ready: request.attach = true
				else: action.move = Vector2(signf(item.position.x - item.grip_position.x),0)
	host.command = action
