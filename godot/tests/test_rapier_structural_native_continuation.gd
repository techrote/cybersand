extends "res://tests/test_rapier_native_replacement.gd"

# The existing native adapter occupies the semantic assembly's single lease.
# Retained-cell replacement resets native time; this is not a complete save.
const Assembly = preload("res://scripts/rapier_semantic_reconstruction.gd")
const EPS := 0.0002
var assemblies: Array[RefCounted] = []
var continuation: Array[Dictionary] = []
var last_packet: Dictionary = {}

class NativeAssembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	const NativeBridge = preload("res://scripts/workbench_physics_bridge.gd")
	func _new_owner() -> RefCounted:
		var bridge = NativeBridge.new()
		bridge.production_owned_requested = true
		return bridge

class FactoryFault extends "res://scripts/rapier_semantic_reconstruction.gd":
	var returned: RefCounted
	func _new_owner() -> RefCounted:
		return returned

func body_spec(id: int, pose: Transform2D, mass: float, inertia: float, com: Vector2, shapes: Array) -> Dictionary:
	return {"id":id,"rest_pose":pose,"pose":pose,"velocity":Vector2.ZERO,"omega":0.0,
		"sleeping":false,"can_sleep":true,"static":false,"mass":mass,"inertia":inertia,"com":com,
		"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.2,"bounce":0.0,
		"layer":1,"mask":0,"ccd":2,"shapes":shapes}

func rectangle(center: Vector2) -> Dictionary:
	return {"kind":"rectangle","data":Vector2(4,9),"pose":Transform2D(0.0,center),"disabled":false}

func initial_spec() -> Dictionary:
	# Explicit parallel-axis mass model for two unequal fragments.
	var intrinsic: float = (4.0*4.0+9.0*9.0)/12.0+0.25
	var inertia: float = intrinsic*4.0+1.5*7.5*7.5+2.5*4.5*4.5
	var hull: Dictionary = body_spec(101,Transform2D(0.0,Vector2(50.5,50.5)),4.0,inertia,
		Vector2(1.5,0.5),[rectangle(Vector2(-6,0)),rectangle(Vector2(6,0))])
	hull.velocity=Vector2(0.25,-0.125)
	hull.omega=0.15
	return {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,"bodies":[hull],"joints":[]}

func split_spec(witness: Dictionary, omit_rotation: bool = false) -> Dictionary:
	var result: Dictionary = witness.duplicate(true)
	var hull: Dictionary = witness.bodies[0]
	var source_com: Vector2 = hull.pose*Vector2(hull.com)
	result.bodies=[]
	for index: int in range(2):
		var pose: Transform2D = hull.pose*Transform2D(0.0,Vector2(-6 if index==0 else 6,0))
		var mass: float = 1.5 if index==0 else 2.5
		var fragment: Dictionary = body_spec(101 if index==0 else 103,pose,mass,
			mass*((4.0*4.0+9.0*9.0)/12.0+0.25),Vector2(0,0.5),[rectangle(Vector2.ZERO)])
		fragment.velocity=hull.velocity
		var arm: Vector2 = pose*Vector2(fragment.com)-source_com
		if not omit_rotation:fragment.velocity+=Vector2(-arm.y,arm.x)*float(hull.omega)
		fragment.omega=hull.omega
		result.bodies.append(fragment)
	return result

func mechanical_totals(value: RefCounted, origin: Vector2) -> Dictionary:
	var linear:=Vector2.ZERO
	var angular:float=0.0
	var mass:float=0.0
	for description:Dictionary in value._spec.bodies:
		var rid:RID=value._bodies[description.id].get_rid()
		var pose:Transform2D=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity:Vector2=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega:float=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var body_mass:float=PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)
		var inertia:float=PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)
		var local_com:Vector2=PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
		linear+=velocity*body_mass
		angular+=omega*inertia+(pose*local_com-origin).cross(velocity*body_mass)
		mass+=body_mass
	return {"mass":mass,"linear":linear,"angular":angular}

