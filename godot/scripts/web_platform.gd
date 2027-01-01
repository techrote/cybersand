class_name CyberWebPlatform
extends Node
## Browser integration only. Native cells and shared Workbench remain authoritative.
## File selection is explicitly user initiated; no paths or provider credentials
## are exposed to JavaScript. user:// sync requests are not durable acknowledgments.

signal file_imported(file_name: String, data: PackedByteArray)
signal import_failed(message: String)
signal storage_sync_requested
signal storage_capabilities_changed(capabilities: Dictionary)

const MAX_IMPORT_BYTES := 64 * 1024 * 1024
const MAX_OBSERVED_ACTORS := 64

# One observation owns these copied transforms. The next observation constructs
# a new pass, so movement, resize, stretch and scroll are never cached across
# callbacks. Public root-coordinate helpers below remain the independent oracle.
class ControlObservationGeometry:
	extends RefCounted
	var root_inverse: Transform2D
	var root_bounds: Rect2
	var viewport_mappings: Dictionary = {}
	var control_mappings: Dictionary = {}

	func _init(window: Window) -> void:
		root_inverse = window.get_screen_transform().affine_inverse()
		root_bounds = Rect2(Vector2.ZERO,window.get_visible_rect().size)

	func viewport_mapping(viewport: Viewport) -> Transform2D:
		var identity := viewport.get_instance_id()
		if not viewport_mappings.has(identity):
			viewport_mappings[identity] = root_inverse * viewport.get_screen_transform()
		return viewport_mappings[identity]

	func control_transform(control: Control) -> Transform2D:
		var identity := control.get_instance_id()
		if not control_mappings.has(identity):
			control_mappings[identity] = viewport_mapping(control.get_viewport()) \
				* control.get_global_transform_with_canvas()
		return control_mappings[identity]

	func rect(control: Control, local: Rect2) -> Rect2:
		return control_transform(control) * local

	func clip(control: Control) -> Rect2:
		var clipped := root_bounds
		if control is ItemList or control is TabBar:
			clipped = clipped.intersection(rect(control,Rect2(Vector2.ZERO,control.size)))
		var ancestor: Node = control.get_parent()
		while ancestor != null:
			if ancestor is Window:
				clipped = clipped.intersection(viewport_mapping(ancestor) \
					* Rect2(Vector2.ZERO,ancestor.get_visible_rect().size))
				break
			if ancestor is Control and (ancestor.clip_contents or ancestor is ScrollContainer):
				clipped = clipped.intersection(rect(ancestor,Rect2(Vector2.ZERO,ancestor.size)))
			ancestor = ancestor.get_parent()
		return clipped

	func scroll(control: Control) -> Rect2:
		if control is ItemList:
			return rect(control,Rect2(Vector2.ZERO,control.size))
		var ancestor: Node = control.get_parent()
		while ancestor != null and not ancestor is Window:
			if ancestor is ScrollContainer:
				return rect(ancestor,Rect2(Vector2.ZERO,ancestor.size))
			ancestor = ancestor.get_parent()
		return Rect2()

const WorkbenchPhysicsBridge = preload("res://scripts/workbench_physics_bridge.gd")
const ObservationClock = preload("res://scripts/web_observation_clock.gd")
const BRIDGE_SCRIPT := """
(() => {
  if (window.CyberSandPlatform) return;
  const api = { pending: null, sequence: 0, storage: {available: false, persisted: false, usage: null, quota: null} };
  api.bind = (imported, failed, storage) => { api.imported = imported; api.failed = failed; api.storageChanged = storage; };
  // An embedded Godot popup changes Window focus while the same DOM canvas
  // keeps browser focus. Only real canvas/window blur may retire held input.
  api.canvasOwnsFocus = () => {
    const canvas = document.getElementById('canvas');
    return !!canvas && document.hasFocus() && document.activeElement === canvas;
  };
  api.capabilities = () => JSON.stringify({
    web: true, secure_context: !!window.isSecureContext,
    cross_origin_isolated: !!window.crossOriginIsolated,
    shared_array_buffer: typeof SharedArrayBuffer !== 'undefined',
    logical_threads: navigator.hardwareConcurrency || 1,
    indexed_db: typeof indexedDB !== 'undefined',
    web_locks: !!navigator.locks, storage: api.storage,
    native_process: false, local_file_paths: false,
    model_service: false,
    durable_profile: !!window.isSecureContext && typeof indexedDB !== 'undefined' &&
      !!navigator.locks && window.CyberSandGoblinBootstrap?.isolated_memfs !== true,
    durable_profile_scope: 'Exclusive browser profile; success requires an acknowledged atomic IndexedDB transaction. Eviction protection is reported separately.',
    isolated_developer_scope: window.CyberSandGoblinBootstrap?.isolated_memfs === true
  });
  api.refreshStorage = async (requestPersistent = false) => {
    try {
      const manager = navigator.storage;
      if (manager) {
        const persisted = requestPersistent && manager.persist ? await manager.persist() : (manager.persisted ? await manager.persisted() : false);
        const estimate = manager.estimate ? await manager.estimate() : {};
        api.storage = {available: typeof indexedDB !== 'undefined', persisted: !!persisted, usage: estimate.usage ?? null, quota: estimate.quota ?? null};
      }
    } catch (error) { api.storage = {available: false, persisted: false, error: String(error)}; }
    if (api.storageChanged) api.storageChanged(api.capabilities());
  };
  api.cancelImport = () => {
    const request = api.pending;
    if (!request) return;
    api.pending = null; request.element.remove();
    api.failed('File selection cancelled.');
  };
  api.chooseFile = (accept, maximum) => {
    if (api.pending) return false;
    const element = document.createElement('input');
    element.type = 'file'; element.accept = accept; element.style.display = 'none';
    const request = {id: ++api.sequence, element}; api.pending = request;
    const finish = () => { if (api.pending !== request) return false; api.pending = null; element.remove(); return true; };
    element.addEventListener('cancel', () => { if (finish()) api.failed('File selection cancelled.'); });
    element.addEventListener('change', async () => {
      const file = element.files && element.files[0];
      if (!file) { if (finish()) api.failed('No file selected.'); return; }
      if (file.size > maximum) { if (finish()) api.failed('Selected file exceeds the ' + maximum + ' byte limit.'); return; }
      try {
        const bytes = await file.arrayBuffer();
        if (bytes.byteLength > maximum) throw new Error('Selected file exceeds the import limit.');
        if (finish()) api.imported(file.name, bytes);
      } catch (error) { if (finish()) api.failed('Could not read selected file: ' + String(error)); }
    });
    document.body.appendChild(element); element.click(); return true;
  };
  api.publish = (json) => { window.cybersand = JSON.parse(json); };
  window.CyberSandPlatform = api;
  api.refreshStorage();
})();
"""

