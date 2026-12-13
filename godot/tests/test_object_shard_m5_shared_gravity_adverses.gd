extends "res://tests/test_object_shard_m5_synthesis.gd"

# Separately versioned actual-resource adverses. The original 405 fixtures are
# unchanged. Refused and restored operations retain the same World and owner.
const GRAVITY_KEY: String = "physics/2d/default_gravity"


func complete_counts(value: Dictionary) -> Array[int]:
	var snapshot: Dictionary = value.owner.material_snapshot()
	var counts: Array[int] = []
	for count: int in snapshot.world_material_counts:
		counts.append(count)
	counts[0] = 0
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			for material: int in shard.materials:
				if material != 0:
					counts[material] += 1
	var status: Dictionary = value.owner.m5_status()
	for atom: Dictionary in status.get("held_inventory",[]):
		counts[int(atom.material)] += 1
	for micro: Dictionary in status.get("microfragments",[]):
		if micro.get("active",false):
			for atom: Dictionary in micro.inventory:
				counts[int(atom.material)] += 1
	return counts


func resource_frontier(rid: RID, representation: String, identity: String) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		shapes.append({"rid":str(shape.get_id()),"half":[half.x,half.y],
			"transform":[pose.x.x,pose.x.y,pose.y.x,pose.y.y,pose.origin.x,pose.origin.y]})
	return {"representation":representation,"identity":identity,"rid":str(rid.get_id()),
		"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"shapes":shapes,
		"transform":[transform.x.x,transform.x.y,transform.y.x,transform.y.y,transform.origin.x,transform.origin.y],
		"velocity":[velocity.x,velocity.y,PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"gravity_scale":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
		"omits_force_integration":PhysicsServer2D.body_is_omitting_force_integration(rid),
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),"com":[com.x,com.y]}


func exact_frontier(value: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var status: Dictionary = owner.m5_status()
	var snapshot: Dictionary = owner.material_snapshot()
	var resources: Array[Dictionary] = []
	for id: Variant in owner._material_bodies:
		resources.append(resource_frontier(owner._material_bodies[id].node.get_rid(),"full",str(id)))
	if owner._m5_micro_destination != null:
		for transaction: Variant in owner._m5_micro_destination._slots:
			var slot: Dictionary = owner._m5_micro_destination._slots[transaction]
			if slot.get("installed",false):
				resources.append(resource_frontier(slot.rid,"compact",str(transaction)))
	var claims: Array[Dictionary] = []
	for motion: Dictionary in status.get("motion",[]):
		var at := Vector2i(int(motion.position[0]),int(motion.position[1]))
		claims.append({"serial":str(motion.serial),"position":[at.x,at.y],
			"payload":value.world.object_shard_inspect_cell(at),
			"stored_material":value.world.stored_material_at(at.x,at.y),
			"mask":value.world.rigid_body_id_at(at.x,at.y)})
	var custody: Dictionary = {}
	for key: String in ["enabled","phase","pending","transaction","world_identity","world_incarnation",
		"owner_generation","source_resource_id","destination_generation","held_inventory","held_atoms",
		"committed_atoms","world_credited_atoms","native_credit","motion","motion_active",
		"microfragments","microfragment_count","microfragment_atoms"]:
		if status.has(key):
			custody[key] = status[key]
	var direction: Vector2 = PhysicsServer2D.area_get_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR)
	return {"tick":value.world.get_tick_index(),"step":owner._manual_step_count,
		"project_gravity":ProjectSettings.get_setting(GRAVITY_KEY,980.0),
		"space_gravity":PhysicsServer2D.area_get_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY),
		"space_direction":[direction.x,direction.y],
		"world_hash":str(value.world.get_physical_state_hash()),"generation":owner.generation(),
		"material_session":owner._material_session,"material_incarnation":owner._material_incarnation,
		"interval_phase":owner._interval_phase,"interval_id":owner._interval_id,
		"consumed_delta":owner._consumed_delta,"native_consumed_delta":owner._native_consumed_delta,
		"material_counts":complete_counts(value),"shards":snapshot.shards.duplicate(true),
		"custody":custody.duplicate(true),"native_claim_payloads":claims,"resources":resources}


