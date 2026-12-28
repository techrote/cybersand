shader_type texture_blit;
render_mode blend_disabled;

// Each material permanently samples its own independent one-layer array.
// Required ordinary source0 remains a separate owned dummy at unit0.
uniform sampler2DArray staging_array : filter_nearest, repeat_disable;

void blit() {
	// Direct highp vec4 parameters carry exact bounded integer coordinates.
	ivec2 local_pixel = ivec2(floor(UV * MODULATE.zw));
	ivec2 source_pixel = ivec2(MODULATE.xy) + local_pixel;
	// Missing channels on R8/RG8 read as zero and opaque. On RGBA8
	// keep the high material byte and the explicit empty-cell alpha.
	COLOR0 = texelFetch(staging_array, ivec3(source_pixel, 0), 0);
}
