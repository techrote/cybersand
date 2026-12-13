extends "res://tests/test_rapier_native_replacement.gd"
# Isolate float32 cancellation in the actual native preparation boundary. The
# same four-epsilon representation rule must account for its COM/offset inputs;
# an authored origin edit remains a different mechanical state and refuses.
func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	adapter = ClassDB.instantiate(&"CyberDemoBridge")
	var case_id: int = 0
	for point: Vector2 in [Vector2(8,8),Vector2(50.5,50.5)]:
		for com: Vector2 in [Vector2(64,64),Vector2(120,-120),Vector2(128,127.75)]:
			for angle: float in [0.1,0.37,0.7,1.2,PI*0.5]:
				case_id += 1
				var c: Dictionary = cohort(case_id,0)
				PhysicsServer2D.body_set_state(c.bodies[0].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(angle,point))
				PhysicsServer2D.body_set_param(c.bodies[0].get_rid(),PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS,com)
				c.owner.refresh_all_states()
				c.sample = c.owner.pack_sample(c.drives)
				var before: String = native.get_physical_state_hash()
				var token: int = prepare(c,false)
				check(token > 0,"point%s/com%s/angle%.4f: %s" % [point,com,angle,adapter.get_last_error()])
				if token > 0: adapter.discard_liquid_world(native,token)
				check(prepare(c,false,"origin") == 0,"actual shifted origin remains refused at supported COM bounds")
				check(native.get_physical_state_hash() == before and native.get_tick_index() == 0,
					"positive private preparation and negative control preserve the current native state")
				var states: PackedFloat64Array = c.sample.states
				var reconstructed: Vector2 = Vector2(states[12],states[13])-Vector2(c.sample.bodies[0].local_com).rotated(states[3])
				records.append({"point":point,"local_com":com,"angle":angle,
					"actual_origin_roundtrip_error":reconstructed-point,"accepted":token>0})
				retire(c)
	print("RAPIER_NATIVE_ORIGIN_PRECISION ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"prepared native body-origin admission; no integration or trajectory tolerance"}))
	quit(0 if failures.is_empty() else 1)
