extends RefCounted
## The World's own palette program, reading one loose piece instead of the World.
## Derived from material_palette.gdshader at load, so there is one material programme, not two.
const PALETTE := "res://shaders/material_palette.gdshader"
const HEAD := """
// ---- loose piece variant (workbench_piece_shader.gd)
uniform sampler2D piece_cells : filter_nearest, repeat_disable;    // RGBA8, native render_cells: ID low byte, condition, ID high byte, opaque
int piece_material_id(vec4 sample_value) {
	return int(round(sample_value.r * 255.0)) + 256 * int(round(sample_value.b * 255.0));
}
uniform ivec2 piece_size = ivec2(1);
uniform ivec2 piece_origin = ivec2(0);      // World cell where local (0,0) was authored
"""
const AT := """{
	ivec2 at = ivec2(floor(pixel)) - piece_origin;
	if (at.x < 0 || at.y < 0 || at.x >= piece_size.x || at.y >= piece_size.y) return 0;
	return piece_material_id(texelFetch(piece_cells, at, 0));
}"""
const TAIL := """
uniform sampler2D start_cells : filter_nearest, repeat_disable;    // RGBA8, same layout as the authored World
uniform sampler2D shading : filter_nearest, repeat_disable;        // CyberMaterialShading, seven texels a material
uniform sampler2D optics : filter_nearest, repeat_disable;         // CyberMaterialOptics, one texel a material
uniform sampler2D piece_lit : filter_nearest, repeat_disable;
uniform sampler2D piece_way : filter_nearest, repeat_disable;
uniform sampler2D piece_lean_a : filter_nearest, repeat_disable;   // for each colour by itself, how much of it comes from where
uniform sampler2D piece_lean_b : filter_nearest, repeat_disable;
uniform sampler2D surfaces : filter_nearest, repeat_disable;       // material_surface.gd
uniform float piece_gloss = 0.0;                  // 0: one direction and one highlight for all light, as before
uniform bool piece_placed = false;          // false: the origin is not known. No looks and no fresh faces
uniform vec2 pose_origin = vec2(0.0);       // World cells, this frame's drawn pose
uniform vec2 pose_axis = vec2(1.0, 0.0);
uniform bool piece_lamps = false;
uniform vec2 piece_window_origin = vec2(0.0);
uniform vec2 piece_window_size = vec2(1.0);
uniform float piece_relief = 0.0;                 // the lighting panel's own strengths; all zero on Compatibility
uniform float piece_surface = 0.0;
uniform float piece_shadow = 0.0;
uniform float piece_light = 0.0;
uniform float piece_ambient = 1.0;
uniform float piece_fresh_strength = 1.0;
uniform float piece_rim = 0.0;                    // edge light, as on the World it broke from
uniform int piece_mark = 0;                       // the lighting panel's marking: 1 and 4 say that this body blocks, 5 that it is a deck or ladder
uniform float piece_select = 0.0;
vec2 turned(vec2 v) { return v.x * pose_axis + v.y * vec2(-pose_axis.y, pose_axis.x); }
// Only a break through a continuous substrate strips the finish. A gap in
// the drawing, a painted outer edge or a support of another material is a seam.
float fresh_face(ivec2 authored, int id) {
	if (!piece_placed || piece_material_id(texelFetch(start_cells, authored, 0)) != id) return 0.0;
	float seen = 0.0; ivec2 last = ivec2(world_size_px) - ivec2(1);
	for (int k = 0; k < 4; k++) {
		ivec2 step_to = k == 0 ? ivec2(1, 0) : k == 1 ? ivec2(-1, 0) : k == 2 ? ivec2(0, 1) : ivec2(0, -1);
		for (int r = 1; r <= 2; r++) {
			ivec2 to = authored + step_to * r;
			int other = sampled_material_id(vec2(to), false);
			if (other == id) continue;
			if (other != 0 || to.x < 0 || to.y < 0 || to.x > last.x || to.y > last.y) break;
			if (piece_material_id(texelFetch(start_cells, to, 0)) != id) break;
			if (r == 1) return 1.0;
			seen = 0.5;
		}
	}
	return seen;
}
// A narrow rim at the new edge. Keep coloured alloys, expose pale end grain
// and scatter more light along the edge of a pane than through the face.
vec4 broken_edge(vec4 bare, int id, vec2 cell) {
	float grit = cheap_hash(cell + vec2(91.0, 17.0));
	if (id == 35 || id == 55 || id == 71 || id == 72 || (id >= 120 && id <= 124) || id == 310 || id == 315) {
		bare.rgb = mix(bare.rgb, vec3(0.73, 0.96, 1.0), 0.53 + grit * 0.39);
		bare.a = max(bare.a, 0.79);
	} else if (id == 74 || id == 314 || id == 317) {
		bare.rgb = mix(vec3(0.32,0.10,0.045),vec3(1.0,0.64,0.21),grit);
	} else if (id == 311 || id == 31 || id == 58 || id == 312) {
		// Coarse inclusions on the fracture plane, attached to the slab.
		float stone = cheap_hash(floor((cell+grit)/3.0));
		bare.rgb *= 0.35 + 1.22*stone + 0.28*grit;
	} else if (id == 7 || id == 46 || (id >= 81 && id <= 94)) {
		float fibre = cheap_hash(vec2(floor(cell.x / 5.0), cell.y));
		bare.rgb = mix(bare.rgb, vec3(0.96, 0.69, 0.39), 0.24 + fibre * 0.51);
	} else if (id == 28 || (id >= 50 && id <= 54) || (id >= 62 && id <= 69) ||
			(id >= 76 && id <= 80) || (id >= 113 && id <= 119 && id != 116)) {
		bare.rgb = mix(bare.rgb, vec3(0.91, 0.94, 0.96), 0.18 + 0.5 * grit * grit);
	} else {
		bare.rgb *= 0.92 + grit * 0.62;
	}
	return bare;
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
// The four surfaces a coherent material can have, from skin_at in material_relief.compute.txt.
vec2 piece_skin(int k, vec2 p, float s) {
	if (k == 9) { float n = value_noise(vec2(p.x / (s * 5.0), p.y * 0.9)); return vec2((n - 0.5) * 1.5 + (cheap_hash(vec2(floor(p.x / (s * 3.0)), p.y)) > 0.965 ? 0.9 : 0.0), value_noise(p / (s * 4.0)) - 0.5); }
	if (k == 10) { float n = fbm3(p / s); return vec2((n - 0.5) * 2.4 - (cheap_hash(p + vec2(8.0, 2.0)) > 0.965 ? 0.7 : 0.0), value_noise(p / (s * 1.8) + vec2(3.0, 60.0)) - 0.5); }
	if (k == 17) {
		float n = fbm3(p / (s * 1.6)), pore = cheap_hash(p + vec2(31.0, 2.0)), crack = abs(fbm3(p / (s * 3.6) + vec2(12.0, 80.0)) - 0.5); vec2 t = mod(p, vec2(s * 5.0, s * 4.0)) - vec2(4.0, 4.0);
		return vec2((n - 0.5) * 1.5 - (pore > 0.975 ? 0.9 : 0.0) - (crack < 0.006 ? 1.0 : 0.0) - (dot(t, t) < 3.0 ? 0.8 : 0.0) - (mod(p.y, s * 4.0) < 1.0 ? 0.45 : 0.0), value_noise(p / vec2(s * 0.7, s * 4.0)) - 0.5);
	}
	if (k == 18) { float y = p.y + (value_noise(vec2(p.x / (s * 5.0), p.y / (s * 2.0))) - 0.5) * s * 3.0, r = value_noise(vec2(p.x / (s * 7.0), y * 0.75)); return vec2((r - 0.5) * 1.9, value_noise(vec2(p.x / (s * 8.0), y / 3.0)) - 0.5); }
	return vec2(0.0);
}
// Let the real cut silhouette cast onto whatever is behind it. One pass,
// including internal gaps and chipped edges. Never shade a box around the
// piece or a location vacated by the body on the last completed turn.
void vertex() {
	vec2 pad = sign(UV - vec2(0.5)) * (piece_shadow > 0.0 ? 3.0 : 0.0);
	VERTEX += pad;
	UV += pad / vec2(piece_size);
}
vec4 piece_at(ivec2 p) {
	if (p.x < 0 || p.y < 0 || p.x >= piece_size.x || p.y >= piece_size.y) return vec4(0.0);
	return texelFetch(piece_cells, p, 0);
}
vec4 dressed_face(ivec2 local, vec4 own, int id) {
	ivec2 authored = piece_origin + local;
	vec2 cell = vec2(authored);
	vec4 colour = material_colour(id, own.g, cell, false);
	bool hard = is_relief_solid(id) || id >= FIRST_STATE_LOOK;
	// Retain the visible state of burning or active cells.
	float raw = hard && own.g <= 0.002 ? fresh_face(authored, id) * piece_fresh_strength : 0.0;
	if (raw > 0.0) {
		int flair; vec4 bare = material_base_colour(id, own.g, cell, flair);
		colour = mix(colour, broken_edge(bare, id, cell), raw);
	}
	vec3 base = colour.rgb;
	if (piece_relief > 0.0 || piece_light > 0.0) {
		vec4 body = texelFetch(shading, ivec2(id, 1), 0), tint = texelFetch(shading, ivec2(id, 3), 0), a = texelFetch(shading, ivec2(id, 5), 0), b = texelFetch(shading, ivec2(id, 6), 0);
		vec2 slope = vec2(0.0); int look = look_row(cell, id); float tone = 1.0, warm = 0.0;
		for (int k = 1; k <= 2; k++) {
			float w = k == 1 ? 0.6 : 0.28;
			slope.x += w * float(sampled_material_id(cell - vec2(float(k), 0.0), false) == 0) - w * float(sampled_material_id(cell + vec2(float(k), 0.0), false) == 0);
			slope.y += w * float(sampled_material_id(cell - vec2(0.0, float(k)), false) == 0) - w * float(sampled_material_id(cell + vec2(0.0, float(k)), false) == 0);
		}
		if (piece_surface > 0.0 && hard) {
			int k = look != 0 && look != id ? 0 : int(a.x + 0.5);
			if (k > 0) {
				vec2 h = piece_skin(k, cell, a.y); tone += h.x * a.w; warm = h.y * b.w;
				slope += vec2(piece_skin(k, cell + vec2(1.0, 0.0), a.y).x - piece_skin(k, cell - vec2(1.0, 0.0), a.y).x, piece_skin(k, cell + vec2(0.0, 1.0), a.y).x - piece_skin(k, cell - vec2(0.0, 1.0), a.y).x) * 0.5 * a.z;
			}
			tone *= 1.0 + b.y * ((fbm3(cell / 47.0 + vec2(float(id))) - 0.5) * 1.5 + (value_noise(cell / 13.0 + vec2(float(id), 9.0)) - 0.5) * 0.5);
			tone = mix(1.0, tone, piece_surface * (1.0 - raw));
			base *= max(tone, 0.0) * (vec3(1.0) + warm * min(piece_surface, 1.0) * vec3(0.22, 0.02, -0.20));
		}
		vec3 normal = normalize(vec3(-turned(clamp(slope, vec2(-1.6), vec2(1.6)) * mix(1.0, body.x, 0.5)) * piece_relief, 1.0));
		vec3 result = base * piece_ambient;
		result *= 1.0 + clamp(dot(normal.xy, vec2(-0.42, -0.78)), -0.55, 0.65) * 0.62 * piece_relief;
		if (piece_lamps && piece_light > 0.0) {
			// The light arriving at the World cell under this cell's own centre, so a cell is piece_lit as one.
			ivec2 q = ivec2(clamp(pose_origin + turned(vec2(local) + vec2(0.5)) - piece_window_origin, vec2(1.0), piece_window_size - vec2(2.0)));
			vec3 arriving = texelFetch(piece_lit, q, 0).rgb, direction = texelFetch(piece_way, q, 0).xyz;
			vec3 add = base * 2.3 * arriving * max(dot(normal, direction), 0.0) * 1.45;
			if (piece_gloss > 0.0) {
				// The piece keeps the finish it had in the wall, and it turns with the piece. A raw break is rough and has none.
				vec4 la = texelFetch(piece_lean_a, q, 0), lb = texelFetch(piece_lean_b, q, 0), s0 = look != 0 && look != id ? texelFetch(surfaces, ivec2(look, 2), 0) : texelFetch(surfaces, ivec2(id, 0), 0);
				float metal = s0.z * (1.0 - 0.5 * raw); vec3 falls = max(vec3(dot(normal.xy, la.xy), dot(normal.xy, la.zw), dot(normal.xy, lb.xy)) + normal.z * lb.z * arriving, vec3(0.0)), own_ = base / max(max(base.r, max(base.g, base.b)), 0.02);
				add = base * 2.3 * falls * 1.45 * (1.0 - 0.38 * metal) + sheen_of(normal, arriving, la, lb, mix(s0.x, 0.72, raw), s0.y * piece_gloss * (1.0 - 0.6 * raw)) * mix(vec3(1.0), mix(mix(tint.rgb, own_, 0.6), vec3(1.0), 0.12), metal);
			} else {
			float glint = pow(max(dot(normal, normalize(normalize(direction + vec3(0.0, 0.0, 0.0001)) + vec3(0.0, 0.0, 1.0))), 0.0), 6.0 + 70.0 * body.z * body.z);
			add += arriving * mix(vec3(1.0), tint.rgb, body.w) * glint * body.y * 0.75;
			}
			if (tint.a > 0.0) add += arriving * tint.rgb * tint.a * 0.22;
			result += add * piece_light * (vec3(1.0) - 0.62 * clamp(result, 0.0, 1.0));
		}
		if (piece_rim > 0.0 || piece_mark > 0) {
			// Loose matter in Play is as solid as the wall it left, so it keeps that wall's tone and outline. Rear debris has neither.
			float face = 0.0; for (int k = 1; k <= 3; k++) for (int d = 0; d < 4; d++) { vec2 q = d == 0 ? vec2(1.0, 0.0) : d == 1 ? vec2(-1.0, 0.0) : d == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0); if (sampled_material_id(cell + q * float(k), false) == 0) face = max(face, k == 1 ? 1.0 : k == 2 ? 0.45 : 0.2); }
			vec3 near_light = piece_lamps ? texelFetch(piece_lit, ivec2(clamp(pose_origin + turned(vec2(local) + vec2(0.5)) - piece_window_origin, vec2(1.0), piece_window_size - vec2(2.0))), 0).rgb : vec3(0.0);
			result += (near_light * (0.30 + base) + vec3(0.035, 0.045, 0.05) * smoothstep(0.0, 0.35, piece_ambient)) * face * piece_rim * (1.0 - 0.6 * clamp(result, 0.0, 1.0));
			if (piece_mark == 1) result = mix(result, (vec3(0.26, 0.42, 0.50) + near_light * 0.8) * (0.5 + 0.5 * face), clamp(piece_select * (0.13 + 0.45 * face), 0.0, 0.85));
			if (piece_mark >= 4) { float grey = dot(result, vec3(0.30, 0.59, 0.11)); result = mix(vec3(grey), piece_mark == 5 ? vec3(0.30, 0.95, 0.45) : vec3(1.0, 0.52, 0.22), 0.72) * (0.70 + 0.75 * grey); }
		}
		float top = max(result.r, max(result.g, result.b)); if (top > 1.0) result = mix(result / top, vec3(1.0), clamp((top - 1.0) * 0.35, 0.0, 0.5));
		base = result;
	}
	return vec4(base, colour.a);
}
void fragment() {
	vec2 p = UV * vec2(piece_size);
	ivec2 local = ivec2(floor(p));
	vec4 own = piece_at(local);
	int id = piece_material_id(own);
	if (id != 0) {
		COLOR = dressed_face(local, own, id);
	} else {
		if (piece_shadow <= 0.0) discard;
		// Keep the direction fixed in the room as a beam rotates. The
		// narrow contact edge is darker than its two-cell projected fringe.
		vec2 axis_y = vec2(-pose_axis.y, pose_axis.x);
		vec2 away = vec2(1.24, 2.34);
		vec2 shift = vec2(dot(away, pose_axis), dot(away, axis_y));
		int caster = piece_material_id(piece_at(ivec2(floor(p - shift * 0.41))));
		float coverage = 0.70;
		if (caster == 0) {
			caster = piece_material_id(piece_at(ivec2(floor(p - shift))));
			coverage = 0.38;
		}
		// On the lit side retain a thin contact edge, even when the
		// rear panel and the physical beam use identical paint.
		if (caster == 0) {
			caster = piece_material_id(piece_at(ivec2(floor(p + shift * 0.28))));
			coverage = 0.30;
		}
		if (caster == 0) discard;
		float stops = caster < textureSize(optics, 0).x ? texelFetch(optics, ivec2(caster, 0), 0).r : 1.0;
		if (stops > 0.05) coverage *= stops;
		COLOR = vec4(0.01, 0.022, 0.032, coverage * min(1.0,piece_shadow));
	}
}
"""

