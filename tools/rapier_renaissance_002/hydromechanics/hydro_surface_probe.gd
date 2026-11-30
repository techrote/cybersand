extends "res://adapter_common.gd"

# Actual supplementary native adapter, no Rapier. Current-law fixed Water avoids
# Wave wake writes while testing surface resistance, cavities and numerical caps.
var fixtures := 0

func observation(name: String, rectangles: Array, position: Vector2, angle: float,
		velocity: Vector2, omega: float, mass: float = 3.5, dt: float = DT,
		density: float = .02, extra: Array = [], slam: float = 1.0) -> void:
	fixtures += 1
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var sample := sample_at(position,angle,rectangles)
	var inertia := mass*60.0
	for i: int in rectangles.size():
		var at: int = i*17
		sample.states[at+6]=velocity.x
		sample.states[at+7]=velocity.y
		sample.states[at+8]=omega
		sample.states[at+9]=mass
		sample.states[at+11]=inertia
		sample.states[at+15]=dt
	sample.bodies[0].hydromechanics.density=density
	sample.bodies[0].hydromechanics.slam=slam
	if not check(prepare(world,sample,extra,false),name+" prepared Current world"): return
	var before: String = world.get_wave_flow_status().water_quantity
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,false),name+" sample accepted"): return
	var packet: Dictionary = world.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.get("rows",[]).size()==1,name+" valid receipt"): return
	var h: Dictionary = packet.rows[0].hydromechanics
	var j: Vector2 = h.resistance_impulse
	var torque: float = h.resistance_torque
	var resistance_energy_change: float = velocity.dot(j)+omega*torque+.5*(j.length_squared()/mass+torque*torque/inertia)
	check(resistance_energy_change<=0.00001,name+" resistance does not add kinetic energy in stationary Current field")
	check(before==world.get_wave_flow_status().water_quantity,name+" Water quantity unchanged")
	var wake: Dictionary = world.get_water_driver().get("wake",{})
	check(int(wake.get("changed_faces",0))==0,name+" no Wave wake writes")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"actual supplementary native adapter; fixed Current observations; no Rapier",
		"position":position,"angle":angle,"velocity":velocity,"omega":omega,"mass":mass,"inertia":inertia,"dt":dt,"density":density,"slam":slam,
		"rectangles":rectangles,"extra_material_rectangles":extra,"hydromechanics":h,"total_response":packet.rows[0],
		"resistance_kinetic_energy_change":resistance_energy_change,"water_quantity":before,"local_material_census":census(world),
		"union_mask":union_mask(world,rectangles.size()),"wake":wake})))

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"CyberNativeCellWorld"),"native loaded"):
		quit(1);return
	check(not ClassDB.class_exists(&"RapierPhysicsServer2D"),"no Rapier in surface controls")
	transport=Transport.resolve(Transport.preset(0))
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var single: Array = [[0,0,24,12]]
	var frame: Array = [[0,-5,24,2],[0,5,24,2],[-11,0,2,8],[11,0,2,8]]
	observation("frame_wet_cavity_moving",frame,Vector2(128,120),0,Vector2(20,0),0)
	observation("frame_dry_cavity_moving",frame,Vector2(128,120),0,Vector2(20,0),0,3.5,DT,.02,[[118,116,20,8,0]])
	var covers := {"single":single,"horizontal_1_11":[[0,-5.5,24,1],[0,.5,24,11]],
		"horizontal_3_9":[[0,-4.5,24,3],[0,1.5,24,9]],"vertical_1_23":[[-11.5,0,1,12],[.5,0,23,12]]}
	for cover: String in covers:
		observation("moving_cover_"+cover,covers[cover],Vector2(128,96.5),.3,Vector2(20,5),.5)
	observation("high_speed_passivity",single,Vector2(128,120),0,Vector2(200,100),10)
	for slam: float in [0.0,1.0]:
		observation("fully_submerged_down_slam_"+str(slam),single,Vector2(128,120),0,Vector2(0,20),0,3.5,DT,.02,[],slam)
		observation("fully_submerged_up_slam_"+str(slam),single,Vector2(128,120),0,Vector2(0,-20),0,3.5,DT,.02,[],slam)
	for hz: int in [30,60,120]:
		observation("unclamped_dt_"+str(hz),single,Vector2(128,120),0,Vector2(20,5),.5,3.5,1.0/hz)
		observation("small_mass_capacity_dt_"+str(hz),single,Vector2(128,120),0,Vector2.ZERO,0,.01,1.0/hz,.08)
	for density: float in [.002,.08]:
		observation("density_"+str(density),single,Vector2(128,120),0,Vector2.ZERO,0,3.5,DT,density)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":fixtures,"schema":"rr002.hydro-surface.v1"}))
	quit(1 if failures else 0)
