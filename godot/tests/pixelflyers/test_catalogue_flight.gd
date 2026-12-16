extends SceneTree

const Catalog = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const DT: float = 1.0 / 60.0
var failures: Array[String] = []
var assertions: int = 0
var cases: Array = []
var owner: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error("PIXELFLYERS_CATALOGUE: " + message)

func observe(body: RigidBody2D) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": transform.origin, "angle": transform.get_rotation(),
		"velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": body.mass, "inertia": body.inertia, "center_of_mass": body.center_of_mass}

func run_case(id: String, powered: bool, throttle: float = 0.5) -> Dictionary:
	var state: Dictionary = Catalog.initial_state(id)
	var definition: Dictionary = Catalog.definition(id,state)
	check(not definition.is_empty(), id + " complete physical definition")
	if definition.is_empty(): return {"id":id,"error":"definition"}
	check(definition.limitations is Array and not definition.limitations.is_empty(),id+" limitations match Workbench catalogue value contract")
	var part: Dictionary = definition.parts[0]
	var structure = Structure.new()
	check(structure.restore(state.structure).accepted, id + " native material state restores")
	var body := RigidBody2D.new()
	body.mass = float(part.mass)
	body.inertia = float(part.inertia)
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = part.center_of_mass
	body.position = Vector2(100,100)
	body.gravity_scale = 156.0 / 980.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	for rectangle: Dictionary in part.collision_rects:
		var shape := RectangleShape2D.new()
		shape.size = rectangle.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rectangle.center
		body.add_child(collider)
	owner.add_child(body)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(definition.initial_speed,0))
	var model = Flight.new()
	check(model.configure(state.flight), id + " authored flight profile")
	var controls: Dictionary = {"thrust": throttle if powered else 0.0, "glide": not powered or bool(state.glide)}
	if Catalog.record(id).geometry == "hover":
		controls.thrust = minf(1.0,float(part.mass)*156.0/float(state.flight.max_thrust)) if powered else 0.0
	var air: Dictionary = {"valid":true,"density":1.0,"wind":Vector2.ZERO}
	var current: Dictionary = observe(body)
	var initial: Dictionary = current.duplicate(true)
	var peak_speed: float = Vector2(current.velocity).length()
	var peak_omega: float = 0.0
	var peak_displacement_y: float = 0.0
	var trace: Array = []
	var forces: Dictionary = {}
	for tick: int in range(1200):
		forces = model.advance(current,controls,air,DT,structure.mechanical_state())
		check(forces.valid, id + " valid force sample")
		PhysicsServer2D.body_set_constant_force(body.get_rid(),forces.total_force)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(),forces.total_torque)
		ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_step",owner.get_world_2d().space,DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_flush_queries",owner.get_world_2d().space)
		PhysicsServer2D.body_set_constant_force(body.get_rid(),Vector2.ZERO)
		PhysicsServer2D.body_set_constant_torque(body.get_rid(),0.0)
		current = observe(body)
		check(Vector2(current.position).is_finite() and Vector2(current.velocity).is_finite() and is_finite(float(current.angle)),id+" finite actual flight")
		peak_speed=maxf(peak_speed,Vector2(current.velocity).length())
		peak_omega=maxf(peak_omega,absf(float(current.angular_velocity)))
		peak_displacement_y=maxf(peak_displacement_y,absf(Vector2(current.position).y-100.0))
		if tick%120==119: trace.append({"tick":tick+1,"state":current.duplicate(true),"lift":forces.lift,"drag":forces.drag})
	check(peak_speed < 1200.0 and peak_omega < 12.0,id+" bounded actual catalogue motion")
	if Catalog.record(id).geometry == "hover" and powered:
		check(peak_displacement_y<220.0 and Vector2(current.velocity).length()<12.0,id+" sustained manual-throttle hover")
	elif not powered and Catalog.record(id).geometry != "hover":
		check(Vector2(current.position).x > 1000.0 and Vector2(current.velocity).x > 20.0,id+" meaningful forward unpowered glide")
		check(Vector2(current.position).y < 2500.0,id+" unpowered flight retains useful aerodynamic support")
	if powered and Catalog.record(id).geometry not in ["hover", "glider"]:
		check(Vector2(current.position).x > 1500.0 and absf(float(current.angle)) < 1.2,id+" straight thrust retains useful forward flight")
		check(peak_omega < 2.0,id+" nominal propulsion does not induce uncontrolled pitching")
	var result: Dictionary = {"id":id,"powered":powered,"steps":1200,"semantic_seconds":20.0,
		"initial":initial,"end":current,"peak_speed":peak_speed,"peak_omega":peak_omega,
		"peak_vertical_displacement":peak_displacement_y,"trace":trace,"controls":controls,
		"model":state.flight.model,"collider_count":body.get_child_count(),"last_lift":forces.lift}
	body.free()
	return result

