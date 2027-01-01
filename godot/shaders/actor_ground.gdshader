shader_type canvas_item;
render_mode unshaded;
// Where a machine meets the World. Darkens built or loose cells close to a real collider, lays a soft landing mark on the
// first floor below it and a faint cast shadow on the wall behind. It adds no light and never covers the machine.
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D shading : filter_nearest, repeat_disable;
uniform vec2 world_origin = vec2(0.0);
uniform vec2 view_size = vec2(1.0);
uniform vec2 overlay_size = vec2(1.0);
uniform vec2 world_size = vec2(1.0);
uniform float strength = 1.0;
uniform float blobs = 1.0;                   // 0 once an actor casts the shadow of its own shape
varying vec2 place;
varying flat vec4 shape;                     // half size, 1 round / 0 box / 2 landing mark, turn or height above the floor
varying flat vec2 centre;
int cell_id(ivec2 c) {                       // red holds the low byte of the ID, blue the high one
	if (c.x < 0 || c.y < 0 || c.x >= int(world_size.x) || c.y >= int(world_size.y)) return 0;
	vec4 v = texelFetch(cells, c, 0);
	return int(v.r * 255.0 + 0.5) | int(v.b * 255.0 + 0.5) << 8;
}
bool built(ivec2 c) { int id = cell_id(c); return id != 0 && texelFetch(shading, ivec2(id, 0), 0).a > 0.6; }
void vertex() {
	shape = COLOR; centre = UV; place = world_origin + VERTEX * view_size / overlay_size;
	if (shape.z > 1.5) {                     // slide the mark down to the first floor under the machine
		float floor_ = 1e6; int x = int(floor(centre.x)), y = int(floor(centre.y));
		for (int k = -2; k < 64; k++) if (built(ivec2(x, y + k))) { floor_ = float(y + k); break; }
		if (floor_ > 1e5) VERTEX = vec2(-1e4); else { place.y += floor_ - centre.y; shape.w = max(floor_ - centre.y, 0.0); centre.y = floor_; VERTEX = (place - world_origin) * overlay_size / view_size; }
	}
	COLOR = vec4(1.0);
}
void fragment() {
	ivec2 c = ivec2(floor(place)); vec2 middle = vec2(c) + 0.5, d = middle - centre; float dark = 0.0; bool solid = built(c);
	if (shape.z > 1.5) {
		if (solid && !built(c - ivec2(0, int(middle.y - centre.y) + 1))) dark = 0.62 * (1.0 - smoothstep(0.45, 1.0, abs(d.x) / shape.x)) * (1.0 - shape.w / 64.0) * (d.y < 1.0 ? 1.0 : d.y < 2.0 ? 0.55 : 0.25) * smoothstep(0.5, 5.0, shape.w);
	} else {
		float s = sin(shape.w), k = cos(shape.w); vec2 q = solid ? d : d - vec2(1.8, 2.8); q = vec2(q.x * k + q.y * s, -q.x * s + q.y * k);
		float gap = shape.z > 0.5 ? max(length(q) - shape.x, 0.0) : length(max(abs(q) - shape.xy, vec2(0.0)));
		dark = solid ? 0.58 * pow(clamp(1.0 - gap / 4.2, 0.0, 1.0), 1.6) : 0.34 * (1.0 - smoothstep(0.0, 4.6, gap));
	}
	if (shape.z <= 1.5) dark *= blobs;
	if (dark < 0.01) discard;
	COLOR = vec4(0.012, 0.016, 0.03, dark * strength);
}
