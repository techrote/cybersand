shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The texture is the original, lit material bake. R and B in the owner grid
// are the low and high bytes of a drawing slot, not a material/cell flag.
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform sampler2D unbroken : filter_nearest, repeat_disable;
uniform sampler2D stock : source_color, filter_nearest, repeat_disable;
uniform sampler2D caster : filter_linear, repeat_disable;
uniform sampler2D lamps : filter_nearest, repeat_disable;
uniform float strength = 0.0;
uniform bool shadows = false;
uniform float depth = 0.0;
uniform float haze = 0.0;
uniform float slot = -1.0;
uniform vec2 play_shift;
uniform vec2 extent;
uniform vec4 pose;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float owner_at(vec2 at) {
	return dot(round(texture(owners, at/extent).rb * 255.0), vec2(1.0,256.0));
}

// Displace only the cut between two *moving* faces. Evaluate in the
// original material lattice on both sprites, so every paint sample has
// one destination. A fixed wall, a kept opening or blast scar never lends
// a pixel. The carrier still moves on its exact Play pose.
bool released(float id) {
	return id > 0.0 && id < 65535.0;
}

float grain(float p) {
	float f = fract(p * 0.1031);
	f *= f + 33.33;
	return fract(f * (f + f));
}

// Long wandering split with shorter steps at courses and torn strands.
// Maximum throw 16 source cells (also the sprite overscan).
float split_offset(float p) {
	float q = p / 31.0;
	float a = floor(q);
	float bend = mix(grain(a), grain(a + 1.0), fract(q));
	return round((bend - 0.5) * 18.0 + (grain(floor(p/7.0)+41.0)-0.5)*10.0
		+ (grain(floor(p/2.0)+91.0)-0.5)*4.0);
}

vec2 tear(vec2 p) {
	return vec2(split_offset(p.y), round(split_offset(p.x+272.0)*0.65));
}

float carrier(vec2 p, float home, vec2 shear) {
	if (!released(home)) return home;
	vec2 along = vec2(shear.x,0.0);
	float across = owner_at(p+along);
	if (home == across || !released(across)) {
		along = vec2(0.0,shear.y);
		across = owner_at(p+along);
	}
	// Do not dislodge thin struts or bridge a missing/anchored strip.
	if (home == across || !released(across)) return home;
	if (owner_at(p - sign(along)*16.0) != home || owner_at(p + sign(along)*16.0) != across) return home;
	for (float i=4.0; i<abs(along.x+along.y); i+=4.0) {
		float mid = owner_at(p+sign(along)*i);
		if (mid!=home && mid!=across) return home;
	}
	return across;
}

// Where one face stays on a jamb or was lost, spall only the free
// face. A four-cell sample can find even a single surviving post. Test
// the original paint on both sides so an outside factory rim stays clean.
bool spalled(vec2 p, vec2 d, float reach) {
	for (float i=0.0; i<reach; i+=4.0) {
		vec2 sample_at = p+d*min(i+4.0,reach);
		float here = owner_at(sample_at);
		if (here==slot) continue;
		if (released(here)) return false;
		return any(greaterThan(texture(unbroken,sample_at/extent).rb,vec2(0.0)));
	}
	return false;
}

// Keep the factory rim next to air. A real tear through stock exposes
// the substrate and the inside of a cable, even under a painted finish.
float bevel(vec2 p, vec2 d, vec2 shear, float reach) {
	vec2 end = p+d*reach;
	float far_id = owner_at(end);
	if (carrier(end,far_id,shear) == slot) return 0.0;
	if (all(equal(texture(unbroken,end/extent).rb,vec2(0.0)))) return 0.0;
	return 1.0;
}

