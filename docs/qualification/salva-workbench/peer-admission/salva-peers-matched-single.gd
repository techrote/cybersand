extends "res://tests/test_workbench_salva_session.gd"
func run() -> void:
	fresh()
	var points := PackedVector2Array()
	for origin: Vector2 in [Vector2(100,80),Vector2(240,80)]:
		for y: int in range(8):
			for x: int in range(8): points.append(origin+Vector2(x*8,y*8))
	check(fluid.admit(points).get("admitted",0)==128,"matched128-particle single population")
	var first_escape: Dictionary = {}
	var bounds := Rect2(Vector2(100,80),Vector2.ZERO)
	for interval: int in range(600):
		check(advance(1),"full original mechanical interval")
		var p: PackedVector2Array = fluid.snapshot().positions
		check(p.size()==128,"all128 particles conserved")
		for q: Vector2 in p:
			check(q.is_finite(),"finite positions")
			bounds = bounds.expand(q)
			if first_escape.is_empty() and (q.x<20 or q.x>492 or q.y<20 or q.y>452): first_escape={"interval":interval+1,"point":str(q)}
	check(first_escape.is_empty(),"all128 retained throughout600 full intervals")
	print("SALVA_MATCHED_SINGLE ",JSON.stringify({"failures":failures,"first_escape":first_escape,"bounds":str(bounds),"final":fluid.telemetry()}))
	close_fixture()
	quit(0 if failures.is_empty() else 1)
