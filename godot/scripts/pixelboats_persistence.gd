extends RefCounted

# A paused, value-only voyage joins the existing native checkpoint and prepared
# physical-owner transaction. No live World or RID is exposed to file I/O.
const Setup = preload("res://scripts/workbench_setup.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const MAGIC := "CYBOAT1\n"
const SCHEMA := "pixelboats-voyage-v2"
const LEGACY_SCHEMA := "pixelboats-voyage-v1"
const PRESSURE_SCHEMA := "pixelboats-pressure-voyage-v1"
const MAX_BYTES := 576 * 1024 * 1024
const TIMEOUT_USEC := 65000000
var owner: RefCounted
var dialog: FileDialog
var waiting := false
var token := 0
var started_usec := 0
var save_path := ""
var restoring: Dictionary = {}
var last_report: Dictionary = {}
var _dialog_directory := ""

func bind(panel: RefCounted) -> void:
	owner = panel

func busy() -> bool:
	return waiting or token > 0

func shutdown() -> void:
	if token > 0 and owner != null and owner.wb != null:
		owner.wb.host.simulation_worker.pixelboats_checkpoint_finish(token)
	token = 0
	waiting = false
	restoring.clear()
	if is_instance_valid(dialog): dialog.queue_free()
	owner = null

func choose_save() -> void:
	_choose(true)

func choose_open() -> void:
	_choose(false)

func _initial_dialog_directory() -> String:
	if not _dialog_directory.is_empty() and DirAccess.dir_exists_absolute(_dialog_directory):
		return _dialog_directory
	# The portable evaluator's project is an isolated temporary copy, removed
	# on a clean exit. Never offer that project as the implicit save location.
	var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not documents.is_empty() and DirAccess.dir_exists_absolute(documents): return documents
	var persistent := OS.get_user_data_dir()
	if persistent.is_empty(): return ""
	if not DirAccess.dir_exists_absolute(persistent) and DirAccess.make_dir_recursive_absolute(persistent)!=OK:
		return ""
	return persistent

func _choose(saving: bool) -> void:
	if owner == null or owner.wb.busy() or owner.pending(): return
	owner.close()
	owner.wb._cancel()
	if is_instance_valid(dialog):
		var selected_directory := ProjectSettings.globalize_path(dialog.current_dir)
		if DirAccess.dir_exists_absolute(selected_directory): _dialog_directory=selected_directory
	var initial_directory := _initial_dialog_directory()
	if initial_directory.is_empty():
		owner.wb.refuse("No persistent voyage folder is available.")
		return
	if is_instance_valid(dialog): dialog.queue_free()
	dialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.cyboat ; Pixelboats live voyage"])
	dialog.title = "Save live voyage" if saving else "Open live voyage"
	dialog.current_dir = initial_directory
	dialog.current_file = "pixelboats-voyage.cyboat" if saving else ""
	WindowPolicy.configure(dialog,owner.wb.get_window(),Vector2i(920,640),Vector2i(620,420))
	owner.wb.add_child(dialog)
	dialog.file_selected.connect(func(path: String) -> void:
		var selected_directory := path.get_base_dir()
		if DirAccess.dir_exists_absolute(selected_directory): _dialog_directory=selected_directory
		if saving: request_save(path)
		else: request_open(path))
	WindowPolicy.open(dialog)

func _fail(reason: String) -> bool:
	if token > 0 and owner != null and owner.wb != null:
		owner.wb.host.simulation_worker.pixelboats_checkpoint_finish(token)
	token = 0
	waiting = false
	last_report = {"status":"failed","reason":reason}
	if owner != null:
		owner._status = "Voyage refused · "+reason
		owner.wb.refuse(reason)
	return false

func request_save(path: String) -> bool:
	if owner == null or owner.wb == null: return false
	var wb: Control = owner.wb
	if wb.busy() or owner.pending(): return _fail("Finish the current owner transaction before saving.")
	if not wb.host.simulation_worker.workbench_scope_whole(): return _fail("Apply Whole canvas in Details before a live voyage save.")
	if owner._first_boat() <= 0: return _fail("Select a Pixelboats vessel before saving a voyage.")
	var applied_wave: Dictionary = wb.host.tower_context.get("wave_flow",{})
	if bool(applied_wave.get("enabled",false)) and int(applied_wave.get("hybrid",{}).get("enabled",0))==1:
		return _fail("Wave Hybrid voyage state is not serialized. Existing voyage files are retained.")
	if not bool(wb.host.microscenario_liquid_setup.get("workbench_wave_flow",false)) \
			and not bool(wb.host.microscenario_liquid_setup.get("workbench_pressure_voyages",false)):
		return _fail("Live voyages require Wave or an explicitly selected maritime PressureFlow profile.")
	if path.is_empty(): return _fail("Choose a voyage filename.")
	owner.laboratory.stop_experiment()
	if not wb.host.paused and not wb.toggle_pause(): return _fail("Could not pause the running owners.")
	wb._cancel()
	wb.host.update_worker_frame_state()
	save_path = path if path.get_extension().to_lower() == "cyboat" else path+".cyboat"
	waiting = true
	started_usec = Time.get_ticks_usec()
	last_report = {"status":"capturing","path":save_path}
	owner._status = "Saving the paused cellular world, compartments and vessel state…"
	return true

func poll() -> void:
	if owner == null: return
	if not restoring.is_empty() and owner.wb.host.pending_microscenario_apply.is_empty() \
			and int(owner.wb._pending_request_serial) == 0:
		var reason := str(owner.wb.host.microscenario_error)
		restoring.clear()
		owner.wb._pending_pilot_id = -1
		_fail(reason if not reason.is_empty() else "The prepared voyage was refused; the previous world is retained.")
		return
	if not busy(): return
	if Time.get_ticks_usec()-started_usec > TIMEOUT_USEC:
		_fail("Checkpoint timed out; the current world remains paused.")
		return
	var worker: Variant = owner.wb.host.simulation_worker
	if waiting:
		var state: Dictionary = worker.paint_state()
		if bool(state.get("busy",false)) or bool(state.get("art_busy",false)) or bool(state.get("legacy_busy",false)) or bool(state.get("transition_busy",false)): return
		var generation := int(state.get("generation",state.get("world_generation",owner.wb.host.last_uploaded_world_generation)))
		var request: Dictionary = worker.pixelboats_checkpoint_request(generation)
		if not bool(request.get("ok",false)):
			# Pause crosses an asynchronous boundary; poll until the worker agrees.
			if str(request.get("reason","")).contains("Pause"): return
			_fail(str(request.get("reason","Checkpoint request refused.")))
			return
		token = int(request.token)
		waiting = false
	var result: Dictionary = worker.pixelboats_checkpoint_poll(token)
	if result.is_empty(): return
	if not bool(result.get("ok",false)):
		_fail(str(result.get("error","Checkpoint capture refused.")))
		return
	var capsule: Dictionary = result.get("capsule",{})
	var bodies := _capture_bodies(capsule)
	if bodies.is_empty():
		_fail("Vessel state does not agree with the completed native ownership boundary.")
		return
	var wb: Control = owner.wb
	var packet := {"schema":PRESSURE_SCHEMA if capsule.get("schema",0)==2 else SCHEMA,"extent":Setup.extent_of(wb.applied),
		"setup":wb.applied.duplicate(true),"capsule":capsule,"bodies":bodies,
		"camera":{"origin":[wb.host.camera_origin.x,wb.host.camera_origin.y],
			"size":[wb.host.current_view_size.x,wb.host.current_view_size.y],"zoom":wb._zoom,"mode":wb._camera.selected},
		"pilot_id":wb.pilot_id(),"water_options":_water_options(),
		"visited":owner.navigation.visited.duplicate(),"physical_tick":int(wb.host.physical_actor_session.tick),
		"saved_utc":Time.get_datetime_string_from_system(true)}
	var encoded := encode(packet)
	if encoded.is_empty():
		_fail("Voyage exceeded the bounded file capacity or failed validation.")
		return
	var finished: Dictionary = worker.pixelboats_checkpoint_finish(token)
	token = 0
	if not bool(finished.get("ok",false)):
		_fail(str(finished.get("reason","Checkpoint ownership changed.")))
		return
	var reason := _write_atomic(save_path,encoded)
	if not reason.is_empty():
		_fail(reason)
		return
	last_report = {"status":"saved","path":save_path,"bytes":encoded.size(),"native_tick":capsule.get("completed_tick",-1),
		"physical_tick":packet.physical_tick,"actors":bodies.size(),"elapsed_usec":Time.get_ticks_usec()-started_usec}
	owner._status = "Voyage saved. The world remains paused; Play continues from this boundary."
	preload("res://scripts/export_path_actions.gd").show_for(owner.wb._status,save_path)
	print("PIXELBOATS_VOYAGE_SAVED ",JSON.stringify(last_report))

func _capture_bodies(capsule: Dictionary) -> Dictionary:
	var session: Variant = owner.wb.host.physical_actor_session
	if session == null or not capsule.get("flooding") is Dictionary: return {}
	var rows: Dictionary = {}
	for row: Dictionary in capsule.flooding.get("owners",[]): rows[int(row.instance_id)] = row
	var result: Dictionary = {}
	for actor: Dictionary in owner.wb.applied.get("actors",[]):
		var slot := int(session.slot_for_instance(int(actor.id)))
		if slot < 0: return {}
		var rig: Variant = session._rigs[slot]
		var saved := {"model":str(actor.model)}
		if str(actor.model) in Boat.IDS:
			var body_index := int(session.bridge.actor_body_index(slot))
			if body_index < 0: return {}
			var native_id := int(session.bridge._members[body_index].instance_id)
			var row: Dictionary = rows.get(native_id,{})
			if row.is_empty() or not rig.prepare_pixelboat_checkpoint(row): return {}
			saved["boat"] = rig.export_pixelboat_state()
			saved["native_instance"] = native_id
		var assembly: Dictionary = session.capture_workbench_assembly(int(actor.id))
		# Placement refusal is expected for released equipment. A voyage restores
		# that topology explicitly; validate actual states instead of placement.
		if assembly.get("parts",[]).is_empty(): return {}
		for part: Dictionary in assembly.parts:
			if not part.get("position") is Vector2 or not part.get("linear_velocity") is Vector2: return {}
			if not part.position.is_finite() or not part.linear_velocity.is_finite() \
					or not is_finite(float(part.get("rotation",NAN))) or not is_finite(float(part.get("angular_velocity",NAN))): return {}
		saved["parts"] = assembly.parts
		result[int(actor.id)] = saved
	return result

func _water_options() -> Dictionary:
	var host: Control = owner.wb.host
	var keys: Array = ["workbench_ballistic","workbench_inertial_signed","workbench_face_release","workbench_fine_cores","workbench_wave_flow","workbench_worker_threads"]
	keys.append_array(host.FACE_TUNING)
	keys.append_array(host.WAVE_TUNING+host.WAVE_SPOKEN)
	keys.append_array(host.WAVE_SPILL_SWITCHES)
	keys.append_array(host.WAVE_SPILL_TUNING+host.WAVE_SPILL_SPOKEN)
	var result: Dictionary = {}
	for key: String in keys:
		if host.microscenario_liquid_setup.has(key): result[key] = host.microscenario_liquid_setup[key]
	if bool(host.microscenario_liquid_setup.get("workbench_pressure_voyages",false)):
		for key: String in ["workbench_pressure_voyages","workbench_pressure_bulk","workbench_pressure_large_repair"]:
			result[key]=bool(host.microscenario_liquid_setup.get(key,false))
		result["pressure_gas_compartment_capacity"]=int(host.microscenario_liquid_setup.get("pressure_gas_compartment_capacity",1024))
	return result

func request_open(path: String) -> bool:
	if owner == null or owner.wb == null: return false
	var wb: Control = owner.wb
	if wb.busy() or owner.pending(): return _fail("Finish the current owner transaction before opening a voyage.")
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return _fail("The selected voyage could not be read.")
	if file.get_length() < 40 or file.get_length() > MAX_BYTES+40:
		file.close()
		return _fail("Unsupported voyage file size.")
	var decoded := decode(file.get_buffer(file.get_length()))
	file.close()
	if not bool(decoded.get("ok",false)): return _fail(str(decoded.get("error","Invalid voyage.")))
	owner.laboratory.stop_experiment()
	if not wb.host.paused and not wb.toggle_pause(): return _fail("Could not pause before opening the voyage.")
	var packet: Dictionary = decoded.packet
	var capsule: Dictionary = packet.capsule.duplicate(false)
	capsule["restore_water_options"] = packet.water_options
	restoring = packet
	wb._pending_pilot_id = int(packet.get("pilot_id",0))
	if not wb.apply(packet.setup,false,0,false,false,{}, {},false,{}, {},false,capsule,packet.bodies):
		restoring.clear()
		wb._pending_pilot_id = -1
		return _fail(wb.message)
	last_report = {"status":"restoring","path":path}
	owner._status = "Opening voyage in a prepared, paused owner…"
	return true

func on_installed() -> bool:
	if restoring.is_empty(): return false
	owner.wb.persistent_restore_camera(restoring.get("camera",{}))
	owner.navigation.visited = restoring.get("visited",{}).duplicate()
	owner.wb._cancel()
	last_report = {"status":"restored","native_tick":restoring.capsule.get("completed_tick",-1),
		"actors":restoring.bodies.size(),"extent":restoring.extent}
	restoring.clear()
	owner._status = "Live voyage reopened paused. Held manoeuvres are neutral; Play resumes the saved vessel and Water."
	owner.wb.message = "Live voyage restored. Held manoeuvres were cleared on reopen."
	print("PIXELBOATS_VOYAGE_RESTORED ",JSON.stringify(last_report))
	return true

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

static func encode(packet: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(packet)
	if body.size() > MAX_BYTES: return PackedByteArray()
	var result := MAGIC.to_utf8_buffer()
	result.append_array(_digest(body))
	result.append_array(body)
	return result

static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 40 or bytes.size() > MAX_BYTES+40 or bytes.slice(0,8) != MAGIC.to_utf8_buffer():
		return {"ok":false,"error":"Unsupported voyage header or file size."}
	var body := bytes.slice(40)
	if _digest(body) != bytes.slice(8,40): return {"ok":false,"error":"Voyage checksum differs; no owner was replaced."}
	var value: Variant = bytes_to_var(body)
	if not value is Dictionary: return {"ok":false,"error":"Voyage payload must be a value dictionary."}
	var packet: Dictionary = value
	if packet.get("schema","") not in [SCHEMA,LEGACY_SCHEMA,PRESSURE_SCHEMA] or not packet.get("setup") is Dictionary or not packet.get("extent") is Vector2i:
		return {"ok":false,"error":"Unknown voyage schema."}
	var reason := Setup.validate(packet.setup)
	if not reason.is_empty() or Setup.extent_of(packet.setup) != packet.extent:
		return {"ok":false,"error":"Voyage authored configuration is invalid: "+reason}
	if not packet.get("capsule") is Dictionary or not packet.get("bodies") is Dictionary or not packet.get("camera") is Dictionary \
			or not packet.get("water_options") is Dictionary or not packet.get("visited",{}) is Dictionary:
		return {"ok":false,"error":"Voyage owner records are incomplete."}
	if not _loading_matches(packet): return {"ok":false,"error":"Vessel inertial loading differs from its owned cellular Water."}
	if packet.schema == PRESSURE_SCHEMA:
		var pressure_error := _validate_pressure_v1(packet)
		if not pressure_error.is_empty(): return {"ok":false,"error":pressure_error}
	elif packet.capsule.get("schema",0)==2:
		return {"ok":false,"error":"Pressure host-mask custody requires its explicit voyage schema."}
	if packet.schema == LEGACY_SCHEMA:
		var migration_error := _migrate_wave_v1(packet)
		if not migration_error.is_empty(): return {"ok":false,"error":migration_error}
	return {"ok":true,"packet":packet}

static func _validate_pressure_v1(packet: Dictionary) -> String:
	var solver := str(packet.setup.get("pixelboats",{}).get("solver",""))
	var bulk := solver == "pressure_bulk"
	# Cumulative World owns these identities. Its admitted C1024 pressure
	# voyages use ballistic CYPS4/hash4 for both standard PF and B2; B2 is
	# separately bound by its law/options and physical hash. Cumulative hash8
	# belongs to material primitives (format0: unsupported continuation); it
	# must not be confused with the donor's distinct CYPS8 B2 wire format.
	# Never relabel an old donor capsule or reinterpret its native bytes.
	if bulk and packet.capsule.get("physical_format_version",0)==8 \
			and packet.capsule.get("physical_hash_version",0)==8:
		return "Historical maritime B2 CYPS8 voyages cannot be reinterpreted by the cumulative CYPS4 owner."
	if solver not in ["pressure","pressure_bulk"] or packet.capsule.get("schema",0)!=2 \
			or packet.capsule.get("physical_format_version",0)!=4 \
			or packet.capsule.get("physical_hash_version",0)!=4 \
			or packet.capsule.get("pressure_law","")!=("pressure_bulk_b2_maritime_v1" if bulk else "pressure_flow_v1") \
			or packet.capsule.get("pressure_gas_capacity",0)!=1024:
		return "Pressure voyage law, native format or gas capacity differs from its explicit profile."
	var options: Dictionary=packet.water_options
	if options.get("workbench_wave_flow",true)!=false or options.get("workbench_pressure_voyages",false)!=true \
			or options.get("workbench_ballistic",false)!=true or options.get("workbench_pressure_bulk",not bulk)!=bulk \
			or options.get("pressure_bulk_transport",bulk)!=bulk \
			or options.get("pressure_gas_compartment_capacity",0)!=1024:
		return "Pressure voyage construction options do not retain its selected Water law."
	if not packet.capsule.get("host_masks") is Dictionary or not packet.capsule.get("water_driver") is Dictionary:
		return "Pressure voyage requires complete host-mask and driver custody."
	var masks: Dictionary=packet.capsule.host_masks
	if masks.get("schema",0)!=1 or masks.get("region")!=Rect2i(Vector2i.ZERO,packet.extent) \
			or masks.get("granular_wrenches",false)!=true or not masks.get("occupied") is PackedInt64Array \
			or not masks.get("roster") is PackedInt64Array or not masks.get("sha256") is String:
		return "Pressure voyage host-mask values are missing or incompatible."
	if not packet.capsule.water_driver.get("settings") is Dictionary \
			or packet.capsule.water_driver.settings.get("enabled",true)!=false:
		return "A pressure voyage cannot own a Wave actuator."
	return ""

static func _migrate_wave_v1(packet: Dictionary) -> String:
	# Wave bytes, body poses/momenta, reservoir cells and CP05 hull definitions
	# stay identical. New machinery is inactive until explicitly selected.
	# Older applications reject v2 rather than silently dropping new equipment.
	if not bool(packet.water_options.get("workbench_wave_flow",false)):
		return "Legacy voyage migration requires its original Wave Water law."
	for value: Variant in packet.bodies.values():
		if not value is Dictionary: return "Malformed legacy physical owner."
		if not value.has("boat"): continue
		var boat: Dictionary = value.boat
		if boat.get("version") != 1 or not boat.get("flood_settings") is Dictionary or boat.flood_settings.get("version") != 1:
			return "Legacy voyage contains an unversioned marine machinery state."
		if not boat.get("equipment") is Dictionary or boat.equipment.has("tow"):
			return "A tow attachment requires the explicit v2 voyage contract."
	packet["migration"] = {"from":LEGACY_SCHEMA,"to":SCHEMA,"kind":"unchanged-wave-owners"}
	packet.schema = SCHEMA
	return ""

static func _loading_matches(packet: Dictionary) -> bool:
	if not packet.capsule.get("flooding") is Dictionary: return false
	var flooding: Dictionary = packet.capsule.flooding
	if not flooding.get("owners") is Array: return false
	var rows: Dictionary = {}
	for value: Variant in flooding.owners:
		if not value is Dictionary: return false
		var id := int(value.get("instance_id",-1))
		if id < 0 or rows.has(id): return false
		rows[id] = value
	var found: Dictionary = {}
	for value: Variant in packet.bodies.values():
		if not value is Dictionary: return false
		if not value.has("boat"): continue
		if not value.boat is Dictionary or not value.boat.get("flood_loading") is Dictionary: return false
		var id := int(value.get("native_instance",-1))
		if not rows.has(id) or found.has(id): return false
		found[id] = true
		var row: Dictionary = rows[id]
		var loading: Dictionary = value.boat.flood_loading
		for key: String in ["mass","inertia"]:
			var a := float(row.get(key,NAN))
			var b := float(loading.get(key,NAN))
			if not is_finite(a) or not is_finite(b) or absf(a-b) > 0.000001: return false
		var center: Variant = row.get("center_of_mass_local")
		var local: Variant = loading.get("center_of_mass_local")
		if not center is Vector2 or not local is Array or local.size() != 2: return false
		var loaded := Vector2(float(local[0]),float(local[1]))
		if not center.is_finite() or not loaded.is_finite() or center.distance_to(loaded) > 0.00001: return false
	return found.size() == rows.size()

static func _write_atomic(path: String, bytes: PackedByteArray) -> String:
	var stamp := str(Time.get_ticks_usec())
	var pending := path+".pending-"+stamp
	var backup := path+".previous-"+stamp
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file == null: return "The destination is not writable."
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(pending)
		return "The complete voyage could not be written; the previous file is retained."
	var previous := FileAccess.file_exists(path)
	if previous and DirAccess.rename_absolute(path,backup) != OK:
		DirAccess.remove_absolute(pending)
		return "The previous voyage could not be staged safely."
	if DirAccess.rename_absolute(pending,path) != OK:
		if previous: DirAccess.rename_absolute(backup,path)
		DirAccess.remove_absolute(pending)
		return "The voyage could not be installed; the previous file was restored."
	if previous: DirAccess.remove_absolute(backup)
	return ""
