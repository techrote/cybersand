shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// One painted panel, plus three small impact flecks. All motion is measured
// in completed turns of Play, including when paused or running in slow motion.
uniform sampler2D whole : filter_nearest, repeat_disable;
uniform sampler2D attached : filter_nearest, repeat_disable;
uniform vec2 extent = vec2(1024.0);
uniform float turn = 0.0;
uniform float haze = 0.0;
uniform float depth = 0.0;
const float FALL = 0.0433;
varying vec2 cell;
varying vec2 local;
varying vec2 half_size;
varying float shown;
varying float opening;
varying float grain;
varying float part;
varying float pitch;
varying vec3 edge;
varying vec3 fleck;
varying float profile;

// Same seed in neighbouring decorative planes. A lamp and the plate behind
// it hinge the same way. The smaller chips spin faster once separated.
float noise(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + vec3(19.19));
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	vec2 size = INSTANCE_CUSTOM.zw;
	vec2 centre = INSTANCE_CUSTOM.xy + size * 0.5;
	half_size = size * 0.5;
	local = VERTEX * size;
	cell = centre + local;
	part = UV.x;
	float age = mod(turn - COLOR.r + 1024.0, 1024.0);
	int id = int(COLOR.g + 0.5);
	float clearance = COLOR.b;
	bool pane = id == 35 || id == 55 || id == 71 || id == 72 || (id >= 120 && id <= 124);
	bool timber = id == 7 || id == 46 || (id >= 81 && id <= 94);
	bool sheet = id == 28 || (id >= 50 && id <= 54) || (id >= 62 && id <= 69)
		|| (id >= 76 && id <= 80) || (id >= 113 && id <= 119 && id != 116);
	profile = pane ? 1.0 : timber ? 2.0 : sheet ? 3.0 : 0.0;
	edge = pane ? vec3(0.61,0.94,1.0) : timber ? vec3(0.83,0.53,0.27) :
		sheet ? vec3(0.59,0.69,0.73) : vec3(0.54,0.47,0.39);
	float bay = noise(floor(centre / vec2(72.0,56.0)));
	grain = noise(centre);
	float handed = bay < 0.5 ? -1.0 : 1.0;
	float delay = 2.0 + 3.0 * bay + depth * 3.0;
	float t = max(0.0, age - delay);
	opening = smoothstep(0.0, 10.0, age);
	float contact = sqrt(2.0 * clearance / FALL);
	float air = min(t, contact);
	float after = max(0.0, t - contact);
	float strength = smoothstep(2.0, 85.0, clearance);
	float swing = handed * (0.025 + 0.07 * grain) * smoothstep(0.0, 12.0, age);
	float weight = clamp(34.0 / max(size.x + size.y, 1.0), 0.45, 1.6);
	float spin = handed * (0.001 + grain * 0.013) * weight;
	pitch = swing + spin * air;
	float bounce = strength * sin(clamp(after / 13.0, 0.0, 1.0) * PI);
	pitch += handed * (0.18 * bounce + 0.09 * smoothstep(0.0, 8.0, after));
	float lateral = (bay - 0.5) * 0.18 + (grain - 0.5) * 0.16;
	vec2 drift = vec2(air * lateral, 0.5 * FALL * air * air - bounce * 3.0);
	mat2 rot = mat2(vec2(cos(pitch), sin(pitch)), vec2(-sin(pitch), cos(pitch)));
	// Fold about a top corner, then let go. Don't change the texture
	// coordinates as it rotates. Let the lower corner meet the ledge.
	vec2 pivot = vec2(-handed, -1.0) * half_size;
	vec2 hinge = (pivot - rot * pivot) * (1.0 - smoothstep(0.0, 24.0, t));
	float reach = dot(abs(vec2(sin(pitch),cos(pitch))),half_size);
	drift.y = min(drift.y, clearance + half_size.y - reach - hinge.y);
	VERTEX = centre + drift + hinge + rot * local;
	shown = COLOR.a * (1.0 - smoothstep(16.0, 48.0, after)) * (1.0 - smoothstep(221.0, 250.0, age));
	fleck = edge;
	if (part > 0.5) {
		// A short skid of sparks on metal, a few angular splinters on
		// glass or wood. Dust disperses sooner on the more distant plane.
		float seed = fract(grain * 41.0 + part * 0.383);
		float life = 9.0 + seed * 11.0;
		float f = after / life;
		float speed = (seed - 0.5) * (sheet ? 2.4 : 1.6);
		vec2 impact = centre + vec2(air * lateral, clearance + half_size.y);
		vec2 offset = vec2(speed * after, -4.0 * f * (1.0 - f) * (2.0 + 7.0 * grain));
		VERTEX = impact + offset;
		VERTEX += rot * (local / max(size, vec2(1.0))) * vec2(sheet ? 3.0 : 2.0, 1.4);
		fleck = sheet ? vec3(1.0, 0.64, 0.16) : edge;
		shown *= (after > 0.0 ? 1.0 : 0.0) * strength * max(0.0, 1.0 - f) * (1.0 - depth * 0.45);
	}
	if (size.x <= 0.0 || shown <= 0.0) VERTEX = vec2(-1.0e6);
}

void fragment() {
	if (part > 0.5) {
		COLOR = vec4(fleck, 1.0) * shown;
	} else {
		vec2 point = floor(cell) + vec2(0.5);
		vec2 uv = point / extent;
		vec4 c = texture(whole, uv);
		// Retained jambs and ragged lips stay on the wall. Never perforate a
		// panel's interior, including a thin wire running through the middle.
		if (c.a <= 0.0 || texture(attached, uv).r > 0.0) discard;
		vec2 q = floor(local) + vec2(0.5);
		vec2 rim = half_size - abs(q);
		float grit = noise(floor(point * 0.5));
		float span = min(half_size.x, half_size.y);
		float split = profile == 1.0 ? span * (0.33 + grain * 0.61) :
			profile == 3.0 ? span * (0.08 + grain * 0.36) : 1.4 + grit * 2.7;
		float cut = rim.x + rim.y - split * opening;
		vec2 side = rim;
		if (profile == 0.0) side -= vec2(grit * 1.7, noise(point.yx) * 1.5) * opening;
		if (profile == 2.0) side.x -= noise(vec2(point.y, grain)) * 3.0 * opening;
		// Sheared lips on sheet and oblique breaks in panes. The opposite
		// edge stays square, as on an intact factory seam.
		if ((profile == 1.0 || profile == 3.0) && q.x * (grain - 0.5) > 0.0) {
			float slope = 0.5 + q.y / (2.0 * half_size.y);
			side.x -= opening * (profile == 1.0 ? 0.88 : 0.43) * span * slope;
		}
		float bevel = min(cut, min(side.x,side.y));
		if (bevel < 0.0) discard;
		vec2 normal = side.x < side.y ? vec2(sign(q.x), 0.0) : vec2(0.0,sign(q.y));
		float key = dot(normal, vec2(-0.42*cos(pitch)-0.78*sin(pitch), 0.42*sin(pitch)-0.78*cos(pitch)));
		vec3 colour = c.rgb / c.a;
		colour *= 1.0 - opening * (0.07 + 0.11 * depth + 0.08 * abs(sin(pitch)));
		if (bevel < 1.25) {
			float glint = profile == 1.0 ? 0.71 : profile == 3.0 ? 0.52 : 0.36;
			colour = mix(colour, mix(colour * 0.47, edge, glint * max(0.0, key + 0.28)), opening);
		}
		colour = mix(colour, vec3(0.055, 0.105, 0.15), haze);
		COLOR = vec4(colour, 1.0) * c.a * shown;
	}
}
