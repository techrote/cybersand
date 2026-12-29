extends Control

## A bounded screen-space guide using the same inverse pair as the presenter.
## It holds no native World and never infers material authority from pixels.
var controller: Node
var _key: Array = []
var _stamp: ImageTexture
var _size: Vector2i
var _error := ""



func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 90
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST



func _region(rect: Rect2i, colour: Color, filled: bool = false) -> void:
	var id: String = controller.active_layer()
	var start: Vector2 = controller.presenter.layer_to_screen(Vector2(rect.position),id)
	var end: Vector2 = controller.presenter.layer_to_screen(Vector2(rect.end),id)
	var area := Rect2(start,end-start).intersection(controller.wb.host.view_content_rect())
	if area.has_area(): draw_rect(area,colour,filled,-1.0 if filled else 1.5)


# The same proposal marks as on Play, in the selected layer's coordinates.
func draw_join(area: Rect2i, picture: ImageTexture, gaps: Array) -> void:
	var layer: String = controller.active_layer()
	var start: Vector2 = controller.presenter.layer_to_screen(Vector2(area.position),layer)
	var end: Vector2 = controller.presenter.layer_to_screen(Vector2(area.end),layer)
	preload("res://scripts/workbench_art_fit.gd").draw(self,Rect2(start,end-start),controller.wb.host.view_content_rect(),picture,gaps)


func _draw_region(rect: Rect2i, fill: Color, edge := Color.TRANSPARENT) -> void:
	if fill.a > 0: _region(rect,fill,true)
	if edge.a > 0: _region(rect,edge)


# Rasterize only when the copied stamp or its options change. An edge
# conflict invalidates the entire stamp even when the clipped part is Empty.
func _preview(tool: String, point: Vector2i) -> void:
	var editor: Control = controller.wb.paint_editor
	var skip: bool = editor._transparent_paste.button_pressed
	var key := [controller.stamp_version,tool,editor.procedural_options.scale,skip,controller.layer_owner.generation()]
	if key != _key:
		_key = key
		_stamp = null
		var plan: Dictionary = controller.stamp_plan(Vector2i.ZERO,tool)
		_error = plan.error
		if plan.accepted:
			_size = plan.bounds.size
			var im := Image.create(_size.x,_size.y,false,Image.FORMAT_RGBA8)
			var data: PackedInt32Array = plan.cells
			for i: int in range(0,data.size(),3):
				var material := data[i+2]
				var tint := Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[material]) if material>0 else Color("d6ecff55")
				im.set_pixel(data[i],data[i+1],tint)
			_stamp = ImageTexture.create_from_image(im)
	var layer: String = controller.active_layer()
	var top: Vector2 = controller.presenter.layer_to_screen(Vector2(point),layer)
	var region := Rect2i(point,_size)
	var valid := _stamp != null and Rect2i(Vector2i.ZERO,controller.presenter.extent).encloses(region)
	if _stamp != null:
		var end: Vector2 = controller.presenter.layer_to_screen(Vector2(region.end),layer)
		draw_texture_rect(_stamp,Rect2(top,end-top),false,Color(1,1,1,0.74 if valid else 0.35))
		_region(region,Color("71ece2") if valid else Color("ff8066"))
	if not valid:
		var warning := _error if not _error.is_empty() else "Outside plane · nothing placed"
		draw_string(get_theme_default_font(),Vector2(clampf(top.x,0,maxf(0,size.x-300)),maxf(18,top.y-4)),warning,HORIZONTAL_ALIGNMENT_LEFT,300,13,Color("ffac84"))


func _draw() -> void:
	if controller == null or not controller.enabled() or controller.active_layer() == "play": return
	if not controller.presenter.effective_visible(controller.active_layer()): return
	var art: Control = controller.wb.patterns
	if is_instance_valid(art) and art.active():
		art.draw_marks(self,controller)
		return

	var editor: Control = controller.wb.paint_editor
	if is_instance_valid(editor.review) and editor.review.visible and editor.review.guide(self,true): return
	if controller.selection.has_area(): _region(controller.selection,Color(1.0,0.78,0.28,0.9))
	var gesture: Dictionary = controller.gesture()
	if editor.tool_name() == "GEN brush" and is_instance_valid(editor.gen_brush):
		editor.gen_brush.draw_rear_guide(self,gesture)
	var cursor: Vector2i = controller.cursor
	if cursor.x < 0: return
	var tool: String = gesture.get("tool",controller.wb.paint_editor.tool_name())
	if tool in controller.STAMPS and controller.wb._tool.selected == 0:
		_preview(tool,cursor)
		return

	if not gesture.is_empty() and gesture.tool in ["Rectangle","Outline","Select"]:
		var anchor: Vector2i = gesture.anchor
		_region(Rect2i(anchor.min(cursor),anchor.max(cursor)-anchor.min(cursor)+Vector2i.ONE),Color(0.45,0.9,1.0,0.9))
	else:
		var radius: int = controller.wb.paint_editor.radius()
		_region(Rect2i(cursor-Vector2i(radius,radius),Vector2i.ONE*(radius*2+1)),Color(0.45,0.9,1.0,0.85))
