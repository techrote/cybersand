extends SceneTree

# Exercise the production Drop Weight planner, native material ownership and
# actual Rapier mass/motion. The recorder ends at the retained-World apply fence;
# reconstruction uses the same COM correction as SharedWorkbench.apply().
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const FlightWorkbench = preload("res://scripts/pixelflyers/workbench_flight.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const DT := 1.0/60.0

class RecorderHost extends RefCounted:
	var physical_actor_session: Node = null
	var world_extent := Vector2i(512,512)
	var paused := true

class RecorderPhysicalSpace extends Node2D:
	# This planner fixture owns one actual Rapier space incarnation. It stops
	# at the retained-World apply fence; full host generation/adoption is
	# independently exercised by test_airframe_coupled_destruction.gd.
	var epoch := 1
	func capture_aircraft_state(_id: int) -> Dictionary:
		return {}

class RecorderWorkbench extends Control:
	var host: RefCounted
	var applied: Dictionary = {}
	var proposed: Dictionary = {}
	var motion: Dictionary = {}
	var message := ""

	func selected_id() -> int:
		return 1

	func actor(candidate: Dictionary, id: int) -> Dictionary:
		for item: Dictionary in candidate.get("actors",[]):
			if int(item.id)==id: return item
		return {}

	func body_state(id: int) -> Dictionary:
		return motion.duplicate(true) if id==1 else {}

	func refuse(reason: String) -> bool:
		message = reason
		return false

	func apply(candidate: Dictionary, _preserve: bool = false, _reset_id: int = 0,
			_convert_liquid: bool = false, _resume: bool = false,
			_generated: Dictionary = {}, _baseline: Dictionary = {},
			_staged_water: bool = true) -> bool:
		proposed = candidate.duplicate(true)
		return true

var checks := 0
var failures: Array[String] = []
var records: Array = []
var tiny_records: Array = []
var scene_owner: Node2D
var policy := PackedInt32Array()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PIXELFLYERS_DROP_WEIGHT: "+label)
	return ok

func observe(body: RigidBody2D) -> Dictionary:
	var rid := body.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position":pose.origin,"rotation":pose.get_rotation(),
		"linear_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity":float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"mass":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),
		"inertia":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)),
		"center_of_mass":body.center_of_mass}

func create_rig(model: String, state: Dictionary, position: Vector2, angle: float,
		velocity: Vector2, omega: float, physical_owner: Node2D = null) -> Node2D:
	var rig := Rig.new()
	var parent: Node2D = scene_owner if physical_owner==null else physical_owner
	parent.add_child(rig)
	var result: Error = rig.configure(Aircraft.definition(model,state),position,0,1,-1,{},false,angle)
	if not check(result==OK,"actual native/Rapier owner configures "+model):
		rig.free()
		return null
	var body: RigidBody2D = rig.bodies()[0]
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,velocity)
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,omega)
	return rig

func fixture(model: String, mass: float, offset: Vector2, angle: float,
		omega: float, position := Vector2(220,220), isolated: bool = false,
		override_state: Dictionary = {}) -> Dictionary:
	var state := Aircraft.initial_state(model) if override_state.is_empty() else override_state.duplicate(true)
	state.ballast = mass
	state.ballast_offset = [offset.x,offset.y]
	var viewport: SubViewport
	var physical_owner: Node2D = scene_owner
	if isolated:
		viewport = SubViewport.new()
		viewport.size = Vector2i(2,2)
		viewport.disable_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.world_2d = World2D.new()
		scene_owner.add_child(viewport)
		physical_owner = RecorderPhysicalSpace.new()
		viewport.add_child(physical_owner)
	var rig := create_rig(model,state,position,angle,Vector2(31,-12),omega,physical_owner)
	if rig==null:
		if is_instance_valid(viewport): viewport.free()
		return {}
	var bench := RecorderWorkbench.new()
	bench.host = RecorderHost.new()
	bench.host.physical_actor_session = physical_owner
	scene_owner.add_child(bench)
	bench.applied = Setup.fresh(policy,Vector2i(512,512))
	var actor: Dictionary = Setup.instance(model,1,position)
	actor.pixelflyers = state.duplicate(true)
	actor.spawn_rotation_degrees = rad_to_deg(angle)
	bench.applied.actors = [actor]
	bench.applied.next_id = 2
	bench.applied.selected = 1
	bench.applied.sandbox_capacity = {"version":1,"logical_limit":4,"body_limit":8,"proxy_limit":512}
	bench.motion = observe(rig.bodies()[0])
	var flight := FlightWorkbench.new()
	flight.mount(bench)
	check(Setup.validate(bench.applied,false).is_empty(),"drop fixture passes actual setup validation")
	return {"bench":bench,"flight":flight,"rig":rig,"state":state,"viewport":viewport,"physical_owner":physical_owner}

