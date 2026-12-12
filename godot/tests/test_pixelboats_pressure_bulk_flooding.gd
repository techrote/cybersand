extends "res://tests/test_pixelboats_marine_flooding.gd"

var last_hydro: Dictionary={}

func _step() -> void:
	super._step()
	var completed: Dictionary=world.workbench_coupling_results()
	if bool(completed.get("valid",false)) and not completed.get("rows",[]).is_empty():
		last_hydro=completed.rows[0].get("hydromechanics",{}).duplicate(true)

func fixture(pressure: bool) -> bool:
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var options: Dictionary={"extent":Vector2i(256,128),"workers":1,"wave_flow":false,"pressure_bulk_transport":true,"wave_substeps":2,"workbench":true,"telemetry":false}
	if pressure:
		var bridge: Object=ClassDB.instantiate(&"CyberDemoBridge")
		var policy: PackedInt32Array=bridge.default_liquid_policy()
		policy[21]=3
		policy[22]=2
		options.liquid_policy=policy
	if not bool(world.diagnostic_reset(options)): return false
	world.diagnostic_fill_rect(Vector2i(0,127),Vector2i(256,1),58,0)
	world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(255,0),Vector2i(1,127),58,0)
	world.diagnostic_fill_rect(Vector2i(1,48),Vector2i(254,79),3,0)
	center=Vector2(128,55)
	serial=0
	flood=marine_defaults()
	initial_quantity=_quantity()
	return _sample(flood)


func _initialize() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_expect(false,"PF bulk source-matched native runtime required")
	else:
		law_witness(true)
		# This diagnostic B2 construction has ballistics disabled and retains
		# CYPS2/hash2. Prepared ballistic voyages separately use CYPS4/hash4.
		_expect(world.get_physical_state_hash_version()==2 and world.get_physical_state_format_version()==2,
			"PF bulk diagnostic construction retains admitted CYPS2/hash2 identity")
		var receipt: Dictionary=world.get_liquid_solver_policy()
		_expect(receipt.get("effective_water_solver","")=="pressure_bulk_b2_maritime_v1","native admission identifies actual B2 law")
		# The inherited refusal population deliberately invalidates the current
		# command at the end; inspect the last completed observation instead.
		_expect(last_hydro.get("water_solver","")=="pressure_bulk_b2_maritime_v1","native hydro consumes actual B2 adapter")
		for record: Dictionary in records: record.solver="pressure_bulk_b2_maritime_v1"
	print("PIXELBOATS_PRESSURE_BULK_FLOODING_METRICS ",var_to_str(records))
	print("PIXELBOATS_PRESSURE_BULK_FLOODING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
