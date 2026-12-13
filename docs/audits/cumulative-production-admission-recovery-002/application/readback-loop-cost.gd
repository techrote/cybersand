extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func measure(extent: Vector2i) -> void:
	var tiles: Array[Dictionary] = []
	for y: int in range(0,extent.y,512):
		for x: int in range(0,extent.x,512):
			var size := Vector2i(mini(512,extent.x-x),mini(512,extent.y-y))
			var values := PackedInt32Array()
			values.resize(size.x*size.y)
			tiles.append({"x":x,"y":y,"size":size,"values":values})
	var result := PackedInt32Array()
	result.resize(extent.x*extent.y)
	var copy_started := Time.get_ticks_usec()
	for tile: Dictionary in tiles:
		var values: PackedInt32Array = tile.values
		var size: Vector2i = tile.size
		var x: int = tile.x
		var y: int = tile.y
		for dy: int in size.y:
			for dx: int in size.x:
				result[(y+dy)*extent.x+x+dx] = values[dy*size.x+dx]
	var copy_usec := Time.get_ticks_usec()-copy_started
	var totals := PackedInt64Array()
	totals.resize(198)
	var count_started := Time.get_ticks_usec()
	var valid := true
	for id: int in result:
		if id<0 or id>=198 or id==10:
			valid = false
			break
		totals[id] += 1
	var count_usec := Time.get_ticks_usec()-count_started
	print("READBACK_LOOP_COST ", JSON.stringify({"extent":[extent.x,extent.y],"cells":extent.x*extent.y,
		"tile_copy_usec":copy_usec,"census_usec":count_usec,"valid":valid,"counted":totals[0],
		"scope":"Synthetic Empty arrays, original GDScript copy/count loops only; excludes native capture, ownership, render and app qualification",
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),"os":OS.get_name(),"processor":OS.get_processor_name()}))

func run() -> void:
	measure(Vector2i(2048,1024))
	measure(Vector2i(8192,1024))
	quit()
