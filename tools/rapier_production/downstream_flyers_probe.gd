extends "res://qualification/donor_flight_selected.gd"

# Existing donor force/atmosphere/CCD assertions, using the selected host's
# single manual step. Full native AircraftRig population admission is separate.
func run() -> void:
	await test_force_and_torque()
	await test_gravity_controls()
	await test_model_comparison_and_glide()
	await test_thermal_and_airbrake()
	await test_spatial_surface_forces()
	await test_glide_attitude_assistance()
	await test_rotational_drag_dissipation()
	await test_thin_wall_ccd()
	await test_sustained_flight()
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(),
		"every flight fixture retires the selected host lease")
	print("RAPIER_DOWNSTREAM_CONSUMER ", JSON.stringify(json_value({"consumer":"pixelflyers",
		"owned":"--rapier-production-owned" in OS.get_cmdline_user_args(),
		"ok":failures.is_empty(), "checks":assertions, "failures":failures, "cases":cases,
		"semantic_ticks":selected_total_steps,
		"native_aircraft_class_present":ClassDB.class_exists(&"CyberAircraftStructure"),
		"scope":"exact donor force, atmosphere, flight and thin-wall assertions; current host bridge; no native aircraft material/payload or graphical qualification"})))
	quit(0 if failures.is_empty() else 1)
