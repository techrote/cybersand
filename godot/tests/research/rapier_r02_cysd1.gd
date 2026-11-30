extends SceneTree

# R02 research-only apparatus. No production callers. NOT yet runtime-qualified.
# Arguments after --: --mode=control|capture|restore|repeat|fresh
# --case=pit|stack|geometry --checkpoint=60 --after=120
# --out=/absolute/new.json --save=/absolute/new.cys
# fresh additionally --save-sha=<digest> ; every mode --runtime=<manifest ID>
var cfg: Dictionary = {}
var host: Node
var rows: Array = []
var boundary: Array = []
var checkpoint_sha: String = ""
var error: String = ""

func _init() -> void:
	call_deferred("_run")

func _fail(reason: String) -> bool:
	error = reason
	push_error(reason)
	return false

func _configure_host() -> void:
	host.focused = true
	host.input_armed = false
	host.paused = false
	host.camera_origin = Vector2.ZERO
	host.camera_follow_enabled = false
	host.ui.close_menu()

func _drain_geometry() -> bool:
	for i: int in range(256):
		host._sync_web_colliders()
		if host.rapier_bridge.pending_hard_surface_chunks() == 0:
			return true
	return _fail("terrain install did not drain")

func _observe(offset: int) -> Dictionary:
	var values: Array = []
	var sleep: Array = []
	for body: RigidBody2D in host.rigid_bodies:
		var rid: RID = body.get_rid()
		var t: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var v: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var w: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var row := [t.x.x,t.x.y,t.y.x,t.y.y,t.origin.x,t.origin.y,v.x,v.y,w]
		for value: float in row:
			if not is_finite(value):
				_fail("nonfinite direct body state")
		values.append(row)
		sleep.append(bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)))
	var bits := PackedByteArray()
	bits.resize(values.size()*9*8)
	for i: int in values.size():
		for j: int in 9:
			bits.encode_double((i*9+j)*8,float(values[i][j]))
	return {"offset":offset,"native_tick":int(host.native_world.get_tick_index()),
		"physics_step":int(host.rapier_bridge.manual_step_count()),"body_values":values,
		"body_bits":bits.hex_encode(),"sleep":sleep,
		"native_hash":str(host.native_world.get_physical_state_hash()),
		"contacts":int(host.native_world.get_rigid_body_contacts_last_tick()),
		"displaced":int(host.native_world.get_rigid_body_displaced_last_tick()),
		"pending_terrain":int(host.rapier_bridge.pending_hard_surface_chunks())}

func _step() -> bool:
	if not _drain_geometry(): return false
	var nt: int = int(host.native_world.get_tick_index())
	var pt: int = host.rapier_bridge.manual_step_count()
	host._physics_process(1.0/60.0)
	if host.native_world.has_failed() or int(host.native_world.get_tick_index()) != nt+1 or host.rapier_bridge.manual_step_count() != pt+1:
		return _fail("not exactly one completed native and physical step")
	return true

func _restore(data: PackedByteArray) -> bool:
	var decoded: Dictionary = CyberDemoSaveCodec.decode_binary(data)
	if not decoded.ok: return _fail("checkpoint decode refused")
	var old_count: int = host.imported_count
	host._import_decoded(decoded)
	if host.imported_count != old_count+1 or not host.rapier_bridge.is_initialized() or host.rigid_bodies.size()!=3:
		return _fail("restore not acknowledged")
	_configure_host()
	return _drain_geometry()

