shader_type spatial;
render_mode unshaded, cull_back;
// Towers of the optional 3D backdrop. Distance alone fades them; there is no other light to pay for.
uniform vec4 ink : source_color = vec4(0.14, 0.19, 0.29, 1.0);
varying vec3 place;
varying flat vec3 side;
varying flat float who;
float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; side = NORMAL; who = float(INSTANCE_ID); }
void fragment() {
	float far = clamp(-place.z / 4000.0, 0.0, 1.0); vec2 wall = abs(side.x) > 0.5 ? place.zy : place.xy; vec3 face = ink.rgb * (abs(side.x) > 0.5 ? 0.42 : side.y > 0.5 ? 1.25 : 0.72);
	face *= 0.86 + 0.28 * step(0.5, fract(wall.y / 96.0 + who * 0.37)); vec2 grid = vec2(11.0, 15.0), cell = floor(wall / grid), at = fract(wall / grid);
	bool pane = side.y < 0.5 && at.x > 0.28 && at.x < 0.80 && at.y > 0.30 && at.y < 0.74; float lit = hash(vec3(cell, who)), floor_ = hash(vec3(cell.y, who, 4.0));
	if (pane) face = lit > 0.80 - 0.25 * step(0.86, floor_) ? mix(vec3(1.0, 0.66, 0.30), vec3(0.45, 0.80, 1.0), step(0.72, hash(vec3(who, cell.y, 9.0)))) * (0.45 + 0.5 * lit) : face * 0.55;
	float mist = 1.0 - exp(-far * 2.2); ALBEDO = mix(face, ink.rgb * 1.7 + vec3(0.02, 0.025, 0.035), mist * 0.86);
}
