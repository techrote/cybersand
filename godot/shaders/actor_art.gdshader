shader_type canvas_item;
render_mode unshaded;
// Machine art. One opaque sprite sheet on the real part poses: height, polish and glow come from the second sheet.
// It only reads the World (cells, and the lighting pass's arriving light when that is on). It never writes to it, and
// nothing behind a machine can show through: the World picture itself is not sampled here.
uniform sampler2D sheet : filter_linear, repeat_disable;       // colour, coverage
uniform sampler2D detail : filter_linear, repeat_disable;      // height slope xy, polish, glow
uniform sampler2D cells : filter_nearest, repeat_disable;      // World materials
uniform sampler2D shading : filter_nearest, repeat_disable;    // material_shading.gd: kind and tint of each material
uniform sampler2D lit : filter_nearest, repeat_disable;        // from the lighting pass: lamp colour arriving at each cell
uniform sampler2D way : filter_nearest, repeat_disable;        // and the direction it comes from
uniform sampler2D lean_a : filter_nearest, repeat_disable;     // for each colour by itself, how much of it comes from where
uniform sampler2D lean_b : filter_nearest, repeat_disable;
uniform float gloss = 0.0;
uniform vec2 sheet_size = vec2(1.0);
uniform float twin = 0.0;                    // rows down to the motion-blurred copy
uniform vec2 world_origin = vec2(0.0);
uniform vec2 view_size = vec2(1.0);
uniform vec2 overlay_size = vec2(1.0);
uniform vec2 world_size = vec2(1.0);
uniform vec2 window_origin = vec2(0.0);
uniform vec2 window_size = vec2(1.0);
uniform bool cells_known = false;
uniform bool lamps = false;
uniform float lamp_colour = 1.0;             // how much lamp colour a machine may take
uniform float daylight = 1.0;
uniform float open_day = 1.0;                // the same without the floor that keeps a machine readable in the dark: water has no such floor
uniform float clock = 0.0;
uniform bool air_on = false;
uniform sampler2D air : filter_linear, repeat_disable;         // light hanging in the air of the lit window, a: how thick it is
uniform vec2 air_cells = vec2(1.0);          // cells that texture spans
uniform float air_thick = 0.0;
uniform float rim = 0.0;
uniform bool mirrored = false;               // the reflection under the machine, drawn only on open liquid
uniform float squeeze = 0.0;                 // above 0 the water shows its surroundings pressed together, see picture_finish.gdshader
varying flat vec3 state;                     // glow, wheel blur, coverage
varying vec2 place;
varying float under;                         // cells below the liquid surface at this machine; negative in air
varying flat int liquid;

