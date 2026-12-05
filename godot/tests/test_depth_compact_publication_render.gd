extends SceneTree

const Surface = preload("res://scripts/depth/depth_layer_surface.gd")
const EXTENT := Vector2i(512,512)
var failures: int = 0
var checks: int = 0
var output: String = ""


func _initialize() -> void:
	output = OS.get_environment("CYBERSAND_NATIVE_PRESENTATION_EVIDENCE")
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("DEPTH_PUBLICATION: "+detail)


func _packet(serial: int, full: bool, rect: Rect2i, data: PackedByteArray) -> Dictionary:
	return {"serial":serial,"layer_id":"background","reset_generation":1,"layer_tick":0,
		"channels":2,"full_refresh":full,
		"rectangles":PackedInt32Array([rect.position.x,rect.position.y,rect.size.x,rect.size.y,0,rect.size.x*2]),
		"cells":data}


func _run() -> void:
	check(DisplayServer.get_name() != "headless","actual graphics required")
	if failures > 0:
		quit(1)
		return
	var control = Surface.new()
	var candidate = Surface.new()
	for surface: CyberDepthLayerSurface in [control,candidate]:
		check(surface.configure("background",true,EXTENT,EXTENT),"surface configures")
		surface.freeze_material_time(0.0)
		root.add_child(surface)
	control.compact_full_publication = false
	candidate.compact_full_publication = true
	var rid: RID = candidate.cell_texture.get_rid()
	var original: Image = candidate.cell_image
	var oracle := Image.create(EXTENT.x,EXTENT.y,false,Image.FORMAT_RG8)
	for serial: int in range(1,7):
		var rect := Rect2i(Vector2i.ZERO,EXTENT) if serial%2 == 1 else Rect2i(17,19,11,9)
		var patch := Image.create(rect.size.x,rect.size.y,false,Image.FORMAT_RG8)
		patch.fill(Color8(5+serial,serial*17,0))
		patch.set_pixel(0,0,Color8(58,201,0))
		var packet := _packet(serial,serial%2 == 1,rect,patch.get_data())
		oracle.blit_rect(patch,Rect2i(Vector2i.ZERO,rect.size),rect.position)
		check(control.apply_packet(packet) and candidate.apply_packet(packet),"matched packet accepted")
		check(candidate.cell_image == original and candidate.cell_texture.get_rid() == rid,"persistent CPU/GPU owners")
		packet.cells[0] = 0
		check(candidate.cell_image.get_data() == oracle.get_data() and control.cell_image.get_data() == oracle.get_data(),
			"packet mutation cannot affect admitted CPU plane")
		await process_frame
		await RenderingServer.frame_post_draw
		var a: Image = control.cell_texture.get_image()
		var b: Image = candidate.cell_texture.get_image()
		check(a != null and b != null and a.get_data() == oracle.get_data() and b.get_data() == oracle.get_data(),
			"first GPU material read matches oracle")
		var af: Image = control.get_texture().get_image()
		var bf: Image = candidate.get_texture().get_image()
		check(af != null and bf != null and not af.is_empty() and af.get_data() == bf.get_data(),
			"actual baked framebuffer exact")
		if not output.is_empty() and af != null and bf != null:
			DirAccess.make_dir_recursive_absolute(output)
			check(af.save_png(output.path_join("depth-%d-full.png"%serial)) == OK,"control witness written")
			check(bf.save_png(output.path_join("depth-%d-compact.png"%serial)) == OK,"candidate witness written")
	var before: Dictionary = candidate.diagnostics()
	var stale := _packet(1,true,Rect2i(Vector2i.ZERO,EXTENT),oracle.get_data())
	check(not candidate.apply_packet(stale),"stale serial refuses")
	check(candidate.cell_image.get_data() == oracle.get_data() and candidate.upload_count == before.upload_count,
		"refusal preserves material and upload count")
	check(candidate.compact_full_packets == 3 and control.compact_full_packets == 0,"three exact canonical fast paths")
	check(candidate.upload_count == control.upload_count and candidate.uploaded_bytes == control.uploaded_bytes,
		"logical submission population unchanged")
	print("DEPTH_PUBLICATION: %d checks, %d failures" % [checks,failures])
	control.queue_free()
	candidate.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
