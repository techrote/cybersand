extends SceneTree

# Shard B: ordinary authored material, exact Cut transactions, Main-owned
# Rapier and completed native boundaries. No Acid or injected pose/velocity.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const TerrainCut = preload("res://tests/support/object_shard_m4_dynamics_cut.gd")
var f: RefCounted
var trace: Array[Dictionary] = []
var edits: Array[Dictionary] = []
var gates: Dictionary = {}
var contacts: Dictionary = {}
var paths: Dictionary = {}
var classification: String = "not_established"

func _initialize() -> void:
	_run.call_deferred()

func _row(id: int) -> Dictionary:
	for row: Dictionary in f.frame().get("shards",[]):
		if int(row.id)==id: return row
	return {}

func _sample(stage: String) -> Dictionary:
	var runtime: Variant = f.runtime()
	var frame: Dictionary = f.frame()
	var diag: Dictionary = f.diagnostics()
	var terrain: Dictionary = {}
	var shards: Dictionary = {}
	var current: Dictionary = {}
	for entry: Dictionary in runtime.bridge.terrain.values():
		terrain[int(entry.rid.get_id())]=true
	for id: int in runtime.bridge.bodies:
		shards[int(runtime.bridge.bodies[id].rid.get_id())]=id
	var sample: Dictionary = {"stage":stage,"tick":f.tick(),"world_generation":frame.get("world_generation"),
		"publication_sequence":frame.get("publication_sequence"),"intervals":runtime.physical_intervals,
		"steps":runtime.physical_steps,"acks":runtime.native_pose_acknowledgements,
		"echoes":runtime.native_pose_echo_checks,"receipt":runtime.last_receipt.duplicate(true),
		"recoveries":runtime.motion_recoveries,"recovery_failures":runtime.motion_recovery_failures,
		"held":runtime.held_reason,"bodies":[]}
	f.expect(runtime.native_pose_acknowledgements==runtime.native_pose_echo_checks,
		"completed native pose acknowledgements all retain exact echoes")
	for body: Dictionary in diag.get("physics",{}).get("bodies",[]):
		var id: int = int(body.id)
		var row: Dictionary = _row(id)
		var rid: RID = runtime.bridge.bodies[id].rid
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var layer: int = PhysicsServer2D.body_get_collision_layer(rid)
		var mask: int = PhysicsServer2D.body_get_collision_mask(rid)
		var exact: bool = not row.is_empty() and row.get("owns_inventory",false) and body.active \
			and int(row.generation)==int(body.generation) and int(row.body_generation)==int(body.body_generation) \
			and int(row.geometry_revision)==int(body.geometry_revision) \
			and int(row.applied_physics_revision)==int(body.geometry_revision) \
			and str(row.geometry_digest)==str(body.geometry_digest) \
			and Vector2(float(row.position_x),float(row.position_y)).distance_to(pose.origin)<0.001 \
			and absf(wrapf(float(row.rotation)-pose.get_rotation(),-PI,PI))<0.0001
		var shapes: Array[int] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			shapes.append(PhysicsServer2D.body_get_shape(rid,index).get_id())
		var collision_ready: bool = PhysicsServer2D.body_get_space(rid)==runtime.bridge.space \
			and PhysicsServer2D.body_get_mode(rid)==PhysicsServer2D.BODY_MODE_RIGID \
			and layer==1 and mask==1 and not shapes.is_empty()
		if not row.is_empty(): collision_ready=collision_ready and shapes.size()*4==row.rectangles.size()
		if not collision_ready and exact: classification="reproduced_enabled_collider_invariant_failure"
		f.expect(exact and collision_ready,"exact completed native body has enabled real collision geometry")
		if not row.is_empty():
			f.expect(absf(float(body.mass)-float(row.mass))<0.001 \
				and Vector2(float(body.com_x),float(body.com_y)).distance_to(Vector2(float(row.com_x),float(row.com_y)))<0.001 \
				and absf(float(body.inertia)-float(row.inertia))<=maxf(0.001,float(row.inertia)*0.00001),
				"actual mass, COM and inertia agree with current native owner")
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
		var pairs: Array[Dictionary] = []
		var key: String = "%s:%d:%s:%s:%s"%[str(frame.get("world_generation")),id,
			str(body.generation),str(body.body_generation),str(body.geometry_revision)]
		if not paths.has(key):
			paths[key]={"first_tick":f.tick(),"origin":[pose.origin.x,pose.origin.y],"angle":float(body.rotation),
				"max_travel":0.0,"max_angle_change":0.0,"terrain_contacts":0,"shard_contacts":0,"direct_state_samples":0}
		var path: Dictionary = paths[key]
		path.max_travel=maxf(float(path.max_travel),pose.origin.distance_to(Vector2(path.origin[0],path.origin[1])))
		path.max_angle_change=maxf(float(path.max_angle_change),absf(float(body.rotation)-float(path.angle)))
		if direct!=null and exact and collision_ready:
			path.direct_state_samples+=1
			for index: int in range(direct.get_contact_count()):
				var other: int = direct.get_contact_collider(index).get_id()
				var kind: String = "other"
				if terrain.has(other):
					kind="terrain"
					path.terrain_contacts+=1
				elif shards.has(other) and int(shards[other])!=id:
					kind="shard"
					path.shard_contacts+=1
				var pair: Dictionary = {"rid":other,"kind":kind,"shard_id":shards.get(other,-1)}
				pairs.append(pair)
				if kind!="other":
					var contact_key: String = stage+":"+key+":"+kind
					contacts[contact_key]=int(contacts.get(contact_key,0))+1
		var item: Dictionary = {"id":id,"identity":key,"rid":rid.get_id(),"generation":body.generation,
			"body_generation":body.body_generation,"revision":body.geometry_revision,"digest":body.geometry_digest,
			"shape_rids":shapes,"layer":layer,"mask":mask,"mass":body.mass,"com":[body.com_x,body.com_y],
			"inertia":body.inertia,"pose":[pose.origin.x,pose.origin.y,body.rotation],
			"velocity":[body.vx,body.vy,body.angular_velocity],"sleeping":body.sleeping,
			"pose_serial":row.get("pose_serial"),"contacts":pairs,"direct_state_present":direct!=null,
			"exact_identity":exact,"collision_ready":collision_ready}
		current[id]=item
		sample.bodies.append(item)
	trace.append(sample)
	return current

