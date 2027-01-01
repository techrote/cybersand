shader_type canvas_item;
render_mode unshaded, blend_disabled;

// WebGL2 preview of the authored fixture list. Four vec4 per point,
// using the same 24-slot allocation, aim, colour and patterns as Vulkan.
// No compute maps, ray shadows, automatic emitters or mount failures.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 rows[96];
uniform int point_count = 0;
uniform vec4 view_rect_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 camera = vec2(0.0);
uniform vec2 view_cells = vec2(480.0, 270.0);
uniform bool native_pixel_mapping_enabled = false;
uniform vec2 content_screen_origin = vec2(0.0);
uniform vec2 content_screen_size = vec2(1.0);
uniform vec2 world_zero_screen = vec2(0.0);
uniform vec2 world_units_per_screen_pixel = vec2(1.0);
uniform vec3 cursor_light = vec3(0.0);
uniform float ambient = 1.0;

// Keep these functions identical to material_relief.compute.txt.
// test_web_fixture_preview checks both sources before the pixel test.
float cheap_hash(vec2 value) {
	// Arithmetic-only render hash: cheaper than the previous transcendental
	// hash and stable for a fixed world coordinate/material on one GPU.
	vec3 parts = fract(value.xyx * 0.1031);
	parts += dot(parts, parts.yzx + vec3(33.33));
	return fract((parts.x + parts.y) * parts.z);
}
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = cheap_hash(i);
	float b = cheap_hash(i + vec2(1.0, 0.0));
	float c = cheap_hash(i + vec2(0.0, 1.0));
	float d = cheap_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float pattern_of(int k, float across, float along, float scale, float turn) {      // across the beam -1..1, along it in cells
	if (k == 1) return smoothstep(0.30, 0.38, abs(fract(across * 4.0 / scale + turn) - 0.5) * 2.0);
	if (k == 2) { float u = abs(fract(across * 2.5 / scale + turn) - 0.5) * 2.0, v = abs(fract(log2(max(along, 1.0)) * 2.6 / scale) - 0.5) * 2.0; return smoothstep(0.10, 0.17, u) * smoothstep(0.12, 0.20, v); }
	if (k == 3) return smoothstep(0.36, 0.52, abs(fract(across * 1.5 / scale + turn) - 0.5) * 2.0);
	if (k == 4) { vec2 q = vec2(across * 6.0 / scale + turn, log2(max(along, 1.0)) * 5.0 / scale); q.x += 0.5 * mod(floor(q.y), 2.0); vec2 r = fract(q) - 0.5; return 1.0 - smoothstep(0.30, 0.40, length(r)); }
	if (k == 5) return smoothstep(0.44, 0.52, abs(fract(across * 3.0 / scale + log2(max(along, 1.0)) * 1.7 / scale + turn) - 0.5) * 2.0);
	if (k == 6) { float w = value_noise(vec2(across * 9.0 / scale + turn, along / (22.0 * scale))) + value_noise(vec2(across * 14.0 / scale - turn * 1.3, along / (15.0 * scale) + turn)); return 0.35 + 1.3 * pow(clamp(1.0 - abs(w - 1.0) * 2.6, 0.0, 1.0), 2.0); }
	return 1.0;
}

vec3 incident(int index, vec2 here) {
	vec4 a = rows[index * 4];
	vec4 b = rows[index * 4 + 1];
	vec4 c = rows[index * 4 + 2];
	vec4 e = rows[index * 4 + 3];
	vec2 side = vec2(-b.y, b.x);
	float across = 0.0;
	float along = 0.0;
	float fall = 1.0;
	if (a.w > 0.5) {
		across = dot(here, side) / 90.0;
		along = mod(dot(here, b.xy), 4096.0);
	} else {
		vec2 delta = here - a.xy;
		float squared = dot(delta, delta) / (a.z * a.z);
		if (squared >= 1.0) return vec3(0.0);
		along = length(delta);
		vec2 direction = delta / max(along, 0.5);
		if (b.z > -1.5) {
			float edge = 0.015 + b.w * 0.22;
			fall = smoothstep(b.z - edge * 0.5, b.z + edge, dot(direction, b.xy));
			if (fall <= 0.0) return vec3(0.0);
		}
		float rim = 1.0 - squared;
		fall *= rim * rim / (1.0 + e.w * squared / 0.06);
		if (e.x > 0.5) {
			float width = b.z > -1.5 ? max(acos(clamp(b.z, -1.0, 1.0)), 0.02) : 3.1415927;
			across = asin(clamp(dot(direction, side), -1.0, 1.0)) / width;
		}
	}
	if (e.x > 0.5) fall *= pattern_of(int(e.x + 0.5), across, along, e.y, e.z);
	return c.rgb * fall;
}

void fragment() {
	vec2 uv = (UV - view_rect_uv.xy) / view_rect_uv.zw;
	vec4 seen = texture(picture, SCREEN_UV);
	COLOR = seen;
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		vec2 point = camera + uv * view_cells;
		if (native_pixel_mapping_enabled) {
			point = (floor(content_screen_origin + uv * content_screen_size) + vec2(0.5) - world_zero_screen) * world_units_per_screen_pixel;
		}
		vec2 here = floor(point) + vec2(0.5);
		vec3 illumination = vec3(0.0);
		for (int i = 0; i < point_count; i++) {
			illumination += incident(i, here);
		}
		if (cursor_light.z > 0.0) {
			float amount = 1.0 - smoothstep(0.0, 52.0, distance(cursor_light.xy, here));
			illumination += vec3(1.0, 0.7, 0.38) * amount * cursor_light.z;
		}
		// The Compatibility framebuffer is already display-referred.
		COLOR = vec4(seen.rgb * ambient + (seen.rgb + vec3(0.08)) * illumination, seen.a);
	}
}
