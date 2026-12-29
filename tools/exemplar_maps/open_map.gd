extends SceneTree
# Opens one exemplar map in the ordinary Workbench: exact cells, the map's own light when the renderer
# can do it, paused at tick 0 with the pilot in the seat. MAP_ID, and optionally MAP_RIDE.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	set_meta("cybersand_feature","shared_workbench")
	var host: Node = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	var wb: Control
	while wb == null or host.latest_snapshot == null or wb.applied.is_empty() or wb.busy(true):
		await process_frame
		wb = host.shared_workbench
	wb.display.start()
	while not host.paused:
		wb.toggle_pause()
		await process_frame
	var id := OS.get_environment("MAP_ID")
	if id.is_empty(): return
	if CyberMaterialRelief.available().is_empty() and not FileAccess.file_exists("user://workbench/lighting.json"): wb.lighting.change("on",true)
	if not Maps._install(wb,id,"",OS.get_environment("MAP_RIDE")):
		push_error("Map refused: "+str(wb.message))
		return
	while wb._name.text != id or wb.busy(true): await process_frame
	wb.workspace_layout.set_collapsed(true)
	wb.set_camera(1)
	DisplayServer.window_set_title("CyberSand · "+id)
