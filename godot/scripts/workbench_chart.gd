extends Control

# A second view of the already published World texture. No readback, no
# snapshot acquisition. The thumbnail is intentionally free of optical effects.
const LIMIT := 96
var wb: Control
var _plot := Rect2()
var _dragging := false
var _serial := -1
var _terrain := TextureRect.new()
const PALETTE := """
shader_type canvas_item;
uniform sampler2D material_lut : source_color, filter_nearest, repeat_disable;
void fragment() {
	float cell = floor(texture(TEXTURE, UV).r * 255.0 + 0.5);
	vec3 rgb = texture(material_lut,vec2(0.508, (cell + 0.5) / 256.0)).rgb;
	if (cell < 0.5) rgb = vec3(0.03, 0.08, 0.12);
	COLOR = vec4(rgb,1.0);
}
"""


func mount(bench: Control) -> void:
	wb = bench
	var ink := ShaderMaterial.new()
	ink.shader = Shader.new()
	ink.shader.code = PALETTE
	ink.set_shader_parameter("material_lut",wb.host.material_appearance_lut)
	_terrain.mouse_filter = MOUSE_FILTER_IGNORE
	_terrain.material = ink
	_terrain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_terrain.show_behind_parent = true
	add_child(_terrain)

	clip_contents = true
	custom_minimum_size.y = 108
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = CURSOR_CROSS
	tooltip_text = "Drag to pan. Wheel to zoom here. Amber is the pilot, mint is the inspected actor."

func _draw() -> void:
	_terrain.hide()
	var extent := Vector2(wb.host.world_extent)
	if extent.x < 1 or extent.y < 1: return
	var factor := minf((size.x-4)/extent.x,(size.y-4)/extent.y)
	if factor <= 0.0: return
	_plot = Rect2((size-extent*factor)*0.5,extent*factor)
	var texture: Texture2D = wb.host.world_view.texture
	if texture != null and texture.get_size() == extent:
		_terrain.position = _plot.position
		_terrain.size = _plot.size
		_terrain.texture = texture
		_terrain.show()
	_serial = int(wb.host.last_uploaded_world_generation)
	var view := Rect2(_plot.position+wb.host.presentation_camera_origin()*factor,Vector2(wb.host.current_view_size)*factor)
	draw_rect(view,Color("95ead519"))
	draw_rect(view,Color("69d7be"),false,1.0)
	var frame: Dictionary = wb.host.workbench_presentation_frame
	if not frame.get("poses") is Dictionary or not wb._submitted_pick_frame_valid(frame): return
	var session: Node = wb.host.physical_actor_session
	if not is_instance_valid(session): return
	var pilot: int = wb.pilot_id()
	var who: int = wb.selected_id()
	for slot: int in mini(LIMIT,wb.applied.get("actors",[]).size()):
		var id := int(wb.applied.actors[slot].id)
		_dot(frame,session,id,slot,factor,pilot,who)
	if wb.applied.actors.size() > LIMIT:
		for id: int in [pilot,who]:
			if id > 0: _dot(frame,session,id,session.slot_for_instance(id),factor,pilot,who)

func _dot(frame: Dictionary, session: Node, id: int, slot: int, scale_px: float, pilot: int, selected: int) -> void:
	if slot < 0: return
	var pose: Variant = frame.get("interpolated_poses",frame.poses).get(session.bridge.actor_body_index(slot))
	if not pose is Transform2D: return
	var center: Vector2 = _plot.position+pose.origin*scale_px
	if id == selected: draw_arc(center,5.5,0,TAU,18,Color("79e5d0"),1.4,true)
	draw_circle(center,4,Color("0b131c"))
	draw_circle(center,3 if pilot == id else 2,Color("ffcb75") if pilot == id else Color("c8e3ee"))

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse or not _plot.has_area(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and _plot.has_point(event.position)
	var zoom := 1.0
	if event is InputEventMouseButton and event.pressed and _plot.has_point(event.position):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = 0.8
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = 1.25
	if (not _dragging or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT)) and zoom == 1.0: return
	accept_event()
	if _serial != wb.host.last_uploaded_world_generation or wb._camera_gesture_active() or wb.modal_input_blocked() or wb._pan: return
	if wb._camera.selected != 0: wb.set_camera(0)
	var focus: Vector2 = (event.position-_plot.position)/_plot.size*Vector2(wb.host.world_extent)
	var extent: Vector2i = wb.host.current_view_size
	if zoom != 1.0:
		var width := clampi(roundi(extent.x*zoom),96,wb.host.world_extent.x)
		extent = Vector2i(width,roundi(width*0.5625)).min(wb.host.world_extent)
	wb._set_view(focus-Vector2(extent)*0.5,extent)
	queue_redraw()
