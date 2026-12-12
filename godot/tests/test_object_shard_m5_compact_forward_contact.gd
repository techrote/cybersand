extends "res://tests/test_object_shard_m5_native_reciprocal.gd"

## The compact alone receives one real central impulse. Every later movement,
## contact, reciprocal response and native relocation uses the actual owner.
var forward_worker_signatures: Dictionary = {}


func forward_counts(owner: RefCounted, status: Dictionary) -> Array[int]:
	var counts: Array[int] = complete_material_counts(owner)
	for micro: Dictionary in status.get("microfragments",[]):
		if micro.get("active",false):
			for atom: Dictionary in micro.get("inventory",[]):
				counts[int(atom.material)] += 1
	return counts


func forward_compact(owner: RefCounted) -> Dictionary:
	for slot: Dictionary in owner._m5_micro_destination._slots.values():
		if slot.get("installed",false):
			return slot
	return {}


func forward_claims(value: Dictionary, status: Dictionary, serials: Array[String]) -> Array[Dictionary]:
	var claims: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var actual: Dictionary = value.world.object_shard_inspect_cell(point)
		check(serials.has(str(claim.serial)),"forward contact retains the live claim identity")
		check(actual.get("ok",false) and actual.get("owner","")=="World"
			and int(actual.get("material",-1))==43 and int(actual.get("state_a",-1))==0
			and int(actual.get("state_b",-1))==0 and int(actual.get("temperature",-1))==200,
			"every segment retains the actual native payload")
		check(value.world.stored_material_at(point.x,point.y)==43
			and value.world.rigid_body_id_at(point.x,point.y)==0,
			"every segment leaves live claims outside protected coherent occupancy")
		claims.append({"claim":claim.duplicate(true),"actual":actual.duplicate(true),
			"mask":value.world.rigid_body_id_at(point.x,point.y)})
	check(claims.size()==serials.size(),"impact keeps all original native claims live")
	return claims


func forward_response(response: Dictionary, actual: Dictionary) -> float:
	if not check(response.get("representation","")=="compact","the moving compact owns the forward contact response"):
		return 0.0
	var before: Dictionary = response.get("compact_before",{})
	var after: Dictionary = response.get("compact_after",{})
	for key: String in ["resource_id","space_id","owner_generation","destination_generation","transaction",
		"reservation_generation","component_digest","geometry_revision","completed_tick","physics_step","pose_serial"]:
		check(before.has(key) and before.get(key)==after.get(key),"compact response preserves "+key)
	var prior: Array = before.get("pose",[])
	var next: Array = after.get("pose",[])
	if not check(prior.size()==6 and next.size()==6,"compact response retains complete physical state"):
		return 0.0
	check(prior.slice(0,3)==next.slice(0,3),"contact response never rewinds the consumed pose")
	check(next.slice(3,6)==[actual.velocity.x,actual.velocity.y,actual.angular_velocity]
		and not actual.sleeping,"actual compact RID receives the authenticated velocity-only response")
	check(actual.transform.origin==Vector2(float(next[0]),float(next[1])),"actual compact origin is unchanged by the contact response")
	check(float(response.mass)==float(actual.mass) and float(response.inertia)==float(actual.inertia),
		"reciprocal response uses actual compact mass and inertia")
	check(float(response.energy_after)<=float(response.energy_before)
		+float(response.backend_rounding_energy_bound)+float(response.numerical_energy_bound),
		"finite-mass contact energy obeys its explicit scalar error bound")
	return Vector2(float(next[3])-float(prior[3]),float(next[4])-float(prior[4])).length()