static func _swap(code: String, signature: String, body: String) -> String:
	var at := code.find(signature)
	if at < 0 or code.find(signature,at+1) >= 0: return ""
	var from := code.find("{",at); var depth := 0; var i := from
	while i < code.length():
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0: return code.substr(0,from)+body+code.substr(i+1)
		i += 1
	return ""

const FAST_TAIL := """
vec4 dressed_face(ivec2 local, vec4 own, int id) {
	return material_colour(id, own.g, vec2(piece_origin + local), false);
}
void fragment() {
	vec2 p = UV * vec2(piece_size);
	ivec2 local = ivec2(floor(p));
	vec4 own = texelFetch(piece_cells, local, 0);
	int id = piece_material_id(own);
	if (id == 0) discard;
	COLOR = dressed_face(local, own, id);
}
"""

static func code() -> String:
	var route := str(ProjectSettings.get_setting("cybersand/web_presentation_route","web-balanced")) if OS.has_feature("web") else ""
	return code_for_route(load(PALETTE),route)

static func code_for_route(source: Shader, route: String) -> String:
	var text: String = source.get_meta(&"cyber_palette_source",source).code
	var fast := route == "web-fast"
	if fast or route == "web-balanced":
		text = load("res://scripts/web_palette.gd").program(text,fast)
	# Breakable can detach the building families too. Only the cell sampler changes.
	if not fast: text = _swap(text,"int sampled_material_id(vec2 pixel, bool previous_snapshot)",AT)
	if text.is_empty(): return ""
	var cut := text.find("void fragment() {")
	if cut < 0: return ""
	# Foreground inserts its opacity and actor cues at the same dressed_face
	# call in both paths. Fast needs the pose uniforms but no adjacent samples.
	var tail := TAIL.get_slice("float fresh_face(",0)+FAST_TAIL if fast else TAIL
	text = text.substr(0,cut)+tail
	var first := text.find("uniform ")
	return text.substr(0,first)+HEAD+text.substr(first)
