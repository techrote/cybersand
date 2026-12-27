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

// A factory edge next to air is still coated. Only the boundary that
// used to meet another painted cell can expose the underlying material.
float torn(vec2 neighbour) {
	if (owner_at(neighbour) == slot) return 0.0;
	return float(any(greaterThan(texture(unbroken, neighbour/extent).rb, vec2(0.0))));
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
		if (owner_at(source)!=slot) continue;
		vec2 d = source-point;
		float r2 = dot(d,d);
		float rim = max(0.0,1.0-r2/1600.0);
		sum += lamp.rgb * rim*rim / (1.0+r2/520.0);
	}
	return sum/(1.0 + 1.35*max(sum.r,max(sum.g,sum.b)));
}

void fragment() {
	vec2 point = floor(UV * extent) + vec2(0.5);
	if (slot != owner_at(point)) discard;
	vec4 c = texture(TEXTURE, point/extent);
	if (c.a <= 0.0) discard;
	vec3 colour = c.rgb / c.a;
	mat2 spin = mat2(pose.zw,vec2(-pose.w,pose.z));
	// Expose base stock only along the torn edge, keeping panel markings,
	// glowing tubes and directional finishes pinned to their source cells.
	vec2 normal = vec2(
		torn(point+vec2(1,0)) - torn(point-vec2(1,0)),
		torn(point+vec2(0,1)) - torn(point-vec2(0,1)));
	if (normal != vec2(0.0)) {
		float id = dot(round(texture(unbroken, point/extent).rb * 255.0),vec2(1.0,256.0));
		vec3 base = texture(stock,vec2(0.5,(id+0.5)/float(textureSize(stock,0).y))).rgb;
		float key = dot(spin * normalize(normal),vec2(-0.42,-0.78));
		if (id == 314.0 || id == 317.0) base = vec3(0.79,0.37,0.14);
		colour = mix(colour,base * (0.72 + 0.57 * key),0.75);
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
