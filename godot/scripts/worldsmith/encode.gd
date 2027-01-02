extends RefCounted

## The same picture in fewer rectangles. A layer saves what was drawn as an ordered list, and the
## list has a limit, so how a stroke is written down decides how much a map can hold. Four ways
## are tried: by rows or by columns, each either as runs side by side or as one run of the main
## colour with the others laid over it. The cells they make are identical; only the list differs.
const ENOUGH := 96                  # fewer than this is not worth trying to better
const MOST := 200000                # cells. Above this, plain rows: it is not worth the wait


## `cells`: x, y, value, … as PAINT takes them, row by row. `plain`: the ordinary encoding of them.
static func fewest(cells: PackedInt32Array, plain: Array) -> Array:
	if plain.size() < ENOUGH or cells.size() > MOST*3: return plain
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for i: int in range(0,cells.size(),3):
		low.x = mini(low.x,cells[i])
		low.y = mini(low.y,cells[i+1])
		high.x = maxi(high.x,cells[i])
		high.y = maxi(high.y,cells[i+1])
	var size := high-low+Vector2i.ONE
	if size.x*size.y > MOST*8: return plain
	var grid := PackedInt32Array()
	grid.resize(size.x*size.y)
	grid.fill(-1)
	for i: int in range(0,cells.size(),3): grid[(cells[i+1]-low.y)*size.x+cells[i]-low.x] = cells[i+2]
	var best := plain
	for across: bool in [true,false]:
		var made := _over(grid,size,across,best.size())
		if made.size() < best.size() and not made.is_empty(): best = made
	if is_same(best,plain): return plain
	for row: Array in best:
		row[0] += low.x
		row[1] += low.y
	return best


# Each unbroken stretch as one run of its commonest value, and the rest over it.
static func _over(grid: PackedInt32Array, size: Vector2i, across: bool, limit: int) -> Array:
	var under := []
	var above := []
	var open := [{},{}]
	var long := size.x if across else size.y
	var lines := size.y if across else size.x
	for line: int in lines:
		var at := 0
		while at < long:
			var from := at
			var runs := []
			var sums := {}
			while at < long:
				var v := grid[line*size.x+at if across else at*size.x+line]
				if v < 0: break
				var start := at
				at += 1
				while at < long and grid[line*size.x+at if across else at*size.x+line] == v: at += 1
				runs.append([start,at-start,v])
				# How many runs it saves matters, not how many cells.
				sums[v] = sums.get(v,0)+1
			if runs.is_empty(): at += 1; continue
			# The value the line before had underneath wins a draw, so that stretches join.
			var main: int = runs[0][2]
			for v: int in sums: if sums[v] > sums[main] or (sums[v] == sums[main] and open[0].has(Vector3i(from,at-from,v))): main = v
			_add(under,open[0],from,at-from,main,line,across)
			for run: Array in runs: if run[2] != main: _add(above,open[1],run[0],run[1],run[2],line,across)
		if under.size()+above.size() >= limit: return []
	return under+above


static func _add(out: Array, open: Dictionary, start: int, long: int, value: int, line: int, across: bool) -> void:
	var key := Vector3i(start,long,value)
	var i: int = open.get(key,-1)
	var side := 1 if across else 0
	if i >= 0 and out[i][side]+out[i][side+2] == line:
		out[i][side+2] += 1
		return
	open[key] = out.size()
	out.append([start,line,long,1,value] if across else [line,start,1,long,value])
