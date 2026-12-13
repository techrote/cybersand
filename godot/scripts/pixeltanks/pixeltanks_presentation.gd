extends RefCounted
# Bounded presentation of the native crop. The ID texture is copied observation,
# never terrain authority, collision geometry or a second material simulation.
const MATERIAL_SHADER = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D native_ids : filter_nearest, repeat_disable;
uniform vec2 world_origin;
uniform vec2 crop_size;
uniform vec2 world_extent;
float ridge(float x, float scale_value) {
	float phase=fract(x/scale_value);
	return 1.0-abs(phase*2.0-1.0);
}
void fragment() {
	vec4 matter=texture(TEXTURE,UV);
	float id=floor(texture(native_ids,UV).r*255.0+0.5);
	vec2 cell=world_origin+floor(UV*crop_size);
	if(id<0.5) {
		float altitude=clamp(cell.y/max(world_extent.y,1.0),0.0,1.0);
		vec3 sky=mix(vec3(0.055,0.105,0.15),vec3(0.18,0.28,0.31),altitude);
		float far_height=world_extent.y*(0.54-0.045*ridge(cell.x+120.0,930.0));
		float near_height=world_extent.y*(0.63-0.06*ridge(cell.x+460.0,670.0));
		if(cell.y>far_height) sky=mix(sky,vec3(0.11,0.20,0.24),0.52);
		if(cell.y>near_height) sky=mix(sky,vec3(0.12,0.23,0.25),0.55);
		COLOR=vec4(sky,1.0);
	} else {
		float grain=fract(cell.x*0.1031+cell.y*0.11369);
		float layer=mod(floor(cell.y/12.0),5.0)==0.0?0.96:1.0;
		COLOR=vec4(matter.rgb*(0.97+grain*0.06)*layer,matter.a);
	}
}
"""
var material: ShaderMaterial
var _ids: ImageTexture
func configure(sprite: Sprite2D) -> void:
	var shader := Shader.new()
	shader.code=MATERIAL_SHADER
	material=ShaderMaterial.new()
	material.shader=shader
	sprite.material=material
func update(crop: Dictionary, view: Rect2i, extent: Vector2i) -> void:
	if material==null: return
	var ids: PackedByteArray=crop.get("cells",PackedByteArray())
	if ids.size()!=view.size.x*view.size.y: return
	var image:=Image.create_from_data(view.size.x,view.size.y,false,Image.FORMAT_R8,ids)
	if _ids==null or _ids.get_size()!=Vector2(view.size):
		_ids=ImageTexture.create_from_image(image)
		material.set_shader_parameter("native_ids",_ids)
	else: _ids.update(image)
	material.set_shader_parameter("world_origin",Vector2(view.position))
	material.set_shader_parameter("crop_size",Vector2(view.size))
	material.set_shader_parameter("world_extent",Vector2(extent))