var _bridge: JavaScriptObject
var _import_callback: JavaScriptObject
var _failure_callback: JavaScriptObject
var _storage_callback: JavaScriptObject
var _import_pending := false
var _capabilities: Dictionary = {}
var _observation_clock := ObservationClock.new()
var _sample_tick := -1
var _sample_tick_usec := 0
var _sample_generation := -1
var _sample_scene_id := -1
var _started_usec := 0
var _test_mode := false
var _first_runtime_usec := 0
var _input_window: Window
var _held_keys: Dictionary = {}
var _held_mouse_buttons: Dictionary = {}
var _focus_release_count := 0
var _focus_released_keys := 0
var _focus_released_buttons := 0
var _observed_scene_ref: WeakRef
var _observed_properties: Dictionary = {}
var _observed_properties_ready := false
var _property_cache_builds := 0
var _last_observation_phases: Dictionary = {}


static func ensure(tree: SceneTree) -> Node:
	if tree == null or not OS.has_feature("web"): return null
	var existing := tree.root.get_node_or_null("CyberWebPlatform")
	if existing != null: return existing
	if tree.has_meta("cybersand_web_platform_pending"):
		return tree.get_meta("cybersand_web_platform_pending")
	var platform := new()
	platform.name = "CyberWebPlatform"
	tree.set_meta("cybersand_web_platform_pending", platform)
	tree.root.add_child.call_deferred(platform)
	return platform


func _ready() -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	_started_usec = Time.get_ticks_usec()
	_observation_clock.start(_started_usec)
	_install_focus_input_tracking(get_tree().root)
	get_tree().remove_meta("cybersand_web_platform_pending")
	JavaScriptBridge.eval(BRIDGE_SCRIPT, true)
	_bridge = JavaScriptBridge.get_interface("CyberSandPlatform")
	_import_callback = JavaScriptBridge.create_callback(_on_import)
	_failure_callback = JavaScriptBridge.create_callback(_on_import_failure)
	_storage_callback = JavaScriptBridge.create_callback(_on_storage)
	_bridge.bind(_import_callback, _failure_callback, _storage_callback)
	_test_mode = bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_test') === '1'", true))
	_refresh_capabilities()
	_publish_snapshot()
	if _test_mode: _run_qualification_probes.call_deferred()


func _install_focus_input_tracking(window: Window) -> void:
	if _input_window == window: return
	_disconnect_focus_input_tracking()
	_input_window = window
	# Window emits this before push_input/GUI handling, so text fields and
	# consumed shortcuts cannot hide the actual presses from the adapter.
	window.window_input.connect(_observe_window_input)
	# Pinned Godot emits focus_exited after propagating FOCUS_OUT to scenes.
	window.focus_exited.connect(_on_window_focus_exited)


func _disconnect_focus_input_tracking() -> void:
	if is_instance_valid(_input_window):
		_input_window.window_input.disconnect(_observe_window_input)
		_input_window.focus_exited.disconnect(_on_window_focus_exited)
	_input_window = null
	_held_keys.clear()
	_held_mouse_buttons.clear()


func _exit_tree() -> void:
	_disconnect_focus_input_tracking()
	_clear_scene_property_cache()



func _clear_scene_property_cache() -> void:
	var previous: Variant = _observed_scene_ref.get_ref() if _observed_scene_ref != null else null
	if is_instance_valid(previous):
		previous.property_list_changed.disconnect(_invalidate_scene_properties)
		previous.script_changed.disconnect(_invalidate_scene_properties)
	_observed_scene_ref = null
	_observed_properties = {}
	_observed_properties_ready = false


func _invalidate_scene_properties() -> void:
	# Signals only mark stale. In particular script_changed is emitted before
	# its replacement script is initialized, so read the list next observation.
	_observed_properties_ready = false