func stage_cohort(epoch:int,specification:Dictionary,current:Dictionary={},structural:bool=false)->Dictionary:
	var candidate:RefCounted=NativeAssembly.new()
	assemblies.append(candidate)
	var staged:Dictionary
	if structural:
		var witness:Dictionary=current.candidate.capture(frontier(current,false,false)).state
		staged=candidate.stage_transaction(self,witness,specification)
	else:staged=candidate.stage(self,specification)
	if not check(staged.get("ok",false),"semantic native cohort stages: "+str(staged)):return {}
	var bodies:Array[RigidBody2D]=[]
	var rigs:Array=[]
	var definitions:Array=[]
	var drives:Array[bool]=[]
	for row:Dictionary in candidate._spec.bodies:
		var body:RigidBody2D=candidate._bodies[row.id]
		bodies.append(body)
		var rig:=Rig.new()
		rig.body=body
		rig.rectangles=[]
		for shape:Dictionary in row.shapes:rig.rectangles.append({"center":shape.pose.origin,"size":shape.data})
		rigs.append(rig)
		definitions.append({"instance_id":row.id,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0}})
		drives.append(false)
	var owner:RefCounted=candidate._owner
	if not check(owner.configure_instances(definitions,rigs,epoch)==OK,"same leased owner admits native compound roster"):
		candidate.retire()
		return {}
	var value:Dictionary={"candidate":candidate,"owner":owner,"view":candidate._view,"bodies":bodies,
		"drives":drives,"epoch":epoch,"mode":1 if bodies.size()==1 else 2,"sample":owner.pack_sample(drives)}
	check(not candidate.advance().get("accepted",false),"prepared native candidate has no active integration authority")
	check(int((get_meta(Assembly.Owner.LEASES_META,{}) as Dictionary).get(candidate._view.world_2d.space.get_id(),0))
		==owner.generation(),"reconstruction and native sampling share exactly one lease")
	return value

func prepare(value:Dictionary,retained:bool,invalid:String="")->int:
	var sample:Dictionary=value.sample.duplicate(true)
	var physical_states:PackedFloat32Array=value.owner.pack_body_states()
	match invalid:
		"geometry":sample.geometry[2]=0.5
		"origin":physical_states[1]+=1.0
		"com":sample.bodies[0].local_com+=Vector2(0.5,0)
	var options:Dictionary={"workbench_extent":Vector2i(256,256),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample,"region":PackedInt32Array([0,0,256,256]),"intent":"exploratory",
		"definition_hash":checked.hash,"workbench_worker_threads":1,"workbench_retain_cells":retained,"initial_bodies":physical_states}
	return adapter.prepare_liquid_world(native,
		PackedInt32Array() if retained else PackedInt32Array([5,5,1,1,1,18,10,2,2,2,45,55,1,1,3,57,55,1,1,3]),
		checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array() if retained else PackedInt32Array([45,55,1,1,64,7,57,55,1,1,97,11]),adapter.default_liquid_policy(),options)

func factory_refusals(current:Dictionary)->void:
	var state:Dictionary=current.candidate.capture().state
	for treatment:String in ["null","wrong_type","live_owner"]:
		var bad:=FactoryFault.new()
		assemblies.append(bad)
		if treatment=="wrong_type":bad.returned=RefCounted.new()
		if treatment=="live_owner":bad.returned=current.owner
		var before:Dictionary=current.candidate.observe()
		var result:Dictionary=bad.stage(self,state)
		check(not result.get("ok",false) and result.get("reason")=="owner_factory","factory "+treatment+" refuses foreign authority")
		check(current.candidate.observe()==before and current.owner.is_initialized(),"factory "+treatment+" preserves active owner")
		check(bad.resources().retired and not bad.resources().active,"factory "+treatment+" closes its own candidate")

func turn(value:Dictionary,evolve_native:bool)->void:
	var sampled:Dictionary=value.owner.pack_sample(value.drives)
	check(native.prepare_workbench_coupling(sampled.states,sampled.geometry,sampled.bodies,sampled.session,sampled.epoch,true),
		"current semantic cohort prepares real native response")
	if evolve_native:check(native.simulation_tick(),"native material turn actually executes")
	var packet:Dictionary=native.workbench_coupling_results()
	if not check(packet.get("valid",false) and packet.rows.size()==value.bodies.size(),"native response covers reconstructed roster"):return
	if not last_packet.is_empty():
		sequence+=1
		var before:Array=physical(value)
		check(value.owner.apply_packet(sequence,last_packet)==0 and value.owner.last_application.refusal=="owner_or_response"
			and physical(value)==before,"old native epoch cannot reach reconstructed logical IDs")
	sequence+=1
	value.owner.apply_packet(sequence,packet)
	check(value.owner.last_application.accepted and value.owner.last_application.bodies.all(
		func(row:Dictionary)->bool:return not row.has("refusal")),"native response admitted after structural replacement")
	if int(value.epoch) <= 2:
		check(value.owner.last_results_applied() > 0,
			"initial compound and first split receive a nonzero native mechanical response")
	var expected:Array[Dictionary]=[]
	var commands:Array=[]
	for index:int in range(value.bodies.size()):
		var body:RigidBody2D=value.bodies[index]
		var row:Dictionary=value.candidate._spec.bodies[index]
		var rid:RID=body.get_rid()
		var pose:Transform2D=PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var impulse:=Vector2(0.25+index*0.1,-0.5)
		var offset:Vector2=Vector2(1.5,-2.0).rotated(pose.get_rotation())
		var world_com_offset:Vector2=Vector2(row.com).rotated(pose.get_rotation())
		expected.append({"linear":Vector2(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY))+impulse/float(row.mass),
			"angular":float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))+(offset-world_com_offset).cross(impulse)/float(row.inertia)})
		commands.append({"kind":"impulse_at","body_id":row.id,"impulse":impulse,"offset":offset})
	var envelope:Dictionary={"generation":value.candidate.generation(),"sequence":int(value.owner.command_status().accepted_sequence)+1,
		"target_step":value.owner.next_step(),"commands":commands}
	check(value.candidate.submit_commands(envelope).get("accepted",false),"reconstructed owner admits fresh off-centre controls")
	check(value.candidate.advance().get("accepted",false),"native response and controls complete one mechanical turn")
	for index:int in range(value.bodies.size()):
		var rid:RID=value.bodies[index].get_rid()
		check(Vector2(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).distance_to(expected[index].linear)<EPS
			and absf(float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))-float(expected[index].angular))<EPS,
			"actual first continued response uses current mass, COM and inertia")
	check(value.candidate.capture(frontier(value,false,false)).get("ok",false),"acknowledged native/mechanical frontier permits continuation")
	continuation.append({"epoch":value.epoch,"native_tick":native.get_tick_index(),"physics_step":value.owner.manual_step_count(),
		"bodies":value.bodies.size(),"native_applied":value.owner.last_results_applied(),"generation":value.candidate.generation()})
	last_packet=packet

