extends SceneTree

const Falling = preload("res://scripts/depth/strata_falling.gd")
const SIZE := Vector2i(8,8)


func _initialize() -> void:
	var checks := 0
	for format: int in [Image.FORMAT_RG8,Image.FORMAT_RGBA8]:
		var original := Image.create(24,24,false,format)
		var retained := original.duplicate() as Image
		var paint := Color8(0,0,1) if format == Image.FORMAT_RGBA8 else Color8(63,0,0)
		original.fill_rect(Rect2i(SIZE,SIZE),paint)
		for test: Array in [[Rect2i(7,8,1,8),Vector2i(1,4)],[Rect2i(16,8,1,8),Vector2i(7,4)],
				[Rect2i(8,7,8,1),Vector2i(4,1)],[Rect2i(0,0,1,1),Vector2i.ZERO]]:
			retained.fill(Color.BLACK)
			retained.fill_rect(test[0],paint)
			var pivot := Falling.hinge(original,retained,SIZE,SIZE)
			if pivot != test[1] or Falling.hinge(original,retained,Vector2i.ZERO,SIZE) != Vector2i.ZERO:
				push_error("Unexpected fold for retained edge %s, got %s" % [test[0],pivot])
				quit(1)
				return
			checks += 2
	print("Strata attachment checks=",checks)
	quit()
