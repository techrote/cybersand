extends "res://tests/test_workbench_session_lifetime.gd"

# Separate diagnostic. Drive on Whole, release the key, freeze the frontier,
# then follow the outgoing disturbance through a camera tile edge. No solver
# access, replay or shader inference. Step and crop are deliberately unpaced.
# --wake-arm=whole|basin|clip [--neutral] [--wake-steps=224]
# --wake-reference=<Whole JSON, same input> --wake-idle=<same arm, neutral JSON>
const EDGE := 3712
const STRIP := Rect2i(3584,288,176,96)
const SETTLE := 220
const PULSE := 72
var arm := "whole"
var neutral := false
var coast := 224
var reference := ""
var idle := ""
var trace: Array[Dictionary] = []
var lead: Array[Dictionary] = []
var comparisons := {}
var owners := {}


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--wake-arm="): arm = arg.trim_prefix("--wake-arm=")
		if arg.begins_with("--wake-steps="): coast = arg.trim_prefix("--wake-steps=").to_int()
		if arg.begins_with("--wake-reference="): reference = arg.trim_prefix("--wake-reference=")
		if arg.begins_with("--wake-idle="): idle = arg.trim_prefix("--wake-idle=")
		if arg=="--neutral": neutral = true
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_wideworld",true)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	var done := false
	if await until(func() -> bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(_ready_to_read,"paused Wideworld"): done = await exercise()
	release_keys()
	check(done,"wake route recorded / "+str(ui.message if ui!=null else "no host"))
	if done and not reference.is_empty(): _compare(reference,false)
	if done and not idle.is_empty(): _compare(idle,true)
	var report := {"checks":checks,"failures":failures,"capture_ok":failures.is_empty(),
		"headless":DisplayServer.get_name()=="headless","native":_native_sha256,
		"godot":Engine.get_version_info().hash,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"arm":arm,"neutral":neutral,"coast":coast,"edge_x":EDGE,"generation":owners.get("generation",-1),
		"strip":[STRIP.position.x,STRIP.position.y,STRIP.size.x,STRIP.size.y],
		"encoding":"Water material ID mask, column-major hex, LSB top. Occupancy only, not fill mass.",
		"runner_columns":["x","y","vx","vy","throttle","force_x","work","wetness","wet_area"],
		"comparisons":comparisons,"pulse":lead,"samples":trace}
	print("WB_SIGNAL_WAKE ",arm," neutral=",neutral," capture=",report.capture_ok,
		" samples=",trace.size()," comparisons=",JSON.stringify(comparisons))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("signal-wake.json"),FileAccess.WRITE)
		if check(file!=null,"open receipt"):
			file.store_string(JSON.stringify(report,"",true,true))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _ready_to_read() -> bool:
	return host.physical_actor_session!=null and paused_publication() and not ui.paint_editor.art_context_state().busy


func _runner() -> Array:
	var obs: Dictionary = ui.actor_observation(3)
	var body: Dictionary = ui.body_state(3)
	# Pause revokes the command and clears its propulsion telemetry.
	var boat: Dictionary = obs.get("boat",{})
	var force: Variant = boat.get("force")
	return [body.position.x,body.position.y,body.linear_velocity.x,body.linear_velocity.y,
		boat.get("throttle"),force.x if force is Vector2 else null,boat.get("propulsive_step_work"),
		boat.get("wetness"),obs.get("hydromechanics",{}).get("wet_area")]


func _coast_sample(index: int) -> bool:
	if not await until(_ready_to_read,"paused frontier"): return false
	var source: Dictionary = ui.paint_editor.art_context_state().source
	var receipt := {}
	var request: Dictionary = ui.paint_editor.art_context_capture(STRIP,func(row: Dictionary) -> void: receipt.merge(row))
	if not check(request.ok,"native capture / "+str(request.get("error",""))): return false
	if not await until(func() -> bool: return not receipt.is_empty(),"native crop"): return false
	var cells: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	if not check(receipt.status=="completed" and cells.size()==STRIP.get_area() and source==receipt.source
			and source.generation==owners.generation and native_tick()==source.tick,"same paused World / "+str(index)): return false
	var mask := PackedByteArray()
	mask.resize(STRIP.get_area()>>3)
	for y: int in STRIP.size.y:
		var offset := y*STRIP.size.x
		for x: int in STRIP.size.x:
			if cells[offset+x]==Setup.WATER: mask[(x*STRIP.size.y+y)>>3] |= 1<<(y&7)
	var scope: Dictionary = host.simulation_worker.workbench_scope_status()
	var requested: Rect2i = scope.requested
	var regions: Array = scope.get("regions",[])
	if regions.is_empty() and scope.region.has_area(): regions = [scope.region]
	var west := false
	var east := false
	for region: Rect2i in regions:
		west = west or region.has_point(Vector2i(EDGE-1,330))
		east = east or region.has_point(Vector2i(EDGE,330))
	var runner := _runner()
	var row := {"step":index,"tick":native_tick(),"physical":physical_tick(),"runner":runner,
		"runner_bits":var_to_bytes(runner).hex_encode(),
		"water":mask.hex_encode(),"count":cells.count(Setup.WATER),"requested":requested,
		"regions":regions,"active_cells":scope.get("active_cells",-1),
		"independent":scope.get("independent",false),"fallback":scope.get("fallback","")}
	trace.append(row)
	if index%64==0: print("WAKE ",index," native ",row.tick," Runner ",row.runner," scope ",regions)
	if index==0 or arm=="whole": return check(host.simulation_worker.workbench_scope_whole(),"Whole source")
	return check(requested.end.x==EDGE and west and east==(arm=="basin") and str(row.fallback).is_empty(),
		"exact east shutter at tick %d / %s" % [row.tick,str(regions)])