func dispose(f: Dictionary) -> void:
	if f.is_empty(): return
	if is_instance_valid(f.rig):
		f.rig.close()
		f.rig.free()
	if is_instance_valid(f.bench): f.bench.free()
	if is_instance_valid(f.viewport): f.viewport.free()

func world_com(state: Dictionary) -> Vector2:
	return Vector2(state.position)+Vector2(state.center_of_mass).rotated(float(state.rotation))

func quantities(states: Array, reference: Vector2) -> Dictionary:
	var total_mass := 0.0
	var weighted := Vector2.ZERO
	var momentum := Vector2.ZERO
	var angular_momentum := 0.0
	var kinetic_energy := 0.0
	for state: Dictionary in states:
		var mass: float = state.mass
		var center := world_com(state)
		var velocity: Vector2 = state.linear_velocity
		var omega: float = state.angular_velocity
		total_mass += mass
		weighted += mass*center
		momentum += mass*velocity
		angular_momentum += float(state.inertia)*omega+(center-reference).cross(mass*velocity)
		kinetic_energy += 0.5*mass*velocity.length_squared()+0.5*float(state.inertia)*omega*omega
	return {"mass":total_mass,"center":weighted/total_mass,"momentum":momentum,
		"angular_momentum":angular_momentum,"kinetic_energy":kinetic_energy}

