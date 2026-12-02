extends "res://adapter_common.gd"

# Bounded causal trajectories: accepted Rapier integrates a single body driven
# by the supplementary native adapter. Frozen-reservoir cases isolate sampling.
# Live-Water cases also tick the actual native World, with explicit overlap
# handling. This harness does not claim ordinary Workbench scheduling coverage.

func physical_sample(rid: RID, rectangles: Array, serial: int) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var value := sample_at(pose.origin,pose.get_rotation(),rectangles)
	for i: int in rectangles.size():
		var offset: int = i*17
		value.states[offset+6]=velocity.x
		value.states[offset+7]=velocity.y
		value.states[offset+8]=omega
		value.states[offset+10]=serial
	return value

func create_shape(space: RID, rectangles: Array, position: Vector2, angle: float, dynamic: bool) -> Dictionary:
	var rid := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(rid,PhysicsServer2D.BODY_MODE_RIGID if dynamic else PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_space(rid,space)
	var shapes: Array[RID] = []
	for r: Array in rectangles:
		var shape := PhysicsServer2D.rectangle_shape_create()
		PhysicsServer2D.shape_set_data(shape,Vector2(r[2],r[3])*.5)
		PhysicsServer2D.body_add_shape(rid,shape,Transform2D(0,Vector2(r[0],r[1])))
		shapes.append(shape)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(angle,position))
	if dynamic:
		PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_MASS,3.5)
		PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA,210.0)
		PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
		PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,0.0)
		PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP,0.0)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	return {"rid":rid,"shapes":shapes}

func free_body(value: Dictionary) -> void:
	PhysicsServer2D.body_clear_shapes(value.rid)
	PhysicsServer2D.free_rid(value.rid)
	for shape: RID in value.shapes: PhysicsServer2D.free_rid(shape)

func flat_water_oracle(rectangles: Array, pose: Transform2D) -> Dictionary:
	# Research oracle for a known infinite flat reservoir, evaluated in COM-local
	# doubles. Exact polygon clipping of each nonoverlapping rectangle preserves
	# union additivity. This is not a proposed general moving-Water adapter.
	var angle := float(pose.get_rotation())
	var c := cos(angle)
	var s := sin(angle)
	var cut := 96.0-float(pose.origin.y)
	var area := 0.0
	var moment := 0.0
	for r: Array in rectangles:
		var poly: Array = []
		for corner: Array in [[-1,-1],[1,-1],[1,1],[-1,1]]:
			var x: float = float(r[0])+float(corner[0])*float(r[2])*.5
			var y: float = float(r[1])+float(corner[1])*float(r[3])*.5
			poly.append([c*x-s*y,s*x+c*y])
		var clipped: Array = []
		for i: int in 4:
			var a: Array = poly[i]
			var b: Array = poly[(i+1)%4]
			var ain: bool = float(a[1])>=cut
			var bin_: bool = float(b[1])>=cut
			if ain: clipped.append(a)
			if ain!=bin_:
				var t: float = (cut-float(a[1]))/(float(b[1])-float(a[1]))
				clipped.append([float(a[0])+t*(float(b[0])-float(a[0])),cut])
		for i: int in clipped.size():
			var a: Array = clipped[i]
			var b: Array = clipped[(i+1)%clipped.size()]
			var cross_: float = float(a[0])*float(b[1])-float(b[0])*float(a[1])
			area+=cross_*.5
			moment+=(float(a[0])+float(b[0]))*cross_/6.0
	return {"wet_area":area,"impulse":Vector2(0,-.02*156*DT*area),"torque":-.02*156*DT*moment}

