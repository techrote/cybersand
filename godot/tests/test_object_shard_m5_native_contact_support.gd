extends "res://tests/test_object_shard_m5_renaissance_native.gd"

# Actual Registry debit, same-space source impulse, native swept-cell contact,
# retained unsupported claims and eventual actual hard-terrain deposition.
const CONTACT_MATERIALS: Array[int] = [43,7,62]


func contact_status(owner: RefCounted) -> Dictionary:
	var result: Dictionary = {}
	var current: Dictionary = owner.m5_status()
	for key: String in ["world_identity","world_incarnation","owner_generation","native_instance_id",
			"motion_lane_generation","tick","motion_frontier","motion_held","pending","motion_active","motion","debris"]:
		if current.has(key):
			result[key] = current[key]
	return result.duplicate(true)


func contact_full_physical(owner: RefCounted, id: int) -> Dictionary:
	var node: RigidBody2D = owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var geometry: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var shape_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		geometry.append({"shape":str(shape.get_id()),"type":PhysicsServer2D.shape_get_type(shape),
			"basis":[shape_pose.x.x,shape_pose.x.y,shape_pose.y.x,shape_pose.y.y],
			"rectangle":[shape_pose.origin.x-half.x,shape_pose.origin.y-half.y,half.x*2.0,half.y*2.0]})
	return {"resource":str(rid.get_id()),"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,
			PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"geometry":geometry}


func contact_observation(value: Dictionary) -> Dictionary:
	var status: Dictionary = contact_status(value.owner)
	var cells: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var actual: Dictionary = value.world.object_shard_inspect_cell(at)
		var below: Dictionary = value.world.object_shard_inspect_cell(at+Vector2i.DOWN)
		var barrier_point: Vector2i = at+(Vector2i.UP if bool(value.ceiling) else Vector2i.RIGHT)
		var barrier_actual: Dictionary = value.world.object_shard_inspect_cell(barrier_point)
		cells.append({"serial":claim.serial,"x":at.x,"y":at.y,
			"material":int(actual.get("material",-1)),"state_a":int(actual.get("state_a",-1)),
			"state_b":int(actual.get("state_b",-1)),"temperature":int(actual.get("temperature",-1)),
			"mask":value.world.rigid_body_id_at(at.x,at.y),"stored_material":value.world.stored_material_at(at.x,at.y),
			"owner":str(actual.get("owner","")),"below":below,
			"below_stored":value.world.stored_material_at(at.x,at.y+1),
			"below_mask":value.world.rigid_body_id_at(at.x,at.y+1),
			"barrier_point":[barrier_point.x,barrier_point.y],"barrier_actual":barrier_actual,
			"barrier_stored":value.world.stored_material_at(barrier_point.x,barrier_point.y),
			"barrier_mask":value.world.rigid_body_id_at(barrier_point.x,barrier_point.y)})
		check(actual.get("ok",false) and actual.get("owner","")=="World"
			and int(actual.get("material",-1))==int(value.material) and value.world.rigid_body_id_at(at.x,at.y)==0,
			"contact motion is actual material-preserving native storage")
	return {"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"status":status,"native_readback":cells,"material_counts":complete_material_counts(value.owner),
		"material_readback":material_readback(value.owner),"source":value.owner._find_material(int(value.source_id)).duplicate(true),
		"physical":contact_full_physical(value.owner,int(value.source_id)),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1))}


func contact_final_cells(value: Dictionary) -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	for y: int in range(220):
		for x: int in range(512):
			if value.world.stored_material_at(x,y)!=int(value.material):
				continue
			var actual: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
			cells.append({"x":x,"y":y,"material":int(actual.get("material",-1)),
				"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
				"temperature":int(actual.get("temperature",-1)),"mask":value.world.rigid_body_id_at(x,y),
				"owner":str(actual.get("owner","")),"below_material":value.world.stored_material_at(x,y+1),
				"below_mask":value.world.rigid_body_id_at(x,y+1)})
	return cells