func _scene_properties(scene: Node) -> Dictionary:
	if _observed_scene_ref == null or _observed_scene_ref.get_ref() != scene:
		_clear_scene_property_cache()
		_observed_scene_ref = weakref(scene)
		scene.property_list_changed.connect(_invalidate_scene_properties)
		scene.script_changed.connect(_invalidate_scene_properties)
	if not _observed_properties_ready:
		_observed_properties = {}
		for property: Dictionary in scene.get_property_list():
			_observed_properties[str(property.name)] = true
		_observed_properties.make_read_only()
		_observed_properties_ready = true
		_property_cache_builds += 1
	return _observed_properties




func _observe_window_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo: return
		var code: int = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if code == KEY_NONE: return
		var identity := Vector2i(code,key.location)
		if key.pressed:
			_held_keys[identity] = key.duplicate()
		else:
			_held_keys.erase(identity)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		# Wheel impulses do not own a held pointer gesture.
		if button.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,
			MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]: return
		if button.pressed:
			_held_mouse_buttons[button.button_index] = button.duplicate()
		else:
			_held_mouse_buttons.erase(button.button_index)


func _browser_owns_canvas_focus() -> bool:
	return _bridge != null and bool(_bridge.canvasOwnsFocus())


func _on_window_focus_exited() -> void:
	# Root Window.focus_exited also fires during embedded-popup registration.
	# Releasing its opening pointer here can remove that popup reentrantly.
	# The browser owns the focus truth; a Godot-only transfer keeps input.
	if _browser_owns_canvas_focus(): return
	# Web canvas blur does not run Godot's internal window-blur Input clear.
	# Input.release_pressed_events is not a script API. Recreate releases only
	# for actual observed presses through the supported public event API.
	Input.flush_buffered_events()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("cancel_playable_course_input"):
		# A key/mouse event may have been buffered before blur. Drain it, then
		# let its existing owner cancel gestures and leases before any releases.
		scene.cancel_playable_course_input()
	var keys := _held_keys.values()
	var buttons := _held_mouse_buttons.values()
	_held_keys.clear()
	_held_mouse_buttons.clear()
	_focus_release_count += 1
	for value in keys:
		var key := value as InputEventKey
		if not (Input.is_physical_key_pressed(key.physical_keycode)
			or Input.is_key_pressed(key.keycode) or Input.is_key_label_pressed(key.key_label)): continue
		key.pressed = false
		key.echo = false
		Input.parse_input_event(key)
		_focus_released_keys += 1
	for value in buttons:
		var button := value as InputEventMouseButton
		if not Input.is_mouse_button_pressed(button.button_index): continue
		button.pressed = false
		button.canceled = true
		button.double_click = false
		Input.parse_input_event(button)
		_focus_released_buttons += 1
	Input.flush_buffered_events()


func _run_qualification_probes() -> void:
	# Observing the real application must not silently construct extra Worlds.
	# CPU-heavy private qualification requires its own explicit opt-in query.
	if bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_native_test') === '1'",true)):
		var single: bool = bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_native_pacing') === 'single'",true))
		var result: Dictionary = await preload("res://scripts/web_native_probe.gd").run(get_tree(), 1 if single else 4)
		JavaScriptBridge.eval("window.cybersandNativeProbe=" + JSON.stringify(result), true)
		print("WEB_NATIVE_PUBLICATION ", JSON.stringify({"terminal":result.terminal,"ok":result.ok,"sequence":result.phase_trace.sequence}))
	if bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_residency_test') === '1'",true)):
		var residency: Dictionary = await preload("res://scripts/web_residency_probe.gd").new().run(get_tree())
		JavaScriptBridge.eval("window.cybersandResidencyProbe=" + JSON.stringify(residency),true)
	if bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_memory_test') === '1'",true)):
		var memory: Dictionary = await preload("res://scripts/web_memory_probe.gd").run(get_tree())
		JavaScriptBridge.eval("window.cybersandMemoryProbe=" + JSON.stringify(memory),true)
	if bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_material_corpus_test') === '1'",true)):
		var origin := get_tree().current_scene
		var cancelled := func() -> bool:
			return not is_instance_valid(origin) or get_tree().current_scene != origin
		var progress := func(value: Dictionary) -> void:
			JavaScriptBridge.eval("window.cybersandMaterialCorpusProgress="+JSON.stringify(value),true)
		var corpus: Dictionary = await preload("res://scripts/web_material_corpus.gd").run(get_tree(),progress,cancelled)
		JavaScriptBridge.eval("window.cybersandMaterialCorpus="+JSON.stringify(corpus),true)
	if bool(JavaScriptBridge.eval("new URL(location.href).searchParams.get('web_performance_test') === '1'",true)):
		# An explicit private benchmark starts while the launcher is idle. The
		# harness must wait for completion before activating Workbench; ordinary
		# sessions never construct these reference Worlds or collect raw samples.
		var origin := get_tree().current_scene
		JavaScriptBridge.eval("window.cybersandPerformanceRows=[];window.cybersandPerformanceProgress={sequence:0,status:'starting'}",true)
		var progress := func(value: Dictionary) -> void:
			JavaScriptBridge.eval("(() => {const p="+JSON.stringify(value)+";p.sequence=(window.cybersandPerformanceProgress?.sequence||0)+1;window.cybersandPerformanceProgress=p;if(p.row)window.cybersandPerformanceRows.push(p.row);})()",true)
		var cancelled := func() -> bool:
			return not is_instance_valid(origin) or get_tree().current_scene != origin
		var performance_result: Dictionary = await preload("res://scripts/web_performance_probe.gd").run(get_tree(),progress,cancelled)
		JavaScriptBridge.eval("window.cybersandPerformanceProbe="+JSON.stringify(performance_result),true)


