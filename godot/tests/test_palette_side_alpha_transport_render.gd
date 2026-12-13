extends SceneTree
## Exercise the production alpha encoder/decoder through an actual RGBA16F
## target. CPU integer algebra alone cannot qualify graphics transport.

const Palette = preload("res://shaders/material_palette.gdshader")
const WIDTH := 128
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("PALETTE_SIDE_ALPHA_TRANSPORT: " + message)

func target(size: Vector2i, code: String, hdr: bool) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = size
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = hdr
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	var drawable := ColorRect.new()
	drawable.material = material
	drawable.size = Vector2(size)
	viewport.add_child(drawable)
	return {"viewport": viewport, "material": material}

func rgb_transport(functions: String) -> void:
	# Independent IEEE binary16 nearest-even expectations: retained failing
	# operands, negative/HDR values, ties, signed zero and subnormal boundaries.
	var values: Array[float] = [0.0, -0.0, 1.0, -1.0, 4.13659286499023, -4.13659286499023,
		3.2508237361908, 0.826097071170807, 0.212470576167107, 0.26685294508934,
		0.292676448822021, 0.823529422283173, 0.8897058963775635, 65504.0, -65504.0,
		0.00006103515625, 0.00000005960464477539063, 0.000000029802322387695312,
		0.00000008940696716308594, -0.00000008940696716308594,
		1.00048828125, 1.00146484375, -1.00048828125, -1.00146484375,
		0.000061005353927612305, 0.000060945749282836914]
	var expected: Array[int] = [0x0, 0x80000000, 0x3f800000, 0xbf800000, 0x40846000,
		0xc0846000, 0x40500000, 0x3f538000, 0x3e59a000, 0x3e88a000, 0x3e95e000,
		0x3f52e000, 0x3f63c000, 0x477fe000, 0xc77fe000, 0x38800000, 0x33800000,
		0x0, 0x34000000, 0xb4000000, 0x3f800000, 0x3f804000, 0xbf800000,
		0xbf804000, 0x38800000, 0x387f8000]
	var size := Vector2i(values.size(), 2)
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 4)
	for index: int in range(values.size()): bytes.encode_float(index * 4, values[index])
	bytes.encode_u32(4, 0x80000000)
	var input := ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes))
	var prefix := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\nuniform sampler2D input_bits : filter_nearest, repeat_disable;\n" + functions
	var encoded := target(size, prefix + """
void fragment() {
	uvec4 bytes = uvec4(round(texture(input_bits, UV) * 255.0));
	uint bits = bytes.r | (bytes.g << uint(8)) | (bytes.b << uint(16)) | (bytes.a << uint(24));
	COLOR = vec4(material_side_rgb_payload(vec3(uintBitsToFloat(bits))), 1.0);
}
""", true)
	encoded.material.set_shader_parameter("input_bits", input)
	encoded.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var decoded := target(size, prefix + """
void fragment() {
	uint bits = floatBitsToUint(texture(input_bits, UV).r);
	COLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)),
		float((bits >> uint(16)) & uint(255)), float(bits >> uint(24))) / 255.0;
}
""", false)
	decoded.material.set_shader_parameter("input_bits", encoded.viewport.get_texture())
	decoded.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var image: Image = decoded.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var observed := image.get_data()
	var rows: Array = []
	for index: int in range(values.size()):
		expect(observed.decode_u32(index * 4) == expected[index], "RGB nearest-even value " + str(index))
		rows.append({"source": values[index], "expected_bits": expected[index], "observed_bits": observed.decode_u32(index * 4)})
	print("PALETTE_SIDE_RGB_TRANSPORT ", JSON.stringify({"values": rows, "failures": failures}))

func run() -> void:
	expect(DisplayServer.get_name() != "headless", "actual rendered transport required")
	var start: int = Palette.code.find("float material_side_rgb_component(")
	var finish: int = Palette.code.find("vec4 material_side_colour(", start)
	expect(start >= 0 and finish > start, "production transport functions required")
	if failures != 0:
		quit(1)
		return
	var functions: String = Palette.code.substr(start, finish - start)
	var words: Array[int] = [0, 0x80000000, 0x3f800000, 0xbf800000, 0x3eaaaaab,
		0x3f63c000, 0x3f63dfff, 0x3f63e000, 0x3f000001, 0x3effffff, 0x40000001,
		0x7f7fffff, 0xff7fffff, 0x00800000, 0x80800000]
	# Every possible exact half-integer payload limb occurs. The values include
	# signed/HDR alpha and float32 distinctions absent from half-float alpha.
	for limb: int in range(2048):
		words.append(0x3f000000 | limb)
		words.append(0x3f000000 | (limb << 11))
	for limb: int in range(1024):
		var word: int = limb << 22
		if (word & 0x7f800000) != 0x7f800000 and (word & 0x7f800000) != 0:
			words.append(word)
	var size := Vector2i(WIDTH, ceili(float(words.size()) / WIDTH))
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 4)
	for index: int in range(words.size()): bytes.encode_u32(index * 4, words[index])
	var input := ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes))
	var prefix := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\nuniform sampler2D input_bits : filter_nearest, repeat_disable;\n" + functions
	var encoded := target(size, prefix + """
void fragment() {
	uvec4 bytes = uvec4(round(texture(input_bits, UV) * 255.0));
	uint bits = bytes.r | (bytes.g << uint(8)) | (bytes.b << uint(16)) | (bytes.a << uint(24));
	COLOR = vec4(material_side_alpha_payload(uintBitsToFloat(bits)), 1.0);
}
""", true)
	encoded.material.set_shader_parameter("input_bits", input)
	encoded.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var decoded := target(size, prefix + """
void fragment() {
	uint bits = floatBitsToUint(material_side_alpha(texture(input_bits, UV).rgb));
	COLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)),
		float((bits >> uint(16)) & uint(255)), float(bits >> uint(24))) / 255.0;
}
""", false)
	decoded.material.set_shader_parameter("input_bits", encoded.viewport.get_texture())
	decoded.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var image: Image = decoded.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var observed := image.get_data()
	var mismatches: Array[Dictionary] = []
	for index: int in range(words.size()):
		if observed.decode_u32(index * 4) != words[index]:
			if mismatches.size() < 16:
				mismatches.append({"index": index, "expected": words[index], "observed": observed.decode_u32(index * 4)})
	expect(mismatches.is_empty(), "alpha float32 payload changed: " + str(mismatches))
	await rgb_transport(functions)
	print("PALETTE_SIDE_ALPHA_TRANSPORT ", JSON.stringify({"failures": failures,
		"values": words.size(), "mismatches": mismatches,
		"production_sha256": Palette.code.sha256_text(),
		"functions_sha256": functions.sha256_text(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "adapter": RenderingServer.get_video_adapter_name()}))
	quit(0 if failures == 0 else 1)
