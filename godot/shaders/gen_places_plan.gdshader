shader_type canvas_item;
render_mode unshaded;

// Read only the existing paused Play texture. Four taps keep thin decks
// visible when a whole campus is fitted behind the measured room boxes.
vec3 key(vec2 material) {
	vec2 bytes = floor(material * 255.0 + 0.5);
	float id = bytes.x + 256.0 * bytes.y;
	if (id == 0.0) return vec3(0.058,0.092,0.124);
	if (id == 3.0 || id == 24.0) return vec3(0.10,0.62,0.84);
	if (id == 8.0) return vec3(1.0,0.27,0.10);
	if (id == 12.0) return vec3(0.69,0.88,0.20);
	if (id == 13.0 || id == 1.0) return vec3(0.15,0.21,0.24);
	return vec3(0.39,0.53,0.58);
}

void fragment() {
	vec2 step_uv = fwidth(UV) * 0.25;
	vec2 cross_uv = step_uv * vec2(-1.0,1.0);
	COLOR = vec4((key(texture(TEXTURE, UV + step_uv).rb) + key(texture(TEXTURE, UV - step_uv).rb)
		+ key(texture(TEXTURE, UV + cross_uv).rb) + key(texture(TEXTURE, UV - cross_uv).rb)) * 0.25, 1.0);
}
