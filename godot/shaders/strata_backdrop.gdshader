shader_type canvas_item;
render_mode unshaded;
// One backdrop sheet: 0 skyline, 1 ridge, 2 mist, 3 rain and ash, 4 a picture, 5 the 3D city's own picture.
uniform int kind = 0;
uniform vec4 ink : source_color = vec4(0.17, 0.21, 0.28, 1.0);
uniform vec2 view_cells = vec2(480.0, 270.0);
uniform vec2 corner = vec2(0.0);
uniform vec2 world = vec2(1024.0, 512.0);
uniform float scale = 1.0;
uniform float ground = 300.0;
uniform float depth = 0.7;
uniform float density = 0.5;
uniform float drift = 0.2;
uniform float seed = 1.0;
float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + vec3(33.33)); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y); }
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.03 + 17.1) * 0.30 + noise(p * 4.1 + 5.3) * 0.15; }
void fragment() {
	vec2 cell = floor(corner + UV * view_cells); vec2 p = vec2(cell.x - world.x * 0.5, cell.y - ground) / scale; float up = -p.y; vec4 o = vec4(0.0);
	if (kind == 0) {
		// Two ranks of towers, the further one paler, with crowns, masts and rows of windows.
		for (int rank = 0; rank < 2; ++rank) {
			float wide = rank == 0 ? 46.0 : 62.0, x = p.x + float(rank) * 23.0 + seed * 131.0, slot = floor(x / wide), a = hash(vec2(slot, seed + float(rank) * 9.0)), b = hash(vec2(slot, seed + 40.0 + float(rank))); float at = x - slot * wide, inset = floor(b * 9.0), high = floor((rank == 0 ? 190.0 : 105.0) * (0.35 + a * (0.5 + density)) / 6.0) * 6.0;
			bool body = at >= inset && at < wide - floor(a * 8.0) && up < high, crown = at >= inset + 8.0 && at < wide - 14.0 && up < high + 6.0 + floor(b * 3.0) * 6.0, mast = b > 0.72 && abs(at - floor(wide * 0.5)) < 1.0 && up < high + 34.0;
			if (!(body || crown || mast)) continue;
			vec3 c = ink.rgb * (rank == 0 ? 1.35 : 0.82) * (0.92 + 0.12 * hash(vec2(slot, floor(up / 18.0)))); vec2 w = vec2(mod(at, 5.0), mod(up, 7.0)); float lit = hash(vec2(floor(x / 5.0), floor(up / 7.0)) + seed);
			if (body && w.x >= 1.0 && w.x < 4.0 && w.y >= 2.0 && w.y < 5.0) c = lit > 0.84 ? mix(vec3(1.0, 0.70, 0.36), vec3(0.42, 0.82, 1.0), step(0.75, a)) * (rank == 0 ? 0.42 : 0.72) : c * 0.72;
			if (mast && up > high + 32.0) c = vec3(1.0, 0.22, 0.14) * (0.35 + 0.65 * step(0.0, sin(TIME * 1.7 + slot)));
			o = vec4(c, 1.0);
		}
	} else if (kind == 1) {
		for (int rank = 0; rank < 3; ++rank) { float r = float(rank), high = floor(150.0 - r * 46.0 + (fbm(vec2(p.x / (210.0 - r * 45.0) + r * 13.0 + seed, 2.0)) - 0.5) * (90.0 + 190.0 * density)); if (up < high) o = vec4(ink.rgb * (1.45 - 0.34 * r) * (0.90 + 0.18 * noise(p / vec2(9.0, 4.0))) + (up > high - 2.0 ? 0.03 : 0.0), 1.0); }
	} else if (kind == 2) {
		float t = TIME * drift * 6.0, n = fbm(vec2(p.x + t, p.y * 2.6) / 120.0 + seed) * 0.65 + fbm(vec2(p.x - t * 0.6, p.y * 3.4) / 52.0 + seed * 3.0) * 0.35, low = smoothstep(260.0, -40.0, up);
		o = vec4(ink.rgb, floor(clamp((n - 0.62 + density * 0.45) * 2.6, 0.0, 1.0) * low * 12.0) / 12.0);
	} else if (kind == 3) {
		for (int rank = 0; rank < 3; ++rank) {
			float r = float(rank), fall = 150.0 + r * 70.0, lean = drift * 0.35; vec2 q = vec2(cell.x + cell.y * lean, cell.y - TIME * fall) / scale; float lane = floor(q.x / 3.0), run = 46.0 + r * 18.0, start = hash(vec2(lane, r + seed)) * run, k = floor((q.y + start) / run), at = mod(q.y + start, run);
			if (hash(vec2(lane, k) + r * 7.0) < 0.05 + 0.28 * density && mod(floor(q.x), 3.0) < 1.0 && at < 7.0 + r * 4.0) o = vec4(ink.rgb, max(o.a, 0.28 + 0.2 * r));
		}
		vec2 q = vec2(cell.x + sin(cell.y / 21.0 + TIME) * 3.0 + TIME * drift * 14.0, cell.y - TIME * 17.0) / scale; if (hash(floor(q / 2.0) + seed) > 0.9985 - 0.002 * density) o = vec4(ink.rgb * 0.8, 0.8);
	} else {
		vec2 uv = UV; if (kind == 4) { vec2 bitmap = vec2(textureSize(TEXTURE, 0)); float fit = max(world.x / bitmap.x, world.y / bitmap.y) * scale; uv = (cell + 0.5 - world * 0.5 - vec2(0.0, ground - world.y * 0.62)) / (bitmap * fit) + 0.5; }
		o = texture(TEXTURE, uv); if (kind == 4) { o.rgb *= ink.rgb; if (uv.y < 0.0 || uv.y > 1.0) o.a = 0.0; }
	}
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
