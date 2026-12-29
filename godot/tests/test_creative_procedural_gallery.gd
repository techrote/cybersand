extends SceneTree

# Real ordinary Workbench gesture/preview/admission/history/persistence suite.
# A second process reads the saved start, not a retained in-memory World.
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const PixelCamera = preload("res://scripts/pixel_camera_transform.gd")
const FrameCoordinates = preload("res://tests/creative_framebuffer_coordinates.gd")
const SAVE_NAME := "native-creative-gallery-003"
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true

var host: Control
var bench: Control
var editor: Control
var checks: int = 0
var failures: Array[String] = []
var specimens: Array[Dictionary] = []
var expected := PackedInt32Array()

func _initialize() -> void: run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks+=1
	if not ok: failures.append(label); push_error("CREATIVE_GALLERY "+label)
	return ok

func until(predicate: Callable,label: String,limit: int=60000,after_nodes: bool=false) -> bool:
	var deadline: int = Time.get_ticks_msec()+limit
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if host!=null and host.simulation_worker.has_failed(): break
		if after_nodes: await create_timer(0.0).timeout
		else: await process_frame
	return check(false,label+" / "+str(bench.message))

func ready() -> bool:
	return not bench.applied.is_empty() and not bench.busy() and not host.simulation_worker.paint_state().busy

func settled() -> bool:
	return not editor.busy() and not host.simulation_worker.paint_state().busy

# A cold shader bind may occupy the whole gap between two process frames.
# Observe actual settlement before drawing as well. A late frame alone
# cannot prove timely completion. Never substitute the UI status message.
func gesture_settled(label: String, cells: PackedInt32Array) -> bool:
	var domain_before: Dictionary=host._palette_domain_certificate.status()
	var started := Time.get_ticks_msec()
	var deadline := started + 60000
	var observation := {"at":-1}
	var observe := func() -> void:
		if observation.at >= 0 or not settled(): return
		if editor.last_receipt.get("status")!="completed" or editor.last_receipt.get("cells")!=cells: return
		var now := Time.get_ticks_msec()
		if now < deadline: observation.at=now
	# Use an idle timer after node processing. A foreign pre-draw callback
	# revokes Main's palette certificate and changes the workload.
	var timer: SceneTreeTimer
	while Time.get_ticks_msec()<deadline:
		if settled() or host.simulation_worker.has_failed(): break
		timer=create_timer(0.0)
		timer.timeout.connect(observe,CONNECT_ONE_SHOT)
		await process_frame
	if timer!=null and timer.timeout.is_connected(observe): timer.timeout.disconnect(observe)
	var current := settled()
	var ended := Time.get_ticks_msec()
	var failed: bool = host.simulation_worker.has_failed()
	var timely: bool = ended<deadline or observation.at>=0
	var domain_after: Dictionary=host._palette_domain_certificate.status()
	print("GALLERY_SETTLEMENT ",JSON.stringify({"gesture":label,"elapsed_ms":ended-started,
		"domain_before":domain_before.absent_families,"domain_after":domain_after.absent_families,
		"domain_reason":domain_after.reason,
		"idle_ms":observation.at-started if observation.at>=0 else -1,
		"settled":current,"worker_failed":failed,"timely":timely}))
	if current and timely and not failed: return true
	return check(false,label+" actual native gesture / "+str(bench.message))


func local(cell: Vector2i) -> Vector2:
	var area: Rect2=host.view_content_rect()
	return area.position+(Vector2(cell)+Vector2(0.5,0.5)-Vector2(host.presentation_camera_origin()))*area.size/Vector2(host.current_view_size)

func capture(region: Rect2i) -> PackedInt32Array:
	var worker: RefCounted=host.simulation_worker
	var state: Dictionary=worker.paint_state()
	var admitted: Dictionary=worker.paint_queue({"kind":"capture","region":region,
		"expected_generation":int(state.generation),"expected_revision":int(state.revision),
		"expected_tick":int(state.tick),"expected_authoring_generation":int(state.authoring_generation)})
	if not check(admitted.get("status")=="queued","native readback queued"): return PackedInt32Array()
	if not await until(func()->bool:return worker.paint_state().receipt_ready,"native readback receipt"): return PackedInt32Array()
	var receipt: Dictionary=worker.paint_take_result()
	check(receipt.get("status")=="completed","native readback completed")
	return receipt.get("materials",PackedInt32Array())