func get_capabilities() -> Dictionary:
	if not OS.has_feature("web"):
		return {"web":false,"native_process":true,"local_file_paths":true,"durable_profile":true}
	_refresh_capabilities()
	return _capabilities.duplicate(true)


func _refresh_capabilities() -> void:
	if _bridge == null: return
	var decoded: Variant = JSON.parse_string(str(_bridge.capabilities()))
	if decoded is Dictionary:
		_capabilities = decoded
		_capabilities["userfs_persistent"] = OS.is_userfs_persistent()
		_capabilities["threads"] = OS.has_feature("threads")
		_capabilities["native_available"] = ClassDB.class_exists("CyberNativeCellWorld")
		_capabilities["rapier_available"] = CyberWebCapabilities.physics().ok
		_capabilities["rapier_probe"] = CyberWebCapabilities.physics()
		_capabilities["mechanical_structures"] = CyberWebCapabilities.physics().ok
		_capabilities["max_canvas_side"] = CyberWorkbenchCanvasLimits.maximum_side()
		_capabilities["max_canvas_cells"] = CyberWorkbenchCanvasLimits.WEB_CELLS
		_capabilities["simulation_ownership"] = "synchronous bounded browser callback"


func request_file_import(accept: String = ".json", max_bytes: int = 33554432) -> Error:
	if _bridge == null: return ERR_UNAVAILABLE
	if _import_pending: return ERR_BUSY
	if max_bytes < 1 or max_bytes > MAX_IMPORT_BYTES: return ERR_INVALID_PARAMETER
	_import_pending = true
	if not bool(_bridge.chooseFile(accept, max_bytes)):
		_import_pending = false
		return ERR_BUSY
	return OK


func cancel_file_import() -> void:
	if _bridge != null and _import_pending: _bridge.cancelImport()


func _on_import(arguments: Array) -> void:
	if not _import_pending: return
	_import_pending = false
	if arguments.size() != 2 or not JavaScriptBridge.is_js_buffer(arguments[1]):
		import_failed.emit("Browser returned an invalid file buffer.")
		return
	var data := JavaScriptBridge.js_buffer_to_packed_byte_array(arguments[1])
	if data.size() > MAX_IMPORT_BYTES:
		import_failed.emit("Selected file exceeds the browser import limit.")
		return
	file_imported.emit(str(arguments[0]).get_file(), data)


func _on_import_failure(arguments: Array) -> void:
	if not _import_pending: return
	_import_pending = false
	import_failed.emit(str(arguments[0]) if not arguments.is_empty() else "File import failed.")


func download_bytes(data: PackedByteArray, filename: String, mime: String = "application/octet-stream") -> Error:
	if not OS.has_feature("web"): return ERR_UNAVAILABLE
	if filename.is_empty() or filename != filename.get_file() or data.size() > MAX_IMPORT_BYTES:
		return ERR_INVALID_PARAMETER
	JavaScriptBridge.download_buffer(data, filename, mime)
	return OK


func flush_user_storage() -> Error:
	if not OS.has_feature("web"): return ERR_UNAVAILABLE
	# The engine queues IDBFS synchronization. This API has no completion callback;
	# callers must not turn this request into an acknowledged durable publication.
	JavaScriptBridge.force_fs_sync()
	storage_sync_requested.emit()
	return OK


func request_persistent_storage() -> Error:
	if _bridge == null: return ERR_UNAVAILABLE
	_bridge.refreshStorage(true)
	return OK


func _on_storage(arguments: Array) -> void:
	if arguments.is_empty(): return
	var decoded: Variant = JSON.parse_string(str(arguments[0]))
	if decoded is Dictionary:
		_capabilities = decoded
		storage_capabilities_changed.emit(get_capabilities())


func _process(delta: float) -> void:
	if _observation_clock.observe_callback(delta,Time.get_ticks_usec()):
		_publish_snapshot()


