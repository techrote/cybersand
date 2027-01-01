shader_type canvas_item;
render_mode unshaded;
// Final step of the opt-in relief: takes the finished picture and lights it with the GPU cues.
// It adds no outline and moves no edge: a cell is shaded, never relocated.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D cue : filter_nearest, repeat_disable;
uniform sampler2D lit : filter_nearest, repeat_disable;
uniform sampler2D way : filter_nearest, repeat_disable;
uniform sampler2D wall : filter_nearest, repeat_disable;
uniform sampler2D skin : filter_nearest, repeat_disable;
uniform sampler2D wall_skin : filter_nearest, repeat_disable;
uniform sampler2D shading : filter_nearest, repeat_disable;
uniform sampler2D aux : filter_nearest, repeat_disable;   // flame here, how well it is fed, wetness (in air: thickness of the cloud), condition (in air: soot, plus twice the share of steam in 31sts)
// The same light once more, each colour with its own direction, and the highlights worked out lamp by lamp. See light_stage().
uniform sampler2D lean_a : filter_nearest, repeat_disable;
uniform sampler2D lean_b : filter_nearest, repeat_disable;
uniform sampler2D gloss : filter_nearest, repeat_disable;
uniform sampler2D film : filter_nearest, repeat_disable;
uniform sampler2D sheen : filter_nearest, repeat_disable;     // water on it, cells below an open top, stirred, falling or freshly broken
uniform sampler2D surfaces : filter_nearest, repeat_disable;  // material_surface.gd
uniform float how_gloss = 0.0;               // 0: one direction for all light and one highlight from it, as before
uniform float how_reflect = 0.0;             // above 0 the finish draws what water and wet floors reflect, from the lit picture
uniform float how_touch = 0.0;             // shade where things stand close together. Light from all round loses most, a lamp that shines straight in hardly any
uniform float how_damp = 0.0;                // it has been raining: ledges drip
uniform vec4 view_rect_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 camera = vec2(0.0);
uniform vec2 view_cells = vec2(480.0, 270.0);
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
// The palette's own pixel mapping, copied each frame, so both agree on which cell a pixel shows.
uniform bool native_pixel_mapping_enabled = false;
uniform vec2 content_screen_origin = vec2(0.0);
uniform vec2 content_screen_size = vec2(1.0);
uniform vec2 world_zero_screen = vec2(0.0);
uniform vec2 world_units_per_screen_pixel = vec2(1.0);
uniform vec2 wall_shift = vec2(0.0);          // cells the back wall sits from the Play grid, a whole number of screen pixels
uniform vec2 wall_origin = vec2(0.0);
uniform vec2 dress_shift = vec2(0.0);         // the same for the dressing in front of it, whose cues lie on the Play grid to the nearest cell
uniform bool wall_shown = false;
uniform vec2 player_origin = vec2(-1000.0);  // the sampled player is drawn by the palette itself, over the World
uniform vec2 player_size = vec2(0.0);
uniform float relief = 1.0;
uniform float surface = 1.0;                 // the material's own texture, wear and depth
uniform float light = 1.0;
uniform float ambient = 1.0;                 // below 1 the picture waits for its lamps
uniform float sky = 0.5;                     // how much of its painted brightness the far view keeps by itself
uniform float motes = 0.0;                   // specks in the air. They show the light they hang in and have none of their own
// For looking into the picture: 1 arriving light on plain grey, 2 what shines by itself, 3 light in the air alone, 4 what is
// still there with every light and every glow taken away, twelve times over. 4 must be black wherever there is no daylight.
uniform int show = 0;
uniform float mirror = 0.0;
uniform float foliage = 0.0;
uniform float clock = 0.0;
uniform float flame = 1.0;
uniform bool fine = true;                    // false when a cell is too small on screen for its grain to be seen
// The air between the layers. See depth_air.compute.txt and depth_field.gd.
uniform bool air_on = false;
uniform sampler2D air_map : filter_linear, repeat_disable;      // light hanging in the air, a: how thick it is
uniform sampler2D sight_map : filter_linear, repeat_disable;    // solid ground: here, near, wide; a: one-way lip or ladder
uniform sampler2D ground_map : filter_nearest, repeat_disable;  // World cells, 1 where a published collider stands
uniform sampler2D passage_map : filter_nearest, repeat_disable; // World cells, one-way lips and ladders
uniform bool ground_known = false;            // false while nobody has published colliders: then nothing is called solid
uniform float air_grain = 2.0;
uniform vec3 layer_back = vec3(0.22, 0.5, 1.0);  // how far back the dressing, the wall and the vista hang
uniform vec3 air_tint = vec3(0.10, 0.15, 0.20);
uniform float how_air = 0.0;                  // density
uniform float how_depth = 0.0;                // how much a layer's distance takes its colour and contrast
uniform float how_ground = 0.0;               // shade that solid ground throws on what hangs behind it
uniform float how_rim = 0.0;
uniform int how_mode = 0;                     // 1 haze gathers on what blocks, 2 on what does not, 3 by distance alone, 4 shows the facts as colours
uniform float how_select = 0.0;
uniform int how_style = 0;                    // what the marking is made of: 0 haze, 1 plasma, 2 cold mist
uniform vec4 pilot = vec4(0.0);
uniform sampler2D rear_map : filter_nearest, repeat_disable;    // window cells: loose parts of the dressing (half) and the wall (full)
uniform bool rear_on = false;
uniform sampler2D actor_map : filter_linear, repeat_disable;    // outlines of actors, two texels a cell of the window
uniform float how_cast = 0.0;
float noise(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + vec3(33.33)); return fract((q.x + q.y) * q.z); }
float smooth_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(noise(i), noise(i + vec2(1.0, 0.0)), f.x), mix(noise(i + vec2(0.0, 1.0)), noise(i + vec2(1.0)), f.x), f.y); }
// Tongues of flame at this cell. rgb the flame, a how much of what lies behind it still shows through is 1 - a.
vec4 tongues(ivec2 at, vec2 cell, float smoky) {
	// The field is read along a rising, wavering path, so its edge breaks into tongues and never sits still.
	float rise = clock * 9.0, sway = (smooth_noise(vec2(cell.x / 5.0, (cell.y + rise) / 7.0)) - 0.5) * 5.0 + (smooth_noise(vec2(cell.x / 2.3 + 40.0, (cell.y + rise * 1.7) / 3.4)) - 0.5) * 2.6;
	vec2 here = texelFetch(aux, at, 0).xy, from = texelFetch(aux, clamp(at + ivec2(int(round(sway)), 1), ivec2(0), ivec2(window_size) - 1), 0).xy; float fed = max(here.y, from.y), heat = mix(from.x, here.x, 0.35);
	if (heat < 0.03) return vec4(0.0);
	float lick = smooth_noise(vec2(cell.x / 2.7, (cell.y + rise * 1.35) / 6.5)) * 0.6 + smooth_noise(vec2(cell.x / 1.6 + 17.0, (cell.y + rise * 2.1) / 3.6)) * 0.4;
	float body = heat * (0.62 + 0.38 * fed) + (lick - 0.52) * 0.74 * (1.0 - 0.55 * heat); if (body < 0.10) return vec4(0.0);
	// Dark red at the rim, orange, then a compact yellow-white core that only well fed fire reaches.
	float hot = clamp((body - 0.10) / 0.78, 0.0, 1.0) * (0.72 + 0.28 * fed);
	vec3 c = mix(vec3(0.42, 0.05, 0.015), vec3(0.98, 0.30, 0.03), smoothstep(0.0, 0.34, hot)); c = mix(c, vec3(1.0, 0.68, 0.14), smoothstep(0.30, 0.62, hot)); c = mix(c, vec3(1.0, 0.96, 0.74), smoothstep(0.62, 0.90, hot));
	return vec4(c, smoothstep(0.0, 0.30, hot) * mix(0.96, 0.80, smoky));
}
float tone(vec3 c) { return dot(c, vec3(0.30, 0.59, 0.11)); }
int stock_id(float tagged) { return int(tagged < 0.0 ? -tagged - 1.0 : tagged); }
int id_at(ivec2 at, bool back) { return back ? int(texelFetch(wall, at, 0).z) : stock_id(texelFetch(way, at, 0).a); }
bool of_play(ivec2 at) { return texelFetch(cue, at, 0).w > -0.5 && texelFetch(way, at, 0).a >= 0.0; }
bool of_dress(ivec2 at) { return texelFetch(cue, at, 0).w > -0.5 && texelFetch(way, at, 0).a < 0.0; }
void fragment() {
	vec2 uv = (UV - view_rect_uv.xy) / view_rect_uv.zw;
	vec3 seen = texture(picture, SCREEN_UV).rgb;
	COLOR = vec4(seen, 1.0);
	// Tints of unlit haze, smoke and air stand for scattered daylight, so they go when it goes.
	float day = show > 0 && show < 4 ? 0.0 : ambient, dusk = smoothstep(0.0, 0.35, day);
	vec2 point = camera + uv * view_cells;
	if (native_pixel_mapping_enabled) point = (floor(content_screen_origin + uv * content_screen_size) + vec2(0.5) - world_zero_screen) * world_units_per_screen_pixel;
	vec2 cell = floor(point), slip = vec2(0.0);
	ivec2 at = ivec2(cell - window_origin);
	bool player = all(greaterThanEqual(point, player_origin)) && all(lessThan(point, player_origin + player_size));
	if (!player && uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0 && at.x >= 1 && at.y >= 1 && at.x < int(window_size.x) - 1 && at.y < int(window_size.y) - 1) {
		if (dress_shift != vec2(0.0) && !of_play(at)) {
			// Behind Play the dressing shows where it is drawn, which may be part of a cell from its cue.
			vec2 whole = floor(dress_shift + vec2(0.5)), own = floor(point - dress_shift + vec2(0.002));
			ivec2 there = ivec2(own + whole - window_origin);
			if (there.x >= 1 && there.y >= 1 && there.x < int(window_size.x) - 1 && there.y < int(window_size.y) - 1 && !of_play(there)) at = there;
			if (of_dress(at)) { slip = dress_shift; cell = vec2(at) + window_origin - whole; }
		}
		vec4 c = texelFetch(cue, at, 0), arriving = texelFetch(lit, at, 0), from = texelFetch(way, at, 0);
		float covered = 0.0; vec4 la = texelFetch(lean_a, at, 0), lb = texelFetch(lean_b, at, 0); ivec2 shown = at; vec2 drawn = vec2(0.0);
		int id = stock_id(from.a); bool back = c.w < -0.5;
		if (back) {
			// Nothing of Play here: the pixel belongs to the back wall, which has its own grid.
			c = vec4(0.0); id = 0; covered = arriving.a; arriving.a = 0.5;
			if (wall_shown) {
				cell = floor(point - wall_shift + vec2(0.002)); slip = wall_shift; at = ivec2(cell - wall_origin);
				vec4 w = texelFetch(wall, at, 0); float shone = floor(w.w * 0.5); id = int(w.z);
				c = vec4(w.xy, fract(w.z) * 2.0, w.w - shone * 2.0);
				// One light for the whole wall cell, read at its centre, so the two grids do not beat against each other.
				if (id != 0) {
					vec2 middle = cell + slip - window_origin; ivec2 corner = ivec2(floor(middle)); vec2 part = fract(middle); vec4 sum = vec4(0.0), sa = vec4(0.0), sb = vec4(0.0); vec3 turn = vec3(0.0); float shade = 0.0; shown = ivec2(floor(middle + vec2(0.5)));
					for (int k = 0; k < 4; k++) {
						ivec2 q = corner + ivec2(k % 2, k / 2); if (texelFetch(cue, q, 0).w > -0.5) continue;
						float share = (k % 2 == 1 ? part.x : 1.0 - part.x) * (k / 2 == 1 ? part.y : 1.0 - part.y) + 0.0001;
						vec4 there = texelFetch(lit, q, 0); sum += vec4(there.rgb, 1.0) * share; shade += there.a * share; turn += texelFetch(way, q, 0).xyz * share; if (how_gloss > 0.0) { sa += texelFetch(lean_a, q, 0) * share; sb += texelFetch(lean_b, q, 0) * share; }
					}
					if (sum.a > 0.0) { arriving.rgb = sum.rgb / sum.a; from.xyz = turn / sum.a; covered = shade / sum.a; la = sa / sum.a; lb = sb / sum.a; }
					arriving.a = abs(shone / 200.0 - 0.5) < 0.004 ? 0.51 : shone / 200.0;
				}
			}
		}
		// A part of a rear layer that has come loose is itself, wherever it passes: a flat plate at its own depth, in the light that
		// falls there, with a worn edge. The wall behind it gives it neither grain nor colour.
		float torn = rear_on && of_dress(ivec2(floor(point) - window_origin)) ? 0.0 : rear_on && back ? texelFetch(rear_map, ivec2(floor(point) - window_origin), 0).r : 0.0;
		if (torn > 0.2) {
			ivec2 q = ivec2(floor(point) - window_origin); vec2 tilt = vec2(0.0);
			for (int k = 1; k <= 2; k++) { float w = k == 1 ? 0.7 : 0.3;
				tilt.x += w * (float(texelFetch(rear_map, q - ivec2(k, 0), 0).r < 0.2) - float(texelFetch(rear_map, q + ivec2(k, 0), 0).r < 0.2));
				tilt.y += w * (float(texelFetch(rear_map, q - ivec2(0, k), 0).r < 0.2) - float(texelFetch(rear_map, q + ivec2(0, k), 0).r < 0.2)); }
			c = vec4(tilt, 1.0, 0.999); id = 0; covered *= 0.5; arriving = vec4(texelFetch(lit, q, 0).rgb, 0.0); from = vec4(texelFetch(way, q, 0).xyz, 0.0); la = texelFetch(lean_a, q, 0); lb = texelFetch(lean_b, q, 0); shown = ivec2(-1);
		}
		float kind = c.w; ivec2 over = ivec2(floor(point) - window_origin);
		vec4 body = texelFetch(shading, ivec2(id, 1), 0), tint = texelFetch(shading, ivec2(id, 3), 0), extra = texelFetch(shading, ivec2(id, 4), 0);
		vec2 pixel = SCREEN_PIXEL_SIZE / world_units_per_screen_pixel;        // one cell, in screen UV
		vec3 base = seen; vec2 slope = c.xy; float polish = body.y;
		bool solid = kind > 0.955, leaf = kind > 0.9 && !solid, grain = kind > 0.6 && kind < 0.8, liquid = kind > 0.4 && kind < 0.6, gas = kind > 0.25 && kind < 0.4;
		vec4 coat = vec4(1.0, 0.0, 0.0, 0.0);
		if (surface > 0.0 && id != 0) { coat = back ? texelFetch(wall_skin, at, 0) : texelFetch(skin, at, 0); coat.x = mix(1.0, coat.x, surface); coat.yzw *= min(surface, 1.0); }
		if (coat.z > 0.0 && fine) {
			// Smooth away the palette's speckle, inside this material only, and let the surface below speak.
			vec2 middle = ((cell + slip + vec2(0.5)) / world_units_per_screen_pixel + world_zero_screen) * SCREEN_PIXEL_SIZE; vec3 all_ = texture(picture, middle).rgb; float n = 1.0;
			for (int k = 0; k < 8; k++) {
				ivec2 o = ivec2(k == 0 || k == 4 ? 3 : k == 1 || k == 5 ? -3 : k == 2 || k == 6 ? 1 : -1, k == 2 || k == 7 ? 3 : k == 3 || k == 6 ? -3 : k == 0 || k == 1 ? 1 : -1);
				if (id_at(at + o, back) == id) { all_ += texture(picture, middle + vec2(o) * pixel).rgb; n += 1.0; }
			}
			base = mix(base, all_ / n, coat.z);
		}
		float peak = max(base.r, max(base.g, base.b)); if (surface > 0.0 && peak > 0.86 && (solid || leaf || (liquid && arriving.a < 0.4))) base *= mix(1.0, (0.86 + (peak - 0.86) / (1.0 + 2.5 * (peak - 0.86)) * 0.4) / peak, min(surface, 1.0));      // leave room for the texture inside a glare
		if (coat.z < 0.0) base = mix(tint.rgb, vec3(1.0), coat.z < -2.5 ? 0.55 : coat.z < -1.5 ? 0.35 : 0.1) * min(max(peak, 0.55), 1.05);          // a tube: its gas in the middle, its colour at the glass
		if (body.x >= 0.0 && id != 0) base *= max(coat.x, 0.0) * (vec3(1.0) + coat.y * vec3(0.22, 0.02, -0.20));
		if (solid && kind < 0.995 && body.x > 0.0) {
			// No authored surface table: read the depth of the drawn pattern from the picture, only between cells of one material.
			vec2 centre = ((cell + slip + vec2(0.5)) / world_units_per_screen_pixel + world_zero_screen) * SCREEN_PIXEL_SIZE; float here = tone(texture(picture, centre).rgb); vec4 h = vec4(here);
			if (id_at(at + ivec2(1, 0), back) == id) h.x = tone(texture(picture, centre + vec2(pixel.x, 0.0)).rgb);
			if (id_at(at - ivec2(1, 0), back) == id) h.y = tone(texture(picture, centre - vec2(pixel.x, 0.0)).rgb);
			if (id_at(at + ivec2(0, 1), back) == id) h.z = tone(texture(picture, centre + vec2(0.0, pixel.y)).rgb);
			if (id_at(at - ivec2(0, 1), back) == id) h.w = tone(texture(picture, centre - vec2(0.0, pixel.y)).rgb);
			drawn = clamp(vec2(h.x - h.y, h.z - h.w) / (0.22 + here) * 1.5, vec2(-0.9), vec2(0.9)) * body.x * (1.0 - max(coat.z, 0.0)); slope += drawn;
		} else if (solid) { slope *= mix(1.0, body.x, 0.5); polish = max(polish, c.z * 0.55); }
		// What has been done to it: soaked, eaten by acid, or a crust with the melt still showing through.
		vec4 state = back ? vec4(0.0) : texelFetch(aux, at, 0); float cracks = 0.0;
		if (!back && surface > 0.0) {
			if (solid && state.z > 0.0 && how_gloss <= 0.0) { base *= mix(vec3(1.0), vec3(0.66, 0.70, 0.76), state.z * 0.8); polish = max(polish, state.z * 0.55); body.z = max(body.z, 0.62 * state.z); }
			if (extra.z > 0.5 && state.w > 0.04) {
				float eaten = clamp(state.w / 0.75, 0.0, 1.0), n = smooth_noise(cell / 2.4) * 0.65 + noise(cell) * 0.35, lip = smooth_noise((cell + vec2(0.0, 1.0)) / 2.4) * 0.65 + noise(cell + vec2(0.0, 1.0)) * 0.35, edge = 1.0 - 0.62 * eaten;
				if (n > edge) { base *= 0.34; polish *= 0.3; slope.y += 0.7; } else if (lip > edge) { base = min(base * 1.35 + vec3(0.05, 0.06, 0.02), vec3(1.0)); slope.y -= 0.6; }
				base = mix(base, vec3(tone(base)) * vec3(0.86, 0.95, 0.62), 0.30 * eaten);
			}
			if (id == 318) {
				float vein = abs(smooth_noise(cell / 5.2) * 0.65 + smooth_noise(cell / 2.3 + vec2(31.0, 5.0)) * 0.35 - 0.5), hot = clamp(state.w * 1.25, 0.0, 1.0);
				cracks = (1.0 - smoothstep(0.012, 0.03 + 0.075 * hot, vein)) * smoothstep(0.10, 0.55, hot); base *= mix(0.62, 0.95, hot * 0.4) * (0.75 + 0.5 * smooth_noise(cell / 3.1)); arriving.a *= 0.35;
			}
		}
		bool burning = kind > 0.1 && kind < 0.25;
		if (burning || id == 4 || id == 22) {
			// Flame, smoke and steam are drawn as bodies further down. What this one cell covered comes back from beside it.
			vec2 middle = ((cell + slip + vec2(0.5)) / world_units_per_screen_pixel + world_zero_screen) * SCREEN_PIXEL_SIZE; vec3 all_ = vec3(0.0); float n = 0.0;
			for (int k = 0; k < 12 && n < 3.5; k++) {
				float t = float(k) * 2.4, r = 1.0 + float(k) * 0.55; ivec2 o = ivec2(round(vec2(cos(t), sin(t)) * r)); float beside = texelFetch(cue, clamp(at + o, ivec2(0), ivec2(window_size) - 1), 0).w;
				if (beside < 0.1) { all_ += texture(picture, middle + vec2(o) * pixel).rgb; n += 1.0; }
			}
			base = n > 0.5 ? all_ / n : seen * 0.35; gas = false; arriving.a = 0.0;
		}
		vec3 normal = normalize(vec3(-slope * relief, 1.0));
		vec4 bright = vec4(0.0), wet = vec4(0.0), stay = vec4(0.0);
		if (how_gloss > 0.0 && shown.x >= 0) {
			bright = texelFetch(gloss, shown, 0); wet = texelFetch(film, shown, 0); stay = texelFetch(sheen, shown, 0);
			if (solid || grain || leaf) {
				// Water sinks into what is porous and darkens it; on what is not it only lies.
				float soaks = texelFetch(surfaces, ivec2(id, 1), 0).x, grey = tone(base); base = mix(base, mix(vec3(grey), base, 1.0 + 0.35 * soaks) * mix(vec3(0.88), vec3(0.46, 0.50, 0.56), soaks), clamp(wet.a, 0.0, 1.0));
				// Where a neighbour broke away the matter itself shows: paler, without paint, soot or shine.
				if (!back && solid && stay.a > 0.5) base = mix(base, mix(vec3(tone(base)), base, 0.45) * 1.25 + vec3(0.045), 0.62 * min(stay.a, 1.0) * (0.55 + 0.45 * noise(cell)));
			}
		}
		float gust = 0.0;
		if (leaf && foliage > 0.0) {
			// A gust is a slow wave over the whole canvas. It slides colour one cell along inside the
			// growth, only onto another leaf, so the plant itself never changes shape.
			gust = sin(cell.x * 0.045 + cell.y * 0.022 - clock * 1.25) * 0.65 + sin(cell.x * 0.017 - clock * 0.62 + 2.0) * 0.5;
			float push_ = gust + (noise(cell) - 0.5) * 0.7; int slide = push_ > 0.55 ? 1 : push_ < -0.75 ? -1 : 0;
			float beside = slide == 0 ? 0.0 : back ? mod(texelFetch(wall, at + ivec2(slide, 0), 0).w, 2.0) : texelFetch(cue, at + ivec2(slide, 0), 0).w;
			if (beside > 0.9 && beside < 0.955) base = texture(picture, SCREEN_UV + vec2(float(slide) * pixel.x, 0.0)).rgb;
			base *= 1.0 + gust * 0.10 * foliage;
		}
		if (liquid && mirror > 0.0 && c.z > 0.5 && how_reflect <= 0.0) {
			// The picture above the surface, folded down, in whole cells and broken by slow ripples.
			float down = c.z, ripple = floor(sin(cell.y * 0.9 + clock * 2.1) * (0.6 + down * 0.10) + 0.5), high = uv.y - (2.0 * down - 1.0) / view_cells.y;
			if (high > 0.0) base = mix(base, texture(picture, SCREEN_UV + vec2(ripple, -(2.0 * down - 1.0)) * pixel).rgb * mix(vec3(0.72, 0.9, 1.0), tint.rgb, body.w), mirror * extra.y * 0.8 * (1.0 - down / 31.0));
			if (id == 16 && down < 3.0) base += (0.5 + 0.5 * cos(cell.x * 0.11 + clock * 0.5 + vec3(0.0, 2.1, 4.2))) * arriving.rgb * 0.35;      // a thin film on Oil
		}
		if (show == 2 || show == 4) { arriving.rgb = vec3(0.0); la = vec4(0.0); lb = vec4(0.0); bright.rgb = vec3(0.0); wet.rgb = vec3(0.0); }
		float self = arriving.a > 0.755 ? 1.0 : arriving.a == 0.5 ? sky : arriving.a / 0.74;
		if (arriving.a > 0.755) base *= 0.35 + 0.65 * (arriving.a - 0.76) / 0.24;
		if (show == 1) { base = vec3(0.45) * (0.6 + 0.4 * clamp(tone(base) * 2.0, 0.0, 1.0)); self = 0.0; } else if (show == 4) self = 0.0;
		vec3 result = base * mix(day * (1.0 - 0.24 * coat.w) * (1.0 - 0.6 * covered * min(surface, 1.0)), 1.0, clamp(self, 0.0, 1.0));
		if (liquid && c.z != 1.0 && surface > 0.0 && arriving.a < 0.4) result *= mix(1.0, c.z == 0.0 ? 0.62 : 1.08 - 0.46 * c.z / 30.0, min(surface, 1.0));       // deep water is darker
		// A fixed high key from the upper left gives form; it is balanced so a flat face keeps its colour.
		if (relief > 0.0 && (solid || leaf || grain)) result *= 1.0 + clamp(dot(normal.xy, vec2(-0.42, -0.78)), -0.55, 0.65) * (grain ? 0.8 : leaf ? 0.45 : 0.62) * relief;
		if (light > 0.0) {
			vec3 direction = from.xyz; float strength = max(arriving.r, max(arriving.g, arriving.b));
			vec3 add;
			if (gas) add = arriving.rgb * (base * 1.2 + vec3(0.16)) * (0.35 + 0.65 * c.z) * tint.a;                       // a cloud takes the colour of its lamp
			else if (how_gloss > 0.0 && (solid || leaf || grain)) {
				// Each colour falls on the side it comes from. What a metal throws back as a highlight it does not scatter as well.
				vec3 falls = max(vec3(dot(normal.xy, la.xy), dot(normal.xy, la.zw), dot(normal.xy, lb.xy)) + normal.z * lb.z * arriving.rgb, vec3(0.0)); add = base * 2.3 * falls * 1.45 * (1.0 - 0.38 * bright.a * min(how_gloss, 1.0));
			}
			else if (solid || leaf || grain) add = base * 2.3 * arriving.rgb * max(dot(normal, direction), 0.0) * 1.45;
			else add = (base * 2.3 * 0.72 + vec3(arriving.a == 0.5 ? 0.045 : 0.02)) * arriving.rgb * (back && id == 0 ? 0.32 : 1.0);         // the far vista takes a haze of it, not a pool: it is kilometres off
			if (how_gloss > 0.0) {
				// Highlights of every lamp by itself. The grain the palette draws leans them a little, where no finish has a depth of its own.
				vec3 own = base / max(max(base.r, max(base.g, base.b)), 0.02), metal_ = mix(mix(tint.rgb, own, 0.6), vec3(1.0), 0.12); float turned = clamp(1.0 - dot(drawn * relief, from.xy) * 1.7, 0.25, 2.1);
				// On a face that is bright already there is little room above it. A highlight there takes what is left and the paint stays in sight.
				vec3 lit_ = result + add * light; float full = max(lit_.r, max(lit_.g, lit_.b)); turned /= 1.0 + 3.4 * full * full;
				add += bright.rgb * mix(vec3(1.0), metal_, bright.a) * turned * (leaf ? 0.6 : 1.0) * (coat.w > 0.0 ? 1.0 - 0.5 * coat.w : 1.0) + wet.rgb * (liquid ? 0.0 : 1.0);
			} else {
				// Highlight: tight on glass, broad on worn metal, in the metal's own colour.
				float glint = pow(max(dot(normal, normalize(normalize(direction) + vec3(0.0, 0.0, 1.0))), 0.0), 6.0 + 70.0 * body.z * body.z);
				if (solid || grain) add += arriving.rgb * mix(vec3(1.0), tint.rgb, body.w) * glint * polish * 0.75;
			}
			if (extra.x > 0.0) add += arriving.rgb * step(1.0 - 0.10 * extra.x, noise(cell + floor(clock * 1.5 + noise(cell) * 9.0))) * extra.x * 1.4;
			if (liquid && how_gloss > 0.0) {
				// Still water shows lamps and depth. Stirred water breaks them up, and falling water is white with the light in it.
				float deep = c.z == 0.0 ? 30.0 : c.z, clear_ = tint.a, stir = stay.b, falls = clamp(stay.a, 0.0, 1.0);
				float crest = sin(cell.x * 0.37 + clock * 1.9 + sin(cell.x * 0.11 - clock * 0.7) * 2.0) * 0.5 + 0.5, net = sin(cell.x * 0.21 + sin(cell.y * 0.17 + clock * 0.9) * 2.2 + clock * 0.6) * sin(cell.x * 0.13 - cell.y * 0.19 + clock * 0.7);
				net = pow(1.0 - abs(net), 6.0); add = add * mix(1.0, mix(0.62, 0.34, min(deep / 24.0, 1.0)), clear_ * (1.0 - falls) * min(how_reflect, 1.0)) + arriving.rgb * tint.rgb * net * (0.10 + 0.22 * stir) * clear_ * exp(-deep * 0.05);
				if (deep < 2.5) add += arriving.rgb * mix(tint.rgb, vec3(1.0), 0.6) * (deep < 1.5 ? 0.30 + 0.75 * crest * crest + 0.5 * stir : 0.12 + 0.25 * crest) * polish;
				float run = smooth_noise(vec2(cell.x * 0.85, cell.y * 0.16 - clock * 5.5)) * 0.65 + smooth_noise(vec2(cell.x * 1.9 + 7.0, cell.y * 0.34 - clock * 8.0)) * 0.35; add += arriving.rgb * mix(tint.rgb, vec3(1.0), 0.7) * falls * (0.10 + 1.5 * run * run * run);
				float fleck = step(0.80 - 0.30 * stir, smooth_noise(cell * vec2(0.55, 0.9) + vec2(clock * 1.3, -clock * 0.4))) * stir * (1.0 - smoothstep(1.0, 7.0, deep)); add += arriving.rgb * fleck * 0.45;
				add += wet.rgb * mix(mix(tint.rgb, vec3(1.0), 0.72), tint.rgb, body.w) * (1.0 - 0.75 * falls);
				// Oil and Mercury have almost no colour of their own: they show the light, in slow folds.
				float fold = 0.5 + 0.5 * sin(cell.y * 0.23 + sin(cell.x * 0.09 + clock * 0.35) * 2.4); add += arriving.rgb * polish * (1.0 - clear_) * (body.w * (0.25 + 0.55 * fold * fold) + 0.34 * fold * fold);
			} else if (liquid) {
				float net = 0.5 + 0.5 * sin(cell.x * 0.21 + sin(cell.y * 0.17 + clock * 0.9) * 2.2 + clock * 0.6);
				add += arriving.rgb * (c.z > 0.5 && c.z < 1.5 ? 0.6 * polish : 0.0) + arriving.rgb * tint.rgb * net * net * 0.16 * tint.a;
				// Oil and Mercury have almost no colour of their own: they show the light, in slow folds.
				float fold = 0.5 + 0.5 * sin(cell.y * 0.23 + sin(cell.x * 0.09 + clock * 0.35) * 2.4); add += arriving.rgb * polish * (1.0 - tint.a) * (body.w * (0.25 + 0.55 * fold * fold) + 0.34 * fold * fold);
			}
			if (solid && tint.a > 0.0) add += arriving.rgb * tint.rgb * tint.a * 0.22;                                      // glass is lit through
			if (leaf) {
				// Thin growth passes light on, warmer and greener than it arrived, whichever way it faces.
				float dew = step(0.985, noise(cell + vec2(floor(clock * 0.7 + noise(cell) * 9.0), 3.0))) * c.z;
				add = add * 0.8 + (arriving.rgb * (base * 1.05 + base.g * vec3(0.06, 0.12, 0.01)) * c.z * (0.75 + 0.25 * gust) + arriving.rgb * dew * 0.6) * foliage;
			}
			if (how_touch > 0.0) { float near_ = back ? covered : from.a < 0.0 ? lb.a : 0.0; add *= 1.0 - clamp(how_touch * near_ * mix(0.72, 0.16, smoothstep(0.15, 0.85, length(from.xy))), 0.0, 0.85); }
			result += add * light * (1.0 - clamp(self, 0.0, 1.0) * step(0.02, abs(arriving.a - 0.5))) * (vec3(1.0) - 0.62 * clamp(result, 0.0, 1.0));
		}
		if (cracks > 0.0) result = mix(result, mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.72, 0.22), state.w), cracks);
		if ((back || kind < 0.45) && flame > 0.0) {
			vec4 air = texelFetch(aux, over, 0); vec2 q = floor(point); vec3 arrive = show == 2 || show == 4 ? vec3(0.0) : texelFetch(lit, over, 0).rgb;
			if (air.z > 0.01) {
				// Two different clouds. Steam is white, soft and lit through; smoke is brown-black, ragged, and drinks the light.
				float share = floor(air.w * 0.5) / 31.0, spent = smoothstep(0.45, 0.62, mod(air.w, 2.0)), roll = smooth_noise(q / 6.5 + vec2(clock * 0.35, clock * 1.1)) * 0.6 + smooth_noise(q / 2.9 + vec2(-clock * 0.5, clock * 1.9)) * 0.4;
				vec3 steam = vec3(0.60, 0.65, 0.69) * (0.70 + 0.45 * roll) * mix(0.55, 1.0, day) * dusk + mix(arrive, vec3(tone(arrive)), 0.5) * 0.75;
				vec3 smoke = mix(vec3(0.150, 0.130, 0.118), vec3(0.040, 0.036, 0.036), spent) * (0.45 + 1.1 * roll) * mix(0.5, 1.0, day) * dusk + arrive * mix(vec3(0.34, 0.30, 0.27), vec3(0.13), spent) * (0.5 + roll) * light;
				float a = 1.0 - exp(-air.z * mix(4.6 * (0.35 + 1.3 * roll), 3.4 * (0.75 + 0.5 * roll), share)); result = mix(result, mix(smoke, steam, smoothstep(0.15, 0.85, share)), a * mix(0.93, 0.86, share) * min(flame, 1.0));
			}
			if (show != 4) { vec4 f = tongues(over, q, clamp(air.z * 1.6, 0.0, 1.0)); result = mix(result, f.rgb, f.a * min(flame, 1.0)); }
		}
		if (air_on) {
			// Everything here is a picture over facts the solver published. A rear layer may hide what is behind it; it is never solid.
			vec2 grid = floor(point) + vec2(0.5), on_air = (grid - window_origin) / air_grain / vec2(textureSize(air_map, 0));
			vec4 hung = texture(air_map, on_air), near = texture(sight_map, on_air); ivec2 home = ivec2(floor(point));
			bool block = ground_known && texelFetch(ground_map, home, 0).r > 0.5, sign_ = !back && from.a < 0.0, play = !back && !sign_;
			float away = torn > 0.2 ? (torn > 0.75 ? layer_back.y : layer_back.x) * 0.9 : back ? (id != 0 ? layer_back.y : layer_back.z) : sign_ ? layer_back.x : 0.0, shines = back ? 0.0 : clamp(self, 0.0, 1.0);
			if (show == 2 || show == 4) hung.rgb = vec3(0.0); if (show == 3) result = vec3(0.0);
			vec3 lit_air = hung.rgb; float thick = how_mode == 3 ? how_air : hung.a * how_air;        // by distance alone: no drifting banks
			// The pilot's own surroundings stay clear enough to read a body against.
			if (pilot.w > 0.0) thick *= 1.0 - 0.45 * exp(-dot(grid - pilot.xy, grid - pilot.xy) / max(pilot.z * pilot.z * 7.0, 1.0));
			if (rear_on && back && torn < 0.2) {
				// A loose plate throws its own shade on what it falls past, down and to the right like every other.
				float hides = 0.0; for (int k = 1; k <= 3; k++) hides += step(0.2, texelFetch(rear_map, clamp(home - ivec2(window_origin) - ivec2(k, k * 2), ivec2(0), ivec2(window_size) - 1), 0).r) / 3.0;
				result *= 1.0 - 0.5 * hides;
			}
			if (how_cast > 0.0) {
				// Where a body stands close before something, or on it, hardly any light gets in between.
				vec2 small = vec2(2.0) / vec2(textureSize(actor_map, 0)), spot = (grid - window_origin) * small; float near_body = 0.0;
				if (play) { for (int k = 1; k <= 3; k++) near_body += (texture(actor_map, spot - vec2(0.0, float(k)) * small).r + 0.5 * texture(actor_map, spot - vec2(1.5, float(k)) * small).r + 0.5 * texture(actor_map, spot + vec2(1.5, -float(k)) * small).r) * (0.34 - 0.09 * float(k)); }
				else {
					// The wall is a little way behind, so the shape falls on it turned away from where most light comes from, and the
					// further back the softer. Light from all round leaves only a breath of it.
					vec2 lean = from.xy / max(from.z, 0.30); float one_way = clamp(length(lean) * 0.8, 0.0, 1.0); lean *= 5.0 + 9.0 * min(away, 1.0) ; if (length(lean) > 15.0) lean *= 15.0 / length(lean);
					vec2 side = vec2(-lean.y, lean.x) / max(length(lean), 0.01) * (0.8 + 2.2 * away);
					for (int k = 0; k < 5; k++) { float w = float(k) - 2.0; near_body += texture(actor_map, spot + (lean * (1.0 + w * 0.07) + side * w * 0.5) * small).r * 0.14 * (0.25 + 0.75 * one_way); }
				}
				result *= 1.0 - clamp(near_body, 0.0, 0.62) * how_cast * (1.0 - 0.8 * shines);
			}
			if (away > 0.0) {
				float shade = smoothstep(0.02, 0.80, near.g) * 0.80 + near.b * 0.20;
				result *= 1.0 - clamp(how_ground * shade * (0.45 + 0.5 * min(away, 1.0)), 0.0, 0.88) * (1.0 - 0.7 * shines);
				float grade = clamp(how_depth * away, 0.0, 1.0) * (back && id == 0 && torn < 0.2 ? 0.4 : 1.0) * (1.0 - 0.55 * shines);
				result = mix(result, vec3(tone(result)) * (air_tint / max(tone(air_tint), 0.02)), grade * 0.50) * (1.0 - 0.14 * grade);
			}
			// What one can stand on keeps its full tone while everything behind it gives some up.
			if (play && solid) result *= 1.0 + 0.16 * min(how_depth, 1.0);
			if (play && solid && how_rim > 0.0) {
				// Light from behind and beside catches the outline of a body, from the side it comes from.
				vec2 texel = vec2(1.0) / vec2(textureSize(sight_map, 0)), out_ = -vec2(texture(sight_map, on_air + vec2(texel.x, 0.0)).g - texture(sight_map, on_air - vec2(texel.x, 0.0)).g, texture(sight_map, on_air + vec2(0.0, texel.y)).g - texture(sight_map, on_air - vec2(0.0, texel.y)).g);
				float steep = length(out_); if (steep > 0.01) {
					out_ /= steep; float edge = 0.0; for (int k = 1; k <= 2; k++) { ivec2 q = home + ivec2(round(out_ * float(k))); if (texelFetch(cue, clamp(q - ivec2(window_origin), ivec2(0), ivec2(window_size) - 1), 0).w < 0.45 || texelFetch(way, clamp(q - ivec2(window_origin), ivec2(0), ivec2(window_size) - 1), 0).a < 0.0) { edge = k == 1 ? 1.0 : 0.42; break; } }
					if (edge > 0.0) { vec3 behind = texture(air_map, on_air + out_ * 5.0 / air_grain * texel).rgb * float(show != 2 && show != 4); result += (behind * (0.35 + base * 1.3) + air_tint * 0.35 * dusk * max(-out_.y, 0.0)) * edge * how_rim * (1.0 - 0.6 * clamp(tone(result), 0.0, 1.0)); }
				}
			}
			float extra = 0.0; vec3 extra_light = vec3(0.0);
			if (how_select > 0.0 && how_mode == 1 && ground_known) {
				// Haze lies on whatever would stop a walker, thickest along its face, and leaves the rest of the picture alone.
				float curl = smooth_noise(grid / vec2(11.0, 7.0) + vec2(clock * 0.34, -clock * 0.12)) * 0.6 + smooth_noise(grid / vec2(4.3, 3.1) - vec2(clock * 0.5, clock * 0.21)) * 0.4;
				if (block && how_style < 2) { float face = 1.0 - smoothstep(0.45, 0.98, near.g); extra = how_select * (how_style == 1 ? 0.10 + 0.20 * face : 0.17 + 0.55 * face * (0.55 + 0.9 * curl)) * (1.0 - 0.8 * shines); extra_light = (vec3(0.27, 0.45, 0.54) + vec3(tone(lit_air)) * vec3(0.5, 0.8, 0.95)) * (0.55 + 0.55 * face); }
				if (how_style == 1 && !block && near.g > 0.015) {
					// Plasma: thin arcs that crawl along whatever blocks, and leave open air between them.
					float hug = smoothstep(0.02, 0.30, near.g) * (1.0 - smoothstep(0.42, 0.62, near.g)), n = smooth_noise(grid / vec2(9.0, 7.0) + vec2(clock * 0.9, -clock * 0.5)) + 0.5 * smooth_noise(grid / vec2(3.7, 3.1) - vec2(clock * 1.7, clock * 1.2));
					float arc = pow(clamp(1.0 - abs(n - 0.75) * 7.0, 0.0, 1.0), 3.0); result += (vec3(0.16, 0.55, 0.95) + lit_air * 0.6) * arc * hug * how_select * 1.7 * (0.75 + 0.25 * sin(clock * 11.0 + grid.x * 0.3));
				} else if (how_style == 2 && !block) {
					// Mist: lies on top of what one can stand on and spills over its edges.
					float lies = clamp(texture(sight_map, on_air + vec2(0.0, 5.0 / air_grain) / vec2(textureSize(sight_map, 0))).g - texture(sight_map, on_air - vec2(0.0, 5.0 / air_grain) / vec2(textureSize(sight_map, 0))).g, 0.0, 1.0);
					float roll_ = smooth_noise(grid / vec2(19.0, 6.0) + vec2(clock * 0.25, clock * 0.05)) * 0.65 + smooth_noise(grid / vec2(6.0, 3.0) - vec2(clock * 0.4, 0.0)) * 0.35; result = mix(result, vec3(0.20, 0.27, 0.31) * max(dusk, 0.25) + lit_air * 0.9, clamp(lies * 1.5 * (0.3 + 1.0 * roll_) * how_select, 0.0, 0.7));
				}
				if (block) { }
				else if (away > 0.0) result *= 1.0 - 0.30 * min(how_select, 1.0) * (1.0 - 0.6 * shines);
				else if (away == 0.0 && !block) result *= 1.0 - 0.06 * min(how_select, 1.0);
			} else if (how_select > 0.0 && how_mode == 2 && ground_known) {
				// Haze stands in the recesses and drains away from the ground one can use. Play matter that blocks nobody is thinly veiled.
				float clear_ = clamp(near.b * 1.25 + near.a * 0.8, 0.0, 1.0);
				if (away > 0.0) { extra = how_select * (0.30 + 0.42 * min(away, 1.0)) * (1.0 - 0.62 * clear_) * (1.0 - 0.6 * shines); extra_light = air_tint * 1.5 * dusk + lit_air * 0.55; }
				else if (!block && solid) { extra = how_select * 0.30 * (1.0 - shines); extra_light = air_tint * 1.5 * dusk + lit_air * 0.4; }
				if (block) { float top_ = float(texelFetch(ground_map, home - ivec2(0, 1), 0).r < 0.5) + 0.45 * float(texelFetch(ground_map, home - ivec2(0, 2), 0).r < 0.5); result += (vec3(0.10, 0.13, 0.13) + lit_air * 0.35 + base * 0.25) * min(top_, 1.0) * min(how_select, 1.2); }
			}
			if (away > 0.0) {
				float veil = (1.0 - exp(-thick * away * 1.15)) * (1.0 - 0.5 * shines);
				// The lamps light the room's own air. Past an opening there is only distance, so a view out is hazed and not flooded.
				float room = back && id == 0 ? 0.45 : 1.0; veil *= mix(0.72, 1.0, room);
				result = result * (1.0 - veil) + (air_tint * (0.45 + 0.75 * day) * dusk + lit_air * 1.25 * room) * veil * (vec3(1.0) - 0.35 * clamp(result, 0.0, 1.0));
			} else if (!solid && thick > 0.0) result += lit_air * (1.0 - exp(-thick * 0.14));
			result = mix(result, extra_light, clamp(extra, 0.0, 0.85));
			if (motes > 0.0 && !(play && solid)) for (int layer = 0; layer < 3; layer++) {
				// Pollen, ash or spores: each keeps to its own square of air, drifts there and turns in the light.
				float wide = layer == 0 ? 17.0 : layer == 1 ? 11.0 : 23.0, seed = float(layer) * 37.0; vec2 flow = grid + vec2(clock * (layer == 1 ? -1.1 : 0.7), clock * (layer == 2 ? -0.5 : 0.35)), box = floor(flow / wide);
				float a = noise(box + seed), b = noise(box + seed + 19.0); if (a > 0.05 + 0.20 * motes) continue;
				vec2 spot = (vec2(0.5) + 0.34 * vec2(sin(clock * (0.3 + b * 0.5) + a * 40.0), cos(clock * (0.22 + a * 2.0) + b * 31.0))) * wide, off = abs(floor(flow - box * wide) - floor(spot));
				float speck = off == vec2(0.0) ? 1.0 : off.x + off.y < 1.5 ? 0.13 : 0.0; if (speck > 0.0) result += lit_air * speck * (0.55 + 0.45 * sin(clock * (0.9 + b) + a * 60.0)) * (layer == 2 ? 2.6 : 1.7) * min(motes, 1.2);
			}
			if (how_mode == 4) {
				vec3 fact = block ? vec3(0.95, 0.34, 0.16) : play && id != 0 ? vec3(0.95, 0.85, 0.25) : sign_ ? vec3(0.20, 0.62, 0.80) : back && id != 0 ? vec3(0.16, 0.30, 0.62) : vec3(0.05, 0.07, 0.16);
				float pass_ = texelFetch(passage_map, home, 0).r; if (pass_ > 0.2 && !block) fact = pass_ > 0.7 ? vec3(0.30, 0.95, 0.45) : vec3(0.65, 0.95, 0.45);
				result = mix(vec3(tone(result)), fact, 0.72) * (0.45 + 0.75 * tone(result) + 0.25);
			}
		}
		if (how_damp > 0.0 && (back || kind < 0.45) && show == 0) {
			// Drops let go of the ledges over this place, each from its own spot and in its own time, and fall with the light in them.
			float under_ = -texelFetch(sheen, over, 0).g;
			if (under_ > 0.5 && under_ < 88.0) {
				float column = floor(point.x), ledge = floor(point.y) - under_, a = noise(vec2(column, ledge + 3.0)), b = noise(vec2(column + 17.0, ledge));
				if (a < 0.055 * how_damp) { float gone = mod(clock + b * 31.0, 0.9 + 4.0 * b), fell = 62.0 * gone * gone + 0.5, tail = 0.6 + 2.6 * gone; if (under_ < fell && under_ > fell - tail) result += (texelFetch(lit, over, 0).rgb * 1.1 + vec3(0.05, 0.06, 0.07) * day) * (1.0 - 0.5 * (fell - under_) / tail); }
			}
		}
		if (show == 4) result *= 12.0;
		// Keep hue when a cell runs out of range.
		float top = max(result.r, max(result.g, result.b)); if (top > 1.0) result = mix(result / top, vec3(1.0), clamp((top - 1.0) * 0.35, 0.0, 0.5));
		COLOR.rgb = result;
	}
}