func refuse_exact(value: Dictionary, id: int, reason: String, live: bool) -> Dictionary:
	var before: Dictionary = exact_frontier(value)
	var receipt: Dictionary = value.owner.begin_interval(4) if live else value.owner.request_m5_transfer(id,true)
	var after: Dictionary = exact_frontier(value)
	check(not receipt.get("accepted",false) and str(receipt.get("reason","")) == reason,
		"invalid actual gravity receives its exact contract refusal")
	check(receipt.has("custody"),"gravity refusal publishes current native custody")
	check(before == after,"gravity refusal retains every payload, motion, resource, identity and consumed clock")
	var wake_positions: Array[Vector2i] = [Vector2i(100,30)]
	var wake: Dictionary = value.owner.request_m5_native_wake(wake_positions)
	check(not wake.get("accepted",false) and str(wake.get("reason","")) == reason,
		"the same actual gravity gate applies before native wake")
	check(exact_frontier(value) == before,"refused wake preserves the complete retained frontier")
	return {"before":before,"receipt":receipt,"after":after,"wake_receipt":wake,
		"after_wake":exact_frontier(value),"live_claims":live}


func mutate_field(value: Dictionary, kind: String, selected: RID, saved: Dictionary, restore: bool) -> void:
	match kind:
		"space_zero":
			PhysicsServer2D.area_set_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY,
				saved.space_gravity if restore else 0.0)
		"space_direction":
			PhysicsServer2D.area_set_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR,
				saved.space_direction if restore else Vector2.RIGHT)
		"project_half":
			ProjectSettings.set_setting(GRAVITY_KEY,saved.project_gravity if restore else 0.5)
		"compact_scale":
			PhysicsServer2D.body_set_param(selected,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,
				saved.gravity_scale if restore else 0.0)
		"compact_integrator":
			PhysicsServer2D.body_set_omit_force_integration(selected,saved.omits_force_integration if restore else true)


func continued_step(value: Dictionary, expected_counts: Array[int], expected_serials: Array[String]) -> Dictionary:
	var before: Dictionary = exact_frontier(value)
	var receipt: Dictionary = value.owner.run_material_interval(4)
	var after: Dictionary = exact_frontier(value)
	check(receipt.get("accepted",false),"restored same owner completes its real next interval")
	check(after.tick == before.tick + 1 and after.step == before.step + 4,
		"restored forward operation consumes exactly one native interval and four solver segments")
	check(after.material_counts == expected_counts,"restored forward operation conserves complete material census")
	check(after.generation == before.generation and after.material_incarnation == before.material_incarnation,
		"restoration continues the same owner and World generation")
	var serials: Array[String] = []
	for claim: Dictionary in after.native_claim_payloads:
		serials.append(str(claim.serial))
		check(claim.stored_material == 43 and claim.mask == 0 and claim.payload.get("owner","") == "World"
			and int(claim.payload.get("material",-1)) == 43 and int(claim.payload.get("state_a",-1)) == 0
			and int(claim.payload.get("state_b",-1)) == 0 and int(claim.payload.get("temperature",-1)) == 200,
			"each original live claim retains actual unprotected RedBrick payload")
	serials.sort()
	check(serials == expected_serials and serials.size() == 9,"all nine original live identities survive restoration")
	var contract: Dictionary = value.owner.m5_motion_contract()
	check(contract.get("accepted",false),"restored actual field and every installed resource remain admitted")
	return {"before":before,"receipt":receipt,"after":after,"contract":contract}


