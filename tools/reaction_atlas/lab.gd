extends SceneTree
# Headless native lab. Builds the World exactly as the Workbench opens a saved
# material baseline, then dumps complete render planes at accepted ticks.
# user args: plane.u16 width height sha256 out.bin workers wave(1/0) "t0,t1,..." [probes "x,y;x,y"] [edits.json]
# edits.json = [[tick,x,y,w,h,material id],...] painted at that accepted tick, as a brush would.
const Contract = preload("res://scripts/microscenario_contract.gd")
var bridge: Object
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	var extent := Vector2i(int(a[1]),int(a[2]))
	var world := make(extent,FileAccess.get_file_as_bytes(a[0]),a[3],int(a[5]),a[6]=="1")
	if world == null: quit(1); return
	var f := FileAccess.open(a[4],FileAccess.WRITE)
	var probes: Array = Array(a[8].split(";",false)) if a.size()>8 and a[8] != "-" else []
	var edits: Array = JSON.parse_string(FileAccess.get_file_as_string(a[9])) if a.size()>9 else []
	var tick := 0
	var spent := 0
	for t: String in a[7].split(","):
		var start := Time.get_ticks_usec()
		while tick < int(t):
			while not edits.is_empty() and int(edits[0][0]) <= tick:
				var e: Array = edits.pop_front()
				for k: int in int(e[3])*int(e[4]):
					world.paint_disc(int(e[1])+k%int(e[3]),int(e[2])+k/int(e[3]),0,int(e[5]))
			world.water_driver_before_tick()
			if not world.simulation_tick(): print("RA FAIL tick refused at ",world.get_tick_index()); quit(1); return
			tick += 1
		spent += Time.get_ticks_usec()-start
		var z: PackedByteArray = world.take_render_snapshot(true).cells.compress(FileAccess.COMPRESSION_GZIP)
		f.store_32(world.get_tick_index()); f.store_32(z.size()); f.store_buffer(z)
		world.get_water_spray() # reads the matter ledger, which Workbench audits too
		if world.has_failed(): print("RA FAIL ledger at ",tick," ",world.get_last_tick_error()); quit(1); return
		for p: String in probes:
			var q := p.split(",")
			var i: Dictionary = bridge.inspect_cell(world,Vector2i(int(q[0]),int(q[1])))
			print("RA PROBE ",tick," ",p," ",JSON.stringify(i))
	f.close()
	if not edits.is_empty(): print("RA FAIL edits left over: ",edits); quit(1); return
	# stored energy of living and smart cells at the end: tells spent from merely blocked
	f = FileAccess.open(a[4]+".energy",FileAccess.WRITE)
	var c: PackedByteArray = world.take_render_snapshot(true).cells
	for k: int in extent.x*extent.y:
		var m := c[k*2]
		if m == 11 or m == 18 or m >= 133 and m not in [134,136,137,139,140,145,148]:
			var q: Dictionary = world.inspect_wave_flow_cell(Vector2i(k%extent.x,k/extent.x)) # direct state_a read
			for v: int in [k%extent.x,k/extent.x,m,int(q.stored_mass)]: f.store_16(v)
	f.close()
	print("RA DONE ticks=",tick," ms_per_tick=",snappedf(spent/1000.0/maxi(tick,1),0.01))
	quit(0)
func make(extent: Vector2i, raw: PackedByteArray, sha: String, workers: int, wave: bool) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var d := Contract.base(Contract.WORKBENCH_ID)
	d.schema_version = 2
	d["extent"] = [extent.x,extent.y]
	d["presentation"] = {"title":"Atlas","instructions":"Atlas","duration_ticks":1,"baseline":"workbench","profile":"panorama","regions":[]}
	d.tools = ["paint","erase"]
	d.interest = {"policy":"fixed","region":[0,0,extent.x,extent.y]}
	d.execution.cadence_lod_enabled = false
	var checked := Contract.validate(d)
	if not checked.ok: print("RA FAIL contract ",checked.error); return null
	var o: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
	o.merge({"workbench_extent":extent,"workbench_response":"LA-SELECTIVE","workbench_worker_threads":workers,
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),"geometry":PackedFloat64Array(),"bodies":[],"emitters":[]},
		"definition_hash":checked.hash,"intent":"exploratory","seed":d.seed,"region":PackedInt32Array([0,0,extent.x,extent.y]),
		"cadence_lod_enabled":false,"workbench_material_baseline":{"schema":1,"extent":extent,"cells":raw,"sha256":sha,"edits":[]}},true)
	if not wave:
		o["workbench_wave_flow"] = false
		for k: String in o.keys():
			if k.begins_with("workbench_wave_") and k != "workbench_wave_flow": o.erase(k)
	if o.get("workbench_wave_flow",false): o["workbench_wave_substeps"] = 2
	var token: int = bridge.prepare_liquid_world(world,PackedInt32Array(),checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),o)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		print("RA FAIL prepare ",bridge.get_last_error()); return null
	world.set_simulation_window(Vector2i.ZERO,extent,16,16)
	world.set_simulation_window_enabled(true)
	return world
