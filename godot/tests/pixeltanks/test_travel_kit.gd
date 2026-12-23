extends SceneTree

# Real MachineryRuntime and matched controls. The Belt switch owns presentation
# only. A/B evidence is invalid if a cosmetic toggle changes even one pose.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Treads = preload("res://scripts/pixeltanks/pixeltanks_virtual_treads.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _drive(wrap: bool) -> Array:
	var rt := Runtime.new()
	root.add_child(rt)
	var trace: Array = []
	var initial := {"vehicle":"mammoth", "architecture":"raycast_virtual", "environment":"owner_workyard",
		"extent":Vector2i(1024,512), "workers":1}
	if not rt.configure(initial):
		check(false,rt.last_error)
		rt.free()
		return trace
	var v: Node = rt.vehicle
	check(v.approach_run() == 0.0 and v.traction_control() == 0.0, "defaults")
	v.set_visual_belt(wrap)
	v.set_approach_run(1)
	v.set_traction_control(1)
	var low := 0
	var trial := OS.get_environment("CYBERSAND_TRACK_TRIAL") == "1"
	var advancing := false
	for i: int in range(1620):
		var work := i >= 880 and i < 900
		var braking := i < 120 or i == 900
		var s: Dictionary = rt.step({"drive":0.65 if i >= 120 else 0.0,"brake":braking,"brace":work},true)
		if rt.failed or s.tick != i+1 or s.tick != s.native_tick:
			check(false,"Incomplete step %d" % i)
			break
		var track: Dictionary = s.vehicle.track_lab
		var ratio := float(track.climb_ratio)
		var rated := float(v.definition.drive_torque) / float(v.definition.wheel_radius)
		var max_force := float(track.maximum_brake_force) if braking else rated * ratio
		if (work or braking or not trial) and ratio != 1.0:
			check(false,"Direct drive interlock %d" % i)
			break
		if ratio > 1.0: low += 1
		if not is_finite(ratio) or ratio < 1.0 or ratio > 4.0 or track.traction_absolute > max_force + 0.001 \
				or track.drive_power_bound_used > rated * float(v.definition.target_speed) + 0.01 \
				or s.vehicle.native_contact_queries > s.vehicle.native_contact_query_limit:
			check(false,"Physical cap %d" % i)
			break
		if wrap and v._visual_travel.size() != v.definition.wheel_count:
			check(false,"Incomplete drawing state")
			break
		advancing = advancing or s.position.x > 355.0
		trace.append([s.position,s.velocity,s.vehicle.rotation,s.vehicle.angular_velocity,
			s.vehicle.track_speed,s.vehicle.contact_count,s.material.get("track_relocated",0),ratio])
	check(low > 0 if trial else low == 0,"Expected gearbox activity")
	if trial: check(advancing,"Moving past the bank with an actual brake interruption")
	print("TRACK_WITNESS ",[wrap,trial,trace.size(),low,rt.observation().position])
	rt.close()
	rt.free()
	return trace

func _run() -> void:
	var history := PackedFloat32Array()
	var rows: Array[Dictionary] = [{"extension":1.0},{"extension":7.0}]
	Treads.update_strokes(history,rows,Runtime.DT)
	check(history == PackedFloat32Array([1.0,7.0]),"First visible pose")
	rows.reverse()
	Treads.update_strokes(history,rows,Runtime.DT)
	check(is_equal_approx(history[0],1.6) and is_equal_approx(history[1],5.6),"Droop and compression rates")
	for tilt: float in [-2.9,-0.5,0.0,0.7,2.8]:
		var axis := Vector2.RIGHT.rotated(tilt)
		var wheels := PackedVector2Array()
		for p: Vector2 in [Vector2(-15,8),Vector2(-5,1),Vector2(5,7),Vector2(15,4)]:
			wheels.append(p.rotated(tilt))
		var path := Treads.wrap_path(wheels,axis,3.5)
		check(path.size() >= 8 and path.size() < 64 and path[0] == path[-1],"Closed loop")
		var marks := Treads.marks(path,0.7)
		check(not marks.is_empty() and marks.size() <= Treads.MAX_MARKS,"Bounded tread marks")
		for mark: Vector4 in marks: check(mark.is_finite(),"Finite tread")
	var a := _drive(false)
	var b := _drive(true)
	check(a.size() == 1620 and a == b, "Belt changed movement or soil projection")
	print("TRACK_CHECK ",checks," failures ",failures)
	quit(0 if failures == 0 else 1)