func _publish_snapshot() -> void:
	if _bridge == null: return
	var observed_usec := Time.get_ticks_usec()
	_observation_clock.begin_sample(observed_usec)
	var timing := _observation_clock.observation(observed_usec)
	var inspection_completed_usec := 0
	var collection_usec := 0
	var control_entries := 0
	var process_deltas: PackedFloat64Array = timing.process_delta_ms
	var wall_intervals: PackedFloat64Array = timing.wall_frame_intervals_ms
	timing.erase("process_delta_ms")
	timing.erase("wall_frame_intervals_ms")
	var state := {"schema":"cybersand-web-observation-v1", "web":true,
		"uptime_ms":(observed_usec-_started_usec)/1000.0,
		"engine":Engine.get_version_info().string, "capabilities":get_capabilities(),
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"physics_ticks_per_second":Engine.physics_ticks_per_second,
		"max_physics_steps_per_frame":Engine.max_physics_steps_per_frame,
		"fps":Engine.get_frames_per_second(), "process_frames":Engine.get_process_frames(),
		"godot_static_memory_bytes":OS.get_static_memory_usage(),
		# Keep the legacy array's meaning; new wall intervals are independently
		# named so a historical capped-delta series cannot be relabeled as FPS.
		"frame_intervals_ms":process_deltas, "frame_intervals_scope":"Engine _process(delta), potentially capped; not wall frame intervals",
		"wall_frame_intervals_ms":wall_intervals, "observation_clock":timing,
		"observation_phase_costs":_last_observation_phases,
		"test_mode":_test_mode}
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	state["viewport"] = [viewport_size.x, viewport_size.y]
	var scene := get_tree().current_scene
	if scene != null:
		state["scene"] = scene.scene_file_path
		state["feature"] = str(get_tree().get_meta("cybersand_feature", "launcher"))
		if _test_mode and scene.has_method("web_feature_observation"):
			state["launcher_feature"] = scene.call("web_feature_observation")
		if _test_mode:
			state["input_focus"] = {"window_focused":scene.get_window().has_focus(),
				"browser_canvas_focused":_browser_owns_canvas_focus(),
				"embedded_window_count":get_tree().root.get_embedded_subwindows().size(),
				"left_pressed":Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
				"right_pressed":Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
				"physical_wasd_pressed":Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) \
					or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D)}
		if scene.has_method("browser_presentation_observation"):
			state["presentation_route"] = scene.call("browser_presentation_observation")
		if scene.has_method("web_performance_observation"):
			state["host_costs"] = scene.call("web_performance_observation")
		var properties: Dictionary = _scene_properties(scene)
		for field: String in ["worker_start_error", "rapier_start_error", "last_uploaded_render_snapshot_serial", "last_uploaded_world_generation", "last_uploaded_revision", "glow_enabled", "vapour_trail_enabled", "material_presentation_quality", "physical_rig_id", "microscenario_error"]:
			if properties.has(field): state[field] = scene.get(field)
		if _test_mode and properties.has("pending_microscenario_apply"):
			var pending: Variant = scene.get("pending_microscenario_apply")
			state["microscenario_pending"] = not pending.is_empty() if pending is Dictionary else bool(pending)
		if properties.has("world_shader"):
			var material: Variant = scene.get("world_shader")
			if material is ShaderMaterial and material.shader != null:
				state["palette_shader"] = preload("res://scripts/palette_shader_selector.gd").provenance(material.shader)
		if properties.has("persistent_areas"):
			var persistent: Variant = scene.get("persistent_areas")
			if persistent != null:
				state["persistent_areas"] = persistent.status()
				if _test_mode:
					state["persistent_manifest"] = persistent.manifest.duplicate(true)
					state["persistent_storage"] = persistent._store.io_telemetry()
		if scene.scene_file_path == "res://goblin/goblin.tscn" and properties.has("controller"):
			var goblin: Variant = scene.get("controller")
			if goblin != null:
				state["goblin"] = {"state":goblin.state,"running":goblin.running,
					"attempted":goblin.attempted,"completed":goblin.completed,"error":goblin.last_error,
					"termination":goblin.transcript.get("summary",{}).get("termination",""),
					"summary":goblin.transcript.get("summary",{}),
					"launch":scene.get("launch")}
		if properties.has("simulation_worker"):
			var worker: Variant = scene.get("simulation_worker")
			if worker != null and worker.has_method("execution_owner_status"):
				state["owner_status"] = worker.execution_owner_status()
		if properties.has("world_extent"):
			var extent: Vector2i = scene.get("world_extent")
			state["extent"] = [extent.x, extent.y]
		if properties.has("paused"): state["main_paused"] = scene.get("paused")
		if properties.has("shared_workbench"):
			var bench: Variant = scene.get("shared_workbench")
			if bench != null:
				state["workbench"] = {"ready":not bench.applied.is_empty() and not bench.busy(),
					"message":bench.message,"paint_actions":bench.paint_editor.completed_actions if bench.paint_editor != null else 0,
					"brush_material":bench.paint_editor.material_id if bench.paint_editor != null else -1}
				if _test_mode and is_instance_valid(bench.breakable):
					state["gameplay"] = _gameplay_observation(scene,bench)
				if _test_mode and is_instance_valid(bench.engine_lab) and bench.engine_lab.has_method("capture_clock_status"):
					state["engine_capture"] = bench.engine_lab.capture_clock_status()
				if _test_mode and not bench._generated_active.is_empty():
					state["generated_map"] = preload("res://scripts/workbench_generated_map.gd").provenance(bench._generated_active)
				if _test_mode and bench.strata != null and bench.strata.has_method("web_observation"):
					state["strata"] = bench.strata.web_observation()
				if _test_mode and is_instance_valid(bench.architecture_lab) and bench.architecture_lab.visible:
					state["architecture"] = bench.architecture_lab.session.summary()
				if _test_mode and bench._materials_lab_panel != null and bench._materials_lab_panel.visible:
					var audition: Variant = bench._materials_lab_panel.audition_panel
					if audition != null and audition.has_method("web_observation"):
						state["material_audition"] = audition.web_observation()
		if properties.has("world_view"):
			var view: Variant = scene.get("world_view")
			if view is Control:
				var box: Rect2 = view.get_global_rect()
				state["world_view_rect"] = [box.position.x,box.position.y,box.size.x,box.size.y]
		if properties.has("latest_snapshot"):
			var snapshot: Variant = scene.get("latest_snapshot")
			if snapshot != null:
				if _first_runtime_usec == 0: _first_runtime_usec = Time.get_ticks_usec()
				state["first_runtime_ms"] = (_first_runtime_usec-_started_usec)/1000.0
				state["native"] = {"backend":snapshot.backend_name,"tick":snapshot.tick_index,
					"generation":snapshot.render_world_generation,"paused":snapshot.paused,
					"worker_capacity":snapshot.scheduler_thread_capacity_hint,
					"workers_requested":snapshot.native_worker_request,
					"tick_ms":snapshot.simulation_time_ms,"moves":snapshot.moves_last_tick,
					"worker_step_ms":snapshot.worker_step_time_ms,
					"snapshot_copy_ms":snapshot.snapshot_copy_time_ms,
					"render_exchange_ms":snapshot.render_exchange_time_ms,
					"hard_surface_packet_ms":snapshot.hard_surface_packet_time_ms,
					"scheduler_jobs":snapshot.scheduler_jobs_last_tick,
					"parallel_phases":snapshot.scheduler_parallel_phases_last_tick,
					"active_blocks":snapshot.active_blocks_last_tick,
					"scanned_cells":snapshot.scanned_last_tick,
					"worker_participation":snapshot.native_worker_participation,
					"failed":snapshot.simulation_failed,"error":snapshot.last_tick_error,
					"render_revision":snapshot.world_revision,
					"simulation_revision":snapshot.simulation_world_revision,
					"render_tick":snapshot.render_tick_index}
				if _test_mode:
					state["wave_flow"] = snapshot.lab_context.get("wave_flow",{}).duplicate(true)
					state["actors"] = {"prototypes":snapshot.actor_prototypes,"status":snapshot.actor_prototype_status,
						"player_representation":snapshot.player_representation,"player_body_id":snapshot.player_body_id,
						"body_states":snapshot.current_rigid_body_states,"body_publication":snapshot.consumed_rigid_body_publication}
					if properties.has("physical_actor_session"):
						var actor_session: Variant = scene.get("physical_actor_session")
						if is_instance_valid(actor_session):
							state.actors["physical_tick"] = actor_session.tick
							state.actors["accepted_commands"] = actor_session.accepted_commands
							state.actors["rejected_commands"] = actor_session.rejected_commands
							state.actors["last_error"] = actor_session.last_error
							state.actors["suspended"] = actor_session._suspended
							if properties.has("_physical_terrain_ready"):
								state.actors["terrain_ready"] = scene.get("_physical_terrain_ready")
							if properties.has("_actor_reset_receipt"):
								state.actors["actor_reset_receipt"] = scene.get("_actor_reset_receipt")
							if properties.has("rapier_bridge"):
								var rapier: Variant = scene.get("rapier_bridge")
								if is_instance_valid(rapier) and rapier.has_method("pending_hard_surface_chunks"):
									state.actors["pending_hard_surface_chunks"] = rapier.pending_hard_surface_chunks()
							if actor_session.bridge is WorkbenchPhysicsBridge:
								state.actors.merge(_workbench_actor_observation(actor_session,snapshot,scene))
				if _sample_scene_id == scene.get_instance_id() and _sample_generation == snapshot.render_world_generation \
						and snapshot.tick_index >= _sample_tick and _sample_tick_usec > 0:
					state.native["ticks_per_second"] = (snapshot.tick_index-_sample_tick)*1000000.0/maxi(1,observed_usec-_sample_tick_usec)
					state.native["tick_rate_wall_interval_ms"] = (observed_usec-_sample_tick_usec)/1000.0
				_sample_tick = snapshot.tick_index
				_sample_tick_usec = observed_usec
				_sample_generation = snapshot.render_world_generation
				_sample_scene_id = scene.get_instance_id()
		inspection_completed_usec = Time.get_ticks_usec()
		if _test_mode:
			var controls: Array = []
			var collection_started_usec := Time.get_ticks_usec()
			_collect_controls(scene, controls)
			collection_usec = Time.get_ticks_usec()-collection_started_usec
			control_entries = controls.size()
			state["controls"] = controls
	else:
		_clear_scene_property_cache()
		inspection_completed_usec = Time.get_ticks_usec()
	var serialization_started_usec := Time.get_ticks_usec()
	var serialized := JSON.stringify(state)
	var publication_started_usec := Time.get_ticks_usec()
	_bridge.publish(serialized)
	var publication_completed_usec := Time.get_ticks_usec()
	_last_observation_phases = {
		"schema":"cybersand-web-observation-phases-v1",
		"scope":"Previous completed observation elapsed sections. Control collection is test-mode only; these are not CPU utilization, physical input latency or GPU completion.",
		"inspection_ms":(inspection_completed_usec-observed_usec)/1000.0,
		"control_collection_ms":collection_usec/1000.0,
		"control_entries":control_entries,
		"serialization_ms":(publication_started_usec-serialization_started_usec)/1000.0,
		"bridge_publication_ms":(publication_completed_usec-publication_started_usec)/1000.0,
		"property_cache_builds":_property_cache_builds}
	_observation_clock.finish_sample(Time.get_ticks_usec())


