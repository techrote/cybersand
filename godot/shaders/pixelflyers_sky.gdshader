shader_type canvas_item;
render_mode unshaded;

// Presentation only: the existing published material history masks every
// occupied cell. Absolute world coordinates keep camera/zoom transitions stable.
uniform sampler2D current_world_texture : filter_nearest, repeat_disable;
uniform sampler2D previous_world_texture : filter_nearest, repeat_disable;
uniform vec2 world_size_px = vec2(512.0);
uniform vec2 view_size_px = vec2(480.0,270.0);
uniform vec2 camera_origin_px = vec2(0.0);
uniform bool native_pixel_mapping_enabled = false;
uniform vec2 content_screen_origin = vec2(0.0);
uniform vec2 content_screen_size = vec2(1.0);
uniform vec2 world_zero_screen = vec2(0.0);
uniform vec2 world_units_per_screen_pixel = vec2(1.0);
uniform float snapshot_blend = 1.0;

// Low-flow Water (2026-12-16). The world shader projects a partially filled
// stored Water cell to Empty on part of its pixels, and Empty is opaque
// near-black there. Masking by stored identity alone therefore showed black
// where a little Water crossed the sky. With projection-aware masking the sky
// follows the world shader's exact displayed Water coverage (copied below and
// guarded against drift by tests/pixelflyers/test_sky_water_projection.gd);
// the last partially filled quarter sample can fade by its fill fraction.
// false restores the original stored-identity mask exactly.
uniform bool water_projection_mask = false;
uniform bool water_partial_fade = false;
// Mirrors of the world shader's live projection inputs.
uniform float condition_projection_enabled = 0.0;
uniform float water_presentation_mode = 0.0;

// --- Verbatim copies from material_palette.gdshader (drift-checked) ---------
float cheap_hash(vec2 value) {
	// Arithmetic-only render hash: cheaper than the previous transcendental
	// hash and stable for a fixed world coordinate/material on one GPU.
	vec3 parts = fract(value.xyx * 0.1031);
	parts += dot(parts, parts.yzx + vec3(33.33));
	return fract((parts.x + parts.y) * parts.z);
}

float stable_coverage_hash(vec2 pixel) {
	return cheap_hash(pixel + vec2(41.31, 17.17));
}

int water_coverage_samples(int condition_byte) {
	if (condition_byte <= 0) return 0;
	return min(4, (condition_byte * 4 + 254) / 255);
}

int water_coverage_mask(int samples) {
	if (samples <= 0) return 0;
	if (samples == 1) return 1;
	if (samples == 2) return 3;
	if (samples == 3) return 7;
	return 15;
}

int water_subcell_index(int x, int y) {
	if (y == 0) return x == 1 ? 3 : 2;
	return x == 1 ? 1 : 0;
}

int water_add_ordered_sample(int mask, int sample_count, int rank, int subcell) {
	if (rank >= sample_count) return mask;
	if (subcell == 0) return mask + 1;
	if (subcell == 1) return mask + 2;
	if (subcell == 2) return mask + 4;
	return mask + 8;
}

bool water_mask_contains(int mask, int subcell) {
	if (subcell == 0) return mask % 2 == 1;
	if (subcell == 1) return (mask / 2) % 2 == 1;
	if (subcell == 2) return (mask / 4) % 2 == 1;
	return (mask / 8) % 2 == 1;
}
// --- End verbatim copies ----------------------------------------------------

// Same decode as material_palette sampled_water_condition_byte (no reuse path).
int sky_water_byte(vec2 pixel, bool previous_snapshot) {
	vec2 clamped_pixel = clamp(floor(pixel), vec2(0.0), world_size_px - vec2(1.0));
	vec2 world_uv = (clamped_pixel + vec2(0.5)) / world_size_px;
	vec2 cell_sample = previous_snapshot
		? textureLod(previous_world_texture, world_uv, 0.0).rg
		: textureLod(current_world_texture, world_uv, 0.0).rg;
	if (int(floor(cell_sample.r * 255.0 + 0.5)) != 3) return 0;
	return int(floor(cell_sample.g * 255.0 + 0.5));
}

