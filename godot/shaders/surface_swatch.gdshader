shader_type canvas_item;
render_mode unshaded;
// A plate of one material between a warm and a cold lamp that go round it, for the Surfaces page. The highlight is the one of
// light_stage() in material_relief.compute.txt, so what is set here is what the World shows.
uniform vec3 colour : source_color = vec3(0.5);
uniform vec4 row_a = vec4(0.5, 0.04, 0.0, 0.0);      // rough, reflect, metal, brushed
uniform float deep = 1.0;
uniform float wet = 0.0;
float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + vec3(33.33)); return fract((q.x + q.y) * q.z); }
float value(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y); }
float high(vec2 p) { float grain = row_a.w > 0.0 ? value(vec2(p.x / 14.0, p.y * 1.1)) : value(p / 2.3) * 0.7 + hash(p) * 0.3; return grain * deep * mix(0.25, 1.0, row_a.x); }
void fragment() {
	vec2 size = vec2(96.0, 48.0), p = floor(UV * size); vec2 edge = min(p, size - 1.0 - p); vec2 slope = vec2(high(p + vec2(1.0, 0.0)) - high(p - vec2(1.0, 0.0)), high(p + vec2(0.0, 1.0)) - high(p - vec2(0.0, 1.0))) * 0.8;
	slope += vec2(p.x < 2.0 ? -0.8 : p.x > size.x - 3.0 ? 0.8 : 0.0, p.y < 2.0 ? -0.8 : p.y > size.y - 3.0 ? 0.8 : 0.0) + (vec2(value(p / 21.0), value(p / 17.0 + 9.0)) - 0.5) * 0.4 * smoothstep(0.75, 0.2, row_a.x); vec2 bend = -slope;
	vec3 base = colour * (0.85 + 0.3 * hash(p)) * mix(1.0, 0.62, wet), sum = base * 0.08, shine = vec3(0.0); float a = row_a.x * row_a.x; vec2 rough = max(vec2(a) * (row_a.w > 0.0 ? vec2(1.0 - 0.55 * row_a.w, 1.0 + 2.4 * row_a.w) : vec2(1.0)), vec2(0.012));
	for (int k = 0; k < 2; k++) {
		float t = TIME * 0.6 + float(k) * 3.1416; vec3 lamp = k == 0 ? vec3(1.0, 0.70, 0.40) : vec3(0.40, 0.72, 1.0); vec3 to = vec3(size * 0.5 + vec2(cos(t) * 52.0, sin(t) * 22.0) - p, 26.0), l = normalize(to), h = normalize(l + vec3(0.0, 0.0, 1.0)), n = normalize(vec3(bend, 1.0));
		float far2 = dot(to, to); sum += base * lamp * max(dot(n, l), 0.0) * 1.5 / (1.0 + far2 / 1600.0) * (1.0 - 0.38 * row_a.z); vec2 q = (h.xy / h.z - bend) / rough; float lobe = 1.0 / (1.0 + dot(q, q)); shine += lamp * lobe * lobe * 36.0 / (36.0 + 1.6 * a * a * far2) * row_a.y * 15.0;
		q = (h.xy / h.z - bend * 0.45) / 0.045; lobe = 1.0 / (1.0 + dot(q, q)); shine += lamp * wet * lobe * 0.9;
	}
	shine /= 1.0 + 0.75 * max(shine.r, max(shine.g, shine.b)); vec3 own = base / max(max(base.r, max(base.g, base.b)), 0.02); sum += shine * mix(vec3(1.0), mix(own, vec3(1.0), 0.12), row_a.z); COLOR = vec4(sum / max(1.0, max(sum.r, max(sum.g, sum.b))), 1.0);
}
