extends "res://tests/pixelflyers/test_aircraft_hydromechanics.gd"
# Independent hydrostatic witness for the Pelican float-loss gate.
#
# The unmodified test_aircraft_hydromechanics.gd gate requires a damaged-float
# attitude change > 0.2 rad. This companion does not weaken or replace it. It
# checks two things the gate assumes, using the same real cases:
#  1. Support comes from displaced volume: at rest, the non-hydro part of the
#     coupling row (legacy Water contact/arrival reaction) carries < 3% of
#     weight, and buoyancy + resistance carry 95-105%.
#  2. An independent quasi-static witness that uses no simulator force: from the
#     actual structure cells, mass and local COM, find the angle at which a flat
#     waterline gives submerged solid area m/rho with the centre of buoyancy
#     under the COM. The witnessed intact-damaged difference must exceed the gate
#     (0.2 rad), and each simulated late mean attitude must lie within 0.15 rad
#     of its witness.
const WITNESS_STEP:=0.01
const WITNESS_SUB:=2
func witness_angle(structure:Dictionary,mass:float,com:Vector2,density:float)->float:
	var size:Vector2i=Vector2i(structure.size[0],structure.size[1]) if structure.size is Array else Vector2i(structure.size)
	var cells:PackedByteArray=PackedByteArray(structure.cells)
	var points:PackedVector2Array=PackedVector2Array()
	for r:int in size.y:
		for q:int in size.x:
			if cells[r*size.x+q]==0:continue
			for a:int in WITNESS_SUB:
				for b:int in WITNESS_SUB:
					points.append(Vector2(q-size.x/2+(a+.5)/WITNESS_SUB,r-size.y/2+(b+.5)/WITNESS_SUB)-com)
	var needed:int=int(round(mass/density*WITNESS_SUB*WITNESS_SUB))
	if needed<=0 or needed>points.size():return NAN
	var previous:=NAN;var previous_angle:=NAN;var best:=NAN;var best_distance:=INF
	var angle:=-1.5
	while angle<=1.5:
		var rotated:=PackedFloat64Array();rotated.resize(points.size())
		var ys:=PackedFloat64Array();ys.resize(points.size())
		var c:=cos(angle);var s:=sin(angle)
		for i:int in points.size():
			rotated[i]=points[i].x*c-points[i].y*s
			ys[i]=points[i].x*s+points[i].y*c
		var sorted:=ys.duplicate();sorted.sort()
		var surface:float=sorted[sorted.size()-needed]
		var sum:=0.0;var count:=0
		for i:int in points.size():
			if ys[i]>=surface:sum+=rotated[i];count+=1
		var moment:=sum/maxf(1.0,count)
		# Stable root: centre of buoyancy moves from left of the COM to right.
		if is_finite(previous) and previous<0.0 and moment>=0.0:
			var root:float=previous_angle+(angle-previous_angle)*(-previous)/(moment-previous)
			if absf(root)<best_distance:best=root;best_distance=absf(root)
		previous=moment;previous_angle=angle
		angle+=WITNESS_STEP
	return best
func support(result:Dictionary)->Dictionary:
	var weight:=float(result.initial.mass)*156.0*DT
	var contact:=0.0;var hydro:=0.0;var angles:Array[float]=[];var n:=0
	for sample:Dictionary in result.trace:
		if int(sample.tick)<300:continue
		var h:Dictionary=sample.hydromechanics
		hydro+=-Vector2(h.impulse).y;contact+=-(Vector2(sample.impulse).y-Vector2(h.impulse).y)
		angles.append(float(sample.state.angle));n+=1
	var mean:=0.0
	for a:float in angles:mean+=a
	return {"contact":contact/maxf(1,n)/weight,"hydro":hydro/maxf(1,n)/weight,"mean_angle":mean/maxf(1,angles.size())}
func run()->void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Actual native aircraft geometry and pinned Rapier required");quit(2);return
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	native_bridge=ClassDB.instantiate(&"CyberDemoBridge")
	scene_owner=Node2D.new();root.add_child(scene_owner)
	PhysicsServer2D.space_set_active(scene_owner.get_world_2d().space,false)
	var density:=float(Aircraft.record("pxf_pelican").hydromechanics.density)
	var witnessed:={}
	var report:={}
	for config:Dictionary in [{"id":"intact_float"},{"id":"damaged_float","damage":true}]:
		var result:=probe(config)
		if not check(not result.has("error"),"case initialisation succeeds "+str(config.id)):continue
		var split:=support(result)
		var com:Vector2=Vector2(result.application_samples[-1].row.local_com)
		var angle:=witness_angle(result.current_structure,float(result.initial.mass),com,density)
		witnessed[config.id]={"witness":angle,"simulated":split.mean_angle}
		report[config.id]={"witness_angle":angle,"simulated_late_mean_angle":split.mean_angle,"contact_support_fraction":split.contact,"hydro_support_fraction":split.hydro,"local_com":[com.x,com.y]}
		check(absf(split.contact)<0.03,"displaced volume, not legacy Water contact, supports the floatplane "+str(config.id)+" contact="+str(split.contact))
		check(split.hydro>0.95 and split.hydro<1.05,"hydro carries the weight at rest "+str(config.id)+" hydro="+str(split.hydro))
		check(is_finite(angle) and absf(split.mean_angle-angle)<0.15,"simulated attitude follows the independent hydrostatic witness "+str(config.id)+" witness="+str(angle)+" simulated="+str(split.mean_angle))
		await process_frame
	if witnessed.size()==2:
		check(absf(float(witnessed.damaged_float.witness)-float(witnessed.intact_float.witness))>0.2,"independent witness predicts the float-loss attitude change the gate requires")
	scene_owner.free()
	print("PIXELFLYERS_HYDROSTATIC_WITNESS="+JSON.stringify({"checks":checks,"failures":failures,"cases":report}))
	quit(0 if failures.is_empty() else 1)
