shader_type canvas_item;
render_mode unshaded;
// Over the lit World, under every actor and label. See picture_finish.gd.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D beam : filter_linear, repeat_disable;
uniform sampler2D cue : filter_nearest, repeat_disable;
uniform sampler2D sheen : filter_nearest, repeat_disable;     // on a liquid: 1 and the open height over it, cells below its top, stirred, falling
uniform sampler2D film : filter_nearest, repeat_disable;      // a: how much water lies here
uniform sampler2D lean_b : filter_nearest, repeat_disable;    // a: how polished a solid is
uniform sampler2D way : filter_nearest, repeat_disable;       // a: stock ID
uniform sampler2D shading : filter_nearest, repeat_disable;
uniform float reflect_ = 0.0;                // what water and wet or polished floors show of the lit picture above them
uniform vec4 view_rect_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 camera = vec2(0.0);
uniform vec2 view_cells = vec2(480.0, 270.0);
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
uniform bool native_pixel_mapping_enabled = false;
uniform vec2 content_screen_origin = vec2(0.0);
uniform vec2 content_screen_size = vec2(1.0);
uniform vec2 world_zero_screen = vec2(0.0);
uniform vec2 world_units_per_screen_pixel = vec2(1.0);
uniform float clock = 0.0;
uniform float water = 1.0;                   // the same for water alone
uniform float bloom = 0.0;
uniform float glow_from = 0.42;              // how bright something has to be before it spills any light
uniform float haze = 0.0;
uniform float shafts = 0.0;
uniform float dusk = 1.0;                    // 0 when there is no daylight left for mist to hold
uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float colour = 1.0;
uniform int levels = 4;
float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + vec3(33.33)); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y); }
// The lit picture, high cells above the surface this pixel lies under. Past the top of the screen there is only its broad glow.
vec3 above(vec2 uv, vec2 by, float lod) {
	vec2 q = uv + by; float gone = clamp(-q.y * 9.0, 0.0, 1.0); vec3 near_ = textureLod(picture, clamp(q, vec2(0.002), vec2(0.998)), lod).rgb;
	return gone > 0.0 ? mix(near_, textureLod(picture, vec2(clamp(q.x, 0.05, 0.95), 0.12), 6.0).rgb * 0.5, gone) : near_;
}
void fragment() {
	vec2 uv = (UV - view_rect_uv.xy) / view_rect_uv.zw;
	vec3 c = textureLod(picture, SCREEN_UV, 0.0).rgb;
	if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
		vec2 point = camera + uv * view_cells;
		if (native_pixel_mapping_enabled) point = (floor(content_screen_origin + uv * content_screen_size) + vec2(0.5) - world_zero_screen) * world_units_per_screen_pixel;
		vec2 at = point - window_origin; float kind = texelFetch(cue, ivec2(at), 0).w; bool open = kind < 0.4 || (kind > 0.6 && kind < 0.8);
		vec4 air = texelFetch(beam, ivec2(at), 0);
		if (reflect_ > 0.0 && kind > 0.4) {
			vec4 stay = texelFetch(sheen, ivec2(at), 0); vec2 cell = floor(point), one = SCREEN_PIXEL_SIZE / world_units_per_screen_pixel; bool pool = kind < 0.6;
			float down = pool ? texelFetch(cue, ivec2(at), 0).z : stay.g;
			if (pool && down > 0.5) {
				// A pool is seen from a little above: what stands over it lies in it upside down, pressed together more the deeper one
				// looks, and never past whatever hangs over the water. Ripples break it up; where it is stirred hardly anything is left.
				int id = int(abs(texelFetch(way, ivec2(at), 0).a)); vec4 tint = texelFetch(shading, ivec2(id, 3), 0), own = texelFetch(shading, ivec2(id, 4), 0);
				float high = down * (1.0 + 0.085 * down), stir = stay.b, room = max(stay.r - 1.0, 0.0); high = min(high, max(room - 1.0, 0.5));
				float sway = (sin(cell.y * 1.9 + cell.x * 0.07 + clock * 2.1) + sin(cell.y * 0.83 - cell.x * 0.13 - clock * 1.4)) * (0.35 + 0.055 * high) * (0.7 + 3.0 * stir);
				vec3 seen = above(SCREEN_UV, vec2(floor(sway + 0.5), -(down + high - 0.5)) * one, clamp(0.3 + 0.035 * high + 3.0 * stir, 0.0, 5.0));
				float grazing = mix(0.92, 0.38, smoothstep(0.5, 27.0, down)), crest = 0.62 + 0.38 * sin(cell.y * 2.3 + sin(cell.x * 0.31 + clock * 1.3) * 2.0 - clock * 2.4);
				float share = clamp(reflect_ * water * own.y * grazing * (1.0 - 0.65 * stir) * (1.0 - clamp(stay.a, 0.0, 1.0)) * mix(1.0, crest, 0.45) * (1.0 - smoothstep(25.0, 31.0, down)), 0.0, 0.92);
				c = mix(c, seen * mix(vec3(0.92, 0.97, 1.0), tint.rgb, 0.35), share);
			} else if (!pool && down > 0.5 && down < 26.0) {
				// The front of a floor, just under its edge, shows what stands on it: clear where it is wet, a breath where it is polished.
				float wet = texelFetch(film, ivec2(at), 0).a, shine = max(min(wet, 1.0), texelFetch(lean_b, ivec2(at), 0).a * 0.55);
				if (shine > 0.03) {
					float high = (down - 0.5) * (1.5 + 0.13 * down), sway = (noise(vec2(cell.x * 0.35, cell.y * 0.9)) - 0.5) * (1.0 + 0.22 * down);
					vec3 seen = above(SCREEN_UV, vec2(floor(sway + 0.5), -(down + high - 0.5)) * one, clamp(0.8 + 0.11 * down + 1.5 * (1.0 - shine), 0.0, 4.0));
					c += seen * clamp(shine * reflect_ * 0.95 * exp(-down / (3.0 + 6.0 * wet)) * (1.0 - smoothstep(20.0, 26.0, down)), 0.0, 0.9) * (vec3(1.0) - 0.6 * clamp(c, 0.0, 1.0));
				}
			}
		}
		if (haze > 0.0 && kind < 0.05) {
			// Only what lies behind the Play layer recedes. It gathers low and drifts slowly.
			float low = smoothstep(0.0, 1.0, uv.y), drift = noise(point / vec2(210.0, 70.0) + vec2(clock * 0.02, 0.0)) * 0.6 + noise(point / vec2(90.0, 34.0) - vec2(clock * 0.035, 0.0)) * 0.4;
			vec3 mist = vec3(0.30, 0.35, 0.42) * dusk * (0.35 + 0.65 * dot(textureLod(picture, vec2(0.5), 8.0).rgb, vec3(0.33))) + air.rgb * 0.25;
			c = mix(c, mist, clamp(haze * (0.12 + 0.45 * low) * (0.55 + 0.9 * drift), 0.0, 0.85));
		}
		if (shafts > 0.0 && open) {
			// A beam shows by what hangs in it: a little dust everywhere, much more near smoke, steam and debris.
			float motes = 0.75 + 0.5 * noise(point / 13.0 + vec2(clock * 0.21, -clock * 0.13)); vec3 s = air.rgb * shafts * (0.10 * motes + 0.42 * air.a);
			c += s * (vec3(1.0) - 0.6 * clamp(c, 0.0, 1.0));
		}
		if (bloom > 0.0) {
			vec3 sum = vec3(0.0); float share = 0.0;
			for (int i = 1; i <= levels; ++i) {
				float w = 1.0 / (0.6 + float(i) * 0.5); vec2 o = SCREEN_PIXEL_SIZE * exp2(float(i)) * 0.5; vec3 s = vec3(0.0);
				for (int k = 0; k < 4; ++k) s += textureLod(picture, SCREEN_UV + vec2(k % 2 == 0 ? -o.x : o.x, k < 2 ? -o.y : o.y), float(i)).rgb;
				s *= 0.25; float top = max(s.r, max(s.g, s.b)); sum += s * smoothstep(glow_from, max(0.95, glow_from + 0.05), top) * w; share += w;
			}
			vec3 b = sum / share * bloom * 0.85; c = c + b * (vec3(1.0) - 0.75 * clamp(c, 0.0, 1.0));
		}
		c *= exposure; float grey = dot(c, vec3(0.30, 0.59, 0.11)); c = max(mix(vec3(grey), c, colour), vec3(0.0));
		if (contrast != 1.0) c = pow(c / 0.42 + vec3(1e-5), vec3(contrast)) * 0.42;
		float top = max(c.r, max(c.g, c.b)); if (top > 1.0) c = mix(c / top, vec3(1.0), clamp((top - 1.0) * 0.35, 0.0, 0.5));
	}
	COLOR = vec4(c, 1.0);
}
