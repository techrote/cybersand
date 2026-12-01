extends "res://tests/test_pixelboats_hydromechanics.gd"
# Exterior gauge columns are authored after masking to isolate the integration
# law from displacement. This painting fixture is not a conservation test.
func cover_sample(rectangles: Array,position: Vector2,serial: int=1) -> Dictionary:
	var sample:=sample_at(position,Vector2.ZERO,0.0,serial)
	sample.states=PackedFloat64Array()
	sample.geometry=PackedFloat64Array()
	sample.bodies[0].count=rectangles.size()
	for index: int in range(rectangles.size()):
		var r: Dictionary=rectangles[index]
		var center: Vector2=position+Vector2(r.center)
		sample.states.append_array(PackedFloat64Array([index+1,center.x,center.y,0,r.size.x,r.size.y,
			0,0,0,3.5,serial,210,position.x,position.y,.4,DT,1]))
		sample.geometry.append_array(PackedFloat64Array([r.center.x,r.center.y,r.size.x,r.size.y]))
	return sample

func paint_rect(origin: Vector2i,size: Vector2i,material: int,_state: int=0) -> bool:
	for y: int in range(origin.y,origin.y+size.y):
		for x: int in range(origin.x,origin.x+size.x):
			world.paint_disc(x,y,0,material,0)
			if int(world.stored_material_at(x,y))!=material: return false
	return true

func flat_gauges() -> bool:
	for x: int in [115,141]:
		if not paint_rect(Vector2i(x,0),Vector2i(1,96),0,0): return false
		if not paint_rect(Vector2i(x,96),Vector2i(1,156),3,0): return false
	return true

func evaluate(sample: Dictionary) -> Dictionary:
	if not check(world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,1,1,false),"geometry sample accepted"): return {}
	var packet: Dictionary=world.workbench_coupling_results()
	if not check(bool(packet.valid) and packet.rows.size()==1,"geometry packet valid"): return {}
	return packet.rows[0].hydromechanics

func witnesses() -> void:
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))),"wall fixture prepares") or not check(flat_gauges(),"known gauge columns authored"): return
	var free:=evaluate(cover_sample(rectangle,Vector2(128,120),2))
	if free.is_empty(): return
	check(absf(float(free.wet_area)-288.0)<0.00001,"unobscured rectangle displaces full area")
	check(paint_rect(Vector2i(141,100),Vector2i(1,40),1,0),"right gauge blocked by one-cell wall")
	var blocked:=evaluate(cover_sample(rectangle,Vector2(128,120),3))
	if blocked.is_empty(): return
	check(absf(float(blocked.wet_area)-288.0)<0.00001 and absf(float(blocked.buoyancy_torque))<0.00001,"blocked gauge does not halve lift or invent pitch torque")
	check(int(blocked.get("unknown_gauges",0))>0 and int(blocked.get("one_sided_rows",0))>0,"one-sided estimate reports confidence")
	check(paint_rect(Vector2i(141,100),Vector2i(1,40),0,0),"real air occupies right gauge")
	var air:=evaluate(cover_sample(rectangle,Vector2(128,120),4))
	check(absf(float(air.wet_area)-144.0)<0.00001 and float(air.buoyancy_torque)>1.0,"observed air differs from an obscured gauge")
	check(paint_rect(Vector2i(141,100),Vector2i(1,40),1,0) and paint_rect(Vector2i(115,100),Vector2i(1,40),1,0),"both gauges obscured")
	var hidden:=evaluate(cover_sample(rectangle,Vector2(128,120),5))
	check(hidden.wet_area==0.0 and hidden.buoyancy_impulse==Vector2.ZERO,"two unknown gauges do not invent Water support")
	var covers: Array=[rectangle,
		[{"center":Vector2(0,-3.5),"size":Vector2(24,5)},{"center":Vector2(0,2.5),"size":Vector2(24,7)}],
		[{"center":Vector2(0,-4.5),"size":Vector2(24,3)},{"center":Vector2(0,-1),"size":Vector2(24,4)},{"center":Vector2(0,3.5),"size":Vector2(24,5)}],
		[{"center":Vector2(-9,0),"size":Vector2(6,12)},{"center":Vector2(-3,0),"size":Vector2(6,12)},{"center":Vector2(3,0),"size":Vector2(6,12)},{"center":Vector2(9,0),"size":Vector2(6,12)}]]
	var observations: Array=[]
	for cover: Array in covers:
		world=ClassDB.instantiate(&"CyberNativeCellWorld")
		if not check(prepare(cover_sample(cover,Vector2(128,96.5))),"equivalent cover prepares") or not check(flat_gauges(),"equivalent cover observes the same exterior field"): return
		var response:=evaluate(cover_sample(cover,Vector2(128,96.5),2))
		if response.is_empty(): return
		check(absf(float(response.area)-288.0)<0.00001 and absf(float(response.wet_area)-156.0)<0.00001,"analytic partial displacement independent of collider cover")
		check(absf(float(response.buoyancy_torque))<0.00001,"cover does not create artificial symmetric pitch torque")
		observations.append({"rectangles":cover.size(),"wet_area":response.wet_area,"buoyancy_torque":response.buoyancy_torque,"volume_samples":response.volume_samples})
	metrics.geometry={"free":free,"wall":blocked,"air":air,"hidden":hidden,"covers":observations}

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge"),"actual native adapter available"):
		quit(1)
		return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	witnesses()
	print("PIXELBOATS_HYDRO_GEOMETRY_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_HYDRO_GEOMETRY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


