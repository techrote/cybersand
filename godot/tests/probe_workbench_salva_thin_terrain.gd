extends "res://tests/test_workbench_salva_session.gd"

# Exact native-cell basin and particle lattice from the owner-action UI fixture.
func run() -> void:
	fresh()
	check(native.diagnostic_fill_rect(Vector2i.ZERO,Vector2i(512,512),0),"blank real native World")
	for rect: Rect2i in [Rect2i(40,170,181,9),Rect2i(40,40,9,139),Rect2i(212,40,9,139)]:
		check(native.diagnostic_fill_rect(rect.position,rect.size,58),"exact UI Hard wall basin")
	var closed: bool = OS.get_environment("SALVA_TEST_CLOSED")=="1"
	if closed: check(native.diagnostic_fill_rect(Vector2i(40,32),Vector2i(181,9),58),"actual native roof control")
	install_terrain()
	var viscosity := float(OS.get_environment("SALVA_TEST_VISCOSITY"))
	fluid.viscosity_coefficient = viscosity
	var points := PackedVector2Array()
	for y: int in range(76,117,8):
		for x: int in range(76,149,8): points.append(Vector2(x,y))
	var jet := Vector2(float(OS.get_environment("SALVA_TEST_JET_X")),float(OS.get_environment("SALVA_TEST_JET_Y")))
	check(fluid.admit(points,jet).get("admitted",0)==60,"exact UI lattice 60")
	var first: Dictionary = {}
	var all_max_speed := 0.0
	var peak_upward_speed := 0.0
	var late_squared_speed := 0.0
	var late_samples := 0
	var intervals := int(OS.get_environment("SALVA_TEST_INTERVALS")) if OS.has_environment("SALVA_TEST_INTERVALS") else 180
	for interval: int in range(intervals):
		var previous: PackedVector2Array = fluid.snapshot().positions
		var previous_velocities: PackedVector2Array = fluid._fluid.call("get_velocities")
		if not advance(1): break
		var after: PackedVector2Array = fluid.snapshot().positions
		var current_velocities: PackedVector2Array = fluid._fluid.call("get_velocities")
		for index: int in after.size():
			all_max_speed = maxf(all_max_speed,current_velocities[index].length())
			peak_upward_speed = maxf(peak_upward_speed,-current_velocities[index].y)
			if interval >= intervals-60:
				late_squared_speed += current_velocities[index].length_squared()
				late_samples += 1
			if first.is_empty() and (after[index].x < 40.0 or after[index].x > 221.0 or after[index].y > 180.0 or (closed and after[index].y < 32.0)):
				first={"interval":interval+1,"index":index,"before":previous[index],"after":after[index],
					"velocity_before":previous_velocities[index],"velocity_after":current_velocities[index]}
	var final: PackedVector2Array = fluid.snapshot().positions
	var low := Vector2(INF,INF)
	var high := Vector2(-INF,-INF)
	for point: Vector2 in final:
		low=low.min(point)
		high=high.max(point)
	check(first.is_empty(),"thin native boundary retains every particle")
	print("WORKBENCH_SALVA_THIN_TERRAIN ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,
		"first_escape":first,"min":low,"max":high,"max_speed":all_max_speed,
		"peak_upward_speed":peak_upward_speed,"late_rms_speed":sqrt(late_squared_speed/maxi(late_samples,1)),
		"segments":fluid.mechanical_segments,"viscosity":viscosity,"closed":closed,"jet":jet,"intervals":fluid.telemetry().steps,
		"backend_segments":owner.solver_segment_count(),"population":final.size()}))
	close_fixture()
	quit(0 if failures.is_empty() else 1)
