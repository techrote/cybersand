extends SceneTree

## Offline map authoring. Use the exact production brush planner once.
## Opening a start only reads the accepted pixels, never runs this tool.
const Brush = preload("res://scripts/workbench_gen_patch.gd")


func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var size := Vector2i(request.size[0],request.size[1])
	var bytes := FileAccess.get_file_as_bytes(path+".play")
	var regions := []
	for stroke: Dictionary in request.strokes:
		var spec := Brush.draft(stroke.recipe,stroke.path.map(func(p: Array) -> Vector2i:
			return Vector2i(p[0],p[1])),int(stroke.radius),int(stroke.seed),stroke.locks)
		var area := Brush.bounds(spec,size)
		var source := PackedInt32Array()
		for y: int in range(area.position.y,area.end.y):
			for x: int in range(area.position.x,area.end.x):
				source.append(bytes.decode_u16((y*size.x+x)*2))
		var plan := Brush.plan(spec,size,source)
		if not plan.ok:
			push_error(str(plan))
			quit(1)
			return
		for i: int in range(0,plan.cells.size(),3):
			var offset: int = (plan.cells[i+1]*size.x+plan.cells[i])*2
			assert(bytes.decode_u16(offset) == 0)
			bytes.encode_u16(offset,plan.cells[i+2])
		print("SALTLINE ",spec.recipe," · seed ",spec.seed," · pins ",plan.pins," · ",plan.before.size()," accepted cells")
		regions.append(plan.spec)
	var output := FileAccess.open(path+".play",FileAccess.WRITE)
	output.store_buffer(bytes)
	output.close()
	output = FileAccess.open(path,FileAccess.WRITE)
	output.store_string(JSON.stringify(regions))
	output.close()
	quit()
