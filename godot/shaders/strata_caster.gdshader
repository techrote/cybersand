shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform float strength = 0.8;
uniform sampler2D optics : filter_nearest, repeat_disable; // See material_optics.gd.

// A shared shadow map of Play wreckage. Empty material can have opaque
// alpha and a condition, so read both bytes of the actual material ID.
void fragment() {
	vec2 id = round(texture(TEXTURE, UV).rb * 255.0);
	if (id.x + id.y < 0.5) discard;
	int material = int(id.x + id.y * 256.0);
	// Anything that holds together well enough to fall as a piece casts, even
	// where the catalogue has no Solid of that number.
	float density = material < textureSize(optics, 0).x ? texelFetch(optics, ivec2(material, 0), 0).r : 1.0;
	if (density < 0.05) density = 1.0;
	// Red is what stops a placed light, whatever the depth shadows are set to.
	COLOR = vec4(density,1.0,1.0,density*min(1.0,strength));
}