func expected_region(area: Rect2i) -> PackedInt32Array:
	var ids:=PackedInt32Array()
	ids.resize(area.get_area())
	for y: int in range(area.size.y):
		for x: int in range(area.size.x):
			ids[y*area.size.x+x]=expected[(area.position.y+y)*512+area.position.x+x]
	return ids

func record(cells: PackedInt32Array) -> void:
	for i: int in range(0,cells.size(),3):
		expected[cells[i+1]*512+cells[i]]=cells[i+2]

func verify_plan(plan: Dictionary,label: String) -> bool:
	if not check(plan.get("accepted",false),label+" exact plan admitted"): return false
	var cells: PackedInt32Array=plan.cells
	var previous: int=-1
	for i: int in range(0,cells.size(),3):
		var key: int=cells[i+1]*512+cells[i]
		if key<=previous or not Rect2i(0,0,512,512).has_point(Vector2i(cells[i],cells[i+1])):
			return check(false,label+" exact row-major geometry")
		previous=key
	return check(cells.size()==int(plan.count)*3,label+" exact geometry count")

func geometry_controls() -> void:
	var p: Dictionary=Procedural.defaults()
	var extent:=Vector2i(512,512)
	var a:=Vector2i(20,20); var b:=Vector2i(65,50)
	for tool: String in ["Curve","Mirror Line","Gradient","Texture","Pattern","Contour"]:
		var first: Dictionary=Procedural.plan(tool,a,b,3,40,extent,p)
		var second: Dictionary=Procedural.plan(tool,a,b,3,40,extent,p)
		check(first.get("accepted",false) and first.cells==second.cells,tool+" deterministic pure geometry")
		verify_plan(first,tool)
	var clip: Dictionary={"size":Vector2i(2,3),"materials":PackedInt32Array([1,2,3,4,5,6])}
	var expected_ids: Dictionary={"Flip H":[2,1,4,3,6,5],"Flip V":[5,6,3,4,1,2],"Rotate 90":[5,3,1,6,4,2]}
	for tool: String in ["Flip H","Flip V","Rotate 90"]:
		var plan: Dictionary=Procedural.plan(tool,a,a,0,40,extent,p,clip)
		if not verify_plan(plan,tool): continue
		var ids:=PackedInt32Array()
		for i: int in range(2,plan.cells.size(),3): ids.append(plan.cells[i])
		check(ids==PackedInt32Array(expected_ids[tool]),tool+" exact transform")
	check(not Procedural.plan("Gallery Stamp",Vector2i(500,500),Vector2i(500,500),0,40,extent,p).get("accepted",false),
		"out-of-bounds gallery refuses")
	check(not Procedural.plan("Gradient",Vector2i.ZERO,Vector2i(511,511),0,40,extent,p,{},Rect2i(),4096).get("accepted",false),
		"region cannot exceed caller cap")
	p.seed=123
	var t1: Dictionary=Procedural.plan("Texture",a,b,0,40,extent,p)
	p.seed=124
	var t2: Dictionary=Procedural.plan("Texture",a,b,0,40,extent,p)
	check(t1.get("accepted",false) and t2.get("accepted",false) and t1.cells!=t2.cells,"seed changes texture predictably")
	var replace: Dictionary=Procedural.replace_material(Rect2i(5,6,3,2),PackedInt32Array([0,58,2,58,0,2]),58,40)
	check(replace.get("cells")==PackedInt32Array([6,6,40,5,7,40])
		and replace.get("expected_before")==PackedInt32Array([58,58]),"selective replacement exact sparse source")

func screenshot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