func release_case(model: String, mass: float, offset: Vector2, angle: float, omega: float) -> void:
	var f := fixture(model,mass,offset,angle,omega)
	if f.is_empty(): return
	var bench: Control = f.bench
	var original: Dictionary = bench.applied.duplicate(true)
	var before: Dictionary = observe(f.rig.bodies()[0])
	var accepted: bool = f.flight._commit_edit("drop_weight",{},false)
	if not check(accepted,"production Drop Weight transaction accepted "+model+": "+bench.message):
		dispose(f)
		return
	check(bench.applied==original,"planner retains original owner state until apply")
	if not check(bench.proposed.actors.size()==2,"accepted drop proposes exactly one new body"):
		dispose(f)
		return
	var parent: Dictionary = bench.proposed.actors[0]
	var child: Dictionary = bench.proposed.actors[1]
	check(float(parent.pixelflyers.ballast)==0.0,"source ballast leaves parent")
	check(parent.pixelflyers.structure==original.actors[0].pixelflyers.structure
		and parent.pixelflyers.payload==original.actors[0].pixelflyers.payload,
		"release does not fabricate loss from structural cells or cargo")
	var native := Structure.new()
	check(bool(native.restore(child.pixelflyers.structure).get("accepted",false)),"released material owner restores")
	var geometry := native.snapshot()
	check(geometry.size==Structure.BALLAST_SIZE and int(geometry.occupied_cells)==16,
		"released body consists of sixteen actual native material cells")
	var metal_cells := 0
	for material: int in geometry.cells:
		if material==28: metal_cells += 1
	check(metal_cells==16,"every released material cell is Metal")
	check(is_equal_approx(float(geometry.mass),mass)
		and is_equal_approx(float(geometry.inertia),mass*8.0/3.0),
		"released geometry has the stored mass and exact uniform-square inertia")
	var expected_position: Vector2 = Vector2(before.position)+offset.rotated(float(before.rotation))
	check(Setup.point(child.spawn).distance_to(expected_position)<0.0001,
		"new body appears at the actual stored ballast rack")
	var parent_definition := Aircraft.definition(str(parent.model),parent.pixelflyers)
	var new_center: Vector2 = parent_definition.parts[0].center_of_mass
	var parent_velocity := Structure.velocity_after_com_shift(before.linear_velocity,float(before.angular_velocity),
		float(before.rotation),before.center_of_mass,new_center)
	# SharedWorkbench applies this same retained-owner correction; the fragment
	# velocity below comes directly from the production transaction proposal.
	f.rig.close()
	f.rig.free()
	var remaining := create_rig(str(parent.model),parent.pixelflyers,before.position,
		float(before.rotation),parent_velocity,float(before.angular_velocity))
	var released := create_rig(str(child.model),child.pixelflyers,Setup.point(child.spawn),
		deg_to_rad(float(child.spawn_rotation_degrees)),Setup.point(child.pixelflyers_motion.velocity),
		float(child.pixelflyers_motion.angular_velocity))
	if remaining==null or released==null:
		if is_instance_valid(remaining): remaining.close(); remaining.free()
		if is_instance_valid(released): released.close(); released.free()
		bench.free()
		return
	var after_parent := observe(remaining.bodies()[0])
	var after_child := observe(released.bodies()[0])
	check(is_equal_approx(float(after_parent.mass),float(parent_definition.parts[0].mass))
		and is_equal_approx(float(after_child.mass),mass),"actual Rapier owners carry the decomposed mass")
	var reference := world_com(before)
	var initial := quantities([before],reference)
	var final := quantities([after_parent,after_child],reference)
	var momentum_error: float = Vector2(final.momentum).distance_to(initial.momentum)
	var angular_error := absf(float(final.angular_momentum)-float(initial.angular_momentum))
	var energy_error := absf(float(final.kinetic_energy)-float(initial.kinetic_energy))
	check(is_equal_approx(float(final.mass),float(initial.mass)),"release conserves mechanical mass")
	check(Vector2(final.center).distance_to(initial.center)<0.0001,"release preserves assembly centre of mass")
	check(momentum_error<maxf(0.001,Vector2(initial.momentum).length()*0.00002),"release conserves linear momentum")
	check(angular_error<maxf(0.01,absf(float(initial.angular_momentum))*0.0001),"release conserves angular momentum")
	check(energy_error<maxf(0.01,float(initial.kinetic_energy)*0.0001),"release does not inject kinetic energy")
	released.advance({"pixelflyers":{"thrust":1.0,"torque":1.0,"boost":true}},DT,true)
	var forces: Dictionary = released._flight_forces
	check(bool(forces.get("valid",false)) and Vector2(forces.get("lift",Vector2.INF)).is_zero_approx()
		and Vector2(forces.get("thrust",Vector2.INF)).is_zero_approx(),
		"inert released weight does not inherit aircraft wing lift or propulsion")
	released.cancel()
	records.append({"model":model,"ballast":mass,"rack":[offset.x,offset.y],"angle":angle,"omega":omega,
		"mass_before":initial.mass,"mass_after":final.mass,"momentum_error":momentum_error,
		"angular_momentum_error":angular_error,"kinetic_energy_error":energy_error})
	remaining.close()
	remaining.free()
	released.close()
	released.free()
	bench.free()

func tiny_angular_oracle(body: RigidBody2D, expected_inertia: float, label: String) -> Dictionary:
	var rid := body.get_rid()
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2.ZERO)
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0)
	var before := observe(body)
	var impulse := expected_inertia*0.5
	PhysicsServer2D.body_apply_torque_impulse(rid,impulse)
	ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",body.get_world_2d().space,DT)
	ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",body.get_world_2d().space)
	var after := observe(body)
	var delta := float(after.angular_velocity)-float(before.angular_velocity)
	var expected_energy := 0.5*impulse*impulse/expected_inertia
	var observed_energy := 0.5*float(after.inertia)*float(after.angular_velocity)*float(after.angular_velocity)
	check(absf(delta-0.5)<0.00001,label+" actual first angular impulse uses native inertia")
	check(absf(observed_energy-expected_energy)<maxf(0.0000000001,expected_energy*0.0001),
		label+" actual rotational energy agrees with native geometry")
	return {"impulse":impulse,"expected_delta_omega":0.5,"actual_delta_omega":delta,
		"expected_rotational_energy":expected_energy,"actual_rotational_energy":observed_energy}

