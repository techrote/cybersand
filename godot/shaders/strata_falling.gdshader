shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// One painted panel, plus three small impact flecks. All motion is measured
// in completed turns of Play, including when paused or running in slow motion.
uniform sampler2D whole : filter_nearest, repeat_disable;
uniform sampler2D attached : filter_nearest, repeat_disable;
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform bool owned_sections = false;
uniform sampler2D unbroken : filter_nearest, repeat_disable;
uniform sampler2D stock : source_color, filter_nearest, repeat_disable;
uniform sampler2D caster : filter_linear, repeat_disable;
uniform bool shadows = false;
uniform vec2 play_shift;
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
varying vec2 play_pixel;
varying vec2 wing;
varying float crease;
varying float tilt;
varying float tension;
varying float laminate;

// Same seed in neighbouring decorative planes. A lamp and the plate behind
// it hinge the same way. The smaller chips spin faster once separated.
float noise(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + vec3(19.19));
	return fract((q.x + q.y) * q.z);
}

// Project one side of a fold. Keep the pin fixed even when the fold
// crosses the mounting edge away from its centre.
float compression(float d, vec2 widths) {
	return (d < 0.0 ? widths.x : widths.y) * d;
}

void vertex() {
	// Whole native 8Ã—8 blocks. The lower fields describe a surviving
	// attachment, its width, and the turn another cut released it.
	vec2 data = INSTANCE_CUSTOM.zw / vec2(8.0, 32.0);
	vec2 size = floor(data * 0.125) * 8.0;
	vec2 mark = floor(data) - size;
	float seam = fract(data.x) * 8.0 / 5.0;
	float broken = fract(data.y) * 32.0;
	vec2 centre = INSTANCE_CUSTOM.xy + size * 0.5;
	half_size = size * 0.5;
	local = VERTEX * size;
	cell = centre + local;
	part = UV.x;
	float age = mod(turn - COLOR.r + 1024.0, 1024.0);
	int id = int(COLOR.g + 0.5);
	float clearance = COLOR.b;
	bool bonded = id == 310 || id == 315;
	laminate = bonded ? 1.0 : 0.0;
	bool pane = bonded || id == 35 || id == 55 || id == 71 || id == 72 || (id >= 120 && id <= 124) || id == 260;
	bool timber = id == 7 || id == 46 || (id >= 81 && id <= 94);
	bool sheet = id == 314 || id == 316 || id == 317 || id == 28 || (id >= 50 && id <= 54) || (id >= 62 && id <= 69)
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
	float delay = 0.5 + 1.5 * bay + depth * 1.75;
	float t = max(0.0, age - delay);
	float strength = smoothstep(2.0, 85.0, clearance);
	float weight = clamp(34.0 / max(size.x + size.y, 1.0), 0.52, 1.5);
	// A broad flange first folds, then tears loose. An isolated block
	// drops immediately. A second hit can release a surviving fastener
	// early without resetting the flight or moving the pivot.
	float hinge_time = (bonded ? 15.0 : pane ? 5.0 : sheet ? 18.0 : timber ? 14.0 : 10.0)
		* (0.41 + 0.72 * seam) * (0.89 + 0.26 * bay);
	float hold = fixed_edge ? min(hinge_time, max(0.0, broken - delay)) : 0.0;
	float folded = min(t, hold);
	float flight = t - folded;
	tension = fixed_edge ? 1.0 - smoothstep(0.0, 6.0, flight) : 0.0;
	opening = smoothstep(0.0, 5.0 + 0.55 * hold, t);
	float acceleration = handed * weight * (0.024 + 0.016 * grain) * (sheet ? 1.58 : 1.0) / hinge_time;
	float spin = fixed_edge ? folded * acceleration : handed * weight * (0.002 + grain * 0.011);
	float swing = 0.5 * acceleration * folded * folded;
	vec2 arm = mat2(vec2(cos(swing),sin(swing)),vec2(-sin(swing),cos(swing))) * pivot;
	vec2 hinge = pivot - arm;
	vec2 velocity = vec2(arm.y, -arm.x) * spin;
	velocity.x = clamp(velocity.x * 0.48 + (bay - 0.5) * 0.14 + (grain - 0.5) * 0.11, -0.19, 0.19);
	// Thin skins catch air. Solve the very same resisted trajectory used
	// below for its contact turn, including any downward release velocity.
	// Neighbouring pieces that leave together no longer land in a ruler line.
	float drag = (sheet ? 0.0029 : timber ? 0.0018 : pane ? 0.0011 : 0.00045)
		* (0.42 + 0.86 * grain) * (1.12 - 0.31 * weight);
	float distance_left = max(0.0, clearance - hinge.y);
	float a = FALL + 2.0 * velocity.y * drag;
	float b = velocity.y - distance_left * drag;
	float contact = (sqrt(b * b + 2.0 * a * distance_left) - b) / a;
	float air = min(flight, contact);
	float after = max(0.0, flight - contact);
	float hit_angle = swing + spin * (air / (1.0 + 0.006 * air));
	// Once released, small free chips keep the yaw imparted by the tear.
	if (!fixed_edge) hit_angle += handed * (0.003 + grain * 0.007) * air * weight;
	float roll = smoothstep(0.0, pane ? 8.0 : 17.0, after);
	float rest = round(hit_angle / (PI * 0.5)) * (PI * 0.5) + handed * (0.07 + grain * 0.27);
	float bounce = strength * sin(clamp(after / (pane ? 6.0 : 13.0), 0.0, 1.0) * PI);
	pitch = mix(hit_angle,rest,roll) + handed * 0.12 * bounce;
	vec2 drift = hinge + velocity * air + vec2(0.0, 0.5 * FALL * air * air / (1.0 + drag * air));
	drift.x += velocity.x * 5.0 * roll;
	mat2 rot = mat2(vec2(cos(pitch), sin(pitch)), vec2(-sin(pitch), cos(pitch)));
	// Two planes of the painted face turn away from the viewer by different
	// amounts. Foreshortening and light come from those same angles. A
	// brittle pane or a block turns in one piece, without the centre fold.
	vec2 across = fixed_edge ? (mark.y == 1.0 ? vec2(0.0,1.0) : vec2(1.0,0.0)) :
		(size.x > size.y ? vec2(0.0,1.0) : vec2(1.0,0.0));
	across = normalize(across + (grain - 0.5) * 0.62 * across.yx);
	float tumble = swing * 1.74 + handed * (0.013 + 0.022 * grain) * weight * air;
	float bank = sin(tumble) * (sheet ? 1.13 : pane ? 0.92 : timber ? 0.75 : 0.57);
	float fold = sheet ? handed * (0.16 + grain * 0.34) * opening : 0.0;
	collapse = smoothstep(1.0, pane ? 12.0 : 21.0, after);
	bank = mix(bank, handed * (sheet ? 0.77 : 0.43),collapse);
	fold *= 1.0 + 0.58 * collapse;
	vec2 angles = clamp(vec2(bank) + vec2(-fold,fold),vec2(-1.29),vec2(1.29));
	vec2 widths = cos(angles) - vec2(1.0);
	crease = dot(local,across);
	float bolt = dot(pivot,across) * (1.0 - smoothstep(0.0,15.0,flight));
	vec2 warped = local + across * (compression(crease,widths) - compression(bolt,widths));
	float key = dot(rot * across,vec2(-0.42,-0.78));
	wing = cos(angles) * 0.39 + key * sin(angles) * 0.49 + vec2(0.61);
	tilt = bank;

	// Measure the lowest projected corner on this side of the fold.
	// Let the plate buckle onto the bearing line instead of wiping out
	// its finish at impact. Only a surviving rear ledge keeps the trace.
	vec2 down = vec2(sin(pitch),cos(pitch));
	vec2 far_corner = sign(down) * half_size;
	float reach = dot(far_corner,down) + dot(across,down) *
		(compression(dot(far_corner,across),widths) - compression(bolt,widths));
	float ledge = clearance + half_size.y;
	float land = smoothstep(-6.0,0.0,flight-contact);
	drift.y = mix(min(drift.y,ledge-reach),ledge-reach,land) - bounce * (pane ? 0.7 : timber ? 2.2 : 1.4);
	vec2 moved = drift + rot * warped;
	float compact = bonded ? 0.70 : pane ? 0.30 : sheet ? 0.56 : timber ? 0.68 : 0.73;
	moved.y = min(ledge,mix(moved.y,ledge - (ledge-moved.y)*compact,collapse));
	// The back skin gives the cut a real projected thickness. It uses
	// bare stock while the front keeps the authored picture.
	if (part < -0.5) {
		float gauge = bonded ? 1.48 : pane ? 0.65 : sheet ? 1.55 : timber ? 2.25 : 2.7;
		moved += (rot*across*sin(bank) + vec2(0.22,0.45)) * gauge * opening;
		moved.y = min(moved.y,ledge);
	}
	VERTEX = centre + moved;
	play_pixel = VERTEX + play_shift;
	altitude = ledge - moved.y;
	resting_uv = vec2(centre.x + drift.x,centre.y + ledge + 0.5) / extent;
	float remnant = centre.y + ledge < extent.y ? 1.0 - smoothstep(129.0,228.0,after) : 0.0;
	shown = COLOR.a * (1.0 - smoothstep(337.0, 369.0, age));
	if (part < 0.5) shown *= max(1.0 - collapse,remnant);
	fleck = edge;
	if (part > 0.5) {
		// A short skid of sparks on metal, a few angular splinters on
		// glass or wood. Dust disperses sooner on the more distant plane.
		float seed = fract(grain * 41.0 + part * 0.383);
		float life = 9.0 + seed * 11.0;
		float f = after / life;
		float speed = (seed - 0.5) * (sheet ? 2.4 : 1.6);
		vec2 ground = vec2(sin(hit_angle),cos(hit_angle));
		vec2 corner = sign(ground) * half_size;
		float foot = dot(vec2(ground.y,-ground.x),corner);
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
		if (owned_sections && any(lessThan(texture(owners,uv).rb,vec2(1.0)))) discard;
		vec4 c = texture(whole, uv);
		// Retained jambs and ragged lips stay on the wall. Never perforate a
		// panel's interior, including a thin wire running through the middle.
		vec2 retained = texture(attached, uv).rb;
		if (c.a <= 0.0 || retained.x > 0.0 || retained.y > 0.0) discard;
		vec2 q = floor(local) + vec2(0.5);
		vec2 rim = half_size - abs(q);
		float grit = noise(floor(point * 0.5));
		float span = min(half_size.x, half_size.y);
		float split = profile == 1.0 ? span * (0.33 + grain * 0.61) * (1.0 - 0.72 * laminate) :
			profile == 3.0 ? span * (0.08 + grain * 0.36) : 1.4 + grit * 2.7;
		float cut = rim.x + rim.y - split * opening;
		vec2 side = rim;
		// A sheet tears across a seam rather than losing four equal
		// corners. Protect narrow strips and let the metal split lengthwise.
		if (profile == 3.0 && span > 4.0) {
			float tear_x = fract(grain * 31.0) - 0.5;
			float distance_to_tear = abs(q.x - tear_x * half_size.x + (grain-0.5) * rim.y);
			float notch = max(0.0,1.0 - distance_to_tear / (1.7 + 0.13 * span));
			float pull = smoothstep(0.0,1.0,opening - 0.27*tension);
			side.y -= pull * (min(9.0,span*0.82) * notch + grit*1.3) * step(0.0,q.y);
		}
		if (profile == 0.0) side -= vec2(grit * 1.7, noise(point.yx) * 1.5) * opening;
		if (profile == 2.0) side.x -= noise(vec2(point.y, grain)) * 3.0 * opening;
		// Sheared lips on sheet and oblique breaks in panes. The opposite
		// edge stays square, as on an intact factory seam.
		if ((profile == 1.0 || profile == 3.0) && q.x * (grain - 0.5) > 0.0) {
			float slope = 0.5 + q.y / (2.0 * half_size.y);
			side.x -= opening * (profile == 1.0 ? 0.88 - 0.59 * laminate : 0.43) * span * slope;
		}
		float bevel = min(cut, min(side.x,side.y));
		if (bevel < 0.0) discard;
		if (collapse > 0.0) {
			// No phantom line on the screen if the shelf is cut later.
			// Recheck beneath the translated centre, not just one corner
			// of a leaning plate. Preserve its silhouette and painted face.
			vec2 shelf = texture(attached,resting_uv).rb;
			if (shelf.x + shelf.y <= 0.0) coverage *= 1.0 - collapse;
			if ((profile == 1.0 && laminate < 0.5) || profile == 0.0) {
				float chipped = altitude - (profile == 1.0 ? 1.5 : 3.0) - 5.0 * grit;
				coverage *= 1.0 - smoothstep(0.28,1.0,collapse) * smoothstep(0.0,4.0,chipped);
			}
			if (coverage <= 0.0) discard;
		}
		vec2 normal = side.x < side.y ? vec2(sign(q.x), 0.0) : vec2(0.0,sign(q.y));
		float key = dot(normal, vec2(-0.42*cos(pitch)-0.78*sin(pitch), 0.42*sin(pitch)-0.78*cos(pitch)));
		vec3 colour = c.rgb / c.a;
		float lit = mix(wing.x,wing.y,smoothstep(-0.85,0.85,crease));
		colour *= mix(1.0,lit * (0.92 - 0.18 * depth),opening);
		if (profile == 3.0) {
			// A narrow rolling reflection at the bend, never a white
			// rectangle around a panel with an intact factory edge.
			float ridge = max(0.0,1.0 - abs(crease)*0.82) * abs(wing.x - wing.y);
			colour += edge * opening * (ridge*0.18 + max(0.0,lit-1.12)*0.29);
		}
		// The interlayer catches splinters. Fractures radiate from the
		// loose corner and travel with the coating, including at rest.
		if (laminate > 0.5 && part > -0.5) {
			vec2 crack = q - half_size * vec2(grain - 0.5, 0.53);
			float run = abs(crack.x) + 0.65 * grit;
			float line = min(abs(crack.y + 0.47 * run), abs(crack.y + 1.72 * run));
			float split_light = max(0.0,1.0 - line) * (0.26 + 0.18 * grit);
			colour += edge * split_light * max(opening*0.42, collapse);
		}
		if (part < -0.5 || bevel < 1.05) {
			// Even mixed panels expose the underlying material of this
			// exact cell. The flight's dominant ID only steers its motion.
			vec2 bytes = round(texture(unbroken,uv).rb * 255.0);
			float id = dot(bytes,vec2(1.0,256.0));
			vec3 base = texture(stock,vec2(grit,(id+0.5)/float(textureSize(stock,0).y))).rgb;
			if (part < -0.5) {
				colour = base * (0.39 + 0.22 * abs(tilt));
			} else {
				vec3 face = base * (0.55 + 0.57 * max(0.0,key));
				float glint = profile == 1.0 ? 0.53 : profile == 3.0 ? 0.27 : 0.14;
				face += edge * glint * max(0.0,key + 0.14*tension);
				// The exposed rib follows the same pitch as a spalled
				// reinforced cell. Only the cut end of a cable is copper.
				if (id == 311.0 && (mod(floor(point.x),5.0)==0.0 || mod(floor(point.y),6.0)==0.0))
					face = vec3(0.44,0.30,0.21) * (0.75 + 0.35*key);
				if (id == 314.0 || id == 317.0) face = vec3(0.79,0.37,0.14) * (0.84 + 0.26*key);
				colour = mix(colour,face,opening);
			}
		}
		// Project the *moving silhouette*, including the pierced beam,
		// across these faces. This is farther than the short contact edge
		// drawn by the body itself. The layers never become colliders.
		if (shadows) {
			vec2 away = vec2(0.45,0.88)*(5.6 + depth*4.1 + 1.3*abs(tilt));
			float shade = texture(caster,(play_pixel-away*0.63)/extent).a * 0.45
				+ texture(caster,(play_pixel-away)/extent).a * 0.35
				+ texture(caster,(play_pixel-away*1.27)/extent).a * 0.20;
			colour *= vec3(1.0) - vec3(0.63,0.55,0.46)*shade;
		}
		colour = mix(colour, vec3(0.055, 0.105, 0.15), haze);
		COLOR = vec4(colour, 1.0) * c.a * coverage;
	}
}
