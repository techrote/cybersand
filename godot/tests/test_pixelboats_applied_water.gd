extends SceneTree

# Readback admission only. This does not simulate Water or qualify a vessel;
# the ordinary Workbench fixture separately exercises retained solver Apply.
const Config = preload("res://scripts/pixelboats_config.gd")
const WATER := 3
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("PIXELBOATS_APPLIED_WATER: "+label)

func receipt(family: String, wave: bool, bulk: bool = false) -> Dictionary:
	return {"wave_flow":{"enabled":wave,"healthy":true,"session_generation":7,
		"construction_options":{"pressure_bulk_transport":bulk}},
		"liquid_solver_policy":{"session_generation":7,"assignments":[
			{"material":WATER,"applied_family":family,"applied_variant":"reference"}]},
		"water_driver":{"session_generation":7,"world_generation":21}}

func _initialize() -> void:
	for row: Array in [["freemass_v1",true,false,"wave"],["freemass_v1",false,false,"current"],
			["inertial_cellular_v1",false,false,"inertial"],["pressure_flow_v1",false,false,"pressure"],
			["pressure_flow_v1",false,true,"pressure_bulk"]]:
		var actual := receipt(row[0],row[1],row[2])
		var unchanged := actual.duplicate(true)
		check(Config.applied_solver(actual,WATER,21) == row[3],"accepted native law "+str(row[3]))
		check(actual == unchanged,"readback never changes native settings or saved receipts")
		check(Config.applied_solver(actual,WATER,22).is_empty(),"retired worker generation cannot relabel a voyage")
	var switched := receipt("pressure_flow_v1",false,true)
	switched.wave_flow.construction_options = {"workbench_pressure_bulk":true}
	check(Config.applied_solver(switched,WATER,21) == "pressure_bulk","historical native bulk receipt remains readable")
	switched.wave_flow.construction_options.pressure_bulk_transport = false
	check(Config.applied_solver(switched,WATER,21).is_empty(),"conflicting actual bulk aliases are not guessed")
	switched.wave_flow.construction_options.clear()
	check(Config.applied_solver(switched,WATER,21).is_empty(),"missing bulk readback cannot identify a pressure profile")
	for section: String in ["wave_flow","liquid_solver_policy","water_driver"]:
		var stale := receipt("freemass_v1",true)
		stale[section].session_generation = 6
		check(Config.applied_solver(stale,WATER,21).is_empty(),"mixed native generations refused: "+section)
	var unhealthy := receipt("freemass_v1",true)
	unhealthy.wave_flow.healthy = false
	check(Config.applied_solver(unhealthy,WATER,21).is_empty(),"failed native World cannot relabel an applied solver")
	check(Config.applied_solver(receipt("pressure_flow_v1",true),WATER,21).is_empty(),"inconsistent Wave and Water-family receipts refused")
	check(Config.applied_solver(receipt("freemass_v1",true),WATER+1,21).is_empty(),"another material cannot identify Water")
	check(Config.applied_solver({},WATER,21).is_empty(),"missing initial snapshot waits for acknowledgement")
	print("PIXELBOATS_APPLIED_WATER ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures == 0 else 1)
