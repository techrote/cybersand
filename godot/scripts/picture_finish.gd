extends BackBufferCopy

## The last step over the lit World: beams in the air, distance haze, bloom, exposure and grade. Every one is
## a slider that reaches nothing. It is drawn under actors, tools and labels, so those keep their own colours.
## Exposure is only ever what the slider says. Nothing here adapts to the picture.
var material_: ShaderMaterial
var _sheet := ColorRect.new()

func mount() -> void:
	name = "PictureFinish"
	copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	material_ = ShaderMaterial.new()
	material_.shader = load("res://shaders/picture_finish.gdshader")
	_sheet.name = "Sheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.material = material_
	add_child(_sheet)

# From the relief, once a frame, after it has set its own window and pixel mapping.
func show_frame(relief: Control, cells: Vector2, beams: bool) -> void:
	# Without atmosphere there is none: the finish keeps its two values and draws neither, like everything else that hangs in the air.
	var how: Dictionary = relief.settings if relief.atmosphere else relief.settings.merged({"haze":0.0,"shafts":0.0},true)
	var bloom := float(how.bloom)
	var plain := bloom <= 0.0 and float(how.haze) <= 0.0 and (not beams or float(how.shafts) <= 0.0) and is_equal_approx(how.exposure,1.0) and is_equal_approx(how.contrast,1.0) and is_equal_approx(how.colour,1.0)
	var mirrors := float(how.reflect)
	plain = plain and mirrors <= 0.0
	plain = plain or int(how.show) > 0      # a view into the light is never graded or bloomed
	visible = not plain              # no copy of the picture and no pass when every slider is at rest
	if plain: return
	_sheet.position = Vector2.ZERO
	_sheet.size = relief.size
	for key: String in ["view_rect_uv","camera","view_cells","window_origin","window_size","native_pixel_mapping_enabled","content_screen_origin","content_screen_size","world_zero_screen","world_units_per_screen_pixel","clock"]:
		material_.set_shader_parameter(key,relief.material.get_shader_parameter(key))
	for key: String in ["bloom","haze","exposure","contrast","colour"]: material_.set_shader_parameter(key,float(how[key]))
	material_.set_shader_parameter("reflect_",mirrors)
	material_.set_shader_parameter("water",float(how.mirror))
	material_.set_shader_parameter("dusk",smoothstep(0.0,0.35,float(how.ambient)))
	material_.set_shader_parameter("shafts",float(how.shafts) if beams else 0.0)
	material_.set_shader_parameter("glow_from",float(how.glow_from))
	material_.set_shader_parameter("levels",[2,4,5][clampi(int(how.quality),0,2)])
