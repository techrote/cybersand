extends "res://tests/test_pixelboats_hydro_geometry.gd"

# Read-only native support reconstruction. The authored gaps are deliberate
# observation controls; this painting fixture is not a fluid-evolution test.
var cavity_model: String="wet-surface-v1"


func cover_sample(rectangles: Array,position: Vector2,serial: int=1) -> Dictionary:
	var sample: Dictionary=super.cover_sample(rectangles,position,serial)
	sample.bodies[0].hydromechanics["model"]=cavity_model
	return sample


func exterior_water() -> bool:
	return paint_rect(Vector2i(108,100),Vector2i(8,40),3) and paint_rect(Vector2i(141,100),Vector2i(8,40),3)


func measured(sample: Dictionary) -> Dictionary:
	var before: String=world.get_wave_flow_status().water_quantity
	var response: Dictionary=evaluate(sample)
	check(world.get_wave_flow_status().water_quantity==before,"support reconstruction never changes actual World Water quantity")
	return response


func cavity_witnesses() -> void:
	cavity_model="maritime-v2"
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))),"cavity fixture prepares the actual maritime adapter"): return
	if not check(exterior_water(),"known exterior Water authored"): return
	var full: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),2))
	if full.is_empty(): return
	check(absf(float(full.wet_area)-288.0)<0.00001,"complete Water retains exact full submerged displacement")
	check(paint_rect(Vector2i(115,117),Vector2i(1,5),0),"one-cell-wide enclosed wake gap authored")
	var thin: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),3))
	if thin.is_empty(): return
	check(float(thin.wet_area)>0.95*float(full.wet_area) and float(thin.wet_area)<float(full.wet_area)-1.0,"thin exterior gap retains a finite local support deficit without halving whole hull rows")
	check(absf(Vector2(thin.center_of_buoyancy).x-128.0)<0.5,"thin wake gap cannot displace the inferred buoyancy centre across the hull")
	check(int(thin.get("narrow_cavity_gauges",0))>0,"bounded cavity reconstruction reports every affected gauge")
	check(paint_rect(Vector2i(114,117),Vector2i(1,5),0),"two-cell-wide enclosed wake gap authored")
	var wider: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),4))
	check(float(wider.wet_area)<float(thin.wet_area)-1.0 and float(wider.wet_area)>0.90*float(full.wet_area),"larger observed cavities produce larger finite support deficits")
	check(exterior_water() and paint_rect(Vector2i(115,0),Vector2i(1,140),0),"a real continuous air column reaches the surface")
	var surface_air: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),5))
	check(absf(float(surface_air.wet_area)-144.0)<0.00001 and int(surface_air.get("narrow_cavity_gauges",0))==0,"surface-connected air keeps the original bilateral dry-gauge semantics")
	check(exterior_water() and world.water_experiment_fill_rect(Vector2i(108,100),Vector2i(8,40),128,0),"a broad actual partially filled exterior Water field is authored")
	var partial: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),6))
	check(absf(float(partial.wet_area)-144.0*(1.0+128.0/255.0))<0.0001 and int(partial.get("narrow_cavity_gauges",0))==0,"a broad partially filled field retains its measured occupancy")
	check(exterior_water() and world.water_experiment_fill_rect(Vector2i(115,100),Vector2i(1,40),128,0),"a narrow partially filled strip is measured independently")
	var narrow_partial: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),7))
	check(float(narrow_partial.wet_area)>float(partial.wet_area) and float(narrow_partial.wet_area)<float(full.wet_area)-1.0,"narrow partial strips retain a finite measured deficit without extending it across half the hull")
	check(exterior_water() and paint_rect(Vector2i(115,117),Vector2i(1,5),0) and paint_rect(Vector2i(114,100),Vector2i(1,40),1),"a solid wall separates the gap from exterior Water")
	var wall: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),8))
	check(float(wall.wet_area)<0.90*float(full.wet_area) and int(wall.get("narrow_cavity_gauges",0))==0,"cavity reconstruction cannot search through a solid wall")
	check(exterior_water() and paint_rect(Vector2i(115,100),Vector2i(1,40),1),"nearest left gauge is obstructed")
	var obscured: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),9))
	check(absf(float(obscured.wet_area)-288.0)<0.00001 and int(obscured.one_sided_rows)>0,"one observed Water side remains the explicit obscured-gauge fallback")
	check(paint_rect(Vector2i(141,100),Vector2i(1,40),1),"both nearest gauges are obstructed")
	var hidden: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),10))
	check(hidden.wet_area==0.0 and hidden.buoyancy_impulse==Vector2.ZERO,"two unknown gauges still cannot manufacture support")
	check(paint_rect(Vector2i(108,100),Vector2i(8,40),0) and paint_rect(Vector2i(141,100),Vector2i(8,40),0),"both exterior sides are genuinely dry")
	var dry: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),11))
	check(dry.wet_area==0.0 and dry.buoyancy_impulse==Vector2.ZERO,"a deep coordinate alone never supplies Water support")
	var covers: Array=[rectangle,
		[{"center":Vector2(0,-3.5),"size":Vector2(24,5)},{"center":Vector2(0,2.5),"size":Vector2(24,7)}],
		[{"center":Vector2(-9,0),"size":Vector2(6,12)},{"center":Vector2(-3,0),"size":Vector2(6,12)},{"center":Vector2(3,0),"size":Vector2(6,12)},{"center":Vector2(9,0),"size":Vector2(6,12)}]]
	var cover_results: Array=[]
	for cover: Array in covers:
		world=ClassDB.instantiate(&"CyberNativeCellWorld")
		if not check(prepare(cover_sample(cover,Vector2(128,120))) and exterior_water() and paint_rect(Vector2i(115,117),Vector2i(1,5),0),"equivalent compound cover observes the same enclosed gap"): return
		var response: Dictionary=measured(cover_sample(cover,Vector2(128,120),2))
		check(absf(float(response.wet_area)-float(thin.wet_area))<0.00001 and absf(float(response.buoyancy_torque)-float(thin.buoyancy_torque))<0.00001,"bounded cavity support is independent of collider subdivision")
		cover_results.append(response)
	metrics.cavities={"full":full,"thin":thin,"wider":wider,"surface_air":surface_air,"partial":partial,"narrow_partial":narrow_partial,"wall":wall,"obscured":obscured,"hidden":hidden,"dry":dry,"covers":cover_results}


