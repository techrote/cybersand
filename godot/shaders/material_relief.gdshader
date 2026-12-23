shader_type canvas_item;
render_mode unshaded;
// Final step of the opt-in relief: takes the finished picture and lights it with the GPU cues.
// It never invents a colour or moves an edge. Empty, grain, liquid and flame keep slope zero.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D cue : filter_nearest, repeat_disable;
uniform sampler2D lit : filter_nearest, repeat_disable;
uniform sampler2D way : filter_nearest, repeat_disable;
uniform vec4 view_rect_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 camera = vec2(0.0);
uniform vec2 view_cells = vec2(480.0, 270.0);
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
uniform float relief = 1.0;
uniform float light = 1.0;
void fragment() {
	vec2 uv = (UV - view_rect_uv.xy) / view_rect_uv.zw;
	vec3 seen = texture(picture, SCREEN_UV).rgb;
	COLOR = vec4(seen, 1.0);
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		ivec2 at = ivec2(floor(camera + uv * view_cells) - window_origin);
		if (at.x >= 0 && at.y >= 0 && at.x < int(window_size.x) && at.y < int(window_size.y)) {
			vec4 c = texelFetch(cue, at, 0);
			vec3 normal = normalize(vec3(-c.xy * relief, 1.0));
			vec3 result = seen;
			// A fixed high key from the upper left gives form; it is balanced so a flat face keeps its colour.
			if (relief > 0.0 && c.w > 0.5) result *= 1.0 + clamp(dot(normal.xy, vec2(-0.42, -0.78)), -0.55, 0.65) * 0.62 * relief;
			if (light > 0.0) {
				vec3 arriving = texelFetch(lit, at, 0).rgb, direction = texelFetch(way, at, 0).xyz;
				float facing = c.w > 0.5 ? max(dot(normal, direction), 0.0) * 1.25 : 0.72;
				float polish = c.w > 0.5 ? pow(max(dot(normal, normalize(direction + vec3(0.0, 0.0, 1.0))), 0.0), 26.0) * c.z : 0.0;
				result += (seen * 2.1 + vec3(0.018)) * arriving * facing * light + arriving * polish * 0.16 * light;
			}
			COLOR.rgb = result;
		}
	}
}
