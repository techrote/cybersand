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
	if (current.r>0.001 || current.g>0.001 || (snapshot_blend<0.999 && (previous.r>0.001 || previous.g>0.001))) discard;
	float depth = clamp(p.y/world_size_px.y,0.0,1.0);
	vec3 zenith = vec3(0.035,0.075,0.145);
	vec3 horizon = vec3(0.23,0.39,0.47);
	vec3 colour = mix(zenith,horizon,smoothstep(0.0,0.95,depth));
	float glow = exp(-pow((p.y/world_size_px.y-0.74)*4.0,2.0));
	colour += vec3(0.055,0.035,0.008)*glow;
	// A restrained fixed sun halo is scenery, independent of weather physics.
	vec2 sun = (p-vec2(world_size_px.x*0.76,world_size_px.y*0.18))/world_size_px.y;
	colour += vec3(0.12,0.09,0.035)*exp(-dot(sun,sun)*28.0);
	COLOR=vec4(colour,1.0);
}