func observe_reciprocal(value: Dictionary, compact: bool, _source_id: int, target_id: int,
		segments: int, workers: int, release: Dictionary, _version: String = "v2-vertical-compact") -> void:
	var owner: RefCounted = value.owner
	var status: Dictionary = owner.m5_status()
	var expected: Array[int] = forward_counts(owner,status)
	var slot: Dictionary = forward_compact(owner)
	if not check(compact and not slot.is_empty(),"forward fixture has one actual installed compact"):
		return
	var rid: RID = slot.rid
	var initial: Dictionary = reciprocal_target(value,true,target_id)
	var initial_inventory: Array = status.microfragment.inventory.duplicate(true)
	var serials: Array[String] = []
	for claim: Dictionary in status.get("motion",[]):
		serials.append(str(claim.serial))
	check(serials.size()==1 and int(status.get("microfragment_atoms",0))==9,
		"forward fixture separates one native carrier and nine coherent cells")
	var samples: Array[Dictionary] = []
	var launch: Dictionary = {}
	var first_contact_interval: int = -1
	var contact_count: int = 0
	var reaction: float = 0.0
	var completed: int = 0
	var completed_segments: int = 0
	var failure: Dictionary = {}
	for interval: int in range(22):
		var synchronized: Dictionary = owner.synchronize_population()
		if not check(synchronized.get("accepted",false),"forward contact synchronizes authoritative population"):
			failure = synchronized
			break
		var ready: Dictionary = owner._m5_micro_destination.validate_before_interval()
		var admitted: Dictionary = owner.begin_interval(segments) if ready.get("accepted",false) else ready
		if not check(admitted.get("accepted",false),"forward contact admits the actual interval"):
			failure = admitted
			break
		var tick: int = value.world.get_tick_index()
		for index: int in range(segments):
			var prepared: Dictionary = owner.prepare_segment()
			if not check(prepared.get("accepted",false),"forward contact prepares an authenticated segment"):
				failure = prepared
				break
			if interval==0 and index==0:
				var before: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
				var mass: float = float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS))
				var impulse := Vector2(0.0,-120.0*mass)
				PhysicsServer2D.body_apply_central_impulse(rid,impulse)
				var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				check(velocity==Vector2(0.0,-120.0) and before==Transform2D(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)),
					"single real compact impulse changes velocity without moving its pose")
				launch = {"kind":"actual_central_impulse","impulse":[impulse.x,impulse.y],
					"mass":mass,"velocity":[velocity.x,velocity.y],"physics_step":owner._manual_step_count,
					"native_tick":tick,"source":"owner main thread after segment preparation"}
			var step: int = owner._manual_step_count
			var advanced: Dictionary = owner.advance_segment()
			var receipt: Dictionary = owner._last_native_receipt.duplicate(true)
			status = owner.m5_status()
			if not check(advanced.get("accepted",false),"actual compact-forward contact segment completes"):
				failure = {"advance":advanced,"receipt":receipt,"status":status}
				break
			completed_segments += 1
			check(owner._manual_step_count==step+1 and value.world.get_tick_index()==tick,
				"contact consumes exactly one solver segment and no native tick")
			check(owner._completed_segments==index+1 and owner._native_completed_segments==index+1
				and owner._consumed_delta==owner._native_consumed_delta,
				"every contact frontier preserves actual consumed time")
			check(forward_counts(owner,status)==expected and status.microfragment.inventory==initial_inventory,
				"every segment preserves the complete material and compact payload census")
			check(int(status.debris.revoked)==0,"compact contact never substitutes native claim revocation")
			var actual: Dictionary = owner._m5_micro_destination._read_slot(slot)
			if not check(not actual.is_empty(),"actual compact physical readback remains valid"):
				failure = {"reason":"compact_readback"}
				break
			var responses: Array = receipt.get("contact_responses",[])
			for response: Dictionary in responses:
				contact_count += 1
				reaction += forward_response(response,actual)
				if first_contact_interval<0:
					first_contact_interval = interval
			if not responses.is_empty():
				check(receipt.get("velocity_response_applied",false)
					and receipt.get("native_result",{}).get("pose_rewind",true)==false
					and float(receipt.get("native_result",{}).get("additional_mechanical_time",-1.0))==0.0,
					"velocity-only native ACK consumes no second solver step")
				for relocation: Dictionary in receipt.get("claim_relocations",[]):
					check(relocation.get("owner_representation","")=="compact"
						and float(relocation.contact_fraction_lower)>=0.0
						and float(relocation.contact_fraction_lower)<=float(relocation.contact_fraction)
						and float(relocation.contact_fraction)<=1.0,
						"actual native relocation retains a bounded swept compact contact frontier")
			var claims: Array[Dictionary] = forward_claims(value,status,serials)
			samples.append({"interval":interval,"segment":index,"native_tick":tick,"physics_step":owner._manual_step_count,
				"consumed_delta":owner._consumed_delta,"native_consumed_delta":owner._native_consumed_delta,
				"compact":status.microfragment.observation.duplicate(true),"actual":actual.physical_evidence,
				"motion":claims,"responses":responses,"relocations":receipt.get("claim_relocations",[]),
				"contact_law":receipt.get("native_result",{}).get("contact_law","")})
		if not failure.is_empty():
			break
		var finished: Dictionary = owner.complete_interval()
		if not check(finished.get("accepted",false) and value.world.get_tick_index()==tick+1,
			"forward contact completes one authoritative native interval"):
			failure = finished
			break
		completed += 1
		var continued: Dictionary = owner.synchronize_population()
		if not check(continued.get("accepted",false),"forward contact continues from its completed frontier"):
			failure = continued
			break
		if first_contact_interval>=0 and interval>=first_contact_interval+2:
			break
	status = owner.m5_status()
	check(failure.is_empty() and contact_count>0 and reaction>0.0 and completed>=first_contact_interval+3,
		"real compact-forward impact and two following intervals complete")
	check(forward_counts(owner,status)==expected,"final forward material census closes exactly")
	var signature: Dictionary = {"completed_intervals":completed,"completed_segments":completed_segments,
		"compact_pose":status.get("microfragment",{}).get("observation",{}).get("pose",[]),
		"motion":status.get("motion",[]),"contact_count":contact_count,"target_velocity_change":reaction}
	if workers==1:
		forward_worker_signatures[segments] = signature.duplicate(true)
	else:
		check(forward_worker_signatures.get(segments,{})==signature,"native worker counts preserve exact forward contact results")
	records.append({"case_id":"M5-compact-forward-contact-v1-s%d-w%d"%[segments,workers],
		"segments":segments,"workers":workers,"initial":initial,"release":release,"launch":launch,
		"initial_inventory":initial_inventory,"initial_material_counts":expected,"samples":samples,
		"completed_intervals":completed,"completed_segments":completed_segments,"contact_count":contact_count,
		"first_contact_interval":first_contact_interval,"target_velocity_change":reaction,"failure":failure,
		"final_status":status,"worker_signature":signature,"original_405_identity":"NOT_AN_ORIGINAL_CASE"})


func run() -> void:
	for segments: int in [1,4,16]:
		for workers: int in [1,2]:
			reciprocal_vertical_compact(segments,workers)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all forward-contact fixtures retire their actual owners")
	print("M5_COMPACT_FORWARD_CONTACT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
