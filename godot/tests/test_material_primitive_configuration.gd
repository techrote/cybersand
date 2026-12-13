extends SceneTree

# Native configuration, custody and refusal only. This is not graphical evidence.
var failures: int = 0
var assertions: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, detail: String) -> bool:
	assertions += 1
	if not value:
		failures += 1
		push_error("MATERIAL_PRIMITIVE_CONFIGURATION: " + detail)
	return value

func _run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads", 1)
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_exists(&"CyberDemoBridge"), "source-matched native extension required"):
		_finish()
		return
	var ordinary: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(ordinary.has_method(&"get_material_primitives_configuration"), "new configuration readback required"):
		_finish()
		return
	var defaults: Dictionary = ordinary.get_material_primitives_configuration()
	check(defaults.ok and not defaults.sand_wetting_enabled and int(defaults.absorption_mechanisms) == 0
		and int(defaults.profile_count) == 0 and not defaults.absorption_state_owned, "ordinary constructor defaults remain off")
	check(ordinary.set_sand_wetting_enabled(false) and ordinary.set_absorption_mechanisms(0)
		and ordinary.set_behaviour_primitives_enabled(false), "explicit default setters accepted")
	var saved: PackedByteArray = bridge.export_level(ordinary)
	var physical: PackedByteArray = bridge.export_physical_state(ordinary)
	check(not saved.is_empty() and not physical.is_empty(), "ordinary save controls remain available")
	var invalid: Variant = ClassDB.class_call_static(&"CyberNativeCellWorld", &"create_material_primitives_world", false, true, 16, true)
	check(invalid == null, "invalid startup mask refused before construction")
	var world: Variant = ClassDB.class_call_static(&"CyberNativeCellWorld", &"create_material_primitives_world", false, true, 15, true)
	if not check(world != null, "explicit combined startup creates a native owner"):
		_finish()
		return
	_check_on(world, "startup")
	check(world.reset_demo_world(false), "demo reset retains experimental config")
	_check_on(world, "reset")
	check(world.diagnostic_reset({"workers": 2, "extent": Vector2i(64, 64)}), "diagnostic reset retains bounded multiworker profiles")
	_check_on(world, "diagnostic reset")
	# Ordered constructors use the profile's initial state, before native ticks.
	check(bridge.build_world(world, PackedInt32Array([30, 50, 1, 1, 29, 30, 51, 6, 1, 1,
		32, 50, 1, 1, 15, 33, 50, 1, 1, 2])), "native constructor retains opt-in profile set")
	_check_on(world, "rectangle constructor")
	var before: String = world.get_physical_state_hash()
	var revision: int = world.get_revision()
	check(not world.set_behaviour_primitives_enabled(false), "occupied profile removal explicitly refused")
	check(not world.set_absorption_mechanisms(-1) and not world.set_absorption_mechanisms(16), "invalid masks refused")
	check(world.get_physical_state_hash() == before and world.get_revision() == revision, "refusals preserve native identity and revision")
	check(bridge.export_level(world).is_empty() and not str(bridge.get_last_error()).is_empty(), "CYSD1 refuses unrepresented compact state/config")
	check(bridge.export_physical_state(world).is_empty() and not str(bridge.get_last_error()).is_empty(), "CYPS refuses unrepresented experimental config")
	check(not bridge.import_level(world, saved) and not bridge.import_physical_state(world, physical), "ordinary saves cannot silently replace configured native owner")
	check(world.get_physical_state_hash() == before and world.get_revision() == revision, "save/import refusals preserve installed state")
	check(world.set_sand_wetting_enabled(false), "wet state can be disabled without resetting profiles")
	var paused: Dictionary = world.get_material_primitives_configuration()
	check(not paused.sand_wetting_enabled and paused.absorption_state_owned and int(paused.profile_count) == 7,
		"disabled wet state retains its owner and independent profiles")
	check(bridge.export_level(world).is_empty(), "disabled experimental history remains outside CYSD1")
	check(world.diagnostic_reset({"workers": 1, "extent": Vector2i(64, 64)}), "empty diagnostic owner created with retained config")
	check(world.set_behaviour_primitives_enabled(false), "empty-world profile removal succeeds")
	check(int(world.get_material_primitives_configuration().profile_count) == 0, "profile removal has native readback")
	_finish()

func _check_on(world: Variant, label: String) -> void:
	var actual: Dictionary = world.get_material_primitives_configuration()
	check(actual.ok and actual.sand_wetting_enabled and int(actual.absorption_mechanisms) == 15
		and actual.behaviour_primitives_enabled and int(actual.profile_count) == 7
		and not actual.physical_continuation_supported and actual.profile_set == "portfolio-evaluation-v1", label + " actual native configuration")

func _finish() -> void:
	print("MATERIAL_PRIMITIVE_CONFIGURATION: %d assertions; %d failures" % [assertions, failures])
	if failures == 0:
		print("PASS: material primitive configuration (default/off-on/transactional/reset)")
	quit(1 if failures else 0)
