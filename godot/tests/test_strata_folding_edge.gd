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
		# The release pass stores five contacts as bits. For every subset
		# the median must still point to one surviving fastener.
		for mask: int in range(32):
			var live: Array[int] = []
			retained.fill(Color.BLACK)
			for k: int in 5:
				if mask & (1<<k):
					live.append(k)
					retained.set_pixel(7,8+(k+1)*8/6,paint)
			var seam := Falling.connection(original,retained,SIZE,SIZE)
			var expected := Vector2i.ZERO if live.is_empty() else Vector2i(1,live[live.size()/2]+2)
			if seam.width != live.size() or seam.pivot != expected:
				push_error("Wrong hinge for contact mask %d: %s" % [mask,seam])
				quit(1)
				return
			checks += 1
		retained.fill(Color.BLACK)
		retained.set_pixel(7,9,paint)
		retained.set_pixel(7,14,paint)
		var joint := Falling.connection(original,retained,SIZE,SIZE)
		if joint.width!=2 or not Falling._occupied(retained,joint.anchor) or joint.pivot.y==4:
			push_error("A pivot cannot float between two surviving rivets")
			quit(1)
			return
		var falling := Falling.new()
		falling._attached = retained
		falling.multimesh = MultiMesh.new()
		falling.multimesh.use_custom_data = true
		falling.multimesh.instance_count = 1
		var data := Falling.panel_data(SIZE,SIZE,joint)
		falling.multimesh.set_instance_custom_data(0,data)
		falling._rivets[0] = [Vector3i(joint.anchor.x,joint.anchor.y,100),data]
		falling._release_cut_rivets(109)
		if falling._rivets.size()!=1:
			push_error("An unrelated cut released the hinge")
			quit(1)
			return
		retained.set_pixelv(joint.anchor,Color.BLACK)
		falling._release_cut_rivets(118)
		var cut: Color = Falling.sever(data,18)
		var ended: bool = falling._rivets.is_empty()
		falling.free()
		if not ended or int(cut.a)%32!=18 or cut.b!=data.b or int(cut.a)/32!=int(data.a)/32:
			push_error("Second cut must end the hold without changing the observed pivot")
			quit(1)
			return
		checks += 3
	print("Strata attachment checks=",checks)
	quit()
