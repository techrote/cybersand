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
varying float altitude;
varying float collapse;
varying vec2 resting_uv;

// Same seed in neighbouring decorative planes. A lamp and the plate behind
// it hinge the same way. The smaller chips spin faster once separated.
float noise(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + vec3(19.19));
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	vec2 size = floor(INSTANCE_CUSTOM.zw * 0.125);
	vec2 mark = INSTANCE_CUSTOM.zw - size * 8.0;
	vec2 centre = INSTANCE_CUSTOM.xy + size * 0.5;
	half_size = size * 0.5;
	local = VERTEX * size;
	cell = centre + local;
	part = UV.x;
	float age = mod(turn - COLOR.r + 1024.0, 1024.0);
	int id = int(COLOR.g + 0.5);
	float clearance = COLOR.b;
	bool pane = id == 35 || id == 55 || id == 71 || id == 72 || (id >= 120 && id <= 124) || id == 260;
	bool timber = id == 7 || id == 46 || (id >= 81 && id <= 94);
	bool sheet = id == 28 || (id >= 50 && id <= 54) || (id >= 62 && id <= 69)
		|| (id >= 76 && id <= 80) || (id >= 113 && id <= 119 && id != 116);
	profile = pane ? 1.0 : timber ? 2.0 : sheet ? 3.0 : 0.0;
	edge = pane ? vec3(0.61,0.94,1.0) : timber ? vec3(0.83,0.53,0.27) :
		sheet ? vec3(0.59,0.69,0.73) : vec3(0.54,0.47,0.39);
	float bay = noise(floor(centre / vec2(72.0,56.0)));
	grain = noise(centre);
	// Mark records a surviving seam at the moment of release. An isolated
	// plate drops freely. The free edge of a hinged one falls first.
	bool fixed_edge = mark.x > 0.5 && clearance > 3.0;
	vec2 pivot = fixed_edge ? (mark - 4.0) * (half_size / 3.0) : vec2(0.0);
	float handed = abs(pivot.x) > 0.5 ? -sign(pivot.x) : (bay < 0.5 ? -1.0 : 1.0);
	float delay = 1.0 + 2.0 * bay + depth * 2.0;
	float t = max(0.0, age - delay);
	float strength = smoothstep(2.0, 85.0, clearance);
	float weight = clamp(34.0 / max(size.x + size.y, 1.0), 0.52, 1.5);
	float hold = fixed_edge ? (sheet ? 12.0 : pane ? 5.0 : 9.0) * (0.78 + 0.42 * bay) : 0.0;
	float folded = min(t, hold);
	float flight = t - folded;
	opening = smoothstep(0.0, 8.0, t);
	// Accelerate around the hinge and pass the tangential velocity to
	// free flight. The source UVs always follow the original paint.
	float spin = handed * weight * (fixed_edge ? 0.014 + grain * 0.011 : 0.002 + grain * 0.011);
	float swing = 0.5 * spin * folded * folded / max(hold, 1.0);
	vec2 arm = mat2(vec2(cos(swing),sin(swing)),vec2(-sin(swing),cos(swing))) * pivot;
	vec2 hinge = pivot - arm;
	vec2 velocity = vec2(arm.y, -arm.x) * spin;
	velocity.x = clamp(velocity.x * 0.48 + (bay - 0.5) * 0.14 + (grain - 0.5) * 0.11, -0.19, 0.19);
	float distance_left = max(0.0, clearance - hinge.y);
	float contact = (sqrt(velocity.y * velocity.y + 2.0 * FALL * distance_left) - velocity.y) / FALL;
	float air = min(flight, contact);
	float after = max(0.0, flight - contact);
	float hit_angle = swing + spin * air;
	float roll = smoothstep(0.0, pane ? 8.0 : 17.0, after);
	float rest = round(hit_angle / (PI * 0.5)) * (PI * 0.5) + handed * (0.02 + grain * 0.13);
	float bounce = strength * sin(clamp(after / (pane ? 6.0 : 13.0), 0.0, 1.0) * PI);
	pitch = mix(hit_angle,rest,roll) + handed * 0.12 * bounce;
	vec2 drift = hinge + velocity * air + vec2(0.0, 0.5 * FALL * air * air);
	drift.x += velocity.x * 5.0 * roll;
	mat2 rot = mat2(vec2(cos(pitch), sin(pitch)), vec2(-sin(pitch), cos(pitch)));
	float reach = dot(abs(vec2(sin(pitch),cos(pitch))),half_size);
	float ledge = clearance + half_size.y;
	float land = smoothstep(-6.0,0.0,flight-contact);
	drift.y = mix(min(drift.y,ledge-reach),ledge-reach,land) - bounce * (pane ? 0.7 : timber ? 2.2 : 1.4);
	vec2 moved = drift + rot * local;
	VERTEX = centre + moved;
	altitude = ledge - moved.y;
	collapse = smoothstep(3.0, pane ? 13.0 : 23.0, after);
	// Only use the short-lived sill trace when a real ledge was sampled.
	// A ledge can be lost in a later cut, so these marks never become permanent.
	resting_uv = vec2(centre.x + moved.x,centre.y + ledge + 0.5) / extent;
	float remnant = centre.y + ledge < extent.y ? 1.0 - smoothstep(39.0,84.0,after) : 0.0;
	shown = COLOR.a * (1.0 - smoothstep(221.0, 250.0, age));
	if (part < 0.5) shown *= max(1.0 - collapse,remnant);
	fleck = edge;
	if (part > 0.5) {
		// A short skid of sparks on metal, a few angular splinters on
		// glass or wood. Dust disperses sooner on the more distant plane.
		float seed = fract(grain * 41.0 + part * 0.383);
		float life = 9.0 + seed * 11.0;
		float f = after / life;
		float speed = (seed - 0.5) * (sheet ? 2.4 : 1.6);
		float foot = cos(hit_angle) * sign(sin(hit_angle)) * half_size.x
			- sin(hit_angle) * sign(cos(hit_angle)) * half_size.y;
		vec2 impact = centre + vec2(hinge.x + air * velocity.x + foot, ledge);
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
		vec2 splinter = local / max(half_size,vec2(1.0));
		if (profile == 1.0 && splinter.x + abs(splinter.y) * 2.0 > 1.0) discard;
		COLOR = vec4(fleck, 1.0) * shown;
	} else {
		float coverage = shown;
		vec2 point = floor(cell) + vec2(0.5);
		vec2 uv = point / extent;
		vec4 c = texture(whole, uv);
		// Retained jambs and ragged lips stay on the wall. Never perforate a
		// panel's interior, including a thin wire running through the middle.
		vec2 retained = texture(attached, uv).rb;
		if (c.a <= 0.0 || retained.x > 0.0 || retained.y > 0.0) discard;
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
		// Chip the lower lip along the landing line. Glass leaves short
		// glints, sheet a folded edge, masonry an uneven run of aggregate.
		float height = profile == 1.0 ? 1.0 + 2.0 * grit : profile == 3.0 ? 2.5 + grit :
			profile == 2.0 ? 1.5 + 2.0 * grit : 2.0 + 4.0 * grit;
		float lip = height - altitude;
		float bevel = min(cut, min(side.x,side.y));
		if (collapse > 0.0) {
			float intact = 1.0 - smoothstep(0.1 * grit,0.75 + 0.25 * grit,collapse);
			// The original ledge may have fallen away. Keep a visible trace
			// only against the still-attached row of this same rear layer.
			if (lip >= 0.0) {
				vec2 support = texture(attached, resting_uv).rb;
				if (support.x > 0.0 || support.y > 0.0) {
					intact = 1.0;
					if (collapse > 0.7) bevel = min(bevel,lip);
				}
			}
			if (intact <= 0.0) discard;
			coverage *= intact;
		}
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
		COLOR = vec4(colour, 1.0) * c.a * coverage;
	}
}
