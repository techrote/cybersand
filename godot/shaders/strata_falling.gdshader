shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Pieces of a rear layer on their way down (scripts/depth/strata_falling.gd). An instance is
// a rectangle of the layer in cells, the turn it lets go and two numbers of its own.
uniform sampler2D whole : filter_nearest, repeat_disable;
uniform vec2 extent = vec2(1024.0);
uniform float turn = 0.0;
uniform float haze = 0.0;
const float FALL = 0.0433; // Cells a turn, every turn: the fall of the pieces in Play.
const float LIFE = 240.0;
varying vec2 cell;
varying vec2 inside;
varying float shown;
varying float jag;

void vertex() {
    float age = mod(turn - COLOR.r + 1024.0, 1024.0); // The turn goes round at 1024.
    if (age > 900.0) age = 0.0; // Not let go yet.
    vec2 size = INSTANCE_CUSTOM.zw;
    vec2 corner = VERTEX * size;
    cell = INSTANCE_CUSTOM.xy + size * 0.5 + corner;
    inside = corner;
    jag = COLOR.g;
    float spin = (COLOR.b - 0.5) * 0.05 * age;
    vec2 at = INSTANCE_CUSTOM.xy + size * 0.5 + vec2((COLOR.g - 0.5) * 0.35 * age, 0.5 * FALL * age * age);
    VERTEX = at + mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * corner;
    shown = size.x > 0.0 ? clamp((LIFE - age) / 40.0, 0.0, 1.0) : 0.0;
    if (shown == 0.0) VERTEX = vec2(-1.0e6);
}

void fragment() {
    vec2 point = floor(cell) + vec2(0.5);
    // Corners broken off, differently for each.
    if (fract(sin(dot(floor(point / 3.0), vec2(12.9898, 78.233)) + jag * 40.0) * 43758.5453) < 0.18) discard;
    vec4 c = texture(whole, point / extent);
    c.rgb = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
    c.rgb = mix(c.rgb, vec3(0.055, 0.105, 0.15), haze);
    COLOR = vec4(c.rgb, 1.0) * c.a * shown;
}
