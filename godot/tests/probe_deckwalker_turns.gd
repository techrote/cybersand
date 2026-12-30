extends "res://tests/test_workbench_worlds.gd"

# Windows Vulkan, 1440x900, -- --desk --pilot-by-instance --lighting.
# --retained uses the same materials, cast, camera, field and loader without
# the optional runner extension, Course or one-way contact. No timing gate.
var total := PackedInt64Array()
var cadence := PackedInt64Array()
var service := PackedInt64Array()
var last := 0


func sample() -> void:
	var trace: Dictionary = ctl.turn_trace
	if last > 0 and total.size() < 240:
		cadence.append(trace.finished - last)
		total.append(trace.finished - trace.start)
		service.append(roundi(ctl.material._world.get_simulation_time_ms()*1000.0))
	last = trace.finished


func stats(values: PackedInt64Array) -> Array:
	values.sort()
	return [values[values.size()/2],values[int(values.size()*0.95)],values[-1]]


func exercise() -> bool:
	current_scene = host
	root.size = Vector2i(1440,900)
	take(host)
	var row := Maps.read("deckwalker")
	# Baseline Workbench rejects installed native controls at the
	# Structures boundary. Omit the water panel on both sides of the pair.
	row.erase("equipment")
	var retained := "--retained" in OS.get_cmdline_user_args()
	if retained:
		row.erase("deckwalker")
		row.route = []
		for surface: Dictionary in row.structures.foreground: surface.erase("traversal")
	var start := Maps.make(row,ui._liquids.bridge.default_liquid_policy())
	start.setup.start_pilot = 1
	if not check(ui.ensure_strata().load_document(start),"install"): return false
	if not await until(func() -> bool: return installed() and ui.applied.has("structures"),"ready"): return false
	ui.workspace_layout.set_collapsed(true)
	ui._set_view(Vector2(1170,368),Vector2i(320,180))
	ui._select_camera_mode(1)
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake or "refused" in ui.message,"Breakable"): return false
	if not ui.breakable.awake: return check(false,ui.message)
	ctl = host.workbench_mechanics
	if not check(ui.pilot_id()==1 and ui.toggle_pause(),"running"): return false
	await spend(40)
	ctl.trace_turns = true
	ctl.turn_finished.connect(sample)
	for pass_id: int in range(4):
		var direction := KEY_A if pass_id % 2 == 0 else KEY_D
		key(direction,true)
		await spend(12)
		key(KEY_SPACE,true)
		await spend(9)
		key(KEY_SPACE,false)
		key(direction,false)
		await spend(42)
		if not ctl.active(): return check(false,ctl.fault)
	if not check(total.size()==240,"turns"): return false
	print("ANNEX_TURNS ",JSON.stringify({"retained":retained,"turns":total.size(),"worker":ctl.uses_worker(),
		"workers":host.latest_snapshot.native_worker_request,"elapsed_us":stats(cadence),
		"turn_us":stats(total),"simulation_us":stats(service)}))
	return true