# Image-local viewport pixels: remove centered window letterbox offset
# from the camera and content transforms. Restrict to authoritative changed
# cells, so an unrelated UI repaint or specimen cannot pass.
func changed_pixels(before: Image,after: Image,region: Rect2i,changed_cells: Dictionary,
		mapping: Transform2D,screen: Transform2D,content: Rect2) -> int:
	if before.get_size()!=after.get_size(): return 0
	var a: Vector2=mapping*Vector2(region.position)
	var b: Vector2=mapping*Vector2(region.end)
	var low:=Vector2i(a.min(b).floor())
	var high:=Vector2i(a.max(b).ceil())
	var area:=Rect2i(low,high-low).intersection(Rect2i(Vector2i.ZERO,before.get_size()))
	var changed: int=0
	for y: int in range(area.position.y+1,area.end.y,2):
		for x: int in range(area.position.x+1,area.end.x,2):
			var pixel:=Vector2(x,y)
			if not PixelCamera.content_contains_screen_sample(pixel+Vector2(0.5,0.5),content,screen): continue
			var cell: Vector2i=PixelCamera.screen_to_cell(pixel,mapping)
			if not changed_cells.has(cell): continue
			var c: Color=before.get_pixel(x,y)
			var d: Color=after.get_pixel(x,y)
			if absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b)>0.12: changed+=1
	return changed

func gesture(tool: String,a: Vector2i,b: Vector2i,plan: Dictionary,label: String) -> bool:
	if not verify_plan(plan,label): return false
	var cells: PackedInt32Array=plan.cells
	var region: Rect2i=plan.bounds
	var changed_cells := {}
	for i: int in range(0,cells.size(),3):
		if expected[cells[i+1]*512+cells[i]]!=cells[i+2]:
			changed_cells[Vector2i(cells[i],cells[i+1])]=true
	if not check(changed_cells.size()>=8,label+" nontrivial authoritative changed-cell fixture"): return false
	editor.select_tool(tool)
	if not await until(func()->bool:
		var state: Dictionary=host.simulation_worker.paint_state()
		return host.last_uploaded_revision==int(state.revision) and host.last_uploaded_world_generation==int(state.generation),
		label+" baseline revision and generation uploaded"): return false
	editor._overlay.visible=false
	await RenderingServer.frame_post_draw
	var before: Image=await screenshot()
	var mapping: Transform2D=host.presentation_camera_screen_transform()
	var screen: Transform2D=host._world_view_screen_transform()
	var content: Rect2=host.view_content_rect()
	var window_size: Vector2i=root.size
	var texture_offset: Vector2=FrameCoordinates.viewport_texture_offset(root,before.get_size())
	editor._overlay.visible=true
	if not check(texture_offset.is_finite() and PixelCamera.is_axis_aligned(mapping) and PixelCamera.is_axis_aligned(screen)
			and content.has_area() and before.get_width()>0 and before.get_height()>0,
			label+" valid framebuffer camera mapping"): return false
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=local(a)
	bench._world_input(press)
	var move:=InputEventMouseMotion.new()
	move.position=local(b)
	move.relative=move.position-press.position
	bench._world_input(move)
	await process_frame
	var preview: Image=await screenshot()
	check(editor.dragging and editor._overlay._procedural_plan.get("cells")==cells,label+" actual drawn preview matches committed plan")
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT
	release.pressed=false
	release.position=local(b)
	bench._world_input(release)
	if not await gesture_settled(label,cells): return false
	if not check(editor.last_receipt.get("status")=="completed" and editor.last_receipt.get("cells")==cells,
		label+" exact native receipt"): return false
	record(cells)
	check(await capture(region)==expected_region(region),label+" independent stored material region")
	if not await until(func()->bool:
		var state: Dictionary=host.simulation_worker.paint_state()
		return host.last_uploaded_revision==int(state.revision) and host.last_uploaded_world_generation==int(state.generation),
		label+" revision and generation uploaded"): return false
	editor._overlay.visible=false
	var changed: int=0
	var after: Image
	for i: int in range(12):
		after=await screenshot()
		# Do not compare unrelated views after a resize/camera move.
		if not host.presentation_camera_screen_transform().is_equal_approx(mapping) \
				or not host._world_view_screen_transform().is_equal_approx(screen) \
				or not host.view_content_rect().is_equal_approx(content) \
				or root.size!=window_size or before.get_size()!=after.get_size() \
				or FrameCoordinates.viewport_texture_offset(root,after.get_size())!=texture_offset:
			editor._overlay.visible=true
			return check(false,label+" stable framebuffer camera mapping")
		changed=changed_pixels(before,after,region,changed_cells,
			FrameCoordinates.in_texture(mapping,texture_offset),FrameCoordinates.in_texture(screen,texture_offset),content)
		if changed>=8: break
	editor._overlay.visible=true
	check(changed>=8,label+" actual changed WorldView pixels")
	var dir: String=OS.get_environment("CREATIVE_GALLERY_CAPTURE_DIR")
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
		before.save_png(dir.path_join(label+"-before.png"))
		preview.save_png(dir.path_join(label+"-preview.png"))
		after.save_png(dir.path_join(label+"-applied.png"))
	specimens.append({"name":label,"cells":int(plan.count),"visible_samples":changed,
		"authoritative_changed_cells":changed_cells.size(),"framebuffer_size":str(before.get_size()),
		"camera_mapping":str(mapping),"screen_transform":str(screen),"content_rect":str(content),
		"window_size":str(window_size),"viewport_texture_offset":str(texture_offset),
		"image_camera_mapping":str(FrameCoordinates.in_texture(mapping,texture_offset)),
		"world_bounds":str(region),"uploaded_revision":host.last_uploaded_revision,
		"uploaded_generation":host.last_uploaded_world_generation})
	return true

