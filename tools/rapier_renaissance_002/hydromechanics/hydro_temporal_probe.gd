extends "res://adapter_common.gd"

# Isolated experimental force-history intervention. It does not reproduce the
# ordinary Workbench transaction or claim that its fence advances old forces.
const RECTS: Array = [[0,0,24,12]]

func temporal_sample(rid: RID, serial: int, dt: float) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var value := sample_at(pose.origin,pose.get_rotation(),RECTS)
	value.states[6]=velocity.x
	value.states[7]=velocity.y
	value.states[8]=omega
	value.states[10]=serial
	value.states[15]=dt
	return value

func temporal_case(name: String, hz: int, delay: int, gain: float, oracle: bool, equilibrium_y: float) -> void:
	var dt := 1.0/float(hz)
	var count := hz*10
	var space := PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var body := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_set_space(body,space)
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape,Vector2(12,6))
	PhysicsServer2D.body_add_shape(body,shape)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0,Vector2(128,equilibrium_y+.01)))
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_MASS,3.5)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_INERTIA,210.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS,Vector2.ZERO)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,0.0)
	PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP,0.0)
	PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var initial := temporal_sample(body,1,dt)
	if not check(prepare(world,initial,[],false),name+" Current preparation"):
		quit(1);return
	var water_start: String = world.get_wave_flow_status().water_quantity
	var previous: Dictionary = {}
	var rows: Array = []
	var properties: Dictionary = {}
	var max_velocity_error := 0.0
	var max_position_error := 0.0
	var max_angle := 0.0
	for tick: int in count:
		var pose: Transform2D = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var sample := temporal_sample(body,tick+1,dt)
		if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,false),name+" fresh response preparation"):
			break
		var packet: Dictionary = world.workbench_coupling_results()
		if not check(packet.get("valid",false) and packet.rows.size()==1,name+" fresh native receipt"):
			break
		var hydro: Dictionary = packet.rows[0].hydromechanics
		if not check(float(hydro.capacity_scale)==1.0,name+" unsaturated native force"):
			break
		var buoyancy: Vector2 = hydro.buoyancy_impulse
		var torque: float = hydro.torque
		var wet_area: float = hydro.wet_area
		if oracle:
			# This oracle is restricted to the verified horizontal perturbation.
			if not check(absf(pose.get_rotation())<.000001,name+" axis-aligned sharp-plane oracle"):
				break
			wet_area=24.0*clampf(float(pose.origin.y)-96.0+6.0,0.0,12.0)
			buoyancy=Vector2(0,-.02*156.0*dt*wet_area)
			torque=float(hydro.resistance_torque)
		var current := {"sample":tick+1,"impulse":buoyancy+Vector2(hydro.resistance_impulse),"torque":torque,
			"buoyancy":buoyancy,"resistance":hydro.resistance_impulse,"wet_area":wet_area}
		var applied: Dictionary = previous if delay==1 and not previous.is_empty() else current
		var impulse: Vector2 = Vector2(applied.impulse)*gain
		var applied_torque: float = float(applied.torque)*gain
		var gravity := Vector2(0,3.5*156.0*dt)
		PhysicsServer2D.body_apply_central_impulse(body,impulse+gravity)
		PhysicsServer2D.body_apply_torque_impulse(body,applied_torque)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",space,dt)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",space)
		var next_pose: Transform2D = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var next_velocity: Vector2 = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		max_velocity_error=maxf(max_velocity_error,next_velocity.distance_to(velocity+(impulse+gravity)/3.5))
		max_position_error=maxf(max_position_error,next_pose.origin.distance_to(pose.origin+next_velocity*dt))
		max_angle=maxf(max_angle,absf(next_pose.get_rotation()))
		if tick==0:
			var direct := PhysicsServer2D.body_get_direct_state(body)
			properties={"mass":PhysicsServer2D.body_get_param(body,PhysicsServer2D.BODY_PARAM_MASS),
				"inertia":PhysicsServer2D.body_get_param(body,PhysicsServer2D.BODY_PARAM_INERTIA),
				"local_com":direct.center_of_mass_local,"inverse_mass":direct.inverse_mass,"inverse_inertia":direct.inverse_inertia,
				"gravity_scale":PhysicsServer2D.body_get_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
				"total_gravity":direct.total_gravity,"linear_damp":direct.total_linear_damp,"angular_damp":direct.total_angular_damp,
				"can_sleep":PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_CAN_SLEEP)}
			check(is_equal_approx(float(properties.mass),3.5) and is_equal_approx(float(properties.inertia),210.0),name+" actual mass and inertia")
			check(Vector2(properties.local_com)==Vector2.ZERO and Vector2(properties.total_gravity)==Vector2.ZERO,name+" actual COM and disabled backend gravity")
			check(float(properties.linear_damp)==0 and float(properties.angular_damp)==0 and not bool(properties.can_sleep),name+" actual damping and sleep policy")
		if not check(next_pose.is_finite() and next_velocity.is_finite() and is_finite(omega),name+" finite state"):
			break
		rows.append({"step":tick+1,"sample":tick+1,"applied_sample":applied.sample,"position":next_pose.origin,
			"velocity":next_velocity,"angle":next_pose.get_rotation(),"omega":omega,"current_native_hydro":hydro,
			"current_model_buoyancy":buoyancy,"current_model_wet_area":wet_area,
			"applied_fluid_impulse":impulse,"applied_torque":applied_torque,"gravity_impulse":gravity,
			"sleeping":PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_SLEEPING)})
		previous=current
	check(rows.size()==count,name+" complete ten-second trajectory")
	check(world.get_wave_flow_status().water_quantity==water_start,name+" frozen Water quantity")
	check(int(world.get_water_driver().get("wake",{}).get("changed_faces",0))==0,name+" no wake writes")
	check(max_angle<.000001,name+" remains a vertical perturbation")
	check(max_velocity_error<.00001 and max_position_error<.00003,name+" recorded impulse and drift map agree within float precision")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"accepted Rapier plus supplementary native diagnostic; experimental old-force intervention",
		"water_law":"Current frozen; no World ticks","oracle":oracle,"hz":hz,"dt":dt,"delay_steps":delay,"gain":gain,
		"equilibrium_y_reference":equilibrium_y,"initial_displacement":.01,"completed_steps":rows.size(),"actual_properties":properties,
		"max_velocity_map_error":max_velocity_error,"max_position_map_error":max_position_error,"maximum_absolute_angle":max_angle,
		"water_start":water_start,"water_end":world.get_wave_flow_status().water_quantity,"trajectory":rows})))
	PhysicsServer2D.body_clear_shapes(body)
	PhysicsServer2D.free_rid(body)
	PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberDemoBridge") and ClassDB.class_exists(&"RapierPhysicsServer2D"),"native and accepted Rapier loaded"):
		quit(1);return
	transport=Transport.resolve(Transport.preset(0))
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	for delay: int in [0,1]:
		temporal_case("native_60_delay%d_gain1" % delay,60,delay,1.0,false,97.1458333333333)
		temporal_case("sharp_60_delay%d_gain1" % delay,60,delay,1.0,true,97.2916666666667)
		temporal_case("native_60_delay%d_gain08" % delay,60,delay,.8,false,99.0572916666667)
	temporal_case("native_120_delay1_gain1",120,1,1.0,false,97.145833333333333)
	temporal_case("sharp_120_delay1_gain1",120,1,1.0,true,97.2916666666667)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":8,"schema":"rr002.hydro-temporal.v1"}))
	quit(1 if failures else 0)