static func _gameplay_observation(host: Node, bench: Control) -> Dictionary:
	# Read current player state without issuing a policy observation or
	# touching an active native World. Only the selected pilot is sampled.
	var gameplay := {"pilot":bench.pilot_id(),"breakable":bench.breakable.awake,
		"breakable_requested":bench.breakable.wanted,"mechanical":host.workbench_mechanical_active(),
		"deckwalker":bench.applied.has("deckwalker"),"paint_actions":bench.paint_editor.completed_actions}
	if bench.applied.is_empty(): return gameplay
	var view: Rect2 = control_root_rect(host.world_view,host.view_content_rect())
	var origin: Vector2 = host.camera_origin
	var size: Vector2i = host.current_view_size
	gameplay["camera"] = [origin.x,origin.y,size.x,size.y]
	gameplay["content"] = [view.position.x,view.position.y,view.size.x,view.size.y]
	var session: Node = host.physical_actor_session
	if not is_instance_valid(session) or bench.pilot_slot < 0: return gameplay
	var sample: Dictionary = session.workbench_input_view(bench.pilot_slot,false)
	var aim: Vector2 = sample.get("aim",Vector2.ZERO)
	gameplay["aim"] = [aim.x,aim.y]
	if sample.has("cable"):
		var line: Dictionary = sample.cable
		gameplay["cable"] = {"length":line.get("length",0),"tension":line.get("tension",0),
			"catch_distance":line.get("catch_distance",0),"event":line.get("event","")}
	var gear := {}
	for key: String in ["usable_id","usable_index","equipment_epoch","accepted_uses","last_result"]:
		if sample.get("equipment",{}).has(key): gear[key] = sample.equipment[key]
	gameplay["equipment"] = gear
	return gameplay


