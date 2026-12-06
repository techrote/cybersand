shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float glow_strength : hint_range(0.0, 2.0, 0.05) = 0.62;
// The source stays on a world-aligned coarse grid, with guards covering the
// halo footprint and the fractional camera. Reproject only when compositing
// at display resolution, keeping the emission pass small.
// Defaults preserve standalone captures that supply an exact view texture.
uniform vec2 source_uv_offset = vec2(0.0);
uniform vec2 source_uv_scale = vec2(1.0);
uniform bool ambient_sources_absent = false;
uniform sampler2D material_program_lut : filter_nearest, repeat_disable;
// The original half-texel stencil is bilinear between these world-grid knots.
// Store the complete stencil, including its hot core, before final reprojection.
uniform bool glow_cache_enabled = false;
uniform bool glow_cache_write_enabled = false;
uniform sampler2D glow_cache_texture : filter_linear, repeat_disable;
// A two-by-two 0/1 ramp observes this driver's actual bilinear fraction. Reusing
// a twice-finer hardware-filtered field otherwise quantizes the fraction a
// second time, which need not match the original thirteen source samples.
uniform sampler2D glow_filter_phase_texture : filter_linear, repeat_enable;
uniform vec2 glow_cache_size_px = vec2(1.0);
varying flat float zero_source;

bool zero_emission_endpoints(int material_id) {
	return all(equal(texelFetch(material_program_lut, ivec2(2, material_id), 0).zw, vec2(0.0)));
}

void vertex() {
	// A certified four-ID source still uses the live appearance program.
	// Test both emission endpoints on the quad, including in-place LUT edits.
	zero_source = float(ambient_sources_absent && zero_emission_endpoints(0)
		&& zero_emission_endpoints(2) && zero_emission_endpoints(3) && zero_emission_endpoints(58));
}

void fragment() {
	if (glow_cache_enabled && !glow_cache_write_enabled) {
		vec2 source_uv = source_uv_offset + UV * source_uv_scale;
		vec2 source_texel = source_uv / TEXTURE_PIXEL_SIZE;
		vec2 source_floor = floor(source_texel - vec2(0.5));
		vec2 saw = textureLod(glow_filter_phase_texture, source_texel * 0.5, 0.0).rg;
		vec2 fraction = mix(saw, vec2(1.0) - saw, mod(source_floor, vec2(2.0)));
		vec2 knot = (source_floor + fraction + vec2(0.5)) * 2.0 + vec2(9.0);
		ivec2 lower = ivec2(floor(knot));
		ivec2 limit = ivec2(glow_cache_size_px) - ivec2(1);
		vec2 weight = fract(knot);
		vec3 a = texelFetch(glow_cache_texture, clamp(lower, ivec2(0), limit), 0).rgb;
		vec3 b = texelFetch(glow_cache_texture, clamp(lower + ivec2(1, 0), ivec2(0), limit), 0).rgb;
		vec3 c = texelFetch(glow_cache_texture, clamp(lower + ivec2(0, 1), ivec2(0), limit), 0).rgb;
		vec3 d = texelFetch(glow_cache_texture, clamp(lower + ivec2(1, 1), ivec2(0), limit), 0).rgb;
		COLOR = vec4(mix(mix(a, b, weight.x), mix(c, d, weight.x), weight.y), 1.0);
	} else if (zero_source > 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 source_uv = source_uv_offset + UV * source_uv_scale;
		if (glow_cache_write_enabled) {
			// Nine half-texel guards include every clamp transition of the
			// original four-texel halo. Beyond them every source read is clamped.
			source_uv = (floor(UV * glow_cache_size_px) - vec2(9.0))
				/ (glow_cache_size_px - vec2(19.0));
		}
		vec2 near_offset = TEXTURE_PIXEL_SIZE * 1.5;
		vec2 far_offset = TEXTURE_PIXEL_SIZE * 4.0;
		vec3 centre = texture(TEXTURE, source_uv).rgb;
		vec3 glow = centre * 0.30;
		glow += texture(TEXTURE, source_uv + vec2(near_offset.x, 0.0)).rgb * 0.08;
		glow += texture(TEXTURE, source_uv - vec2(near_offset.x, 0.0)).rgb * 0.08;
		glow += texture(TEXTURE, source_uv + vec2(0.0, near_offset.y)).rgb * 0.08;
		glow += texture(TEXTURE, source_uv - vec2(0.0, near_offset.y)).rgb * 0.08;
		glow += texture(TEXTURE, source_uv + near_offset).rgb * 0.05;
		glow += texture(TEXTURE, source_uv - near_offset).rgb * 0.05;
		glow += texture(TEXTURE, source_uv + vec2(near_offset.x, -near_offset.y)).rgb * 0.05;
		glow += texture(TEXTURE, source_uv + vec2(-near_offset.x, near_offset.y)).rgb * 0.05;
		glow += texture(TEXTURE, source_uv + vec2(far_offset.x, 0.0)).rgb * 0.045;
		glow += texture(TEXTURE, source_uv - vec2(far_offset.x, 0.0)).rgb * 0.045;
		glow += texture(TEXTURE, source_uv + vec2(0.0, far_offset.y)).rgb * 0.045;
		glow += texture(TEXTURE, source_uv - vec2(0.0, far_offset.y)).rgb * 0.045;
		// Retain a compact hot core while the dual-radius samples create the halo.
		COLOR = vec4((glow + centre * 0.18) * glow_strength, 1.0);
	}
}
