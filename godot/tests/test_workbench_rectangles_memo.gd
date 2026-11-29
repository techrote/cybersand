extends SceneTree

# Setup.rectangles one-entry memo: identical runs to the uncached compiler,
# fresh copies for callers, and recompilation after any key change.
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("WORKBENCH_RECTANGLES_MEMO: " + label)

# The owner Mixed2048 start: full-height walls touch all 2048 rows.
func mixed2048() -> Dictionary:
	var side := 2048
	var setup: Dictionary = Setup.fresh([0],Vector2i(side,side))
	setup.edits = [[0,side-16,side,16,58],[0,0,16,side,58],[side-16,0,16,side,58],
		[32,side-240,112,224,3],[160,side-80,144,64,3],[320,side-48,side-336,32,3],
		[256,side-112,8,96,58],[112,side-272,112,8,58],
		[768,side-192,192,176,CyberCellWorld.SAND],[1104,side-256,16,240,58],[1120,side-224,224,208,3],
		[600,900,40,3]]
	return setup

func _initialize() -> void:
	var setup := mixed2048()
	var oracle: Dictionary = Setup.compile_rectangles(setup)
	check(oracle.has("runs") and not oracle.runs.is_empty(),"oracle compiles")
	var t0 := Time.get_ticks_usec()
	var first: Dictionary = Setup.rectangles(setup)
	var cold := Time.get_ticks_usec()-t0
	t0 = Time.get_ticks_usec()
	var second: Dictionary = Setup.rectangles(setup.duplicate(true))
	var warm := Time.get_ticks_usec()-t0
	check(first == oracle and second == oracle,"memoized runs equal the uncached compiler")
	check(warm*10 < cold,"unchanged start is not recompiled (cold %d us, warm %d us)" % [cold,warm])
	# Returned arrays are private copies.
	second.runs[0] = 999
	check(Setup.rectangles(setup) == oracle,"caller mutation cannot alter the memo")
	# In-place stamp mutation of the caller's array must recompile.
	setup.edits[3][4] = CyberCellWorld.SAND
	var changed: Dictionary = Setup.rectangles(setup)
	check(changed == Setup.compile_rectangles(setup) and changed != oracle,"in-place stamp change recompiles")
	setup.edits.append([10,10,4,4,58])
	check(Setup.rectangles(setup) == Setup.compile_rectangles(setup),"appended stamp recompiles")
	# Same stamps, different extent: clipping differs, so the key must differ.
	var smaller := mixed2048()
	smaller.extent = [2048,1024]
	smaller.edits = [[0,0,16,1024,58],[600,900,200,3]]
	var big := mixed2048()
	big.edits = smaller.edits.duplicate(true)
	check(Setup.rectangles(big) == Setup.compile_rectangles(big),"large extent compiles")
	check(Setup.rectangles(smaller) == Setup.compile_rectangles(smaller)
		and Setup.rectangles(smaller) != Setup.rectangles(big),"extent change recompiles")
	# Off-Main callers (the paint planner Thread) compile directly and never
	# touch the memo: the next Main call for the memoized start stays warm.
	var installed := mixed2048()
	Setup.rectangles(installed)
	var other := mixed2048()
	other.edits.append([40,40,8,8,58])
	var worker := Thread.new()
	worker.start(func() -> Dictionary: return Setup.rectangles(other))
	var off_main: Dictionary = worker.wait_to_finish()
	check(off_main == Setup.compile_rectangles(other),"planner-thread call compiles exactly")
	t0 = Time.get_ticks_usec()
	var still: Dictionary = Setup.rectangles(installed)
	var still_usec := Time.get_ticks_usec()-t0
	check(still == Setup.compile_rectangles(installed) and still_usec*10 < cold,
		"planner-thread call neither replaces nor evicts the Main memo")
	# A blank start compiles to no runs.
	var empty := mixed2048()
	empty.edits = []
	check(Setup.rectangles(empty) == {"runs":[]},"blank start yields no runs")
	print("WORKBENCH_RECTANGLES_MEMO checks=%d failures=%d cold_us=%d warm_us=%d" % [checks,failures,cold,warm])
	quit(1 if failures else 0)
