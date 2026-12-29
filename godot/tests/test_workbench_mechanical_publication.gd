extends "res://tests/test_workbench_mechanical_shared.gd"

# A stale peer is injected only in this test process. Native, Rapier, display
# and recovery run through the same Main callbacks used by the Workbench.
var leave_open := false

func include_peer() -> bool:
	return true


func frontier() -> Dictionary:
	var worker: RefCounted = host.simulation_worker
	var s: Node = host.physical_actor_session
	return {"raw":worker._world.get_tick_index(),"actor":s.tick,"manual":s.bridge.manual_step_count(),
		"segments":controller.material._owner.manual_step_count(),"published":worker._mechanical_published_tick,
		"sample":worker._workbench_completed_sample,"step":host._workbench_completed_step,
		"stamp":host._workbench_completed_step_usec,"ack":worker._workbench_step_serial,
		"visible":host.latest_snapshot.tick_index,"accepted":controller.completed_intervals,
		"credited_segments":controller.completed_segments,"actor_receipt":s.bridge._last_snapshot}

func shared() -> void:
	if not check(bench.step_once(),"ordinary prepared Step"): return
	if not await until(ready_actor,"ordinary frontier",10000): return
	controller._mixed.button_pressed = true
	if not check(controller.enable().accepted,"one mixed lease"): return
	if not check(bench.step_once(),"first shared Step"): return
	if not await until(func()->bool: return not controller.active() or not bench.step_pending,"single shared completion",8000): return
	if not check(controller.active() and controller.completed_intervals==1 and controller.completed_segments==4,
			"healthy shared Step / "+controller.fault): return
	await capture("publication-accepted")
	# A real selection survives Step. The Copy button and keyboard shortcut
	# use this path without a new pointer gesture on the World.
	bench.paint_editor.selection = Rect2i(80,80,4,4)
	check(bench.paint_editor._ready_to_author(),"healthy lease admits native capture")

	var worker: RefCounted = host.simulation_worker
	var bridge: RefCounted = host.physical_actor_session.bridge
	var before := frontier()
	if not check(before.visible==before.raw and before.published==before.raw and before.step==before.actor \
			and before.ack==bench.step_serial and bridge._accepted_samples.size()>1,"accepted counters and multiple peers / "+str([before,bench.step_serial,bridge._accepted_samples])): return
	# Fence only the final body as if a newer response already spent its
	# authority. All other rows would still be independently applicable.
	bridge._accepted_samples[-1] = (bridge._serial+16) % bridge.SAMPLE_SERIAL_LIMIT
	var peer_fences: PackedInt64Array = bridge._accepted_samples.duplicate()
	if not check(bench.step_once(),"late refusal requested"): return
	if not await until(func()->bool: return not controller.active(),"held on final response",8000): return
	for i: int in 5: await physics_frame
	var after := frontier()
	records.append({"before":before,"after":after,"held":controller.fault})
	check(controller.fault.contains("duplicate") and controller.last_interval.get("native_completed",false)
		and not controller.last_interval.accepted,"specific held receipt / "+controller.fault)
	check(after.raw==before.raw+1 and after.actor==before.actor+1 and after.manual==before.manual+1
		and after.segments==before.segments+controller.updates_a_turn(),"retain actual uncredited motion")
	for key: String in ["published","sample","step","stamp","ack","visible","accepted","credited_segments","actor_receipt"]:
		check(before[key]==after[key],"last accepted "+key)
	check(bridge._accepted_samples==peer_fences and not bridge.last_application.accepted,"no partial peer credit")
	check(host.paused and host.physical_actor_session._suspended and not bench.step_pending and not bench.step_requested,
		"no busy latch or continued pilot")
	check(not worker.workbench_mechanical_publish(controller.lease_id).accepted
		and not worker.workbench_mechanical_pump(controller.lease_id).accepted,"no status retry on retired frontier")
	check(not bench.step_once() and not bench.toggle_pause() and frontier()==after,"refuse Step and Play without change")
	check(not bench.paint(Vector2i(80,80),2) and not bench.pilot_instance(2),"held roster and terrain refuse edits")
	var copied: bool = bench.paint_editor.copy_selection()
	var state: Dictionary = worker.paint_state()
	records[0]["selection"] = {"copy_admitted":copied,"queued":state.queued,"editor_busy":bench.paint_editor.busy()}
	if not check(not copied and not state.queued and not bench.paint_editor.busy(),
			"held selection cannot queue native Copy / "+str(records[0].selection)): return
	var request: Dictionary = bench.paint_editor._request("capture",state)
	request.region = Rect2i(80,80,4,4)
	var native_capture: Dictionary = worker.paint_queue(request)
	if not check(native_capture.status=="refused" and native_capture.reason==controller.last_interval.reason and not worker.paint_state().busy,
			"retired owner refuses even a directly submitted capture / "+str(native_capture)): return
	records[0].selection["worker_refusal"] = native_capture.reason

	if not await until(func()->bool: return bench._status.text.begins_with("HELD"),"visible held label",5000): return
	await capture("publication-held")
	if "--interactive-hold" in OS.get_cmdline_user_args() and failures.is_empty():
		leave_open = true
		root.title = "CyberSand  /  Phase 3  /  Injected stale response  /  Restore start to play"
		controller.open_panel()
		print("PHASE3_INTERACTIVE_HOLD ",JSON.stringify(records))
		return
	var old: WeakRef = weakref(host.physical_actor_session)
	var retired: WeakRef = weakref(worker._world)
	bridge = null
	worker = null
	if not check(controller.restore_start(),"Restore start allowed"): return
	host = null
	if not await until(func()->bool: return current_scene!=null and current_scene.get("shared_workbench")!=null and old.get_ref()==null and retired.get_ref()==null,"retire both owners",15000): return
	host = current_scene
	bench = host.shared_workbench
	if not await until(ready_actor,"fresh ordinary roster",12000): return
	var tick: int = host.latest_snapshot.tick_index
	if not check(bench.step_once(),"Step after Restore"): return
	if not await until(ready_actor,"post-recovery completion",8000): return
	check(not host.workbench_mechanical_active() and host.latest_snapshot.tick_index==tick+1,"new ordinary World accepts one Step")
	await capture("publication-restored")
	bench.paint_editor.selection = Rect2i(80,80,4,4)
	if not check(bench.paint_editor.copy_selection(),"new World accepts the same Copy"): return
	if not await until(func()->bool: return not bench.paint_editor.busy(),"fresh capture completed",5000): return
	var copied_area: Dictionary = bench.paint_editor.clipboard
	check(copied_area.get("size")==Vector2i(4,4) and copied_area.get("materials",[]).size()==16
		and copied_area.get("generation")==host.simulation_worker.paint_state().generation,
		"only the rebuilt World supplies the 16-cell clipboard")
	records[0].selection["restored_cells"] = copied_area.get("materials",[]).size()

func finish() -> void:
	if not leave_open: super.finish()
