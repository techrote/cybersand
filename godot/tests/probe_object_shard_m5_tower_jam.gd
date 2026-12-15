extends "res://tests/test_owner_playthrough_m5.gd"

# M5-TOWER-CONTINUATION-006 replayable matrix probe (observation only; never a
# qualification). One Fragmentation Tower run per process:
#   --segments=N --jam=0|1|2 --workers=N --intervals=N [--route-gap=N]
#   [--out=/path/result.json]
# Records, per accepted interval: native tick, wall time of the synchronous
# interval step (usec), World physical-state hash, cumulative arrests, and
# full-body kinetic energy (translational plus rotational, Rapier bodies only;
# compact bodies are not included). Prints PROBE_M5_TOWER_JAM with a summary.

var probe_segments: int = 4
var probe_jam: int = 0
var probe_workers: int = 1
var probe_intervals: int = 360
var probe_gap: int = 0
var probe_out: String = ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--segments="): probe_segments = int(value)
		elif arg.begins_with("--jam="): probe_jam = int(value)
		elif arg.begins_with("--workers="): probe_workers = int(value)
		elif arg.begins_with("--intervals="): probe_intervals = int(value)
		elif arg.begins_with("--route-gap="): probe_gap = int(value)
		elif arg.begins_with("--out="): probe_out = value
	run.call_deferred()


func _full_body_energy() -> float:
	var owner = workshop._owner
	var energy: float = 0.0
	for slot: int in range(owner._body_rids.size()):
		var inertia: float = float(PhysicsServer2D.body_get_param(owner._body_rids[slot], PhysicsServer2D.BODY_PARAM_INERTIA))
		var omega: float = float(owner._angular_velocities[slot])
		energy += 0.5 * float(owner._body_masses[slot]) * (owner._linear_velocities[slot] as Vector2).length_squared() + 0.5 * inertia * omega * omega
	return energy


func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = probe_jam
	workshop._workers = probe_workers
	workshop._replace_world()
	workshop._segments = probe_segments
	await process_frame
	await process_frame
	var released: bool = await cut_and_release(2,true)
	for i: int in range(probe_gap):
		if released and not workshop._step(): released = false
	released = released and await cut_and_release(6,false)
	var rows: Array = []
	var held: int = -1
	for i: int in range(probe_intervals if released else 0):
		var started: int = Time.get_ticks_usec()
		var advanced: bool = workshop._step()
		var usec: int = Time.get_ticks_usec() - started
		if not advanced:
			held = workshop._world.get_tick_index()
			break
		var status: Dictionary = workshop._world.object_shard_status()
		rows.append([workshop._world.get_tick_index(), usec, workshop._world.get_physical_state_hash(),
			int(status.get("contact_arrests_total", 0)), _full_body_energy()])
	var status: Dictionary = workshop._world.object_shard_status()
	var diagnostic: Dictionary = workshop._terminal_interval_failure.get("receipt",{}).get("status",{}).get("last_native_receipt",{}).get("native_result",{}).get("motion_diagnostic",{})
	var times: Array = rows.map(func(r: Array) -> int: return int(r[1]))
	times.sort()
	var summary: Dictionary = {"schema":"m5-tower-jam-probe-v1","segments":probe_segments,"jam":probe_jam,
		"workers":workshop._active_workers,"intervals":rows.size(),"released":released,"route_gap":probe_gap,
		"held_tick":held,"tick":workshop._world.get_tick_index(),"terminal_reason":workshop._terminal_interval_failure.get("reason",""),
		"predicate":diagnostic.get("predicate",""),"hash":workshop._world.get_physical_state_hash(),
		"arrests":int(status.get("contact_arrests_total",0)),"cascades":int(status.get("contact_cascade_arrests_total",0)),
		"persistent":int(status.get("contact_persistent_arrests_total",0)),"reorders":int(status.get("protected_contact_reorders_total",0)),
		"embed":int(status.get("contact_embed_admissions_total",0)),"touch":int(status.get("contact_touch_admissions_total",0)),
		"p50_usec":times[times.size()/2] if not times.is_empty() else -1,
		"p95_usec":times[int(times.size()*0.95)] if not times.is_empty() else -1,
		"p99_usec":times[int(times.size()*0.99)] if not times.is_empty() else -1,
		"max_usec":times.back() if not times.is_empty() else -1,
		"final_energy":rows.back()[4] if not rows.is_empty() else -1.0,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")}
	if not probe_out.is_empty():
		var file: FileAccess = FileAccess.open(probe_out, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"summary":summary,"rows":rows}))
			file.close()
	print("PROBE_M5_TOWER_JAM ", JSON.stringify(summary))
	workshop._retire_world()
	workshop.free()
	quit(0)
