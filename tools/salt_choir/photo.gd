extends SceneTree
# Opens one district the way Maps does and carries out JOB in lit Vulkan: photographs, blasts, brush strokes, turns.
# JOB = {"map":id,"breakable":bool,"w":px,"h":px,"acts":[{"shot":name,"view":[x,y,w,h]},{"blast":[x,y],"r":n},
#        {"turns":n},{"dab":[x,y],"r":n,"m":material id},{"count":[x,y,w,h],"m":material id,"name":text},
#        {"watch":[{"name":text,"area":[x,y,w,h],"m":material id,"min":n,"lit":bool,"below":bool},...]},   first turn each comes true
#        {"again":true},                  Restore, as the Breakable bar's Again does it
#        {"dump":name},                   the live Play plane as OUT/name.u16, for tools/matterworks/follow.py
#        {"save":name},{"digest":name},{"live":true}],"start":name of a saved start to open instead}
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
var host: Node
var wb: Control
var out := ""
func _initialize() -> void: run.call_deferred()
func ready_now() -> bool: return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)
func fail(text: String) -> void: print("SALT FAIL ",text); quit(1)
func take() -> void:
	if is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null: host = current_scene; wb = host.shared_workbench
func until(ok: Callable, ms := 90000) -> bool:
	var t := Time.get_ticks_msec()
	while not ok.call():
		await process_frame
		take()
		if Time.get_ticks_msec()-t > ms: return false
	return true
func pause(on: bool) -> void:
	while host.paused != on:
		wb.toggle_pause()
		await process_frame
func shot(name: String, area: Array) -> void:
	if not area.is_empty():
		wb.set_camera(0)
		wb._set_view(Vector2(area[0],area[1]),Vector2i(int(area[2]),int(area[3])))
	for i: int in 16: await process_frame
	await RenderingServer.frame_post_draw
	var hidden: Array = []
	if not job.get("hud",false):
		for node: Node in [wb.breakable._bar,wb]:
			if node is Control and node.visible: hidden.append(node); node.modulate.a = 0.0
		for i: int in 3: await process_frame
		await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var s: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(s*c.position,c.size*s.get_scale()))).save_png(out.path_join(name+".png"))
	for node: Control in hidden: node.modulate.a = 1.0
func ticks() -> int: return host.workbench_mechanics.completed_intervals if host.workbench_mechanical_active() else int(host.latest_snapshot.tick_index)
func cells_of(area: Array, m: int) -> int:
	var image: Image = host.world_shader.get_shader_parameter("current_world_texture").get_image()
	var n := 0
	for y: int in range(area[1],area[1]+area[3]): for x: int in range(area[0],area[0]+area[2]):
		var c := image.get_pixel(x,y)
		if c.r8+(c.b8 << 8) == m: n += 1
	return n
# Read every watched thing off the picture the Workbench is showing. "lit" counts only cells with a live state, "below" waits for fewer.
var watched: Array = []
var watch_from := 0
func look(now: int) -> void:
	if watched.is_empty(): return
	var image: Image = host.world_shader.get_shader_parameter("current_world_texture").get_image()
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	var wide := image.get_width()
	for w: Dictionary in watched.duplicate():
		var a: Array = w.area
		var n := 0
		for y: int in range(a[1],a[1]+a[3]): for x: int in range(a[0],a[0]+a[2]):
			var i := (y*wide+x)*4
			if data[i]+(data[i+2] << 8) == int(w.m) and (not w.get("lit",false) or data[i+1] > 0): n += 1
		if (n < int(w.min)) if w.get("below",false) else (n >= int(w.min)):
			print("SALT stage ",w.name," at turn ",now-watch_from," (",n,")")
			watched.erase(w)
func digest_of(kept: Dictionary) -> String:
	if kept.has("error"): return "ERROR "+str(kept.error)
	return (kept.baseline.cells.hex_encode().sha256_text() if kept.baseline.cells.size() < 100 else PackedByteArray(kept.baseline.cells).compress(FileAccess.COMPRESSION_DEFLATE).hex_encode().sha256_text()).left(16)+" "+JSON.stringify(kept.document,"",true).sha256_text().left(16)