func _step(stage: String) -> bool:
	var before_tick: int = f.tick()
	var before_intervals: int = f.runtime().physical_intervals
	var before_steps: int = f.runtime().physical_steps
	if not f.expect(f.bench.step_once(),"ordinary paused Step admitted"): return false
	if not await f.until(func(): return f.tick()>=before_tick+1,"real native interval completes"): return false
	if not await f.pause(): return false
	if not f.expect(f.tick()==before_tick+1 and f.runtime().physical_intervals==before_intervals+1 \
		and f.runtime().physical_steps>before_steps,"one real completed semantic/physical interval, no manufactured progression"): return false
	_sample(stage)
	return f.failures.is_empty()

func _install() -> bool:
	var generation: int = int(f.frame().world_generation)
	var data: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	data.actors = f.bench.applied.actors.duplicate(true)
	data.next_id = f.bench.applied.next_id
	data.selected = f.bench.applied.selected
	# Two grounded assemblies. Upper dumbbell has one narrow structural neck.
	# Supports are outside the common fall path. Lower plate is deliberately wide.
	data.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[145,400,11,64,1],[156,400,1,1,Setup.WOOD],
		[157,397,10,7,Setup.WOOD],[178,397,10,7,Setup.WOOD],[167,400,11,1,Setup.WOOD],
		[205,440,4,24,1],[204,440,1,1,Setup.WOOD],[159,438,45,5,Setup.WOOD]]
	if not f.expect(f.bench.apply(data),"ordinary grounded matched specimens authored"): return false
	if not await f.until(f.installed,"authored scene installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>generation \
		and f.runtime().owns_terrain(),"fresh native owner and real shared Rapier attached"): return false
	if not await f.pause(): return false
	_sample("intact_grounded")
	gates.intact=f.expect(f.body_count()==0 and f.material_count(Setup.WOOD)==378,
		"both intact supported assemblies remain ordinary native inventory")
	gates.initial_inventory=await f.validate_quantity_ledger()
	return gates.intact and not gates.initial_inventory.is_empty() and f.failures.is_empty()

func _release(point: Vector2i, expected: int, stage: String) -> bool:
	var before: int = f.material_count(Setup.WOOD)
	var cut: Dictionary = await TerrainCut.erase(f,[point])
	if cut.is_empty(): return false
	gates[stage+"_cut_receipt"]=cut
	for i: int in range(32):
		if f.body_count()==expected: break
		if not await _step(stage): return false
	_sample(stage)
	return f.expect(f.body_count()==expected and f.material_count(Setup.WOOD)==before-1,
		"grounded release admits expected body count and only one authored Wood debit")

func _target(id: int, neck: bool) -> Dictionary:
	var row: Dictionary = _row(id)
	if row.is_empty(): return {}
	var w: int = int(row.width)
	var h: int = int(row.height)
	var transform := Transform2D(float(row.rotation),Vector2(float(row.position_x),float(row.position_y)))
	for cell: int in range(row.roles.size()):
		if int(row.roles[cell])!=1 or int(row.materials[cell])!=Setup.WOOD: continue
		var x: int = cell%w
		var y: int = cell/w
		if x<1 or x>=w-1 or y<1 or y>=h-1: continue
		var left: bool = int(row.roles[cell-1])==1
		var right: bool = int(row.roles[cell+1])==1
		var above: bool = int(row.roles[cell-w])==1
		var below: bool = int(row.roles[cell+w])==1
		var candidate: bool = left and right and not above and not below and absi(x-w/2)<=2 if neck \
			else (int(left)+int(right)+int(above)+int(below)==2 and (above or below) and (left or right))
		if not candidate: continue
		var position := Vector2i((transform*Vector2(x+0.5,y+0.5)).floor())
		var target: Dictionary = f.runtime().visible_target(position)
		if int(target.get("owner",0))==id and int(target.get("cell",-1))==cell:
			target["position"]=position
			return target
	return {}

func _cut(id: int, neck: bool, stage: String) -> bool:
	var before: Dictionary = _sample(stage+"_before").get(id,{})
	var target: Dictionary = _target(id,neck)
	if not f.expect(not before.is_empty() and not target.is_empty(),"current exact visible structural target established for "+stage): return false
	var count: int = f.body_count()
	var prior_ids: Array = f.runtime().bridge.bodies.keys()
	var wood: int = f.material_count(Setup.WOOD)
	var request: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
	if not f.expect(request.get("ok",false),"exact native Cut request admitted"): return false
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"Cut receipt drains"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = f.bench.object_shard_m4_port.results.back().duplicate(true)
	var native: Dictionary = receipt.get("native_receipt",{})
	if not f.expect(receipt.get("action_id")==request.action_id and receipt.get("port_generation")==request.port_generation
		and receipt.get("outcome")=="Applied" and native.get("source_target",{})==target
		and int(native.get("transaction_id",0))>0 and f.material_count(Setup.WOOD)==wood-1,
		"exactly one actual Wood cell removed by source-bound native Cut"): return false
	for i: int in range(32):
		if f.body_count()==count+(1 if neck else 0) and int(_row(id).get("geometry_revision",-1))>int(before.revision): break
		if not await _step(stage+"_synchronizing"): return false
	var after: Dictionary = _sample(stage+"_after")
	var retained: Dictionary = after.get(id,{})
	var events: Array = f.diagnostics().get("physics",{}).get("events",[])
	edits.append({"stage":stage,"before":before,"after":after.values(),"receipt":receipt,"physics_events":events})
	if not f.expect(not retained.is_empty() and int(retained.rid)==int(before.rid) \
		and int(retained.body_generation)==int(before.body_generation) and int(retained.revision)>int(before.revision) \
		and str(retained.digest)!=str(before.digest) and retained.shape_rids!=before.shape_rids \
		and f.body_count()==count+(1 if neck else 0),"parent RID retained, new geometry installed, exact expected child count"): return false
	var geometry_index: int = -1
	var child_activation_index: int = -1
	for index: int in range(events.size()):
		var event: Dictionary = events[index]
		if event.get("kind")=="GeometryInstalled" and int(event.id)==id \
			and int(event.get("detail",{}).get("geometry_revision",-1))==int(retained.revision):
			geometry_index=index
			if stage=="sleeping_cut":
				f.expect(bool(before.sleeping) and event.detail.get("was_sleeping")==true \
					and event.detail.get("wake_for_changed_physics")==true,
					"actual sleeping geometry replacement requests wake on changed contact graph")
		if neck and event.get("kind")=="BodyActivated" and not prior_ids.has(int(event.id)) and after.has(int(event.id)):
			var other: int = int(event.id)
			if int(after[other].rid)!=int(before.rid):
				child_activation_index=index
	f.expect(geometry_index>=0,"actual changed-geometry installation event retained")
	if neck: f.expect(child_activation_index>geometry_index,"parent collider reconstruction precedes new child activation")
	f.validate_physics()
	return f.failures.is_empty()

func _sleeping(id: int) -> bool:
	if not f.runtime().bridge.bodies.has(id): return false
	var rid: RID = f.runtime().bridge.bodies[id].rid
	return bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING))

