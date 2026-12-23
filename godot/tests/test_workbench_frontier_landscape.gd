extends SceneTree

# Structural checks on authored, pre-simulation cells. Optional proof output
# uses flat catalogue colours and deliberately makes no rendered-play claim.
const Landscape = preload("res://scripts/workbench_frontier_landscape.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Palette = preload("res://scripts/material_appearance_lut.gd")
const EXTENT := Vector2i(4096,512)
const ALLOWED := [Setup.SAND,Setup.WALL,Setup.MARBLE,Setup.CHALK,Setup.BASALT,Setup.OBSIDIAN,
	Setup.ADOBE,Setup.RAMMED_EARTH,Setup.ZINC,Setup.BARE_IRON,Setup.GLASS_BLOCK,Setup.FROSTED_GLASS,
	Setup.QUARTZ,Setup.PHOSPHOR,Setup.POLYMER]
var checks := 0
var failures: Array[String] = []
var peak_cells := 0
var peak_runs := 0
var samples: Array[Dictionary] = []


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)
	return value


func _initialize() -> void:
	var path := OS.get_environment("FRONTIER_COLOUR_PROOF")
	var preview: Image
	if not path.is_empty():
		preview = Image.create_empty(4096,512,false,Image.FORMAT_RGBA8)
		preview.fill(Color.hex(Palette.BASE_RGBA8[0]))
	check(Landscape.tile(-1,4721).is_empty() and Landscape.tile(32,4721).is_empty(),"out-of-range pages refused")
	for seed_value: int in [4721,0,1234567,-1,2147483647]:
		if not verify(seed_value,preview if seed_value==4721 else null): break
	check(Landscape.tile(8,4721)!=Landscape.tile(8,1234567),"changed seed changes the generated geometry")
	if preview!=null and failures.is_empty():
		check(not FileAccess.file_exists(path) and preview.save_png(path)==OK,"write new palette preview")
	print("WB_FRONTIER_LANDSCAPE ",JSON.stringify({"checks":checks,"failures":failures,
		"max_rectangles":peak_runs,"max_cells":peak_cells,"samples":samples}))
	quit(0 if failures.is_empty() else 1)


func verify(seed_value: int, preview: Image) -> bool:
	var previous := -1
	var low := 512
	var high := 0
	var sand := 0
	var total := 0
	var expected: Array = []
	expected.resize(32)
	# A permutation visits each page once, including requests before either
	# neighbour. Regenerate in ascending order to check boundaries.
	for n: int in 32:
		var slot := (7+n*13)%32
		expected[slot] = Landscape.tile(slot,seed_value)
	for i: int in 32:
		var label := "seed %d, page %d / " % [seed_value,i]
		var runs := Landscape.tile(i,seed_value)
		if not check(expected[i]==runs and not runs.is_empty() and runs.size()<=192,
				label+"order-independent bounded list"): return false
		peak_runs = maxi(peak_runs,runs.size())
		var plane := PackedByteArray()
		plane.resize(128*512)
		var cells := 0
		var charge := Rect2i()
		for row: Array in runs:
			if not check(row.size()==5 and row.all(func(v: Variant) -> bool: return v is int) \
					and row[4] in ALLOWED and Setup._stamp_valid(row,EXTENT),label+"valid Setup rectangle"): return false
			var rect := Rect2i(row[0],row[1],row[2],row[3])
			if not check(rect.position.x>=i*128 and rect.end.x<=(i+1)*128,label+"page owns every cell"): return false
			if preview!=null: preview.fill_rect(rect,Color.hex(Palette.BASE_RGBA8[row[4]]))
			rect.position.x -= i*128
			cells += rect.get_area()
			for x: int in range(rect.position.x,rect.end.x):
				for y: int in range(rect.position.y,rect.end.y):
					var at := 512*x+y
					if plane[at]!=0: return check(false,label+"overlap at "+str(Vector2i(x,y)))
					plane[at] = row[4]
			if row[4]==Setup.SAND:
				if not check(charge==Rect2i() and row==runs.back(),label+"static walls precede the charge"): return false
				charge = rect
				sand += rect.get_area()
		if not check(cells<=8192,label+"cell budget / "+str(cells)): return false
		total += cells
		peak_cells = maxi(peak_cells,cells)
		if charge.has_area() and not check(sealed(plane,charge),label+"closed hopper with free drop"): return false
		for x: int in 128:
			var wx := i*128+x
			var y := Landscape.surface_y(wx,seed_value)
			if not check(y>=96 and y<511 and plane[x*512+y]!=0 and plane[x*512+y+1]!=0 \
					and (previous<0 or absi(previous-y)<=1),label+"connected road / "+str(wx)): return false
			if wx<512 and y!=316: return check(false,label+"launch apron level")
			for z: int in range(0 if wx<512 else y-96,y):
				if plane[x*512+z]!=0: return check(false,label+"obstruction above road at "+str(wx))
			previous = y
			low = mini(low,y)
			high = maxi(high,y)
	samples.append({"seed":seed_value,"cells":total,"sand":sand,"height_range":[low,high]})
	return check(sand==6*240 and high-low>=80,"six sand charges and varied ridges")


func sealed(plane: PackedByteArray, charge: Rect2i) -> bool:
	var centre := charge.get_center()
	if plane[centre.x*512+charge.end.y+8]!=0: return false
	# Search through air and Sand, including diagonal openings. No reachable
	# cell may escape the page or get through to the bottom of the valley.
	var todo := PackedInt32Array([centre.x*512+centre.y])
	var seen := PackedByteArray()
	seen.resize(plane.size())
	seen[todo[0]] = 1
	var count := 0
	while count<todo.size():
		var at := todo[count]
		count += 1
		if at<512 or at>=127*512 or at%512==0 or at%512>=Landscape.FLOOR_Y-1: return false
		for delta: int in [-513,-512,-511,-1,1,511,512,513]:
			var n := at+delta
			if seen[n]==0 and (plane[n]==0 or plane[n]==Setup.SAND):
				seen[n] = 1
				todo.append(n)
	return true
