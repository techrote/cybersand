shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Same 16-cell bins and source traits as material_relief. Bake only the
// Scripted fixtures, once. The moving room no longer lives on the static
// lighting grid, and Effects alone does not contribute room lights.
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D shading : filter_nearest, repeat_disable;
uniform sampler2D finishes : filter_nearest, repeat_disable;
uniform sampler2D look_lut : filter_nearest, repeat_disable;
uniform bool dressed = false;

void fragment() {
	ivec2 start = ivec2(FRAGCOORD.xy)*16;
	vec3 colour = vec3(0.0);
	vec2 centre = vec2(0.0);
	float total = 0.0;
	for (int y = 0; y < 16; ++y) for (int x = 0; x < 16; ++x) {
		ivec2 at = start + ivec2(x,y);
		ivec3 cell = ivec3(round(texelFetch(cells,at,0).rgb*255.0));
		int id = cell.r + cell.b*256;
		if (id == 0 || id >= textureSize(shading,0).x) continue;
		vec3 glow = texelFetch(shading,ivec2(id,0),0).rgb;
		if (cell.g > 0) {
			vec4 live = texelFetch(shading,ivec2(id,2),0);
			if (live.a > 0.0) glow += live.rgb * clamp(float(cell.g) / 255.0 / live.a,0.0,1.0);
		}
		int look = dressed ? int(round(texelFetch(finishes,at,0).r*255.0)) : 0;
		if (look == 0 && id >= 198) look = id;
		if (look != 0 && look < textureSize(look_lut,0).y) {
			vec2 limits = texelFetch(look_lut,ivec2(6,look),0).xy;
			vec4 live = texelFetch(look_lut,ivec2(5,look),0);
			if (limits.y > limits.x && live.a > 0.05) glow += live.rgb*live.a*clamp((float(cell.g)-limits.x)/(limits.y-limits.x),0.0,1.0);
		}
		float weight = max(glow.r,max(glow.g,glow.b));
		colour += glow;
		centre += vec2(ivec2(x,y))*weight;
		total += weight;
	}
	vec2 source = round(centre/max(0.001,total));
	COLOR = vec4(colour/(5.0 + total*0.34),source.x + 16.0*source.y);
}
