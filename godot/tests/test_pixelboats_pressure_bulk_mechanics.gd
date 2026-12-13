extends "res://tests/test_pixelboats_maritime_hydrodynamics.gd"

const BulkProfile=preload("res://scripts/pixelboat_maritime_profile.gd")

func prepare(sample: Dictionary, wave: bool = true) -> bool:
	var generic:=PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset: int=(int(member.first_proxy)-1)*17
		var values: PackedFloat64Array=sample.states
		generic.append_array(PackedFloat32Array([member.id,values[offset+12],values[offset+13],values[offset+3],
			values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary={"workbench_extent":maritime_extent,"workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample,"region":PackedInt32Array([0,0,maritime_extent.x,maritime_extent.y]),
		"intent":"exploratory","definition_hash":checked.hash,"initial_bodies":generic,"workbench_worker_threads":1}
	options.workbench_pressure_bulk=true
	options.workbench_pressure_large_repair=true
	var policy: PackedInt32Array=bridge.default_liquid_policy()
	policy[21]=3
	policy[22]=2
	var width: int=maritime_extent.x
	var height: int=maritime_extent.y
	var cells:=PackedInt32Array([0,height-4,width,4,1,0,0,4,height-4,1,width-4,0,4,height-4,1,4,96,width-8,height-100,3])
	var token: int=bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),policy,options)
	return token>0 and bridge.commit_liquid_world(world,token)


func actor(mass: float=1.0,position: Vector2=Vector2(104,86),angle: float=0.0) -> Dictionary:
	var value: Dictionary=super.actor(mass,position,angle)
	value.workbench_options.hydromechanics=BulkProfile.hydro(selected_vessel)
	return value

func start_boat(mass: float=1.0,position: Vector2=Vector2(104,86),angle: float=0.0) -> bool:
	if not super.start_boat(mass,position,angle): return false
	return check(session._rigs[0].set_pixelboat_parameters({"tank_fill":0.0,"damage_enabled":false}),"actual bulk vessel selects closed v2 machinery")

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"PF bulk native and Rapier owners available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var still: Dictionary=native_response(Vector2(128,96),Vector2.ZERO,0.0,true,1.0,"maritime-v2")
	if not still.is_empty():
		check(still.water_solver=="pressure_bulk_b2_maritime_v1","completed hydro names the actual bulk Water adapter")
		check(Vector2(still.buoyancy_impulse).y<0.0,"actual B2 occupancy supplies distributed buoyancy")
	host=Node2D.new()
	root.add_child(host)
	if failures==0: maritime_vessels()
	if session!=null:
		session.close();session.free()
	host.free()
	print("PIXELBOATS_PRESSURE_BULK_MECHANICS_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_PRESSURE_BULK_MECHANICS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
