extends RefCounted

## The opt-in Goblin HTML boots a separate instance of the same exported game
## without mounting persistent paths. This replaces the desktop disposable OS
## profile with a disposable browser memory filesystem, not a weaker save guard.
const BOOTSTRAP_SCHEMA := "cybersand-web-goblin-bootstrap-v1"
const PROFILE_SCHEMA := "cybersand-goblin-profile-v1"
const DIRECTORY := "user://web-goblin-profile"
static var _provenance: Dictionary = {}
static var _error := "Open the isolated Goblin developer entry to prepare its disposable profile."


static func requested() -> bool:
	return OS.has_feature("web") and "--web-goblin" in OS.get_cmdline_user_args()


static func _hex(value: Variant, length: int) -> bool:
	if not value is String or value.length() != length: return false
	for c: String in value:
		if c not in "0123456789abcdef": return false
	return true


static func validate_bootstrap(value: Variant, application: Variant, native: Variant,
		rapier: Variant, profile: String) -> Dictionary:
	if not value is Dictionary or value.get("schema") != BOOTSTRAP_SCHEMA or value.get("isolated_memfs") != true:
		return {"error":"The isolated browser bootstrap is missing or invalid."}
	var identity: Variant = value.get("provenance")
	if not identity is Dictionary or typeof(identity.get("source_dirty")) != TYPE_BOOL:
		return {"error":"Goblin requires explicit source and runtime provenance."}
	for field: String in ["source_commit","source_tree"]:
		if not _hex(identity.get(field),40): return {"error":"Goblin source identity is incomplete: " + field}
	for field: String in ["godot_sha256","native_sha256","rapier_sha256","application_inputs_sha256"]:
		if not _hex(identity.get(field),64): return {"error":"Goblin runtime identity is incomplete: " + field}
	if identity.get("platform") != "web-" + profile:
		return {"error":"Goblin bootstrap and active browser runtime profile differ."}
	if not application is Dictionary or not native is Dictionary or not rapier is Dictionary:
		return {"error":"Packaged application provenance is unavailable."}
	if application.get("source_commit") != identity.source_commit or application.get("source_tree") != identity.source_tree \
		or application.get("inputs_sha256") != identity.application_inputs_sha256 or application.get("profile") != profile \
		or application.get("has_local_changes") != identity.source_dirty:
		return {"error":"Goblin HTML and packaged application source identities differ."}
	if native.get("sha256") != identity.native_sha256 or native.get("profile") != profile:
		return {"error":"Goblin HTML and native runtime identities differ."}
	var libraries: Variant = rapier.get("web_libraries",{})
	if not libraries is Dictionary or not libraries.get(profile) is Dictionary \
		or libraries[profile].get("sha256") != identity.rapier_sha256:
		return {"error":"Goblin HTML and pinned Rapier runtime identities differ."}
	return {"provenance":identity.duplicate(true)}


static func _read(path: String, maximum: int) -> Variant:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > maximum: return null
	var content := file.get_as_text()
	file.close()
	return JSON.parse_string(content)


static func prepare() -> Dictionary:
	if not requested(): return {"ok":false,"error":_error}
	if OS.is_userfs_persistent():
		_error = "Goblin refused: the browser instance has a persistent user filesystem. Use the dedicated Goblin HTML entry."
		return {"ok":false,"error":_error}
	var raw: String = str(JavaScriptBridge.eval("JSON.stringify(window.CyberSandGoblinBootstrap || null)",true))
	if raw.length() > 65536:
		_error = "Goblin bootstrap exceeds its bounded identity size."
		return {"ok":false,"error":_error}
	var proof := validate_bootstrap(JSON.parse_string(raw),_read("res://web-application-source.json",4*1024*1024),
		_read("res://addons/cybersand_native/runtime-provenance.web.json",1024*1024),
		_read("res://third_party/rapier2d.lock.json",65536),"threaded" if OS.has_feature("threads") else "compat")
	if proof.has("error"):
		_error = str(proof.error)
		return {"ok":false,"error":_error}
	if not _provenance.is_empty(): return verify()
	var path := DIRECTORY.path_join("goblin-profile.json")
	if FileAccess.file_exists(path):
		_error = "Goblin refused an existing marker in what should be a fresh memory filesystem."
		return {"ok":false,"error":_error}
	if DirAccess.make_dir_recursive_absolute(DIRECTORY) != OK:
		_error = "Cannot create the disposable Goblin profile."
		return {"ok":false,"error":_error}
	var marker := {"schema":PROFILE_SCHEMA,"isolation":"fresh-browser-memory-filesystem",
		"launch":{"fixture_id":"material_playground","policy":"CONTROL","seed":13,"budget":16,"pacing_ms":150,
			"evidence_kind":"browser_web","interactive":true},"provenance":proof.provenance}
	var written := preload("res://scripts/workbench_file_transaction.gd").write_text(path,JSON.stringify(marker),65536)
	if not written.get("ok",false):
		_error = str(written.get("error","Goblin profile could not be retained."))
		return {"ok":false,"error":_error}
	_provenance = proof.provenance.duplicate(true)
	return verify()


static func verify() -> Dictionary:
	if not requested() or OS.is_userfs_persistent() or _provenance.is_empty():
		return {"ok":false,"error":_error}
	var marker: Variant = _read(DIRECTORY.path_join("goblin-profile.json"),65536)
	if not marker is Dictionary or marker.get("schema") != PROFILE_SCHEMA \
		or marker.get("isolation") != "fresh-browser-memory-filesystem" or marker.get("provenance") != _provenance:
		return {"ok":false,"error":"Goblin disposable profile identity changed; further writes are refused."}
	return {"ok":true,"root":ProjectSettings.globalize_path(DIRECTORY),"user_data_dir":OS.get_user_data_dir(),
		"schema":PROFILE_SCHEMA,"isolation":"fresh-browser-memory-filesystem","persistent":false}


static func open_developer_entry() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.assign(new URL('goblin.html', window.location.href).href)",true)


static func return_to_product() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.assign(new URL('index.html', window.location.href).href)",true)
