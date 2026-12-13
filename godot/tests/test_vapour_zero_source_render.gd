extends SceneTree

const Main = preload("res://scripts/main.gd")
const SIZE := Vector2i(8, 4)

class ScriptedSource extends ColorRect:
	pass

class ScriptedViewport extends SubViewport:
	pass

class ScriptedMaterial extends ShaderMaterial:
	pass

var assertions := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error(message)


func _pixels(id: int) -> Image:
	var image := Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RG8)
	image.fill(Color(float(id)/255.0,1,0,1))
	return image


func _peak(image: Image) -> float:
	var result := 0.0
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var pixel := image.get_pixel(x,y)
			result = maxf(result,maxf(pixel.r,pixel.g))
	return result


func _advance(host: Control, elapsed: float = -1.0) -> Image:
	await process_frame
	if elapsed >= 0.0: host.vapour_trail_usec = Time.get_ticks_usec()-roundi(elapsed*1000000)
	host.update_vapour_trail()
	var selected: int = host.vapour_trail_latest
	await RenderingServer.frame_post_draw
	_expect(selected >= 0,"expected actual vapour target was not scheduled")
	return host.vapour_trail_viewports[maxi(0,selected)].get_texture().get_image()


func _reset_certified_zero(host: Control) -> void:
	host.create_render_textures()
	for material: ShaderMaterial in host.vapour_trail_shaders:
		host.configure_material_textures(material,true)
	host.reset_vapour_trail()
	_expect(host._vapour_sources_proven_absent(),"adverse control did not start with certified zero sources")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("VAPOUR_ZERO_SOURCE_RENDER: skipped (requires actual rendering)")
		quit(0)
		return
	var host: Control = Main.new()
	host.shared_workbench = Control.new()
	host.world_extent = SIZE
	host.current_view_size = SIZE
	host.render_channels = 2
	host.render_image_format = Image.FORMAT_RG8
	host._material_publication_mode = "full"
	host._check_ambient_sources = false
	host.image = _pixels(74)
	host.create_render_textures()
	host.world_shader = ShaderMaterial.new()
	var palette: Shader = CyberPaletteShader.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	host.world_shader.shader = palette
	host.world_view = TextureRect.new()
	host.setup_vapour_trail_pipeline()
	for viewport: SubViewport in host.vapour_trail_viewports: viewport.reparent(root)
	for material: ShaderMaterial in host.vapour_trail_shaders:
		material.set_shader_parameter("presentation_time_override",0.0)
		material.set_shader_parameter("rise_px_per_second",0.0)
	host.reset_vapour_trail()
	_expect(host._vapour_source_certificate.certified_for(host.texture,host.image),
		"ordinary rendered Main full publication not certified")
	for index: int in range(3):
		host.update_vapour_trail()
		await RenderingServer.frame_post_draw
		_expect(host.vapour_trail_latest == -1 and not host._vapour_history_possible,
			"certified botanical plane seeded or scheduled history")
		for viewport: SubViewport in host.vapour_trail_viewports:
			_expect(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"certified zero source still scheduled a framebuffer pass")
	# Every unknown scripted owner must use the ordinary scheduled pass.
	var scripted_objects: Array[Object] = [host.vapour_trail_viewports[0].get_child(0),
		host.vapour_trail_viewports[0],host.vapour_trail_shaders[0],host.world_shader]
	var scripts: Array[Script] = [ScriptedSource,ScriptedViewport,ScriptedMaterial,ScriptedMaterial]
	var labels: Array[String] = ["source","viewport","trail material","palette material"]
	for index: int in range(scripted_objects.size()):
		_reset_certified_zero(host)
		scripted_objects[index].set_script(scripts[index])
		_expect(scripted_objects[index].get_script() != null,"scripted %s control has no script" % labels[index])
		_expect(not host._vapour_sources_proven_absent(),"scripted %s borrowed zero-source proof" % labels[index])
		_expect(_peak(await _advance(host)) == 0.0 and host._vapour_history_possible,
			"scripted %s failed ordinary zero-output scheduling" % labels[index])
		scripted_objects[index].set_script(null)
	_reset_certified_zero(host)
	host.world_shader.set_shader_parameter("vapour_trail_strength",1.0)
	_expect(not host._vapour_sources_proven_absent(),"post-reset nonzero palette strength borrowed proof")
	_expect(_peak(await _advance(host)) == 0.0 and host._vapour_history_possible,
		"post-reset nonzero palette strength failed ordinary scheduling")
	_reset_certified_zero(host)
	var custom_palette := Shader.new()
	custom_palette.code = """shader_type canvas_item;
uniform sampler2D vapour_trail_texture : filter_nearest, repeat_disable;
uniform float vapour_trail_strength = 0.0;
void fragment() { COLOR = texture(vapour_trail_texture, UV); }
"""
	host.world_shader.shader = custom_palette
	host.world_shader.set_shader_parameter("vapour_trail_strength",0.0)
	_expect(not host._vapour_sources_proven_absent(),"custom consuming palette borrowed declared zero strength")
	_expect(_peak(await _advance(host)) == 0.0 and host._vapour_history_possible,
		"custom consuming palette failed ordinary scheduling")
	host.world_shader.shader = palette
	_reset_certified_zero(host)
	# Uncertified unchanged arithmetic is the rendered zero-output control.
	host._vapour_source_certificate.invalidate()
	_expect(_peak(await _advance(host)) == 0.0,"forced original gas-free pass was not exactly zero")
	var gas := _pixels(22)
	host.upload_texture(gas.get_data(),1)
	host.reset_vapour_trail()
	_expect(_peak(await _advance(host)) > 0.9,"gas arrival after skip failed to seed")
	var botanical := _pixels(74)
	host.upload_texture(botanical.get_data(),2)
	_expect(host._vapour_history_possible,"same-generation full refresh erased possible history")
	_expect(_peak(await _advance(host,0.2)) > 0.5,"gas-free full refresh suppressed retained vapour")
	# Reset invalidates logical history while nonzero GPU targets can remain.
	host.reset_vapour_trail()
	host.current_view_size = Vector2i(4,2)
	host.update_vapour_trail()
	_expect(host.vapour_trail_latest == -1 and host.world_shader.get_shader_parameter("vapour_trail_strength") == 0.0,
		"reset gas-free plane did not preserve invalid-history state")
	var patch := PackedByteArray([22,255])
	_expect(host.upload_texture_patches(PackedInt32Array([7,3,1,1,0,2]),patch,3,2),
		"ordinary offscreen gas patch refused")
	_expect(not host._vapour_sources_proven_absent(),"offscreen gas failed to revoke source certificate")
	_expect(_peak(await _advance(host)) == 0.0,"zero-delta resume resurrected stale offscreen history")
	host.camera_origin = Vector2(4,2)
	_expect(_peak(await _advance(host,0.02)) > 0.9,"panning to newly patched gas failed to seed")
	host.upload_texture(botanical.get_data(),4)
	_expect(_peak(await _advance(host,0.2)) > 0.5,"camera/full publication dropped possible history")
	host.reset_vapour_trail()
	host.current_view_size = Vector2i(5,3)
	host.update_vapour_trail()
	_expect(host.vapour_trail_latest == -1,"zero-source resize fabricated a history generation")
	host.upload_texture(gas.get_data(),5)
	var resized := await _advance(host)
	_expect(resized.get_size() == Vector2i(6,4) and _peak(resized) > 0.9,
		"first real source failed unchanged resize/zero-delta resume")
	host.set_vapour_trail_enabled(false)
	host.upload_texture(botanical.get_data(),6)
	host.set_vapour_trail_enabled(true)
	host.update_vapour_trail()
	_expect(host.vapour_trail_latest == -1 and not host._vapour_history_possible,
		"quality-toggle reset revived old vapour")
	host._vapour_source_certificate.retire()
	for viewport: SubViewport in host.vapour_trail_viewports: viewport.queue_free()
	host.world_view.free()
	host.shared_workbench.free()
	host.free()
	await process_frame
	print("VAPOUR_ZERO_SOURCE_RENDER: actual pixels, %d assertions, %d failures" % [assertions,failures])
	quit(failures)
