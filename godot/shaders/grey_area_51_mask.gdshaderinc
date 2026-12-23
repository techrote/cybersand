// Match the moving-material transition policy in material_palette.gdshader.
// A static construction material is erased immediately; it must never be
// resurrected by the scene's opaque Concrete finish or Empty-space backdrop.
bool grey_temporally_smoothed(float id) {
	return id == 2.0 || id == 3.0 || id == 4.0 || id == 6.0
		|| (id >= 20.0 && id <= 27.0) || id == 29.0 || id == 30.0
		|| id == 32.0 || id == 33.0 || id == 34.0 || id == 36.0 || id == 37.0;
}

// The terrain's own physical sample, as in the Blacksite scene. Adding whole cells to a camera that sits
// between two cells put this finish up to one cell off the World and over the player's edge.
uniform bool native_pixel_mapping_enabled = false;
uniform vec2 content_screen_origin = vec2(0.0);
uniform vec2 content_screen_size = vec2(1.0);
uniform vec2 world_zero_screen = vec2(0.0);
uniform vec2 world_units_per_screen_pixel = vec2(1.0);
vec2 grey_cell(vec2 uv, vec2 camera, vec2 view) {
	vec2 point = camera + uv * view;
	if (native_pixel_mapping_enabled) point = (floor(content_screen_origin + uv * content_screen_size) + vec2(0.5) - world_zero_screen) * world_units_per_screen_pixel;
	return floor(point);
}