func json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i:
		return [float(value.x),float(value.y)]
	if value is Dictionary:
		var output: Dictionary={}
		for key: Variant in value: output[str(key)]=json_value(value[key])
		return output
	if value is Array:
		var output: Array=[]
		for item: Variant in value: output.append(json_value(item))
		return output
	return value

func run() -> void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Source-matched native structure and Rapier2D required")
		quit(2)
		return
	owner=Node2D.new()
	root.add_child(owner)
	PhysicsServer2D.space_set_active(owner.get_world_2d().space,false)
	var started: int=Time.get_ticks_usec()
	check(Catalog.ids().size()==10,"ten mechanically configured archetypes")
	var malformed: Dictionary=Catalog.record("pxf_wisp")
	malformed.mass=NAN
	check(not Catalog.valid_record(malformed),"nonfinite authored mass refused")
	malformed=Catalog.record("pxf_wisp")
	malformed.payload=true
	check(not Catalog.valid_record(malformed),"Boolean payload capacity refused")
	malformed=Catalog.record("pxf_wisp")
	malformed.id="../../outside"
	check(not Catalog.valid_record(malformed),"invalid aircraft identifier refused")
	malformed=Catalog.record("pxf_pelican")
	check(Catalog.valid_record(malformed) and malformed.has("hydromechanics"),"PELICAN explicitly authors bounded native Water parameters")
	malformed.hydromechanics.density=NAN
	check(not Catalog.valid_record(malformed),"nonfinite water density refused")
	malformed=Catalog.record("pxf_pelican")
	malformed.hydromechanics.extra=1
	check(not Catalog.valid_record(malformed),"unknown water parameter refused")
	malformed=Catalog.record("pxf_wisp")
	malformed.hydromechanics={"density":0.02,"drag":1.0,"slam":1.0}
	check(not Catalog.valid_record(malformed),"ordinary thrust aircraft cannot silently opt into float hull hydromechanics")
	var state: Dictionary=Catalog.initial_state("pxf_wisp")
	state.version=true
	check(not Catalog.validate_state(state,"pxf_wisp").is_empty(),"Boolean state version refused")
	state=Catalog.initial_state("pxf_wisp")
	check(not state.environment_damage,"environmental material reactions default to explicit experimental opt-in")
	state.environment_damage=1
	check(not Catalog.validate_state(state,"pxf_wisp").is_empty(),"environmental damage opt-in requires a Boolean")
	for id: String in Catalog.ids():
		for powered: bool in [false,true]:
			cases.append(run_case(id,powered))
			await process_frame
		if Catalog.record(id).model == "surfaces" and Catalog.record(id).geometry != "glider":
			cases.append(run_case(id,true,1.0))
			await process_frame
	owner.free()
	var report: Dictionary=json_value({"suite":"pixelflyers_catalogue_physics","engine":Engine.get_version_info().string,
		"physics_engine":"Rapier2D","assertions":assertions,"failures":failures,"passed":failures.is_empty(),
		"cases":cases,"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"catalogue_data_sha256":FileAccess.get_sha256("res://authoring/pixelflyers/catalogue.json"),
		"catalogue_source_sha256":FileAccess.get_sha256("res://scripts/pixelflyers/catalogue.gd"),
		"flight_source_sha256":FileAccess.get_sha256("res://scripts/pixelflyers/flight_model.gd"),
		"scope":"actual authored aircraft structures, colliders, mass properties and Rapier flight; no native World/rendering"})
	var path: String=OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not path.is_empty():
		var file=FileAccess.open(path,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify(report,"\t"))
	print("PIXELFLYERS_CATALOGUE_REPORT="+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
