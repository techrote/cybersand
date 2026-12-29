extends SceneTree
# Run in an empty staging destination only. The runtime never writes its inputs.
const Source = preload("res://scripts/workbench_frontier_source.gd")

func _initialize() -> void:
	var started := Time.get_ticks_usec()
	if DirAccess.dir_exists_absolute(Source.PATH) or DirAccess.make_dir_recursive_absolute(Source.PATH)!=OK:
		push_error("Prepare an empty project copy without res://frontier first.")
		quit(1)
		return
	var atlas := FileAccess.open(Source.PATH+"ridge.csf",FileAccess.WRITE)
	if atlas == null:
		quit(1)
		return
	atlas.store_buffer(PackedInt32Array(range(Source.COUNT)).to_byte_array())
	for index: int in Source.COUNT:
		var offset := atlas.get_position()
		atlas.seek(index*4)
		atlas.store_32(offset)
		atlas.seek(offset)
		var values := Source.generate(index)
		var page := FileAccess.open(Source.PATH+"ridge-%02d.csf" % index,FileAccess.WRITE)
		if page == null or values.is_empty() or values.size()>Source.LIMIT*5:
			quit(1)
			return
		Source.write_page(atlas,index,values)
		Source.write_page(page,index,values)
		page.close()
	atlas.close()
	for index: int in Source.COUNT:
		var values := Source.generate(index)
		if Source.read_page("tiles",index)!=values or Source.read_page("canvas",index)!=values:
			quit(1)
			return
	print("WB_FRONTIER_BAKE pages=32 equality=32 elapsed_us=",Time.get_ticks_usec()-started)
	quit(0)