int cell_id(ivec2 c) { return c.x < 0 || c.y < 0 || c.x >= int(world_size.x) || c.y >= int(world_size.y) ? 0 : int(texelFetch(cells, c, 0).r * 255.0 + 0.5); }
bool wet(int id) { if (id == 0) return false; if (id == 3) return true; float k = texelFetch(shading, ivec2(id, 0), 0).a; return k > 0.4 && k < 0.6; }
// The open surface in one column beside the machine, from its own height: up out of the liquid, or down to it.
vec2 surface(int x, int top, int bottom) {
	int id = cell_id(ivec2(x, top));
	if (wet(id)) {
		for (int k = 1; k < 120; k++) { int up = cell_id(ivec2(x, top - k)); if (!wet(up)) return vec2(float(top - k + 1), float(id)); }
		return vec2(float(top - 120), float(id));
	}
	for (int y = top; y < min(bottom, top + 90); y++) { id = cell_id(ivec2(x, y)); if (wet(id) && wet(cell_id(ivec2(x, y + 1)))) return vec2(float(y), float(id)); }
	return vec2(1e6, 0.0);
}
void vertex() {
	float packed = COLOR.r; state = vec3(mod(packed, 64.0) / 31.0, mod(floor(packed / 64.0), 64.0) / 63.0, floor(packed / 4096.0) / 63.0);
	int left = int(floor(COLOR.g / 4096.0)), right = int(mod(COLOR.g, 4096.0)), top = int(floor(COLOR.b / 4096.0)), bottom = int(mod(COLOR.b, 4096.0));
	place = world_origin + VERTEX * view_size / overlay_size; under = -1e4; liquid = 0;
	if (cells_known) {
		vec2 a = vec2(0.0), b = vec2(0.0);           // three columns a side, so one splashed cell does not move the line
		for (int k = 0; k < 3; k++) {
			vec2 l = surface(left - 2 - k * 2, top - 3, bottom + 6), r = surface(right + 2 + k * 2, top - 3, bottom + 6);
			if (l.x < 1e5) { a += vec2(l.x, 1.0); liquid = int(l.y); } if (r.x < 1e5) { b += vec2(r.x, 1.0); liquid = int(r.y); }
		}
		if (a.y + b.y > 0.0) {
			float l = a.y > 0.0 ? a.x / a.y : b.x / b.y, r = b.y > 0.0 ? b.x / b.y : l;
			float line = mix(l, r, clamp((place.x - float(left)) / max(float(right - left), 1.0), 0.0, 1.0)); under = place.y - line;
			if (mirrored) { place.y = squeeze > 0.0 && under < 0.0 ? line + (sqrt(1.0 - 0.34 * under) - 1.0) / 0.17 : line - under; VERTEX.y = (place.y - world_origin.y) * overlay_size.y / view_size.y; }
		}
	}
	COLOR = vec4(1.0);
}
// What a smooth part shows of the light that arrives: each colour by itself, from the side most of it comes from, so that a red
// lamp and a blue one on either side make two highlights and never one between them. Light from all round is only a sheen.
vec3 sheen_of(vec3 n, vec3 came, vec4 la, vec4 lb, float rough, float shine) {
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float e = came[k]; if (e < 0.01) continue; vec2 t = (k == 0 ? la.xy : k == 1 ? la.zw : lb.xy) / e; float one = clamp(length(t), 0.0, 1.0), a = rough * rough + 0.05 + 0.45 * (1.0 - one);
		vec3 h = normalize(normalize(vec3(t, 0.5)) + vec3(0.0, 0.0, 1.0)); vec2 q = (h.xy / h.z - n.xy / max(n.z, 0.2)) / a; float lobe = 1.0 / (1.0 + dot(q, q)); sum[k] = e * lobe * lobe * (0.35 + 0.65 * one) * 0.30 / (0.30 + a * a * 4.0);
	}
	sum *= shine * 15.0; return sum / (1.0 + 0.75 * max(sum.r, max(sum.g, sum.b)));
}
vec4 crisp(sampler2D from, vec2 t, vec2 w) { vec2 s = floor(t + 0.5); return textureLod(from, (s + clamp((t - s) / w, vec2(-0.5), vec2(0.5))) / sheet_size, 0.0); }
vec4 arriving(sampler2D from, vec2 p) {
	vec2 q = clamp(p - window_origin, vec2(1.0), window_size - vec2(3.0)) - vec2(0.5); ivec2 i = ivec2(floor(q)); vec2 f = fract(q);
	return mix(mix(texelFetch(from, i, 0), texelFetch(from, i + ivec2(1, 0), 0), f.x), mix(texelFetch(from, i + ivec2(0, 1), 0), texelFetch(from, i + ivec2(1, 1), 0), f.x), f.y);
}
void fragment() {
	vec2 t = UV * sheet_size, across = dFdx(t), down = dFdy(t), wx = dFdx(place), wy = dFdy(place);
	vec2 per_x = across / (abs(wx.x) > 1e-6 ? wx.x : 1.0), per_y = down / (abs(wy.y) > 1e-6 ? wy.y : 1.0);      // sheet texels for one cell along World x and y
	float ripple = 0.0;
	if (under > 0.2 || mirrored) { ripple = sin(place.y * 1.3 + clock * 2.6) * 0.22 + sin(place.y * 0.5 - clock * 1.7) * 0.18; t += per_x * ripple * clamp(mirrored ? 1.4 : under * 0.5, 0.0, 1.4); }
	vec2 w = max(abs(across) + abs(down), vec2(0.0001)); vec4 colour = vec4(0.0), fine = vec4(0.0);
	for (int k = 0; k < 4; k++) {                    // four taps inside the pixel: turned sprites stay crisp close up and steady far away
		vec2 o = across * (k == 0 ? -0.125 : k == 1 ? 0.375 : k == 2 ? -0.375 : 0.125) + down * (k == 0 ? -0.375 : k == 1 ? -0.125 : k == 2 ? 0.125 : 0.375);
		vec4 a = crisp(sheet, t + o, w), b = crisp(detail, t + o, w);
		if (state.y > 0.0) { vec2 u = t + o + vec2(0.0, twin); a = mix(a, crisp(sheet, u, w), state.y); b = mix(b, crisp(detail, u, w), state.y); }
		colour += vec4(a.rgb * a.a, a.a); fine += b * a.a;
	}
	if (colour.a < 0.01) discard;
	vec3 paint = colour.rgb / colour.a; fine /= colour.a; float cover = colour.a * 0.25 * state.z, glow = clamp(fine.a * state.x, 0.0, 1.5);
	vec2 tilt = fine.xy * 2.0 - vec2(1.0); tilt = vec2(dot(per_x, tilt) / max(length(per_x), 1e-4), dot(per_y, tilt) / max(length(per_y), 1e-4)); if (mirrored) tilt.y = -tilt.y;
	vec3 n = normalize(vec3(tilt, sqrt(max(1.0 - dot(tilt, tilt), 0.06)))); const vec3 KEY = vec3(-0.419, -0.698, 0.581);
	float key = clamp(dot(n, KEY) / KEY.z, 0.0, 1.5); key = floor((0.34 + 0.66 * key) * 6.0 + 0.5) / 6.0;                       // a few flat tones, like the paint itself
	vec3 shade = mix(vec3(0.86, 0.94, 1.08), vec3(1.05, 1.01, 0.93), clamp(key, 0.0, 1.0)), result = paint * key * shade * daylight;
	if (lamps) {
		// The same lamps as the walls, held back so a machine keeps its own colour and is never lost in the dark or blown out.
		vec3 in_ = arriving(lit, place).rgb * lamp_colour; vec3 from = arriving(way, place).xyz; from /= max(length(from), 1e-3); float peak = max(in_.r, max(in_.g, in_.b));
		in_ = mix(vec3(peak), in_, 0.72); float face = max(dot(n, from), 0.0);
		vec3 add = paint * in_ * (0.45 + 2.3 * face) + in_ * pow(max(dot(n, normalize(from + vec3(0.0, 0.0, 1.0))), 0.0), 8.0 + 40.0 * fine.b) * fine.b * 0.55;
		if (gloss > 0.0) {
			// Two lamps of two colours give a body two sides. Polished plates on it catch each of them where they face it.
			vec4 la = arriving(lean_a, place) * lamp_colour, lb = arriving(lean_b, place); lb.xy *= lamp_colour; vec3 came = arriving(lit, place).rgb * lamp_colour, falls = max(vec3(dot(n.xy, la.xy), dot(n.xy, la.zw), dot(n.xy, lb.xy)) + n.z * lb.z * came, vec3(0.0)); falls = mix(vec3(max(falls.r, max(falls.g, falls.b))), falls, 0.85);
			add = paint * (in_ * 0.38 + falls * 2.55) + sheen_of(n, came, la, lb, mix(0.62, 0.24, fine.b), (0.03 + 0.24 * fine.b * fine.b) * gloss) * mix(vec3(1.0), paint / max(max(paint.r, max(paint.g, paint.b)), 0.05), 0.35);
		}
		result += add * (vec3(1.0) - 0.55 * clamp(result, 0.0, 1.0));
	}
	if (air_on && !mirrored) {
		// Light from behind catches whatever turns away from the viewer, on the side it comes from. And there is air in front.
		vec4 hung = texture(air, (place - window_origin) / air_cells); vec2 out_ = n.xy; float steep = smoothstep(0.35, 0.95, length(out_));
		vec3 behind = texture(air, (place + out_ * 7.0 - window_origin) / air_cells).rgb; result += behind * (0.30 + paint * 1.1) * steep * rim * (1.0 - 0.6 * clamp(max(result.r, max(result.g, result.b)), 0.0, 1.0));
		result += hung.rgb * (1.0 - exp(-hung.a * air_thick * 0.14));
	}
	if (under > -1e3) {
		vec3 tint = liquid > 0 ? texelFetch(shading, ivec2(liquid, 3), 0).rgb : vec3(0.32, 0.65, 1.0);
		float line = under + sin(place.x * 0.8 + clock * 2.2) * 0.22 + sin(place.x * 0.31 - clock * 1.3) * 0.25;
		// What light there is here, of the day and of the lamps. Water has none of its own: in the dark it is as dark as all else.
		vec3 came = lamps ? arriving(lit, place).rgb * lamp_colour : vec3(0.0);
		if (line > 0.0) {
			// Below: the liquid's colour closes in with depth, light arrives in slow bands.
			float deep = 1.0 - exp(-line * 0.085); float net = 0.5 + 0.5 * sin(place.x * 0.7 + sin(place.y * 0.6 + clock) * 1.9 + clock * 0.8);
			float grey = dot(result, vec3(0.3, 0.59, 0.11)); result = mix(result, vec3(grey), 0.35) * mix(vec3(0.72, 0.86, 0.98), tint, 0.65); result = mix(result * 1.15, tint * (0.27 * open_day + 0.34 * came), 0.26 + 0.36 * deep) + tint * net * net * (0.08 * open_day + 0.20 * came) * (1.0 - 0.7 * deep);
		} else if (line > -3.2) result *= mix(vec3(0.70, 0.76, 0.86), vec3(1.0), clamp(-line / 3.2, 0.0, 1.0));                  // a wet band just above
		float broken = 0.5 + 0.5 * sin(floor(place.x * 1.5) * 2.3 + floor(clock * 5.0) * 1.7);
		float high = 0.34 + 0.30 * broken;
		if (abs(line) < high) {
			if (!lamps) result = mix(result, mix(tint, vec3(1.0), 0.72), 0.82);
			else {
				// A lip of water drawn up against the body: clear at its foot, where the wet body shows through, and broken to white
				// along its crest. White water scatters what falls on it from all sides and has no light of its own. Its slope turns
				// with the ripple, so lamps run along it, and it is never one flat tone.
				float rise = -line / high, crest = smoothstep(-0.35, 0.85, rise + 0.35 * sin(floor(place.x * 2.0) * 1.9 - clock * 3.1));
				vec4 la = arriving(lean_a, place) * lamp_colour, lb = arriving(lean_b, place); lb.xy *= lamp_colour;
				vec3 lip = normalize(vec3(cos(place.x * 0.8 + clock * 2.2) * 0.45, -0.25 - 0.70 * rise, 0.70)), falls = max(vec3(dot(lip.xy, la.xy), dot(lip.xy, la.zw), dot(lip.xy, lb.xy)) + lip.z * lb.z * came, vec3(0.0));
				vec3 white = mix(tint, vec3(1.0), 0.30 + 0.45 * crest) * (0.42 * open_day + 0.30 * came + 1.9 * falls);
				result = mix(result * mix(vec3(0.58, 0.68, 0.80), tint, 0.35), white, 0.22 + 0.50 * crest) + sheen_of(lip, came, la, lb, 0.24, 0.24) * mix(tint, vec3(1.0), 0.75);
			}
		}
	}
	result = mix(result, paint * (0.75 + 0.55 * glow) + vec3(0.10) * glow, clamp(glow, 0.0, 1.0) * (under > 0.0 ? 0.75 : 1.0));
	float top = max(result.r, max(result.g, result.b)); if (top > 1.0) result = mix(result / top, vec3(1.0), clamp((top - 1.0) * 0.3, 0.0, 0.45));
	if (mirrored) {
		// Seen only on the liquid itself, fading with depth.
		if (under > 0.0 || !cells_known || !wet(cell_id(ivec2(floor(place))))) discard;
		cover *= 0.42 * clamp(1.0 + under / 26.0, 0.0, 1.0);
	}
	COLOR = vec4(result, cover);
}
