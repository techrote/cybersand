extends "res://tests/test_pixelboats_maritime_science.gd"

var captured: Dictionary={}

func prepare(sample: Dictionary,wave: bool=true) -> bool:
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		var center: Vector2=Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary={"workbench_extent":maritime_extent,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,maritime_extent.x,maritime_extent.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":1,"workbench_wave_flow":wave,"workbench_ballistic":true}
	var width: int=maritime_extent.x
	var height: int=maritime_extent.y
	var cells:=PackedInt32Array([0,height-4,width,4,1,0,0,4,height-4,1,width-4,0,4,height-4,1,4,96,width-8,height-100,3])
	var token: int=bridge.prepare_liquid_world(world,cells,checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	return token>0 and bridge.commit_liquid_world(world,token)

func momentum() -> Vector2:
	var value:=Vector2.ZERO
	for body: RigidBody2D in session._rigs[0]._parts:
		value+=body.mass*Vector2(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY))
	return value

func diagnostic_step(action: Dictionary) -> bool:
	var before:=momentum()
	if not session.submit_workbench_action(101,action,{"q":false,"e":false,"s":false,"boost":false},false):return false
	session.advance(DT)
	var rig: Variant=session._rigs[0]
	var constant:=Vector2.ZERO
	var gravity:=Vector2.ZERO
	for body: RigidBody2D in rig._parts:
		constant+=PhysicsServer2D.body_get_constant_force(body.get_rid())
		gravity.y+=body.mass*rig._gravity
	var kick: Vector2=rig._boat_runtime.equipment.last_kick
	var sample:=session.pack_workbench_sample()
	if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):return false
	world.water_driver_before_tick()
	world.water_spray_before_tick()
	if not world.simulation_tick():return false
	var packet: Dictionary=world.workbench_coupling_results()
	session.apply_workbench_results(session.tick,packet)
	if not session.bridge.last_application.accepted:return false
	var native_impulse:=Vector2.ZERO
	var rows: Array=[]
	for index: int in range(session.bridge.last_application.bodies.size()):
		var applied: Dictionary=session.bridge.last_application.bodies[index]
		var row: Dictionary=packet.rows[index]
		var hydro: Dictionary=row.hydromechanics
		native_impulse+=Vector2(applied.get("impulse",Vector2.ZERO))
		rows.append({"part":index,"model":hydro.model,"force_policy":row.get("water_force_policy","legacy"),"hydro_force":Vector2(hydro.impulse)/DT,
			"resistance_force":Vector2(hydro.resistance_impulse)/DT,"native_force":Vector2(row.impulse)/DT,"applied_force":Vector2(applied.get("impulse",Vector2.ZERO))/DT,
			"nonhydro_force":(Vector2(row.impulse)-Vector2(hydro.impulse))/DT,"excluded_overlap":row.get("legacy_water_overlap_excluded",Vector2.ZERO),
			"excluded_contact":row.get("legacy_water_contacts_excluded",Vector2.ZERO),"flow":hydro.mean_flow,"wet_area":hydro.wet_area,"area":hydro.area,
			"refusal":applied.get("refusal",""),"age":applied.get("age",-1),"correction":applied.get("correction",Vector2.ZERO),"capacity":hydro.capacity_scale,"resistance_scale":hydro.resistance_scale})
	session.bridge.step()
	var after:=momentum()
	var contacts: Array=[]
	for body: RigidBody2D in rig._parts:
		var direct:=PhysicsServer2D.body_get_direct_state(body.get_rid())
		contacts.append(direct.get_contact_count())
	captured={"momentum_rate":(after-before)/DT,"installed_force":constant,"kick_force":kick/DT,"gravity":gravity,"native_force":native_impulse/DT,
		"residual_force":(after-before-native_impulse-kick)/DT-constant-gravity,"parts":rows,"contacts":contacts}
	session.complete_step()
	return true

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge"),"native available"):quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	host=Node2D.new();root.add_child(host)
	selected_vessel=&"pixelboat_survey"
	maritime_extent=Vector2i(2048,256)
	var cases: Array=[]
	for spraying: bool in [false,true]:
		if not start_boat(1.0,Vector2(168,86)):break
		check(world.set_water_spray({"enabled":spraying,"launch_scale":1.4,"threshold":0.25,"budget":96,"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false}).accepted,"ordinary spray settings accepted")
		check(world.set_water_driver({"enabled":true,"region":Rect2i(1880,76,16,128),"amplitude":6.0,"period_ticks":120,"current":0.0,"restart":true}).accepted,"ordinary coastal forcing accepted")
		var totals: Dictionary={"velocity_x":0.0,"wetness":0.0,"installed_x":0.0,"kick_x":0.0,"native_x":0.0,"residual_x":0.0,"momentum_x":0.0,"parts":[]}
		for part: int in range(5):totals.parts.append({"resistance_x":0.0,"nonhydro_x":0.0,"applied_x":0.0,"flow_x":0.0,"wet_fraction":0.0})
		var samples: Array=[]
		var counted: int=0
		for tick: int in range(2400):
			var state: Dictionary=session.observation(0)
			var heading: float=wrapf(float(state.rotation),-PI,PI)+0.18*float(state.angular_velocity)
			var helm: float=-1.0 if heading>0.045 else 1.0 if heading< -0.045 else 0.0
			if not check(diagnostic_step({"move":Vector2(helm,-1.0),"boat":{"brace":true,"kick":tick%180<2},"effort":1.0}),"production five-body step"):break
			state=session.observation(0)
			if tick>=1200:
				counted+=1
				totals.velocity_x+=Vector2(state.velocity).x;totals.wetness+=float(state.boat.wetness)
				totals.installed_x+=Vector2(captured.installed_force).x;totals.kick_x+=Vector2(captured.kick_force).x
				totals.native_x+=Vector2(captured.native_force).x;totals.residual_x+=Vector2(captured.residual_force).x;totals.momentum_x+=Vector2(captured.momentum_rate).x
				for part: int in range(5):
					var r: Dictionary=captured.parts[part]
					totals.parts[part].resistance_x+=Vector2(r.resistance_force).x;totals.parts[part].nonhydro_x+=Vector2(r.nonhydro_force).x
					totals.parts[part].applied_x+=Vector2(r.applied_force).x;totals.parts[part].flow_x+=Vector2(r.flow).x;totals.parts[part].wet_fraction+=float(r.wet_area)/float(r.area)
			if tick%30==0:
				var record: Dictionary=captured.duplicate(true)
				record.merge({"tick":tick,"position":state.position,"velocity":state.velocity,"angle":state.rotation,"omega":state.angular_velocity,"boat":state.boat,"spray":world.get_water_spray()},true)
				samples.append(record)
		if counted>0:
			for key: String in totals:
				if key!="parts":totals[key]/=counted
			for part: Dictionary in totals.parts:
				for key: String in part:part[key]/=counted
		cases.append({"spraying":spraying,"sampled_steps":counted,"means":totals,"finish":session.observation(0),"samples":samples})
	if session!=null:session.close();session.free();session=null
	print("PIXELBOATS_SURVEY_FORCE_DIAGNOSTIC_METRICS ",JSON.stringify(plain(cases)))
	print("PIXELBOATS_SURVEY_FORCE_DIAGNOSTIC: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
