shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform float strength = 0.8;

// A shared shadow map of Play wreckage. Empty material can have opaque
// alpha and a condition, so read both bytes of the actual material ID.
void fragment() {
	vec2 id = round(texture(TEXTURE, UV).rb * 255.0);
	if (id.x + id.y < 0.5) discard;
	float material = id.x + id.y * 256.0;
	float density = material == 35.0 || material == 55.0 || material == 71.0 ||
		material == 72.0 || material == 260.0 ? 0.44 : 1.0;
	// Red is what stops a placed light, whatever the depth shadows are set to.
	COLOR = vec4(density,1.0,1.0,density*min(1.0,strength));
}