func live() -> String:
	var image: Image = host.world_shader.get_shader_parameter("current_world_texture").get_image()
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	var out_ := PackedByteArray()
	for i: int in range(0,data.size(),4): out_.append(data[i])
	return out_.compress(FileAccess.COMPRESSION_DEFLATE).hex_encode().sha256_text().left(16)
var job := {}
func run() -> void:
	job = JSON.parse_string(OS.get_environment("JOB"))
	out = OS.get_environment("OUT")
	root.size = Vector2i(int(job.get("w",1920)),int(job.get("h",1080)))
	root.unfocusable = true; root.mouse_passthrough = true; root.gui_disable_input = true
	set_meta("cybersand_feature","shared_workbench")
	node_added.connect(func(node: Node) -> void: if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not await until(ready_now): return fail("no Workbench")
	await pause(true)
	var t := Time.get_ticks_msec()
	if job.has("start"):                    # a start saved in this profile, opened the way My starts opens it
		wb._name.text = str(job.start)
		var size_wanted := Vector2i(int(job.size[0]),int(job.size[1])) if job.has("size") else Vector2i(int(Maps.read(str(job.map)).extent[0]),int(Maps.read(str(job.map)).extent[1]))
		if not wb.load_setup(): return fail("refused: "+str(wb.message))
		if not await until(func() -> bool: return ready_now() and str(wb.message).begins_with("Loaded authored start") and Setup.extent_of(wb.applied) == size_wanted): return fail("timeout: "+str(wb.message))
	else:
		if not Maps._install(wb,str(job.map),"","",bool(job.get("breakable",false))): return fail("refused: "+str(wb.message))
		if not await until(func() -> bool: return wb._name.text == str(job.map) and ready_now() and not wb.presenting): return fail("timeout: "+str(wb.message))
	if job.get("breakable",false) and not await until(func() -> bool: return wb.breakable.awake): return fail("not live: "+str(wb.message))
	for i: int in 20: await process_frame
	take()
	await pause(true)
	print("SALT open ms ",Time.get_ticks_msec()-t," actors ",wb.applied.actors.size()," driver ",RenderingServer.get_current_rendering_driver_name())
	wb.workspace_layout.set_collapsed(true)
	var lit: Dictionary = {"relief":1,"light":1,"shadow":0.8,"ambient":0.6,"mirror":0.8,"foliage":0.8,"surface":1}
	if job.has("map"): lit.merge(Maps.read(str(job.map)).get("lighting",{}),true)
	lit.merge(job.get("lit",{}),true)
	var said: String = str(host.set_material_relief(lit))
	if said != "": print("SALT lighting: ",said)
	for act: Dictionary in job.get("acts",[]):
		if act.has("shot"):
			if host.workbench_mechanical_active(): host.workbench_mechanics.settle_for_pause()
			await pause(true)
			await shot(str(act.shot),act.get("view",[]))
		elif act.has("blast"):
			await pause(false)
			host.workbench_mechanics.settle_for_pause()
			wb.breakable.radius = int(act.get("r",14))
			print("SALT blast ",act.blast," ",wb.breakable.blast(Vector2i(act.blast[0],act.blast[1])))
		elif act.has("dab"):
			await pause(true)
			var size := Vector2i(int(Maps.read(str(job.map)).extent[0]),0)
			var at := Vector2i(act.dab[0],act.dab[1])
			var spot := PackedInt32Array()
			var r := int(act.get("r",0))
			for y: int in range(-r,r+1): for x: int in range(-r,r+1): if x*x+y*y <= r*r+1: spot.append((at.y+y)*size.x+at.x+x)
			print("SALT dab ",act.dab," ",host.simulation_worker.has_method("submit_paint")," ",spot.size())
		elif act.has("paint"):                  # an ordinary paste through the Workbench editor, on Play
			await pause(true)
			var editor: Control = wb.paint_editor
			if not await until(func() -> bool: return not editor.busy() and not wb.busy(true) and editor._ready_to_author()): return fail("editor never ready")
			var cells := PackedInt32Array(); cells.resize(int(act.paint[2])*int(act.paint[3])); cells.fill(int(act.m))
			editor.clipboard = {"size":Vector2i(int(act.paint[2]),int(act.paint[3])),"materials":cells,"origin":Vector2i.ZERO,"generation":int(editor._current().generation)}
			print("SALT paint ",act.paint," ",editor.paste_at(Vector2i(int(act.paint[0]),int(act.paint[1])))," ",editor._message)
			await until(func() -> bool: return not editor.busy() and not host.simulation_worker.paint_state().busy and not wb.busy(true))
			for i: int in 12: await process_frame
			print("SALT painted ",editor.last_result.get("status","?")," ",editor.last_result.get("applied",0)," ",editor._message)
		elif act.has("turns"):
			await pause(false)
			var from := ticks()
			var began := Time.get_ticks_msec()
			var next := from
			while ticks()-from < int(act.turns) and not host.simulation_worker.has_failed() and Time.get_ticks_msec()-began < 60000:
				if host.workbench_mechanical_active() and not str(host.workbench_mechanics.fault).is_empty(): print("SALT FAULT ",host.workbench_mechanics.fault); break
				if not watched.is_empty() and ticks() >= next: next = ticks()+20; look(ticks())
				await process_frame
			var note := ""
			if host.workbench_mechanical_active(): note = " gave %d loose %d" % [host.workbench_mechanics.gave,host.workbench_mechanics.material._frame.get("shards",[]).filter(func(q: Dictionary) -> bool: return q.get("has_body",false)).size()]
			print("SALT turns ",ticks()-from," in ms ",Time.get_ticks_msec()-began,note)
		elif act.has("save"):                   # the Workbench's own Save, then a digest of what the file holds
			if not await until(func() -> bool: return wb._save_block_reason().is_empty()): return fail("cannot save: "+wb._save_block_reason())
			wb._name.text = str(act.save)
			if not wb.save_setup(): return fail("not saved: "+str(wb.message))
			print("SALT saved ",act.save," ",digest_of(Document.read_named(str(act.save))))
		elif act.has("digest"):
			var kept: Dictionary = Document.read_named(str(act.digest))
			print("SALT file ",digest_of(kept))
			var row := Maps.read(str(job.map))
			var other := 0
			for i: int in kept.baseline.cells.size(): if kept.baseline.cells[i] != row.baseline.cells[i]: other += 1
			print("SALT bytes of Play that differ from the map ",other)
			print("SALT same Play cells as the map ",kept.baseline.cells == row.baseline.cells," lamps ",kept.document.presentation.lights.size()," of ",row.lights.size()," layers ",kept.document.planes.map(func(p: Dictionary) -> int: return p.get("rectangles",[]).size()))
		elif act.has("watch"): watched = act.watch.duplicate(true); watch_from = ticks()
		elif act.has("dump"):                  # what the Workbench holds now, one 16-bit material for each cell
			var picture: Image = host.world_shader.get_shader_parameter("current_world_texture").get_image()
			picture.convert(Image.FORMAT_RGBA8)
			var from_ := picture.get_data()
			var plane := PackedByteArray(); plane.resize(from_.size()/2)
			for i: int in from_.size()/4: plane[i*2] = from_[i*4]; plane[i*2+1] = from_[i*4+2]
			FileAccess.open(out.path_join(str(act.dump)+".u16"),FileAccess.WRITE).store_buffer(plane)
		elif act.has("again"):                 # the bar's own Again: the authored start, breakable, from the beginning
			print("SALT again ",wb.breakable.again())
			for i: int in 30: await process_frame
			if not await until(func() -> bool: return ready_now() and wb.breakable.awake): return fail("Again never came back: "+str(wb.message))
			for i: int in 30: await process_frame
			take()
			await pause(true)
		elif act.has("missed"): print("SALT never reached ",watched.map(func(w: Dictionary) -> String: return str(w.name)))
		elif act.has("live"): print("SALT live ",live())
		elif act.has("count"):
			print("SALT count ",act.get("name","")," ",cells_of(act.count,int(act.m)))
	print("SALT DONE healthy ",not host.simulation_worker.has_failed()," ",wb.message)
	quit(0)