func tiny_fragment_case() -> void:
	var initial_state := Aircraft.initial_state("pxf_wisp")
	var scale := float(initial_state.structure.mass_scale)
	var cells := PackedByteArray()
	cells.resize(12*4)
	for y: int in 4:
		for x: int in 4: cells[y*12+x] = 7
	for y: int in range(1,3):
		for x: int in range(8,10): cells[y*12+x] = 7
	var native := Structure.new()
	if not check(bool(native.configure(Vector2i(12,4),cells,[],scale).get("accepted",false)),
			"native disconnected specimen uses the actual WISP material scale"): return
	initial_state.structure = native.export_state()
	initial_state.flight.gravity = 0.0
	initial_state.flight.max_thrust = 0.0
	initial_state.flight.torque = 0.0
	initial_state.flight.wing_area = 0.0
	initial_state.flight.surfaces = []
	var f := fixture("pxf_wisp",0.0,Structure.BALLAST_DEFAULT_OFFSET,0.37,3.0,Vector2(128,128),false,initial_state)
	if f.is_empty(): return
	var bench: Control = f.bench
	var before := observe(f.rig.bodies()[0])
	var physical_session: Node = bench.host.physical_actor_session
	bench.host.physical_actor_session = null
	check(not f.flight._commit_edit("fragment",{},false) and bench.proposed.is_empty(),
		"missing physical generation refuses breakup without changing material custody")
	bench.host.physical_actor_session = physical_session
	if not check(f.flight._commit_edit("fragment",{},false),"production extraction admits a four-cell material fragment / "+bench.message):
		dispose(f)
		return
	if not check(bench.proposed.actors.size()==2,"tiny extraction creates exactly two independent material owners"):
		dispose(f)
		return
	var parent: Dictionary = bench.proposed.actors[0]
	var child: Dictionary = bench.proposed.actors[1]
	var fragment := Structure.new()
	if not check(bool(fragment.restore(child.pixelflyers.structure).get("accepted",false)),"tiny fragment restores exact native cells"):
		dispose(f)
		return
	var geometry := fragment.snapshot()
	check(int(geometry.occupied_cells)==4 and float(geometry.inertia)>=0.000000001 and float(geometry.inertia)<0.01,
		"four Wood cells have an admitted positive inertia below the former artificial floor")
	for property: String in ["mass","inertia"]:
		for unsupported: float in [0.0000000005,0.000005]:
			var invalid := {"valid":true,"mass":float(geometry.mass),"inertia":float(geometry.inertia),
				"center_of_mass":geometry.center_of_mass}
			invalid[property] = unsupported
			check(not Aircraft.mechanical_admission_error(geometry,invalid).is_empty(),
				"catalogue rejects "+property+" outside native or pinned-backend reciprocal admission")
	var parent_definition := Aircraft.definition(str(parent.model),parent.pixelflyers)
	var child_definition := Aircraft.definition(str(child.model),child.pixelflyers)
	check(absf(float(child_definition.parts[0].inertia)-float(geometry.inertia))<float(geometry.inertia)*0.00001,
		"tiny physical definition preserves native inertia without substitution")
	var parent_velocity := Structure.velocity_after_com_shift(before.linear_velocity,float(before.angular_velocity),
		float(before.rotation),before.center_of_mass,parent_definition.parts[0].center_of_mass)
	f.rig.close()
	f.rig.free()
	var remaining := create_rig(str(parent.model),parent.pixelflyers,before.position,float(before.rotation),
		parent_velocity,float(before.angular_velocity))
	var released := create_rig(str(child.model),child.pixelflyers,Setup.point(child.spawn),
		deg_to_rad(float(child.spawn_rotation_degrees)),Setup.point(child.pixelflyers_motion.velocity),
		float(child.pixelflyers_motion.angular_velocity))
	if remaining==null or released==null:
		if is_instance_valid(remaining): remaining.close(); remaining.free()
		if is_instance_valid(released): released.close(); released.free()
		bench.free()
		return
	var after_parent := observe(remaining.bodies()[0])
	var after_child := observe(released.bodies()[0])
	check(absf(float(after_child.inertia)-float(geometry.inertia))<float(geometry.inertia)*0.00001,
		"actual tiny Rapier body preserves native inertia")
	var initial := quantities([before],world_com(before))
	var final := quantities([after_parent,after_child],world_com(before))
	var angular_error := absf(float(final.angular_momentum)-float(initial.angular_momentum))
	var energy_error := absf(float(final.kinetic_energy)-float(initial.kinetic_energy))
	check(Vector2(final.momentum).distance_to(initial.momentum)<0.00001,"tiny extraction preserves linear momentum")
	check(angular_error<0.0001,"tiny extraction preserves angular momentum without invented inertia")
	check(energy_error<0.0001,"tiny extraction does not inject rotational energy")
	var first_impulse := tiny_angular_oracle(released.bodies()[0],float(geometry.inertia),"detached fragment")
	remaining.close()
	remaining.free()
	released.close()
	released.free()
	bench.free()
	# A second real owner exercises the live inventory acknowledgement path,
	# which previously applied the same 0.01 floor even after a correct spawn.
	var cargo := Payload.new()
	if not check(cargo.configure({"material":2,"capacity":1,"stock":1,"mass_per_cell":0.001,
			"local_offset":[geometry.center_of_mass.x,geometry.center_of_mass.y]}).is_empty(),
			"tiny fragment configures one real Sand inventory cell"): return
	var loaded_state: Dictionary = child.pixelflyers.duplicate(true)
	loaded_state.payload = cargo.snapshot()
	var loaded := create_rig(str(child.model),loaded_state,Vector2(300,180),0.37,Vector2(31,-12),3.0)
	if loaded==null: return
	var native_world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(native_world!=null and not native_world.has_failed(),"actual native World exists for tiny cargo transfer"):
		loaded.close()
		loaded.free()
		return
	var transfer := cargo.release_cells(native_world,Vector2i(1024,1024),[Vector2i(80,80)])
	check(int(transfer.get("accepted",0))==1 and int(native_world.material_at(80,80))==2,
		"tiny cargo leaves inventory only after an actual native Sand write")
	check(loaded.accept_payload({"state":cargo.snapshot(),"receipt":transfer},1),
		"actual completed cargo transfer updates tiny physical mass")
	var unloaded := observe(loaded.bodies()[0])
	check(absf(float(unloaded.mass)-float(geometry.mass))<float(geometry.mass)*0.00001
		and absf(float(unloaded.inertia)-float(geometry.inertia))<float(geometry.inertia)*0.00001,
		"live payload acknowledgement preserves the tiny native mass and inertia")
	var after_transfer_impulse := tiny_angular_oracle(loaded.bodies()[0],float(geometry.inertia),"unloaded fragment")
	loaded.close()
	loaded.free()
	tiny_records.append({"material":7,"occupied_cells":geometry.occupied_cells,"mass_scale":scale,
		"native_mass":geometry.mass,"native_inertia":geometry.inertia,
		"angular_momentum_error":angular_error,"kinetic_energy_error":energy_error,
		"fragment_impulse":first_impulse,"live_transfer_impulse":after_transfer_impulse,"actual_transfer":transfer})