func gravity_adverse(kind: String, workers: int) -> void:
	var compact: bool = kind.begins_with("compact_")
	var value: Dictionary = fixture(2 if compact else 1,workers,60.0,"shared_uniform60")
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var source_id: int = cut(value)
	var selected := RID()
	if compact:
		var micro: Dictionary = owner.request_m5_microfragment(source_id)
		if not check(micro.get("accepted",false),"adverse installs actual native compact geometry"):
			records.append({"case_id":kind,"failure":micro})
			close(value)
			return
		for slot: Dictionary in owner._m5_micro_destination._slots.values():
			if slot.get("installed",false):
				selected = slot.rid
		check(selected.is_valid(),"actual compact resource selected independently of full roster")
		source_id = cut(value,1)
	var expected_counts: Array[int] = complete_counts(value)
	var initial_contract: Dictionary = owner.m5_motion_contract()
	check(initial_contract.get("accepted",false),"untampered shared60 owner is admitted before adverse")
	var saved: Dictionary = {"project_gravity":ProjectSettings.get_setting(GRAVITY_KEY,980.0),
		"space_gravity":PhysicsServer2D.area_get_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY),
		"space_direction":PhysicsServer2D.area_get_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR)}
	if compact:
		saved["gravity_scale"] = PhysicsServer2D.body_get_param(selected,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)
		saved["omits_force_integration"] = PhysicsServer2D.body_is_omitting_force_integration(selected)
	var expected_reason: String = "native_space_gravity_mismatch"
	if kind == "compact_scale":
		expected_reason = "native_installed_gravity_mismatch"
	if kind == "compact_integrator":
		expected_reason = "native_gravity_resource_unqualified"
	var baseline: Dictionary = exact_frontier(value)
	mutate_field(value,kind,selected,saved,false)
	var admission_refusal: Dictionary = refuse_exact(value,source_id,expected_reason,false)
	mutate_field(value,kind,selected,saved,true)
	check(exact_frontier(value) == baseline,"restoration changes no custody, resource identity, pose or consumed time")
	var transfer: Dictionary = owner.request_m5_transfer(source_id,true)
	if not check(transfer.get("accepted",false) and int(transfer.get("motion_admitted",0)) == 9,
			"same retained source completes forward transfer after restoration"):
		records.append({"case_id":kind,"failure":transfer,"admission_refusal":admission_refusal})
		close(value)
		return
	var released: Dictionary = exact_frontier(value)
	check(released.tick == baseline.tick and released.step == baseline.step
		and released.material_counts == expected_counts,"forward transfer consumes no time and conserves all ownership")
	var serials: Array[String] = []
	for claim: Dictionary in released.native_claim_payloads:
		serials.append(str(claim.serial))
	serials.sort()
	var first: Dictionary = continued_step(value,expected_counts,serials)
	# Cached direct-state gravity must not conceal a later real-space edit.
	var integrated_baseline: Dictionary = exact_frontier(value)
	mutate_field(value,kind,selected,saved,false)
	var live_refusal: Dictionary = refuse_exact(value,source_id,expected_reason,true)
	mutate_field(value,kind,selected,saved,true)
	check(exact_frontier(value) == integrated_baseline,"live restoration retains exact integrated frontier")
	var second: Dictionary = continued_step(value,expected_counts,serials)
	records.append({"case_id":"shared60-actual-"+kind+"-w"+str(workers),"workers_requested":workers,
		"expected_reason":expected_reason,"initial_contract":initial_contract,"baseline":baseline,
		"admission_refusal":admission_refusal,"transfer":transfer,"released":released,
		"first_forward":first,"live_refusal":live_refusal,"second_forward":second,
		"original_405_identity":"NOT_AN_ORIGINAL_CASE"})
	close(value)


func fresh_subunit_default() -> void:
	var original: float = float(ProjectSettings.get_setting(GRAVITY_KEY,980.0))
	ProjectSettings.set_setting(GRAVITY_KEY,0.5)
	var value: Dictionary = fixture(1,1,60.0,"shared_uniform60")
	if not value.valid:
		ProjectSettings.set_setting(GRAVITY_KEY,original)
		close(value)
		return
	var id: int = cut(value)
	var baseline: Dictionary = exact_frontier(value)
	var refusal: Dictionary = refuse_exact(value,id,"native_effective_gravity_mismatch",false)
	# The retained max(1, default) installer produces actual30 for this setting.
	# Restore the real area and existing RIDs without advancing material time.
	ProjectSettings.set_setting(GRAVITY_KEY,original)
	PhysicsServer2D.area_set_param(value.view.world_2d.space,PhysicsServer2D.AREA_PARAM_GRAVITY,original)
	for record: Dictionary in value.owner._material_bodies.values():
		PhysicsServer2D.body_set_param(record.node.get_rid(),PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,60.0 / original)
	var restored: Dictionary = exact_frontier(value)
	check(restored.tick == baseline.tick and restored.step == baseline.step
		and restored.world_hash == baseline.world_hash and restored.shards == baseline.shards,
		"subunit-default repair retains same source material and consumed frontier")
	var transfer: Dictionary = value.owner.request_m5_transfer(id,true)
	check(transfer.get("accepted",false) and int(transfer.get("motion_admitted",0)) == 9,
		"restored subunit-default source completes forward admission")
	var serials: Array[String] = []
	for claim: Dictionary in exact_frontier(value).native_claim_payloads:
		serials.append(str(claim.serial))
	serials.sort()
	var forward: Dictionary = continued_step(value,baseline.material_counts,serials)
	records.append({"case_id":"shared60-actual-fresh-half-default","expected_reason":"native_effective_gravity_mismatch",
		"baseline":baseline,"admission_refusal":refusal,"restored":restored,"transfer":transfer,
		"forward":forward,"original_405_identity":"NOT_AN_ORIGINAL_CASE"})
	close(value)


func run() -> void:
	for workers: int in [1,2]:
		for kind: String in ["space_zero","space_direction","project_half","compact_scale","compact_integrator"]:
			gravity_adverse(kind,workers)
	fresh_subunit_default()
	check(records.size() == 11,"all eleven separately versioned resource adverses completed")
	print("M5_SHARED_GRAVITY_ADVERSES_RESULT ",JSON.stringify({"schema":"cybersand.objectshard004.shared-gravity-adverses.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"scope":"actual private World2D/full/compact tampering, custody-preserving refusal and same-owner restoration",
		"original_405_inputs_changed":false},"",true,true))
	quit(0 if failures.is_empty() else 1)
