extends "res://qualification/donor_tracks_selected.gd"

# These are unchanged methods from the exact #860 donor fixture. Its two
# bridge constructor constants select the current production/compatibility
# adapter. Native feature APIs are deliberately outside this mechanical scope.
func _run() -> void:
	await _mobility("sampled")
	await _mobility("suspended_wheels")
	await _mass_and_lifecycle()
	await _coupling_geometry()
	await _drivetrain_budget()
	await _dynamic_support_reaction()
	await _centipede("raycast_virtual")
	await _linked_track_lab()
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(),
		"every donor fixture retires the selected host lease")
	print("RAPIER_DOWNSTREAM_CONSUMER ", JSON.stringify({"consumer":"pixeltanks",
		"owned":"--rapier-production-owned" in OS.get_cmdline_user_args(),
		"ok":failures.is_empty(), "checks":checks, "failures":failures,
		"semantic_ticks":total_ticks, "cases":rows,
		"scope":"exact donor mechanical methods and assertions; current host bridge; no donor native terrain, cargo, hydromechanics or soil admission"}))
	quit(0 if failures.is_empty() else 1)