static func _workbench_actor_observation(session: Variant, snapshot: Variant, host: Node) -> Dictionary:
	# Modern Workbench publishes completed samples independently of the legacy
	# current_rigid_body_states array. Observe each boundary separately; never
	# request a new sample or issue an input lease to make a test progress.
	var bodies: Array = []
	for definition: Dictionary in session._definitions:
		if bodies.size() >= MAX_OBSERVED_ACTORS: break
		var observed: Dictionary = session.workbench_actor_state(int(definition.instance_id))
		if observed.is_empty(): continue
		var position: Vector2 = observed.position
		var velocity: Vector2 = observed.linear_velocity
		bodies.append({"instance_id":observed.instance_id,"model":observed.model,
			"position":[position.x,position.y],"linear_velocity":[velocity.x,velocity.y],
			"rotation":observed.rotation,"control_generation":observed.control_generation})
	var source: Dictionary = snapshot.lab_context.get("workbench_display",{})
	var display: Dictionary = {}
	for key: String in ["session","epoch","sample_tick","tick","revision","world_generation"]:
		if source.has(key): display[key] = source[key]
	var instances: Array = []
	for id: Variant in source.get("instances",{}):
		if instances.size() >= MAX_OBSERVED_ACTORS: break
		var row: Dictionary = source.instances[id]
		var pose: Transform2D = row.pose
		instances.append({"native_instance_id":id,"position":[pose.origin.x,pose.origin.y],
			"rotation":pose.get_rotation(),"sample":row.sample,"generation":row.generation})
	display["instances"] = instances
	var frame: Dictionary = host.workbench_presentation_frame
	var presentation: Dictionary = {}
	for key: String in ["policy","valid","world_generation","rapier_step","native_tick","material_revision","upload_serial","actor_authority"]:
		if frame.has(key): presentation[key] = frame[key]
	var presented: Array = []
	for slot: Variant in frame.get("poses",{}):
		if presented.size() >= MAX_OBSERVED_ACTORS: break
		var pose: Transform2D = frame.poses[slot]
		presented.append({"slot":slot,"position":[pose.origin.x,pose.origin.y],"rotation":pose.get_rotation(),
			"selected_step":frame.get("selected_steps",{}).get(slot,-1),
			"source":frame.get("sources",{}).get(slot,""),"reason":frame.get("reasons",{}).get(slot,"")})
	presentation["poses"] = presented
	return {"workbench_bodies":bodies,"workbench_sample_serial":session.bridge._serial,
		"workbench_completed_sample":snapshot.lab_context.get("workbench_completed_sample",-1),
		"workbench_display":display,"workbench_presentation":presentation,
		"body_states_scope":"Legacy rigid-body publication; use workbench_bodies/display/presentation for the modern Workbench"}


static func control_root_rect(control: Control, local: Rect2) -> Rect2:
	# Embedded Labs may deliberately compensate the root's stretch. A plain
	# Window.position + get_global_rect() mixes the two coordinate systems.
	# CanvasItem.get_screen_transform() also omits embedded Window stretch;
	# compose the viewport screen transform with the item canvas transform.
	var root_window: Window = control.get_tree().root
	var to_root: Transform2D = root_window.get_screen_transform().affine_inverse() \
		* control.get_viewport().get_screen_transform() * control.get_global_transform_with_canvas()
	return to_root * local


static func control_root_clip(control: Control) -> Rect2:
	var root_window: Window = control.get_tree().root
	var clipped := Rect2(Vector2.ZERO,root_window.get_visible_rect().size)
	if control is ItemList or control is TabBar:
		clipped = clipped.intersection(control_root_rect(control,Rect2(Vector2.ZERO,control.size)))
	var ancestor: Node = control.get_parent()
	while ancestor != null:
		if ancestor is Window:
			var mapping: Transform2D = root_window.get_screen_transform().affine_inverse() * ancestor.get_screen_transform()
			clipped = clipped.intersection(mapping * Rect2(Vector2.ZERO,ancestor.get_visible_rect().size))
			break # A subwindow is not clipped by its embedding Control ancestors.
		if ancestor is Control and (ancestor.clip_contents or ancestor is ScrollContainer):
			clipped = clipped.intersection(control_root_rect(ancestor,Rect2(Vector2.ZERO,ancestor.size)))
		ancestor = ancestor.get_parent()
	return clipped


