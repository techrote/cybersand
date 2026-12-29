extends SceneTree

const Blend := preload("res://scripts/workbench_actor_interpolation.gd")
class MeterHost extends Control:
	var expected := {}
	func workbench_physical_frame_owned(candidate: Dictionary) -> bool:
		return is_same(candidate,expected)


var checks := 0
var failures := []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)


func receipt(step: int, timestamp: int, pose: Transform2D, changes: Dictionary = {}, member_changes: Dictionary = {}) -> Dictionary:
	var body := {"slot":0,"rid":55,"instance_id":17,"generation":3,"step":step,"pose":pose}
	body.merge(member_changes,true)
	body.make_read_only()
	var cast := {17:body}
	cast.make_read_only()
	var result := {"step":step,"completed_usec":timestamp,"owner":5,"bridge":4,"epoch":2,"world_generation":7,"session":8,"instances":cast}
	result.merge(changes,true)
	result.make_read_only()
	return result


func frame(current: Dictionary, age: int) -> Dictionary:
	var pose: Transform2D = current.instances[17].pose
	var poses := {0:pose}
	poses.make_read_only()
	var parts := [{"water_body_index":0,"transform":pose},{"physical_body_index":0,"transform":pose*Transform2D(0.3,Vector2(5,1))}]
	return {"draw_usec":current.completed_usec+age,"valid":true,"poses":poses,"reasons":{},"physical_frame":current,"parts":parts}


func _initialize() -> void:
	var smooth := Blend.new()
	var before := receipt(3,100000,Transform2D(deg_to_rad(175),Vector2(12,24)))
	var after := receipt(4,116000,Transform2D(deg_to_rad(-175),Vector2(16,22)))
	var visible := frame(after,8000)
	var snapshot: Array = visible.parts
	var original: Array = snapshot.duplicate(true)
	smooth.retain(before)
	smooth.apply(visible,true)
	check(not visible.has("interpolated_poses"),"default off")
	smooth.enabled = true
	smooth.apply(visible,true)
	var pivot := Transform2D(PI,Vector2(14,23))
	check(visible.has("interpolated_poses") and visible.interpolated_poses.is_read_only(),"presentation only")
	check(visible.parts[0].transform.is_equal_approx(pivot),"short arc")
	check(visible.parts[1].transform.is_equal_approx(pivot*Transform2D(0.3,Vector2(5,1))),"compound child")
	check(visible.poses[0] == after.instances[17].pose and snapshot == original,"retained endpoint")
	var meter := preload("res://tests/workbench_pace_meter.gd").new()
	var owner := MeterHost.new()
	meter.host = owner
	owner.expected = before
	var bound := receipt(4,116000,after.instances[17].pose,{"completed_parts":original})
	visible = frame(bound,8000)
	smooth.apply(visible,true)
	check(meter._completed_blend(visible,bound,visible.parts),"observer accepts only a verified interpolation")
	var stale: Array = visible.parts.duplicate(true)
	stale[1].transform.origin.x += 0.1
	check(not meter._completed_blend(visible,bound,stale),"observer refuses incorrect child transform")
	var modified: Array = visible.parts.duplicate(true)
	modified[0]["flight_live"] = true
	check(not meter._completed_blend(visible,bound,modified),"observer refuses altered markings")
	owner.expected = {}
	check(not meter._completed_blend(visible,bound,visible.parts),"observer refuses retired actor")
	owner.free()
	for gap: int in [16667,33333]:
		for fraction: float in [0.0,0.25,0.5,0.75,1.0,1.25]:
			smooth.retain(before)
			visible = frame(receipt(4,100000+gap,after.instances[17].pose),roundi(gap*fraction))
			smooth.apply(visible,true)
			var point: Vector2 = visible.parts[0].transform.origin
			check(absf(point.x - (12.0+4.0*minf(1.0,fraction))) < 0.001,"30/60 Hz interpolation without prediction")
	var cases := [
		["paused",before,after,8000,false],
		["late",before,after,18000,true],
		["future",before,after,-1,true],
		["step gap",before,receipt(5,116000,after.instances[17].pose),8000,true],
		["teleport",before,receipt(4,116000,Transform2D(PI,Vector2(42,18))),8000,true],
		["angle jump",before,receipt(4,116000,Transform2D(0,Vector2(12,24))),8000,true],
		["nonfinite",before,receipt(4,116000,Transform2D(0,Vector2.INF)),8000,true],
		["singular",before,receipt(4,116000,Transform2D(Vector2.ZERO,Vector2.ZERO,Vector2(12,24))),8000,true],
		["stall",before,receipt(4,300000,after.instances[17].pose),8000,true],
	]
	for key: String in ["epoch","world_generation","owner","session","bridge"]:
		cases.append([key,before,receipt(4,116000,after.instances[17].pose,{key:999}),8000,true])
	for key: String in ["generation","rid","slot","instance_id"]:
		cases.append([key,receipt(3,100000,before.instances[17].pose,{},{key:999}),after,8000,true])
	for item: Array in cases:
		smooth.retain(item[1])
		visible = frame(item[2],item[3])
		smooth.apply(visible,item[4])
		check(not visible.has("interpolated_poses"),item[0])
	# Pausing or retiring consumes the pair. Resuming the same frame cannot
	# jump back to an old midpoint.
	smooth.retain(before)
	smooth.apply(frame(after,4000),false)
	visible = frame(after,8000)
	smooth.apply(visible,true)
	check(not visible.has("interpolated_poses"),"pause retires pair")
	print("ACTOR_INTERPOLATION ",JSON.stringify({"checks":checks,"failures":failures,"status":smooth.status()}))
	quit(int(not failures.is_empty()))
