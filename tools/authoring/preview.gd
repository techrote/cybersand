extends SceneTree
# Is the picture before the click the picture after it? For a stamp and a dab on a real map: preview, place, compare; undo, compare.
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Stamps = preload("res://scripts/workbench_material_stamps.gd")
var host: Node
var wb: Control
var out := ""
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func shot(name: String) -> Image:
	for i: int in 70: await process_frame          # lamps ease in over about a second
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var s: Transform2D = host._world_view_screen_transform()
	var picture := root.get_texture().get_image().get_region(Rect2i(Rect2(s*c.position,c.size*s.get_scale())))
	picture.save_png(out.path_join(name+".png"))
	return picture
# The exact cells and looks, not a picture of them.
func cells(name: String) -> void: host.world_shader.get_shader_parameter("current_world_texture").get_image().save_png(out.path_join(name+"-cells.png"))
func settle() -> void:
	for i: int in 400:
		await process_frame
		if not wb.paint_editor.busy() and ready_now(): break
func run() -> void:
	var job: Dictionary = JSON.parse_string(OS.get_environment("JOB"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(1600,900)
	root.unfocusable = true; root.mouse_passthrough = true
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	while not host.paused: wb.toggle_pause(); await process_frame
	if job.has("reopen"):
		# A fresh process with nothing but the saved file.
		wb._name.text = str(job.reopen)
		var loaded: bool = wb.load_setup()
		for i: int in 240: await process_frame
		while not ready_now(): await process_frame
		while not host.paused: wb.toggle_pause(); await process_frame
		print("PREVIEW reopened ",loaded," ",wb.message)
	else:
		Maps._install(wb,str(job.map),"","")
		while wb._name.text != str(job.map) or not ready_now(): await process_frame
	wb.workspace_layout.set_collapsed(true)
	if job.has("lit"): print("PREVIEW lit '",host.set_material_relief(job.lit.merged({"still":1.0})),"'")
	wb.set_camera(0)
	wb._set_view(Vector2(job.view[0],job.view[1]),Vector2i(int(job.view[2]),int(job.view[3])))
	Engine.time_scale = 0.0
	var editor: Control = wb.paint_editor
	wb._tool.select(0)
	var result := {}
	print("PREVIEW state paused ",host.paused," play ",editor._overlay._on_play()," layers ",wb.strata.active_layer()," tool ",editor.tool_name())
	if job.has("reopen"):
		editor._overlay.hide()
		await shot("reopened")
		cells("reopened")
		print("PREVIEW ",JSON.stringify({"reopened":{"accepted":true}}))
		quit(0)
		return
	for step: Dictionary in job.steps:
		var at := Vector2i(int(step.at[0]),int(step.at[1]))
		editor._overlay.hide()
		await shot(step.name+"-0-before")
		editor._overlay.show()
		if step.has("stamp"):
			var clip: Dictionary = Stamps.unpack(Stamps.read(Stamps.KIT.path_join(str(step.stamp)+".json")))
			clip.generation = editor._current().get("generation",-1)
			editor.clipboard = clip
			editor._tools.select(editor.TOOLS.find("Paste"))
			editor._transparent_paste.button_pressed = true
		else:
			editor._tools.select(editor.TOOLS.find("Brush"))
			editor.material_id = int(step.paint)
			wb._brush.value = int(step.radius)
		editor._overlay.true_preview.on = false
		editor.cursor = at
		for i: int in 3: editor.cursor = at; await process_frame
		await shot(step.name+"-1-tints")
		editor._overlay.true_preview.on = true
		var began := Time.get_ticks_usec()
		editor.cursor = at
		await process_frame
		var first := (Time.get_ticks_usec()-began)/1000.0
		await shot(step.name+"-2-preview")
		# Edge marks are part of the cursor, not the picture: compare without them, with the preview still held.
		var overlay: Control = editor._overlay
		overlay.self_modulate.a = 0.0
		var preview := await shot(step.name+"-3-preview-bare")
		var cost: int = overlay.true_preview.last_usec
		var count: int = overlay.true_preview.updates
		overlay.self_modulate.a = 1.0
		began = Time.get_ticks_usec()
		var ok: bool = editor.paste_at(at) if step.has("stamp") else editor.begin_deferred_brush(at,int(step.paint),int(step.radius),7)
		editor.cursor = Vector2i(-1,-1)
		await settle()
		var landed := (Time.get_ticks_usec()-began)/1000.0
		overlay.hide()
		var placed := await shot(step.name+"-4-placed")
		var there: Color = host.world_shader.get_shader_parameter("current_world_texture").get_image().get_pixelv(at+(Vector2i(3,40) if step.has("stamp") else Vector2i.ZERO))
		print("PREVIEW cell ",step.name," ",there.r8," ",there.g8)
		editor.undo()
		await settle()
		var undone := await shot(step.name+"-5-undone")
		overlay.show()
		if job.has("save"): editor.redo(); await settle()
		result[step.name] = {"accepted":ok,"first_ms":first,"build_ms":cost/1000.0,"updates":count,"landed_ms":landed,"message":wb.message}
	if job.has("save"):
		editor._overlay.hide()
		await shot("kept")
		cells("kept")
		wb._name.text = str(job.save)
		result["save"] = {"accepted":wb.save_setup(),"message":wb.message}
	print("PREVIEW ",JSON.stringify(result))
	quit(0)