// Same ordering as material_palette water_oriented_mask, for any sample count.
int sky_oriented_mask(int samples, vec2 world_pixel, bool previous_snapshot) {
	if (samples <= 0) return 0;
	if (samples >= 4) return 15;
	int gradient_x = sky_water_byte(world_pixel + vec2(1.0, 0.0), previous_snapshot)
		- sky_water_byte(world_pixel + vec2(-1.0, 0.0), previous_snapshot);
	int gradient_y = sky_water_byte(world_pixel + vec2(0.0, 1.0), previous_snapshot)
		- sky_water_byte(world_pixel + vec2(0.0, -1.0), previous_snapshot);
	int magnitude_x = abs(gradient_x);
	int magnitude_y = abs(gradient_y);
	int magnitude = max(magnitude_x, magnitude_y);
	if (magnitude <= 2 || abs(magnitude_x - magnitude_y) < 1) return water_coverage_mask(samples);
	int fuller_x = gradient_x > 0 ? 1 : 0;
	int fuller_y = gradient_y > 0 ? 1 : 0;
	int first; int second; int third; int fourth;
	if (min(magnitude_x, magnitude_y) > 2) {
		first = water_subcell_index(fuller_x, fuller_y);
		if (magnitude_x > magnitude_y) {
			second = water_subcell_index(fuller_x, 1 - fuller_y);
			third = water_subcell_index(1 - fuller_x, fuller_y);
		} else {
			second = water_subcell_index(1 - fuller_x, fuller_y);
			third = water_subcell_index(fuller_x, 1 - fuller_y);
		}
		fourth = water_subcell_index(1 - fuller_x, 1 - fuller_y);
	} else {
		bool odd_cell = int(mod(abs(world_pixel.x + world_pixel.y), 2.0)) == 1;
		if (magnitude_x > magnitude_y) {
			int full_bottom = water_subcell_index(fuller_x, 1);
			int full_top = water_subcell_index(fuller_x, 0);
			int empty_bottom = water_subcell_index(1 - fuller_x, 1);
			int empty_top = water_subcell_index(1 - fuller_x, 0);
			first = odd_cell ? full_top : full_bottom;
			second = odd_cell ? full_bottom : full_top;
			third = odd_cell ? empty_top : empty_bottom;
			fourth = odd_cell ? empty_bottom : empty_top;
		} else {
			int full_left = water_subcell_index(0, fuller_y);
			int full_right = water_subcell_index(1, fuller_y);
			int empty_left = water_subcell_index(0, 1 - fuller_y);
			int empty_right = water_subcell_index(1, 1 - fuller_y);
			first = odd_cell ? full_right : full_left;
			second = odd_cell ? full_left : full_right;
			third = odd_cell ? empty_right : empty_left;
			fourth = odd_cell ? empty_left : empty_right;
		}
	}
	int mask = 0;
	mask = water_add_ordered_sample(mask, samples, 0, first);
	mask = water_add_ordered_sample(mask, samples, 1, second);
	mask = water_add_ordered_sample(mask, samples, 2, third);
	return water_add_ordered_sample(mask, samples, 3, fourth);
}

// Sky visibility for one publication: 1 = the world shows Empty here, 0 = it
// shows Water, -1 = a non-Water material (keeps the original mask).
float sky_visibility(vec4 cell_sample, vec2 cell, vec2 cell_fraction, bool previous_snapshot) {
	if (cell_sample.r <= 0.001 && cell_sample.g <= 0.001) return 1.0;
	int id = int(floor(cell_sample.r * 255.0 + 0.5));
	if (id != 3) return -1.0;
	if (condition_projection_enabled <= 0.5) return 0.0;
	if (water_presentation_mode < 0.5) return stable_coverage_hash(cell) >= cell_sample.g ? 1.0 : 0.0;
	int condition_byte = int(floor(cell_sample.g * 255.0 + 0.5));
	if (condition_byte == 255) return 0.0;
	int samples = water_coverage_samples(condition_byte);
	int mask = water_coverage_mask(samples);
	int previous_mask = water_coverage_mask(samples - 1);
	if (water_presentation_mode >= 1.5) {
		mask = sky_oriented_mask(samples, cell, previous_snapshot);
		previous_mask = water_partial_fade ? sky_oriented_mask(samples - 1, cell, previous_snapshot) : 0;
	}
	int subcell = water_subcell_index(cell_fraction.x >= 0.5 ? 1 : 0, cell_fraction.y >= 0.5 ? 1 : 0);
	if (!water_mask_contains(mask, subcell)) return 1.0;
	if (water_partial_fade && !water_mask_contains(previous_mask, subcell)) {
		// Last, partially filled quarter: its visible area equals its fill.
		float fill = clamp(float(condition_byte) * 4.0 / 255.0 - float(samples - 1), 0.0, 1.0);
		return 1.0 - fill;
	}
	return 0.0;
}

void fragment() {
	vec2 p = camera_origin_px + UV * view_size_px;
	if (native_pixel_mapping_enabled) {
		vec2 sample_position = floor(content_screen_origin + UV * content_screen_size) + vec2(0.5);
		p = (sample_position-world_zero_screen)*world_units_per_screen_pixel;
	}
	vec2 cell = floor(p);
	vec2 sample_uv = (cell+vec2(0.5))/world_size_px;
	vec4 current = texture(current_world_texture,sample_uv);
	vec4 previous = texture(previous_world_texture,sample_uv);
	float sky_alpha = 1.0;
	if (!water_projection_mask) {
		if (current.r>0.001 || current.g>0.001 || (snapshot_blend<0.999 && (previous.r>0.001 || previous.g>0.001))) discard;
	} else {
		vec2 cell_fraction = fract(p);
		float current_sky = sky_visibility(current, cell, cell_fraction, false);
		float previous_sky = snapshot_blend < 0.999 ? sky_visibility(previous, cell, cell_fraction, true) : current_sky;
		// Any non-Water material keeps the original occupied-cell mask.
		if (current_sky < 0.0 || previous_sky < 0.0) discard;
		// The world crossfades displayed Water and Empty by snapshot_blend.
		sky_alpha = snapshot_blend < 0.999 ? mix(previous_sky, current_sky, snapshot_blend) : current_sky;
		if (sky_alpha <= 0.0) discard;
	}
	float depth = clamp(p.y/world_size_px.y,0.0,1.0);
	vec3 zenith = vec3(0.035,0.075,0.145);
	vec3 horizon = vec3(0.23,0.39,0.47);
	vec3 colour = mix(zenith,horizon,smoothstep(0.0,0.95,depth));
	float glow = exp(-pow((p.y/world_size_px.y-0.74)*4.0,2.0));
	colour += vec3(0.055,0.035,0.008)*glow;
	// A restrained fixed sun halo is scenery, independent of weather physics.
	vec2 sun = (p-vec2(world_size_px.x*0.76,world_size_px.y*0.18))/world_size_px.y;
	colour += vec3(0.12,0.09,0.035)*exp(-dot(sun,sun)*28.0);
	COLOR=vec4(colour,sky_alpha);
}
