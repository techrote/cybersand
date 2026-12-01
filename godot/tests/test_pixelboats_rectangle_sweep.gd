extends SceneTree

# Independent pre-sweep cell-raster oracle covers ordering and material coverage.
const Setup = preload("res://scripts/workbench_setup.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Canvas = preload("res://scripts/pixelboats_canvas.gd")
var failures: Array[String] = []
var checks := 0

func check(value: bool,label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PIXELBOATS_RECTANGLES: "+label)

func compare(edits: Array,label: String) -> void:
	var data := Setup.fresh(PackedInt32Array(),Vector2i(512,512))
	data.edits=edits
	check(Setup.rectangles(data)==reference_rectangles(data),label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	compare([],"empty")
	compare([[8,8,16,16,3],[16,12,16,16,58],[20,16,4,4,0]],"overpaint and erasure")
	compare([[1,1,4,4,7],[5,1,4,4,7],[1,5,8,4,7]],"adjacent runs merge canonically")
	compare([[1,1,12,3,28],[1,9,12,3,28]],"empty vertical band cannot join")
	compare([[8,8,100,100,3],[60,60,24,58],[60,60,8,0]],"brush fallback agrees")
	compare([[10,10,400,400,58],[20,20,380,380,0],[30,30,360,360,3]],"nested refill")
	var random := RandomNumberGenerator.new()
	random.seed=0x5eedd00d
	for trial: int in range(240):
		var edits: Array=[]
		for stamp: int in range(random.randi_range(0,96)):
			var x:=random.randi_range(0,95)
			var y:=random.randi_range(0,95)
			var material: int=[0,3,7,28,58,100][random.randi_range(0,5)]
			edits.append([x,y,random.randi_range(1,96-x),random.randi_range(1,96-y),material])
		compare(edits,"seeded overlap "+str(trial))
	var policy:=PackedInt32Array()
	if ClassDB.class_exists(&"CyberDemoBridge"):
		var bridge: Variant=ClassDB.instantiate(&"CyberDemoBridge")
		policy=bridge.default_liquid_policy()
	for preset: Dictionary in Canvas.presets():
		var data: Dictionary=Scenes.create("long_coast",policy,preset.extent)
		var start:=Time.get_ticks_usec()
		var fast:=Setup.rectangles(data)
		var fast_usec:=Time.get_ticks_usec()-start
		start=Time.get_ticks_usec()
		var reference:=reference_rectangles(data)
		var reference_usec:=Time.get_ticks_usec()-start
		check(fast==reference,"Long Coast canonical equality "+str(preset.extent))
		print("PIXELBOATS_INITIALIZATION ",JSON.stringify({"height":preset.extent.y,
			"width":preset.extent.x,"stamps":data.edits.size(),
			"rectangles":fast.get("runs",[]).size()/5,"baseline_cell_raster_usec":reference_usec,
			"candidate_box_sweep_usec":fast_usec,"exact_canonical_equality":fast==reference,
			"measurement_scope":"authored construction only; excludes native allocation and rendering"}))
	print("PIXELBOATS_RECTANGLES ","PASS" if failures.is_empty() else "FAIL"," checks=",checks)
	quit(0 if failures.is_empty() else 1)

static func reference_rectangles(setup: Dictionary) -> Dictionary:
	var size := Setup.extent_of(setup)
	var rows := {}
	for stamp: Array in setup.edits:
		if stamp.size() == 5:
			for row_y: int in range(int(stamp[1]),int(stamp[1])+int(stamp[3])):
				if not rows.has(row_y):
					var blank := PackedByteArray()
					blank.resize(size.x)
					rows[row_y] = blank
				var box_row: PackedByteArray = rows[row_y]
				for column: int in range(int(stamp[0]),int(stamp[0])+int(stamp[2])): box_row[column] = int(stamp[4])
			continue
		var x := int(stamp[0])
		var y := int(stamp[1])
		var radius := int(stamp[2])
		for dy: int in range(maxi(-radius,-y),mini(radius,size.y-1-y)+1):
			var half := floori(sqrt(radius*radius-dy*dy))
			var row_y := y+dy
			if not rows.has(row_y):
				var empty := PackedByteArray()
				empty.resize(size.x)
				rows[row_y] = empty
			var row: PackedByteArray = rows[row_y]
			for column: int in range(maxi(0,x-half),mini(size.x,x+half+1)):
				row[column] = int(stamp[3])
	# A run identical (start, width, material) to one ending on the previous
	# row extends that rectangle downward, so painted boxes cost one record.
	# The rectangles never overlap; they cover exactly the painted cells.
	var runs := []
	var open := {}
	var row_keys := rows.keys()
	row_keys.sort()
	for y: int in row_keys:
		var row: PackedByteArray = rows[y]
		var x := 0
		while x < size.x:
			var start := x
			var mat := int(row[x])
			while x < size.x and row[x] == mat: x += 1
			if mat == 0: continue
			var key := Vector3i(start,x-start,mat)
			var index: int = open.get(key,-1)
			if index >= 0 and int(runs[index+1])+int(runs[index+3]) == y:
				runs[index+3] = int(runs[index+3])+1
				continue
			if runs.size() >= Setup.MAX_RUNS*5: return {"error":"Starting terrain exceeds the %d-rectangle construction budget." % Setup.MAX_RUNS}
			open[key] = runs.size()
			runs.append_array([start,y,x-start,1,mat])
	return {"runs":runs}


