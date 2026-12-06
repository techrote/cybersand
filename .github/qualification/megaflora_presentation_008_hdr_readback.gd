extends RefCounted
## Preserve RGBA16F framebuffer values through GLES's RGBA8 readback path.
## This diagnostic encoder is never part of the production presentation.

const ENCODER_CODE := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D source_frame : filter_nearest, repeat_disable;
uniform vec2 encoded_size;
void fragment() {
	ivec2 pixel = ivec2(floor(UV * encoded_size));
	vec4 value = texelFetch(source_frame, ivec2(pixel.x / 4, pixel.y), 0);
	int component = pixel.x % 4;
	float scalar = component == 0 ? value.r : component == 1 ? value.g : component == 2 ? value.b : value.a;
	uint bits = floatBitsToUint(scalar);
	COLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)),
		float((bits >> uint(16)) & uint(255)), float((bits >> uint(24)) & uint(255))) / 255.0;
}
"""

var viewport: SubViewport
var material: ShaderMaterial
var drawable: ColorRect
var error := ""

func initialize(owner: Node) -> void:
	viewport = SubViewport.new()
	viewport.name = "LosslessHalfFloatReadback"
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = false
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	owner.add_child(viewport)
	var shader := Shader.new()
	shader.code = ENCODER_CODE
	material = ShaderMaterial.new()
	material.shader = shader
	drawable = ColorRect.new()
	drawable.material = material
	viewport.add_child(drawable)

func read(texture: Texture2D, size: Vector2i) -> Image:
	error = ""
	if texture == null or size.x <= 0 or size.y <= 0 or not is_instance_valid(viewport):
		error = "invalid readback input"
		return null
	var encoded_size := Vector2i(size.x * 4, size.y)
	viewport.size = encoded_size
	drawable.size = Vector2(encoded_size)
	material.set_shader_parameter("source_frame", texture)
	material.set_shader_parameter("encoded_size", Vector2(encoded_size))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var encoded: Image = viewport.get_texture().get_image()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if encoded == null or encoded.is_empty() or encoded.get_size() != encoded_size:
		error = "encoded framebuffer unavailable"
		return null
	encoded.convert(Image.FORMAT_RGBA8)
	var bytes := encoded.get_data()
	if bytes.size() != size.x * size.y * 16:
		error = "encoded framebuffer byte count differs"
		return null
	# Four adjacent encoded pixels preserve the float32 sample bits of one
	# HDR texel. Repacking to half in the shader would flush subnormal values
	# on some drivers; no arithmetic or normalized conversion touches them.
	var result := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, bytes)
	return result

func self_test() -> Dictionary:
	# Include signed, >1, subnormal and non-UNORM8 values. Merely preserving
	# an ordinary 0..1 screenshot would not detect the GLES readback loss.
	var words: Array[int] = [0x0000, 0x8000, 0x3c00, 0xbc00, 0x3555, 0xb555,
		0x4000, 0x4200, 0x7bff, 0xfbff, 0x0400, 0x0001, 0x3801, 0x3bff,
		0x3c01, 0x2c01, 0x5401, 0xc001, 0x1001, 0x8001, 0x3a27, 0x3e19,
		0x42e1, 0x36d2, 0x30b9, 0xb4a7, 0x2221, 0x6c01, 0x0401, 0x03ff,
		0x3c55, 0x3d55, 0x3e55, 0x3f55, 0x3811, 0xb811, 0x4401, 0x4501,
		0x3c00, 0x3555]
	var raw := PackedByteArray()
	raw.resize(words.size() * 2)
	for index: int in range(words.size()): raw.encode_u16(index * 2, words[index])
	# Deliberately odd width and two rows exercise both packing boundaries.
	var expected := Image.create_from_data(5, 2, false, Image.FORMAT_RGBAH, raw)
	var texture := ImageTexture.create_from_image(expected)
	var actual: Image = await read(texture, expected.get_size())
	expected.convert(Image.FORMAT_RGBAF)
	var differences: Array[Dictionary] = []
	if actual != null:
		var observed := actual.get_data()
		var wanted := expected.get_data()
		for index: int in range(words.size()):
			if observed.decode_u32(index * 4) != wanted.decode_u32(index * 4):
				differences.append({"component": index, "expected_float_bits": wanted.decode_u32(index * 4),
					"actual_float_bits": observed.decode_u32(index * 4)})
	return {"ok": actual != null and expected.get_data() == actual.get_data(),
		"pixels": expected.get_width() * expected.get_height(),
		"format": Image.FORMAT_RGBAF, "error": error,
		"differences": differences,
		"scope": "lossless finite RGBA16F values through an RGBA8 transport"}
