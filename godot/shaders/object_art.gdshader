shader_type canvas_item;
render_mode unshaded;
// Loose and broken objects on their real poses, in the same light as the machines: a key from above that turns with the
// piece, rounded outer edges, and the lamp colour arriving at each cell when the lighting pass is on.
uniform sampler2D lit : filter_nearest, repeat_disable;
uniform sampler2D way : filter_nearest, repeat_disable;
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
uniform bool lamps = false;
uniform float daylight = 1.0;
uniform vec2 world_origin = vec2(0.0);
uniform vec2 cells_per_pixel = vec2(1.0);          // overlay pixels to World cells
varying vec2 place;
void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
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
		result += own.rgb * in_ * (0.6 + 2.2 * max(dot(n, from), 0.0)) * (vec3(1.0) - 0.5 * clamp(result, 0.0, 1.0));
	}
	COLOR = vec4(result, own.a);
}