func make_plan(tool: String,a: Vector2i,b: Vector2i) -> Dictionary:
	return Procedural.plan(tool,a,b,editor.radius(),int(editor.material_id),Vector2i(512,512),
		editor.procedural_options,editor.clipboard,editor.selection)

func author() -> void:
	var fresh: Dictionary=Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	if not check(bench.apply(fresh),"fresh canvas admitted"): return
	if not await until(ready,"fresh canvas installed"): return
	bench._set_view(Vector2.ZERO,Vector2i(512,512))
	await process_frame
	bench._brush.value=0
	expected.resize(512*512); expected.fill(0)
	for index: int in range(Procedural.GALLERY.size()):
		editor.select_gallery(index)
		var point:=Vector2i(40+(index%4)*106,40+(index/4)*90)
		var plan: Dictionary=make_plan("Gallery Stamp",point,point)
		if not await gesture("Gallery Stamp",point,point,plan,"specimen-%d" % index): return
	# Six distinct ordinary tools outside the eight non-overlapping specimens.
	editor.select_material(40)
	editor.set_procedural_option("secondary",39)
	editor.set_procedural_option("scale",4)
	editor.set_procedural_option("bend",12)
	bench._brush.value=2
	for tool: String in ["Curve","Mirror Line","Gradient","Texture","Pattern","Contour"]:
		var index: int = ["Curve","Mirror Line","Gradient","Texture","Pattern","Contour"].find(tool)
		var a:=Vector2i(34+(index%3)*145,260+(index/3)*70)
		var b:=a+Vector2i(45,26)
		editor.selection=Rect2i(24,230,110,80) if tool=="Mirror Line" else Rect2i()
		# Mirror uses the selected region's axis; choose anchors within it.
		if tool=="Mirror Line": a=Vector2i(42,268); b=Vector2i(54,284)
		var plan: Dictionary=make_plan(tool,a,b)
		if not await gesture(tool,a,b,plan,tool.to_lower().replace(" ","-")): return
	editor.selection=Rect2i(40,40,16,12)
	check(editor.copy_selection(),"copy actual gallery source")
	if not await until(settled,"copied native stamp"): return
	check(editor.store_stamp(),"session stamp stored")
	check(editor.recall_stamp(),"session stamp recalled")
	bench._brush.value=0
	for tool: String in ["Flip H","Flip V","Rotate 90","Repeat Stamp"]:
		editor.set_procedural_option("scale",2)
		var idx: int=["Flip H","Flip V","Rotate 90","Repeat Stamp"].find(tool)
		var point:=Vector2i(40+idx*100,440)
		if not await gesture(tool,point,point,make_plan(tool,point,point),tool.to_lower().replace(" ","-")): return
	# The material replacement path first captures and fences native IDs.
	editor.select_material(31)
	editor.set_procedural_option("secondary",39)
	var region:=Rect2i(40,40,64,48)
	var replaced: Dictionary=Procedural.replace_material(region,expected_region(region),39,31)
	if not check(replaced.get("accepted",false),"replacement plan has targets"): return
	check(editor.replace_region(region),"native selective replacement queued")
	if not await until(settled,"selective replacement completed"): return
	check(editor.last_receipt.get("status")=="completed" and editor.last_receipt.get("cells")==replaced.cells,"exact native selective replacement")
	var before_replace: PackedInt32Array=expected.duplicate()
	record(replaced.cells)
	check(await capture(region)==expected_region(region),"replacement native stored IDs")
	check(editor.undo(),"ordinary Undo admitted")
	if not await until(settled,"ordinary Undo completed"): return
	var undo_expected: PackedInt32Array=expected
	expected=before_replace
	check(await capture(region)==expected_region(region),"Undo restores exact procedural replacement")
	check(editor.redo(),"ordinary Redo admitted")
	if not await until(settled,"ordinary Redo completed"): return
	expected=undo_expected
	check(await capture(region)==expected_region(region),"Redo restores exact procedural replacement")
	var actual: PackedInt32Array=await capture(Rect2i(0,0,512,512))
	if not check(actual==expected,"entire composed gallery matches native stored IDs"): return
	bench._name.text=SAVE_NAME
	check(bench.save_setup(),"gallery saved through ordinary authored start")
	var out:=FileAccess.open("user://creative-gallery-witness.bin",FileAccess.WRITE)
	if check(out!=null,"persist test-only exact material witness"):
		out.store_buffer(expected.to_byte_array())
		out.close()
	var dir: String=OS.get_environment("CREATIVE_GALLERY_CAPTURE_DIR")
	if not dir.is_empty():
		editor._overlay.visible=false
		var image: Image=await screenshot()
		image.save_png(dir.path_join("complete-gallery.png"))
		editor._overlay.visible=true
	check(bench.toggle_pause(),"ordinary simulation starts")
	check(await until(func()->bool:return int(host.simulation_worker.paint_state().tick)>0,"ordinary simulation advanced"),"post-gallery simulation tick")
	check(bench.toggle_pause(),"ordinary simulation pauses")
	check(not editor.undo(),"simulation invalidates old history")

