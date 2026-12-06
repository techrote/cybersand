extends "res://tests/test_pixelboats_large_world_display.gd"

# Temporary comparative authoring wrapper around the complete existing actual
# graphical consumer. No production path, deadline or physics criterion changes.
var requested_population := 1
var initial_water_quantity := -1
var initial_body_positions: Dictionary = {}

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/pubpres_wave_column_probe",true)
	super._initialize()

func quantity() -> int:
	var result := int(host.latest_snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in host.latest_snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		result += int(row.get("flooding",{}).get("quantity",0))
	return result

func paint_far_edge() -> bool:
	requested_population = int(OS.get_environment("CYBERSAND_PIXELBOATS_SCALING_POPULATION"))
	if not check(requested_population in [1,4,9],"explicit complete-vessel population"): return false
	var solver := OS.get_environment("CYBERSAND_PIXELBOATS_SCALING_SOLVER")
	if solver.is_empty(): solver="wave"
	if not check(solver in ["wave","pressure","pressure_bulk"],"explicit admitted Water consumer"): return false
	if solver!="wave":
		var settings: Dictionary=Config.defaults("long_coast")
		settings.solver=solver
		settings.enabled=false
		if not check(ui.pixelboats.load_scene("long_coast",settings,Vector2i(WIDTH,HEIGHT),&"pixelboat_motor"),"ordinary principal pressure selection"): return false
		if not await until(installed,"pressure consumer acknowledged",180000): return false
	var candidate: Dictionary = ui.applied.duplicate(true)
	var original: Dictionary = candidate.actors[0].duplicate(true)
	candidate.actors=[]
	for index: int in requested_population:
		var authored: Dictionary = original.duplicate(true)
		authored.id=index+1
		authored.spawn=[float(original.spawn[0])+256.0*index,float(original.spawn[1])]
		if index>0: authored.control.source="passive"
		candidate.actors.append(authored)
	var usage: Dictionary=Catalog.resource_usage(candidate.actors)
	candidate.sandbox_capacity={"version":1,"logical_limit":maxi(8,requested_population),
		"body_limit":maxi(64,int(usage.bodies)),"proxy_limit":maxi(64,int(usage.proxies))}
	candidate.next_id=requested_population+1
	candidate.selected=1
	if not check(ui.apply(candidate),"ordinary authored complete-vessel roster admitted / "+str(ui.message)): return false
	if not await until(installed,"complete-vessel roster acknowledged",180000): return false
	if not check(counts()=={"bodies":5*requested_population,"joints":8*requested_population,"actors":requested_population},"actual five-body eight-joint complete vessels"): return false
	initial_water_quantity=quantity()
	for body: RigidBody2D in host.physical_actor_session.bodies():
		initial_body_positions[body.get_instance_id()]=body.global_position
	return await super.paint_far_edge()

func finish() -> void:
	if host!=null and host.latest_snapshot!=null and host.physical_actor_session!=null:
		performance["population"]=requested_population
		performance["water_solver"]="wave"
		performance["initial_x_spacing_cells"]=256.0
		performance["authored_capacity"]=ui.applied.get("sandbox_capacity",{}).duplicate(true)
		performance["native_sha256"]=FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")
		performance["population_scope"]="homogeneous complete Motor vessels; original human pilot plus passive floating assemblies"
		performance["initial_water_quantity"]=initial_water_quantity
		performance["final_water_quantity"]=quantity()
		performance["wrapper_sha256"]=FileAccess.get_sha256("/tmp/pixelboats-maritime-population-scaling-v2.gd")
		var movement: Array[float]=[]
		for body: RigidBody2D in host.physical_actor_session.bodies():
			check(body.global_position.is_finite() and body.linear_velocity.is_finite(),"finite actual population body")
			if initial_body_positions.has(body.get_instance_id()): movement.append(body.global_position.distance_to(initial_body_positions[body.get_instance_id()]))
		performance["body_motion_cells"]=movement
		if initial_water_quantity>=0: check(quantity()==initial_water_quantity,"all-owner Water conserved across population observation")
	await super.finish()