vec3 glow_at(vec2 point) {
	ivec2 home = ivec2(point)/16;
	vec3 sum = vec3(0.0);
	for (int y=-2; y<=2; ++y) for (int x=-2; x<=2; ++x) {
		ivec2 bin = home+ivec2(x,y);
		if (any(lessThan(bin,ivec2(0))) || any(greaterThanEqual(bin,textureSize(lamps,0)))) continue;
		vec4 lamp = texelFetch(lamps,bin,0);
		if (dot(lamp.rgb,vec3(1.0)) < 0.004) continue;
		vec2 source = vec2(bin*16)+vec2(mod(lamp.a,16.0),floor(lamp.a/16.0))+0.5;
		if (carrier(source,owner_at(source),tear(source))!=slot) continue;
		vec2 d = source-point;
		float r2 = dot(d,d);
		float rim = max(0.0,1.0-r2/1600.0);
		sum += lamp.rgb * rim*rim / (1.0+r2/520.0);
	}
	return sum/(1.0 + 1.35*max(sum.r,max(sum.g,sum.b)));
}

void fragment() {
	vec2 point = floor(UV * extent) + vec2(0.5);
	float home = owner_at(point);
	if (!released(home)) discard;
	vec4 c = texture(TEXTURE, point/extent);
	if (c.a <= 0.0) discard;
	vec3 colour = c.rgb / c.a;
	mat2 spin = mat2(pose.zw,vec2(-pose.w,pose.z));
	vec2 shear = tear(point);
	if (carrier(point,home,shear)!=slot) discard;
	// The same displacement applies along a whole source row/column.
	// Restrict the four bevel probes to cells close to a split.
	vec2 x = vec2(1,0);
	vec2 y = vec2(0,1);
	if (home!=slot || owner_at(point+x*16.0)!=slot || owner_at(point-x*16.0)!=slot
			|| owner_at(point+y*16.0)!=slot || owner_at(point-y*16.0)!=slot) {
		float id = dot(round(texture(unbroken, point/extent).rb * 255.0),vec2(1.0,256.0));
		bool wire = id==74.0 || id==314.0 || id==317.0;
		bool glass = id==35.0 || id==71.0 || id==72.0 || id==310.0 || id==315.0;
		float chip = grain(dot(floor(point*0.5),vec2(1.0,73.0)));
		if (home==slot && !wire && (
				spalled(point,x*sign(shear.x),min(9.0,abs(shear.x))) ||
				spalled(point,y*sign(shear.y),min(6.0,abs(shear.y))))) discard;
		float reach = wire ? 5.0 : (glass ? 1.0 : floor(1.5+chip*3.0));
		vec2 normal = vec2(bevel(point,x,shear,reach)-bevel(point,-x,shear,reach),
			bevel(point,y,shear,reach)-bevel(point,-y,shear,reach));
		if (normal!=vec2(0.0)) {
			vec3 base = texture(stock,vec2(0.5,(id+0.5)/float(textureSize(stock,0).y))).rgb;
			float key = dot(spin * normalize(normal),vec2(-0.42,-0.78));
			if (wire) base = vec3(0.94,0.44,0.15);
			if (glass) base = vec3(0.70,0.95,1.0);
			colour = mix(colour,base*(0.54+chip*0.47+key*0.52),0.87);
		}
	}
	if (strength > 0.0) {
		vec3 light = glow_at(point);
		colour += strength*light*(2.6*colour + vec3(0.075))*(vec3(1.0)-0.62*colour);
		float top = max(colour.r,max(colour.g,colour.b));
		if (top>1.0) colour = mix(colour/top,vec3(1.0),clamp((top-1.0)*0.35,0.0,0.5));
	}
	if (shadows) {
		vec2 world = pose.xy + spin * point + play_shift;
		vec2 away = vec2(0.45,0.88) * (5.6 + depth*4.1);
		float shade = texture(caster,(world-away*0.63)/extent).a * 0.45
			+ texture(caster,(world-away)/extent).a * 0.35
			+ texture(caster,(world-away*1.27)/extent).a * 0.20;
		colour *= vec3(1.0) - vec3(0.63,0.55,0.46)*shade;
	}
	colour = mix(colour,vec3(0.055,0.105,0.15),haze);
	COLOR = vec4(colour*tint.rgb,1.0) * (c.a*tint.a);
}
