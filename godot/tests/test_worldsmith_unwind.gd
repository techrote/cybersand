extends "res://tests/test_worldsmith_slice.gd"
## What happens when it goes wrong late: cells already landed, a body in the way, a structure the
## map will not have. And what large pieces cost.


func exercise() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	var setup: Dictionary = Setup_.fresh(ui._liquids.bridge.default_liquid_policy(),Vector2i(1024,1024))
	setup.edits = [[0,960,1024,64,62],[40,40,30,30,2]]
	if not check(ui.ensure_strata().load_document({"setup":setup,"document":Document_.default_document(Vector2i(1024,1024)).merged({"presentation":{"enabled":true,"mode":"stack","active":"play","solo":"","parallax_strength":0.5,"fog_strength":0.2}},true)}),"small map / "+ui.message): return false
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0,"small map"): return false
	planes = Planes.new(ui)
	placement = Placement.new(ui,planes)
	# Busy on purpose: no two cells beside each other are alike, so nothing merges.
	var big := Assembly.fresh("Large block",Vector2i(256,200))
	for y: int in range(0,200,2): big.play.cells.append([0,y,256,2,[62,63,7,40][y/2%4]])
	big.rear.background = {"cells":[[0,0,256,200,58]],"carve":[],"depth":0.8,"opacity":1.0}
	big.rear.scripted = {"cells":[[10,10,200,100,69]],"carve":[],"depth":0.0,"opacity":1.0}
	big.lights = [Assembly.Lights.fresh("spot",Vector2(100,20))]
	big = Assembly.canonical(big)
	check(Assembly.problem(big) == "","the block / "+Assembly.problem(big))
	placement.use(big)
	var corner := Vector2i(300,300)
	if not await stroke(Vector2i(20,20)): return false
	var before := state()
	var deep := [ui.strata.layer_owner.document(),ui.strata.layer_owner._undo.duplicate(true),ui.paint_editor._undo_stack.size()]
	# 1. Stopped after some of Play has landed.
	for attempt: int in 6:
		var plan := placement.prepare(corner,Placement.POLICY)
		if not check(plan.ok,"plan / %s" % [plan.conflicts]): return false
		var heard := {"receipt":{},"landed":0}
		var hear := func(token: int, receipt: Dictionary) -> void: if token == 77: heard.receipt = receipt
		ui.paint_editor.cells_operation_finished.connect(hear)
		ui.paint_editor.commit_assembly(Transaction.from_plan(ui,plan,placement.fence),plan.play.cells,plan.play.expected,plan.title,77)
		while heard.receipt.is_empty():
			var now: Dictionary = host.simulation_worker.paint_state()
			if int(now.get("applied",0)) > 0 and heard.landed == 0 and now.get("busy",false):
				heard.landed = int(now.applied)
				ui.paint_editor.cancel()
			if heard.landed == 0: OS.delay_usec(50)
			await process_frame
		await until(func() -> bool: return not ui.paint_editor.busy(),"settled")
		ui.paint_editor.cells_operation_finished.disconnect(hear)
		if heard.receipt.status == "completed":
			if not await step("undo",before): return false
			ui.paint_editor._redo_stack.clear()
			deep = [ui.strata.layer_owner.document(),ui.strata.layer_owner._undo.duplicate(true),ui.paint_editor._undo_stack.size()]
			continue
		print("WS stopped after ",heard.landed," / ",ui.message)
		same(before,"stopped part way")
		check([ui.strata.layer_owner.document(),ui.strata.layer_owner._undo,ui.paint_editor._undo_stack.size()] == deep,"stopped part way: histories and revisions")
		check((await native(Rect2i(corner,Vector2i(256,200)))).count(0) == 256*200,"stopped part way: native cells are open again")
		check(ui.paint_editor.save_allowed() and ui.paint_editor.history_available("undo"),"stopped part way: save and Undo go on")
		heard.proved = true
		stopped = true
		break
	check(stopped,"a stop was caught part way")
	# 2. What a large one costs.
	if not await place(corner,Placement.POLICY,"completed"): return false
	check(await native(Rect2i(corner,Vector2i(256,200))) == placement.grid("play"),"native cells are the piece's")
	var placed := state()
	if not await step("undo",before): return false
	if not await step("redo",placed): return false
	var started := Time.get_ticks_usec()
	for i: int in 20: placement.survey(corner+Vector2i(i*3,i),Placement.POLICY)
	note("20 moves over drawn ground",started)
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"ready to save"): return false
	started = Time.get_ticks_usec()
	ui._name.text = "worldsmith-large"
	check(ui.save_setup(),"save / "+ui.message)
	note("save",started)
	if not await step("undo",before): return false
	# 3. A machine stands where the piece would go. Play finds out last, after the layers and the lamp.
	if not check(ui.place("reference_barrel",Vector2(400,400)),"a barrel / "+ui.message): return false
	if not await until(func() -> bool: return not ui.busy() and ui._pending_request_serial == 0 and host.physical_actor_session != null,"barrel"): return false
	for i: int in 10: await process_frame
	before = state()
	deep = [ui.strata.layer_owner.document(),ui.strata.layer_owner._undo.duplicate(true)]
	var blocked := placement.prepare(corner,Placement.POLICY)
	if not await commit(blocked,"refused"): return false
	check("body" in str(answer.reason),"says the body is in the way / "+str(answer.reason))
	same(before,"a body in the way")
	return check([ui.strata.layer_owner.document(),ui.strata.layer_owner._undo] == deep,"a body in the way: histories and revisions")


var stopped := false
