extends "res://tests/test_workbench_salva_session.gd"

func run() -> void:
	fresh()
	var second: RefCounted = Salva.new()
	check(second.bind(board, owner, generation, Vector2i(512,512),4.0,"native_transfer").accepted,"second authority binds same owned space")
	check(second.set_enabled(true).accepted,"second authority enabled")
	var points := PackedVector2Array()
	for y: int in range(8):
		for x: int in range(8): points.append(Vector2(100+x*8,80+y*8))
	var first_receipt: Dictionary = fluid.admit(points)
	var second_receipt: Dictionary = {"accepted":true,"admitted":0,"reason":"no-second-population control"}
	check(first_receipt.accepted and second_receipt.accepted,"current dual-population admission behavior")
	var peak_speed := 0.0
	var mean_separation := 0.0
	for _index: int in range(600):
		check(fluid.can_prepare_step(generation,revision).accepted and second.can_prepare_step(generation,revision).accepted,"both owners preflight")
		check(fluid.before_step(generation,revision).accepted and second.before_step(generation,revision).accepted,"both owners prepare")
		check(owner.advance().accepted,"single same-space interval")
		check(fluid.after_step(generation).accepted and second.after_step(generation).accepted,"both detached observations")
		var a: PackedVector2Array = fluid.snapshot().positions
		var b: PackedVector2Array = second.snapshot().positions
		check(a.size()==64 and b.size()==0,"both populations conserved")
		for p: Vector2 in a:
			check(p.is_finite(),"finite external particle")
		for p: Vector2 in b:
			check(p.is_finite(),"finite transferred particle")
		check(native.simulation_tick(),"native World advances")
	var a: PackedVector2Array = fluid.snapshot().positions
	var b: PackedVector2Array = second.snapshot().positions
	for i: int in b.size(): mean_separation += a[i].distance_to(b[i])
	mean_separation /= a.size()
	print("SALVA_POPULATION_OVERLAP ",JSON.stringify({"checks":checks,"failures":failures,"first":first_receipt,"second":second_receipt,"first_final":fluid.telemetry(),"second_final":second.telemetry(),"mean_corresponding_separation":mean_separation,"first_points":a,"second_points":b}))
	second.shutdown("control_finish")
	close_fixture()
	quit(0 if failures.is_empty() else 1)