func trajectory(name: String, rectangles: Array, position: Vector2, angle: float, count: int,
		live_water: bool = false, extras: Array = [], use_oracle: bool = false) -> void:
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var body := create_shape(space,rectangles,position,angle,true)
	var walls: Array = []
	for r: Array in [[0,252,384,4,1],[0,0,4,252,1],[380,0,4,252,1]]+extras:
		if int(r[4])==1:
			walls.append(create_shape(space,[[0,0,r[2],r[3]]],Vector2(r[0]+r[2]*.5,r[1]+r[3]*.5),0,false))
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var initial := physical_sample(body.rid,rectangles,1)
	if not check(prepare(world,initial,extras,live_water),name+" native preparation"):
		quit(1);return
	var water_start: String = world.get_wave_flow_status().water_quantity
	var rows: Array = []
	var actual_properties: Dictionary = {}
	var capacity_count := 0
	var correction_count := 0
	var maximum_correction := 0.0
	var maximum_speed := 0.0
	var valid := true
	for tick: int in count:
		var sample := physical_sample(body.rid,rectangles,tick+1)
		if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,live_water):
			check(false,name+" native sample "+str(tick));valid=false;break
		if live_water:
			world.water_driver_before_tick()
			if not world.simulation_tick(): check(false,name+" native tick");valid=false;break
		var packet: Dictionary = world.workbench_coupling_results()
		if not packet.get("valid",false): check(false,name+" valid response");valid=false;break
		var row: Dictionary = packet.rows[0]
		var hydro: Dictionary = row.hydromechanics
		var impulse: Vector2 = row.impulse if live_water else hydro.impulse
		var torque: float = row.torque if live_water else hydro.torque
		var correction: Vector2 = row.correction if live_water else Vector2.ZERO
		var applied_wet_area: float = hydro.wet_area
		if use_oracle:
			if not check(float(hydro.capacity_scale)==1.0,name+" oracle comparison outside numerical cap"):
				valid=false;break
			var current_pose: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var oracle := flat_water_oracle(rectangles,current_pose)
			impulse=Vector2(hydro.resistance_impulse)+Vector2(oracle.impulse)
			torque=float(hydro.resistance_torque)+float(oracle.torque)
			applied_wet_area=oracle.wet_area
		if correction != Vector2.ZERO:
			correction_count+=1;maximum_correction=maxf(maximum_correction,correction.length())
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			pose.origin+=correction
			PhysicsServer2D.body_set_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM,pose)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			if velocity.x*correction.x<0: velocity.x=0
			if velocity.y*correction.y<0: velocity.y=0
			PhysicsServer2D.body_set_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,velocity)
			# Same-point sample is used immediately. Rebase only for correction.
			torque-=correction.cross(impulse)
		PhysicsServer2D.body_apply_central_impulse(body.rid,impulse+Vector2(0,3.5*156*DT))
		PhysicsServer2D.body_apply_torque_impulse(body.rid,torque)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",space,DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",space)
		var state: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		if tick==0:
			var direct := PhysicsServer2D.body_get_direct_state(body.rid)
			actual_properties={"mass":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_MASS),
				"inertia":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_INERTIA),
				"local_com":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
				"direct_local_com":direct.center_of_mass_local,"inverse_mass":direct.inverse_mass,"inverse_inertia":direct.inverse_inertia,
				"gravity_scale":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
				"direct_total_gravity":direct.total_gravity,
				"linear_damp":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP),
				"angular_damp":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP),
				"can_sleep":PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_CAN_SLEEP),
				"is_sleeping":PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_SLEEPING)}
			check(is_equal_approx(float(actual_properties.mass),3.5) and is_equal_approx(float(actual_properties.inertia),210),name+" actual common mass/inertia")
			check(Vector2(actual_properties.local_com).length()<.000001 and Vector2(actual_properties.direct_local_com).length()<.000001,name+" actual COM at common origin")
			check(float(actual_properties.gravity_scale)==0 and Vector2(actual_properties.direct_total_gravity).length()<.000001,name+" native gravity disabled for explicit common impulse")
			check(float(actual_properties.linear_damp)==0 and float(actual_properties.angular_damp)==0 and not bool(actual_properties.can_sleep),name+" actual damping and sleep policy")
		if not state.is_finite() or not velocity.is_finite() or not is_finite(omega): check(false,name+" finite trajectory");valid=false;break
		maximum_speed=maxf(maximum_speed,velocity.length())
		capacity_count+=int(float(hydro.capacity_scale)<.999999)
		rows.append({"step":tick+1,"position":state.origin,"velocity":velocity,"angle":state.get_rotation(),"omega":omega,
			"wet_area":hydro.wet_area,"buoyancy":hydro.buoyancy_impulse,"buoyancy_torque":hydro.buoyancy_torque,
			"applied_wet_area":applied_wet_area,
			"resistance":hydro.resistance_impulse,"resistance_torque":hydro.resistance_torque,
			"applied_impulse":impulse,"applied_torque":torque,"correction":correction,
			"capacity_scale":hydro.capacity_scale,"resistance_scale":hydro.resistance_scale,
			"kinetic_energy":.5*3.5*velocity.length_squared()+.5*210*omega*omega})
	var water_end: String = world.get_wave_flow_status().water_quantity
	check(water_start==water_end,name+" closed Water quantity")
	check(rows.size()==count and valid,name+" completed trajectory")
	var wake: Dictionary = world.get_water_driver().get("wake",{})
	if not live_water: check(int(wake.get("changed_faces",0))==0,name+" frozen control has no wake changes")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"accepted Rapier plus supplementary native diagnostic; isolated causal dynamics",
		"mode":"native_live_total_response" if live_water else "frozen_reservoir_hydro_only",
		"water_law":"Wave" if live_water else "Current","buoyancy_oracle":use_oracle,"wake":wake,
		"rectangles":rectangles,"initial_position":position,"initial_angle":angle,"mass":3.5,"inertia":210,"dt":DT,
		"actual_properties_after_first_step":actual_properties,
		"extra_material_rectangles":extras,"manual_gravity_impulse":[0,3.5*156*DT],"sleeping_enabled":false,
		"completed_steps":rows.size(),"water_start":water_start,"water_end":water_end,"capacity_limited_steps":capacity_count,
		"correction_steps":correction_count,"maximum_correction":maximum_correction,"maximum_speed":maximum_speed,"trajectory":rows})))
	free_body(body)
	for wall: Dictionary in walls: free_body(wall)
	PhysicsServer2D.free_rid(space)

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"RapierPhysicsServer2D"),"native and accepted Rapier loaded"):
		quit(1);return
	transport=Transport.resolve(Transport.preset(0))
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var covers := {"single":[[0,0,24,12]],"horizontal_1_11":[[0,-5.5,24,1],[0,.5,24,11]],
		"horizontal_3_9":[[0,-4.5,24,3],[0,1.5,24,9]],"vertical_1_23":[[-11.5,0,1,12],[.5,0,23,12]]}
	if "--readback-only" in OS.get_cmdline_user_args():
		for cover: String in covers:
			trajectory("property_readback_"+cover,covers[cover],Vector2(128,96.5),0,2)
		print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":4,"schema":"rr002.hydro-dynamics-readback.v1"}))
		quit(1 if failures else 0);return
	for cover: String in covers:
		trajectory("frozen_float_"+cover,covers[cover],Vector2(128,96.5),0,1800)
		trajectory("oracle_float_"+cover,covers[cover],Vector2(128,96.5),0,1800,false,[],true)
	trajectory("frozen_pitched_single",covers.single,Vector2(128,96.5),.1,1800)
	trajectory("frozen_submerged_open",covers.single,Vector2(128,120),0,10)
	trajectory("frozen_submerged_wall141",covers.single,Vector2(128,120),0,10,false,[[141,110,1,20,1]])
	trajectory("frozen_submerged_wall142",covers.single,Vector2(128,120),0,10,false,[[142,110,1,20,1]])
	trajectory("live_float_single",covers.single,Vector2(128,96.5),0,600,true)
	trajectory("live_float_horizontal_3_9",covers.horizontal_3_9,Vector2(128,96.5),0,600,true)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":14,"schema":"rr002.hydro-dynamics.v2"}))
	quit(1 if failures else 0)
