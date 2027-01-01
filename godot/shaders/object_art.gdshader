shader_type canvas_item;
render_mode unshaded;
// Loose and broken objects on their real poses, in the same light as the machines: a key from above that turns with the
// piece, rounded outer edges, and the lamp colour arriving at each cell when the lighting pass is on.
uniform sampler2D lit : filter_nearest, repeat_disable;
uniform sampler2D way : filter_nearest, repeat_disable;
uniform sampler2D lean_a : filter_nearest, repeat_disable;
uniform sampler2D lean_b : filter_nearest, repeat_disable;
uniform float gloss = 0.0;
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
uniform bool lamps = false;
uniform float daylight = 1.0;
uniform vec2 world_origin = vec2(0.0);
uniform vec2 cells_per_pixel = vec2(1.0);          // overlay pixels to World cells
varying vec2 place;
void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
// What a smooth part shows of the light that arrives: each colour by itself, from the side most of it comes from, so that a red
// lamp and a blue one on either side make two highlights and never one between them. Light from all round is only a sheen.
vec3 sheen_of(vec3 n, vec3 came, vec4 la, vec4 lb, float rough, float shine) {
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float e = came[k]; if (e < 0.01) continue; vec2 t = (k == 0 ? la.xy : k == 1 ? la.zw : lb.xy) / e; float one = clamp(length(t), 0.0, 1.0), a = rough * rough + 0.05 + 0.45 * (1.0 - one);
		vec3 h = normalize(normalize(vec3(t, 0.5)) + vec3(0.0, 0.0, 1.0)); vec2 q = (h.xy / h.z - n.xy / max(n.z, 0.2)) / a; float lobe = 1.0 / (1.0 + dot(q, q)); sum[k] = e * lobe * lobe * (0.35 + 0.65 * one) * 0.30 / (0.30 + a * a * 4.0);
	}
	sum *= shine * 15.0; return sum / (1.0 + 0.75 * max(sum.r, max(sum.g, sum.b)));
}
float within(vec2 uv, float alpha) { return uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 ? 0.0 : alpha; } // The engine reports an error when TEXTURE is handed to a function.
void fragment() {
	vec4 own = texture(TEXTURE, UV); if (own.a < 0.01) discard;
	vec2 step_ = TEXTURE_PIXEL_SIZE, middle = (floor(UV / step_) + vec2(0.5)) * step_;
	vec2 l = middle - vec2(step_.x, 0.0), r = middle + vec2(step_.x, 0.0), u = middle - vec2(0.0, step_.y), d = middle + vec2(0.0, step_.y);
	vec2 slope = vec2(within(l, textureLod(TEXTURE, l, 0.0).a) - within(r, textureLod(TEXTURE, r, 0.0).a), within(u, textureLod(TEXTURE, u, 0.0).a) - within(d, textureLod(TEXTURE, d, 0.0).a));
	vec2 t = UV / step_, across = dFdx(t), down = dFdy(t), wx = dFdx(place), wy = dFdy(place);
	vec2 px = across / (abs(wx.x) > 1e-6 ? wx.x : 1.0), py = down / (abs(wy.y) > 1e-6 ? wy.y : 1.0), tilt = -slope * 0.55;
	tilt = vec2(dot(px, tilt) / max(length(px), 1e-4), dot(py, tilt) / max(length(py), 1e-4)); vec3 n = normalize(vec3(tilt, 1.0));
	float key = 0.40 + 0.60 * clamp(dot(n, vec3(-0.419, -0.698, 0.581)) / 0.581, 0.0, 1.5); vec3 result = own.rgb * key * daylight;
	if (lamps) {
		vec2 at = world_origin + place * cells_per_pixel; ivec2 q = ivec2(clamp(at - window_origin, vec2(1.0), window_size - vec2(2.0)));
		vec3 in_ = texelFetch(lit, q, 0).rgb, from = texelFetch(way, q, 0).xyz; from /= max(length(from), 1e-3);
		vec3 add = own.rgb * in_ * (0.6 + 2.2 * max(dot(n, from), 0.0));
		if (gloss > 0.0) {
			vec4 la = texelFetch(lean_a, q, 0), lb = texelFetch(lean_b, q, 0); vec3 falls = max(vec3(dot(n.xy, la.xy), dot(n.xy, la.zw), dot(n.xy, lb.xy)) + n.z * lb.z * in_, vec3(0.0));
			add = own.rgb * (in_ * 0.35 + falls * 2.5) + sheen_of(n, in_, la, lb, 0.5, 0.05 * gloss);
		}
		result += add * (vec3(1.0) - 0.5 * clamp(result, 0.0, 1.0));
	}
	COLOR = vec4(result, own.a);
}