func _write_new(path: String, data: PackedByteArray) -> bool:
	if not path.is_absolute_path() or FileAccess.file_exists(path):
		return _fail("use unique absolute output path")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return _fail("output open failed")
	file.store_buffer(data)
	file.flush()
	var ok: bool = file.get_error()==OK
	file.close()
	if not ok: return _fail("output write failed")
	return true

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.trim_prefix("--").split("=",true,1)
		if parts.size()==2: cfg[parts[0]]=parts[1]
	var mode: String = cfg.get("mode","control")
	var scene_case: String = cfg.get("case","pit")
	var cp: int = int(cfg.get("checkpoint","60"))
	var horizon: int = int(cfg.get("after","120"))
	var output: String = cfg.get("out","")
	var save_path: String = cfg.get("save","")
	if mode not in ["control","capture","restore","repeat","fresh"] or scene_case not in ["pit","stack","geometry"] or cp<1 or cp>3600 or horizon<1 or horizon>3600 or not output.is_absolute_path() or FileAccess.file_exists(output) or str(cfg.get("runtime","")).is_empty():
		push_error("invalid arguments or nonunique output")
		quit(2)
		return
	host = load("res://web_main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	host.set_physics_process(false)
	host.set_process(false)
	if not host.ready_to_play or not host.rapier_available:
		_fail("Rapier/native host unavailable")
		await _finish(mode,scene_case,cp,horizon,output)
		return
	host.ui.next_water.select(1)
	host.ui.next_water.item_selected.emit(1)
	host.select_demo("physics_pit")
	_configure_host()
	if not host.rapier_bridge.is_initialized() or host.rigid_bodies.size()!=3 or host.native_world.get_wave_flow_status().enabled:
		_fail("expected save-compatible Physics Pit / three real bodies")
		await _finish(mode,scene_case,cp,horizon,output)
		return
	if not _drain_geometry():
		await _finish(mode,scene_case,cp,horizon,output)
		return
	if mode=="fresh":
		if not save_path.is_absolute_path() or not FileAccess.file_exists(save_path):
			_fail("fresh checkpoint unavailable")
		else:
			checkpoint_sha=FileAccess.get_sha256(save_path)
			if checkpoint_sha.is_empty() or checkpoint_sha!=str(cfg.get("save-sha","")):
				_fail("fresh checkpoint identity mismatch")
			else:
				_restore(FileAccess.get_file_as_bytes(save_path))
	else:
		if scene_case=="stack":
			for i: int in 3:
				host.rapier_bridge.reset_body(i,Vector2(124,150-i*16),0.0)
		for i: int in cp:
			if not _step(): break
		if error.is_empty() and scene_case=="geometry":
			host.native_world.paint_disc(124,166,3,0,0)
			_drain_geometry()
		if error.is_empty():
			boundary.append({"kind":"before_capture","observation":_observe(0)})
		if error.is_empty() and mode!="control":
			var encoded: Dictionary = host._encode_current()
			if not encoded.ok:
				_fail("level export refused: "+str(encoded.error))
			elif _write_new(save_path,encoded.binary):
				checkpoint_sha=FileAccess.get_sha256(save_path)
				boundary.append({"kind":"after_capture","observation":_observe(0)})
				if mode in ["restore","repeat"]:
					if _restore(encoded.binary):
						boundary.append({"kind":"restore_1","observation":_observe(0)})
						if mode=="repeat" and _restore(encoded.binary):
							boundary.append({"kind":"restore_2","observation":_observe(0)})
	if error.is_empty():
		rows.append(_observe(0))
		for i: int in horizon:
			if not _step(): break
			rows.append(_observe(i+1))
			if not error.is_empty(): break
	await _finish(mode,scene_case,cp,horizon,output)

func _finish(mode: String,scene_case: String,cp: int,horizon: int,output: String) -> void:
	var workers: int = -1
	if host!=null and host.native_world!=null:
		workers=int(host.native_world.get_worker_threads())
	var report := {"schema":"r02-cysd1-trace-v1","mode":mode,"case":scene_case,
		"checkpoint":cp,"horizon":horizon,"runtime":str(cfg.get("runtime","")),
		"platform":OS.get_name(),"engine":Engine.get_version_info().get("string",""),
		"native_workers":workers,"checkpoint_sha":checkpoint_sha,"rows":rows,"boundary":boundary,
		"ok":error.is_empty() and rows.size()==horizon+1,"error":error}
	if not _write_new(output,JSON.stringify(report,"",true,true).to_utf8_buffer()):
		quit(2)
		return
	print("R02_CYSD1_TRACE ",output," ",report.ok)
	host.queue_free()
	await process_frame
	quit(0 if report.ok else 1)
