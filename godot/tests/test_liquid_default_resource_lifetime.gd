extends SceneTree

# Loading and releasing this graph reproduced post-footer failures without
# creating a World, worker, scene, body or test instance. The process exit is
# part of the regression; its footer alone does not establish success.
var assertions: int = 0
var failures: int = 0

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("LIQUID_DEFAULT_RESOURCE_LIFETIME: " + message)

func _initialize() -> void:
	var fixture: GDScript = load("res://tests/test_liquid_desktop_default_host.gd")
	expect(fixture != null and fixture.can_instantiate(), "original host fixture loads without instantiation")
	if fixture != null:
		var dependencies: Dictionary = fixture.get_script_constant_map()
		var expected: Dictionary = {
			"Watchdogs": "res://tests/support/ci_execution_policy.gd",
			"Prepared": "res://scripts/prepared_reference_body_session.gd",
			"Coupling": "res://scripts/rigid_body_coupling.gd",
			"HeldOwner": "res://tests/fixtures/lcb/desktop_default_held_owner.gd",
			"TerrainRefusal": "res://tests/fixtures/lcb/desktop_default_terrain_refusal.gd",
			"EquipmentRefusal": "res://tests/fixtures/lcb/desktop_default_equipment_refusal.gd",
			"PlayObserver": "res://tests/fixtures/lcb/desktop_default_play_observer.gd",
			"FinalCommitBarrier": "res://tests/fixtures/lcb/desktop_default_commit_barrier.gd",
		}
		for name: String in expected:
			var dependency: GDScript = dependencies.get(name)
			expect(dependency != null and dependency.resource_path == expected[name]
				and dependency.can_instantiate(), "retained required dependency " + name)
		var observer: GDScript = dependencies.get("PlayObserver")
		var refusal: GDScript = dependencies.get("EquipmentRefusal")
		var worker: GDScript = observer.get_base_script() if observer != null else null
		expect(worker != null and worker.resource_path == "res://scripts/simulation_worker.gd",
			"observer retains its real worker base")
		expect(worker != null and refusal != null
			and worker.get_script_constant_map().get("UsableSession") == refusal.get_base_script(),
			"both branches retain the same usable-session dependency")
		dependencies.clear()
	fixture = null
	print("LIQUID_DEFAULT_RESOURCE_LIFETIME: %d assertions; %d failures" % [assertions, failures])
	quit(0 if failures == 0 else 1)