func legacy_partial_control() -> void:
	cavity_model="wet-surface-v1"
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))) and exterior_water() and world.water_experiment_fill_rect(Vector2i(115,100),Vector2i(1,40),128,0),"original one-column partial observation is retained for v1"): return
	var response: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),2))
	check(absf(float(response.wet_area)-144.0*(1.0+128.0/255.0))<0.0001,"legacy partial-column reconstruction remains unchanged")
	metrics.legacy_partial_control=response


func monotonic_refill() -> void:
	cavity_model="maritime-v2"
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))),"monotonic refill fixture prepares"): return
	var values: Array=[]
	var serial: int=2
	for refill_cell: int in range(3):
		var previous: float=0.0
		for quantity: int in [0,1,8,32,64,128,192,254,255]:
			var authored: bool=exterior_water() and paint_rect(Vector2i(113,117),Vector2i(3,5),0)
			if quantity>0: authored=authored and world.water_experiment_fill_rect(Vector2i(115-refill_cell,117),Vector2i(1,5),quantity,0)
			if not check(authored,"actual refill observation is authored"): return
			var response: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),serial))
			serial+=1
			if response.is_empty(): return
			check(float(response.wet_area)>=previous-0.00001,"adding actual Water anywhere in the observed strip never reduces displaced support")
			previous=float(response.wet_area)
			values.append({"refill_cell":refill_cell,"quantity":quantity,"wet_area":response.wet_area,"cavity_gauges":response.get("narrow_cavity_gauges",0)})
	metrics.monotonic_refill=values


func direct_propulsor_control() -> void:
	cavity_model="maritime-v2"
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var sample: Dictionary=cover_sample(rectangle,Vector2(128,120))
	sample.bodies[0]["hydromechanical_probe"]=Vector2(-13,0)
	if not check(prepare(sample),"actual propulsor probe is prepared at the exterior gap"): return
	if not check(exterior_water() and paint_rect(Vector2i(115,117),Vector2i(1,5),0),"only one of three probe columns contains visible Water"): return
	sample=cover_sample(rectangle,Vector2(128,120),2)
	sample.bodies[0]["hydromechanical_probe"]=Vector2(-13,0)
	var response: Dictionary=measured(sample)
	check(absf(float(response.propulsor_wetness)-1.0/3.0)<0.00001 and int(response.narrow_cavity_gauges)>0,"inferred hull support never replaces the propulsor's actual wet blade footprint")
	metrics.direct_propulsor_control=response


