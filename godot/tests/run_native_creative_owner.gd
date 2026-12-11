extends SceneTree

# Portable evaluator uses the ordinary Workbench and its real controller.
# The bounded observer copies only scalar receipt diagnostics, not World data.
var host: Control
var started: int = 0
var ready_at: int = 0
var previous_frame: int = 0
var frame_gaps: Array[int] = []
var operations: Array[Dictionary] = []
var last_operation: int = -1
var finishing: bool = false
var output: String

func _initialize() -> void:
	started=Time.get_ticks_usec()
	previous_frame=started
	output=OS.get_environment("CREATIVE_OWNER_DIAGNOSTIC")
	if output.is_empty(): output="user://creative-owner.json"
	auto_accept_quit=false
	root.close_requested.connect(_finish)
	root.window_input.connect(_on_input)
	set_meta("cybersand_feature","shared_workbench")
	_start.call_deferred()

func _start() -> void:
	host=load("res://main.tscn").instantiate()
	root.add_child(host)
	root.title="CyberSand · Creative Workbench · Ctrl+F12 diagnostics"

func _process(_delta: float) -> bool:
	if finishing: return false
	var now: int=Time.get_ticks_usec()
	if frame_gaps.size()<65536: frame_gaps.append(now-previous_frame)
	previous_frame=now
	if not is_instance_valid(host): return false
	var wb: Control=host.shared_workbench
	if not is_instance_valid(wb): return false
	if ready_at==0 and not wb.applied.is_empty() and not wb.busy():
		ready_at=now
		print("CREATIVE_OWNER_READY ",JSON.stringify({"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"godot":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
			"renderer":RenderingServer.get_current_rendering_driver_name(),"mode":OS.get_environment("CREATIVE_OWNER_MODE")}))
	var editor: Control=wb.paint_editor
	if is_instance_valid(editor):
		var receipt: Dictionary=editor.last_receipt
		var id: int=int(receipt.get("operation_id",-1))
		if id>=0 and id!=last_operation:
			last_operation=id
			var row: Dictionary={}
			for key: String in ["operation_id","status","kind","termination","reason","generation","revision","tick",
					"checked","applied","changed","requested_cells","elapsed_usec","maximum_slice_usec","native_slice_calls",
					"native_burst_profile","authoring_phase_profile","creative_phase_profile","recovery_possible"]:
				if receipt.has(key): row[key]=receipt[key]
			if operations.size()>=256: operations.pop_front()
			operations.append(row)
	var smoke: float=OS.get_environment("CREATIVE_OWNER_SMOKE_SECONDS").to_float()
	if smoke>0.0 and ready_at>0 and float(now-ready_at)/1000000.0>=smoke: _finish()
	return false

func _on_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode==KEY_F12:
		_write("checkpoint")

func _percentile(sorted: Array[int],fraction: float) -> int:
	return sorted[clampi(ceili(float(sorted.size())*fraction)-1,0,sorted.size()-1)] if not sorted.is_empty() else 0

func _write(stage: String) -> void:
	var sorted: Array[int]=frame_gaps.duplicate()
	sorted.sort()
	var report: Dictionary={"schema":"native-creative-owner-v1","stage":stage,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"tree":OS.get_environment("CYBERSAND_SOURCE_TREE"),
		"mode":OS.get_environment("CREATIVE_OWNER_MODE"),"godot":Engine.get_version_info().string,
		"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_driver_name(),
		"display":DisplayServer.get_name(),"elapsed_usec":Time.get_ticks_usec()-started,
		"ready_usec":ready_at-started if ready_at>0 else -1,"frame_samples":sorted.size(),
		"frame_gap_p95_usec":_percentile(sorted,.95),"frame_gap_p99_usec":_percentile(sorted,.99),
		"frame_gap_max_usec":sorted.back() if not sorted.is_empty() else 0,
		"engine_static_memory_peak_bytes":OS.get_static_memory_peak_usage(),"recent_native_receipts":operations}
	var file:=FileAccess.open(output,FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(report,"\t")+"\n")
		file.close()

func _finish() -> void:
	if finishing: return
	_write("before_teardown")
	finishing=true
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	_write("teardown_completed")
	print("CREATIVE_OWNER_TEARDOWN")
	quit()
