extends RefCounted

# Main-thread facade for the existing Workbench. Never reads its live World.
var _workbench: WeakRef
var _source_identity := ""
var _native_path := ""
var _gameplay := preload("res://scripts/material_gameplay_lab_controller.gd").new()
var _identity_scope := "Native file fingerprint observed when this Lab was attached; mapped-module identity is not independently measured. Profiles require this runtime file identity. Evaluator manifests bind exact source."

static func web_runtime_identity(manifest: Variant, profile: String) -> String:
	if profile not in ["compat","threaded"] or not manifest is Dictionary \
			or manifest.get("schema_version") != 2 or manifest.get("profile") != profile:
		return ""
	var digest: Variant = manifest.get("sha256")
	if not digest is String or digest.length() != 64: return ""
	for character: String in digest:
		if character not in "0123456789abcdef": return ""
	return "web-native-wasm-sha256:" + profile + ":" + digest

func bind(workbench: Control) -> void:
	_workbench = weakref(workbench)
	_gameplay.bind(workbench)
	_source_identity = ""
	if OS.has_feature("web"):
		# The side module is loaded by the Web bootstrap outside the PCK. Its
		# sealed, packaged build manifest supplies the exact exported WASM hash;
		# do not substitute a desktop SO path or manufacture a common identity.
		_native_path = "res://addons/cybersand_native/runtime-provenance.web.json"
		var file := FileAccess.open(_native_path,FileAccess.READ)
		if file != null:
			if file.get_length() <= 1024*1024:
				_source_identity = web_runtime_identity(JSON.parse_string(file.get_as_text()),"threaded" if OS.has_feature("threads") else "compat")
			file.close()
		_identity_scope = "Exact exported native WASM fingerprint from the sealed runtime manifest. Loaded module bytes are not independently rehashed inside the browser. Profiles require the same Web runtime profile and hash."
		return
	_native_path = "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	var digest: String = FileAccess.get_sha256(_native_path) if FileAccess.file_exists(_native_path) else ""
	_source_identity = "native-file-sha256:" + digest if digest.length() == 64 else ""

func _owner() -> Variant:
	return _workbench.get_ref() if _workbench != null else null

func _worker() -> Variant:
	var owner: Variant = _owner()
	return owner.host.simulation_worker if owner != null and is_instance_valid(owner.host) else null

func material_audition_state() -> Dictionary:
	var worker: Variant = _worker()
	if worker == null:
		return {"ok":false,"status":"unavailable","error":"The Workbench host session has retired."}
	var result: Dictionary = worker.material_audition_state()
	result["source_identity"] = _source_identity
	result["source_identity_scope"] = _identity_scope
	result["retention"] = "Session-only until explicitly saved as a named profile. Authored Save start does not retain this configuration."
	return result

func request_material_audition(request: Dictionary) -> Dictionary:
	var worker: Variant = _worker()
	if worker == null: return {"ok":false,"status":"refused","error":"The Workbench host session has retired."}
	return worker.material_audition_request(request)

func poll_material_audition(request_id: String) -> Dictionary:
	var worker: Variant = _worker()
	if worker == null: return {"ok":false,"status":"unavailable","code":"host_retired","request_id":request_id,"error":"The Workbench host session has retired; the transaction outcome is unavailable."}
	var receipt: Dictionary = worker.material_audition_poll(request_id)
	if receipt.has("state"):
		receipt.state["source_identity"] = _source_identity
	return receipt

func cancel_material_audition(request_id: String) -> Dictionary:
	var worker: Variant = _worker()
	if worker == null: return {"ok":false,"status":"unavailable","code":"host_retired","request_id":request_id,"error":"The Workbench host session has retired; the transaction outcome is unavailable."}
	var receipt: Dictionary = worker.material_audition_cancel(request_id)
	if receipt.has("state"):
		receipt.state["source_identity"] = _source_identity
	return receipt

func request_material_audition_demo(scene_id: String) -> Dictionary:
	var owner: Variant = _owner()
	if owner == null: return {"ok":false,"error":"The Workbench has closed."}
	# Resolve an earlier acknowledgement before admitting another replacement.
	_gameplay.state()
	# Capture the old World before admitting a replacement; the native worker
	# may publish its new generation before the synchronous admission returns.
	var worker: CyberSimulationWorker = _worker()
	var previous_generation: int = int(worker.paint_state().get("generation",-1)) if worker != null else -1
	var result: Dictionary = owner.load_material_audition_demo(scene_id)
	_gameplay.note_load(scene_id,result,previous_generation)
	return result

func material_gameplay_state() -> Dictionary:
	return _gameplay.state()

func request_material_gameplay_intervention(scene_id: String,index: int) -> Dictionary:
	return _gameplay.intervene(scene_id,index)