func _wait_sleep(id: int, stage: String) -> bool:
	for i: int in range(240):
		if _sleeping(id): return true
		if not await _step(stage): return false
	return f.expect(false,"natural solver sleep opportunity not established: "+stage)

func _contact_since(stage: String, kind: String) -> bool:
	for key: String in contacts:
		if key.begins_with(stage+":") and key.ends_with(":"+kind): return true
	return false

func _exercise() -> bool:
	if not await _install(): return false
	if not await _release(Vector2i(204,440),1,"lower_release"): return false
	var lower: int = int(f.runtime().bridge.bodies.keys()[0])
	if not await _wait_sleep(lower,"lower_settle"): return false
	gates.lower_natural_sleep=true
	if not await _release(Vector2i(156,400),2,"upper_release"): return false
	var upper: int = 0
	for id: int in f.runtime().bridge.bodies:
		if id!=lower: upper=id
	if not f.expect(upper>0,"second actual physical owner identified"): return false
	for i: int in range(30):
		var rid: RID = f.runtime().bridge.bodies[upper].rid
		if Vector2(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)).length()>2.0: break
		if not await _step("upper_fall"): return false
	var moving: Dictionary = _sample("moving_before_cut").get(upper,{})
	if not f.expect(not moving.is_empty() and Vector2(moving.velocity[0],moving.velocity[1]).length()>2.0,
		"moving-body edit starts from real nonzero completed velocity"): return false
	if not await _cut(upper,false,"moving_cut"): return false
	gates.moving_rebuild=true
	if not await _wait_sleep(upper,"post_moving_cut_settle"): return false
	gates.upper_natural_sleep=true
	if not await _cut(upper,false,"sleeping_cut"): return false
	gates.sleeping_rebuild=true
	# Let the new contact graph refresh, then deliberately sever the single neck.
	for i: int in range(8):
		if not await _step("post_sleeping_cut"): return false
	var prior: Array = f.runtime().bridge.bodies.keys()
	if not await _cut(upper,true,"parent_split"): return false
	gates.parent_split=true
	var child: int = 0
	for id: int in f.runtime().bridge.bodies:
		if not prior.has(id): child=id
	if not f.expect(child>0,"new fragment has independent physical identity"): return false
	for i: int in range(12):
		if not await _step("post_split"): return false
	if not await _cut(child,false,"child_reconstruction"): return false
	gates.child_reconstruction=true
	for i: int in range(120):
		if not await _step("post_child_reconstruction"): return false
	gates.final_inventory=await f.validate_quantity_ledger()
	f.validate_physics()
	gates.terrain_contact=_contact_since("lower_settle","terrain") or _contact_since("lower_release","terrain")
	gates.body_contact=_contact_since("post_moving_cut_settle","shard") or _contact_since("post_split","shard") or _contact_since("post_child_reconstruction","shard")
	var final_child: Dictionary = _sample("final_child_boundary").get(child,{})
	gates.final_contact=false
	if not final_child.is_empty():
		var child_key: String = str(final_child.identity)
		for kind: String in ["terrain","shard"]:
			gates.final_contact=gates.final_contact or contacts.has("post_child_reconstruction:"+child_key+":"+kind)
	gates.child_final_sleeping=final_child.get("sleeping",false)
	gates.final_child=final_child
	f.expect(not gates.final_inventory.is_empty(),"final independent inventory receipt retained")
	f.expect(gates.terrain_contact and gates.body_contact and gates.final_contact,
		"actual terrain and inter-fragment contact observed, including contact after second reconstruction")
	f.expect(f.runtime().motion_recovery_failures==0 and f.runtime().held_reason.is_empty(),
		"no unresolved bounded motion recovery")
	return f.failures.is_empty()

func _run() -> void:
	f=Fixture.new(self)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	var passed: bool = false
	if await f.open("tower"):
		passed=await _exercise()
	if passed: classification="collision_loss_not_reproduced_in_this_corpus"
	var final: Dictionary = f.diagnostics()
	var inventory: Array = f.inventory_witnesses.duplicate(true)
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-dynamics-investigation-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":f.checks,
		"failures":f.failures,"classification":classification,"gates":gates,"trace":trace,
		"edits":edits,"contacts":contacts,"paths":paths,"final_diagnostics":final,"inventory_witnesses":inventory}))
	quit(0 if passed and f.failures.is_empty() else 1)