func native_contact_case(material: int, ceiling: bool) -> void:
	var value: Dictionary = fixture(0,2,0.0)
	if not value.valid:
		close(value)
		return
	value["material"] = material
	value["ceiling"] = ceiling
	var authored: Array[Vector2i] = []
	# Anchor the barriers to the World boundary or existing floor. Detached
	# Wall is eligible structural matter and would otherwise be promoted.
	if ceiling:
		for x: int in range(0,101):
			authored.append(Vector2i(x,36))
	else:
		for y: int in range(10,220):
			authored.append(Vector2i(60,y))
	for at: Vector2i in authored:
		check(value.world.object_shard_edit_cell(at,1,0,0,200).get("ok",false),"actual thin hard barrier authored")
	for y: int in range(3):
		for x: int in [0,1,2,4,5,6]:
			check(value.world.object_shard_edit_cell(Vector2i(20+x,60+y),material,0,0,200).get("ok",false),
				"actual contact source structural material authored")
	check(value.world.object_shard_edit_cell(Vector2i(23,61),material,0,0,200).get("ok",false),"actual contact source bridge")
	var source_admission: Dictionary = value.owner.synchronize_population()
	if not check(source_admission.get("accepted",false)
		and value.owner.roster_status().body_ids.size()==1,"actual one-body source installed"):
		records.append({"case_id":"contact-source-admission-failed","material":material,
			"ceiling":ceiling,"receipt":source_admission,"roster":value.owner.roster_status()})
		close(value)
		return
	var id: int = int(value.owner.roster_status().body_ids[0])
	value["source_id"] = id
	var node: RigidBody2D = value.owner._material_bodies[id].node
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp = 0.0
	var initial_source: Dictionary = value.owner._find_material(id).duplicate(true)
	var initial_physical: Dictionary = contact_full_physical(value.owner,id)
	var launch_velocity := Vector2(0.0,-420.0) if ceiling else Vector2(420.0,0.0)
	var launch_commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":launch_velocity*float(initial_physical.mass),"torque":0.0}]
	var launch_tick: int = value.world.get_tick_index()
	var launch: Dictionary = value.owner.run_material_interval(4,launch_commands)
	if not check(launch.get("accepted",false),"actual owner one-shot impulse establishes translating source"):
		records.append({"case_id":"contact-launch-failed","material":material,"ceiling":ceiling,"receipt":launch})
		close(value)
		return
	var before_cut: Dictionary = value.owner._find_material(id).duplicate(true)
	var moving_physical: Dictionary = contact_full_physical(value.owner,id)
	var bridge: int = (int(before_cut.height)/2)*int(before_cut.width)+int(before_cut.width)/2
	var cut_receipt: Dictionary = value.owner.request_material_action(id,bridge,"erase")
	if not check(cut_receipt.get("ok",false) and value.owner.synchronize_population(false).get("accepted",false),
		"actual moving source bridge cut and geometry installation"):
		close(value)
		return
	var after_cut: Dictionary = value.owner._find_material(id).duplicate(true)
	var expected: Array[int] = complete_material_counts(value.owner)
	var started: int = Time.get_ticks_usec()
	var transfer: Dictionary = value.owner.request_m5_transfer(id,true)
	var admission_usec: int = Time.get_ticks_usec()-started
	if not check(transfer.get("accepted",false),"actual translated exact-grid native release"):
		records.append({"case_id":"contact-transfer-failed","material":material,"ceiling":ceiling,
			"receipt":transfer,"source":after_cut,"actual":moving_physical})
		close(value)
		return
	var before: Dictionary = contact_observation(value)
	var retained_mass: float = float(before.physical.mass)
	var retained_velocity := Vector2(float(before.physical.pose[3]),float(before.physical.pose[4]))
	var stop_commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":-retained_velocity*retained_mass,"torque":0.0}]
	var samples: Array[Dictionary] = []
	var unsupported_contacts: int = 0
	var barrier_contacts: int = 0
	var unsupported_barrier_contacts: int = 0
	var previous_motion: Dictionary = claim_map(before.status)
	var previous_contacts: int = int(before.status.debris.contacts)
	for index: int in range(240):
		if int(value.owner.m5_status().motion_active)==0:
			break
		started = Time.get_ticks_usec()
		var interval_commands: Array[Dictionary] = []
		if index==0:
			interval_commands.append_array(stop_commands)
		var advanced: Dictionary = value.owner.run_material_interval(4,interval_commands)
		var elapsed: int = Time.get_ticks_usec()-started
		if not check(advanced.get("accepted",false),"actual shared native and selected-backend contact interval"):
			records.append({"case_id":"contact-interval-failed","material":material,"ceiling":ceiling,
				"receipt":advanced,"status":value.owner.m5_status()})
			close(value)
			return
		var sample: Dictionary = contact_observation(value)
		sample["interval_usec"] = elapsed
		sample["contacts_delta"] = int(sample.status.debris.contacts)-previous_contacts
		previous_contacts = int(sample.status.debris.contacts)
		check(sample.material_counts==expected,"contact continuation complete per-material custody")
		motion_balance(sample.status,"contact continuation")
		if int(sample.contacts_delta)>0:
			for claim: Dictionary in sample.status.motion:
				if int(claim.velocity_q[0])!=0 or int(claim.velocity_q[1])!=0:
					continue
				for actual: Dictionary in sample.native_readback:
					if str(actual.serial)!=str(claim.serial):
						continue
					var empty_below: bool = int(actual.below_stored)==0 and int(actual.below_mask)==0
					if empty_below:
						unsupported_contacts += 1
					var prior_claim: Dictionary = previous_motion.get(str(claim.serial),{})
					var toward: bool = not prior_claim.is_empty() and (int(prior_claim.velocity_q[1])<0 if ceiling else int(prior_claim.velocity_q[0])>0)
					var adjacent: bool = (int(actual.y)==37 and int(actual.x)>=4 and int(actual.x)<=100) if ceiling else (int(actual.x)==59 and int(actual.y)>=10 and int(actual.y)<=190)
					if toward and adjacent and int(actual.barrier_stored)==1 and int(actual.barrier_actual.get("material",-1))==1 and int(actual.barrier_mask)==0:
						barrier_contacts += 1
						var provisional_below: bool = false
						for peer: Dictionary in sample.status.motion:
							if int(peer.position[0])==int(actual.x) and int(peer.position[1])==int(actual.y)+1:
								provisional_below = true
						if empty_below or provisional_below:
							unsupported_barrier_contacts += 1
		previous_motion = claim_map(sample.status)
		samples.append(sample)
	var final: Dictionary = contact_observation(value)
	var deposited: Array[Dictionary] = contact_final_cells(value)
	check(int(final.status.motion_active)==0 and int(final.status.debris.deposited)==9
		and int(final.status.debris.revoked)==0,"contact fragments naturally retire only after continuing supported motion")
	check(unsupported_contacts>0,"actual unsupported contact retains zeroed native motion")
	check(barrier_contacts>0 and unsupported_barrier_contacts>0,
		"actual motion toward adjacent observed Wall stops and remains live without stable support")
	check(deposited.size()==9,"complete actual released native payload remains after deposition")
	for cell: Dictionary in deposited:
		check(int(cell.y)>=217 and int(cell.y)<=219 and int(cell.below_material) in [1,material],
			"all final native fragments reach actual lower hard support")
		check(int(cell.x) in [24,25,26] if ceiling else int(cell.x)<=59,
			"retired native material remains on the admitted side of the thin barrier")
	var barrier_readback: Array[Dictionary] = []
	for point: Vector2i in authored:
		barrier_readback.append({"x":point.x,"y":point.y,
			"actual":value.world.object_shard_inspect_cell(point),
			"stored_material":value.world.stored_material_at(point.x,point.y)})
	records.append({"case_id":"M5-R3-native-supported-contact-%d-%s"%[material,"ceiling" if ceiling else "wall"],
		"material":material,"geometry":"ceiling" if ceiling else "wall","barrier":barrier_readback,
		"launch_tick":launch_tick,"launch_command":{"kind":"impulse","body_id":id,
			"impulse":[launch_velocity.x*float(initial_physical.mass),launch_velocity.y*float(initial_physical.mass)],"torque":0.0},
		"launch_receipt":launch,
		"initial_source":initial_source,"initial_physical":initial_physical,
		"before_cut":before_cut,"moving_physical":moving_physical,"cut_index":bridge,"cut_receipt":cut_receipt,
		"after_cut":after_cut,"transfer":transfer,"admission_usec":admission_usec,"before":before,
		"stop_command":{"kind":"impulse","body_id":id,
			"impulse":[-retained_velocity.x*retained_mass,-retained_velocity.y*retained_mass],"torque":0.0},
		"samples":samples,"final":final,"deposited":deposited,
		"unsupported_retained_observations":unsupported_contacts,"barrier_contact_observations":barrier_contacts,
		"unsupported_barrier_retention_observations":unsupported_barrier_contacts,"mechanical_segments":4,
		"scope":"actual ambient material, exact-grid zero-spin translating release; completed hard-below rest; no general rigid CCD"})
	close(value)


func run() -> void:
	for material: int in CONTACT_MATERIALS:
		native_contact_case(material,false)
		native_contact_case(material,true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all contact fixture owners retired")
	print("M5_RENAISSANCE_NATIVE_CONTACT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"canonical_405_matched_cases":"NOT_RUN"},"",true,true))
	quit(0 if failures.is_empty() else 1)