func exercise() -> bool:
	if not check(arm in ["whole","basin","clip"] and coast>0 and coast<=1024,"valid arm and duration"): return false
	if not check(ui.wideworld.pilot(2) and ui.pilot_id()==3 and ui.simulation_scope.mode=="whole","Runner on Whole"): return false
	owners = identity()
	# Use the same free-view bookmark restoration as the tour. The visible
	# interval plus 256 and the extra 64-cell tile ends at x=3712 exactly.
	ui.camera_navigation._restore({"origin":Vector2(2368,0),"size":Vector2i(1024,512)})
	if not check(ui.toggle_pause(),"play"): return false
	var start := physical_tick()
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	var seen := -1
	while physical_tick()<start+SETTLE+PULSE:
		await physics_frame
		if Time.get_ticks_msec()>deadline or host.simulation_worker.has_failed(): return check(false,"pulse timeout")
		var n := physical_tick()-start
		if n==seen: continue
		seen = n
		if n==SETTLE and not neutral: key(KEY_S,true)
		if n>=SETTLE: lead.append({"physical":physical_tick(),"tick":native_tick(),"runner":_runner()})
	key(KEY_S,false)
	if not check(ui.toggle_pause() and lead.size()==PULSE+1,"pause exactly after pulse"): return false
	var dx: float = lead.back().runner[0]-lead.front().runner[0]
	var thrust := lead.any(func(r: Dictionary) -> bool:
		return r.runner[4]!=null and r.runner[5]!=null and r.runner[6]!=null and r.runner[7]!=null \
			and r.runner[4]<0 and r.runner[5]<0 and r.runner[6]>0 and r.runner[7]>0)
	var unpowered := lead.all(func(r: Dictionary) -> bool: return r.runner[4]==0 and r.runner[5]==0)
	if not check((neutral and unpowered) or (not neutral and thrust and dx<0),"reverse wet work and motion or neutral / dx "+str(dx)): return false
	if not await _coast_sample(0): return false
	if arm!="whole":
		if not check(ui.set_simulation_scope("tiles",Vector2i(256,128)),"camera area"): return false
		if arm=="basin" and not check(ui.wideworld.set_basin(true),"independent basin"): return false
	for i: int in range(1,coast+1):
		if not await until(_ready_to_read,"Step ready"): return false
		var tick := native_tick()
		var actor := physical_tick()
		if not check(ui.step_once(),"Step / "+str(ui.message)): return false
		if not await until(func() -> bool: return _ready_to_read() and native_tick()>tick,"Step complete"): return false
		if not check(native_tick()==tick+1 and physical_tick()==actor+1,"one accepted native and actor step"): return false
		if not await _coast_sample(i): return false
	return check(owners==identity(),"same World, bodies and owner")


# Compare every column independently. Powered - neutral distinguishes the
# outgoing wake from ongoing, uncommanded motion of the stock Water surface.
func _compare(path: String, idle_control: bool) -> void:
	var baseline: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not check(baseline is Dictionary and baseline.get("capture_ok",false) and baseline.native==_native_sha256
			and baseline.revision==OS.get_environment("CYBERSAND_SOURCE_REVISION") and baseline.godot==Engine.get_version_info().hash
			and baseline.samples.size()==trace.size() and baseline.edge_x==EDGE
			and ((idle_control and baseline.neutral and not neutral and baseline.arm==arm)
			or (not idle_control and baseline.neutral==neutral and baseline.arm=="whole")),"matched reference / "+path): return
	var first := {"runner":-1,"water":-1}
	var first_column := {}
	var hex_height := STRIP.size.y>>2
	for i: int in trace.size():
		var row: Dictionary = trace[i]
		var other: Dictionary = baseline.samples[i]
		if not check(other.tick==row.tick and other.physical==row.physical,"aligned steps / "+str(i)): return
		if row.runner_bits!=other.runner_bits and first.runner<0: first.runner=row.tick
		if row.water==other.water: continue
		if first.water<0: first.water=row.tick
		for x: int in STRIP.size.x:
			var column := x+STRIP.position.x
			if first_column.has(column): continue
			if row.water.substr(x*hex_height,hex_height)!=other.water.substr(x*hex_height,hex_height):
				first_column[column]=row.tick
	first["column"]=first_column
	comparisons["idle" if idle_control else "whole"]=first
