extends "../salt_choir/photo.gd"
# Photographic test only. Exercise normal Workbench actions across Again.
func shot(label: String, area: Array) -> void:
	if label == "view1": print("SALT water ", host.accepted_water_settings())
	var slot := int(label.right(1))
	var camera: Node = wb.camera_navigation
	if not camera.recall_bookmark(slot):
		fail("unavailable bookmark "+label+" "+str(wb.message))
		return
	for i: int in 5: await process_frame
	var frame: Array = camera.map_views()[slot - 1]
	var visible := Rect2(host.camera_origin, Vector2(host.current_view_size))
	var centre := Vector2(frame[0]+frame[2]*0.5, frame[1]+frame[3]*0.5)
	print("SALT bookmark ",label," ",visible)
	if not visible.has_point(centre):
		fail("missed bookmark "+label)
		return
	await super.shot(label, area)
	if label == "view5":
		if not camera.save_bookmark(1) or camera.bookmarks[1].origin != host.camera_origin:
			fail("cannot replace a preset")
