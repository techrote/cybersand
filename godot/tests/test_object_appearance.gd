extends SceneTree
# Loose-object pictures: fallbacks, continuity across a break, fresh faces, three visual weights, and no way back into a row.
const Look = preload("res://scripts/object_appearance.gd")
var faults := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		faults += 1
		push_error(what)
func piece(w: int, h: int, material: int, more: Dictionary = {}) -> Dictionary:
	var rgba := PackedByteArray()
	var cells := PackedByteArray()
	for i: int in w*h:
		rgba.append_array([120,100,80,255])
		cells.append(material)
	return {"width":w,"height":h,"rgba":rgba,"cells":cells}.merged(more,true)
func mean(image: Image) -> float:
	var sum := 0.0
	for y: int in image.get_height(): for x: int in image.get_width(): sum += image.get_pixel(x,y).get_luminance()
	return sum/float(image.get_width()*image.get_height())
func _initialize() -> void:
	var whole := piece(32,8,43,{"authored_origin":Vector2i(100,40),"size_class":0})
	var before := var_to_bytes(whole)
	var a := Look.image(whole)
	check(a != null and a.get_size() == Vector2i(32,8),"a full row gives a picture of its own size")
	check(var_to_bytes(whole) == before,"the row is read, never written")
	# The right half of the same beam, after a break: inner cells keep the courses they had.
	var half := Look.image(piece(16,8,43,{"authored_origin":Vector2i(116,40),"size_class":0}))
	var same := true
	for y: int in range(1,7): for x: int in range(1,15): same = same and half.get_pixel(x,y).is_equal_approx(a.get_pixel(16+x,y))
	check(same,"grain runs on across a break")
	var fresh := PackedByteArray()
	fresh.resize(16*8)
	for y: int in 8: fresh[y*16] = 1
	var broken := Look.image(piece(16,8,43,{"fresh":fresh,"size_class":1}))
	var pale := 0.0
	var old := 0.0
	for y: int in range(1,7):
		pale += broken.get_pixel(0,y).get_luminance()
		old += broken.get_pixel(15,y).get_luminance()
	check(pale > old*1.25,"a fresh face is plainly paler than an old one")
	var chip := mean(Look.image(piece(4,3,13)))
	var fines := mean(Look.image(piece(2,2,13)))
	check(Look.size_class({},200) == Look.Size.CHUNK and Look.size_class({},12) == Look.Size.CHIP and Look.size_class({},3) == Look.Size.FINES and Look.size_class({"size_class":0},3) == Look.Size.WHOLE,"size comes from the cells unless it is given")
	check(chip > fines*1.2,"chips stand out from fines")
	# Fallbacks: nothing but colours, wrong lengths, no body at all.
	check(Look.image({"width":4,"height":4,"rgba":piece(4,4,1).rgba}) != null,"colours alone are enough")
	check(Look.image(piece(4,4,1,{"cells":PackedByteArray([1]),"fresh":PackedByteArray([1]),"authored_origin":"no","size_class":9})) != null,"wrong optional keys are ignored")
	check(Look.image({"width":4,"height":4,"rgba":PackedByteArray([1,2])}) == null and Look.image({}) == null and Look.texture({}) == null,"a damaged row gives nothing, so the caller keeps its own colours")
	print("OBJECT APPEARANCE ","PASS" if faults == 0 else "FAIL %d" % faults)
	quit(mini(faults,1))
