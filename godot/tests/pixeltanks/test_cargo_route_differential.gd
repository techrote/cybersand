extends SceneTree
# Differential reproduction only. All cases retain the original 240 turns
# and the exact >5 cell displacement predicate. Interventions are diagnostic,
# not admitted product changes.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const CASES: Array[String]=["original","assist_off","firm_departure","scout_control","no_ballast_control"]
var trials: Array[Dictionary]=[]
var errors: Array[String]=[]
func _initialize()->void: call_deferred("_run")
func _run()->void:
	for kind: String in CASES:
		await _trial(kind)
	print("CARGO_ROUTE_DIFFERENTIAL "+JSON.stringify({"application_predecessor":"ba89068f8dd61cc3815e114508a49de61cf25d8b","diagnostic_source":OS.get_environment("GITHUB_SHA"),"errors":errors,"trials":trials}))
	quit(0 if errors.is_empty() and trials.size()==CASES.size() else 1)

func _trial(kind: String)->void:
	var runtime: Node=Runtime.new()
	root.add_child(runtime)
	var model: String="scout" if kind=="scout_control" else "mammoth"
	var definition: Dictionary=Definitions.entry(model,"raycast_virtual")
	if kind=="no_ballast_control": definition["initial_ballast_mass"]=0.0
	if not runtime.configure({"vehicle":model,"definition":definition,"architecture":"raycast_virtual","environment":"cargo_route","extent":Vector2i(8192,1024),"workers":4}):
		errors.append(kind+": configuration "+runtime.last_error)
		runtime.free()
		return
	var initial: Vector2=runtime.observation().position
	var ground: int=roundi(initial.y+46.0)
	if kind=="firm_departure":
		# Only the shallow bearing surface changes; slope, spawn, vehicle,
		# drive/assist sequence, native caps and original route stay identical.
		if not runtime.world.diagnostic_fill_rect(Vector2i(4,ground),Vector2i(512,16),58):
			errors.append(kind+": diagnostic fill refused")
		if not runtime._sync_terrain(): errors.append(kind+": terrain resynchronization refused")
	var turns: Array[Dictionary]=[]
	var total_moves: int=0
	var peak_sink: int=0
	var valid: bool=true
	var supported: int=0
	for turn: int in range(240):
		var before: int=runtime.tick
		var braking: bool=turn<60 or turn>=210
		var enabled: bool=turn>=90 and turn<210 and kind!="assist_off"
		var state: Dictionary=runtime.step({"drive":0.0 if braking else .45,"brake":braking,"terrain_assist":enabled},true)
		var v: Dictionary=state.vehicle
		var r: Dictionary=state.material.get("terramechanics",{})
		valid=valid and not bool(state.failed) and runtime.tick==before+1 and bool(r.get("ok",false))
		valid=valid and int(r.get("examined_cells",99999))<=24576 and int(r.get("removed_cells",999))<=48 and int(r.get("lost_cells",1))==0 and int(r.get("removed_cells",-1))==int(r.get("deposited_cells",-2))
		if not valid:break
		var moved: int=int(r.get("removed_cells",0))
		total_moves+=moved
		supported+=int(int(v.get("contact_count",0))>0)
		var rows: Array[Dictionary]=[]
		for row: Dictionary in runtime.vehicle.raycast_contact_rows():
			if row.track_side!="left":continue
			rows.append({"station":row.station,"point":row.position,"contact":row.contact,"geometric":row.geometric_contact,"normal":row.normal,"extension":row.extension,"normal_load":2.0*float(row.normal_load),"traction":2.0*float(row.traction_applied),"requested":2.0*float(row.traction_requested),"mu":row.terrain_mu,"slip":row.slip,"belt":row.belt_speed,"material":row.material_id,"suppressed":row.native_bearing_suppressed})
		for contact: Dictionary in r.get("contacts",[]):
			peak_sink=maxi(peak_sink,int(contact.get("sinkage_q8",0)))
		var chassis: RigidBody2D=runtime.vehicle.chassis_body()
		var body_state: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(chassis.get_rid())
		var body_contacts: int=body_state.get_contact_count() if body_state!=null else -1
		if turn%5==0 or turn in [59,60,89,90,209,210,239]:
			turns.append({"turn":turn+1,"position":state.position,"rotation":v.rotation,"transport":v.transport_velocity,"slip":v.slip_ratio,"load":v.normal_load_estimate,"mass":v.mass,"assist":v.terrain_assist_scale,"traction":v.traction_force_model,"track":v.track_lab,"hull_contacts":body_contacts,"soil_moves":moved,"soil":r.get("contacts",[]),"rows":rows})
		if turn%60==0:await process_frame
	var final: Dictionary=runtime.observation()
	var travel: float=Vector2(final.position).x-initial.x
	trials.append({"case":kind,"initial":initial,"final":final.position,"travel":travel,"travel_pass":travel>5.0,"turns":runtime.tick,"supported_turns":supported,"native_relocations":total_moves,"peak_sinkage_q8":peak_sink,"valid":valid,"samples":turns})
	print("CARGO_ROUTE_TRIAL "+JSON.stringify({"case":kind,"travel":travel,"native_relocations":total_moves,"peak_sinkage_q8":peak_sink,"valid":valid,"turns":runtime.tick}))
	if not valid or runtime.tick!=240:errors.append(kind+": incomplete coupled turns")
	runtime.close()
	runtime.free()
	await process_frame