static func control_root_scroll(control: Control) -> Rect2:
	if control is ItemList:
		return control_root_rect(control,Rect2(Vector2.ZERO,control.size))
	var ancestor: Node = control.get_parent()
	while ancestor != null and not ancestor is Window:
		if ancestor is ScrollContainer:
			return control_root_rect(ancestor,Rect2(Vector2.ZERO,ancestor.size))
		ancestor = ancestor.get_parent()
	return Rect2()


func _collect_controls(node: Node, result: Array) -> void:
	var geometry := ControlObservationGeometry.new(node.get_tree().root)
	_collect_controls_in_pass(node,result,geometry)


func _collect_controls_in_pass(node: Node, result: Array, geometry: ControlObservationGeometry) -> void:
	if result.size() >= 512: return
	if node is Window:
		if not node.visible: return
	if node is Control and not node.is_visible_in_tree(): return
	var first_entry: int = result.size()
	if node is ItemList:
		var list_transform: Transform2D = geometry.control_transform(node)
		var list_box: Rect2 = list_transform * Rect2(Vector2.ZERO,node.size)
		var list_path := str(node.get_path())
		var scroll_offset := Vector2(0,node.get_v_scroll_bar().value)
		var list_rect := [list_box.position.x,list_box.position.y,list_box.size.x,list_box.size.y]
		for index: int in mini(node.item_count,256):
			if result.size() >= 512: break
			# Godot 4.7 returns unscrolled content coordinates here.
			var item_box: Rect2 = node.get_item_rect(index)
			item_box.position -= scroll_offset
			item_box = list_transform * item_box
			result.append({"text":node.get_item_text(index),"path":list_path,"type":"Item",
				"disabled":node.is_item_disabled(index) or not node.is_item_selectable(index),"index":index,
				"selected":node.is_selected(index),"list_rect":list_rect,
				"rect":[item_box.position.x,item_box.position.y,item_box.size.x,item_box.size.y]})
	elif node is TabBar:
		var tab_transform: Transform2D = geometry.control_transform(node)
		var tab_path := str(node.get_path())
		for index: int in node.tab_count:
			if node.is_tab_hidden(index): continue
			var tab_box: Rect2 = tab_transform * node.get_tab_rect(index)
			result.append({"text":node.get_tab_title(index),"path":tab_path,"type":"Tab",
				"disabled":node.is_tab_disabled(index),"index":index,
				"rect":[tab_box.position.x,tab_box.position.y,tab_box.size.x,tab_box.size.y]})
	elif node is Label:
		var label_box: Rect2 = geometry.rect(node,Rect2(Vector2.ZERO,node.size))
		result.append({"text":node.text,"path":str(node.get_path()),"type":"Label","disabled":true,
			"rect":[label_box.position.x,label_box.position.y,label_box.size.x,label_box.size.y]})
	elif node is LineEdit:
		var edit_box: Rect2 = geometry.rect(node,Rect2(Vector2.ZERO,node.size))
		result.append({"text":node.text,"placeholder":node.placeholder_text,"path":str(node.get_path()),
			"type":"LineEdit","disabled":not node.editable,
			"rect":[edit_box.position.x,edit_box.position.y,edit_box.size.x,edit_box.size.y]})
	elif node is SpinBox:
		var spin_box: Rect2 = geometry.rect(node,Rect2(Vector2.ZERO,node.size))
		result.append({"text":str(node.name),"path":str(node.get_path()),"type":"SpinBox",
			"disabled":not node.editable,"value":node.value,"minimum":node.min_value,"maximum":node.max_value,
			"rect":[spin_box.position.x,spin_box.position.y,spin_box.size.x,spin_box.size.y]})
	elif node is BaseButton:
		var box: Rect2 = geometry.rect(node,Rect2(Vector2.ZERO,node.size))
		var entry := {"text":str(node.get("text")) if node is Button else str(node.name),
			"path":str(node.get_path()),"disabled":node.disabled,"pressed":node.button_pressed,
			"rect":[box.position.x,box.position.y,box.size.x,box.size.y]}
		if node is OptionButton:
			var options: Array[String] = []
			for index: int in node.item_count: options.append(node.get_item_text(index))
			entry["options"] = options
			entry["selected"] = node.selected
			# Material identity is a native ID, not the popup position. Keep the
			# legacy label array for other UI routes; attest actual popup roles only
			# for the explicitly marked native material picker.
			if node.has_meta(&"native_material_picker"):
				var option_rows: Array[Dictionary] = []
				var popup: PopupMenu = node.get_popup()
				for index: int in node.item_count:
					var separator: bool = popup.is_item_separator(index)
					var disabled: bool = node.is_item_disabled(index)
					option_rows.append({"index":index,"id":node.get_item_id(index),
						"separator":separator,"disabled":disabled,"selectable":not separator and not disabled})
				entry["option_rows"] = option_rows
				entry["selected_id"] = node.get_selected_id()
		result.append(entry)
	if node is Control and result.size() > first_entry:
		var clipped := geometry.clip(node)
		var scroll := geometry.scroll(node)
		for index: int in range(first_entry,result.size()):
			result[index]["clip_rect"] = [clipped.position.x,clipped.position.y,clipped.size.x,clipped.size.y]
			if scroll.has_area():
				result[index]["scroll_rect"] = [scroll.position.x,scroll.position.y,scroll.size.x,scroll.size.y]
	for child: Node in node.get_children(true): _collect_controls_in_pass(child,result,geometry)
