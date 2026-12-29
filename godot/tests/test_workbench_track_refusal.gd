extends "res://tests/test_workbench_fleet_session.gd"

# Refusal transport only. Use the actual Scout proxy sample and the existing
# frozen-packet fixture. The unavailable crop is an intentional sensor fault.
const Setup = preload("res://scripts/workbench_setup.gd")

class MissingCrop extends RefCounted:
	var reads := 0
	func prepare_workbench_tracked_terrain() -> bool: return true
	func workbench_track_surface_crop(_origin: Vector2i, _size: Vector2i) -> PackedByteArray:
		reads += 1
		return PackedByteArray()

var reason := ""
var stale := ""
var generic := ""


func run() -> void:
	host = Node2D.new()
	root.add_child(host)
	var setup := Setup.fresh(PackedInt32Array(),Vector2i(512,512))
	setup.actors.append(Setup.instance("pixeltank_scout_virtual",1,Vector2(220,300)))
	setup.selected = 1
	setup.next_id = 2
	check(instantiate(Setup.physical_definitions(setup),4),"real tracked owner")
	if session.active(): _exercise()
	session.free()
	host.free()
	print("WORKBENCH_TRACK_REFUSAL ",JSON.stringify({"checks":checks,"failures":failures,
		"passed":failures==0,"reason":reason,"stale":stale,"generic":generic}))
	quit(0 if failures==0 else 1)


func _exercise() -> void:
	var sample := session.pack_workbench_sample()
	check(sample.get("track_sections") == PackedInt32Array([0]),"only the Scout drive section requests a crop")
	if not sample.has("track_sections"): return
	var frozen := packet_for(sample)
	frozen["sample_tick"] = 42
	frozen.rows[0]["local_com"] = sample.bodies[0].local_com
	var original := frozen.duplicate(true)
	var sensor := MissingCrop.new()
	# An isolated worker with no background thread or live World leases.
	var worker := CyberSimulationWorker.new()
	worker._world = sensor
	worker._workbench_extent = Vector2i(512,512)
	worker._workbench_consumed_sample = sample
	# Malformed native rows must not index a peer or request a sensor read.
	for id: int in [0,sample.bodies.size()+1]:
		var bad := frozen.duplicate(true)
		bad.rows[0].id = id
		worker._capture_workbench_result(bad)
		check(worker._workbench_display.is_empty() and sensor.reads==0,"invalid body rejected before capture")
	worker._capture_workbench_result(frozen)
	var reply := worker._workbench_result
	check(sensor.reads==1 and frozen==original,"single failed read leaves the frozen native packet intact")
	check(not reply.valid and reply.get("rows",[]).is_empty() and not reply.has("track_surfaces")
		and worker._workbench_display.is_empty(),"no applicable wrench, surface or display authority")
	for field: String in ["session","epoch","response","sample_tick"]:
		check(reply.get(field)==frozen[field],"refusal preserves "+field)
	check(session.apply_workbench_results(1,reply)==0,"failed read cannot move the rig")
	reason = session.bridge.last_application.refusal
	check(reason=="tracked_surface_unavailable" and not session.bridge.last_application.accepted,
		"current owner receives the actual failure")
	var replaced := reply.duplicate()
	replaced.session += 1
	# Model a partially spent per-step probe budget in the new session.
	# A late packet cannot replenish it by clearing current observations.
	session.bridge._track_step = session.bridge.manual_step_count()
	session.bridge._track_queries[0] = 2

	check(session.apply_workbench_results(2,replaced)==0,"wrong session still refused")
	stale = session.bridge.last_application.refusal
	check(stale=="owner_or_response","owner check precedes the diagnostic")
	check(session.bridge._track_step==session.bridge.manual_step_count() and session.bridge._track_queries.get(0,0)==2,
		"stale packet preserves the current probe budget")

	var other := reply.duplicate()
	other.reason = "unknown"
	check(session.apply_workbench_results(3,other)==0,"other invalid replies still refused")
	generic = session.bridge.last_application.refusal
	check(generic=="native_refusal","unknown reasons retain normal classification")
	check(session.bridge._track_step==-1 and session.bridge._track_queries.is_empty(),
		"actual owner refusal retires surface observations")