func refusal_case(kind: String) -> void:
	var offset := Vector2(-14,-1) if kind=="airframe_overlap" else Structure.BALLAST_DEFAULT_OFFSET
	var position := Vector2(220,492) if kind=="canvas_bounds" else Vector2(220,220)
	var f := fixture("pxf_wisp",0.0 if kind=="zero_mass" else 2.0,offset,0.0,0.0,position,kind=="provisional_space_obstruction")
	if f.is_empty(): return
	var bench: Control = f.bench
	match kind:
		"logical_capacity": bench.applied.sandbox_capacity.logical_limit = 1
		"body_capacity": bench.applied.sandbox_capacity.body_limit = 1
		"proxy_capacity":
			var usage: Dictionary = Setup.ActorCatalog.resource_usage(bench.applied.actors)
			bench.applied.sandbox_capacity.proxy_limit = int(usage.proxies)
	var obstacle: StaticBody2D
	if kind in ["physical_obstruction","provisional_space_obstruction"]:
		obstacle = StaticBody2D.new()
		obstacle.position = position+offset
		obstacle.collision_layer = 1
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8,8)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		obstacle.add_child(collider)
		f.physical_owner.add_child(obstacle)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",f.physical_owner.get_world_2d().space,DT)
		ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",f.physical_owner.get_world_2d().space)
		bench.motion = observe(f.rig.bodies()[0])
	var original: Dictionary = bench.applied.duplicate(true)
	var before: Dictionary = observe(f.rig.bodies()[0])
	check(not f.flight._commit_edit("drop_weight",{},false),"production release refuses "+kind)
	check(bench.proposed.is_empty() and bench.applied==original,"refused release retains sole material/mass ownership "+kind)
	check(observe(f.rig.bodies()[0])==before,"refused release leaves actual physical state unchanged "+kind)
	if is_instance_valid(obstacle): obstacle.free()
	dispose(f)