func observed_partial_envelope() -> void:
	cavity_model="maritime-v2"
	var records: Array=[]
	for width: int in [4,24]:
		var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(width,4)}]
		var left: int=128-width/2-1
		var right: int=128+width/2+1
		world=ClassDB.instantiate(&"CyberNativeCellWorld")
		if not check(prepare(cover_sample(rectangle,Vector2(128,120))),"short and long hulls prepare against the same measured partial envelope"): return
		var serial: int=2
		for refill_cell: int in range(4):
			var previous: float=0.0
			for quantity: int in [0,1,64,128,192,254,255]:
				var fractions: Array[int]=[59,204,28,189]
				fractions[refill_cell]=quantity
				var authored: bool=paint_rect(Vector2i(left-3,100),Vector2i(4,40),3) and paint_rect(Vector2i(right,100),Vector2i(4,40),3)
				for column: int in range(4):
					if fractions[column]==0: authored=authored and paint_rect(Vector2i(left-column,116),Vector2i(1,9),0)
					else: authored=authored and world.water_experiment_fill_rect(Vector2i(left-column,116),Vector2i(1,9),fractions[column],0)
				if not check(authored,"the fixed local stencil retains its measured mixed partial fractions"): return
				var response: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),serial))
				serial+=1
				if response.is_empty(): return
				var support: float=2.0*float(response.wet_area)/float(width*4)-1.0
				var largest: float=float(fractions.max())/255.0
				check(float(response.wet_area)>=previous-0.00001 and support>=float(fractions[0])/255.0-0.00001 and support<=largest+0.00001,"refilling maximum or nearest samples is monotone and never invents occupancy above the observed envelope")
				previous=float(response.wet_area)
				records.append({"width":width,"refill_cell":refill_cell,"quantity":quantity,"support":support,"observed_maximum":largest,"wet_area":response.wet_area})
	metrics.observed_partial_envelope=records


func submerged_scope() -> void:
	cavity_model="maritime-v2"
	var rectangle: Array=[{"center":Vector2.ZERO,"size":Vector2(24,12)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,96))),"surface-piercing scope control prepares"): return
	if not check(flat_gauges() and paint_rect(Vector2i(115,98),Vector2i(1,3),0),"a local submerged gap sits below a genuinely dry hull top"): return
	var surface: Dictionary=measured(cover_sample(rectangle,Vector2(128,96),2))
	check(not surface.submerged_support_enclosure and surface.narrow_cavity_gauges==0 and absf(float(surface.wet_area)-108.0)<0.00001,"surface-piercing hull keeps its original bilateral free-surface field")
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))) and exterior_water() and paint_rect(Vector2i(115,117),Vector2i(1,5),0) and paint_rect(Vector2i(121,113),Vector2i.ONE,0),"one top-row air cell lies between the three head columns"): return
	var trough: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),2))
	check(not trough.submerged_support_enclosure and trough.narrow_cavity_gauges==0,"complete top-row scan catches an intervening dry trough")
	# Equal-area rectangles have an exact zero centroid, as required by the
	# production owner admission contract, while retaining a solid bow roof.
	var overhang: Array=[{"center":Vector2(0,-2.5),"size":Vector2(24,4)},{"center":Vector2(0,2.5),"size":Vector2(16,6)}]
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(overhang,Vector2(128,120))),"one physical owner prepares a solid overhanging bow"): return
	var full: Dictionary=measured(cover_sample(overhang,Vector2(128,120),2))
	if not check(paint_rect(Vector2i(137,120),Vector2i(1,5),0),"observed depleted pocket is roofed by the same owner's geometry"): return
	var own_roof: Dictionary=measured(cover_sample(overhang,Vector2(128,120),3))
	check(own_roof.submerged_support_enclosure and own_roof.narrow_cavity_gauges>0 and float(own_roof.wet_area)>float(full.wet_area)-8.0 and float(own_roof.wet_area)<float(full.wet_area)-1.0,"submerged own solid roof encloses a finite cavity without reading masked Water")
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(prepare(cover_sample(rectangle,Vector2(128,120))) and exterior_water() and paint_rect(Vector2i(115,117),Vector2i(1,5),0) and paint_rect(Vector2i(115,116),Vector2i.ONE,1),"an independent solid obstruction roofs the pocket"): return
	var foreign_roof: Dictionary=measured(cover_sample(rectangle,Vector2(128,120),2))
	check(foreign_roof.submerged_support_enclosure and foreign_roof.narrow_cavity_gauges==0,"foreign solid roof remains unknown and cannot authorize cavity support")
	metrics.submerged_scope={"surface":surface,"trough":trough,"full_overhang":full,"own_roof":own_roof,"foreign_roof":foreign_roof}


func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge"),"actual native adapter available"):
		quit(1);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	witnesses()
	if failures==0: cavity_witnesses()
	if failures==0: legacy_partial_control()
	if failures==0: monotonic_refill()
	if failures==0: direct_propulsor_control()
	if failures==0: observed_partial_envelope()
	if failures==0: submerged_scope()
	print("PIXELBOATS_HYDRO_CAVITIES_METRICS ",JSON.stringify(plain(metrics)))
	print("PIXELBOATS_HYDRO_CAVITIES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
