extends SceneTree
const LEASES: StringName = &"_cybersand_physics_space_leases_v1"

class RecordedFailureWorkshop extends "res://scripts/rapier_synthesis_workshop.gd":
	# Expected refusal still stops the real scene through its ordinary failure
	# state. Keep intentionally injected errors out of the engine-error channel.
	func _fail(message: String) -> void:
		_failures.append(message)
		if _notice != null: _notice.text = "STOPPED: " + message

var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
func _initialize() -> void: run.call_deferred()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WORKSHOP_RESPONSE: " + label)

func run() -> void:
	for mode: String in ["row_count","nonfinite","body_identity","sample_identity","completed_frontier","already_consumed","stale_age","zero_effect","normal"]:
		var scene := RecordedFailureWorkshop.new()
		root.add_child(scene)
		scene.set_physics_process(false)
		check(scene.select_specimen("water"),mode+": actual privately owned Water World admits")
		scene._tick()
		var before: Dictionary = scene.evaluation_status()
		check(before.physics_steps==1 and before.native_tick==1 and scene._pending_response.size()==9,
			mode+": actual native response follows exactly one completed turn")
		var body: RigidBody2D = scene._bodies[0]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var packet: PackedFloat32Array = scene._pending_response.duplicate()
		match mode:
			"row_count": packet.resize(8)
			"nonfinite": packet[1]=NAN
			"body_identity": packet[0]=2.0
			"sample_identity": packet[8]+=1.0
			"completed_frontier": scene._pending_tick+=1
			"already_consumed":
				var affected: int = scene._session.apply_cellular_results(scene._pending_tick,packet)
				scene._native_response_outcome={"accepted":true,"affected_bodies":affected,"tick":scene._pending_tick}
				pose=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
				velocity=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			"stale_age":
				# The real base API issues newer snapshots without a physical step.
				for sample: int in range(9): scene._session.pack_body_states()
			"zero_effect":
				for index: int in range(1,8): packet[index]=0.0
		scene._pending_response=packet
		scene._tick()
		var after: Dictionary = scene.evaluation_status()
		var valid: bool = mode in ["zero_effect","normal"]
		if valid:
			check(after.failures.is_empty() and after.physics_steps==2 and after.native_tick==2,
				mode+": valid packet continues both actual clocks once")
			check(after.native_response.accepted and after.native_response.validated_rows==1,
				mode+": validated consumption is separately reported")
			check(after.native_response.affected_bodies==(0 if mode=="zero_effect" else 1),
				mode+": nonzero effect count does not classify valid zero-effect rows as failure")
		else:
			check(after.failures.size()==1 and not after.native_response.accepted,
				mode+": refusal is visible and cannot appear successful")
			check(after.physics_steps==1 and after.native_tick==1 and after.publication==before.publication,
				mode+": refusal advances neither clock nor completed publication")
			check(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)==pose
				and PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)==velocity,
				mode+": refused packet does not move the actual body")
			check(scene._pending_tick>=0 and scene._pending_response.size()==packet.size(),
				mode+": refused pending work is retained for diagnostics")
			if mode=="stale_age":
				check(after.native_response.phase=="quarantined" and after.native_response.stale_rejections==1,
					"actual stale-age refusal has explicit quarantine outcome")
			else:
				check(after.native_response.phase=="preflight" and after.native_response.reason==mode,
					mode+": malformed identity refuses before native dispatch")
			scene._tick()
			check(scene._session.manual_step_count()==1 and int(scene._world.get_tick_index())==1,
				mode+": stopped scene cannot silently retry partial delivery")
		rows.append({"mode":mode,"physics_steps":after.physics_steps,"native_tick":after.native_tick,
			"outcome":after.native_response,"expected_refusals":after.failures})
		scene.free()
		await process_frame
	check(get_meta(LEASES,{}).is_empty(),"all valid and refused World leases retire")
	print("RAPIER_WORKSHOP_RESPONSE_REFUSAL ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"rows":rows}))
	quit(0 if failures.is_empty() else 1)