func run()->void:
	owned=true
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	native=ClassDB.instantiate(&"CyberNativeCellWorld")
	adapter=ClassDB.instantiate(&"CyberDemoBridge")
	check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(256,256),"workers":1}),"native host initializes")
	var current:Dictionary=stage_cohort(1,initial_spec())
	if current.is_empty():
		await finish_continuation()
		return
	check(current.candidate.activate().get("ok",false),"initial compound activates without a second owner")
	var token:int=prepare(current,false)
	if not check(token>0 and adapter.commit_liquid_world(native,token),"initial native compound admission commits"):
		await finish_continuation()
		return
	factory_refusals(current)
	turn(current,false)
	for cycle:int in range(4):
		var captured:Dictionary=current.candidate.capture(frontier(current,false,false))
		if not check(captured.get("ok",false),"completed source capture available"):break
		var witness:Dictionary=captured.state
		var specification:Dictionary=split_spec(witness) if cycle==0 else witness
		var origin:Vector2=witness.bodies[0].pose*Vector2(witness.bodies[0].com)
		var conserved:Dictionary=mechanical_totals(current.candidate,origin)
		var candidate:Dictionary=stage_cohort(cycle+2,specification,current,cycle==0)
		if candidate.is_empty():break
		var material_before:Array=payload()
		var old_physics:Array=physical(current)
		for invalid:String in ["geometry","origin","com"]:
			check(prepare(candidate,true,invalid)==0 and payload()==material_before and physical(current)==old_physics,
				"invalid native "+invalid+" retains both live owners")
		token=prepare(candidate,true)
		if not check(token>0,"replacement native roster prepares privately"):break
		check(candidate.candidate.activate(current.candidate,frontier(current,false,true)).get("reason")=="previous_capture_refused"
			and physical(current)==old_physics,"pending native replacement refuses mechanical activation")
		check(adapter.commit_liquid_world(native,token) and payload()==material_before,
			"retained native replacement preserves every material/state/temperature byte")
		check(candidate.candidate.activate(current.candidate,frontier(current,false,false)).get("ok",false),
			"same serialized host turn activates prepared mechanics")
		if cycle==0:
			var after:Dictionary=mechanical_totals(candidate.candidate,origin)
			check(absf(after.mass-conserved.mass)<EPS and Vector2(after.linear).distance_to(conserved.linear)<EPS
				and absf(after.angular-conserved.angular)<EPS,"authored split retains independent linear and angular momentum totals")
			var omitted:RefCounted=NativeAssembly.new()
			assemblies.append(omitted)
			check(omitted.stage(self,split_spec(witness,true)).get("ok",false),"deliberately nonconserving authored control stages")
			var negative:Dictionary=mechanical_totals(omitted,origin)
			check(absf(negative.angular-conserved.angular)>1.0,"momentum witness detects omitted rotational split velocity")
			omitted.retire()
		current=candidate
		turn(current,true)
	await finish_continuation()

func finish_continuation()->void:
	for candidate:RefCounted in assemblies:candidate.retire()
	await process_frame
	await process_frame
	for candidate:RefCounted in assemblies:check(candidate.retire().get("complete",false),"all semantic native candidates close resources")
	check((get_meta(Assembly.Owner.LEASES_META,{}) as Dictionary).is_empty(),"all semantic native leases retire")
	check(continuation.size()==5,"compound split and three semantic reconstructions all continue")
	print("RAPIER_STRUCTURAL_NATIVE_CONTINUATION ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"turns":continuation,"scope":"explicit authored split; retained native cells, fresh epoch and real continued response; no complete save or arbitrary topology claim"}))
	quit(0 if failures.is_empty() else 1)