func reopen() -> void:
	bench._name.text=SAVE_NAME
	if not check(bench.load_setup(),"fresh-process gallery load"): return
	if not await until(ready,"fresh-process gallery installed"): return
	var file:=FileAccess.open("user://creative-gallery-witness.bin",FileAccess.READ)
	if not check(file!=null,"independent expected IDs retained"): return
	expected=file.get_buffer(file.get_length()).to_int32_array()
	file.close()
	var observed: PackedInt32Array=await capture(Rect2i(0,0,512,512))
	check(expected.size()==512*512 and observed==expected,
		"fresh-process complete native gallery identical")
	bench._set_view(Vector2.ZERO,Vector2i(512,512))
	await process_frame
	editor.select_gallery(6)
	bench._brush.value=0
	var point:=Vector2i(425,365)
	await gesture("Gallery Stamp",point,point,make_plan("Gallery Stamp",point,point),"continued-after-reopen")

func run() -> void:
	geometry_controls()
	set_meta("cybersand_feature","shared_workbench")
	host=load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	root.size=Vector2i(1440,1000)
	bench=host.shared_workbench; editor=bench.paint_editor
	# Main acknowledges the initial owner during node processing. Observe it
	# before a cold first draw, with the same deadline as the other admissions.
	# Start the next action on a fresh frame and verify the owner is still ready.
	if await until(ready,"ordinary Workbench installed",60000,true):
		await process_frame
		if check(ready() and not host.simulation_worker.has_failed(),"Workbench admission survives the first draw"):
			if OS.get_environment("CREATIVE_GALLERY_REOPEN")=="1": await reopen()
			else: await author()
	host.queue_free()
	await process_frame
	await process_frame
	print("CREATIVE_GALLERY ",JSON.stringify({"checks":checks,"failures":failures,"specimens":specimens,
		"reopen":OS.get_environment("CREATIVE_GALLERY_REOPEN")=="1",
		"renderer":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name()}))
	quit(int(not failures.is_empty()))
