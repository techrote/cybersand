extends SceneTree

# Force-only route calibration for the integrated host witnesses. This uses
# actual AircraftRig/native structure/Rapier and exact environment atmosphere.
# Terrain clearance below is only a conservative authored-rectangle check;
# actual World/collision/rendering qualification belongs to the host suite.
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const DT := 1.0/60.0
var owner: Node2D
var checks := 0
var failures: Array[String] = []
var cases: Array = []

func _initialize() -> void: run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error("PIXELFLYERS_FLIGHT_ROUTE: "+message)

func observe(body: RigidBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position":pose.origin,"angle":pose.get_rotation(),
		"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}

func route(config: Dictionary) -> Dictionary:
	var scene := Environments.build(str(config.environment))
	var state := Aircraft.initial_state(str(config.aircraft))
	state.atmosphere = scene.atmosphere.duplicate(true)
	state.trim = float(config.trim)
	state.assistance = str(config.assistance)
	if config.has("max_thrust"): state.flight.max_thrust = float(config.max_thrust)
	var origin: Vector2 = scene.spawn
	if config.has("initial_y"): origin.y = float(config.initial_y)
	var rig := Rig.new()
	owner.add_child(rig)
	check(rig.configure(Aircraft.definition(str(config.aircraft),state),origin)==OK,"route configures actual aircraft: "+str(config.id))
	if not rig.configured:
		rig.free()
		return {"id":config.id,"error":"configuration"}
	var body: RigidBody2D = rig.bodies()[0]
	var current := observe(body)
	var minimum_y: float = origin.y
	var maximum_y: float = origin.y
	var peak_speed := 0.0
	var minimum_density := 4.0
	var maximum_density := 0.0
	var bbox_intersections := 0
	var trace: Array = []
	var steps := 0
	var started := Time.get_ticks_usec()
	for tick: int in range(6000):
		rig.advance({"pixelflyers":{"thrust":1.0}},DT,true)
		check(str(rig.fault).is_empty(),"route force admission")
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",owner.get_world_2d().space,DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",owner.get_world_2d().space)
		rig.complete_step()
		current = observe(body)
		steps = tick+1
		check(Vector2(current.position).is_finite() and Vector2(current.velocity).is_finite()
			and is_finite(float(current.angle)),"finite force-driven route")
		minimum_y = minf(minimum_y,Vector2(current.position).y)
		maximum_y = maxf(maximum_y,Vector2(current.position).y)
		peak_speed = maxf(peak_speed,Vector2(current.velocity).length())
		minimum_density = minf(minimum_density,float(rig._air_sample.density))
		maximum_density = maxf(maximum_density,float(rig._air_sample.density))
		# Every semantic step, not just the retained trace samples. Hull orientation
		# stays level in these controls; the 48x24 box encloses all native cells.
		for edit: Array in scene.edits:
			if int(edit[4])!=Environments.WALL: continue
			if Rect2(float(edit[0])-24.0,float(edit[1])-12.0,float(edit[2])+48.0,float(edit[3])+24.0).has_point(current.position):
				bbox_intersections += 1
		if tick%60==59:
			trace.append({"tick":tick+1,"state":current.duplicate(true),"density":rig._air_sample.density,
				"wind":rig._air_sample.wind,"thrust":rig._flight_forces.thrust,"lift":rig._flight_forces.lift,
				"assistance_force":rig._flight_forces.assistance_force})
		if str(config.environment)=="skyline" and Vector2(current.position).x>=7900.0: break
		if str(config.environment)=="stratos" and Vector2(current.position).y<=200.0: break
		if Vector2(current.position).y<0.0 or Vector2(current.position).y>float(scene.extent.y): break
	check(steps<6000,"route reaches destination before semantic budget")
	check(bbox_intersections==0,"route clears authored Wall bounding boxes; actual contact is separately qualified")
	check(minimum_y>=float(config.minimum_y) and maximum_y<=float(config.maximum_y),"route stays inside declared vertical corridor")
	check(peak_speed<float(config.maximum_speed),"route remains inside native sweep/CCD speed envelope")
	if str(config.environment)=="skyline":
		check(Vector2(current.position).x>=7900.0,"horizontal route crosses more than seven thousand authored cells")
	else:
		check(origin.y-Vector2(current.position).y>1490.0,"vertical route crosses more than fourteen hundred authored cells")
		check(maximum_density-minimum_density>0.25,"vertical route samples materially different effective air density")
	var result := {"id":config.id,"configuration":config,"initial_position":origin,"steps":steps,
		"semantic_seconds":steps*DT,"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"end":current,"minimum_y":minimum_y,"maximum_y":maximum_y,"peak_speed":peak_speed,
		"density_range":[minimum_density,maximum_density],"authored_wall_bbox_intersections":bbox_intersections,"trace":trace,
		"production_flight_configuration":state.flight,"atmosphere_configuration":state.atmosphere}
	rig.free()
	return result

func json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [float(value.x),float(value.y)]
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(json_value(item))
		return result
	return value

func run() -> void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Actual native aircraft geometry and pinned Rapier required")
		quit(2)
		return
	owner = Node2D.new()
	root.add_child(owner)
	PhysicsServer2D.space_set_active(owner.get_world_2d().space,false)
	for config: Dictionary in [
		{"id":"skyline_reduced_thrust","environment":"skyline","aircraft":"pxf_kestrel","max_thrust":210.0,"trim":0.2,"assistance":"manual","minimum_y":150.0,"maximum_y":610.0,"maximum_speed":300.0},
		{"id":"skyline_high_speed","environment":"skyline","aircraft":"pxf_kestrel","initial_y":280.0,"trim":0.74,"assistance":"altitude","minimum_y":230.0,"maximum_y":290.0,"maximum_speed":1000.0},
		{"id":"stratos_vertical","environment":"stratos","aircraft":"pxf_helix","trim":0.0,"assistance":"attitude","minimum_y":180.0,"maximum_y":1710.0,"maximum_speed":650.0}]:
		cases.append(route(config))
		await process_frame
	owner.free()
	var report := {"suite":"pixelflyers_force_only_route_calibration","engine":Engine.get_version_info().string,
		"checks":checks,"failures":failures,"passed":failures.is_empty(),"cases":cases,
		"scope":"actual AircraftRig, native aircraft geometry and Rapier with exact authored atmosphere; no native terrain/material contact, rendering, or large-world allocation",
		"sources":{}}
	for path: String in ["res://scripts/pixelflyers/aircraft_rig.gd","res://scripts/pixelflyers/catalogue.gd",
		"res://authoring/pixelflyers/catalogue.json","res://scripts/pixelflyers/environments.gd",
		"res://scripts/pixelflyers/flight_model.gd","res://scripts/pixelflyers/atmosphere.gd"]:
		report.sources[path] = FileAccess.get_sha256(path)
	report = json_value(report)
	var path := OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(report,"\t"))
	print("PIXELFLYERS_FLIGHT_ROUTE_REPORT="+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