func finish(started: int) -> void:
	var result := {"suite":"pixelflyers_actual_drop_weight","checks":checks,"failures":failures,
		"passed":failures.is_empty(),"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"cases":records,"tiny_fragments":tiny_records,"scope":"Production Drop Weight and tiny-fragment planning, actual native material ownership, one-cell native cargo transfer and Rapier mass/motion; no full Workbench World or physical Windows acceptance."}
	var path := OS.get_environment("PIXELFLYERS_DROP_WEIGHT_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t"))
	print("PIXELFLYERS_DROP_WEIGHT_REPORT="+JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	var started := Time.get_ticks_usec()
	if not check(ClassDB.class_exists(&"CyberAircraftStructure") and ClassDB.class_exists(&"RapierPhysicsServer2D"),
		"native structure and pinned Rapier are available"):
		finish(started)
		return
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(bridge!=null and bridge.has_method(&"default_liquid_policy"),"native setup policy interface is available"):
		finish(started)
		return
	policy = bridge.call(&"default_liquid_policy")
	scene_owner = RecorderPhysicalSpace.new()
	root.add_child(scene_owner)
	check(Structure.ballast_mass_properties(-1.0,Vector2.ZERO).is_empty(),"negative ballast refuses")
	check(Structure.ballast_mass_properties(INF,Vector2.ZERO).is_empty(),"nonfinite ballast refuses")
	var outside := Aircraft.initial_state("pxf_wisp")
	outside.ballast = 20.0
	outside.ballast_offset = [64.0,64.0]
	check(not Aircraft.validate_state(outside,"pxf_wisp").is_empty(),
		"saved ballast cannot push COM-relative geometry past native admission")
	check(Aircraft.definition("pxf_wisp",outside).is_empty(),
		"invalid saved ballast never produces a physical definition")
	var cargo := Payload.new()
	check(cargo.configure({"capacity":32768,"stock":0,"mass_per_cell":100.0}).is_empty(),
		"bounded inventory descriptor can represent an empty high-capacity compartment")
	var excessive := Aircraft.initial_state("pxf_nimbus")
	excessive.payload = cargo.snapshot()
	check(not Aircraft.validate_state(excessive,"pxf_nimbus").is_empty(),
		"aircraft refuses cargo capacity that would exceed native mass after collection")
	check(cargo.configure({"capacity":6250,"stock":6250,"mass_per_cell":0.008,"local_offset":[0.0,2.0]}).is_empty(),
		"COM endpoint fixture configures an actual conservative inventory")
	var unloading := Aircraft.initial_state("pxf_wisp")
	unloading.ballast = 20.0
	unloading.ballast_offset = [64.0,0.0]
	unloading.payload = cargo.snapshot()
	var structure := Structure.new()
	check(bool(structure.restore(unloading.structure).get("accepted",false)),"COM endpoint native structure restores")
	var geometry := structure.snapshot()
	var present_cargo := cargo.mass_properties()
	var presently_valid := Structure.combine_mass_properties(geometry,[
		Structure.ballast_mass_properties(20.0,Vector2(64,0)),
		{"mass":present_cargo.mass,"center":present_cargo.center_of_mass,"inertia":present_cargo.inertia}])
	check(Aircraft.mechanical_admission_error(geometry,presently_valid).is_empty(),
		"loaded COM endpoint fixture currently satisfies native physical admission")
	check(not Aircraft.validate_state(unloading,"pxf_wisp").is_empty(),
		"aircraft refuses a latent COM violation before actual cargo can be released")
	tiny_fragment_case()
	for model: String in ["pxf_wisp","pxf_albatross","pxf_atlas"]:
		for index: int in range(3):
			release_case(model,[0.1,2.25,20.0][index],[Vector2(0,22),Vector2(16,22),Vector2(-16,22)][index],
				[0.0,0.4,-1.2][index],[0.0,1.3,-2.0][index])
	for kind: String in ["zero_mass","logical_capacity","body_capacity","proxy_capacity","airframe_overlap",
		"physical_obstruction","provisional_space_obstruction","canvas_bounds"]:
		refusal_case(kind)
	check(scene_owner.get_child_count()==0,"every constructed aircraft, released body and obstruction is retired")
	scene_owner.free()
	finish(started)
